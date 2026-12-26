# 第 21 课：并发、原子原语、线程与协作式执行器

## 1. 学习目标与前置知识 `必学` { #goals }

- **前置知识**：[第 20 课](20-ffi-and-c-abi.md)。
- **本课目标**：
  1. 掌握 `std/sync` 的原子操作（`AtomicInt`、`atomicLoad`/`Store`/`FetchAdd`/`CompareExchange`；说明已导出的 `ORDER_*` 常量当前不作为函数参数）、`Mutex`、RAII `Lock` 守卫与 `WaitGroup`。
  2. 学会用 `std/thread` 创建原生操作系统线程（`spawn_thread` / `join_thread`），并安全传递上下文结构体 `*Ctx`。
  3. 掌握 `std/async` 的线程安全有界通道 `IntChannel` 与轮询式协作执行器 `Executor`。
  4. 了解三平台原生线程后端（包含 Linux `clone` 的 `CLONE_SYSVSEM` `0x250F00` 修复意义）。

---

## 2. 核心原理：两类并发工具箱 `深入` { #core-model }

```text
抢占式真并行（多核）：
  std/thread (CreateThread / clone / pthread)
    + std/sync (AtomicInt, Mutex, RAII Lock, WaitGroup)
    + std/async::IntChannel (线程安全有界环形队列)

单线程协作式调度（无 async/await 关键字）：
  std/async::Executor (轮询 poll(ctx) => bool，返回 true 完成 / false 让出)
```

---

## 3. 渐进式实战 `必学` { #hands-on }

### 示例 1：`AtomicInt`、RAII `Lock` 守卫与多线程 `WaitGroup`

注意：`spawn_thread` 接受的是**裸函数指针** `fn(*u8) => void` 和一个 `*u8` 参数（不支持捕获闭包 `Fn`）。共享状态请放在外层寿命长于子线程的 `struct` 中并传地址！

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
            // RAII Lock：构造加锁，离开本块作用域时自动解锁，避免忘 unlock！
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

预计输出：

```text
atomic=2000 guarded=2000 ORDER_SEQ_CST=3
```

### 示例 2：`IntChannel` 与协作式 `Executor`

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
    // 1. 线程安全有界通道
    IntChannel ch = chan_new(4);
    defer chan_free(&ch);
    chan_try_send(&ch, 10);
    chan_try_send(&ch, 20);
    chan_close(&ch);
    val (ok1, v1) = chan_recv(&ch);
    val (ok2, v2) = chan_recv(&ch);
    val (ok3, v3) = chan_recv(&ch);
    printf("ch=({},{}) ({},{}) ({},{})\n", ok1, v1, ok2, v2, ok3, v3);

    // 2. 协作式轮询执行器（无 async/await 语法糖）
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

预计输出：

```text
ch=(true,10) (true,20) (false,0)
task 1 rem=2
task 2 rem=2
task 1 rem=1
task 2 rem=1
```

---

## 4. 底层原理与平台实现 `深入` { #under-the-hood }

- **三端线程后端**：
  - Windows x64：`CreateThread` + `WaitForSingleObject`
  - macOS ARM64：`libSystem` `pthread_create` / `pthread_join`
  - Linux x64：直接 `clone` 系统调用（`0.2.3` 补齐了 `CLONE_SYSVSEM`，标志位为 `0x250F00`）+ `futex` 等待
- **数据竞争模型（重要）**：Zynx **没有** Rust 的 `Send`/`Sync` 类型检查，**编译器不检测也不防止数据竞争**！跨线程共享可变数据必须由开发者显式使用 `AtomicInt` 或 `Mutex`/`Lock` 保护。
- **原子与内存序常量（如实说明）**：`std/sync` 导出了 `ORDER_RELAXED`、`ORDER_ACQUIRE`、`ORDER_RELEASE`、`ORDER_SEQ_CST` 四个常量，但**当前 API 不接受内存序参数**——所有原子函数底层均走顺序一致的 `atomic_add`/`atomic_cas`（`atomicStore` 通过 CAS 循环实现）。
- **`Mutex` 与 `WaitGroup` 策略**：先自旋 `64` 次，若仍未获取到锁/归零则调用 `sleep_ms(1)` 让出 CPU，避免 100% 忙等耗尽核心。
- **`IntChannel`**：内置 `Mutex` + 环形缓冲 + `closed` 标志。`chan_free` 与 `exec_free` 需手动调用（或配对 `defer`），因为它们是 `struct` 而非 `class`。
- **注意**：`panic` 或 `101` 陷阱退出时不会释放锁，也不要在 `Lock(&m)` 作用域内递归重复加锁同一把非重入 `Mutex`（会死锁）。

---

## 5. 常见报错与排查实录 `必学` { #common-errors }

- **死锁**：在同一线程里嵌套创建两个 `Lock(&m)` 指向同一 `Mutex`（当前 `Mutex` 非可重入）。
- **栈上上下文悬垂**：在子函数里创建 `SharedState` 并 `spawn_thread` 后**不 `join_thread` 就直接返回**——子线程会读到已销毁的栈帧！务必 `wg_wait` + `join_thread`（或用 `Arc<T>` 托管堆状态）。

---

## 6. 横向对比与分级练习 `选学` { #comparison-and-exercises }

### 练习
1. **入门**：用 `atomicCompareExchange(&a, 0, 42)` 实现“仅初始化一次”，验证第二次 CAS 返回 `false`。
2. **进阶**：启动一个生产者线程向 `IntChannel` 发送 `1..5` 后 `chan_close`，主线程循环 `chan_recv` 求和并 `join_thread`。
3. **挑战**：在 `Executor` 里注册 3 个倒计时任务，观察轮询交错执行顺序。

<details>
<summary>参考思路（点击展开）</summary>

- 进阶题中生产者退出前调 `chan_close(&ch)`，主线程 `while true { val (ok, v) = chan_recv(&ch); if !ok { break; } sum += v; }`。

</details>

---

## 7. 本课速查卡 `必学` { #cheat-sheet }

| 操作 | 写法 |
| --- | --- |
| 原子变量 | `atomicNew`/`atomicLoad`/`atomicStore`/`atomicFetchAdd`/`atomicCompareExchange` |
| RAII 锁 | `Lock guard = Lock(&mutex);` |
| 线程 | `Thread t = spawn_thread(fnPtr, ctxPtr); join_thread(t);` |
| 通道 | `chan_new`/`chan_send`/`chan_try_send`/`chan_recv`/`chan_close`/`chan_free` |
| 协作执行器 | `exec_new`/`exec_spawn`/`exec_run`/`exec_free` |
| 下一步 | [第 22 课：三端 TCP/UDP 网络编程与 HTTP 解析](22-networking-with-std-net.md) |

---

## 补充：`IntChannel`、`Executor`、`Mutex` 与线程失败边界 `深入` { #supplement-notes }

- **`IntChannel`（`std/async.zx`）**：`chan_new(cap)` 将 `cap < 1` 钳制为 `1`；`chan_send` 满时以 `sleep_ms(1)` 轮询阻塞，通道关闭后返回 `false`；`chan_recv` 在 `chan_close` 后仍会**先排空剩余缓冲元素**，队列空后才返回 `(false, 0)`。
- **`Executor`**：`exec_run` 持续轮询直到所有任务返回 `true`（若任务永不返回 `true` 则死循环）；运行期间允许任务调用 `exec_spawn` 追加新任务；任务内部 `panic` 会直接结束进程。
- **`Mutex` / `WaitGroup`**：底层采用自旋 64 次后 `sleep_ms(1)` 的等待策略，不保证严格公平性或低尾延迟。
- **线程边界**：`spawn_thread` 失败返回无效句柄（`<= 0`）；默认使用 OS 线程栈大小；子线程 `panic` 直接终止进程，无错误回传。

---

## `v0.6` 预览新增：泛型 `Channel<T>`、`std/poll` 与上下文 `async`/`await` `深入` { #v06-preview-async }

> **预览特性说明**：以下内容对应 `v0.6.0-beta.1` 及 `main` 预演分支，**正式版前部分 API 或降级规则可能修改或移除**。

- **泛型 RAII `Channel<T>`**（`std/async`）：线程安全有界通道，离开作用域时 `~Channel()` 自动通过 `dropInPlace<T>` 析构未读元素。
- **跨平台事件多路复用 `std/poll`**：RAII `Poller` 封装 Linux `epoll`、Windows `IOCP` 与 macOS `kqueue`（`isValid`、`backendName`、`add`/`modify`/`remove`/`post`/`wait`/`close`）。
- **无栈上下文 `async fn` 与 `.await`（不新增保留关键字，仍为 43 个）**：
  - 编译器在 `sema` 前将其降级为 `<name>__Future` 结构体、`<name>__zero()`、构造包装函数与 `<name>__poll(*<name>__Future, *Waker) => Poll<R>`；
  - 支持 **`void` `async fn`**（底层映射为 `Poll<int>` `Ready(0)`，禁止绑定/非 void 返回）、顶层 LIFO `defer` 清理（覆盖早退与完成路径）以及 `if`/`else if`/`else`/`while`/`loop` 内 `.await`（支持对应 `break`/`continue`）；
  - `std/async::Reactor` 基于 `std/poll::Poller` 提供单线程事件循环；
  - 不支持位置（如 `async fn main`、泛型 `async fn`、函数外 `.await`、嵌套 `defer`）报 **`E0250`**。当前暂不支持取消时部分 `~Class()` 析构、`for` 循环内 `.await` 与跨 `.await` 借用检查。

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
