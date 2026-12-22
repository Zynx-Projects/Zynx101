# 第 5 课：枚举、穷尽 `match` 与 `any` 动态箱

[← 上一课](04-control-flow-and-expressions.md) | [目录](../README.md) | [下一课 →](06-option-result-and-try.md)

## 1. 学习目标与前置知识 `必学` { #goals }

- **前置知识**：[第 4 课](04-control-flow-and-expressions.md)。
- **本课目标**：
  1. 用带载荷 `enum` 建模互斥状态（和类型 / Tagged Union），避免“非法状态可表示”。
  2. 掌握 `match` 的全部 4 种模式与编译器强制穷尽性检查（`E0213`）。
  3. 理解 `any` 动态箱的内存布局（24 字节）、装箱类型范围与运行时类型解包。

> **本课新词（点开看人话解释）**：[枚举 / 和类型](glossary.md#enum) · [穷尽 `match`](glossary.md#match) · [`any` 动态箱](glossary.md#any)

---

## 2. 核心原理：和类型（Sum Type）与标签联合体 `深入` { #core-model }

在 C 里表示“可能是数字、字符串或空值”，往往要写一个 `struct { int kind; int n; char* s; }`——很容易在 `kind == INT` 时误读 `s`。Zynx 的 `enum` 把“标签”和“最多一个载荷”绑定在一起，并强制你在 `match` 中覆盖所有可能：

```text
enum Value { Nil, Int(int), Str(str) }

内存布局（按最大载荷对齐）：
[ tag: u32/i32 (4B @ 0) | pad (4B) | payload (对齐到 payload_align，最大 16B str) ]  // 无载荷枚举占 4B；Option<u8>=8B、Option<int>=16B、Result<int,str>=24B（无 niche 优化）

any 动态箱（固定 24 字节）：
[ tag (8B: 类型编号) | payload (16B: int/u8/float/bool/str) ]
```

- 构造时**必须**写枚举名前缀：`Value::Int(42)`、`Value::Nil`。
- `match` 模式中**不写**枚举名前缀：直接写 `Int(n)`、`Nil`。

---

## 3. 渐进式实战 `必学` { #hands-on }

### 示例 1：带载荷 `enum` 与穷尽 `match`

```zynx
import "std/console";

enum Token {
    Eof,
    Num(int),
    Word(str),
    Flag(bool),
}

fn describe(Token tok) => str {
    return match tok {
        Eof => "end of input",
        Num(n) => {
            if n == 0 { "zero" } else { "number" }
        },
        Word(w) => w,
        Flag(b) => if b { "true-flag" } else { "false-flag" },
    };
}

fn main() => int {
    printf("{}\n", describe(Token::Eof));
    printf("{}\n", describe(Token::Num(0)));
    printf("{}\n", describe(Token::Word("zynx")));
    printf("{}\n", describe(Token::Flag(true)));
    return 0;
}
```

预计输出：

```text
end of input
zero
zynx
true-flag
```

### 示例 2：字面量匹配、通配 `_` 与 `any` 运行时解包

`any` 支持将 5 种基本类型（`int`、`u8`、`float`、`bool`、`str`）自动装箱，再用 `Type name` 模式做运行时匹配。`std/console::printf(str, ...any)` 底层正是用它实现异构打印！

```zynx
import "std/console";

fn formatAny(any v) => str {
    return match v {
        int n => if n > 0 { "pos-int" } else { "nonpos-int" },
        u8 b => "byte",
        float f => "float",
        bool flag => if flag { "yes" } else { "no" },
        str s => s,
    };
}

fn classifyCode(int code) => str {
    return match code {
        0 => "ok",
        1 => "err",
        101 => "runtime-trap",
        _ => "other",
    };
}

fn main() => int {
    any a1 = 42;
    any a2 = "hello";
    any a3 = 7 as u8;
    any a4 = 3.14;
    any a5 = true;
    printf("{} {} {} {} {}\n", formatAny(a1), formatAny(a2), formatAny(a3), formatAny(a4), formatAny(a5));
    printf("{}\n", classifyCode(101));
    return 0;
}
```

预计输出：

```text
pos-int hello byte float yes
runtime-trap
```

> 穷尽性铁律：
> - 匹配 `enum`：必须列出全部变体，或包含 `_`。
> - 匹配 `any`：必须同时覆盖 `int`、`u8`、`float`、`bool`、`str` 全部 5 种类型，或包含 `_`。
> - 匹配整数 / 浮点 / 字符串 / 布尔字面量：必须包含 `_`。

---

## 4. 底层原理与限制 `深入` { #under-the-hood }

- **模式语法（4 种）**：
  1. `_` 通配符
  2. `Type ident`（用于 `any` 运行时解包）
  3. `IDENT` 或 `IDENT(binding)`（枚举变体；若 scrutinee 不是枚举且无匹配变体，则绑定整个值）
  4. 字面量（`INT`、`FLOAT`、`STRING`、`true`、`false`、`null`）
- **当前不支持**：嵌套模式（如 `Some(Ok(x))`）、范围模式（`1..10`）和 `|` 或模式。遇到多层枚举时使用嵌套 `match` 或拆分辅助函数。
- **每个枚举变体最多一个载荷值**：如需多个字段，可先定义为 `struct` 再作为单个载荷放入变体（例如 `Rect(RectData)`）。
- 枚举至少要有一个变体（空枚举报 `E0212`），且禁止按值无限递归（`E0212`）。

---

## 5. 常见报错与排查实录 `必学` { #common-errors }

```text
error[E0213]: non-exhaustive match expression
```
- **原因**：新增了一个枚举变体后忘了在 `match` 里补分支，或 `any` 少写了 `u8` / `float` 之一。
- **建议**：对枚举尽量**不要**滥用 `_ =>`，这样以后新增变体时编译器会准确提醒你每一处需要处理的地方！

```text
error[E0211]: invalid enum constructor
```
- **原因**：构造变体时漏写 `EnumName::` 前缀，或给无载荷变体传了参数。

---

## 6. 横向对比与分级练习 `选学` { #comparison-and-exercises }

| 语言 | 和类型 | 穷尽检查 | `any` 解包 |
| --- | --- | --- | --- |
| **Zynx** | `enum`（单载荷） | 编译期强制 `E0213` | `match` 内置 5 类型 |
| **C** | 手写 `struct + union` | 无 | `void*` 无类型标签 |
| **Rust** | `enum`（多字段/嵌套模式） | 编译期强制 | `Box<dyn Any>` downcast |

### 练习
1. **入门**：定义 `enum Op { Num(int), Neg(int), Double(int) }`，用 `match` 实现求值函数（若想表达递归 AST 节点，需用 `*Expr` 指针打破按值无限大小环 `E0212`）。
2. **进阶**：写一个 `printAnyTag(any v)` 函数，打印类型名与对应值（嵌套调用 `printf`）。
3. **挑战**：写 `enum Shape { Circle(float), Rect(RectSize) }`（先定义 `struct RectSize { float w; float h; }`），计算面积。

<details>
<summary>参考思路（点击展开）</summary>

- 挑战题中 `Rect(r) => r.w * r.h`，`Circle(rad) => 3.141592653589793 * rad * rad`（第 17 课引入 `std/math::PI`）。

</details>

---

## 7. 本课速查卡 `必学` { #cheat-sheet }

| 操作 | 写法 |
| --- | --- |
| 构造 | `Enum::Variant` / `Enum::Variant(val)` |
| 匹配 | `match x { Variant(v) => expr, _ => fallback }` |
| `any` 必覆盖类型 | `int`、`u8`、`float`、`bool`、`str` |
| 关键错误码 | `E0211`（构造错）、`E0212`（空/递归）、`E0213`（不穷尽） |
| 下一步 | [第 6 课：`Option<T>`、`Result<T, E>`、`try` 与 `!!`](06-option-result-and-try.md) |

---

[← 上一课](04-control-flow-and-expressions.md) | [目录](../README.md) | [下一课：`Option<T>`、`Result<T, E>`、`try` 与 `!!` →](06-option-result-and-try.md)

## `match` 模式陷阱与边界 `深入` { #supplement-notes }

- **裸标识符拼写陷阱**：当 `match` 的分支模式写作 `IDENT` 且与枚举变体名不匹配（或 scrutinee 不是枚举）时，`sema` 会把它当作**捕获整个值的变量绑定**而不会报错——变体名拼写错误会被静默绑定！写完 `match` 后务必确认分支覆盖符合预期。
- **不支持的 `match` 特性**：无 guard（`if` 守卫）、无嵌套模式、无范围模式、无 `|` 或模式；重复分支检查不做完整去重保证。
- **浮点字面量匹配**：按 IEEE-754 位/数值相等语义匹配，请勿依赖匹配 `NaN`（改用显式判定与 `_` 通配分支）。
