# 02 Hello World 与运行机制

> **一句话定位**：3 分钟跑通第一个原生可执行文件，顺便搞清 `.zx`/`.zm`/`.zp` 与退出码的含义。 · **预计耗时**：5 分钟 · **前置**：[01 安装](01-install.md)

## 1. 第一个程序（立刻跑起来）

新建 UTF-8 文件 `hello.zx`：

```zynx
// 导入外置纯 Zynx 标准库的控制台模块（编译器不内置 I/O 关键字）
import "std/io/console";

fn main() => int {
    println("Hello, Zynx!");
    return 0; // 直接作为进程退出码
}
```

> **提示（在线运行）**：本书所有可在浏览器运行的代码块，右上角复制按钮左侧都提供图标按钮：`▶` 直接编译运行并把结果输出到下方独立卡片（`■` 停止、`×` 收起输出），`↗` 携带代码跳转到[在线游乐场](../../playground/index.html)继续编辑。首次点击会按需加载并缓存 `zynxc.wasm`（下载时间不计入 10 秒编译与运行超时）。

在文件所在目录运行：

```text
zynxc run hello.zx
```

预计输出：

```text
Hello, Zynx!
```

**动手试一试**：把第 4 行改成你的名字，保存后再跑 `zynxc run hello.zx`；再尝试删掉第 2 行 `import "std/io/console";`，观察编译器报出的 `error[E0200]`。

## 2. 编译、交叉编译与 `main` 的三种签名

### 2.1 `run` vs `build`

```text
# 直接编译运行（仅限本机目标，不转发用户程序 argv）
zynxc run hello.zx

# 生成独立可执行文件（支持直接传 argv 与跨平台交叉编译）
zynxc build hello.zx -o hello
zynxc build --target linux-x64 hello.zx -o hello_linux
zynxc build --target macos-arm64 hello.zx -o hello_macos
zynxc build --target windows-x64 hello.zx -o hello_win.exe
```

> 源码参数**必须**带 `.zx` 或 `.zm` 后缀；写成 `zynxc run hello` 会报 `error: unknown command 'hello'`（退出码 `2`）。

### 2.2 `main` 可以有三种返回类型

1. `fn main() => int`：返回值直接作为进程退出码。
2. `fn main() => void`：结束时自动以 `0` 退出。
3. `fn main() => Result<int, E>`：返回 `Ok(code)` 以 `code` 退出；返回 `Err(e)` 向 `stderr` 打印错误摘要并以 `1` 退出（详见 [09 `Option`/`Result` 与 `try`](../tour/09-option-result-and-try.md)）。

```zynx
import "std/io/console";

fn main() => void {
    println("void main exits with 0 automatically");
}
```

预计输出：

```text
void main exits with 0 automatically
```

## 3. 编译期会帮你拦住什么

```zynx
// expect-error: E0200
fn main() => int {
    println("forgot import");
    return 0;
}
```

典型报错：

```text
error[E0200]: undefined function 'println'
```

**修复**：在顶部加上 `import "std/io/console";`。

```zynx
// expect-error: E0220
import "std/io/console";

fn hello() => void {
    println("no main!");
}
```

构建可执行文件缺少 `fn main` 会报 `E0220`（编译库 `--lib=static`/`--lib=dynamic`/`--emit=obj` 时允许没有 `main`）。

## 4. 三种文件后缀与退出码

| 后缀 | 角色 | 示例 |
| --- | --- | --- |
| `.zx` | Zynx 源代码 | `hello.zx`、`src/lib.zx` |
| `.zm` | 模块或项目清单（支持指令式与 TOML 格式） | `zynx.zm`、`manifest.zm`、`mod.zm`、`std.zm` |
| `.zp` | 离线确定性库包（`ZPX1` 头 + `ZXA1` 归档） | `zx-example-0.1.0.zp` |

| 退出码 | 含义 |
| --- | --- |
| `0` | 成功 |
| `1` | 编译诊断错误，或程序主动调用 `panic` |
| `2` | CLI 用法错误或不支持的主机/目标组合 |
| `3` | 输入读取或输出写入失败（统一格式 `error: failed to write <kind> '<path>'`） |
| `101` | 运行时安全陷阱（越界、除零、`INT_MIN / -1`、空 `!!` 解包） |

<details>
<summary>深入：Zynx 如何不依赖 <code>cc</code> / <code>as</code> / <code>ld</code> 直接产出原生机器码</summary>

```mermaid
flowchart LR
    Src["hello.zx (UTF-8)"] --> Lex["词法与语法解析"]
    Std["std/ (38 个 .zx)"] --> Sema["语义检查与单态化"]
    Lex --> Sema
    Sema --> Gen["原生机器码 (x86-64 / ARM64)"]
    Gen --> Bin["PE32+ / 静态 ELF64 / 签名 Mach-O"]
```

- **Windows x64**：PE32+ `.exe`，仅静态导入 `kernel32.dll`，默认启用 `DYNAMIC_BASE | HIGH_ENTROPY_VA` ASLR（`.reloc`）。
- **Linux x64**：静态 ELF64，直连内核 `syscall`，含非可执行 `PT_GNU_STACK`，零 `glibc` 依赖。
- **macOS ARM64**：16 KiB 页对齐 Mach-O，内置确定性 SHA-256 ad-hoc 代码签名，仅绑定 `libSystem.B.dylib`。
- **UTF-8 BOM**：CLI 读取入口文件时会自动剥离 BOM；建议编辑器统一保存为无 BOM UTF-8。

</details>

## 下一站

- 建一个真实的多文件项目并引入离线 `.zp` 包 → [03 第一个多文件模块](03-first-module.md)
