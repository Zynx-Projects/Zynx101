# 第 13 课：类、接口、多态与 `new`/`delete`

[← 上一课](12-defer-and-raii-lifetime.md) | [目录](../README.md) | [下一课 →](14-memory-alloc-and-arena.md)

## 1. 学习目标与前置知识 `必学` { #goals }

- **前置知识**：[第 12 课](12-defer-and-raii-lifetime.md)。
- **本课目标**：
  1. 掌握 `class` 的字段、可见性（`pub` / `private` / `protected`）、`static` 成员、构造与析构 `~Class()`。
  2. 理解单继承（`: super(...)`）、`virtual` / `override` 动态派发、`interface` 多重实现与 `is` 运行时类型检查。
  3. 掌握栈对象（自动 RAII）与堆对象（`new T(...)` / `delete ptr;`）的内存模型及安全诊断（`E0244`、`E0245`）。
  4. 规避对象切片（`E0230`）与可见性/重写错误（`E0232`–`E0234`）。

> **本课新词（点开看人话解释）**：[析构函数](glossary.md#destructor) · [虚表 vtable](glossary.md#vtable) · [胖指针](glossary.md#fat-pointer) · [Move-Only](glossary.md#move-only)

---

## 2. 核心原理：`struct` vs `class` 对象模型 `深入` { #core-model }

- **`struct`**：纯粹的被动数据包，无构造/析构/虚表，直接按值拷贝。
- **`class`**：支持封装、构造/析构、单继承、接口与虚表动态派发；栈上直接声明（如 `Counter c = Counter(0);`）时离开作用域自动调 `~Counter()`，用 `new Counter(0)` 分配在堆上时则由调用方 `delete p;` 销毁。

```text
带虚方法或继承的 class 实例内存布局：
[ vtable_ptr (8B) | Base 字段... | Derived 字段... ]
```

> 关键设计：**防止对象切片（`E0230`）**！把派生类**值**赋给基类**值**变量会被编译器拒绝，多态必须通过指针 `*Base` 或接口指针进行。

---

## 3. 渐进式实战 `必学` { #hands-on }

### 示例 1：封装、构造/析构、`static` 成员与栈 RAII

```zynx
import "std/console";

class Counter {
    private int value;
    pub static int created = 0;

    pub Counter(int initial) {
        this.value = initial;
        Counter::created += 1;
    }

    ~Counter() {
        printf("~Counter({})\n", this.value);
    }

    pub fn inc(int d) => void {
        this.value += d;
    }

    pub fn get() => int => this.value;
}

fn main() => int {
    Counter c = Counter(10);
    c.inc(1);
    c.inc(4);
    printf("value={} created={}\n", c.get(), Counter::created);
    return 0;
} // 离开 main 时自动触发 ~Counter(15)
```

预计输出：

```text
value=15 created=1
~Counter(15)
```

### 示例 2：继承、`virtual`/`override`、`interface`、`is` 与 `new`/`delete`

```zynx
import "std/console";

interface Describable {
    fn tag() => str;
}

class Animal {
    protected str name;

    pub Animal(str name) {
        this.name = name;
    }

    pub virtual fn speak() => str => "...";
}

class Dog : Animal, Describable {
    pub Dog(str name) : super(name) {}

    pub override fn speak() => str => "woof";

    pub fn tag() => str => this.name;
}

fn main() => int {
    *Dog d = new Dog("Rex");
    *Animal base = d; // 指针向上转型安全，无对象切片
    printf("speak={} tag={} isDog={}\n", base.speak(), d.tag(), base is Dog);
    delete d;
    return 0;
}
```

预计输出：

```text
speak=woof tag=Rex isDog=true
```

> 注意：`new Dog("Rex")` 返回的是 `*Dog`（堆指针）。离开作用域**不会**自动销毁堆指针，必须显式 `delete d;`（或包装在 RAII 类中管理）。

---

## 4. 底层原理与编译期 `delete` 静态检查 `深入` { #under-the-hood }

从 `0.2.0` 起（`0.2.3` 扩展为跨分支合并），编译器在 `sema` 中执行保守的 `may-be-freed` 类指针检查：
- **`E0244`（Double Delete）**：直线路径或 `if`/`else`/`match` 可达分支合并后，对同一指针变量再次执行 `delete p;`。
- **`E0245`（Use-After-Delete）**：直线路径或可达分支合并后，对已释放指针解引用、访问字段/方法或下标。
- 早退分支（如 `if c { delete p; return; } p.v;`）与全分支重新赋值（`p = new T();`）不会误报。

> 诚实边界：`E0244` / `E0245` 仍不追踪指针别名或跨函数生命周期，不是完整的借用检查器；复杂所有权请优先依赖 RAII 栈对象、`std/arena` 或 `std/rc`。若闭包捕获并逃逸 `this`，`0.2.3` 会发出 `warning[W0202]`。

---

## 5. 常见报错与排查实录 `必学` { #common-errors }

| 错误码 | 含义 | 典型原因与修复 |
| --- | --- | --- |
| `E0230` | 对象切片 | 把 `Dog` 值赋给 `Animal` 值变量；改用 `*Animal` |
| `E0231` | 泛型方法不可 `virtual`/`override` | 把类型参数移到类上，或改用具体方法签名 |
| `E0232` | 访问不可见成员 | 外部访问了 `private`/`protected` 字段或方法 |
| `E0233` | `override` 非虚方法或签名不匹配 | 基类方法补加 `virtual`，并对齐参数与返回类型 |
| `E0234` | 未实现接口方法 | 补齐 `interface` 声明的全部方法签名 |
| `E0244` | 重复 `delete` | 移除第二次 `delete`，或置 `p = null;` |
| `E0245` | `delete` 后使用 | 在 `delete` 之前完成读取，不要再访问已释放指针 |

---

## 6. 横向对比与分级练习 `选学` { #comparison-and-exercises }

| 特性 | Zynx `0.2.3` | C++ | Kotlin |
| --- | --- | --- | --- |
| 栈 RAII | 默认（`~Class()`） | 默认（`~Class()`） | 无（依赖 GC / `use`） |
| 堆对象 | `new T(...)` / `delete p;` | `new` / `delete`（推荐智能指针） | 全部托管于 GC |
| 对象切片防护 | 编译期 `E0230` | 默认不防护（可按值切片） | 无值类型切片 |
| 继承模型 | 单类继承 + 多接口 | 多类继承 | 单类继承 + 多接口 |

### 练习
1. **入门**：实现 `class TimerGuard`（构造打印 `"start"`，析构打印 `"end"`），验证嵌套块内的析构顺序。
2. **进阶**：写一个 `interface Shape { fn area() => float; }`，用 `Circle` 和 `Rect` 两个类分别实现它。
3. **挑战**：写一个故意触发 `E0245`（`delete` 后访问）的小片段，验证 `zynxc build` 的诊断输出后再修复。

<details>
<summary>参考思路（点击展开）</summary>

- 在接口练习里，`Circle` 和 `Rect` 都声明 `pub fn area() => float`；若漏写方法会触发 `E0234`。

</details>

---

## 7. 本课速查卡 `必学` { #cheat-sheet }

| 操作 | 写法 |
| --- | --- |
| 栈 RAII 实例 | `Counter c = Counter(0);` |
| 堆实例与释放 | `*Dog d = new Dog("Rex"); delete d;` |
| 构造转发基类 | `pub Dog(str n) : super(n) {}` |
| 虚方法与重写 | `pub virtual fn f() ...` / `pub override fn f() ...` |
| 运行时类型检查 | `base is Dog` |
| 关键错误码 | `E0230`–`E0234`、`E0244`、`E0245` |
| 下一步 | [第 14 课：分层内存控制、对齐分配与 `Arena`](14-memory-alloc-and-arena.md) |

---

[← 上一课](12-defer-and-raii-lifetime.md) | [目录](../README.md) | [下一课：分层内存控制、对齐分配与 `Arena` →](14-memory-alloc-and-arena.md)

## 补充：虚析构、Interface 胖指针与 Move-Only 规则 `深入` { #supplement-notes }

- **基类指针 `delete` 与虚析构**：对**多态类指针**（含 `virtual` 方法或实现接口的类）执行 `delete basePtr;` 时，编译器生成的指令会通过 `__vptr[1]`（`dtor_fn` 槽）调用**派生类的虚析构函数**，再释放整块内存；非多态类则直接静态调用 `~Class()`。
- **非多态类零 `__vptr`**：实测 `class Plain { pub int x; }` 占 `8` 字节（无 `__vptr`，布局同 `struct`）；只有多态类才在偏移 `0` 处存放 8B `__vptr`。
- **Interface 胖指针**：接口值为 16B `{ *void data_ptr, *void itable_ptr }`，与单继承类指针 `*Base`（8B）不同。
- **`delete null` 安全保证**：`delete p` 在 `p == null` 时保证为安全空操作（与 C++ `delete nullptr` 一致）。
- **带 `~Class()` 类的拷贝/移动语义**：当前**未实现显式拷贝构造函数**；带自定义析构的类按值赋值/传参会产生浅拷贝导致双重释放，务必按 **Move-Only** 使用（通过 `*T` 借用或 `Rc<T>`/`Arc<T>` 共享）。
- **`as` 向下转型与 `static` 初始化**：`is` 用于运行时类型判定，`as` 可尝试向下转型/接口转换；构造过程中无异常机制，类 `static` 字段在进入 `main` 前按模块顺序单线程初始化。
