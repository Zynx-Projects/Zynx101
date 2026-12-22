# 第 1 课：第一个程序与运行机制

[← 第 0 课：快速开始](00-quick-start.md) | [目录](../README.md) | [下一课 →](02-values-types-and-expressions.md)

> **阅读提示**：小节标题标注了 `必学`（主线必看）、`深入`（底层与边界）与 `选学`（对比与拓展练习）。想更快跑通？可走首页 [8 课快速上手路线](../README.md#fast-track)。

## 1. 学习目标与前置知识 `必学` { #goals }

- **前置知识**：会打开终端、创建纯文本文件即可；不需要懂 C、汇编或编译器。
- **本课目标**：
  1. 理解 `.zx` / `.zm` / `.zp` 文件角色与 Zynx “零外部工具链”的编译模型。
  2. 写出并运行最小程序，掌握 `main` 的全部三种合法签名。
  3. 分清 `println`、`print`、`eprintln`、`eprint` 四种输出函数与 `printf` 的三种调用形态。
  4. 学会读懂第一条编译器诊断与区分退出码 `0` / `1` / `2` / `3` / `101`。

> **本课新词（点开看人话解释）**：[编译器](glossary.md#compiler) · [原生二进制](glossary.md#native-binary) · [标准库 `std/`](glossary.md#std-dir) · [退出码](glossary.md#exit-code) · [UTF-8 BOM](glossary.md#bom)

---

## 2. 核心原理：源码如何直接变成机器码 `深入` { #core-model }

许多语言背后藏着一整条工具链（例如 C 的 `cc → as → ld`，或 Java/Python 的虚拟机）。Zynx `0.2.3` 不同：`zynxc` 直接把 `.zx` 源码翻译为目标平台原生机器码，并自己封装可执行文件头与系统入口。

```mermaid
flowchart LR
    Src["hello.zx (UTF-8)"] --> Lex["词法与语法解析"]
    Std["std/ 纯 Zynx 标准库"] --> Sema["语义检查与单态化"]
    Lex --> Sema
    Sema --> Gen["原生机器码 (x86-64 / ARM64)"]
    Gen --> Bin["PE32+ (.exe) / 静态 ELF64 / Mach-O"]
```

- **Windows x64**：输出 PE32+ `.exe`，只导入系统内核 `kernel32.dll`。
- **Linux x64**：输出静态 ELF64 可执行文件，直接触发内核 `syscall`，不依赖 `glibc` 或动态链接器。
- **macOS ARM64**：输出 16 KiB 页对齐 Mach-O 并内置 SHA-256 ad-hoc 代码签名，仅绑定 `/usr/lib/libSystem.B.dylib`。

三种文件后缀各司其职：

| 后缀 | 定位 | 典型文件名 |
| --- | --- | --- |
| `.zx` | Zynx 源代码文件 | `hello.zx`、`main.zx` |
| `.zm` | 模块或项目清单 | `zynx.zm`、`mod.zm`、`std.zm` |
| `.zp` | 原生预编译包（`ZPX1` 格式） | `utils.zp` |

> CLI 严格要求源码参数必须显式带 `.zx` 或 `.zm` 后缀；不带后缀的词元一律当作子命令名解析，未知时报错并以退出码 `2` 退出。

---

## 3. 渐进式实战 `必学` { #hands-on }

### 步骤 1：最小 Hello World

新建 `hello.zx`：

```zynx
import "std/console";

fn main() => int {
    println("Hello, Zynx!");
    return 0;
}
```

运行与构建：

```text
zynxc run hello.zx
zynxc build hello.zx -o hello
```

`zynxc run` 会在当前目录生成临时可执行文件、执行它并自动删除（**只支持本机目标，且不转发程序参数**；需要 `argv` 时先 `build` 再直接运行产物）。

### 步骤 2：`printf` 的统一格式化规则

`std/console` 提供纯 Zynx 实现的 `printf`：所有格式串（字面量或常量 `val str`）都走**同一套编译期解析与校验规则**，支持 `{name}` 变量插值、`{}` 位置占位符、C 风格 `%` 格式说明符（如 `%d`、`%08x`、`%.2f`、`%s`、`%p`），以及 `{{`/`}}` 与 `%%` 转义。

```zynx
import "std/console";

fn main() => int {
    str name = "Ada";
    int score = 95;
    float ratio = 3.14159;

    // 写法 1：直接打印单个值（非格式串的运行时 str 会原样输出）
    printf(score);
    println("");

    // 写法 2：具名插值（字面量或常量 val str 均支持）
    val str tmpl = "Hello, {name}! score = {score}\n";
    printf(tmpl);

    // 写法 3：位置占位符 + C `%` 说明符 + 混合写法
    // （显式实参个数必须严格等于 `{}` 与 `%spec` 位置占位符总数，否则报 E0206）
    printf("{name}{{key}}: {} -> {%.2} (%.2f%%)\n", score, ratio, 98.5);

    eprintln("diagnostic message goes to stderr");
    return 0;
}
```

预计输出（含 stdout 与 stderr）：

```text
95
Hello, Ada! score = 95
Ada{key}: 95 -> 3.14 (98.50%)
[stderr] diagnostic message goes to stderr
```

> 关键细节：
> - 多参 `printf(fmt, ...)` 的格式串**必须是编译期常量**（字符串字面量或常量 `val str`），否则报 `E0202`；打印运行时动态文本请用 `print(s)`、`println(s)` 或 `printf("{}", s)`。
> - `{name}`、`{{}}`、`{}`、`{%.2}` 与裸 `%spec` 可按需组合；但**位置占位符个数必须严格等于显式实参个数**（少传或多传均报 `E0206`，例如 `printf("hi {name}", x)` 会报错）。在**未使用 `%`** 的前提下混用 `{name}` 与 `{}` 会发出警告 `W0201`，推荐统一写成 `{name}`。
> - 花括号内省略转换字母的 `{%.2}` / `{ratio%.2}` 等价于 `%.2f`（保留两位小数并四舍五入）。

### 步骤 3：`main` 的三种合法入口签名

可执行程序的入口必须唯一，支持三种返回类型：

1. `fn main() => int`：返回值直接作为进程退出码（`0` 表示成功）。
2. `fn main() => void`：结束时默认以 `0` 退出。
3. `fn main() => Result<int, E>`：返回 `Ok(code)` 以 `code` 退出；返回 `Err(e)` 向 `stderr` 打印错误摘要并以 `1` 退出（详见第 6 课）。

> **提示**：还没装 `zynxc`？先走 [第 0 课（3 分钟快速开始）](00-quick-start.md) 或看 [首页「获取 Zynx」](../README.md#install)。`zynxc run` 会在当前目录创建临时文件 `_zynxc_run_tmp[.exe]`，在只读目录或并发运行时建议改用 `build -o <path>`。

```zynx
import "std/console";

fn main() => void {
    println("void main exits with 0 automatically");
}
```

预计输出：

```text
void main exits with 0 automatically
```

---

## 4. 底层原理与编译器视角 `深入` { #under-the-hood }

1. **为什么 `println` 需要 `import "std/console";`？**  
   Zynx 编译器核心**不内置任何 I/O 关键字**。控制台写操作最终调用约 40 个 `@extern("native")` 原生原语中的 `print`/`eprint`/`read_byte`，而 `println`、`printf`、`input` 全部用纯 Zynx 写在外部 `std/console.zx` 中。好处是标准库可在不重编编译器的前提下独立演进，且不强迫裸机/极简程序带上格式化代码。
2. **UTF-8 BOM 处理**：CLI 读取入口文件时会自动剥离 UTF-8 BOM（`EF BB BF`），但库级词法器本身不处理 BOM；建议编辑器统一保存为无 BOM 的 UTF-8。
3. **进程退出码分层**：

    - `0`：成功。
    - `1`：编译诊断错误，或程序主动失败（如 `std/os::panic`）。
    - `2`：CLI 参数用法错误或不支持的主机/目标组合。
    - `3`：输入文件读取或输出文件写入失败。
    - `101`：编译器生成的运行时安全陷阱（越界、除零、`INT_MIN / -1`、空解包 `!!`）。

---

## 5. 常见报错与排查实录 `必学` { #common-errors }

```text
error[E0200]: undeclared identifier 'println'
  --> hello.zx:2:5
```
- **原因**：忘记写 `import "std/console";`。`printf` 未导入 `std/console` 时同样报 `E0200`。
- **修复**：在文件顶部补上 `import "std/console";`。

```text
error[E0220]: missing entry function 'main'
```
- **原因**：构建可执行文件时没有定义 `fn main`，或把名字拼成 `Main`。
- **提示**：编译库（`--lib=static` / `--lib=dynamic` / `--emit=obj`）时允许没有 `main`。

```text
error: unknown command 'hello'
```
- **原因**：执行了 `zynxc run hello`，漏掉了 `.zx` 后缀。
- **修复**：写成 `zynxc run hello.zx`。

```text
'zynxc' is not recognized as an internal or external command  (Windows)
bash: zynxc: command not found                                (Linux / macOS)
```
- **原因**：解压后的 `zynxc` 所在目录不在 `PATH` 中，或修改 `PATH` 后尚未重开终端。
- **修复**：把解压目录加入 `PATH` 并重启终端，或暂时用全路径执行（如 `./zynxc run hello.zx`）。

```text
error[E0107]: module 'std/console' not found
```
- **原因**：移动了 `zynxc` 可执行文件但没有保留同级 `std/` 目录，导致编译器找不到标准库。
- **修复**：把 `std/` 放回 `zynxc` 同级目录，或显式传 `--std-dir <path>` / 设置环境变量 `ZYNX_STD_DIR`。

---

## 6. 横向对比与设计取舍 `选学` { #comparison }

| 维度 | Zynx | C | Python |
| --- | --- | --- | --- |
| 默认产物 | 单文件原生二进制（零外部链接器） | 需 `cc`/`ld` 链接 libc | 需解释器运行时 |
| 标准 I/O | 外置纯源码 `std/console` | `libc` `<stdio.h>` | 内置 `print` |
| 入口返回 | `int` / `void` / `Result<int, E>` | `int` | 脚本顶层 |
| 字符串 | UTF-8 `{ptr, len}`（非 NUL 依赖） | `char*` NUL 结尾 | 不可变对象 |

---

## 7. 最佳实践与常见陷阱 `选学` { #best-practices }

- 始终优先用 `printf("...\n", ...)` 输出结构化信息；错误消息写入 `eprintln`（stderr），避免污染管道 stdout。
- 不要在 `zynxc run` 后面拼接程序自己的参数——需要 `argv` 时先 `zynxc build` 再直接运行生成的二进制。
- 遇到多条报错时，**只修第一条**后重编，后续错误常是第一条引发的连锁反应。

---

## 8. 分级练习 `选学` { #exercises }

1. **入门**：新建 `intro.zx`，用 `println`、`printf`（三种写法各一次）打印你的名字、整数与字面量 `{demo}`。
2. **进阶**：把 `main` 改为 `fn main() => int` 并返回 `42`，在终端分别查看 Windows (`$LASTEXITCODE`) 或 Linux/macOS (`echo $?`) 的退出码。
3. **挑战**：故意去掉分号或 `import "std/console";`，记录第一条报错的错误码与 `行:列`，再修复验证。

<details>
<summary>参考思路（点击展开）</summary>

- 入门题打印字面量 `{demo}` 必须写成 `{{demo}}`，否则模板插值会尝试在当前作用域查找变量 `demo` 并报 `E0200`。
- 进阶题中 `zynxc run intro.zx` 会透传程序退出码 `42`；也可以 `zynxc build intro.zx -o intro` 后直接运行。

</details>

---

## 9. 本课速查卡 `必学` { #cheat-sheet }

| 项目 | 写法 / 说明 |
| --- | --- |
| 运行 | `zynxc run app.zx`（仅本机，不传用户 `argv`） |
| 构建 | `zynxc build app.zx -o app`（支持 `--target windows-x64\|linux-x64\|macos-arm64`） |
| 导入控制台 | `import "std/console";` |
| 输出 API | `print` / `println` / `eprint` / `eprintln` / `printf` |
| 下一步 | [附录 A：文法与 CLI 全表](appendix-a-grammar-and-cli.md) · [第 2 课：值、原始类型与表达式](02-values-types-and-expressions.md) |

---

[目录](../README.md) | [下一课：值、原始类型、字面量与表达式 →](02-values-types-and-expressions.md)
