# Zynx101

[中文](index.md) | [English](index.en.md) | [官方库](zh-CN/packages/index.md) | [总目录 / SUMMARY](SUMMARY.md) | [术语表](zh-CN/glossary.md)

<!-- REMOVE-AT-RELEASE: beta-notice -->
> **预览版公告（`v0.6.0-beta.1` + `main` 预演）**：本页面展示 Zynx `0.6.0-beta.1` 及当前 `main` 分支预演特性（含 `std/` 拆包、`E0248`、`ZIR` 与 `async`/`await`）。**Beta / 预览版内容仅供预览与尝鲜，部分特性和 API 可能在正式版发布前被修改或移除。** 需要稳定参考请切至[正式版（`v0.5.0`）](stable/index.md)。
<!-- /REMOVE-AT-RELEASE: beta-notice -->

**适合有编程基础、想深入系统开发的读者；零基础请先走快速上手路线（从第 0 课开始）。**

**Zynx101** 是一套除编译器 `zynxc` 与外置 `std/` 外无其他依赖的 Zynx 系统编程教程（CC-BY-4.0），从第一个可执行文件一路讲到内存布局、单态化、`defer`/RAII、原子与线程、原生 syscall 网络、C ABI 与性能优化案例。

[从第 0 课快速上手 →](zh-CN/00-quick-start.md){ .zynx-cta-primary } [下载安装](#install){ .zynx-cta-secondary }

辅助入口：[完整 25 课（从第 1 课开始）](zh-CN/01-first-program.md) · [官方库（`Zynx-Packages`）](zh-CN/packages/index.md) · [8 课快速路线](#fast-track) · [新手术语表](zh-CN/glossary.md) · [反馈问题](https://github.com/Zynx-Projects/Zynx101/issues)

---

## 快速上手路线（新手推荐，8 课） { #fast-track }

不想一开始啃完整 25 课？按这条路线走，每课**只看标 `必学` 的小节**，最快写出能读写文件的小 CLI 程序。

| 顺序 | 章节 | 这次只看什么 | 学完能做什么 |
| --- | --- | --- | --- |
| 1 | [00 快速开始](zh-CN/00-quick-start.md) | 全文（约 3 分钟） | 装好 `zynxc` 并跑通 Hello World |
| 2 | [02 值、变量与表达式](zh-CN/02-values-types-and-expressions.md) | `必学` 段 | 定义变量、理解基础类型与运算 |
| 3 | [04 控制流](zh-CN/04-control-flow-and-expressions.md) | `必学` 段 | 写 `if`、`while`、`for` 与表达式块 |
| 4 | [07 函数与参数](zh-CN/07-functions-overloads-and-ergonomics.md) | `必学` 段 | 拆分函数、用默认/命名参数 |
| 5 | [09 结构体基础](zh-CN/09-structs-pointers-and-layout.md) | `必学` 段（先跳过裸指针与 `@repr(C)`） | 把相关数据组织成 `struct` |
| 6 | [10 切片与字符串](zh-CN/10-slices-strings-and-utf8.md) | `必学` 段 | 处理 UTF-8 文本与切片数组 |
| 7 | [06 `Option` / `Result` 与 `try`](zh-CN/06-option-result-and-try.md) | `必学` 段 | 用类型安全的方式处理错误 |
| 8 | [19 文件读写与路径](zh-CN/19-os-fs-dir-process-and-time.md) | `必学` 段 | 读写本地文件并拼接路径 |
| *(收官可选)* | [23 综合 CLI 词频统计](zh-CN/23-diagnostics-and-capstone.md) | `必学` 段 | 串起全部基础做一个小 CLI 工具 |

> 其余章节（`01`、`03`、`05`、`08`、`11`–`18`、`20`–`22`、`24`–`25` 与附录 A–D）均标注为**进阶，按需查阅**。

---

## 获取 Zynx（安装与首次运行） { #install }

本教程依赖对应平台的 `zynxc` 编译器和 `std/` 目录（教程仓库本身不包含二进制）。

1. 前往 [Zynx Releases](https://github.com/Zynx-Projects/Zynx/releases) 下载**原生安装包**或**便携压缩包**（及 `SHA256SUMS.txt`）：
    - **原生安装包（推荐，自动配置 `PATH`）**：
        - Windows x64：`zynx-<ver>-windows-x64-setup.exe`（NSIS，支持当前用户/全部用户双模式；可选默认勾选 `ZYNX_STD_DIR` 以便 `cmd.exe` 裸调用）
        - macOS Apple Silicon（ARM64）：`zynx-<ver>-macos-arm64.pkg`（安装至 `/usr/local/lib/zynx/{bin,std}`，包装脚本在 `/usr/local/bin/*`；未签名包首次打开若被 Gatekeeper 拦截，可右键选择「打开」或先执行 `xattr -d com.apple.quarantine zynx-<ver>-macos-arm64.pkg`，也可用 `sudo installer -pkg zynx-<ver>-macos-arm64.pkg -target /`）
        - Linux x64（Debian/Ubuntu）：`zynx_<pkg_ver>_amd64.deb`（安装至 `/usr/lib/zynx/{bin,std}`，包装脚本在 `/usr/bin/*`；预发布版本 `-` 会映射为 `~`）
        - Linux x64（Fedora/RHEL）：`zynx-<pkg_ver>-1.x86_64.rpm`（布局与 `.deb` 一致；预发布版本 `-` 同样映射为 `~`）
    - **便携压缩包**：
        - Windows x64：`zynx-<ver>-windows-x64.zip`
        - Linux x64：`zynx-<ver>-linux-x64.tar.gz`
        - macOS Apple Silicon（ARM64）：`zynx-<ver>-macos-arm64.tar.gz`
2. 校验 SHA-256（可选但推荐）：
    - Windows：`Get-FileHash <安装包或压缩包> -Algorithm SHA256`
    - Linux / macOS：`sha256sum -c SHA256SUMS.txt`（或 `shasum -a 256`）
3. **便携包**解压后保留 `std/` 目录与 `zynxc`（及 `zxtest`/`zxfmt`/`zxdoc`/`zxdb`/`zxprof`）同级，并把解压目录加入 `PATH`；若把 `std/` 放到别处，运行时显式传 `--std-dir <dir>` 或设 `ZYNX_STD_DIR`。目前尚无官方包服务器，`zxpkg` 默认不随安装包或便携包分发（仍保留在源码树构建与 CI 测试中）。**`PATH` 优先级提示**：若同时保留了便携版与 `.deb`/`.rpm`/`.pkg` 安装版，`PATH` 中靠前的目录会优先命中。
4. **冷检出源码自举提示**：`bootstrap/stage0/` 下的种子二进制被 `.gitignore` 忽略、不随源码提交；若要从源码自举，需先从 Release 下载 `stage0-zynxc-<target>` 放入 `bootstrap/stage0/`（或传 `--stage0 <path>` / `ZYNX_STAGE0`）。
5. 验证安装：

```text
zynxc --version
zynxc run hello.zx
```

---

## 完整学习路径（6 卷 25 课 + 附录） { #full-path }

| 卷 | 章节 | 适合人群 | 预计时长 | 核心内容 |
| --- | --- | --- | --- | --- |
| **入门** | [00](zh-CN/00-quick-start.md) | 首次安装/零基础 | 3 分钟 | 装好 `zynxc`、跑通并修改 Hello World |
| **Part I：起步与值模型** | [01](zh-CN/01-first-program.md)–[04](zh-CN/04-control-flow-and-expressions.md) | 有基础 / 转自 C、Rust、Go | 2–3 小时 | 编译机制与 `main`、原始/定宽类型（`03` 进阶）、优先级陷阱、控制流与 `goto` |
| **Part II：类型系统与抽象** | [05](zh-CN/05-enums-match-and-any.md)–[10](zh-CN/10-slices-strings-and-utf8.md) | 已掌握 Part I | 4–5 小时 | `enum`/`match`/`any`（`05` 进阶）、`Option`/`Result`/`try`/`!!`、重载与命名参数、泛型（`08` 进阶）、`@repr(C)`、切片与 UTF-8 |
| **Part III：资源、OOP 与函数式** | [11](zh-CN/11-closures-and-scope-helpers.md)–[13](zh-CN/13-classes-interfaces-and-oop.md) | 进阶，按需查阅 | 2–3 小时 | 闭包捕获语义与 `W0202`、`defer`/RAII、`class`/接口/`virtual`/`delete` 分支检查 |
| **Part IV：内存、容器与数值** | [14](zh-CN/14-memory-alloc-and-arena.md)–[17](zh-CN/17-math-complex-and-matrix.md) | 进阶，系统与数值开发 | 3–4 小时 | L0–L2 内存、`Arena::registerDrop`、`Rc`/`Arc` 递归析构与 `Weak`、容器元素析构、标量数学（`Complex`/`Matrix` 已迁至 [`zx-matrix`](zh-CN/packages/zx-matrix.md)） |
| **Part V：模块、系统、并发与网络** | [18](zh-CN/18-modules-manifests-and-packages.md)–[22](zh-CN/22-networking-with-std-net.md) | 进阶，应用与服务端 | 4–5 小时 | `.zm`/`alias::Type`/`.zp` `@dep`、文件/进程/时间、`openLibResult`、`Channel<T>`/`std/poll`/`async`/`await` + `Reactor`（预览）、TCP/UDP（HTTP 已迁至 [`zx-http`](zh-CN/packages/zx-http.md)） |
| **Part VI：工程实战、工具链与安全基础** | [23](zh-CN/23-diagnostics-and-capstone.md)–[25](zh-CN/25-crypto-and-rand.md) | 综合实战 / 按需查阅 | 3–4 小时 | `E0248`–`E0250`、`@error`、CLI 词频统计、6 默认工具与纯 Zynx 二进制校验、`-O0`–`-O3`、`std/entropy`/`std/rand`（`std/crypto` 已迁至 [`zx-crypto`](zh-CN/packages/zx-crypto.md)） |
| **官方库（独立菜单）** | [官方库总览](zh-CN/packages/index.md) | 按需查阅 | 按需 | [`zx-crypto`](zh-CN/packages/zx-crypto.md) · [`zx-matrix`](zh-CN/packages/zx-matrix.md) · [`zx-http`](zh-CN/packages/zx-http.md) · [`zx-example`](zh-CN/packages/zx-example.md) · [`.zp` 指南](zh-CN/packages/guide.md) |
| **参考与附录** | [术语表](zh-CN/glossary.md)、[A](zh-CN/appendix-a-grammar-and-cli.md)–[D](zh-CN/appendix-d-internals-and-perf.md) | 随时查阅 | 按需 | 新手术语表、核心文法/CLI（含 `--zir`）、错误码/29 模块标准库矩阵、冷门语法、内部架构与 `ZIR` 概览 |

---

## 值语义与 Move-Only 类型总表 { #value-semantics }

Zynx 当前**未实现显式拷贝构造函数**，也没有 Rust 式借用检查器。赋值/传参/返回/存容器均按字节值拷贝，因此管理堆资源或句柄的类型须遵守以下契约：

| 类型 | 拷贝/赋值/传参行为 | 元素/环境析构 | 安全规则 |
| --- | --- | --- | --- |
| `int` / `u8` / `i8`–`u64` / `f32` / `float` / `bool` / 纯值 `struct` | 按值深拷贝 | 无析构 | 可自由复制 |
| 含裸指针 `*T` 的 `struct` | **浅拷贝**（复制指针值） | 无析构 | 自行保证指向内存有效且不重复 `free` |
| `str`（16B `{ptr, len}`） | 浅拷贝切片视图 | 无自动释放 | 须区分借用（字面量、`arg_get`、`str_trim`、`String.view()`）与堆拥有（`read_file`/`try_read_file`/`str + str`/`json_get_str`/`env_get_owned` 等）；Windows `env_get` 已改为自旋锁缓存（Linux 零分配 `envp`） |
| `[]T`（24B `{ptr, len, cap}`） | 浅拷贝切片头 | 无自动释放 | `!!` 仅检查 `ptr != null` |
| `Fn(...) => R`（16B 闭包胖指针） | 共享 `{code_ptr, env_ptr}` | 原子 RC + per-lambda `drop_fn`（16B ABI v1 布局不变） | 不可变捕获按字节拷贝，可变捕获装箱共享 heap cell；捕获 `this` 逃逸报 `W0202`，捕获带 `~Class()` 的类型未标 `@allow("copy")` 默认报错 **`E0248`** |
| 带 `~Class()` 的类（`String` / `StringBuilder` / `Vec<T>` / `Deque<T>` / `RingBuf<T>` / `HashMap<K, V>` / `Arena` / `Reactor` / `Channel<T>` / `Poller` / `TcpStream` / `TcpListener` / `UdpSocket` / `Lock`） | **Move-Only（默认报错 `E0248`，显式 `@allow("copy")` 可放行）** | `Vec`/`Deque`/`RingBuf`/`HashMap`/`Channel` 通过 `dropInPlace<T>` 析构元素；`Arena::registerDrop` 支持 LIFO 回调 | 通过 `*T` 指针传参/借用 |
| `Rc<T>` / `Arc<T>` | **必须用 `Rc<T>(r.share())` / `Arc<T>(a.share())` 显式共享** | 强引用归零时调用 **`dropInPlace<T>` 递归析构 `T`**；配套 **`Weak<T>` / `ArcWeak<T>`** 无锁升级 | 不含环检测；直接 `Rc<T> b = a;` 会触发 `E0248` 或双重递减 |

---

## 版本说明与对照表 { #versions }

> **版本说明（2026-12-25 · 预览版）**：本页与 **Zynx `v0.6.0-beta.1` 及当前 `main` 预演特性**对齐（标注“仅预览，正式版前可能修改或移除”）。稳定参考请访问[正式版 `v0.5.0` 快照](stable/index.md)。

| 教程修订 | 目标编译器 | 通道 / Release | 关键差异 |
| --- | --- | --- | --- |
| `2026-12-25`（当前预览） | `0.6.0-beta.1` + `main` 预演 | 预览版（Beta） | **Beta**：资源安全（`@allow("copy")`、闭包 RC/`drop_fn`、`dropInPlace<T>`、容器/`Rc`/`Arc` 递归析构、`Weak`/`ArcWeak`、`Arena::registerDrop`）、`Channel<T>`、`where T: Bound`（`E0249`）、`std/poll`、`openLibResult`/`loadSymResult`、`-O0`–`-O3` 优化管线、PE32+ ASLR / ELF64 `PT_GNU_STACK`、纯 Zynx `lib/zynx_binfmt/verify.zx`、`alias::Type`。**`main` 预演**：`std/` 拆包（29 `.zx` / 7,452 行，`zx-crypto`/`zx-matrix`/`zx-http`）、`W0205 -> E0248`、opt-in `ZIR`（x86-64 + ARM64、`f64`）、上下文 `async`/`await` + `Reactor`（`E0250`） |
| `2026-12-23`（正式版快照） | `0.5.0` | `v0.5.0` | [进入 `v0.5.0` 快照](stable/index.md)：`try { ... }` 块、`import ... as alias;`、`std/entropy` 拆分、`0b`/`0o`/`'a'`/`INT_MIN`、定位 `panic`、`Rc::tryGet`、`zxfmt --recursive`、`@dep`/`@bind`/`ZYNXLOCK2` SHA-256 |
| `2026-12-22`（历史） | `0.3.0` | `v0.3.0` | 原生安装包（NSIS / `.pkg` / `.deb` / `.rpm`）、`std/crypto`（Tier 1）、`std/rand` + `deviceRandom*`、双许可 `MIT OR Apache-2.0` |
| `2026-12-22`（历史） | `0.2.3` | `v0.2.3` | `W0202`、跨分支 `delete` 合并、Linux `mmap` OOM 返回 `null`（`0.2.2` 已含 `std/net`、`std/ffi`、`@error("EUXXX")`、`printf` 统一格式与 `W0201`） |

## 本教程特色、校验范围与链接 { #about }

- **底层视角与对照**：多数章节配备核心原理图（ASCII/Mermaid）、执行追踪、常见报错与 C / Rust / Kotlin 对比（附录 A 另列核心文法速览，完整权威文法以编译器仓库 `docs/grammar.md` 为准）。
- **核心覆盖范围**：**第 0 课 + 6 卷 25 章 + 官方库专题（6 篇）+ 术语表 + 4 篇参考附录**，覆盖 43 个关键字（`where`、`async`/`.await` 均为上下文语法）、定宽类型、`@repr(C)`、泛型与 `where`、资源安全（`E0248`/`dropInPlace`）、`std/poll` 与 `Reactor`、opt-in `ZIR`、29 个 `.zx` 标准库模块（7,452 行，含 `std.zm` 共 30 文件）及 4 个官方独立 `.zp` 包。
- **示例编译校验边界**：自带 `scripts/check_docs.{ps1,sh}`，校验中英文件 1:1 对齐、相对链接，并提取编译全部**含 `fn main(` 的完整 ```` ```zynx ```` 代码块**（不含局部代码片段、练习答案或故意报错示例）。
- **仓库与反馈**：[Zynx 编译器仓库](https://github.com/Zynx-Projects/Zynx) · [Release 下载](https://github.com/Zynx-Projects/Zynx/releases) · [Zynx101 教程仓库](https://github.com/Zynx-Projects/Zynx101) · [反馈问题](https://github.com/Zynx-Projects/Zynx101/issues)

## 本地校验教程示例 { #verify-locally }

需要本机已准备好 `zynxc` 与对应 `std/` 目录：

```powershell
# Windows
pwsh -NoProfile -File scripts/check_docs.ps1 -Zynxc "<path-to-zynxc.exe>" -StdDir "<path-to-std>"

# Linux / macOS
bash scripts/check_docs.sh --zynxc "<path-to-zynxc>" --std-dir "<path-to-std>"
```

## 许可 { #license }

本教程采用 [CC-BY-4.0](LICENSE) 许可发布。

> **编译器许可说明**：Zynx 编译器工具链与标准库自 `v0.3.0` 起采用 `MIT OR Apache-2.0` 双许可，且明确豁免编译产物（用 `zynxc` 编译出的程序，包括其中包含的标准库代码，不受该许可约束，可按任意条款分发，无需署名）。
