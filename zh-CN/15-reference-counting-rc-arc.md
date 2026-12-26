# 第 15 课：引用计数 `Rc<T>` 与 `Arc<T>`

## 1. 学习目标与前置知识 `必学` { #goals }

- **前置知识**：[第 14 课](14-memory-alloc-and-arena.md)。
- **本课目标**：
  1. 理解共享所有权场景为何需要 `std/rc` 的 `Rc<T>`（单线程）与 `Arc<T>`（跨线程原子计数）。
  2. 掌握控制块构造（`rcNewBox` / `arcNewBox`）与 `Rc<T>(r.share())` 克隆惯用法（及其背后的 `E0212` 原因）。
  3. 明确知道 `Arc<T>` 只保证**引用计数本身**线程安全，内部数据 `T` 的并发修改仍需 `Mutex` / `AtomicInt`。
  4. 规避循环引用泄漏（当前版本刻意不包含弱引用与环回收）。

> **本课新词（点开看人话解释）**：[`Rc<T>` / `Arc<T>`](glossary.md#rc-arc) · [析构函数](glossary.md#destructor)

---

## 2. 核心原理：控制块 + 确定性引用计数 `深入` { #core-model }

```text
RcBox<T> / ArcBox<T>（堆上控制块）：
+---------------+-----------+
| count: int    | value: T  |
+---------------+-----------+
       ▲               ▲
   Rc r1 (count=2)   Rc r2 = Rc<T>(r1.share())
```

- 每创建一个新 `Rc<T>` / `Arc<T>` 包装控制块，持有 1 份强引用。
- 每当句柄离开词法作用域，`~Rc()`（普通 `-= 1`）或 `~Arc()`（原子 `atomic_add(..., -1)`）自动执行。
- 计数降为 `0`（`Arc` 为旧值 `== 1`）的那一刻，控制块立即被 `free`，**没有任何 GC 停顿**。

---

## 3. 渐进式实战 `必学` { #hands-on }

### 示例 1：单线程共享 `Rc<T>` 与作用域计数变化

```zynx
import "std/console";
import "std/rc";

struct Config {
    int port;
    bool debug;
}

fn main() => int {
    Rc<Config> c1 = Rc<Config>(rcNewBox<Config>(Config { port: 8080, debug: true }));
    printf("start count={} port={}\n", c1.strongCount(), c1.get().port);
    {
        // 通过 share() 增加计数并立即包裹进新的 Rc 句柄
        Rc<Config> c2 = Rc<Config>(c1.share());
        printf("inner count={}\n", c1.strongCount());
        // c2.get() 返回借用的 *Config，可直接读取或修改字段
        c2.get().port = 9090;
    } // ~c2 自动将引用计数减回 1
    printf("after inner count={} port={}\n", c1.strongCount(), c1.get().port);
    return 0;
} // ~c1 将引用计数减至 0 并自动 free(RcBox)
```

预计输出：

```text
start count=1 port=8080
inner count=2
after inner count=1 port=9090
```

### 示例 2：跨线程原子计数 `Arc<T>`

```zynx
import "std/console";
import "std/rc";

fn main() => int {
    Arc<int> shared = Arc<int>(arcNewBox<int>(100));
    printf("arc start count={} val={}\n", shared.strongCount(), *shared.get());
    {
        Arc<int> clone1 = Arc<int>(shared.share());
        Arc<int> clone2 = Arc<int>(shared.share());
        printf("arc peak count={}\n", shared.strongCount()); // 3
    }
    printf("arc end count={}\n", shared.strongCount()); // 1
    return 0;
}
```

预计输出：

```text
arc start count=1 val=100
arc peak count=3
arc end count=1
```

> **为什么不能写成 `r.clone()`？**
>
> Zynx `0.5.0` 中泛型类的方法签名仍不能递归引用自身（`class Rc<T>` 里写 `fn clone() => Rc<T>` 会报 `E0212`）。`share()` 返回原始 `*RcBox<T>` 并把计数加 1，再由外层 `Rc<T>(...)` 接管所有权，无需编译器特例。

### 示例 3：`Rc::tryGet()` 与 `Arc::tryGet()` 非破坏性访问（`0.5.0`）

底层裸指针 `get()` 签名保留兼容；新代码推荐优先使用返回 `Option<*T>` 的 `tryGet()`：

```zynx
import "std/console";
import "std/option";
import "std/rc";

fn main() => int {
    Rc<int> r = Rc<int>(rcNewBox<int>(99));
    Arc<int> a = Arc<int>(arcNewBox<int>(7));
    match r.tryGet() {
        Some(p) => printf("rc={}\n", *p),
        None => printf("rc=none\n"),
    }
    match a.tryGet() {
        Some(p) => printf("arc={}\n", *p),
        None => printf("arc=none\n"),
    }
    return 0;
}
```

预计输出：

```text
rc=99
arc=7
```

---

## 4. 底层原理与边界 `深入` { #under-the-hood }

1. **必须立即包裹**：调用 `rcNewBox<T>(v)`、`arcNewBox<T>(v)` 或 `.share()` 后，必须立刻交给 `Rc<T>(...)` / `Arc<T>(...)` 托管。如果丢弃了返回的控制块指针，就会泄漏一份强引用，导致控制块永不释放。
2. **不包含 `Weak<T>` 和环检测**：如果 `A` 内部保存了指向 `B` 的 `Rc`，而 `B` 内部又保存了指向 `A` 的 `Rc`，引用计数永远不会归零。遇到图/双向链表结构，推荐改用 [第 14 课](14-memory-alloc-and-arena.md) 的 `Arena` 或使用索引句柄。
3. **内部可变性安全**：`Arc<T>` 的 `.get()` 返回 `*T`；多个线程同时**读**不可变数据是安全的，但若多个线程会**写**同一个 `T`，必须配合 `std/sync::Mutex` 或 `std/sync::AtomicInt`（见 [第 21 课](21-concurrency-threads-and-async.md)）。
4. **嵌套析构限制**：`~Rc()` / `~Arc()` 只调用 `free(this.inner as *u8)`，不会额外递归触发 `value` 的自定义析构函数（若 `T` 本身是普通 `struct` 或标量最合适）。

---

## 5. 常见报错与排查实录 `必学` { #common-errors }

- **误用 `Rc<T>` 跨线程**：会导致非原子 `--` 竞争，出现重复释放或永不释放。跨线程一律换用 `Arc<T>`！
- **长期缓存 `r.get()` 返回的 `*T`**：当所有 `Rc`/`Arc` 离开作用域后，控制块已释放，缓存下来的裸指针变成悬垂指针。

---

## 6. 横向对比与分级练习 `选学` { #comparison-and-exercises }

| 特性 | Zynx `std/rc` | Rust `std::rc` / `std::sync` | C++ `shared_ptr` |
| --- | --- | --- | --- |
| 克隆方式 | `Rc<T>(a.share())` | `Rc::clone(&a)` | 拷贝构造 |
| 线程安全版 | `Arc<T>` | `Arc<T>` | `shared_ptr`（原子计数） |
| 弱引用 `Weak` | 无（设计精简） | 有 | `weak_ptr` |
| 数据竞争防护 | 靠 `Mutex` / `AtomicInt` 约定 | 编译期 `Send` / `Sync` | 靠开发者约定 |

### 练习
1. **入门**：创建 `Rc<int>(rcNewBox<int>(7))`，在嵌套 3 层块内依次创建 `share()` 克隆并在每层打印 `strongCount()`。
2. **进阶**：写一个函数 `inspectShared(*ArcBox<int> box)`，内部用 `Arc<int>` 接管并打印值与计数，验证返回后外层计数恢复。
3. **挑战**：结合 `std/sync::Mutex` 设计一个包含 `{ Mutex lock; int count; }` 的共享计数器结构体放入 `Arc<SharedCounter>` 中。

<details>
<summary>参考思路（点击展开）</summary>

- 进阶题中在调用处传 `shared.share()` 给 `inspectShared`，因为函数内创建 `Arc<int>(box)` 会在退出时减掉一次引用计数。

</details>

---

## 7. 本课速查卡 `必学` { #cheat-sheet }

| 操作 | 写法 |
| --- | --- |
| 创建 `Rc` | `Rc<T> r = Rc<T>(rcNewBox<T>(val));` |
| 克隆 `Rc` | `Rc<T> r2 = Rc<T>(r.share());` |
| 创建/克隆 `Arc` | `Arc<T> a = Arc<T>(arcNewBox<T>(val));` / `Arc<T>(a.share())` |
| 访问值 / 计数 | `r.get()`（`*T`） / `r.strongCount()` |
| 禁忌 | 禁止循环引用；禁止把 `share()` 裸指针丢弃；禁止 `Rc` 跨线程 |
| 下一步 | [第 16 课：泛型容器与 JSON 处理](16-collections-and-json.md) |

---

## 补充：`Rc<T>` / `Arc<T>` 拷贝规则、并发与嵌套析构陷阱 `深入` { #supplement-notes }

- **严格克隆规则**：`Rc<T> b = a;` 是**错误的浅拷贝**（会导致控制块引用计数双重递减释放）！克隆共享所有权必须写 `Rc<T>(a.share())` / `Arc<T>(a.share())`；传递请优先传 `*Rc<T>`/`*Arc<T>`。
- **嵌套析构直接泄漏**：当计数归零时，控制块仅释放 `T` 自身的内存槽，**不会递归调用 `T` 内部字段（如 `Vec<int>`/`String`）的析构函数**；请勿把拥有堆缓冲的 RAII 类直接嵌套在 `Rc<T>`/`Arc<T>` 中。
- **`Arc<T>` 并发与 `strongCount`**：`Arc<T>` 底层使用顺序一致原子操作（`std/sync`）；`strongCount()` 在多线程环境下仅是瞬间近似值。配合 `spawn_thread` 跨线程共享时，把 `*ArcBox<T>` 指针放入上下文结构体并在子线程中用 `Arc<T>(box)` 接管。
- **级联释放与异常窗口**：释放深层链式对象可能引发连续 `free` 延迟（并非绝对零停顿）；在 `rcNewBox` 返回到被 `Rc<T>(...)` 包裹前若触发 `panic`/提前返回，会造成该控制块泄漏。
---

## `v0.6` 预览更新：递归析构与 `Weak<T>` / `ArcWeak<T>` `必学` { #v06-preview-weak }

- `Rc<T>` / `Arc<T>` 强引用归零时改为调用 **`dropInPlace<T>` 递归析构 `T`**（支持嵌套 RAII 字段）。
- 新增弱引用 **`Weak<T>` / `ArcWeak<T>`**（`downgrade()`、`upgradeBox()` CAS 无锁升级），用于打破所有权引用环；仍无自动环检测器。
