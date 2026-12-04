# need541 平台事实检索（2026-12-03）

侦察终报（need 541，只读；仓内路径前缀 R=/Users/coderstory/dev/DevDesk）

## 1. macOS
- 1.1【官方·已确认】`setFrame:display:`：frame 含标题栏；display=YES 表示立即向视图层级发 displayIfNeeded 全量重绘。逐帧驱动改用 NO 以免双绘，这是推测。https://developer.apple.com/documentation/appkit/nswindow/setframe(_:display:)
- 1.2【官方·已确认】`setFrame:display:animate:YES` 是 AppKit 原生平滑缩放，时长由 `animationResizeTime:` 决定（默认 0.20s/150px）。https://developer.apple.com/documentation/appkit/nswindow/setframe(_:display:animate:) ｜https://developer.apple.com/documentation/appkit/nswindow/animationresizetime(_:)
- 1.3【官方·已确认】`contentMinSize`/`minSize` 对用户拖拽与其余 setFrame… 强制，唯独豁免 `setFrame:display:` 和 `setFrame:display:animate:`。所以逐帧缩到 logo 尺寸不受 GLFW 设的最小尺寸钳制（R/EUI-NEO/3rd/glfw/src/cocoa_window.m:1328-1332）。https://developer.apple.com/documentation/appkit/nswindow/contentminsize
- 1.4【官方·已确认】`constrainFrameRect(_:to:)` 在 titled 窗每次上架或改尺寸时自动调用，只调高度，宽度与水平位置不变。https://developer.apple.com/documentation/appkit/nswindow/constrainframerect(_:to:)
- 1.5【一手+仓内·待验证】FullSizeContentView「只对带标题栏窗口生效，并 opt-in layer-backing」（SDK NSWindow.h:48）。逐帧 setFrame 每帧触发 NSWindowDidResize，EUI chrome 钩子随之每帧 euiChromeReapply（R/EUI-NEO/core/platform/window_effect_macos.mm:1048-1067）。与材质三档的交互没找到一手源。
- 1.6【官方·已确认】styleMask 可运行时改（10.6+）；「改 styleMask 可能重建视图层级」，SDK 头明示 borderless 与 titled 的顶层视图是不同子类。https://developer.apple.com/documentation/appkit/nswindow/stylemask-swift.property ｜NSWindow.h:341
- 1.7【一手·已确认】运行时改 mask 的副作用：
  - GLFW：「改 mask 会清空 first responder」（cocoa_window.m:1303-1304）、「清 Titled 会重置并禁用 title」（:1362-1364）。
  - SDL3：「setStyleMask 打乱 responder chain」（SDL_cocoawindow.m:597-607）、「加回边框后标题被清空」（:3058-3060）、「全屏 Space 过渡中改会永久卡死」（:3072-3075）。https://raw.githubusercontent.com/libsdl-org/SDL/main/src/video/cocoa/SDL_cocoawindow.m
  - 本仓教训：「每帧无条件 setStyleMask → 视图层级每帧重建、UI 全部点击失效（老板实测）」（window_effect_macos.mm:105-108）。
- 1.8【官方+一手·已确认】GLFW_DECORATED 创建后可改：window_guide 写明 GLFW_DECORATED 等五项「can be changed with glfwSetWindowAttrib」（since 3.3，glfw3.h:4149）。https://www.glfw.org/docs/latest/window_guide.html ｜https://www.glfw.org/docs/latest/group__native.html
  - Cocoa 实现只切 Titled|Closable↔Borderless 并 makeFirstResponder，不动 FSCV/Resizable（cocoa_window.m:1452-1472）。
  - 所以去标题栏就丢 FSCV，自绘壳三连（window_effect_macos.mm:595-607）要重挂。
- 1.9【官方·已确认】`applicationShouldHandleReopen:hasVisibleWindows:`：「每当 Finder 重新激活已运行 app（再次双击或经 Dock 激活）时发送」。
  - flag 表示 AppKit 是否找到可见 NSWindow（不含 NSPanel），最小化窗口算可见。
  - 默认行为只在无可见窗时走「新建无标题文档」；实现了则先于默认调用，返回 NO 则 AppKit 什么都不做。https://developer.apple.com/documentation/appkit/nsapplicationdelegate/applicationshouldhandlereopen(_:hasvisiblewindows:)
  - Qt 一手佐证「每次点 Dock 都发，与激活态/可见窗数无关」：qt/qtbase@dev e8801fbab1c2 qcocoaapplicationdelegate.mm:294-309。
- 1.10【一手·已确认】上游 glfw@92dcf4ce 的 GLFWApplicationDelegate 没有 reopen 方法，只有 ShouldTerminate/DidChangeScreenParameters/Will|DidFinishLaunching/DidHide（cocoa_init.m:397-451）。https://raw.githubusercontent.com/glfw/glfw/master/src/cocoa_init.m
  - 本仓 vendored 3.4.0 已被 fork 直接打补丁（R/EUI-NEO/3rd/glfw/src/cocoa_init.m:447-480 加 openFile/openFiles），加 reopen 方法同款可行。
- 1.11【一手·仓内·已确认】Dock reopen 的挂接本仓已有：
  - R/EUI-NEO/core/platform/tray_bridge.c:298-308 实现该方法（无条件置 g_show_requested、返回 YES）；:457 `[NSApp setDelegate:g_target]` 整体替换 GLFW delegate。
  - R/EUI-NEO/core/app/glfw_app_main.cpp:941-943 消费后走 showMainWindow（hiddenToTray→恢复、iconified→restore、可见→show+focus）。
  - 仅 eui_tray_init 成功才挂上（tray_bridge.c:447-499）。
  - 先例：cocos2d/cocos2d-js@master f1653cdf52ff SimulatorApp.mm:115-116,264-267（glfwGetCocoaWindow 后 setDelegate:self）。

## 2. Windows
- 2.1【官方·已确认】WM_ACTIVATE：WA_ACTIVE=「非鼠标点击方式激活」，WA_CLICKACTIVE=「鼠标点击激活」；鼠标点击激活另收 WM_MOUSEACTIVATE。https://learn.microsoft.com/en-us/windows/win32/inputdev/wm-activate
  - WM_MOUSEACTIVATE 定义为「光标在非活动窗口内且按下鼠标键时发送」，所以任务栏/Alt-Tab 激活不产生它。https://learn.microsoft.com/en-us/windows/win32/inputdev/wm-mouseactivate
  - wxWidgets 生产代码靠 WA_CLICKACTIVE 区分鼠标激活：wxWidgets@master b5c83e510433 src/msw/window.cpp:4678-4683。
- 2.2【二手·厂商文档·待验证】任务栏最小化：系统「通常发窗口消息」WM_SYSCOMMAND(0x0112)+SC_MINIMIZE(0xF020)，最小化按钮/窗口菜单/任务栏相同（AutoHotkey 官方文档）。https://www.autohotkey.com/docs/v1/lib/WinMinimize.htm ｜取码须 `wParam & 0xFFF0`：https://learn.microsoft.com/en-us/windows/win32/menurc/wm-syscommand
- 2.3【官方·已确认】WM_QUERYOPEN：「用户请求还原时发给 icon，返回 FALSE 可阻止还原」。https://learn.microsoft.com/en-us/windows/win32/winmsg/wm-queryopen 。三态的完整消息序没有官方明文，需 CI 探针。
- 2.4【官方·已确认】SetWindowPos 标志：
  - SWP_NOCOPYBITS「丢弃客户区全部内容」，否则保存拷回。
  - SWP_NOREDRAW「不重绘，应用自行 invalidate」；SWP_DEFERERASE「阻止 WM_SYNCPAINT」。
  - SWP_FRAMECHANGED「应用 SetWindowLong 新样式，尺寸不变也发 WM_NCCALCSIZE」，所以动画帧内不要带它（推测）。https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-setwindowpos
  - Win32 没有窗口尺寸缩放过渡 API：AnimateWindow 只作用于显示/隐藏。https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-animatewindow
- 2.5【官方·已确认】SetWindowLongPtr：「窗口数据有缓存，改后须调 SetWindowPos 才生效」，组合 NOMOVE|NOSIZE|NOZORDER|FRAMECHANGED。https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-setwindowlongptrw
  - Win11 圆角：设了 WS_THICKFRAME+WS_CAPTION 的 Win32 自动圆角，自定义框架须用 DWMWA_WINDOW_CORNER_PREFERENCE(33) opt-in。
  - DWMWA_BORDER_COLOR=DWMWA_COLOR_NONE 可去边框并保留圆角。https://learn.microsoft.com/en-us/windows/apps/desktop/modernize/apply-rounded-corners ｜https://learn.microsoft.com/en-us/windows/win32/api/dwmapi/ne-dwmapi-dwmwindowattribute
- 2.6【一手·已确认】参考实现：GLFW updateWindowStyles 重建 style 位，保客户区，再 SetWindowPos（FRAMECHANGED|NOACTIVATE|NOZORDER）。它会抹掉 EUI 自绘壳的样式补齐。R/EUI-NEO/3rd/glfw/src/win32_window.c:44-62,342-367 ｜R/EUI-NEO/core/window/window_backend.cpp:1214-1216
  - SDL3 WIN_SetWindowBordered 同款，另加 in_border_change 重入标记：SDL_windowswindow.c:1239-1253@0504f9331e01。
- 2.7【一手·已确认】vendored GLFW windowProc 用类级 wndproc（上游 win32_window.c:1286）。它只处理 WM_MOUSEACTIVATE(:559)、WM_SETFOCUS/WM_KILLFOCUS(:589-618)，WM_SYSCOMMAND 只滤 SC_SCREENSAVE/SC_MONITORPOWER/SC_KEYMENU(:620-647)，没有 WM_ACTIVATE 分支。R/EUI-NEO/3rd/glfw/src/win32_window.c:557-647
- 2.8【一手·仓内·已确认】本仓已有三层 GWLP_WNDPROC 子类：
  - R/EUI-NEO/core/platform/power_events_win.cpp:2-4,67-73
  - R/EUI-NEO/core/platform/ime_bridge.c:247-270
  - window_backend.cpp:1155-1245（「每层 CallWindowProcW 透传上一链」:898）
  - 坑：installChromeHitTest 重装或卸载时把 previousProc 直接写回 GWLP_WNDPROC（:1158-1166,:1227-1229），会抹掉后装的层。

## 3. 先例
- 3.1【一手·已确认】IINA（macOS 原生播放器）：迷你播放器是独立窗（MiniPlayerWindowController.swift:24）。切换时主窗 orderOut（PlayerCore.swift:792），回切时 mini orderOut（:886）。它用原生 `setFrame:display:animate:true` 做尺寸动画（:559,661）。iina/iina@develop faaf6750de24
- 3.2【转述·已确认】Zoom「floating thumbnail/mini window」：最小化主窗后留视频浮窗、可拖动、「点右侧箭头返回完整 Zoom 窗口」。读的是第三方镜像，原文 JS 渲染没读到。https://itsupport.ou.edu/TDClient/30/Unified/KB/PrintArticle?ID=3149
- 3.3【未命中】「同窗坍缩成 logo，任务栏/Dock 点击展开」没找到可核实的开源仓库级先例。可用的只有机制级先例：IINA（animate）、Qt/SDL3（运行时边框切换）、cocos2d-x 与本仓 EUI-NEO（GLFW+Dock reopen）。

## 4. 推荐与缺口
- 四问：
  - ①做：Dock 挂接点（1.11）和 Win32 子类先例（2.8）都是现成的。
  - ②复用：tray reopen→showMainWindow、chromeHitTest 子类、setWindowCaptionHitTestHandler（window_backend.cpp:1755）、glfwGetCocoaWindow/glfwGetWin32Window。
  - ③改造：showMainWindow 加「坍缩态→展开」分支；chrome WndProc 加 WM_ACTIVATE/WM_SYSCOMMAND 分支；帧循环加缩放驱动。
  - ④新写只剩动画驱动和 logo 态布局（兜底）。排除证据：GLFW 没有尺寸动画 API，glfwSetWindowSize 即时生效（上游 cocoa_window.m:1123-1124）；core::window 未见缩放接口。
- **推荐 A：同一窗口逐帧缩放，不改样式位，不切 decorated。**
  - mac 用 `setFrame:display:` 逐帧（或原生 animate:YES）；win 用 `SetWindowPos(SWP_NOACTIVATE|SWP_NOZORDER)`。
  - 任务栏按钮和 Dock 身份保持连续。
  - 整合成本（推测）：EUI-NEO core::window 加两平台文件 150-250 行，DevDesk 状态机与 logo 布局 100-150 行，另加测试。
- B 快照过渡不单列，作为 A 的降载兜底（逐帧改帧、内容贴快照不重排）。前提是 EUI 有截帧纹理缩放贴图能力，未探明。
- C 另开迷你窗淘汰：
  - 任务栏按钮由系统为显示中的窗口创建，主窗隐藏后按钮消失或换到 mini 窗。https://learn.microsoft.com/en-us/windows/win32/shell/taskbar-extensions
  - 用 WS_EX_TOOLWINDOW 避免的话就不进任务栏与 Alt-Tab。https://learn.microsoft.com/en-us/windows/win32/winmsg/extended-window-styles
  - 还要双 GL 上下文和状态同步。
  - 先例 Zoom/IINA 都是单内容窗，映射到多页 Router 主窗成本高。
- 逐条对照需求：
  - ①坍缩动画：mac 可落地（官方 API，本机可 POC）；win 可落地，闪烁待验证。
  - ②logo 态：mac 可落地（1.3/1.4 豁免最小尺寸）。缺口：titled 窗隐藏红绿灯后的实际最小尺寸要 POC；win 需放开 minimumWindowWidth 和 glfwSetWindowSizeLimits（WM_GETMINMAXINFO「尺寸将变时发送」https://learn.microsoft.com/en-us/windows/win32/winmsg/wm-getminmaxinfo ）。
  - ③可拖动：100% 覆盖。缺口：Win 标题区双击等于最大化（window_effect_macos.mm:1028），坍缩态须吞掉 WM_NCLBUTTONDBLCLK。
  - ④双击展开：100% 覆盖。
  - ⑤Dock 展开：可落地，已有 reopen 链，加分支即覆盖；无托盘宿主须补 vendored delegate（1.10）。任务栏展开：可落地但消息序待验证，用 SC_MINIMIZE 拦截加 WM_ACTIVATE(WA_ACTIVE) 双钩。缺口：若前台点击不发 SC_MINIMIZE，会退化成「先最小化、再点才展开」；logo 态下再最小化后的还原须显式展开（mac 默认不还原，1.9）。

**未探明项**
1. Win 任务栏三态的确切消息序（需 CI 或真机探针；SO 线索页 403 没读到）。
2. mac titled 窗隐藏红绿灯后的最小尺寸。
3. 逐帧 SetWindowPos 的闪烁程度，以及逐帧 setFrame 在材质三档下的重绘成本（POC）。
4. `animate:YES` 是否阻塞主循环。
5. EUI 截帧纹理缩放贴图能力。
6. Bitwarden 锁库缩窗、Windows Terminal quake 滑入两处同窗动画先例没核实成（GitHub 搜索 API 限流，raw 路径 404）。
7. Zoom「点任务栏图标返回完整窗」没有官方文本。
8. vibrancy 与逐帧 setFrame 的交互。

**工具调用**：26/35。仓内文件 12 个，约 1,800 行；外部页面与源文件约 35 个。
