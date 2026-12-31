# `zx-core`（`0.1.0`）：简介与 API 总览

> **包元数据**：版本 `0.1.0` · 适用 **`Zynx >= 0.6.0`**（`v0.8.0-alpha.1` 已验证） · 形态：单文件 `.zp` · 官方包依赖：无 · 隐式 `std/` 依赖：`std/core/mem`、`std/core/result`

`zx-core` 是 `Zynx-Packages` 的零依赖共享基础库，为 `zx-dns`、`zx-crypto`、`zx-http` 与 `zx-ui` 提供统一的无符号 32/64 位位运算、端序编解码、常量时间字节原语、范围重叠判断、ASCII/Hex 工具、零分配整转串以及溢出安全的 `ByteBuf`。返回 [官方包总览](../index.md) · [离线 `.zp` 指南](../guide.md)

## 1. 安装与导入

```text
# 方式 A：zxpkg 安装（推荐）
zxpkg install zx-core-0.1.0.zp --project --dir my_app --sha256 <64位十六进制SHA-256>

# 方式 B：zynxc -L 直接加载（重命名为 libs/zx-core.zp）
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

使用 `import "zx-core" as zx_core;` 导入。

## 2. 公开常量与错误枚举

| 名称 | 类型 | 说明 |
| --- | --- | --- |
| `MIN_I64` | `int` | `-9223372036854775808`（`1 << 63`） |
| `MAX_I64` | `int` | `9223372036854775807`（`~MIN_I64`） |
| `U32_MASK` | `int` | `0xFFFFFFFF` |
| `CoreError` | `enum` | `InvalidInput`、`BufferTooSmall`、`Overflow`、`OutOfMemory` |

## 3. 核心 API 速查

| 分类 | 函数 / 类型 | 说明 |
| --- | --- | --- |
| **无符号位运算** | `u32r`、`rotr32`、`rotl32`、`lshr64`、`rotr64`、`rotl64` | 规避有符号算术右移（`sar`/`asrv`）陷阱 |
| **无符号比较/进借位** | `ult64`、`ule64`、`uadd64Carry`、`usub64Borrow`、`umul32x32` | 64 位无符号大小比较与进/借位计算 |
| **端序编解码** | `read/writeU16{Be,Le}`、`read/writeU32{Be,Le}`、`read/writeU64{Be,Le}`、`writeI64Le` | 从 `*u8` 读写大端或小端整数 |
| **常量时间与安全** | `ctEqualRaw`、`ctZeroRaw`、`rangesOverlap` | 无分支意图字节比较/清零与防溢出区间重叠检测 |
| **ASCII / Hex** | `asciiIsSpace`、`asciiIsDigit`、`asciiIsAlpha`、`asciiIsAlnum`、`asciiToLower`、`asciiEqIgnoreCase{,Raw}`、`hexDigitLower`、`hexNibbleValue` | 协议头与十六进制编解码辅助 |
| **零分配整转串** | `decimalLen`、`formatIntInto`、`formatIntOwned` | 安全格式化 `MIN_I64` 与 `MAX_I64`（无溢出） |
| **动态缓冲** | `class ByteBuf`（`clear`、`resetAndFree`、`reserve`、`pushByte`、`pushBytes`、`pushStr`、`pushInt`、`takeOwnedPtr`、`takeOwnedStr`） | 带溢出检测的 RAII 字节缓冲；空时 `takeOwnedPtr` 严格返回 `null` |

## 4. 下一步

- [基础教程：位运算、端序与 ASCII/Hex](basics.md)
- [进阶实战：零分配格式化与溢出安全 `ByteBuf`](advanced.md)
