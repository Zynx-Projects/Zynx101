# 离线 `.zp` 打包与使用指南

> **一句话定位**：掌握 `Zynx v0.6.0`（全部 **7 个随包工具已含 `zxpkg`**）下的确定性 `.zp`（`ZPX1` + `ZXA1` v1）打包、导入校验、`manifest.zm` 多模块配置与 `zynxc -L` 内存加载。 · **适用版本**：`Zynx >= 0.6.0`（正式版）

`v0.6.0` 中 **`zxpkg` 作为全部 7 个随包工具之一默认分发**（`zynxc`、`zxtest`、`zxfmt`、`zxdoc`、`zxdb`、`zxprof`、`zxpkg`），定位为**完全离线、确定性、仅限 `lib` 的本地 `.zp` 库包工具**（零网络依赖、无需中央包服务器）。

## 1. `.zp` 容器格式：`ZPX1` + `ZXA1` v1

每个平台无关的库包 `.zp` 由外层 `ZPX1` 与内嵌 `ZXA1` v1 归档组成：

| 层级 | 关键字段与保证 |
| --- | --- |
| **外层 `ZPX1`** | 魔数 `"ZPX1"`、ABI 版本 `1`、**`target_id = 0`（平台无关库包）**、包名、`comp_ver`（如 `zynxc-0.6.0`）、**`interface_sha256`**（覆盖 ABI/`target_id`/入口源码）与 **`payload_sha256`**（覆盖源码与内嵌归档） |
| **内嵌 `ZXA1` v1** | 魔数 `"ZXA1"`、格式版本 `1`、按字典序排序的条目（`/` 路径分隔、`mode = 0o644`、`mtime = 0`、LF 行尾规范化），含纯源码、`manifest.zm` 与 `CHECKSUMS` |
| **安全约束** | **不含任何二进制产物**（`.obj`/`.o`/`.lib`/`.a`/`.dll`/`.so`/`.dylib`/`.exe`）；加载与解包时拒绝 Zip-Slip 路径穿越、符号链接、重复路径与尾随字节 |

> 不同 `zxpkg` 小版本打包时，`ZPX1` 头中的 `comp_ver` 不同，外层 `.zp` 的 SHA-256 会随之变化；同一版本工具链在 Windows/Linux/macOS 三端打包结果逐字节一致。

## 2. 包目录与 `manifest.zm`（单文件与多模块）

无论是简单单文件包（如 `zx-example`），还是**多模块包（如 `zx-ui`）**，清单格式一致：

```toml
name = "zx-ui"
version = "0.1.0"
kind = "lib"
exports = ["src/lib.zx"]

[dependencies]
```

约定要点：
- 包目录建议位于 `packages/zx-<name>/`，`name` 与目录名一致；
- `kind` 当前仅支持 `"lib"`；
- `exports = ["src/lib.zx"]` 指定默认入口文件；加载顺序为 `manifest.zm` 的 `exports[0]` → `src/lib.zx` → 首个 `.zx` 条目，因此**不要在包目录内放置字典序排在 `src/` 之前的测试 `.zx` 文件**（测试统一放在仓库根目录 `tests/<pkg>/main.zx`）；
- `std/*` 模块被视为工具链隐式依赖，打包时**不会**打入 `.zp`。

## 3. `zxpkg` 完整命令速查

```text
# 1. 打包单文件或多模块库目录为确定性 .zp
zxpkg pack --dir packages/zx-ui -o dist/zx-ui-0.1.0.zp

# 2. 校验 SHA-256 并导入到消费者项目（原子解包至 deps/<name>/ 并更新锁文件）
zxpkg import dist/zx-ui-0.1.0.zp --dir my_app --sha256 <64位十六进制SHA-256>

# 3. 核验 deps/、zynx.zm 与 TOML zynx.lock (lock_version = 2) 一致性
zxpkg verify --dir my_app

# 4. 列出已导入的本地库包
zxpkg list --dir my_app

# 其他辅助命令（本地工程与遗留锁兼容）
zxpkg init my_app --dir .
zxpkg build --dir my_app --zynxc zynxc --std-dir std
zxpkg lock --dir my_app
```

## 4. `zynxc -L` 直接内存加载

跳过 `zxpkg import` 解包，直接把 `.zp` 放入 `libs/` 并通过 `-L libs` 编译时：

1. 编译器按 **`<spec>.zp`** 命名查找，请把 `zx-ui-0.1.0.zp` 复制/重命名为 `libs/zx-ui.zp`；
2. 对于 `zx-ui` 这类多模块 `ZXA1` 包，`zynxc` 直接在内存中解析包内相对导入（如 `import "./core";`），无需手动解包到磁盘；
3. 包名包含 `-` 时，使用别名导入：`import "zx-ui" as zx_ui;`；
4. 类型名可能冲突时（如矩阵包），使用限定类型：`zx_matrix::Matrix`、`zx_matrix::Complex`。

```text
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

## 5. 校验 `.zp` 与排查 Windows 完整性标签

### 用纯 Zynx `zxtest` 校验包文件

```text
zxtest --verify-binfmt dist/zx-ui-0.1.0.zp
```

该命令直接校验 `ZPX1` 双 SHA-256、`ZXA1` 头、条目路径安全与 `CHECKSUMS`（零 Python 依赖）。

### Windows `.toolchain\` 完整性标签提示

在 Windows 上，如果某个构建目录里的 `zynxc.exe` / `zxpkg.exe` 曾由受限沙箱或浏览器下载生成，用 `icacls` 查看时可能带有 `Mandatory Label\Low Mandatory Level` 标签。低完整性进程无法向中完整性目录写入 `.exe` 或 `.zp`（触发退出码 `3`：`error: failed to write ...`）。

[`Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages) 构建脚本（`scripts/build.ps1` / `scripts/verify.ps1`）原生支持仓库本地 **`.toolchain\`** 覆盖目录（定位优先级：`-BinDir` → `ZYNX_BIN_DIR` → `.toolchain\` → `<ZynxHome>/target/bootstrap-native`）。使用官方便携 Release 压缩包时先执行 `Unblock-File`，或将干净的 `zynxc.exe` 与 `zxpkg.exe` 一同放入 `.toolchain\`，即可避免写入失败。

## 下一站

- 回到官方包总览查看 5 个包 → [官方包总览](index.md)
- 了解完整 7 工具工程流水线 → [02 7 大纯 Zynx 工具工作流](../guides/02-toolchain-workflow.md)
