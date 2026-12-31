# 07 切片、UTF-8 字符串与拥有语义

> **一句话定位**：分清 `[]T`（24B）、`str`（16B）与堆拥有 `String`/`StringBuilder`，掌握 `std/text/string` 常用 API 与 `str_free` 边界。 · **预计耗时**：10 分钟 · **前置**：[06 结构体与 this 扩展函数](06-structs-and-methods.md)

## 1. 先跑起来

```zynx
import "std/io/console";
import "std/core/mem";
import "std/text/string";
import "std/collections/vec";

fn main() => int {
    []int nums = [10, 20, 30];
    str msg = "a,b,c";
    Vec<str> parts = Vec<str>();
    split(msg, ",", &parts);
    str joined = join(parts.asSlice(), " | ");
    str replaced = replace(joined, "b", "B");

    String out = String("result=");
    out.append(replaced);
    println(out.view());
    printf("nums.len={} msg.bytes={}\n", nums.len, msg.len);

    str_free(joined);
    str_free(replaced);
    return 0;
}
```

预计输出：

```text
result=a | B | c
nums.len=3 msg.bytes=5
```

**动手试一试**：把 `msg` 改成 `"你好"`，观察 `msg.len` 为 `6`（UTF-8 字节数，而非字符数 `2`），`msg[0]` 返回 `u8` 字节值。

## 2. 切片、`std/text/string` 与所有权

### 2.1 `[]T` 切片与 `str` 字节下标

`[]T` 和 `str` 的下标默认启用边界检查，越界会向 `stderr` 打印位置并以退出码 **`101`** 终止。空切片 `[]` 必须带显式类型。

```zynx
import "std/io/console";

fn main() => int {
    []int xs = [3, 6, 9];
    []int empty = [];
    str s = "你好";
    printf("xs[1]={} empty.len={} utf8_bytes={} b0={}\n", xs[1], empty.len, s.len, s[0]);
    return 0;
}
```

预计输出：

```text
xs[1]=6 empty.len=0 utf8_bytes=6 b0=228
```

### 2.2 RAII `String` / `StringBuilder` 与数值解析格式化

`String` 和 `StringBuilder` 离开作用域时由析构函数自动释放堆内存，`view()` 返回借用切片（仅在对象存活且未修改前有效）。`parseInt`/`parseFloat` 返回 `Result`，`formatFloat` 返回堆拥有 `str`（需 `str_free`）。

```zynx
import "std/io/console";
import "std/core/mem";
import "std/core/result";
import "std/text/string";

fn main() => int {
    StringBuilder sb = StringBuilder();
    sb.append("sum=");
    sb.append_int(42);

    val n = match parseInt(" -128 ") { Ok(v) => v, Err(_) => 0 };
    val f = match parseFloat("3.25") { Ok(v) => v, Err(_) => 0.0 };
    str fs = formatFloat(f, 2);
    val head = sb.view();
    printf("{head} n={n} fs={fs}\n");
    str_free(fs);
    return 0;
}
```

预计输出：

```text
sum=42 n=-128 fs=3.25
```

### 2.3 借用 vs 堆拥有 `str` 速查

| 来源 | 所有权 | 释放方式 |
| --- | --- | --- |
| 字符串字面量、`arg_get`、`env_get`、`split` 切出的元素、`String.view()` | **借用** | **禁止** `str_free` |
| `join`、`replace`、`strDup`、`formatFloat`、`read_line_checked`（返回 `true`） | **堆拥有** | 必须 `str_free(s)`（或 `String.adoptOwned(s)` 接管） |
| `String`、`StringBuilder` | RAII 对象 | 离开作用域自动析构 |

## 3. 常见错误

### 3.1 空切片缺少类型上下文（`E0203`）

```zynx
// expect-error: E0203
fn main() => int {
    val xs = [];
    return 0;
}
```

**修复**：显式指定元素类型，例如 `[]int xs = [];`。

### 3.2 移动 `String` 后再次使用原变量（`E0252`）

```zynx
// expect-error: E0252
import "std/text/string";

fn main() => int {
    String a = String("hi");
    String b = a; // 合法转移所有权给 b（drop_flag 防止 double-free）
    return a.len() + b.len(); // E0252：use of moved value 'a'
}
```

**修复**：通过 `a.view()` 传递借用切片，或用指针共享（详见 [13 类、接口与 E0248](13-classes-and-interfaces.md)）。

## 4. 深入：24B / 16B 内存布局与语言对比

<details>
<summary>深入：<code>[]T</code> 与 <code>str</code> 的 ABI 布局及 C / Rust / Go 对比</summary>

```text
str (16B, align 8)                []T (24B, align 8)
┌──────────┬──────────┐           ┌──────────┬──────────┬──────────┐
│ *u8 ptr  │ int len  │           │ *T ptr   │ int len  │ int cap  │
│ offset 0 │ offset 8 │           │ offset 0 │ offset 8 │ offset 16│
└──────────┴──────────┘           └──────────┴──────────┴──────────┘
```

- `str` 本身不携带“是否堆分配”的标志位，因此必须按 API 契约决定是否调用 `str_free`。
- `str[i]` 返回 `u8` 字节而非 Unicode 码点；中文等 UTF-8 字符占多个字节。

| 特性 | Zynx | C | Rust | Go |
| --- | --- | --- | --- | --- |
| 切片头大小 | 24B（ptr/len/cap） | 仅指针 + 另传 len | 16B（ptr/len） | 24B（ptr/len/cap） |
| 借用字符串 | `str`（16B） | `const char*` | `&str`（16B） | `string`（16B, GC） |
| 拥有可变串 | `String` / `StringBuilder` | 手动 `malloc` | `String` | `strings.Builder` |
| 越界行为 | 安全陷阱（退出码 `101`） | UB | panic | panic |

</details>

## 5. 分级练习

1. **基础**：用 `StringBuilder` 拼接 `"Zynx"`、`"-"`、`6` 并通过 `view()` 打印。
   <details><summary>提示</summary>`sb.append("Zynx"); sb.append("-"); sb.append_int(6);`。</details>
2. **进阶**：用 `split` 拆分 `"red:green:blue"` 到 `Vec<str>`，再用 `join` 以 `", "` 拼回并释放堆串。
   <details><summary>提示</summary>`split` 输出元素为借用切片，只需对 `join` 返回值调用 `str_free`。</details>
3. **排障**：把 `formatFloat(3.14159, 3)` 的返回值先 `adoptOwned` 给 `String` 对象，确认无需再手动 `str_free`。
   <details><summary>提示</summary>`String s = String(""); s.adoptOwned(formatFloat(3.14159, 3));`。</details>

## 6. 速查表与下一站

| 操作 | 写法 |
| --- | --- |
| 拆分 / 拼接 | `split(s, sep, &vec)`、`join(slice, sep)`（后者需 `str_free`） |
| 替换 / 复制 | `replace(s, old, new)`、`strDup(s)`（均需 `str_free`） |
| 数值解析 / 格式化 | `parseInt(s)`、`parseFloat(s)`、`formatFloat(x, prec)`（需 `str_free`） |
| RAII 构建 | `String("...")`、`StringBuilder()`（自动析构） |

- 下一站 → [08 枚举、穷尽 match 与 any](08-enums-match-and-any.md)
