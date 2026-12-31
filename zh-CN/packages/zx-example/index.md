# `zx-example`（`0.1.0`）：简介与 API 总览

> **包元数据**：版本 `0.1.0` · 适用 **`Zynx >= 0.6.0`**（`v0.8.0-alpha.1` 已验证） · 形态：单文件 `.zp` · 隐式 `std/` 依赖：`std/io/console` · **前置**：已安装 `zynxc`、`zxpkg`、`zxtest` 及 `std/`

`zx-example` 是 [`Zynx-Projects/Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages) 中最精简的官方库包模板，用于从零走通纯源码 `.zp` 库包的编写、确定性打包、SHA-256 验签与消费闭环。

## 两种导入路径

| 路径 | 核心命令 | 适用场景与行为 |
| --- | --- | --- |
| **`zxpkg import`** | `zxpkg import <file.zp> --dir <app> --sha256 <hex>` | **推荐工程使用**：校验 SHA-256，原子解包至 `deps/zx-example/`，写入 `zynx.zm` 与 TOML `zynx.lock`（`lock_version = 2`） |
| **`zynxc -L`** | `zynxc build -L libs <main.zx> -o <app>` | **适合快速验证**：按 `<spec>.zp`（去掉 `-0.1.0` 后缀）直接在内存中加载，无需解包 |

## `manifest.zm` 骨架

```toml
# packages/zx-example/manifest.zm
name = "zx-example"
version = "0.1.0"
kind = "lib"
exports = ["src/lib.zx"]

[dependencies]
```

- `name` 必须与包目录名一致；`kind` 必须为 `"lib"`；`exports` 显式声明入口文件 `src/lib.zx`。
- `std/io/console` 为工具链隐式依赖，无需写入 `[dependencies]`，也不会被打包进 `.zp`。

## 公开 API 一览

| 函数 | 签名 | 返回值与所有权约定 |
| --- | --- | --- |
| `greeting` | `greeting() => str` | 返回静态借用字面量 `"Hello, Zynx!"`（零堆分配，**严禁调用 `str_free`**） |
| `hello` | `hello() => void` | 打印 `"Hello, Zynx!"` 并换行（零堆分配） |
| `helloTo` | `helloTo(str name) => void` | 打印 `"Hello, <name>!"`；`name.len == 0` 时回退打印 `greeting()`（零堆分配） |

## 阅读路线

| 页面 | 主题 | 你将完成什么 |
| --- | --- | --- |
| **[基础教程](basics.md)** | 步骤 1–4 与常见避坑 | 消费 `zx-example`、编写 `manifest.zm` 与 `src/lib.zx`、双次打包验证确定性与 `zxtest --verify-binfmt`、走通 `zxpkg import` 与 `zynxc -L`，排查 `E0200` 等常见错误 |
| **[进阶实战](advanced.md)** | 回归测试、格式拆解与多模块升级 | 编写包外回归测试 `tests/zx-example/`、查看 `ZPX1` + `ZXA1` 实测头信息、掌握从单文件升级为多模块 `ZXA1` 包的方法、完成进阶练习与 API 速查 |

- **开始动手**：[基础教程](basics.md) · **返回总览**：[官方包总览](../index.md)
