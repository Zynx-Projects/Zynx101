# 21 TCP/UDP Networking, `std/math/entropy`, and `std/math/rand`

Write cross-platform TCP/UDP and Layer-2 socket programs with `std/net/net`, and keep ordinary PRNGs (`std/math/rand`) clearly separated from OS hardware entropy (`std/math/entropy`) (about 15 min). Prereq: [09 `Option`/`Result` & `try`](09-option-result-and-try.md), [12 `defer`, RAII & Located `panic`](12-defer-and-raii.md).

## 1. Run It First (PRNG Streams vs Hardware Entropy)

```zynx
import "std/io/console";
import "std/math/entropy";
import "std/core/mem";
import "std/math/rand";

fn main() => int {
    Rng r1 = rngFromSeed(42);
    Rng r2 = rngFromSeed(42);
    r2.jump(); // Advance 2^128 steps for a non-overlapping worker stream

    int a = r1.nextU64() & 0xFFFF;
    int b = r2.nextU64() & 0xFFFF;

    *int buf = allocArray<int>(4);
    buf[0] = 10; buf[1] = 20; buf[2] = 30; buf[3] = 40;
    []int cards = sliceFromParts<int>(buf, 4);
    shuffleSlice<int>(&r1, cards);

    int pick = 0;
    match choose<int>(&r1, cards) {
        Some(v) => { pick = v; },
        None => {},
    }
    free(buf as *u8);

    printf("a={} b={} pick={} entropy={}\n", a, b, pick, entropyBackendName());
    return 0;
}
```

Typical output (`a`, `b`, and `pick` are deterministic across Windows, Linux, and macOS; `entropy` reflects the host OS):

```text
a=... b=... pick=... entropy=windows:bcrypt-BCryptGenRandom
```

---

## 2. `std/net/net`: Cross-Platform Sockets & L2 Primitives

### 2.1 Platform Backends

`std/net/net` is the **lowest-level networking primitive layer** (raw sockets, TCP/UDP, `sockaddr`, socket options, `shutdown`, `poll`, L2 Ethernet/BPF, and stateless IP/CIDR/MAC value types) with zero hidden buffering, line reading, or DNS/HTTP/TLS logic. For fast application networking, use the official high-level wrapper [`zx-net`](../packages/zx-net/index.md) (more convenient and streamlined, with less low-level flexibility than `std/net/net`).

| Goal | Use | Why |
| --- | --- | --- |
| Custom protocols, raw L2 frames, exact `fd`/option/buffer control | **`std/net/net`** | Lowest-level primitives, no hidden buffering/allocations, maximum flexibility |
| Fast app networking, `"host:port"` DNS connect, `sendAll`/`recvExact`/`readLine`/`readAll`, socketless `MemPipe` tests | **`zx-net`** (`Zynx-Packages`) | High-level abstraction over `std/net/net` + `zx-dns`; easier to start with, less flexible than raw `std/net/net` |
| HTTP/HTTPS client or server | [`zx-http`](../packages/zx-http/index.md) | Built on top of `zx-net` and `zx-tls` |

| Platform | Implementation | Raw L2 Frames |
| --- | --- | --- |
| Windows x64 | Dynamically loads `ws2_32.dll` via `std/sys/ffi` (`WSAStartup`, `WSAPoll`, `ioctlsocket`) | Not built in (requires Npcap/NDIS driver) |
| Linux x64 (static ELF64) | Direct `linux_syscall6` kernel calls (no `glibc`, no dynamic linker) | `AF_PACKET` + `SOCK_RAW` (`CAP_NET_RAW` / root) |
| macOS ARM64 | `libSystem.B.dylib` (non-variadic `__fcntl` / `__ioctl` wrappers) | `/dev/bpfN` (root / `access_bpf`, BPF header prefix) |

### 2.2 Core Types & Functions

- **`TcpListener`** (RAII): `bindAndListen(a, b, c, d, port, backlog)`, `acceptFd()`, `rawFd()`, `setNonBlocking(enabled)`, `close()`.
- **`TcpStream`** (RAII): wraps a connected handle via `TcpStream(fd)` with `rawFd()`, `send(data)`, `recv(buf, maxLen)`, `setRecvTimeout(ms)`, `setSendTimeout(ms)`, `setNonBlocking(enabled)`, `close()`.
- **`UdpSocket`** (RAII): `bind(a, b, c, d, port)`, `sendTo(data, a, b, c, d, port)`, `recvFrom(buf, maxLen, srcOut, portOut)`, `setRecvTimeout(ms)`, `setNonBlocking(enabled)`, `close()`.
- **Connect & Parse**: `tcpConnectFd(a, b, c, d, port)`, `tcpConnectTimeout(a, b, c, d, port, timeoutMs)`, `parseIpv4("127.0.0.1")`, `encodeSockAddrV4`.
- **IPv6 & low-level socket-option helpers**: `afInet6()`, `encodeSockAddrV6`, `decodeSockAddr`, `tcpConnectV6`/`tcpConnectV6Timeout`, `setSocketReuseAddr`/`setSocketNoDelay`/`setSocketKeepAlive`, `shutdownSocket` (`SHUT_RD`/`SHUT_WR`/`SHUT_RDWR`), and `getSocketLocalAddr`/`getSocketPeerAddr`. Timeout options on 32-bit Linux now use the 8-byte `timeval` layout. High-level convenience/buffering helpers (`sendAll*`/`recvSome`/`recvExact`/`readLine`/`bind(str)`/`acceptStream`/`bindStr`/`localPort`/`tcpConnectSocketAddr`/`tcpConnectAddr`) have been removed from `std/net/net` and live in `zx-net`.
- **Portable Polling**: `PollFd { int fd; int events; int revents; }`, `pollFds(fds, timeoutMs)`, `pollOne(fd, events, timeoutMs)` with `POLL_IN`/`POLL_OUT`/`POLL_ERR`/`POLL_HUP`/`POLL_NVAL`.

> **TCP `send` may write fewer bytes than requested.** Always wrap writes in a loop (`sendAll`) in production code.

### 2.3 TCP Echo Snippet (with `sendAll` Loop)

```zynx
import "std/io/console";
import "std/core/mem";
import "std/net/net";

fn sendAll(*TcpStream s, str data) => bool {
    int off = 0;
    while off < data.len {
        str rem = str_from_parts(&data.ptr[off], data.len - off);
        int n = s.send(rem);
        if n <= 0 {
            return false;
        }
        off += n;
    }
    return true;
}

fn main() => int {
    TcpListener listener = TcpListener();
    match listener.bindAndListen(127, 0, 0, 1, 18080, 16) {
        Ok(_) => {},
        Err(_) => { return 1; },
    }
    int cfd = listener.acceptFd();
    if cfd < 0 {
        return 1;
    }
    TcpStream conn = TcpStream(cfd);
    conn.setRecvTimeout(2000);
    *u8 buf = alloc(1024);
    int got = conn.recv(buf, 1024);
    if got > 0 {
        sendAll(&conn, str_from_parts(buf, got));
    }
    free(buf);
    return 0;
}
```

### 2.4 Layer-2 Ethernet & BPF Primitives

- Types & constants: `MacAddr`, `EthHeader`, `ETH_HDR_LEN` (`14`), `ETH_TYPE_IPV4` (`0x0800`), `ETH_TYPE_ARP` (`0x0806`), `ETH_TYPE_IPV6` (`0x86DD`), `ETH_P_ALL` (`0x0003`).
- Helpers: `parseMac`, `encodeEthHeader`, `decodeEthHeader`, `ifaceIndex`, `ifaceMacAddr`.
- Raw L2 socket: `L2Socket` (`open(ifName, etherType)`, `sendFrame(frame, len)`, `recvFrame(buf, maxLen)`, `close()`).

```zynx
import "std/io/console";
import "std/core/mem";
import "std/net/net";

fn main() => int {
    MacAddr dst = MacAddr { b0: 0xFF, b1: 0xFF, b2: 0xFF, b3: 0xFF, b4: 0xFF, b5: 0xFF };
    MacAddr src = MacAddr { b0: 0x02, b1: 0x00, b2: 0x00, b3: 0x00, b4: 0x00, b5: 0x01 };
    match parseMac("02:00:00:00:00:01") {
        Ok(m) => { src = m; },
        Err(_) => { return 1; },
    }
    *u8 frame = allocZeroed<u8>(ETH_HDR_LEN);
    encodeEthHeader(frame, ETH_HDR_LEN, EthHeader { dst: dst, src: src, etherType: ETH_TYPE_ARP });
    match decodeEthHeader(frame, ETH_HDR_LEN) {
        Ok(h) => { printf("etherType=0x%x\n", h.etherType); },
        Err(_) => { free(frame); return 1; },
    }
    free(frame);
    return 0;
}
```

---

## 3. `std/math/entropy`: OS Hardware CSPRNG

Always use `std/math/entropy` for secrets, tokens, nonces, salts, and cryptographic seeds. It **never falls back to weak PRNGs**:

| Platform | Backend | `entropyBackendName()` |
| --- | --- | --- |
| Windows x64 | `bcrypt.dll` `BCryptGenRandom` (`BCRYPT_USE_SYSTEM_PREFERRED_RNG`) | `"windows:bcrypt-BCryptGenRandom"` |
| Linux x64 | `SYS_getrandom(318)`, falling back to `/dev/urandom` on `ENOSYS`/`EPERM` | `"linux:getrandom"` / `"linux:dev-urandom"` |
| macOS ARM64 | `libSystem.B.dylib` `arc4random_buf` | `"macos:libSystem-arc4random_buf"` |

Core API:

- `entropyBytes([]u8 out) => Result<int, EntropyError>` / `entropyBytesRaw(*u8 out, int len)`
- `entropyBytesOrPanic([]u8 out)` (calls `panic`, exit code `1`)
- `entropyU64() => Result<int, EntropyError>`
- `zeroSensitiveRaw(*u8 dst, int len)`: zeroes secret buffers before `free` (note: future optimizing backends will require a volatile barrier intrinsic).

```zynx
import "std/io/console";
import "std/math/entropy";
import "std/core/mem";

fn main() => int {
    *u8 key = allocZeroed<u8>(16);
    []u8 view = sliceFromParts<u8>(key, 16);
    match entropyBytes(view) {
        Ok(n) => {
            printf("read={} backend={}\n", n, entropyBackendName());
        },
        Err(_) => {
            zeroSensitiveRaw(key, 16);
            free(key);
            return 1;
        },
    }
    zeroSensitiveRaw(key, 16);
    free(key);
    return 0;
}
```

---

## 4. `std/math/rand`: Fast Non-Crypto PRNG & Device Entropy Bridges

> **Security Warning**: `SplitMix64` and `Rng` (`Xoshiro256**`) are **NOT cryptographically secure**. Never use them for keys, tokens, nonces, salts, or passwords. For cryptographic primitives, see [`zx-crypto`](../packages/zx-crypto/index.md) and [04 Randomness & Cryptography Recipes](../guides/04-crypto-and-random-recipes.md).

| Tier | API | Use Case |
| --- | --- | --- |
| Deterministic PRNG | `SplitMix64` (`splitMix64New`/`splitMix64Next`), `Rng` (`rngFromSeed`/`rngFromState`) | Simulations, tests, games, randomized algorithms (identical across OSes) |
| `Rng` methods | `nextU64`, `nextBool`, `nextFloat`, `nextFloatRange`, `nextIntBound`, `nextIntRange`, `fillBytes`, `fillBytesRaw`, `jump()` | Unbiased rejection-sampled ranges & `2^128`-step independent streams |
| Collection helpers | `shuffleSlice<T>`, `shuffleRaw<T>`, `choose<T>` | In-place Fisher-Yates shuffle and uniform pick |
| Device entropy bridges | `deviceEntropySource`, `deviceRandomBytes`, `deviceRandomBytesOrPanic`, `deviceRandomU64`, `deviceRandomIntRange`, `rngFromDevice` (`rngFromOs`) | Direct delegation to `std/math/entropy`, zero weak fallback |
| Global default PRNG | `randU64`, `randBool`, `randFloat`, `randIntBound`, `randIntRange` | `Lock`-guarded, lazily OS-seeded (still non-cryptographic) |

<details>
<summary>Deeper: Why doesn't <code>std/math/rand</code> emit <code>RDRAND</code> / <code>RDSEED</code> / <code>RNDR</code> directly?</summary>

Delegating to the OS CSPRNG via `std/math/entropy` stays portable (Apple M1 does not guarantee `RNDR`), mixes multiple kernel/hardware entropy sources, and propagates failures cleanly via `Result`. If you explicitly need a target-specific instruction, see `@asm` in [22 C ABI, `ffi_call_abi` & `@asm` Inline Assembly](22-ffi-and-inline-asm.md).

</details>

## Next Step

- Load dynamic libraries, pass mixed float/int C arguments, and write `@asm` blocks → [22 C ABI, `ffi_call_abi` & `@asm` Inline Assembly](22-ffi-and-inline-asm.md)
- Jump straight to crypto/random recipes → [04 Randomness & Cryptography Recipes](../guides/04-crypto-and-random-recipes.md)
