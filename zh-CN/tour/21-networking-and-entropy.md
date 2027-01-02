# 21 TCP/UDP 网络与 `std/math/entropy`、`std/math/rand`

用不依赖外部库的 `std/net/net` 写跨平台 TCP/UDP 与 L2 套接字程序，并把普通 PRNG（`std/math/rand`）和 OS 熵源（`std/math/entropy`）分清楚。预计 15 分钟，前置：[09 `Option`/`Result` 与 `try`](09-option-result-and-try.md)、[12 `defer`、RAII 与定位 `panic`](12-defer-and-raii.md)。

## 1. 先跑一个完整示例（非密码学 PRNG vs 硬件熵源）

下面这段代码直接可运行，演示 `std/math/rand` 的确定性流、`jump()` 分流、`shuffleSlice`/`choose`，以及 `std/math/entropy` 的 OS CSPRNG 标识：

```zynx
import "std/io/console";
import "std/math/entropy";
import "std/core/mem";
import "std/math/rand";

fn main() => int {
    Rng r1 = rngFromSeed(42);
    Rng r2 = rngFromSeed(42);
    r2.jump(); // 前进 2^128 步，生成互不重叠的独立流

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

典型输出（给定相同种子时，`a`/`b`/`pick` 在三大平台结果一致，`entropy` 随宿主 OS 变化）：

```text
a=... b=... pick=... entropy=windows:bcrypt-BCryptGenRandom
```

---

## 2. `std/net/net`：跨平台 Socket 与 L2 原语

### 2.1 三端后端差异

`std/net/net` 是**最底层网络原语层**（原始套接字、TCP/UDP、`sockaddr`、选项、`shutdown`、`poll`、L2 以太网/BPF 与无状态 IP/CIDR/MAC 值类型），没有隐藏缓冲、行读取或 DNS/HTTP/TLS 封装；需要快速写网络应用时，改用官方高层抽象包 [`zx-net`](../packages/zx-net/index.md)（封装更方便、更省心，但灵活性不如 `std/net/net`）。

| 场景 | 选哪个 | 理由 |
| --- | --- | --- |
| 自定义协议、原始以太网帧/L2、精细控制 `fd`/选项/缓冲区 | **`std/net/net`** | 最底层原语，零隐藏分配或缓冲，灵活性最高 |
| 快速开发网络应用、`"host:port"` 域名直连、`sendAll`/`recvExact`/`readLine`/`readAll`、无 socket 测试（`MemPipe`） | **`zx-net`**（`Zynx-Packages`） | 基于 `std/net/net` + `zx-dns` 的高层抽象，上手更快，但灵活性低于 `std/net/net` |
| HTTP/HTTPS 客户端或服务端 | [`zx-http`](../packages/zx-http/index.md) | 建立在 `zx-net` 与 `zx-tls` 之上 |

| 平台 | 实现路径 | L2 原始帧支持 |
| --- | --- | --- |
| Windows x64 | 通过 `std/sys/ffi` 动态加载 `ws2_32.dll`（`WSAStartup`、`WSAPoll`、`ioctlsocket`） | 无内置（需 Npcap/NDIS 驱动） |
| Linux x64（静态 ELF64） | 直连内核 `linux_syscall6`（零 `glibc`、零动态链接器） | `AF_PACKET` + `SOCK_RAW`（需 `CAP_NET_RAW`/root） |
| macOS ARM64 | `libSystem.B.dylib`（采用非变参 `__fcntl` / `__ioctl` 包装） | `/dev/bpfN`（需 root 或 `access_bpf`，读带 BPF 头） |

### 2.2 核心类与函数

- **`TcpListener`**（RAII）：`bindAndListen(a, b, c, d, port, backlog)`、`acceptFd()`、`rawFd()`、`setNonBlocking(enabled)`、`close()`。
- **`TcpStream`**（RAII）：`TcpStream(fd)` 接管连接描述符；提供 `rawFd()`、`send(data)`、`recv(buf, maxLen)`、`setRecvTimeout(ms)`、`setSendTimeout(ms)`、`setNonBlocking(enabled)`、`close()`。
- **`UdpSocket`**（RAII）：`bind(a, b, c, d, port)`、`sendTo(data, a, b, c, d, port)`、`recvFrom(buf, maxLen, srcOut, portOut)`、`setRecvTimeout(ms)`、`setNonBlocking(enabled)`、`close()`。
- **连接与解析**：`tcpConnectFd(a, b, c, d, port)`、`tcpConnectTimeout(a, b, c, d, port, timeoutMs)`、`parseIpv4("127.0.0.1")`、`encodeSockAddrV4`。
- **IPv6 与常用底层选项**：`afInet6()`、`encodeSockAddrV6`、`decodeSockAddr`、`tcpConnectV6`/`tcpConnectV6Timeout`、`setSocketReuseAddr`/`setSocketNoDelay`/`setSocketKeepAlive`、`shutdownSocket`（`SHUT_RD`/`SHUT_WR`/`SHUT_RDWR`）、`getSocketLocalAddr`/`getSocketPeerAddr`；32 位 Linux 上的超时选项也修正为 8 字节 `timeval`。高层缓冲与便利封装（`sendAll*`/`recvSome`/`recvExact`/`readLine`/`bind(str)`/`acceptStream`/`bindStr`/`localPort`/`tcpConnectSocketAddr`/`tcpConnectAddr`）已从 `std/net/net` 移除，统一归入 `zx-net`。
- **可移植就绪等待**：`PollFd { int fd; int events; int revents; }`、`pollFds(fds, timeoutMs)`、`pollOne(fd, events, timeoutMs)`，标志位 `POLL_IN`/`POLL_OUT`/`POLL_ERR`/`POLL_HUP`/`POLL_NVAL`。

> **`send` 可能只写出一部分字节！** 生产代码应使用循环 `sendAll` 辅助函数保证完整发送，而不是假设单次 `stream.send(msg)` 会写完所有字节。

### 2.3 TCP 回显片段（含 `sendAll` 循环）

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

### 2.4 L2 以太网与 BPF 原语

`std/net/net` 还导出了用于数据包编解码与链路层收发的原语：

- 类型与常量：`MacAddr`、`EthHeader`、`ETH_HDR_LEN`（`14`）、`ETH_TYPE_IPV4`（`0x0800`）、`ETH_TYPE_ARP`（`0x0806`）、`ETH_TYPE_IPV6`（`0x86DD`）、`ETH_P_ALL`（`0x0003`）。
- 解析与查询：`parseMac`、`encodeEthHeader`、`decodeEthHeader`、`ifaceIndex`、`ifaceMacAddr`。
- 原始套接字类：`L2Socket`（`open(ifName, etherType)`、`sendFrame(frame, len)`、`recvFrame(buf, maxLen)`、`close()`）。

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

## 3. `std/math/entropy`：操作系统硬件熵源（CSPRNG）

需要密钥、令牌、nonce、盐值或密码学种子时，必须使用 `std/math/entropy`（绝不回退到弱 PRNG）：

| 平台 | 后端 | 返回自 `entropyBackendName()` |
| --- | --- | --- |
| Windows x64 | `bcrypt.dll` `BCryptGenRandom`（`BCRYPT_USE_SYSTEM_PREFERRED_RNG`） | `"windows:bcrypt-BCryptGenRandom"` |
| Linux x64 | `SYS_getrandom(318)`；遇到 `ENOSYS`/`EPERM` 回退 `/dev/urandom` | `"linux:getrandom"` / `"linux:dev-urandom"` |
| macOS ARM64 | `libSystem.B.dylib` `arc4random_buf` | `"macos:libSystem-arc4random_buf"` |

核心 API：

- `entropyBytes([]u8 out) => Result<int, EntropyError>` / `entropyBytesRaw(*u8 out, int len)`
- `entropyBytesOrPanic([]u8 out)`（失败则 `panic` 退出 `1`）
- `entropyU64() => Result<int, EntropyError>`
- `zeroSensitiveRaw(*u8 dst, int len)`：用完敏感缓冲后立即清零（注：当前为逐字节清零，未来更激进优化后端需配套易失写入屏障）。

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

## 4. `std/math/rand`：高速非密码学 PRNG 与设备熵桥接

> **安全警示**：`SplitMix64` 与 `Rng`（`Xoshiro256**`）**不是密码学安全的 PRNG**！严禁用于密钥、令牌、nonce、盐值或密码。密码学原语请前往 [`zx-crypto`](../packages/zx-crypto/index.md) 与 [04 随机数与密码学任务配方](../guides/04-crypto-and-random-recipes.md)。

| 层级 | API | 用途 |
| --- | --- | --- |
| 确定性 PRNG | `SplitMix64`（`splitMix64New` / `splitMix64Next`）、`Rng`（`rngFromSeed` / `rngFromState`） | 模拟、测试、游戏、随机化算法（三端结果完全一致） |
| `Rng` 方法 | `nextU64` / `nextBool` / `nextFloat` / `nextFloatRange` / `nextIntBound` / `nextIntRange` / `fillBytes` / `fillBytesRaw` / `jump()` | 无偏拒绝采样区间整数、`2^128` 步独立子流 |
| 泛型辅助 | `shuffleSlice<T>`、`shuffleRaw<T>`、`choose<T>` | Fisher-Yates 原地洗牌与均匀抽样 |
| 设备熵转发 | `deviceEntropySource`、`deviceRandomBytes`、`deviceRandomBytesOrPanic`、`deviceRandomU64`、`deviceRandomIntRange`、`rngFromDevice`（别名 `rngFromOs`） | 直连 `std/math/entropy`，无弱种子回退 |
| 全局默认 PRNG | `randU64`、`randBool`、`randFloat`、`randIntBound`、`randIntRange` | `Lock` 保护、首次使用自动由 OS 熵源播种子（仍属非密码学 PRNG） |

<details>
<summary>深入：为何不直接生成 <code>RDRAND</code> / <code>RDSEED</code> / <code>RNDR</code>？</summary>

`std/math/rand` 统一走 `std/math/entropy` 调用 OS 硬件熵池，而不是直接生成 CPU 指令：一方面 Apple M1 等平台不保证支持 `RNDR`；另一方面 OS CSPRNG 已融合多种硬件与内核熵源并负责错误传播。如果确实需要，可以通过 [22 C ABI、`ffi_call_abi` 与 `@asm` 内联汇编](22-ffi-and-inline-asm.md) 里的 `@asm` 块自己调用，并自行承担可移植性与 CPU 特性检测。

</details>

## 下一站

- 调用动态库、传递混合浮点参数与编写 `@asm` 内联汇编 → [22 C ABI、`ffi_call_abi` 与 `@asm` 内联汇编](22-ffi-and-inline-asm.md)
- 按任务查阅随机数与密码学配方 → [04 随机数与密码学任务配方](../guides/04-crypto-and-random-recipes.md)
