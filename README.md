# Zynx101

[中文](README.md) | [English](README.en.md) | [总目录 / SUMMARY](SUMMARY.md) | [从第 1 课开始 →](zh-CN/01-first-program.md)

> **版本提示（2026-12-22）**：本教程先行覆盖 **Zynx `0.2.3`**（源码主线），而公开 Release 下载包当前为 **`v0.2.2`**。涉及 `0.2.3` 新增/修复的行为（Linux `mmap` OOM 统一返回 `null`、`delete` 跨分支 `may-be-freed` 合并、逃逸 `this` 警告 `W0202`）均已在对应章节标注版本门槛。

**Zynx101** 是一套除编译器 `zynxc` 与外置 `std/` 外无其他依赖的 Zynx 系统编程教程（CC-BY-4.0），从第一个可执行文件逐步讲到内存布局、单态化、`defer`/RAII、原子与线程、原生 syscall 网络、C ABI 跳板与性能优化案例。

- **仓库与反馈**：[Zynx 编译器仓库](https://github.com/Zynx-Projects/Zynx) · [Release 下载](https://github.com/Zynx-Projects/Zynx/releases) · [Zynx101 教程仓库](https://github.com/Zynx-Projects/Zynx101) · [反馈问题](https://github.com/Zynx-Projects/Zynx101/issues)

<a id="install"></a>
## 获取 Zynx（安装与首次运行）

本教程依赖对应平台的 `zynxc` 编译器和 `std/` 目录（教程仓库本身不包含二进制）。

1. 前往 [Zynx Releases](https://github.com/Zynx-Projects/Zynx/releases) 下载对应平台压缩包（及 `SHA256SUMS.txt`）：
   - Windows x64：`zynx-<ver>-windows-x64.zip`
   - Linux x64：`zynx-<ver>-linux-x64.tar.gz`
   - macOS Apple Silicon（ARM64）：`zynx-<ver>-macos-arm64.tar.gz`
2. 校验 SHA-256（可选但推荐）：
   - Windows：`Get-FileHash zynx-<ver>-windows-x64.zip -Algorithm SHA256`
   - Linux / macOS：`sha256sum -c SHA256SUMS.txt`（或 `shasum -a 256`）
3. 解压后保留 `std/` 目录与 `zynxc`（及 `zxtest`/`zxfmt`/`zxdoc`/`zxdb`/`zxprof`/`zxpkg`）同级，并把解压目录加入 `PATH`；若把 `std/` 放到别处，运行时显式传 `--std-dir <dir>` 或设 `ZYNX_STD_DIR`。
4. **冷检出源码自举提示**：`bootstrap/stage0/` 下的种子二进制被 `.gitignore` 忽略、不随源码提交；若要从源码自举，需先从 Release 下载 `stage0-zynxc-<target>` 放入 `bootstrap/stage0/`（或传 `--stage0 <path>` / `ZYNX_STAGE0`）。
5. 验证安装：

```text
zynxc --version
zynxc run hello.zx
```

## 版本对照表

| 教程修订 | 目标编译器 | 公开 Release | 关键差异 |
| --- | --- | --- | --- |
| `2026-12-22`（当前） | `0.2.3`（主线先行） | `v0.2.2` | `0.2.3` 新增 `W0202`、跨分支 `delete` 合并、Linux `mmap` OOM 返回 `null`；`0.2.2` 已含 `std/net`、`std/ffi`、`@error("EUXXX")`、`printf` 统一格式与 `W0201` |

## 本教程特色与校验范围

- **底层视角与对照**：多数章节配备核心原理图（ASCII/Mermaid）、执行追踪、常见报错与 C / Rust / Kotlin 对比（附录 A 另列核心文法速览，完整权威文法以编译器仓库 `docs/grammar.md` 为准）。
- **核心覆盖范围**：**6 卷 24 章 + 4 篇参考附录**，覆盖 43 个关键字、定宽类型、`@repr(C)`、泛型、`try`、`!!`、命名/默认参数、`this` 扩展函数、`Fn` 闭包、`class`/`interface`/vtable、`Arena`、`Rc`/`Arc`、泛型容器、`std/ffi`、`std/net`、工具链与 `matmul_1024` 调优拆解。
- **示例编译校验边界**：自带 `scripts/check_docs.{ps1,sh}`，校验中英文件 1:1 对齐、相对链接，并提取编译全部**含 `fn main(` 的完整 ```` ```zynx ```` 代码块**（不含局部代码片段、练习答案或故意报错示例）。

<a id="value-semantics"></a>
## 值语义与 Move-Only 类型总表

Zynx 当前**未实现显式拷贝构造函数**，也没有 Rust 式借用检查器。赋值/传参/返回/存容器均按字节值拷贝，因此管理堆资源或句柄的类型须遵守以下契约：

| 类型 | 拷贝/赋值/传参行为 | 元素/环境析构 | 安全规则 |
| --- | --- | --- | --- |
| `int` / `u8` / `i8`–`u64` / `f32` / `float` / `bool` / 纯值 `struct` | 按值深拷贝 | 无析构 | 可自由复制 |
| 含裸指针 `*T` 的 `struct` | **浅拷贝**（复制指针值） | 无析构 | 自行保证指向内存有效且不重复 `free` |
| `str`（16B `{ptr, len}`） | 浅拷贝切片视图 | 无自动释放 | 须区分借用（字面量、`arg_get`、`str_trim`、`String.view()`）与堆拥有（`read_file`/`try_read_file`/`str + str`/`json_get_str` 等）；Windows 下 `env_get` 每次调用内部会分配并泄漏 |
| `[]T`（24B `{ptr, len, cap}`） | 浅拷贝切片头 | 无自动释放 | `!!` 仅检查 `ptr != null` |
| `Fn(...) => R`（16B 闭包胖指针） | 浅拷贝 `{code_ptr, env_ptr}` | 当前代码生成**不自动递减/释放 `env_ptr`**（`rc=1`, `drop_fn=0`） | 不可变捕获按字节拷贝，可变捕获装箱共享 heap cell；捕获 `this` 逃逸报 `W0202` |
| 带 `~Class()` 的类（`String` / `StringBuilder` / `Vec<T>` / `Deque<T>` / `RingBuf<T>` / `HashMap<K, V>` / `Matrix` / `Arena` / `TcpStream` / `TcpListener` / `UdpSocket` / `Lock`） | **视为 Move-Only**（编译器暂未禁止按值拷贝，误拷贝会导致双重释放！） | 仅释放自身主缓冲/句柄；**`Vec`/`Deque`/`RingBuf`/`HashMap`/`Arena` 不逐个调用元素 `~T()`** | 通过 `*T` 指针传参/借用，勿随意按值复制或存入容器后依赖自动析构 |
| `Rc<T>` / `Arc<T>` | **必须用 `Rc<T>(r.share())` / `Arc<T>(a.share())` 显式共享** | 仅释放 `T` 本身字节，**不递归调用 `T` 的嵌套析构函数** | 直接 `Rc<T> b = a;` 会造成双重递减；`T` 内勿嵌套拥有堆缓冲的 RAII 类 |

## 学习路径（建议从第 1 课开始）

| 卷 | 章节 | 适合人群 | 预计时长 | 核心内容 |
| --- | --- | --- | --- | --- |
| **Part I：起步与值模型** | [01](zh-CN/01-first-program.md)–[04](zh-CN/04-control-flow-and-expressions.md) | 编程入门 / 转自 C、Rust、Go | 2–3 小时 | 安装与 `main`、原始/定宽类型、优先级陷阱、表达式控制流与 `goto` |
| **Part II：类型系统与抽象** | [05](zh-CN/05-enums-match-and-any.md)–[10](zh-CN/10-slices-strings-and-utf8.md) | 已掌握 Part I | 4–5 小时 | `enum`/`match`/`any`、`Option`/`Result`/`try`/`!!`、重载与命名参数、泛型、`@repr(C)`、切片与 UTF-8 |
| **Part III：资源、OOP 与函数式** | [11](zh-CN/11-closures-and-scope-helpers.md)–[13](zh-CN/13-classes-interfaces-and-oop.md) | 需管理生命周期 | 2–3 小时 | 闭包捕获语义与 `W0202`、`defer`/RAII、`class`/接口/`virtual`/`delete` 分支检查 |
| **Part IV：内存、容器与数值** | [14](zh-CN/14-memory-alloc-and-arena.md)–[17](zh-CN/17-math-complex-and-matrix.md) | 系统与数值开发 | 3–4 小时 | L0–L2 内存与 `Arena`、`Rc`/`Arc`、泛型容器与 JSON、`Complex`/`Matrix` |
| **Part V：模块、系统、并发与网络** | [18](zh-CN/18-modules-manifests-and-packages.md)–[22](zh-CN/22-networking-with-std-net.md) | 应用与服务端 | 4–5 小时 | `.zm`/`std_hash`、文件/进程/时间、`std/ffi`、线程/原子/数据竞争、TCP 字节流与 UDP |
| **Part VI：工程实战与工具链** | [23](zh-CN/23-diagnostics-and-capstone.md)–[24](zh-CN/24-toolchain-style-and-docs.md) | 综合实战 | 2–3 小时 | 错误码、`@error`、CLI 词频统计实战、7 工具成熟度与 `zxdoc` 规范 |
| **附录（速查参考）** | [A](zh-CN/appendix-a-grammar-and-cli.md)–[D](zh-CN/appendix-d-internals-and-perf.md) | 随时查阅 | 按需 | 核心文法/CLI、错误码/标准库矩阵、冷门语法/C 式自由、内部架构与基准方法 |

## 本地校验教程示例

需要本机已准备好 `zynxc` 与对应 `std/` 目录：

```powershell
# Windows
pwsh -NoProfile -File scripts/check_docs.ps1 -Zynxc "<path-to-zynxc.exe>" -StdDir "<path-to-std>"

# Linux / macOS
bash scripts/check_docs.sh --zynxc "<path-to-zynxc>" --std-dir "<path-to-std>"
```

## 许可

本教程采用 [CC-BY-4.0](LICENSE) 许可发布。
