# Offline `.zp` Packaging & Usage Guide

> **In one sentence**: Pack, verify, import, and load deterministic `.zp` (`ZPX1` + `ZXA1` v1) single- and multi-file library packages with **`zxpkg` — shipped as one of all 7 tools in `Zynx v0.6.0`**. · **Requires**: `Zynx >= 0.6.0` (stable)

In `v0.6.0`, **`zxpkg` ships by default alongside all 7 tools** (`zynxc`, `zxtest`, `zxfmt`, `zxdoc`, `zxdb`, `zxprof`, `zxpkg`). It is an **offline, deterministic, `lib`-only** local `.zp` library packager with zero network features and no central registry required.

## 1. `.zp` Format: `ZPX1` + `ZXA1` v1

Each platform-independent library package wraps a `ZXA1` v1 source archive inside a `ZPX1` envelope:

| Layer | Fields & Guarantees |
| --- | --- |
| **Outer `ZPX1`** | Magic `"ZPX1"`, ABI version `1`, **`target_id = 0` (platform-independent lib)**, package name, `comp_ver` (e.g. `zynxc-0.6.0`), **`interface_sha256`** (covers ABI/`target_id`/entry source), and **`payload_sha256`** (covers source + archive) |
| **Inner `ZXA1` v1** | Magic `"ZXA1"`, format version `1`, lexicographically sorted entries (`/` separators, `mode = 0o644`, `mtime = 0`, LF line endings), containing pure source, `manifest.zm`, and `CHECKSUMS` |
| **Security rules** | **No binary artifacts** (`.obj`/`.o`/`.lib`/`.a`/`.dll`/`.so`/`.dylib`/`.exe`); loader and importer reject Zip-Slip path traversal, symlinks, duplicate paths, and trailing bytes |

> Because `ZPX1` records `comp_ver`, different `zxpkg` minor versions produce different outer SHA-256 values, while the same toolchain version emits byte-identical `.zp` files on Windows, Linux, and macOS.

## 2. Package Layout and `manifest.zm` (Single- & Multi-File)

Simple packages (like `zx-example`) and **multi-module packages (like `zx-ui`)** share the same manifest format:

```toml
name = "zx-ui"
version = "0.1.0"
kind = "lib"
exports = ["src/lib.zx"]

[dependencies]
```

Conventions:
- Place packages under `packages/zx-<name>/` matching `name`;
- `kind` currently supports `"lib"` only;
- `exports = ["src/lib.zx"]` sets the default entry point. Resolution order is `manifest.zm` `exports[0]` → `src/lib.zx` → first `.zx` entry, so **never place test `.zx` files sorting before `src/` inside a package directory** (keep tests under `tests/<pkg>/main.zx`);
- `std/*` modules are implicit toolchain dependencies and are **not** bundled inside `.zp`.

## 3. `zxpkg` Command Reference

```text
# 1. Pack a single- or multi-file library directory into a deterministic .zp
zxpkg pack --dir packages/zx-ui -o dist/zx-ui-0.1.0.zp

# 2. Verify SHA-256 and import (atomic extract to deps/<name>/ + lock update)
zxpkg import dist/zx-ui-0.1.0.zp --dir my_app --sha256 <64-hex-sha256>

# 3. Verify consistency across deps/, zynx.zm, and TOML zynx.lock (lock_version = 2)
zxpkg verify --dir my_app

# 4. List imported local library packages
zxpkg list --dir my_app

# Additional local project / legacy lock helpers
zxpkg init my_app --dir .
zxpkg build --dir my_app --zynxc zynxc --std-dir std
zxpkg lock --dir my_app
```

## 4. Direct In-Memory Loading with `zynxc -L`

To skip unpacking with `zxpkg import` and load directly from `libs/`:

1. Rename the archive to **`<spec>.zp`** (e.g. copy `zx-ui-0.1.0.zp` to `libs/zx-ui.zp`);
2. For multi-module `ZXA1` packages like `zx-ui`, `zynxc` resolves relative imports (such as `import "./core";`) directly in memory with zero unpacking;
3. Alias hyphenated names on import: `import "zx-ui" as zx_ui;`;
4. Qualify types when disambiguating: `zx_matrix::Matrix`, `zx_matrix::Complex`.

```text
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

## 5. Verifying `.zp` & Windows Integrity-Label Tip

### Verify with Pure-Zynx `zxtest`

```text
zxtest --verify-binfmt dist/zx-ui-0.1.0.zp
```

Checks both `ZPX1` SHA-256 hashes, `ZXA1` headers, safe entry paths, and `CHECKSUMS` with zero Python dependency.

### Windows `.toolchain\` Integrity-Label Tip

On Windows, binaries built in a restricted sandbox or downloaded from a browser may carry `Mandatory Label\Low Mandatory Level` (visible via `icacls`). A low-integrity process cannot write `.exe` or `.zp` files into a medium-integrity directory, causing exit code `3` (`error: failed to write ...`).

[`Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages) scripts (`scripts/build.ps1` / `scripts/verify.ps1`) check a local **`.toolchain\`** directory before `<ZynxHome>/target/bootstrap-native` (lookup order: `-BinDir` → `ZYNX_BIN_DIR` → `.toolchain\` → `<ZynxHome>/target/bootstrap-native`). Run `Unblock-File` on downloaded portable archives, or place clean copies of `zynxc.exe` and `zxpkg.exe` in `.toolchain\` to avoid exit-3 write errors.

## Next Step

- Return to all 5 official packages → [Official Packages Overview](index.md)
- Review the full 7-tool workflow → [02 Workflow for All 7 Pure-Zynx Tools](../guides/02-toolchain-workflow.md)
