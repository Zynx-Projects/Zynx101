# Chapter 0: 3-Minute Quick Start

New to Zynx? Just do these **3 steps** first—skip compiler internals, checksums, and release notes for now.

> **Reading guide**: Later chapters tag each section as `Core`, `Deep Dive`, or `Optional`. On your first pass, read only the `Core` sections to reach a working program quickly.

---

## Step 1: Install the Compiler `Core` { #step-1-install }

1. Open [Zynx Releases](https://github.com/Zynx-Projects/Zynx/releases) and grab either a **native installer** (recommended; sets up `PATH` automatically) or a **portable archive**:
    - **Windows x64**: `zynx-<ver>-windows-x64-setup.exe` (or portable `zynx-<ver>-windows-x64.zip`)
    - **Linux x64**: `zynx_<pkg_ver>_amd64.deb` / `zynx-<pkg_ver>-1.x86_64.rpm` (or portable `zynx-<ver>-linux-x64.tar.gz`)
    - **macOS Apple Silicon**: `zynx-<ver>-macos-arm64.pkg` (or portable `zynx-<ver>-macos-arm64.tar.gz`)
2. If using a **portable archive**, keep the extracted **`std/` folder next to `zynxc`** and add that folder to your `PATH`. On macOS, if Gatekeeper blocks the unsigned `.pkg`, right-click → Open or run `xattr -d com.apple.quarantine zynx-<ver>-macos-arm64.pkg`.
3. Open a new terminal and run:

```text
zynxc --version
```

If it prints `zynxc 0.5.x`, you're ready!

---

## Step 2: Run Hello World `Core` { #step-2-hello }

Create a UTF-8 plain text file named `hello.zx` with these 6 lines:

```zynx
import "std/console";

fn main() => int {
    println("Hello, Zynx!");
    return 0;
}
```

From the folder containing `hello.zx`, run:

```text
zynxc run hello.zx
```

Expected output:

```text
Hello, Zynx!
```

---

## Step 3: Change One Line and Run Again `Core` { #step-3-edit }

Edit line 4 to use your name—e.g. `println("Hello, Alex!");`—save, and run `zynxc run hello.zx` again.

Expected output:

```text
Hello, Alex!
```

Done—you just compiled and ran your first native Zynx binary!

---

<details>
<summary>Stuck? Open troubleshooting (version notice, SHA-256, <code>PATH</code> / <code>std/</code> errors, source bootstrap)</summary>

- **`zynxc` not found**: The extracted folder is not in `PATH`, or you need to reopen your terminal. As a shortcut, run it with its full path (e.g. `C:\tools\zynx\zynxc.exe run hello.zx` on Windows, or `./zynxc run hello.zx` on macOS/Linux).
- **`E0107` / cannot find `std/console`**: Keep `std/` next to `zynxc`; if you moved it, pass `--std-dir <path>` or set `ZYNX_STD_DIR`.
- **`unknown command 'hello'`**: Always include the `.zx` extension (`zynxc run hello.zx`).
- **SHA-256 verification (optional but recommended)**: Download `SHA256SUMS.txt` from the same release page, then run `Get-FileHash <archive> -Algorithm SHA256` on Windows or `sha256sum -c SHA256SUMS.txt` (`shasum -a 256`) on Linux/macOS.
- **Version notice**: This tutorial is aligned with **Zynx `v0.5.0`** (see the version matrix on the home page; if both a `.deb`/`.rpm`/`.pkg` install and a portable directory exist on `PATH`, the earlier entry takes precedence).
- **Bootstrapping from source (contributors only)**: `bootstrap/stage0/` binaries are gitignored. Download `stage0-zynxc-<target>` from Releases into `bootstrap/stage0/`, or pass `--stage0 <path>` / `ZYNX_STAGE0`.

</details>

---

## Where to Go Next { #next-steps }

- **8-Lesson Fast Track (recommended for newcomers)**: Jump to [Chapter 2: Values, Types and Expressions](02-values-types-and-expressions.md) (read `Core` sections only).
- **Full Deep Dive**: Proceed sequentially from [Chapter 1: First Program and Execution Model](01-first-program.md).
- **Unfamiliar term?**: Check the plain-language [Glossary](glossary.md).
---

## Preview Notice (`v0.6.0-beta.1` + `main` preview) { #v06-preview }

> This page tracks the `v0.6.0-beta.1` preview toolchain. Default installs ship 6 core tools (omitting `zxpkg`). Visit the **Official Packages** tab for standalone `.zp` packages (`zx-crypto`/`zx-matrix`/`zx-http`/`zx-example`), or switch to **Stable** for `v0.5.0`.
