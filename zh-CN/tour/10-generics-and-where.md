# 10 泛型、单态化与 where 约束

> **一句话定位**：掌握泛型 `fn`/`struct`/`enum`/`class` 的编译期单态化，以及上下文关键字 `where T: Bound`（`Eq`/`Ord`/`Copy`/接口）与 `E0249`/`E0231`。 · **预计耗时**：9 分钟 · **前置**：[09 Option<T>、Result<T, E>、try 与 !!](09-option-result-and-try.md)

## 1. 先跑起来

```zynx
import "std/io/console";

struct Pair<A, B> {
    A first;
    B second;
}

fn maxVal<T>(T a, T b) => T where T: Ord {
    return if a > b { a } else { b };
}

fn isSame<T>(T a, T b) => bool where T: Eq + Copy {
    return a == b;
}

fn main() => int {
    val p = Pair<int, str> { first: maxVal(3, 9), second: "hi" };
    printf("max={} eq={} tag={}\n", p.first, isSame(4, 4), p.second);
    return 0;
}
```

预计输出：

```text
max=9 eq=true tag=hi
```

**动手试一试**：把 `maxVal(3, 9)` 改成 `maxVal("alpha", "beta")`，观察编译器按 `str` 重新单态化一份实例并输出 `beta`。

## 2. 泛型声明与 `where` 约束

### 2.1 泛型 `enum`、`struct` 与 `class`（嵌套 `>>` 自动拆分）

泛型定义本身不产出机器码；每次以具体类型实例化时，编译器生成确定性的单态化类型，零运行时装箱。嵌套写法 `Option<Option<int>>` 中的 `>>` 会自动拆分。

```zynx
import "std/io/console";
import "std/core/option";

class Box<T> where T: Copy {
    pub T value;
    pub Box(T v) { this.value = v; }
    pub fn get() => T => this.value;
}

fn main() => int {
    Box<int> b = Box<int>(21);
    Option<Option<int>> nested = Option<Option<int>>::Some(Option<int>::Some(b.get()));
    val out = match nested {
        Some(inner) => unwrapOr(inner, 0),
        None => 0,
    };
    printf("out={out}\n");
    return 0;
}
```

预计输出：

```text
out=21
```

### 2.2 上下文 `where T: Bound`（不占用保留字）

`where` 仅在泛型声明头部作为上下文关键字识别（43 个关键字不变）。同一类型参数可用 `+` 组合多个约束，多条子句用 `,` 分隔：

| 约束 | 满足条件 |
| --- | --- |
| `Eq` | 整数类型、`float`、`f32`、`bool`、`str`、裸指针 `*T` |
| `Ord` | 整数类型、`float`、`f32`、`str` |
| `Copy` | 不含析构函数的任意类型（`!ty_has_dtor(T)`） |
| 用户 `interface` | 实现了该接口的 `class` |

```zynx
import "std/io/console";

interface Labelable {
    fn label() => str;
}

class Tag : Labelable {
    private str name;
    pub Tag(str n) { this.name = n; }
    pub fn label() => str => this.name;
}

fn printLabel<T>(*T item) => void where T: Labelable {
    println(item.label());
}

fn main() => int {
    Tag t = Tag("release");
    printLabel(&t);
    return 0;
}
```

预计输出：

```text
release
```

## 3. 常见编译错误

### 3.1 `where` 约束不满足（`E0249`）

```zynx
// expect-error: E0249
import "std/text/string";

fn cloneCopy<T>(T x) => T where T: Copy => x;

fn main() => int {
    String s = String("hi");
    val _ = cloneCopy(s);
    return 0;
}
```

`String` 含析构函数 `~String()`，不满足 `Copy`，因此单态化时触发 `E0249`（未知类型参数或未知约束名同样报 `E0249`）。**修复**：改用 `*String` 或 `s.view()`（`str` 满足 `Copy`）。

### 3.2 泛型方法禁止 `virtual` / `override`（`E0231`）

```zynx
// expect-error: E0231
class Base {
    pub Base() {}
    pub virtual fn id<T>(T x) => T => x;
}

fn main() => int {
    return 0;
}
```

虚表槽位在类定义时固定，因此泛型方法不能是 `virtual` 或 `override`。**修复**：去掉 `virtual` / `override`，或把泛型参数提升到类声明 `class Base<T>` 上。

## 4. 深入：单态化与语言对比

<details>
<summary>深入：编译期单态化管线与 C++ / Rust / Go 对比</summary>

```text
fn maxVal<T>(T a, T b) => T where T: Ord
   ├─ maxVal(3, 9)         ──▶ 校验 Ord(int) ✓ ──▶ maxVal__int
   ├─ maxVal("a", "b")     ──▶ 校验 Ord(str) ✓ ──▶ maxVal__str
   └─ maxVal(true, false)  ──▶ 校验 Ord(bool) ✗ ──▶ error[E0249]
```

- 命名规则：单态化类型/函数以确定性名字修饰（如 `Option__int`、`Pair__int__str`），零运行时类型擦除或装箱。
- 递归泛型超过深度上限时报 `E0212`。

| 特性 | Zynx | C++ | Rust | Go |
| --- | --- | --- | --- | --- |
| 实现策略 | 纯单态化 | 纯单态化 | 纯单态化 | GC 字典混合单态化 |
| 约束语法 | 上下文 `where T: A + B` | `requires` / Concepts | `where T: A + B` | 接口约束 `[T cmp.Ordered]` |
| 检查时机 | 实例化点（`E0249`） | 实例化点 | 定义点 | 定义点 |
| 虚泛型方法 | 禁止（`E0231`） | 禁止 | 对象不安全 | 无虚方法 |

</details>

## 5. 分级练习

1. **基础**：写一个泛型 `struct Wrap<T> { T inner; }` 并分别实例化 `Wrap<int>` 和 `Wrap<str>`。
   <details><summary>提示</summary>`Wrap<int> { inner: 7 }` 与 `Wrap<str> { inner: "ok" }`。</details>
2. **进阶**：写 `fn minOf<T>(T a, T b) => T where T: Ord`，测试 `int`、`float` 和 `str`。
   <details><summary>提示</summary>`if a < b { a } else { b }`。</details>
3. **排障**：把 `maxVal(true, false)` 编译一次，确认 `bool` 不满足 `Ord` 而触发 `E0249`。
   <details><summary>提示</summary>`bool` 满足 `Eq` 与 `Copy`，但不满足 `Ord`。</details>

## 6. 速查表与下一站

| 写法 | 说明 |
| --- | --- |
| `fn f<T>(T x) => T where T: Ord` | 泛型函数 + 内建约束 |
| `struct S<A, B>` / `enum E<T>` / `class C<T>` | 单态化泛型数据类型 |
| `where T: Eq + Copy` / `where T: MyIface` | 多约束组合（违约报 `E0249`） |
| `virtual fn m<T>(...)` | 禁止（`E0231`） |

- 下一站 → [11 闭包 Fn（RC/drop_fn）与 std/core/scope](11-closures-and-scope.md)
