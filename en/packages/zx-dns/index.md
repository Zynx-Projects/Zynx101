# `zx-dns` (`0.2.0`): Overview & API Reference

> **Package metadata**: Version `0.2.0` · Requires **`Zynx >= 0.7.0 <1.0.0`** · Layout: single-file `.zp` · **Package dep: `zx-core` `0.1.0`** · Implicit `std/` deps: `std/net/net`, `std/core/mem`, `std/core/result`

`zx-dns` is a pure-Zynx RFC 1035 / RFC 5452 DNS resolver. Building on `0.1.1` IPv4 lookups, **`0.2.0` adds AAAA (IPv6), dual-stack `resolveHost`, and `dnsListNameservers`**, alongside hardened `decodeDnsName`/`decodeDnsARecord` (defending against header/forward/cyclic compression pointers), `CNAME` following, `hosts`/`resolv.conf` parsing, and UDP queries with automatic TCP fallback on `TC=1`. Back to [Official Packages Overview](../index.md) · [Offline `.zp` Guide](../guide.md)

## 1. Install & Import

Because `zx-dns` depends on `zx-core`, provide both `zx-core.zp` and `zx-dns.zp`:

```text
# Option A: zxpkg install
zxpkg install zx-core-0.1.0.zp --project --dir my_app --sha256 <sha256-core>
zxpkg install zx-dns-0.2.0.zp  --project --dir my_app --sha256 <sha256-dns>

# Option B: zynxc -L direct load (both zx-core.zp and zx-dns.zp inside libs/)
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

Import as `import "zx-dns" as zx_dns;`.

## 2. Constants, Config & Error Enum

| Name | Description |
| --- | --- |
| `DNS_TYPE_A` / `DNS_TYPE_CNAME` / `DNS_TYPE_AAAA` | `1` / `5` / `28` |
| `DNS_CLASS_IN` / `DNS_DEFAULT_PORT` | `1` / `53` |
| `DNS_DEFAULT_TIMEOUT_MS` / `DNS_DEFAULT_RETRIES` | `2000` / `2` |
| `DNS_MAX_UDP_BYTES` / `DNS_MAX_TCP_BYTES` | `512` / `65535` |
| `DNS_MAX_NAME_LEN` / `DNS_MAX_LABEL_LEN` | `253` / `63` |
| `DNS_MAX_PTR_JUMPS` / `DNS_MAX_CNAME_CHAIN` | `16` / `8` |
| `DnsConfig` / `dnsConfigForServer(...)` | Explicit server, port, timeout, retry, TCP fallback, and hosts flags |
| `DnsError` | `InvalidName(str)`, `NoNameserver`, `NxDomain`, `ServFail`, `Refused`, `FormatError`, `NoRecord`, `Truncated`, `Timeout`, `BadPacket(str)`, `IoFailed(str)`, `OutOfMemory` |

## 3. Public API Summary

| Area | Functions |
| --- | --- |
| **Validation & wire codecs** | `isValidDnsName`, `encodeDnsQuery`, `decodeDnsName`, `decodeDnsARecord`, `decodeDnsAAAARecord` (`0.2.0`) |
| **Hosts & system nameservers** | `parseHostsLine`, `lookupHostsFile`, `parseResolvConfV4`, `parseResolvConfFirstV4`, `systemNameservers`, `systemNameserver`, `dnsListNameservers` (`0.2.0`) |
| **Queries & resolution** | `queryDnsUdp`, `queryDnsTcp`, `resolveIpv4WithConfig`, `resolveIpv4WithServer`, `resolveIpv4`, `resolveIpv6WithConfig`, `resolveIpv6`, `resolveHost` (`0.2.0` dual-stack) |

## 4. Next Steps

- [Basics: Name Validation, Query Encoding & `hosts`/`resolv.conf`](basics.md)
- [Advanced: Compression-Pointer Hardening & UDP→TCP Fallback](advanced.md)
