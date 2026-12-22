# 第 24 课：独立工具链、代码风格与 `zxdoc` 注释规范

[← 上一课](23-diagnostics-and-capstone.md) | [目录](../README.md) | [附录 A →](appendix-a-grammar-and-cli.md)

## 1. 学习目标与前置知识

- **前置知识**：[第 23 课](23-diagnostics-and-capstone.md)。
- **本课目标**：
  1. 熟练使用 Zynx 自带的 5 个纯自举配套工具：`zxfmt`、`zxdoc`、`zxdb`、`zxprof`、`zxpkg`（以及测试器 `zxtest`）。
  2. 掌握 Zynx 的推荐命名规范与 **“风格永不报错”** 自由边界。
  3. 掌握 4 类注释契约（`//`、`/* */`、`///`、`//!`）、结构化文档小节与工程标记规则（严禁裸 `TODO`/`FIXME`）。

---

## 2. 独立工具链全景

Zynx `0.2.3` 自带一套全部用纯 Zynx 写成的配套工具，零 Python / Node / LLVM / GCC 外部依赖：

| 工具 | 核心职责 | 常用命令 |
| --- | --- | --- |
| **`zynxc`** | 编译器 / 运行器 / 打包器 | `zynxc build`、`zynxc run`、`zynxc lex`、`zynxc parse` |
| **`zxfmt`** | 基于共享 CST 的无损格式化器 | `zxfmt <file.zx>`、`--write`、`--check`（注意：单次接受**一个**路径） |
| **`zxdoc`** | 文档提取、导出与注释/标记检查器 | `zxdoc <file\|dir> -o <out> [--format md\|txt\|html] [--all]`、`--symbol <name>`、`--check`、`--deny-missing`、`--check-markers`（单次**一个**路径） |
| **`zxdb`** | 独立 DWARF v4 调试器 / 符号化器 | `inspect`、`symbols`、`addr2line`、`run [--break <sym>]`、`dap` |
| **`zxprof`** | `ZPROF1` 性能追踪分析器 | `chrome`、`flamegraph`、`summary` |
| **`zxpkg`** | 包管理、`.zp` 打包与增量缓存 | `init`、`build`、`pack`、`verify` |
| **`zxtest`** | 测试、差分验证与 `///` doctest 执行器 | `zxtest [--fixed-point]` |

### 典型日常工作流

```text
# 1. 严格模式构建带调试信息与性能采样的程序
zynxc build --strict -g --timings --profile app.zprof src/main.zx -o app

# 2. 查看编译各阶段热点
zxprof summary app.zprof
zxprof flamegraph app.zprof > app.folded

# 3. 离线排查符号或启动 DAP 调试会话
zxdb inspect app
zxdb addr2line app 0x401230

# 4. 格式化与文档检查（单个路径一次调用）
zxfmt --check src/main.zx
zxdoc --check src
zxdoc --check-markers src
zxdoc src -o docs_api --format html
zxdoc std/arena.zx --symbol Arena::reset

# 5. 使用 zxpkg 管理项目与增量缓存
zxpkg init mytool
zxpkg build --dir mytool
zxpkg verify --lock mytool/zynx.lock
```

> 提醒：`zxfmt` 与 `zxdoc` 当前每次调用只接受**单个** `<file|dir>` 参数；检查多个目录时请分别调用。

---

## 3. 推荐代码风格与“永不报错”原则

以下是对**新增代码**推荐的命名约定（**仅作为约定与可选 lint，编译器永不因命名或排版拒编合法代码**）：

| 对象 | 推荐风格 | 示例 |
| --- | --- | --- |
| 局部变量、参数、字段 | `camelCase` | `byteCount`, `readyFlag` |
| 函数、方法 | `camelCase` | `readTextInto`, `allocArray` |
| 常量（全局 `val`） | `UPPER_SNAKE` | `OS_WINDOWS`, `MAX_RETRY` |
| `class` / `interface` / `struct` / `enum` / 变体 | `PascalCase` | `StringBuilder`, `IoError::NotFound` |
| 泛型形参 | 单大写或短 `PascalCase` | `T`, `K`, `V`, `Elem` |
| 文件 / 模块名 | `snake_case` | `std/arena`, `my_app` |

### L0 / L1 / L2 原语封装分层理念
- **L0**：约 40 个内置 `@extern("native")` 原语（如 `alloc`、`print`、`atomic_add`）。
- **L1**：与原语一一对应的薄包装（保留 C 式精准控制）。
- **L2**：面向日常开发的高层便利函数（返回 `Result<T, E>` 或 RAII 对象，如 `readTextInto`、`runProcessInto`、`Arena`）。

---

## 4. 4 类注释规范与 `zxdoc` 文档契约

| 语法 | 定位 | 提取进 API 文档？ |
| --- | --- | --- |
| `// ...` | 普通行注释（解释“为什么”，而非“是什么”） | 否（`zxfmt` 原样保留） |
| `/* ... */` | 块注释（支持**任意深度嵌套**，未闭合报 `E0002`） | 否（`zxfmt` 原样保留） |
| `/// ...` / `/** ... */` | 外部文档注释（紧贴声明上方，**中间不得有空行**） | **是** |
| `//! ...` | 模块级文档注释（位于文件最顶部） | **是** |

> 细节规则：
> - `////` 及以上（4 个以上连续斜杠）视作普通分隔线注释，不提取为文档。
> - `/*** ... ***/` 及以上（3 个以上连续 `*`）与空 `/**/` 视作普通块/分隔注释，不提取为文档。
> - 文档小节使用轻量英文 Markdown 一级标题：`# Parameters`、`# Returns`、`# Traps`、`# Safety`、`# Ownership`、`# ABI`、`# Example`（`zxdoc` 据此稳定识别与检查）。

### 文档注释正例（可直接编译）

```zynx
//! Minimal math helper module demonstrating zxdoc conventions.

/// Computes the inclusive midpoint between `lo` and `hi` without signed overflow.
///
/// # Parameters
/// - `lo`: lower bound (`lo <= hi` expected).
/// - `hi`: upper bound.
///
/// # Example
/// ```zynx
/// int m = midpoint(10, 20);
/// if m != 15 { return 1; }
/// ```
pub fn midpoint(int lo, int hi) => int {
    // Avoid `(lo + hi) / 2` overflowing for large positive integers.
    return lo + (hi - lo) / 2;
}

fn main() => int {
    return if midpoint(10, 20) == 15 { 0 } else { 1 };
}
```

### 4 个大写工程标记（`--check-markers` 强制检查）

| 标记 | 规则 |
| --- | --- |
| `// SAFETY: ...` | 裸指针解引用、`@extern`、手动 `free`/`delete` 或依赖 `--unchecked` 假设处说明安全理由 |
| `// BOOTSTRAP: ...` | 说明为何某段源码刻意避开新语法以兼容锁定的老版本自举种子 |
| `// TODO(phase-X): ...` | **禁止裸 `TODO`！** 必须挂钩阶段/任务标签，并在对应阶段验收时清零 |
| `// FIXME(tag): ...` | **禁止裸 `FIXME`！** 同上，必须带标签并在修复关闭前清零 |

---

## 5. 恭喜完成全部 24 课！

接下来你可以把附录当作随时翻查的手册：
- [附录 A：形式文法、关键字、优先级与 CLI 全表](appendix-a-grammar-and-cli.md)
- [附录 B：错误码总表与标准库能力矩阵](appendix-b-errors-and-stdlib-matrix.md)
- [附录 C：不常用语法与 C 式编程自由边界](appendix-c-less-common-syntax.md)
- [附录 D：0.2.3 编译器内部机制与性能优化实战](appendix-d-internals-and-perf.md)

---

[← 上一课](23-diagnostics-and-capstone.md) | [目录](../README.md) | [附录 A：形式文法、关键字、优先级与 CLI 全表 →](appendix-a-grammar-and-cli.md)
