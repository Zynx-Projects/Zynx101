# 02 7 大纯 Zynx 工具工作流

> **一句话定位**：一次掌握 `v0.6.0` 默认随包分发的全部 7 个纯 Zynx 工具——从编译优化、`ZIR` 检查、格式化、文档门禁、DWARF/DAP 调试、`ZPROF1` 采样、纯 Zynx 二进制格式校验到离线 `.zp` 打包。 · **预计耗时**：10 分钟 · **前置**：[01 安装 7 个随包工具](../get-started/01-install.md)

`Zynx v0.6.0` 的安装包与便携归档默认附带全部 **7 个零外部依赖的纯 Zynx 工具**：

| 工具 | 核心职责 | 常用子命令 / 标志 |
| --- | --- | --- |
| `zynxc` | 原生编译器、运行器、词法/语法检查器 | `build`、`run`、`lex`、`parse`、`-O0`..`-O3`、`--zir`、`--emit=zir`、`--strict`、`-g`、`--timings` |
| `zxfmt` | 无损 CST 源码格式化器 | `--write`、`--check`、`--verify`、`-r`/`--recursive`、多路径 |
| `zxdoc` | 文档提取器与标记检查器 | `-o <dir> --format md\|txt\|html`、`--all`、`--symbol`、`--check`、`--deny-missing`、`--check-markers` |
| `zxdb` | 独立 DWARF v4 调试器与 DAP 服务端 | `inspect`、`symbols`、`addr2line`、`run --break`、`dap` |
| `zxprof` | `ZPROF1` 性能追踪分析器 | `summary`、`flamegraph`、`chrome`、`--binary` |
| `zxtest` | 原生测试运行器与纯 Zynx 二进制校验器 | `--root`、`--opt`、`--binfmt-verify`、`--fixed-point`、`--verify-binfmt` |
| `zxpkg` | 离线确定性本地 `.zp` 库包工具（无网络） | `pack`、`import --sha256`、`verify`、`list`、`init`、`build`、`lock` |

## 1. `zynxc`：编译、优化级别与 `ZIR`

```text
# 日常开发：严格检查 + 调试信息（-g 自动降级为 -O0）
zynxc build --strict -g src/main.zx -o app

# 发布构建：四档优化（默认 -O0；-O 等价于 -O2）
zynxc build -O0 src/main.zx -o app_o0
zynxc build -O1 src/main.zx -o app_o1
zynxc build -O2 src/main.zx -o app_o2
zynxc build -O3 src/main.zx -o app_o3

# 可选 ZIR SSA 后端与 IR 导出
zynxc build --zir -O2 src/main.zx -o app_zir
zynxc build --emit=zir -O2 src/main.zx -o app.zir

# 三端交叉编译 + 分阶段耗时统计
zynxc build --target linux-x64 -O2 --timings src/main.zx -o app_linux
zynxc build --target macos-arm64 -O2 src/main.zx -o app_macos
```

- **优化级别要点**：`-O1` 执行单遍折叠/化简/窥孔优化；`-O2`（`-O`）增加引用计数死代码消除、可执行文件不可达函数裁剪与扩展 mini-LSRA；`-O3` 增加纯标量叶子函数内联、不可变局部常量传播及最多 6 轮不动点迭代。
- **`--zir` / `--emit=zir`**：为标量函数（`int`/`bool`/`float`/`void`）启用带块参数的 SSA IR、验证器、线性扫描寄存器分配（Win64 6 个、SysV 4 个、ARM64 `X19..X27` 9 个）及 x86-64/ARM64 原生代码生成。含 `@asm` 的函数自动跳过优化与 `ZIR`。
- **词法/语法快速排查**：`zynxc lex file.zx` 与 `zynxc parse file.zx`。

## 2. `zxfmt`：多路径无损 CST 格式化

```text
# 递归检查整个目录（CI 门禁：干净退出 0，有差异退出 1）
zxfmt --recursive --check src tests

# 多路径原地格式化
zxfmt -r --write src/core src/main.zx

# 验证无损 CST、幂等性与注释完整保留
zxfmt --verify src/main.zx
```

`zxfmt` 基于无损具体语法树（CST），保留注释与原排版语义；对 `@asm("x64"|"arm64") { ... }` 内的原始 `TK_ASM_BODY` 汇编块执行**原样透传**（verbatim passthrough），不会改写指令、标签或缩进。

## 3. `zxdoc`：API 文档生成与标记门禁

```text
# 导出确定性 Markdown / HTML / 纯文本 API 文档
zxdoc src -o docs/api --format md
zxdoc src -o docs/api --format html --all

# 查询单个符号文档
zxdoc src --symbol readTextInto --format txt

# 门禁检查：校验 pub 文档段落完整性与 TODO/FIXME 标记
zxdoc --check src
zxdoc --deny-missing src
zxdoc --check-markers .
```

`zxdoc --check-markers` 拒绝裸 `TODO`/`FIXME` 及未知阶段标签（需写成 `// TODO(phase-1): ...`），并且在递归扫描目录时会自动跳过 **`.git`、`target`、`tests/invalid` 与 `differential/invalid`**，不会误报负例夹具。

## 4. `zxdb`：独立 DWARF v4 调试与 DAP

编译时传入 `-g` / `--debug`（自动关闭优化为 `-O0`）即可生成 DWARF v4 调试信息：

```text
zynxc build -g src/main.zx -o app

# 查看二进制头、DWARF 类型/函数/行号表
zxdb inspect app

# 列出函数符号与地址范围
zxdb symbols app

# 地址反查函数与 file:line:col（排查回溯十六进制帧地址）
zxdb addr2line app 0x1000012a0

# 运行并在符号处设置断点
zxdb run app --break main

# 启动 stdio DAP（Debug Adapter Protocol）服务端供编辑器接入
zxdb dap
```

## 5. `zxprof`：`ZPROF1` 性能追踪

用 `zynxc build --timings` 可查看编译阶段耗时；若结合运行时或编译器生成的 `ZPROF1` 追踪文件（`.zprof`），使用 `zxprof` 分析并导出可视化格式：

```text
# 汇总热点与耗时分布
zxprof summary trace.zprof --binary app

# 导出 folded 格式火焰图数据
zxprof flamegraph trace.zprof -o trace.folded --binary app

# 导出 Chrome DevTools / Perfetto Trace Event JSON
zxprof chrome trace.zprof -o trace.json --binary app
```

## 6. `zxtest`：测试套与纯 Zynx 二进制格式校验

```text
# 运行完整回归测试套（含 doctest、优化模式与纯 Zynx 二进制校验）
zxtest --root . --std-dir std --opt --binfmt-verify

# 校验三阶段自举不动点
zxtest --fixed-point

# 单独校验任意产物（ELF64 / PE32+ / COFF64 / Mach-O 64 / 静态库 / ZPX1 / ZXA1）
zxtest --verify-binfmt app.exe app_linux app_macos my-pkg.zp
```

`--binfmt-verify` 与 `--verify-binfmt` 均直接调用纯 Zynx 实现的 **`lib/zynx_binfmt/verify.zx`**（零 Python 依赖、内置 FIPS 180-4 SHA-256），覆盖：

- **PE32+ ASLR 加固**：头扩展至 `0x400`，输出 `.reloc` 重定位节，并置位 `DllCharacteristics = 0x8160`（`DYNAMIC_BASE | HIGH_ENTROPY_VA`）；
- **ELF64 栈不可执行加固**：输出 **`PT_GNU_STACK`**（类型 `0x6474E551`，权限 `RW = 6`，不含 `X` 位）；
- **Mach-O 64 ARM64**：含页级 SHA-256 `LC_CODE_SIGNATURE` 校验；
- **`.zp`（`ZPX1` + `ZXA1`）**：校验双 SHA-256、`CHECKSUMS`、反 Zip-Slip 与拒绝符号链接/尾随字节。

需要放宽旧产物检查时，可向 `--verify-binfmt` 传 `--allow-no-aslr` 或 `--allow-no-gnu-stack`（以及 `-q` 静默模式）。

## 7. `zxpkg`：离线确定性本地 `.zp` 库包工具

`v0.6.0` 默认随包分发 `zxpkg`（仅支持 `kind = "lib"`、完全离线无网络功能）。常用工作流：

```text
# 打包确定性平台无关 .zp（ZPX1 target_id=0 + ZXA1 v1）
zxpkg pack --dir my_pkg -o my-pkg-0.1.0.zp

# 带 SHA-256 校验导入消费者项目
zxpkg import my-pkg-0.1.0.zp --dir my_app --sha256 <64位十六进制SHA-256>

# 校验 deps/、zynx.zm 与 zynx.lock 一致性并列出已导入包
zxpkg verify --dir my_app
zxpkg list --dir my_app
```

包格式细节、`manifest.zm` 的 `exports = ["src/lib.zx"]` 及 `zynxc -L` 内存加载详见 [离线 `.zp` 打包与使用指南](../packages/guide.md)。

## 8. 推荐的本地 CI 一键检查序列

```text
zxfmt -r --check src && \
zxdoc --check-markers . && \
zynxc build --strict -O2 src/main.zx -o target/app && \
zxtest --verify-binfmt target/app && \
zxpkg verify --dir .
```

## 下一站

- 遇到报错或崩溃如何快速定位 → [03 诊断排障与回溯实战](03-debugging-and-diagnostics.md)
- 查阅全部 CLI 参数全表 → [文法、43 关键字、优先级与 CLI](../reference/grammar-and-cli.md)
