# 04 C ABI、系统调用与 `@asm` 安全边界

按五级决策阶梯选择最低风险的互操作手段，配合 UB 自查清单与 `// SAFETY:` 契约把不安全代码关进最小封装层。

**预计耗时**：10 分钟 · **前置**：[22 C ABI、`ffi_call_abi` 与 `@asm` 内联汇编](../tour/22-ffi-and-inline-asm.md)

## 1. 互操作五级决策阶梯

从上到下依次选用**能解决问题的最安全层级**——不要一上来就写裸系统调用或内联汇编：

```mermaid
flowchart TD
    S1["1. std/（38 个纯 Zynx 模块）"] --> S2["2. @repr(C) + @extern('c')（静态或链接期已知签名）"]
    S2 --> S3["3. openLibResult / loadSymResult + ffi_call_abi*（运行期动态库/混合浮点）"]
    S3 --> S4["4. linux_syscall6（Linux 静态 ELF64 无动态链接器）"]
    S4 --> S5["5. @asm('x64'|'arm64'|'x86'|'arm') { ... }（硬件寄存器 / 特殊指令 / 零优化编码）"]
```

| 层级 | 典型场景 | 风险与限制 |
| --- | --- | --- |
| **1. `std/`** | 文件、网络、线程、`Poller`、硬件熵 | 首选；内部已隔离平台差异与 RAII 释放 |
| **2. `@repr(C)` + `@extern("c")`** | 与 `.a`/`.so`/`.lib` 及头文件 `--emit-header` 交互 | 须逐字段核对位宽与对齐（`i32`/`i64`/`*u8`） |
| **3. `openLibResult` + `ffi_call_abi*`** | 运行期按名加载 DLL/dylib，最多 16 个混合 int/`f64` 参数 | 互斥串行化线程安全；非空 `Err(str)` 须 `str_free`；Linux 静态 ELF64 不支持 `dl_open` |
| **4. `linux_syscall6`** | Linux x64 静态 ELF64 直连内核 syscall | **仅在 `os_id() == OS_LINUX` 下合法**；错误以负 `errno` 返回 |
| **5. `@asm("x64"\|"arm64"\|"x86"\|"arm")`** | `rdtsc`/`cntvct_el0`/`bswap`、自定义编码与 `.byte`/`.inst` | 跳过 `opt.zx`/ZIR/mini-LSRA；跨架构报错 `E0251`；汇编器报错 `E0411` |

---

## 2. 未定义行为（UB）自查清单

在提交任何涉及裸指针、FFI 或 `@asm` 的代码前，逐条确认：

- [ ] **悬垂指针 / 借用视图**：绝不返回局部变量地址，也不在 `String` 修改/销毁后继续使用 `.view()`。
- [ ] **双重释放**：`free`、`str_free`、`delete` 与 RAII `~Class()` 绝不能重复释放同一块内存；`str_free` 绝不用于字面量、`arg_get`、`env_get`。
- [ ] **未初始化读取**：macOS 上 `alloc` 返回的内容未清零，读取前必须先初始化或改用 `allocZeroed<T>`。
- [ ] **C ABI 签名错配**：`ffi_call6` / `ffi_call_abi*` 参数个数、整数宽度、`kinds` 浮点标记与返回值类型必须与目标函数完全一致。
- [ ] **关闭动态库后继续调用**：`closeLib(h)` / `dl_close(h)` 之后调用由该句柄解析出的函数指针属于 UB。
- [ ] **跨线程误用 `dl_error()`**：并发动态加载必须用 `openLibResult`/`loadSymResult`，而非直接读取全局 `dl_error()`。
- [ ] **闭包捕获 `this` 逃逸（`E0254`）**：捕获裸 `this` 的逃逸闭包默认报 `E0254`；先将所需字段拷入局部变量再捕获。
- [ ] **在非 Linux 目标调用 `linux_syscall6`**：调用前必须显式守卫 `os_id() == OS_LINUX`。
- [ ] **在 `@asm` 中破坏栈帧寄存器**：编译器自动保存/恢复被写入的被调用者保存寄存器，但**明确排除 `rsp`/`rbp`（x64）与 `sp`/`x29`/`x30`（ARM64）**——若手动修改它们，必须在块结束前自行恢复。
- [ ] **在 `async fn` 中跨 `.await` 悬垂指针**：`async fn` 当前无跨 `.await` 借用检查，轮询期间被引用的数据必须一直存活。

---

## 3. `// SAFETY:` 契约与最小封装模式

把所有不安全原语集中到**带 `/// # Safety` 文档注释与 `// SAFETY:` 行内前提**的小函数里，上层业务逻辑只接触安全类型与 `Result`：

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

预计输出：

```text
ok=true first=122
```

反例（不要这样做）：

```zynx
// no-compile
// BAD: no null/cap guard, no # Safety doc, no // SAFETY: justification,
// and writes straight through raw pointer across business logic.
fn badWrite(*u8 dst, str src) => void {
    copy_bytes(dst, src.ptr, src.len);
}
```

## 下一站

- 掌握 `-O0`..`-O3`、`--zir`、mini-LSRA 与 `zxprof` 性能调优 → [05 性能优化、`-O0..-O3` 与 ZIR 实践](05-performance-and-opt.md)
