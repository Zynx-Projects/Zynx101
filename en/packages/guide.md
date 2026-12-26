# Offline `.zp` Packaging & Usage Guide

[Overview](index.md) | [中文](../../zh-CN/packages/guide.md)

Official packages use **offline, deterministic `.zp` library packages** (`kind = "lib"`), allowing pure-source sharing across Windows x64, Linux x64, and macOS ARM64 with no central package server required.

## Cross-Platform `.zp` Format (`ZPX1` + `ZXA1`)

- Outer **`ZPX1`** header: `target_id = 0` (platform-independent source package), with `interface_sha256`, `payload_sha256`, and `comp_ver` (outer SHA-256 differs across minor `zxpkg` versions).
- Embedded **`ZXA1` v1** archive: contains only `manifest.zm`, `src/lib.zx`, and `CHECKSUMS` (`/` paths, `mode = 0o644`, `mtime = 0`, LF line endings, lexicographical order)—never `.obj`/`.o`/`.lib`/`.a`/`.dll`/`.so`/`.dylib`/`.exe`.
- Keep each package self-contained as `manifest.zm` + `src/lib.zx` with no lexicographically earlier `.zm` or test `.zx` files inside the package dir so both `zynxc -L` and `zxpkg import` work reliably.

## Pack, Import & Verify Commands

```powershell
# Pack a library package and record SHA-256
zxpkg pack --dir packages/zx-example -o dist/zx-example-0.1.0.zp --zynxc <zynxc> --std-dir <std>

# Import, verify, and list in a consumer project
zxpkg import dist/zx-example-0.1.0.zp --dir <project> --sha256 <sha256>
zxpkg verify --dir <project>
zxpkg list --dir <project>
```

When loading directly via `zynxc -L <dir>`, the compiler searches for `<spec>.zp` (so name it `zx-example.zp`). Alias package names containing `-` with `import "zx-example" as zx_example;`.

## Official Repo Scripts & Windows Note

The official package repo provides `scripts/build.{ps1,sh}` and `scripts/verify.{ps1,sh}` to validate manifests, emit `dist/*.zp` + `SHA256SUMS`, verify deterministic rebuilds, run `zxpkg import/verify/list`, compile consumers for all 3 targets, run `verify_binfmt.py`, and check host test outputs:

```powershell
pwsh -NoProfile -File scripts/build.ps1
pwsh -NoProfile -File scripts/verify.ps1
```

> **Windows sandbox / integrity-label tip**: if `zynxc.exe` / `zxpkg.exe` under `Zynx\target\bootstrap-native\` carry `Mandatory Label\Low Mandatory Level`, writing into a Medium-integrity package directory fails with `ERROR_ACCESS_DENIED (5)` (`failed to write package`). Copy the binaries into `.toolchain\` inside the package repo or pass `-BinDir` / `$env:ZYNX_BIN_DIR`; `build.ps1` and `verify.ps1` prefer `.toolchain\` automatically.

- `zxpkg` is currently omitted from default end-user installers and built from the source tree; see [Chapter 18](../18-modules-manifests-and-packages.md) for module resolution and `zynx.lock` (`lock_version = 2`).
