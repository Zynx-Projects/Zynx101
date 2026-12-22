# 第 7 课：函数、重载、变参、默认/命名参数与解构

[← 上一课](06-option-result-and-try.md) | [目录](../README.md) | [下一课 →](08-generics-and-monomorphization.md)

## 1. 学习目标与前置知识 `必学` { #goals }

- **前置知识**：[第 6 课](06-option-result-and-try.md)。
- **本课目标**：
  1. 掌握函数声明的 3 种写法：块体、单表达式简写 `=> expr;` 与返回类型推断。
  2. 理解静态重载解析、尾部可变参数 `...T name` 与异构 `...any` 的工作方式。
  3. 正确使用默认参数、**冒号 `:`** 命名参数，以及元组返回值解构 `val (a, b) = f();`。
  4. 了解一等裸函数指针 `fn(T1, T2) => R` 的传递与调用。

> **本课新词（点开看人话解释）**：[重载](glossary.md#overload)

---

## 2. 核心原理：全部在编译期重写为普通定长调用 `必学` { #core-model }

Zynx 的现代函数人体工学遵循“**零运行时开销**”原则：

```text
源代码：
  scaleAdd(bonus: 1, base: 4)
        │  Sema 阶段按形参名重排 + 补全默认值
        ▼
内部 AST（普通定长调用）：
  scaleAdd(4, 2, 1)
```

默认参数、命名参数、重载决议和元组解构全部在 `sema` 完成，后端只看到最简单的定长机器码调用。

---

## 3. 渐进式实战 `必学` { #hands-on }

### 示例 1：单表达式函数、返回类型推断与重载

```zynx
import "std/console";

// 单表达式函数（隐式返回）
fn double(int x) => int => x * 2;

// 省略返回类型：由函数体自动推断（无 return 时为 void）
fn square(int x) => x * x;

// 函数重载：参数个数或类型列表必须互不相同
fn add(int a, int b) => int => a + b;
fn add(int a, int b, int c) => int => a + b + c;
fn add(float a, float b) => float => a + b;

fn main() => int {
    printf("double={} square={}\n", double(5), square(5));
    printf("add2={} add3={} addf={}\n", add(1, 2), add(1, 2, 3), add(1.5, 2.5));
    return 0;
}
```

预计输出：

```text
double=10 square=25
add2=3 add3=6 addf=4
```

### 示例 2：默认参数与命名参数（注意使用冒号 `:`）

> 重要语法细节：Zynx 调用点的命名参数使用**冒号 `:`**（如 `scaleAdd(bonus: 1, base: 4)`），不是 `=`！这与结构体字面量字段语法保持一致。

```zynx
import "std/console";

fn scaleAdd(int base, int factor = 2, int bonus = 0) => int {
    return base * factor + bonus;
}

fn main() => int {
    printf("{}\n", scaleAdd(4));                      // 4 * 2 + 0 = 8
    printf("{}\n", scaleAdd(4, 3));                   // 4 * 3 + 0 = 12
    printf("{}\n", scaleAdd(bonus: 1, base: 4));      // 4 * 2 + 1 = 9
    printf("{}\n", scaleAdd(5, bonus: 3, factor: 4)); // 5 * 4 + 3 = 23
    return 0;
}
```

预计输出：

```text
8
12
9
23
```

### 示例 3：可变参数 `...T` 与多返回值元组解构

只有**最后一个**形参可以写 `...Type name`；在函数体内部，`name` 的类型是 `[]Type`。

```zynx
import "std/console";

fn sumAll(int seed, ...int nums) => int {
    int total = seed;
    for (val x : nums) {
        total += x;
    }
    return total;
}

fn divMod(int a, int b) => (int, int) => (a / b, a % b);

fn main() => int {
    printf("sum0={} sum3={}\n", sumAll(10), sumAll(10, 1, 2, 3));

    // 推荐：不可变元组解构声明
    val (q, r) = divMod(17, 5);
    printf("q={} r={}\n", q, r);

    // 兼容写法：多重赋值 / 隐式声明（--strict 下要求已声明）
    int q2 = 0;
    int r2 = 0;
    q2, r2 = divMod(23, 4);
    printf("q2={} r2={}\n", q2, r2);
    return 0;
}
```

预计输出：

```text
sum0=10 sum3=16
q=3 r=2
q2=5 r2=3
```

### 示例 4：裸函数指针 `fn(T) => R`

无捕获的普通函数名可直接作为值传递，类型为 8 字节裸函数指针 `fn(T1, T2) => R`（也可简写为 `(T1, T2) => R`）。

```zynx
import "std/console";

fn inc(int x) => int => x + 1;
fn triple(int x) => int => x * 3;

fn applyTwice(int x, fn(int) => int f) => int {
    return f(f(x));
}

fn main() => int {
    printf("inc2={} triple2={}\n", applyTwice(5, inc), applyTwice(2, triple));
    return 0;
}
```

预计输出：

```text
inc2=7 triple2=18
```

---

## 4. 底层原理与歧义规则 `深入` { #under-the-hood }

- **双箭头 `=>` 歧义消解**：
  - `fn pair() => (int, bool) => (1, true);` 返回元组 `(int, bool)`。
  - `fn identity() => (int) => int { return (int x) => int => x; }` 返回函数类型 `(int) => int`。
  - 复杂函数签名建议用块体 `{ return ...; }`，可读性更高。
- **递归函数的返回类型推断**：若函数省略了返回类型并直接递归调用自己，语义层会报 `E0222`（无法确定返回类型）。**所有递归函数必须显式写明 `=> Type`。**
- **可变参数限制**：不支持在可变参数函数上使用 `@extern("c")` 或 `@export("c")`（报 `E0216` / `E0225`）。
- **解构限制**：`val (a, b) = expr;` 仅支持顶层标识符列表，不支持 `_` 占位符或嵌套解构（如 `val (a, (b, c)) = ...;`）。
- **函数值 vs 闭包**：需要捕获外部局部变量时必须使用 `Fn(...) => R`（16 字节胖指针），见 [第 11 课](11-closures-and-scope-helpers.md)。
- **重载 × 泛型 × 变参 × 默认/命名参数决议顺序**：
  1. 含命名参数或唯一非变参候选实参不足时，按注册顺序扫描**非变参且非泛型**候选并重排/补齐默认值（取首个匹配；泛型与变参函数当前不参与默认/命名重排）。
  2. 其余候选按 `<T...>` 与参数个数过滤；除 `any` 自动装箱外不做隐式数值转换（如 `add(1, 2.5)` 若无匹配重载报 `E0206`）。内部打分公式见 [附录 D](appendix-d-internals-and-perf.md)。
- **求值与生命周期细节**：
  - 命名参数重排后按重排后的实参槽位顺序求值，避免在带副作用的命名参数间依赖书写顺序；默认值表达式应保持简单且勿引用前面形参。
  - 变参 `...T xs` 在调用点打包为临时切片 `[]T`（仅在本次调用期间有效，**不支持**将已有切片直接 splat 展开传入）。
  - 元组 `(A, B)` 可用作函数返回值、局部声明与解构接收；复杂持久数据结构建议优先使用具名 `struct`。

---

## 5. 常见报错与排查实录 `必学` { #common-errors }

```text
error[E0222]: recursive call to function while inferring its return type
```
- **原因**：写成了 `fn fib(int n) { if n < 2 { return n; } return fib(n - 1) + fib(n - 2); }`。
- **修复**：加上显式返回类型 `=> int`。

```text
error[E0206]: invalid call / argument count mismatch
```
- **常见误区**：
  1. 在命名参数里误写了 `=`（如 `scaleAdd(bonus = 1)`）——应改为 `bonus: 1`。
  2. 在命名参数**之后**又跟了位置参数（不允许位置参数出现在命名参数后面）。

---

## 6. 横向对比与分级练习 `选学` { #comparison-and-exercises }

| 特性 | Zynx `0.2.3` | Kotlin | C |
| --- | --- | --- | --- |
| 命名参数语法 | `f(name: val)` | `f(name = val)` | 不支持（常用 struct） |
| 默认参数 | 支持（编译期填充） | 支持 | 不支持 |
| 静态重载 | 支持 | 支持 | 不支持（C11 `_Generic` 受限） |
| 单表达式体 | `fn f(int x) => int => x;` | `fun f(x: Int) = x` | 不支持 |
| 可变参数 | `...T name`（切片） | `vararg x: T` | `<stdarg.h>`（不安全） |

### 练习
1. **入门**：写 `formatTag(str name, str prefix = "[", str suffix = "]") => void`，用命名参数分别只覆盖 `prefix` 和只覆盖 `suffix` 调用一次。
2. **进阶**：写一个重载函数 `clamp`，同时支持 `(int x, int lo, int hi)` 与 `(float x, float lo, float hi)`。
3. **挑战**：写 `minMax(...int xs) => (bool, int, int)`，返回是否非空、最小值与最大值，并用 `val (ok, lo, hi) = minMax(...)` 解构打印。

<details>
<summary>参考思路（点击展开）</summary>

- 挑战题中当 `xs.len == 0` 时返回 `(false, 0, 0)`；非空时用 `xs[0]` 初始化 `lo` 和 `hi` 后遍历更新。

</details>

---

## 7. 本课速查卡 `必学` { #cheat-sheet }

| 操作 | 写法 |
| --- | --- |
| 单表达式函数 | `fn sq(int x) => int => x * x;` |
| 默认参数 | `fn f(int a, int b = 10) => int` |
| 命名参数调用 | `f(b: 20, a: 1)`（冒号 `:`） |
| 可变参数 | `fn f(...int xs) => int`（`xs` 为 `[]int`） |
| 元组解构 | `val (a, b) = makePair();` |
| 裸函数指针类型 | `fn(int) => int`（8 字节） |
| 下一步 | [第 8 课：泛型与编译期单态化](08-generics-and-monomorphization.md) |

---

[← 上一课](06-option-result-and-try.md) | [目录](../README.md) | [下一课：泛型与编译期单态化 →](08-generics-and-monomorphization.md)
