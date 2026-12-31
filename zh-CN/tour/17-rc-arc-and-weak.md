# 17 引用计数 `Rc` / `Arc` 与弱引用 `Weak`

> **一句话定位**：用显式共享的 `Rc<T>`/`Arc<T>`、`dropInPlace<T>` 递归析构与 `Weak<T>`/`ArcWeak<T>` 无锁升级，安全表达共享所有权并打破循环引用。 · **预计耗时**：10 分钟 · **前置**：[16 分层内存控制与 Arena::registerDrop](16-allocators-and-arena.md)

## 1. 第一个 `Rc<T>` 与 `Weak<T>` 示例

`std/core/rc` 提供单线程 `Rc<T>`/`Weak<T>` 和线程安全原子 `Arc<T>`/`ArcWeak<T>`；克隆强引用必须显式调用 `Rc<T>(r.share())` 或 `Arc<T>(a.share())`：

```zynx
import "std/io/console";
import "std/core/rc";
import "std/core/option";

class Resource {
    pub int id;
    pub Resource(int id) { this.id = id; }
    ~Resource() { printf("drop Resource({})\n", this.id); }
}

fn main() => int {
    Rc<Resource> r1 = Rc<Resource>(rcNewBox<Resource>(Resource(42)));
    Weak<Resource> w = Weak<Resource>(r1.downgrade());
    {
        Rc<Resource> r2 = Rc<Resource>(r1.share());
        printf("strong={} weak={}\n", r1.strongCount(), r1.weakCount());
        match r2.tryGet() {
            Some(p) => printf("val={}\n", p.id),
            None => println("empty"),
        }
    }
    printf("after inner: strong={} alive={}\n", r1.strongCount(), w.isAlive());
    return 0;
}
```

输出：

```text
strong=2 weak=2
val=42
after inner: strong=1 alive=true
drop Resource(42)
```

**动手试一试**：把 `r1` 放进一个内层块里先销毁，再在块外调用 `w.isAlive()` 和 `*RcBox<Resource> up = w.upgradeBox();`，观察 `upgradeBox()` 是否返回 `null`。

## 2. 核心 API 与机制

### 2.1 `Arc<T>` 与 `ArcWeak<T>`（线程安全无锁升级）

跨 OS 线程共享控制块时改用 `Arc<T>` 与 `ArcWeak<T>`：计数使用 `atomic_add`，而 `ArcWeak::upgradeBox()` 使用无锁 CAS（`atomic_cas`）循环确保不会把已经归零的对象“复活”：

```zynx
import "std/io/console";
import "std/core/rc";
import "std/core/option";

fn main() => int {
    Arc<int> a = Arc<int>(arcNewBox<int>(100));
    ArcWeak<int> aw = ArcWeak<int>(a.downgrade());

    *ArcBox<int> up = aw.upgradeBox();
    if up != null {
        Arc<int> a2 = Arc<int>(up);
        match a2.tryGet() {
            Some(p) => printf("strong={} val={}\n", a.strongCount(), *p),
            None => println("empty"),
        }
    }
    printf("after upgrade scope: strong={} weak={}\n", a.strongCount(), a.weakCount());
    return 0;
}
```

输出：

```text
strong=2 val=100
after upgrade scope: strong=1 weak=2
```

注意：`weakCount` 包含 **1 个隐式弱引用槽**（代表全体强引用），因此有 1 个显式 `ArcWeak` 且仍有强引用时 `weakCount() == 2`。

### 2.2 为什么 `upgradeBox()` 必须立即判空并包装

- `r.share()`、`r.downgrade()` 与 `w.upgradeBox()` 返回带有一份所有权的裸控制块指针（`upgradeBox()` 失败返回 `null`）。
- 只要返回非 `null`，就必须立即交给 `Rc<T>(ptr)` / `Arc<T>(ptr)` / `Weak<T>(ptr)` / `ArcWeak<T>(ptr)` 托管，否则会泄漏该份计数。
- 访问内部值推荐 `tryGet() => Option<*T>` 而非裸 `get()`，避免解引用空句柄。

### 2.3 循环引用限制

`std/core/rc` **不包含循环垃圾回收器**。如果两个对象通过 `Rc<T>` 或 `Arc<T>` 相互持有强引用，它们的 `strongCount` 永远不会归零，导致内存与析构泄漏；请把“反向/父级/缓存”指针改成 `Weak<T>` 或 `ArcWeak<T>`。

## 3. 常见编译错误（负例配对）

### 3.1 按值移动 `Rc<T>` / `Arc<T>` 后继续使用（`E0252`）

因为 `Rc<T>` 定义了 `~Rc()`，按值传参会转移所有权，再次使用原变量会触发 `E0252`：

```zynx
// expect-error: E0252
import "std/core/rc";

fn takeRc(Rc<int> r) => int => r.strongCount();

fn main() => int {
    Rc<int> r = Rc<int>(rcNewBox<int>(1));
    int n = takeRc(r);
    return n + r.strongCount(); // E0252：use of moved value 'r'
}
```

**修复**：要么传指针 `*Rc<int>`（借用），要么显式传递新句柄 `takeRc(Rc<int>(r.share()))`（如果函数确实需要接管一份所有权，可接收 `*RcBox<int>` 或通过 `Rc` 成员构造）。

### 3.2 隐式赋值转移后继续访问原 `Rc<T>`（`E0252`）

```zynx
// expect-error: E0252
import "std/core/rc";

class Res {
    pub int v;
    pub Res(int v) { this.v = v; }
    ~Res() {}
}

fn main() => int {
    Rc<Res> r = Rc<Res>(rcNewBox<Res>(Res(1)));
    Rc<Res> r2 = r;
    return r.strongCount() + r2.strongCount();
}
```

**修复**：把 `Rc<Res> r2 = r;` 改成显式共享 `Rc<Res> r2 = Rc<Res>(r.share());`。

## 4. 深入原理

<details>
<summary>深入：控制块双计数与 <code>dropInPlace&lt;T&gt;</code> 销毁时机</summary>

```text
RcBox<T> / ArcBox<T>:
  offset  0 : int count       // 强引用计数（归 0 时触发 dropInPlace<T>(&b.value)）
  offset  8 : int weakCount   // 弱引用计数（初始为 1，含强引用组的隐式弱槽）
  offset 16 : T   value       // 内联存储的值
```

销毁分两阶段完成：
1. 最后一个 `Rc`/`Arc` 析构，`count` 归 `0` → 立即调用 `dropInPlace<T>(&b.value)` 递归销毁 `T`（及其嵌套容器/类/闭包），然后把 `weakCount` 减 `1`。
2. 当最后一个 `Weak`/`ArcWeak` 也析构，`weakCount` 归 `0` → 调用 `free(b as *u8)` 回收控制块内存。

- `Arc<T>` 仅保证引用计数的线程安全性；**并发读写内部 `T` 仍需 `Mutex` 或 `AtomicInt`**（见 [20 并发与 async/await](20-concurrency-and-async.md)）。

</details>

## 5. 动手练习

1. **基础**：创建 `Rc<int>`，在内层块中创建 2 个副本并在块内/块外各打印一次 `strongCount()`。
   <details><summary>提示</summary>使用 `Rc<int>(r.share())` 创建副本。</details>
2. **进阶**：验证 `Weak<Resource>` 在最后一个 `Rc<Resource>` 离开作用域后，`Resource` 的析构函数已触发但 `weakCount` 仍保持控制块存活直到 `Weak` 析构，且 `upgradeBox()` 返回 `null`。
   <details><summary>提示</summary>在内层块中创建 `Rc`，外层只保留 `Weak`。</details>
3. **挑战**：写一个 `Arc<int>` + `ArcWeak<int>` 示例，使用 `match` 处理 `upgradeBox()` 判空后的 `tryGet()` 结果。
   <details><summary>提示</summary>仅当 `up != null` 时构造 `Arc<int>(up)`。</details>

## 6. 速查表与下一站

| API | 用途 |
| --- | --- |
| `Rc<T>(rcNewBox<T>(v))` / `Rc<T>(r.share())` | 单线程强引用创建与显式克隆 |
| `Arc<T>(arcNewBox<T>(v))` / `Arc<T>(a.share())` | 原子线程安全强引用创建与克隆 |
| `Weak<T>(r.downgrade())` / `ArcWeak<T>(a.downgrade())` | 创建弱引用（打破循环） |
| `w.upgradeBox()` / `r.tryGet()` | 升级强引用（`ArcWeak` 无锁 CAS）/ 安全借用 `Option<*T>` |

- **下一站**：[18 模块、TOML `.zm`、`alias::Type` 与 `ZXA1` `.zp`](18-modules-and-packages.md)
