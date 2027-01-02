# `zx-serial`（`0.1.0`）：简介与 API 总览

> **包元数据**：版本 `0.1.0` · 适用 **`Zynx >= 0.7.0 <1.0.0`** · 形态：多模块 `ZXA1` 包（5 个模块，`exports = ["src/lib.zx"]`） · **官方包依赖：`zx-core 0.1.0`**

跨平台纯 Zynx 串口通信库：Windows 走 `kernel32`（自动补齐 `\\.\COMn` 并通过注册表枚举），Linux 走 `termios2`（经 `linux_syscall6` 适配 x64 与 ARM64，兼容静态 ELF64），macOS 走 Darwin `termios` 与 `IOSSIOSPEED`。返回 [官方包总览](../index.md) · [离线 `.zp` 指南](../guide.md)

## 1. 安装与导入

```text
# 方式 A：zxpkg 安装（依赖 zx-core）
zxpkg install zx-core-0.1.0.zp   --project --dir my_app --sha256 <sha256-core>
zxpkg install zx-serial-0.1.0.zp --project --dir my_app --sha256 <sha256-serial>

# 方式 B：zynxc -L 直接加载
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

使用 `import "zx-core" as zx_core;` 与 `import "zx-serial" as zx_serial;` 导入。

## 2. 快速示例

```zynx
// no-compile: requires official packages zx-core (0.1.0) and zx-serial (0.1.0)
import "zx-core" as zx_core;
import "zx-serial" as zx_serial;

SerialPort sp = SerialPort();
sp.open("COM3", 115200);
sp.writeStr("AT\r\n");
ByteBuf line = ByteBuf();
sp.readLine(&line, 1000);
```

## 3. 配置常量、错误枚举与核心 API

- **模块结构**：`src/types.zx`、`src/backend_win32.zx`、`src/backend_linux.zx`、`src/backend_macos.zx`、`src/lib.zx`。
- **常量**：`SERIAL_PARITY_{NONE,ODD,EVEN,MARK,SPACE}`、`SERIAL_STOP_{ONE,TWO}`、`SERIAL_FLOW_{NONE,RTS_CTS,XON_XOFF}`。
- **`SerialError`（9 个变体）**：`InvalidConfig(str)`、`InvalidPortName`、`NotFound`、`PermissionDenied`、`Closed`、`Timeout`、`IoFailed(str)`、`Unsupported`、`OutOfMemory`（配合 `serialErrorMessage`）。

| 分类 | API |
| --- | --- |
| **端口枚举与配置** | `listPorts`、`SerialConfig`、`serialConfig(baudRate)`、`serialValidateConfig` |
| **打开与读写** | `SerialPort`（`open` / `openWithConfig` / `isOpen` / `close` / `writeAll` / `writeStr` / `writeByte` / `readSome` / `readExact` / `readUntil` / `readLine`） |
| **流控与状态** | `flushInput`、`flushOutput`、`bytesAvailable`、`setDtr`、`setRts`、`modemStatus`（返回 `SerialModemStatus`） |
| **编码辅助** | `normalizeWinComPath`、`encodeWin32Dcb`、`encodeWin32Timeouts`、`encodeLinuxTermios2`、`encodeMacosTermios` |

> **说明**：编码与校验逻辑可通过 `tests/zx-serial/` 在无硬件环境执行；真实波特率与 modem 控制线仍需连接物理串口或虚拟串口对实测。
