# Summary

- [中文首页（Zynx v0.7.2）](index.md)
- [English Home (Zynx v0.7.2)](index.en.md)
- [在线游乐场 / Online Playground](playground/index.html)

# 中文教程（五轨 48 篇）

## 1. 快速上手（Get Started）
- [01 安装 7 个随包工具](zh-CN/get-started/01-install.md)
- [02 Hello World 与运行机制](zh-CN/get-started/02-hello-world.md)
- [03 第一个多文件模块与离线 .zp 包](zh-CN/get-started/03-first-module.md)

## 2. 语言导览（Tour of Zynx）
- [01 控制台 I/O 与统一 printf](zh-CN/tour/01-console-and-printf.md)
- [02 变量、原始类型与字面量](zh-CN/tour/02-variables-and-primitives.md)
- [03 定宽数值、显式转换与优先级](zh-CN/tour/03-fixed-width-and-casts.md)
- [04 控制流、表达式块与 goto](zh-CN/tour/04-control-flow.md)
- [05 函数、重载、变参、默认/命名参数与解构](zh-CN/tour/05-functions-and-ergonomics.md)
- [06 结构体与 this 扩展函数](zh-CN/tour/06-structs-and-methods.md)
- [07 切片、UTF-8 字符串与拥有语义](zh-CN/tour/07-slices-and-strings.md)
- [08 枚举、穷尽 match 与 any](zh-CN/tour/08-enums-match-and-any.md)
- [09 Option<T>、Result<T, E>、try 与 !!](zh-CN/tour/09-option-result-and-try.md)
- [10 泛型、单态化与 where 约束](zh-CN/tour/10-generics-and-where.md)
- [11 闭包 Fn（RC/drop_fn）与 std/core/scope](zh-CN/tour/11-closures-and-scope.md)
- [12 defer、RAII 与定位 panic](zh-CN/tour/12-defer-and-raii.md)
- [13 类、接口、多态与 E0248 Move-Only](zh-CN/tour/13-classes-and-interfaces.md)
- [14 泛型容器、JSON 与标量数学](zh-CN/tour/14-collections-json-and-math.md)
- [15 裸指针、@repr(C) 布局与 new/delete](zh-CN/tour/15-pointers-and-layout.md)
- [16 分层内存控制与 Arena::registerDrop](zh-CN/tour/16-allocators-and-arena.md)
- [17 引用计数 Rc / Arc 与弱引用 Weak](zh-CN/tour/17-rc-arc-and-weak.md)
- [18 模块、TOML .zm、alias::Type 与 ZXA1 .zp](zh-CN/tour/18-modules-and-packages.md)
- [19 文件、目录、路径、进程与时间](zh-CN/tour/19-files-process-and-time.md)
- [20 并发、Channel<T>、std/sync/poll 与 async/await](zh-CN/tour/20-concurrency-and-async.md)
- [21 TCP/UDP 网络与 std/math/entropy、std/math/rand](zh-CN/tour/21-networking-and-entropy.md)
- [22 C ABI、ffi_call_abi 与 @asm 内联汇编](zh-CN/tour/22-ffi-and-inline-asm.md)

## 3. 地道 Zynx（Effective Zynx）
- [01 命名风格、L0–L2 分层与注释规范](zh-CN/effective/01-style-and-layering.md)
- [02 值语义、所有权与 Move-Only 决策树](zh-CN/effective/02-ownership-and-borrowing.md)
- [03 错误处理选型与 --strict 实践](zh-CN/effective/03-error-handling.md)
- [04 C ABI、系统调用与 @asm 安全边界](zh-CN/effective/04-interop-and-unsafe.md)
- [05 性能优化、-O0..-O3 与 ZIR 实践](zh-CN/effective/05-performance-and-opt.md)

## 4. 工程实战（Guides）
- [01 综合实战：词频统计 CLI](zh-CN/guides/01-capstone-wordcount-cli.md)
- [02 7 大纯 Zynx 工具工作流](zh-CN/guides/02-toolchain-workflow.md)
- [03 诊断排障与回溯实战](zh-CN/guides/03-debugging-and-diagnostics.md)
- [04 随机数与密码学任务配方](zh-CN/guides/04-crypto-and-random-recipes.md)
- [05 WASM 与 32 位目标实战](zh-CN/guides/05-wasm-and-32bit.md)

## 5. 官方包（Zynx-Packages）
- [官方包总览](zh-CN/packages/index.md)
- zx-core（0.1.0）
  - [简介与 API](zh-CN/packages/zx-core/index.md)
  - [基础教程](zh-CN/packages/zx-core/basics.md)
  - [进阶实战](zh-CN/packages/zx-core/advanced.md)
- zx-bigint（0.1.0）
  - [简介与 API](zh-CN/packages/zx-bigint/index.md)
  - [基础教程](zh-CN/packages/zx-bigint/basics.md)
  - [进阶实战](zh-CN/packages/zx-bigint/advanced.md)
- zx-zlib（0.1.0）
  - [简介与 API](zh-CN/packages/zx-zlib/index.md)
- zx-xml（0.1.0）
  - [简介与 API](zh-CN/packages/zx-xml/index.md)
- zx-serial（0.1.0）
  - [简介与 API](zh-CN/packages/zx-serial/index.md)
- zx-dns（0.2.0）
  - [简介与 API](zh-CN/packages/zx-dns/index.md)
  - [基础教程](zh-CN/packages/zx-dns/basics.md)
  - [进阶实战](zh-CN/packages/zx-dns/advanced.md)
- zx-net（0.1.0）
  - [简介与 API](zh-CN/packages/zx-net/index.md)
- zx-crypto（0.2.0）
  - [简介与 API](zh-CN/packages/zx-crypto/index.md)
  - [基础教程](zh-CN/packages/zx-crypto/basics.md)
  - [进阶实战](zh-CN/packages/zx-crypto/advanced.md)
- zx-x509（0.1.0）
  - [简介与 API](zh-CN/packages/zx-x509/index.md)
- zx-tls（0.1.0）
  - [简介与 API](zh-CN/packages/zx-tls/index.md)
- zx-matrix（0.2.1）
  - [简介与 API](zh-CN/packages/zx-matrix/index.md)
  - [基础教程](zh-CN/packages/zx-matrix/basics.md)
  - [进阶实战](zh-CN/packages/zx-matrix/advanced.md)
- zx-http（0.3.0）
  - [简介与 API](zh-CN/packages/zx-http/index.md)
  - [基础教程](zh-CN/packages/zx-http/basics.md)
  - [进阶实战](zh-CN/packages/zx-http/advanced.md)
- zx-ui（0.1.1）
  - [简介与 API](zh-CN/packages/zx-ui/index.md)
  - [基础教程（保留模式）](zh-CN/packages/zx-ui/basics.md)
  - [进阶实战（即时模式与后端）](zh-CN/packages/zx-ui/advanced.md)
- zx-example（0.1.0）
  - [简介与 API](zh-CN/packages/zx-example/index.md)
  - [基础教程](zh-CN/packages/zx-example/basics.md)
  - [进阶实战](zh-CN/packages/zx-example/advanced.md)
- [离线 .zp 打包与使用指南](zh-CN/packages/guide.md)

## 6. 参考与附录（Reference）
- [术语表](zh-CN/reference/glossary.md)
- [文法、43 关键字、优先级与 CLI 全表](zh-CN/reference/grammar-and-cli.md)
- [错误码（E0001–E0416）与 38 模块标准库矩阵](zh-CN/reference/errors-and-stdlib.md)
- [不常用语法与 C 式自由边界](zh-CN/reference/less-common-syntax.md)
- [编译器内部机制、ZIR 与历史性能基线](zh-CN/reference/compiler-internals.md)
- [从 v0.5.0 迁移至 v0.6.0](zh-CN/reference/v05-to-v06-migration.md)
- [从 v0.6.0 迁移至 v0.7.x](zh-CN/reference/v06-to-v07-migration.md)
- [常见问题 FAQ](zh-CN/reference/faq.md)

---

# English Tutorial (5 Tracks, 48 Pages)

## 1. Get Started
- [01 Install All 7 Shipped Tools](en/get-started/01-install.md)
- [02 Hello World & Execution Model](en/get-started/02-hello-world.md)
- [03 First Multi-File Module & Offline .zp Package](en/get-started/03-first-module.md)

## 2. Tour of Zynx
- [01 Console I/O & Unified printf](en/tour/01-console-and-printf.md)
- [02 Variables, Primitives & Literals](en/tour/02-variables-and-primitives.md)
- [03 Fixed-Width Types, Casts & Precedence](en/tour/03-fixed-width-and-casts.md)
- [04 Control Flow, Expression Blocks & goto](en/tour/04-control-flow.md)
- [05 Functions, Overloads, Variadics, Defaults & Destructuring](en/tour/05-functions-and-ergonomics.md)
- [06 Structs & this Extension Functions](en/tour/06-structs-and-methods.md)
- [07 Slices, UTF-8 Strings & Ownership](en/tour/07-slices-and-strings.md)
- [08 Enums, Exhaustive match & any](en/tour/08-enums-match-and-any.md)
- [09 Option<T>, Result<T, E>, try & !!](en/tour/09-option-result-and-try.md)
- [10 Generics, Monomorphization & where Bounds](en/tour/10-generics-and-where.md)
- [11 Closures Fn (RC/drop_fn) & std/core/scope](en/tour/11-closures-and-scope.md)
- [12 defer, RAII & Located panic](en/tour/12-defer-and-raii.md)
- [13 Classes, Interfaces, Polymorphism & E0248 Move-Only](en/tour/13-classes-and-interfaces.md)
- [14 Generic Collections, JSON & Scalar Math](en/tour/14-collections-json-and-math.md)
- [15 Raw Pointers, @repr(C) Layout & new/delete](en/tour/15-pointers-and-layout.md)
- [16 Layered Memory Control & Arena::registerDrop](en/tour/16-allocators-and-arena.md)
- [17 Reference Counting Rc / Arc & Weak](en/tour/17-rc-arc-and-weak.md)
- [18 Modules, TOML .zm, alias::Type & ZXA1 .zp](en/tour/18-modules-and-packages.md)
- [19 Files, Directories, Paths, Processes & Time](en/tour/19-files-process-and-time.md)
- [20 Concurrency, Channel<T>, std/sync/poll & async/await](en/tour/20-concurrency-and-async.md)
- [21 TCP/UDP Networking, std/math/entropy & std/math/rand](en/tour/21-networking-and-entropy.md)
- [22 C ABI, ffi_call_abi & @asm Inline Assembly](en/tour/22-ffi-and-inline-asm.md)

## 3. Effective Zynx
- [01 Naming Style, L0–L2 Layering & Comments](en/effective/01-style-and-layering.md)
- [02 Value Semantics, Ownership & Move-Only Guide](en/effective/02-ownership-and-borrowing.md)
- [03 Error Handling Strategy & --strict](en/effective/03-error-handling.md)
- [04 C ABI, Syscalls & @asm Safety Boundaries](en/effective/04-interop-and-unsafe.md)
- [05 Performance, -O0..-O3 & ZIR](en/effective/05-performance-and-opt.md)

## 4. Guides
- [01 Capstone: Word-Count CLI](en/guides/01-capstone-wordcount-cli.md)
- [02 Workflow for All 7 Pure-Zynx Tools](en/guides/02-toolchain-workflow.md)
- [03 Debugging, Diagnostics & Backtraces](en/guides/03-debugging-and-diagnostics.md)
- [04 Randomness & Cryptography Recipes](en/guides/04-crypto-and-random-recipes.md)
- [05 WASM & 32-Bit Targets](en/guides/05-wasm-and-32bit.md)

## 5. Official Packages (Zynx-Packages)
- [Official Packages Overview](en/packages/index.md)
- zx-core (0.1.0)
  - [Overview & API](en/packages/zx-core/index.md)
  - [Basics](en/packages/zx-core/basics.md)
  - [Advanced](en/packages/zx-core/advanced.md)
- zx-bigint (0.1.0)
  - [Overview & API](en/packages/zx-bigint/index.md)
  - [Basics](en/packages/zx-bigint/basics.md)
  - [Advanced](en/packages/zx-bigint/advanced.md)
- zx-zlib (0.1.0)
  - [Overview & API](en/packages/zx-zlib/index.md)
- zx-xml (0.1.0)
  - [Overview & API](en/packages/zx-xml/index.md)
- zx-serial (0.1.0)
  - [Overview & API](en/packages/zx-serial/index.md)
- zx-dns (0.2.0)
  - [Overview & API](en/packages/zx-dns/index.md)
  - [Basics](en/packages/zx-dns/basics.md)
  - [Advanced](en/packages/zx-dns/advanced.md)
- zx-net (0.1.0)
  - [Overview & API](en/packages/zx-net/index.md)
- zx-crypto (0.2.0)
  - [Overview & API](en/packages/zx-crypto/index.md)
  - [Basics](en/packages/zx-crypto/basics.md)
  - [Advanced](en/packages/zx-crypto/advanced.md)
- zx-x509 (0.1.0)
  - [Overview & API](en/packages/zx-x509/index.md)
- zx-tls (0.1.0)
  - [Overview & API](en/packages/zx-tls/index.md)
- zx-matrix (0.2.1)
  - [Overview & API](en/packages/zx-matrix/index.md)
  - [Basics](en/packages/zx-matrix/basics.md)
  - [Advanced](en/packages/zx-matrix/advanced.md)
- zx-http (0.3.0)
  - [Overview & API](en/packages/zx-http/index.md)
  - [Basics](en/packages/zx-http/basics.md)
  - [Advanced](en/packages/zx-http/advanced.md)
- zx-ui (0.1.1)
  - [Overview & API](en/packages/zx-ui/index.md)
  - [Basics (Retained Mode)](en/packages/zx-ui/basics.md)
  - [Advanced (Immediate & Backends)](en/packages/zx-ui/advanced.md)
- zx-example (0.1.0)
  - [Overview & API](en/packages/zx-example/index.md)
  - [Basics](en/packages/zx-example/basics.md)
  - [Advanced](en/packages/zx-example/advanced.md)
- [Offline .zp Packaging & Usage Guide](en/packages/guide.md)

## 6. Reference
- [Glossary](en/reference/glossary.md)
- [Grammar, 43 Keywords, Precedence & CLI](en/reference/grammar-and-cli.md)
- [Error Codes (E0001–E0416) & 38-Module Stdlib Matrix](en/reference/errors-and-stdlib.md)
- [Less Common Syntax & C-Style Freedom](en/reference/less-common-syntax.md)
- [Compiler Internals, ZIR & Historical Benchmarks](en/reference/compiler-internals.md)
- [Migrating from v0.5.0 to v0.6.0](en/reference/v05-to-v06-migration.md)
- [Migrating from v0.6.0 to v0.7.x](en/reference/v06-to-v07-migration.md)
- [FAQ](en/reference/faq.md)
