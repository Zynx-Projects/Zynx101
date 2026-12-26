# 离线 `.zp` 打包与使用指南

[总览](index.md) | [English](../../en/packages/guide.md)

官方库当前统一采用**离线、确定性的 `.zp` 库包**（`kind = "lib"`），无需官方包服务器即可在 Windows x64、Linux x64 与 macOS ARM64 之间共享源码。

## `.zp` 跨平台结构（`ZPX1` + `ZXA1`）

- 外层 **`ZPX1`** 头：`target_id = 0`（平台无关纯源码库），附 `interface_sha256`、`payload_sha256` 与 `comp_ver`（不同小版本 `zxpkg` 打包的外层 SHA-256 可能不同）。
- 内嵌 **`ZXA1` v1** 归档：仅打包 `manifest.zm`、`src/lib.zx` 与 `CHECKSUMS`（`/` 路径、`mode = 0o644`、`mtime = 0`、LF 行尾、字典序排序），不包含任何 `.obj`/`.o`/`.lib`/`.a`/`.dll`/`.so`/`.dylib`/`.exe`。
- 包目录内保持单文件自包含 `manifest.zm` + `src/lib.zx` 结构，勿在包目录内放置字典序排在 `src/` 之前的 `.zm` 或测试用 `.zx`，确保 `zynxc -L` 与 `zxpkg import` 均可用。

## 打包、导入与校验命令

```powershell
# 打包单个库包并记录 SHA-256
zxpkg pack --dir packages/zx-example -o dist/zx-example-0.1.0.zp --zynxc <zynxc> --std-dir <std>

# 消费者项目中导入、校验与列出
zxpkg import dist/zx-example-0.1.0.zp --dir <project> --sha256 <sha256>
zxpkg verify --dir <project>
zxpkg list --dir <project>
```

通过 `zynxc -L <dir>` 直接加载时，编译器按 `<spec>.zp` 查找，需将文件命名为 `zx-example.zp`；包名含 `-` 时使用 `import "zx-example" as zx_example;`。

## 官方包仓库脚本与 Windows 提示

官方包仓库提供 `scripts/build.{ps1,sh}` 与 `scripts/verify.{ps1,sh}`，用于校验清单、生成 `dist/*.zp` 与 `SHA256SUMS`、验证确定性重打包、`zxpkg import/verify/list`、三目标消费者编译、`verify_binfmt.py` 以及宿主运行输出：

```powershell
pwsh -NoProfile -File scripts/build.ps1
pwsh -NoProfile -File scripts/verify.ps1
```

> **Windows 沙箱 / 完整性标签提示**：若 `Zynx\target\bootstrap-native\` 下的 `zynxc.exe`/`zxpkg.exe` 继承了 `Mandatory Label\Low Mandatory Level`，直接向 Medium 完整性的包目录写入会报 `ERROR_ACCESS_DENIED (5)`（`failed to write package`）。可将工具链复制到包仓库 `.toolchain\` 目录或显式传入 `-BinDir` / `$env:ZYNX_BIN_DIR`，`build.ps1` 与 `verify.ps1` 会自动优先使用 `.toolchain\`。

- 当前 `zxpkg` 默认不随用户安装包分发，需在源码树自举产物中取得；模块与锁文件（`zynx.lock` `lock_version = 2`）详解见[第 18 课](../18-modules-manifests-and-packages.md)。
