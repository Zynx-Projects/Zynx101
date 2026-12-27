# `zx-example`（`0.1.0`）：从零编写、打包、验签并消费你的第一个 `.zp` 包

> **包元数据**：版本 `0.1.0` · 适用 **`Zynx >= 0.6.0`（正式版）** · 形态：单文件 `.zp` · 隐式 `std/` 依赖：`std/console` · **前置**：已安装 `zynxc`、`zxpkg`、`zxtest` 及 `std/`

`zx-example` 是 [`Zynx-Projects/Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages) 中最精简的官方库包模板。下面通过五步走通完整闭环；导入有两条路径：**`zxpkg import`**（校验 SHA-256 并解包至 `deps/`，写入锁文件）与 **`zynxc -L`**（按 `<spec>.zp` 直接在内存中加载）。

## 步骤 1：先消费 `zx-example`

| 函数 | 返回值 | 所有权与行为 |
| --- | --- | --- |
| `greeting()` | `str` | 返回静态借用字面量 `"Hello, Zynx!"`（**严禁调用 `str_free`**） |
| `hello()` | `void` | 打印 `"Hello, Zynx!"` 并换行 |
| `helloTo(str name)` | `void` | 打印 `"Hello, <name>!"`；`name.len == 0` 时回退打印 `greeting()` |

> **内存警示**：`greeting()` 返回编译期静态字符串切片而非堆缓冲，调用 `str_free(greeting())` 会释放只读区地址并导致未定义行为或崩溃。

```zynx
// requires-pkg: zx-example
import "std/console";
import "zx-example" as zx_example;

fn main() => int {
    println(greeting());
    hello();
    helloTo("World");
    helloTo("");
    println(zx_example::greeting());
    return 0;
}
```

运行 `zynxc build -L libs demo/main.zx -o demo/app && ./demo/app`，预计输出：

```text
Hello, Zynx!
Hello, Zynx!
Hello, World!
Hello, Zynx!
Hello, Zynx!
```

**动手试一试**：把 `helloTo("World")` 改为 `zx_example::helloTo("Alice")`，观察无限定调用 `greeting()` 与别名限定调用 `zx_example::greeting()` 完全等价。

## 步骤 2：从零编写 `manifest.zm` 与 `src/lib.zx`

创建包目录（**测试文件不要放入此目录**）：`packages/zx-example/{manifest.zm, src/lib.zx}`。

```toml
# packages/zx-example/manifest.zm
name = "zx-example"
version = "0.1.0"
kind = "lib"
exports = ["src/lib.zx"]

[dependencies]
```

以下 `packages/zx-example/src/lib.zx` 与 `Zynx-Packages/packages/zx-example/src/lib.zx` 逐行一致：

```zynx
//! Example official Zynx library package (`zx-example`).
//! Provides minimal greeting helpers for verifying `.zp` packaging and import.

import "std/console";

/// Returns the default greeting message.
///
/// # Returns
/// - A borrowed static string literal (`"Hello, Zynx!"`); callers must not free it.
pub fn greeting() => str {
    return "Hello, Zynx!";
}

/// Prints `"Hello, Zynx!"` followed by a newline to stdout.
pub fn hello() => void {
    println(greeting());
}

/// Prints a greeting addressed to `name` followed by a newline to stdout.
///
/// # Parameters
/// - `name`: recipient name; falls back to `"Zynx"` when empty.
pub fn helloTo(str name) => void {
    if name.len == 0 {
        println(greeting());
        return;
    }
    print("Hello, ");
    print(name);
    println("!");
}
```

`helloTo` 通过三次 `print`/`println` 输出实现零堆分配（无需 `str_free`）；`std/console` 为工具链隐式依赖，不会被打包进 `.zp`。

## 步骤 3：编译预检、打包、验签并验证确定性

`zxpkg pack --dir` 不调用编译器，先执行 `zynxc build --lib=zp` 预检，再双次打包比对 SHA-256 并运行 `zxtest --verify-binfmt`：

```powershell
# PowerShell（Bash 下将 Remove-Item 换为 rm -f，Get-FileHash 换为 sha256sum）
zynxc build --lib=zp --std-dir <std> packages/zx-example/src/lib.zx -o check.zp; Remove-Item check.zp
zxpkg pack --dir packages/zx-example -o dist/zx-example-0.1.0.zp --zynxc zynxc --std-dir <std>
zxpkg pack --dir packages/zx-example -o dist/zx-example-repro.zp --zynxc zynxc --std-dir <std>
zxtest --verify-binfmt dist/zx-example-0.1.0.zp
(Get-FileHash dist/zx-example-0.1.0.zp -Algorithm SHA256).Hash.ToLowerInvariant()
(Get-FileHash dist/zx-example-repro.zp -Algorithm SHA256).Hash.ToLowerInvariant()
```

使用 `zynxc 0.6.0` 的实测输出（两次 SHA-256 逐字节一致）：

```text
zxpkg: packed dist/zx-example-0.1.0.zp (checksum eb27020812a823e9cca58deddf58816ae7bca1b7464806f1664b103acd851f9e)
zxpkg: packed dist/zx-example-repro.zp (checksum eb27020812a823e9cca58deddf58816ae7bca1b7464806f1664b103acd851f9e)
PASS zp 2064 B  dist/zx-example-0.1.0.zp
```

## 步骤 4：分别用两种方式消费产物

**方式 A：`zxpkg import --sha256`（推荐工程锁依赖）**

```text
zxpkg import dist/zx-example-0.1.0.zp --dir my_app --sha256 eb27020812a823e9cca58deddf58816ae7bca1b7464806f1664b103acd851f9e
zxpkg verify --dir my_app
zxpkg list --dir my_app
```

输出（同时生成 `deps/zx-example/{CHECKSUMS,manifest.zm,src/lib.zx}`、`zynx.zm` 与 TOML `zynx.lock` `lock_version = 2`）：

```text
zxpkg: imported zx-example 0.1.0 -> deps/zx-example (sha256 eb27020812a823e9cca58deddf58816ae7bca1b7464806f1664b103acd851f9e)
zxpkg: verified 1 package(s) in my_app/zynx.lock
zx-example 0.1.0 local deps/zx-example ok
```

传入不匹配的 `--sha256` 会被立即拒绝：`zxpkg: import rejected: SHA-256 mismatch against --sha256`。

**方式 B：`zynxc -L` 直接内存加载**（去掉版本后缀，复制/重命名为 `libs/zx-example.zp`）：

```text
cp dist/zx-example-0.1.0.zp libs/zx-example.zp
zynxc build --std-dir <std> -L libs my_app/src/main.zx -o my_app/app
```

## 步骤 5：编写包外回归测试 `tests/zx-example/`

测试统一放在仓库根目录 `tests/zx-example/`（`expected.out` 使用 LF 行尾，脚本比对前也会将 `\r\n` 规范化为 `\n`）：

```zynx
// requires-pkg: zx-example
import "std/console";
import "zx-example" as zx_example;

fn main() => int {
    println(greeting());
    hello();
    helloTo("World");
    return 0;
}
```

```text
# tests/zx-example/expected.out
Hello, Zynx!
Hello, Zynx!
Hello, World!
```

## 6. 常见错误与避坑清单

不写 `as` 别名时虽可无限定调用 `greeting()`，但限定写法 `zx-example::greeting()` 会把 `-` 解析为减号并触发 `E0200` / `E0211`（修复：改为 `import "zx-example" as zx_example;` 并写 `zx_example::greeting()`）：

```zynx
// requires-pkg: zx-example
// expect-error: E0200
import "std/console";
import "zx-example";

fn main() => int {
    println(zx-example::greeting());
    return 0;
}
```

| 常见坑 | 后果 | 正确做法 |
| --- | --- | --- |
| 包目录内放字典序排在 `src/` 之前的测试 `.zx` | 入口回退选中测试文件，测试被打包进 `.zp` | 测试统一放到仓库根目录 `tests/zx-example/main.zx` |
| 对 `greeting()` 调用 `str_free` | 释放静态字面量，导致未定义行为或崩溃 | 仅释放堆所有权字符串；静态借用 `str` 绝不释放 |
| `manifest.zm` 中 `exports` 写错或 `kind != "lib"` | `scripts/build.*` 校验失败 | 保持 `kind = "lib"` 且 `exports = ["src/lib.zx"]` 真实存在 |
| 保留 `-0.1.0` 后缀直接跑 `zynxc -L libs` | 找不到 `libs/zx-example.zp` | 重命名为 `libs/<spec>.zp`（工程内优先用 `zxpkg import`） |

## 7. 深入原理

<details>
<summary>展开查看 <code>zx-example.zp</code>（2,064 B）的 <code>ZPX1</code> + <code>ZXA1</code> 实测头信息</summary>

`zynxc 0.6.0` 产物结构（整型均为小端 `u32`）：`ZPX1`（`abi = 1`、`target_id = 0`、`name = zx-example`、`comp_ver = zynxc-0.6.0`），`interface_sha256 = d862bb447d6abb69ce81c97a8ea47ccf7b8bf879c5b72d70c5b026e9624c5b30`，`src_len = 807` B（LF）；内嵌 `ZXA1` v1（`obj_len = 1144` B、`count = 3`，ASCII 字典序）：`CHECKSUMS`（`0o644`、`mtime = 0`、155 B）、`manifest.zm`（92 B）、`src/lib.zx`（807 B）；尾部 `payload_sha256 = 1f1c6db04e58422fc5d7b8d89180b224caee9e5446d82096ae0b4b88b8c9bf8d`。

</details>

## 8. 分级练习

1. **入门**：在步骤 5 的测试中追加 `helloTo("")` 并更新 `expected.out`，确认多出一行 `Hello, Zynx!`。
2. **进阶**：复制为 `packages/zx-demo/`（改 `name = "zx-demo"`），新增返回堆拼接字符串的 `pub fn greetLine(str name) => str` 并注明须 `str_free`，完成预检、双次打包与 `zxtest --verify-binfmt`。
3. **挑战**：拆分为 `src/core.zx` + `src/lib.zx` 双模块 `ZXA1` 包（`import "./core" as core;`），并用 `zxpkg import` 与 `zynxc -L` 同时跑通包外测试。

<details>
<summary>展开查看提示</summary>

- 练习 1：`helloTo("")` 命中 `name.len == 0` 分支，输出 `greeting()`。
- 练习 2：`name` 必须与目录名一致；不要混用静态与堆返回值，保证调用方可无条件 `str_free`。
- 练习 3：保持 `exports = ["src/lib.zx"]`，完整范例见 [离线 `.zp` 打包与使用指南](guide.md) 第 2 节。

</details>

## API 速查与下一站

| 函数 | 签名 | 内存约定 |
| --- | --- | --- |
| `greeting` / `hello` / `helloTo` | `greeting() => str` · `hello() => void` · `helloTo(str name) => void` | 均为零堆分配；`greeting()` 静态借用，勿 `str_free` |

- **下一个官方包**：[`zx-crypto`（`0.1.0`）](zx-crypto.md) · **多模块规范**：[离线 `.zp` 打包与使用指南](guide.md)
