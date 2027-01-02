# `zx-ui` (`0.1.1`): Overview & API Guide

> **Package metadata**: Version `0.1.1` · Requires **`Zynx >= 0.7.0 <1.0.0`** · Layout: **multi-module `ZXA1` package** (12 modules, `exports = ["src/lib.zx"]`) · **Package deps: `zx-core 0.1.0`** · Implicit `std/` deps: `std/sys/ffi`, `std/math/math`, `std/core/mem`, `std/sys/os`, `std/core/result`

`zx-ui` is a pure-Zynx, zero-framework cross-platform UI library styled with a plain native Windows utility aesthetic: **`0px` sharp corners, `1px` raised/sunken/etched bevel borders, and `+1px` pressed button travel**. It provides both retained mode (`UiContext`) and immediate mode (`ImContext`) over one shared `DisplayList` command buffer and pure-Zynx `ARGB8888` software rasterizer.

> **Verification status (`Zynx-Packages V0.1.2`)**: **Windows x64** (with partial-blit `ySrc` and `ScrollView` clip fixes) and **macOS ARM64** (AppKit / CoreGraphics, multi-window, `NSMenu`, `NSTextInputClient`, `NSPasteboard`) have been verified on real hardware. **Linux** (x64 / ARM64 Wayland / X11, including `Xauthority` auth and `ppoll`) passes headless and mock-protocol tests, and still awaits a live desktop compositor run.

## 1. 12-Module `ZXA1` Architecture & Rendering Pipeline

`packages/zx-ui/manifest.zm` sets `exports = ["src/lib.zx"]` and depends on `zx-core 0.1.0`. All 12 modules under `src/` are bundled into one `ZXA1` archive:

| Layer | Modules | Responsibilities |
| --- | --- | --- |
| **Entry & shell** | `lib.zx` | `openNativeWindow`, RAII `UiApp`, `defaultLightTheme`/`defaultDarkTheme`/`makeWindowConfig` |
| **Core & font** | `core.zx`, `font.zx` | Color, geometry, theme tokens, events, `UiError`, UTF-8; built-in 5×7 ASCII glyph atlas |
| **Rendering** | `display_list.zx`, `raster.zx` | Reusable `DisplayList` command buffer; deterministic pure-Zynx `ARGB8888` `Surface` |
| **Dual-mode UI** | `layout.zx`, `widgets.zx`, `immediate.zx` | Flat-arena two-pass Flex layout; retained-mode `UiContext`; immediate-mode `ImContext` |
| **Platform** | `platform.zx`, `backend_win32.zx`, `backend_linux.zx`, `backend_macos.zx` | Window abstraction & event queue; Win32, Wayland+X11, and AppKit backends |

Both retained and immediate modes feed the exact same rendering pipeline:

```mermaid
flowchart LR
    UI["UiContext (Retained Mode)"] --> DL["DisplayList (Flat Cmd Buffer)"]
    IM["ImContext (Immediate Mode)"] --> DL
    DL --> SURF["ARGB8888 Surface (Software Rasterizer)"]
    SURF --> WIN["Win32 (user32/gdi32)"]
    SURF --> LIN["Linux (Wayland wl_shm / X11)"]
    SURF --> MAC["macOS (AppKit / CoreGraphics)"]
```

## 2. Two Import Paths

- **Path A (`zxpkg import`)**: Verifies SHA-256 and unpacks into `deps/zx-ui/` for reproducible project builds:

```text
zxpkg import zx-ui-0.1.1.zp --dir my_app --sha256 <64-hex-sha256>
```

- **Path B (`zynxc -L` direct in-memory `ZXA1` loading)**: Place `zx-ui.zp` in `libs/` and let `zynxc` resolve all 12 modules straight from the archive without unpacking:

```text
zynxc build --std-dir <std-path> -L libs main.zx -o app
```

Import the package at the top of your source file with `import "zx-ui" as zx_ui;`.

## 3. Retained Mode vs Immediate Mode

`UiApp` owns both `app.ui` (`UiContext`) and `app.im` (`ImContext`), letting you pick either mode or hot-toggle between them over one application state:

| Dimension | Retained Mode (`UiContext`) | Immediate Mode (`ImContext`) |
| --- | --- | --- |
| **UI structure** | Node tree in a flat arena, referenced by integer `NodeId` | No node tree; widgets are declared inline between `imBegin` and `imEnd` |
| **Layout** | Two-pass Flex layout (Measure + Arrange) with nested containers and `ScrollView` | Sequential cursor layout with `imBeginRow` / `imEndRow` helpers |
| **Widget identity** | Explicit integer `key` (e.g., `101`) | Label-derived `uiWidgetId(label)` |
| **Input & state** | `uiDispatchEvent` handles focus/capture and queues `UiAction` via `uiPollAction` | `imFeedEvent` feeds input; widget calls return `bool` on the triggering frame |
| **Redraw cost** | Clears `dirty` after rendering; idle frames skip rasterization | Rebuilds the `DisplayList` command buffer each frame |
| **Best fit** | Settings forms, multi-container desktop views, Tab focus rings, scroll views | Debug toolbars, compact parameter panels, live controls paired with a canvas |

## 4. API Overview by Layer

| Layer | Representative Symbols | Details |
| --- | --- | --- |
| **App shell & loop** | `makeWindowConfig`, `openNativeWindow`, `UiApp` (`isRunning` / `pumpEvents` / `renderRetainedAndPresent` / `renderImmediateAndPresent`), `themeLight` / `themeDark` | [Basics](basics.md) · [Advanced](advanced.md) |
| **Geometry, color & text** | `rectNew`/`Contains`/`Intersect`/`Inset`, `edgesAll`/`XY`/`Zero`, `rgb`/`rgba`/`colorHex`/`colorLerp`/`colorPackPremul`, `measureText`, `uiEncodeUtf8`/`uiDecodeUtf8`, `uiFormatLabelInt` (call `str_free`) | [Basics](basics.md) |
| **Layout & retained widgets** | `uiBeginTree`, `uiBeginPanel`/`Row`/`Column`/`Stack`/`ScrollView`, `uiEndContainer`, `uiLayout`, `uiLabel`/`Button`/`Checkbox`/`Slider`/`TextInput`/`ProgressBar`/`Divider`/`Spacer`/`Canvas` | [Basics](basics.md) |
| **Events, actions & focus** | `evPointerMove`/`Down`/`Up`/`Wheel`/`Leave`, `evKeyDown`/`Up`, `evTextInput`, `uiDispatchEvent`, `uiPollAction`, `ACTION_CLICK`/`TOGGLE`/`SLIDE`/`TEXT_CHANGE`/`SUBMIT` | [Basics](basics.md) |
| **Immediate-mode widgets** | `imContextNew`/`Free`, `imFeedEvent`, `imBegin`/`End`, `imBeginRow`/`EndRow`, `imHeading`/`Label`/`Separator`/`PanelBox`/`Button`/`Checkbox`/`SliderFloat`/`ProgressBar` | [Advanced](advanced.md) |
| **Drawing & raster buffer** | `dlFillRect`/`Grad`, `dlStrokeRect`, `dlBevelRect`, `dlEtchedDivider`, `dlFillCircle`, `dlDrawLine`, `dlDrawText`, `dlPushClip`/`PopClip`, `dlPushOpacity`/`PopOpacity`, `displayListHash`, `surfaceResize`/`GetPixel`/`Hash` | [Advanced](advanced.md) |

## 5. Reading Roadmap

Follow these two guides in order:

1. **[Basics Tutorial (Retained Mode)](basics.md)**: headless `UiApp` determinism check, color/geometry/UTF-8 helpers, two-pass Flex layout, retained-mode widgets and event dispatch, pitfalls, graded exercises, and cheat sheet.
2. **[Advanced Guide (Immediate Mode, Drawing & Backends)](advanced.md)**: custom `uiCanvas` drawing and clip stack, `ImContext` click simulation, dual-mode and theme hot toggling, native desktop event loop blueprint, platform backends and 5×7 font atlas deep dive, graded exercises, and cheat sheet.

Back to [Official Packages Overview](../index.md) · See [Offline `.zp` Packaging & Usage Guide](../guide.md).
