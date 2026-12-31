# 20 并发、`Channel<T>`、`std/sync/poll` 与 `async`/`await`

> **一句话定位**：掌握原语同步、OS 线程、带析构泛型 `Channel<T>`、`epoll`/`IOCP`/`kqueue` 事件多路复用，以及上下文无栈 `async fn`/`.await` 状态机。 · **预计耗时**：20 分钟 · **前置**：[12 `defer`、RAII 与定位 `panic`](12-defer-and-raii.md)、[17 `Rc`/`Arc` 与 `Weak`](17-rc-arc-and-weak.md)

## 1. 先跑一个完整示例（`async fn` + `Reactor` + `Channel<T>`）

Zynx 的 `async fn` 与 `.await` 是**上下文语法**（编译器仍维持 **43 个关键字**，不占用保留字），由编译器降级为零堆分配的无栈状态机结构体。先看一段直接可运行的最小闭环：

```zynx
import "std/sync/async";
import "std/io/console";
import "std/core/mem";
import "std/sync/poll";

int gWakeCount = 0;

fn countWake(*u8 raw) => void {
    gWakeCount += 1;
}

async fn leafAdd(int a, int b) => int {
    int x = yieldOnce(a).await;
    int y = yieldOnce(b).await;
    return x + y;
}

async fn outerCalc(int base) => int {
    int s = leafAdd(base, 20).await;
    int t = yieldOnce(s + 5).await;
    return t * 2;
}

struct ReactorTask {
    int step;
    int total;
}

fn tickTask(*u8 raw) => bool {
    *ReactorTask t = raw as *ReactorTask;
    t.step += 1;
    t.total += t.step;
    return t.step >= 3;
}

fn main() => int {
    Waker w = Waker { wakeFn: countWake, data: null };
    outerCalc__Future fut = outerCalc(10);
    int result = -1;
    int polls = 0;
    while polls < 10 {
        polls += 1;
        match outerCalc__poll(&fut, &w) {
            Ready(v) => {
                result = v;
                break;
            },
            Pending => {},
        }
    }

    Reactor r = Reactor();
    PollEvent ev0 = PollEvent { token: 0, events: 0 };
    []PollEvent evs = sliceFromParts<PollEvent>(&ev0, 1);
    bool posted = r.postWake(99);
    int got = if posted { r.waitEvents(evs, 500) } else { 0 };

    ReactorTask rt = ReactorTask { step: 0, total: 0 };
    r.spawn(tickTask, &rt as *u8);
    int rounds = r.runUntilIdle();

    printf("result={} polls={} wakes={} backend={} ev={} rounds={}\n",
        result, polls, gWakeCount, r.backendName(), got, rounds);
    return 0;
}
```

预计输出（Windows x64 上 `backend=iocp`；Linux 为 `epoll`；macOS 为 `kqueue`）：

```text
result=70 polls=4 wakes=3 backend=iocp ev=1 rounds=3
```

**动手试一试**：把 `outerCalc(10)` 改为 `outerCalc(5)`，预测 `result` 会变成 `(5 + 20 + 5) * 2 = 60`；再观察 `polls` 始终是 `4`（3 次 `Pending` 挂起 + 1 次 `Ready`）。

---

## 2. 同步原语（`std/sync/sync`）与 OS 线程（`std/sync/thread`）

### 2.1 `AtomicInt`、`Mutex`、RAII `Lock` 与 `WaitGroup`

`std/sync/sync` 提供跨平台无锁原子计数、互斥锁、词法作用域自动解锁守卫 `Lock` 与 `WaitGroup`：

| 类型 / 函数 | 作用 |
| --- | --- |
| `AtomicInt` | 64 位原子整数结构体 |
| `atomicNew` / `atomicLoad` / `atomicStore` / `atomicFetchAdd` / `atomicCompareExchange` | `camelCase` 原子操作（同时保留 `atomic_new`、`atomic_load`、`atomic_fetch_add`、`atomic_compare_exchange` 薄封装） |
| `ORDER_RELAXED` / `ORDER_ACQUIRE` / `ORDER_RELEASE` / `ORDER_SEQ_CST` | 已导出的内存序常量；**当前后端实现统一提供顺序一致（seq-cst）语义** |
| `Mutex` + `mutex_new` / `mutex_try_lock` / `mutex_lock` / `mutex_unlock` | 原子 CAS + 自旋退避互斥锁 |
| `Lock(&mu)` | **RAII 守卫类**：构造加锁，`~Lock()` 离开词法作用域时自动解锁 |
| `WaitGroup` + `wg_new` / `wg_add` / `wg_done` / `wg_wait` | 协调多个工作线程完成 |

```zynx
import "std/io/console";
import "std/sync/sync";
import "std/sync/thread";

struct WorkerCtx {
    *AtomicInt total;
    *Mutex mu;
    *WaitGroup wg;
    int delta;
}

fn worker(*u8 raw) => void {
    *WorkerCtx ctx = raw as *WorkerCtx;
    atomicFetchAdd(ctx.total, ctx.delta);
    {
        Lock _guard = Lock(ctx.mu);
        // 临界区：离开块作用域时自动调用 mutex_unlock
    }
    wg_done(ctx.wg);
}

fn main() => int {
    AtomicInt total = atomicNew(0);
    Mutex mu = mutex_new();
    WaitGroup wg = wg_new();
    wg_add(&wg, 2);

    WorkerCtx c1 = WorkerCtx { total: &total, mu: &mu, wg: &wg, delta: 15 };
    WorkerCtx c2 = WorkerCtx { total: &total, mu: &mu, wg: &wg, delta: 27 };
    Thread t1 = spawn_thread(worker, &c1 as *u8);
    Thread t2 = spawn_thread(worker, &c2 as *u8);
    wg_wait(&wg);
    join_thread(t1);
    join_thread(t2);

    printf("total={}\n", atomicLoad(&total));
    return 0;
}
```

### 2.2 平台线程后端

`std/sync/thread` 暴露 `Thread`、`spawn_thread(entry, arg)`、`join_thread(t)`，底层直连 OS 原生线程 API：

- **Windows x64**：`CreateThread`
- **Linux x64（静态 ELF64）**：`clone`（标志位 `0x250F00`）+ `futex`
- **macOS ARM64**：`pthread`

> **注意**：`worker` 参数为裸指针 `*u8`，调用方必须保证 `WorkerCtx` 在 `join_thread` 完成前一直存活（切勿传递提前销毁的局部栈地址）。

---

## 3. 泛型 RAII 有界通道 `Channel<T>`

`std/sync/async` 提供线程安全的有界环形缓冲通道 `Channel<T>`：

- 构造：`Channel<T>(capacity)`（最小容量为 `1`）。
- 发送/接收：`trySend(item)`、`send(item)`、`tryRecv()`、`recv()`、`close()`、`isClosed()`、`len()`、`capacity()`。
- **确定性析构**：`~Channel()` 会对环形缓冲区中所有未读取的元素调用 `dropInPlace<T>` 并释放底层内存。

```zynx
import "std/sync/async";
import "std/io/console";

fn main() => int {
    Channel<int> ch = Channel<int>(4);
    ch.trySend(10);
    ch.trySend(20);
    ch.close();

    int sum = 0;
    while true {
        match ch.recv() {
            Some(v) => { sum += v; },
            None => { break; },
        }
    }
    printf("sum={} closed={}\n", sum, ch.isClosed());
    return 0;
}
```

预计输出：

```text
sum=30 closed=true
```

> `Channel<T>` 是带 `~Channel()` 的 Move-Only 类（默认 `E0248` 保护）。跨线程共享时请通过 `*Channel<T>` 指针（确保生命周期覆盖线程运行）或 `Arc<Channel<T>>` 传递，详见 [02 所有权决策树](../effective/02-ownership-and-borrowing.md)。

---

## 4. 跨平台多路复用（`std/sync/poll::Poller`）

`std/sync/poll::Poller` 封装三大操作系统事件多路复用器，并在 `~Poller()` 中自动关闭句柄：

| 平台 | 后端（`backendName()`） | 底层机制 |
| --- | --- | --- |
| Linux x64（静态 ELF64） | `"epoll"` | `epoll_create1` / `epoll_ctl` / `epoll_wait` + `eventfd2`（`linux_syscall6`） |
| Windows x64 | `"iocp"` | `CreateIoCompletionPort` / `GetQueuedCompletionStatus` / `PostQueuedCompletionStatus` |
| macOS ARM64 | `"kqueue"` | `kqueue` / `kevent`（`EVFILT_USER` 唤醒） |

核心标志与结构：

- 标志常量：`POLL_READ`（`1`）、`POLL_WRITE`（`2`）、`POLL_ERROR`（`4`）、`POLL_HUP`（`8`）。
- 事件结构体：`PollEvent { int token; int events; }`。
- 方法：`isValid()`、`backendName()`、`add(fd, token, interests)`、`modify(fd, token, interests)`、`remove(fd)`、`post(token, events)`、`wait(outSlice, timeoutMs)`、`close()`。

```zynx
import "std/io/console";
import "std/core/mem";
import "std/sync/poll";

fn main() => int {
    Poller p = Poller();
    bool ok = p.isValid() && p.post(42, POLL_READ);
    PollEvent ev = PollEvent { token: 0, events: 0 };
    []PollEvent buf = sliceFromParts<PollEvent>(&ev, 1);
    int n = if ok { p.wait(buf, 500) } else { -1 };
    printf("backend={} n={} token={} flags={}\n", p.backendName(), n, ev.token, ev.events);
    return 0;
}
```

---

## 5. `async fn` / `.await` 状态机与控制流

### 5.1 降级约定

编译器在语义检查后通过 `async_lower.zx` 将每个 `async fn name(...) => R` 降级为三件普通符号：

1. 状态机结构体：`<name>__Future`（含 `int state` 与显式声明的局部变量/子 future 字段）。
2. 零值构造器：`<name>__zero() => <name>__Future`。
3. 轮询函数：`<name>__poll(*<name>__Future self, *Waker waker) => Poll<R>`（完成时 `self.state == -1`）。

配套原语（位于 `std/sync/async`）：

- `Poll<T>`：`Ready(T)` | `Pending`。
- `Waker { fn(*u8) => void wakeFn; *u8 data; }`、`wakerWake(*Waker)`、`noopWake`、`noopWaker()`。
- `YieldOnce` 与 `yieldOnce(int value)`：第一次轮询调用 `wakerWake` 并返回 `Pending`，第二次返回 `Ready(value)`。
- **`Reactor`（RAII）**：封装 `Poller` 与任务队列，提供 `isValid`/`backendName`/`registerFd`/`unregisterFd`/`postWake`/`waitEvents`/`spawn`/`runUntilIdle`/`close`。
- **轻量旧版 `Executor`**：纯轮询结构体（`exec_new` / `exec_spawn` / `exec_run` / `exec_free`），不绑定 OS 事件等待。

### 5.2 `void`、顶层 `defer` 与分支/循环中的 `.await`

`v0.8.0-alpha.1` 支持 `void` 返回类型、跨越 `.await` 与早返回的**顶层 LIFO `defer`**，以及在 `if`/`else if`/`else`/`while`/`loop`（含 `break`/`continue`）内部挂起：

```zynx
import "std/sync/async";
import "std/io/console";

fn appendDigit(*int log, int d) => void {
    *log = *log * 10 + d;
}

async fn stepVoid(*int log) => void {
    yieldOnce(1).await;
    appendDigit(log, 1);
}

async fn withDefers(*int log, bool early) => int {
    defer appendDigit(log, 8);
    int v = yieldOnce(5).await;
    defer appendDigit(log, 7);
    if early {
        return v + 1;
    }
    int w = yieldOnce(6).await;
    return v + w;
}

async fn sumWhile(int n) => int {
    int i = 1;
    int acc = 0;
    while i <= n {
        int cur = yieldOnce(i).await;
        if cur % 2 == 0 {
            int bonus = yieldOnce(cur).await;
            acc += bonus * 10;
        } else {
            acc += cur;
        }
        i += 1;
    }
    return acc;
}

async fn loopBreakCont() => int {
    int i = 0;
    int acc = 0;
    loop {
        i += 1;
        if i == 2 {
            yieldOnce(0).await;
            continue;
        }
        if i == 5 {
            break;
        }
        int x = yieldOnce(i).await;
        acc += x;
    }
    return acc;
}

fn driveVoid(*stepVoid__Future f, *Waker w) => int {
    int p = 0;
    while p < 20 {
        p += 1;
        match stepVoid__poll(f, w) {
            Ready(_) => { return p; },
            Pending => {},
        }
    }
    return -1;
}

fn driveDefers(*withDefers__Future f, *Waker w) => int {
    int p = 0;
    while p < 20 {
        p += 1;
        match withDefers__poll(f, w) {
            Ready(v) => { return v; },
            Pending => {},
        }
    }
    return -1;
}

fn driveWhile(*sumWhile__Future f, *Waker w) => int {
    int p = 0;
    while p < 40 {
        p += 1;
        match sumWhile__poll(f, w) {
            Ready(v) => { return v; },
            Pending => {},
        }
    }
    return -1;
}

fn driveLoop(*loopBreakCont__Future f, *Waker w) => int {
    int p = 0;
    while p < 40 {
        p += 1;
        match loopBreakCont__poll(f, w) {
            Ready(v) => { return v; },
            Pending => {},
        }
    }
    return -1;
}

fn main() => int {
    Waker w = noopWaker();
    int log1 = 0;
    stepVoid__Future f1 = stepVoid(&log1);
    int p1 = driveVoid(&f1, &w);

    int log2 = 0;
    withDefers__Future f2 = withDefers(&log2, true);
    int r2 = driveDefers(&f2, &w);

    int log3 = 0;
    withDefers__Future f3 = withDefers(&log3, false);
    int r3 = driveDefers(&f3, &w);

    sumWhile__Future f4 = sumWhile(4);
    int r4 = driveWhile(&f4, &w);

    loopBreakCont__Future f5 = loopBreakCont();
    int r5 = driveLoop(&f5, &w);

    printf("void_p={} log1={} early={} log2={} full={} log3={} while={} loop={}\n",
        p1, log1, r2, log2, r3, log3, r4, r5);
    return 0;
}
```

预计输出：

```text
void_p=2 log1=1 early=6 log2=78 full=11 log3=78 while=64 loop=8
```

---

## 6. 编译期拦截与当前边界

### 6.1 `E0250` 反例

`main` 不能声明为 `async fn`：

```zynx
// expect-error: E0250
async fn main() => int {
    return 0;
}
```

`.await` 只能出现在 `async fn` 内部（直接语句、带显式类型的局部初始化、赋值右值或 `return`）：

```zynx
// expect-error: E0250
import "std/sync/async";

fn main() => int {
    int x = yieldOnce(1).await;
    return x;
}
```

典型报错均以 `error[E0250]:` 开头。

### 6.2 诚实记录剩余限制

| 限制 | 说明 |
| --- | --- |
| 不支持泛型 `async fn` | 会报 `E0250` |
| 不支持 `for` 内 `.await` 与嵌套 `.await` 表达式 | 请改写为 `while`/`loop` 并拆出带显式类型的局部中间变量 |
| 不支持分支/循环内 `defer` | `async fn` 内仅允许顶层 `defer` |
| 无自动取消析构（partial `~Class()`） | 放弃未完成的 `<name>__Future` 不会自动析构中间持有对象 |
| 无跨 `.await` 借用检查 | 调用方自行确保被引用指针在轮询期间有效 |

<details>
<summary>深入：与 Rust <code>async</code> / Go goroutine 的对比</summary>

- **vs Go goroutine**：Zynx 没有运行时调度器、没有 GC、不分配协程栈；每个 `async fn` 只生成一个固定大小的平铺结构体，适合确定性低开销场景。
- **vs Rust `async`**：二者都是无栈状态机，但 Zynx 没有 `Pin` 与生命周期借用检查器，所有权与取消清理更贴近 C 程序员的显式控制。
- **`std/sync/poll` 与 `Reactor` 的关系**：`Reactor` 直接拥有 `Poller`；`Executor` 是更轻量的无 OS 等待轮询列表。

</details>

## 下一站

- 在真实 Socket 与硬件熵源上构建网络程序 → [21 TCP/UDP 网络与 `std/math/entropy`、`std/math/rand`](21-networking-and-entropy.md)
- 需要系统级互操作或底层指令 → [22 C ABI、`ffi_call_abi` 与 `@asm` 内联汇编](22-ffi-and-inline-asm.md)
