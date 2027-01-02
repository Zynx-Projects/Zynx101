# 03 First Multi-File Module & Offline `.zp` Package

Split your code into `zynx.zm`, multiple `.zx` files, and an offline `.zp` dependency, then tidy up with `zxfmt` and `zxdoc` (about 7 minutes). Prereq: [02 Hello World](02-hello-world.md).

## 1. Create a Multi-File Project

Create a directory named `greeter/`:

```text
greeter/
├── zynx.zm
└── src/
    ├── greet.zx
    └── main.zx
```

`greeter/zynx.zm` (directive manifest; `.zm` also supports TOML syntax — see [18 Modules & Packages](../tour/18-modules-and-packages.md)):

```text
module greeter;
version "0.1.0";
entry "src/main.zx";
```

`greeter/src/greet.zx`:

```zynx
// no-compile: multi-file sample imported by src/main.zx
pub fn greetLine(str who) => str {
    return "Hello, " + who + "!";
}
```

`greeter/src/main.zx`:

```zynx
// no-compile: multi-file sample; build together with greet.zx
import "std/io/console";
import "std/core/mem";
import "./greet" as greet; // Explicit alias keeps call sites unambiguous

fn main() => int {
    str line = greet::greetLine("Zynx 0.6");
    println(line);
    str_free(line); // `str + str` returns a heap-owned string
    return 0;
}
```

Build straight from the manifest and run:

```text
zynxc build greeter/zynx.zm -o greeter/app
./greeter/app
```

Expected output:

```text
Hello, Zynx 0.6!
```

**Try it**: drop `as greet` and call `greetLine(...)` directly — unqualified calls work when only one visible module defines the name, while `alias::name` disambiguates collisions.

## 2. Pack and Import an Offline `.zp` Package

In `v0.7.1`, `zxpkg` is an offline library packager supporting `pack`, `install`/`import`, `uninstall`, `deps`, `inspect`, `repair`, `verify`, `list`, and Project/User/Global scopes (no central registry). Starting with `v0.7.1`, `install`/`import` checks `ZXD1` dependency metadata first and rolls back if a required dependency is missing (optional ones only warn). Given a library directory `my_pkg/` with `manifest.zm` and `src/lib.zx`:

```toml
# my_pkg/manifest.zm
name = "my-pkg"
version = "0.1.0"
kind = "lib"
exports = ["src/lib.zx"]

[dependencies]
```

```text
# 1. Pack a platform-independent deterministic .zp (ZPX1 + ZXA1, source-only)
zxpkg pack --dir my_pkg -o my-pkg-0.1.0.zp

# 2. Import into greeter/ with SHA-256 verification
zxpkg import my-pkg-0.1.0.zp --dir greeter --sha256 <64-hex-sha256>

# 3. Verify consistency across deps/, zynx.zm, and TOML zynx.lock (lock_version = 2)
zxpkg verify --dir greeter
zxpkg list --dir greeter
```

You can also skip unpacking: place `my-pkg.zp` under `libs/` and pass `-L libs` so `zynxc` loads the multi-file `ZXA1` archive straight into memory:

```text
zynxc build -L libs greeter/src/main.zx -o greeter/app
```

## 3. Format and Lint Check

```text
zxfmt --recursive --check greeter/src
zxdoc --check-markers greeter/src
```

> `zxdoc --check-markers` forbids bare `TODO`/`FIXME` (use `// TODO(phase-1): ...`) and automatically skips `.git`, `target`, `tests/invalid`, and `differential/invalid`.

## Next Step

You are ready for the **Tour of Zynx**, ordered with zero forward dependencies:

- [Tour 01: Console I/O & Unified `printf`](../tour/01-console-and-printf.md)
- Browse official packages (`zx-example`, `zx-crypto`, `zx-matrix`, `zx-http`, `zx-ui`) → [Official Packages Overview](../packages/index.md)
