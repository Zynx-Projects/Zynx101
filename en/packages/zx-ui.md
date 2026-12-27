# `zx-ui` (`0.1.0`)

> **Package metadata**: Version `0.1.0` · Requires **`Zynx >= 0.6.0` (stable)** · Layout: **multi-module `ZXA1` package** (`exports = ["src/lib.zx"]`) · Implicit `std/` deps: `std/ffi`, `std/math`, `std/mem`, `std/os`, `std/result`

Pure-Zynx, zero-framework cross-platform general-purpose UI library styled with a crisp classic native utility look: **`0px` sharp corners, `1px` raised/sunken/etched bevel borders, and `+1px` pressed button travel**.

> **Verification status (`0.1.0`)**: **Windows x64** desktop popup and interaction have been verified live. **Linux x64** and **macOS ARM64** backends are cross-compiled and binary-format verified on every build, and are **awaiting live desktop hardware testing**.

## 1. Multi-Module `ZXA1` Layout

`packages/zx-ui/manifest.zm` declares the entry point:

```toml
name = "zx-ui"
version = "0.1.0"
kind = "lib"
exports = ["src/lib.zx"]

[dependencies]
```

Twelve modules live under `src/` inside a single `ZXA1` v1 archive (`zynxc -L` resolves relative imports straight from memory; `zxpkg import` unpacks to `deps/zx-ui/`):

- **Entry & shell**: `lib.zx` (`openNativeWindow`, `UiApp`, `defaultDarkTheme`/`defaultLightTheme`/`makeWindowConfig`)
- **Core & font**: `core.zx` (color, geometry, themes, events, `UiError`, UTF-8 helpers), `font.zx` (built-in **5×7 ASCII bitmap font atlas**, `GLYPH_W = 5`, `GLYPH_H = 7`)
- **Rendering pipeline**: `display_list.zx` (`DisplayList` command buffer), `raster.zx` (deterministic pure-Zynx **`ARGB8888` software rasterizer**, `Surface`)
- **Dual-mode UI**: `layout.zx` (flat arena `NodeId` and two-pass Flex layout), `widgets.zx` (retained-mode `UiContext`), `immediate.zx` (immediate-mode `ImContext`)
- **Platform & backends**: `platform.zx`, `backend_win32.zx`, `backend_linux.zx`, `backend_macos.zx`

## 2. Dual-Mode Architecture: Retained + Immediate

Both APIs emit into the exact same **`DisplayList`**, `ARGB8888` software rasterizer, and event queue:

| Aspect | Retained Mode (`UiContext`) | Immediate Mode (`ImContext`) |
| --- | --- | --- |
| **Best for** | Declarative widget trees, forms, and toolbars | ImGui-style per-frame debug overlays and utility panels |
| **Core engine** | Flat arena `NodeId`, two-pass Flex layout, hit-testing, Tab focus ring, pointer capture (slider drags stay locked past bounds), dirty-flag idle sleep | `imBegin` / `imEnd`, `imBeginRow` / `imEndRow`, `imHeading`, `imLabel`, `imSeparator`, `imButton`, `imCheckbox`, `imSliderFloat`, `imProgressBar`, `imPanelBox` |
| **Widgets** | `uiBeginPanel`/`Row`/`Column`/`Stack`/`ScrollView`, `uiLabel`, `uiButton`, `uiCheckbox`, `uiSlider`, `uiTextInput`, `uiProgressBar`, `uiDivider`, `uiSpacer`, `uiCanvas` | Compact tool widgets; `imButton` returns `bool` directly |
| **Rendering** | `uiRenderToDisplayList(&ctx)` → `rasterizeDisplayList(&surface, &ctx.dl, ctx.scale)` | `rasterizeDisplayList(&surface, &im.dl, im.scale)` |

The high-level RAII shell **`UiApp(cfg, darkTheme, headless)`** owns `*PlatformWindow`, `Surface`, `UiContext`, and `ImContext`:

- `isRunning()`: `true` while open and close was not requested;
- `syncSurface()`: resizes `Surface` to match logical size and DPI `scale`;
- `pumpEvents(timeoutMs)`: waits for OS events and dispatches them to both `ui` and `im`;
- `renderRetainedAndPresent()` / `renderImmediateAndPresent()`: rasterizes and presents to the native window (or headless `Surface`).

## 3. Native Platform Backends

| Platform | Backend Mechanism | Status |
| --- | --- | --- |
| **Windows x64** | Win32 (`user32.dll` / `gdi32.dll` / `kernel32.dll`) via `std/ffi` + `ffi_call_abi` (12-arg APIs) + **`@export("c")` WndProc callback** | **Desktop popup verified** |
| **Linux x64** | Static ELF64 pure Zynx (`linux_syscall6`, zero `dlopen`, zero C libs) speaking `AF_UNIX` **Wayland `wl_shm`** (`memfd_create`) with **X11** wire-protocol fallback (`PutImage` `ZPixmap`) | Cross-compiled & verified; **awaiting live hardware test** |
| **macOS ARM64** | AppKit / CoreGraphics (`objc_msgSend` via `ffi_call_abi` / `ffi_call_abi_f64` for 4×`f64` `NSRect` HFAs in `D0..D3` and `backingScaleFactor`) | Cross-compiled & verified; **awaiting live hardware test** |

## 4. Importing and Headless Dual-Mode Example

```text
zxpkg import zx-ui-0.1.0.zp --dir my_app --sha256 <64-hex-sha256>
```

Or place a renamed `zx-ui.zp` in `libs/` and compile with `zynxc build -L libs`:

```zynx
// no-compile: requires official multi-module package zx-ui (0.1.0)
import "std/console";
import "zx-ui" as zx_ui;

fn main() => int {
    // headless = true suits CI / automated tests; switch to false for a live OS window
    WindowConfig cfg = zx_ui::makeWindowConfig("zx-ui Demo", 360, 220);
    UiApp app = UiApp(cfg, false, true);

    // Retained-mode frame
    uiBeginTree(&app.ui);
    uiNodeSetPadding(&app.ui, 0, edgesAll(12.0));
    uiLabel(&app.ui, "Retained Mode", app.ui.theme.fontSizeLg, app.ui.theme.text);
    uiButton(&app.ui, 101, "Apply", true);
    uiProgressBar(&app.ui, 60.0, 0.0, 100.0, 180.0);
    app.renderRetainedAndPresent();
    u64 retainedHash = surfaceHash(&app.surface);

    // Immediate-mode frame
    bool enabled = true;
    float vol = 0.5;
    imBegin(&app.im, 12.0, 12.0, 240.0);
    imHeading(&app.im, "Immediate Mode");
    imButton(&app.im, "Run", true);
    imCheckbox(&app.im, "Enable", &enabled);
    imSliderFloat(&app.im, "Volume", &vol, 0.0, 1.0, 180.0);
    imEnd(&app.im);
    app.renderImmediateAndPresent();

    printf("retainedHash={} size={}x{}\n", retainedHash, app.surface.width, app.surface.height);
    return 0;
}
```
