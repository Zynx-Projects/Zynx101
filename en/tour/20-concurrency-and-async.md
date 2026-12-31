# 20 Concurrency, `Channel<T>`, `std/sync/poll`, and `async`/`await`

> **In one sentence**: Master atomics/mutexes, OS threads, RAII generic `Channel<T>`, `epoll`/`IOCP`/`kqueue` multiplexing, and contextual stackless `async fn`/`.await` state machines. · **Time**: 20 min · **Prereq**: [12 `defer`, RAII & Located `panic`](12-defer-and-raii.md), [17 `Rc`/`Arc` & `Weak`](17-rc-arc-and-weak.md)

## 1. Run It First (`async fn` + `Reactor`)

`async fn` and `.await` are **contextual syntax** in Zynx (the language still has **43 keywords**). The compiler lowers each `async fn` into a flat, heap-free stackless state-machine struct:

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

Expected output (`backend=iocp` on Windows x64, `epoll` on Linux, `kqueue` on macOS):

```text
result=70 polls=4 wakes=3 backend=iocp ev=1 rounds=3
```

**Try it**: change `outerCalc(10)` to `outerCalc(5)` and verify `result` becomes `(5 + 20 + 5) * 2 = 60` while `polls` stays `4` (three `Pending` suspensions plus one `Ready`).

---

## 2. Synchronization (`std/sync/sync`) & OS Threads (`std/sync/thread`)

### 2.1 `AtomicInt`, `Mutex`, RAII `Lock`, and `WaitGroup`

| Type / Function | Purpose |
| --- | --- |
| `AtomicInt` | 64-bit atomic integer struct |
| `atomicNew` / `atomicLoad` / `atomicStore` / `atomicFetchAdd` / `atomicCompareExchange` | `camelCase` atomic helpers (`atomic_new`, `atomic_load`, `atomic_fetch_add`, `atomic_compare_exchange` remain as thin aliases) |
| `ORDER_RELAXED` / `ORDER_ACQUIRE` / `ORDER_RELEASE` / `ORDER_SEQ_CST` | Exported ordering constants; **current backends provide sequentially consistent (seq-cst) semantics** |
| `Mutex` + `mutex_new` / `mutex_try_lock` / `mutex_lock` / `mutex_unlock` | Atomic CAS spin/backoff mutex |
| `Lock(&mu)` | **RAII scoped guard**: locks on construction and unlocks automatically in `~Lock()` |
| `WaitGroup` + `wg_new` / `wg_add` / `wg_done` / `wg_wait` | Coordinate worker completion across threads |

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
        // Critical section: unlocked automatically on scope exit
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

### 2.2 Platform Thread Backends

`std/sync/thread` exposes `Thread`, `spawn_thread(entry, arg)`, and `join_thread(t)` backed directly by OS threads:

- **Windows x64**: `CreateThread`
- **Linux x64 (static ELF64)**: `clone` (`0x250F00`) + `futex`
- **macOS ARM64**: `pthread`

> Keep the `WorkerCtx` storage alive until `join_thread` returns; never pass a dangling stack address into a spawned thread.

---

## 3. Generic RAII Bounded `Channel<T>`

`std/sync/async` provides a thread-safe bounded ring-buffer channel `Channel<T>`:

- Constructor: `Channel<T>(capacity)` (minimum `1`).
- Operations: `trySend(item)`, `send(item)`, `tryRecv()`, `recv()`, `close()`, `isClosed()`, `len()`, `capacity()`.
- **Deterministic drop**: `~Channel()` invokes `dropInPlace<T>` on every unread buffered item and frees the ring buffer.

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

Expected output:

```text
sum=30 closed=true
```

> `Channel<T>` defines `~Channel()`, so it is Move-Only by default (`E0248`). Share it across threads via `*Channel<T>` (outliving the workers) or `Arc<Channel<T>>`; see [02 Ownership & Move-Only Guide](../effective/02-ownership-and-borrowing.md).

---

## 4. Cross-Platform Multiplexer (`std/sync/poll::Poller`)

`std/sync/poll::Poller` wraps each host's native readiness multiplexer with RAII cleanup in `~Poller()`:

| Platform | `backendName()` | Mechanism |
| --- | --- | --- |
| Linux x64 (static ELF64) | `"epoll"` | `epoll_create1` / `epoll_ctl` / `epoll_wait` + `eventfd2` (`linux_syscall6`) |
| Windows x64 | `"iocp"` | `CreateIoCompletionPort` / `GetQueuedCompletionStatus` / `PostQueuedCompletionStatus` |
| macOS ARM64 | `"kqueue"` | `kqueue` / `kevent` (`EVFILT_USER` wakeups) |

Constants and API:

- Flags: `POLL_READ` (`1`), `POLL_WRITE` (`2`), `POLL_ERROR` (`4`), `POLL_HUP` (`8`).
- Event struct: `PollEvent { int token; int events; }`.
- Methods: `isValid()`, `backendName()`, `add(fd, token, interests)`, `modify(fd, token, interests)`, `remove(fd)`, `post(token, events)`, `wait(outSlice, timeoutMs)`, `close()`.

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

## 5. `async fn` / `.await` State Machines & Control Flow

### 5.1 Lowering Contract

`async_lower.zx` lowers each `async fn name(...) => R` into three regular symbols:

1. State-machine struct: `<name>__Future` (holds `int state`, parameters, explicitly typed locals, and child future slots).
2. Zero constructor: `<name>__zero() => <name>__Future`.
3. Poll function: `<name>__poll(*<name>__Future self, *Waker waker) => Poll<R>` (`self.state == -1` once resolved).

Supporting primitives in `std/sync/async`:

- `Poll<T>`: `Ready(T)` | `Pending`.
- `Waker { fn(*u8) => void wakeFn; *u8 data; }`, `wakerWake(*Waker)`, `noopWake`, `noopWaker()`.
- `YieldOnce` / `yieldOnce(int value)`: returns `Pending` on first poll (calling `wakerWake`), then `Ready(value)`.
- **RAII `Reactor`**: owns a `Poller` and task list (`isValid`, `backendName`, `registerFd`, `unregisterFd`, `postWake`, `waitEvents`, `spawn`, `runUntilIdle`, `close`).
- **Legacy lightweight `Executor`**: spin-poll task list (`exec_new` / `exec_spawn` / `exec_run` / `exec_free`) with no OS wait integration.

### 5.2 `void`, Top-Level `defer`, and `.await` Inside Control Flow

`v0.8.0-alpha.1` supports `void` `async fn`, top-level LIFO `defer` across `.await` and early returns, and `.await` inside `if`/`else if`/`else`/`while`/`loop` (including `break`/`continue`):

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

Expected output:

```text
void_p=2 log1=1 early=6 log2=78 full=11 log3=78 while=64 loop=8
```

---

## 6. Compiler Checks & Remaining Limits

### 6.1 `E0250` Negative Examples

`main` cannot be declared `async fn`:

```zynx
// expect-error: E0250
async fn main() => int {
    return 0;
}
```

`.await` is only allowed inside an `async fn` (as a direct statement, explicitly typed local initializer, assignment RHS, or `return` value):

```zynx
// expect-error: E0250
import "std/sync/async";

fn main() => int {
    int x = yieldOnce(1).await;
    return x;
}
```

Both emit `error[E0250]: ...`.

### 6.2 Current Limits (Be Explicit)

| Limit | Detail |
| --- | --- |
| No generic `async fn` | Rejected with `E0250` |
| No `for` loop `.await` or nested `.await` expressions | Rewrite with `while`/`loop` and explicitly typed local temporaries |
| No `defer` inside branches/loops | Only top-level `defer` is supported in `async fn` |
| No partial `~Class()` cancel drop | Dropping an unfinished `<name>__Future` does not run destructors for intermediate values |
| No borrow-across-await checker | Callers must keep referenced pointers alive across polls |

<details>
<summary>Deeper: Comparing with Go goroutines and Rust <code>async</code></summary>

- **vs Go**: Zynx has no runtime scheduler, no GC, and no growable coroutine stacks; each `async fn` compiles to a fixed-size flat struct.
- **vs Rust**: Both compile to stackless state machines, but Zynx omits `Pin` and lifetime borrow checking in favor of explicit C-style pointer ownership.
- **`Reactor` vs `Executor`**: `Reactor` wraps `std/sync/poll::Poller` for OS readiness waiting; `Executor` is a minimal spin-polling list.

</details>

## Next Step

- Build socket programs and pull real OS entropy → [21 TCP/UDP Networking, `std/math/entropy` & `std/math/rand`](21-networking-and-entropy.md)
- Cross into C libraries or raw machine instructions → [22 C ABI, `ffi_call_abi` & `@asm` Inline Assembly](22-ffi-and-inline-asm.md)
