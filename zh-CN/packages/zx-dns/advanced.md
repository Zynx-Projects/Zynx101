# `zx-dns`（`0.1.1`）：进阶实战

> **前置条件**：已阅读 [基础教程](basics.md)。

## 1. 压缩指针安全防御与 `localhost` / 字面量快路径

`decodeDnsName` 与 `decodeDnsARecord` 拒绝指向 12 字节报头内的指针、前向指针、嵌入 `.` 的非法标签以及 `CNAME` 环（遵循 RFC 1035 §4.1.4 与 RFC 5452）：

```zynx
// requires-pkg: zx-core, zx-dns
import "std/io/console";
import "std/core/mem";
import "std/core/result";
import "std/net/net";
import "zx-dns" as zx_dns;

fn main() => int {
    *u8 bad = allocZeroed<u8>(64);
    *u8 out = allocZeroed<u8>(64);
    if bad == null || out == null {
        if bad != null { free(bad); }
        if out != null { free(out); }
        return 1;
    }
    defer free(bad);
    defer free(out);

    // Header pointer (0xC0 0x00) must be rejected
    bad[12] = 0xC0;
    bad[13] = 0x00;
    bool rejectedHdr = match zx_dns::decodeDnsName(bad, 14, 12, out, 64) {
        Ok(_) => false,
        Err(_) => true,
    };

    // Fast paths: localhost and IPv4 literal (RFC 5737)
    Ipv4Addr lo = match zx_dns::resolveIpv4("localhost") {
        Ok(ip) => ip,
        Err(_) => { return 1; },
    };
    Ipv4Addr lit = match zx_dns::resolveIpv4("198.51.100.42") {
        Ok(ip) => ip,
        Err(_) => { return 1; },
    };
    printf("rejected_hdr={} lo={}.{}.{}.{} lit={}.{}.{}.{}\n",
        rejectedHdr,
        lo.a as int, lo.b as int, lo.c as int, lo.d as int,
        lit.a as int, lit.b as int, lit.c as int, lit.d as int);
    return 0;
}
```

## 2. UDP 截断自动回退 TCP

当 DNS 服务端返回 `TC=1`（`DnsError::Truncated`）时，`resolveIpv4WithConfig` / `resolveIpv4WithServer` 在 `cfg.tcpFallback == true`（默认开启）时自动使用带 2 字节大端长度前缀的 TCP 查询重发同一请求。

下一步：[`zx-crypto`（`0.1.1`）简介与 API 总览](../zx-crypto/index.md)
