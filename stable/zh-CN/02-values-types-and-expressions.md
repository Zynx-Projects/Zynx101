# 第 2 课：值、原始类型、字面量与表达式

## 1. 学习目标与前置知识 `必学` { #goals }

- **前置知识**：[第 1 课](01-first-program.md)。
- **本课目标**：
  1. 掌握 Zynx 的核心原始类型与精确字节尺寸（64 位目标）。
  2. 熟记全部字面量规则与限制（十六进制、`_` 分隔、`\xNN` 转义、不支持 `0b`/`0o` 与 `-2^63` 直接字面量）。
  3. 分清可变变量、`val` 不可变绑定、隐式变量声明与 `--strict`（`E0243`）。
  4. 准确预测 13 级运算符优先级与算术回绕/陷阱语义。

> **本课新词（点开看人话解释）**：[作用域](glossary.md#scope) · [类型推断](glossary.md#type-inference) · [`any` 动态箱](glossary.md#any)

---

## 2. 核心原理：内存中的原始值 `必学` { #core-model }

Zynx 所有默认目标（`windows-x64`、`linux-x64`、`macos-arm64`）都是 **64 位架构**。不同类型占用的字节数是完全确定的：

```text
int   (8B): [ b0 b1 b2 b3 b4 b5 b6 b7 ]   64 位有符号补码整数
float (8B): [ b0 b1 b2 b3 b4 b5 b6 b7 ]   IEEE-754 双精度浮点
u8    (1B): [ b0 ]                        0..255 无符号字节
bool  (1B): [ 00 或 01 ]                  布尔真假
str  (16B): [ ptr: *u8 (8B) | len: int (8B) ]   UTF-8 字节视图
any  (24B): [ tag (8B) | payload (16B) ]        运行时带标签通用箱（用法见第 5 课）
```

- `int` 的 `+`、`-`、`*`、移位采用**二进制补码回绕**（不会触发溢出陷阱）。
- `u8` 算术回绕并截断到模 `256`。
- 整数除法 `/`、取余 `%` **默认带运行时安全检查**：除零或 `INT_MIN / -1` 触发安全陷阱（stderr 写消息并以 **`101`** 退出；`--unchecked` 可关闭）。

---

## 3. 变量声明：`int x`、`val` 与隐式声明 `必学` { #declarations }

Zynx 提供 4 种变量写法：

```zynx
import "std/console";

fn main() => int {
    int qty = 3;                 // 显式类型、可变
    val int unitPrice = 12;      // 显式类型、不可变
    val tax = 2;                 // 类型推断、不可变
    int subtotal = qty * unitPrice;  // 推荐显式声明；若省略类型写作 `subtotal = ...;`（隐式声明）在 --strict 下报 E0243

    qty = qty + 1;               // 合法：qty 可变
    subtotal += tax;             // 复合赋值

    printf("qty={} subtotal={}\n", qty, subtotal);
    return 0;
}
```

预计输出：

```text
qty=4 subtotal=38
```

> 关键区别：`val` 修饰的是**绑定不可重新赋值**（重新赋值报 `E0204`）。如果写 `x = expr;`，语义分析器会先在当前作用域链查找 `x`：找到了就是赋值，找不到才在默认模式下当作隐式局部变量声明。

在工程代码中推荐开启 `zynxc build --strict ...`：它能把拼写错误（例如把 `count` 写成 `conut = 2;`）直接拦截为 `E0243`，并在编辑距离 ≤ 2 时给出 `did you mean 'count'?` 建议。

---

## 4. 字面量规则与 43 个关键字 `必学` { #literals-and-keywords }

### 字面量速查

| 类别 | 合法示例 | 规则与限制 |
| --- | --- | --- |
| 整数 | `42`、`1_000_000`、`0xFF_00`、`0b1010`、`0o755` | 十进制、`0x`/`0X`、`0b`/`0B`、`0o`/`0O`；允许 `_` 分隔；`0.5.0` 起支持直接写 `-9223372036854775808`（裸 `9223372036854775808` 仅限 `u64`） |
| 字符 | `'a'`、`'\n'`、`'\x41'` | `0.5.0` 起支持单字节 ASCII/转义字符字面量（默认 `u8`，可按整数期望类型推断；禁止空、多字节与 Unicode `'\u{...}'`，报 `E0004`） |
| 浮点 | `1.5`、`1e9`、`1.5e-3` | 小数点后必须紧跟数字；必须有限 |
| 字符串 | `"hello\n"`、`"\x41"` | 双引号 UTF-8；支持 `\\` `\"` `\'` `\n` `\r` `\t` `\0` `\xNN`；禁止裸换行 |
| 布尔 / 空 | `true`、`false`、`null` | 保留字；不支持 raw string |

> `0.5.0` 起可直接书写 `int minInt = -9223372036854775808;`（`INT_MIN`）。裸十进制 `9223372036854775808`（无负号）仅在期望类型为 `u64` 时合法，否则报 `E0005`。

### 示例：`0b`、`0o`、单字节字符与 `INT_MIN`（`0.5.0`）

```zynx
import "std/console";

fn main() => int {
    int mask = 0b1010_0101;
    int mode = 0o755;
    u8 ch = 'A';
    int code = 'Z';
    int minInt = -9223372036854775808;
    printf("mask={} mode={} ch={} code={} minInt={}\n", mask, mode, ch, code, minInt);
    return 0;
}
```

预计输出：

```text
mask=165 mode=493 ch=65 code=90 minInt=-9223372036854775808
```

### 43 个保留字一览

- **核心（28 个）**：`import` `fn` `struct` `enum` `match` `defer` `return` `if` `else` `loop` `while` `for` `goto` `break` `continue` `val` `true` `false` `null` `as` `sizeof` `int` `u8` `float` `bool` `str` `void` `any`
- **OOP / 链接 / 错误传播（15 个）**：`class` `interface` `pub` `private` `protected` `virtual` `override` `static` `this` `super` `new` `delete` `is` `link` `try`

`extern`、`export`、`repr`、`error`、`Fn` 以及定宽类型 `i8`–`u64`/`f32`/`f64` **都不是保留字**，因此不会占用普通变量名。

---

## 5. 运算符优先级（实战演示） `必学` { #precedence }

Zynx 共有 13 级优先级（完整表格见[附录 A](appendix-a-grammar-and-cli.md)）。两个最容易踩坑的地方：
1. **一元运算符高于 `as`**：`-x as int` 解析为 `(-x) as int`。
2. **赋值是语句而非表达式**：不能写 `a = b = c;`。
3. **逻辑 `&&` / `||` 短路求值**，且优先级低于比较 `==` / `<` 和按位 `&` / `|`。
4. **移位 `<<` / `>>` 低于加减 `+` / `-`**：`1 << 2 + 1` 等价于 `1 << (2 + 1)`（结果为 `8` 而非 `5`），混用务必加括号。

```zynx
import "std/console";

fn main() => int {
    int a = 6;
    int b = 3;
    int p1 = a + b * 2;        // 12，乘法高于加法
    int p2 = (a + b) * 2;      // 18，显式括号
    int bits = 1 | 2 & 3;      // 3，按位与(&) 高于按位或(|)
    bool sc = (b != 0) && (a / b == 2); // 短路安全除法
    u8 wrap = (255 as u8) + (2 as u8);  // 模 256 回绕 -> 1
    str hex = "\x41\x42\x43";  // "ABC"

    printf("p1={} p2={} bits={} sc={} wrap={} hex={}\n", p1, p2, bits, sc, wrap, hex);
    return 0;
}
```

预计输出：

```text
p1=12 p2=18 bits=3 sc=true wrap=1 hex=ABC
```

---

## 6. 底层原理与编译器视角 `深入` { #under-the-hood }

- **词法阶段**：共享词法器把源代码切成 `Token` 流，同时无损保留注释 trivia（供 `zxfmt` 与 `zxdoc` 使用）。`\xNN` 在词法阶段生成 Unicode 标量 `U+00NN` 并编码为 UTF-8 字节序列。
- **语义阶段**：所有表达式节点都在全局 arena 中记录推断类型。遇到 `a / b` 且未传 `--unchecked` 时，代码生成器会插入除零与 `INT_MIN / -1` 检查分支。
- **为什么 `assign` 不是表达式？** 禁止 `if (x = 1)` 直接根除了 C 语言里最著名的 `=` 与 `==` 误写 bug，也简化了表达式求值顺序分析。

---

## 7. 常见报错与排查实录 `必学` { #common-errors }

```text
error[E0204]: cannot assign to immutable binding 'tax'
```
- **修复**：去掉 `val` 声明为可变变量，或新建另一个绑定保存新值。

```text
error[E0243]: implicit variable declaration 'conut' is forbidden in --strict mode (did you mean 'count'?)
```
- **修复**：修正拼写为 `count`，或显式写出类型 `int conut = ...;`。

```text
error[E0005]: invalid integer literal
```
- **原因**：写了 `0b1010`、`0o755` 或超过 `i64::MAX` 的十进制字面量。

```text
panic: division by zero
```
- **说明**：运行期退出码为 `101`，属于安全陷阱，不会执行 `defer` 与析构函数；需要可恢复检查时先判断 `b == 0` 或返回 `Result<int, E>`。

---

## 8. 分级练习 `选学` { #exercises }

1. **入门**：写一个商品小票程序：单价、数量、折扣用 `val` 与可变变量混合声明，用 `printf` 打印明细和总价。
2. **进阶**：验证 `u8` 溢出回绕与 `int` 乘除法，尝试写出 `INT_MIN`（不使用非法字面量）并安全检查除数为 `-1`。
3. **挑战**：写一段故意混用 `&`、`==`、`&&` 的表达式，先手算结果再用 `zynxc run` 验证，最后加 `--strict` 编译检查所有隐式声明。

<details>
<summary>参考思路（点击展开）</summary>

- `0.5.0` 起可直接写 `int minInt = -9223372036854775808;`；做除法前先判断 `if b == 0 || (a == minInt && b == -1)` 即可避免 `101` 陷阱。
- `&&` 低于 `==`，`==` 低于 `+`，而按位 `&` 低于 `==`！写 `a & 1 == 0` 会被解析成 `a & (1 == 0)`——务必加括号写成 `(a & 1) == 0`。

</details>

---

## 9. 本课速查卡 `必学` { #cheat-sheet }

| 主题 | 结论 |
| --- | --- |
| 默认数值类型 | `int` (8B 有符号)、`u8` (1B 无符号)、`float` (8B IEEE-754) |
| 变量声明 | `int x = 1;` / `val x = 1;` / `val int x = 1;` / 隐式 `x = 1;`（`--strict` 禁） |
| 整数字面量 | 十进制 / `0x` / `0b` / `0o`，支持 `_`（`0.5.0` 起） |
| 安全陷阱 | `/` `%` 除零与 `INT_MIN / -1` → 退出码 `101` |
| 下一步 | [第 3 课：定宽数值类型、显式转换与位运算](03-fixed-width-and-casts.md) |

---

## 补充语义陷阱（隐式声明、`++`/`--`、移位与浮点特殊值） `深入` { #supplement-notes }

- **隐式声明在嵌套块中的行为**：在 `{ ... }` 内写 `x = 1;` 时，`sema` 沿作用域链向外查找——**若外层已存在 `x`，则直接修改外层变量；若不存在，才在当前块新建局部变量 `x`**。因此极易因拼写错误误改外层变量或意外遮蔽；工程代码务必开启 `--strict`（`E0243`）。
- **前/后缀 `++` 与 `--`**：均要求可变左值（对 `val` 报 `E0204`，非左值报 `E0205`）；标准库源码中常见 `i++` / `++i`，推荐优先用清晰的 `i += 1;`。
- **移位越界**：64 位整数移位量 `< 0` 或 `>= 64` 属于平台指令行为（未做运行时陷阱检查），务必自行限制在 `0..63`。
- **浮点溢出与 `NaN`/`inf`**：过大字面量（如 `1e999`）须为有限值（否则词法/语义拒收）；运行时除以 `0.0` 或溢出可产生 IEEE-754 `inf` / `NaN`，且 `NaN != NaN` 恒为 `true`。
