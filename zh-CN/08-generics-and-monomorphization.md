# 第 8 课：泛型与编译期单态化

[← 上一课](07-functions-overloads-and-ergonomics.md) | [目录](../README.md) | [下一课 →](09-structs-pointers-and-layout.md)

## 1. 学习目标与前置知识 `必学` { #goals }

- **前置知识**：[第 7 课](07-functions-overloads-and-ergonomics.md)。
- **本课目标**：
  1. 编写泛型函数 `fn<T>`、泛型结构体 `struct<T>`、泛型枚举 `enum<T>` 与泛型类 `class<T>`。
  2. 理解编译期**单态化（Monomorphization）**原理、类型实参推断与嵌套泛型 `>>` 拆分。
  3. 掌握在没有 trait/interface 约束语法的情况下，如何通过**函数指针参数**实现通用算法（如 `std/collections::HashMap<K, V>`）。
  4. 规避泛型递归引用（`E0212`）与 C ABI 导出限制（`E0216`/`E0225`）。

> **本课新词（点开看人话解释）**：[泛型](glossary.md#generics) · [单态化](glossary.md#monomorphization)

---

## 2. 核心原理：没有类型擦除，也没有运行时泛型字典 `深入` { #core-model }

Zynx 走与 C++ / Rust 一致的**单态化**路线：每遇到一组新的具体类型实参，编译器在 `sema` 阶段就会克隆一份专用定义。

```mermaid
flowchart LR
    G["fn pickFirst#lt;T#gt;(T a, T b) =#gt; T"] --> I1["pickFirst#lt;int#gt; (8B)"]
    G --> I2["pickFirst#lt;str#gt; (16B)"]
    G --> I3["pickFirst#lt;float#gt; (8B XMM)"]
```

- **优点**：零装箱、零虚表开销；`Vec<int>` 就是紧凑的 `int` 连续数组，`Option<u8>` 实测占 **`8` 字节**（4B `tag` + 1B 载荷 + 3B 对齐填充，**无 niche 优化**；`Option<int>` 为 16B）。
- **代价**：同一泛型被很多种不同类型实例化时，代码体积会按实例数量增加。

---

## 3. 渐进式实战 `必学` { #hands-on }

### 示例 1：泛型函数、显式类型实参、类型推断与嵌套 `>>`

```zynx
import "std/console";
import "std/option";

fn pickFirst<T>(T a, T b) => T => a;

fn swapPair<A, B>(A a, B b) => (B, A) {
    return (b, a);
}

fn main() => int {
    // 自动推断 T = int / str
    printf("int={} str={}\n", pickFirst(10, 20), pickFirst("hi", "bye"));
    // 显式指定类型实参
    printf("explicit={}\n", pickFirst<float>(1.5, 2.5));

    val (right, left) = swapPair(42, "answer");
    printf("right={} left={}\n", right, left);

    // 嵌套泛型：词法上的 `>>` 会自动拆分为两个 `>`
    Option<Option<int>> nested = Option::Some(Option::Some(99));
    match nested {
        Some(inner) => {
            match inner {
                Some(v) => printf("nested={}\n", v),
                None => printf("inner none\n"),
            }
        },
        None => printf("outer none\n"),
    }
    return 0;
}
```

预计输出：

```text
int=10 str=hi
explicit=1.5
right=answer left=42
nested=99
```

### 示例 2：泛型 `struct<T>`、`enum<T>` 与无 trait 约束的高阶泛型

Zynx `0.2.3` 暂不支持 `T: Comparable` 这类 trait bound 语法。需要抽象“比较”或“哈希”行为时，直接把函数指针 `(T, T) => bool` 作为参数传入（这正是 `std/collections::HashMap<K, V>` 的做法！）。

```zynx
import "std/console";

struct Pair<A, B> {
    A first;
    B second;
}

enum Either<L, R> {
    Left(L),
    Right(R),
}

fn findMaxIndex<T>([]T items, fn(T, T) => bool lessThan) => int {
    if items.len == 0 {
        return -1;
    }
    int best = 0;
    int i = 1;
    while i < items.len {
        if lessThan(items[best], items[i]) {
            best = i;
        }
        i += 1;
    }
    return best;
}

fn ltInt(int a, int b) => bool => a < b;

fn main() => int {
    Pair<str, int> p = Pair<str, int> { first: "score", second: 95 };
    printf("{}={}\n", p.first, p.second);

    Either<int, str> e = Either::Right("ok"); // 依赖左侧目标类型标注推断 `Either<int, str>`；裸写会失败
    match e {
        Left(n) => printf("left={}\n", n),
        Right(s) => printf("right={}\n", s),
    }

    []int arr = [3, 19, 7, 12];
    int idx = findMaxIndex<int>(arr, ltInt);
    printf("max_idx={} val={}\n", idx, arr[idx]);
    return 0;
}
```

预计输出：

```text
score=95
right=ok
max_idx=1 val=19
```

---

## 4. 底层原理与限制 `深入` { #under-the-hood }

- **支持的泛型位置**：
  - 顶层 `fn name<T, U>(...)`
  - `struct Name<T, U> { ... }`
  - `enum Name<T, U> { ... }`
  - `class Name<T, U> { ... }`（如 `std/vec::Vec<T>`、`std/rc::Rc<T>`）
- **已知限制**：
  1. **泛型方法不能标记为 `virtual` 或 `override`**（否则报 `E0231`），因为虚表槽必须在编译期固定下来，而泛型方法可能生成任意多个单态化版本。
  2. **泛型函数不能使用 `@extern` / `@export("c")`**（报 `E0216` / `E0225`），C ABI 无法表达未实例化模板。
  3. **泛型类方法签名里不能递归提及自身泛型类型**（`E0212`）——因此 `std/rc::Rc<T>` 提供了 `share() => *RcBox<T>`，让调用方写成 `Rc<T>(existing.share())`，见 [第 15 课](15-reference-counting-rc-arc.md)。
  4. **单态化缓存键**：按类型实参的规范化名称去重；多个文件实例化同一泛型类型时，仍共享同一个具体类型布局。

---

## 5. 常见报错与排查实录 `必学` { #common-errors }

```text
error[E0212]: invalid recursive type or generic self-reference
```
- **原因**：在 `class Box<T>` 内部方法返回或接收 `Box<T>`，或结构体按值包含自身。
- **修复**：改为返回指针 `*BoxData<T>`（参考 `std/rc::RcBox<T>` 模式），或将递归字段改成 `*Node<T>`。

```text
error[E0231]: generic method cannot be virtual or override
```
- **修复**：将泛型参数提升到 `class` 级别，或让虚方法使用具体类型 / 接口。

---

## 6. 横向对比与分级练习 `选学` { #comparison-and-exercises }

| 语言 | 泛型实现 | 约束机制 | 嵌套 `>>` |
| --- | --- | --- | --- |
| **Zynx** | 编译期单态化 | 传函数指针（无 trait bound） | 自动拆分 |
| **Rust** | 编译期单态化 | Trait bounds（`T: Ord`） | 自动拆分 |
| **Java / Kotlin** | JVM 类型擦除（装箱） | Upper bounds（`<T : Comparable>`） | 自动拆分 |
| **C** | 宏 / `void*` | 手写函数指针 | 不适用 |

### 练习
1. **入门**：实现泛型 `struct StackSlot<T> { bool occupied; T value; }` 并写辅助函数 `emptySlot<T>()`（需传入默认占位值 `T fallback`）。
2. **进阶**：写泛型函数 `countWhere<T>([]T items, fn(T) => bool pred) => int`，分别用 `[]int` 和 `[]str` 测试。
3. **挑战**：写 `Either<L, R>` 的两个转换函数 `isLeft<L, R>` 和 `unwrapRightOr<L, R>`。

<details>
<summary>参考思路（点击展开）</summary>

- `countWhere` 的谓词 `pred` 可以是具名裸函数，也可以是不捕获外层变量的 Lambda（如 `(int x) => bool => x > 10`）。

</details>

---

## 7. 本课速查卡 `必学` { #cheat-sheet }

| 操作 | 写法 |
| --- | --- |
| 泛型函数 | `fn f<T>(T x) => T => x;` |
| 显式调用 | `f<int>(42)` |
| 泛型数据 | `struct S<T> { T v; }` / `enum E<T> { A(T), B }` |
| 嵌套泛型 | `Option<Option<int>>`（`>>` 自动拆分） |
| 模拟约束 | 传入 `fn(T, T) => bool` 等函数指针 |
| 关键限制 | `E0212`（自引用）、`E0231`（虚泛型方法）、`E0216`/`E0225`（C ABI） |
| 下一步 | [第 9 课：结构体、裸指针、对齐与 `@repr(C)`](09-structs-pointers-and-layout.md) |

---

[← 上一课](07-functions-overloads-and-ergonomics.md) | [目录](../README.md) | [下一课：结构体、裸指针、对齐与 `@repr(C)` →](09-structs-pointers-and-layout.md)

## 补充：泛型类 `Box<T>`、推断边界与递归上限 `深入` { #supplement-notes }

```zynx
class Box<T> {
    pub T value;
    pub Box(T v) { this.value = v; }
    pub fn get() => T => this.value;
}
```

- **推断边界**：调用泛型函数时可从实参推断 `<T>`；无法仅靠无实参/无标注上下文推断（如 `null`/`[]`）时需显式写出类型实参，否则报 `E0203`/`E0202`。`Either::Right("ok")` 同样依赖目标变量类型标注。
- **递归实例化上限**：无限递归泛型（如 `struct Bad<T> { Bad<*T> next; }`）超过编译器单态化上限时会报 `E0212`（`generic type recursion limit exceeded`）。
