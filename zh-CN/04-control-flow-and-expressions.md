# 第 4 课：控制流、表达式块与 `goto` 边界

[← 上一课](03-fixed-width-and-casts.md) | [目录](../README.md) | [下一课 →](05-enums-match-and-any.md)

## 1. 学习目标与前置知识 `必学` { #goals }

- **前置知识**：[第 2 课](02-values-types-and-expressions.md)、[第 3 课](03-fixed-width-and-casts.md)。
- **本课目标**：
  1. 用表达式化思维编写 `if`/`else` 与 `{ ... tail }` 块表达式（消除临时变量）。
  2. 掌握全部四种循环：`loop`、`while`、C 式 `for`、范围 `for`。
  3. 理解 `break`、`continue` 及函数内 `goto`/标签的合法边界（`E0214`/`E0218`）。
  4. 了解哪类 `while` 循环会在 x86-64 上自动命中 `0.2.3` 寄存器提升优化。

---

## 2. 核心原理：语句 vs 表达式 `必学` { #core-model }

在 C 里，`if` 是语句，要想按条件初始化一个不可变变量，必须借用三元运算符 `cond ? a : b`。Zynx **没有三元运算符**，取而代之的是更统一、更可读的模型：**`if`、`match` 和代码块 `{ ... }` 本身都是表达式**。

```mermaid
flowchart TD
    Block["{ stmt1; stmt2; tail_expr }"] --> Tail{"末尾是否不带分号?"}
    Tail -- "是" --> Val["块的类型 = tail_expr 的类型"]
    Tail -- "否" --> Void["块的类型 = void"]
```

- 没有 `else` 的 `if` 分支类型固定为 `void`，只能用作语句。
- 有 `else` 时，两个分支的尾部表达式类型必须一致（否则报 `E0202`）。
- 作为独立语句使用时，`if`/`match` 末尾的分号 `;` 可以省略；作为 `val x = if ... { ... } else { ... };` 右值时，外层语句仍需要 `;`。

---

## 3. 渐进式实战 `必学` { #hands-on }

### 示例 1：表达式块与 `if`/`else if`/`else`

```zynx
import "std/console";

fn gradeOf(int score) => str {
    return if score >= 90 {
        "A"
    } else if score >= 80 {
        "B"
    } else if score >= 60 {
        "C"
    } else {
        "F"
    };
}

fn main() => int {
    int base = 40;
    val adjusted = {
        int bonus = base / 4;
        base + bonus   // 注意：没有分号，这就是块的值
    };
    printf("adjusted={} grade={}\n", adjusted, gradeOf(adjusted + 35));
    return 0;
}
```

预计输出：

```text
adjusted=50 grade=B
```

### 示例 2：四种循环形态

- `loop { ... }`：无限循环，需显式 `break` / `return`。
- `while cond { ... }`：条件不需要小括号。
- C 式 `for`：小括号同样可省略（无括号时头部禁止裸结构体字面量，防止与 `{` 混淆）。
- 范围 `for`：支持遍历 `str`（得到字节 `u8`）和切片 `[]T`（详见第 10 课）。

```zynx
import "std/console";

fn main() => int {
    // 1. while 循环（纯标量无分支循环在 x64 可自动触发寄存器提升）
    int sum = 0;
    int i = 1;
    while i <= 10 {
        sum += i;
        i += 1;
    }

    // 2. C 式 for + continue / break
    int oddSum = 0;
    for int k = 0; k < 20; k += 1 {
        if (k & 1) == 0 {
            continue;
        }
        if k > 11 {
            break;
        }
        oddSum += k;
    }

    // 3. loop 无限循环
    int n = 1;
    loop {
        n *= 2;
        if n >= 16 {
            break;
        }
    }

    // 4. 范围 for 遍历字符串字节
    str word = "ABC";
    int byteTotal = 0;
    for val u8 ch : word {
        byteTotal += ch as int;
    }

    printf("sum={} oddSum={} n={} byteTotal={}\n", sum, oddSum, n, byteTotal);
    return 0;
}
```

预计输出：

```text
sum=55 oddSum=36 n=16 byteTotal=198
```

### 示例 3：函数内 `goto` 与标签（系统级跳出场景）

Zynx 保留 C 风格的 `label:` 与 `goto label;`（例如从多层嵌套循环一次性跳到清理出口），但会静态拦截危险跳转：

```zynx
import "std/console";

fn findFirstProduct(int target) => int {
    int found = -1;
    int r = 1;
    while r <= 10 {
        int c = 1;
        while c <= 10 {
            if r * c == target {
                found = r * 100 + c;
                goto done;
            }
            c += 1;
        }
        r += 1;
    }
    done:
    return found;
}

fn main() => int {
    printf("found={}\n", findFirstProduct(42));
    return 0;
}
```

预计输出：

```text
found=607
```

---

## 4. 底层原理与编译器视角 `深入` { #under-the-hood }

- **合法 `goto` 规则**：
  - 只允许在**同一函数内**前向/后向跳转。
  - 跳入嵌套块或循环体内、或目标标签不存在，报 **`E0214`**。
  - 跨越 `defer` 注册点，报 **`E0218`**。
  - 从包含 `defer` 的内层块向外跳出时，编译器会按 LIFO 顺序插入被退出块的 `defer` 清理代码。
- **循环性能提示（`0.2.3` x86-64）**：无调用、无分支、无 `break`/`continue`/`goto` 的最内层标量 `while` 循环（且未使用 `-g` 调试编译）会被 x64 后端的 mini-LSRA 自动把局部变量提升进通用/XMM 寄存器，在 `performance.md` 的特定 x64 基准（`N=512`、无 `-g`）中空计数循环从 `3,900 ms` 降至 `16 ms`（约 `29 ns/it → 0.12 ns/it`，仅反映消除栈槽内存访问开销，ARM64 暂未实现 mini-LSRA；详见[附录 D](appendix-d-internals-and-perf.md)）。
- **范围 `for` 步进**：`for` 中的 `continue` 总是先跳往步进子句（`k += 1`）或迭代器递增，不会造成死循环。

---

## 5. 常见报错与排查实录 `必学` { #common-errors }

```text
error[E0214]: 'break' outside of loop
```
- **原因**：在普通 `if` / 块 / 函数顶层写了 `break` 或 `continue`。

```text
error[E0202]: incompatible branch types in if expression
```
- **原因**：`if` 分支末尾忘了去掉分号（变成 `void`），而 `else` 分支返回了 `int`。

```text
error[E0218]: goto crosses defer registration
```
- **修复**：把 `defer` 移到跳转目标之后，或改用 `Result` + `try` 表达错误退出。

---

## 6. 最佳实践与分级练习 `选学` { #comparison-and-exercises }

- 普通控制流优先用 `if`/`else`/`while`/`for`/`break`；只有深层嵌套提前退出且没有 `Result` 场景时才考虑 `goto`。
- `if` 作为表达式使用时，记得检查**每个分支末尾都不加分号**。

### 练习
1. **入门**：用 `if`/`else if`/`else` 表达式实现 `sign(int x) => int`（返回 `-1`/`0`/`1`），函数体不写 `return`。
2. **进阶**：用 C 式 `for` 打印九九乘法表的第 7 行；再用 `loop` + `break` 改写。
3. **挑战**：写一个嵌套 3 层 `while` 搜索 `(a, b, c)` 满足勾股数 `a^2 + b^2 == c^2`，找到第一个后用 `goto` 退出并打印。

<details>
<summary>参考思路（点击展开）</summary>

- 入门题：`fn sign(int x) => int => if x < 0 { -1 } else if x > 0 { 1 } else { 0 };`。
- 挑战题：标签 `found:` 放在最外层 `while` 之后，确认跳转路径不跨越任何 `defer`。

</details>

---

## 7. 本课速查卡 `必学` { #cheat-sheet }

| 语法 | 特点 |
| --- | --- |
| `{ ... expr }` | 表达式块，尾表达式无分号即为返回值 |
| `if cond { a } else { b }` | 替代三元运算符 `?:` |
| `loop` / `while` / `for` | 支持无括号条件；`for` 支持 C 式与范围遍历 |
| `label:` / `goto label;` | 仅限同函数，禁跳入块(`E0214`)、禁跨 `defer`(`E0218`) |
| 下一步 | [第 5 课：枚举、穷尽 `match` 与 `any` 动态箱](05-enums-match-and-any.md) |

---

[← 上一课](03-fixed-width-and-casts.md) | [目录](../README.md) | [下一课：枚举、穷尽 `match` 与 `any` 动态箱 →](05-enums-match-and-any.md)

## 补充边界说明 `深入` { #supplement-notes }

- **`loop`/`while` 均为语句**（不是表达式），`break;` 当前**不支持**带返回值。
- **范围 `for` 元素语义**：`for x : slice` 默认**按值复制**元素；若需原地修改切片元素，使用指针形式 `for *T p : slice` 或索引下标 `slice[i]`。
- **`E0214` 一码两义**：循环外 `break`/`continue` 与非法 `goto` 目标（未定义或跳入嵌套块）均使用 `E0214`，排查时请查看错误消息。
