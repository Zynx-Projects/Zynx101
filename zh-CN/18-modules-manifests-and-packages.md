# 第 18 课：模块、`.zm` 清单与 `.zp` 包

## 1. 学习目标与前置知识 `必学` { #goals }

- **前置知识**：[第 17 课](17-math-complex-and-matrix.md)。
- **本课目标**：
  1. 掌握 `import` 的 3 类路径（`std/*`、相对路径 `./`/`../`、`dep` 别名与 `.zp` 包）。
  2. 牢记 `std/` 的 **5 级确定性查找顺序**与安全边界（为什么刻意不扫描源码祖先目录）。
  3. 学会编写 `zynx.zm` 与 `mod.zm` 清单文件的 6 条指令。
  4. 了解 `ZPX1`（`.zp`）原生包的打包、校验与当前导入机制。

---

## 2. 核心原理：全局 AST 展开 + 单次规范路径加载 `深入` { #core-model }

Zynx 的模块加载器在解析阶段把所有被 `import` 的文件**按依赖后序**递归展开并追加到同一个全局 AST 中；每个文件按规范路径去重只解析一次，出现循环导入立即报 `E0107`。

```mermaid
flowchart TD
    A["入口 file.zx 或 zynx.zm"] --> B{"import 字符串形态"}
    B -- "std/..." --> C["5 级 std/ 确定性查找"]
    B -- "./ 或 ../" --> D["当前文件相对路径"]
    B -- "其他 spec" --> E["先查 std/ → 再查 dep 别名 → 再查 .zp 包 → 最后相对路径"]
    C --> F["先 #lt;mod#gt;.zx，再 #lt;mod#gt;/mod.zm"]
    D --> F
    E --> F
```

---

## 3. `std/` 5 级确定性查找顺序 `深入` { #std-search-order }

当源码写 `import "std/<mod>";` 时，编译器按以下**唯一顺序**查找 `<mod>.zx` 或 `<mod>/mod.zm`：

1. CLI 显式参数 `--std-dir <dir>`
2. 环境变量 `ZYNX_STD_DIR`
3. 项目清单 `zynx.zm` 中的 `std "<dir>";` 指令（路径相对于该清单所在目录）
4. 编译器可执行文件所在目录及其最多 4 级父目录中的 `std/`（共最多 5 个候选）
5. 当前工作目录下的 `./std`

> **说明**：
>
> - `zynx.zm` 从入口文件所在目录向上最多查找 **6 层**（入口目录 + 最多 5 级祖先）。
> - **安全设计**：刻意移除了“从被编译 `.zx` 源文件所在目录向上遍历寻找 `std/`”的行为，防止在编译不可信下载文件时发生标准库劫持。
> - 5 级均未命中时直接报 `E0107`（无内嵌兜底）。

---

## 4. `.zm` 清单语法与多文件项目实战 `必学` { #zm-manifests }

`.zm` 指令关键字只在解析 `.zm` 文件时识别，**不占用 `.zx` 的 43 个关键字表**。

| 指令 | 适用文件 | 语义 |
| --- | --- | --- |
| `module IDENT;` | 全部 `.zm` | 声明模块/包名 |
| `version STRING;` | 全部 `.zm` | 声明版本号（如 `"0.5.0"`） |
| `entry STRING;` | `zynx.zm` | 声明默认入口文件（相对清单目录） |
| `std STRING;` | `zynx.zm` | 指定项目级标准库目录（第 3 级优先级） |
| `dep IDENT STRING;` | `zynx.zm` | 注册本地依赖别名（如 `dep mathlib "../mathlib";`） |
| `import STRING;` | `mod.zm` / `.zm` | 聚合导出子模块 |

### 示例：多文件项目布局

```text
my_app/
├── zynx.zm
├── src/
│   ├── main.zx
│   └── greet.zx
└── libs/
    └── helper/
        ├── mod.zm
        └── text.zx
```

`my_app/zynx.zm`：
```text
module my_app;
version "0.1.0";
entry "src/main.zx";
dep helper "libs/helper";
```

`my_app/libs/helper/mod.zm`：
```text
module helper;
import "./text";
```

`my_app/src/greet.zx`：
```zynx
// no-compile: 多文件项目片段，被 src/main.zx 通过 relative import 引入
pub fn makeGreeting(str who) => str {
    return who;
}
```

`my_app/src/main.zx`：
```zynx
// no-compile: 多文件项目入口示例，需配合同目录下的 greet.zx 与 libs/helper/
import "std/console";
import "./greet";
import "helper/text";

fn main() => int {
    printf("hi {}\n", makeGreeting("zynx"));
    return 0;
}
```

构建时可以直接把清单传给编译器：
```text
zynxc build my_app/zynx.zm -o my_app/app
```

---

## 5. `.zp` 原生包（`ZPX1` 格式）与 `zxpkg` `深入` { #zp-packages }

使用 `zynxc build --lib=zp entry.zx -o foo.zp` 或 `zxpkg pack entry.zx -o foo.zp` 可以打包 `.zp` 文件：
- **查找位置**：`-L <dir>`、`<入口目录>/libs/`、`<入口目录>/` 下的 `<spec>.zp`。
- **格式校验**：包含 `ZPX1` magic、ABI 版本、目标 ID、包名、编译器版本串、接口摘要、源码、目标码与 **SHA-256** 校验；损坏或版本不匹配时直接报 `E0108`。
- **诚实边界**：在 Zynx `0.5.0` 中，`import` 读取 `.zp` 时会校验 `ZPX1` 与 SHA-256，然后**解析包内源码载荷重新编译**，而不是直接跳过前端链接目标码。

## 6. 模块别名、限定名与 `@dep` / `@bind`（`0.4.0` / `0.5.0`） `必学` { #aliases-and-dep-bind }

### 6.1 导入别名与限定名（`0.4.0`）

语义符号表键已从全局名字改为 `(module_id, name)`。同一名字出现在多个导入模块时，必须用 `alias::name` 显式消歧（无限定调用报 `E0206`）：

```zynx
// no-compile: 需配合 ./mod_a.zx 与 ./mod_b.zx 两个模块
import "./mod_a" as modA;
import "./mod_b" as modB;

fn main() => int {
    int x = modA::compute(1);
    int y = modB::compute(2);
    return x + y;
}
```

### 6.2 `@dep` 与 `@bind`（`0.5.0`）

| 属性 | 可重复 | 语义 | 缺失依赖时 |
| --- | --- | --- | --- |
| `@dep("pkg")` | 是 | 硬依赖门控，不改变解析顺序 | 函数不可用；被调用或 `main` 标注时报错 `E0246` |
| `@bind("pkg")` | 否（至多一个） | 提高指定包的同名解析优先级；同名重载不匹配报 `E0247` 不回退 | 单独标注时回退到正常顺序（软绑定） |
| `@bind("local")` | 否 | 显式绑定本地实现，抑制遮蔽警告 `W0203` | 始终调用本地实现 |

```zynx
// no-compile: 需配合可选依赖 dep ui "deps/ui"
fn draw() { /* 本地 CLI 实现 */ }

@bind("ui")
fn render() {
    draw();   // 有 ui 包且含 draw 时优先调用 ui::draw；无 ui 包时回退本地 draw
}

@dep("ui")
@bind("ui")
fn renderStrict() {
    draw();   // 必须有 ui 包，否则 renderStrict 不可用（调用处报 E0246）
}

@bind("local")
fn renderCli() {
    draw();   // 显式走本地实现，不触发 W0203
}
```

### 6.3 `ZYNXLOCK2` 与 `zxpkg` 分发状态（`0.5.0`）

- `zxpkg` 维护 `ZYNXLOCK2` 格式的 `zynx.lock`（兼容 `ZYNXLOCK1`），**已从 FNV-1a 升级为真实 SHA-256**，通过 `zxpkg lock` 写入 `dep:<alias>=<sha256>`。
- `zynxc build/run --no-dep-lock` 可在开发期临时跳过 `@dep` 哈希校验，但会始终打印警告（禁用于 CI/发布）。
- 目前尚无官方包服务器，`zxpkg` 默认不随安装包分发到用户电脑（仍保留在源码树构建与 CI 测试）。
- **缓存粒度**：`zxpkg build` 仍按 `zynx.pkg.json` + 入口文件 + `target` 做整包跳过缓存。

---

## 7. 常见报错与排查实录 `必学` { #common-errors }

```text
error[E0107]: module / manifest error
```
- **常见原因**：
  1. 找不到 `std/`（忘了传 `--std-dir` 或设置 `ZYNX_STD_DIR`）。
  2. `import "./a"` 和 `import "./b"` 互相引用形成**循环依赖**。
  3. `.zm` 中写了未知指令或拼错了相对路径。

```text
error[E0108]: invalid or corrupted .zp package
```
- **常见原因**：`.zp` 文件被截断、magic 不是 `ZPX1`、SHA-256 校验失败或 ABI 版本不兼容。

---

## 7. 练习与速查卡 `必学` { #errors-and-cheat-sheet }

### 练习
1. **入门**：在本地新建 `demo/zynx.zm` + `demo/src/main.zx`，用 `zynxc build demo/zynx.zm` 编译运行。
2. **进阶**：拆分出一个 `demo/src/util.zx` 提供工具函数，由 `main.zx` 通过 `import "./util";` 引入。
3. **挑战**：写两个互导文件 `a.zx` ↔ `b.zx`，验证编译器报 `E0107` 后通过提取公共类型到 `common.zx` 解除环依赖。

| 操作 | 写法 |
| --- | --- |
| 导入标准库 | `import "std/console";` |
| 相对导入 | `import "./helper";`（可省 `.zx`） |
| 清单依赖别名 | `dep foo "../foo";` → `import "foo/bar";` |
| 打包 `.zp` | `zynxc build --lib=zp entry.zx -o foo.zp` |
| 关键错误码 | `E0107`（模块/清单/环）、`E0108`（`.zp` 包） |
| 下一步 | [第 19 课：文件系统、目录、路径、进程与时间](19-os-fs-dir-process-and-time.md) |

---

## 补充：`std_hash` 信任边界、命名空间与遮蔽风险 `深入` { #supplement-notes }

- **`std_hash` 校验边界**：`bootstrap/bootstrap.lock` 中的 `std_hash` 仅在**自举脚本与 CI** 中强制校验；**直接调用 `zynxc` 二进制时不会嵌入或校验 `std_hash`**，用户显式传入 `--std-dir`、`ZYNX_STD_DIR` 或 `zynx.zm` `std "..."` 时由调用方自行负责信任边界。
- **全局合并、无命名空间**：所有 `import` 的 `.zx` 声明按依赖后序合并进同一全局 AST，**无模块级命名空间**；跨模块同名符号会冲突（非函数重载直接报 `E0201`），`pub` 仅作为文档/封装约定（部分类成员可见性检查 `E0232` 除外）。
- **遮蔽风险与 `dep` 顺序**：裸 `import "foo";` 会**先按 5 级规则查找 `std/`，再查找 `dep` 别名**，因此 `std/` 中的同名模块会遮蔽本地 `dep`！匹配 `dep alias "<dir>"` 后依次检查 `<dir>/mod.zm`、` <dir>.zx`。
---

## `v0.6` 预览更新：`alias::Type` 限定类型与 `.zp` `@dep`/`@bind` `必学` { #v06-preview-qualified }

- 新增模块限定类型注解 **`alias::Type`** / **`alias::Type<T...>`**（例如 `zx_matrix::Matrix`）；保留 **`std::Type`** 拒绝规则（`E0200`）。
- `.zp` 包现已支持 `@dep` / `@bind` 查找。
- 官方离线 `.zp` 包（`zx-crypto`/`zx-matrix`/`zx-http`/`zx-example`）详见顶部 **「官方库」** 菜单与[离线 `.zp` 使用指南](packages/guide.md)。
