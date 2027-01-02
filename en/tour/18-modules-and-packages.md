# 18 Modules, TOML `.zm`, `alias::Type` & `ZXA1` `.zp`

How the 5-level `std/` search order, `alias::Type<T>` qualification, `@dep`/`@bind`, the 3-stage import planner, dual-format `.zm` manifests, offline `zxpkg`, and `ZXD1` dependency checks fit together (about 12 min). Prereq: [17 Reference Counting `Rc` / `Arc` & `Weak`](17-rc-arc-and-weak.md).

## 1. Alias-Qualified Imports (Including `alias::Type<T>`)

With `import ... as alias;`, you can qualify functions (`alias::fn`), globals (`alias::GLOBAL`), and types (`alias::Type` / `alias::Type<T...>`) unambiguously across modules:

```zynx
import "std/io/console" as con;
import "std/collections/vec" as vec;
import "std/core/option" as opt;

fn main() => int {
    vec::Vec<int> xs = vec::Vec<int>();
    xs.push(42);
    opt::Option<int> first = xs.get(0);
    con::printf("first={}\n", opt::unwrapOr<int>(first, -1));
    return 0;
}
```

Output:

```text
first=42
```

**Try it**: drop `as vec` and write `Vec<int>` directly to compare styles. Whenever two visible modules export the same name, unqualified calls trigger `E0206` and suggest `alias::name`. `v0.7.x` also supports grouped imports `import std::{io, text};` and `import "std/core";` (`mod.zm` aggregate), and auto-imports the `std/core/{mem,option,result}` prelude unless `--no-prelude` is passed.

In `v0.7.1`, module loading runs as a 3-stage non-recursive pipeline (`Scan → Optimize → Materialize`) with hard guardrails (4096 nodes / 16384 edges / depth 128) and lookup caches:

- For executables, unused `std/*/mod.zm` umbrella submodules are conservatively pruned by default (opt out with `--no-import-opt`, inspect with `--import-plan`; pruning is disabled for `.zp` and `--lib=*`).
- `W0108` legacy flat-path warnings now fire only for user source files; `std/` internals no longer leak `W0108` warnings.

## 2. Module Resolution & Security Boundary

### 2.1 Deterministic 5-Level `std/` Search Order

For `import "std/<mod>";`, `zynxc` checks `<mod>.zx` then `<mod>/mod.zm` in this exact order:

1. CLI flag `--std-dir <dir>`
2. Environment variable `ZYNX_STD_DIR`
3. `std "<dir>";` inside the nearest `zynx.zm` (up to 6 levels from the entry directory)
4. The compiler executable's directory plus up to 4 parent directories (`std/`, up to 5 candidates)
5. Current working directory `./std`

> **Security boundary**: ancestor traversal starting from an arbitrary compiled `.zx` file's directory is intentionally **removed** so compiling untrusted source in a hostile folder cannot hijack `std/`. Missing modules or import cycles fail directly with `E0107` (no embedded fallback).

### 2.2 `@dep`, `@bind`, and Shadowing Diagnostics

| Feature / Code | Meaning |
| --- | --- |
| `@dep("pkg")` | Marks dependency on `pkg`; missing package or `zynx.lock` hash mismatch raises **`E0246`** |
| `@bind("pkg")` | Pins call to an overload from `pkg` (never falls back locally or elsewhere); mismatch raises **`E0247`** |
| `@bind("local")` | Explicitly selects the local top-level definition |
| **`W0203`** | Warning when a local top-level definition shadows a directly imported name without `@bind` |

### 2.3 Directive & TOML `.zm` Manifests and `zynx.lock`

`zynxc` auto-detects both **directive-style** and **TOML-style** `.zm` manifests (switches to TOML when the first non-empty, non-comment line starts with `[` or contains `=`):

```text
# Directive-style zynx.zm
module app;
version "0.7.1";
entry "src/main.zx";
dep foo "../foo";
```

```toml
# TOML-style manifest.zm / zynx.zm
name = "my-lib"
version = "0.1.0"
kind = "lib"
exports = ["src/lib.zx"]

[dependencies]
foo = { version = "0.1.0", source = "local" }
```

Lock verification accepts TOML `zynx.lock` with `lock_version = 2` (`[[package]]` entries carrying `name`, 64-hex `sha256`, and `path`, verifying the dependency directory exists) as well as legacy line-based locks.

### 2.4 In-Memory `ZXA1` Multi-File `.zp` Loader & All 7 Shipped Tools

When `import "spec";` hits `<spec>.zp` under `-L <dir>`, `<entry>/libs/`, or `<entry>/`, `zynxc` validates the `ZPX1` header and SHA-256, then mounts any embedded **`ZXA1` v1 multi-file archive** directly in memory (no unpacking to disk):

- Entry selection order: `manifest.zm` `exports[0]` → `src/lib.zx` → first `.zx` file.
- Relative imports (`./` / `../`) inside the package resolve in memory while rejecting Zip-Slip traversal and symlinks.
- Zynx `v0.7.1` ships **all 7 pure-Zynx tools** (`zynxc`, `zxtest`, `zxfmt`, `zxdoc`, `zxdb`, `zxprof`, `zxpkg`). The offline packager `zxpkg` supports `pack`, `install`/`import`, `uninstall`, `deps`, `inspect`, `repair`, `verify`, and `list` (8-section `ZPX1` precompiled packages with backward-compatible non-critical `ZXD1` dependency metadata, SemVer 2.0 range checks, and rollback on missing required deps; Project / User / Global scopes, no network access). See the [Offline `.zp` Packaging & Usage Guide](../packages/guide.md).

## 3. Common Compiler Errors

### 3.1 Rejecting Directory Prefix `std::Type` (`E0200`)

`std` is a directory, not an import alias — declare an explicit alias first:

```zynx
// expect-error: E0200
import "std/collections/vec";

fn main() => int {
    std::Vec<int> xs = std::Vec<int>();
    return xs.len();
}
```

**Fix**: write `import "std/collections/vec" as vec;` and reference `vec::Vec<int>`.

### 3.2 Missing Module (`E0107`)

```zynx
// expect-error: E0107
import "std/does_not_exist";

fn main() => int {
    return 0;
}
```

**Fix**: fix the module name or pass a valid `--std-dir` / `ZYNX_STD_DIR`.

## 4. Going Deeper

<details>
<summary>Under the hood: Non-<code>std/</code> import pipeline (including <code>ZXA1</code>)</summary>

```mermaid
flowchart TD
    A["import &quot;spec&quot;"] --> B{"Starts with ./ or ../?"}
    B -- "Yes" --> F["Resolve relative to current file"]
    B -- "No" --> C["1. 5-level std/ search"]
    C -- "miss" --> D["2. zynx.zm dep alias / deps/&lt;alias&gt;"]
    D -- "miss" --> E["3. -L / libs/ / entry dir .zp (ZPX1 + SHA-256 + in-memory ZXA1)"]
    E -- "miss" --> F
```

- Canonical-path deduplication loads each file at most once; cycles abort with `E0107`.
- `std_hash` protects reproducible bootstrap and official release trees; explicit `--std-dir` / `ZYNX_STD_DIR` / `zynx.zm` overrides transfer trust to the caller.

</details>

## 5. Exercises

1. **Basic**: import `std/io/console`, `std/math/math`, and `std/collections/vec` with explicit aliases and qualify every function and type call via `alias::...`.
   <details><summary>Hint</summary>e.g. `import "std/math/math" as m; m::sin(m::PI * 0.5)`.</details>
2. **Intermediate**: build a small project with `zynx.zm`, `src/helper.zx`, and `src/main.zx` using both directive-style and TOML-style `zynx.zm`.
   <details><summary>Hint</summary>TOML mode writes `entry = "src/main.zx"`.</details>
3. **Challenge**: pack a library with `zxpkg pack --dir <pkg> -o demo.zp`, verify it with `zxpkg import` / `verify` / `list` (`lock_version = 2`), and also compile directly via `-L <dir>`.
   <details><summary>Hint</summary>Include `name`, `version`, `kind = "lib"`, `exports = ["src/lib.zx"]`, and `[dependencies]` in `manifest.zm`.</details>

## 6. Cheat Sheet & Next Step

| Syntax / Command / Code | Meaning |
| --- | --- |
| `import "std/collections/vec" as vec;` | `vec::fn`, `vec::GLOBAL`, `vec::Type<T>` (no `std::Type`, `E0200`) |
| `@dep("pkg")` / `@bind("pkg")` | `E0246` missing dep / `E0247` overload mismatch / `W0203` shadow warning |
| `zxpkg pack/import/verify/list` | Offline deterministic `ZXA1` `.zp` & TOML `zynx.lock` (`lock_version = 2`) |
| `E0107` | Missing module or import cycle |

- **Next**: [19 Files, Directories, Paths, Processes & Time](19-files-process-and-time.md)
