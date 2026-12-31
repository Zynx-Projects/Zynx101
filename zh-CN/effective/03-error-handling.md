# 03 错误处理选型与 `--strict` 实践

> **一句话定位**：在 `Option<T>`、`Result<T, E>`、`try`、`try {}`、`!!`、`panicCode("EUXXX", ...)` 与编译器 `E0xxx` 之间做出清晰选型，并掌握 `--strict` 与 `@allow("unwrap")` 团队策略。 · **预计耗时**：10 分钟 · **前置**：[09 `Option`/`Result` 与 `try`](../tour/09-option-result-and-try.md)、[12 `defer`、RAII 与定位 `panic`](../tour/12-defer-and-raii.md)

## 1. 错误处理决策树

```mermaid
flowchart TD
    A["发生了异常/缺失/失败？"] --> B{"编译期即可确定违背契约？"}
    B -->|编译器自身规则| E0["编译器诊断 E0xxx（如 E0200..E0411）"]
    B -->|库/框架自定义约束| EU_CT["@error('EUXXX', 'msg')（编译期终止）"]
    B -->|否，运行期发生| C{"调用方是否合理地可以恢复？"}
    C -->|是，只是没有值| OPT["Option<T>（Some / None）"]
    C -->|是，且需要错误原因| RES["Result<T, E>（Ok / Err）"]
    RES --> D{"直接向上透传还是局部兜底？"}
    D -->|向上透传| TRY["try expr"]
    D -->|局部捕获一批操作| TRYBLK["try { ... } catch / match"]
    C -->|否，契约已破坏需立即中止| P{"给用户/插件明确的诊断码？"}
    P -->|是| PC["panicCode('EUXXX', 'msg')（退出码 1）"]
    P -->|否，程序不变量或测试断言| BANG["!!（报 W0204，空时退出码 101）或 panic（退出码 1）"]
```

| 机制 | 适用场景 | 失败退出码 | 特点 |
| --- | --- | :---: | --- |
| `Option<T>` | 查找未命中、队列为空 | 无（值返回） | 表达“有或无”，不携错误细节 |
| `Result<T, E>` | I/O、解析、动态加载、网络 | 无（值返回） | 表达失败原因，调用方显式处理 |
| `try expr` | 函数返回 `Result`/`Option` 时向上传播 | 无 | 精简样板代码，配合 `defer`/RAII 自动清理 |
| `try { ... }` | 在局部表达式块中集中处理多步可能失败的 `try` | 无 | 缩小错误处理范围 |
| `!!` | 测试断言、已先证明非空/非 `None` 处 | **`101`**（安全陷阱） | 默认触发警告 **`W0204`**；不执行 `defer`/析构 |
| `panicCode("EUXXX", msg)` | 应用层自定义错误码硬失败 | **`1`** | 打印 `error[EUXXX]: msg` 到 `stderr`；不执行 `defer`/析构 |
| `panic(msg)` | 不可恢复内部错误 | **`1`** | 打印 `panic: msg` 到 `stderr`；不执行 `defer`/析构 |
| 编译器 `E0xxx` | 词法/语法/语义/后端错误 | **`1`**（编译期） | 永久冻结不重编号（`E0001`–`E0411`） |

> 牢记两种退出码差异：**运行期安全陷阱（越界、除零、`INT_MIN / -1`、空 `!!`）退出 `101`**（设 `ZYNX_BACKTRACE=1` 可打印帧回溯）；**库函数 `panic` / `panicCode` 退出 `1`**。

---

## 2. 可运行示例（`Result` + `try` + `match`）

```zynx
import "std/io/console";
import "std/text/string";

fn parsePositive(str s) => Result<int, str> {
    int v = try parseInt(s);
    if v <= 0 {
        return Result::Err("must be positive");
    }
    return Result::Ok(v);
}

fn main() => int {
    match parsePositive("42") {
        Ok(n) => { printf("ok={}\n", n); },
        Err(e) => { printf("err={}\n", e); },
    }
    match parsePositive("-3") {
        Ok(n) => { printf("ok={}\n", n); },
        Err(e) => { printf("err={}\n", e); },
    }
    return 0;
}
```

预计输出：

```text
ok=42
err=must be positive
```

自定义错误码硬失败（仅在不可恢复边界调用 `panicCode`）：

```zynx
// compile-only
import "std/sys/os";

fn main() => int {
    panicCode("EU0A3", "missing required config header");
    return 0;
}
```

---

## 3. `--strict` 与 `@allow("unwrap")` 团队策略

### 3.1 CI 与应用项目推荐开启 `--strict`

非 `--strict` 模式下允许 C 式隐式变量声明（如手误拼错变量名变成新建局部变量）。开启 `--strict` 后，编译器会以 **`E0243`** 拦截隐式声明并给出拼写建议：

```zynx
// flags: --strict
// expect-error: E0243
fn main() => int {
    count = 10; // --strict 禁止隐式变量声明，须写 `int count = 10;` 或 `val count = 10;`
    return count;
}
```

### 3.2 `@allow("unwrap")` 策略

后缀 `!!` 默认产生 **`W0204`** 警告，提醒开发者此处可能以退出码 `101` 崩掉：

- **库代码（`std/` 与对外 `.zp` 包）**：默认**禁止**使用 `!!` 或宽泛开启 `@allow("unwrap")`，所有可恢复错误一律返回 `Result<T, E>` 或 `Option<T>`。
- **测试、脚本与已完成边界校验的入口函数**：若确实需要 `!!`，只在**最小函数粒度**标注 `@allow("unwrap")` 并附加注释说明前置条件；切勿大面积压制警告。

```zynx
import "std/io/console";
import "std/core/option";

@allow("unwrap")
fn mustFirst([]int xs) => int {
    // 仅在调用方保证非空时解包
    Option<int> first = if xs.len > 0 { Option::Some(xs[0]) } else { Option::None };
    return first!!;
}

fn main() => int {
    int v = 99;
    []int xs = [];
    // 若传入非空切片则返回首元素；此处演示显式安全回退
    int out = if xs.len > 0 { mustFirst(xs) } else { v };
    printf("out={}\n", out);
    return 0;
}
```

预计输出：

```text
out=99
```

## 下一站

- 划清 `std/`、FFI、系统调用与 `@asm` 的安全边界 → [04 C ABI、系统调用与 `@asm` 安全边界](04-interop-and-unsafe.md)
