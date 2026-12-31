# 11 闭包 `Fn`（原子 RC / `drop_fn`）与 `std/core/scope`

> **一句话定位**：区分 8 字节裸函数指针 `fn` 与 16 字节带环境闭包 `Fn`（原子引用计数与逐闭包 `drop_fn`），并用 `std/core/scope` 编写链式作用域辅助逻辑。 · **预计耗时**：10 分钟 · **前置**：[10 泛型、单态化与 where 约束](10-generics-and-where.md)

## 1. 第一个闭包示例

在 Zynx 中，无捕获的 lambda 可隐式转成裸函数指针 `fn(...) => R`，也可转成闭包 `Fn(...) => R`；一旦捕获了外层局部变量，它的类型就是 `Fn(...) => R`：

```zynx
import "std/io/console";
import "std/core/scope";

fn applyTwice(int x, Fn(int) => int f) => int {
    return f(f(x));
}

fn makeAdder(int base) => Fn(int) => int {
    return (int x) => int { return x + base; };
}

fn main() => int {
    Fn(int) => int add10 = makeAdder(10);
    int res = applyTwice(5, add10);
    let<int, int>(res, (int v) => int {
        printf("{}\n", v);
        return v;
    });
    return 0;
}
```

输出：

```text
25
```

**动手试一试**：把 `makeAdder(10)` 改成 `makeAdder(3)`，再在 `main` 中复制一份 `Fn(int) => int alias = add10;` 并调用两次 `alias(1)`。两个句柄共享同一个堆环境，退出 `main` 时自动按引用计数释放。

## 2. 核心机制

### 2.1 `fn`（8 B）vs `Fn`（16 B）

| 特性 | `fn(A) => B` | `Fn(A) => B` |
| --- | --- | --- |
| 大小 | 8 字节（代码地址） | 16 字节（`{ fn_ptr, env_ptr }`） |
| 是否可捕获局部变量 | 否 | 是 |
| 堆分配 | 零分配 | 非逃逸可栈分配（`rc = 0` 哨兵）；逃逸时堆分配（原子 `rc`） |
| C FFI（`@extern("c")`） | 允许（参数/返回值需 FFI 安全） | 禁止（`E0225`） |
| 相等比较 `f == g` | 支持 | 不适用 |

### 2.2 可变捕获装箱（Mutable Capture Boxing）

如果闭包捕获了一个会被修改的局部变量，逃逸时编译器会把该变量装入独立的共享堆单元 `{ int rc, T value }`，使原函数与闭包副本看到同一份状态：

```zynx
import "std/io/console";

fn makeCounter(int start) => Fn() => int {
    int count = start;
    return () => int {
        count += 1;
        return count;
    };
}

fn main() => int {
    Fn() => int next = makeCounter(10);
    Fn() => int same = next;
    printf("{} {} {}\n", next(), same(), next());
    return 0;
}
```

输出：

```text
11 12 13
```

### 2.3 `std/core/scope`：`let`、`also` 与 `run`

`std/core/scope` 是纯 Zynx 泛型函数模块，无需任何额外关键字即可表达 Kotlin 风格的作用域组合：

```zynx
import "std/io/console";
import "std/core/scope";

fn main() => int {
    int doubled = run<int>(() => int { return 6 * 7; });
    int finalVal = also<int>(doubled, (int v) => void {
        printf("side-effect: {}\n", v);
    });
    int label = let<int, int>(finalVal, (int v) => int {
        return v + 8;
    });
    printf("result: {}\n", label);
    return 0;
}
```

输出：

```text
side-effect: 42
result: 50
```

### 2.4 逃逸 `this` 捕获错误（`E0254`）

在类方法中，`this` 是原始借用指针。如果一个捕获了 `this` 的闭包逃逸出当前方法（例如被 `return`、写入字段/全局/外层变量或经局部变量转出），编译器默认报错 **`E0254`**（早期版本为 `W0202` 警告）：若栈上的对象先被销毁，再调用该闭包就会触发悬垂指针。

```zynx
// expect-error: E0254
import "std/io/console";

class Counter {
    int base;
    pub Counter(int b) { this.base = b; }
    pub fn leakGetter() => Fn() => int {
        return () => int { return this.base; }; // 触发 E0254
    }
}

fn main() => int {
    Counter c = Counter(7);
    Fn() => int g = c.leakGetter();
    printf("{}\n", g());
    return 0;
}
```

需要跨方法存活时，优先按值捕获需要的标量副本（如 `int b = this.base;`），或使用 `Rc<T>` / `Arc<T>` 管理对象生命周期。

## 3. 常见编译错误（负例配对）

### 3.1 捕获闭包不能转成裸函数指针 `fn`（`E0217`）

```zynx
// expect-error: E0217
fn main() => int {
    int k = 10;
    fn(int) => int fp = (int x) => int { return x + k; };
    return fp(1);
}
```

**修复**：把变量类型改为 `Fn(int) => int`，或去掉对 `k` 的捕获。

### 3.2 按值捕获带析构函数的类（`E0248`）

拥有 `~Class()` 的类型默认是 **Move-Only**，闭包按值捕获它会隐式复制并可能导致双重析构，因此触发 `E0248`：

```zynx
// expect-error: E0248
class Handle {
    int id;
    pub Handle(int i) { this.id = i; }
    ~Handle() {}
}

fn main() => int {
    Handle h = Handle(1);
    Fn() => int f = () => int { return h.id; };
    return f();
}
```

**修复**：提取标量 `int id = h.id;` 后再捕获，或改用指针/`Rc<T>`/`Arc<T>`（若确实需要按值复制且已保证安全，可在相关方法/函数标注 `@allow("copy")`）。

## 4. 深入原理

<details>
<summary>深入：闭包堆环境头、原子 RC 与逐闭包 <code>drop_fn</code></summary>

逃逸闭包的堆环境布局如下（`v0.6.0` 已升级为原子引用计数）：

```text
offset  0 : int   rc          // 原子引用计数；非逃逸栈闭包使用哨兵值 0（不 free）
offset  8 : *void drop_fn     // 每个 lambda 专属的析构函数，依次销毁被捕获字段
offset 16 : <captured fields> // 按捕获顺序对齐存放
```

- 复制 `Fn` 句柄时原子加 `rc`；离开词法作用域时原子减 `rc`。
- 当 `rc` 从 `1` 归 `0` 时，运行时先调用 `drop_fn(env_ptr)`（递归销毁捕获的拥有型字段与装箱单元），再释放环境块本身。
- **与 Rust / C++ / Go 对比**：
  - 相比 C++ `std::function`，Zynx 明确区分零开销 `fn`（8 B）与引用计数 `Fn`（16 B），并原生支持按 `drop_fn` 确定性回收。
  - 相比 Go 闭包（依赖 GC），Zynx 通过原子 RC 实现跨线程可安全销毁的确定性释放（但仍需留意循环引用，见 [17 引用计数](17-rc-arc-and-weak.md)）。
  - 相比 Rust `Fn`/`FnMut`/`FnOnce` 三 trait，Zynx 只用一套统一的 `Fn(...) => R` 类型，配合可变装箱与 `E0248` Move-Only 规则保持心智模型简洁。

</details>

## 5. 动手练习

1. **基础**：使用 `std/core/scope::let` 和 `std/core/scope::also` 把一个整数先打印原始值，再乘以 3 并输出最终结果。
   <details><summary>提示</summary>先 `also<int>(n, ...)` 打印，再把返回值传给 `let<int, int>(..., ...)`。</details>
2. **进阶**：编写 `makeAccumulator(int init) => Fn(int) => int`，每次传入 `delta` 都累加并返回最新总和。
   <details><summary>提示</summary>在 `makeAccumulator` 内声明局部 `int total = init;`，在返回闭包中写 `total += delta; return total;`。</details>
3. **挑战**：重构 §2.4 中的 `Counter::leakGetter`，让它在不触发 `E0254` 的前提下安全返回一个闭包读取创建时的 `base` 值。
   <details><summary>提示</summary>先复制标量 `int snapshot = this.base;`，在闭包中捕获 `snapshot` 而非 `this`。</details>

## 6. 速查表与下一站

| 写法 | 含义 |
| --- | --- |
| `fn(A) => B` | 8 B 裸函数指针（零分配，可过 C ABI） |
| `Fn(A) => B` | 16 B 引用计数闭包（原子 `rc` + 逐闭包 `drop_fn`） |
| `let<T, R>(v, f)` / `also<T>(v, f)` / `run<R>(f)` | `std/core/scope` 泛型作用域辅助函数 |
| `E0217` / `E0254` / `E0248` | 捕获闭包转裸 `fn` / 逃逸 `this` 错误 / 捕获带析构类型错误 |

- **下一站**：[12 `defer`、RAII 与定位 `panic`](12-defer-and-raii.md)
