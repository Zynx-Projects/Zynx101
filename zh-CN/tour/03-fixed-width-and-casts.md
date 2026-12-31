# 03 定宽数值、显式转换与优先级

> **一句话定位**：掌握 9 个定宽数值类型、`as` 显式转换、位运算与 13 级运算符优先级里的常见陷阱。 · **预计耗时**：7 分钟 · **前置**：[02 变量、原始类型与字面量](02-variables-and-primitives.md)

## 1. 先跑起来

```zynx
import "std/io/console";

fn main() => int {
    i8 temp = -12;
    i16 port_off = 512;
    i32 code = 200;
    i64 big = 1_000_000;
    u16 port = 8080;
    u32 flags = 0x0F;
    u64 max_u = 9223372036854775808;
    f32 gain = 1.5;
    f64 precise = gain as f64;

    val shift_add = (1 << 2) + 1;
    val is_even = (code & 1) == 0;
    printf("temp={temp} off={port_off} big={big} port={port} flags={flags} max_u=%u\n", max_u);
    printf("gain={gain%.1} precise={precise%.1} shift_add={shift_add} even={is_even}\n");
    return 0;
}
```

预计输出：

```text
temp=-12 off=512 big=1000000 port=8080 flags=15 max_u=9223372036854775808
gain=1.5 precise=1.5 shift_add=5 even=true
```

**动手试一试**：删掉 `1 << 2 + 1` 的括号，对比结果为何变成 `8` 而不是 `5`。

## 2. 定宽类型、转换与位运算

### 2.1 语义层定宽数值类型（非保留字）

| 类型 | 字节 | 范围 / 语义 | 别名关系 |
| --- | ---: | --- | --- |
| `i8` / `i16` / `i32` / `i64` | 1 / 2 / 4 / 8 | 有符号补码整数 | `i64` 等价 `int` |
| `u8` / `u16` / `u32` / `u64` | 1 / 2 / 4 / 8 | 无符号整数 | `u8` 为保留字 |
| `f32` / `f64` | 4 / 8 | IEEE-754 单 / 双精度 | `f64` 等价 `float` |

```zynx
import "std/io/console";

fn main() => int {
    printf("i8={} i16={} i32={} i64={}\n", sizeof(i8), sizeof(i16), sizeof(i32), sizeof(i64));
    printf("u16={} u32={} u64={} f32={} f64={}\n", sizeof(u16), sizeof(u32), sizeof(u64), sizeof(f32), sizeof(f64));
    return 0;
}
```

预计输出：

```text
i8=1 i16=2 i32=4 i64=8
u16=2 u32=4 u64=8 f32=4 f64=8
```

### 2.2 显式转换 `as` 与位运算

Zynx 禁止隐式数值混算，必须用 `expr as Type` 显式转换；`-x as int` 解析为 `(-x) as int`（一元运算符优先级 12 高于 `as` 的 11）。

```zynx
import "std/io/console";

fn main() => int {
    int a = 7;
    int b = 2;
    float exact = (a as float) / (b as float);
    int trunc = exact as int;

    val bits = 0b1010;
    val combined = (bits | 0b0101) ^ 0b0011;
    val masked = (~0) & 0xFF;
    printf("exact={exact%.1} trunc={trunc} combined={combined} masked={masked}\n");
    return 0;
}
```

预计输出：

```text
exact=3.5 trunc=3 combined=12 masked=255
```

### 2.3 13 级优先级里的两个经典陷阱

Zynx 的加减（9）高于移位（8），相等比较（6）高于按位与/异或/或（5/4/3）：

```zynx
import "std/io/console";

fn main() => int {
    val a = 6;
    val trap_shift = 1 << 2 + 1;   // 等价 1 << (2 + 1) = 8
    val want_shift = (1 << 2) + 1; // 5
    val want_even = (a & 1) == 0;  // true（若漏括号，a & (1 == 0) 会报 E0202！）
    printf("trap_shift={trap_shift} want_shift={want_shift} want_even={want_even}\n");
    return 0;
}
```

预计输出：

```text
trap_shift=8 want_shift=5 want_even=true
```

## 3. 常见编译错误

### 3.1 定宽字面量越界（`E0202`）

```zynx
// expect-error: E0202
fn main() => int {
    i8 bad = 200;
    return bad as int;
}
```

**修复**：`i8` 范围为 `-128..127`；改为 `u8 ok = 200;` 或扩大类型 `i16 ok = 200;`。

### 3.2 `a & 1 == 0` 漏括号（`E0202`）

```zynx
// expect-error: E0202
fn main() => int {
    int a = 6;
    if a & 1 == 0 {
        return 0;
    }
    return 1;
}
```

因 `==`（优先级 6）高于 `&`（优先级 5），编译器将其解析为 `a & (1 == 0)`（`int & bool`）并报 `E0202`。

**修复**：始终加括号写作 `if (a & 1) == 0 { ... }`。

## 4. 深入：完整 13 级优先级与语言对比

<details>
<summary>深入：13 级运算符优先级速查表与 C / Rust / Go 对比</summary>

| 级 | 类别 | 运算符 | 结合 |
| ---: | --- | --- | --- |
| 13 | 后缀 | `()` `[]` `.` `++` `--` `!!` `::` | 左 |
| 12 | 前缀/构造 | `-` `!` `~` `*` `&` `++` `--` `try` `sizeof()` `new` | 右 |
| 11 | 转换/检查 | `as` `is` | 左 |
| 10 | 乘除余 | `*` `/` `%` | 左 |
| 9 | 加减 | `+` `-` | 左 |
| 8 | 移位 | `<<` `>>` | 左 |
| 7 | 关系 | `<` `<=` `>` `>=` | 左 |
| 6 | 相等 | `==` `!=` | 左 |
| 5 / 4 / 3 | 位运算 | `&` / `^` / `\|` | 左 |
| 2 / 1 | 逻辑 | `&&` / `\|\|` | 左 |

| 陷阱表达式 | Zynx / C | Rust / Go |
| --- | --- | --- |
| `1 << 2 + 1` | `8`（`+` 高于 `<<`） | Rust `8`；Go `5`（`<<` 与 `*` 同级） |
| `a & 1 == 0` | `a & (1 == 0)`（Zynx 报 `E0202`） | Rust 编译错误；Go `(a & 1) == 0` |
| 整数回绕 | `+`/`-`/`*` 补码回绕；`/ 0` 与 `INT_MIN / -1` 陷阱（`101`） | Rust Debug 恐慌；Go 回绕 |

</details>

## 5. 分级练习

1. **基础**：把 `u16 x = 0x1234;` 分别取出高字节和低字节，打印 `0x12` 与 `0x34`。
   <details><summary>提示</summary>高字节 `((x as int) >> 8) & 0xFF`，低字节 `(x as int) & 0xFF`。</details>
2. **进阶**：写一个 `f32` 转 `f64` 再转回 `int` 的示例，体会截断与舍入的区别。
   <details><summary>提示</summary>对 `2.9` 执行 `as int` 会截断为 `2`。</details>
3. **排障**：检查 `if x & mask != 0` 为何报错，并改成安全写法。
   <details><summary>提示</summary>改成 `if (x & mask) != 0`。</details>

## 6. 速查表与下一站

| 操作 | 写法 |
| --- | --- |
| 显式转换 | `x as float`、`p as int`、`f as u8` |
| 安全位判断 | `(flags & mask) != 0`、`(n & 1) == 0` |
| 移位与加减混用 | `(1 << n) + 1` |
| 除以零 / `INT_MIN / -1` | 运行时安全陷阱（退出码 `101`） |

- 下一站 → [04 控制流、表达式块与 goto](04-control-flow.md)
