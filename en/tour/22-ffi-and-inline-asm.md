# 22 C ABI, `ffi_call_abi`, and `@asm` Inline Assembly

Use `@extern("c")` / `@export("c")`, thread-safe dynamic library loading, 16-argument mixed int/float `ffi_call_abi*` calls and callbacks, and unrestricted MSVC-style `@asm("x64"|"arm64") { ... }`.

**Time**: 20 min · **Prereq**: [15 Raw Pointers, `@repr(C)` & `new`/`delete`](15-pointers-and-layout.md)

## 1. Run It First (`@export("c")` Callbacks + `ffi_call_abi`)

This pure-Zynx self-test invokes both a 10-integer callback and an 8-argument mixed integer/`f64` callback through `ffi_call_abi` and `ffi_call_abi_f64`:

```zynx
import "std/io/console";
import "std/sys/ffi";
import "std/core/mem";

fn f64Bits(float x) => int {
    float v = x;
    return *(&v as *int);
}

@export("c") pub fn sum10Ints(
    int a0, int a1, int a2, int a3, int a4,
    int a5, int a6, int a7, int a8, int a9
) => int {
    return a0 * 1 + a1 * 2 + a2 * 3 + a3 * 4 + a4 * 5
         + a5 * 6 + a6 * 7 + a7 * 8 + a8 * 9 + a9 * 10;
}

@export("c") pub fn mixIntF64(
    int i0, float f0, int i1, float f1,
    int i2, float f2, int i3, float f3
) => float {
    return (i0 as float) * f0 + (i1 as float) * f1
         + (i2 as float) * f2 + (i3 as float) * f3;
}

fn main() => int {
    fn(int, int, int, int, int, int, int, int, int, int) => int cbInt = sum10Ints;
    *u8 cbIntPtr = cbInt as *u8;

    *int args = allocArray<int>(10);
    int i = 0;
    while i < 10 {
        args[i] = i + 1;
        i += 1;
    }
    int s = ffi_call_abi(cbIntPtr, args, null, 10);
    free(args as *u8);

    fn(int, float, int, float, int, float, int, float) => float cbMix = mixIntF64;
    *u8 cbMixPtr = cbMix as *u8;
    *int margs = allocArray<int>(8);
    *u8 mkinds = alloc(8);
    margs[0] = 2; mkinds[0] = 0;
    margs[1] = f64Bits(1.5); mkinds[1] = 1;
    margs[2] = 3; mkinds[2] = 0;
    margs[3] = f64Bits(2.0); mkinds[3] = 1;
    margs[4] = 4; mkinds[4] = 0;
    margs[5] = f64Bits(0.5); mkinds[5] = 1;
    margs[6] = 5; mkinds[6] = 0;
    margs[7] = f64Bits(3.0); mkinds[7] = 1;
    float mr = ffi_call_abi_f64(cbMixPtr, margs, mkinds, 8);
    free(margs as *u8);
    free(mkinds);

    int g0 = ffi_call_abi(null, null, null, 0);
    int g1 = ffi_call_abi(cbIntPtr, null, null, 17);
    printf("sum10={} mix={} guards={} {}\n", s, mr as int, g0, g1);
    return 0;
}
```

Expected output:

```text
sum10=385 mix=26 guards=0 0
```

---

## 2. `@extern("c")`, `@export("c")`, `@repr(C)`, and Library Emission

Pin struct layout with `@repr(C)` and declare C boundaries with `@extern("c")` / `@export("c") pub`:

```zynx
// no-compile
@repr(C)
struct PointC {
    i32 x;
    i32 y;
}

@extern("c") fn nativeScale(PointC p, i32 k) => i32;

@export("c") pub fn zynxAdd(i32 a, i32 b) => i32 {
    return a + b;
}
```

Common library/object output flags:

```text
zynxc build --emit=obj lib.zx -o lib.o
zynxc build --lib=static --emit-header lib.h lib.zx -o libfoo.a
zynxc build --lib=dynamic --emit-header lib.h lib.zx -o libfoo.so
```

---

## 3. Thread-Safe Dynamic Loading (`openLibResult` / `loadSymResult`)

Prefer **`openLibResult`** and **`loadSymResult`** from `std/sys/ffi`: they serialize `dl_open`/`dl_sym` + `dl_error()` under an internal `Mutex` and return an **owned heap `Err(str)`** (free non-empty error strings with `str_free`).

| API | Semantics & Thread Safety |
| --- | --- |
| `openLibResult(path) => Result<*u8, str>` | **Preferred**: mutex-serialized, owned `Err(str)` |
| `loadSymResult(handle, name) => Result<*u8, str>` | **Preferred**: mutex-serialized, owned `Err(str)` |
| `dl_open` / `dl_sym` / `dl_close` / `dl_error()` | L0/L1 primitives; `dl_error()` reads a **process-global slot (NOT thread-safe)** |

```zynx
import "std/io/console";
import "std/sys/ffi";
import "std/core/mem";

fn main() => int {
    match openLibResult("nonexistent_lib_example.dll") {
        Ok(h) => {
            closeLib(h);
        },
        Err(msg) => {
            println(msg);
            if msg.len > 0 {
                str_free(msg);
            }
        },
    }
    return 0;
}
```

> **Linux static ELF64 note**: Static ELF64 executables have no dynamic loader, so `dl_open` / `openLibResult` returns `null` / `Err` with the static-ELF64 reason. Use `ffi_call6` / `ffi_call_abi*` on in-process function pointers, or invoke `linux_syscall6` directly.

---

## 4. `ffi_call_abi`, `ffi_call_abi_f64`, and `ffiCallInts` (Up to 16 Mixed Args)

`std/sys/ffi` safely returns `0` when `fnPtr == null`, `count < 0`, `count > 16`, or `count > 0 && args == null`:

- `ffi_call_abi(fnPtr, args, kinds, count) => int` (alias `ffiCallAbi`)
- `ffi_call_abi_f64(fnPtr, args, kinds, count) => float` (alias `ffiCallAbiF64`)
- `ffiCallInts(fnPtr, []int args) => int`
- `ffi_call6` / `ffiCall0`..`ffiCall5` (fast path for up to 6 int/ptr args)

`kinds`: `null` means all arguments are int/ptr; otherwise `0` = int/ptr and non-zero = IEEE-754 `f64` bit pattern.

| Target ABI | Register Assignment |
| --- | --- |
| Windows x64 | Positional slots `0..3` → `(RCX/XMM0, RDX/XMM1, R8/XMM2, R9/XMM3)`, `4..15` → `[rsp+32..]` |
| Linux SysV AMD64 | Separate `RDI..R9` and `XMM0..XMM7` pools with stack overflow and `AL = fpCount` |
| macOS ARM64 AAPCS64 | Separate `X0..X7` and `D0..D7` pools (4 consecutive `f64` match `CGRect`/`NSRect` HFA) |

---

## 5. MSVC-Style Inline Assembly `@asm("x64" | "arm64" | "x86" | "arm") { ... }`

Zynx supports raw brace-delimited inline assembly (`TK_ASM_BODY`). The compiler does not apply policy-based instruction bans; the target assembler checks encoding legality (**`E0411`**).

### 5.1 Rules & Current Verification Status

- **Explicit target arch**: accepts `"x64"` (Intel x86-64), `"arm64"` (ARM A64), `"x86"` (Intel i386 for `linux-x86`/`windows-x86`), and `"arm"` (`linux-arm` ARMv7-A A32 and `windows-arm` Thumb-2 T32). Cross-arch compilation fails with **`E0251`** rather than silently skipping the block.
- **32-bit status (being upfront)**: `@asm("x86")` on `windows-x86` has been executed live on WOW64; `linux-x86`, `linux-arm`, and `windows-arm` `@asm` cross-builds are currently verified structurally (format headers, relocations, and DWARF) pending native hardware or QEMU runs.
- **Direct symbol references**: read/write locals, parameters, globals, and known functions directly by name.
- **Block-local labels & jumps**: e.g., `loop_head:` with `jnz loop_head` or `b.ne loop_head`.
- **Directives**: `.byte`, `.word`, `.dword`, `.qword`, `.align` (plus `.long`/`.quad` on x64 and `.inst` on ARM64/ARM32).
- **No optimization**: any function containing `@asm` skips `opt.zx`, bypasses ZIR, and disables leaf-reg promotion, mini-LSRA, and peephole passes.
- **Frame-slot callee-saved preservation**: written callee-saved registers are saved and restored automatically, excluding `rsp`/`rbp` (x64) and `sp`/`x29`/`x30` (ARM64).
- **Verbatim `zxfmt`**: the formatter emits `TK_ASM_BODY` byte-for-byte unchanged.
- **ARM64 `mrs`/`msr` `0x7FFF` mask fix**: system-register encodings are masked to 15 bits (e.g., `mrs x0, cntvct_el0` encodes to `0xD53BE040`).

### 5.2 Runnable x86-64 (Intel Syntax) Example

```zynx
// arch: x64
import "std/io/console";

int gVal = 7;

fn sumTo(int n) => int {
    int out = 0;
    @asm("x64") {
        mov rcx, n
        xor rax, rax
    loop_head:
        add rax, rcx
        dec rcx
        jnz loop_head
        mov out, rax
        .byte 0x90
    }
    return out;
}

fn main() => int {
    int dst = 0;
    int swapped = 0x11223344;
    @asm("x64") {
        mov rax, gVal
        add rax, 10
        mov dst, rax
        mov eax, dword ptr swapped
        bswap eax
        mov dword ptr swapped, eax
    }
    printf("sum=%d dst=%d swapped=0x%x\n", sumTo(10), dst, swapped);
    return 0;
}
```

Expected output:

```text
sum=55 dst=17 swapped=0x44332211
```

### 5.3 Runnable ARM64 (A64 Syntax) Example

```zynx
// arch: arm64
import "std/io/console";

fn sumTo(int n) => int {
    int out = 0;
    @asm("arm64") {
        ldr x1, n
        mov x0, #0
    loop_head:
        add x0, x0, x1
        subs x1, x1, #1
        b.ne loop_head
        str x0, out
        .inst 0xD503201F
    }
    return out;
}

fn main() => int {
    int ticks = 0;
    @asm("arm64") {
        yield
        mrs x0, cntvct_el0
        str x0, ticks
    }
    printf("sum={} ok={}\n", sumTo(10), ticks >= 0);
    return 0;
}
```

### 5.4 Negative Examples (`E0251` & `E0411`)

Cross-architecture blocks are rejected immediately with **`E0251`**:

```zynx
// arch: x64
// expect-error: E0251
fn main() => int {
    @asm("arm64") {
        nop
    }
    return 0;
}
```

```zynx
// arch: arm64
// expect-error: E0251
fn main() => int {
    @asm("x64") {
        nop
    }
    return 0;
}
```

Invalid mnemonics, registers, or undefined labels fail inside the target assembler with **`E0411`**:

```zynx
// arch: x64
// expect-error: E0411
fn main() => int {
    @asm("x64") {
        not_a_real_insn eax, 1
    }
    return 0;
}
```

<details>
<summary>Deeper: Why brace-delimited <code>TK_ASM_BODY</code> instead of string templates?</summary>

Raw brace bodies avoid escaping quotes and newlines, preserve inline `;`/`//` comments verbatim under `zxfmt`, and feed straight into `inline_asm_scan.zx` and `inline_asm_{x64,arm64}.zx` to emit native machine code with no external assembler.

</details>

## Next Step

That completes all 22 Tour lessons! Move on to **Effective Zynx**:

- [01 Naming Style, L0–L2 Layering & Comments](../effective/01-style-and-layering.md)
- [04 C ABI, Syscalls & `@asm` Safety Boundaries](../effective/04-interop-and-unsafe.md)
