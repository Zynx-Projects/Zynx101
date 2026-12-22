# 第 14 课：分层内存控制、对齐分配与 `Arena`

[← 上一课](13-classes-interfaces-and-oop.md) | [目录](../README.md) | [下一课 →](15-reference-counting-rc-arc.md)

## 1. 学习目标与前置知识 `必学` { #goals }

- **前置知识**：[第 13 课](13-classes-interfaces-and-oop.md)。
- **本课目标**：
  1. 建立 Zynx 的“三层内存控制”全局视野：RAII/容器 → 共享引用计数 → `Arena` 与裸分配原语。
  2. 熟练使用 `std/mem` 的 L2 类型化/清零/对齐分配 API，避免手算 `sizeof` 与强转错误。
  3. 掌握 `std/arena::Arena` 的分块 bump 分配、`reset()` 复用与离开作用域整块回收。
  4. 牢记 `allocBytesAligned` 必须配对 `freeAligned`（反向指针布局）等安全铁律。

> **本课新词（点开看人话解释）**：[栈与堆](glossary.md#stack-heap) · [`Arena`](glossary.md#arena) · [悬垂指针](glossary.md#dangling-pointer)

---

## 2. 核心原理：按场景选最省心也最快的分配层 `深入` { #core-model }

```mermaid
flowchart TD
    Q["我需要一块动态内存"] --> A{"只在本作用域/对象内用？"}
    A -- "是" --> A1["默认推荐：栈值 / Vec / String / Matrix (RAII)"]
    A -- "否：需要多处共享" --> B{"跨线程吗？"}
    B -- "否" --> B1["std/rc::Rc#lt;T#gt; (第 15 课)"]
    B -- "是" --> B2["std/rc::Arc#lt;T#gt; (第 15 课)"]
    A -- "是：高频批量小对象" --> C1["std/arena::Arena (reset 复用 / 整块释放)"]
    A -- "底层协议/SIMD 对齐" --> D1["std/mem::allocBytesAligned / allocZeroed"]
```

**核心取舍**：Zynx `0.2.3` 没有 Stop-The-World GC，也没有 Rust 的完整跨分支借用检查器；它靠 **确定性 RAII + `Arena` + 库级 `Rc`/`Arc` + 透明 L0/L1/L2 原语** 让你按需控制每一字节。

---

## 3. 渐进式实战 `必学` { #hands-on }

### 示例 1：`std/mem` L2 类型化、缩放与对齐分配

```zynx
import "std/console";
import "std/mem";

fn main() => int {
    // 1. 类型化分配与清零
    *int nums = allocZeroed<int>(4);
    nums[0] = 10;
    nums[3] = 40;
    nums = reallocArray<int>(nums, 8); // 扩容：前 4 项保留，后 4 项未初始化
    nums[7] = 80;
    printf("n0={} n3={} n7={}\n", nums[0], nums[3], nums[7]);
    free(nums as *u8);

    // 2. 64 字节对齐分配（适合 SIMD/缓存行对齐缓冲）
    *u8 aligned = allocBytesAligned(128, 64);
    int addr = aligned as int;
    printf("mod64={}\n", addr & 63); // 0
    zeroBytes(aligned, 128);
    // 必须调用 freeAligned，绝不能直接调用 free(aligned)!
    freeAligned(aligned);
    return 0;
}
```

预计输出：

```text
n0=10 n3=40 n7=80
mod64=0
```

### 示例 2：`std/arena::Arena` 批量分配与 `reset()` 复用

为什么 `Arena` 这么快？因为每次分配只是在当前块里把游标 `used` 向上对齐并往前推（O(1) 指针递增），没有任何逐对象 `malloc`/`free` 开销；作用域结束时 `~Arena()` 一次性释放所有块。

```zynx
import "std/console";
import "std/arena";

struct TempNode {
    int id;
    float weight;
}

fn main() => int {
    Arena arena = Arena(4096); // 最小块大小 256 字节

    *TempNode nodes = arenaAlloc<TempNode>(&arena, 10);
    nodes[0] = TempNode { id: 1, weight: 0.5 };
    nodes[9] = TempNode { id: 10, weight: 9.5 };

    *int zeros = arenaAllocZeroed<int>(&arena, 8);
    *u8 raw64 = arena.allocBytes(32, 64);
    printf("id0={} z7={} aligned={} used={}\n",
           nodes[0].id, zeros[7], (raw64 as int) & 63, arena.bytesUsed());

    // 一键回卷所有块供下一帧/下一请求复用（不归还 OS 内存）
    arena.reset();
    printf("after_reset_used={}\n", arena.bytesUsed());

    return 0;
} // ~Arena() 自动释放全部底层块；切勿对 Arena 返回的指针调用 free()!
```

预计输出：

```text
id0=1 z7=0 aligned=0 used=256
after_reset_used=0
```

---

## 4. 底层原理：`allocBytesAligned` 的回溯指针布局 `深入` { #under-the-hood }

因为底层 `alloc(n)` 只保证基础堆对齐，而 `free(ptr)` 必须拿到最初 `alloc` 返回的基址，所以 `std/mem::allocBytesAligned` 在对齐后的地址**前 8 字节**偷偷存入了原始指针：

```text
原始 alloc(size + effAlign + 8) 返回 raw：
[ ... 前导填充 ... | raw_ptr (8B) | 对齐后的用户缓冲区 (size B) ... ]
                                   ▲
                        返回 aligned 给调用方（保证 aligned % effAlign == 0）
                        freeAligned(aligned) 读 *(aligned - 8) 拿回 raw 后 free(raw)
```

这就是为什么**把 `allocBytesAligned` 的返回值误传给 `free()` 会直接导致堆损坏**！

---

## 5. 常见安全陷阱与清单 `深入` { #safety-and-pitfalls }

| 陷阱 | 后果 | 正确做法 |
| --- | --- | --- |
| 对 `allocBytesAligned` 调 `free` | 堆损坏 / 崩溃 | 必须配对 `freeAligned` |
| 对 `Arena` 返回指针调 `free` | 双重释放 / 堆损坏 | 由 `~Arena()` 统一回收 |
| 在 `arena.reset()` 后继续读取旧指针 | 悬垂指针 / 静默覆写 | 仅在同一阶段内使用区域指针 |
| 依赖 `allocArray<T>` 返回值已清零 | macOS 等平台为未初始化脏数据 | 需要零值时显式用 `allocZeroed<T>` / `arenaAllocZeroed<T>` |
| 忘记检查 `count * sizeof(T)` 溢出 | 分配过小缓冲越界写 | 上层校验 `count >= 0` 与合理上限 |
| 忽略分配失败返回 `null` | 空指针解引用崩溃 | 旧版 `0.2.2` 下 Linux `mmap` 失败可能返回无效地址；**`0.2.3` 起三端统一返回 `null`**（`realloc_bytes` 失败保留原缓冲）。关键路径必须判空！ |

---

## 6. 横向对比与分级练习 `选学` { #comparison-and-exercises }

| 分配层 | Zynx API | 释放方式 | 适合场景 |
| --- | --- | --- | --- |
| L0/L1 原语 | `alloc` / `realloc_bytes` / `free` | 手动 `free` | 极简 C 式控制 |
| L2 类型化 | `allocArray<T>` / `allocZeroed<T>` / `reallocArray<T>` | 手动 `free(p as *u8)` | 底层容器实现 |
| L2 对齐 | `allocBytesAligned` / `freeAligned` | 手动 `freeAligned` | SIMD / 缓存行对齐 |
| 区域分配器 | `Arena` / `arenaAlloc<T>` / `arenaAllocZeroed<T>` | `reset()` / 自动 `~Arena()` | 解析器、请求级/帧级临时数据 |

### 练习
1. **入门**：用 `allocZeroed<float>(16)` 创建一个数组，验证所有元素初始均为 `0.0`，然后释放。
2. **进阶**：用一个 `Arena(256)` 连续分配 50 个 16 字节对齐的 64 字节块，观察它自动追加新 chunk 且 `bytesUsed()` 增长正常。
3. **挑战**：写一个“帧循环”模拟：在 `Arena(1024)` 上循环 5 轮，每轮分配临时 `int` 数组求和后 `arena.reset()`，验证 `bytesUsed()` 在每轮结尾归零。

<details>
<summary>参考思路（点击展开）</summary>

- 进阶题中 `256` 字节很快会被填满，`Arena` 内部会自动 `appendChunk`；`~Arena()` 会沿链表逐块释放。

</details>

---

## 7. 本课速查卡 `必学` { #cheat-sheet }

| 操作 | 写法 |
| --- | --- |
| 类型化分配/清零 | `allocArray<T>(n)` / `allocZeroed<T>(n)` |
| 缩放数组 | `ptr = reallocArray<T>(ptr, newN);` |
| 对齐分配与释放 | `p = allocBytesAligned(sz, 64); freeAligned(p);` |
| 区域分配器 | `Arena a = Arena(4096); *T p = arenaAlloc<T>(&a, n);` |
| 一键复用 | `a.reset();` |
| 下一步 | [第 15 课：引用计数 `Rc<T>` 与 `Arc<T>`](15-reference-counting-rc-arc.md) |

---

[← 上一课](13-classes-interfaces-and-oop.md) | [目录](../README.md) | [下一课：引用计数 `Rc<T>` 与 `Arc<T>` →](15-reference-counting-rc-arc.md)

## 补充：分配契约与 `Arena` 生命周期边界 `深入` { #supplement-notes }

- **`reallocArray` 失败契约**：失败返回 `null` 时**原缓冲区保持有效未释放**；切勿直接写 `p = reallocArray(p, n);` 覆盖原指针（会导致泄漏），应先存临时变量判空。
- **`Arena` 重要限制**：`Arena` 是 **Move-Only** RAII 类（勿按值复制）；`reset()` 与 `~Arena()` 仅按块整体归零/释放内存，**不会逐个调用存放在其中的对象 `~T()` 析构函数**，且 `reset()` 后已分配 chunk 仍常驻内存供复用。
- **负数/溢出契约**：`allocArray<T>(count)` / `allocZeroed<T>(count)` 在 `count <= 0` 时返回 `null`；调用方仍需防范 `count * sizeof(T)` 整数溢出。
- **L0/L1/L2 分层说明**：L0 = 底层 `@extern("native")` 原语（`alloc`/`realloc_bytes`/`free`），L1 = 薄包装/对齐助手，L2 = 泛型安全封装（`allocArray<T>`、`allocZeroed<T>`、`Arena`）。注意本章演示代码为篇幅简洁省略了部分 `null` 判空，生产代码请一律判空！
