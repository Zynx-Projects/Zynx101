# Zynx101

[中文](README.md) | [English](README.en.md) | [总目录 / SUMMARY](SUMMARY.md)

**Zynx101** 是一套**完全独立、自包含**的 Zynx `0.2.3` 系统编程深度教程（CC-BY-4.0）。本教程不依赖外部前端构建工具，不依赖外部主仓库文档跳转，从零基础一路深入到**内存字节布局、单态化机制、RAII/LIFO 析构、无锁原子、原生 syscall 网络、C ABI 跳板与编译器性能优化实战**。

## 这套教程有什么不同

- **不止教你“怎么写”，更讲透“底层发生什么”**：每课配齐核心原理、ASCII/Mermaid 内存布局图、逐步执行追踪、编译器视角与设计取舍（对比 C / Rust / Kotlin）。
- **覆盖 Zynx `0.2.3` 全部语言与标准库特性**：共 **6 卷 24 章 + 4 篇自包含参考附录**，涵盖 43 个关键字、定宽类型、`@repr(C)`、泛型、`try`、`!!`、命名/默认参数、`this` 扩展函数、闭包 `Fn`、OOP/vtable、`Arena`、`Rc`/`Arc`、`Deque`/`RingBuf`/`BitSet`/`HashMap`、`Complex`/`Matrix`、`std/ffi`、`std/net`、`zxdoc` 注释规范以及 `matmul_1024` 性能优化拆解。
- **全量可编译校验**：自带 `scripts/check_docs.{ps1,sh}`，提取并编译全部完整 ```` ```zynx ```` 代码块，同时校验双语文件 1:1 对齐与零死链。

## 学习路径

| 卷 | 章节 | 你将彻底掌握 |
| --- | --- | --- |
| **Part I：起步与值模型** | [01](zh-CN/01-first-program.md)–[04](zh-CN/04-control-flow-and-expressions.md) | 零工具链构建、`main` 签名、原始/定宽类型、补码与位运算、表达式控制流与 `goto` 边界 |
| **Part II：类型系统与抽象** | [05](zh-CN/05-enums-match-and-any.md)–[10](zh-CN/10-slices-strings-and-utf8.md) | `enum`/`match`/`any`、`Option`/`Result`/`try`/`!!`、重载/默认与命名参数/变参/解构、泛型单态化、结构体与 `@repr(C)`、切片与 UTF-8 所有权 |
| **Part III：资源、OOP 与函数式** | [11](zh-CN/11-closures-and-scope-helpers.md)–[13](zh-CN/13-classes-interfaces-and-oop.md) | `fn` vs `Fn` 闭包、`this` 扩展函数、`std/scope`、`defer`+RAII 交织顺序、`class`/`interface`/vtable 与 `E0244`/`E0245` |
| **Part IV：内存、容器与数值** | [14](zh-CN/14-memory-alloc-and-arena.md)–[17](zh-CN/17-math-complex-and-matrix.md) | L0/L1/L2 内存分层、对齐分配与 `Arena`、`Rc<T>`/`Arc<T>`、`Vec`/`Deque`/`RingBuf`/`BitSet`/`HashMap`/`std/json`、`Complex` 与 `Matrix` |
| **Part V：模块、系统、并发与网络** | [18](zh-CN/18-modules-manifests-and-packages.md)–[22](zh-CN/22-networking-with-std-net.md) | `.zm` 清单与 `std_hash`、`fs`/`io`/`dir`/`path`/`os`/`process`/`time`、`std/ffi` 与 C ABI、`thread`/`sync`/`async`、三端 `std/net` |
| **Part VI：工程实战与工具链** | [23](zh-CN/23-diagnostics-and-capstone.md)–[24](zh-CN/24-toolchain-style-and-docs.md) | 三段制错误码、`@error`/`panicCode`、完整 CLI 综合项目、7 工具工作流、风格红线与 `zxdoc` 规范 |
| **参考附录（完全自包含）** | [A](zh-CN/appendix-a-grammar-and-cli.md)–[D](zh-CN/appendix-d-internals-and-perf.md) | 完整文法/关键字/优先级/CLI、完整错误码与标准库矩阵、冷门语法与 C 式自由、内部架构与 `matmul_1024` 提速实战 |

## 完整目录（中文）

### Part I：起步与值模型
1. [第 1 课：第一个程序与运行机制](zh-CN/01-first-program.md)
2. [第 2 课：值、原始类型、字面量与表达式](zh-CN/02-values-types-and-expressions.md)
3. [第 3 课：定宽数值类型、显式转换与位运算](zh-CN/03-fixed-width-and-casts.md)
4. [第 4 课：控制流、表达式块与 `goto` 边界](zh-CN/04-control-flow-and-expressions.md)

### Part II：类型系统与抽象
5. [第 5 课：枚举、穷尽 `match` 与 `any` 动态箱](zh-CN/05-enums-match-and-any.md)
6. [第 6 课：`Option<T>`、`Result<T, E>`、`try` 与 `!!`](zh-CN/06-option-result-and-try.md)
7. [第 7 课：函数、重载、变参、默认/命名参数与解构](zh-CN/07-functions-overloads-and-ergonomics.md)
8. [第 8 课：泛型与编译期单态化](zh-CN/08-generics-and-monomorphization.md)
9. [第 9 课：结构体、裸指针、对齐与 `@repr(C)`](zh-CN/09-structs-pointers-and-layout.md)
10. [第 10 课：切片、UTF-8 字符串与拥有语义](zh-CN/10-slices-strings-and-utf8.md)

### Part III：资源、OOP 与函数式
11. [第 11 课：闭包、`this` 扩展函数与 `std/scope`](zh-CN/11-closures-and-scope-helpers.md)
12. [第 12 课：`defer` 与 RAII 确定性清理](zh-CN/12-defer-and-raii-lifetime.md)
13. [第 13 课：类、接口、多态与 `new`/`delete`](zh-CN/13-classes-interfaces-and-oop.md)

### Part IV：内存、容器与数值
14. [第 14 课：分层内存控制、对齐分配与 `Arena`](zh-CN/14-memory-alloc-and-arena.md)
15. [第 15 课：引用计数 `Rc<T>` 与 `Arc<T>`](zh-CN/15-reference-counting-rc-arc.md)
16. [第 16 课：泛型容器与 JSON 处理](zh-CN/16-collections-and-json.md)
17. [第 17 课：数学库、复数与 `Matrix`](zh-CN/17-math-complex-and-matrix.md)

### Part V：模块、系统、并发与网络
18. [第 18 课：模块、`.zm` 清单与 `.zp` 包](zh-CN/18-modules-manifests-and-packages.md)
19. [第 19 课：文件系统、目录、路径、进程与时间](zh-CN/19-os-fs-dir-process-and-time.md)
20. [第 20 课：C ABI、链接输出与 `std/ffi` 动态加载](zh-CN/20-ffi-and-c-abi.md)
21. [第 21 课：并发、原子原语、线程与协作式执行器](zh-CN/21-concurrency-threads-and-async.md)
22. [第 22 课：三端 TCP/UDP 网络编程与 HTTP 解析](zh-CN/22-networking-with-std-net.md)

### Part VI：工程实战与工具链
23. [第 23 课：错误码体系、排查方法论与综合 CLI 项目](zh-CN/23-diagnostics-and-capstone.md)
24. [第 24 课：独立工具链、代码风格与 `zxdoc` 注释规范](zh-CN/24-toolchain-style-and-docs.md)

### 附录（自包含速查）
- [附录 A：形式文法、关键字、优先级与 CLI 全表](zh-CN/appendix-a-grammar-and-cli.md)
- [附录 B：错误码总表与标准库能力矩阵](zh-CN/appendix-b-errors-and-stdlib-matrix.md)
- [附录 C：不常用语法与 C 式编程自由边界](zh-CN/appendix-c-less-common-syntax.md)
- [附录 D：`0.2.3` 编译器内部机制与性能优化实战](zh-CN/appendix-d-internals-and-perf.md)

## 本地校验教程示例

需要本机已准备好 `zynxc`（`0.2.3`）与对应 `std/` 目录：

```powershell
# Windows
pwsh -NoProfile -File scripts/check_docs.ps1 -Zynxc "<path-to-zynxc.exe>" -StdDir "<path-to-std>"

# Linux / macOS
bash scripts/check_docs.sh --zynxc "<path-to-zynxc>" --std-dir "<path-to-std>"
```

## 许可

本教程采用 [CC-BY-4.0](LICENSE) 许可发布。
