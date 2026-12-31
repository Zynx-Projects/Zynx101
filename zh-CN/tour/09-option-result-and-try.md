# 09 Option<T>、Result<T, E>、try 与 !!

> **一句话定位**：用泛型 `Option<T>`、`Result<T, E>`、`try` 表达式/块与 `fn main() => Result<int, E>` 处理可恢复错误，理解 `!!` 与 `--strict` `W0204`。 · **预计耗时**：10 分钟 · **前置**：[08 枚举、穷尽 match 与 any](08-enums-match-and-any.md)

## 1. 先跑起来

```zynx
import "std/io/console";
import "std/core/option";
import "std/core/result";

fn safe_div(int a, int b) => Result<int, str> {
    if b == 0 {
        return Result::Err("division by zero");
    }
    return Result::Ok(a / b);
}

fn compute(int a, int b) => Result<int, str> {
    val q = try safe_div(a, b);
    return Result::Ok(q + 1);
}

fn main() => Result<int, str> {
    val opt = Option<int>::Some(9);
    val ov = unwrapOr(opt, 0);
    val ans = try compute(20, 4);
    printf("opt={ov} ans={ans}\n");
    return Result::Ok(0);
}
```

预计输出：

```text
opt=9 ans=6
```

**动手试一试**：把 `compute(20, 4)` 改成 `compute(20, 0)`，观察 `main` 自动向 `stderr` 打印错误并以退出码 **`1`** 结束。

## 2. `Option`、`Result`、`try` 块与 `!!`

### 2.1 `Option<T>` 与 `Result<T, E>`（含 `IoError`）

`std/core/option` 提供 `isSome`、`isNone`、`unwrapOr`（以及 `option_is_some` / `option_is_none` / `option_unwrap_or`）；`std/core/result` 提供 `Result<T, E>`、`IoError`（`NotFound` / `PermissionDenied` / `Other(str)`）及 `fs_read_file` / `fs_write_file`。

```zynx
import "std/io/console";
import "std/core/option";
import "std/core/result";

fn describe_io(Result<str, IoError> r) => str {
    return match r {
        Ok(text) => text,
        Err(err) => match err {
            NotFound => "missing",
            PermissionDenied => "denied",
            Other(msg) => msg,
        },
    };
}

fn main() => int {
    Option<int> none_val = Option::None;
    printf("has={} fallback={} io={}\n", isSome(none_val), unwrapOr(none_val, -1), describe_io(Result<str, IoError>::Err(IoError::NotFound)));
    return 0;
}
```

预计输出：

```text
has=false fallback=-1 io=missing
```

### 2.2 `try { ... }` 块表达式（局部短路收集 `Err`）

`try { ... }` 把多个 `try` 表达式收拢进一个局部作用域：出错时只执行块内已注册的 `defer`/析构并求值为 `Err(e)`；全部成功则求值为 `Ok(尾值)`。

```zynx
import "std/io/console";
import "std/core/result";

fn parse_pos(int x) => Result<int, str> {
    if x <= 0 { return Result::Err("must be positive"); }
    return Result::Ok(x);
}

fn main() => int {
    Result<int, str> sum = try {
        val a = try parse_pos(3);
        val b = try parse_pos(7);
        a + b
    };
    printf("ok={} val={}\n", result_is_ok(sum), result_unwrap_or(sum, -1));
    return 0;
}
```

预计输出：

```text
ok=true val=10
```

### 2.3 后缀 `!!` 解包与 `--strict` 的 `W0204` / `@allow("unwrap")`

`expr!!` 对 `Option<T>`、`*T` 或 `[]T` 做非空解包断言；为 `None`/`null` 时触发安全陷阱（退出码 **`101`**）。在 `--strict` 模式下使用 `!!` 会报警告 **`W0204`**，可在确认安全的顶层函数标注 `@allow("unwrap")` 豁免。

```zynx
// flags: --strict
import "std/io/console";
import "std/core/option";

@allow("unwrap")
fn must_get(Option<int> o) => int => o!!;

fn main() => int {
    printf("val={}\n", must_get(Option<int>::Some(42)));
    return 0;
}
```

预计输出：

```text
val=42
```

## 3. 常见编译错误（`E0240`–`E0242`）

### 3.1 非 `Result` 函数外使用 `try`（`E0240`）

```zynx
// expect-error: E0240
import "std/core/result";

fn fail() => Result<int, str> => Result::Err("boom");

fn main() => int {
    val x = try fail();
    return x;
}
```

**修复**：把 `main` 改为 `fn main() => Result<int, str>`，或用 `try { ... }` 块包住 `try fail()`。

### 3.2 `try` 操作数不是 `Result<T, E>`（`E0241`）

```zynx
// expect-error: E0241
import "std/core/result";

fn main() => Result<int, str> {
    val x = try 42;
    return Result::Ok(x);
}
```

**修复**：`try` 只能作用于 `Result<T, E>`。若错误类型与外层函数或 `try` 块不一致，则报 **`E0242`**（如下所示，可先用 `match` 转换错误类型）。

```zynx
// expect-error: E0242
import "std/core/result";

fn int_err() => Result<int, int> => Result::Err(404);

fn main() => Result<int, str> {
    val x = try int_err();
    return Result::Ok(x);
}
```

## 4. 深入：错误传播对比

<details>
<summary>深入：<code>try</code> 的栈清理机制与 C / Rust / Go 对比</summary>

- `try` 遇到 `Err(e)` 时按普通返回路径触发 LIFO `defer` 与 RAII 析构，无异常表开销。
- `!!` / 越界 / 除零属于运行时安全陷阱（写 `stderr` 并以 `101` 立即退出，**不执行** `defer`/析构）。
- 若在 `main() => Result<int, E>` 中返回 `Err(e)`，编译器生成的入口封装会向 `stderr` 打印错误并以 `1` 退出。

| 特性 | Zynx | C | Rust | Go |
| --- | --- | --- | --- | --- |
| 可选值 | `Option<T>` | `NULL` / 约定值 | `Option<T>` | 指针 / `(T, bool)` |
| 错误传播 | 前缀 `try expr` / `try { ... }` | `if (err) return err;` | 后缀 `expr?` | `if err != nil { return err }` |
| 解包断言 | 后缀 `expr!!`（`--strict` `W0204`） | 解引用（UB） | `.unwrap()` | 类型断言 panic |
| 退出码 | `try` 沿 `Result` 返回；陷阱 `101` | 自定 | panic `101` | panic `2` |

</details>

## 5. 分级练习

1. **基础**：写一个 `safe_index([]int xs, int i) => Option<int>`，越界返回 `Option::None`。
   <details><summary>提示</summary>`if i < 0 || i >= xs.len { return Option::None; }`。</details>
2. **进阶**：用 `try { ... }` 连续调用两次 `safe_div`，其中第二次除零，验证 `result_is_err` 为 `true`。
   <details><summary>提示</summary>最后一行放尾表达式 `a + b`（不带分号）。</details>
3. **排障**：去掉上面 `@allow("unwrap")`，用 `zynxc build --strict` 编译，确认输出 `warning[W0204]` 且仍可生成可执行文件。
   <details><summary>提示</summary>警告不影响退出码 `0`。</details>

## 6. 速查表与下一站

| 写法 | 说明 |
| --- | --- |
| `Option::Some(v)` / `Option::None` | 可选值（配合 `isSome`/`unwrapOr`） |
| `Result::Ok(v)` / `Result::Err(e)` | 结果值（含 `IoError`） |
| `try expr` / `try { ... }` | 短路传播（`E0240`/`E0241`/`E0242`） |
| `expr!!` + `@allow("unwrap")` | 安全陷阱解包（`--strict` 警告 `W0204`） |
| `fn main() => Result<int, E>` | `Ok(code)` 以 `code` 退出，`Err` 打印并退出 `1` |

- 下一站 → [10 泛型、单态化与 where 约束](10-generics-and-where.md)
