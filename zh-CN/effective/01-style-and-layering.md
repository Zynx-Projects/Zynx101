# 01 命名风格、L0–L2 分层与注释规范

> **一句话定位**：统一新增代码的命名、L0/L1/L2 封装分层、4 类注释语法与工程标记，同时牢记“风格永不作为编译错误”。 · **预计耗时**：10 分钟 · **前置**：完成 [语言导览](../tour/01-console-and-printf.md) 或已有 C/Rust/Go 经验

## 1. 命名约定与渐进迁移

新增代码遵循以下统一命名约定（`std/` 与 `compiler_zx/` 内部标识符与文档注释统一用英文）：

| 对象 | 风格 | 示例 |
| --- | --- | --- |
| 局部变量、参数、结构体/类字段 | `camelCase` | `byteCount`, `readyFlag` |
| 函数、方法 | `camelCase` | `readText`, `allocArray` |
| 常量（全局 `val` / 枚举常量值） | `UPPER_SNAKE` | `OS_WINDOWS`, `MAX_RETRY` |
| `class` / `interface` / `struct` / `enum` / 变体 | `PascalCase` | `StringBuilder`, `IoError::NotFound` |
| 泛型类型形参 | 单大写字母或短 `PascalCase` | `T`, `K`, `V`, `Elem` |
| 文件与模块名 | `snake_case` | `std/core/arena`, `lib/zynx_syntax` |
| 错误码与诊断消息 | `E0xxx` / `E1XXX` / `EUXXX` | `E0202`, `EU0A3` |

**渐进迁移原则**：既有 `std/` 中保留 `snake_case` 兼容包装（例如 `atomic_add` 与 `atomicFetchAdd` 并存），不做破坏性一次性重命名；原因之一是 `std_hash` 锁定整个 `std/` 目录。

> **设计红线：默认绝不因风格拒绝编译！** 命名、缩进与 C 式写法（裸指针、`goto`、非 `--strict` 隐式声明、`--unchecked`、紧凑排版）在 `zynxc` 中始终合法；风格检查只作为可选 lint 警告存在。

---

## 2. L0 / L1 / L2 原语封装分层

```mermaid
flowchart TD
    L0["L0：编译器内置原生原语（@extern('native')，约 40 个）"]
    L1["L1：薄封装（与原语 1:1 对应，不改语义）"]
    L2["L2：组合便利函数（Result<T, E> + RAII 所有权）"]
    L0 --> L1 --> L2
```

三条硬规则：

1. **一个 L2 函数只做好一件高频任务**：可恢复错误返回 `Result<T, E>`，堆资源返回 RAII 类而非让调用方手动 `free` / `str_free`。
2. **禁止隐藏或删除 L0/L1**：需要精确控制或偏 C 式写法的开发者永远可以直接调用 `alloc` / `free` / `realloc_bytes` / `dl_open` / `linux_syscall6`。
3. **写清底层契约**：每个 L2 函数在 `///` 注释中说明依赖哪些原语、谁负责释放，不引入隐式堆分配。

---

## 3. 4 类注释语法与 `///` 文档结构

| 语法 | 作用范围 | 是否进入 `zxdoc` 提取 |
| --- | --- | :---: |
| `// ...` | 普通行注释：解释 **Why（原因）** 而非 What（字面行为） | 否 |
| `/* ... */` | 块注释：支持**任意深度嵌套**（未闭合报 `E0002`） | 否 |
| `/// ...` / `/** ... */` | 外部文档注释：**紧贴声明上方，中间不得有空行** | **是** |
| `//! ...` | 模块级文档注释：放在 `.zx` 文件**最顶部** | **是** |

**歧义规避**：`////`（4 个及以上斜杠）、`/*** ... ***/`（3 个及以上 `*`）以及空 `/**/` 视作普通分隔注释，不会被 `zxdoc` 当作 API 文档提取；`///` 与声明之间插入空行会触发 `zxdoc --check` 悬空警告。

### 3.1 结构化文档小节（英文一级标题）

| 小节 | 何时使用 |
| --- | --- |
| `# Parameters` | 参数单位、范围、借用或转移语义不自解释时 |
| `# Returns` | 返回值契约、失败哨兵或所有权 |
| `# Traps` | 可能触发退出码 `101`（越界/除零/`INT_MIN/-1`/空 `!!`）或 `panic`（退出码 `1`） |
| `# Safety` | 涉及裸指针、`--unchecked` 或生命周期前提的 `pub` API **必填** |
| `# Ownership` | 返回或消费堆拥有资源的 API **必填** |
| `# ABI` | `@extern("c")` / `@extern("native")` 外部绑定 **必填** |
| `# Example` | 可由 `zxtest` doctest 编译验证的 ```` ```zynx ```` 示例 |

### 3.2 可编译正例

```zynx
import "std/io/console";
import "std/core/mem";

/// Allocates a zero-initialized array of `count` integers.
///
/// # Parameters
/// - `count`: number of elements (must be > 0).
///
/// # Ownership
/// - Caller owns the returned buffer and must release it with `free(ptr as *u8)`.
///
/// # Safety
/// - Returned pointer indexing is unchecked at runtime.
fn makeZeroedInts(int count) => *int {
    // SAFETY: caller validates count > 0 before indexing the buffer.
    return allocZeroed<int>(count);
}

fn main() => int {
    *int arr = makeZeroedInts(4);
    arr[0] = 42;
    printf("arr[0]={}\n", arr[0]);
    free(arr as *u8);
    return 0;
}
```

预计输出：

```text
arr[0]=42
```

---

## 4. 4 个工程标记注释（禁止裸 `TODO` / `FIXME`）

| 标记 | 用途与校验规则 |
| --- | --- |
| `// SAFETY: ...` | 每个裸指针解引用、`@extern` 封装、手动 `free`/`delete` 或 `--unchecked` 假设处说明安全前提 |
| `// BOOTSTRAP: ...` | 仅用于编译器及其导入的 `std/`，说明为何为兼容 `stage0` 避开某新语法 |
| `// TODO(phase-X): ...` | **禁止裸 `TODO`**；必须带路线图阶段标签，由 `zxdoc --check-markers` 校验，验收关闭时清零 |
| `// FIXME(tag): ...` | **禁止裸 `FIXME`**；必须带任务标签，修复关闭前清零 |

常用命令：

```text
zxfmt --verify src/
zxdoc --check std
zxdoc --check-markers std
zxdoc --symbol Arena::registerDrop std
```

## 下一站

- 判断何时按值拷贝、传 `*T`、`Arena` 还是 `Rc`/`Arc` → [02 值语义、所有权与 Move-Only 决策树](02-ownership-and-borrowing.md)
