# 02 变量、原始类型与字面量

> **一句话定位**：掌握 Zynx 的 5 种常用原始类型、`val` 与隐式声明、`--strict` 的 `E0243`、全部字面量与 43 个关键字。 · **预计耗时**：8 分钟 · **前置**：[01 控制台 I/O 与统一 printf](01-console-and-printf.md)

## 1. 先跑起来

```zynx
import "std/io/console";

fn main() => int {
    val int limit = 1_000;
    val mask = 0b1010_0101;
    val perm = 0o755;
    val min_i64 = -9223372036854775808;
    u8 ch = 'a';
    float ratio = 1.5e-2;
    bool ready = true;
    str label = "ok";

    printf("limit={limit} mask={mask} perm={perm}\n");
    printf("min={min_i64} ch={ch} ratio={ratio%.3} ready={ready} label={label}\n");
    return 0;
}
```

预计输出：

```text
limit=1000 mask=165 perm=493
min=-9223372036854775808 ch=97 ratio=0.015 ready=true label=ok
```

**动手试一试**：把 `min_i64` 改成 `u64 top = 9223372036854775808;`，再用 `printf("%u\n", top)` 打印验证。

## 2. 变量声明与字面量

### 2.1 三种声明与 `val` 不可变

| 写法 | 可变性 | 类型来源 | 说明 |
| --- | --- | --- | --- |
| `val int x = 1;` / `val x = 1;` | 不可变 | 显式 / 推断 | 推荐默认使用 `val` |
| `int x = 1;` | 可变 | 显式 | 可重新赋值、`++` / `--` |
| `x = 1;` | 可变 | 推断（隐式声明） | 当前作用域无 `x` 时新建；`--strict` 下报 `E0243` |

```zynx
import "std/io/console";

fn main() => int {
    val base = 10;
    count = 1;       // 隐式声明（默认模式允许）
    count += base;   // count 已存在，执行赋值
    printf("count={count}\n");
    return 0;
}
```

预计输出：

```text
count=11
```

### 2.2 原始类型与 `INT_MIN` / `u64` 边界

| 类型 | 大小 | 说明 |
| --- | ---: | --- |
| `int` | 8B | 64 位有符号补码整数（等价 `i64`） |
| `u8` | 1B | 8 位无符号字节（字符字面量默认类型） |
| `float` | 8B | IEEE-754 双精度浮点（等价 `f64`） |
| `bool` | 1B | `true` / `false` |
| `str` | 16B | UTF-8 字节切片 `{ *u8 ptr, int len }` |

> 其他核心占位类型：`void`（0B 无值）、`any`（24B 动态标签值，见 [08 枚举、match 与 any](08-enums-match-and-any.md)）。

### 2.3 全部字面量规则

```zynx
import "std/io/console";

fn main() => int {
    val bin = 0b1111_0000;
    val oct = 0o644;
    val hex = 0xDEAD_BEEF;
    val neg_min = -9223372036854775808;
    u64 hi = 9223372036854775808; // 裸正 2^63 仅在 u64 上下文合法
    u8 nl = '\n';
    u8 hex_ch = '\x41';
    str utf8 = "你好\x21";

    printf("bin={bin} oct={oct} hex=%#x\n", hex);
    printf("min={neg_min} hi=%u nl={nl} ch=%c utf8={utf8} bytes={}\n", hi, hex_ch, utf8.len);
    return 0;
}
```

预计输出：

```text
bin=240 oct=420 hex=0xdeadbeef
min=-9223372036854775808 hi=9223372036854775808 nl=10 ch=A utf8=你好! bytes=7
```

- 整数支持十进制、`0b`/`0B`、`0o`/`0O`、`0x`/`0X` 以及 `_` 分隔符；`-9223372036854775808` 由解析器直接折叠为 `INT_MIN`（含 `match` 模式）。
- 字符字面量 `'a'`、`'\n'`、`'\x41'` 为**单字节**，默认类型 `u8`；不支持空字符 `''`、多字符 `'ab'` 或 Unicode `'\u{...}'`。
- 字符串支持 `\\`、`\"`、`\'`、`\n`、`\r`、`\t`、`\0`、`\xNN` 以及 Unicode 转义 **`\uXXXX`** / **`\u{H...}`**（禁止代理项与越界码点，报 `E0004`）。
- 原生支持 Rust 风格多行原始字符串 **`r"..."`** 与 **`r#"..."#`**（最多 255 个 `#` 定界，不解释反斜杠转义，可跨行）：

```zynx
import "std/io/console";

fn main() => int {
    str raw = r#"path = C:\zynx\std, quote = "ok""#;
    str uni = "\u{1F600} \u0041";
    printf("{raw}\n{uni}\n");
    return 0;
}
```

## 3. 常见编译错误

### 3.1 `--strict` 拦截隐式变量声明（`E0243`）

```zynx
// expect-error: E0243
// flags: --strict
import "std/io/console";

fn main() => int {
    val count = 1;
    conut = 2; // 拼写错误触发 E0243 并提示 count
    return count;
}
```

典型报错：

```text
error[E0243]: implicit variable declaration 'conut' is forbidden under --strict; did you mean 'count'?
```

**修复**：修正拼写为 `count = 2;`（若 `count` 需修改，去掉 `val`），或显式写出新变量类型。

### 3.2 裸正 `9223372036854775808` 溢出有符号 `int`（`E0005`）

```zynx
// expect-error: E0005
import "std/io/console";

fn main() => int {
    val x = 9223372036854775808;
    println("unreachable");
    return 0;
}
```

**修复**：需要最小有符号整数时直接写 `-9223372036854775808`；需要无符号 `2^63` 时显式声明 `u64 x = 9223372036854775808;`。

## 4. 深入：43 个关键字与语言对比

<details>
<summary>深入：43 个保留字全清单与 C / Rust / Go 对比</summary>

- **基础关键字（28）**：`import` `fn` `struct` `enum` `match` `defer` `return` `if` `else` `loop` `while` `for` `goto` `break` `continue` `val` `true` `false` `null` `as` `sizeof` `int` `u8` `float` `bool` `str` `void` `any`
- **OOP / 链接 / 错误传播关键字（15）**：`class` `interface` `pub` `private` `protected` `virtual` `override` `static` `this` `super` `new` `delete` `is` `link` `try`
- `i8`/`i16`/`i32`/`i64`/`u16`/`u32`/`u64`/`f32`/`f64`、`where`、`async`/`await`、`Fn` **不是**保留字，均在语义层或上下文中解析。

| 特性 | Zynx | C | Rust | Go |
| --- | --- | --- | --- | --- |
| 默认不可变 | `val x = 1;` | `const int x = 1;` | `let x = 1;` | 无（仅常量 `const`） |
| 隐式声明 | 默认允许，`--strict` 禁 `E0243` | 禁止 | 禁止 | `x := 1` |
| `INT_MIN` 写法 | 直接写 `-9223372036854775808` | 通常需 `INT64_MIN` | `-9223372036854775808i64` | `-9223372036854775808` |
| 字符字面量 | 单字节 `'a'` (`u8`) | `int` | 4B Unicode `char` | 4B `rune` |

</details>

## 5. 分级练习

1. **基础**：分别用 `0b`、`0o`、`0x` 表示整数 `42` 并用 `printf` 验证三者相等。
   <details><summary>提示</summary>`0b10_1010`、`0o52`、`0x2A`。</details>
2. **进阶**：写一个带 `--strict` 编译的程序，声明可变 `u8 c = 'A';` 并加 `32` 转换成小写 `'a'` 打印。
   <details><summary>提示</summary>显式写 `u8 c = 'A'; c += 32;`，用 `%c` 打印。</details>
3. **排障**：把 `val s = "hi";` 后的 `s` 改赋值，观察报出的不可变错误码（`E0204`）。
   <details><summary>提示</summary>`val` 声明禁止重新赋值或 `++`/`--`。</details>

## 6. 速查表与下一站

| 概念 | 写法 |
| --- | --- |
| 不可变 / 可变 | `val x = 1;` / `int x = 1;` |
| 严格模式 | `zynxc build --strict file.zx -o out`（禁隐式声明 `E0243`） |
| 进制字面量 | `0b1010`、`0o755`、`0xFF`、`1_000_000` |
| 极值字面量 | `-9223372036854775808`（`int`）、`u64 x = 9223372036854775808;` |

- 下一站 → [03 定宽数值、显式转换与优先级](03-fixed-width-and-casts.md)
