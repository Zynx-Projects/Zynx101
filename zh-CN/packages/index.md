# 官方包总览（Zynx-Packages）

> **一句话定位**：面向 **`Zynx >= 0.6.0` 正式版** 的 5 个官方确定性 `.zp` 库包，覆盖密码学、复数/矩阵、HTTP/1.1、跨平台通用 UI 与模板示例。 · **标准库基线**：`std/` = **29 个 `.zx` 模块 / 8,022 行**

Zynx 保持核心标准库精简（仅 29 个 `.zx` 模块 / 8,022 行），将密码学、稠密线性代数、HTTP/1.1 与跨平台 UI 拆分为独立官方包，统一在 [`Zynx-Projects/Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages) 仓库维护并通过 `zxpkg` 打包为确定性跨平台 `.zp`（`ZPX1` + `ZXA1`）产物。

## 1. 全部 5 个官方包

| 包名 | 包版本 | 定位与核心能力 | 隐式 `std/` 依赖 | 形态 |
| --- | :---: | --- | --- | --- |
| [`zx-crypto`](zx-crypto.md) | `0.1.0` | SHA-256/512、HMAC、HKDF、PBKDF2、ChaCha20-Poly1305 AEAD、严格 Hex/Base64/Base64URL、CSPRNG、常量时间比较/清零（未经独立第三方审计） | `std/entropy`, `std/mem`, `std/result`, `std/sync` | 单文件 |
| [`zx-matrix`](zx-matrix.md) | `0.2.0` | `Complex` 与 IEEE-754 `f64` 稠密 RAII `Matrix`（工厂、广播、归约、范数、`det`/`solveInto`/`invInto`/`luInto`/`qrInto`/`cholInto`） | `std/math`, `std/mem`, `std/result` | 单文件 |
| [`zx-http`](zx-http.md) | `0.1.0` | 明文 HTTP/1.1 编解码（含 `chunked`）、防 CRLF/走私守卫、`HttpHeaders`、IPv4 阻塞客户端与单线程 `HttpServer` | `std/mem`, `std/net`, `std/result` | 单文件 |
| [`zx-ui`](zx-ui.md) | `0.1.0` | 跨平台通用 UI 库：保留模式 `UiContext` + 即时模式 `ImContext`、`UiApp`、Flex 布局、`DisplayList`、纯 Zynx `ARGB8888` 光栅器、5×7 ASCII 字体图集、Win32 / Wayland+X11 / AppKit 后端 | `std/ffi`, `std/math`, `std/mem`, `std/os`, `std/result` | 多模块 `ZXA1` |
| [`zx-example`](zx-example.md) | `0.1.0` | 最小 `.zp` 打包与导入验证模板（`greeting` / `hello` / `helloTo`） | `std/console` | 单文件 |

## 2. 快速导入与加载

从 Release 或本地构建目录获取 `<name>-<version>.zp` 与 `SHA256SUMS`（或 `index.json`）后，有两种使用方式：

### 方式一：`zxpkg import` 校验导入（推荐）

```text
zxpkg import zx-example-0.1.0.zp --dir my_app --sha256 <64位十六进制SHA-256>
zxpkg verify --dir my_app
zxpkg list --dir my_app
```

### 方式二：`zynxc -L` 直接内存加载

编译器按 `<spec>.zp` 查找文件（因此需去掉版本后缀，如重命名为 `zx-ui.zp`），多模块 `ZXA1` 包会在内存中直接解析，无需手动解包：

```text
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

包名包含 `-` 时，导入语句使用别名：

```zynx
// no-compile: 需先导入对应官方 .zp 包
import "zx-example" as zx_example;
```

## 3. 全局版本规则（`V<MAJOR>.<MINOR>.<PATCH>`）

各官方包保留各自独立的 SemVer 版本号；`Zynx-Packages` 仓库整体兼容性与发布 Git tag 使用根目录 `VERSION`（当前 `V0.1.0`）的大写 `V` 前缀格式：

- **`MAJOR`**：兼容的 Zynx 主版本号（`Zynx v0.x.y` → `0`，`Zynx v1.x.y` → `1`）。
- **`MINOR`**：工具包发生**破坏性更新**时 `+1`，**不随 `MAJOR` 单独升级而重置**。
- **`PATCH`**：常规更新时 `+1`，**仅在 `MINOR` 递增时归零**。

| 变更场景 | 演进示例 | 是否合法 |
| --- | --- | :---: |
| 常规包更新 | `V0.0.0` → `V0.0.1` | 合法 |
| 破坏性包更新 | `V0.0.5` → `V0.1.0` | 合法 |
| 仅升级兼容 Zynx 主版本 | `V0.1.3` → `V1.1.3` | 合法 |
| 升级 Zynx 主版本 + 破坏性更新 | `V0.1.3` → `V1.2.0` | 合法 |
| 升级 Zynx 主版本时重置 `MINOR` | `V0.1.3` → `V1.0.0` | 非法 |
| `MINOR` 递增时 `PATCH` 未归零 | `V0.1.3` → `V0.2.1` | 非法 |
| 小写 `v` / 预发布后缀 / 前导零 | `v0.0.0` / `V0.0.0-rc.1` / `V0.01.0` | 非法 |

## 4. 从 `v0.5.0` 迁出项

原 `v0.5.0` 标准库中拆分的密码学、矩阵与 HTTP 解析辅助已全部由上方官方包承接；完整对照表与替换代码见 [从 `v0.5.0` 迁移至 `v0.6.0`](../reference/v05-to-v06-migration.md)。

## 下一站

- 了解 `ZPX1` + `ZXA1` 打包、验签与 `manifest.zm` 约定 → [离线 `.zp` 打包与使用指南](guide.md)
- 按需直达具体包文档：[`zx-crypto`](zx-crypto.md) · [`zx-matrix`](zx-matrix.md) · [`zx-http`](zx-http.md) · [`zx-ui`](zx-ui.md) · [`zx-example`](zx-example.md)
