# 官方包总览（Zynx-Packages）

> **一句话定位**：面向 **`Zynx >= 0.6.0` 正式版** 的 5 个官方确定性 `.zp` 库包，覆盖密码学、复数/矩阵、HTTP/1.1、跨平台通用 UI 与模板示例。 · **标准库基线**：`std/` = **29 个 `.zx` 模块 / 8,022 行** · **全局版本**：`V0.1.0`

Zynx 保持核心标准库精简（29 个 `.zx` 模块 / 8,022 行），将密码学、稠密线性代数、HTTP/1.1 与跨平台 UI 拆分为独立官方包，统一维护在 [`Zynx-Projects/Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages)，并通过随包分发的 `zxpkg` 打包为确定性、跨平台、仅含纯源码的 `.zp`（`ZPX1` + `ZXA1`）库包。

## 1. 选型决策：核心 `std/` 还是官方 `.zp` 包？

当你开启新项目时，先判断所需能力属于核心运行时原语还是可按需引入的领域库：

```mermaid
flowchart TD
    Start["需要哪类能力？"] --> Q1{"密码学哈希 / HMAC / KDF / AEAD？"}
    Q1 -- "是" --> Crypto["zx-crypto (0.1.0)"]
    Q1 -- "只要 OS 熵或伪随机数" --> StdRand["std/math/entropy 与 std/math/rand"]
    Q1 -- "否" --> Q2{"复数或稠密矩阵 / 线性代数？"}
    Q2 -- "是" --> Matrix["zx-matrix (0.2.0)"]
    Q2 -- "只要标量数学函数" --> StdMath["std/math/math"]
    Q2 -- "否" --> Q3{"HTTP/1.1 编解码 / 客户端 / 服务端？"}
    Q3 -- "是" --> Http["zx-http (0.1.0)"]
    Q3 -- "只要原始 TCP/UDP 套接字" --> StdNet["std/net/net"]
    Q3 -- "否" --> Q4{"桌面 GUI 窗口 / 控件 / 画布？"}
    Q4 -- "是" --> Ui["zx-ui + zx-ui-advanced (0.1.0)"]
    Q4 -- "只要终端命令行输出" --> StdCon["std/io/console"]
    Q4 -- "学习 .zp 打包与导入验证" --> Example["zx-example (0.1.0)"]
```

| 需求领域 | 核心 `std/` 提供的能力 | 官方 `.zp` 包扩展的能力 |
| --- | --- | --- |
| 数学与数值 | `std/math/math`：标量函数、常量与基础浮点辅助 | `zx-matrix`：`Complex` 与 IEEE-754 `f64` 稠密 RAII `Matrix`、分解与求解 |
| 网络与协议 | `std/net/net`：阻塞式 TCP/UDP 套接字与原语 | `zx-http`：HTTP/1.1 编解码、`chunked`、防走私校验、客户端与单线程服务端 |
| 随机与安全 | `std/math/entropy` / `std/math/rand`：OS 熵源与非密码学 PRNG | `zx-crypto`：SHA-256/512、HMAC、HKDF、PBKDF2、ChaCha20-Poly1305、严格编解码 |
| 交互界面 | `std/io/console`：标准输入输出与统一 `printf` | `zx-ui` / `zx-ui-advanced`：保留/即时双模 UI、Flex 布局、`ARGB8888` 光栅器与原生后端 |

## 2. 全部 5 个官方包一览

| 包名 | 版本 | 定位与核心能力 | 隐式 `std/` 依赖 | 形态 | 文档入口 |
| --- | :---: | --- | --- | --- | --- |
| `zx-example` | `0.1.0` | 最小 `.zp` 打包与导入验证模板（`greeting` / `hello` / `helloTo`） | `std/io/console` | 单文件 | [简介](zx-example/index.md) · [基础](zx-example/basics.md) · [进阶](zx-example/advanced.md) |
| `zx-crypto` | `0.1.0` | SHA-256/512、HMAC、HKDF、PBKDF2、ChaCha20-Poly1305 AEAD、严格 Hex/Base64/Base64URL、CSPRNG、常量时间比较/清零 | `std/math/entropy`, `std/core/mem`, `std/core/result`, `std/sync/sync` | 单文件 | [简介](zx-crypto/index.md) · [基础](zx-crypto/basics.md) · [进阶](zx-crypto/advanced.md) |
| `zx-matrix` | `0.2.0` | `Complex` 与 IEEE-754 `f64` 稠密 RAII `Matrix`（工厂、广播、归约、范数、`det`/`solveInto`/`invInto`/`luInto`/`qrInto`/`cholInto`） | `std/math/math`, `std/core/mem`, `std/core/result` | 单文件 | [简介](zx-matrix/index.md) · [基础](zx-matrix/basics.md) · [进阶](zx-matrix/advanced.md) |
| `zx-http` | `0.1.0` | 明文 HTTP/1.1 编解码（含 `chunked`）、防 CRLF/走私守卫、`HttpHeaders`、IPv4 阻塞客户端与单线程 `HttpServer` | `std/core/mem`, `std/net/net`, `std/core/result` | 单文件 | [简介](zx-http/index.md) · [基础](zx-http/basics.md) · [进阶](zx-http/advanced.md) |
| `zx-ui` | `0.1.0` | 跨平台通用 UI：保留模式 `UiContext` + 即时模式 `ImContext`、`UiApp`、Flex 布局、`DisplayList`、`ARGB8888` 软件光栅器、5×7 ASCII 字体、Win32 / Wayland+X11 / AppKit 后端 | `std/sys/ffi`, `std/math/math`, `std/core/mem`, `std/sys/os`, `std/core/result` | 多模块 `ZXA1` | [简介](zx-ui/index.md) · [基础](zx-ui/basics.md) · [进阶](zx-ui/advanced.md) |

> **说明**：所有官方包均统一采用 **「简介与 API / 基础教程 / 进阶实战」** 三页结构。`zx-crypto` 为纯 Zynx 参考实现（尚未经独立第三方安全审计）；`zx-http` 仅支持明文 IPv4（不含 TLS/DNS）；`zx-ui` 已在 Windows 完成弹窗实测，Linux/macOS 后端待实机验证。

## 3. 三分钟上手任意官方包

以下以最小的 `zx-example`（`0.1.0`）为例，完整走通“获取 → 导入校验 → 编译运行”。

### 步骤 1：获取 `.zp` 与 `SHA256SUMS`

从 [`Zynx-Projects/Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages) Releases 下载 `<name>-<version>.zp` 与 `SHA256SUMS`（或参考 `index.json`），也可以在本地仓库直接构建：

```powershell
# PowerShell（在 Zynx-Packages 仓库根目录）
pwsh -NoProfile -File scripts/build.ps1 -Package zx-example
Get-FileHash dist/zx-example-0.1.0.zp -Algorithm SHA256
```

```bash
# Bash（Linux / macOS）
bash scripts/build.sh --package zx-example
sha256sum dist/zx-example-0.1.0.zp
```

> `ZPX1` 头会记录打包时的编译器版本 `comp_ver`。若你在本地使用不同小版本的 `zxpkg` 重新打包，外层 SHA-256 会与发布包不同；请始终传入与该 `.zp` 文件**实际匹配**的 64 位十六进制 SHA-256。

### 步骤 2：二选一引入到你的项目

**方式 A：`zxpkg import` 校验解包导入（推荐工程使用）**

```text
zxpkg import dist/zx-example-0.1.0.zp --dir my_app --sha256 <64位十六进制SHA-256>
zxpkg verify --dir my_app
zxpkg list --dir my_app
```

执行后，`zxpkg` 会原子解包至 `my_app/deps/zx-example/`，写入 `my_app/zynx.zm` 与 TOML 格式的 `my_app/zynx.lock`（`lock_version = 2`），终端输出：

```text
zxpkg: imported zx-example 0.1.0 -> deps/zx-example (sha256 <hash>)
zxpkg: verified 1 package(s) in my_app/zynx.lock
zx-example 0.1.0 local deps/zx-example ok
```

**方式 B：`zynxc -L` 直接内存加载（适合快速验证）**

编译器按 **`<spec>.zp`** 命名查找，因此需要去掉版本后缀——把 `zx-example-0.1.0.zp` 复制或重命名为 `libs/zx-example.zp`。无论是单文件包还是多模块 `ZXA1` 包（如 `zx-ui`），`zynxc` 都会在内存中直接解析相对导入，无需手动解包：

```text
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

### 步骤 3：编写并运行你的第一个消费程序

包名含 `-` 时请使用 `as` 指定合法别名（如 `zx_example`），再用 `zx_example::` 限定调用。保存为 `my_app/src/main.zx`：

```zynx
// requires-pkg: zx-example
import "std/io/console";
import "zx-example" as zx_example;

fn main() => int {
    println(zx_example::greeting());
    zx_example::hello();
    zx_example::helloTo("Zynx");
    return 0;
}
```

编译运行：

```text
zynxc build -L libs my_app/src/main.zx -o my_app/app
./my_app/app
```

预计输出：

```text
Hello, Zynx!
Hello, Zynx!
Hello, Zynx!
```

**动手试一试**：把 `zx_example::helloTo("Zynx")` 改为 `zx_example::helloTo("Package")`，或尝试去掉 `zx_example::` 前缀改为无限定调用 `greeting()`，观察在无重名冲突时编译器如何解析。

## 4. 推荐学习顺序与跨包组合思路

按概念递进顺序学习，每一站只在前一站基础上新增一类工程模式：

1. [`zx-example`](zx-example/index.md)（[基础](zx-example/basics.md) · [进阶](zx-example/advanced.md)）— 掌握 `.zp` 打包、双校验、`zxpkg` 导入、回归测试与多模块演进。
2. [`zx-crypto`](zx-crypto/index.md)（[基础](zx-crypto/basics.md) · [进阶](zx-crypto/advanced.md)）— 学会哈希/编码/HMAC、`Result<T, CryptoError>`、KDF 链与 AEAD 信封加密。
3. [`zx-matrix`](zx-matrix/index.md)（[基础](zx-matrix/basics.md) · [进阶](zx-matrix/advanced.md)）— 掌握 `Complex`、矩阵工厂、广播归约、LU/QR/Cholesky 分解与最小二乘拟合。
4. [`zx-http`](zx-http/index.md)（[基础](zx-http/basics.md) · [进阶](zx-http/advanced.md)）— 掌握 HTTP/1.1 严格编解码、防 CRLF/走私与多线程回环微型 REST API。
5. [`zx-ui`](zx-ui/index.md)（[基础](zx-ui/basics.md) · [进阶](zx-ui/advanced.md)）— 掌握 12 模块 `ZXA1` 保留/即时双模 UI、自定义画布与三端原生后端。

### 跨包架构灵感

| 组合方案 | 分工方式 | 关键实践点 |
| --- | --- | --- |
| **Webhook HMAC 验签服务**（`zx-http` + `zx-crypto`） | `zx-http` 解析 HTTP/1.1 请求与 `X-Signature-256` 头；`zx-crypto` 对原始请求体计算 `hmacSha256Hex` 并用 `ctEqual` 比对 | 先做请求头防 CRLF 与长度限制，验签返回后及时 `str_free` 堆字符串；用 `127.0.0.1` 回环测试正常与篡改载荷 |
| **波形 / 热力图桌面工具**（`zx-matrix` + `zx-ui` / `zx-ui-advanced`） | `zx-matrix` 执行矩阵采样、归一化与变换；`zx-ui-advanced` 将数值映射为 `ARGB8888` 像素画布并配即时模式滑块 | 数据缓冲与 UI 渲染分离：计算层仅产出只读切片，控件回调只更新参数索引，避免逐帧重复分配矩阵 |

## 5. 全局版本规则（`V<MAJOR>.<MINOR>.<PATCH>`）

各官方包保留各自独立的 SemVer 版本号；`Zynx-Packages` 仓库整体兼容性与发布 Git tag 使用根目录 `VERSION`（当前 **`V0.1.0`**）的大写 `V` 前缀格式：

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

## 6. 从 `v0.5.0` 迁出项与下一站

原 `v0.5.0` 标准库拆出的密码学（原 `std/crypto.zx`）、复数与矩阵（原 `std/math/math.zx`）以及 HTTP 解析辅助（原 `std/net/net.zx`）已全部迁入上述官方包；完整对照表与替换代码见 [从 `v0.5.0` 迁移至 `v0.6.0`](../reference/v05-to-v06-migration.md)。

- **第一动手站**：从零编写、打包并回归测试你的第一个包 → [`zx-example` 完整教程](zx-example/index.md)
- **容器与多模块规范**：`ZPX1` + `ZXA1` 格式与 `zx-hello-multi` 实战 → [离线 `.zp` 打包与使用指南](guide.md)
