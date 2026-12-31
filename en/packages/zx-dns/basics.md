# `zx-dns` (`0.1.1`): Basics Tutorial

> **Prerequisites**: Both `zx-core.zp` and `zx-dns.zp` installed or passed via `-L` (see [Overview & API Reference](index.md)).

## 1. Hostname Validation, Query Encoding & `hosts`/`resolv.conf`

```zynx
// requires-pkg: zx-core, zx-dns
import "std/io/console";
import "std/core/mem";
import "std/core/result";
import "std/net/net";
import "zx-dns" as zx_dns;

fn main() => int {
    printf("valid={} invalid={}\n",
        zx_dns::isValidDnsName("sub-1.example.com."),
        zx_dns::isValidDnsName("bad..name"));

    *u8 q = allocZeroed<u8>(512);
    if q == null { return 1; }
    defer free(q);

    int qlen = match zx_dns::encodeDnsQuery("a.io", 0x1234, zx_dns::DNS_TYPE_A, q, 512) {
        Ok(n) => n,
        Err(_) => { return 1; },
    };
    printf("query_len={}\n", qlen);

    Ipv4Addr h = match zx_dns::parseHostsLine("192.0.2.40 api.local ALIAS.LOCAL # comment", "alias.local") {
        Ok(v) => v,
        Err(_) => { return 1; },
    };
    Ipv4Addr ns = match zx_dns::parseResolvConfFirstV4("# c\nnameserver 192.0.2.53\n") {
        Ok(v) => v,
        Err(_) => { return 1; },
    };
    printf("host={}.{}.{}.{} ns={}.{}.{}.{}\n",
        h.a as int, h.b as int, h.c as int, h.d as int,
        ns.a as int, ns.b as int, ns.c as int, ns.d as int);
    return 0;
}
```

Next: [Advanced: Compression-Pointer Hardening & `resolveIpv4`](advanced.md)
