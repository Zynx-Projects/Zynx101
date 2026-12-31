# `zx-dns` (`0.1.1`): Advanced Practice

> **Prerequisites**: Complete the [Basics Tutorial](basics.md) first.

## 1. Compression-Pointer Hardening & Fast Paths

`decodeDnsName` and `decodeDnsARecord` reject pointers into the 12-byte header, forward pointers, labels containing `.`, and `CNAME` cycles (RFC 1035 §4.1.4 and RFC 5452):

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

## 2. Automatic UDP→TCP Fallback

When a DNS server responds with `TC=1` (`DnsError::Truncated`), `resolveIpv4WithConfig` / `resolveIpv4WithServer` automatically retry over length-prefixed TCP when `cfg.tcpFallback == true` (the default).

Next: [`zx-crypto` (`0.1.1`) Overview & API Reference](../zx-crypto/index.md)
