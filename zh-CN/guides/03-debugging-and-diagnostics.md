# 03 诊断排障与回溯实战

> **一句话定位**：看懂 `error[E0xxx]`、`--strict`、5 个进程退出码、统一 exit-3 写入报错、定位 `panic` 与 `ZYNX_BACKTRACE`，并拿下 5 类高频报错的可复现排障配方。 · **预计耗时**：10 分钟 · **前置**：[02 7 大纯 Zynx 工具工作流](02-toolchain-workflow.md)

## 1. 退出码速查表

| 退出码 | 含义 | 常见触发场景 |
| :---: | --- | --- |
| `0` | 成功 | 编译/检查/程序正常运行完毕 |
| `1` | 编译诊断失败，或用户主动 `panic` | 任何 `error[E0xxx]`；运行时调用 `std/sys/os::panic(msg)` 或 `panicCode(code, msg)` |
| `2` | CLI 参数错误 | 缺少 `-o`/`--std-dir`/`--target`/`-L`/`-l` 的参数、未知子命令 |
| `3` | 输出文件写入失败 | 目标目录只读/无权限、磁盘满、Windows 低完整性进程写中完整性目录 |
| `101` | 编译器插入的运行时安全陷阱 | 数组/切片越界、除零、整数溢出、对 `null`/`None` 使用 `!!` |

## 2. 统一 exit-3 写入错误格式

`v0.8.0-alpha.1` 的所有报错与警告默认输出源码片段（`| 行号` + `^` 指示符）、多位置关联 `note:`（最多 10 行代码）与一行 `help:` 修正建议；传 `--diag=short` 可切回单行简版，运行 `zynxc explain <code>` 可查询任意 `E0xxx`/`W0xxx`/`EUxxx` 详细原因与示例；7 个工具的错误统一采用 `<tool>: error: <msg>` 前缀。

输出写入失败统一为：

```text
error: failed to write <kind> '<path>'
```

其中 `<kind>` 对应实际产物类型：`native executable`、`object file`、`static library`、`shared library`、`package`、`ZIR dump`、`header`、`profile trace` 或 `temporary native executable`（`zynxc run`）。看到退出码 `3` 时先检查路径是否存在、父目录权限与磁盘空间，在 Windows 上也可用 `icacls` 检查可执行文件是否带有 `Low Mandatory Level` 标签。

## 3. `--strict` 模式：`E0243` 与 `W0204`

开启 `--strict` 后，编译器额外收紧两类容易藏匿 bug 的习惯：

- **`E0243`**：禁止隐式变量声明（如把 `count = 1;` 拼错成 `cout = 1;`）。修复方法：显式写出类型或 `val`。
- **`W0204`**：对后缀 `!!`（`null`/`None` 解包即 panic）发出警告；优先改为 `match` / `try`，或在确实保证非空的函数上标注 `@allow("unwrap")`。

```zynx
// expect-error: E0243
// flags: --strict
fn main() => int {
    x = 42;
    return x;
}
```

## 4. 定位 `panic` 与 `ZYNX_BACKTRACE`

运行时安全陷阱（退出码 `101`）会打印相对源文件路径与行号：

```text
panic: index out of bounds at src/main.zx:14
```

需要调用栈回溯时，设置环境变量 `ZYNX_BACKTRACE`：

```text
# Linux / macOS
ZYNX_BACKTRACE=1 ./app
ZYNX_BACKTRACE=full ./app

# Windows PowerShell
$env:ZYNX_BACKTRACE = "1"
.\app.exe
```

拿到十六进制帧地址后，配合带 `-g` 编译的二进制用 `zxdb` 反查源码行：

```text
zxdb addr2line ./app 0x1000012a0
```

> **注意**：`std/sys/os::panic(msg)` 与 `panicCode(code, msg)` 打印 `panic: <msg>`（或 `error[<code>]: <msg>`）并以退出码 **`1`** 立即终止；编译器安全陷阱退出码为 **`101`**。两者都**不会**执行 `defer` 或析构函数。

## 5. 五类高频报错排障配方

### 配方 A：`E0252` / `E0248`（Move-Only 移动后复用与析构类型拷贝/捕获）

带 `~Class()` 的类型支持单次所有权转移（由运行时 `drop_flag` 防止双重释放），移动后再使用原变量报 **`E0252`**；被闭包按值捕获或拷贝非可移动值时默认报 **`E0248`**：

```zynx
// expect-error: E0252
import "std/text/string";

fn main() => int {
    String a = String("hi");
    String b = a;
    return a.len() + b.len();
}
```

**排障思路**：
1. 只需借用读/写 → 函数参数改用 `*String` 指针；
2. 需要共享所有权 → 包装进 `Rc<T>` / `Arc<T>` 并显式调用 `Rc<T>(r.share())` / `Arc<T>(a.share())`；
3. 确属安全浅拷贝语义 → 显式在函数或块上标注 `@allow("copy")`（自行负责防 double-free）。

### 配方 B：`E0249`（泛型 `where` 约束不满足）

```zynx
// expect-error: E0249
fn id<T>(T x) => T where T: UnknownBound {
    return x;
}

fn main() => int => id<int>(1);
```

**排障思路**：检查 `where T: Bound` 中的约束名是否拼写正确，或是否为已支持的内建约束（`Eq`、`Ord`、`Copy`）及已声明的 `interface`。

### 配方 C：`E0250`（`async fn` / `.await` 位置或类型受限）

```zynx
// expect-error: E0250
async fn main() => int {
    return 0;
}
```

**排障思路**：
- `main` 不能是 `async fn`：在同步 `main` 中驱动轮询 future（或配合 `std/sync/async::Reactor`）；
- `async fn` 暂不支持泛型参数；
- 局部变量须显式写类型；
- `.await` 仅能直接作为语句、`let`/类型声明初始值、局部/参数赋值右值或 `return` 表达式，且操作数须是直接调用 `async fn` 或 `yieldOnce(...)`；
- `defer` 不能放在 `async fn` 的条件或循环分支内。

### 配方 D：`E0251` 与 `E0411`（`@asm` 架构不匹配与汇编校验）

- **`E0251`**：目标架构错误——`@asm` 只接受 `"x64"` 或 `"arm64"`，并且交叉编译时会**硬拒绝**架构不匹配的块（不会静默跳过）。
- **`E0411`**：目标架构正确，但指令、寄存器名、操作数编码、局部标签或符号引用非法。先确认语法方言（`x64` 为 Intel 语法，`arm64` 为 A64 语法），再核对操作数位宽与符号可见性。

### 配方 E：`E0244`（重复 `delete`）与 `E0245`（`delete` 后使用）

```zynx
// expect-error: E0244
class Node {
    pub int v;
    pub Node(int v) { this.v = v; }
}

fn main() => int {
    *Node p = new Node(7);
    delete p;
    delete p;
    return 0;
}
```

```zynx
// expect-error: E0245
class Node {
    pub int v;
    pub Node(int v) { this.v = v; }
}

fn main() => int {
    *Node p = new Node(7);
    delete p;
    return p.v;
}
```

**排障思路**：`new`/`delete` 仅用于 `*Class` 指针。释放后立刻置 `p = null`，或优先改为栈上 RAII 对象、`Arena`、`Rc<T>`/`Arc<T>`，让编译器自动管理生命周期。

## 下一站

- 查看全部错误码与标准库矩阵 → [错误码（`E0001`–`E0416`）与 38 模块标准库矩阵](../reference/errors-and-stdlib.md)
- WASM 与 32 位诊断（`E0412`–`E0416`）→ [05 WASM 与 32 位目标实战](05-wasm-and-32bit.md)
- 掌握随机数与密码学安全边界 → [04 随机数与密码学任务配方](04-crypto-and-random-recipes.md)
