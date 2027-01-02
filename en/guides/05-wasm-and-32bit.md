# 05 WASM & 32-Bit Targets

Build `wasm32-browser` / `wasm32-wasi` modules, host the browser Playground, and see where the four 32-bit native targets actually stand today plus `E0412`–`E0416` diagnostics (about 10 min). Prereq: [02 Workflow for All 7 Pure-Zynx Tools](02-toolchain-workflow.md).

## 1. Two WebAssembly Targets

Zynx emits `.wasm` modules directly from `compiler_zx/` with no LLVM, Emscripten, or Binaryen (automatically loading `std/sys/wasm_rt`):

| Target | Aliases | Host Import ABI | Typical Use |
| --- | --- | --- | --- |
| `wasm32-browser` | `wasm32`, `wasm` | `zynx_env_v1` | Browser Playground and embedded web sandboxes |
| `wasm32-wasi` | `wasi` | `wasi_snapshot_preview1` | Node.js, Wasmtime, and CLI WASI hosts |

```text
# Browser module (~1.8 KiB for Hello World)
zynxc build --target wasm32-browser src/main.zx -o app.wasm

# WASI module
zynxc build --target wasm32-wasi src/main.zx -o app_wasi.wasm

# Run directly through Node.js (auto-detects browser vs WASI imports)
zynxc run --target wasm32-browser src/main.zx

# Compile the self-hosted compiler itself to zynxc.wasm
zynxc build --target wasm32-browser --wasm-stack-size 16777216 --wasm-initial-memory 512 -O2 compiler_zx/main.zx -o zynxc.wasm
```

### 1.1 WASM Memory & Reactor Flags

| Flag | Purpose |
| --- | --- |
| `--wasm-stack-size <bytes>` | Shadow stack size (self-hosted `zynxc.wasm` uses `16777216`) |
| `--wasm-initial-memory <pages>` | Initial linear memory in 64 KiB pages |
| `--wasm-max-memory <pages>` | Maximum linear memory in pages (up to 65536 / 4 GiB) |
| `--wasm-reactor` | Omit `exit` after `_start` for repeated host calls into exports |

### 1.2 Hosting the Browser Playground

Zynx101 ships a zero-backend [Online Playground](../../playground/index.html) (`playground/`):
- Runnable code blocks in the docs show compact icons beside the top-right copy button: `▶` compiles and runs inline (output renders in a separate card below), `■` stops, `×` hides output, and `↗` opens the snippet in the Playground;
- Dedicated Web Worker execution with **Stop** and a default **10 s compile+run timeout** (`worker.terminate()`, overridable via `?timeout=<sec>`; initial `zynxc.wasm` download gets its own separate 90 s load timeout so slow connections do not trigger false run timeouts);
- Main-thread caching of `WebAssembly.Module` and `std-bundle.json`, surviving Worker termination without re-downloading or recompiling;
- URL sharing via `#code=<base64url>` or compressed `#code=z:<deflate-raw>`, `?embed=1`, and `?autorun=1`;
- Serve `.wasm` with `Content-Type: application/wasm` and gzip/brotli compression.

### 1.3 WASM Capability Boundaries

- **Supported**: core syntax, structs/enums/generics/closures, class inheritance/vtables/`is` RTTI, `Option`/`Result`/`try` (including `fn main() => Result<int, E>`), `defer`/RAII/`Arena::registerDrop`, `std/math/math` (`checked*`/`divCeil`/`divFloor`), console & `stdin`, and virtual in-memory filesystem.
- **Rejected at compile time**: inline `@asm` (`E0251`), `goto`/labels (`E0412`), `--zir` / `-g` / `--emit=obj` / `--lib=static|dynamic` (`E0412`), and native sockets/OS threads/`dl_open`/`run_cmd` (`E0401`; guard with `os_id() != OS_WASM`).

## 2. Four Pure 32-Bit Native Targets (`g_ptr_size = 4`)

`v0.7.x` provides four 32-bit backends that keep `int`/`i64`/`u64`/`float`/`f64` 64-bit, keep `str` (16B), `[]T` (24B), and `any` (24B) field offsets unchanged, and add `@asm("x86"|"arm")`:

| Target | Format | Verification Status |
| --- | --- | --- |
| `windows-x86` | PE32 (`0x014C`) | Self-host fixed point, `@asm("x86")`, `zxdb` breakpoints, and pipe capture ran live on WOW64 |
| `linux-x86` | Static ELF32 (`EM_386`) | `clone`/`futex` threads and slab spinlock ran live; `@asm("x86")` cross-build passed structural checks pending a Linux run |
| `linux-arm` | Static ELF32 (`EM_ARM` EABI5 hard-float) | Expanded with `clone`/`futex` threads, `run_capture`, `ffi`/`dl`, OOP RTTI, `Result` `main`, `try`/`defer`, and 64-bit float casts; runtime and A32 `@asm("arm")` passed structural & `-g` DWARF checks pending ARMv7 hardware/QEMU |
| `windows-arm` | Thumb-2 PE32 (`0x01C4`) | Structural, reloc, T32 `@asm("arm")`, and `-g` DWARF checks pass (selected OS hooks still stubbed) |

```text
zynxc build --target windows-x86 -O2 src/main.zx -o app32.exe
zynxc build --target linux-x86 -O2 src/main.zx -o app32_linux
zynxc build --target linux-arm -O2 src/main.zx -o app_armv7
zynxc build --target windows-arm -O2 src/main.zx -o app_woa.exe
```

## 3. WASM & 32-Bit Diagnostics (`E0412`–`E0416`)

| Code | Meaning | Fix |
| --- | --- | --- |
| `E0412` | Unsupported construct or flag on target (e.g. `goto`, `--zir`, `-g` on WASM) | Remove the flag or switch to a native 64-bit target |
| `E0413` | `@extern("wasm")` / `@export("wasm")` uses an unmappable type | Use scalar or pointer parameters/returns |
| `E0414` | Duplicate WASM import/export name or empty module name | Give each import/export a unique non-empty name |
| `E0415` | Invalid WASM memory setting (stack > initial or > 4 GiB) | Raise `--wasm-initial-memory`/`--wasm-max-memory` or lower stack |
| `E0416` | Static data or object exceeds 32-bit address space (4 GiB) | Reduce static data or compile for a 64-bit target |
