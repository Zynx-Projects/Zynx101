# 13 类、接口、多态与 `E0248` Move-Only

> **一句话定位**：掌握 Zynx 的混合对象模型（C++ 确定性值/析构语义 + Java 单继承多接口），以及默认的 `E0248` Move-Only 保护机制。 · **预计耗时**：12 分钟 · **前置**：[12 `defer`、RAII 与定位 `panic`](12-defer-and-raii.md)

## 1. 第一个类、继承与接口示例

类默认是非虚、零 `__vptr` 开销的；只有声明了 `virtual` 方法、继承了多态基类或实现了 `interface` 时，才会包含 8 字节 `__vptr`：

```zynx
import "std/io/console";

interface Speak {
    fn speak() => str;
}

class Animal : Speak {
    protected str name;

    pub Animal(str name) {
        this.name = name;
    }

    pub virtual fn speak() => str {
        return "...";
    }
}

class Dog : Animal {
    pub Dog(str name) : super(name) {}

    pub override fn speak() => str {
        return this.name + ": woof";
    }
}

fn main() => int {
    Dog d = Dog("Buddy");
    *Animal a = &d;
    println(a.speak());
    printf("is Dog: {}\n", a is Dog);
    return 0;
}
```

输出：

```text
Buddy: woof
is Dog: true
```

**动手试一试**：把 `a.speak()` 改成通过接口胖指针调用 `Speak s = &d; println(s.speak());`，再给 `Animal` 添加一个 `pub static int count = 0;` 静态字段体验 `Animal::count`。

## 2. 核心语法与可见性

### 2.1 可见性修饰符与 `static` 成员

- `pub`：全局可见。
- `protected`：本类与派生类可见。
- `private`（`class` 内默认）：仅本类内部可见。
- `static` 字段位于 `.data`，`static` 方法没有 `this`，通过 `ClassName::member` 访问。

```zynx
import "std/io/console";

class Config {
    pub static int maxRetries = 3;
    private int current;

    pub Config(int cur) { this.current = cur; }
    pub static fn defaultRetries() => int => Config::maxRetries;
    pub fn get() => int => this.current;
}

fn main() => int {
    Config cfg = Config(1);
    printf("max={} cur={}\n", Config::defaultRetries(), cfg.get());
    return 0;
}
```

输出：

```text
max=3 cur=1
```

### 2.2 默认 Move-Only（`E0252` / `E0248`）与 `@allow("copy")`

只要类定义了析构函数 `~Class()`，单次按值转移由运行时 `drop_flag` 保护防止双重释放；移动后再使用原变量触发 **`E0252`**，被闭包按值捕获或无法转移的拷贝默认触发 **`E0248`**：

```zynx
// expect-error: E0252
class Buffer {
    pub int id;
    pub Buffer(int id) { this.id = id; }
    ~Buffer() {}
}

fn consume(Buffer b) => int {
    return b.id;
}

fn main() => int {
    Buffer buf = Buffer(42);
    int n = consume(buf);
    return n + buf.id; // E0252：use of moved value 'buf'
}
```

推荐通过指针借用（`*Buffer`）或 `Rc<T>`/`Arc<T>` 共享；仅在实现容器/转移语义并确认所有权安全时，才在函数或方法上标注 `@allow("copy")`：

```zynx
import "std/io/console";

class Token {
    pub int id;
    pub Token(int id) { this.id = id; }
    ~Token() {}
}

fn readByPtr(*Token t) => int => t.id;

fn main() => int {
    Token tok = Token(9);
    printf("id={}\n", readByPtr(&tok));
    return 0;
}
```

输出：

```text
id=9
```

## 3. 常见编译错误（`E0230`–`E0234`）

| 错误码 | 含义 | 修复方式 |
| --- | --- | --- |
| `E0230` | 对象切片：派生类**值**直接赋给基类**值**变量 | 改用指针 `*Base b = &d;` 或接口 `I x = &d;` |
| `E0231` | 泛型方法不能标记 `virtual` / `override` | 移除泛型参数或改为非虚方法 |
| `E0232` | 访问了不可见的 `private` / `protected` 成员 | 调整可见性或提供 `pub` 方法 |
| `E0233` | `override` 了非虚方法，或签名不匹配 | 在基类加上 `virtual` 并对齐签名 |
| `E0234` | 类未实现 `interface` 要求的方法 | 补齐缺失的方法签名 |

### 3.1 对象切片（`E0230`）

```zynx
// expect-error: E0230
class Base {
    pub Base() {}
    pub virtual fn id() => int => 1;
}

class Child : Base {
    int extra;
    pub Child() : super() { this.extra = 2; }
    pub override fn id() => int => 2;
}

fn main() => int {
    Child c = Child();
    Base b = c;
    return b.id();
}
```

**修复**：改成 `*Base b = &c;`。

### 3.2 `override` 非虚方法（`E0233`）

```zynx
// expect-error: E0233
class Base {
    pub Base() {}
    pub fn id() => int => 1;
}

class Child : Base {
    pub Child() : super() {}
    pub override fn id() => int => 2;
}

fn main() => int {
    Child c = Child();
    return c.id();
}
```

**修复**：在 `Base::id` 前加 `virtual`。

## 4. 深入原理

<details>
<summary>深入：对象内存布局、<code>__vptr</code> 与接口胖指针</summary>

```text
非多态 class（零开销，等同 struct）：
  [ base fields ... | derived fields ... ]

多态 class（含 virtual 或实现 interface）：
  offset 0 : *VTable __vptr  -->  [ *TypeInfo, *dtor_fn, *vmethod_0, ... ]
  offset 8 : [ base fields ... | derived fields ... ]

接口胖指针（16 B）：
  offset 0 : *void data_ptr
  offset 8 : *void itable_ptr
```

- **值变量去虚化**：`Dog d = Dog("Buddy"); d.speak();` 在编译期静态确定类型，直接调用 `Dog::speak(&d)`，不查 vtable。
- **跨模块 RTTI**：`is` 和 `as` 先比较 `TypeInfo` 指针（快路径），再回退到 `(type_id, name)`，避免跨动态库或 `.zp` 重复类型信息导致误判。
- **构造期规则**：先执行 `super(...)`（此时 `__vptr` 指向 `Base`），进入 `Derived` 构造体后切换为 `Derived` 的 `__vptr`。

</details>

## 5. 动手练习

1. **基础**：定义一个 `Shape` 接口（含 `fn area() => int;`）和 `Rect`、`Square` 两个实现类，用 `*Shape` 或 `Shape` 胖指针调用 `area()`。
   <details><summary>提示</summary>`Rect r = Rect(3, 4); Shape s = &r;`。</details>
2. **进阶**：给 `Animal` 增加 `~Animal()`，测试把它直接传给按值接收参数的函数时是否报 `E0248`，并改写为 `*Animal`。
   <details><summary>提示</summary>参考 §2.2 的 `readByPtr` 写法。</details>
3. **挑战**：写一个故意触发 `E0234`（漏实现接口方法）和 `E0231`（`virtual fn f<T>`）的负例，对照编译器报错修正。
   <details><summary>提示</summary>注意 `interface` 里声明的每个方法都必须在实现类中给出 `pub` 同签名实现。</details>

## 6. 速查表与下一站

| 语法 / 诊断 | 说明 |
| --- | --- |
| `class D : B, I1, I2` | 单基类继承 + 多接口实现 |
| `pub` / `protected` / `private` | 默认 `private`；静态成员用 `Class::member` |
| `virtual` / `override` | 显式虚派发；值变量自动去虚化 |
| `E0230`–`E0234` | 切片 / 泛型虚方法 / 可见性 / 错误 override / 缺接口实现 |
| `E0248` / `@allow("copy")` | 带 `~Class()` 默认 Move-Only，按值拷贝/捕获需显式授权 |

- **下一站**：[14 泛型容器、JSON 与标量数学](14-collections-json-and-math.md)
