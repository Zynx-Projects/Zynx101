# 附录 D：0.5.0 编译器内部机制与性能优化实战

本附录带你看清 Zynx `0.5.0` **纯自举原生编译器**内部发生了什么，以及两个真实的性能优化案例：**编译器自举提速**与 **`matmul_1024` 69.6×–77.7× 提速**（以下性能数字均为带日期的历史实测，非 CI 门禁阈值）。

---

## 1. 编译管线全景（零外部 `cc`/`as`/`ld`/`codesign`）

```mermaid
flowchart LR
    Src[".zx / .zm"] --> Mod["module.zx 递归展开"]
    Mod --> Lex["lib/zynx_syntax/lexer.zx (共享词法器)"]
    Lex --> Parse["parser.zx (递归下降 + Pratt) → AST arena"]
    Parse --> Sema["sema.zx (类型/单态化/重载/OOP/defer 计划)"]
    Sema --> Layout["native/layout.zx (大小/对齐/偏移)"]
    Layout --> X64["codegen_x64.zx + runtime_x64.zx"]
    Layout --> A64["codegen_arm64.zx + runtime_arm64.zx"]
    X64 --> Bin1["binfmt.zx → PE32+ / 静态 ELF64"]
    A64 --> Bin2["macho.zx + sha256.zx → 签名 Mach-O"]
```

- **共享词法与 CST**：`lib/zynx_syntax/` 同时驱动编译器 `zynxc`、格式化器 `zxfmt` 与文档工具 `zxdoc`（无损 trivia 保留）。
- **确定性保障**：生成物不嵌入时间戳、随机数、PID 或绝对路径；PE `TimeDateStamp = 0`，Mach-O 签名确定性生成，AST 与哈希索引遍历严格按注册顺序。
- **三阶段自举不动点**：`stage0 → zynxc_1 → zynxc_2 → zynxc_3`，校验 `sha256(zynxc_2) == sha256(zynxc_3)` 与 `std_hash` 锁定；在 `81b9225` 与 `52dc0d0` 等基线复核中，三个默认目标（`windows-x64`、`linux-x64`、`macos-arm64`）已验证跨宿主 SHA-256 逐字节一致（可用两次 `zynxc build` 比对 SHA-256 复现）。

---

## 2. 栈槽模型与 `0.2.1` mini-LSRA 寄存器提升

### 默认栈槽模型
两个后端（`codegen_x64.zx` / `codegen_arm64.zx`）都使用「永久槽 + 临时槽」模型：局部变量与中间表达式默认落栈，聚合类型通过隐藏 `sret` 指针返回，调用点保持 16 字节栈对齐。优势是**简单、透明、极易保持三端确定性**；缺点是在紧密数学循环里每次读/写都要经过栈内存。

### 案例一：为什么 `matmul_1024.zx` 曾经需要 105 秒？

在 `0.2.1` 优化前，通过受控实验（`N=512`）迅速排除了“只是缺少缓存分块”的误判：

| 实验版本（优化前，`N=512`） | 耗时 | 结论 |
| --- | ---: | --- |
| `V0_real_mulInto` | **13,564 ms** | 基线 |
| `V1_hoist_rows`（行指针外提） | 8,971 ms | 省掉外层索引乘法 |
| `V3_tiled_64`（64×64 缓存分块） | 8,784 ms | 仅比 `V1` 快 ~2%！ |
| `V8_empty_loop`（**空循环！**） | **3,900 ms** | 空循环就耗掉 `29.1 ns/it`！ |

结论一目了然：**真正瓶颈是纯栈槽代码生成与缺乏寄存器分配，而不是 L1/L2 缓存未命中。**

### 针对性优化（3 处精准改动）
1. **`x64_asm.zx`**：增加 SIB 寻址 `[base + idx*8]`、直连 SSE2 `movsd` 与 `XMM8`–`XMM15` REX 编码。
2. **`codegen_x64.zx`**：新增面向无调用、无分支内层标量 `while` 循环的 **mini-LSRA**（把高频局部 `int`、`float`、指针提升至 `RBX`/`R12`–`R15`/`R8`–`R11` 与 `XMM4`–`XMM15`，消除冗余 `movsd`/GPR 拷贝，`-g` 调试模式下自动回退保证单步行号精确），外加简单 `int` 比较与 `+= imm`/`-= imm` 快路径。
3. **`std/math.zx::Matrix.mulInto`**：外提行基址指针 + 4 行复用 `bRow[j]`（尾部单独处理剩余行）。

### 优化前后实测对比（`2026-12-21`）

| 基准 | 优化前 | 优化后（Windows x64） | 优化后（Linux x64 VM） | 加速比 |
| --- | ---: | ---: | ---: | ---: |
| `N=512 V8_empty_loop` | 3,900 ms | **16 ms** | — | **243.8×** |
| `N=512 V1_hoist_rows` | 8,971 ms | **177 ms** | — | **50.7×** |
| `N=1024 V1_hoist_rows` | 71,143 ms | **1,369 ms** | — | **52.0×** |
| `N=1024 matmul_1024`（`--unchecked`） | **105,163 ms** | **1,354–1,561 ms** | **1,346–1,386 ms** | **69.6×–77.7×** |
| `tcp_echo`（1000 次回环） | 22 ms / 38–48 ms | 21 ms | 35–50 ms | — |

> 注：以上是带日期的历史实测参考，不是 CI 阈值；当前未实现通用 IR/SSA 或 AVX2 自动向量化。

---

## 3. 案例二：编译器自举性能优化（Phase F）

此前通过 `--timings` 归因发现：`windows-x64` 自举耗时 2,317.8 ms 中，`codegen` 占了 **1,290.9 ms（55.7%）**。定位到每个函数入口都执行了一次全量清零 `xg_sym_off[0..g_syms_len]` 与 `xg_defer_base[0..g_stmts_len]`（O(F × N)）。

改为**脏列表追踪**（只重置当前函数实际触碰过的槽位，O(函数内使用量)）后：

| 阶段 | 优化前 | 优化后（中位数） | 变化 |
| --- | ---: | ---: | ---: |
| `codegen` | 1,290.9 ms | **624.5 ms** | **-51.6%（2.07×）** |
| 总耗时 | 2,317.8 ms | **1,608.3 ms**（mini-LSRA 后 **1,570.5 ms**） | **-30.6%–32.2%** |

早期 `macos-arm64` 上也曾用硬件位运算重写 SHA-256（用于 Mach-O `LC_CODE_SIGNATURE` 逐页签名），把 `emit` 阶段从 `27,541.0 ms` 降至 `220.2 ms`（`emit` 单阶段约 **125×**），编译器自举**总耗时**从 `28,176.1 ms` 降至 `691.2 ms`（整体 **40.8×**）。

---

## 4. 对你写高性能 Zynx 代码的 4 条实用启示

1. **先测量再优化**：用 `--timings`、`--profile` + `zxprof` 和 `std/time::clock_monotonic_ns()` 找真实热点，不要凭感觉重构算法。
2. **给内层数值循环“减负”**：把行基址指针（如 `cRow = &cd[i * n]`）外提到循环外，保持最内层 `while` 循环**无函数调用、无复杂分支**，让 `0.2.1` x64 mini-LSRA 自动命中。
3. **热路径选对容器与分配器**：批量临时小对象用 `Arena`（一键 `reset()`），固定容量队列用 `RingBuf`，避免热循环内反复 `alloc`/`free`。
4. **验证时再用 `--unchecked`**：开发期保持默认检查抓越界/除零/`!!`；只有基准测试或已证明边界安全的数值核才传 `--unchecked`。

---

## 5. `0.2.3`–`0.5.0` 更新与已知边界

- **`0.5.0` 新增与更新**：`0b`/`0o`/单字节 ASCII `'a'`/`-9223372036854775808` 字面量；`dl_error()`（非线程安全全局静态槽）与 `openLibResult`/`loadSymResult`；`panic: <reason> at <rel-file>:<line>`（相对路径、不含构建机绝对目录，退出码 `101`，`ZYNX_BACKTRACE=1`/`full` 十六进制返回地址）；`Rc::tryGet`/`Arc::tryGet`；`zxfmt` 多路径与 `--recursive`/`-r`；`--strict` `W0204` + 函数级 `@allow("unwrap")`；顶层 `@dep`/`@bind`（`E0246`/`E0247`/`W0203`）；`zxpkg` `ZYNXLOCK2` 真实 SHA-256（取代 FNV-1a）+ `--no-dep-lock` 告警开关；安装包/便携包默认只分发 6 个核心工具（不含 `zxpkg`）；新增 `TRADEMARK.md`、`CHANGELOG.md`；已验证 `Zynx-Seed` `v0` 应急桥对 `v0.5.0` 仍可恢复出与 `canon_s2` 字节一致的二进制。
- **`0.4.0` 新增与更新**：`try { ... }` 块表达式；`import "path" as alias;` 与 `alias::name`（语义表键 `(module_id, name)`，`E0206`）；拆分 `std/entropy.zx`（`std/` 扩至 29 个 `.zx` 模块、共 30 文件），`std/crypto`/`HttpRequestLine`/`Complex`/`Matrix` 标 deprecated (v0.6) 计划 v0.7 迁出。

- **`0.3.0` 新增与更新**：新增跨平台原生安装包（Windows NSIS、macOS `.pkg`、Linux `.deb`/`.rpm`）；编译器与标准库切换为 `MIT OR Apache-2.0` 双许可（明确豁免编译产物）；新增纯 Zynx `std/crypto`（Tier 1，未经独立安全审计）与 `std/rand`（含 `deviceRandom*` OS 硬件熵源包装），`std/` 扩至 28 个 `.zx` 模块（含 `std.zm` 共 29 个文件）；`zxpkg` 注释澄清 `zynx.lock` 校验和为非密码学 128 位双路 FNV-1a（算法与格式不变）；已更新 `bootstrap.lock` `std_hash` 并完成 `Zynx-Seed` `v0` 紧急自举链验证。
- **`0.2.3` 关键修复与增强**：Linux x64 `mmap`（`slab_refill`/`big_mmap`）失败统一返回 `null`（`slice_dup`/`realloc_bytes` 亦判空且不释放原缓冲）；`E0244`/`E0245` 扩展为跨 `if`/`else`/`match` 的 `may-be-freed` 合并检查；新增逃逸 `this` 捕获警告 `W0202`；文档补全重载×泛型×变参×默认/命名参数决议顺序。

### 历史边界与未来演进方向

- 尚无通用 IR/SSA 优化器、AVX2/SSE2 向量化或跨分支借用检查器。
- PE32+ 直接生成仍仅静态导入 `kernel32.dll`（其它 DLL 经 `std/ffi` 加载）。
- 结构体传参/返回仍统一经内存槽 / `sret` 隐藏指针，未做 Win64/SysV 小结构体寄存器打包。
- Linux 静态 ELF64 的 `std/ffi::dl_open` 返回 `null`（`std/net` 已走直连内核 syscall）。
- `std/net` 为线程每连接模型（无 `epoll` / `IOCP` / `kqueue`）。

---

## 6. 测量环境、源码规模与调用决议评分

- **测量环境（2026-12-21）**：Windows 11 x64（Intel Core Ultra 9 275HX，31.4 GB RAM）与 Debian 13 Linux x64 VM（16 vCPU，15 GiB RAM），3 次运行取中位数；当时 `compiler_zx/` 共 **28,391** 行 `.zx`、`std/` 共 **1,588** 行 `.zx`。
- **架构限制**：当前 mini-LSRA **仅实现于 x86-64 后端**（无 ARM64 对应优化，暂无 macOS `matmul_1024` 数据）。
- **复现命令**：
  - `zynxc build --timings --profile out.zprof compiler_zx/zynx.zm -o bench_zynxc`
  - `zynxc build --unchecked benchmarks/matmul_1024.zx -o matmul && ./matmul`
- **内部重载打分公式（配合第 7 课）**：`score = (has_variadic * 2 + any_box) * 10 + (if tp_len > 0 { 1 } else { 0 })`（最低分胜出，并列 `> 1` 报 `E0206`；默认/命名参数重排当前仅覆盖非变参非泛型候选）。
---

## `v0.6` 预览补充：`opt.zx`、`ZIR`（opt-in）与 `async_lower.zx` { #v06-preview-internals }

*(上文既有 `0.5.0` 与历史基准数据保持原样不改写。)*

- **AST 优化管线（`compiler_zx/opt.zx`）**：支持 `-O0`–`-O3`（定宽整数与浮点字面量传播、纯叶函数内联、O(1) epoch `sym_id` 表、纯 DCE、不可达函数裁剪；保留除零与溢出 exit-101 陷阱）。
- **opt-in `ZIR`（`compiler_zx/zir.zx`）**：扁平池块参数 SSA + verifier + 块内 `mem2reg` 转发 + 常量折叠（**绝不折叠浮点**，精确保留 `-0.0` 与 NaN）+ 死存储/DCE + 目标感知 LSRA（Win64 6 regs / SysV 4 regs / ARM64 9 regs `X19..X27`），支持 x86-64 与 ARM64 ABI v1 标量（`i64`/`bool`/`f64`/`void`）发射。`sumLoop` 在 `--emit=zir -O2` 下达到 `spills=0`；全量 35 个 `tests/cases/*.zx` `.out` 用例在 `--zir -O2` 下全部匹配预期输出。聚合体/取地址 SSA、LICM 与 v0.8 SIMD 向量化仍待后续。
- **状态机协程降级（`compiler_zx/async_lower.zx`）**：在 `sema` 前完成，不触碰原生后端指令生成；当前已验证 `windows-x64`/`linux-x64`/`macos-arm64` 交叉编译与纯 Zynx 二进制格式校验（Linux/macOS 原生运行待 CI runner 验证）。
