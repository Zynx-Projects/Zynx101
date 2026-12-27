# `zx-ui` (`0.1.0`): Basics & Retained Mode

> **Package metadata**: Version `0.1.0` · Requires **`Zynx >= 0.6.0` (stable)** · Layout: **multi-module `ZXA1` package** (12 modules, `exports = ["src/lib.zx"]`) · Implicit `std/` deps: `std/ffi`, `std/math`, `std/mem`, `std/os`, `std/result`

`zx-ui` is a pure-Zynx, zero-framework cross-platform UI library styled with a plain native Windows utility aesthetic: **`0px` sharp corners, `1px` raised/sunken/etched bevel borders, and `+1px` pressed button travel**. This guide walks through headless window verification, color and geometry helpers, two-pass Flex layout, and retained-mode (`UiContext`) widgets and events.

> **Verification status (`0.1.0`)**: **Windows x64** desktop popup and interaction have been verified live. **Linux x64** (Wayland / X11) and **macOS ARM64** (AppKit / CoreGraphics) backends pass cross-compilation and binary-format (binfmt) checks on build, and are **awaiting live desktop hardware testing**.

## 1. 12-Module `ZXA1` Architecture & Rendering Pipeline

`packages/zx-ui/manifest.zm` sets `exports = ["src/lib.zx"]` with zero external package dependencies. All 12 modules under `src/` are bundled into one `ZXA1` archive:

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
zxpkg import zx-ui-0.1.0.zp --dir my_app --sha256 <64-hex-sha256>
```

- **Path B (`zynxc -L` direct in-memory `ZXA1` loading)**: Place `zx-ui.zp` in `libs/` and let `zynxc` resolve all 12 modules straight from the archive without unpacking:

```text
zynxc build --std-dir <std-path> -L libs main.zx -o app
```

Import the package at the top of your source file with `import "zx-ui" as zx_ui;`.

## 3. Step 1: First Headless `UiApp` & Determinism Check

`UiApp(cfg, darkTheme, headless)` owns the window, `Surface`, `UiContext`, and `ImContext`. Passing `headless = true` skips OS window creation so UI tests run cleanly in CI. Rendering two identical frames must produce matching `surfaceHash` and `displayListHash` values:

```zynx
// requires-pkg: zx-ui
import "std/console";
import "zx-ui" as zx_ui;

fn main() => int {
    WindowConfig cfg = zx_ui::makeWindowConfig("Hello zx-ui", 320, 180);
    UiApp app = UiApp(cfg, false, true);

    uiBeginTree(&app.ui);
    uiNodeSetPadding(&app.ui, 0, edgesAll(12.0));
    app.ui.tree.nodes[0].style.gap = 8.0;
    uiLabel(&app.ui, "Hello, zx-ui!", app.ui.theme.fontSizeLg, app.ui.theme.text);
    uiButton(&app.ui, 101, "Apply", true);
    uiProgressBar(&app.ui, 60.0, 0.0, 100.0, 180.0);

    // Frame 1
    app.renderRetainedAndPresent();
    u64 h1 = surfaceHash(&app.surface);
    u64 dl1 = displayListHash(&app.ui.dl);
    int cmds = app.ui.dl.cmdLen;
    bool dirtyAfter = app.ui.dirty;

    // Frame 2: re-render identically to verify determinism
    app.ui.dirty = true;
    app.renderRetainedAndPresent();
    u64 h2 = surfaceHash(&app.surface);
    u64 dl2 = displayListHash(&app.ui.dl);
    bool bgMatch = surfaceGetPixel(&app.surface, 2, 2) == colorPackPremul(app.ui.theme.bg);

    printf("size={}x{} cmds={}\n", app.surface.width, app.surface.height, cmds);
    printf("dirtyAfter={} bgMatch={}\n", dirtyAfter, bgMatch);
    printf("deterministic={} dlMatch={}\n", h1 == h2, dl1 == dl2);
    printf("surfaceHash={}\n", h1);
    return 0;
}
```

Expected output:

```text
size=320x180 cmds=10
dirtyAfter=false bgMatch=true
deterministic=true dlMatch=true
surfaceHash=4880905189214337584
```

`renderRetainedAndPresent()` clears `app.ui.dirty` to `false` once finished; subsequent calls skip rasterization while nothing has changed.

## 4. Step 2: Color, Geometry, Text Metrics & UTF-8

`core.zx` and `font.zx` expose backend-independent utilities:

- `Rect` stores `(x, y, w, h)` with half-open hit-testing (`x <= px < x + w`).
- `colorPackPremul` packs straight-alpha `Color` into premultiplied little-endian `0xAARRGGBB`.
- `colorLerp(a, b, t)` linearly interpolates all four channels across `[0.0, 1.0]`.
- `measureText` uses the built-in 5×7 atlas (at `14.0` px, scale is `2.0`, cell width is `12px`, line height is `ceil(14 * 1.35) = 19px`).
- `uiEncodeUtf8` / `uiDecodeUtf8` convert between Unicode scalar values and UTF-8 byte sequences.

```zynx
// requires-pkg: zx-ui
import "std/console";
import "std/mem";
import "zx-ui" as zx_ui;

fn main() => int {
    Rect a = rectNew(10.0, 10.0, 100.0, 50.0);
    Rect b = rectNew(50.0, 30.0, 100.0, 50.0);
    Rect inter = rectIntersect(a, b);
    bool hitIn = rectContains(a, 10.0, 10.0);
    bool hitEdge = rectContains(a, 110.0, 10.0);

    Color semi = rgba(200, 100, 50, 128);
    u32 packed = colorPackPremul(semi);
    int pa = ((packed as int) >> 24) & 255;
    int pr = ((packed as int) >> 16) & 255;
    int pg = ((packed as int) >> 8) & 255;
    int pb = (packed as int) & 255;

    Color mid = colorLerp(rgb(0, 0, 0), rgb(200, 100, 50), 0.5);
    TextMeasure tm = measureText("AB\nCDEF", 14.0);

    *u8 ubuf = alloc(8);
    int n = uiEncodeUtf8(0x4E2D, ubuf); // '中'
    int cp = 0;
    int nxt = 0;
    cp, nxt = uiDecodeUtf8(str_from_parts(ubuf, n), 0);
    free(ubuf);

    printf("inter=({}, {}, {}, {})\n", inter.x as int, inter.y as int, inter.w as int, inter.h as int);
    printf("contains in={} edge={}\n", hitIn, hitEdge);
    printf("premul argb=({}, {}, {}, {})\n", pa, pr, pg, pb);
    printf("lerp rgb=({}, {}, {})\n", mid.r as int, mid.g as int, mid.b as int);
    printf("measure lines={} w={} h={}\n", tm.lines, tm.width as int, tm.height as int);
    printf("utf8 bytes={} cp={} match={} next={}\n", n, cp, cp == 0x4E2D, nxt);
    return 0;
}
```

Expected output:

```text
inter=(50, 30, 60, 30)
contains in=true edge=false
premul argb=(128, 100, 50, 25)
lerp rgb=(100, 50, 25)
measure lines=2 w=48 h=38
utf8 bytes=3 cp=20013 match=true next=3
```

## 5. Step 3: Two-Pass Flex Layout & Exact Coordinates

`layout.zx` stores nodes in a flat arena indexed by integer `NodeId`, avoiding recursive heap objects and `E0248` move-only copy pitfalls. `uiLayout(&ctx)` runs two passes:

1. **Measure (bottom-up)**: computes intrinsic sizes (`SIZE_WRAP` / `SIZE_FIXED`).
2. **Arrange (top-down)**: subtracts parent `padding`, `gap`, and fixed siblings, then distributes remaining space across `SIZE_FLEX` / `SIZE_FILL` children by `flexWeight`.

Below, root width `320` minus `edgesAll(10.0)` leaves `300`. Two `gap = 10.0` spacers consume `20` and fixed `left` takes `80`, leaving `200` split `1 : 2` as `66.67` and `133.33` (truncated by `as int` to `66` and `133`; `right.x` is `100 + 66.67 + 10 = 176.67`, truncated to `176`):

```zynx
// requires-pkg: zx-ui
import "std/console";
import "zx-ui" as zx_ui;

fn main() => int {
    UiContext ctx = uiContextNew(320.0, 200.0, themeLight());
    defer uiContextFree(&ctx);

    uiBeginTree(&ctx);
    uiNodeSetPadding(&ctx, 0, edgesAll(10.0));
    ctx.tree.nodes[0].style.gap = 0.0;

    int row = uiBeginRow(&ctx, 10.0, ALIGN_START, ALIGN_STRETCH);
    uiNodeSetFixedSize(&ctx, row, -1.0, 40.0);

    int left = uiBeginPanel(&ctx, 0.0, 0.0, rgba(0, 0, 0, 0), rgba(0, 0, 0, 0), 0.0, false);
    uiEndContainer(&ctx);
    uiNodeSetFixedSize(&ctx, left, 80.0, 40.0);

    int mid = uiSpacer(&ctx, 0.0, 0.0, true);
    uiNodeSetFlex(&ctx, mid, 1.0);

    int right = uiSpacer(&ctx, 0.0, 0.0, true);
    uiNodeSetFlex(&ctx, right, 2.0);
    uiEndContainer(&ctx);

    uiLayout(&ctx);

    Rect lr = ctx.tree.nodes[left].bounds;
    Rect mr = ctx.tree.nodes[mid].bounds;
    Rect rr = ctx.tree.nodes[right].bounds;
    printf("left  x={} y={} w={} h={}\n", lr.x as int, lr.y as int, lr.w as int, lr.h as int);
    printf("mid   x={} y={} w={} h={}\n", mr.x as int, mr.y as int, mr.w as int, mr.h as int);
    printf("right x={} y={} w={} h={}\n", rr.x as int, rr.y as int, rr.w as int, rr.h as int);
    return 0;
}
```

Expected output:

```text
left  x=10 y=10 w=80 h=40
mid   x=100 y=10 w=66 h=40
right x=176 y=10 w=133 h=40
```

## 6. Step 4: Retained-Mode Widgets, Event Dispatch & Focus

Retained mode ships `uiLabel`, `uiButton`, `uiCheckbox`, `uiSlider`, `uiTextInput`, `uiProgressBar`, `uiDivider`, `uiSpacer`, and containers `uiBeginPanel` / `uiBeginRow` / `uiBeginColumn` / `uiBeginStack` / `uiBeginScrollView`.

Normalized `UiEvent` values flow through `uiDispatchEvent` and queue `UiAction` entries consumed by `uiPollAction`:

- **Click & toggle**: pressing and releasing inside the same widget emits `ACTION_CLICK` (button) or `ACTION_TOGGLE` (checkbox).
- **Pointer capture**: pressing a slider locks `activeKey`; dragging `50px` past the right edge keeps emitting `ACTION_SLIDE` clamped to `maxVal`.
- **Text & wheel**: `evTextInput` inserts UTF-8 codepoints, `KEY_BACKSPACE` deletes whole UTF-8 characters, and `evPointerWheel` adjusts `scrollY` by `-dy * 36.0`.
- **Tab focus traversal**: `KEY_TAB` cycles `focusedKey` across focusable widgets (`MOD_SHIFT` reverses).

```zynx
// requires-pkg: zx-ui
import "std/console";
import "std/mem";
import "zx-ui" as zx_ui;

fn main() => int {
    WindowConfig cfg = zx_ui::makeWindowConfig("Retained Demo", 320, 240);
    UiApp app = UiApp(cfg, false, true);

    uiBeginTree(&app.ui);
    uiNodeSetPadding(&app.ui, 0, edgesAll(12.0));
    app.ui.tree.nodes[0].style.gap = 8.0;

    uiLabel(&app.ui, "Settings", app.ui.theme.fontSizeLg, app.ui.theme.text);
    uiBeginRow(&app.ui, 8.0, ALIGN_START, ALIGN_CENTER);
    int btnId = uiButton(&app.ui, 101, "Inc", true);
    int chkId = uiCheckbox(&app.ui, 102, "Enable", false);
    uiEndContainer(&app.ui);

    int sldId = uiSlider(&app.ui, 103, 20.0, 0.0, 100.0, 200.0);
    int inpId = uiTextInput(&app.ui, 104, "Type...", 200.0);
    uiProgressBar(&app.ui, 50.0, 0.0, 100.0, 200.0);
    uiDivider(&app.ui);

    int scrId = uiBeginScrollView(&app.ui, 105, 52.0, 4.0);
    int i = 1;
    while i <= 8 {
        str rowText = uiFormatLabelInt("Row ", i);
        uiLabel(&app.ui, rowText, app.ui.theme.fontSizeSm, app.ui.theme.textMuted);
        str_free(rowText);
        i += 1;
    }
    uiEndContainer(&app.ui);
    uiSpacer(&app.ui, 0.0, 4.0, false);

    uiLayout(&app.ui);
    app.renderRetainedAndPresent();
    bool idleAfterRender = !app.ui.dirty;

    Rect btnR = app.ui.tree.nodes[btnId].bounds;
    Rect chkR = app.ui.tree.nodes[chkId].bounds;
    Rect sldR = app.ui.tree.nodes[sldId].bounds;
    Rect inpR = app.ui.tree.nodes[inpId].bounds;
    Rect scrR = app.ui.tree.nodes[scrId].bounds;

    // 1. Click button
    uiDispatchEvent(&app.ui, evPointerMove(btnR.x + 8.0, btnR.y + 8.0));
    uiDispatchEvent(&app.ui, evPointerDown(btnR.x + 8.0, btnR.y + 8.0, BTN_LEFT));
    uiDispatchEvent(&app.ui, evPointerUp(btnR.x + 8.0, btnR.y + 8.0, BTN_LEFT));

    // 2. Toggle checkbox
    uiDispatchEvent(&app.ui, evPointerDown(chkR.x + 8.0, chkR.y + 8.0, BTN_LEFT));
    uiDispatchEvent(&app.ui, evPointerUp(chkR.x + 8.0, chkR.y + 8.0, BTN_LEFT));

    // 3. Drag slider past right edge (pointer capture clamp)
    uiDispatchEvent(&app.ui, evPointerDown(sldR.x + 12.0, sldR.y + 8.0, BTN_LEFT));
    uiDispatchEvent(&app.ui, evPointerMove(sldR.x + sldR.w + 50.0, sldR.y + 8.0));
    uiDispatchEvent(&app.ui, evPointerUp(sldR.x + sldR.w + 50.0, sldR.y + 8.0, BTN_LEFT));

    bool clicked = false;
    bool toggled = false;
    float lastSlide = -1.0;
    while true {
        bool has = false;
        UiAction act = UiAction { kind: 0, key: 0, boolVal: false, floatVal: 0.0 };
        has, act = uiPollAction(&app.ui);
        if !has { break; }
        if act.kind == ACTION_CLICK && act.key == 101 { clicked = true; }
        if act.kind == ACTION_TOGGLE && act.key == 102 { toggled = act.boolVal; }
        if act.kind == ACTION_SLIDE && act.key == 103 { lastSlide = act.floatVal; }
    }

    // 4. Text input + backspace
    uiDispatchEvent(&app.ui, evPointerDown(inpR.x + 10.0, inpR.y + 8.0, BTN_LEFT));
    uiDispatchEvent(&app.ui, evPointerUp(inpR.x + 10.0, inpR.y + 8.0, BTN_LEFT));
    uiDispatchEvent(&app.ui, evTextInput(72));  // 'H'
    uiDispatchEvent(&app.ui, evTextInput(105)); // 'i'
    uiDispatchEvent(&app.ui, evTextInput(33));  // '!'
    uiDispatchEvent(&app.ui, evKeyDown(KEY_BACKSPACE, 0));
    str typed = uiGetInputText(&app.ui, 104);

    // 5. Scroll wheel + Tab focus traversal
    uiDispatchEvent(&app.ui, evPointerWheel(scrR.x + 10.0, scrR.y + 10.0, 0.0, -2.0));
    float scrolledY = app.ui.tree.nodes[scrId].scrollY;
    int focusBeforeTab = app.ui.focusedKey;
    uiDispatchEvent(&app.ui, evKeyDown(KEY_TAB, 0));
    int focusAfterTab = app.ui.focusedKey;

    printf("idleAfterRender={}\n", idleAfterRender);
    printf("clicked={} toggled={} slider={}\n", clicked, toggled, lastSlide as int);
    printf("input={} scrollY={}\n", typed, scrolledY as int);
    printf("focus {} -> {}\n", focusBeforeTab, focusAfterTab);
    return 0;
}
```

Expected output:

```text
idleAfterRender=true
clicked=true toggled=true slider=100
input=Hi scrollY=72
focus 104 -> 101
```

## 7. Common Pitfalls

- **Always call `str_free` on `uiFormatLabelInt` / `uiFormatInt`**: both allocate a new heap `str`; `uiLabel` copies text into the node buffer, so free the temporary immediately to avoid per-frame leaks.
- **Pair `uiBeginPanel` with `uiEndContainer`**: `uiBeginPanel`, `uiBeginRow`, `uiBeginColumn`, `uiBeginStack`, and `uiBeginScrollView` push onto the builder stack. Missing `uiEndContainer` nests subsequent siblings inside the previous container.
- **Classic native look (`0px` corners, `1px` bevels, `+1px` press shift)**: default themes set `radiusSm/Md/Lg` to `0.0`. While `activeKey == key`, buttons swap to a sunken bevel and shift their caption by `+1px`.
- **`uiGetInputText` returns a borrowed slice**: it points straight into `ctx.inputs[i].buf`. Never call `str_free` on it; copy bytes out if retaining text past `uiContextFree`.

## 8. Graded Exercises

1. **Starter**: Switch Step 1 to the dark theme (`UiApp(cfg, true, true)`), confirm its `surfaceHash` differs from light mode, and verify two consecutive frames remain identical (`deterministic=true`).
2. **Intermediate**: In Step 3, change `right`'s flex weight to `1.0` and set `gap = 12.0`. Predict `mid` and `right` widths and `x` positions by hand before running to verify.
3. **Challenge**: In Step 4, dispatch `evKeyDown(KEY_TAB, MOD_SHIFT)` to cycle focus backward and assert that pressing `KEY_ENTER` while button `101` is focused emits `ACTION_CLICK`.

<details>
<summary>Hints</summary>

- **Exercise 1**: `themeDark()` uses background `0xFF202020` while `themeLight()` uses `0xFFF0F0F0`; `colorPackPremul(app.ui.theme.bg)` adapts automatically.
- **Exercise 2**: Remaining width is `300 - 2 * 12 - 80 = 196`, split evenly to `98` each, so `right.x = 10 + 80 + 12 + 98 + 12 = 212`.
- **Exercise 3**: When `focusedKey == 101`, `evKeyDown(KEY_ENTER, 0)` pushes `ACTION_CLICK` directly into the action queue (see the `EV_KEY_DOWN` branch in `widgets.zx`).

</details>

## 9. Retained-Mode API Cheat Sheet

| Category | Key APIs |
| --- | --- |
| **App shell & context** | `makeWindowConfig`, `UiApp(cfg, darkTheme, headless)`, `uiContextNew`/`Free`, `uiRenderToDisplayList` |
| **Geometry & color** | `rectNew`/`Contains`/`Intersect`/`Inset`, `edgesAll`/`XY`/`Zero`, `rgb`/`rgba`/`colorHex`/`colorLerp`/`colorPackPremul` |
| **Text & UTF-8** | `measureText`, `fontMetrics`, `uiEncodeUtf8`, `uiDecodeUtf8`, `uiFormatLabelInt` (call `str_free`) |
| **Layout & containers** | `uiBeginTree`, `uiBeginPanel`/`Row`/`Column`/`Stack`/`ScrollView`, `uiEndContainer`, `uiNodeSetFixedSize`/`Flex`/`FlexHeight`/`Padding`/`Disabled`, `uiLayout` |
| **Widgets & state** | `uiLabel`, `uiButton`, `uiCheckbox`, `uiSlider`, `uiTextInput`, `uiProgressBar`, `uiDivider`, `uiSpacer`, `uiCanvas`, `uiGetInputText`/`uiSetInputText` |
| **Events & actions** | `evPointerMove`/`Down`/`Up`/`Wheel`/`Leave`, `evKeyDown`/`Up`, `evTextInput`, `uiDispatchEvent`, `uiPollAction` (`ACTION_CLICK`/`TOGGLE`/`SLIDE`/`TEXT_CHANGE`/`SUBMIT`) |

Continue to **[`zx-ui` Advanced: Immediate Mode, Custom Canvas, Dual-Mode Toggle & Backends](./zx-ui-advanced.md)**, or return to the [Official Packages Overview](./index.md) and [Offline `.zp` Packaging Guide](./guide.md).
