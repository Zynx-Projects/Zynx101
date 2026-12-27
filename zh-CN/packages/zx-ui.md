# `zx-ui`（`0.1.0`）：基础与保留模式教程

> **包元数据**：版本 `0.1.0` · 适用 **`Zynx >= 0.6.0`（正式版）** · 形态：**多模块 `ZXA1` 包**（12 个模块，`exports = ["src/lib.zx"]`） · 隐式 `std/` 依赖：`std/ffi`、`std/math`、`std/mem`、`std/os`、`std/result`

`zx-ui` 是纯 Zynx、零外部 UI 框架依赖的跨平台通用 UI 库，默认采用朴素清晰的 Windows 原生工具风：**`0px` 直角、`1px` 凹凸/蚀刻边线与按钮按下 `+1px` 键程**。本篇带你完成无头窗口验证、颜色与几何工具、两遍 Flex 布局以及保留模式（`UiContext`）控件与事件分发。

> **平台实测状态（`0.1.0`）**：**Windows x64** 已完成真实桌面弹窗与交互实测；**Linux x64**（Wayland / X11）与 **macOS ARM64**（AppKit / CoreGraphics）后端已通过交叉编译与二进制格式检查（binfmt 校验），**尚待实机硬件桌面环境验证**。

## 1. 12 模块 `ZXA1` 架构与渲染管线

`packages/zx-ui/manifest.zm` 声明 `exports = ["src/lib.zx"]`，无外部包依赖。`src/` 下全部 12 个模块打包进同一 `ZXA1` 归档：

| 分层 | 模块 | 职责 |
| --- | --- | --- |
| **入口与壳** | `lib.zx` | `openNativeWindow`、RAII 壳 `UiApp`、`defaultLightTheme`/`defaultDarkTheme`/`makeWindowConfig` |
| **核心与字体** | `core.zx`、`font.zx` | 颜色/几何/主题/事件/`UiError`/UTF-8；内置 5×7 ASCII 位图字库 |
| **绘制管线** | `display_list.zx`、`raster.zx` | 可复用指令缓冲 `DisplayList`；确定性纯 Zynx `ARGB8888` 光栅器 `Surface` |
| **双模界面** | `layout.zx`、`widgets.zx`、`immediate.zx` | 平坦 Arena 两遍 Flex 布局；保留模式 `UiContext`；即时模式 `ImContext` |
| **平台后端** | `platform.zx`、`backend_win32.zx`、`backend_linux.zx`、`backend_macos.zx` | 窗口抽象与事件队列；Win32、Wayland+X11、AppKit 后端实现 |

保留模式与即时模式共享同一条渲染管线：

```mermaid
flowchart LR
    UI["UiContext (Retained Mode)"] --> DL["DisplayList (Flat Cmd Buffer)"]
    IM["ImContext (Immediate Mode)"] --> DL
    DL --> SURF["ARGB8888 Surface (Software Rasterizer)"]
    SURF --> WIN["Win32 (user32/gdi32)"]
    SURF --> LIN["Linux (Wayland wl_shm / X11)"]
    SURF --> MAC["macOS (AppKit / CoreGraphics)"]
```

## 2. 两种导入方式

- **方式 A（项目依赖管理 `zxpkg import`）**：校验 SHA-256 并解包到 `deps/zx-ui/`，适合可复现工程构建：

```text
zxpkg import zx-ui-0.1.0.zp --dir my_app --sha256 <64位十六进制SHA-256>
```

- **方式 B（`zynxc -L` 直接内存加载 `ZXA1`）**：将 `zx-ui.zp` 放入目录 `libs/`，编译时直接从归档解析全部 12 个模块，无需解包：

```text
zynxc build --std-dir <std路径> -L libs main.zx -o app
```

在代码顶部使用 `import "zx-ui" as zx_ui;` 即可引入全部公共符号。

## 3. Step 1：第一个无头 `UiApp` 与确定性哈希检查

`UiApp(cfg, darkTheme, headless)` 托管窗口、`Surface`、`UiContext` 与 `ImContext`。传入 `headless = true` 不弹出桌面窗口，适合自动化测试与 CI；连续渲染两帧应得到完全一致的 `surfaceHash` 与 `displayListHash`：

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

    // 第 1 帧
    app.renderRetainedAndPresent();
    u64 h1 = surfaceHash(&app.surface);
    u64 dl1 = displayListHash(&app.ui.dl);
    int cmds = app.ui.dl.cmdLen;
    bool dirtyAfter = app.ui.dirty;

    // 第 2 帧：置脏后重绘，验证像素与指令流完全确定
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

预计输出：

```text
size=320x180 cmds=10
dirtyAfter=false bgMatch=true
deterministic=true dlMatch=true
surfaceHash=4880905189214337584
```

`renderRetainedAndPresent()` 执行完毕会自动把 `app.ui.dirty` 清为 `false`；下次若无状态变更，该函数会直接跳过光栅化以保持空闲低占用。

## 4. Step 2：颜色、几何、文本测量与 UTF-8 编解码

`core.zx` 与 `font.zx` 提供不依赖窗口后端的基础工具：

- `Rect` 使用左上角 + 宽高模型，`rectContains` 为左闭右开（`x <= px < x + w`）。
- `colorPackPremul` 将直通 alpha `Color` 打包为预乘小端 `0xAARRGGBB` 像素。
- `colorLerp(a, b, t)` 在 `[0.0, 1.0]` 上线性插值四个通道。
- `measureText` 按内置 5×7 字库计算多行文本宽度、高度与行数（14px 字号下缩放为 `2.0`，单格宽 `12px`、行高 `ceil(14 * 1.35) = 19px`）。
- `uiEncodeUtf8` / `uiDecodeUtf8` 负责码点与 UTF-8 字节序列的双向转换。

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

预计输出：

```text
inter=(50, 30, 60, 30)
contains in=true edge=false
premul argb=(128, 100, 50, 25)
lerp rgb=(100, 50, 25)
measure lines=2 w=48 h=38
utf8 bytes=3 cp=20013 match=true next=3
```

## 5. Step 3：两遍 Flex 布局与精确坐标验证

`layout.zx` 采用平坦 Arena 数组存放节点，以整数 `NodeId` 避免递归堆对象与 `E0248` Move-Only 拷贝问题。调用 `uiLayout(&ctx)` 会顺序执行两遍遍历：

1. **Measure（自底向上）**：计算每个节点的固有尺寸（`SIZE_WRAP` / `SIZE_FIXED`）。
2. **Arrange（自顶向下）**：扣除父容器 `padding`、间距 `gap` 与固定尺寸子节点后，把剩余空间按 `flexWeight` 分配给 `SIZE_FLEX` / `SIZE_FILL` 子节点。

下例中总宽 `320`、根内边距 `edgesAll(10.0)` 后可用宽为 `300`，两处 `gap = 10.0` 占去 `20`，固定 `left` 占 `80`，剩余 `200` 按 `1 : 2` 分配为 `66.67` 与 `133.33`（以 `as int` 截断打印为 `66` 与 `133`；`right.x` 为 `100 + 66.67 + 10 = 176.67`，截断为 `176`）：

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

预计输出：

```text
left  x=10 y=10 w=80 h=40
mid   x=100 y=10 w=66 h=40
right x=176 y=10 w=133 h=40
```

## 6. Step 4：保留模式控件、合成事件分发与焦点管理

保留模式常用控件包括 `uiLabel`、`uiButton`、`uiCheckbox`、`uiSlider`、`uiTextInput`、`uiProgressBar`、`uiDivider`、`uiSpacer` 以及容器 `uiBeginPanel` / `uiBeginRow` / `uiBeginColumn` / `uiBeginStack` / `uiBeginScrollView`。

交互事件统一封装为 `UiEvent`，通过 `uiDispatchEvent` 路由并产生 `UiAction`（由 `uiPollAction` 弹出）：

- **点击与切换**：按住再在同一控件内释放触发 `ACTION_CLICK`（按钮）或 `ACTION_TOGGLE`（复选框）。
- **指针捕获**：在滑块上按下后，`activeKey` 会锁住滑块，即使指针拖出右边界 `50px`，仍继续触发 `ACTION_SLIDE` 并钳位至 `maxVal`。
- **文本输入与滚轮**：`evTextInput` 写入 UTF-8 码点，`KEY_BACKSPACE` 按 UTF-8 字符边界回删；`evPointerWheel` 按 `-dy * 36.0` 更新 `scrollY`。
- **Tab 焦点遍历**：按 `KEY_TAB` 在可聚焦控件间循环（`Shift+Tab` 反向）。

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

    // 1. 点击按钮
    uiDispatchEvent(&app.ui, evPointerMove(btnR.x + 8.0, btnR.y + 8.0));
    uiDispatchEvent(&app.ui, evPointerDown(btnR.x + 8.0, btnR.y + 8.0, BTN_LEFT));
    uiDispatchEvent(&app.ui, evPointerUp(btnR.x + 8.0, btnR.y + 8.0, BTN_LEFT));

    // 2. 切换复选框
    uiDispatchEvent(&app.ui, evPointerDown(chkR.x + 8.0, chkR.y + 8.0, BTN_LEFT));
    uiDispatchEvent(&app.ui, evPointerUp(chkR.x + 8.0, chkR.y + 8.0, BTN_LEFT));

    // 3. 拖出滑块右边界（指针捕获钳位）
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

    // 4. 文本输入与退格
    uiDispatchEvent(&app.ui, evPointerDown(inpR.x + 10.0, inpR.y + 8.0, BTN_LEFT));
    uiDispatchEvent(&app.ui, evPointerUp(inpR.x + 10.0, inpR.y + 8.0, BTN_LEFT));
    uiDispatchEvent(&app.ui, evTextInput(72));  // 'H'
    uiDispatchEvent(&app.ui, evTextInput(105)); // 'i'
    uiDispatchEvent(&app.ui, evTextInput(33));  // '!'
    uiDispatchEvent(&app.ui, evKeyDown(KEY_BACKSPACE, 0));
    str typed = uiGetInputText(&app.ui, 104);

    // 5. 滚轮滚动与 Tab 焦点环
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

预计输出：

```text
idleAfterRender=true
clicked=true toggled=true slider=100
input=Hi scrollY=72
focus 104 -> 101
```

## 7. 常见陷阱

- **`uiFormatLabelInt` / `uiFormatInt` 必须配对 `str_free`**：两者都会在堆上分配新 `str`，调用 `uiLabel` 后内容已拷入节点文本缓冲，务必立刻 `str_free` 避免每帧泄漏。
- **`uiBeginPanel` 必须与 `uiEndContainer` 成对调用**：`uiBeginPanel`、`uiBeginRow`、`uiBeginColumn`、`uiBeginStack`、`uiBeginScrollView` 都会压入容器栈，漏写 `uiEndContainer` 会让后续同级控件被错误塞进上一个容器。
- **视觉基准是 `0px` 直角、`1px` 凹凸边线与按下 `+1px` 偏移**：默认主题 `radiusSm/Md/Lg` 均为 `0.0`，按钮在 `activeKey == key` 时自动将文字偏移 `+1px` 并切换为凹陷边线。
- **`uiGetInputText` 返回借用视图**：该 `str` 直接指向 `ctx.inputs[i].buf`，**不要**对它调用 `str_free`；如需在 `uiContextFree` 后继续保存，请自行拷贝字节。

## 8. 分级练习

1. **入门**：把 Step 1 的主题改为深色（`UiApp(cfg, true, true)`），确认 `surfaceHash` 与浅色模式不同，且两帧重复渲染依然满足 `deterministic=true`。
2. **进阶**：在 Step 3 的 `Row` 中把 `right` 的 `flexWeight` 改成 `1.0` 并增加 `gap = 12.0`，先手算 `mid` 和 `right` 的宽度与 `x`，再运行程序核对。
3. **挑战**：在 Step 4 中用 `uiDispatchEvent(&app.ui, evKeyDown(KEY_TAB, MOD_SHIFT))` 反向切换焦点，并为按钮 `101` 补一段按下 `KEY_ENTER` 触发 `ACTION_CLICK` 的无头断言。

<details>
<summary>练习提示</summary>

- **练习 1**：`themeDark()` 背景是 `0xFF202020`，`themeLight()` 是 `0xFFF0F0F0`，`colorPackPremul(app.ui.theme.bg)` 会自动匹配当前主题。
- **练习 2**：可用宽 `300 - 2 * 12 - 80 = 196`，两个 `1:1` 弹性节点各占 `98`，`right.x = 10 + 80 + 12 + 98 + 12 = 212`。
- **练习 3**：当 `focusedKey == 101` 时，`evKeyDown(KEY_ENTER, 0)` 会直接向动作队列推入 `ACTION_CLICK`（见 `widgets.zx` 中 `EV_KEY_DOWN` 分支）。

</details>

## 9. 保留模式 API 速查表

| 分类 | 核心 API |
| --- | --- |
| **应用壳与上下文** | `makeWindowConfig`、`UiApp(cfg, darkTheme, headless)`、`uiContextNew`/`Free`、`uiRenderToDisplayList` |
| **几何与颜色** | `rectNew`/`Contains`/`Intersect`/`Inset`、`edgesAll`/`XY`/`Zero`、`rgb`/`rgba`/`colorHex`/`colorLerp`/`colorPackPremul` |
| **文本与 UTF-8** | `measureText`、`fontMetrics`、`uiEncodeUtf8`、`uiDecodeUtf8`、`uiFormatLabelInt`（须 `str_free`） |
| **布局与容器** | `uiBeginTree`、`uiBeginPanel`/`Row`/`Column`/`Stack`/`ScrollView`、`uiEndContainer`、`uiNodeSetFixedSize`/`Flex`/`FlexHeight`/`Padding`/`Disabled`、`uiLayout` |
| **控件与状态** | `uiLabel`、`uiButton`、`uiCheckbox`、`uiSlider`、`uiTextInput`、`uiProgressBar`、`uiDivider`、`uiSpacer`、`uiCanvas`、`uiGetInputText`/`uiSetInputText` |
| **事件与动作** | `evPointerMove`/`Down`/`Up`/`Wheel`/`Leave`、`evKeyDown`/`Up`、`evTextInput`、`uiDispatchEvent`、`uiPollAction`（`ACTION_CLICK`/`TOGGLE`/`SLIDE`/`TEXT_CHANGE`/`SUBMIT`） |

下一步请继续阅读 **[`zx-ui` 进阶：即时模式、自定义绘图、双模切换与平台后端](./zx-ui-advanced.md)**，或回到 [官方包总览](./index.md) 与 [离线 `.zp` 打包指南](./guide.md)。
