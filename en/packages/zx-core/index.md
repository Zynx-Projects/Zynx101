# `zx-core` (`0.1.0`): Overview & API Reference

> **Package metadata**: Version `0.1.0` · Requires **`Zynx >= 0.6.0`** (verified on `v0.8.0-alpha.1`) · Layout: single-file `.zp` · Package deps: none · Implicit `std/` deps: `std/core/mem`, `std/core/result`

`zx-core` is the zero-dependency foundation package shared by `zx-dns`, `zx-crypto`, `zx-http`, and `zx-ui`, providing unsigned 32/64-bit operations, endianness codecs, constant-time byte helpers, overflow-safe overlap checks, ASCII/hex helpers, allocation-free integer formatting, and the growable `ByteBuf` class. Back to [Official Packages Overview](../index.md) · [Offline `.zp` Guide](../guide.md)

## 1. Install & Import

```text
# Option A: zxpkg install (recommended)
zxpkg install zx-core-0.1.0.zp --project --dir my_app --sha256 <64-hex-sha256>

# Option B: zynxc -L direct load (renamed to libs/zx-core.zp)
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

Import as `import "zx-core" as zx_core;`.

## 2. Constants & Errors

| Name | Type | Description |
| --- | --- | --- |
| `MIN_I64` | `int` | `-9223372036854775808` (`1 << 63`) |
| `MAX_I64` | `int` | `9223372036854775807` (`~MIN_I64`) |
| `U32_MASK` | `int` | `0xFFFFFFFF` |
| `CoreError` | `enum` | `InvalidInput`, `BufferTooSmall`, `Overflow`, `OutOfMemory` |

## 3. Public API Summary

| Category | Symbols | Purpose |
| --- | --- | --- |
| **Unsigned bit ops** | `u32r`, `rotr32`, `rotl32`, `lshr64`, `rotr64`, `rotl64` | Logical shifts and rotations avoiding signed arithmetic shift pitfalls |
| **Unsigned cmp / carry** | `ult64`, `ule64`, `uadd64Carry`, `usub64Borrow`, `umul32x32` | Unsigned 64-bit comparisons, carries, and borrows |
| **Endian codecs** | `read/writeU16{Be,Le}`, `read/writeU32{Be,Le}`, `read/writeU64{Be,Le}`, `writeI64Le` | Big/little-endian reads and writes over `*u8` |
| **Constant-time & overlap** | `ctEqualRaw`, `ctZeroRaw`, `rangesOverlap` | Byte equality, zeroization, and overflow-safe overlap checks |
| **ASCII / Hex** | `asciiIsSpace`, `asciiIsDigit`, `asciiIsAlpha`, `asciiIsAlnum`, `asciiToLower`, `asciiEqIgnoreCase{,Raw}`, `hexDigitLower`, `hexNibbleValue` | Case-insensitive header matching and hex nibbles |
| **Alloc-free formatting** | `decimalLen`, `formatIntInto`, `formatIntOwned` | Overflow-safe formatting including `MIN_I64` and `MAX_I64` |
| **Growable buffer** | `class ByteBuf` (`clear`, `resetAndFree`, `reserve`, `pushByte`, `pushBytes`, `pushStr`, `pushInt`, `takeOwnedPtr`, `takeOwnedStr`) | Overflow-checked RAII byte buffer; empty `takeOwnedPtr` strictly returns `null` |

## 4. Next Steps

- [Basics: Bit Ops, Endianness & ASCII/Hex](basics.md)
- [Advanced: Allocation-Free Formatting & `ByteBuf`](advanced.md)
