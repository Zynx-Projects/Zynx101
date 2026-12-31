# 01 Install Zynx `v0.8.0-alpha.1` (All 7 Shipped Tools)

> **In one sentence**: One install gives you the compiler, test runner, formatter, doc tool, debugger, profiler, and offline package tool — with zero LLVM, GCC, Rust, or Python dependencies. · **Time**: 5 min

## 1. Pick an Installer or Portable Archive

Go to [Zynx Releases](https://github.com/Zynx-Projects/Zynx/releases) and download either a **native installer** (recommended, configures `PATH`) or a **portable archive** (shown below for the current `0.8.0-alpha.1` baseline; filenames track the release version):

| Platform | Native Installer (Recommended) | Portable Archive |
| --- | --- | --- |
| **Windows x64** | `zynx-0.8.0-alpha.1-windows-x64-setup.exe` (NSIS, per-user or all-users; optional `ZYNX_STD_DIR`) | `zynx-0.8.0-alpha.1-windows-x64.zip` |
| **macOS ARM64** | `zynx-0.8.0-alpha.1-macos-arm64.pkg` (`/usr/local/lib/zynx`, wrappers in `/usr/local/bin`) | `zynx-0.8.0-alpha.1-macos-arm64.tar.gz` |
| **Linux x64 (Debian/Ubuntu)** | `zynx_0.8.0-alpha.1_amd64.deb` (`/usr/lib/zynx`, wrappers in `/usr/bin`) | `zynx-0.8.0-alpha.1-linux-x64.tar.gz` |
| **Linux x64 (Fedora/RHEL)** | `zynx-0.8.0-alpha.1-1.x86_64.rpm` (same layout as `.deb`) | `zynx-0.8.0-alpha.1-linux-x64.tar.gz` |

> Want to try Zynx before installing? Open the [Online Playground](../../playground/index.html) to compile and run `zynxc.wasm` directly in your browser. The compiler also cross-compiles to `linux-arm64`, `wasm32-browser`/`wasm32-wasi`, and 4 pure 32-bit targets (see [05 WASM & 32-Bit Targets](../guides/05-wasm-and-32bit.md)).

**Portable archives**: keep the **`std/` directory beside `zynxc`** and add that folder to `PATH`. If you relocate `std/`, pass `--std-dir <dir>` or set `ZYNX_STD_DIR`.

**macOS Gatekeeper**: if the unsigned `.pkg` is blocked, right-click → Open, or clear quarantine first:

```bash
xattr -d com.apple.quarantine zynx-0.8.0-alpha.1-macos-arm64.pkg
sudo installer -pkg zynx-0.8.0-alpha.1-macos-arm64.pkg -target /
```

## 2. Verify All 7 Shipped Tools

Open a fresh terminal and run:

```text
zynxc --version
zxpkg --version
```

Expected output:

```text
zynxc 0.8.0-alpha.1
zxpkg 0.8.0-alpha.1
```

`v0.8.0-alpha.1` ships all **7 pure-Zynx tools** by default:

| Tool | Purpose |
| --- | --- |
| `zynxc` | Native/WASM compiler, runner, lex/parse inspector, and `explain <code>` (10 targets) |
| `zxtest` | Test runner (doctests, `--opt`, `--binfmt-verify`, `--wasm`) |
| `zxfmt` | Lossless CST formatter (multi-path, `-r`, verbatim `@asm`) |
| `zxdoc` | API doc extractor and `// TODO(tag)` marker checker |
| `zxdb` | Standalone DWARF v4 debugger and DAP server |
| `zxprof` | `ZPROF1` trace analyzer (`summary`, `flamegraph`, `chrome`) |
| `zxpkg` | Offline deterministic local `.zp` packager (`pack`/`install`/`import`/`uninstall`/`inspect`/`repair`/`verify`/`list`; no network) |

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
