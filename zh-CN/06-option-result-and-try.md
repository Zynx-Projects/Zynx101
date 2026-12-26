# 第 6 课：`Option<T>`、`Result<T, E>`、`try` 与 `!!`

## 1. 学习目标与前置知识 `必学` { #goals }

- **前置知识**：[第 5 课](05-enums-match-and-any.md)。
- **本课目标**：
  1. 区分“可能没有值”（`Option<T>`）、“可能失败并带原因”（`Result<T, E>`）与“不可恢复陷阱”（退出码 `101` / `1`）。
  2. 掌握 `try` 表达式的 3 条编译期校验规则（`E0240`、`E0241`、`E0242`）及其 `defer`/RAII 清理语义。
  3. 学会安全地使用非空断言后缀 `!!`，理解它与 `Option<T>` / `*T` / `[]T` 的交互。
  4. 了解 `fn main() => Result<int, E>` 的启动器返回约定。

> **本课新词（点开看人话解释）**：[`Option` / `Result`](glossary.md#option-result) · [`try` 与 `!!`](glossary.md#try-unwrap)

---

## 2. 核心原理：没有异常，只有显式控制流 `必学` { #core-model }

Zynx 没有 `throw` / `try-catch` 异常栈展开。错误处理被明确拆成两类：

```mermaid
flowchart TD
    A["函数可能出问题"] --> B{"可恢复吗？"}
    B -- "是：值可能缺失" --> C["Option#lt;T#gt; (Some / None)"]
    B -- "是：需要错误原因" --> D["Result#lt;T, E#gt; (Ok / Err) + try"]
    B -- "否：契约违规/Bug" --> E["!! 陷阱 (101) 或 std/os::panic (1)"]
    D --> F["Err 时按 LIFO 执行 defer/析构后返回"]
    E --> G["立即写 stderr 并退出，不执行 defer/析构"]
```

这一设计的最大好处是：**任何可能提前退出的调用点，源码里都写着 `try` 或 `!!`，控制流完全透明。**

> 在 Zynx `0.5.0` 中，刻意没有引入 `T?` 可空语法糖，而是用 `Option<T>` 配合 `isSome` / `isNone` / `unwrapOr` 与 `!!` 表达可空性。
>
> - `0.4.0` 新增 `try { ... }` 块表达式（块内 `try` 短路只执行块内 `defer`/析构）。
> - `0.5.0` 在 `--strict` 下对裸 `!!` 发出 `W0204` 警告（可用函数级 `@allow("unwrap")` 豁免）。
> - 运行时安全陷阱统一输出 `panic: <reason> at <rel-file>:<line>`（退出码 `101`，支持 `ZYNX_BACKTRACE=1`/`full` 打印十六进制返回地址）。

---

## 3. 渐进式实战 `必学` { #hands-on }

### 示例 1：`Option<T>` 与 `std/option` 辅助函数

`std/option` 提供泛型 `Option<T>` 及新版 `camelCase` 辅助函数（旧的 `option_is_some`、`option_unwrap_or` 仍保留兼容）。

```zynx
import "std/console";
import "std/option";

fn findPositive(int a, int b) => Option<int> {
    if a > 0 { return Option::Some(a); }
    if b > 0 { return Option::Some(b); }
    return Option::None;
}

fn main() => int {
    Option<int> x = findPositive(-3, 7);
    Option<int> y = findPositive(-3, -1);
    printf("x_some={} x_val={} y_none={} y_or={}\n",
           isSome(x), unwrapOr(x, 0), isNone(y), unwrapOr(y, -99));
    // 已确认 Some 时可用 !! 解包；若为 None 则触发运行时陷阱（退出码 101）
    int mustX = x!!;
    printf("mustX={}\n", mustX);
    return 0;
}
```

预计输出：

```text
x_some=true x_val=7 y_none=true y_or=-99
mustX=7
```

### 示例 2：`Result<T, E>`、`try` 传播与 `main` 返回 `Result`

`try expr` 在成功时提取 `Ok(v)` 中的 `v`，在失败时自动执行当前函数内已注册的 `defer` 和 RAII 析构，再立即返回 `Result::Err(e)`。

```zynx
import "std/console";
import "std/result";

enum MathErr {
    DivByZero,
    NegativeInput,
}

fn safeDiv(int a, int b) => Result<int, MathErr> {
    if b == 0 {
        return Result::Err(MathErr::DivByZero);
    }
    return Result::Ok(a / b);
}

fn computeRatio(int a, int b) => Result<int, MathErr> {
    if a < 0 {
        return Result::Err(MathErr::NegativeInput);
    }
    int q = try safeDiv(a, b);
    return Result::Ok(q * 10);
}

fn main() => Result<int, MathErr> {
    int r = try computeRatio(12, 3);
    printf("ratio={}\n", r);
    // 兼容写法：也可用 match 显式处理错误而不退出
    match computeRatio(12, 0) {
        Ok(v) => printf("unexpected={}\n", v),
        Err(e) => {
            match e {
                DivByZero => printf("caught DivByZero\n"),
                NegativeInput => printf("caught NegativeInput\n"),
            }
        },
    }
    return Result::Ok(0);
}
```

预计输出：

```text
ratio=40
caught DivByZero
```

### 示例 3：`!!` 断言解包 `*T`、`[]T` 与 `Option<T>`

后缀 `!!` 位于优先级 13（与调用、下标、字段同级），支持三类可空/可选值：
1. `Option<T>` → 解包为 `T`；为 `None` 时触发陷阱（退出码 `101`）。
2. `*T` → 检查非 `null` 并返回 `*T`；为 `null` 时触发陷阱（退出码 `101`）。
3. `[]T` → 检查底层指针非 `null` 并返回 `[]T`；为空指针切片时触发陷阱（退出码 `101`）。

```zynx
import "std/console";
import "std/option";

fn checkPtr(*int p) => int {
    *int safeP = p!!;
    return *safeP;
}

fn main() => int {
    int n = 42;
    printf("ptr={}\n", checkPtr(&n));
    Option<str> msg = Option::Some("ready");
    printf("msg={}\n", msg!!);
    return 0;
}
```

预计输出：

```text
ptr=42
msg=ready
```

### 示例 4：`try { ... }` 块表达式与 `@allow("unwrap")`（`0.4.0` / `0.5.0`）

`try { ... }` 把多步可能失败的调用收敛到同一个 `Result<T, E>` 表达式中，块尾值自动包为 `Ok`；若需要通过 `--strict` 检查且某函数确实处于已验证边界内，可标注函数级 `@allow("unwrap")` 豁免 `W0204`：

```zynx
import "std/console";
import "std/option";
import "std/result";

fn parsePositive(int x) => Result<int, str> {
    if x <= 0 { return Result::Err("non-positive"); }
    return Result::Ok(x);
}

@allow("unwrap")
fn readRequired(Option<int> opt) => int {
    return opt!!;
}

fn main() => int {
    Result<int, str> r = try {
        int a = try parsePositive(10);
        int b = try parsePositive(5);
        a + b
    };
    Option<int> okOpt = Option::Some(42);
    match r {
        Ok(v) => printf("sum={} req={}\n", v, readRequired(okOpt)),
        Err(e) => printf("err={}\n", e),
    }
    return 0;
}
```

预计输出：

```text
sum=15 req=42
```

---

## 4. 底层原理与边界 `深入` { #under-the-hood }

- **`try` 的编译期展开**：语义层把 `try expr` 检查并重写为先求值 `expr`，匹配变体：若为 `Ok(v)` 则产生 `v`；若为 `Err(e)` 则按 LIFO 顺序调用当前词法作用域链内已注册的 `defer` 与类析构函数，然后执行提前返回。
- **`main() => Result<int, E>`**：运行期若 `main` 返回 `Result::Ok(code)`，进程以 `code` 退出；若返回 `Result::Err(_)`，向 `stderr` 打印错误并以退出码 **`1`** 退出。
- **`--unchecked` 与 `--strict` 影响**：默认构建启用越界/除零/`!!` 运行时安全陷阱（退出码 `101`，输出相对文件路径与行号）。`0.5.0` 起 `--strict` 会对未标注的函数级 `!!` 发出 `W0204` 警告；确属安全边界内的函数可加函数级 `@allow("unwrap")` 豁免（仅允许函数级，不支持表达式级）。
- **`std/result` 的内置 `IoError`**：
  ```zynx
  // no-compile: 仅展示 std/result 内置定义
  pub enum IoError {
      NotFound,
      PermissionDenied,
      Other(str),
  }
  ```
  旧的 `OptionInt` / `ResultInt` / `ResultStr` 结构体仍保留用于历史兼容，新代码一律使用泛型 `Option<T>` / `Result<T, E>`。

---

## 5. 常见报错与排查实录 `必学` { #common-errors }

```text
error[E0240]: `try` used outside a function returning Result<_, E>
```
- **原因**：在返回 `int` 或 `void` 的函数里写了 `try`。
- **修复**：把外层函数返回类型改为 `Result<..., E>`，或改用 `match` / `unwrapOr`。

```text
error[E0241]: `try` operand is not a Result<T, E>
```
- **原因**：尝试对 `Option<T>` 或普通值使用 `try`。目前 `try` 只支持两变体 `Result<T, E>`。

```text
error[E0242]: error type mismatch in `try`
```
- **原因**：被调用函数返回 `Result<int, IoError>`，而外层返回 `Result<int, str>`。请先用 `match` 手动转换错误变体后再返回。

---

## 6. 横向对比与分级练习 `选学` { #comparison-and-exercises }

| 语言 | 缺失值 | 可恢复错误 | 短路传播 | 强制解包 |
| --- | --- | --- | --- | --- |
| **Zynx** | `Option<T>` | `Result<T, E>` | 前缀 `try expr` | 后缀 `expr!!`（`101`） |
| **Rust** | `Option<T>` | `Result<T, E>` | 后缀 `expr?` | `.unwrap()`（panic） |
| **Kotlin** | `T?` | 异常 / `Result<T>` | `?.` / `?:` | `expr!!`（NPE） |
| **C** | `NULL` / 哨兵值 | 返回码 / `errno` | 手写 `if (rc < 0)` | 无（UB/崩溃） |

### 练习
1. **入门**：写 `parseDigit(u8 ch) => Option<int>`，对 `'0'..'9'`（48..57）返回 `Some(ch - 48)`，否则 `None`。
2. **进阶**：写 `parseTwoDigits(str s) => Result<int, str>`，先校验 `s.len == 2`，再用 `Option` 转 `Result` + `try` 组合调用 `parseDigit`。
3. **挑战**：写 `fn main() => Result<int, IoError>`，组合 `std/result::fs_read_file` 读取不存在的文件并用 `match` 把 `NotFound` 转为友好的输出后返回 `Result::Ok(0)`。

<details>
<summary>参考思路（点击展开）</summary>

- 进阶题中 `try` 需要操作数为 `Result`，因此先写一个 `fn requireDigit(u8 ch) => Result<int, str>` 把 `Option<int>` 映射为 `Result`。
- 挑战题中 `IoError` 的 `match` 分支需覆盖 `NotFound`、`PermissionDenied` 与 `Other(msg)`。

</details>

---

## 7. 本课速查卡 `必学` { #cheat-sheet }

| 操作 | 写法 |
| --- | --- |
| 构造 `Option` | `Option::Some(v)` / `Option::None` |
| `std/option` 辅助 | `isSome(opt)` / `isNone(opt)` / `unwrapOr(opt, def)` |
| 构造 `Result` | `Result::Ok(v)` / `Result::Err(e)` |
| 错误传播 | `val x = try mayFail();` |
| 强断言解包 | `opt!!` / `ptr!!` / `slice!!`（失败退出 `101`） |
| 关键错误码 | `E0240`、`E0241`、`E0242` |
| 下一步 | [第 7 课：函数、重载、变参、默认/命名参数与解构](07-functions-overloads-and-ergonomics.md) |

---

## 布局与 `--unchecked` 边界 `深入` { #supplement-notes }

- **实测布局（无 niche 优化）**：`sizeof(Option<u8>) == 8`、`sizeof(Option<int>) == 16`、`sizeof(Result<int, str>) == 24`（32 位 `tag` @ `0`，载荷对齐偏移 `align_up(4, payload_align)`）。
- **`!!` 不受 `--unchecked` 影响**：即使传入 `zynxc build --unchecked`，`!!` 仍会在 `None`/`null` 时触发安全陷阱（退出码 `101`）；对切片 `[]T` 执行 `!!` **仅检查 `ptr != null`**，不保证 `len > 0`（`cap` 仅用于记录底层容量，运行时不自动扩容）。
- **练习 3 提示**：`fs_read_file` 定义在 `std/result`（详见第 19 课），返回类型签名请写完整 `Result<int, IoError>`（勿省略泛型实参 `<...>`）。
---

## `v0.6` 预览对齐注记 { #v06-preview }

- 预览版错误码扩展至 **`E0248`–`E0250`**（`W0204` + `@allow("unwrap")` 仍保留用于 `--strict` 下的解包审计；详见[附录 B](appendix-b-errors-and-stdlib-matrix.md)）。
