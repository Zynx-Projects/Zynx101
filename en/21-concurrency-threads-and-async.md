# Chapter 21: Concurrency, Atomics, Threads and Cooperative Executor

## 1. Learning Objectives and Prerequisites `Core` { #goals }

- **Prerequisites**: [Chapter 20](20-ffi-and-c-abi.md).
- **Goals**:
  1. Use `std/sync` atomics (`AtomicInt`, `ORDER_*`), `Mutex`, RAII `Lock`, and `WaitGroup`.
  2. Spawn and join native OS threads with `std/thread` using explicit context structs `*Ctx`.
  3. Communicate across threads with `std/async::IntChannel` and schedule tasks with `Executor`.
  4. Know the three OS thread backends (including Linux `clone` `CLONE_SYSVSEM` `0x250F00`).

---

## 2. Core Model: Two Concurrency Models `Deep Dive` { #core-model }

```text
Preemptive multi-core threads:
  std/thread (CreateThread / clone / pthread)
    + std/sync (AtomicInt, Mutex, RAII Lock, WaitGroup)
    + std/async::IntChannel (thread-safe bounded ring)

Cooperative single-thread scheduling (no async/await keyword):
  std/async::Executor (poll(ctx) => bool: true = done, false = yield)
```

---

## 3. Progressive Hands-On `Core` { #hands-on }

### Example 1: `AtomicInt`, RAII `Lock`, and `WaitGroup`

`spawn_thread` accepts a bare function pointer `fn(*u8) => void` and a `*u8` context pointer—not a capturing closure.

```zynx
import "std/console";
import "std/sync";
import "std/thread";

struct SharedState {
    AtomicInt atomicTotal;
    Mutex lock;
    int guardedTotal;
    WaitGroup wg;
}

fn workerMain(*u8 rawCtx) => void {
    *SharedState s = rawCtx as *SharedState;
    int i = 0;
    while i < 1000 {
        atomicFetchAdd(&s.atomicTotal, 1);
        {
            // RAII Lock acquires on construction and unlocks on block exit
            Lock guard = Lock(&s.lock);
            s.guardedTotal += 1;
        }
        i += 1;
    }
    wg_done(&s.wg);
}

fn main() => int {
    SharedState st = SharedState {
        atomicTotal: atomicNew(0),
        lock: mutex_new(),
        guardedTotal: 0,
        wg: wg_new(),
    };
    wg_add(&st.wg, 2);

    Thread t1 = spawn_thread(workerMain, (&st) as *u8);
    Thread t2 = spawn_thread(workerMain, (&st) as *u8);
    wg_wait(&st.wg);
    join_thread(t1);
    join_thread(t2);

    printf("atomic={} guarded={} ORDER_SEQ_CST={}\n",
           atomicLoad(&st.atomicTotal), st.guardedTotal, ORDER_SEQ_CST);
    return 0;
}
```

Expected output:

```text
atomic=2000 guarded=2000 ORDER_SEQ_CST=3
```

### Example 2: `IntChannel` and Cooperative `Executor`

```zynx
import "std/console";
import "std/async";

struct StepTask {
    int id;
    int remaining;
}

fn pollStep(*u8 raw) => bool {
    *StepTask t = raw as *StepTask;
    printf("task {} rem={}\n", t.id, t.remaining);
    t.remaining -= 1;
    return t.remaining <= 0;
}

fn main() => int {
    IntChannel ch = chan_new(4);
    defer chan_free(&ch);
    chan_try_send(&ch, 10);
    chan_try_send(&ch, 20);
    chan_close(&ch);
    val (ok1, v1) = chan_recv(&ch);
    val (ok2, v2) = chan_recv(&ch);
    val (ok3, v3) = chan_recv(&ch);
    printf("ch=({},{}) ({},{}) ({},{})\n", ok1, v1, ok2, v2, ok3, v3);

    Executor ex = exec_new();
    defer exec_free(&ex);
    StepTask a = StepTask { id: 1, remaining: 2 };
    StepTask b = StepTask { id: 2, remaining: 2 };
    exec_spawn(&ex, pollStep, (&a) as *u8);
    exec_spawn(&ex, pollStep, (&b) as *u8);
    exec_run(&ex);
    return 0;
}
```

Expected output:

```text
ch=(true,10) (true,20) (false,0)
task 1 rem=2
task 2 rem=2
task 1 rem=1
task 2 rem=1
```

---

## 4. Under the Hood & Notes `Deep Dive` { #under-the-hood }

- **OS backends**: Win64 `CreateThread` / `WaitForSingleObject`; macOS `pthread_create` / `pthread_join`; Linux `clone` (`0x250F00`, including `CLONE_SYSVSEM`) + `futex`.
- **`ORDER_*` constants**: `ORDER_RELAXED`/`ACQUIRE`/`RELEASE`/`SEQ_CST` are exported; current atomic functions take no order parameter and all provide sequentially consistent semantics.
- **`Mutex` & `WaitGroup`**: Spin 64 times, then yield with `sleep_ms(1)`. `Mutex` is non-reentrant—do not lock it twice on the same thread.
- Always pair `chan_free`/`exec_free` with `defer`, and always `join_thread` before a stack `SharedState` leaves scope.

---

## 5. Exercises & Cheat Sheet `Core` { #errors-and-cheat-sheet }

1. **Starter**: Implement one-shot initialization using `atomicCompareExchange(&a, 0, 42)`.
2. **Intermediate**: Spawn a producer pushing `1..5` into `IntChannel`, close it, and sum in `main`.
3. **Challenge**: Register 3 countdown tasks in `Executor` and trace interleaved polling.

| Action | Syntax |
| --- | --- |
| Atomics | `atomicNew`/`Load`/`Store`/`FetchAdd`/`CompareExchange` |
| Scoped lock | `Lock guard = Lock(&mutex);` |
| Threads | `spawn_thread(fnPtr, ctxPtr)` / `join_thread(t)` |
| Channel / Executor | `chan_new`/`send`/`recv`/`close`/`free`, `exec_new`/`spawn`/`run`/`free` |
| Next | [Chapter 22: Cross-Platform TCP/UDP Networking and HTTP Parsing](22-networking-with-std-net.md) |

---

## Supplement: Data Races, Memory Orders, Channels & Executor `Deep Dive` { #supplement-notes }

- **No data-race checking**: Zynx has no `Send`/`Sync` traits and **does not prevent data races at compile time**. Guard shared mutable state explicitly with `AtomicInt` or `Mutex`/`Lock`.
- **`ORDER_*` constants**: `std/sync` exports `ORDER_RELAXED`/`ACQUIRE`/`RELEASE`/`SEQ_CST`, but **none of the atomic functions accept an order parameter**—all ops use sequentially consistent `atomic_add`/`atomic_cas`.
- **`IntChannel`**: `chan_new` clamps `cap < 1` to `1`. `chan_send` polls with `sleep_ms(1)` and returns `false` if closed. `chan_recv` drains remaining items after close, then returns `(false, 0)`.
- **`Executor` & threads**: `exec_run` loops until all tasks return `true` (dynamic `exec_spawn` is allowed; task panic exits process). `Mutex`/`WaitGroup` spin 64× then `sleep_ms(1)`.

---

## `v0.6` Preview Additions: `Channel<T>`, `std/poll`, and Contextual `async`/`await` `Deep Dive` { #v06-preview-async }

> **Preview notice**: Features below cover `v0.6.0-beta.1` and current `main` preview commits. **APIs and lowering rules may change or be removed before the stable release.**

- **Generic RAII `Channel<T>`** (`std/async`): thread-safe bounded channel whose `~Channel()` drops unread elements via `dropInPlace<T>`.
- **Cross-platform multiplexing `std/poll`**: RAII `Poller` wrapping Linux `epoll`, Windows `IOCP`, and macOS `kqueue` (`isValid`, `backendName`, `add`/`modify`/`remove`/`post`/`wait`/`close`).
- **Contextual stackless `async fn` and `.await` (still 43 reserved keywords)**:
  - Lowered before `sema` into `<name>__Future`, `<name>__zero()`, a constructor wrapper, and `<name>__poll(*<name>__Future, *Waker) => Poll<R>`;
  - Supports **`void` `async fn`** (lowered to `Poll<int>` `Ready(0)`, rejecting value binding/non-void return), top-level LIFO `defer` across `.await` points and early returns, and `.await` inside `if`/`else if`/`else`/`while`/`loop` (with `break`/`continue`);
  - `std/async::Reactor` wraps `std/poll::Poller` as a single-threaded reactor;
  - Unsupported positions (`async fn main`, generic `async fn`, `.await` outside `async fn`, nested `defer`) emit **`E0250`**. Partial `~Class()` drops on cancellation, `.await` inside `for` loops, and cross-`.await` borrowing remain future work.

```zynx
import "std/async";
import "std/console";

async fn addWithYield(int a, int b) => int {
    int x = yieldOnce(a).await;
    int y = yieldOnce(b).await;
    return x + y;
}

fn main() => int {
    Waker w = noopWaker();
    addWithYield__Future fut = addWithYield(19, 23);
    int polls = 0;
    while polls < 10 {
        polls += 1;
        match addWithYield__poll(&fut, &w) {
            Ready(sum) => {
                printf("sum={} polls={}\n", sum, polls);
                return 0;
            },
            Pending => {},
        }
    }
    return 1;
}
```
