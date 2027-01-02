# 编译器内部机制、ZIR 与历史性能基线（Zynx `v0.7.1`）

本页写给想了解 `zynxc` 内部怎么跑的工程师：介绍编译管线、三阶段导入规划、四级优化、`ZIR` SSA 原型、`async_lower.zx` 状态机、`@asm` 无优化生成、`ZXD1`/`ZXA1` 与二进制加固，并收录带日期的历史性能基线（**非当前版本承诺或 CI 门禁**）。

## 1. 编译管线架构

```mermaid
flowchart LR
    Src[".zx / .zm / .zp"] --> Lex["lib/zynx_syntax/lexer.zx (TK_ASM_BODY)"]
    Lex --> Mod["module.zx + parser.zx + zp.zx (ZXA1)"]
    Mod --> Async["async_lower.zx (Future / poll)"]
    Async --> Sema["sema.zx (types, where, E0248-E0251)"]
    Sema --> Opt["opt.zx (-O1..-O3; skips ST_ASM)"]
    Opt -->|"default"| CG["codegen_x64.zx / codegen_arm64.zx"]
    Opt -->|"--zir / --emit=zir"| ZIR["zir.zx (SSA, LSRA, skips ST_ASM)"]
    ZIR --> CG
    CG --> Asm["inline_asm_x64.zx / inline_asm_arm64.zx"]
    Asm --> Emit["binfmt.zx / macho.zx / obj_writer.zx / dynlib.zx / linker.zx"]
    Emit --> Ver["lib/zynx_binfmt/verify.zx (pure Zynx)"]
```

关键模块分工：

- **共享前端（`lib/zynx_syntax/`）**：`lexer.zx` 与 `cst.zx` 为 `zynxc` 与 `zxfmt` 的唯一词法/无损 CST 实现（含 `TK_ASM_BODY` 原始汇编 token）。
- **模块与三阶段导入规划（`compiler_zx/import_plan.zx` + `module.zx` + `native/zp.zx`）**：`v0.7.1` 将模块/别名/访问集升级为 O(1) 哈希索引并加入路径与锁文件缓存，按 `Scan → Optimize → Materialize` 迭代加载（硬护栏 `4096` 节点 / `16384` 边 / `128` 深度），默认保守裁剪未引用的 `std/*/mod.zm` 子模块；`imp_mark_transitive_prelude` 将仅从 prelude 根到达的传递依赖（如 `std/io/fs`）标为 `is_prelude`，避免库模式 `--emit=obj`/`--lib=static|dynamic` 触发 `E0402`。`ZPX1` Section 3 新增非关键 TLV `ZXD1`（`tag = 1`）。`rename_file` 也已修复 Windows x64 与 Linux x64 上成功落盘却误返回 `false` 的 fallthrough bug。
- **二进制加固与纯 Zynx 校验**：
  - **PE32+（`.exe`/`.dll`）**：头扩展至 `0x400`，生成 `.reloc` 节并开启 `DYNAMIC_BASE | HIGH_ENTROPY_VA` ASLR（`0x8160`）；`TimeDateStamp = 0`。
  - **ELF64（`.exe`/`.so`）**：`XELF_TEXT_FILE_OFF = 0x200`，写入非可执行 `PT_GNU_STACK`（`RW`）。
  - **Mach-O 64（ARM64）**：16 KiB 页对齐、`LC_DYLD_CHAINED_FIXUPS` 与逐页 SHA-256 确定性 `LC_CODE_SIGNATURE`。
  - **`lib/zynx_binfmt/verify.zx`**：零 Python、零 `compiler_zx/` 依赖（内置 FIPS 180-4 SHA-256），覆盖 ELF64、PE32+、COFF64、Mach-O、静态库、`ZPX1` 与 `ZXA1`（含 `CHECKSUMS` 全量校验），已直接接入 `zxtest --binfmt-verify` 与 `zxtest --verify-binfmt`。

## 2. 四级 AST 优化管线（`compiler_zx/opt.zx`）

默认**永久关闭为 `-O0`**；`-g`/`--debug` 强制降级为 `-O0`；库输出保留全部 `pub` 符号；包含 `ST_ASM` 的函数整体跳过 `opt.zx`。

| 等级 | 核心 Pass |
| --- | --- |
| **`-O0`（默认）** | 跳过 `opt.zx`、窥孔、比较分支融合与扩展 LSRA；保留基础无调用/无分支标量 `while` mini-LSRA（`-g` 下禁用） |
| **`-O1`** | 单轮常量折叠（保留除零/`INT_MIN / -1` 退出码 `101` 陷阱）、代数化简、布尔短路、常量 `if`/`while`、无 `defer`/`goto` 终止后截断 + `x64_asm`/`arm64_asm` 窥孔（冗余 `mov`/`fmov`/`add 0`、fallthrough 跳转、相邻 `store; load`、x64 最短 `imm8`）+ 整数比较直连分支融合 |
| **`-O` / `-O2`** | 最多 2 轮收敛折叠 + 纯引用计数 DCE + 仅限可执行产物的不可达函数裁剪（`g_fn_live`）+ 扩展 `for`/简单 `if`/非变参标量调用 mini-LSRA + 纯 `TY_INT` 叶子函数寄存器分配 |
| **`-O3`** | 叠加安全单表达式纯标量叶子函数内联（≤ 4 参数、≤ 16 节点、总克隆预算 4,096 节点，排除 `/` 和 `%`，最多 2 轮增量包装链再发现）、**epoch 戳记 O(1) `sym_id` 查表**的不可变局部标量常量传播、每函数 `goto`/`defer` flag 缓存与最多 6 轮不动点迭代，收尾纯 DCE 与裁剪 |

**精度与安全守卫**：

- 扩展至定宽整数（`i8`/`u8`/`i16`/`u16`/`i32`/`u32`/`u64`/`int`），`TY_U64` 保守跳过高位有符号敏感运算；`x / 2^n → x >> n` 严格限制于 `TY_U8`。
- 浮点仅原样传播 `EX_FLOAT` 字面量 `sval`，**绝不做浮点代数化简或十进制往返折叠**，保护 `NaN`、`-0.0` 与舍入行为。

## 3. Opt-in `ZIR` 块参数 SSA（`compiler_zx/zir.zx`）

`ZIR`（`--zir` / `--emit=zir`）是扁平数组池存储的块参数 SSA（Cranelift/MLIR 风格，用 `bb_params` 替代经典 `phi`），当前为覆盖标量函数（`TY_INT`/`TY_BOOL`/`TY_FLOAT`/`TY_VOID`）的 opt-in 原型，默认路径仍直降生成机器码。

- **IR 校验与优化**：内置校验器（失败报 `E0402`）、块内 `mem2reg` 转发、常量折叠（保留退出码 `101` 陷阱；**浮点永不折叠**）、代数化简、拷贝传播、死存储/DCE 与不可达块裁剪。
- **目标感知线性扫描寄存器分配（LSRA）**：
  - Windows x64：**6** 个寄存器
  - SysV x64（Linux）：**4** 个寄存器
  - ARM64：**9** 个 callee-saved 寄存器（`X19`–`X27`）
- **历史验证快照（`v0.6.0` 基线）**：`sumLoop` 编译至 `spills=0`；35 个 `tests/cases/*.zx` `.out` 用例在 `--zir -O2` 下全部通过（含浮点回归测试 `037_zir_float`）。

## 4. `async_lower.zx` 与 `@asm` 内部实现

### 4.1 无栈协程降级（`compiler_zx/async_lower.zx`）

每个 `async fn name(A a) => R` 在 `sema.zx` 之前被降级为：

1. 具体状态结构体 `<name>__Future`（状态机编号 `state`、参数与跨 `.await` 存活局部变量、子 future 槽位）。
2. `<name>__zero()` 零初始化辅助函数与构造包装函数。
3. 轮询函数 `<name>__poll(*<name>__Future, *Waker) => Poll<R>`（`void` `async fn` 底层以 `Poll<int>` `Ready(0)` 表示并在前端禁止绑定/返回）。

支持顶层 LIFO `defer` 跨 `.await`/提前返回清理，以及 `if`/`else if`/`else`/`while`/`loop`（含 `break`/`continue`）内的 `.await`。`module.zx` 在按依赖后序追加模块项时保留 `g_item_is_async` 标志。不支持位置统一报 `E0250`。

### 4.2 `@asm` 无优化生成与 ARM64 `mrs`/`msr` 修复

- 包含 `ST_ASM` 的函数整体跳过 `opt.zx`、绕过 `ZIR`，并禁用叶子寄存器分配、mini-LSRA 与窥孔优化；帧槽保护除 `rsp`/`rbp`/`sp`/`x29`/`x30` 外的 callee-saved 寄存器，按书写顺序原样生成机器码（覆盖 `inline_asm_{x64,arm64,x86,arm32,thumb2}.zx`）。
- 不设人为语言禁令，仅在目标汇编器校验客观编码规则（`E0411`）；跨架构声明硬拒绝（`E0251`）。
- **关键历史修复（`v0.6.0`，`inline_asm_arm64.zx`）**：`mrs`/`msr` 系统寄存器掩码由 `0x3FFF` 修正为 **`0x7FFF`**，保留第 14 位（`op0`），使 `mrs x0, cntvct_el0` 正确编码为 `0xD53BE040`（修复此前 `0xD533E040` 在 Apple Silicon 上的非法指令错误）。

## 5. 历史性能基线（带日期，非当前承诺）

> 以下数据原样摘自编译器仓库历史测量记录，仅用于解释优化演进决策；不同硬件、电源与后台负载波动显著，请使用 `zynxc build --timings --profile <trace.zprof>` 与 `zxprof` 自行复测。

### 5.1 Phase F 脏列表重置（Windows x64，`2026-12-21`）

将函数入口全量清空 `xg_sym_off`/`xg_defer_base` 的 `O(F·N)` 循环改为脏列表追踪：

| 阶段 | 优化前（Phase D+E 后） | 优化后（Phase F，3 次中位数 / 区间） | 变化 |
| --- | ---: | ---: | ---: |
| `load+parse` | `614.3 ms` | `586.9 ms`（`582.3–618.7`） | `-4.5%` |
| `sema` | `221.0 ms` | `215.9 ms`（`215.5–217.0`） | `-2.3%` |
| `codegen` | `1,290.9 ms` | **`624.5 ms`**（`620.2–627.7`） | **`-51.6%`（`2.07×`）** |
| `emit` | `191.4 ms` | `162.8 ms`（`159.7–184.1`） | `-14.9%` |
| **总耗时** | **`2,317.8 ms`** | **`1,608.3 ms`**（`1,585.8–1,621.7`） | **`-30.6%`** |

### 5.2 `matmul_1024`（`--unchecked`）与 `poll_echo` 历史实测

| 基准 | 日期 | 平台 / 条件 | 优化前 | 优化后 | 变化 |
| --- | --- | --- | ---: | ---: | ---: |
| `matmul_1024` | `2026-12-21` | Windows x64（mini-LSRA，3 次中位数） | `105,163 ms` | **`1,510 ms`**（`1,354–1,561`） | `69.6×` |
| `matmul_1024` | `2026-12-21` | Linux x64 VM（mini-LSRA，3 次中位数） | — | **`1,380 ms`**（`1,371–1,386`） | — |
| `matmul_1024` | `2026-12-23` | Windows x64 复测（资源安全改动后） | — | `1,585 ms` | 持平 |
| `poll_echo`（10,000 IOCP 事件） | `2026-12-23` | Windows x64（`std/sync/poll` 原型） | — | **`56.3 ms`**（`56.2862 ms`） | — |
| `matmul_1024` | `2026-12-24` | macOS ARM64（`X19`–`X28` / `-O`） | `3,674 ms`（5 GPR `-O0`） | **`199 ms`**（`-O0`: `216 ms`） | **`18.5×`** |
| `matmul_1024` 体积 | `2026-12-24` | macOS ARM64（`-O`） | `165,953 B` | **`83,393 B`** | **`-49.7%`** |

### 5.3 `opt.zx` O(1) epoch 提速（`0.6.0-alpha.3` 基线，Windows x64，`2026-12-25`，3 次中位数）

| 等级 | 改动前 `opt` | 改动后 `opt` | `opt` 变化 | 改动前 `total` | 改动后 `total` | 产物体积（前 → 后） |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| `-O0` | `0.0 ms` | `0.0 ms` | — | `2,261.5 ms` | `2,246.2 ms` | `3,321,344 → 3,336,192 B` |
| `-O1` | `128.1 ms` | `135.2 ms` | `+5.5%` | `2,338.6 ms` | `2,354.1 ms` | `3,042,816 → 3,055,616 B` |
| `-O2` | `539.6 ms` | **`410.7 ms`** | **`-23.9%`** | `2,740.8 ms` | `2,677.7 ms` | `2,995,200 → 3,007,488 B` |
| `-O3` | `1,377.4 ms` | **`1,050.2 ms`** | **`-23.8%`** | `3,583.6 ms` | `3,429.7 ms` | `2,992,128 → 3,004,416 B` |

> 该次改动后三阶段自举不动点 `sha256(zynxc_2) == sha256(zynxc_3)` = `adb20fa5716fb123e3bff1c3c9768be72b5794ad8cc1f8b19bf7b1a43e6594e1`。

### 5.4 `v0.7.0` 关键新增与 Windows x64 + WASM32 实测（`2026-12-31`，10 目标完整版）

- **库模式裁剪与自包含陷阱（`panic_loc`）**：`--emit=obj` 与 `--lib=static|dynamic` 在 `-O0`–`-O3` 下自动裁剪未使用的隐式 prelude 与传递依赖，并在 x64/ARM64 上生成自包含 `panic_loc`（退出码 `101`）陷阱桩，修复 `E0402`。
- **DWARF 与 `ZXB1` 完整性**：x64 / ARM64（含 ZIR）/ Thumb-2 在函数入口记录 DWARF 行号；`ast_bin.zx` 在 `ZXB1` 生成前快照还原 `EX_ENUM`（`alias::fn` / `alias::CONST` / `alias::Class`），防止预编译包丢失模块限定。
- **WASM 运行时 `TypeInfo` / `EX_IS`**：补全 24 B `TypeInfo` 与父类链遍历，支持 `is` 继承与接口判定；内联文档运行器复用页面级共享 Web Worker 直接显示结果（无 `<iframe>`）。
- **代码规模**：`compiler_zx/` `76,376` 行 `.zx`；`std/` `12,846` 行 `.zx`（38 个 `.zx` 模块 / 49 个文件）。

| 指标（Intel Core Ultra 9 275HX / `31.4 GiB` RAM / Node.js `v24.13.0`） | `-O0` | `-O1` | `-O2` | `-O3` |
| --- | ---: | ---: | ---: | ---: |
| 自编译 `compiler_zx/main.zx`（3 次中位数） | `5,667.2 ms` | `6,109.0 ms` | `6,953.8 ms` | `7,920.5 ms` |
| 自编译 `zynxc.exe` 体积 | `6,846,976 B` | `6,281,216 B` | `6,195,200 B` | `6,196,224 B` |
| 峰值工作集 | `178.7 MiB` | `178.1 MiB` | `178.1 MiB` | `178.0 MiB` |
| `matmul_1024`（`--unchecked`，5 次中位数） | `1,311 ms` | `1,302 ms` | `1,304 ms` | `1,303 ms` |
| `001_hello.zx`（Win64） | `53,248 B` | `49,664 B` | `15,360 B` | `15,360 B` |

- `poll_echo.zx`（IOCP `10,000` 事件，`-O2`）：中位数 **`22.0 ms`**；`001_hello.zx` WASM32 `-O2`：`wasm32-browser` **`1,875 B`**、`wasm32-wasi` **`1,963 B`**；`zynxc.wasm` `-O2`：`6,086,591 B`（模块编译 `4.5 ms`，`hello.zx` 热态中位数 `14.0 ms`）。
