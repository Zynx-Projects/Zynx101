# 官方包总览（Zynx-Packages）

面向 **`Zynx >= 0.7.0 <1.0.0`** 的 **14 个官方确定性 `.zp` 库包**（`[engines].zynx = ">=0.7.0 <1.0.0"`），覆盖核心原语、大整数、压缩（DEFLATE/zlib/gzip）、XML、串口、密码学（含 AES-GCM / X25519 / Ed25519 / P-256 / P-384）、ASN.1/X.509 证书、复数/矩阵、双栈 DNS、双栈 TCP/UDP、TLS 1.3、HTTP/1.1 & HTTPS、跨平台 UI 与模板示例。 · **标准库基线**：`std/` = **38 个 `.zx` 模块 / 13,827 行**（含 `.zm` 共 49 个文件） · **全局版本**：`V0.1.2`

Zynx 保持核心标准库精简（38 个 `.zx` 模块 / 13,827 行），将通用位/字节原语、任意精度大整数、压缩、XML、串口、DNS、网络封装、密码学、X.509、TLS 1.3、稠密线性代数、HTTP/HTTPS 与跨平台 UI 拆分为独立官方包，统一维护在 [`Zynx-Projects/Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages)，并通过随包分发的 `zxpkg` 打包为 8 节 `ZPX1` 预编译 `.zp` 库包（`ZXB1` + `ZXI1` + `ZHF1` + `ZXC1` + `ZPE1`，可选 `--with-source` 嵌入 `ZXA1` 源码与 `v0.7.1` 新增的 `ZXD1` 依赖元数据）。

> **升级提示（`v0.7.x`）**：早期 `v0.6.0` `.zp` 归档缺少 `ZPE1` 尾部节，会被 `zynxc 0.7.x` 拒绝并报 `E0108`。升级工具链后请用新版 `zxpkg pack --dir <pkg> -o <out.zp>` 重新打包。`v0.7.1` 新增的可选 `ZXD1` 依赖节向后兼容 `v0.7.0` 归档；用新版 `zxpkg pack` 重打包后即可参与 `zxpkg deps` 依赖完整性分析。

## 1. 选型决策与包依赖图

```mermaid
flowchart TD
    Core["zx-core (0.1.0)\n位运算 / 端序 / CT / ByteBuf"]
    BigInt["zx-bigint (0.1.0)\n大整数 / 素性 / 模幂"]
    Zlib["zx-zlib (0.1.0)\nDEFLATE / zlib / gzip"]
    Xml["zx-xml (0.1.0)\nXML 1.0 DOM / 构建"]
    Serial["zx-serial (0.1.0)\n跨平台串口"]
    Dns["zx-dns (0.2.0)\nIPv4/IPv6 DNS / 双栈"]
    Net["zx-net (0.1.0)\n双栈 TCP/UDP / MemPipe"]
    Crypto["zx-crypto (0.2.0)\n哈希 / AEAD / X25519 / ECC"]
    X509["zx-x509 (0.1.0)\nDER/PEM / RSA / X.509"]
    Tls["zx-tls (0.1.0)\n纯 Zynx TLS 1.3"]
    Matrix["zx-matrix (0.2.1)\nComplex / 稠密 Matrix"]
    Http["zx-http (0.3.0)\nHTTP/1.1 & HTTPS / 路由 / 连接池"]
    Ui["zx-ui (0.1.1)\n12 模块保留/即时双模 UI"]
    Ex["zx-example (0.1.0)\n最小 .zp 打包模板"]

    Core --> Zlib
    Core --> Xml
    Core --> Serial
    Core --> Dns
    Core --> Net
    Core --> Crypto
    Core --> X509
    Core --> Tls
    Core --> Http
    Core --> Ui
    Dns --> Net
    BigInt --> X509
    Crypto --> X509
    Crypto --> Tls
    X509 --> Tls
    Net --> Tls
    Dns --> Http
    Net --> Http
    Tls --> Http
    Zlib --> Http
```

| 需求领域 | 核心 `std/` 提供的能力 | 官方 `.zp` 包扩展的能力 |
| --- | --- | --- |
| 基础字节与位操作 | `std/core/mem`：内存分配/拷贝与基础切片 | `zx-core`：无符号 32/64 位位移/旋转、端序编解码、`ctEqualRaw`/`ctZeroRaw`、零分配整转串、溢出安全 `ByteBuf` |
| 压缩与 XML | 无内置 | `zx-zlib`：DEFLATE/zlib/gzip（多成员、CRC32/Adler32、防炸弹）；`zx-xml`：扁平 DOM 与禁用 DTD/XXE 的 XML 1.0 解析/构建 |
| 硬件串口 | 无内置 | `zx-serial`：Win32 `\\.\COMn`、Linux `termios2`、macOS `termios`/`IOSSIOSPEED` |
| 大整数与数论 | `std/math/math`：64 位 `checked*`/`divCeil`/`divFloor` 与 FDLIBM 标量数学 | `zx-bigint`：radix-`2^30` 任意精度有符号 `BigInt`、Karatsuba、Algorithm D、Montgomery/Barrett、BPSW 素性测试 |
| 数学与线性代数 | `std/math/math`：标量函数、常量与浮点辅助 | `zx-matrix`：`Complex` 与 IEEE-754 `f64` 稠密 RAII `Matrix`、分解与求解 |
| 网络、TLS 与 HTTP | `std/net/net`：最底层 OS 套接字、选项、`poll`、L2 与地址原语（灵活性最高） | `zx-dns`：IPv4/IPv6 双栈 DNS；`zx-net`：`std/net/net` 的高层易用抽象（更方便省心，灵活性低于底层原语）；`zx-tls`：严格 TLS 1.3；`zx-http`：HTTP/1.1 & HTTPS、gzip、CookieJar、连接池与 `HttpRouter` |
| 随机、密码学与证书 | `std/math/entropy` / `std/math/rand`：OS 熵源与非密码学 PRNG | `zx-crypto`：SHA-256/384/512、BLAKE2b、Argon2、AES-GCM、ChaCha20-Poly1305、X25519/Ed25519/P-256/P-384；`zx-x509`：DER/PEM、RSA 与系统根证书链校验 |
| 交互界面 | `std/io/console`：标准输入输出与统一 `printf` | `zx-ui`：保留/即时双模 UI、Flex 布局、`ARGB8888` 光栅器与原生后端 |

## 2. 全部 14 个官方包一览

| 包名 | 版本 | 官方包依赖 | 定位与核心能力 | 形态 | 文档入口 |
| --- | :---: | --- | --- | --- | --- |
| `zx-core` | `0.1.0` | 无 | 无符号 32/64 位运算、端序编解码、`ctEqualRaw`/`ctZeroRaw`、`rangesOverlap`、ASCII/Hex、`formatIntInto`、`ByteBuf` | 单文件 | [简介](zx-core/index.md) · [基础](zx-core/basics.md) · [进阶](zx-core/advanced.md) |
| `zx-bigint` | `0.1.0` | 无 | radix-`2^30` `BigInt`、Karatsuba 乘法、Algorithm D 除法、RFC 8017 OS2IP/I2OSP、Montgomery/Barrett 模幂、BPSW/Miller-Rabin 素性测试 | 单文件 | [简介](zx-bigint/index.md) · [基础](zx-bigint/basics.md) · [进阶](zx-bigint/advanced.md) |
| `zx-zlib` | `0.1.0` | `zx-core` | RFC 1950/1951/1952 DEFLATE、zlib、gzip（多成员拼接、CRC32/Adler32、`64 MiB` 默认解压上限） | 多模块 `ZXA1` | [简介与 API](zx-zlib/index.md) |
| `zx-xml` | `0.1.0` | `zx-core` | 安全 XML 1.0：扁平 Arena DOM、路径查询、`XmlBuilder`、默认禁用 DTD/外部实体 | 多模块 `ZXA1` | [简介与 API](zx-xml/index.md) |
| `zx-serial` | `0.1.0` | `zx-core` | 跨平台串口（Win32 `kernel32`、Linux `termios2`、macOS `termios`/`IOSSIOSPEED`）、端口枚举、`readLine`/`readUntil` | 多模块 `ZXA1` | [简介与 API](zx-serial/index.md) |
| `zx-dns` | `0.2.0` | `zx-core` | RFC 1035/5452 DNS（A + AAAA + 双栈 `resolveHost`）、防压缩指针死循环、hosts/resolv、UDP→TCP 回退 | 单文件 | [简介](zx-dns/index.md) · [基础](zx-dns/basics.md) · [进阶](zx-dns/advanced.md) |
| `zx-net` | `0.1.0` | `zx-core`, `zx-dns` | 双栈 TCP/UDP 封装（`"host:port"` / `"[::1]:port"`）、`NetStream`/`NetListener`/`NetUdp`、`ByteTransport`、`MemPipe` | 多模块 `ZXA1` | [简介与 API](zx-net/index.md) |
| `zx-crypto` | `0.2.0` | `zx-core` | SHA-256/384/512、BLAKE2b、HMAC/HKDF、PBKDF2、Argon2、AES-128/256-GCM、ChaCha20-Poly1305、X25519、Ed25519、P-256/P-384、CSPRNG | 多模块 `ZXA1` | [简介](zx-crypto/index.md) · [基础](zx-crypto/basics.md) · [进阶](zx-crypto/advanced.md) |
| `zx-x509` | `0.1.0` | `zx-core`, `zx-bigint`, `zx-crypto` | 严格 ASN.1 DER/PEM、RSA PKCS#1 v1.5/PSS、X.509 v3 证书链验证、RFC 6125 主机名/IP SAN、`TrustStore` | 多模块 `ZXA1` | [简介与 API](zx-x509/index.md) |
| `zx-tls` | `0.1.0` | `zx-core`, `zx-crypto`, `zx-x509`, `zx-net` | 严格 TLS 1.3（RFC 8446）客户端与最小服务端、三大套件、`x25519`/`P-256`/`P-384` + HRR、`KeyUpdate`、`close_notify` | 多模块 `ZXA1` | [简介与 API](zx-tls/index.md) |
| `zx-matrix` | `0.2.1` | 无 | `Complex` 与 IEEE-754 `f64` 稠密 RAII `Matrix`（工厂、广播、归约、范数、`det`/`solveInto`/`invInto`/`luInto`/`qrInto`/`cholInto`） | 单文件 | [简介](zx-matrix/index.md) · [基础](zx-matrix/basics.md) · [进阶](zx-matrix/advanced.md) |
| `zx-http` | `0.3.0` | `zx-core`, `zx-dns`, `zx-net`, `zx-tls`, `zx-zlib` | HTTP/1.1 & HTTPS（TLS 1.3）客户端/服务端、自动 `gzip`/`deflate`、安全重定向、IPv6 URL、`CookieJar`、`HttpConnPool`、`HttpRouter` | 多模块 `ZXA1` | [简介](zx-http/index.md) · [基础](zx-http/basics.md) · [进阶](zx-http/advanced.md) |
| `zx-ui` | `0.1.1` | `zx-core` | 跨平台通用 UI：保留模式 `UiContext` + 即时模式 `ImContext`、`UiApp`、Flex 布局、`DisplayList`、`ARGB8888` 光栅器、Win32/Wayland+X11/AppKit 后端 | 多模块 `ZXA1` | [简介](zx-ui/index.md) · [基础](zx-ui/basics.md) · [进阶](zx-ui/advanced.md) |
| `zx-example` | `0.1.0` | 无 | 最小 `.zp` 打包与导入验证模板（`greeting` / `hello` / `helloTo`） | 单文件 | [简介](zx-example/index.md) · [基础](zx-example/basics.md) · [进阶](zx-example/advanced.md) |

> **说明**：`zx-crypto`、`zx-bigint`、`zx-x509`、`zx-tls` 为纯 Zynx 参考实现（**尚未经独立第三方密码学审计**，常量时间原语仅表达源码级意图）；`zx-http 0.3.0` 的 HTTPS 仅支持 TLS 1.3（无 TLS 1.2 降级）；`zx-ui` 已在 Windows x64 与 macOS ARM64 完成实机验证，Linux Wayland/X11 待真实桌面合成器验证；新增的 6 个包当前提供精炼的简介与 API 总览页（`basics`/`advanced` 实战后续按需补齐）。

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

> 使用 `zx-dns`、`zx-crypto`、`zx-zlib`、`zx-xml`、`zx-serial`、`zx-ui` 时须同时提供 `zx-core.zp`；使用 `zx-http`（`0.3.0`）时须同时提供 `zx-core`、`zx-bigint`、`zx-crypto`、`zx-x509`、`zx-dns`、`zx-net`、`zx-tls`、`zx-zlib`（用 `v0.7.1` 的 `zxpkg deps` 可直接校验依赖完整性）。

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
4. [`zx-dns`](zx-dns/index.md) — RFC 1035/5452 DNS 编解码、AAAA 双栈解析与 UDP→TCP 回退。
5. [`zx-crypto`](zx-crypto/index.md) — 哈希/HMAC、KDF、AES-GCM、ChaCha20-Poly1305 与 X25519/Ed25519/P-256/P-384。
6. [`zx-matrix`](zx-matrix/index.md) — `Complex`、稠密矩阵分解与最小二乘拟合。
7. [`zx-http`](zx-http/index.md) — HTTP/1.1 & HTTPS（TLS 1.3）、自动 gzip、CookieJar、连接池与 `HttpRouter`。
8. [`zx-ui`](zx-ui/index.md) — 12 模块保留/即时双模 UI、自定义画布与三端原生后端。
9. 新增 `V0.1.2` 基础与协议栈包：[`zx-zlib`](zx-zlib/index.md)、[`zx-xml`](zx-xml/index.md)、[`zx-serial`](zx-serial/index.md)、[`zx-net`](zx-net/index.md)、[`zx-x509`](zx-x509/index.md)、[`zx-tls`](zx-tls/index.md)。

### 跨包架构灵感

| 组合方案 | 分工方式 | 关键实践点 |
| --- | --- | --- |
| **Webhook HMAC 验签服务**（`zx-http` + `zx-crypto` + `zx-core` + `zx-dns`） | `zx-http` 解析请求与 `X-Signature-256`；`zx-crypto` 计算 `hmacSha256Hex` 并调用 `ctEqual` | 依赖 `zx-core` 的常量时间比较与 `ByteBuf`，验签后及时 `str_free` 堆字符串 |
| **波形 / 热力图桌面工具**（`zx-matrix` + `zx-ui` + `zx-core`） | `zx-matrix` 执行采样、归一化与变换；`zx-ui` 渲染 `ARGB8888` 像素画布与即时模式控件 | 计算缓冲与 UI 渲染分离，避免逐帧重复分配矩阵 |

## 5. 全局版本规则（`V<MAJOR>.<MINOR>.<PATCH>`）

各官方包保留各自独立的 SemVer 版本号；`Zynx-Packages` 仓库整体兼容性与发布 Git tag 使用根目录 `VERSION`（当前 **`V0.1.2`**）的大写 `V` 前缀格式：

- **`MAJOR`**：兼容的 Zynx 主版本号（`Zynx v0.x.y` → `0`，`Zynx v1.x.y` → `1`）。
- **`MINOR`**：工具包发生**破坏性更新**时 `+1`，**不随 `MAJOR` 单独升级而重置**。
- **`PATCH`**：常规更新时 `+1`，**仅在 `MINOR` 递增时归零**。

## 6. 迁移参考与下一站

- 从 `v0.6.0` 升级至 `v0.7.0`（含 `.zp` 重打包说明）→ [从 `v0.6.0` 迁移至 `v0.7.0`](../reference/v06-to-v07-migration.md)
- 从 `v0.5.0` 迁出项历史对照 → [从 `v0.5.0` 迁移至 `v0.6.0`](../reference/v05-to-v06-migration.md)
- 容器与多模块规范 → [离线 `.zp` 打包与使用指南](guide.md)
