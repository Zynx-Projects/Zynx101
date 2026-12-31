# 16 分层内存控制与 `Arena::registerDrop`

> **一句话定位**：按 L0（原始字节）→ L2（类型化/对齐助手与 `Arena` 区域分配器）分层管理内存，掌握三端统一的 OOM 返回 `null` 语义与 `Arena::registerDrop` LIFO 析构回调。 · **预计耗时**：10 分钟 · **前置**：[15 裸指针、`@repr(C)` 布局与 `new`/`delete`](15-pointers-and-layout.md)

## 1. 第一个 `Arena` + `registerDrop` 示例

批量构建 AST、协议帧或临时图节点时，使用 `std/core/arena::Arena` 可以做到 O(1) 指针碰撞分配，并在退出作用域时一次性释放所有内存块；需要顺带清理外部句柄/元素时，注册 `registerDrop` 回调即可：

```zynx
import "std/io/console";
import "std/core/arena";

struct Item {
    int id;
}

fn onDrop(*u8 raw) => void {
    *Item it = raw as *Item;
    printf("drop Item({})\n", it.id);
}

fn main() => int {
    Arena arena = Arena(1024);
    *Item a = arenaAllocZeroed<Item>(&arena, 1);
    a.id = 1;
    arena.registerDrop(a as *u8, onDrop);

    *Item b = arenaAlloc<Item>(&arena, 1);
    b.id = 2;
    arena.registerDrop(b as *u8, onDrop);

    printf("used={}B\n", arena.bytesUsed());
    return 0;
}
```

输出：

```text
used=16B
drop Item(2)
drop Item(1)
```

**动手试一试**：在 `return 0;` 之前显式调用一次 `arena.reset();` 再打印 `arena.bytesUsed()`，你会看到 `onDrop` 在 `reset()` 时就按 LIFO 顺序触发，字节数归 `0`，而且底层内存块保留复用。

## 2. L0–L2 内存分层总览

| 层级 | API（来自 `std/core/mem` / `std/core/arena`） | 关键语义 |
| --- | --- | --- |
| **L0 原始** | `alloc`、`realloc_bytes`、`copy_bytes`、`free`、`str_free`、`str_from_parts` | `free(null)` 安全；`str_free` 仅释放堆所有权 `str` |
| **L2 类型化** | `zeroBytes`、`allocArray<T>`、`allocZeroed<T>`、`reallocArray<T>` | 按 `sizeof(T)` 计算字节数，`count <= 0` 返回 `null` |
| **L2 对齐/切片** | `allocBytesAligned` / `freeAligned`、`sliceFromParts<T>` | 对齐块须用 `freeAligned` 释放，**禁止**混用 `free` |
| **L2 区域分配** | `Arena`、`arenaAlloc<T>`、`arenaAllocZeroed<T>`、`registerDrop`、`reset` | 批量分配、LIFO 回调、离开作用域自动销毁 |

> **三端统一 OOM 语义**：在 Windows x64、Linux x64（`mmap`）和 macOS ARM64 上，内存耗尽时分配原语统一返回 **`null`**（不中止进程），调用方在关键路径上应检查 `p == null`。

### 2.1 类型化分配、对齐分配与 `sliceFromParts<T>`

```zynx
import "std/io/console";
import "std/core/mem";

fn main() => int {
    *int nums = allocZeroed<int>(4);
    if nums == null { return 1; }
    nums[0] = 10;
    nums[3] = 40;
    []int view = sliceFromParts<int>(nums, 4);
    printf("slice=({}, {})\n", view[0], view[3]);

    nums = reallocArray<int>(nums, 6);
    if nums != null {
        free(nums as *u8);
    }

    *u8 aligned = allocBytesAligned(64, 64);
    if aligned != null {
        zeroBytes(aligned, 64);
        printf("aligned64={}\n", ((aligned as int) & 63) == 0);
        freeAligned(aligned);
    }
    return 0;
}
```

输出：

```text
slice=(10, 40)
aligned64=true
```

### 2.2 `Arena::registerDrop` 零开销规则

- 不调用 `registerDrop` 时，`this.drops` 为 `null`，无任何额外节点分配。
- 每次调用 `registerDrop(ptr, dropFn)` 压入单链表头部，因此在 `reset()` 或 `~Arena()` 时严格按 **LIFO（后注册先执行）** 运行，随后释放全部内存块。
- 切勿把 `arenaAlloc` 返回的指针传给 `free`，也切勿在 `reset()` 或离开作用域后继续访问。

## 3. 常见错误与检查

### 3.1 `Arena` 移动后再次使用（`E0252`）

```zynx
// expect-error: E0252
import "std/core/arena";

fn badPass(Arena a) => int => a.bytesUsed();

fn main() => int {
    Arena arena = Arena(512);
    int n = badPass(arena);
    return n + arena.bytesUsed(); // E0252：use of moved value 'arena'
}
```

**修复**：传入指针 `*Arena`，例如 `fn goodPass(*Arena a) => int => a.bytesUsed();`。

### 3.2 `registerDrop` 不接受捕获闭包（`E0217`）

`registerDrop` 签名要求裸函数指针 `fn(*u8) => void`（零额外堆环境）：

```zynx
// expect-error: E0217
import "std/core/arena";

fn main() => int {
    int tag = 1;
    Arena arena = Arena(512);
    *u8 p = arena.allocBytes(16, 8);
    fn(*u8) => void cb = (*u8 ptr) => void { int t = tag; };
    arena.registerDrop(p, cb);
    return 0;
}
```

**修复**：使用无捕获的顶层函数或非捕获 lambda，把需要的上下文放进 `ptr` 指向的结构体中。

## 4. 深入原理

<details>
<summary>深入：<code>allocBytesAligned</code> 的回溯指针与 <code>Arena</code> 分块结构</summary>

```text
allocBytesAligned(size, align):
  alloc(size + effAlign + 8)
  [ raw ... | raw_ptr (8 B) @ aligned-8 | aligned user buffer (size B) ]
                                          ^ 返回给用户；freeAligned 从 aligned-8 读回 raw 再 free(raw)
```

- `effAlign` 最小钳制为 `8`；把 `allocBytesAligned` 返回的指针误传给 `free` 会破坏堆元数据，属于未定义行为。
- `Arena` 构造函数把 `defaultBlockSize` 最小钳制为 `256` 字节；若单次请求超出当前块剩余空间，会追加一个至少 `size + effAlign` 字节的新块。
- 对比 `std/core/mem::alloc`：逐对象 `malloc`/`free` 开销大且易漏释放；`Arena` 适合生命周期一致的批处理任务，单个热对象则用栈值或 `Rc<T>`/`Arc<T>`。

</details>

## 5. 动手练习

1. **基础**：用 `allocArray<int>(5)` 分配数组并逐项写入平方数，用 `sliceFromParts<int>` 打印，最后用 `free(ptr as *u8)` 释放。
   <details><summary>提示</summary>`allocArray` 不清零，务必先初始化每个元素再读取。</details>
2. **进阶**：在 `Arena` 上连续两轮调用 `arenaAllocZeroed<int>`，两轮之间调用 `arena.reset()`，观察 `bytesUsed()` 的变化。
   <details><summary>提示</summary>`reset()` 会把每块的 `used` 归零但保留已分配的 chunk 供下轮复用。</details>
3. **挑战**：写一个带 `registerDrop` 的 `Arena`，在里面放置 3 个不同 `id` 的结构体，验证 `reset()` 后再次注册新对象时的两次 LIFO 顺序。
   <details><summary>提示</summary>第一批回调在 `reset()` 时执行，第二批在 `~Arena()` 时执行。</details>

## 6. 速查表与下一站

| API | 用途与配对释放 |
| --- | --- |
| `alloc` / `realloc_bytes` / `copy_bytes` | L0 字节分配；配对 `free`（`str_free` 专用于堆 `str`） |
| `allocArray<T>` / `allocZeroed<T>` / `reallocArray<T>` | L2 类型化分配；配对 `free(ptr as *u8)` |
| `allocBytesAligned` / `freeAligned` | L2 对齐分配；**必须**成对调用 |
| `Arena` / `arenaAlloc<T>` / `registerDrop` | 区域 bump 分配；`reset()`/`~Arena()` 触发 LIFO 回调 |

- **下一站**：[17 引用计数 `Rc` / `Arc` 与弱引用 `Weak`](17-rc-arc-and-weak.md)
