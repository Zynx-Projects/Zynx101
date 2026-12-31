# 06 结构体与 this 扩展函数

> **一句话定位**：掌握按值 `struct`、字段字面量、嵌套结构体，以及零虚表静态重写的 `this` 扩展函数。 · **预计耗时**：7 分钟 · **前置**：[05 函数、重载、变参、默认/命名参数与解构](05-functions-and-ergonomics.md)

## 1. 先跑起来

```zynx
import "std/io/console";

struct Vec2 {
    float x;
    float y;
}

fn normSq(this Vec2 v) => float => v.x * v.x + v.y * v.y;

fn translate(this Vec2 v, float dx, float dy) => Vec2 {
    return Vec2 { x: v.x + dx, y: v.y + dy };
}

fn main() => int {
    val p = Vec2 { x: 3.0, y: 4.0 };
    val q = p.translate(1.0, -2.0);
    printf("normSq={%.1} q=({%.1}, {%.1})\n", p.normSq(), q.x, q.y);
    return 0;
}
```

预计输出：

```text
normSq=25.0 q=(4.0, 2.0)
```

**动手试一试**：再写一个扩展函数 `fn manhattan(this Vec2 v) => float`，用 `p.manhattan()` 和 `manhattan(p)` 两种写法分别调用验证。

## 2. 结构体组合与扩展函数

### 2.1 字段字面量、嵌套结构体与按值拷贝

结构体至少需要一个字段；字面量使用 `Name { field: value }`（建议列出全部字段，未知字段报 `E0210`）。结构体默认按值存储和传递（裸指针与 `@repr(C)` 布局将在 [15 裸指针与 `@repr(C)`](15-pointers-and-layout.md) 展开）。

```zynx
import "std/io/console";

struct Point {
    int x;
    int y;
}

struct Rect {
    Point origin;
    int w;
    int h;
}

fn area(this Rect r) => int => r.w * r.h;

fn main() => int {
    Rect r = Rect {
        origin: Point { x: 2, y: 5 },
        w: 6,
        h: 4,
    };
    Rect copy = r;
    copy.origin.x = 9;
    printf("r.x={} copy.x={} area={}\n", r.origin.x, copy.origin.x, r.area());
    return 0;
}
```

预计输出：

```text
r.x=2 copy.x=9 area=24
```

### 2.2 `this` 扩展函数：零虚表静态重写

顶层函数只要在首个形参前加上 `this`，编译器就会在语义阶段把 `v.method(a, b)` 静态重写为 `method(v, a, b)`，不生成任何虚表，也无需把方法塞进 `struct` 定义里。

```zynx
import "std/io/console";

struct Counter {
    int value;
}

fn next(this Counter c, int step = 1) => Counter {
    return Counter { value: c.value + step };
}

fn main() => int {
    val c0 = Counter { value: 10 };
    val c1 = c0.next(1);
    val c2 = c1.next(step: 5);
    val c3 = next(c2);
    printf("c0={} c1={} c2={} c3={}\n", c0.value, c1.value, c2.value, c3.value);
    return 0;
}
```

预计输出：

```text
c0=10 c1=11 c2=16 c3=17
```

> 提示：省略尾部默认参数时请直接用自由函数调用 `next(c2)`；方法语法 `c1.next(step: 5)` 支持显式或命名参数。

## 3. 常见编译错误

### 3.1 结构体字面量包含未知字段（`E0210`）

```zynx
// expect-error: E0210
struct Pair {
    int left;
    int right;
}

fn main() => int {
    val p = Pair { left: 1, bad: 0 };
    return p.left;
}
```

**修复**：改正未知字段名为结构体中已声明的字段（如 `Pair { left: 1, right: 0 }`）；未知结构体名或泛型结构体缺少 `<T...>` 同样报 `E0210`。

### 3.2 空结构体或按值无限递归（`E0212`）

```zynx
// expect-error: E0212
struct Empty {
}

fn main() => int {
    return 0;
}
```

**修复**：至少声明一个字段。按值直接包含自身也会报 `E0212`（需用切片或指针打破递归，见 [15 裸指针与 `@repr(C)`](15-pointers-and-layout.md)）。

## 4. 深入：静态重写与内存布局

<details>
<summary>深入：结构体对齐布局与 C / Rust / Go 对比</summary>

```text
struct Rect { Point origin; int w; int h; }   (sizeof = 32B, align = 8B)
┌────────────┬────────────┬────────────┬────────────┐
│ origin.x   │ origin.y   │ w          │ h          │
│ offset 0   │ offset 8   │ offset 16  │ offset 24  │
└────────────┴────────────┴────────────┴────────────┘

调用重写：r.area()  ──(编译期静态解析)──▶  area(r)   (0 虚表, 0 动态派发)
```

| 特性 | Zynx (`struct`) | C (`struct`) | Rust (`struct`) | Go (`struct`) |
| --- | --- | --- | --- | --- |
| 方法语法 | 顶层 `fn f(this T v)` | 无 | `impl T { fn f(&self) }` | `func (v T) f()` |
| 运行时虚表 | 无（需要多态用 `class` / `interface`） | 无 | 无（需要多态用 `dyn Trait`） | 仅接口盒存在 |
| 构造检查 | 拦截未知字段与缺省泛型参数（`E0210`） | 允许省略并清零 | 必须写全字段 | 允许省略并取零值 |

</details>

## 5. 分级练习

1. **基础**：定义 `struct Temp { float c; }` 和扩展函数 `fn toF(this Temp t) => float`，将 `25.0` 转为 `77.0` 打印。
   <details><summary>提示</summary>`t.c * 1.8 + 32.0`。</details>
2. **进阶**：定义 `struct Range { int lo; int hi; }`，实现 `contains(this Range r, int x) => bool` 和 `len(this Range r) => int`。
   <details><summary>提示</summary>`x >= r.lo && x < r.hi`；`if r.hi > r.lo { r.hi - r.lo } else { 0 }`。</details>
3. **排障**：把 `if (Pair { left: 1, right: 2 }.left == 1)` 的括号去掉，观察解析歧义。
   <details><summary>提示</summary>条件位置裸 `Pair {` 会被解析成 `if` 块体，结构体字面量需加圆括号。</details>

## 6. 速查表与下一站

| 写法 | 用途 |
| --- | --- |
| `struct S { int a; float b; }` | 声明按值结构体（至少 1 字段） |
| `val s = S { a: 1, b: 2.0 };` | 字面量构造（建议写全字段） |
| `fn foo(this S s) => int => s.a;` | `this` 扩展函数（支持 `s.foo()` 静态调用） |
| `sizeof(S)` | 查询对齐后的字节大小 |

- 下一站 → [07 切片、UTF-8 字符串与拥有语义](07-slices-and-strings.md)
