# Zynx101

[中文](index.md) | [English](index.en.md) | [在线游乐场](playground/index.html) | [总目录](SUMMARY.md) | [官方包](zh-CN/packages/index.md) | [术语表](zh-CN/reference/glossary.md)

**Zynx `v0.8.0-alpha.1` 系统编程教程（CC-BY-4.0）**：代码先行、输出必验、零外部依赖（只需要 `zynxc` 与外置 `std/`：38 个 `.zx` 模块 / 13,827 行，含 `.zm` 共 49 个文件），并内置浏览器端 WebAssembly 在线游乐场。

[3 分钟开始写第一个程序 →](zh-CN/get-started/01-install.md){ .zynx-cta-primary } [打开在线游乐场](playground/index.html){ .zynx-cta-secondary } [进入语言导览](zh-CN/tour/01-console-and-printf.md){ .zynx-cta-secondary }

快捷通道：[快速搭建第一个模块](zh-CN/get-started/03-first-module.md) · [Effective Zynx 地道指南](zh-CN/effective/01-style-and-layering.md) · [`v0.6.0 → v0.8.0-alpha.1` 迁移](zh-CN/reference/v06-to-v08-migration.md) · [WASM 与 32 位目标](zh-CN/guides/05-wasm-and-32bit.md) · [FAQ](zh-CN/reference/faq.md)

---

## 五轨学习路线 { #tracks }

无论你是第一次接触无 GC 系统语言，还是从 C / Rust / Go 转来，直接挑最适合的一轨进入：

| 轨道 | 篇数 | 预计时长 | 适合场景 | 起点 |
| --- | :---: | --- | --- | --- |
| **1. 快速上手（Get Started）** | 3 | 15 分钟 | 装好全部 7 个工具、跑通 Hello World、建多文件模块与离线 `.zp` 依赖 | [01 安装](zh-CN/get-started/01-install.md) |
| **2. 语言导览（Tour of Zynx）** | 22 | 8–10 小时 | 按依赖顺序逐个击破语法、类型、错误处理、RAII、内存、并发/`async`、网络、`FFI` 与 `@asm` | [01 控制台与 `printf`](zh-CN/tour/01-console-and-printf.md) |
| **3. 地道 Zynx（Effective Zynx）** | 5 | 2 小时 | 掌握项目惯例：命名分层、Move-Only (`E0248`) 决策树、错误处理选型、不安全边界与优化心法 | [01 风格与分层](zh-CN/effective/01-style-and-layering.md) |
| **4. 实战与官方包（Guides & Packages）** | 5 + 26 | 按需查阅 | 词频 CLI 实战、7 工具工作流、排障手册、随机与密码学配方、WASM 与 32 位目标，以及 8 个官方 `.zp` 包（每包简介 / 基础 / 进阶） | [实战](zh-CN/guides/01-capstone-wordcount-cli.md) · [官方包](zh-CN/packages/index.md) |
| **5. 参考与附录（Reference）** | 8 | 随时查表 | 术语表、43 关键字/文法/CLI、`E0001`–`E0416` 与 38 模块目录、冷门语法、编译器内部、`v0.5 → v0.6` 与 `v0.6 → v0.8` 迁移、FAQ | [文法与 CLI](zh-CN/reference/grammar-and-cli.md) |

---

## 新手最短路径（8 步写出小 CLI） { #fast-track }

不想一次读完 22 篇导览？先走这条精选主线：

1. [安装 7 个随包工具](zh-CN/get-started/01-install.md)
2. [Hello World 与运行机制](zh-CN/get-started/02-hello-world.md)
3. [控制台与 `printf`](zh-CN/tour/01-console-and-printf.md)
4. [变量、原始类型与字面量](zh-CN/tour/02-variables-and-primitives.md)
5. [控制流与表达式块](zh-CN/tour/04-control-flow.md)
6. [函数、默认/命名参数与解构](zh-CN/tour/05-functions-and-ergonomics.md)
7. [结构体与 `this` 扩展函数](zh-CN/tour/06-structs-and-methods.md) → [切片与字符串](zh-CN/tour/07-slices-and-strings.md)
8. [`Option`/`Result` 与 `try`](zh-CN/tour/09-option-result-and-try.md) → [文件、路径与进程](zh-CN/tour/19-files-process-and-time.md) → [词频 CLI 实战](zh-CN/guides/01-capstone-wordcount-cli.md)

---

## `v0.8.0-alpha.1` 值语义与 Move-Only 总表 { #value-semantics }

Zynx 没有 Rust 式借用检查器，也没有隐式拷贝构造函数。带 `~Class()` 的类型支持受运行时 `drop_flag` 保护的单次所有权转移（移动后再使用报 **`E0252`**），闭包按值捕获析构类型未标 `@allow("copy")` 报 **`E0248`**：

| 类型 | 赋值 / 传参 / 捕获行为 | 析构 / 清理 | 安全准则 |
| --- | --- | --- | --- |
| `int` / `u8` / `i8`–`u64` / `f32` / `float` / `bool` / 纯值 `struct` | 按值深拷贝 | 无析构 | 自由复制 |
| 含裸指针 `*T` 的 `struct` | **浅拷贝**（只拷地址） | 无析构 | 自行保证不悬垂、不重复 `free` |
| `str`（16B `{ptr, len}`） | 浅拷贝切片视图 | 无自动释放 | 区分借用（字面量、`arg_get`、`env_get`、`String.view()`）与堆拥有（`read_file`/`try_read_file`/`str + str`/`json_get_str`/`env_get_owned`） |
| `[]T`（24B `{ptr, len, cap}`） | 浅拷贝切片头 | 无自动释放 | `!!` 仅检查 `ptr != null` |
| `Fn(...) => R`（16B 闭包胖指针） | 共享 `{code_ptr, env_ptr}` | **原子 RC + per-lambda `drop_fn`** | 可变捕获装箱共享；捕获 `this` 逃逸报 **`E0254`**；捕获析构类未标 `@allow("copy")` 报 **`E0248`** |
| 带 `~Class()` 的类（`String`/`StringBuilder`/`Vec<T>`/`Deque<T>`/`RingBuf<T>`/`HashMap<K, V>`/`Arena`/`Reactor`/`Channel<T>`/`Poller`/`TcpStream`/`TcpListener`/`UdpSocket`/`Lock`） | **单次 Move（`drop_flag` 防双析构）；复用报 `E0252`，捕获/拷贝报 `E0248`** | 容器与 `Channel` 通过 `dropInPlace<T>` 析构元素；`Arena::registerDrop` 执行 LIFO 回调 | 优先通过 `*T` 指针借用或 `Rc<T>`/`Arc<T>` 共享 |
| `Rc<T>` / `Arc<T>` | **显式调用 `Rc<T>(r.share())` / `Arc<T>(a.share())`** | 强引用归零时 **`dropInPlace<T>` 递归析构**；配套 **`Weak<T>`/`ArcWeak<T>`** | 移动后复用报 `E0252`；无环检测 |

---

## 本教程的设计原则 { #about }

- **代码先行**：先跑通 10–20 行最小自包含示例，再用短句拆解关键行。
- **正反例成对**：每篇导览均配可复现报错示例（由 `scripts/check_docs.{ps1,sh}` 的 `// expect-error:` 断言守护），防止文档与编译器漂移。
- **不讲历史补丁**：正文描述当前 `v0.8.0-alpha.1` 的权威事实；与 `v0.5.0` 的历史差异统一收录于[迁移指南](zh-CN/reference/v05-to-v06-migration.md)。
- **折叠深挖**：底层 ABI、内存图与跨语言对比默认收在 *深入* 折叠区，既不打断新手，也方便系统工程师一次看透。

---

## 许可与反馈 { #license }

本教程采用 [CC-BY-4.0](LICENSE) 许可发布。Zynx 编译器与标准库采用 `MIT OR Apache-2.0` 双许可，编译出的程序产物不受该许可约束（无需署名）。

- [Zynx 编译器仓库](https://github.com/Zynx-Projects/Zynx) · [官方包仓库（Zynx-Packages）](https://github.com/Zynx-Projects/Zynx-Packages) · [Release 下载](https://github.com/Zynx-Projects/Zynx/releases) · [反馈教程问题](https://github.com/Zynx-Projects/Zynx101/issues)
