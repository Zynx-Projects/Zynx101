# Chapter 20: C ABI, Link Outputs and `std/ffi` Dynamic Loading

## 1. Learning Objectives and Prerequisites `Core` { #goals }

- **Prerequisites**: [Chapter 19](19-os-fs-dir-process-and-time.md).
- **Goals**:
  1. Use `@extern("c")`, `@export("c") pub`, and `--emit-header <path.h>`.
  2. Emit objects and libraries via `--emit=obj`, `--lib=static`, `--lib=dynamic` (`shared`), `-L`, `-l`, and `link "lib";`.
  3. Load shared libraries dynamically at runtime with `std/ffi`.
  4. Know the platform ABI matrix—especially static ELF64 on Linux.

---

## 2. Core Model: Two Interop Paths `Deep Dive` { #core-model }

```mermaid
flowchart LR
    Z["Zynx code"] --> P1["Path A: Link-time C ABI"]
    Z --> P2["Path B: Runtime std/ffi"]
    P1 --> P1a["@extern('c') / @export('c') pub"]
    P1 --> P1b["--emit=obj / --lib=static / --lib=dynamic / --emit-header"]
    P2 --> P2a["Win64: LoadLibraryW / GetProcAddress"]
    P2 --> P2b["macOS ARM64: libSystem dlopen / dlsym"]
    P2 --> P2c["Linux static ELF64: dl_open returns null"]
```

---

## 3. Progressive Hands-On `Core` { #hands-on }

### Example 1: `@export("c") pub` and `@repr(C)`

```zynx
// no-compile: library mode example (`zynxc build --lib=static --emit-header mylib.h`)
@repr(C)
pub struct Vec2C {
    f64 x;
    f64 y;
}

@export("c") pub fn zynxAdd(i32 a, i32 b) => i32 {
    return a + b;
}

@export("c") pub fn zynxScale(f64 v, f64 k) => f64 {
    return v * k;
}
```

### Example 2: Inline and Top-Level `link` Declarations

```zynx
// no-compile: requires external math library symbol at link time
@extern("c") link "m" fn cos(f64 x) => f64;
```

```zynx
// no-compile: top-level link declaration
link "m";
@extern("c") fn sin(f64 x) => f64;
```

### Example 3: `std/ffi` Constants and Dynamic Loader

```zynx
import "std/console";
import "std/ffi";

fn addFromC(int a, int b) => int => a + b;

fn main() => int {
    printf("C sizes: int={} size_t={} char={}\n",
           C_INT_SIZE, C_SIZE_T_BYTES, C_CHAR_SIZE);

    *u8 h = openLib("nonexistent_lib_check.dll");
    printf("missing_lib_is_null={}\n", h == null);
    return 0;
}
```

Runtime note: Dynamic loading returns non-null only on Windows/macOS when the target shared library exists; on Linux static ELF64 `openLib` returns `null`.

On Windows x64:
```zynx
// no-compile: Windows x64 example calling kernel32.dll
import "std/console";
import "std/ffi";

fn main() => int {
    *u8 k32 = openLib("kernel32.dll");
    if k32 != null {
        *u8 getPid = loadSym(k32, "GetCurrentProcessId");
        if getPid != null {
            printf("pid={}\n", ffiCall0(getPid));
        }
        closeLib(k32);
    }
    return 0;
}
```

### Example 2: `openLibResult()` and `lastDlError()` (`0.5.0`)

`0.5.0` adds `Result<*u8, str>` wrappers (`openLibResult` / `loadSymResult`) and `dl_error()` / `lastDlError()` so dynamic-load failures report concrete OS reasons (**note**: `dl_error()` is a process-global static slot and is **not thread-safe**):

```zynx
import "std/console";
import "std/ffi";
import "std/result";

fn main() => int {
    match openLibResult("nonexistent_zynx_demo_lib.dll") {
        Ok(h) => {
            closeLib(h);
            printf("unexpected ok\n");
        },
        Err(msg) => printf("open failed (non-empty={})\n", msg.len > 0),
    }
    return 0;
}
```

Expected output:

```text
open failed (non-empty=true)
```

---

## 4. Platform ABI Matrix & Honest Boundaries `Deep Dive` { #under-the-hood }

| Platform | `ffi_call6` Convention | `dl_open` Backend | Executable Format |
| --- | --- | --- | --- |
| **Windows x64** | Win64 (`RCX, RDX, R8, R9, stack`) | `LoadLibraryW` / `GetProcAddress` | PE32+ (`kernel32.dll` IAT only) |
| **macOS ARM64** | AAPCS64 (`X0..X5`) | `libSystem` `dlopen` / `dlsym` | Mach-O (ad-hoc signed) |
| **Linux x64** | SysV (`RDI, RSI, RDX, RCX, R8, R9`) | **Returns `null` (static ELF64)** | Static ELF64 (no dynamic linker) |

- Generics, variadics, `any`, and capturing `Fn` closures are rejected by `@extern("c")` / `@export("c")` (`E0216` / `E0225`).
- All structs currently pass/return via memory slots / hidden `sret` pointers rather than small-struct register packing—prefer passing scalars or `*Struct` across C boundaries.
- No COMDAT/weak-symbol deduplication (`E0410` on duplicate strong symbols).

---

## 5. Error Codes & Cheat Sheet `Core` { #errors-and-cheat-sheet }

| Code | Meaning |
| --- | --- |
| `E0216` / `E0225` | Unsupported ABI or non-FFI-safe signature |
| `E0400` / `E0401` / `E0410` | Invalid object / unresolved symbol / duplicate strong symbol |

### Exercises
1. **Starter**: Compare `C_INT_SIZE`/`C_SIZE_T_BYTES` against `sizeof(i32)`/`sizeof(u64)`.
2. **Intermediate**: Emit `--emit=obj --emit-header fib.h` for an exported `@export("c") pub fn fib(i32 n) => i32`.
3. **Challenge**: Dynamically call `GetTickCount64` (Windows) or `getpid` (macOS) via `std/ffi`.

| Action | Syntax |
| --- | --- |
| Export C fn | `@export("c") pub fn foo(i32 x) => i32` |
| Outputs | `--lib=static` / `--lib=dynamic` / `--emit=obj` / `--emit-header a.h` |
| Dynamic load | `openLib` / `loadSym` / `ffiCall0..5` / `closeLib` |
| Next | [Chapter 21: Concurrency, Atomics, Threads and Cooperative Executor](21-concurrency-threads-and-async.md) |

---

## Supplement: `ffiCall` Limits, Aliases & Static Lib Notes `Deep Dive` { #supplement-notes }

- **Unsupported by `ffiCall0..5` / `ffi_call6`**: Integer/pointer arguments and return values only (up to 6 args); **no floats and no struct-by-value** (pass `@repr(C)` structs via `*Vec2C`).
- **Aliases**: `openLib`=`dl_open`, `loadSym`=`dl_sym`, `closeLib`=`dl_close`.
- **Linux note & `dl_error()` (`0.5.0+`)**: `openLib`/`dl_open` still returns `null` in static ELF64 binaries, and `0.5.0` adds `dl_error()` / `lastDlError()` plus `openLibResult()` / `loadSymResult()` so failures carry explicit platform reasons. **`dl_error()` is a process-global static slot and is NOT thread-safe** — read it immediately after a failing call or serialize externally. `addFromC` in the example illustrates export syntax only.
- **Callbacks & static libs**: Only FFI-safe bare `fn(...) => R` may cross C boundaries (`E0225`). `--lib=static` outputs an object archive without bundling a full external C runtime.
---

## `v0.6` Preview Addition: Thread-Safe `openLibResult` / `loadSymResult` `Core` { #v06-preview-ffi }

- `std/ffi` adds mutex-serialized **`openLibResult`** and **`loadSymResult`** returning heap-owned `Err(str)` (call `str_free` when non-empty).
- Legacy `dl_error()` / `lastDlError()` read a non-thread-safe global slot and are marked **deprecated (v0.6)**.
- Windows `env_get` now uses a spinlock cache; Linux reads `envp` zero-alloc (plus `env_get_owned`).
