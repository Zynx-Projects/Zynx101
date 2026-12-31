# 08 Enums, Exhaustive match & any

> **In one sentence**: Master payload `enum`s, compile-time exhaustive `match` (`E0213`), and 24B tagged `any` boxing with type matching. · **Time**: 8 min · **Prereq**: [07 Slices, UTF-8 Strings & Ownership](07-slices-and-strings.md)

## 1. Run It First

```zynx
import "std/io/console";

enum Value {
    Nil,
    Int(int),
    Str(str),
}

fn describe(Value v) => str {
    return match v {
        Nil => "nil",
        Int(n) => if n >= 0 { "pos/zero" } else { "neg" },
        Str(_) => "text",
    };
}

fn main() => int {
    val a = Value::Int(42);
    val b = Value::Str("ok");
    val c = Value::Nil;
    printf("{} | {} | {}\n", describe(a), describe(b), describe(c));
    return 0;
}
```

Expected output:

```text
pos/zero | text | nil
```

**Try it**: pass `Value::Int(-3)` to `describe`, then delete the `Nil => "nil",` arm to inspect error `E0213`.

## 2. Enums, Patterns & `any`

### 2.1 Qualify Constructors, Unqualify Patterns

Each variant carries at most one payload. Constructors **must** be qualified as `Enum::Variant`, whereas `match` patterns omit the enum name and match `Variant` or `Variant(binding)`.

```zynx
import "std/io/console";

enum Event {
    Quit,
    Code(int),
    Msg(str),
}

fn handle(Event ev) => void {
    match ev {
        Quit => println("quit"),
        Code(c) => printf("code={c}\n"),
        Msg(text) => printf("msg={text}\n"),
    }
}

fn main() => int {
    handle(Event::Code(200));
    handle(Event::Msg("ready"));
    handle(Event::Quit);
    return 0;
}
```

Expected output:

```text
code=200
msg=ready
quit
```

### 2.2 Dynamic `any` Boxing & Type Matching

`any` (24B) automatically boxes `int`, `u8`, `float`, `bool`, and `str`. Unbox it in `match` with `Type name => ...`. Exhaustive matching must cover all five types or include a `_` wildcard.

```zynx
import "std/io/console";

fn show_any(any v) => void {
    match v {
        int n => printf("int:{n}\n"),
        u8 b => printf("u8:{b}\n"),
        float f => printf("float:{f%.1}\n"),
        bool ok => printf("bool:{ok}\n"),
        str s => printf("str:{s}\n"),
    }
}

fn main() => int {
    show_any(7);
    show_any('A');
    show_any(2.5);
    show_any(true);
    show_any("zynx");
    return 0;
}
```

Expected output:

```text
int:7
u8:65
float:2.5
bool:true
str:zynx
```

> `match` also accepts integer (including `-9223372036854775808`), float, boolean, string, and `null` literals. Nested, range, and `|` or-patterns are not supported yet.

## 3. Common Compiler Errors

### 3.1 Non-Exhaustive Enum `match` (`E0213`)

```zynx
// expect-error: E0213
enum Color { Red, Green, Blue }

fn code(Color c) => int {
    return match c {
        Red => 1,
        Green => 2,
    };
}

fn main() => int {
    return code(Color::Red);
}
```

**Fix**: add the missing `Blue => 3,` arm or a wildcard `_ => 0,`.

### 3.2 Incomplete `match` on `any` (`E0213`)

```zynx
// expect-error: E0213
fn kind(any v) => int {
    return match v {
        int _ => 1,
        str _ => 2,
    };
}

fn main() => int {
    return kind(1);
}
```

**Fix**: cover `u8`, `float`, and `bool` as well, or add `_ => 0,`.

## 4. Deeper: ABI Layout & Language Comparison

<details>
<summary>Deeper: Memory layout of <code>enum</code> and <code>any</code> and C / Rust / Go comparison</summary>

```text
enum (fieldless: 4B tag; with payload: align_up(payload_off + max_payload, align))
┌──────────┬──────────────┬─────────────────────────┐
│ i32 tag  │ padding      │ max payload (union)     │
│ offset 0 │ (aligned)    │ offset align_up(4, a)   │
└──────────┴──────────────┴─────────────────────────┘

any (24B, align 8; tag: 0=int, 1=u8, 2=float, 3=bool, 4=str)
┌──────────┬────────────────────────────────────────┐
│ int tag  │ payload (16B: scalar or str {ptr,len}) │
│ offset 0 │ offset 8..24                           │
└──────────┴────────────────────────────────────────┘
```

| Feature | Zynx | C | Rust | Go |
| --- | --- | --- | --- | --- |
| Tagged union | Native `enum` | Manual `struct` + `union` | Native `enum` | None (interfaces) |
| Exhaustiveness | Compile error `E0213` | `-Wswitch` warning | Compile error | None |
| Dynamic box | Fixed 24B `any` (5 primitives) | `void*` (untagged) | `Box<dyn Any>` | `any` (16B iface) |

</details>

## 5. Exercises

1. **Basic**: Define `enum Shape { Dot, Circle(float), Square(float) }` and compute area (`Dot` yields `0.0`).
   <details><summary>Hint</summary>`Circle(r) => 3.14159 * r * r`, `Square(s) => s * s`.</details>
2. **Intermediate**: Write `to_int(any v) => int` converting `int`/`u8`/`float`/`bool` and returning `s.len` for `str`.
   <details><summary>Hint</summary>`bool ok => if ok { 1 } else { 0 }`, `str s => s.len`.</details>
3. **Debug**: Fix `match v { Value::Int(n) => n }` into valid Zynx pattern syntax.
   <details><summary>Hint</summary>Drop the enum prefix in patterns: `Int(n) => n`.</details>

## 6. Cheat Sheet & Next Step

| Form | Meaning |
| --- | --- |
| `enum E { A, B(int) }` | Tagged enum with optional single payload |
| `E::B(42)` | Qualified constructor |
| `match e { A => 0, B(x) => x }` | Exhaustive match (missing arm → `E0213`) |
| `match a { int n => ..., _ => ... }` | Unbox 24B `any` (5 primitive types) |

- Next step → [09 Option<T>, Result<T, E>, try & !!](09-option-result-and-try.md)
