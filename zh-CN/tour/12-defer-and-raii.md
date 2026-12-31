# 12 `defer`、RAII 与定位 `panic`

> **一句话定位**：用词法作用域 `defer` 与 `~Class()` 严格按 LIFO 交错清理资源，并理解运行时定位 `panic`（退出码 `101`）不做栈展开的边界。 · **预计耗时**：9 分钟 · **前置**：[11 闭包 Fn 与 std/core/scope](11-closures-and-scope.md)

## 1. 第一个 `defer` + RAII 交错示例

Zynx 的 `defer` 是**词法块级**（与 C++/Rust 析构一致，而非 Go 的函数级），并与局部变量 `~Class()` 共享同一条 LIFO 清理栈：

```zynx
import "std/io/console";

class Guard {
    str name;
    pub Guard(str n) {
        this.name = n;
        printf("enter {}\n", this.name);
    }
    ~Guard() {
        printf("drop {}\n", this.name);
    }
}

fn main() => int {
    Guard a = Guard("A");
    defer println("defer 1");
    {
        Guard b = Guard("B");
        defer println("defer 2");
    }
    println("middle");
    return 0;
}
```

输出：

```text
enter A
enter B
defer 2
drop B
middle
defer 1
drop A
```

**动手试一试**：把 `defer println("defer 1");` 移到 `Guard a = Guard("A");` 之前，再运行一次，观察 `drop A` 与 `defer 1` 谁先执行。

## 2. 核心规则

### 2.1 `try` 提前返回也会执行 `defer`

`try` 失败时走的是普通 `return` 路径，因此当前及外层活跃作用域里的 `defer` 与 `~Class()` 会按 LIFO 顺序全部执行：

```zynx
import "std/io/console";
import "std/core/result";

fn failStep() => Result<int, str> {
    return Result::Err("boom");
}

fn work() => Result<int, str> {
    defer println("cleanup work");
    int v = try failStep();
    return Result::Ok(v + 1);
}

fn main() => int {
    match work() {
        Ok(n) => printf("{}\n", n),
        Err(e) => printf("err: {}\n", e),
    }
    return 0;
}
```

输出：

```text
cleanup work
err: boom
```

### 2.2 跳出作用域 vs 跨越 `defer`

`return`、`break`、`continue` 以及**跳出**嵌套块的 `goto` 都会按 LIFO 顺序触发已退出块的 `defer` 与析构函数（注意：`defer` 不能直接写在 `if`/`while`/`match` 分支内，否则报 `E0218`）：

```zynx
import "std/io/console";

fn main() => int {
    {
        defer println("leave block");
        println("inside");
        goto done;
    }
done:
    println("after");
    return 0;
}
```

输出：

```text
inside
leave block
after
```

### 2.3 定位 `panic` 与 `ZYNX_BACKTRACE`（不展开栈！）

编译器默认生成的运行时安全陷阱（越界、除零、`INT_MIN / -1`、对 `null`/`None` 使用 `!!`）会打印**规范化相对路径**并立即以退出码 **`101`** 结束进程：

```zynx
// expect-exit: 101
import "std/io/console";

fn main() => int {
    defer println("WILL NOT RUN");
    []int arr = [1, 2, 3];
    int i = 5;
    int x = arr[i];
    return x;
}
```

stderr 输出类似（绝不包含构建机绝对路径）：

```text
panic: index out of bounds at block.zx:8
```

- 设置 `ZYNX_BACKTRACE=1`（或 `full`）时，还会沿 x64 `RBP` / ARM64 `X29` 帧指针链输出最多 32 帧十六进制返回地址（`  #0: 0x...`），符号化交给 `zxdb`。
- `std/sys/os::panic(msg)` 打印 `panic: <msg>` 并以退出码 **`1`** 退出；`std/sys/os::panicCode("EU001", msg)` 打印 `error[EU001]: <msg>` 并以 **`1`** 退出。
- **关键边界**：所有 `panic` 和安全陷阱都**不做栈展开**，**不会执行**任何 `defer` 或 `~Class()`。可恢复错误请一律使用 `Result<T, E>` + `try`。

## 3. 常见编译错误（负例配对）

### 3.1 `goto` 跨越 `defer` 注册点（`E0218`）

```zynx
// expect-error: E0218
import "std/io/console";

fn main() => int {
    goto target;
    defer println("skipped");
target:
    return 0;
}
```

**修复**：把 `defer` 移到 `goto` 之前（所有路径都能经过的位置），或用 `if`/`else` 替代 `goto`。

### 3.2 `defer` 后面必须跟调用表达式（`E0218`）

```zynx
// expect-error: E0218
fn main() => int {
    int x = 1;
    defer x;
    return 0;
}
```

**修复**：写成函数或方法调用（如 `defer cleanup(&x);` 或 `defer println("done");`）。

## 4. 深入原理

<details>
<summary>深入：与 Go / C++ / Rust 清理模型对比及退出码一览</summary>

```mermaid
flowchart LR
    A["进入作用域 { ... }"] --> B["注册 Guard a"]
    B --> C["注册 defer 1"]
    C --> D["正常/return/try 离开"]
    D --> E["执行 defer 1"]
    E --> F["执行 ~Guard(&a)"]
    B -.->|"panic / trap (101 or 1)"| G["立即中止，不执行 defer/析构"]
```

| 特性 | Zynx | Go | C++ / Rust |
| --- | --- | --- | --- |
| `defer` 触发时机 | 词法块出口 | 函数出口 | 仅析构（无内置 `defer`） |
| 与析构交错顺序 | 同一 LIFO 栈严格逆序 | 无析构 | 逆序 |
| `panic` / 陷阱 | 不展开，立即退出（`101`/`1`） | 可 `recover` 展开 | C++ 异常展开 / Rust 可 unwind 或 abort |

| 退出路径 | stderr 格式 | 退出码 | 是否执行 `defer`/`~Class()` |
| --- | --- | :---: | :---: |
| `return` / `try` 提前返回 | 无 | 按返回值 | **是** |
| 越界 / 除零 / `INT_MIN/-1` / `!!` | `panic: <reason> at <rel-file>:<line>` | `101` | **否** |
| `std/sys/os::panic(msg)` | `panic: <msg>` | `1` | **否** |
| `std/sys/os::panicCode(code, msg)` | `error[<code>]: <msg>` | `1` | **否** |

</details>

## 5. 动手练习

1. **基础**：写出一个包含 2 个 `Guard` 和 2 条 `defer` 的函数，先手写预计输出顺序，再运行验证。
   <details><summary>提示</summary>记住“后声明、先清理”，两者在同一栈上。</details>
2. **进阶**：把 §2.1 的 `work()` 增加一个 `Guard g = Guard("W");` 并触发 `try failStep()`，确认 `Guard` 和 `defer` 都运行且按 LIFO 顺序。
   <details><summary>提示</summary>`try` 返回前会自动展开当前函数内所有已进入的作用域。</details>
3. **挑战**：写一个故意触发 `Option::None!!` 的小程序，运行并开启 `ZYNX_BACKTRACE=1` 观察 stderr 与退出码 `101`。
   <details><summary>提示</summary>导入 `std/core/option`，声明 `Option<int> x = Option::None; int y = x!!;`；在 PowerShell 用 `$env:ZYNX_BACKTRACE=1; .\app.exe; $LASTEXITCODE`。</details>

## 6. 速查表与下一站

| 机制 | 行为 |
| --- | --- |
| `defer f(...);` | 词法块出口执行，与 `~Class()` 共享 LIFO 栈 |
| `try` 提前返回 | 正常返回路径，执行全部活跃 `defer`/`~Class()` |
| `goto` 跨 `defer` | 编译期报 `E0218` |
| `panic: <reason> at <rel>:<line>` | 退出码 `101`；`ZYNX_BACKTRACE=1|full` 输出帧地址；**不展开** |

- **下一站**：[13 类、接口、多态与 `E0248` Move-Only](13-classes-and-interfaces.md)
