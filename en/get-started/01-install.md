# 01 Install Zynx `v0.6.0` (All 7 Shipped Tools)

> **In one sentence**: One install gives you the compiler, test runner, formatter, doc tool, debugger, profiler, and offline package tool — with zero LLVM, GCC, Rust, or Python dependencies. · **Time**: 5 min

## 1. Pick an Installer or Portable Archive

Go to [Zynx Releases (`v0.6.0`)](https://github.com/Zynx-Projects/Zynx/releases/tag/v0.6.0) and download either a **native installer** (recommended, configures `PATH`) or a **portable archive**:

| Platform | Native Installer (Recommended) | Portable Archive |
| --- | --- | --- |
| **Windows x64** | `zynx-0.6.0-windows-x64-setup.exe` (NSIS, per-user or all-users; optional `ZYNX_STD_DIR`) | `zynx-0.6.0-windows-x64.zip` |
| **macOS ARM64** | `zynx-0.6.0-macos-arm64.pkg` (`/usr/local/lib/zynx`, wrappers in `/usr/local/bin`) | `zynx-0.6.0-macos-arm64.tar.gz` |
| **Linux x64 (Debian/Ubuntu)** | `zynx_0.6.0_amd64.deb` (`/usr/lib/zynx`, wrappers in `/usr/bin`) | `zynx-0.6.0-linux-x64.tar.gz` |
| **Linux x64 (Fedora/RHEL)** | `zynx-0.6.0-1.x86_64.rpm` (same layout as `.deb`) | `zynx-0.6.0-linux-x64.tar.gz` |

**Portable archives**: keep the **`std/` directory beside `zynxc`** and add that folder to `PATH`. If you relocate `std/`, pass `--std-dir <dir>` or set `ZYNX_STD_DIR`.

**macOS Gatekeeper**: if the unsigned `.pkg` is blocked, right-click → Open, or clear quarantine first:

```bash
xattr -d com.apple.quarantine zynx-0.6.0-macos-arm64.pkg
sudo installer -pkg zynx-0.6.0-macos-arm64.pkg -target /
```

## 2. Verify All 7 Shipped Tools

Open a fresh terminal and run:

```text
zynxc --version
zxpkg --version
```

Expected output:

```text
zynxc 0.6.0
zxpkg 0.6.0
```

`v0.6.0` ships all **7 pure-Zynx tools** by default:

| Tool | Purpose |
| --- | --- |
| `zynxc` | Native compiler, runner, and lex/parse inspector (3-target cross-compiler) |
| `zxtest` | Test runner (doctests, `--opt`, pure-Zynx `--binfmt-verify`) |
| `zxfmt` | Lossless CST formatter (multi-path, `-r`, verbatim `@asm`) |
| `zxdoc` | API doc extractor and `// TODO(tag)` marker checker |
| `zxdb` | Standalone DWARF v4 debugger and DAP server |
| `zxprof` | `ZPROF1` trace analyzer (`summary`, `flamegraph`, `chrome`) |
| `zxpkg` | Offline deterministic local `.zp` library packager (`pack` / `import` / `verify` / `list`; no network) |

<details>
<summary>Deeper: SHA-256 verification, <code>PATH</code> order, and source bootstrapping</summary>

- **Verify checksums (recommended)** against `SHA256SUMS.txt` on the release page:
  - Windows: `Get-FileHash <installer-or-zip> -Algorithm SHA256`
  - Linux / macOS: `sha256sum -c SHA256SUMS.txt` (or `shasum -a 256`)
- **`PATH` precedence**: if both a portable directory and a `.deb`/`.rpm`/`.pkg` install are on `PATH`, the earlier entry wins.
- **Common install errors**:
  - `command not found`: the folder containing `zynxc` is not on `PATH` (or restart your shell).
  - `error[E0107]: module 'std/io/console' not found`: `std/` was separated from `zynxc`; place it beside `zynxc` or set `ZYNX_STD_DIR`.
- **Bootstrapping from source (compiler contributors only)**: cold checkouts omit `bootstrap/stage0/` binaries. Download `stage0-zynxc-<target>` from Releases into `bootstrap/stage0/` (or pass `--stage0 <path>` / `ZYNX_STAGE0`) and run `scripts/bootstrap_selfhosted.{ps1,sh}` for the 3-stage fixed-point build.

</details>

## Next Step

- Ready → [02 Hello World & Execution Model](02-hello-world.md)
