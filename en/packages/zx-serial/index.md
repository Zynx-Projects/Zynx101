# `zx-serial` (`0.1.0`): Overview & API Reference

> **Package metadata**: Version `0.1.0` · Requires **`Zynx >= 0.7.0 <1.0.0`** · Layout: multi-module `ZXA1` package (5 modules, `exports = ["src/lib.zx"]`) · **Package dep: `zx-core 0.1.0`**

Cross-platform pure-Zynx serial port library: Windows uses `kernel32` (auto-normalizing `\\.\COMn` and registry enumeration), Linux uses `termios2` via `linux_syscall6` (x64 and ARM64, static ELF64 friendly), and macOS uses Darwin `termios` plus `IOSSIOSPEED`. Back to [Official Packages Overview](../index.md) · [Offline `.zp` Guide](../guide.md)

## 1. Install & Import

```text
# Option A: zxpkg install (requires zx-core)
zxpkg install zx-core-0.1.0.zp   --project --dir my_app --sha256 <sha256-core>
zxpkg install zx-serial-0.1.0.zp --project --dir my_app --sha256 <sha256-serial>

# Option B: zynxc -L direct load
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

Import with `import "zx-core" as zx_core;` and `import "zx-serial" as zx_serial;`.

## 2. Quickstart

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

## 3. Constants, Errors & Core API

- **Modules**: `src/types.zx`, `src/backend_win32.zx`, `src/backend_linux.zx`, `src/backend_macos.zx`, `src/lib.zx`.
- **Constants**: `SERIAL_PARITY_{NONE,ODD,EVEN,MARK,SPACE}`, `SERIAL_STOP_{ONE,TWO}`, `SERIAL_FLOW_{NONE,RTS_CTS,XON_XOFF}`.
- **`SerialError` (9 variants)**: `InvalidConfig(str)`, `InvalidPortName`, `NotFound`, `PermissionDenied`, `Closed`, `Timeout`, `IoFailed(str)`, `Unsupported`, `OutOfMemory` (with `serialErrorMessage`).

| Area | API |
| --- | --- |
| **Enumeration & config** | `listPorts`, `SerialConfig`, `serialConfig(baudRate)`, `serialValidateConfig` |
| **Open & I/O** | `SerialPort` (`open` / `openWithConfig` / `isOpen` / `close` / `writeAll` / `writeStr` / `writeByte` / `readSome` / `readExact` / `readUntil` / `readLine`) |
| **Control & status** | `flushInput`, `flushOutput`, `bytesAvailable`, `setDtr`, `setRts`, `modemStatus` (`SerialModemStatus`) |
| **Encoding helpers** | `normalizeWinComPath`, `encodeWin32Dcb`, `encodeWin32Timeouts`, `encodeLinuxTermios2`, `encodeMacosTermios` |

> **Note**: Config validation and OS struct encoding run headlessly in `tests/zx-serial/`; live baud rates and modem lines require real hardware or virtual serial pairs.
