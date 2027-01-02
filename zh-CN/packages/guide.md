# 离线 `.zp` 打包与使用指南

带你走一遍 `Zynx v0.7.1`（7 个随包工具已包含 `zxpkg`）下的 8 节预编译 `ZPX1`（含 `ZXD1` 依赖元数据与 `ZPE1` 纠错恢复记录）及可选 `ZXA1` 格式、`zxpkg` 全命令（含 `deps` 与缺依赖阻断回滚）和 `zynxc -L`。适用版本：`Zynx >= 0.7.1`（旧 `.zp` 需重打包）。

在 `v0.7.1` 中，**`zxpkg` 随安装包默认分发**（`zynxc`、`zxtest`、`zxfmt`、`zxdoc`、`zxdb`、`zxprof`、`zxpkg`），定位很明确：只做**离线、`lib` 类型**的本地 `.zp` 库包工具，没有网络功能，也不依赖中央包服务器。

> **兼容性提醒**：旧 `v0.6.0` 打包的 `.zp` 缺少 `ZPE1` 节，在 `zynxc 0.7.x` 下会触发 **`E0108`**，请用新版 `zxpkg pack --dir <pkg> -o <out.zp>` 重新打包。`v0.7.1` 新增的 `ZXD1`（`tag = 1`）是非关键扩展 TLV，对 `v0.7.0` 校验器向后兼容。另：本版也修复了 Windows x64 与 Linux x64 上 `rename_file` 原子重命名成功后误返回 `false` 的老问题。

## 1. `.zp` 容器格式：8 节 `ZPX1`（预编译）与可选 `ZXA1`

| 层级 | 字段与确定性保证 |
| --- | --- |
| **外层 `ZPX1`（8 节）** | 魔数 `"ZPX1"`、ABI 版本、包名、`comp_ver`，内含预编译节 `ZXB1` + `ZXI1`（公开接口）+ 非关键 Header Ext TLV `ZXD1`（`tag = 1` 依赖元数据）+ `ZHF1` + `ZXC1` + **`ZPE1`**（`RS-GF256` 纠错恢复记录，默认 `--recovery 5`） |
| **可选 `ZXA1` v1** | 传 `--with-source` 时额外嵌入确定性纯源码归档（字典序、`/` 分隔、`mode = 0o644`、`mtime = 0`、LF 行尾、`manifest.zm` 与 `CHECKSUMS`） |
| **安全约束** | **严禁任意未校验二进制产物**；拒绝 Zip-Slip 穿越（`..`、`\`、绝对路径、盘符）、符号链接、重复路径与尾随字节 |

> 不同 `zxpkg` 小版本的 `comp_ver` 不同，外层 `.zp` 的 SHA-256 会随之变化；同一版本工具链在 Windows、Linux、macOS 三端产出逐字节一致。

## 2. 实战：从零构建多模块 `ZXA1` 包（`zx-hello-multi`）

单文件与多模块包（如 `zx-ui`）共用同一清单格式。下面创建双模块包 `zx-hello-multi`（入口 `src/lib.zx` 相对导入 `./core`），测试放在包目录之外：

```text
my-pkg-workspace/
├── packages/zx-hello-multi/{manifest.zm, src/core.zx, src/lib.zx}
└── tests/zx-hello-multi/{main.zx, expected.out}
```

> **入口解析顺序**：`manifest.zm` 的 `exports[0]` → `src/lib.zx` → 字典序首个 `.zx` 条目。**不要在包目录内放置字典序排在 `src/` 之前的测试 `.zx` 文件**；`std/*` 为工具链隐式依赖，不会被打包进 `.zp`。

### 2.1 清单与双模块源码

```toml
# packages/zx-hello-multi/manifest.zm
name = "zx-hello-multi"
version = "0.1.0"
kind = "lib"
exports = ["src/lib.zx"]

[dependencies]
```

`packages/zx-hello-multi/src/core.zx`（区分静态借用与堆所有权返回值）：

```zynx
//! Internal formatting helper for `zx-hello-multi`.

/// Returns the default borrowed greeting. Callers must not call `str_free`.
pub fn defaultBanner() => str {
    return "[zx-hello-multi] Hello, Zynx!";
}

/// Formats a greeting for a non-empty `target`.
/// Returns a heap-owned `str` that callers must release with `str_free`.
pub fn formatBanner(str target) => str {
    return "[zx-hello-multi] Hello, " + target + "!";
}

/// Computes the printed byte length for `target` (empty falls back to default).
pub fn greetingLen(str target) => int {
    if target.len == 0 {
        return 29;
    }
    return 24 + target.len + 1;
}
```

`packages/zx-hello-multi/src/lib.zx`（相对导入 `./core` 并在内部释放堆缓冲）：

```zynx
//! Public entry module for the multi-module `ZXA1` package `zx-hello-multi`.

import "std/io/console";
import "std/core/mem";
import "./core" as core;

/// Returns a borrowed static package identifier. Do not call `str_free`.
pub fn tag() => str {
    return "zx-hello-multi/0.1.0";
}

/// Prints a formatted greeting for `target`, freeing any heap buffer internally.
pub fn greet(str target) => void {
    if target.len == 0 {
        println(core::defaultBanner());
        return;
    }
    str msg = core::formatBanner(target);
    println(msg);
    str_free(msg);
}

/// Returns the expected printed byte length of `greet(target)`.
pub fn expectedLen(str target) => int {
    return core::greetingLen(target);
}
```

### 2.2 编译预检、双次打包与 `zxtest --verify-binfmt`

`zxpkg pack --dir` 不调用编译器，先运行 `zynxc build --lib=zp` 预检，再双次打包验证确定性：

```powershell
zynxc build --lib=zp --std-dir <std> packages/zx-hello-multi/src/lib.zx -o check.zp; Remove-Item check.zp
zxpkg pack --dir packages/zx-hello-multi -o dist/zx-hello-multi-0.1.0.zp --zynxc zynxc --std-dir <std>
zxpkg pack --dir packages/zx-hello-multi -o dist/zx-hello-multi-repro.zp --zynxc zynxc --std-dir <std>
zxtest --verify-binfmt dist/zx-hello-multi-0.1.0.zp
```

`zynxc 0.6.0` 实测输出：

```text
zxpkg: packed dist/zx-hello-multi-0.1.0.zp (checksum 55a1d318db6e795b20264c72a70852c3522fe047a55f3f1d91e0d7c5f668ae77)
zxpkg: packed dist/zx-hello-multi-repro.zp (checksum 55a1d318db6e795b20264c72a70852c3522fe047a55f3f1d91e0d7c5f668ae77)
PASS zp 2619 B  dist/zx-hello-multi-0.1.0.zp
```

### 2.3 包外测试与双路径消费

```zynx
// no-compile: 需先打包生成 zx-hello-multi.zp
import "std/io/console";
import "zx-hello-multi" as hm;

fn main() => int {
    println(hm::tag());
    hm::greet("World");
    hm::greet("");
    printf("len(World)={}, len(\"\")={}\n", hm::expectedLen("World"), hm::expectedLen(""));
    return 0;
}
```

- **方式 A（`zxpkg import`）**：

```text
zxpkg import dist/zx-hello-multi-0.1.0.zp --dir consumer --sha256 55a1d318db6e795b20264c72a70852c3522fe047a55f3f1d91e0d7c5f668ae77
zxpkg verify --dir consumer && zxpkg list --dir consumer
# 输出：zx-hello-multi 0.1.0 local deps/zx-hello-multi ok
```

- **方式 B（`zynxc -L` 内存解析 `ZXA1`）**：复制为 `libs/zx-hello-multi.zp` 后执行 `zynxc build --std-dir <std> -L libs tests/zx-hello-multi/main.zx -o consumer/test_hm && ./consumer/test_hm`，输出（与 `expected.out` 一致）：

```text
zx-hello-multi/0.1.0
[zx-hello-multi] Hello, World!
[zx-hello-multi] Hello, Zynx!
len(World)=30, len("")=29
```

## 3. `zxpkg` 完整命令速查

| 命令 | 用法 | 说明 |
| --- | --- | --- |
| `pack` | `zxpkg pack [<entry.zx>] [--dir <dir>] [-o <out.zp>] [-L <dir>...] [-O0\|-O1\|-O2\|-O3] [--with-source] [--recovery <1..10>] [--zynxc <bin>] [--std-dir <dir>] [--lock <file>]` | 打包单/多模块库为 8 节 `ZPX1` 预编译 `.zp`（默认 `-O2`、`--recovery 5`） |
| `install` / `import` | `zxpkg install <file.zp> [--project\|--user\|--global\|--scope <s>] [--dir <dir>] [--sha256 <hex>] [--auto-repair] [--no-deps-check]` | 校验 SHA-256 与 `ZXD1`/SemVer 2.0 依赖完整性（缺必选依赖默认回滚阻断，可选 `@dep`/`@bind` 仅警告），按三作用域安装并更新 `zynx.zm`/`zynx.lock` |
| `uninstall` | `zxpkg uninstall <name> [--project\|--user\|--global\|--scope <s>] [--dir <dir>]` | 从指定作用域卸载包（仍有其他包依赖时会提示） |
| `deps` | `zxpkg deps [<name\|file.zp>] [--project\|--user\|--global\|--all\|--scope <s>] [--dir <dir>] [--lock <file>] [--tree] [--optimize] [--json] [--include-std] [--no-system-pkgs] [--strict] [--check]` | 分析依赖图完整性、环/冲突与最小导入建议（老包回退 `ZXB1`/`ZXA1`） |
| `inspect` | `zxpkg inspect <file.zp>` | 检查 `ZPX1` 元数据、`ZXI1` 公开接口与 `ZXD1` 依赖 |
| `repair` | `zxpkg repair <damaged.zp> [-o <out.zp>]` | 利用 `RS-GF256` `ZPE1` 恢复记录修复损坏 `.zp` |
| `verify` | `zxpkg verify [--project\|--user\|--global\|--all\|--scope <s>] [--dir <dir>] [--lock <file>] [--no-deps-check] [--strict]` | 核验已安装包、依赖完整性与锁文件（`lock_version = 2` 或旧锁） |
| `list` | `zxpkg list [--project\|--user\|--global\|--all\|--scope <s>] [--dir <dir>] [--lock <file>]` | 列出已安装库包及作用域状态 |
| `init` | `zxpkg init <name> [--dir <dir>]` | 生成脚手架 |
| `build` | `zxpkg build [--dir <dir>] [--zynxc <bin>] [--std-dir <dir>]` | 增量缓存构建并更新锁文件 |
| `lock` | `zxpkg lock [--dir <dir>] [--lock <file>]` | 更新旧式依赖 SHA-256 锁记录 |

## 4. `zynxc -L` 与 `zxtest --verify-binfmt` 细节

- **`zynxc -L <dir>`**：按 `<spec>.zp` 查找（去掉版本后缀，如 `libs/zx-ui.zp`）；在内存中直接解析 `ZXA1` 相对导入；连字符包名使用别名（`import "zx-ui" as zx_ui;`）；重名类型使用限定名（`zx_matrix::Matrix`、`zx_matrix::Complex`）。
- **`zxtest --verify-binfmt`**（纯 Zynx、零 Python 依赖）：`zxtest --verify-binfmt [-q] [--allow-no-gnu-stack] [--allow-no-aslr] <file>...`

## 5. `Zynx-Packages` 自动化脚本（`scripts/build.*` 与 `scripts/verify.*`）

官方仓库 [`Zynx-Projects/Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages) 脚本按以下顺序定位 `zxpkg` 与 `zynxc`：`-BinDir` / `--bin-dir` → `ZYNX_BIN_DIR` → `.toolchain/`（须同时含两工具）→ `<ZynxHome>/target/bootstrap-native`（由 `-ZynxHome` / `--zynx-home` / `ZYNX_HOME` 指定）。

```powershell
# PowerShell（Bash 改用 bash scripts/build.sh [--package zx-ui] 与 bash scripts/verify.sh）
pwsh -NoProfile -File scripts/build.ps1 [-Package zx-ui]
pwsh -NoProfile -File scripts/verify.ps1
```

- **`build.{ps1,sh}`**：校验 `manifest.zm`（`name` 匹配目录且以 `zx-` 开头、`kind = "lib"`、`exports` 非空），逐项运行 `zynxc build --lib=zp` 预检，打包至 `dist/<name>-<version>.zp` 并生成 `dist/SHA256SUMS`。
- **`verify.{ps1,sh}`**：核验 `SHA256SUMS`、`ZPX1`/`ZXA1` 与 `CHECKSUMS`、双次重打包确定性、`zxpkg import`/`verify`/`list`、三目标编译（`windows-x64` / `linux-x64` / `macos-arm64`）、可选 `verify_binfmt.py`，以及宿主 `tests/<pkg>/expected.out` 比对（`\r\n` → `\n`）。另有 `validate_version.py` 与 `generate_index.py` 维护 `VERSION` 与 `index.json`。

## 6. Windows `.toolchain\` 完整性标签排查

在 Windows 上，由受限沙箱或浏览器下载生成的 `zynxc.exe` / `zxpkg.exe` 用 `icacls` 查看时可能带有 `Mandatory Label\Low Mandatory Level`，导致无法写入中完整性目录（退出码 `3`：`error: failed to write ...`）。解压官方便携包前先执行 `Unblock-File <archive.zip>`，或将干净的 `zynxc.exe` 与 `zxpkg.exe` 一同放入本地 **`.toolchain\`** 目录，[`Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages) 脚本会自动优先选用。

## 下一站

- 回到全部 14 个官方包 → [官方包总览](index.md) · 最小单文件实战 → [`zx-example`](zx-example/index.md) · 7 工具工程流水线 → [02 7 大纯 Zynx 工具工作流](../guides/02-toolchain-workflow.md)
