# 从 `v0.5.0` 迁移至 `v0.6.0`

> 本页是 `v0.5.0 → v0.6.0` 正式版的完整升级检查清单。本文是本教程中**唯一**列出已移除 `v0.5.0` API 与旧警告码对照表的页面；其他章节仅描述当前 `v0.6.0` 权威事实。

## 1. 标准库拆包（迁至独立官方 `.zp` 包）

`v0.6.0` 将领域扩展迁出核心 `std/`（现为 **29 个 `.zx` 模块 / 8,022 行**，含 `std.zm` 共 30 个文件），迁至官方包仓库 `Zynx-Packages`：

| `v0.5.0` 原位置 | `v0.6.0` 独立包 | 说明 |
| --- | --- | --- |
| `std/crypto.zx` | [`zx-crypto`](../packages/zx-crypto/index.md) | 仍为纯 Zynx Tier 1（**未经独立第三方安全审计**）；OS 硬件熵源与清零保留在 `std/entropy` |
| `std/math.zx` 中的 `Complex` / `complex*` / `Matrix` | [`zx-matrix`](../packages/zx-matrix/index.md) | 基础标量与 FDLIBM 超越函数留在 `std/math` |
| `std/net.zx` 中的 `HttpRequestLine` / `parseHttpRequestLine` | [`zx-http`](../packages/zx-http/index.md) | 基础 TCP/UDP/poll 与二层原语留在 `std/net` |

## 2. 已移除的旧非泛型 / 弃用 API 对照表

| `v0.5.0` 已移除项 | 所在模块 | `v0.6.0` 替代方案 |
| --- | --- | --- |
| `OptionInt` / `ResultInt` / `ResultStr` | `std/result` | 泛型 `Option<T>`（`std/option`）/ `Result<T, E>`（`std/result`） |
| `IntList` / `StrIntMap` | `std/collections` | 泛型 RAII `Vec<T>`（`std/vec`）/ `HashMap<K, V>`（`std/collections`） |
| `IntChannel` / `chan_new` 及 `chan_*` 辅助 | `std/async` | 泛型 RAII `Channel<T>`（`~Channel()` 自动析构未读元素） |
| `lastDlError()` | `std/ffi` | 互斥锁保护、返回堆所有权 `Err(str)` 的 `openLibResult()` / `loadSymResult()`（线程安全；低层 `dl_error()` 仍供内部保留但直调非线程安全） |

## 3. `W0205` 升级为默认错误 `E0248`

| 变化 | 说明 |
| --- | --- |
| `v0.5.0` 行为 | 按值拷贝或捕获带 `~Class()` 析构函数的类型默认发警告 `W0205`（仅 `--strict` 下升格报错） |
| **`v0.6.0` 行为** | **默认直接报编译错误 `E0248`**（与 `--strict` 一致），避免不小心触发双重释放 |
| 修复方式 | ① 通过 `*T` 指针传参/借用；② 使用 `Rc<T>` / `Arc<T>` 显式调用 `share()`；③ 若开发者确认按值复制安全，显式标注 **`@allow("copy")`** |

> `Rc<T>` / `Arc<T>` 也属于带析构类，直接写 `Rc<T> b = a;` 会报 `E0248`，请改为显式 `Rc<T> b = Rc<T>(a.share());`。

## 4. `zxpkg` 重新纳入默认 7 工具发布与离线化

`v0.5.0` 的默认安装包仅提供 6 个工具；`v0.6.0` 将 `zxpkg` 重新定位为**离线、确定性、仅限 `lib` 的本地 `.zp` 库包工具（无网络功能）**，并随 Windows NSIS、macOS `.pkg`、Linux `.deb`/`.rpm` 及便携包默认分发全部 **7 个工具**。

常用离线命令清单：

```text
zxpkg pack --dir <pkg> -o <pkg>-0.1.0.zp
zxpkg import <pkg>-0.1.0.zp --sha256 <hex>
zxpkg verify
zxpkg list
```

## 5. TOML `.zm` 清单与 `zynx.lock`（`lock_version = 2`）

- **`.zm` 清单**：`mod_parse_zm_manifest` 现在同时支持传统指令式（`module`/`version`/`entry`/`std`/`dep`/`import`）与离线 `.zp` 采用的 TOML 模式（`name`/`version`/`entry`/`std`/`[dependencies]`；首条非空非注释行以 `[` 开头或在 `;`/`//` 前含 `=` 时自动启用）。
- **`zynx.lock`**：写入端切换为 TOML **`lock_version = 2`**（`[[package]]` 含 `name`/`version`/`kind`/`source`/`sha256`/`path`）；读取端与编译器仍兼容旧行式 `ZYNXLOCK1`/`ZYNXLOCK2`（`dep:<alias>=<sha256>`）。

## 6. `v0.6.0` 重要新增能力速览

- **无限制 MSVC 风格内联汇编**：`@asm("x64"|"arm64") { ... }`（`E0251` 跨架构硬拒绝、`E0411` 汇编校验、不做优化，按书写顺序生成机器码、`zxfmt` 原样透传；修复 ARM64 `mrs`/`msr` `0x7FFF` 掩码）。
- **上下文 `async fn` / `.await` 与 `std/async::Reactor`**：保持 43 关键字预算；支持 `void` `async fn`、顶层 LIFO `defer`、`if`/`while`/`loop` 内 `.await`（`E0250`）。
- **泛型 `where T: Bound` 约束**：上下文语法（`Eq`/`Ord`/`Copy`/用户 `interface`），违例报 `E0249`。
- **四级优化 `-O0`–`-O3` 与 opt-in `ZIR` SSA 原型**：`--zir` / `--emit=zir` 覆盖 x86-64 与 ARM64 标量函数；`opt.zx` O(1) epoch 提速 `-O2` `-23.9%` / `-O3` `-23.8%`。
- **资源安全与弱引用**：`Fn` 闭包原子 RC + per-lambda `drop_fn`、`dropInPlace<T>`、`Weak<T>`/`ArcWeak<T>`、容器与 `Channel<T>` 元素析构、`Arena::registerDrop`。
- **混合 C ABI 跳板与 `ZXA1` 内存加载**：`ffi_call_abi`/`ffi_call_abi_f64`（最多 16 个混合参数）、`@export("c")` 裸函数指针包装修复、`ZXA1` 虚拟包加载与 `src/lib.zx` 默认入口。
- **纯 Zynx 格式校验器**：`lib/zynx_binfmt/verify.zx` 零 Python 依赖，接入 `zxtest --binfmt-verify` / `--verify-binfmt`；`zxdoc --check-markers` 自动跳过 `.git`/`target`/`tests/invalid`/`differential/invalid`。

## 7. 升级检查清单

- [ ] 用 `zx-crypto` / `zx-matrix` / `zx-http` 替换原有对 `std/crypto`、`Complex`/`Matrix`、`HttpRequestLine` 的引用。
- [ ] 将所有已移除旧 API 替换为泛型 `Option<T>` / `Result<T, E>` / `Vec<T>` / `HashMap<K, V>` / `Channel<T>` 与 `openLibResult()` / `loadSymResult()`。
- [ ] 修复全部 `E0248` 报错（改指针借用、`Rc::share()`/`Arc::share()`，或确认安全后加 `@allow("copy")`）。
- [ ] 检查本地 `.zp` 导入流程是否改用 `zxpkg pack/import/verify/list` 与 TOML `zynx.lock`（`lock_version = 2`）。
- [ ] 对带 `// TODO(tag)` 检查的仓库重新运行 `zxdoc --check-markers .`。

## 8. 仍留待 `v0.7` / `v0.8` 路线图的边界

以下能力**不在** `v0.6.0` 中：

- 聚合体 / 取地址 `ZIR` SSA 降级、LICM、支配树越界消除与双寄存器聚合体 ABI（`v0.7`）。
- 可选 SSE2 / AVX2 / NEON SIMD 向量化（`v0.8`，须显式无别名证明，默认绝不开启浮点重结合）。
- 泛型 `async fn`、`for` 循环与嵌套值表达式内的 `.await`、取消时的局部 `~Class()` 析构追踪、跨 `.await` 借用检查与多线程工作窃取调度。
- 生态包中的完整 DNS 客户端、TLS 与完整 HTTP 协议栈（不在核心 `std/` 范围内）。
