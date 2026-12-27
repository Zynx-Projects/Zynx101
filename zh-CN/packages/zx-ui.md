# `zx-ui`（`0.1.0`）

> **包元数据**：版本 `0.1.0` · 适用 **`Zynx >= 0.6.0`（正式版）** · 形态：**多模块 `ZXA1` 包**（`exports = ["src/lib.zx"]`） · 隐式 `std/` 依赖：`std/ffi`、`std/math`、`std/mem`、`std/os`、`std/result`

纯 Zynx、零外部 UI 框架依赖的跨平台通用 UI 库。视觉风格采用朴素拟态 / Windows 原生工具风：**`0px` 直角、`1px` 凹凸/蚀刻边线与按钮按下 `+1px` 键程**。

> **平台实测状态（`0.1.0`）**：**Windows x64** 已完成真实桌面弹窗与交互实测；**Linux x64** 与 **macOS ARM64** 后端已在打包与校验流程中通过三端交叉编译与二进制格式检查，**尚待实机硬件桌面环境验证**。

## 1. 多模块 `ZXA1` 结构

`packages/zx-ui/manifest.zm` 声明了默认入口：

```toml
name = "zx-ui"
version = "0.1.0"
kind = "lib"
exports = ["src/lib.zx"]

[dependencies]
```

`src/` 下共包含 12 个模块，全部打入同一 `ZXA1` v1 归档（`zynxc -L` 直接内存解析相对导入，`zxpkg import` 解包至 `deps/zx-ui/`）：

- **入口与壳**：`lib.zx`（`openNativeWindow`、`UiApp`、`defaultDarkTheme`/`defaultLightTheme`/`makeWindowConfig`）
- **核心与字体**：`core.zx`（颜色/几何/主题/事件/`UiError`/UTF-8 编解码）、`font.zx`（内置 **5×7 ASCII 位图字体图集**，`GLYPH_W = 5`, `GLYPH_H = 7`）
- **绘制管线**：`display_list.zx`（`DisplayList` 指令缓冲）、`raster.zx`（确定性纯 Zynx **`ARGB8888` 软件光栅器** `Surface`）
- **双模界面**：`layout.zx`（平坦 Arena `NodeId` 与两遍 Flex 布局）、`widgets.zx`（保留模式 `UiContext`）、`immediate.zx`（即时模式 `ImContext`）
- **平台抽象与后端**：`platform.zx`、`backend_win32.zx`、`backend_linux.zx`、`backend_macos.zx`

## 2. 双模架构：保留模式与即时模式

两套 API 共享同一份 **`DisplayList`**、同一套 `ARGB8888` 软件光栅器与同一事件队列：

| 维度 | 保留模式（`UiContext`） | 即时模式（`ImContext`） |
| --- | --- | --- |
| **定位** | 声明式控件树、表单、工具栏与常规桌面窗口 | ImGui 风格每帧构建调试面板、工具浮层 |
| **核心能力** | 平坦 Arena `NodeId`、两遍 Flex 布局、命中测试、Tab 焦点环、指针捕获（滑块拖出边界仍跟踪）、脏标（`dirty`）驱动空闲休眠 | `imBegin` / `imEnd`、`imBeginRow` / `imEndRow`、`imHeading`、`imLabel`、`imSeparator`、`imButton`、`imCheckbox`、`imSliderFloat`、`imProgressBar`、`imPanelBox` |
| **控件集** | `uiBeginPanel`/`Row`/`Column`/`Stack`/`ScrollView`、`uiLabel`、`uiButton`、`uiCheckbox`、`uiSlider`、`uiTextInput`、`uiProgressBar`、`uiDivider`、`uiSpacer`、`uiCanvas` | 紧凑工具控件，按钮点击直接返回 `bool` |
| **渲染输出** | `uiRenderToDisplayList(&ctx)` → `rasterizeDisplayList(&surface, &ctx.dl, ctx.scale)` | `rasterizeDisplayList(&surface, &im.dl, im.scale)` |

高层 RAII 壳 **`UiApp(cfg, darkTheme, headless)`** 自动托管 `*PlatformWindow`、`Surface`、`UiContext` 与 `ImContext`，提供：

- `isRunning()`：窗口未关闭且未请求退出；
- `syncSurface()`：按逻辑尺寸与 DPI `scale` 同步像素缓冲；
- `pumpEvents(timeoutMs)`：等待并分发事件到 `ui` 与 `im`；
- `renderRetainedAndPresent()` / `renderImmediateAndPresent()`：光栅化并推送至原生窗口（或无头 `Surface`）。

## 3. 原生平台后端实现

| 平台 | 实现机制 | 备注 |
| --- | --- | --- |
| **Windows x64** | Win32（`user32.dll` / `gdi32.dll` / `kernel32.dll`）通过 `std/ffi` 动态加载 + `ffi_call_abi` 调用 12 参数 API + **`@export("c")` WndProc 回调** | **已完成桌面弹窗实测** |
| **Linux x64** | 纯 Zynx 静态 ELF64（`linux_syscall6`，零 `dlopen`、零 C 库），直连 `AF_UNIX` **Wayland `wl_shm`**（`memfd_create`），并内置 **X11** 协议回退（`PutImage` `ZPixmap`） | 交叉编译与格式校验通过，**待实机验证** |
| **macOS ARM64** | AppKit / CoreGraphics，`objc_msgSend` 通过 `ffi_call_abi` / `ffi_call_abi_f64` 传递 `NSRect`（4×`f64` HFA 入 `D0..D3`）并读取 `backingScaleFactor` | 交叉编译与格式校验通过，**待实机验证** |

## 4. 导入与无头双模示例

```text
zxpkg import zx-ui-0.1.0.zp --dir my_app --sha256 <64位十六进制SHA-256>
```

也可以把重命名后的 `zx-ui.zp` 放到 `libs/` 并通过 `zynxc build -L libs` 直接内存加载：

```zynx
// no-compile: 需要官方多模块包 zx-ui (0.1.0)
import "std/console";
import "zx-ui" as zx_ui;

fn main() => int {
    // headless = true 适合无桌面 CI / 自动化测试；改为 false 即打开原生窗口
    WindowConfig cfg = zx_ui::makeWindowConfig("zx-ui Demo", 360, 220);
    UiApp app = UiApp(cfg, false, true);

    // 保留模式构建一帧
    uiBeginTree(&app.ui);
    uiNodeSetPadding(&app.ui, 0, edgesAll(12.0));
    uiLabel(&app.ui, "Retained Mode", app.ui.theme.fontSizeLg, app.ui.theme.text);
    uiButton(&app.ui, 101, "Apply", true);
    uiProgressBar(&app.ui, 60.0, 0.0, 100.0, 180.0);
    app.renderRetainedAndPresent();
    u64 retainedHash = surfaceHash(&app.surface);

    // 即时模式构建一帧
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
