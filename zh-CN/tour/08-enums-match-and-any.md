# 08 枚举、穷尽 match 与 any

> **一句话定位**：掌握带载荷 `enum`、编译期穷尽性 `match`（`E0213`），以及 24B 动态装箱类型 `any` 的类型匹配。 · **预计耗时**：8 分钟 · **前置**：[07 切片、UTF-8 字符串与拥有语义](07-slices-and-strings.md)

## 1. 先跑起来

```zynx
import "std/io/console";

enum Value {
    Nil,
    Int(int),
    Str(str),
}

fn describe(Value v) => str {
    return match v {
        Nil => "nil",
        Int(n) => if n >= 0 { "pos/zero" } else { "neg" },
        Str(_) => "text",
    };
}

fn main() => int {
    val a = Value::Int(42);
    val b = Value::Str("ok");
    val c = Value::Nil;
    printf("{} | {} | {}\n", describe(a), describe(b), describe(c));
    return 0;
}
```

预计输出：

```text
pos/zero | text | nil
```

**动手试一试**：把 `Value::Int(-3)` 传给 `describe`，再尝试删掉 `Nil => "nil",` 分支看看 `E0213` 报错。

## 2. 枚举、模式与 `any`

### 2.1 构造须带枚举名，模式省略枚举名

变体最多带一个载荷。构造时**必须**写 `Enum::Variant`，`match` 模式中不写枚举名，直接匹配变体名或 `Variant(binding)`。

```zynx
import "std/io/console";

enum Event {
    Quit,
    Code(int),
    Msg(str),
}

fn handle(Event ev) => void {
    match ev {
        Quit => println("quit"),
        Code(c) => printf("code={c}\n"),
        Msg(text) => printf("msg={text}\n"),
    }
}

fn main() => int {
    handle(Event::Code(200));
    handle(Event::Msg("ready"));
    handle(Event::Quit);
    return 0;
}
```

预计输出：

```text
code=200
msg=ready
quit
```

### 2.2 `any` 动态装箱与类型匹配

`any`（24B）支持把 `int`、`u8`、`float`、`bool`、`str` 自动装箱，并在 `match` 中用 `Type name => ...` 运行时解包。穷尽匹配必须覆盖全部 5 种类型或添加 `_` 通配符。

```zynx
import "std/io/console";

fn show_any(any v) => void {
    match v {
        int n => printf("int:{n}\n"),
        u8 b => printf("u8:{b}\n"),
        float f => printf("float:{f%.1}\n"),
        bool ok => printf("bool:{ok}\n"),
        str s => printf("str:{s}\n"),
    }
}

fn main() => int {
    show_any(7);
    show_any('A');
    show_any(2.5);
    show_any(true);
    show_any("zynx");
    return 0;
}
```

预计输出：

```text
int:7
u8:65
float:2.5
bool:true
str:zynx
```

> `match` 同样支持整数字面量（含 `-9223372036854775808`）、浮点、布尔、字符串与 `null` 模式；暂不支持嵌套模式、范围模式或 `|` 或模式。

## 3. 常见编译错误

### 3.1 `enum` 的 `match` 不穷尽（`E0213`）

```zynx
// expect-error: E0213
enum Color { Red, Green, Blue }

fn code(Color c) => int {
    return match c {
        Red => 1,
        Green => 2,
    };
}

fn main() => int {
    return code(Color::Red);
}
```

**修复**：补齐 `Blue => 3,` 分支，或添加通配分支 `_ => 0,`。

### 3.2 `any` 缺少类型分支（`E0213`）

```zynx
// expect-error: E0213
fn kind(any v) => int {
    return match v {
        int _ => 1,
        str _ => 2,
    };
}

fn main() => int {
    return kind(1);
}
```

**修复**：补全 `u8`、`float`、`bool` 三个分支，或加上 `_ => 0,` 兜底。

## 4. 深入：ABI 内存布局与语言对比

<details>
<summary>深入：<code>enum</code> 与 <code>any</code> 的内存布局及 C / Rust / Go 对比</summary>

```text
enum (无载荷: 4B tag；有载荷: align_up(payload_off + max_payload, align))
┌──────────┬──────────────┬─────────────────────────┐
│ i32 tag  │ padding      │ max payload (union)     │
│ offset 0 │ (按载荷对齐)  │ offset align_up(4, a)   │
└──────────┴──────────────┴─────────────────────────┘

any (24B, align 8; tag: 0=int, 1=u8, 2=float, 3=bool, 4=str)
┌──────────┬────────────────────────────────────────┐
│ int tag  │ payload (16B: scalar 或 str {ptr,len}) │
│ offset 0 │ offset 8..24                           │
└──────────┴────────────────────────────────────────┘
```

| 特性 | Zynx | C | Rust | Go |
| --- | --- | --- | --- | --- |
| 带载荷枚举 | 原生 `enum` | 需手写 `struct` + `union` | 原生 `enum` | 无（需接口模拟） |
| 穷尽性检查 | 编译期 `E0213` | `-Wswitch` 警告 | 编译期报错 | 无 |
| 动态装箱 | 固定 24B `any`（5 类原语） | `void*`（无标签） | `Box<dyn Any>` | `any`（16B 接口对） |

</details>

## 5. 分级练习

1. **基础**：定义 `enum Shape { Dot, Circle(float), Square(float) }`，写函数返回面积（`Dot` 为 `0.0`）。
   <details><summary>提示</summary>`Circle(r) => 3.14159 * r * r`、`Square(s) => s * s`。</details>
2. **进阶**：写一个 `to_int(any v) => int` 函数，把 `int`、`u8`、`float`、`bool` 转为整数，`str` 返回其字节长度 `s.len`。
   <details><summary>提示</summary>`bool ok => if ok { 1 } else { 0 }`，`str s => s.len`。</details>
3. **排障**：把 `match v { Value::Int(n) => n }` 改成合法模式语法。
   <details><summary>提示</summary>`match` 模式不带枚举名前缀，写成 `Int(n) => n`。</details>

## 6. 速查表与下一站

| 写法 | 说明 |
| --- | --- |
| `enum E { A, B(int) }` | 定义带可选单载荷枚举 |
| `E::B(42)` | 构造（须带枚举名） |
| `match e { A => 0, B(x) => x }` | 穷尽匹配（漏项报 `E0213`） |
| `match a { int n => ..., _ => ... }` | 解包 24B `any`（5 类原语） |

- 下一站 → [09 Option<T>、Result<T, E>、try 与 !!](09-option-result-and-try.md)
