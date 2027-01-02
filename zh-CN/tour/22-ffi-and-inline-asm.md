# 22 C ABI、`ffi_call_abi` 与 `@asm` 内联汇编

聊清楚 `@extern("c")` / `@export("c")`、线程安全的动态库加载、16 参数混合浮点/整数 `ffi_call_abi*` 调用与回调指针，以及 MSVC 风格的 `@asm("x64"|"arm64"|"x86"|"arm") { ... }`。预计 20 分钟，前置：[15 裸指针、`@repr(C)` 与 `new`/`delete`](15-pointers-and-layout.md)。

## 1. 先跑一个完整示例（`@export("c")` 回调指针 + `ffi_call_abi`）

下面的纯 Zynx 自测演示了 10 个整数参数与 8 个混合整数/`f64` 参数经由 `ffi_call_abi` / `ffi_call_abi_f64` 回调 `@export("c") pub fn` 函数指针：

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

预计输出：

```text
sum10=385 mix=26 guards=0 0
```

---

## 2. `@extern("c")`、`@export("c")`、`@repr(C)` 与库产出

与外部 C 代码交互时，使用 `@repr(C)` 固定结构体字段顺序与对齐，并用 `@extern("c")` / `@export("c") pub` 声明符号边界：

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

常用构建与导出标志：

```text
# 编译目标文件、静态库、动态库并导出 C 头文件
zynxc build --emit=obj lib.zx -o lib.o
zynxc build --lib=static --emit-header lib.h lib.zx -o libfoo.a
zynxc build --lib=dynamic --emit-header lib.h lib.zx -o libfoo.so
```

---

## 3. 线程安全动态库加载（`openLibResult` / `loadSymResult`）

新代码应统一使用 `std/sys/ffi` 中的 **`openLibResult`** 与 **`loadSymResult`**：它们在内部通过全局 `Mutex` 串行化 `dl_open`/`dl_sym` 与 `dl_error()` 读取，并返回**堆拥有的 `Err(str)` 副本**（非空错误消息使用完毕后由调用方 `str_free` 释放）。

| API | 语义与线程安全 |
| --- | --- |
| `openLibResult(path) => Result<*u8, str>` | **推荐**：互斥串行化，返回拥有型 `Err(str)` |
| `loadSymResult(handle, name) => Result<*u8, str>` | **推荐**：互斥串行化，返回拥有型 `Err(str)` |
| `dl_open` / `dl_sym` / `dl_close` / `dl_error()` | L0/L1 原语；`dl_error()` 读取**进程全局静态槽，非线程安全** |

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

> **Linux 静态 ELF64 提醒**：静态 ELF64 可执行文件不含动态链接器，`dl_open` / `openLibResult` 会返回失败并给出原因。在 Linux 静态 ELF64 上，请改用 `ffi_call6`/`ffi_call_abi*` 调用进程内函数指针，或直接调用 `linux_syscall6`。

---

## 4. `ffi_call_abi` / `ffi_call_abi_f64` / `ffiCallInts`（最多 16 个混合参数）

`std/sys/ffi` 的通用 trampoline 支持最多 16 个混合整数/指针/`f64` 参数，并自动安全拦截 `fnPtr == null`、`count < 0`、`count > 16` 或 `count > 0 && args == null`（返回 `0`）：

- `ffi_call_abi(fnPtr, args, kinds, count) => int`（别名 `ffiCallAbi`）
- `ffi_call_abi_f64(fnPtr, args, kinds, count) => float`（别名 `ffiCallAbiF64`）
- `ffiCallInts(fnPtr, []int args) => int`（纯整数/指针切片快捷包装）
- `ffi_call6` / `ffiCall0`..`ffiCall5`（最多 6 个整数/指针参数的快速原语）

`kinds` 字节数组约定：`null` 表示全部按整数/指针传递；`kinds[i] == 0` 为整数/指针，`kinds[i] != 0` 为 IEEE-754 `f64` 位模式。

| 目标 ABI | 寄存器分配规则 |
| --- | --- |
| Windows x64 | 位置槽 `0..3` → `(RCX/XMM0, RDX/XMM1, R8/XMM2, R9/XMM3)`，`4..15` → `[rsp+32..]` |
| Linux SysV AMD64 | 独立 `RDI..R9` 与 `XMM0..XMM7` 池，溢出走栈，自动设置 `AL = fpCount` |
| macOS ARM64 AAPCS64 | 独立 `X0..X7` 与 `D0..D7` 池（4 个连续 `f64` 匹配 `CGRect`/`NSRect` HFA） |

---

## 5. MSVC 风格内联汇编 `@asm("x64" | "arm64" | "x86" | "arm") { ... }`

Zynx 支持块级内联汇编 `@asm("x64"|"arm64"|"x86"|"arm") { ... }`，采用**裸花括号 `TK_ASM_BODY` 词元**。编译器不对指令做政策性拦截，只由对应目标汇编检查器核对编码合法性（非法指令、寄存器或未定义标签报 **`E0411`**）。

### 5.1 特性与当前验证边界

- **必须显式声明目标架构**：接受 `"x64"`（Intel x86-64）、`"arm64"`（ARM A64）、`"x86"`（Intel i386，`linux-x86`/`windows-x86`）与 `"arm"`（`linux-arm` ARMv7-A A32 与 `windows-arm` Thumb-2 T32）。**跨架构编译直接报错 `E0251`，不会默默跳过**。
- **32 位验证现状（如实说明）**：`windows-x86` 的 `@asm("x86")` 已在本机 WOW64 实跑通过；`linux-x86`、`linux-arm`、`windows-arm` 的 `@asm` 交叉产物目前完成了格式与 DWARF 结构校验，仍待对应原生宿主或 QEMU 实机验证。
- **直接引用 Zynx 符号**：可在块内直接读写局部变量/参数、全局符号与调用已知函数名。
- **块内局部标签与跳转**：如 `loop_head:` 配合 `jnz loop_head` 或 `b.ne loop_head`。
- **数据与对齐伪指令**：支持 `.byte`、`.word`、`.dword`、`.qword`、`.align`（x64 另有 `.long`/`.quad` 别名；ARM64/ARM32 另有 `.inst`）。
- **不做优化，原样直通**：含 `@asm` 的函数跳过 `opt.zx`、绕过 ZIR，并关闭叶子寄存器提升 / mini-LSRA / 窥孔优化，按你写的顺序生成机器码。
- **自动保存被调用者保存寄存器**：编译器会扫描并在栈槽中保存/恢复被写入的被调用者保存寄存器（排除 `rsp`/`rbp` 和 `sp`/`x29`/`x30`）。
- **`zxfmt` 原样保留**：格式化器遇到 `TK_ASM_BODY` 按原文输出，不去改写里面的指令或注释。
- **ARM64 系统寄存器 15 位掩码**：`mrs`/`msr` 编码对系统寄存器号执行 `& 0x7FFF` 掩码（如 `mrs x0, cntvct_el0` 编码为 `0xD53BE040`，避免高位溢出污染操作码）。

### 5.2 x86-64（Intel 语法）可运行示例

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

预计输出：

```text
sum=55 dst=17 swapped=0x44332211
```

### 5.3 ARM64（A64 语法）可运行示例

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

### 5.4 编译期反例（`E0251` 与 `E0411`）

跨架构或非法架构声明触发 **`E0251`**（以下示例在 x64 主机上拒绝 `"arm64"`，在 arm64 主机上同样拒绝 `"x64"`）：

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

非法助记符 / 寄存器 / 未定义标签由目标汇编器统一报 **`E0411`**：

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
<summary>深入：为何选择裸块 <code>TK_ASM_BODY</code> 而非字符串模板？</summary>

MSVC 风格的裸块免去双引号与 `\n` 转义噪声，让汇编代码支持行内注释（`;` / `//`）与原生编辑器高亮；`zxfmt` 将整段 `TK_ASM_BODY` 视作不透明正文原样输出，而 `inline_asm_scan.zx` 与 `inline_asm_{x64,arm64,x86,arm32,thumb2}.zx` 共用同一份词法与寄存器表直接生成原生机器码，无需调用外部 `as`。

</details>

## 下一站

语言导览 22 篇已全部走完！接下来进入 **地道 Zynx（Effective Zynx）**：

- [01 命名风格、L0–L2 分层与注释规范](../effective/01-style-and-layering.md)
- [04 C ABI、系统调用与 `@asm` 安全边界](../effective/04-interop-and-unsafe.md)
