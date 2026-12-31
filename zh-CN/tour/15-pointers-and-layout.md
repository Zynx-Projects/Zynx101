# 15 裸指针、`@repr(C)` 布局与 `new`/`delete`

> **一句话定位**：掌握 `*T` 取址/解引用、`sizeof` 与 `@repr(C)` 精确填充布局，以及堆对象 `new`/`delete` 和跨分支静态释放检查（`E0244`/`E0245`）。 · **预计耗时**：10 分钟 · **前置**：[14 泛型容器、JSON 与标量数学](14-collections-json-and-math.md)

## 1. 第一个指针与堆对象示例

Zynx 的指针语法接近 C：`&x` 取地址、`*p` 解引用、`p.field` 自动解引用结构体/类字段；堆上的 `class` 用 `new` 分配、用 `delete` 销毁释放（`delete null` 保证安全空操作）：

```zynx
import "std/io/console";

class Node {
    pub int value;
    pub Node(int v) { this.value = v; }
    ~Node() { printf("drop Node({})\n", this.value); }
}

fn main() => int {
    int x = 40;
    *int px = &x;
    *px = *px + 2;
    printf("x={}\n", x);

    *Node n = new Node(7);
    printf("node={}\n", n.value);
    delete n;
    n = null;
    delete n; // delete null 是安全的空操作
    return 0;
}
```

输出：

```text
x=42
node=7
drop Node(7)
```

**动手试一试**：删掉 `n = null; delete n;`，换成把 `n` 直接置为另一个 `Node` 再观察析构输出顺序。

## 2. 核心概念

### 2.1 `sizeof(T)` 与 `@repr(C)` 对齐填充

用 `@repr(C)` 标注 `struct` 可保证字段按 C ABI 自然对齐与填充规则排列，适用于网络协议头与 `@extern("c")` 互操作：

```zynx
import "std/io/console";

@repr(C)
struct Header {
    u8 tag;
    i32 length;
    u16 flags;
}

@repr(C)
struct PackedHeader {
    i32 length;
    u16 flags;
    u8 tag;
}

fn main() => int {
    Header h = Header { tag: 1, length: 64, flags: 3 };
    int offLen = ((&h.length as int) - (&h as int));
    int offFlags = ((&h.flags as int) - (&h as int));
    printf("Header size={} offsets=(0, {}, {})\n", sizeof(Header), offLen, offFlags);
    printf("PackedHeader size={}\n", sizeof(PackedHeader));
    return 0;
}
```

输出：

```text
Header size=12 offsets=(0, 4, 8)
PackedHeader size=8
```

`Header` 的内存布局（总长 12 字节，对齐 4 字节）：

```text
offset: 0    1  2  3   4  5  6  7   8  9  10 11
bytes : [tag][  pad  ][  length  ][flags][ pad ]
```

把字段从大到小排列为 `PackedHeader` 后，总大小直接从 12 B 降到 8 B。

### 2.2 裸指针下标与越界边界

与切片 `[]T` 和字符串 `str` 不同，裸指针下标 `p[i]` **不做运行时越界检查**（即便未开启 `--unchecked`），语义与 C 完全一致：

```zynx
import "std/io/console";

fn main() => int {
    []int buf = [10, 20, 30];
    *int p = &buf[0];
    printf("{} {} {}\n", p[0], p[1], p[2]);
    return 0;
}
```

输出：

```text
10 20 30
```

在普通应用逻辑中请优先使用切片 `[]T` 或 `Vec<T>`，把裸指针下标限制在底层数据结构与 FFI 边界。

## 3. 常见编译错误：跨分支保守 `may-be-freed` 检查

编译器在直线路径以及 `if`/`else`/`match` 分支合并后跟踪局部类指针是否可能已被 `delete`（**不追踪指针别名**）：

- 重复 `delete` → **`E0244`**
- `delete` 后继续访问字段/解引用/下标 → **`E0245`**

### 3.1 分支合并后的重复释放（`E0244`）

```zynx
// expect-error: E0244
class Item {
    pub int v;
    pub Item(int v) { this.v = v; }
    ~Item() {}
}

fn main() => int {
    *Item p = new Item(1);
    bool flag = true;
    if flag {
        delete p;
    }
    delete p;
    return 0;
}
```

**修复**：把 `delete p;` 统一放到分支结束后只执行一次，或优先使用栈上 RAII 对象 `Item p = Item(1);`。

### 3.2 释放后使用（`E0245`）

```zynx
// expect-error: E0245
class Item {
    pub int v;
    pub Item(int v) { this.v = v; }
    ~Item() {}
}

fn main() => int {
    *Item p = new Item(5);
    delete p;
    return p.v;
}
```

**修复**：在 `delete p;` 之前读出需要的值 `int val = p.v;`，或改用栈变量/智能指针。

## 4. 深入原理

<details>
<summary>深入：静态 <code>may-be-freed</code> 的能力边界与 <code>delete</code> 底层行为</summary>

- `new T(args...)` 调用 `alloc(sizeof(T))` 分配内存、清零、初始化 `__vptr`（若为多态类）、再调用构造函数并返回 `*T`。
- `delete p` 先判空（`p == null` 直接跳过）；非空时通过 `__vptr->dtor_fn`（多态）或静态 `~T(p)` 析构，再调用 `free(p as *u8)`。
- **静态检查边界**：
  - `E0244` / `E0245` 只跟踪同一个局部指针符号名（支持 `if`/`else`/`match` 合并）。
  - 若执行 `*Item alias = p; delete p; return alias.v;`，由于**不追踪别名**，编译期不会报 `E0245`——运行时 `-g` 毒化检测也尚未实现，因此应优先用栈 RAII 或 `Rc<T>`/`Arc<T>`。

</details>

## 5. 动手练习

1. **基础**：定义一个 `@repr(C)` 结构体 `{ u8 a; int b; u8 c; }`，用 `sizeof` 和指针减法打印总大小与每个字段的偏移。
   <details><summary>提示</summary>字段 `b`（`int`）占 8 字节并按 8 字节对齐，总大小应为 24 字节。</details>
2. **进阶**：写一个 `if cond { delete p; } else { ... }` 代码段，确认只在 `if` 分支释放后访问 `p.v` 也会被 `E0245` 拦截。
   <details><summary>提示</summary>合并后的 `may-be-freed` 集合取各可达分支的并集。</details>
3. **挑战**：把 §2.1 的 `Header` 改为小端字节序打包/解包到 `u8[8]`（手动位移），对比直接 `@repr(C)` 强转的优缺点。
   <details><summary>提示</summary>网络协议线格式建议显式位移编解码，避免主机端序与隐式 padding 差异。</details>

## 6. 速查表与下一站

| 语法 / 诊断 | 含义 |
| --- | --- |
| `*T` / `&x` / `*p` / `p[i]` | 裸指针类型、取址、解引用、无检查下标 |
| `sizeof(T)` / `@repr(C)` | 编译期字节大小 / C ABI 自然对齐与填充 |
| `new T(...)` / `delete p` | 堆类分配与析构释放（`delete null` 安全） |
| `E0244` / `E0245` | 跨分支重复 `delete` / 释放后访问（无别名追踪） |

- **下一站**：[16 分层内存控制与 `Arena::registerDrop`](16-allocators-and-arena.md)
