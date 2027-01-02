# 04 C ABI, Syscalls, and `@asm` Safety Boundaries

Climb a five-rung interop ladder to pick the safest layer that works, and keep every unsafe operation fenced behind a UB checklist and `// SAFETY:` contract.

**Time**: 10 min · **Prereq**: [22 C ABI, `ffi_call_abi` & `@asm` Inline Assembly](../tour/22-ffi-and-inline-asm.md)

## 1. The Five-Rung Interop Decision Ladder

Start at the top and drop down only when a higher rung cannot satisfy your requirement:

```mermaid
flowchart TD
    S1["1. std/ (38 pure-Zynx modules)"] --> S2["2. @repr(C) + @extern('c') (static / link-time signatures)"]
    S2 --> S3["3. openLibResult / loadSymResult + ffi_call_abi* (runtime dynamic libs & mixed f64)"]
    S3 --> S4["4. linux_syscall6 (Linux static ELF64 with no dynamic loader)"]
    S4 --> S5["5. @asm('x64'|'arm64'|'x86'|'arm') { ... } (hardware regs / custom encodings / zero opt)"]
```

| Rung | Typical Use | Risk & Limits |
| --- | --- | --- |
| **1. `std/`** | Files, sockets, threads, `Poller`, OS entropy | First choice; encapsulates OS differences and RAII |
| **2. `@repr(C)` + `@extern("c")`** | Static/shared C libs & `--emit-header` | Match field widths and alignment (`i32`/`i64`/`*u8`) |
| **3. `openLibResult` + `ffi_call_abi*`** | Runtime DLL/dylib loading, up to 16 mixed int/`f64` args | Mutex-serialized; free non-empty `Err(str)`; Linux static ELF64 returns `Err` for `dl_open` |
| **4. `linux_syscall6`** | Direct kernel calls in static Linux ELF64 | **Only valid when `os_id() == OS_LINUX`**; returns negative `errno` |
| **5. `@asm("x64"\|"arm64"\|"x86"\|"arm")`** | `rdtsc`, `cntvct_el0`, `bswap`, `.byte`/`.inst` | Skips `opt.zx`/ZIR/mini-LSRA; cross-arch errors `E0251`; assembler errors `E0411` |

---

## 2. Undefined Behavior (UB) Checklist

Verify every item before merging raw-pointer, FFI, or `@asm` code:

- [ ] **Dangling pointers / views**: never return the address of a local, and never use `String.view()` after mutation or destruction.
- [ ] **Double free**: never mix manual `free`/`str_free`/`delete` with RAII `~Class()`; never `str_free` string literals, `arg_get`, or `env_get`.
- [ ] **Uninitialized reads**: `alloc` contents are unspecified on macOS—initialize before reading or use `allocZeroed<T>`.
- [ ] **Mismatched C ABI signatures**: argument count, integer widths, `kinds` float flags, and return type passed to `ffi_call6` / `ffi_call_abi*` must match the target exactly.
- [ ] **Calling symbols after `closeLib` / `dl_close`**: invoking resolved pointers after unloading is UB.
- [ ] **Racy `dl_error()` reads**: use `openLibResult` / `loadSymResult` for concurrent dynamic loading.
- [ ] **Escaping closures capturing `this` (`E0254`)**: rejected by default with `E0254`; copy needed fields into local variables before capturing.
- [ ] **Unchecked `linux_syscall6` on non-Linux**: guard with `os_id() == OS_LINUX`.
- [ ] **Clobbering frame registers in `@asm`**: auto-preservation **excludes `rsp`/`rbp` (x64) and `sp`/`x29`/`x30` (ARM64)**—restore them yourself if you touch them.
- [ ] **Pointers dangling across `.await`**: `async fn` has no borrow-across-await checker.

---

## 3. The `// SAFETY:` Contract

Isolate unsafe primitives inside tiny functions carrying `/// # Safety` docs and inline `// SAFETY:` proofs:

```zynx
import "std/io/console";
import "std/core/mem";

/// Copies `src.len` bytes into `dst` if capacity suffices.
///
/// # Safety
/// - `dst` must point to at least `dstCap` writable bytes.
/// - `dst` and `src.ptr` must not overlap.
fn copyIntoChecked(*u8 dst, int dstCap, str src) => bool {
    if dst == null || dstCap < src.len {
        return false;
    }
    if src.len == 0 {
        return true;
    }
    // SAFETY: checked dst != null and dstCap >= src.len; caller guarantees non-overlapping regions.
    copy_bytes(dst, src.ptr, src.len);
    return true;
}

fn main() => int {
    *u8 buf = allocZeroed<u8>(8);
    bool ok = copyIntoChecked(buf, 8, "zynx");
    printf("ok={} first={}\n", ok, buf[0]);
    free(buf);
    return 0;
}
```

Expected output:

```text
ok=true first=122
```

Anti-pattern (avoid):

```zynx
// no-compile
// BAD: no null/capacity guard, no # Safety doc, no // SAFETY: invariant.
fn badWrite(*u8 dst, str src) => void {
    copy_bytes(dst, src.ptr, src.len);
}
```

## Next Step

- Measure and optimize with `-O0`..`-O3`, `--zir`, mini-LSRA, and `zxprof` → [05 Performance, `-O0..-O3` & ZIR](05-performance-and-opt.md)
