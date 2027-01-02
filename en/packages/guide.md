# Offline `.zp` Packaging & Usage Guide

A practical walkthrough of the 8-section precompiled `ZPX1` format (including `ZXD1` dependency metadata and `ZPE1` recovery records), optional `ZXA1` source bundles, `zxpkg` commands (`deps`, rollback on missing deps), and `zynxc -L` in **`Zynx v0.7.1`**. Requires `Zynx >= 0.7.1` (repack `v0.6.0` `.zp` files).

In `v0.7.1`, **`zxpkg` ships alongside all 7 tools** (`zynxc`, `zxtest`, `zxfmt`, `zxdoc`, `zxdb`, `zxprof`, `zxpkg`). It stays intentionally simple: an offline, `lib`-only local `.zp` packager with no network code and no central registry.

> **Compatibility note**: Legacy `v0.6.0` `.zp` files lack the `ZPE1` footer and fail with **`E0108`** under `zynxc 0.7.x` — repack them with `zxpkg pack --dir <pkg> -o <out.zp>`. The new `ZXD1` TLV (`tag = 1`) added in `v0.7.1` is non-critical and backward-compatible with `v0.7.0` verifiers. `v0.7.1` also fixes a long-standing `rename_file` bug on Windows x64 and Linux x64 where successful atomic renames returned `false`.

## 1. `.zp` Format: 8-Section `ZPX1` & Optional `ZXA1`

| Layer | Fields & Guarantees |
| --- | --- |
| **Outer `ZPX1` (8 sections)** | Magic `"ZPX1"`, ABI version, package name, `comp_ver`, plus precompiled `ZXB1` + `ZXI1` (public interface) + non-critical Header Ext TLV `ZXD1` (`tag = 1` dependency metadata) + `ZHF1` + `ZXC1` + **`ZPE1`** (`RS-GF256` recovery records, default `--recovery 5`) |
| **Optional `ZXA1` v1** | Passing `--with-source` embeds a deterministic pure-source archive (sorted entries, `/` separators, `mode = 0o644`, `mtime = 0`, LF line endings, `manifest.zm`, and `CHECKSUMS`) |
| **Security rules** | Rejects arbitrary unverified native blobs, Zip-Slip traversal (`..`, `\`, absolute paths, drive colons), symlinks, duplicate paths, and trailing bytes |

> Because `ZPX1` embeds `comp_ver`, different `zxpkg` minor versions emit different outer SHA-256 values, while the same toolchain version emits byte-identical `.zp` files on Windows, Linux, and macOS.

## 2. Walkthrough: Build a Multi-Module `ZXA1` Package (`zx-hello-multi`)

Single-file and multi-module packages (like `zx-ui`) share one manifest format. Below, build a two-module package `zx-hello-multi` (`src/lib.zx` imports `./core`) with tests kept outside the package folder:

```text
my-pkg-workspace/
├── packages/zx-hello-multi/{manifest.zm, src/core.zx, src/lib.zx}
└── tests/zx-hello-multi/{main.zx, expected.out}
```

> **Entry resolution order**: `manifest.zm` `exports[0]` → `src/lib.zx` → first lexicographic `.zx` entry. **Never place test `.zx` files sorting before `src/` inside a package directory**; `std/*` modules are implicit toolchain dependencies and are never bundled into `.zp`.

### 2.1 Manifest and Two-Module Source

```toml
# packages/zx-hello-multi/manifest.zm
name = "zx-hello-multi"
version = "0.1.0"
kind = "lib"
exports = ["src/lib.zx"]

[dependencies]
```

`packages/zx-hello-multi/src/core.zx` (separates borrowed static vs heap-owned returns):

```zynx
//! Internal formatting helper for `zx-hello-multi`.

/// Returns the default borrowed greeting. Callers must not call `str_free`.
pub fn defaultBanner() => str {
    return "[zx-hello-multi] Hello, Zynx!";
}

/// Formats a greeting for a non-empty `target`.
/// Returns a heap-owned `str` that callers must release with `str_free`.
pub fn formatBanner(str target) => str {
    return "[zx-hello-multi] Hello, " + target + "!";
}

/// Computes the printed byte length for `target` (empty falls back to default).
pub fn greetingLen(str target) => int {
    if target.len == 0 {
        return 29;
    }
    return 24 + target.len + 1;
}
```

`packages/zx-hello-multi/src/lib.zx` (relative-imports `./core` and frees heap memory internally):

```zynx
//! Public entry module for the multi-module `ZXA1` package `zx-hello-multi`.

import "std/io/console";
import "std/core/mem";
import "./core" as core;

/// Returns a borrowed static package identifier. Do not call `str_free`.
pub fn tag() => str {
    return "zx-hello-multi/0.1.0";
}

/// Prints a formatted greeting for `target`, freeing any heap buffer internally.
pub fn greet(str target) => void {
    if target.len == 0 {
        println(core::defaultBanner());
        return;
    }
    str msg = core::formatBanner(target);
    println(msg);
    str_free(msg);
}

/// Returns the expected printed byte length of `greet(target)`.
pub fn expectedLen(str target) => int {
    return core::greetingLen(target);
}
```

### 2.2 Pre-Check, Double-Pack, and `zxtest --verify-binfmt`

`zxpkg pack --dir` does not invoke the compiler, so pre-check with `zynxc build --lib=zp` and double-pack to prove determinism:

```powershell
zynxc build --lib=zp --std-dir <std> packages/zx-hello-multi/src/lib.zx -o check.zp; Remove-Item check.zp
zxpkg pack --dir packages/zx-hello-multi -o dist/zx-hello-multi-0.1.0.zp --zynxc zynxc --std-dir <std>
zxpkg pack --dir packages/zx-hello-multi -o dist/zx-hello-multi-repro.zp --zynxc zynxc --std-dir <std>
zxtest --verify-binfmt dist/zx-hello-multi-0.1.0.zp
```

Verified output with `zynxc 0.6.0`:

```text
zxpkg: packed dist/zx-hello-multi-0.1.0.zp (checksum 55a1d318db6e795b20264c72a70852c3522fe047a55f3f1d91e0d7c5f668ae77)
zxpkg: packed dist/zx-hello-multi-repro.zp (checksum 55a1d318db6e795b20264c72a70852c3522fe047a55f3f1d91e0d7c5f668ae77)
PASS zp 2619 B  dist/zx-hello-multi-0.1.0.zp
```

### 2.3 Out-of-Package Test & Dual Consumption

```zynx
// no-compile: requires packing zx-hello-multi.zp first
import "std/io/console";
import "zx-hello-multi" as hm;

fn main() => int {
    println(hm::tag());
    hm::greet("World");
    hm::greet("");
    printf("len(World)={}, len(\"\")={}\n", hm::expectedLen("World"), hm::expectedLen(""));
    return 0;
}
```

- **Option A (`zxpkg import`)**:

```text
zxpkg import dist/zx-hello-multi-0.1.0.zp --dir consumer --sha256 55a1d318db6e795b20264c72a70852c3522fe047a55f3f1d91e0d7c5f668ae77
zxpkg verify --dir consumer && zxpkg list --dir consumer
# Output: zx-hello-multi 0.1.0 local deps/zx-hello-multi ok
```

- **Option B (`zynxc -L` in-memory `ZXA1`)**: copy to `libs/zx-hello-multi.zp` and run `zynxc build --std-dir <std> -L libs tests/zx-hello-multi/main.zx -o consumer/test_hm && ./consumer/test_hm`, matching `expected.out`:

```text
zx-hello-multi/0.1.0
[zx-hello-multi] Hello, World!
[zx-hello-multi] Hello, Zynx!
len(World)=30, len("")=29
```

## 3. Full `zxpkg` Command Reference

| Command | Usage | Purpose |
| --- | --- | --- |
| `pack` | `zxpkg pack [<entry.zx>] [--dir <dir>] [-o <out.zp>] [-L <dir>...] [-O0\|-O1\|-O2\|-O3] [--with-source] [--recovery <1..10>] [--zynxc <bin>] [--std-dir <dir>] [--lock <file>]` | Pack single- or multi-module lib into 8-section precompiled `ZPX1` `.zp` (default `-O2`, `--recovery 5`) |
| `install` / `import` | `zxpkg install <file.zp> [--project\|--user\|--global\|--scope <s>] [--dir <dir>] [--sha256 <hex>] [--auto-repair] [--no-deps-check]` | Verify SHA-256 and `ZXD1`/SemVer 2.0 deps (rolls back if a required dep is missing; optional `@dep`/`@bind` warn only), install into scope, update `zynx.zm`/`zynx.lock` |
| `uninstall` | `zxpkg uninstall <name> [--project\|--user\|--global\|--scope <s>] [--dir <dir>]` | Remove package from the selected scope (warns if other packages depend on it) |
| `deps` | `zxpkg deps [<name\|file.zp>] [--project\|--user\|--global\|--all\|--scope <s>] [--dir <dir>] [--lock <file>] [--tree] [--optimize] [--json] [--include-std] [--no-system-pkgs] [--strict] [--check]` | Analyze dependency graph completeness, cycles/conflicts, and minimal-import hints (falls back to `ZXB1`/`ZXA1`) |
| `inspect` | `zxpkg inspect <file.zp>` | Inspect `ZPX1` metadata, `ZXI1` public interface, and `ZXD1` deps |
| `repair` | `zxpkg repair <damaged.zp> [-o <out.zp>]` | Recover damaged `.zp` archives using `RS-GF256` `ZPE1` records |
| `verify` | `zxpkg verify [--project\|--user\|--global\|--all\|--scope <s>] [--dir <dir>] [--lock <file>] [--no-deps-check] [--strict]` | Verify installed packages, dependency completeness, and lockfiles (`lock_version = 2` or legacy) |
| `list` | `zxpkg list [--project\|--user\|--global\|--all\|--scope <s>] [--dir <dir>] [--lock <file>]` | List installed packages and scopes |
| `init` | `zxpkg init <name> [--dir <dir>]` | Scaffold project files |
| `build` | `zxpkg build [--dir <dir>] [--zynxc <bin>] [--std-dir <dir>]` | Incremental cached build + lock update |
| `lock` | `zxpkg lock [--dir <dir>] [--lock <file>]` | Update legacy dep SHA-256 lock entries |

## 4. `zynxc -L` and `zxtest --verify-binfmt` Details

- **`zynxc -L <dir>`**: resolves `<spec>.zp` (drop version suffix, e.g. `libs/zx-ui.zp`); parses `ZXA1` relative imports in memory with zero unpacking; alias hyphenated names (`import "zx-ui" as zx_ui;`); qualify colliding types (`zx_matrix::Matrix`, `zx_matrix::Complex`).
- **`zxtest --verify-binfmt`** (pure Zynx, zero Python): `zxtest --verify-binfmt [-q] [--allow-no-gnu-stack] [--allow-no-aslr] <file>...`

## 5. `Zynx-Packages` Automation (`scripts/build.*` & `scripts/verify.*`)

[`Zynx-Projects/Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages) scripts locate `zxpkg` and `zynxc` in priority order: `-BinDir` / `--bin-dir` → `ZYNX_BIN_DIR` → `.toolchain/` (requires both tools) → `<ZynxHome>/target/bootstrap-native` (`-ZynxHome` / `--zynx-home` / `ZYNX_HOME`).

```powershell
# PowerShell (on Bash use: bash scripts/build.sh [--package zx-ui] and bash scripts/verify.sh)
pwsh -NoProfile -File scripts/build.ps1 [-Package zx-ui]
pwsh -NoProfile -File scripts/verify.ps1
```

- **`build.{ps1,sh}`**: validates `manifest.zm` (`name` matches folder and starts with `zx-`, `kind = "lib"`, non-empty `exports`), runs `zynxc build --lib=zp` pre-checks, packs `dist/<name>-<version>.zp`, and writes `dist/SHA256SUMS`.
- **`verify.{ps1,sh}`**: checks `SHA256SUMS`, `ZPX1`/`ZXA1` & `CHECKSUMS`, double-pack determinism, `zxpkg import`/`verify`/`list`, cross-target builds (`windows-x64` / `linux-x64` / `macos-arm64`), optional `verify_binfmt.py`, and host `tests/<pkg>/expected.out` (`\r\n` → `\n`). Companions `validate_version.py` and `generate_index.py` maintain `VERSION` and `index.json`.

## 6. Windows `.toolchain\` Integrity-Label Troubleshooting

On Windows, binaries built in a restricted sandbox or downloaded via a browser may carry `Mandatory Label\Low Mandatory Level` (visible with `icacls`), failing to write into medium-integrity folders (exit code `3`: `error: failed to write ...`). Run `Unblock-File <archive.zip>` before extracting portable releases, or place clean copies of `zynxc.exe` and `zxpkg.exe` together in **`.toolchain\`** so [`Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages) scripts pick them up automatically.

## Next Steps

- All 14 official packages → [Overview](index.md) · Minimal single-file tutorial → [`zx-example`](zx-example/index.md) · 7-tool pipeline → [02 Workflow for All 7 Pure-Zynx Tools](../guides/02-toolchain-workflow.md)
