# 02 值语义、所有权与 Move-Only 决策树

写久了 C 或 Zynx，早晚会撞上同一件事：这块内存到底归谁释放？下面一张 `str` 借用/拥有表、一棵 `E0248` 决策树和一张分配/共享选型图，能帮你避开大部分双重释放和悬垂指针的坑（不过 Zynx 没有借用检查器，裸指针还是得自己盯）。

**预计耗时**：12 分钟 · **前置**：[07 切片与字符串](../tour/07-slices-and-strings.md)、[16 分层内存与 `Arena`](../tour/16-allocators-and-arena.md)、[17 `Rc`/`Arc` 与 `Weak`](../tour/17-rc-arc-and-weak.md)

## 1. 借用 `str` vs 堆拥有 `str` 权威对照表

`str` 是 16 字节胖指针 `{ptr, len}`，**本身不执行析构**。决定是否调用 `str_free(s)` 的唯一依据是它的来源：

| 来源 | 所有权 | 是否需要 `str_free` |
| --- | --- | :---: |
| 字符串字面量 `"hello"` | 静态只读段（程序生命周期） | **否**（调用会崩溃） |
| `arg_get(i)` | 进程参数借用视图 | **否** |
| `env_get(name)` | 进程缓存/环境块借用视图 | **否** |
| `String.view()` / `StringBuilder.view()` | 借用自容器内部缓冲区 | **否**（容器修改/析构后失效） |
| `read_file` / `try_read_file` | **堆拥有** | **是**（非空时） |
| `str + str` 拼接结果 | **堆拥有** | **是**（非空时） |
| `json_get_str` | **堆拥有** | **是**（非空时） |
| `env_get_owned` / `strDup` | **堆拥有** | **是**（非空时） |
| `openLibResult` / `loadSymResult` 的 `Err(msg)` | **堆拥有** | **是**（非空时） |

> 实用习惯：尽量把堆拥有的字符串立即装进 RAII `String`（或登记到 `Arena::registerDrop`），让析构函数负责收尾。

---

## 2. `E0248` Move-Only 决策树

自 `v0.6.0` 起（`v0.7.x` 继续默认强制），对任何带 `~Class()` 的类型执行**按值赋值、传参或按值捕获到闭包**时，编译器默认报错 **`E0248`**，防止浅拷贝造成双重释放：

```mermaid
flowchart TD
    A["需要传递或保存带 ~Class() 的对象？"] --> B{"只是临时借用且不逃逸？"}
    B -->|是| C["传指针 *T（保证被借对象活得更久）"]
    B -->|否| D{"需要多处共享所有权？"}
    D -->|单线程| E["包装为 Rc<T>，显式 Rc<T>(r.share())；用 Weak<T> 破环"]
    D -->|多线程| F["包装为 Arc<T>，显式 Arc<T>(a.share())；用 ArcWeak<T> 破环"]
    D -->|单一拥有者| G{"是否正在编写底层库原语转移所有权？"}
    G -->|是| H["谨慎标注 @allow('copy') 并写明 // SAFETY: 逻辑转移"]
    G -->|否| I["改为原地构造或通过 *T 初始化输出参数"]
```

### 何时 `@allow("copy")` 才合理？

合法用途仅限**库内部逻辑转移值句柄**且**保证旧槽位不再析构或已被置空**（例如 `std/core/rc.zx` 中的 `rcNewBox<T>` / `arcNewBox<T>` 将参数移入堆控制块，或 `std/sync/async.zx` 中 `Channel<T>::send`/`recv` 将元素移入/移出环形槽位）。

**不要**在业务代码里为了消掉 `E0248` 给 `String`、`Vec<T>` 或 `TcpStream` 随手加 `@allow("copy")`——那只会把编译期保护变成运行期双重释放！

```zynx
// expect-error: E0252
import "std/text/string";

fn main() => int {
    String a = String("hello");
    String b = a; // 合法转移（带 drop_flag 防双重释放）
    return a.len() + b.len(); // E0252：use of moved value 'a'
}
```

正确做法（借用 `*String` 或显式 `Rc<String>`）：

```zynx
import "std/io/console";
import "std/text/string";

fn printLen(*String s) => void {
    printf("len={}\n", s.len());
}

fn main() => int {
    String a = String("hello");
    printLen(&a);
    return 0;
}
```

预计输出：

```text
len=5
```

---

## 3. `*T` vs `Arena` vs `Rc<T>`/`Weak<T>` vs `Arc<T>`/`ArcWeak<T>`

```mermaid
flowchart LR
    Q["分配与生命周期模式"] --> P1["局部短借用 / 出参"] --> R1["*T（只传指针，不转移所有权）"]
    Q --> P2["批量请求/解析临时对象"] --> R2["Arena + registerDrop（一次性释放）"]
    Q --> P3["单线程图/共享对象"] --> R3["Rc<T> + Weak<T>（无原子开销）"]
    Q --> P4["跨线程共享对象"] --> R4["Arc<T> + ArcWeak<T>（原子 RC）"]
```

| 方案 | 线程安全 | 析构行为 | 典型开销 | 风险点 |
| --- | :---: | --- | --- | --- |
| `*T` 裸指针 | 视调用方而定 | 无自动析构 | 零 | 悬垂指针、空指针解引用 |
| `Arena` | 单线程 | `~Arena()` 依次执行 `registerDrop`（LIFO）再释放所有块 | 极低（bump 分配） | `reset()` 或离开作用域后指针全部失效 |
| `Rc<T>` / `Weak<T>` | **否**（单线程） | 强引用归零执行 `dropInPlace<T>`；`weakCount` 归零释放控制块 | 低（普通整数计数） | 循环引用泄漏（需用 `Weak<T>` 破环） |
| `Arc<T>` / `ArcWeak<T>` | **是** | 原子强引用归零执行 `dropInPlace<T>` | 中（原子操作） | 循环引用泄漏（需用 `ArcWeak<T>` 破环） |

### `Arena` 零碎片批分配 + `registerDrop` 示例

```zynx
import "std/core/arena";
import "std/io/console";

int gDrops = 0;

fn countDrop(*u8 p) => void {
    gDrops += 1;
}

fn main() => int {
    {
        Arena a = Arena(1024);
        *int xs = arenaAllocZeroed<int>(&a, 8);
        xs[0] = 7;
        a.registerDrop(xs as *u8, countDrop);
        printf("xs[0]={}\n", xs[0]);
    } // 离开作用域时按 LIFO 执行 countDrop，并一次性释放全部 Arena 块
    printf("drops={}\n", gDrops);
    return 0;
}
```

预计输出：

```text
xs[0]=7
drops=1
```

## 下一站

- 规范错误处理与 `--strict` → [03 错误处理选型与 `--strict` 实践](03-error-handling.md)
