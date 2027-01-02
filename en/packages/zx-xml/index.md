# `zx-xml` (`0.1.0`): Overview & API Reference

> **Package metadata**: Version `0.1.0` · Requires **`Zynx >= 0.7.0 <1.0.0`** · Layout: multi-module `ZXA1` package (4 modules, `exports = ["src/lib.zx"]`) · **Package dep: `zx-core 0.1.0`**

Pure-Zynx XML 1.0 parser, flat-arena DOM, path-lookup helpers, and streaming serializer. DTDs and external entities are **disabled by default** to mitigate XXE and Billion Laughs expansion, with configurable `XmlLimits` caps. Back to [Official Packages Overview](../index.md) · [Offline `.zp` Guide](../guide.md)

## 1. Install & Import

```text
# Option A: zxpkg install (requires zx-core)
zxpkg install zx-core-0.1.0.zp --project --dir my_app --sha256 <sha256-core>
zxpkg install zx-xml-0.1.0.zp  --project --dir my_app --sha256 <sha256-xml>

# Option B: zynxc -L direct load
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

Import with `import "zx-core" as zx_core;` and `import "zx-xml" as zx_xml;`.

## 2. Quickstart

```zynx
// no-compile: requires official packages zx-core (0.1.0) and zx-xml (0.1.0)
import "zx-core" as zx_core;
import "zx-xml" as zx_xml;

XmlDoc doc = XmlDoc();
zx_xml::parse("<cfg><host>127.0.0.1</host><port>8080</port></cfg>", &doc);
str host = doc.textOf("cfg/host");
int port = doc.intOf("cfg/port", 80);
```

## 3. Errors & Core API

- **Modules**: `src/dom.zx` (`XmlDoc`, `XmlLimits`, `XmlError`), `src/parser.zx` (`XmlCursor`, `xmlParseWithLimits`), `src/builder.zx` (`XmlBuilder`, `xmlEscapeInto`, `xmlFormat`), `src/lib.zx` (`parse`, `parseWithLimits`).
- **`XmlError` (6 variants)**: `InvalidInput`, `SyntaxError(XmlSyntaxError)`, `EntityNotAllowed(int)`, `DtdNotAllowed(int)`, `LimitExceeded(str)`, `OutOfMemory` (with `xmlErrorMessage`).
- **Node kinds**: `XML_NONE` (`-1`), `XML_NODE_ELEMENT` (`1`), `XML_NODE_TEXT` (`2`), `XML_NODE_CDATA` (`3`), `XML_NODE_COMMENT` (`4`), `XML_NODE_PI` (`5`).

| Area | API |
| --- | --- |
| **Parsing** | `parse`, `parseWithLimits`, `xmlDefaultLimits`, `xmlParseWithLimits` |
| **DOM navigation** | `XmlDoc` (`root` / `kind` / `parent` / `tag` / `nsPrefix` / `localName` / `resolveNs` / `firstChild` / `nextSibling` / `child` / `childCount` / `find` / `findFrom`) |
| **Attributes & values** | `hasAttr`, `attr`, `attrOr`, `attrInt`, `attrBool`, `text`, `textInto`, `textOf`, `intOf`, `boolOf` |
| **Builder & output** | `XmlBuilder` (`decl` / `open` / `attr` / `attrInt` / `text` / `elem` / `emptyElem` / `close` / `finish`), `xmlEscapeInto`, `xmlFormat` |
