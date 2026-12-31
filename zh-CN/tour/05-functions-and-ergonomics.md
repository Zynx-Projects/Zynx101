# 05 函数、重载、变参、默认/命名参数与解构

> **一句话定位**：掌握 `fn` 表达式体、返回类型推断、重载评分公式、可变参数、默认/命名参数以及元组解构。 · **预计耗时**：10 分钟 · **前置**：[04 控制流、表达式块与 goto](04-control-flow.md)

## 1. 先跑起来

```zynx
import "std/io/console";

fn double(int x) => x * 2;
fn add(int a, int b) => int => a + b;
fn add(float a, float b) => float => a + b;

fn greet(str name, str prefix = "Hi", str mark = "!") => void {
    printf("{prefix}, {name}{mark}\n");
}

fn divmod(int a, int b) => (int, int) => (a / b, a % b);

fn main() => int {
    val (q, r) = divmod(17, 5);
    greet("Zynx", mark: "?");
    printf("double={} add_i={} add_f={%.1} q={q} r={r}\n", double(4), add(2, 3), add(1.5, 2.0));
    return 0;
}
```

预计输出：

```text
Hi, Zynx?
double=8 add_i=5 add_f=3.5 q=3 r=2
```

**动手试一试**：把 `greet("Zynx", mark: "?");` 改为同时传入 `prefix: "Yo"`，并把 `divmod` 的接收改成可变多赋值 `q2, r2 = divmod(20, 6);`。

## 2. 函数定义与现代人体工学

### 2.1 `=>` 表达式体与返回类型推断

函数可用块体 `{ ... }` 或单表达式体 `=> expr;`（隐式返回）；省略返回类型时由函数体推断（无返回值则为 `void`）。

```zynx
import "std/io/console";

fn square(int x) => x * x;
fn clamp_zero(int x) {
    if x < 0 { return 0; }
    return x;
}

fn main() => int {
    printf("sq={} clamp={}\n", square(5), clamp_zero(-3));
    return 0;
}
```

预计输出：

```text
sq=25 clamp=0
```

> 若返回类型本身是函数类型，建议用块体 `{ return ...; }` 避免连续双箭头歧义。

### 2.2 同模块重载、评分公式与变参 `...T`

同一模块内允许按参数个数或类型重载。编译器对候选函数打分（**越低越优**）：

```text
score = (has_variadic * 2 + any_box) * 10 + (if tp_len > 0 { 1 } else { 0 })
```

因此优先级为：非泛型精确（`0`） > 泛型精确（`1`） > `any` 装箱（`10`/`11`） > 变参（`20`/`21`/`30`/`31`）。

```zynx
import "std/io/console";

fn sum_all(int base, ...int rest) => int {
    int acc = base;
    for val x : rest { acc += x; }
    return acc;
}

fn describe(int x) => str => "exact int";
fn describe(any x) => str => "boxed any";

fn main() => int {
    printf("sum={} | {} | {}\n", sum_all(10, 1, 2, 3), describe(7), describe("hi"));
    return 0;
}
```

预计输出：

```text
sum=16 | exact int | boxed any
```

### 2.3 默认/命名参数与元组解构

尾部形参可设默认值 `= expr`，调用点允许「位置参数 + 命名参数」重排（按形参名补齐缺省值；泛型和变参函数暂不参与该重排）。`val (a, b) = expr;` 绑定不可变局部元组，`a, b = expr;` 支持多返回值赋值或隐式声明（不支持 `_` 占位）。

```zynx
import "std/io/console";

fn box_vol(int w, int h = 2, int d = 3) => int => w * h * d;
fn pair(int x) => (int, int) => (x, x + 1);

fn main() => int {
    val v1 = box_vol(4);
    val v2 = box_vol(4, d: 10);
    val (lo, hi) = pair(9);
    printf("v1={v1} v2={v2} lo={lo} hi={hi}\n");
    return 0;
}
```

预计输出：

```text
v1=24 v2=80 lo=9 hi=10
```

## 3. 常见编译错误

### 3.1 位置参数出现在命名参数之后（`E0206`）

```zynx
// expect-error: E0206
fn add3(int a, int b = 2, int c = 3) => int => a + b + c;

fn main() => int {
    return add3(a: 1, 4);
}
```

**修复**：所有位置参数必须写在命名参数之前，例如 `add3(1, c: 4)`。

### 3.2 重载无匹配候选或签名不兼容（`E0206`）

```zynx
// expect-error: E0206
fn only_int(int x) => int => x;

fn main() => int {
    return only_int(1, 2);
}
```

**修复**：核对实参数量与类型；跨模块同名歧义也会报 `E0206`（用 `alias::fn(...)` 限定消除）。

## 4. 深入：调用决议流程与语言对比

<details>
<summary>深入：调用决议 3 步流程与 C / Rust / Go 对比</summary>

```text
调用 f(args...)
  ├─ 1. 若含命名参数或唯一候选缺省实参：扫描非泛型非变参候选并重排补齐
  ├─ 2. 过滤显式 <T...> 数量与变参下界（args >= params - 1）
  └─ 3. 按 score = (has_variadic*2 + any_box)*10 + is_generic 打分
        ├─ 唯一最低分 → 选中（泛型再单态化）
        └─ 0 个或并列 > 1 → 报 E0206
```

| 特性 | Zynx | C | Rust | Go |
| --- | --- | --- | --- | --- |
| 重载 | 同模块支持 | 无（除 `_Generic`） | 通过 trait | 无 |
| 默认 / 命名参数 | 支持 | 无 | 无 | 无 |
| 变参 | 类型安全 `...T`（切片） | `va_list`（弱类型） | 宏 | `...T`（切片） |
| 多返回值 | 元组 + `val (a, b) =` | 结构体 | 元组 + `let (a, b) =` | 原生多返回值 |

</details>

## 5. 分级练习

1. **基础**：写一个 `scale(int x, int factor = 10) => int` 的单表达式函数并分别传 1 参和 2 参调用。
   <details><summary>提示</summary>`fn scale(int x, int factor = 10) => int => x * factor;`。</details>
2. **进阶**：写一个可变参数 `max_all(int first, ...int rest) => int` 返回所有整数的最大值。
   <details><summary>提示</summary>初值设 `int m = first;`，遍历 `rest` 更新 `m`。</details>
3. **排障**：重载 `fn f(int x)` 和 `fn f(int x, int y = 0)` 后调用 `f(1)`，观察评分选中的是哪一个。
   <details><summary>提示</summary>单参精确匹配 `fn f(int x)` 无需补齐默认参数。</details>

## 6. 速查表与下一站

| 写法 | 用途 |
| --- | --- |
| `fn f(int x) => x * 2;` | 推断返回类型 + 单表达式体 |
| `fn f(int head, ...int rest) => int` | 尾部类型安全变参（函数内为 `[]int`） |
| `fn g(int a, int b = 2)` + `g(1, b: 5)` | 默认参数 + 命名参数 |
| `val (a, b) = pair();` | 元组不可变解构 |

- 下一站 → [06 结构体与 this 扩展函数](06-structs-and-methods.md)
