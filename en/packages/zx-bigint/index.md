# `zx-bigint` (`0.1.0`): Overview & API Reference

> **Package metadata**: Version `0.1.0` · Requires **`Zynx >= 0.6.0`** (verified on `v0.8.0-alpha.1`) · Layout: single-file `.zp` · Package deps: none · Implicit `std/` deps: `std/math/entropy`, `std/core/mem`, `std/core/result`

> **Security notice**: `zx-bigint` is a zero-dependency pure-Zynx reference implementation (**not independently audited**). `~BigInt()` securely wipes all allocated limb capacity before freeing.

`zx-bigint` provides arbitrary-precision signed integers stored in little-endian radix-`2^30` limbs (`BigInt`), Karatsuba multiplication, Knuth Algorithm D division, RFC 8017 `OS2IP`/`I2OSP` codecs, Montgomery/Barrett modular exponentiation, a constant-time Joye-Yen Montgomery ladder, and Miller-Rabin/BPSW primality testing. Back to [Official Packages Overview](../index.md) · [Offline `.zp` Guide](../guide.md)

## 1. Install & Import

```text
# Option A: zxpkg install (recommended)
zxpkg install zx-bigint-0.1.0.zp --project --dir my_app --sha256 <64-hex-sha256>

# Option B: zynxc -L direct load (renamed to libs/zx-bigint.zp)
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

Import as `import "zx-bigint" as bi;`.

## 2. Constants & Error Enum

| Name | Description |
| --- | --- |
| `LIMB_BITS` / `LIMB_BASE` / `LIMB_MASK` | `30` / `1 << 30` / `0x3FFFFFFF` |
| `KARATSUBA_THRESHOLD` | `32` (Karatsuba triggers above 32 limbs) |
| `BI_MIN_I64` / `BI_MAX_I64` | Signed 64-bit extremes |
| `BigIntError` | `InvalidInput`, `InvalidEncoding`, `DivisionByZero`, `NegativeExponent`, `EvenModulus`, `NoInverse`, `IntegerTooLarge`, `BufferTooSmall`, `RngUnavailable`, `RngFailed`, `OutOfMemory` |

## 3. Public API Summary

| Area | Symbols |
| --- | --- |
| **Type & helpers** | `class BigInt` (`setZero`, `setOne`, `setInt`, `copyFrom`, `zeroize`, `bitLen`, `toIntChecked`, `cmp`, `cmpAbs`, `isZero`/`isOne`/`isNegative`/`isEven`/`isOdd`), `bigIntFromInt` |
| **Arithmetic & bits** | `addInto`, `subInto`, `negateInPlace`, `mulLimbInto`, `mulInto`, `mulSchoolbookInto`, `shlBitsInto`, `shrBitsInto`, `andInto`/`orInto`/`xorInto`, `divModLimbInto`, `divModAbsInto`, `divModInto`, `modEuclidInto` |
| **Codecs** | `fromDecimal`/`toDecimal`, `fromHex`/`toHex`, `os2ip{,Slice}`/`i2osp{,Slice}`, `fromLeBytes`/`toLeBytes` (`toDecimal`/`toHex` return heap-owned `str`; `str_free` when non-empty) |
| **Modular & number theory** | `addModInto`, `subModInto`, `negModInto`, `mulModInto`, `powModInto`, `BarrettCtx`, `MontCtx` (`montPowModPublicInto`, `montPowModCtInto`), `gcdInto`, `xgcdInto`, `invModInto`, `invModPrimeCtInto`, `invModOddBlindedInto` |
| **Random & primality** | `randomBits`, `randomBelow`, `isStrongLucasProbablePrime`, `isProbablePrime`, `isProbablePrimeBpsw`, `generateProbablePrime` |
| **Constant-time masks** | `ctIsZeroMask`, `ctNonZeroMask`, `ctUlt64Mask`, `ctLtNonNegMask`, `ctSelectInt`, `ctCondSwapLimbs`, `ctCopyIfLimbs`, `ctEqLimbs`, `ctGeLimbsRaw` |

## 4. Next Steps

- [Basics: Arithmetic, Decimal/Hex & `OS2IP`/`I2OSP`](basics.md)
- [Advanced: `MontCtx`, `xgcdInto` & BPSW Primality](advanced.md)
