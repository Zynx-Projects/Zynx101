# 05 WASM 与 32 位目标实战

聊聊 `wasm32-browser` / `wasm32-wasi` 编译、浏览器游乐场部署，以及 4 个纯 32 位原生目标现在的真实边界与 `E0412`–`E0416` 诊断。预计 10 分钟，前置：[02 7 大纯 Zynx 工具工作流](02-toolchain-workflow.md)。

## 1. 两个 WebAssembly 目标

Zynx 不依赖 LLVM、Emscripten 或 Binaryen，直接从 `compiler_zx/` 生成零依赖 `.wasm` 模块（配合自动载入的 `std/sys/wasm_rt`）：

| 目标 | 别名 | 宿主导入 ABI | 典型场景 |
| --- | --- | --- | --- |
| `wasm32-browser` | `wasm32`、`wasm` | `zynx_env_v1` | 浏览器游乐场、嵌入式网页沙箱 |
| `wasm32-wasi` | `wasi` | `wasi_snapshot_preview1` | Node.js / Wasmtime / 命令行 WASI 宿主 |

```text
# 浏览器模块（最小 Hello World 约 1.8 KiB）
zynxc build --target wasm32-browser src/main.zx -o app.wasm

# WASI 模块
zynxc build --target wasm32-wasi src/main.zx -o app_wasi.wasm

# 通过 Node.js 直接运行（自动识别浏览器/WASI 导入）
zynxc run --target wasm32-browser src/main.zx

# 将纯 Zynx 编译器自身编译为浏览器版 zynxc.wasm
zynxc build --target wasm32-browser --wasm-stack-size 16777216 --wasm-initial-memory 512 -O2 compiler_zx/main.zx -o zynxc.wasm
```

### 1.1 WASM 内存与导出标志

| 标志 | 作用 |
| --- | --- |
| `--wasm-stack-size <bytes>` | 影子栈大小（默认适合常规程序；自托管 `zynxc.wasm` 用 `16777216`） |
| `--wasm-initial-memory <pages>` | 初始线性内存页数（每页 64 KiB） |
| `--wasm-max-memory <pages>` | 最大线性内存页数（不超过 65536 页 / 4 GiB） |
| `--wasm-reactor` | 仅初始化不调 `exit`，适合宿主反复调用导出函数 |

### 1.2 在浏览器中托管与运行

Zynx101 内置零后端 [在线游乐场](../../playground/index.html)（`playground/`），特点：
- 文档内可运行代码块右上角复制按钮左侧提供极简图标：`▶` 直接在浏览器编译运行（输出显示在代码块下方的独立卡片）、`■` 停止、`×` 收起输出、`↗` 在游乐场打开；
- 独立 Web Worker 执行编译与运行，支持**停止**与默认 **10 秒编译+运行超时强杀**（防死循环卡死页面，支持 `?timeout=<秒>` 覆盖；首次下载 `zynxc.wasm` 单独享有 90 秒加载超时，不计入运行超时）；
- 主线程缓存已编译的 `WebAssembly.Module` 与 `std-bundle.json`，终止 Worker 后秒级恢复（无需重下/重编译）；
- 支持 `#code=<base64url>` 与压缩 `#code=z:<deflate-raw>` 分享链接、`?embed=1` 嵌入模式与 `?autorun=1`；
- 部署静态服务器时请确保 `.wasm` 返回 `Content-Type: application/wasm` 并启用 gzip / brotli 压缩。

### 1.3 WASM 端能力边界

- **可用**：基础语法、结构体/枚举/泛型/闭包、类继承/虚表/`is` 运行时类型检查、`Option`/`Result`/`try`（含返回 `Result<int, E>` 的 `main`）、`defer`/RAII/`Arena::registerDrop`、`std/math/math`（含 `checked*`/`divCeil`/`divFloor`）、控制台与 `stdin`、虚拟内存文件系统。
- **不可用（编译期报错）**：内联 `@asm`（`E0251`）、`goto`/标签（`E0412`）、`--zir` / `-g` / `--emit=obj` / `--lib=static|dynamic`（`E0412`）、原生套接字/OS 线程/`dl_open`/`run_cmd`（`E0401`，请用 `os_id() != OS_WASM` 裁剪）。

## 2. 四个纯 32 位原生目标（`g_ptr_size = 4`）

`v0.7.x` 提供 4 个 32 位后端，保持 `int`/`i64`/`u64`/`float`/`f64` 为 64 位，同时把指针与 `isize`/`usize` 宽度设为 4 字节（`str` 16B、`[]T` 24B、`any` 24B 偏移不变），并支持 `@asm("x86"|"arm")`：

| 目标 | 二进制格式 | 当前验证状态 |
| --- | --- | --- |
| `windows-x86` | PE32 (`0x014C`) | WOW64 实测自举不动点、`@asm("x86")`、`zxdb` 断点与管道捕获通过 |
| `linux-x86` | 静态 ELF32 (`EM_386`) | `clone`/`futex` 线程与自旋锁已实跑通过；新增 `@asm("x86")` 已过结构校验，待 Linux 宿主实跑 |
| `linux-arm` | 静态 ELF32 (`EM_ARM` EABI5 hard-float) | 已补齐 `clone`/`futex` 线程、`run_capture`、`ffi`/`dl`、OOP RTTI、`Result` `main`、`try`/`defer` 与 64 位浮点转换；目前与 `@asm("arm")` A32 均通过结构与 `-g` DWARF 校验，待 ARMv7 实机/QEMU 验证 |
| `windows-arm` | Thumb-2 PE32 (`0x01C4`) | 结构、重定位、`@asm("arm")` T32 与 `-g` DWARF 校验通过（部分 OS hook 仍为桩） |

```text
zynxc build --target windows-x86 -O2 src/main.zx -o app32.exe
zynxc build --target linux-x86 -O2 src/main.zx -o app32_linux
zynxc build --target linux-arm -O2 src/main.zx -o app_armv7
zynxc build --target windows-arm -O2 src/main.zx -o app_woa.exe
```

## 3. WASM 与 32 位诊断（`E0412`–`E0416`）

| 错误码 | 含义 | 常见修复 |
| --- | --- | --- |
| `E0412` | 当前目标不支持该构造或标志（如 WASM 上的 `goto`、`--zir`、`-g`） | 移除标志或切换到原生 64 位目标 |
| `E0413` | `@extern("wasm")` / `@export("wasm")` 含无法映射的值类型 | 改用标量或指针参数/返回值 |
| `E0414` | WASM 导入/导出名重复或模块名为空 | 保证导入导出名唯一且非空 |
| `E0415` | WASM 内存参数非法（栈大于初始内存或总页数超出 4 GiB） | 调大 `--wasm-initial-memory`/`--wasm-max-memory` 或调小栈 |
| `E0416` | 静态数据或对象超出 32 位寻址空间（4 GiB） | 缩小静态数据或改用 64 位目标 |
