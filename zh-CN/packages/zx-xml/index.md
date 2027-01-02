# `zx-xml`（`0.1.0`）：简介与 API 总览

> **包元数据**：版本 `0.1.0` · 适用 **`Zynx >= 0.7.0 <1.0.0`** · 形态：多模块 `ZXA1` 包（4 个模块，`exports = ["src/lib.zx"]`） · **官方包依赖：`zx-core 0.1.0`**

纯 Zynx 的 XML 1.0 解析、扁平 Arena DOM、路径查询与流式构建库。解析器默认**禁用 DTD 与外部实体**，避免 XXE 与 Billion Laughs 实体展开问题，并提供 `XmlLimits` 资源限制配置。返回 [官方包总览](../index.md) · [离线 `.zp` 指南](../guide.md)

## 1. 安装与导入

```text
# 方式 A：zxpkg 安装（依赖 zx-core）
zxpkg install zx-core-0.1.0.zp --project --dir my_app --sha256 <sha256-core>
zxpkg install zx-xml-0.1.0.zp  --project --dir my_app --sha256 <sha256-xml>

# 方式 B：zynxc -L 直接加载
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

使用 `import "zx-core" as zx_core;` 与 `import "zx-xml" as zx_xml;` 导入。

## 2. 快速示例

```zynx
// no-compile: requires official packages zx-core (0.1.0) and zx-xml (0.1.0)
import "zx-core" as zx_core;
import "zx-xml" as zx_xml;

XmlDoc doc = XmlDoc();
zx_xml::parse("<cfg><host>127.0.0.1</host><port>8080</port></cfg>", &doc);
str host = doc.textOf("cfg/host");
int port = doc.intOf("cfg/port", 80);
```

## 3. 错误枚举与核心 API

- **模块结构**：`src/dom.zx`（`XmlDoc`、`XmlLimits`、`XmlError`）、`src/parser.zx`（`XmlCursor`、`xmlParseWithLimits`）、`src/builder.zx`（`XmlBuilder`、`xmlEscapeInto`、`xmlFormat`）、`src/lib.zx`（`parse`、`parseWithLimits`）。
- **`XmlError`（6 个变体）**：`InvalidInput`、`SyntaxError(XmlSyntaxError)`、`EntityNotAllowed(int)`、`DtdNotAllowed(int)`、`LimitExceeded(str)`、`OutOfMemory`（配合 `xmlErrorMessage`）。
- **节点类型常量**：`XML_NONE`（`-1`）、`XML_NODE_ELEMENT`（`1`）、`XML_NODE_TEXT`（`2`）、`XML_NODE_CDATA`（`3`）、`XML_NODE_COMMENT`（`4`）、`XML_NODE_PI`（`5`）。

| 分类 | API |
| --- | --- |
| **解析** | `parse`、`parseWithLimits`、`xmlDefaultLimits`、`xmlParseWithLimits` |
| **DOM 遍历与查询** | `XmlDoc`（`root` / `kind` / `parent` / `tag` / `nsPrefix` / `localName` / `resolveNs` / `firstChild` / `nextSibling` / `child` / `childCount` / `find` / `findFrom`） |
| **属性与值读取** | `hasAttr`、`attr`、`attrOr`、`attrInt`、`attrBool`、`text`、`textInto`、`textOf`、`intOf`、`boolOf` |
| **构建与格式化** | `XmlBuilder`（`decl` / `open` / `attr` / `attrInt` / `text` / `elem` / `emptyElem` / `close` / `finish`）、`xmlEscapeInto`、`xmlFormat` |
