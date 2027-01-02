# `zx-ui`（`0.1.1`）：简介与 API 总览

> **包元数据**：版本 `0.1.1` · 适用 **`Zynx >= 0.7.0 <1.0.0`** · 形态：**多模块 `ZXA1` 包**（12 个模块，`exports = ["src/lib.zx"]`） · **官方包依赖：`zx-core 0.1.0`** · 隐式 `std/` 依赖：`std/sys/ffi`、`std/math/math`、`std/core/mem`、`std/sys/os`、`std/core/result`

`zx-ui` 是纯 Zynx、零外部 UI 框架依赖的跨平台通用 UI 库，默认采用朴素清晰的 Windows 原生工具风：**`0px` 直角、`1px` 凹凸/蚀刻边线与按钮按下 `+1px` 键程**。它同时提供保留模式（`UiContext`）与即时模式（`ImContext`），共享同一套 `DisplayList` 指令缓冲与纯 Zynx `ARGB8888` 软件光栅器。

> **平台实测状态（`Zynx-Packages V0.1.2`）**：**Windows x64**（修复了局部 blit `ySrc` 反转与 `ScrollView` 裁剪边界）与 **macOS ARM64**（AppKit / CoreGraphics、多窗口、`NSMenu`、`NSTextInputClient`、`NSPasteboard`）已完成实机验证；**Linux**（x64 / ARM64 Wayland / X11，含 `Xauthority` 鉴权与 `ppoll`）已完成 ARM64 无头与 mock 协议验证，待真实桌面合成器验证。

## 1. 12 模块 `ZXA1` 架构与渲染管线

`packages/zx-ui/manifest.zm` 声明 `exports = ["src/lib.zx"]`，依赖 `zx-core 0.1.0`。`src/` 下全部 12 个模块打包进同一 `ZXA1` 归档：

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
zxpkg import zx-ui-0.1.1.zp --dir my_app --sha256 <64位十六进制SHA-256>
```

- **方式 B（`zynxc -L` 直接内存加载 `ZXA1`）**：将 `zx-ui.zp` 放入目录 `libs/`，编译时直接从归档解析全部 12 个模块，无需解包：

```text
zynxc build --std-dir <std路径> -L libs main.zx -o app
```

在代码顶部使用 `import "zx-ui" as zx_ui;` 即可引入全部公共符号。

## 3. 保留模式与即时模式对比

`UiApp` 同时持有 `app.ui`（`UiContext`）与 `app.im`（`ImContext`），可在同一业务状态上按需选用或热切换：

| 维度 | 保留模式（`UiContext`） | 即时模式（`ImContext`） |
| --- | --- | --- |
| **界面结构** | 在平坦 Arena 中维护节点树，以整数 `NodeId` 引用 | 无节点树，每帧在 `imBegin`..`imEnd` 间直接声明 |
| **布局机制** | 两遍 Flex 布局（Measure + Arrange），支持容器嵌套与 `ScrollView` | 顺序游标排版，配 `imBeginRow` / `imEndRow` 快速编排 |
| **控件标识** | 显式整数 `key`（如 `101`） | 基于标签文本的 `uiWidgetId(label)` |
| **交互与状态** | `uiDispatchEvent` 驱动焦点环/捕获，通过 `uiPollAction` 弹出 `UiAction` | `imFeedEvent` 喂入事件，控件函数在触发帧直接返回 `bool` |
| **重绘开销** | 渲染后自动清零 `dirty`，空闲帧跳过光栅化 | 每帧重建 `DisplayList` 指令缓冲 |
| **适用场景** | 设置表单、多容器桌面窗口、需要 Tab 焦点环与滚动视图的页面 | 调试工具栏、紧凑参数面板、与画布联动的实时控制条 |

## 4. API 分层总览

| 分层 | 代表性符号 | 详见 |
| --- | --- | --- |
| **应用壳与窗口循环** | `makeWindowConfig`、`openNativeWindow`、`UiApp`（`isRunning` / `pumpEvents` / `renderRetainedAndPresent` / `renderImmediateAndPresent`）、`themeLight` / `themeDark` | [基础](basics.md) · [进阶](advanced.md) |
| **核心几何、颜色与文本** | `rectNew`/`Contains`/`Intersect`/`Inset`、`edgesAll`/`XY`/`Zero`、`rgb`/`rgba`/`colorHex`/`colorLerp`/`colorPackPremul`、`measureText`、`uiEncodeUtf8`/`uiDecodeUtf8`、`uiFormatLabelInt`（须 `str_free`） | [基础教程](basics.md) |
| **布局与保留模式控件** | `uiBeginTree`、`uiBeginPanel`/`Row`/`Column`/`Stack`/`ScrollView`、`uiEndContainer`、`uiLayout`、`uiLabel`/`Button`/`Checkbox`/`Slider`/`TextInput`/`ProgressBar`/`Divider`/`Spacer`/`Canvas` | [基础教程](basics.md) |
| **事件、动作与焦点** | `evPointerMove`/`Down`/`Up`/`Wheel`/`Leave`、`evKeyDown`/`Up`、`evTextInput`、`uiDispatchEvent`、`uiPollAction`、`ACTION_CLICK`/`TOGGLE`/`SLIDE`/`TEXT_CHANGE`/`SUBMIT` | [基础教程](basics.md) |
| **即时模式控件** | `imContextNew`/`Free`、`imFeedEvent`、`imBegin`/`End`、`imBeginRow`/`EndRow`、`imHeading`/`Label`/`Separator`/`PanelBox`/`Button`/`Checkbox`/`SliderFloat`/`ProgressBar` | [进阶实战](advanced.md) |
| **绘制指令与光栅缓冲** | `dlFillRect`/`Grad`、`dlStrokeRect`、`dlBevelRect`、`dlEtchedDivider`、`dlFillCircle`、`dlDrawLine`、`dlDrawText`、`dlPushClip`/`PopClip`、`dlPushOpacity`/`PopOpacity`、`displayListHash`、`surfaceResize`/`GetPixel`/`Hash` | [进阶实战](advanced.md) |

## 5. 阅读路线

按以下顺序逐篇实践：

1. **[基础教程（保留模式）](basics.md)**：无头 `UiApp` 确定性哈希、颜色/几何/UTF-8、两遍 Flex 布局、保留模式控件与事件分发、常见陷阱、分级练习及速查表。
2. **[进阶实战（即时模式、绘图与后端）](advanced.md)**：`uiCanvas` 自定义绘图与裁剪栈、`ImContext` 点击模拟、共享状态双模与主题热切换、原生桌面事件循环蓝图、三大平台后端与 5×7 字库剖析、分级练习及速查表。

返回 [官方包总览](../index.md) · 查看 [离线 `.zp` 打包与使用指南](../guide.md)。
