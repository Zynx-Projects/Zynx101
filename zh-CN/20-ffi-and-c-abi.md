# 第 20 课：C ABI、链接输出与 `std/ffi` 动态加载

## 1. 学习目标与前置知识 `必学` { #goals }

- **前置知识**：[第 19 课](19-os-fs-dir-process-and-time.md)。
- **本课目标**：
  1. 掌握 Zynx 对外 C 互操作的 3 种机制：`@extern("c")`（静态/动态导入）、`@export("c") pub`（导出 FFI-safe 函数）与 `--emit-header <path.h>`。
  2. 掌握编译库与对象文件的 CLI 标志：`--emit=obj`、`--lib=static`、`--lib=dynamic`（别名 `shared`）、`-L`、`-l` 与 `link "lib";`。
  3. 学会使用 `std/ffi` 动态加载外部库（`openLib` / `loadSym` / `closeLib` / `ffiCall0..5` / `ffi_call6`）。
  4. 牢记三端平台边界（尤其 Linux 静态 ELF64 的 `dl_open` 限制）。

---

## 2. 核心原理：两套互操作路径 `深入` { #core-model }

```mermaid
flowchart LR
    Z["Zynx 代码"] --> P1["路径 A：静态/链接期 C ABI"]
    Z --> P2["路径 B：运行期动态加载 std/ffi"]
    P1 --> P1a["@extern('c') / @export('c') pub"]
    P1 --> P1b["--emit=obj / --lib=static / --lib=dynamic / --emit-header"]
    P2 --> P2a["Win64: kernel32 LoadLibraryW / GetProcAddress"]
    P2 --> P2b["macOS ARM64: libSystem dlopen / dlsym"]
    P2 --> P2c["Linux 静态 ELF64: dl_open 返回 null"]
```

---

## 3. 渐进式实战 `必学` { #hands-on }

### 示例 1：`@export("c") pub` 与 `@repr(C)`

下面的文件可编译为目标文件（`--emit=obj`）、静态库（`--lib=static`）或动态库（`--lib=dynamic`），并用 `--emit-header mylib.h` 自动生成 C 头文件（无需 `fn main`）：

```zynx
// no-compile: 库模式示例，使用 `zynxc build --lib=static --emit-header mylib.h` 编译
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

### 示例 2：行内 `@extern("c") link "lib"` 声明

```zynx
// no-compile: 需要系统存在对应的外部库符号并配合链接选项
@extern("c") link "m" fn cos(f64 x) => f64;
```

也可以使用顶层独立声明：

```zynx
// no-compile: 顶层 link 声明示例
link "m";
@extern("c") fn sin(f64 x) => f64;
```

### 示例 3：`std/ffi` 常量与运行期调用封装

`std/ffi` 提供 `C_INT_SIZE`（4）、`C_SIZE_T_BYTES`（8）、`C_CHAR_SIZE`（1）以及跨平台调用跳板 `ffi_call6`（最多 6 个整数/指针参数）：

```zynx
import "std/console";
import "std/ffi";

fn addFromC(int a, int b) => int => a + b;

fn main() => int {
    printf("C sizes: int={} size_t={} char={}\n",
           C_INT_SIZE, C_SIZE_T_BYTES, C_CHAR_SIZE);

    // 演示跨平台函数指针跳板（Windows 动态库加载示例见下）
    *u8 h = openLib("nonexistent_lib_check.dll");
    printf("missing_lib_is_null={}\n", h == null);
    return 0;
}
```

运行说明：动态加载仅在 Windows/macOS 且目标动态库存在时成功；Linux 静态 ELF64 下 `openLib` 恒返回 `null`。

在 Windows x64 上，你可以像 `std/net` 一样动态加载任意系统或第三方 DLL（零 PE IAT 改动）：

```zynx
// no-compile: 仅在 Windows x64 上调用 kernel32.dll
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

### 示例 2：`openLibResult()` 与 `lastDlError()`（`0.5.0`）

`0.5.0` 新增 `Result<*u8, str>` 包装函数 `openLibResult` / `loadSymResult` 以及 `dl_error()` / `lastDlError()`，避免静默返回 `null`（**注意**：`dl_error()` 是进程全局静态槽，**非线程安全**）：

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

预计输出：

```text
open failed (non-empty=true)
```

---

## 4. 底层原理与三平台 ABI 矩阵 `深入` { #under-the-hood }

| 平台 | `ffi_call6` 调用约定 | `dl_open` 后端 | `binfmt.zx` 可执行文件 |
| --- | --- | --- | --- |
| **Windows x64** | Win64 (`RCX, RDX, R8, R9, [rsp+32], [rsp+40]`) | `LoadLibraryW` / `GetProcAddress` | PE32+（仅静态导入 `kernel32.dll`） |
| **macOS ARM64** | AAPCS64 (`X0..X5`) | `libSystem` `dlopen` / `dlsym` | Mach-O（含 ad-hoc 签名） |
| **Linux x64** | SysV (`RDI, RSI, RDX, RCX, R8, R9`) | **静态 ELF64 返回 `null`**（`ffi_call6` 仍支持进程内指针） | 静态 ELF64（无动态链接器） |

### 当前已知边界（务必留意）
1. **FFI-safe 检查（`E0216` / `E0225`）**：`@extern("c")` 与 `@export("c")` 不支持泛型函数、可变参数函数或非 FFI-safe 类型（如 `any`、捕获闭包 `Fn`）。
2. **结构体传参限制**：`layout.zx` 对 `@repr(C)` 按 C 自然对齐计算字段偏移，但当前代码生成器仍将**所有结构体**按内存槽 / 隐藏 `sret` 指针传递，尚未实现 Win64/SysV 的小结构体寄存器打包。跨 C 边界优先传递标量或结构体**指针**（`*Vec2C`）。
3. **无弱符号/COMDAT 去重**：链接期遇到重复强符号直接报 `E0410`。
4. **Linux 静态 ELF64 与 `dl_error()`（`0.5.0`）**：由于产物不带 `PT_INTERP` 动态加载器，`std/ffi::dl_open` 返回 `null`；`0.5.0` 新增 `dl_error()` / `lastDlError()` 与 `Result` 包装 `openLibResult()` / `loadSymResult()`（失败原因可读，Linux 静态 ELF64 会明确报告不支持）。**线程安全说明**：`dl_error()` 为进程全局静态槽，**非线程安全**，多线程场景下须在调用后立即读取或自行加锁。`std/net` 在 Linux 上走 `linux_syscall6` 内核系统调用（见 [第 22 课](22-networking-with-std-net.md)）。

---

## 5. 常见报错与排查实录 `必学` { #common-errors }

| 错误码 | 含义 |
| --- | --- |
| `E0216` | 不支持的 `@extern`/`@export` ABI 或签名（含泛型/变参） |
| `E0225` | `@export("c")` 函数含非 FFI-safe 类型 / 泛型 / 变参 |
| `E0400` | 输入对象文件格式非法（ELF64/COFF/Mach-O） |
| `E0401` | 未解析外部符号、找不到库或后端不支持的构造 |
| `E0410` | 重复强符号（无 COMDAT/弱符号去重） |

---

## 6. 横向对比与分级练习 `选学` { #comparison-and-exercises }

### 练习
1. **入门**：打印 `C_INT_SIZE`、`C_SIZE_T_BYTES` 与 `sizeof(i32)`、`sizeof(u64)` 并比对。
2. **进阶**：写一个包含 `@export("c") pub fn fib(i32 n) => i32` 的模块，用 `zynxc build --emit=obj --emit-header fib.h` 观察生成的头文件和目标文件。
3. **挑战**：在当前宿主平台上用 `std/ffi` 加载系统库（Windows `kernel32.dll` 的 `GetTickCount64` 或 macOS `/usr/lib/libSystem.B.dylib` 的 `getpid`），调用并打印返回值。

<details>
<summary>参考思路（点击展开）</summary>

- 挑战题在关闭库 handle 前必须先完成所有 `ffiCall*` 调用，释放后不可再调用已解析的函数指针。

</details>

---

## 7. 本课速查卡 `必学` { #cheat-sheet }

| 操作 | 写法 |
| --- | --- |
| C 布局结构体 | `@repr(C) struct S { i32 a; f64 b; }` |
| 导出 C 函数 | `@export("c") pub fn foo(i32 x) => i32` |
| 生成库 / 头文件 | `--lib=static` / `--lib=dynamic` / `--emit=obj` / `--emit-header a.h` |
| 动态加载 | `openLib(path)` / `loadSym(h, sym)` / `ffiCall0..5` / `closeLib(h)` |
| 关键错误码 | `E0216`、`E0225`、`E0400`、`E0401`、`E0410` |
| 下一步 | [第 21 课：并发、原子原语、线程与协作式执行器](21-concurrency-threads-and-async.md) |

---

## 补充：`ffiCall` 限制、回调与静态库边界 `深入` { #supplement-notes }

- **`ffiCall0..5` / `ffi_call6` 不支持清单**：仅支持**最多 6 个整数/指针参数与整数/指针返回值**（`int`/`*T`）；**不支持浮点参数/返回值（XMM/V 寄存器）与结构体按值传参/返回**（示例中的 `@repr(C) Vec2C` 须通过 `*Vec2C` 指针传递）。
- **别名对应关系**：`openLib` = `dl_open`、`loadSym` = `dl_sym`、`closeLib` = `dl_close`（`camelCase` L2 别名）。
- **示例说明**：示例中的 `addFromC` 仅演示 `@export("c")` 导出签名（未在 `main` 中调用）；Linux 静态 ELF64 下 `openLib` 恒返回 `null`。
- **C 回调与静态库**：跨 C 边界仅允许裸 `fn(...) => R` 且须保持 FFI-safe 签名（`E0225`），调用方须确保线程安全与生命周期；`--lib=static` 产出 `.a`/`.lib` 目标归档，若包含依赖运行时原语（如 `print`/`alloc`）的 Zynx 代码，宿主链接时需提供对应符号。
---

## `v0.6` 预览新增：线程安全 `openLibResult` / `loadSymResult` `必学` { #v06-preview-ffi }

- `std/ffi` 新增互斥锁串行化的 **`openLibResult`** 与 **`loadSymResult`**，返回堆所有权 `Err(str)`（非空须 `str_free`），**线程安全**。
- 旧接口 `dl_error()` / `lastDlError()` 读取进程级全局静态槽且**非线程安全**，已标记为 **deprecated (v0.6)**。
- Windows `env_get` 已改为自旋锁缓存，Linux `env_get` 保持零分配读取 `envp`（新增 `env_get_owned`）。
