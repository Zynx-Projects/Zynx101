# `zx-ui` 进阶实战：即时模式、自定义绘图、双模切换与平台后端

> **前置阅读**：请先完成 [`zx-ui` 基础教程（保留模式）](basics.md)（也可先查阅 [`zx-ui` 简介与 API 总览](index.md)）。本篇所有无头示例均使用 `// requires-pkg: zx-ui`，原生桌面事件循环蓝图标记为 `// compile-only` 以避免在 CI 中阻塞弹窗。

本篇深入 `zx-ui` 的高阶能力：用 `uiCanvas` 直接绘制 `DisplayList` 图元、使用即时模式 `ImContext` 构建紧凑工具面板、在同一个 `DemoState` 上热切换双模与深浅主题、编写原生桌面事件循环，以及理解三大平台后端与 5×7 字库实现。

## 1. Step 1：`uiCanvas` 自定义绘图与裁剪栈

`uiCanvas(ctx, w, h, drawFn, userData)` 会把控件区域自动压入裁剪栈，并把 `&ctx.dl` 与 `Rect r` 交给回调。回调可以直接组合 `DisplayList` 全部基础图元：

- 填充与渐变：`dlFillRect`、`dlFillRectGrad`
- 边线与拟态立体框：`dlStrokeRect`、`dlBevelRect`、`dlEtchedDivider`
- 矢量与文本：`dlDrawLine`、`dlFillCircle`、`dlDrawText`
- 裁剪与透明度栈：`dlPushClip` / `dlPopClip`、`dlPushOpacity` / `dlPopOpacity`

下面构建一个任务管理器风格的实时正弦波画布，并故意在裁剪区外绘制红色方块，验证裁剪边界是否生效：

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

    // 任务管理器风格淡灰网格线
    Color grid = colorHex(0xE6E6E6, 255);
    float gx = r.x + 24.0;
    while gx < r.x + r.w - 2.0 {
        dlFillRect(dl, rectNew(gx, r.y + 2.0, 1.0, maxFloat(r.h - 4.0, 0.0)), grid);
        gx = gx + 24.0;
    }

    // 裁剪内部波形并验证越界绘制被拦截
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
    // 故意越过画布右边界绘制，验证裁剪栈安全
    dlFillRect(dl, rectNew(r.x + r.w + 20.0, r.y, 16.0, 16.0), rgb(255, 0, 0));
    dlPopClip(dl);

    // 下凹边线与左上角说明文字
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

预计输出：

```text
canvas=(12, 12, 240, 110)
bevel topR=122 botR=255
overflowClipped=true
surfaceHash=-8685899441855464423
```

`topR=122`（`0x7A`）与 `botR=255`（`0xFF`）证实下凹边线已按预期着色，`overflowClipped=true` 证实越界红色方块已被裁剪拦截。

## 2. Step 2：即时模式 `ImContext` 与点击模拟

即时模式无需维护节点树：每帧在 `imBegin` 与 `imEnd` 之间依次声明控件，`imButton`、`imCheckbox`、`imSliderFloat` 直接返回本帧是否被点击或修改。控件通过 `uiWidgetId(label)` 生成稳定交互 ID，状态保存在 `hotId` / `activeId` / `focusedId` 中。

注意按钮只有在“按下且同位置释放”的那一帧返回 `true`，因此仅投递 `evPointerDown` 时不会提前触发：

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

    // 第 1 帧：收集命令并读取“Run”按钮内框（首个 CMD_FILL_RECT_GRAD）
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

    // 第 2 帧：仅按下（点击尚未触发）
    imFeedEvent(&im, evPointerDown(runRect.x + 8.0, runRect.y + 8.0, BTN_LEFT));
    bool cDown = drawFrame(&im, &opt, &vol);

    // 第 3 帧：同位置释放（触发点击）
    imFeedEvent(&im, evPointerUp(runRect.x + 8.0, runRect.y + 8.0, BTN_LEFT));
    bool cUp = drawFrame(&im, &opt, &vol);

    rasterizeDisplayList(&surf, &im.dl, 1.0);
    printf("runRect=({}, {}, {}, {})\n", runRect.x as int, runRect.y as int, runRect.w as int, runRect.h as int);
    printf("clickedOnDown={} clickedOnUp={}\n", cDown, cUp);
    printf("cmds={} surfaceHash={}\n", im.dl.cmdLen, surfaceHash(&surf));
    return 0;
}
```

预计输出：

```text
runRect=(15, 82, 62, 31)
clickedOnDown=false clickedOnUp=true
cmds=29 surfaceHash=7244742583940347442
```

## 3. Step 3：共享 `DemoState` 的双模热切换与深浅主题

由于 `UiApp` 同时持有 `app.ui` 与 `app.im`，只需一份 `DemoState` 结构体就能在保留模式与即时模式之间即时切换，并同步切换 `themeLight()` / `themeDark()`：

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

预计输出：

```text
retLight!=retDark: true
retLight!=imLight: true
hRetLight=-8596119213741322890
hRetDark=-4955355812433574050
hImLight=8443361641520751018
```

## 4. Step 4：原生桌面事件循环蓝图

把 `UiApp` 的第三个参数改为 `false` 即可打开原生 OS 窗口。以下示例标记了 `// compile-only`，校验编译但不在无桌面 CI 中弹出阻塞窗口：

```zynx
// requires-pkg: zx-ui
// compile-only
import "std/io/console";
import "zx-ui" as zx_ui;

fn main() => int {
    WindowConfig cfg = zx_ui::makeWindowConfig("Zynx Native Window", 640, 420);
    // headless = false 打开 Win32 / Wayland+X11 / AppKit 原生窗口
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

## 5. Step 5：三大平台后端与 5×7 字库深入剖析

| 后端文件 | 核心机制 | 关键细节与实测状态 |
| --- | --- | --- |
| `backend_win32.zx` | `std/sys/ffi` 加载 `user32.dll` / `gdi32.dll` / `kernel32.dll`（及可选 `imm32.dll`） | `@export("c")` 导出 `zxUiWin32WndProc` 回调；`ffi_call_abi` 调用 12 参数 `CreateWindowExW` 与 `SetDIBitsToDevice`（负高度顶向下 32bpp DIB）；支持 `PER_MONITOR_AWARE_V2` DPI；**已完成桌面弹窗实测** |
| `backend_linux.zx` | 纯 Zynx 静态 ELF64（`linux_syscall6`，零 `dlopen`、零 C 库） | 直连 `AF_UNIX` 套接字；优先走 **Wayland `wl_shm`**（`memfd_create` 319 + `ftruncate` + `mmap` + `sendmsg`/`SCM_RIGHTS` 传 fd）；失败自动回退 **X11** 协议（`CreateWindow` / `CreateGC` / `MapWindow` / `PutImage` `ZPixmap`）；交叉编译与 binfmt 通过，**待实机验证** |
| `backend_macos.zx` | `std/sys/ffi` 加载 `libobjc.A.dylib`、`AppKit`、`CoreGraphics` | 通过 `objc_msgSend` 构建 `NSApplication`/`NSWindow`；使用 `ffi_call_abi` + `kinds` 数组把 `NSRect`（4×`f64` HFA）放入 `D0..D3` 寄存器，`ffi_call_abi_f64` 读取 `backingScaleFactor`；交叉编译与 binfmt 通过，**待实机验证** |

字体方面，`font.zx` 内置单色 **5×7 ASCII 位图图集**（`GLYPH_W = 5`, `GLYPH_H = 7`，覆盖 `0x20..0x7E`），不依赖系统字体或外部 TTF 文件，未知码点回退为空心替换框，保证三端排版度量与光栅像素字节一致。此外 `FontProvider` 结构体预留了 `sampleCoverage` 回调钩子，方便未来接入 OS / TTF 字体后端。

## 6. 视觉与安全边界陷阱

- **裁剪与透明度栈上限**：`raster.zx` 中 `MAX_CLIP_STACK = 32`、`MAX_OPACITY_STACK = 16`（初始深度为 `1`，即全画布裁剪与不透明度 `1.0`）。超出上限的 `dlPushClip` / `dlPushOpacity` 会被静默忽略，不会越界崩溃；务必保持 push/pop 配对。
- **`surfaceResize(&s, 0, 0)` 安全行为**：传入 `0` 会释放像素缓冲并将宽高与 `stride` 归零，随后 `rasterizeDisplayList` 检测到 `s.pixels == null` 会安全返回。
- **`dlBevelRect` 凹凸方向**：凸起控件（如按钮）传 `(bevelLight, bevelDark)`；凹陷区域（如输入框、进度槽、画布井）交换为 `(bevelDark, bevelLight)`。
- **`colorPackPremul` 预乘格式**：`Surface` 像素采用预乘 `0xAARRGGBB`，与 Win32 DIB、Wayland `WL_SHM_FORMAT_ARGB8888`、X11 `ZPixmap` 及 macOS `kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little` 原生对齐。
- **动态标签泄漏**：无论保留模式还是即时模式，调用 `uiFormatLabelInt` 后都必须立即 `str_free`。

## 7. 分级练习

1. **入门**：修改 Step 1 的 `drawWaveCanvas`，在波形下方再画一条相位偏移 `1.5` 的淡青色副曲线，并确认 `overflowClipped` 仍为 `true`。
2. **进阶**：在 Step 2 中定位复选框 `"Opt"` 的点击位置，先模拟按下再释放，断言 `opt` 由 `false` 变为 `true`。
3. **挑战**：在 Step 3 中给 `DemoState` 新增一个 `bool showBar` 字段，在两种模式下同步控制 `ProgressBar` 的显隐，并验证 `showBar` 切换前后像素哈希发生变化。

<details>
<summary>练习提示</summary>

- **练习 1**：在同一个 `dlPushClip` / `dlPopClip` 块内再跑一遍 `while` 循环，使用 `sin(...) + 1.5` 与 `colorHex(0x1084DD, 255)` 即可。
- **练习 2**：`imCheckbox` 绘制在 `imButton` 同一行右侧（`runRect.x + runRect.w + 1.0 + im.spacing + 6.0`），释放那帧会自动翻转 `*state`。
- **练习 3**：保留模式在 `renderRetained` 中用 `if st.showBar { uiProgressBar(...); }`，即时模式在 `renderImmediate` 中用同样条件包裹 `imProgressBar(...)`。

</details>

## 8. 即时模式与 `DisplayList` 速查表

| 分类 | 核心 API |
| --- | --- |
| **即时模式上下文** | `imContextNew`、`imContextFree`、`imFeedEvent`、`imBegin`、`imEnd`、`imBeginRow`、`imEndRow` |
| **即时模式控件** | `imHeading`、`imLabel`、`imSeparator`、`imPanelBox`、`imButton`、`imCheckbox`、`imSliderFloat`、`imProgressBar` |
| **绘制图元** | `dlClear`、`dlFillRect`、`dlFillRectGrad`、`dlStrokeRect`、`dlBevelRect`、`dlEtchedDivider`、`dlFillRoundRect`、`dlStrokeRoundRect`、`dlShadowRoundRect`、`dlFillCircle`、`dlDrawLine`、`dlDrawText`、`dlDrawImage` |
| **状态栈与哈希** | `dlPushClip`/`dlPopClip`、`dlPushOpacity`/`dlPopOpacity`、`displayListReset`/`Hash`、`surfaceResize`/`GetPixel`/`Hash` |

接下来可以查看完整包示例说明 [zx-example（`0.1.0`）](../zx-example/index.md) 或 [离线 `.zp` 打包与使用指南](../guide.md)，也可回到 [`zx-ui` 简介](index.md) 与 [官方包总览](../index.md)。
