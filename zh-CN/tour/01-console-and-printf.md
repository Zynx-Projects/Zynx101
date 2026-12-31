# 01 控制台 I/O 与统一 printf

> **一句话定位**：掌握 `std/io/console` 的标准输出、标准错误、统一 `printf` 格式化与带 EOF 区分的行输入。 · **预计耗时**：8 分钟 · **前置**：[02 Hello World 与运行机制](../get-started/02-hello-world.md)

## 1. 先跑起来

```zynx
import "std/io/console";

fn main() => int {
    val name = "Zynx";
    val ver = 6;
    val pi = 3.14159;

    println("hello from console");
    printf("lang = {name}, minor = {ver}, pi = {pi%.2}\n");
    printf("hex = %#x, pad = %04d, literal = {{ok}} 100%%\n", 255, 7);
    eprintln("warn: sample message on stderr");
    return 0;
}
```

预计输出（`stdout`）：

```text
hello from console
lang = Zynx, minor = 6, pi = 3.14
hex = 0xff, pad = 0007, literal = {ok} 100%
```

预计输出（`stderr`）：

```text
warn: sample message on stderr
```

**动手试一试**：把 `{pi%.2}` 改为 `{pi%.4}`，再把 `%#x` 改为 `%X`，观察小数位数和十六进制大小写的变化。

## 2. 核心 API 与统一 `printf` 规则

### 2.1 `print` / `println` / `eprint` / `eprintln`

`std/io/console` 不依赖编译器内置关键字，全部 I/O 通过 `import "std/io/console";` 按需引入。原生后端直接写入 OS 流（无缓冲，`flush_stdout()` / `flush_stderr()` 为兼容空操作）。

```zynx
import "std/io/console";

fn main() => int {
    print("A");
    print("B");
    println("C");
    eprint("err:");
    eprintln("done");
    return 0;
}
```

预计输出（`stdout`）：

```text
ABC
```

### 2.2 `printf` 的 6 种占位符与转义

`std/io/console` 提供 `printf(any v)`（单参打印动态值或运行时 `str`）和 `printf(str fmt, ...any args)`。当格式串含 `{` / `}` / `%` 时，语义阶段统一校验：

| 写法 | 含义 | 示例输出 |
| --- | --- | --- |
| `{name}` | 具名变量插值（编译期解析） | `x = 42` |
| `{}` | 位置占位符，依次消耗尾部实参 | `sum = 7` |
| `{%spec}` / `{name%spec}` | 带 C 说明符的占位符；省略转换符如 `{%.2}` 等价 `%.2f` | `3.14` |
| `%spec` | 裸 C 说明符（`d`/`i`/`u`/`x`/`X`/`o`/`f`/`F`/`g`/`G`/`s`/`c`/`p`/`b`） | `0xff` |
| `{{` / `}}` | 输出字面 `{` / `}` | `{ok}` |
| `%%` | 输出字面 `%` | `100%` |

```zynx
import "std/io/console";

fn main() => int {
    val count = 12;
    val ratio = 0.875;
    printf("count = {count}, ratio = {%.2}\n", ratio);
    printf("bool = %b, char = %c, oct = %#o\n", true, 65, 16);
    printf(count);
    println("");
    return 0;
}
```

预计输出：

```text
count = 12, ratio = 0.88
bool = true, char = A, oct = 020
12
```

> 提示：无 `%` 说明符时若混用 `{name}` 与 `{}`，编译器会发出 `W0201`（建议统一使用 `{name}`）；带 `%` 时混用不触发该警告。

### 2.3 行输入 `read_line_checked` 与所有权

`read_line_checked() => (bool, str)` 能区分**立即 EOF** `(false, "")` 与**空行** `(true, "")`。成功时（`ok == true`）返回的 `str` 是堆分配所有权，使用后需调用 `str_free(line)` 释放（`read_line()` / `input()` 同理；失败返回 `false` 时是静态空串，不应释放）。

```zynx
import "std/io/console";
import "std/core/mem";

fn main() => int {
    val (ok, line) = read_line_checked();
    if !ok {
        eprintln("EOF");
        return 0;
    }
    println(line);
    str_free(line);
    return 0;
}
```

> 若通过管道输入 `hi\n`，输出 `hi`；若直接关闭 `stdin`（EOF），向 `stderr` 输出 `EOF`。

## 3. 常见编译错误与警告

### 3.1 多参 `printf` 使用非常量格式串（`E0202`）

```zynx
// expect-error: E0202
import "std/io/console";

fn main() => int {
    str fmt = "v = {}\n";
    printf(fmt, 42);
    return 0;
}
```

**修复**：多参 `printf(fmt, ...)` 的 `fmt` 必须是字符串字面量或 `val str` 常量；若只想原样打印运行时字符串，直接用单参 `printf(s)` 或 `println(s)`。

### 3.2 占位符与实参数量不匹配（`E0206`）

```zynx
// expect-error: E0206
import "std/io/console";

fn main() => int {
    printf("a = {}, b = {}\n", 1);
    return 0;
}
```

**修复**：补齐缺失的位置实参（`printf("a = {}, b = {}\n", 1, 2);`），或改用 `{a}` / `{b}` 具名插值。

### 3.3 混用 `{name}` 与 `{}` 触发 `W0201`（不影响退出码）

```zynx
import "std/io/console";

fn main() => int {
    val user = "alice";
    printf("user={user}, score={}\n", 95);
    return 0;
}
```

编译器会打印 `warning[W0201]: mixing {name} and {} without % format specifiers is discouraged; prefer {name}`，但程序仍正常编译并输出 `user=alice, score=95`。

## 4. 深入与横向对比

<details>
<summary>深入：统一 <code>printf</code> 的编译期改写与 C / Rust / Go 对比</summary>

```text
源代码: printf("lang={name}, v={}\n", 6)
   │
   ▼  语义分析 (PrintfPlan)
校验占位符与实参个数（E0202 / E0206 / W0201）
   │
   ▼  代码生成
将 {name} 展开并装箱为 any（24B 标签值），调用 std/io/console::printf(str, ...any)
```

| 特性 | Zynx (`std/io/console`) | C (`stdio.h`) | Rust (`std`) | Go (`fmt`) |
| --- | --- | --- | --- | --- |
| 是否内置语法 | 库函数 + 编译期校验 | 库函数（编译器可选检查） | 宏（`println!`） | 运行时反射函数 |
| 具名插值 | `{name}` 原生支持 | 不支持 | `{name}` 支持 | 不支持 |
| C 说明符 | `%d`/`%.2f`、`{%.2}` | `%d`/`%.2f` | 需 `{:.2}` | `%d`/`%.2f` |
| 参数不匹配 | 编译期 `E0206` | 运行期 UB | 编译期报错 | 运行期输出 `%!d(MISSING)` |

</details>

## 5. 分级练习

1. **基础**：用 `printf` 打印商品名、单价（保留 2 位小数）与数量，并输出总价（使用 `{name}` 和 `{%.2}`）。
   <details><summary>提示</summary>先定义 `val price = 19.5;`、`val qty = 3;`，总价 `val total = price * (qty as float);`，再用 `{total%.2}` 输出。</details>
2. **进阶**：写一个循环用 `read_line_checked()` 读取多行输入，遇到 EOF 退出，并在每行前打印行号（别忘了 `str_free(line)`）。
   <details><summary>提示</summary>`loop { val (ok, line) = read_line_checked(); if !ok { break; } ... str_free(line); }`。</details>
3. **排障**：故意写出 `printf("x = {x\n");` 和 `printf("val = %d\n", 1, 2);`，分别确认报错码属于 `E0202` 还是 `E0206`。
   <details><summary>提示</summary>未闭合 `{` 报 `E0202`；实参数量多余报 `E0206`。</details>

## 6. 速查表与下一站

| 写法 | 用途 |
| --- | --- |
| `println(s)` / `eprintln(s)` | 输出一行到 `stdout` / `stderr` |
| `printf("{name}, {x%.2}\n")` | 具名插值 + 精度控制 |
| `printf("%#x %04d {{}} %%\n", n, m)` | C 风格格式与转义 |
| `val (ok, line) = read_line_checked();` | 区分 EOF 与空行；`ok` 时需 `str_free(line)` |

- 下一站 → [02 变量、原始类型与字面量](02-variables-and-primitives.md)
