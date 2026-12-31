# `zx-example`（`0.1.0`）：进阶实战

> **前置**：已完成 [`zx-example` 基础教程](basics.md)（步骤 1–4）。

本页完成包外回归测试、`ZPX1` + `ZXA1` 头结构核对，并说明如何将单文件 `zx-example` 模板升级为多模块 `ZXA1` 包。

## 步骤 5：编写包外回归测试 `tests/zx-example/`

测试统一放在仓库根目录 `tests/zx-example/`（`expected.out` 使用 LF 行尾，脚本比对前也会将 `\r\n` 规范化为 `\n`）：

```zynx
// requires-pkg: zx-example
import "std/io/console";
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

## 深入原理：`ZPX1` + `ZXA1` 实测头信息

<details>
<summary>展开查看 <code>zx-example.zp</code>（2,064 B）的 <code>ZPX1</code> + <code>ZXA1</code> 实测头信息</summary>

`zynxc 0.6.0` 产物结构（整型均为小端 `u32`）：`ZPX1`（`abi = 1`、`target_id = 0`、`name = zx-example`、`comp_ver = zynxc-0.6.0`），`interface_sha256 = d862bb447d6abb69ce81c97a8ea47ccf7b8bf879c5b72d70c5b026e9624c5b30`，`src_len = 807` B（LF）；内嵌 `ZXA1` v1（`obj_len = 1144` B、`count = 3`，ASCII 字典序）：`CHECKSUMS`（`0o644`、`mtime = 0`、155 B）、`manifest.zm`（92 B）、`src/lib.zx`（807 B）；尾部 `payload_sha256 = 1f1c6db04e58422fc5d7b8d89180b224caee9e5446d82096ae0b4b88b8c9bf8d`。

</details>

## 从单文件升级到多模块 `ZXA1` 包

单文件包与多模块包共用完全相同的 `manifest.zm` 与打包流水线。将 `zx-example` 拆分为内部模块与公开入口时，按以下四点调整即可：

```text
packages/zx-demo/
├── manifest.zm       # 保持 kind = "lib" 与 exports = ["src/lib.zx"]
└── src/
    ├── core.zx       # 内部辅助逻辑（明确区分静态借用与堆所有权返回值）
    └── lib.zx        # 公开入口，使用 `import "./core" as core;`
tests/zx-demo/
├── main.zx           # 包外回归测试，不要放进 packages/zx-demo/
└── expected.out
```

1. **保持清单契约不变**：`name` 与目录名一致，`kind = "lib"`，`exports = ["src/lib.zx"]`。
2. **使用相对导入组织模块**：在 `src/lib.zx` 中通过 `import "./core" as core;` 引入同目录或子目录源码模块；`std/*` 仍为隐式依赖，不会被打包进 `.zp`。
3. **测试始终置于包目录之外**：入口解析顺序为 `exports[0]` → `src/lib.zx` → 字典序首个 `.zx`，避免包目录内出现字典序排在 `src/` 之前的测试文件。
4. **复用完全相同的校验与消费方式**：执行 `zynxc build --lib=zp` 预检、双次 `zxpkg pack --dir` 与 `zxtest --verify-binfmt`；`ZXA1` 会按 ASCII 字典序确定性归档所有纯源码文件，消费端 `zxpkg import` 与 `zynxc -L` 会直接解包或在内存中解析相对导入。

完整可运行的双模块 `ZXA1` 范例（`zx-hello-multi`）见 [离线 `.zp` 打包与使用指南](../guide.md) 第 2 节。

## 进阶与挑战练习

1. **进阶**：复制为 `packages/zx-demo/`（改 `name = "zx-demo"`），新增返回堆拼接字符串的 `pub fn greetLine(str name) => str` 并注明须 `str_free`，完成预检、双次打包与 `zxtest --verify-binfmt`。
2. **挑战**：拆分为 `src/core.zx` + `src/lib.zx` 双模块 `ZXA1` 包（`import "./core" as core;`），并用 `zxpkg import` 与 `zynxc -L` 同时跑通包外测试。

<details>
<summary>展开查看提示</summary>

- 练习 1：`name` 必须与目录名一致；不要混用静态与堆返回值，保证调用方可无条件 `str_free`。
- 练习 2：保持 `exports = ["src/lib.zx"]`，完整范例见 [离线 `.zp` 打包与使用指南](../guide.md) 第 2 节。

</details>

## API 速查与下一站

| 函数 | 签名 | 内存约定 |
| --- | --- | --- |
| `greeting` / `hello` / `helloTo` | `greeting() => str` · `hello() => void` · `helloTo(str name) => void` | 均为零堆分配；`greeting()` 静态借用，勿 `str_free` |

- **下一个官方包**：[`zx-crypto`（`0.1.0`）](../zx-crypto/index.md) · **多模块规范**：[离线 `.zp` 打包与使用指南](../guide.md) · **返回总览**：[官方包总览](../index.md)
