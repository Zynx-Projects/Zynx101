# `zx-ui` Advanced: Immediate Mode, Custom Canvas, Dual-Mode Toggle & Backends

> **Prerequisite**: Complete [`zx-ui` Basics (Retained Mode)](basics.md) first (see also [`zx-ui` Overview & API Guide](index.md)). All headless examples below use `// requires-pkg: zx-ui`; the live native window blueprint is marked `// compile-only` so CI never blocks on a GUI window.

This tutorial covers the advanced layers of `zx-ui`: custom `DisplayList` rendering inside `uiCanvas`, compact immediate-mode tool panels with `ImContext`, live dual-mode and theme switching over a shared `DemoState`, the native desktop event loop, and how the three platform backends and 5×7 font atlas work.

## 1. Step 1: Custom `uiCanvas` Drawing & Clipping Stack

`uiCanvas(ctx, w, h, drawFn, userData)` pushes the node rectangle onto the clip stack and passes `&ctx.dl` and `Rect r` to your callback. Inside, you can emit any `DisplayList` primitive:

- Fills & gradients: `dlFillRect`, `dlFillRectGrad`
- Borders & bevels: `dlStrokeRect`, `dlBevelRect`, `dlEtchedDivider`
- Vector & text: `dlDrawLine`, `dlFillCircle`, `dlDrawText`
- State stacks: `dlPushClip` / `dlPopClip`, `dlPushOpacity` / `dlPopOpacity`

The example below builds a Task-Manager-style sine-wave canvas and intentionally draws a red square outside the clip rectangle to prove clipping holds:

```zynx
// requires-pkg: zx-ui
import "std/io/console";
import "std/math/math";
import "zx-ui" as zx_ui;

struct WaveData {
    int phase;
    float level;
}

fn drawWaveCanvas(*DisplayList dl, Rect r, *u8 raw) => void {
    *WaveData wd = raw as *WaveData;
    dlFillRectGrad(dl, r, colorHex(0xFFFFFF, 255), colorHex(0xF3F6FA, 255));

    // Faint Task-Manager-style grid
    Color grid = colorHex(0xE6E6E6, 255);
    float gx = r.x + 24.0;
    while gx < r.x + r.w - 2.0 {
        dlFillRect(dl, rectNew(gx, r.y + 2.0, 1.0, maxFloat(r.h - 4.0, 0.0)), grid);
        gx = gx + 24.0;
    }

    // Clip inner waveform & test overflow safety
    dlPushClip(dl, rectInset(r, 2.0, 2.0, 2.0, 2.0));
    float midY = r.y + r.h * 0.5;
    float amp = (r.h * 0.34) * (wd.level / 100.0);
    float prevX = r.x + 6.0;
    float prevY = midY + sin((prevX - r.x) * 0.06 + (wd.phase as float) * 0.5) * amp;
    float x = prevX + 6.0;
    while x < r.x + r.w - 6.0 {
        float y = midY + sin((x - r.x) * 0.06 + (wd.phase as float) * 0.5) * amp;
        dlDrawLine(dl, prevX, prevY, x, y, colorHex(0x0078D4, 255), 1.5);
        prevX = x;
        prevY = y;
        x = x + 6.0;
    }
    dlFillCircle(dl, prevX, prevY, 3.0, colorHex(0x005499, 255));
    // Intentionally draw outside clip bounds to prove clipping holds
    dlFillRect(dl, rectNew(r.x + r.w + 20.0, r.y, 16.0, 16.0), rgb(255, 0, 0));
    dlPopClip(dl);

    // Sunken bevel border + caption
    dlBevelRect(dl, r, colorHex(0x7A7A7A, 255), colorHex(0xFFFFFF, 255), 1.0);
    dlStrokeRect(dl, rectInset(r, 1.0, 1.0, 1.0, 1.0), colorHex(0xADADAD, 255), 1.0);
    dlDrawText(dl, r.x + 6.0, r.y + 6.0, "CPU 75%", 12.0, colorHex(0x1A1A1A, 255));
}

fn main() => int {
    WindowConfig cfg = zx_ui::makeWindowConfig("Canvas Demo", 320, 160);
    UiApp app = UiApp(cfg, false, true);
    WaveData wd = WaveData { phase: 2, level: 75.0 };

    uiBeginTree(&app.ui);
    uiNodeSetPadding(&app.ui, 0, edgesAll(12.0));
    int cid = uiCanvas(&app.ui, 240.0, 110.0, drawWaveCanvas, (&wd) as *u8);
    app.renderRetainedAndPresent();

    Rect cr = app.ui.tree.nodes[cid].bounds;
    int topBevelR = ((surfaceGetPixel(&app.surface, (cr.x as int) + 10, cr.y as int) as int) >> 16) & 255;
    int botBevelR = ((surfaceGetPixel(&app.surface, (cr.x as int) + 10, (cr.y + cr.h) as int - 1) as int) >> 16) & 255;
    u32 outsidePx = surfaceGetPixel(&app.surface, (cr.x + cr.w) as int + 24, (cr.y as int) + 8);
    u32 bgPx = colorPackPremul(app.ui.theme.bg);

    printf("canvas=({}, {}, {}, {})\n", cr.x as int, cr.y as int, cr.w as int, cr.h as int);
    printf("bevel topR={} botR={}\n", topBevelR, botBevelR);
    printf("overflowClipped={}\n", outsidePx == bgPx);
    printf("surfaceHash={}\n", surfaceHash(&app.surface));
    return 0;
}
```

Expected output:

```text
canvas=(12, 12, 240, 110)
bevel topR=122 botR=255
overflowClipped=true
surfaceHash=-8685899441855464423
```

`topR=122` (`0x7A`) and `botR=255` (`0xFF`) confirm the sunken bevel orientation, and `overflowClipped=true` confirms the out-of-bounds rectangle was clipped away.

## 2. Step 2: Immediate Mode `ImContext` & Click Simulation

Immediate mode skips retaining a node tree: each frame emits controls between `imBegin` and `imEnd`, and `imButton`, `imCheckbox`, and `imSliderFloat` return `true` on the frame an interaction fires. Controls derive stable IDs via `uiWidgetId(label)` tracked in `hotId`, `activeId`, and `focusedId`.

A button fires only when pressed and released over the same rect, so feeding `evPointerDown` alone returns `false`:

```zynx
// requires-pkg: zx-ui
import "std/io/console";
import "zx-ui" as zx_ui;

fn drawFrame(*ImContext im, *bool opt, *float vol) => bool {
    imBegin(im, 14.0, 14.0, 260.0);
    imPanelBox(im, rectNew(8.0, 8.0, 280.0, 176.0), false);
    imHeading(im, "Immediate Panel");
    imLabel(im, "Compact tool controls");
    imSeparator(im);
    imBeginRow(im);
    bool clicked = imButton(im, "Run", true);
    imCheckbox(im, "Opt", opt);
    imEndRow(im);
    imSliderFloat(im, "Vol", vol, 0.0, 1.0, 200.0);
    imProgressBar(im, *vol, 0.0, 1.0, 200.0);
    imEnd(im);
    return clicked;
}

fn main() => int {
    ImContext im = imContextNew(300.0, 200.0, themeLight());
    defer imContextFree(&im);
    Surface surf = surfaceNew(300, 200);
    defer surfaceFree(&surf);

    bool opt = false;
    float vol = 0.25;

    // Frame 1: emit widgets and discover "Run" button inner rect (first CMD_FILL_RECT_GRAD)
    drawFrame(&im, &opt, &vol);
    Rect runRect = rectNew(0.0, 0.0, 0.0, 0.0);
    int i = 0;
    while i < im.dl.cmdLen {
        if im.dl.cmds[i].kind == CMD_FILL_RECT_GRAD {
            runRect = im.dl.cmds[i].rect;
            break;
        }
        i += 1;
    }

    // Frame 2: press down (click must NOT fire yet)
    imFeedEvent(&im, evPointerDown(runRect.x + 8.0, runRect.y + 8.0, BTN_LEFT));
    bool cDown = drawFrame(&im, &opt, &vol);

    // Frame 3: release inside button (click fires)
    imFeedEvent(&im, evPointerUp(runRect.x + 8.0, runRect.y + 8.0, BTN_LEFT));
    bool cUp = drawFrame(&im, &opt, &vol);

    rasterizeDisplayList(&surf, &im.dl, 1.0);
    printf("runRect=({}, {}, {}, {})\n", runRect.x as int, runRect.y as int, runRect.w as int, runRect.h as int);
    printf("clickedOnDown={} clickedOnUp={}\n", cDown, cUp);
    printf("cmds={} surfaceHash={}\n", im.dl.cmdLen, surfaceHash(&surf));
    return 0;
}
```

Expected output:

```text
runRect=(15, 82, 62, 31)
clickedOnDown=false clickedOnUp=true
cmds=29 surfaceHash=7244742583940347442
```

## 3. Step 3: Dual-Mode Hot Toggle & Theme Switching Over One `DemoState`

Because `UiApp` owns both `app.ui` and `app.im`, a single `DemoState` struct can drive both retained and immediate views while hot-swapping `themeLight()` and `themeDark()`:

```zynx
// requires-pkg: zx-ui
import "std/io/console";
import "std/core/mem";
import "zx-ui" as zx_ui;

struct DemoState {
    int count;
    bool darkTheme;
    bool useImmediate;
    float progress;
}

fn renderRetained(*UiApp app, *DemoState st) => void {
    app.ui.theme = if st.darkTheme { themeDark() } else { themeLight() };
    uiBeginTree(&app.ui);
    uiNodeSetPadding(&app.ui, 0, edgesAll(12.0));
    app.ui.tree.nodes[0].style.gap = 8.0;
    uiLabel(&app.ui, "Mode: Retained", app.ui.theme.fontSizeLg, app.ui.theme.text);
    str lbl = uiFormatLabelInt("Count: ", st.count);
    uiLabel(&app.ui, lbl, app.ui.theme.fontSizeMd, app.ui.theme.textMuted);
    str_free(lbl);
    uiButton(&app.ui, 101, "Increment", true);
    uiProgressBar(&app.ui, st.progress, 0.0, 100.0, 200.0);
    app.ui.dirty = true;
    app.renderRetainedAndPresent();
}

fn renderImmediate(*UiApp app, *DemoState st) => void {
    app.im.theme = if st.darkTheme { themeDark() } else { themeLight() };
    imBegin(&app.im, 12.0, 12.0, app.im.width - 24.0);
    imHeading(&app.im, "Mode: Immediate");
    str lbl = uiFormatLabelInt("Count: ", st.count);
    imLabel(&app.im, lbl);
    str_free(lbl);
    if imButton(&app.im, "Increment", true) { st.count += 1; }
    imProgressBar(&app.im, st.progress, 0.0, 100.0, 200.0);
    imEnd(&app.im);
    app.renderImmediateAndPresent();
}

fn main() => int {
    WindowConfig cfg = zx_ui::makeWindowConfig("Dual Mode", 320, 180);
    UiApp app = UiApp(cfg, false, true);
    DemoState st = DemoState { count: 3, darkTheme: false, useImmediate: false, progress: 65.0 };

    renderRetained(&app, &st);
    u64 hRetLight = surfaceHash(&app.surface);

    st.darkTheme = true;
    renderRetained(&app, &st);
    u64 hRetDark = surfaceHash(&app.surface);

    st.useImmediate = true;
    st.darkTheme = false;
    renderImmediate(&app, &st);
    u64 hImLight = surfaceHash(&app.surface);

    printf("retLight!=retDark: {}\n", hRetLight != hRetDark);
    printf("retLight!=imLight: {}\n", hRetLight != hImLight);
    printf("hRetLight={}\n", hRetLight);
    printf("hRetDark={}\n", hRetDark);
    printf("hImLight={}\n", hImLight);
    return 0;
}
```

Expected output:

```text
retLight!=retDark: true
retLight!=imLight: true
hRetLight=-8596119213741322890
hRetDark=-4955355812433574050
hImLight=8443361641520751018
```

## 4. Step 4: Native Desktop Event Loop Blueprint

Flipping the third argument of `UiApp` to `false` opens a real native OS window. This block is marked `// compile-only` so build checks verify it without opening a blocking GUI window in CI:

```zynx
// requires-pkg: zx-ui
// compile-only
import "std/io/console";
import "zx-ui" as zx_ui;

fn main() => int {
    WindowConfig cfg = zx_ui::makeWindowConfig("Zynx Native Window", 640, 420);
    // headless = false opens a native Win32 / Wayland+X11 / AppKit window
    UiApp app = UiApp(cfg, false, false);
    int clicks = 0;

    uiBeginTree(&app.ui);
    uiNodeSetPadding(&app.ui, 0, edgesAll(12.0));
    uiLabel(&app.ui, "Native Event Loop", app.ui.theme.fontSizeLg, app.ui.theme.text);
    uiButton(&app.ui, 101, "Click Me", true);
    app.renderRetainedAndPresent();

    while app.isRunning() {
        app.pumpEvents(16);
        while true {
            bool has = false;
            UiAction act = UiAction { kind: 0, key: 0, boolVal: false, floatVal: 0.0 };
            has, act = uiPollAction(&app.ui);
            if !has { break; }
            if act.kind == ACTION_CLICK && act.key == 101 {
                clicks += 1;
                app.ui.dirty = true;
            }
        }
        app.renderRetainedAndPresent();
    }
    printf("closed after {} clicks\n", clicks);
    return 0;
}
```

## 5. Step 5: Deep Dive into the Three Platform Backends & 5×7 Font Atlas

| Backend File | Mechanism | Key Details & Verification Status |
| --- | --- | --- |
| `backend_win32.zx` | Loads `user32.dll`, `gdi32.dll`, `kernel32.dll` (and optional `imm32.dll`) via `std/sys/ffi` | `@export("c")` trampoline for `zxUiWin32WndProc`; `ffi_call_abi` drives 12-arg `CreateWindowExW` and `SetDIBitsToDevice` (top-down 32bpp DIB via negative height); enables `PER_MONITOR_AWARE_V2` DPI; **desktop popup verified** |
| `backend_linux.zx` | Pure-Zynx static ELF64 (`linux_syscall6`, zero `dlopen`, zero C libs) | Direct `AF_UNIX` socket; tries **Wayland `wl_shm`** first (`memfd_create` 319 + `ftruncate` + `mmap` + `sendmsg`/`SCM_RIGHTS`), falls back to **X11** wire protocol (`CreateWindow` / `CreateGC` / `MapWindow` / `PutImage` `ZPixmap`); cross-compiled & binfmt verified, **awaiting live hardware test** |
| `backend_macos.zx` | Loads `libobjc.A.dylib`, `AppKit`, and `CoreGraphics` via `std/sys/ffi` | `objc_msgSend` creates `NSApplication`/`NSWindow`; `ffi_call_abi` with explicit `kinds` array passes `NSRect` (4×`f64` HFA) in `D0..D3`, and `ffi_call_abi_f64` reads `backingScaleFactor`; cross-compiled & binfmt verified, **awaiting live hardware test** |

For typography, `font.zx` embeds a monochrome **5×7 ASCII glyph atlas** (`GLYPH_W = 5`, `GLYPH_H = 7`, covering `0x20..0x7E`) with zero external font files or OS font libraries, replacing unknown codepoints with a hollow box. That guarantees identical metrics and pixel hashes on every OS, while `FontProvider` (`sampleCoverage` callback) leaves an extension hook for future TTF/OS font providers.

## 6. Visual & Safety Pitfalls

- **Clip & opacity stack caps**: `raster.zx` defines `MAX_CLIP_STACK = 32` and `MAX_OPACITY_STACK = 16` (depth starts at `1`). Pushes beyond the cap are silently ignored rather than overflowing; always balance push/pop pairs.
- **`surfaceResize(&s, 0, 0)` safety**: resizing to `0×0` frees the pixel buffer and sets dimensions and `stride` to `0`; `rasterizeDisplayList` safely returns early when `s.pixels == null`.
- **`dlBevelRect` edge ordering**: raised controls pass `(bevelLight, bevelDark)`; sunken wells (inputs, progress tracks, canvas wells) swap to `(bevelDark, bevelLight)`.
- **`colorPackPremul` premultiplied format**: `Surface` stores premultiplied `0xAARRGGBB`, natively matching Win32 32bpp DIBs, Wayland `WL_SHM_FORMAT_ARGB8888`, X11 `ZPixmap`, and macOS `kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little`.
- **Dynamic label leaks**: always pair `uiFormatLabelInt` with `str_free` in both retained and immediate modes.

## 7. Graded Exercises

1. **Starter**: Extend Step 1's `drawWaveCanvas` with a second cyan curve shifted by phase `1.5`, and confirm `overflowClipped` stays `true`.
2. **Intermediate**: In Step 2, compute the hit point for the `"Opt"` checkbox, feed pointer down and up, and assert `opt` flips from `false` to `true`.
3. **Challenge**: Add a `bool showBar` field to `DemoState` in Step 3 that toggles `ProgressBar` visibility in both modes, and confirm the pixel hash changes when `showBar` flips.

<details>
<summary>Hints</summary>

- **Exercise 1**: Run a second `while` loop inside the same `dlPushClip` / `dlPopClip` pair using `sin(...) + 1.5` and `colorHex(0x1084DD, 255)`.
- **Exercise 2**: `imCheckbox` sits to the right of `imButton` on the same row (`runRect.x + runRect.w + 1.0 + im.spacing + 6.0`); releasing toggles `*state`.
- **Exercise 3**: Wrap `uiProgressBar` in `renderRetained` and `imProgressBar` in `renderImmediate` with `if st.showBar { ... }`.

</details>

## 8. Immediate-Mode & `DisplayList` Cheat Sheet

| Category | Key APIs |
| --- | --- |
| **Immediate context** | `imContextNew`, `imContextFree`, `imFeedEvent`, `imBegin`, `imEnd`, `imBeginRow`, `imEndRow` |
| **Immediate widgets** | `imHeading`, `imLabel`, `imSeparator`, `imPanelBox`, `imButton`, `imCheckbox`, `imSliderFloat`, `imProgressBar` |
| **Draw primitives** | `dlClear`, `dlFillRect`, `dlFillRectGrad`, `dlStrokeRect`, `dlBevelRect`, `dlEtchedDivider`, `dlFillRoundRect`, `dlStrokeRoundRect`, `dlShadowRoundRect`, `dlFillCircle`, `dlDrawLine`, `dlDrawText`, `dlDrawImage` |
| **Stacks & hashes** | `dlPushClip`/`dlPopClip`, `dlPushOpacity`/`dlPopOpacity`, `displayListReset`/`Hash`, `surfaceResize`/`GetPixel`/`Hash` |

Next, explore the minimal package walkthrough in [zx-example (`0.1.0`)](../zx-example/index.md) or the [Offline `.zp` Packaging & Usage Guide](../guide.md), or return to [`zx-ui` Overview](index.md) and [Official Packages Overview](../index.md).
