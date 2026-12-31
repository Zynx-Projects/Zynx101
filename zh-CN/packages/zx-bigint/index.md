# `zx-bigint`（`0.1.0`）：简介与 API 总览

> **包元数据**：版本 `0.1.0` · 适用 **`Zynx >= 0.6.0`**（`v0.8.0-alpha.1` 已验证） · 形态：单文件 `.zp` · 官方包依赖：无 · 隐式 `std/` 依赖：`std/math/entropy`、`std/core/mem`、`std/core/result`

> **安全声明**：`zx-bigint` 为纯 Zynx、零外部依赖的参考实现（**尚未经独立第三方密码学安全审计**）。`~BigInt()` 析构时自动安全清零所有已分配 limb 容量。

`zx-bigint` 提供基于小端 `2^30` 进制（radix-`2^30`）limb 的任意精度有符号整数 `BigInt`、Karatsuba 乘法、Knuth Algorithm D 除法、RFC 8017 `OS2IP`/`I2OSP` 编码、Montgomery/Barrett 模幂、Joye-Yen 恒定时间阶梯模幂以及 Miller-Rabin/BPSW 素性测试。返回 [官方包总览](../index.md) · [离线 `.zp` 指南](../guide.md)

## 1. 安装与导入

```text
# 方式 A：zxpkg 安装（推荐）
zxpkg install zx-bigint-0.1.0.zp --project --dir my_app --sha256 <64位十六进制SHA-256>

# 方式 B：zynxc -L 直接加载（重命名为 libs/zx-bigint.zp）
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

使用 `import "zx-bigint" as bi;` 导入。

## 2. 常量与错误枚举

| 名称 | 说明 |
| --- | --- |
| `LIMB_BITS` / `LIMB_BASE` / `LIMB_MASK` | `30` / `1 << 30` / `0x3FFFFFFF` |
| `KARATSUBA_THRESHOLD` | `32`（超过 32 limb 自动切换 Karatsuba） |
| `BI_MIN_I64` / `BI_MAX_I64` | 64 位有符号极值 |
| `BigIntError` | `InvalidInput`、`InvalidEncoding`、`DivisionByZero`、`NegativeExponent`、`EvenModulus`、`NoInverse`、`IntegerTooLarge`、`BufferTooSmall`、`RngUnavailable`、`RngFailed`、`OutOfMemory` |

## 3. API 分类速查

| 分类 | 核心函数 / 类型 |
| --- | --- |
| **类型与构造** | `class BigInt`（`setZero`、`setOne`、`setInt`、`copyFrom`、`zeroize`、`bitLen`、`toIntChecked`、`cmp`、`cmpAbs`、`isZero`/`isOne`/`isNegative`/`isEven`/`isOdd`）、`bigIntFromInt` |
| **算术与位运算** | `addInto`、`subInto`、`negateInPlace`、`mulLimbInto`、`mulInto`、`mulSchoolbookInto`、`shlBitsInto`、`shrBitsInto`、`andInto`/`orInto`/`xorInto`、`divModLimbInto`、`divModAbsInto`、`divModInto`、`modEuclidInto` |
| **编码转换** | `fromDecimal`/`toDecimal`、`fromHex`/`toHex`、`os2ip{,Slice}`/`i2osp{,Slice}`、`fromLeBytes`/`toLeBytes`（`toDecimal`/`toHex` 返回堆所有权 `str`，非空须 `str_free`） |
| **模运算与数论** | `addModInto`、`subModInto`、`negModInto`、`mulModInto`、`powModInto`、`BarrettCtx`、`MontCtx`（`montPowModPublicInto`、`montPowModCtInto`）、`gcdInto`、`xgcdInto`、`invModInto`、`invModPrimeCtInto`、`invModOddBlindedInto` |
| **随机与素性** | `randomBits`、`randomBelow`、`isStrongLucasProbablePrime`、`isProbablePrime`、`isProbablePrimeBpsw`、`generateProbablePrime` |
| **恒定时间原语** | `ctIsZeroMask`、`ctNonZeroMask`、`ctUlt64Mask`、`ctLtNonNegMask`、`ctSelectInt`、`ctCondSwapLimbs`、`ctCopyIfLimbs`、`ctEqLimbs`、`ctGeLimbsRaw` |

## 4. 下一步

- [基础教程：加减乘除、十进制/十六进制与 `OS2IP`/`I2OSP`](basics.md)
- [进阶实战：`MontCtx` 模幂、`xgcdInto` 与 BPSW 素性测试](advanced.md)
