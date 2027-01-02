# 18 模块、TOML `.zm`、`alias::Type` 与 `ZXA1` `.zp`

搞清 `std/` 的 5 级查找顺序、`alias::Type<T>` 限定、`@dep`/`@bind` 约束、三阶段导入规划、双格式 `.zm` 清单，以及 `zxpkg` 的离线 `.zp` 与 `ZXD1` 依赖检查。预计 12 分钟，前置：[17 引用计数 Rc / Arc 与弱引用 Weak](17-rc-arc-and-weak.md)。

## 1. 第一个带别名限定（含 `alias::Type<T>`）的示例

使用 `import ... as alias;` 后，可以通过 `alias::fn`、`alias::GLOBAL`、`alias::Type` 与 `alias::Type<T...>` 精确限定函数、全局变量与类型名，遇到跨模块重名时不用猜是哪一份：

```zynx
import "std/io/console" as con;
import "std/collections/vec" as vec;
import "std/core/option" as opt;

fn main() => int {
    vec::Vec<int> xs = vec::Vec<int>();
    xs.push(42);
    opt::Option<int> first = xs.get(0);
    con::printf("first={}\n", opt::unwrapOr<int>(first, -1));
    return 0;
}
```

输出：

```text
first=42
```

**动手试一试**：去掉 `as vec` 改成 `import "std/collections/vec";`，直接写 `Vec<int>` 对比两种风格；若多个模块导出了同名符号，无限定调用会触发 `E0206` 并提示改用 `alias::name`。`v0.7.x` 还支持分组导入 `import std::{io, text};` 与 `import "std/core";`（`mod.zm` 聚合子模块），默认自动导入 `std/core/{mem,option,result}` prelude（可用 `--no-prelude` 关闭）。

另外，`v0.7.1` 把底层模块加载改成了三阶段非递归流程（`Scan → Optimize → Materialize`），带硬护栏（最多 4096 节点 / 16384 边 / 128 深度）与哈希缓存：

- 编译可执行文件时，默认会对未实际用到的 `std/*/mod.zm` 子模块做保守裁剪（不想裁剪就加 `--no-import-opt`，想看裁剪结果和缓存命中就加 `--import-plan`；打 `.zp` 或编库 `--lib=*` 时自动禁用裁剪）。
- `W0108` 旧扁平路径警告现在只针对用户源码发出，`std/` 内部自己的旧路径兼容导入不再往外冒警告。

## 2. 模块解析与安全边界

### 2.1 `std/` 的 5 级确定性查找顺序

执行 `import "std/<mod>";` 时，编译器按唯一顺序查找 `<mod>.zx`（先）或 `<mod>/mod.zm`（后）：

1. CLI 参数 `--std-dir <dir>`
2. 环境变量 `ZYNX_STD_DIR`
3. 最近 `zynx.zm`（从入口目录向上最多 6 层）中的 `std "<dir>";`
4. 编译器可执行文件所在目录及其最多 4 级父目录的 `std/`（共最多 5 个候选）
5. 当前工作目录 `./std`

> **安全边界**：编译器刻意去掉了“从被编译 `.zx` 源文件所在目录向上遍历祖先目录寻找 `std/`”的行为，减少在不可信目录编译时踩到伪造 `std/` 的风险。5 级全未命中或出现导入环统一报 `E0107`（无内嵌兜底）。

### 2.2 `@dep`、`@bind` 与冲突诊断

| 机制 / 诊断 | 语义 |
| --- | --- |
| `@dep("pkg")` | 声明该函数/符号依赖指定包；缺失或 `zynx.lock` 哈希不匹配时报 **`E0246`** |
| `@bind("pkg")` | 强绑定到 `pkg` 导入的函数重载，绝不回退本地或其他模块；无匹配签名的重载时报 **`E0247`** |
| `@bind("local")` | 显式声明使用本地顶层定义 |
| **`W0203`** | 未写 `@bind` 时，本地顶层定义遮蔽了已直接 import 的同名声明（发出警告） |

### 2.3 双格式 `.zm` 清单与 TOML `zynx.lock`

`zynxc` 的清单解析器自动识别**传统指令式 `.zm`** 与 **TOML 式 `.zm`**（首条非空非注释行以 `[` 开头或含 `=` 时切换 TOML 模式）：

```text
# 指令式 zynx.zm
module app;
version "0.7.2";
entry "src/main.zx";
dep foo "../foo";
```

```toml
# TOML 式 manifest.zm / zynx.zm
name = "my-lib"
version = "0.1.0"
kind = "lib"
exports = ["src/lib.zx"]

[dependencies]
foo = { version = "0.1.0", source = "local" }
```

锁文件 `zynx.lock` 校验同时支持 TOML `lock_version = 2`（`[[package]]` 含 `name`、`sha256`（64 位十六进制）、`path` 并核验依赖目录存在）以及旧行式格式。

### 2.4 内存 `ZXA1` 多文件 `.zp` 加载与全部 7 个随包工具

当 `import "spec";` 命中 `-L <dir>`、`<入口>/libs/` 或 `<入口>/` 下的 `<spec>.zp` 时，`zynxc` 先校验 `ZPX1` 头与 SHA-256；若内嵌 **`ZXA1` v1 多文件归档**，则直接在内存中注册虚拟包（**不落盘解包**）：

- 入口选择优先级：`manifest.zm` 的 `exports[0]` → `src/lib.zx` → 首个 `.zx` 文件。
- 包内相对导入（`./` / `../`）在内存中解析，严格拒绝越界（Zip-Slip）与符号链接。
- Zynx `v0.7.2` 默认随包分发**全部 7 个纯 Zynx 工具**（`zynxc`、`zxtest`、`zxfmt`、`zxdoc`、`zxdb`、`zxprof`、`zxpkg`），其中离线包工具 `zxpkg` 支持 `pack`、`install`/`import`、`uninstall`、`deps`、`inspect`、`repair`、`verify`、`list`（8 节 `ZPX1` 预编译包，含向后兼容的非关键 `ZXD1` 依赖元数据，支持 SemVer 2.0 范围匹配与缺必选依赖阻断回滚；Project / User / Global 三作用域，无网络请求）。完整打包流程见 [离线 `.zp` 打包与使用指南](../packages/guide.md)。

## 3. 常见编译错误（负例配对）

### 3.1 不能用目录前缀 `std::Type`（`E0200`）

`std` 不是模块别名，必须通过 `import "std/collections/vec" as vec;` 显式声明别名后再写 `vec::Vec<int>`：

```zynx
// expect-error: E0200
import "std/collections/vec";

fn main() => int {
    std::Vec<int> xs = std::Vec<int>();
    return xs.len();
}
```

**修复**：改为 `import "std/collections/vec" as vec;`，并使用 `vec::Vec<int>`。

### 3.2 导入不存在的模块（`E0107`）

```zynx
// expect-error: E0107
import "std/does_not_exist";

fn main() => int {
    return 0;
}
```

**修复**：确认模块名拼写正确且 `--std-dir` / `ZYNX_STD_DIR` 指向有效的 `std/` 目录。

## 4. 深入原理

<details>
<summary>深入：非 <code>std/</code> import 解析流水线（含 <code>ZXA1</code>）</summary>

```mermaid
flowchart TD
    A["import &quot;spec&quot;"] --> B{"是否以 ./ 或 ../ 开头?"}
    B -- "是" --> F["按当前文件目录相对解析"]
    B -- "否" --> C["1. 5 级 std/ 查找"]
    C -- "未命中" --> D["2. zynx.zm dep 别名 / deps/&lt;alias&gt;"]
    D -- "未命中" --> E["3. -L / libs/ / 入口目录 .zp (ZPX1 + SHA-256 + 内存 ZXA1)"]
    E -- "未命中" --> F
```

- 规范路径去重保证同一模块只加载一次；存在循环依赖直接报 `E0107`。
- `std_hash` 锁定自举构建与官方发布树；用户显式指定 `--std-dir` / `ZYNX_STD_DIR` / `zynx.zm` `std "..."` 时由调用方自行承担信任责任。

</details>

## 5. 动手练习

1. **基础**：重写一个小程序，同时给 `std/io/console`、`std/math/math`、`std/collections/vec` 起别名，全部使用 `alias::name` 与 `alias::Type<T>` 调用。
   <details><summary>提示</summary>例如 `import "std/math/math" as m; m::sin(m::PI * 0.5)`。</details>
2. **进阶**：新建含 `zynx.zm`、`src/helper.zx` 和 `src/main.zx` 的小项目，尝试分别用指令式和 TOML 式 `zynx.zm` 跑通 `zynxc build zynx.zm`。
   <details><summary>提示</summary>TOML 格式使用 `entry = "src/main.zx"`。</details>
3. **挑战**：用 `zxpkg pack --dir <pkg> -o demo.zp` 打包一个纯库包，再用 `zxpkg import`、`zxpkg verify`、`zxpkg list` 验证 `zynx.lock`（`lock_version = 2`），最后试试用 `-L <dir>` 直接内存加载编译。
   <details><summary>提示</summary>确保 `manifest.zm` 含有 `name`、`version`、`kind = "lib"`、`exports = ["src/lib.zx"]` 与 `[dependencies]`。</details>

## 6. 速查表与下一站

| 语法 / 命令 / 诊断 | 说明 |
| --- | --- |
| `import "std/collections/vec" as vec;` | `vec::fn`、`vec::GLOBAL`、`vec::Type<T>`（禁 `std::Type` `E0200`） |
| `@dep("pkg")` / `@bind("pkg")` | `E0246` 依赖不可用 / `E0247` 重载不匹配 / `W0203` 遮蔽警告 |
| `zxpkg pack/import/verify/list` | 离线确定性 `ZXA1` `.zp` 与 TOML `zynx.lock`（`lock_version = 2`） |
| `E0107` | 缺失模块或循环 import |

- **下一站**：[19 文件、目录、路径、进程与时间](19-files-process-and-time.md)
