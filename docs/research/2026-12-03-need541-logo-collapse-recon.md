# need541 主窗 logo 坍缩态——仓内现状侦察（2026-12-03，只读取证，不含方案）

路径根：`/Users/coderstory/dev/DevDesk`（`EUI-NEO/` 前缀 = 子模块）。标「推算」者为按源码公式手算，未实跑；本棒未构建、未跑测试、未启动 app。

**1 现状核对** —— 未交付、未试做过同类：DevDesk 历史关键词（坍缩/坍塌/mini mode|window/悬浮窗/logo 小窗/collapse to|shrink to logo）仅命中 5b166b29（主题色修复，无关）；src、docs/pool、docs/superpowers 仅 docs/pool/pool-report.html 自身文本命中；相邻改动只有侧栏 logo 尺寸（14eecba2、bb8c4737）；tests/probes/todo_collapse_probe.cpp、md_layout_collapse_probe.cpp 按文件名判为分组/布局折叠（未核读）。

**2 侧边栏顶部 logo**
- 绘制 src/app_sidebar.cpp:341-350：stack `app.sidebar.brand` position(0, topPad) size(kWidth, brandH)，:345-348 `drawDevDeskLogo(ui, "app.sidebar.brand.mark", (kWidth−logoSize)/2, (brandH−logoSize)/2, logoSize, …)`。
- 尺寸：折叠（侧栏宽 72，src/app_sidebar.h:19）logo=48（:293）、块高 56（:304）；展开（宽 200，app_sidebar.h:18）logo=max(40, 0.55×min(slotW, slotH))（:202-203、:292-297），slotW=200−2×16（spacingLarge=16，src/core/theme.cpp:57）=168 → 92.4，此时块高=logo+16、topPad/brandNavGap 各−4（:305-309）；topPad 三档 32/16/12（:267-285）；全屏侧栏 0 宽整树早退不画（:231）。
- 可点：否（brand stack 无 onClick :341-350；src/ui_kit/logo.cpp 无 onClick/hitTest/onPress/onHover，grep 零命中）。偏移（逻辑单位、相对客户区左上角，推算）：y 基准 bodyTop（:1077-1078、:1086-1088）=自绘壳启用时 40（src/app_titlebar.cpp:34-36；默认启用=customWindowChromeSupported() :38-43，回退缝 setCustomTitlebarMode :45-47），回退态=systemTitleBarInset（mac 30：src/core/window_layout_macos.cpp:19-22；win/posix 0：src/core/window_layout.h:125-128）。折叠瓦左上 (12, bodyTop+topPad+4)、中心 (36, bodyTop+topPad+28)，bodyTop=40 时三档中心 y=100/84/80；展开瓦左上 (53.8, bodyTop+36)、中心 (100, bodyTop+82.2)，bodyTop=40 时 (100, 122.2)（slotH≥168 即成立，最小窗 1000×640 仍成立）。
- mac 现有拖拽/双击区仅顶部 40pt 标题条带（x∈[0,138) 为钮区）：EUI-NEO/core/platform/window_effect_macos.mm:65-66、:314-328；logo 位于条带下方。

**3 主窗现状**
- 创建 API：EUI DSL——`DslAppConfig` 链式配置 src/main.cpp:1056-1095（windowSize :1061、minWindowSize :1063、maximized :1064、resizable(true) :1066、decorated :1073-1074、onCaptionHitTest :1077、windowEffect(Transparent) :1079、centerWindow :1081、tray(true) :1083）；底层 `core::window::createWindow(const WindowCreateRequest&)`（EUI-NEO/core/window/window_backend.h:12）；窗口后端=GLFW（EUI-NEO/CMakeLists.txt:32 默认，DevDesk 未设 EUI_WINDOW_BACKEND）。
- 标题栏：Windows=undecorated（GLFW_DECORATED hint，EUI-NEO/core/window/window_backend.cpp:1298）+自绘标题栏（WndProc 子类接管，:894-1176）；macOS=保留 Titled mask（decorated=true，main.cpp:1067-1072 注释）+原生红绿灯被 setHidden（window_effect_macos.mm:130-144）+NSView 覆盖层自绘钮/拖拽/双击（同文件 :50-66、:314-337）+内容延伸进标题栏（extendContentIntoTitleBar=true，src/module_settings/settings_config.cpp:434 → FullSizeContentView，window_effect_macos.mm:601）；无 WS_CAPTION（EUI core grep 零命中）。
- 最小尺寸：逻辑 1000×640（main.cpp:864-865）经 minWindowSizeForWorkArea（:906-907）→ 创建期 glfwSetWindowSizeLimits（window_backend.cpp:1400）；可缩放。
- 三档窗口效果接线：off/translucent/frosted（src/module_settings/settings_config.h:73-75、settings_ui_logic.h:46-48）→ applyWindowVisuals（main.cpp:1004、:1017）→ setClearColor（settings_config.cpp:421）/ setTitleBarAppearance（:427-435）/ setWindowEffect（:437）。
- 持久化：仅还原态尺寸+最大化标志——账本字段 logicalWidth/logicalHeight/maximized（src/core/window_geometry.h:10-13），退出时 saveWindowGeometryOnExit（main.cpp:932-950，atexit :372）写 windowRestoreWidth/Height/windowMaximized（:895-896、:940-942），启动 resolveWindowSizing 恢复（:872-927）；窗口位置不持久化（账本无 x/y，启动 centerWindow :1081）。

**4 叫前台入口**
- 收敛点：全部走 `app::requestShow()`（EUI-NEO/include/eui/app.h:156，实现 detail/dsl_app_impl.h:406）→ 主循环每帧 consumeShowRequest → `showMainWindow(window, windowState)`（EUI-NEO/core/app/glfw_app_main.cpp:946-947；restore+show+focus :218-220、:240-243）。
- 托盘左键：main.cpp:1093-1095 → executeTrayAction(ShowMainWindow)（:776）→ requestShow（:783）；导航类动作 src/app_assembly.cpp:363-383。
- 单实例二次启动：二次进程 notifyExistingInstance 后退出（main.cpp:963-972）；首实例 Win 监听线程 requestShow（src/platform/single_instance_win.cpp:75、:116）；带路径时经 secondInstancePathsNeedMainWindow 裁决（app_assembly.cpp:254、:271-275）。
- 文件关联/odoc：handleAppleEventOpenFile（main.cpp:593-605）→ armTrayForNotepadAssociation(path,"odoc")（app_assembly.cpp:319，函数体未读）+ dispatchFileOpen（:292）；注释口径=关联启动不抢隐藏（main.cpp:599-601）。
- 全局热键：toggleWindow「显示/隐藏窗口」Ctrl+Alt+D / Cmd+Shift+D（src/core/global_hotkey_actions.h:29）→ isMainWindowHidden ? requestShow : requestHide（main.cpp:1142-1148）。
- mac Dock 点击：applicationShouldHandleReopen（EUI-NEO/core/platform/tray_bridge.c:298-306，无条件置位）+应用级前置 activateIgnoringOtherApps（:534-542）→ eui_tray_consume_show_requested（:522-524）→ consumeTrayShowRequested（glfw_app_main.cpp:941-943）→ 同一 showMainWindow。
- window_visibility 仅查询：`bool mainWindowVisible()`（src/platform/window_visibility.h:32），调用方 src/app_fluid.cpp:135、src/home_anim_impl.cpp:68；子窗专用 requestWindowFocus（window_backend.h:50，notepad_module.cpp:93/:152）；Windows 任务栏点击无现有入口（见 5-⑦）。

**5 EUI-NEO fork 窗口能力**
- ① 运行时改位置尺寸：已有。setWindowPos/getWindowPos/setWindowSize（window_backend.h:38-43；GLFW 实现 window_backend.cpp:1519/1525/1533；屏幕坐标、客户区物理像素、左上原点）+ maximizeWindow/restoreWindow/iconifyWindow/windowIsMaximized/windowIsFullscreen（:136-143）；DevDesk 侧零调用。Windows 的 WM_GETMINMAXINFO 连程序化缩窗一起钳到最小尺寸、macOS AppKit 不钳（tests/probes/window_minmax_limits_macos_probe.cpp:5-16 记载）。
- ② 运行时改最小尺寸：缺失。minWidth/minHeight 仅创建期（EUI-NEO/core/window/window_types.h:42-43 → window_backend.cpp:1400）；window_backend.h:1-175 无运行时 API。
- ③ 运行时显隐标题栏/装饰：缺失公开 API。mac 仅内部切 styleMask（window_effect_macos.mm:101-128），:105-108 记 P0 教训「无条件调 setStyleMask: 会每帧重建视图层级→点击全失效」；Win applyWindowStyleFlags 只管 WS_EX_TOOLWINDOW/NOACTIVATE（EUI-NEO/core/platform/window_style.h:12-28、window_style_win.cpp:45-49），自绘壳安装补 WS_THICKFRAME（window_backend.cpp:905-910）；decorated 仅创建期 hint（:1298）。
- ④ 置顶：已有。setWindowAlwaysOnTop（window_backend.h:68；window_backend.cpp:1539）；DevDesk 用例 src/module_schedule/channels/fullscreen_channel.cpp:65。
- ⑤ 激活/焦点事件：子窗有、主窗无。onWindowFocusChanged（EUI-NEO/include/eui/dsl_app.h:440、app.h:70；GLFW 回调 glfw_app_main.cpp:276-282），「仅子窗装配；主窗恒空」（EUI-NEO/core/app/app_runner.h:20-21）；DevDesk 零使用；查询 windowIsFocused 仅 Windows 真实（window_backend.h:57-64）。
- ⑥ mac Dock 重开回调：已有（见 4）。
- ⑦ Win WM_ACTIVATE/WM_SYSCOMMAND 钩子：缺失（EUI core 两关键词零命中）。WndProc 子类化先例已有：自绘壳子类（window_backend.cpp:1156-1176；处理 WM_NCHITTEST :1014、WM_NCLBUTTONDOWN :1016、WM_GETMINMAXINFO :1042、WM_NCCALCSIZE :1066、WM_ENTERSIZEMOVE :1106、WM_EXITSIZEMOVE :1111、WM_SIZE/WM_MOVE :1114-1115，其余透传 :1132）、电源事件子类（EUI-NEO/core/platform/power_events_win.cpp:67-73）。
- ⑧ 逐帧驱动：已有。主循环 runFrame（EUI-NEO/core/app/main_window_runtime.h:40-84，deltaSeconds :68，anyAnimating 决定连续出帧 :57）；宿主每帧入口 core::ticker::pump（main.cpp:958-961，src/core/ticker.h:54）；requestUpdate（app.h:132）/requestFullPaint（app.h:265）/core::platform::requestFrame（main_window_runtime.h:132）；Windows 用户拖拽模态期主循环阻塞、仅活渲染回调出帧（window_backend.h:156-166）。
- ⑨ 根节点缩放变换：缺失。EUI-NEO/include 全量 grep `.scale(`/setScale/transform/zoom 零命中。
- ⑩ 双击事件：DSL 无 onDoubleClick/点击计数（include、core/dsl、core/app 零命中）；先例=平台层自计：Win WM_NCLBUTTONDOWN 掐表（window_backend.cpp:915-940，契约 window_backend.h:146-148）、mac NSView 覆盖层 clickCount>=2（window_effect_macos.mm:336-337）；DevDesk 侧标题栏双击 src/app_titlebar.cpp:51/:200、终端多击判定 src/module_terminal/terminal_page.h:150、terminal_page.cpp:717。

**6 EUI-NEO submodule** —— `git -C EUI-NEO status -sb`=`## main...origin/main`，工作区干净；相对 origin/main 领先 0/落后 0（按本地远端引用，未 fetch）；remote 仅 origin=coderstory/EUI-NEO（无名为 fork 的 remote）。HEAD 793f0ed（材质窗不透明度 API，need#560）、383df24、6113efc；DevDesk gitlink 记 383df24 → 子模块工作树比 gitlink 多 1 提交（不锁版本口径内）。

**7 测试/探针基建**
- 存放 tests/probes/*.cpp（57 源）；harness tests/probes/probe_harness.h：kSkipExitCode=77（:76）、显示能力探测（:146）+PROBE_SKIP_NO_DISPLAY、makeWindow（:271）、parseProbeArgs（:365）、pollOnce（:396）、windowLogicalSize（:405/:435）、click（:793）、queueKey（:808）、queueScroll（:822）、drag（:839）、walkElements（:869）、framesIntersect（:885）、assertNoEqualZOverlap（:899）、assertDrawnAbove（:959）。
- 写法先例 tests/probes/module_toggle_sidebar_probe.cpp（main :121、makeWindow :129、check lambda :214、侧栏宽 72/200 断言 :423/:439、几何 nearEq 断言 :395-416、onClick 非空断言 :416）；几何守卫套件 tests/probes/layout_guard_kit.h（boxOf :45、leafBoxes :57、findIds :62、contentWithinBottom :68、overlayAnchored :89、noOcclusion :117）；原生窗口态断言先例 window_minmax_limits_macos_probe.cpp:1-25（`_macos_probe` 后缀=仅 APPLE 编；经 nativeWindowInfo().platformWindow + objc_msgSend 读 NSWindow）。
- 截图：`--screenshot <png>` GL 帧回读（tests/probes/ring_probe.cpp:7；probe_harness.h FrameCapture :517、captureFramePng :645、captureIfRequested :659；变体注册 tests/CMakeLists.txt:776-783；依赖 libpng :712-723）。
- 注册：tests/CMakeLists.txt:550 DEVDESK_BUILD_PROBES、:551 DEVDESK_PROBE_SUBSET、:568 headless 子集、:755 LABELS "probe"；ui_driver 可执行 :848、13 条真窗场景 :920-933（SKIP_RETURN_CODE 77）；步骤词表 click/type/key/scroll/drag/wait/assert/screenshot/dump/quit（tests/ui_driver/driver_schema.h:66-67，无双击/移窗步骤）。
- CI：全局 DEVDESK_BUILD_PROBES="headless"（.github/workflows/ci.yml:29；口径 :20-28=runner 无 GUI 会话，只编/注册 3 条真无窗探针 mcp_e2e_probe/word_wrap_poc_probe/ui_driver_usage_error）；Windows job `windows`（:165-167，windows-2025）「构建+测试」:204-212 跑 `bash scripts/build-test-run.sh --release --no-run`，唯一 Windows 侧探针=font_metrics_probe headless（:224-232；:222 记 runner 建不了 3.3 Core 探测窗）。结论：现有 CI 不能承载需真窗口的 probe（tests/CMakeLists.txt:919 同口径）。

**未探明项** —— DSL 动画/过渡修饰器名（grep transition/animate/spring/tween 零命中）与 src/platform/reduced_motion.h API 签名；⑨「其它命名的变换」未排除；brand stack 是否拦截命中、drawDevDeskLogo 内部元素未读；主窗 iconify/焦点内部状态是否外露（glfw_app_main.cpp:288/:883 回调去向）；armTrayForNotepadAssociation 函数体；ci.yml mac job（:37-160）仅 grep；Windows 行为无实跑。

自报：工具调用 37 次（预算 45），Read 15 文件/1160 行（预算 50/3000），另 grep/git 输出约 1100 行；未用 codegraph_explore（按任务书）。
