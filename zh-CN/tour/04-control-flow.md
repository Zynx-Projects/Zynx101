# 04 控制流、表达式块与 goto

> **一句话定位**：掌握 `if`/`else` 表达式、四种循环、表达式块尾值，以及受控的 `goto` 与 `E0214`/`E0218` 约束。 · **预计耗时**：8 分钟 · **前置**：[03 定宽数值、显式转换与优先级](03-fixed-width-and-casts.md)

## 1. 先跑起来

```zynx
import "std/io/console";

fn main() => int {
    val score = 88;
    str grade = if score >= 90 { "A" } else if score >= 80 { "B" } else { "C" };

    int sum = 0;
    for int i = 1; i <= 5; i += 1 {
        if i == 3 {
            continue;
        }
        sum += i;
    }

    val bonus = {
        val base = sum * 2;
        base + 1
    };
    printf("grade={grade} sum={sum} bonus={bonus}\n");
    return 0;
}
```

预计输出：

```text
grade=B sum=12 bonus=25
```

**动手试一试**：把 `i == 3` 处的 `continue` 改成 `break`，重新运行看 `sum` 与 `bonus` 如何变化。

## 2. 分支、循环与 `goto`

### 2.1 `if` / `else` 表达式与块尾值

`if` 条件不需要圆括号；带 `else` 且分支类型一致时，`if` 直接产出值。块中最后一条**不带分号**的表达式成为该块的值（有分号则为 `void`）。

```zynx
import "std/io/console";

fn main() => int {
    val n = -7;
    val abs_n = if n < 0 { -n } else { n };
    val tag = {
        val doubled = abs_n * 2;
        if doubled > 10 { "big" } else { "small" }
    };
    printf("abs={abs_n} tag={tag}\n");
    return 0;
}
```

预计输出：

```text
abs=7 tag=big
```

### 2.2 `loop`、`while`、C 式 `for` 与范围 `for`

Zynx 的范围 `for`（`for x : expr`）直接遍历切片 `[]T` 或字符串 `str`（产出 `u8` 字节）；整数计数请使用 C 式 `for` 或 `while`。

```zynx
import "std/io/console";

fn main() => int {
    int k = 0;
    loop {
        k += 1;
        if k == 3 { break; }
    }

    int total = 0;
    []int nums = [10, 20, 30];
    for val x : nums {
        total += x;
    }

    int ascii_sum = 0;
    for u8 ch : "AB" {
        ascii_sum += ch as int;
    }

    int w = 0;
    while w < 2 { w += 1; }
    printf("k={k} total={total} ascii_sum={ascii_sum} w={w}\n");
    return 0;
}
```

预计输出：

```text
k=3 total=60 ascii_sum=131 w=2
```

### 2.3 `goto` 标签跳转（退出作用域时按 LIFO 执行 `defer`）

`goto` 适用于跳出多层嵌套循环或集中错误处理，但禁止跳入嵌套块或跨越 `defer` 注册点。

```zynx
import "std/io/console";

fn main() => int {
    int found = -1;
    for int r = 0; r < 3; r += 1 {
        for int c = 0; c < 3; c += 1 {
            if r * 3 + c == 5 {
                found = r * 10 + c;
                goto done;
            }
        }
    }
done:
    printf("found={found}\n");
    return 0;
}
```

预计输出：

```text
found=12
```

## 3. 常见编译错误

### 3.1 循环外使用 `break` / `continue` 或非法 `goto`（`E0214`）

```zynx
// expect-error: E0214
fn main() => int {
    break;
    return 0;
}
```

未声明的标签或跳入嵌套块同样报 `E0214`。**修复**：仅在 `loop` / `while` / `for` 内使用 `break` / `continue`，并确保 `goto` 目标处于外层或同层作用域。

### 3.2 `goto` 跨越 `defer` 注册点（`E0218`）

```zynx
// expect-error: E0218
import "std/io/console";

fn main() => int {
    goto skip;
    defer println("cleanup");
skip:
    println("end");
    return 0;
}
```

**修复**：把 `defer` 移到 `goto` 之前，或用 `if` / 提前 `return` 替代跨 `defer` 的跳转。

## 4. 深入：控制流与语言对比

<details>
<summary>深入：无括号歧义与 C / Rust / Go 对比</summary>

- 在 `if`、`while`、`for`、`match` 条件位置，裸 `Name {` 优先被解析为块开始；若要在条件中写结构体字面量，必须加圆括号：`if (Node { value: 1, next: null }.value == 1) { ... }`。
- 赋值（`=`、`+=` 等）是语句而非表达式，不能写 `a = b = c;`。

| 特性 | Zynx | C | Rust | Go |
| --- | --- | --- | --- | --- |
| `if` 作表达式 | 支持（须带 `else`） | 用三元 `?:` | 支持 | 不支持 |
| 无限循环 | `loop { ... }` | `for(;;)` / `while(1)` | `loop { ... }` | `for { ... }` |
| 范围遍历 | `for x : slice` / `str` | 无 | `for x in iter` | `for _, x := range s` |
| `goto` | 支持，禁跨 `defer`（`E0218`） | 支持 | 无 | 支持，禁跳过变量声明 |

</details>

## 5. 分级练习

1. **基础**：用 C 式 `for` 计算 `1..10` 内所有偶数之和（期望 `30`）。
   <details><summary>提示</summary>`if i % 2 != 0 { continue; }` 或步长 `i += 2`。</details>
2. **进阶**：用 `if` 表达式实现 `sign(x)`，返回 `-1`、`0` 或 `1`，并用表达式块组合计算。
   <details><summary>提示</summary>`if x < 0 { -1 } else if x > 0 { 1 } else { 0 }`。</details>
3. **排障**：写一个跳出嵌套 `for` 的 `goto`，再把标签放进内层块验证 `E0214`。
   <details><summary>提示</summary>`cannot goto into nested scope` 会在编译期报错。</details>

## 6. 速查表与下一站

| 语法 | 说明 |
| --- | --- |
| `val x = if cond { a } else { b };` | 条件表达式 |
| `loop { ... break; }` | 无限循环 |
| `for int i = 0; i < n; i += 1 { ... }` | C 式计数循环 |
| `for val x : slice { ... }` / `for u8 b : s { ... }` | 遍历切片或字符串字节 |
| `goto label;` | 禁未声明/跳入嵌套块（`E0214`）及跨 `defer`（`E0218`） |

- 下一站 → [05 函数、重载、变参、默认/命名参数与解构](05-functions-and-ergonomics.md)
