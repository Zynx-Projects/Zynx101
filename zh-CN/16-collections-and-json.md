# 第 16 课：泛型容器与 JSON 处理

[← 上一课](15-reference-counting-rc-arc.md) | [目录](../README.md) | [下一课 →](17-math-complex-and-matrix.md)

## 1. 学习目标与前置知识 `必学` { #goals }

- **前置知识**：[第 15 课](15-reference-counting-rc-arc.md)。
- **本课目标**：
  1. 掌握 `std/vec::Vec<T>` 与 `std/collections` 的 4 个现代 RAII 泛型容器：`Deque<T>`、`RingBuf<T>`、`BitSet`、`HashMap<K, V>`。
  2. 理解 `HashMap<K, V>` 为何采用“开放寻址 + 墓碑标记 + 显式哈希/相等函数指针”。
  3. 学会使用零外部依赖的 `std/json` 序列化（`JsonBuf`）和提取字段（`json_get_str` / `json_get_int` / `json_find_raw`）。

---

## 2. 核心原理：容器全部基于确定性 RAII，无需手动 `free` `深入` { #core-model }

| 容器 | 模块 | 特点 | 常见复杂度 |
| --- | --- | --- | --- |
| `Vec<T>` | `std/vec` | 动态连续数组（倍增扩容） | `push` 均摊 O(1)、`get`/`set` O(1) |
| `Deque<T>` | `std/collections` | 环形双端动态队列 | 首尾 `push`/`pop` 均摊 O(1) |
| `RingBuf<T>` | `std/collections` | 固定容量 FIFO（零重分配） | 全部 O(1)，满时返回 `false` |
| `BitSet` | `std/collections` | 紧凑位图（`ceil(N/8)` 字节） | 置/清/测 O(1)，`count` 按位 popcount |
| `HashMap<K, V>` | `std/collections` | 开放寻址线性探测 + 墓碑 | 查找/插入均摊 O(1)，负载 >62.5% rehash |

> 旧的具体类型 `IntList` 和 `StrIntMap` 仍留在 `std/collections` 兼容历史代码，但新项目一律使用泛型 `Vec<T>` 与 `HashMap<K, V>`。

---

## 3. 渐进式实战 `必学` { #hands-on }

### 示例 1：`Vec<T>`、`Deque<T>`、`RingBuf<T>` 与 `BitSet`

```zynx
import "std/console";
import "std/option";
import "std/vec";
import "std/collections";

fn main() => int {
    Vec<int> v = Vec<int>();
    v.push(10);
    v.push(20);
    printf("vec len={} get1={} pop={}\n",
           v.len(), unwrapOr(v.get(1), -1), unwrapOr(v.pop(), -1));

    Deque<int> dq = Deque<int>();
    dq.pushBack(2);
    dq.pushFront(1);
    dq.pushBack(3);
    printf("dq front={} back={}\n",
           unwrapOr(dq.popFront(), -1), unwrapOr(dq.popBack(), -1));

    RingBuf<int> rb = RingBuf<int>(2);
    printf("rb push1={} push2={} push3={}\n",
           rb.push(100), rb.push(200), rb.push(300)); // true true false
    printf("rb peek={} pop={}\n",
           unwrapOr(rb.peek(), -1), unwrapOr(rb.pop(), -1));

    BitSet bs = BitSet(16);
    bs.set(1);
    bs.set(9);
    bs.set(14);
    bs.clearBit(9);
    printf("bs test1={} test9={} count={}\n", bs.test(1), bs.test(9), bs.count());
    return 0;
}
```

预计输出：

```text
vec len=2 get1=20 pop=20
dq front=1 back=3
rb push1=true push2=true push3=false
rb peek=100 pop=100
bs test1=true test9=false count=2
```

### 示例 2：`HashMap<K, V>`（自定义哈希与相等函数）

`std/collections` 已内置 `hashInt`/`eqInt` 和 `hashStr`/`eqStr` 两组常用函数指针。

```zynx
import "std/console";
import "std/option";
import "std/collections";

fn main() => int {
    HashMap<str, int> scores = HashMap<str, int>(hashStr, eqStr);
    scores.put("alice", 95);
    scores.put("bob", 88);
    scores.put("alice", 98); // 覆盖更新

    printf("len={} alice={} hasBob={}\n",
           scores.len(),
           unwrapOr(scores.get("alice"), -1),
           scores.contains("bob"));

    bool removed = scores.remove("bob");
    printf("removed={} afterLen={}\n", removed, scores.len());
    return 0;
}
```

预计输出：

```text
len=2 alice=98 hasBob=true
removed=true afterLen=1
```

### 示例 3：`std/json` 构造与字段提取

`std/json` 是纯 Zynx 实现的轻量 JSON 构建器与扫描器（供 `zxpkg`、`zxdb` 等工具复用）。注意 `JsonBuf` 是 `struct`（不是 `class`），使用完需要调用 `jb_free(&buf)` 或配合 `defer jb_free(&buf);` 释放！

```zynx
import "std/console";
import "std/json";

fn main() => int {
    JsonBuf b = jb_new();
    defer jb_free(&b);

    jb_raw(&b, "{");
    jb_str(&b, "name");
    jb_raw(&b, ":");
    jb_str(&b, "zynx");
    jb_raw(&b, ",");
    jb_str(&b, "ver");
    jb_raw(&b, ":");
    jb_int(&b, 2);
    jb_raw(&b, ",");
    jb_str(&b, "ok");
    jb_raw(&b, ":");
    jb_bool(&b, true);
    jb_raw(&b, "}");

    str text = jb_as_str(&b);
    printf("json={}\n", text);

    val (okName, name) = json_get_str(text, "name");
    val (okVer, ver) = json_get_int(text, "ver");
    val (okRaw, rawBool) = json_find_raw(text, "ok");
    printf("name=({}, {}) ver=({}, {}) ok=({}, {})\n",
           okName, name, okVer, ver, okRaw, rawBool);
    return 0;
}
```

预计输出：

```text
json={"name":"zynx","ver":2,"ok":true}
name=(true, zynx) ver=(true, 2) ok=(true, true)
```

---

## 4. 底层原理与边界 `深入` { #under-the-hood }

- **`HashMap` 的墓碑与重哈希**：删除时不能直接把槽清为 `0`（否则会打断线性探测链），而是标为 `2`（墓碑）。当 `(count + tombstones + 1) * 8 >= cap * 5` 时自动触发 `rehash`：若实际存活元素少于一半则原地清墓碑，否则倍增容量。
- **`HashMap` 的值类型提示**：`~HashMap()` 只释放 `slots` 数组本身，不会逐个销毁存储的 key/value。不要把需要手动释放的裸指针直接存进表里而忘记提前遍历释放。
- **`std/json` 的边界**：`json_get_str` / `json_get_int` 只扫描对象的**顶层字段**；如需解析嵌套对象，请先用 `json_find_raw` 取出子对象切片再递归调用。`json_get_str`（成功时 `ok == true`）返回的 `name` 经 `json_unescape_str` 在堆上分配，**用完必须显式调用 `str_free(name)`**（`(false, "")` 时无需释放）！而 `jb_as_str(&b)` 返回的是**借用切片**，一旦后续调用 `jb_free(&b)` 或继续向 `b` 追加引发扩容即失效。
- **`Vec<T>` 注意方法命名**：旧方法名为 `is_empty()`（蛇形），而新版 `Deque`/`RingBuf`/`HashMap` 为 `isEmpty()`（小驼峰）。

---

## 5. 常见报错与排查实录 `必学` { #common-errors }

- **误用 `Vec<int>` 的 `isEmpty()`**：当前 `std/vec` 中方法是 `is_empty()`。
- **忘记 `defer jb_free(&b);`**：`JsonBuf` 是普通 `struct`，没有析构函数，忘调 `jb_free` 会泄漏缓冲区。
- **`HashMap` 传入捕获闭包**：`HashMap` 构造函数要求裸函数指针 `(K) => int` 与 `(K, K) => bool`，不能传捕获外层变量的闭包（`E0217`）。

---

## 6. 横向对比与分级练习 `选学` { #comparison-and-exercises }

| 场景 | 首选类型 |
| --- | --- |
| 顺序动态列表 | `std/vec::Vec<T>` |
| 双端队列 / BFS | `std/collections::Deque<T>` |
| 定长无分配队列 | `std/collections::RingBuf<T>` |
| 键值查找表 | `std/collections::HashMap<K, V>` |
| 大量布尔标记 | `std/collections::BitSet` |
| 轻量 JSON 编解码 | `std/json` |

### 练习
1. **入门**：用 `HashMap<int, int>(hashInt, eqInt)` 统计 `[1, 2, 1, 3, 2, 1]` 每个数字出现的次数。
2. **进阶**：用 `Deque<int>` 写一个回文数组检查（同时从 `popFront` 和 `popBack` 对比）。
3. **挑战**：用 `JsonBuf` 序列化一个嵌套 JSON `{"meta":{"id":7},"status":"ok"}`，并用 `json_find_raw` + `json_get_int` 读出 `meta.id`。

<details>
<summary>参考思路（点击展开）</summary>

- 挑战题先 `val (ok1, meta) = json_find_raw(text, "meta");`，再对 `meta` 调 `json_get_int(meta, "id")`。

</details>

---

## 7. 本课速查卡 `必学` { #cheat-sheet }

| 操作 | 写法 |
| --- | --- |
| `Vec<T>` | `push` / `pop` / `get` / `set` / `len` / `is_empty` / `clear` |
| `Deque<T>` | `pushBack` / `pushFront` / `popBack` / `popFront` / `get` / `isEmpty` |
| `RingBuf<T>` | `RingBuf<T>(cap)` → `push` / `pop` / `peek` / `isFull` |
| `BitSet` | `BitSet(bits)` → `set` / `clearBit` / `test` / `count` / `reset` |
| `HashMap<K, V>` | `HashMap<K, V>(hashFn, eqFn)` → `put` / `get` / `contains` / `remove` |
| `JsonBuf` | `jb_new` / `jb_raw` / `jb_str` / `jb_int` / `jb_bool` / `jb_as_str` / `jb_free` |
| 下一步 | [第 17 课：数学库、复数与 `Matrix`](17-math-complex-and-matrix.md) |

---

[← 上一课](15-reference-counting-rc-arc.md) | [目录](../README.md) | [下一课：数学库、复数与 `Matrix` →](17-math-complex-and-matrix.md)

## 补充：容器所有权、元素析构与复杂度边界 `深入` { #supplement-notes }

- **容器均为 Move-Only**：`Vec<T>`、`Deque<T>`、`RingBuf<T>`、`BitSet`、`HashMap<K, V>` 均带有 `~Class()` 且无拷贝构造函数；按值拷贝会导致双重释放，请用指针传递。
- **元素析构限制**：**`Vec`/`Deque`/`RingBuf`/`HashMap` 在析构或 `clear()` 时均不会逐个调用元素的 `~T()` 析构函数**，也不要把拥有堆缓冲的类直接放进这些容器指望自动清理。
- **`HashMap<str, V>` 键所有权**：键仅借用传入的 `str` 切片（不复制字节），底层源字符串必须在 `HashMap` 使用期间保持有效；覆盖旧键时不自动释放旧 `value`。
- **细节与退化**：`HashMap` 查找均摊 `O(1)`，但哈希碰撞严重时退化为 `O(n)`（取决于自定义哈希质量）；`Vec<T>` 目前为蛇形 `is_empty()`，而 `Deque`/`RingBuf`/`HashMap` 为 `isEmpty()`（过渡期并存）。
