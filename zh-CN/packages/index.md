# 官方包总览（Zynx-Packages）

面向 **`Zynx >= 0.6.0`**（并在 **`v0.7.0`** 跑通校验）的 **8 个官方确定性 `.zp` 库包**，覆盖核心原语、大整数、DNS、密码学、复数/矩阵、HTTP/1.1、跨平台通用 UI 与模板示例。 · **标准库基线**：`std/` = **38 个 `.zx` 模块 / 13,827 行**（含 `.zm` 共 49 个文件） · **全局版本**：`V0.1.1`

Zynx 保持核心标准库精简（38 个 `.zx` 模块 / 13,827 行），将通用位/字节原语、任意精度大整数、DNS 解析、密码学、稠密线性代数、HTTP/1.1 与跨平台 UI 拆分为独立官方包，统一维护在 [`Zynx-Projects/Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages)，并通过随包分发的 `zxpkg` 打包为 8 节 `ZPX1` 预编译 `.zp` 库包（`ZXB1` + `ZXI1` + `ZHF1` + `ZXC1` + `ZPE1`，可选 `--with-source` 嵌入 `ZXA1` 源码）。

> **升级提示（`v0.7.x`）**：早期 `v0.6.0` `.zp` 归档缺少 `ZPE1` 尾部节，会被 `zynxc 0.7.x` 拒绝并报 `E0108`。升级工具链后请用新版 `zxpkg pack --dir <pkg> -o <out.zp>` 重新打包。`v0.7.1` 新增的可选 `ZXD1` 依赖节向后兼容 `v0.7.0` 归档；用新版 `zxpkg pack` 重打包后即可参与 `zxpkg deps` 依赖完整性分析。

## 1. 选型决策与包依赖图

```mermaid
flowchart TD
    Core["zx-core (0.1.0)\n位运算 / 端序 / 常量时间 / ByteBuf"]
    BigInt["zx-bigint (0.1.0)\n任意精度大整数 / 素性 / 模幂"]
    Dns["zx-dns (0.1.1)\nRFC 1035 DNS / hosts / TCP 回退"]
    Crypto["zx-crypto (0.1.1)\nSHA / HMAC / KDF / ChaCha20-Poly1305"]
    Matrix["zx-matrix (0.2.1)\nComplex / 稠密 Matrix / 分解求解"]
    Http["zx-http (0.2.1)\nHTTP/1.1 编解码 / 客户端 / 服务端"]
    Ui["zx-ui (0.1.1)\n12 模块保留/即时双模 UI"]
    Ex["zx-example (0.1.0)\n最小 .zp 打包模板"]

    Core --> Dns
    Core --> Crypto
    Core --> Ui
    Core --> Http
    Dns --> Http
```

| 需求领域 | 核心 `std/` 提供的能力 | 官方 `.zp` 包扩展的能力 |
| --- | --- | --- |
| 基础字节与位操作 | `std/core/mem`：内存分配/拷贝与基础切片 | `zx-core`：无符号 32/64 位位移/旋转、端序编解码、`ctEqualRaw`/`ctZeroRaw`、零分配整转串、溢出安全 `ByteBuf` |
| 大整数与数论 | `std/math/math`：64 位 `checked*`/`divCeil`/`divFloor` 与 FDLIBM 标量数学 | `zx-bigint`：radix-`2^30` 任意精度有符号 `BigInt`、Karatsuba、Algorithm D、Montgomery/Barrett、BPSW 素性测试 |
| 数学与线性代数 | `std/math/math`：标量函数、常量与浮点辅助 | `zx-matrix`：`Complex` 与 IEEE-754 `f64` 稠密 RAII `Matrix`、分解与求解 |
| 网络与域名解析 | `std/net/net`：阻塞式 TCP/UDP 套接字与原语 | `zx-dns`：RFC 1035 编解码、压缩指针安全防御、hosts/resolv、UDP→TCP 回退；`zx-http`：HTTP/1.1 编解码、客户端与服务端 |
| 随机与安全 | `std/math/entropy` / `std/math/rand`：OS 熵源与非密码学 PRNG | `zx-crypto`：SHA-256/512、HMAC、HKDF、PBKDF2、ChaCha20-Poly1305、严格编解码 |
| 交互界面 | `std/io/console`：标准输入输出与统一 `printf` | `zx-ui`：保留/即时双模 UI、Flex 布局、`ARGB8888` 光栅器与原生后端 |

## 2. 全部 8 个官方包一览

| 包名 | 版本 | 官方包依赖 | 定位与核心能力 | 形态 | 文档入口 |
| --- | :---: | --- | --- | --- | --- |
| `zx-core` | `0.1.0` | 无 | 无符号 32/64 位运算、端序编解码、`ctEqualRaw`/`ctZeroRaw`、`rangesOverlap`、ASCII/Hex、`formatIntInto`、`ByteBuf` | 单文件 | [简介](zx-core/index.md) · [基础](zx-core/basics.md) · [进阶](zx-core/advanced.md) |
| `zx-bigint` | `0.1.0` | 无 | radix-`2^30` `BigInt`、Karatsuba 乘法、Algorithm D 除法、RFC 8017 OS2IP/I2OSP、Montgomery/Barrett 模幂、BPSW/Miller-Rabin 素性测试 | 单文件 | [简介](zx-bigint/index.md) · [基础](zx-bigint/basics.md) · [进阶](zx-bigint/advanced.md) |
| `zx-dns` | `0.1.1` | `zx-core` | RFC 1035 DNS 编解码、RFC 5452 校验、防压缩指针死循环、hosts/resolv 解析、UDP 查询与 `TC=1` 自动 TCP 回退 | 单文件 | [简介](zx-dns/index.md) · [基础](zx-dns/basics.md) · [进阶](zx-dns/advanced.md) |
| `zx-crypto` | `0.1.1` | `zx-core` | SHA-256/512、HMAC、HKDF、PBKDF2、ChaCha20-Poly1305 AEAD、严格 Hex/Base64/Base64URL、CSPRNG、常量时间比较/清零 | 单文件 | [简介](zx-crypto/index.md) · [基础](zx-crypto/basics.md) · [进阶](zx-crypto/advanced.md) |
| `zx-matrix` | `0.2.1` | 无 | `Complex` 与 IEEE-754 `f64` 稠密 RAII `Matrix`（工厂、广播、归约、范数、`det`/`solveInto`/`invInto`/`luInto`/`qrInto`/`cholInto`） | 单文件 | [简介](zx-matrix/index.md) · [基础](zx-matrix/basics.md) · [进阶](zx-matrix/advanced.md) |
| `zx-http` | `0.2.1` | `zx-core`, `zx-dns` | 明文 HTTP/1.1 编解码（含 `chunked`）、防 CRLF/走私守卫、`HttpHeaders`、IPv4 阻塞客户端与单线程 `HttpServer` | 单文件 | [简介](zx-http/index.md) · [基础](zx-http/basics.md) · [进阶](zx-http/advanced.md) |
| `zx-ui` | `0.1.1` | `zx-core` | 跨平台通用 UI：保留模式 `UiContext` + 即时模式 `ImContext`、`UiApp`、Flex 布局、`DisplayList`、`ARGB8888` 光栅器、Win32/Wayland+X11/AppKit 后端 | 多模块 `ZXA1` | [简介](zx-ui/index.md) · [基础](zx-ui/basics.md) · [进阶](zx-ui/advanced.md) |
| `zx-example` | `0.1.0` | 无 | 最小 `.zp` 打包与导入验证模板（`greeting` / `hello` / `helloTo`） | 单文件 | [简介](zx-example/index.md) · [基础](zx-example/basics.md) · [进阶](zx-example/advanced.md) |

> **说明**：所有官方包均统一采用 **「简介与 API / 基础教程 / 进阶实战」** 三页结构。`zx-crypto` 与 `zx-bigint` 为纯 Zynx 参考实现（尚未经独立第三方安全审计）；`zx-http` 仅支持明文 IPv4（不含 TLS，但已依赖 `zx-dns` 支持域名解析）；`zx-ui` 已在 Windows 完成弹窗实测，Linux/macOS 后端待实机验证。

## 3. 三分钟上手任意官方包

以下以最小的 `zx-example`（`0.1.0`）为例，完整走通“获取 → 安装校验 → 编译运行”。

### 步骤 1：获取 `.zp` 与 `SHA256SUMS`

从 [`Zynx-Projects/Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages) Releases 下载 `<name>-<version>.zp` 与 `SHA256SUMS`，也可以在本地使用最新版 `zxpkg` 重新构建（`v0.7.x` 必需）：

```powershell
# PowerShell（确保新版 zynxc.exe 位于 PATH）
zxpkg pack --dir packages/zx-example -o dist/zx-example-0.1.0.zp --zynxc zynxc --std-dir <std>
Get-FileHash dist/zx-example-0.1.0.zp -Algorithm SHA256
```

```bash
# Bash（Linux / macOS）
zxpkg pack --dir packages/zx-example -o dist/zx-example-0.1.0.zp --zynxc zynxc --std-dir <std>
sha256sum dist/zx-example-0.1.0.zp
```

> 使用 `zx-dns`、`zx-crypto`、`zx-ui` 时须同时安装/提供 `zx-core.zp`；使用 `zx-http` 时须同时提供 `zx-core.zp` 与 `zx-dns.zp`。

### 步骤 2：二选一引入到你的项目

**方式 A：`zxpkg install`（支持 Project / User / Global 三作用域）**

```text
zxpkg install dist/zx-example-0.1.0.zp --project --dir my_app --sha256 <64位十六进制SHA-256>
zxpkg verify --all --dir my_app
zxpkg list --all --dir my_app
```

（旧别名 `zxpkg import` 仍然保留。）安装后可通过 `zxpkg inspect <file.zp>` 检查 `ZPX1` 元数据与 `ZXI1` 接口，或用 `zxpkg repair <damaged.zp> -o <out.zp>` 借助 `RS-GF256` 纠错恢复损坏归档。

**方式 B：`zynxc -L` 直接加载（适合快速验证）**

编译器按 **`<spec>.zp`** 命名查找，因此需要去掉版本后缀（如 `libs/zx-example.zp`）：

```text
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

### 步骤 3：编写并运行你的第一个消费程序

包名含 `-` 时请使用 `as` 指定合法别名（如 `zx_example`），再用 `zx_example::` 限定调用：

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

输出：

```text
Hello, Zynx!
Hello, Zynx!
Hello, Zynx!
```

## 4. 推荐学习顺序与跨包组合思路

1. [`zx-example`](zx-example/index.md) — 掌握 `.zp` 打包、双校验、`zxpkg install` 与多模块演进。
2. [`zx-core`](zx-core/index.md) — 掌握无符号位运算、端序编解码、常量时间辅助与溢出安全 `ByteBuf`。
3. [`zx-bigint`](zx-bigint/index.md) — 掌握大整数 RAII、Karatsuba、Montgomery/Barrett 模幂与素性测试。
4. [`zx-dns`](zx-dns/index.md) — 掌握 RFC 1035 DNS 编解码、压缩指针安全防御与 UDP→TCP 自动回退。
5. [`zx-crypto`](zx-crypto/index.md) — 学会哈希/HMAC、KDF 链与 ChaCha20-Poly1305 AEAD。
6. [`zx-matrix`](zx-matrix/index.md) — 掌握 `Complex`、稠密矩阵分解与最小二乘拟合。
7. [`zx-http`](zx-http/index.md) — 掌握 HTTP/1.1 严格编解码、防 CRLF/走私与回环微型 REST API。
8. [`zx-ui`](zx-ui/index.md) — 掌握 12 模块保留/即时双模 UI、自定义画布与三端原生后端。

### 跨包架构灵感

| 组合方案 | 分工方式 | 关键实践点 |
| --- | --- | --- |
| **Webhook HMAC 验签服务**（`zx-http` + `zx-crypto` + `zx-core` + `zx-dns`） | `zx-http` 解析请求与 `X-Signature-256`；`zx-crypto` 计算 `hmacSha256Hex` 并调用 `ctEqual` | 依赖 `zx-core` 的常量时间比较与 `ByteBuf`，验签后及时 `str_free` 堆字符串 |
| **波形 / 热力图桌面工具**（`zx-matrix` + `zx-ui` + `zx-core`） | `zx-matrix` 执行采样、归一化与变换；`zx-ui` 渲染 `ARGB8888` 像素画布与即时模式控件 | 计算缓冲与 UI 渲染分离，避免逐帧重复分配矩阵 |

## 5. 全局版本规则（`V<MAJOR>.<MINOR>.<PATCH>`）

各官方包保留各自独立的 SemVer 版本号；`Zynx-Packages` 仓库整体兼容性与发布 Git tag 使用根目录 `VERSION`（当前 **`V0.1.1`**）的大写 `V` 前缀格式：

- **`MAJOR`**：兼容的 Zynx 主版本号（`Zynx v0.x.y` → `0`，`Zynx v1.x.y` → `1`）。
- **`MINOR`**：工具包发生**破坏性更新**时 `+1`，**不随 `MAJOR` 单独升级而重置**。
- **`PATCH`**：常规更新时 `+1`，**仅在 `MINOR` 递增时归零**。

## 6. 迁移参考与下一站

- 从 `v0.6.0` 升级至 `v0.7.0`（含 `.zp` 重打包说明）→ [从 `v0.6.0` 迁移至 `v0.7.0`](../reference/v06-to-v07-migration.md)
- 从 `v0.5.0` 迁出项历史对照 → [从 `v0.5.0` 迁移至 `v0.6.0`](../reference/v05-to-v06-migration.md)
- 容器与多模块规范 → [离线 `.zp` 打包与使用指南](guide.md)
