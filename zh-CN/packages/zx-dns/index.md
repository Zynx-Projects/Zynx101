# `zx-dns`（`0.1.1`）：简介与 API 总览

> **包元数据**：版本 `0.1.1` · 适用 **`Zynx >= 0.6.0`**（`v0.8.0-alpha.1` 已验证） · 形态：单文件 `.zp` · **官方包依赖：`zx-core` `0.1.0`** · 隐式 `std/` 依赖：`std/net/net`、`std/core/mem`、`std/core/result`

`zx-dns` 是纯 Zynx 实现的 RFC 1035 / RFC 5452 IPv4 DNS 解析器，支持域名校验、查询报文编码、防循环/防前向压缩指针的 `decodeDnsName`/`decodeDnsARecord`、`CNAME` 链跟踪、`hosts`/`resolv.conf` 解析，以及 UDP 查询在 `TC=1` 截断时自动回退到 TCP 查询。返回 [官方包总览](../index.md) · [离线 `.zp` 指南](../guide.md)

## 1. 安装与导入

由于 `zx-dns` 依赖 `zx-core`，请同时安装或提供 `zx-core.zp` 与 `zx-dns.zp`：

```text
# 方式 A：zxpkg 安装
zxpkg install zx-core-0.1.0.zp --project --dir my_app --sha256 <sha256-core>
zxpkg install zx-dns-0.1.1.zp  --project --dir my_app --sha256 <sha256-dns>

# 方式 B：zynxc -L 直接加载（libs/ 下同时放 zx-core.zp 与 zx-dns.zp）
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

使用 `import "zx-dns" as zx_dns;` 导入。

## 2. 公开常量、配置与错误枚举

| 名称 | 说明 |
| --- | --- |
| `DNS_TYPE_A` / `DNS_TYPE_CNAME` / `DNS_TYPE_AAAA` | `1` / `5` / `28` |
| `DNS_CLASS_IN` / `DNS_DEFAULT_PORT` | `1` / `53` |
| `DNS_DEFAULT_TIMEOUT_MS` / `DNS_DEFAULT_RETRIES` | `2000` / `2` |
| `DNS_MAX_UDP_BYTES` / `DNS_MAX_TCP_BYTES` | `512` / `65535` |
| `DNS_MAX_NAME_LEN` / `DNS_MAX_LABEL_LEN` | `253` / `63` |
| `DNS_MAX_PTR_JUMPS` / `DNS_MAX_CNAME_CHAIN` | `16` / `8` |
| `DnsConfig` / `dnsConfigForServer(...)` | 自定义解析器地址、端口、超时、重试、TCP 回退与 `hosts` 开关 |
| `DnsError` | `InvalidName(str)`、`NoNameserver`、`NxDomain`、`ServFail`、`Refused`、`FormatError`、`NoRecord`、`Truncated`、`Timeout`、`BadPacket(str)`、`IoFailed(str)`、`OutOfMemory` |

## 3. 核心 API 速查

| 分类 | 函数 |
| --- | --- |
| **校验与报文编解码** | `isValidDnsName`、`encodeDnsQuery`、`decodeDnsName`、`decodeDnsARecord` |
| **本地配置与系统 DNS** | `parseHostsLine`、`lookupHostsFile`、`parseResolvConfV4`、`parseResolvConfFirstV4`、`systemNameservers`、`systemNameserver` |
| **网络查询与解析** | `queryDnsUdp`、`queryDnsTcp`、`resolveIpv4WithConfig`、`resolveIpv4WithServer`、`resolveIpv4` |

## 4. 下一步

- [基础教程：域名校验、报文编码与 `hosts`/`resolv.conf` 解析](basics.md)
- [进阶实战：压缩指针安全防御与 UDP→TCP 回环回退](advanced.md)
