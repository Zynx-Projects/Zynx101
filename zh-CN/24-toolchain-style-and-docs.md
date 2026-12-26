# 第 24 课：独立工具链、代码风格与 `zxdoc` 注释规范

## 1. 学习目标与前置知识 `必学` { #goals }

- **前置知识**：[第 23 课](23-diagnostics-and-capstone.md)。
- **本课目标**：
  1. 了解并选用 Zynx 配套的 **7 个纯 Zynx 工具**（默认安装包分发 6 个核心工具：`zynxc`、`zxfmt`、`zxdoc`、`zxdb`、`zxprof`、`zxtest`；`zxpkg` **默认安装包不含**，保留在源码树构建与 CI 测试）及其当前成熟度。
  2. 掌握 Zynx 的推荐命名规范与默认自由边界（注意 opt-in 门禁如 `--strict` `E0243` 与 `zxfmt --check` 会按需报错）。
  3. 掌握 4 类注释契约（`//`、`/* */`、`///`、`//!`）、结构化文档小节与工程标记规则（严禁裸 `TODO`/`FIXME`）。

---

## 2. 独立工具链全景 `必学` { #toolchain-overview }

Zynx `0.5.0` 自带一套全部用纯 Zynx 写成的配套工具，零 Python / Node / LLVM / GCC 外部依赖（因尚无官方包服务器，默认安装包与便携包仅发 **6 个核心工具，不含 `zxpkg`**）：

| 工具 | 核心职责 | 常用命令 |
| --- | --- | --- |
| **`zynxc`** | 编译器 / 运行器 / 打包器 | `zynxc build`、`zynxc run`、`zynxc lex`、`zynxc parse` |
| **`zxfmt`** | 基于共享 CST 的无损格式化器 | `zxfmt <path...>`、`--write`、`--check`、`--verify`、`--recursive`/`-r`（`0.5.0` 起支持多路径与递归；目录不传 `-r` 报退出码 `2`） |
| **`zxdoc`** | 文档提取、导出与注释/标记检查器 | `zxdoc <file\|dir> -o <out> [--format md\|txt\|html] [--all]`、`--symbol <name>`、`--check`、`--deny-missing`、`--check-markers`（单次**一个**路径） |
| **`zxdb`** | 独立 DWARF v4 调试器 / 符号化器 | `inspect`、`symbols`、`addr2line`、`run [--break <sym>]`、`dap` |
| **`zxprof`** | `ZPROF1` 性能追踪分析器 | `chrome`、`flamegraph`、`summary` |
| **`zxpkg`** *（默认安装包不含）* | 包管理、`.zp` 打包与 `ZYNXLOCK2` 锁（仅源码树/CI） | `init`、`build`、`pack`、`lock`、`verify` |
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

# 4. 格式化（支持多路径与 -r 递归）与文档检查（zxdoc 单次一个路径）
zxfmt --check src/main.zx src/util.zx
zxfmt --recursive --check src/
zxdoc --check src
zxdoc --check-markers src
zxdoc src -o docs_api --format html
zxdoc std/arena.zx --symbol Arena::reset

# 5. 使用源码树自举构建的 zxpkg（默认安装包不含 zxpkg）
zxpkg init mytool
zxpkg build --dir mytool
zxpkg lock --dir mytool --lock mytool/zynx.lock
zxpkg verify --lock mytool/zynx.lock
```

> 提醒：`zxfmt` 自 `0.5.0` 起已支持多路径与 `--recursive` / `-r`（传入目录却未加 `-r` 会以退出码 `2` 报错）；`zxdoc` 当前每次调用仍只接受**单个** `<file|dir>` 参数。`zxpkg` 因尚无官方包服务器，默认不随安装包或便携包分发。

---

## 3. 推荐代码风格与“永不报错”原则 `必学` { #code-style }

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

## 4. 4 类注释规范与 `zxdoc` 文档契约 `选学` { #zxdoc-comments }

| 语法 | 定位 | 提取进 API 文档？ |
| --- | --- | --- |
| `// ...` | 普通行注释（解释“为什么”，而非“是什么”） | 否（`zxfmt` 原样保留） |
| `/* ... */` | 块注释（支持**任意深度嵌套**，未闭合报 `E0002`） | 否（`zxfmt` 原样保留） |
| `/// ...` / `/** ... */` | 外部文档注释（紧贴声明上方，**中间不得有空行**） | **是** |
| `//! ...` | 模块级文档注释（位于文件最顶部） | **是** |

> **细节规则**：
>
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

预计输出：*（无 stdout 输出，退出码 `0`；本例用于演示 `zxdoc` 注释规范）*

### 4 个大写工程标记（`--check-markers` 强制检查）

| 标记 | 规则 |
| --- | --- |
| `// SAFETY: ...` | 裸指针解引用、`@extern`、手动 `free`/`delete` 或依赖 `--unchecked` 假设处说明安全理由 |
| `// BOOTSTRAP: ...` | 说明为何某段源码刻意避开新语法以兼容锁定的老版本自举种子 |
| `// TODO(phase-X): ...` | **禁止裸 `TODO`！** 必须挂钩阶段/任务标签，并在对应阶段验收时清零 |
| `// FIXME(tag): ...` | **禁止裸 `FIXME`！** 同上，必须带标签并在修复关闭前清零 |

---

## 5. 继续阅读第 25 课 `选学` { #wrap-up }

接下来可阅读第 25 课了解纯 Zynx 密码学与随机模块（注意：`std/entropy` 与 `std/rand` 长期保留在 `std/`，`std/crypto` 已标 `deprecated (v0.6)` 并计划于 `v0.7` 迁出），或把附录当作随时翻查的手册：
- [第 25 课：密码学基础（`std/crypto`）与随机数（`std/rand`）](25-crypto-and-rand.md)
- [附录 A：形式文法、关键字、优先级与 CLI 全表](appendix-a-grammar-and-cli.md)
- [附录 B：错误码总表与标准库能力矩阵](appendix-b-errors-and-stdlib-matrix.md)
- [附录 C：不常用语法与 C 式编程自由边界](appendix-c-less-common-syntax.md)
- [附录 D：0.5.0 编译器内部机制与性能优化实战](appendix-d-internals-and-perf.md)

---

## 补充：工具成熟度、安装方式、命名迁移与下一步 `深入` { #supplement-notes }

| 工具 | 成熟度 / 当前边界 |
| --- | --- |
| `zynxc` | 核心自举工具（三端 PE32+ / 静态 ELF64 / Mach-O） |
| `zxtest` | 稳定用于仓库验收（含 `--fixed-point` 与 `///` doctest） |
| `zxfmt` | 可用（无损 CST，`--check`/`--write`/`--verify`，`0.5.0` 支持多路径与 `--recursive`/`-r`） |
| `zxdoc` | 可用（`--check-markers .` 可直接接入 CI 门禁） |
| `zxdb` | 早期可用（DWARF v4 检查/`addr2line`/基础 `run` 与 DAP） |
| `zxprof` | 早期可用（`flamegraph` 输出 folded 文本，需外部工具渲染 SVG） |
| `zxpkg` | 早期可用（无中心注册表；`0.5.0` 起 `ZYNXLOCK2` 改为真实 **SHA-256** 并支持 `zxpkg lock` `dep:<alias>=<sha256>`；因尚无官方包服务器，默认不随安装包分发到用户电脑） |

- **安装与命名过渡**：默认安装包（NSIS / `.pkg` / `.deb` / `.rpm`）及便携压缩包分发 6 个核心工具（不含 `zxpkg`；全部 7 个工具仍可通过自举构建至 `target/bootstrap-native/` 并参与 CI 测试）。新 L2 API 采用 `camelCase`（如 `isEmpty`），历史 L0/L1 原语（如 `read_file`、`is_empty`）保持兼容并存。
- **CI 接入示例**：

```bash
# 多路径与递归格式化检查（目录不传 -r/--recursive 会以退出码 2 报错）
zxfmt --check src/a.zx src/b.zx
zxfmt --recursive --check src/

# 文档标记与 API 文档导出/查询
zxdoc --check-markers .
zxdoc std/rc.zx -o build/docs --format md
zxdoc std/rc.zx --symbol tryGet

# 依赖哈希锁定（源码树构建的 zxpkg）
zxpkg lock --dir . --lock zynx.lock
zxpkg verify --dir . --lock zynx.lock
```

- **下一步**：前往 [Zynx 仓库](https://github.com/Zynx-Projects/Zynx) 查看更新日志/参与反馈，或在 [Zynx101 Issues](https://github.com/Zynx-Projects/Zynx101/issues) 报告教程问题。
---

## `v0.6` 预览更新：优化等级、纯 Zynx 二进制校验与二进制加固 `深入` { #v06-preview-toolchain }

- **四档优化等级**：`-O0`（默认，`-g` 强制 `-O0`）、`-O1`、`-O2`（`-O`）、`-O3`（含定宽整数/浮点字面量传播、纯标量叶函数内联与寄存器分配扩展）。
- **纯 Zynx 二进制格式校验器**（`lib/zynx_binfmt/verify.zx`）：零 Python 依赖，校验 ELF64、PE32+（含 ASLR/`.reloc`）、COFF64、Mach-O 64（含 `LC_CODE_SIGNATURE` 页级 SHA-256）、静态归档、`ZPX1` `.zp` 与 `ZXA1`。通过 `zxtest --opt --binfmt-verify` 或 `zxtest --verify-binfmt` 调用。
- **二进制加固**：PE32+ 启用 `DYNAMIC_BASE | HIGH_ENTROPY_VA`（`0x8160`）与 `.reloc`；ELF64 新增不可执行 `PT_GNU_STACK`（`RW`）。
- **`zxdoc --check-markers`**：递归扫描目录时自动跳过 `.git`、`target`、`tests/invalid` 与 `differential/invalid`（直接传入无效文件/目录时仍返回退出码 `1`）。
