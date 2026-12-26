# 第 0 课：3 分钟快速开始

第一次接触 Zynx？先只做这 **3 件事**，不用管编译原理、校验和或版本号。

> **阅读提示**：后续章节的小节标题会标 `必学` / `深入` / `选学`。第一次学**只看 `必学` 段**就能跑通全部主线内容，其余按兴趣回头再读。

---

## 第 1 步：装好编译器 `必学` { #step-1-install }

1. 打开 [Zynx Releases](https://github.com/Zynx-Projects/Zynx/releases)，按你的系统选择**原生安装包**（推荐，自动配好 `PATH`）或**便携压缩包**：
    - **Windows x64**：`zynx-<ver>-windows-x64-setup.exe`（或便携包 `zynx-<ver>-windows-x64.zip`）
    - **Linux x64**：`zynx_<pkg_ver>_amd64.deb` / `zynx-<pkg_ver>-1.x86_64.rpm`（或便携包 `zynx-<ver>-linux-x64.tar.gz`）
    - **macOS Apple Silicon**：`zynx-<ver>-macos-arm64.pkg`（或便携包 `zynx-<ver>-macos-arm64.tar.gz`）
2. 如果用的是**便携压缩包**，解压后请保持 **`std/` 目录和 `zynxc` 放在同一个文件夹里**，并把这个文件夹加入系统 `PATH`。macOS 未签名 `.pkg` 若被 Gatekeeper 拦截，右键选「打开」或先执行 `xattr -d com.apple.quarantine zynx-<ver>-macos-arm64.pkg`。
3. 打开终端运行：

```text
zynxc --version
```

能看到 `zynxc 0.5.x` 就说明装好了！

---

## 第 2 步：跑通 Hello World `必学` { #step-2-hello }

新建一个纯文本文件 `hello.zx`（保存为 UTF-8），粘进下面 6 行：

```zynx
import "std/console";

fn main() => int {
    println("Hello, Zynx!");
    return 0;
}
```

在 `hello.zx` 所在目录的终端运行：

```text
zynxc run hello.zx
```

预计输出：

```text
Hello, Zynx!
```

---

## 第 3 步：改一行字再跑一次 `必学` { #step-3-edit }

把第 4 行改成你自己的名字，例如 `println("Hello, Xiaoming!");`，保存后再执行一次 `zynxc run hello.zx`。

预计输出：

```text
Hello, Xiaoming!
```

恭喜，你已经完成第一个 Zynx 原生程序！

---

<details>
<summary>装不上再看（版本差异、SHA-256 校验、<code>PATH</code> / <code>std/</code> 报错与源码自举）</summary>

- **提示找不到 `zynxc`**：说明解压目录还没加入 `PATH`，或加完后没重开终端。临时可以直接写全路径运行（如 Windows 下 `C:\tools\zynx\zynxc.exe run hello.zx`，macOS/Linux 下 `./zynxc run hello.zx`）。
- **报 `E0107` / 找不到 `std/console`**：`std/` 目录必须与 `zynxc` 同级；若放在别处，运行时显式传 `--std-dir <path>` 或设置环境变量 `ZYNX_STD_DIR`。
- **提示 `unknown command 'hello'`**：`zynxc run` 后面必须带上 `.zx` 后缀（写成 `zynxc run hello.zx`）。
- **SHA-256 校验（可选但推荐）**：下载同页的 `SHA256SUMS.txt` 后，在 Windows 执行 `Get-FileHash <压缩包> -Algorithm SHA256`，在 Linux/macOS 执行 `sha256sum -c SHA256SUMS.txt`（或 `shasum -a 256`）。
- **版本说明**：本教程已与 **Zynx `v0.5.0`** 对齐（详见首页版本矩阵；若使用 `.deb`/`.rpm`/`.pkg` 且同时保留了便携版，`PATH` 中靠前者优先）。
- **从源码自举（仅开发者需要）**：冷检出仓库不含 `bootstrap/stage0/` 二进制（已 gitignore）；需先从 Release 下载 `stage0-zynxc-<target>` 放入 `bootstrap/stage0/`，或通过 `--stage0 <path>` / `ZYNX_STAGE0` 指定。

</details>

---

## 下一步怎么走？ { #next-steps }

- **走快速上手路线（推荐新手，共 8 课）**：直接去 [第 2 课：值、变量与表达式](02-values-types-and-expressions.md)（只读标 `必学` 的小节）。
- **想系统吃透底层机制**：从 [第 1 课：第一个程序与运行机制](01-first-program.md) 按顺序往下读。
- **遇到陌生名词**：随时查 [术语表（人话版）](glossary.md)。
---

## 预览版说明（`v0.6.0-beta.1` + `main` 预演） { #v06-preview }

> 本页同步 `v0.6.0-beta.1` 预览版。默认随包分发 6 个核心工具（不含 `zxpkg`）；若要体验官方独立包（`zx-crypto`/`zx-matrix`/`zx-http`/`zx-example`），请查看顶部 **「官方库」** 菜单。稳定 `v0.5.0` 入门请切换到**正式版**。
