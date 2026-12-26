# Chapter 18: Modules, `.zm` Manifests and `.zp` Packages

## 1. Learning Objectives and Prerequisites `Core` { #goals }

- **Prerequisites**: [Chapter 17](17-math-complex-and-matrix.md).
- **Goals**:
  1. Understand `import` resolution (`std/*`, relative `./`/`../`, `dep` aliases, and `.zp` packages).
  2. Memorize the **5-level deterministic `std/` search order** and why ancestor source scanning is intentionally forbidden.
  3. Author `zynx.zm` and `mod.zm` manifests using all 6 directives.
  4. Understand `ZPX1` (`.zp`) packaging, integrity checks, and current import behavior.

---

## 2. Core Model: Post-Order AST Expansion `Deep Dive` { #core-model }

The module loader recursively expands every imported file in dependency post-order into one global AST arena. Each canonical path loads exactly once; circular imports fail with `E0107`.

```mermaid
flowchart TD
    A["Entry file.zx or zynx.zm"] --> B{"import spec"}
    B -- "std/..." --> C["5-level std/ deterministic search"]
    B -- "./ or ../" --> D["Relative to current file"]
    B -- "Other spec" --> E["std/ → dep alias → .zp package → relative"]
    C --> F["Try #lt;mod#gt;.zx then #lt;mod#gt;/mod.zm"]
    D --> F
    E --> F
```

---

## 3. Deterministic 5-Level `std/` Search Order `Deep Dive` { #std-search-order }

For `import "std/<mod>";`:

1. CLI `--std-dir <dir>`
2. Environment variable `ZYNX_STD_DIR`
3. Project manifest `zynx.zm` directive `std "<dir>";` (relative to manifest directory)
4. Compiler executable directory and up to 4 parent directories (`std/`, up to 5 candidates)
5. Current working directory `./std`

> **Notes**:
>
> - `zynx.zm` is discovered by walking up at most **6 levels** from the entry file directory.
> - **Security invariant**: Zynx deliberately does **not** scan ancestor directories of an arbitrary `.zx` source file for `std/`, preventing stdlib hijacking.
> - Missing `std/` fails with `E0107`.

---

## 4. `.zm` Manifest Directives & Layout `Core` { #zm-manifests }

Manifest keywords are parsed only inside `.zm` files and do not consume the 43 `.zx` keywords.

| Directive | Files | Meaning |
| --- | --- | --- |
| `module IDENT;` | All `.zm` | Module/package name |
| `version STRING;` | All `.zm` | Version string (e.g. `"0.5.0"`) |
| `entry STRING;` | `zynx.zm` | Default entry path |
| `std STRING;` | `zynx.zm` | Project `std/` override (priority 3) |
| `dep IDENT STRING;` | `zynx.zm` | Local dependency alias |
| `import STRING;` | `mod.zm` / `.zm` | Re-export submodule |

```text
my_app/
├── zynx.zm
├── src/
│   ├── main.zx
│   └── greet.zx
└── libs/helper/
    ├── mod.zm
    └── text.zx
```

Build directly from the manifest:
```text
zynxc build my_app/zynx.zm -o my_app/app
```

---

## 5. `.zp` Native Packages (`ZPX1`) `Deep Dive` { #zp-packages }

Package with `zynxc build --lib=zp entry.zx -o foo.zp` or `zxpkg pack entry.zx -o foo.zp`:
- Searched in `-L <dir>`, `<entry_dir>/libs/`, and `<entry_dir>/`.
- Verified for `ZPX1` magic, ABI version, target ID, compiler version string, interface digest, and **SHA-256** (`E0108` on corruption/mismatch).
- **Honest status in `0.5.0`**: `import` validates `ZPX1` and SHA-256, then parses and recompiles the **source payload** inside the `.zp` rather than directly linking prebuilt object code.

---

## 6. Import Aliases, Qualifiers & `@dep` / `@bind` (`0.4.0` / `0.5.0`) `Core` { #aliases-and-dep-bind }

### 6.1 Import Aliases & Qualified Names (`0.4.0`)

Sema symbol tables are keyed by `(module_id, name)`. Use `alias::name` when multiple imported modules define the same name (unqualified collisions report `E0206`):

```zynx
// no-compile: requires sibling ./mod_a.zx and ./mod_b.zx
import "./mod_a" as modA;
import "./mod_b" as modB;

fn main() => int {
    int x = modA::compute(1);
    int y = modB::compute(2);
    return x + y;
}
```

### 6.2 `@dep` and `@bind` (`0.5.0`)

| Attribute | Repeatable | Meaning | When Dependency Is Missing |
| --- | --- | --- | --- |
| `@dep("pkg")` | Yes | Hard dependency gate; keeps normal lookup order | Function unavailable; calling it (or marking `main`) fails with `E0246` |
| `@bind("pkg")` | No (max 1) | Priority binding; overload mismatch fails with `E0247` without fallback | Standalone `@bind` falls back to normal lookup (soft binding) |
| `@bind("local")` | No | Explicit local binding; suppresses shadowing warning `W0203` | Always resolves to local declaration |

```zynx
// no-compile: requires optional dep ui "deps/ui"
fn draw() { /* local CLI fallback */ }

@bind("ui")
fn render() {
    draw();   // calls ui::draw if present; falls back to local draw otherwise
}

@dep("ui")
@bind("ui")
fn renderStrict() {
    draw();   // hard dep: unavailable if ui is missing (callers hit E0246)
}

@bind("local")
fn renderCli() {
    draw();   // always local, no W0203 warning
}
```

### 6.3 `ZYNXLOCK2` & `zxpkg` Availability (`0.5.0`)

- `zxpkg` maintains `ZYNXLOCK2` `zynx.lock` files (compatible with `ZYNXLOCK1`) using real **SHA-256** (`zxpkg lock` writes `dep:<alias>=<sha256>`).
- `zynxc build/run --no-dep-lock` skips `@dep` lock verification during development while always printing a warning (never use in CI or release builds).
- While no official package server exists, `zxpkg` is omitted from default user installs (it remains built from source and tested in CI).

---

## 7. Common Errors & Cheat Sheet `Core` { #errors-and-cheat-sheet }

- `E0107`: missing `std/`, missing module, unknown `.zm` directive, or circular import.
- `E0108`: corrupt/truncated `.zp` package, bad magic, or incompatible ABI version.

| Action | Syntax |
| --- | --- |
| Stdlib import | `import "std/console";` |
| Relative import | `import "./helper";` |
| Alias import | `dep foo "../foo";` → `import "foo/bar";` |
| Pack `.zp` | `zynxc build --lib=zp entry.zx -o foo.zp` |
| Next | [Chapter 19: Files, Directories, Paths, Processes and Time](19-os-fs-dir-process-and-time.md) |

---

## Supplement: `std_hash` Trust Boundary, Namespaces & Shadowing `Deep Dive` { #supplement-notes }

- **`std_hash` trust boundary**: Enforced by bootstrap/CI scripts only; direct `zynxc` invocations with `--std-dir`, `ZYNX_STD_DIR`, or `zynx.zm` `std "..."` do **not** verify `bootstrap.lock` (caller-controlled).
- **Import namespaces**: Since `0.4.0`, declarations are keyed by `(module_id, name)`; use `import "path" as alias;` and `alias::name` (unqualified cross-module collisions report `E0206`).
- **Shadowing & `dep` order**: Bare `import "foo";` searches `std/` **before** `dep` aliases, so a `std/` module shadows a matching `dep`. For `dep alias "<dir>"`, `<dir>/mod.zm` is checked before `<dir>.zx`.
- **`zxpkg` cache granularity**: `zxpkg build` hashes `zynx.pkg.json` + **entry file** + `target` only (whole-build skip cache, not per-module incremental compilation).
---

## `v0.6` Preview Update: `alias::Type` and `.zp` `@dep`/`@bind` `Core` { #v06-preview-qualified }

- Added module-qualified type annotations **`alias::Type`** / **`alias::Type<T...>`** (e.g., `zx_matrix::Matrix`); `std::Type` remains rejected with `E0200`.
- `@dep` / `@bind` now resolve `.zp` packages.
- See the **Official Packages** tab and [Offline `.zp` Guide](packages/guide.md) for `zx-crypto`, `zx-matrix`, `zx-http`, and `zx-example`.
