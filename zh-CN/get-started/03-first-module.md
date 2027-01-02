# 03 第一个多文件模块与离线 `.zp` 包

把代码拆成 `zynx.zm` + 多文件源码 + 离线 `.zp` 依赖，再顺手用 `zxfmt` / `zxdoc` 做点整理。预计 7 分钟，前置：[02 Hello World](02-hello-world.md)。

## 1. 创建多文件项目骨架

新建目录 `greeter/`：

```text
greeter/
├── zynx.zm
└── src/
    ├── greet.zx
    └── main.zx
```

`greeter/zynx.zm`（指令式清单；`.zm` 也支持 TOML 格式，详见 [18 模块与包](../tour/18-modules-and-packages.md)）：

```text
module greeter;
version "0.1.0";
entry "src/main.zx";
```

`greeter/src/greet.zx`：

```zynx
// no-compile: 多文件示例，由 src/main.zx 导入
pub fn greetLine(str who) => str {
    return "Hello, " + who + "!";
}
```

`greeter/src/main.zx`：

```zynx
// no-compile: 多文件示例，需与同目录 greet.zx 一起编译
import "std/io/console";
import "std/core/mem";
import "./greet" as greet; // 显式别名，用 alias::name 调用最清晰

fn main() => int {
    str line = greet::greetLine("Zynx 0.6");
    println(line);
    str_free(line); // str + str 返回堆所有权字符串
    return 0;
}
```

直接把清单传给 `zynxc` 编译并运行：

```text
zynxc build greeter/zynx.zm -o greeter/app
./greeter/app
```

预计输出：

```text
Hello, Zynx 0.6!
```

**动手试一试**：把 `import "./greet" as greet;` 改成不带 `as` 的 `import "./greet";`，再把 `greet::greetLine` 改为无限定调用 `greetLine`——单一可见模块下也能直接解析，但多个模块重名时必须用 `alias::name` 消歧。

## 2. 打包并离线导入一个 `.zp` 库包

`v0.7.1` 的 `zxpkg` 是完全离线的库包工具，支持 `pack`、`install`/`import`、`uninstall`、`deps`、`inspect`、`repair`、`verify`、`list` 和 Project/User/Global 三层作用域（没有中央包服务器）。顺便一提：从 `v0.7.1` 起，`install`/`import` 会先根据包里的 `ZXD1` 元数据查依赖完整性，缺必选依赖会直接回滚并拦下来（可选依赖只发警告）。假设你已经有了一个纯库包目录 `my_pkg/`（含 `manifest.zm` 与 `src/lib.zx`）：

```toml
# my_pkg/manifest.zm
name = "my-pkg"
version = "0.1.0"
kind = "lib"
exports = ["src/lib.zx"]

[dependencies]
```

```text
# 1. 打包为平台无关的确定性 .zp（ZPX1 + ZXA1，仅纯源码，无二进制）
zxpkg pack --dir my_pkg -o my-pkg-0.1.0.zp

# 2. 记录其 SHA-256 并在消费者项目 greeter/ 中校验导入
zxpkg import my-pkg-0.1.0.zp --dir greeter --sha256 <64位十六进制SHA-256>

# 3. 核验 deps/、zynx.zm 与 TOML zynx.lock (lock_version = 2) 三处一致
zxpkg verify --dir greeter
zxpkg list --dir greeter
```

也可以跳过解包，把 `my-pkg.zp` 放到 `libs/` 并通过 `-L libs` 直接编译——`zynxc` 会直接在内存中加载 `ZXA1` 多文件归档：

```text
zynxc build -L libs greeter/src/main.zx -o greeter/app
```

## 3. 格式化与检查（工程好习惯）

```text
zxfmt --recursive --check greeter/src
zxdoc --check-markers greeter/src
```

> `zxdoc --check-markers` 禁止裸 `TODO`/`FIXME`（须写成 `// TODO(phase-1): ...`），并自动跳过 `.git`、`target`、`tests/invalid` 与 `differential/invalid`。

## 下一站

快速上手到这里就走完了。接下来可以按顺序看 **Tour of Zynx**，或者直接翻包文档：

- [Tour 01：控制台 I/O 与统一 `printf`](../tour/01-console-and-printf.md)
- 想直接查阅官方文档包：`zx-example` / `zx-crypto` / `zx-matrix` / `zx-http` / `zx-ui` → [官方包总览](../packages/index.md)
