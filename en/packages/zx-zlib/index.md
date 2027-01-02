# `zx-zlib` (`0.1.0`): Overview & API Reference

> **Package metadata**: Version `0.1.0` · Requires **`Zynx >= 0.7.0 <1.0.0`** · Layout: multi-module `ZXA1` package (6 modules, `exports = ["src/lib.zx"]`) · **Package dep: `zx-core 0.1.0`**

Pure-Zynx RFC 1950/1951/1952 DEFLATE, zlib, and gzip codec with CRC32, Adler32, and concatenated multi-member gzip decoding. Decompression APIs enforce a default `64 MiB` (`ZLIB_DEFAULT_MAX_OUTPUT`) zip-bomb cap. Back to [Official Packages Overview](../index.md) · [Offline `.zp` Guide](../guide.md)

## 1. Install & Import

```text
# Option A: zxpkg install (requires zx-core)
zxpkg install zx-core-0.1.0.zp --project --dir my_app --sha256 <sha256-core>
zxpkg install zx-zlib-0.1.0.zp --project --dir my_app --sha256 <sha256-zlib>

# Option B: zynxc -L direct load (both zx-core.zp and zx-zlib.zp inside libs/)
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

Import with `import "zx-core" as zx_core;` and `import "zx-zlib" as zx_zlib;`.

## 2. Module Layout & Quickstart

- `src/checksum.zx`: `crc32Update`/`crc32Raw`/`crc32Str`/`Crc32`, `adler32Update`/`adler32Raw`/`adler32Str`/`Adler32`
- `src/huffman.zx`: Huffman length building and decoder tables (`HuffDec`, `huffBuildLengths`, `huffBuildCodes`)
- `src/deflate.zx`: `BitWriter`, `deflateRawAppend`
- `src/inflate.zx`: `BitReader`, `inflateRawPrefixInto`, `inflateRawInto`, `ZlibError`, `zlibErrorMessage`
- `src/gzip.zx`: `zlibCompressInto`, `zlibDecompressInto`, `gzipCompressInto`, `gzipDecompressInto`
- `src/lib.zx`: high-level helpers and streaming `Deflater` / `Inflater`

```zynx
// no-compile: requires official packages zx-core (0.1.0) and zx-zlib (0.1.0)
import "zx-core" as zx_core;
import "zx-zlib" as zx_zlib;

ByteBuf gz = ByteBuf();
zx_zlib::gzipStr("hello zynx!", &gz);
ByteBuf plain = ByteBuf();
zx_zlib::gunzipInto(gz.data, gz.len, &plain);
```

## 3. Constants, Errors & Core API

- **Public constants**: `ZLIB_DEFAULT_LEVEL = 6`, `ZLIB_DEFAULT_MAX_OUTPUT = 67108864` (`64 MiB`), `HUFF_MAX_BITS = 15`.
- **`ZlibError` (10 variants)**: `InvalidInput`, `InvalidHeader`, `UnsupportedDict`, `CorruptData(str)`, `ChecksumMismatch`, `LengthMismatch`, `Truncated`, `TrailingBytes`, `OutputTooLarge`, `OutOfMemory`.

| Area | API |
| --- | --- |
| **zlib (RFC 1950)** | `compressInto`, `compressStr`, `decompressInto` |
| **gzip (RFC 1952, multi-member)** | `gzipInto`, `gzipStr`, `gunzipInto` |
| **Raw DEFLATE (RFC 1951)** | `deflateRawInto`, `inflateRawInto`, `inflateRawPrefixInto` |
| **Streaming** | `Deflater` (`feed` / `finishZlib` / `finishGzip`), `Inflater` (`feed` / `finishZlib` / `finishGzip`) |
| **Checksums** | `Crc32` / `crc32Update` / `crc32Raw` / `crc32Str`, `Adler32` / `adler32Update` / `adler32Raw` / `adler32Str` |
