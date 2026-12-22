# 第 9 课：结构体、裸指针、对齐与 `@repr(C)`

[← 上一课](08-generics-and-monomorphization.md) | [目录](../README.md) | [下一课 →](10-slices-strings-and-utf8.md)

## 1. 学习目标与前置知识 `必学` { #goals }

- **前置知识**：[第 8 课](08-generics-and-monomorphization.md)。
- **本课目标**：
  1. 掌握 `struct` 的定义、全字段初始化、值拷贝语义与链表式递归指针字段。
  2. 熟练使用取址 `&x`、解引用 `*p`、自动一层解引用 `p.field`、`sizeof(T)` 与指针下标 `p[i]`。
  3. 理解字段自然对齐与填充字节，用 `@repr(C)` 锁定与 C ABI 一致的二进制布局。
  4. 避开悬垂栈指针与 `null` 缺类型（`E0203`）等常见陷阱。

> **本课新词（点开看人话解释）**：[栈与堆](glossary.md#stack-heap) · [裸指针 `*T`](glossary.md#raw-pointer) · [浅拷贝](glossary.md#shallow-copy) · [对齐与 `@repr(C)`](glossary.md#alignment) · [UB](glossary.md#ub)

---

## 2. 核心原理：内存是带对齐规则的连续字节 `必学` { #core-model }

以一个包含 `u8`、`int`、`u8` 的结构体为例（64 位平台）：

```text
struct Padded { u8 a; int b; u8 c; }

偏移:  0     1..7        8..15          16    17..23
布局: [ a ] [ padding ] [      b      ] [ c ] [ tail padding ]
大小: 24 字节（整体对齐到最大字段对齐 8B）
```

调整字段顺序为 `{ int b; u8 a; u8 c; }` 后，总大小从 **24 字节** 缩减为 **16 字节**！

| 类型（64 位平台） | 大小 | 对齐 | 说明 |
| --- | ---: | ---: | --- |
| `u8` / `i8` / `bool` | 1 B | 1 B | 字节与布尔 |
| `i16` / `u16` | 2 B | 2 B | 短整数 |
| `i32` / `u32` / `f32` | 4 B | 4 B | 32 位定宽/单精度 |
| `int` / `i64` / `u64` / `float` / `f64` / `*T` / `fn` | 8 B | 8 B | 字长与指针 |
| `str` | 16 B | 8 B | `{ *u8 ptr, int len }` |
| `[]T` | 24 B | 8 B | `{ *T ptr, int len, int cap }` |
| `any` | 24 B | 8 B | `{ tag: 8B, payload: 16B }` |
| `Fn(...) => R` | 16 B | 8 B | `{ fn_ptr: 8B, env_ptr: 8B }` |

---

## 3. 渐进式实战 `必学` { #hands-on }

### 示例 1：`struct` 值语义、单层自动解引用与自引用节点

```zynx
import "std/console";

struct Node {
    int value;
    *Node next;
}

fn mutate(*Node n, int delta) => void {
    // 指针访问字段支持单层自动解引用：n.value 等价于 (*n).value
    n.value += delta;
}

fn main() => int {
    Node tail = Node { value: 20, next: null };
    Node head = Node { value: 10, next: &tail };
    mutate(&head, 5);
    // 多层指针链仍然通过字段依次解引用
    printf("head={} tail={} next_val={}\n", head.value, tail.value, head.next.value);
    return 0;
}
```

预计输出：

```text
head=15 tail=20 next_val=20
```

### 示例 2：`@repr(C)` 与 `sizeof(Type)` 布局实测

```zynx
import "std/console";

@repr(C)
struct PacketHeader {
    u8 version;
    u8 flags;
    u16 length;
    u32 seq;
}

struct LooseLayout {
    u8 a;
    int b;
    u8 c;
}

struct TightLayout {
    int b;
    u8 a;
    u8 c;
}

fn main() => int {
    printf("PacketHeader={} Loose={} Tight={}\n",
           sizeof(PacketHeader), sizeof(LooseLayout), sizeof(TightLayout));
    // PacketHeader: 1 + 1 + 2 + 4 = 8 bytes
    // LooseLayout:  1 + 7pad + 8 + 1 + 7pad = 24 bytes
    // TightLayout:  8 + 1 + 1 + 6pad = 16 bytes
    return 0;
}
```

预计输出：

```text
PacketHeader=8 Loose=24 Tight=16
```

### 示例 3：堆数组与未检查指针下标

```zynx
import "std/console";
import "std/mem";

fn main() => int {
    *int buf = allocArray<int>(3);
    buf[0] = 11;
    buf[1] = 22;
    buf[2] = 33;
    *int mid = &buf[1];
    printf("mid={} next={}\n", *mid, mid[1]);
    // 释放必须传回原始基址，绝不能传 mid
    free(buf as *u8);
    return 0;
}
```

预计输出：

```text
mid=22 next=33
```

> 语法提示：`sizeof` 只接受**类型**，不接受表达式（写成 `sizeof(Node)`，不能写 `sizeof(node)`）。

---

## 4. 底层原理与歧义陷阱 `深入` { #under-the-hood }

1. **`if`/`while`/`match` 条件里的结构体字面量**：解析器在条件位置见到裸 `IDENT {` 会优先把 `{` 当作块体开始。若确实要在条件里构造结构体，请包上括号：
   ```zynx
   // no-compile: 正确写法示例
   if (Point { x: 1, y: 2 }.x == 1) { ... }
   ```
2. **禁止按值无限递归**：`struct Bad { Bad child; }` 会报 `E0212`；用 `*Bad` 或 `[]Bad` 打破递归环。
3. **结构体至少一个字段**：空结构体 `struct Empty {}` 在 `sema` 阶段报 `E0212`。
4. **ABI 注意事项**：在 Zynx `0.2.3` 中，`layout.zx` 对所有结构体按自然对齐布局，但当前 `x64` / `arm64` 代码生成器在函数传参/返回时仍将结构体按内存槽/`sret` 隐藏指针传递，而非 Win64/SysV 小结构体寄存器打包（详见 [第 20 课](20-ffi-and-c-abi.md) 与 [附录 D](appendix-d-internals-and-perf.md)）。
5. **绝对不要返回局部变量的地址**：栈帧在 `return` 后立即失效，需要跨函数存活的数据请使用 `std/mem`、`std/arena`、`class` 或 `std/rc`。

---

## 5. 常见报错与排查实录 `必学` { #common-errors }

```text
error[E0203]: `null` requires explicit type context
```
- **原因**：写了 `p = null;`（隐式声明无法推断指针目标类型）。
- **修复**：改为 `*Node p = null;`。

```text
error[E0210]: invalid struct literal
```
- **原因**：字段缺失、重复或使用了未知字段名（结构体字面量要求给出**全部**字段，且用 `:` 分隔）。

---

## 6. 横向对比与分级练习 `选学` { #comparison-and-exercises }

| 特性 | Zynx `0.2.3` | C | Rust |
| --- | --- | --- | --- |
| 默认布局 | 字段声明序自然对齐 | 字段声明序自然对齐 | 编译器可重排（除非 `#[repr(C)]`） |
| 锁定 C 布局 | `@repr(C)` | 默认 | `#[repr(C)]` |
| 自动解引用 | 单层 `p.field` | 需用 `p->field` | 自动多层解引用 |
| 指针算术/下标 | `p[i]`（无界检查） | `p[i]`（无界检查） | 需 `unsafe` `.add()` |

### 练习
1. **入门**：定义一个 `@repr(C)` 的 RGB 颜色结构体（3 个 `u8`）和 RGBA（4 个 `u8`），用 `sizeof` 验证分别是 3 和 4。
2. **进阶**：写一个 `swapInts(*int a, *int b)` 函数并验证。
3. **挑战**：用 3 个栈上的 `Node` 组成单链表 `1 -> 2 -> 3 -> null`，写 `sumList(*Node head) => int` 遍历求和。

<details>
<summary>参考思路（点击展开）</summary>

- 挑战题中 `while cur != null { total += cur.value; cur = cur.next; }`。

</details>

---

## 7. 本课速查卡 `必学` { #cheat-sheet }

| 操作 | 写法 |
| --- | --- |
| C 布局结构体 | `@repr(C) struct S { u16 a; u32 b; }` |
| 全字段构造 | `S { a: 1, b: 2 }` |
| 取址 / 解引用 | `&x` / `*p` / `p.field`（自动一层） |
| 空指针声明 | `*Node p = null;` |
| 类型大小 | `sizeof(S)`（仅接受类型） |
| 下一步 | [第 10 课：切片、UTF-8 字符串与拥有语义](10-slices-strings-and-utf8.md) |

---

[← 上一课](08-generics-and-monomorphization.md) | [目录](../README.md) | [下一课：切片、UTF-8 字符串与拥有语义 →](10-slices-strings-and-utf8.md)

## 指针与 `@repr(C)` 关键边界 `深入` { #supplement-notes }

- **`@repr(C)` 与默认布局**：当前 `layout.zx` 对两者均按声明序自然对齐计算偏移；但**跨 C ABI（`@extern("c")` / `@export("c")`）或二进制协议锁定布局时必须显式写 `@repr(C)`**。
- **`val` 与裸指针**：不要对 `val` 不可变绑定取地址再经指针写入——裸指针绕过 `val` 的静态不可变检查。
- **结构体拷贝与比较**：含指针字段的 `struct` 赋值/传参为**浅拷贝**；结构体不支持默认逐字段 `==`（需显式写比较函数）。
- **指针运算**：支持 `*T` 下标 `p[i]`（**不检查越界**）、指针判等/判空 `p == null`；如需指针偏移或差值，通常显式转为整数计算 `(p as int) + offset`（注意平台位宽与对齐）。
- **`allocArray` OOM**：`0.2.2` 的 Linux `mmap` 失败可能返回无效地址；`0.2.3` 起三端统一返回 `null`，调用方应对返回指针判空。
