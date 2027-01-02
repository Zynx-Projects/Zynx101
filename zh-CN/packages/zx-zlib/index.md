# `zx-zlib`（`0.1.0`）：简介与 API 总览

> **包元数据**：版本 `0.1.0` · 适用 **`Zynx >= 0.7.0 <1.0.0`** · 形态：多模块 `ZXA1` 包（6 个模块，`exports = ["src/lib.zx"]`） · **官方包依赖：`zx-core 0.1.0`**

纯 Zynx 实现的 RFC 1950/1951/1952 DEFLATE、zlib 与 gzip 压缩/解压库，自带 CRC32、Adler32 与多成员 gzip 解码，所有解压入口默认带 `64 MiB`（`ZLIB_DEFAULT_MAX_OUTPUT`）防炸弹上限。返回 [官方包总览](../index.md) · [离线 `.zp` 指南](../guide.md)

## 1. 安装与导入

```text
# 方式 A：zxpkg 安装（依赖 zx-core）
zxpkg install zx-core-0.1.0.zp --project --dir my_app --sha256 <sha256-core>
zxpkg install zx-zlib-0.1.0.zp --project --dir my_app --sha256 <sha256-zlib>

# 方式 B：zynxc -L 直接加载（libs/ 下同时放 zx-core.zp 与 zx-zlib.zp）
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

使用 `import "zx-core" as zx_core;` 与 `import "zx-zlib" as zx_zlib;` 导入。

## 2. 模块结构与快速示例

- `src/checksum.zx`：`crc32Update`/`crc32Raw`/`crc32Str`/`Crc32`、`adler32Update`/`adler32Raw`/`adler32Str`/`Adler32`
- `src/huffman.zx`：Huffman 码长构建与解码表（`HuffDec`、`huffBuildLengths`、`huffBuildCodes`）
- `src/deflate.zx`：`BitWriter`、`deflateRawAppend`
- `src/inflate.zx`：`BitReader`、`inflateRawPrefixInto`、`inflateRawInto`、`ZlibError`、`zlibErrorMessage`
- `src/gzip.zx`：`zlibCompressInto`、`zlibDecompressInto`、`gzipCompressInto`、`gzipDecompressInto`
- `src/lib.zx`：高层包装与流式 `Deflater` / `Inflater`

```zynx
// no-compile: requires official packages zx-core (0.1.0) and zx-zlib (0.1.0)
import "zx-core" as zx_core;
import "zx-zlib" as zx_zlib;

ByteBuf gz = ByteBuf();
zx_zlib::gzipStr("hello zynx!", &gz);
ByteBuf plain = ByteBuf();
zx_zlib::gunzipInto(gz.data, gz.len, &plain);
```

## 3. 常量、错误枚举与核心 API

- **公开常量**：`ZLIB_DEFAULT_LEVEL = 6`、`ZLIB_DEFAULT_MAX_OUTPUT = 67108864`（`64 MiB`）、`HUFF_MAX_BITS = 15`。
- **`ZlibError`（10 个变体）**：`InvalidInput`、`InvalidHeader`、`UnsupportedDict`、`CorruptData(str)`、`ChecksumMismatch`、`LengthMismatch`、`Truncated`、`TrailingBytes`、`OutputTooLarge`、`OutOfMemory`。

| 分类 | API |
| --- | --- |
| **zlib（RFC 1950）** | `compressInto`、`compressStr`、`decompressInto` |
| **gzip（RFC 1952，支持多成员拼接）** | `gzipInto`、`gzipStr`、`gunzipInto` |
| **裸 DEFLATE（RFC 1951）** | `deflateRawInto`、`inflateRawInto`、`inflateRawPrefixInto` |
| **流式接口** | `Deflater`（`feed` / `finishZlib` / `finishGzip`）、`Inflater`（`feed` / `finishZlib` / `finishGzip`） |
| **校验和** | `Crc32` / `crc32Update` / `crc32Raw` / `crc32Str`、`Adler32` / `adler32Update` / `adler32Raw` / `adler32Str` |
