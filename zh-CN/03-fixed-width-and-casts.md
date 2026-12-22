# 第 3 课：定宽数值类型、显式转换与位运算

[← 上一课](02-values-types-and-expressions.md) | [目录](../README.md) | [下一课 →](04-control-flow-and-expressions.md)

## 1. 学习目标与前置知识 `必学` { #goals }

- **前置知识**：[第 2 课](02-values-types-and-expressions.md)。
- **本课目标**：
  1. 掌握 Zynx `0.2.3` 内建解析的全部定宽数值类型（`i8`–`u64`、`f32`/`f64`）与字面量范围校验。
  2. 熟练使用 `as` 显式类型转换并理解符号扩展 vs 零扩展。
  3. 掌握位运算（`&` `|` `^` `~` `<<` `>>`）及位掩码、标志位、字节序打包等系统编程常见惯用法。

> **本课新词（点开看人话解释）**：[定宽类型](glossary.md#fixed-width)

---

## 2. 核心原理：为什么系统语言必须有定宽类型 `深入` { #core-model }

网络协议头、文件格式、硬件寄存器和 C ABI 结构体都不会只用 64 位 `int`。一个 IPv4 端口号占 **16 位无符号整数（`u16`）**，一个音频采样或 GPU 权重常用 **32 位单精度浮点（`f32`）**。

| 类型名 | 字节数 | 语义 | 范围 / 备注 |
| --- | ---: | --- | --- |
| `i8` | 1 | 有符号 8 位 | `-128 ..= 127` |
| `u8` | 1 | 无符号 8 位（保留字） | `0 ..= 255` |
| `i16` | 2 | 有符号 16 位 | `-32768 ..= 32767` |
| `u16` | 2 | 无符号 16 位 | `0 ..= 65535` |
| `i32` | 4 | 有符号 32 位 | `-2147483648 ..= 2147483647` |
| `u32` | 4 | 无符号 32 位 | `0 ..= 4294967295` |
| `i64` / `int` | 8 | 有符号 64 位（`i64` 是 `int` 别名） | `-2^63 ..= 2^63 - 1` |
| `u64` | 8 | 无符号 64 位 | 按 64 位存储；十进制字面量上限 `i64::MAX`，更高位用 `0x...` 或位运算/转换构造（`u64 as int` 按补码位重解释） |
| `f32` | 4 | IEEE-754 单精度浮点 | 约 7 位有效十进制数字 |
| `f64` / `float` | 8 | IEEE-754 双精度浮点（`f64` 是 `float` 别名） | 约 15–17 位有效十进制数字 |

> 重要设计：`i8`、`i16`、`i32`、`i64`、`u16`、`u32`、`u64`、`f32`、`f64` **不是词法保留字**，而是在语义分析层内建解析——既不破坏旧代码里叫 `i32` 的变量名，又提供完整的 `sizeof` 与 ABI 位宽支持。

---

## 3. 渐进式实战 `必学` { #hands-on }

### 示例 1：定宽类型、`sizeof` 与字面量范围校验

```zynx
import "std/console";

fn main() => int {
    i8 temp = -12;
    i16 delta = -1234;
    u16 port = 8080;
    i32 offset = -100000;
    u32 ipv4 = 3000000000;
    u64 big = 4000000000;
    f32 x = 1.5;
    f32 y = 2.25;
    f32 z = x + y;

    printf("sizes: i8={} i16={} u16={} i32={} u32={} u64={} f32={}\n",
        sizeof(i8), sizeof(i16), sizeof(u16), sizeof(i32), sizeof(u32), sizeof(u64), sizeof(f32));
    printf("vals: {} {} {} {} {} {} {}\n",
        temp as int, delta as int, port as int, offset as int, ipv4 as int, big as int, z as float);
    return 0;
}
```

预计输出：

```text
sizes: i8=1 i16=2 u16=2 i32=4 u32=4 u64=8 f32=4
vals: -12 -1234 8080 -100000 3000000000 4000000000 3.75
```

### 示例 2：位标志与大端序（Network Byte Order）编码

网络协议中端口号 `8080`（`0x1F90`）必须按**大端序**拆为高字节 `0x1F`、低字节 `0x90`；解码时再左移拼接。

```zynx
import "std/console";

val int FLAG_READ  = 1 << 0; // 0x01
val int FLAG_WRITE = 1 << 1; // 0x02
val int FLAG_EXEC  = 1 << 2; // 0x04

fn main() => int {
    // 1. 位标志：置位、检测、清除、翻转
    int perms = FLAG_READ | FLAG_WRITE;
    bool canRead = (perms & FLAG_READ) != 0;
    bool canExec = (perms & FLAG_EXEC) != 0;
    perms = perms | FLAG_EXEC;
    perms = perms & (~FLAG_WRITE);
    perms ^= FLAG_READ;

    // 2. 大端序编码与还原 u16 端口
    int port = 8080;
    u8 hi = ((port >> 8) & 0xFF) as u8;
    u8 lo = (port & 0xFF) as u8;
    int decoded = ((hi as int) << 8) | (lo as int);

    printf("canRead={} canExec={} perms={} hi={} lo={} decoded={}\n",
        canRead, canExec, perms, hi, lo, decoded);
    return 0;
}
```

预计输出：

```text
canRead=true canExec=false perms=4 hi=31 lo=144 decoded=8080
```

---

## 4. 底层原理与编译器视角 `深入` { #under-the-hood }

- **符号扩展 vs 零扩展**：x86-64 与 ARM64 寄存器都是 64 位。加载 `i8`/`i16`/`i32` 时，后端使用带符号扩展指令（`movsx` / `movsxd`），负数高位全补 `1`；加载 `u8`/`u16`/`u32` 时使用零扩展指令（`movzx` / 32 位写入自动清零高 32 位），确保 `3000000000 as u32` 转成 `int` 时仍为正数 `3000000000` 而非负数。
- **`f32` 计算路径与中间精度**：`f32` 在内存中占 4 字节；双目算术运算会先提升为 `f64`（`cvtss2sd` / `fcvt`）计算，写回 `f32` 槽时再舍入窄化为 4 字节，极端舍入场景与纯 `f32` 中间值可能略有差异。
- **字面量范围校验 vs 变量转换**：`i8 x = 10;` 允许字面量按目标类型做编译期范围校验（越界报 `E0202`），但**已类型化的变量之间**不会隐式窄化或混算，必须显式 `as`。注意 `E0202` 是语义层多义大类错误码（涵盖类型不兼容、越界字面量、非法运算符等），应结合具体消息文本排查。移位越界说明见 [第 2 课](02-values-types-and-expressions.md)。
- **注意 `>>` 移位语义**：对 `u8` 使用逻辑右移（高位补 `0`），对有符号 `int` 使用算术右移（高位补符号位）。
- **复合赋值操作符**：`&=` `|=` `^=` `<<=` `>>=` 全部支持。

---

## 5. 常见报错与排查实录 `必学` { #common-errors }

```text
error[E0202]: integer literal out of range for i8
```
- **触发**：写了 `i8 a = 200;` 或 `i8 a = -129;`。`i16`/`u16`/`i32`/`u32` 同样在语义阶段做静态范围检查。
- **修复**：扩大类型（如 `u8`/`i16`）或显式强转 `200 as i8`（若确需位模式截断）。

```text
error[E0202]: bitwise operator requires integer operands
```
- **触发**：对 `float` 或 `bool` 使用 `&`、`|`、`^`、`~`、`<<`、`>>`。

---

## 6. 横向对比与设计取舍 `选学` { #comparison }

| 语言 | 隐式窄化转换 | 定宽类型名 | 按位与 vs `==` 优先级 |
| --- | --- | --- | --- |
| **Zynx** | 无隐式危险混合，显式 `as` | `i8`–`u64` / `f32` / `f64` | `==` 高于 `&`（同 C，务必加括号） |
| **C** | 允许隐式转换与整数提升 | `int32_t`（需 `<stdint.h>`） | `==` 高于 `&` |
| **Rust** | 禁止隐式转换，用 `as` 或 `TryFrom` | `i8`–`u128` / `f32` / `f64` | **`&` 高于 `==`（与 Zynx/C 相反！）** |

---

## 7. 性能与安全提示 `深入` { #safety-and-pitfalls }

- 只有在需要 **紧凑内存布局（协议头/大数组/FFI）** 时才选 `i32`/`u16`/`f32`；普通循环计数器与下标统一用 64 位 `int`，能直接命中寄存器提升并避免反复窄化扩展。
- 检查某个位标志是否为真，**务必给 `(perms & FLAG) != 0` 加括号**。

---

## 8. 分级练习 `选学` { #exercises }

1. **入门**：定义 `u32 color = 0x11223344;`，用移位与 `& 0xFF` 分别提取 4 个字节并打印。
2. **进阶**：写两个函数 `packRgb(u8 r, u8 g, u8 b) => u32` 与 `unpackRed(u32 c) => u8`，往返校验颜色值。
3. **挑战**：写 `isPowerOfTwo(int n) => bool`，利用 `(n & (n - 1)) == 0` 判断（别忘了处理 `n <= 0`！）。

<details>
<summary>参考思路（点击展开）</summary>

- `packRgb`: `(((r as int) << 16) | ((g as int) << 8) | (b as int)) as u32`。
- `isPowerOfTwo`: `n > 0 && ((n & (n - 1)) == 0)`；`0` 和负数都必须返回 `false`。

</details>

---

## 9. 本课速查卡 `必学` { #cheat-sheet }

| 类别 | 写法 |
| --- | --- |
| 定宽整数 | `i8` `u8` `i16` `u16` `i32` `u32` `i64`/`int` `u64` |
| 浮点 | `f32`（4B） / `f64`/`float`（8B） |
| 位运算 | `&` `|` `^` `~` `<<` `>>` 与对应复合赋值 |
| 转换与尺寸 | `expr as Type`、`sizeof(Type)` |
| 下一步 | [第 4 课：控制流、表达式块与 `goto` 边界](04-control-flow-and-expressions.md) |

---

[← 上一课](02-values-types-and-expressions.md) | [目录](../README.md) | [下一课：控制流、表达式块与 `goto` 边界 →](04-control-flow-and-expressions.md)
