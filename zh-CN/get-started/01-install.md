# 01 安装 Zynx `v0.8.0-alpha.1`（7 个随包工具）

> **一句话定位**：一次安装，拿到编译器、测试器、格式化器、文档工具、调试器、性能分析器与离线包工具，零 LLVM/GCC/Rust/Python 依赖。 · **预计耗时**：5 分钟

## 1. 选择安装包并安装

前往 [Zynx Releases](https://github.com/Zynx-Projects/Zynx/releases)，下载对应平台的**原生安装包**（推荐，自动配置 `PATH`）或**便携压缩包**（下文以 `0.8.0-alpha.1` 为当前基线，发布文件名随版本号更新）：

| 平台 | 原生安装包（推荐） | 便携压缩包 |
| --- | --- | --- |
| **Windows x64** | `zynx-0.8.0-alpha.1-windows-x64-setup.exe`（NSIS，支持当前用户/全部用户；可选写入 `ZYNX_STD_DIR`） | `zynx-0.8.0-alpha.1-windows-x64.zip` |
| **macOS ARM64** | `zynx-0.8.0-alpha.1-macos-arm64.pkg`（装至 `/usr/local/lib/zynx`，包装在 `/usr/local/bin`） | `zynx-0.8.0-alpha.1-macos-arm64.tar.gz` |
| **Linux x64（Debian/Ubuntu）** | `zynx_0.8.0-alpha.1_amd64.deb`（装至 `/usr/lib/zynx`，包装在 `/usr/bin`） | `zynx-0.8.0-alpha.1-linux-x64.tar.gz` |
| **Linux x64（Fedora/RHEL）** | `zynx-0.8.0-alpha.1-1.x86_64.rpm`（布局与 `.deb` 一致） | `zynx-0.8.0-alpha.1-linux-x64.tar.gz` |

> 若只想先体验语法，无需安装：直接打开 [在线游乐场](../../playground/index.html) 即可在浏览器里编译运行 `zynxc.wasm`。此外，编译器还支持交叉编译 `linux-arm64`、`wasm32-browser`/`wasm32-wasi` 及 4 个纯 32 位目标（详见 [05 WASM 与 32 位目标实战](../guides/05-wasm-and-32bit.md)）。

**便携包注意事项**：解压后务必保持 **`std/` 目录与 `zynxc` 同级**，并将解压目录加入系统 `PATH`。若将 `std/` 移到别处，运行时显式传 `--std-dir <dir>` 或设置环境变量 `ZYNX_STD_DIR`。

**macOS Gatekeeper 提示**：未签名 `.pkg` 首次打开若被拦截，右键选择「打开」，或先运行：

```bash
xattr -d com.apple.quarantine zynx-0.8.0-alpha.1-macos-arm64.pkg
sudo installer -pkg zynx-0.8.0-alpha.1-macos-arm64.pkg -target /
```

## 2. 验证 7 个随包工具

打开新终端执行：

```text
zynxc --version
zxpkg --version
```

预计看到：

```text
zynxc 0.8.0-alpha.1
zxpkg 0.8.0-alpha.1
```

`v0.8.0-alpha.1` 默认随包分发全部 **7 个纯 Zynx 工具**：

| 工具 | 用途 |
| --- | --- |
| `zynxc` | 原生/WASM 编译器、运行器、词法语法检查器与 `explain <code>`（10 个目标） |
| `zxtest` | 测试运行器（含 doctest、`--opt`、`--binfmt-verify`、`--wasm`） |
| `zxfmt` | 无损 CST 格式化器（多路径、`-r` 递归、原样透传 `@asm`） |
| `zxdoc` | API 文档提取与 `// TODO(tag)` 标记检查器 |
| `zxdb` | 独立 DWARF v4 调试器与 DAP 服务端 |
| `zxprof` | `ZPROF1` 编译/运行追踪分析器（summary / flamegraph / chrome） |
| `zxpkg` | 离线确定性本地 `.zp` 库包工具（`pack`/`install`/`import`/`uninstall`/`inspect`/`repair`/`verify`/`list`，无网络功能） |

<details>
<summary>深入：SHA-256 校验、<code>PATH</code> 优先级与冷检出源码自举</summary>

- **校验下载包（推荐）**：下载同页 `SHA256SUMS.txt` 后：
  - Windows：`Get-FileHash <安装包或压缩包> -Algorithm SHA256`
  - Linux / macOS：`sha256sum -c SHA256SUMS.txt`（macOS 也可用 `shasum -a 256`）
- **`PATH` 优先级**：若机器同时保留了便携解压目录与 `.deb`/`.rpm`/`.pkg` 安装版，排在 `PATH` 前面的目录优先命中。
- **常见安装报错**：
  - `command not found` / 不是内部或外部命令：解压目录未加入 `PATH`，或改完未重开终端。
  - `error[E0107]: module 'std/io/console' not found`：`std/` 与 `zynxc` 分家了；移回同级或设 `ZYNX_STD_DIR`。
- **从源码自举（仅编译器贡献者需要）**：冷检出源码树不含 `bootstrap/stage0/` 种子二进制。需从 Release 下载 `stage0-zynxc-<target>` 放到 `bootstrap/stage0/`（或传 `--stage0 <path>` / `ZYNX_STAGE0`），再执行 `scripts/bootstrap_selfhosted.{ps1,sh}` 完成三阶段不动点验证。

</details>

## 下一站

- 准备好了 → [02 Hello World 与运行机制](02-hello-world.md)
