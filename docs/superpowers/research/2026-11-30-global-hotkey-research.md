# 全局快捷键系统——外部事实调研（need 556 L 级流程第一环）

- 日期：2026-11-30。角色：researcher（纯只读调研）。
- 起点：`docs/superpowers/research/2026-10-30-global-hotkey-capability.md`（已读，其中已证事实直接引用，未重查）。
- 结论标注：**已验证**（官方文档/SDK 头文件一手文本或实测）/ **推断**（API 性质推演）/ **待验证**（缺权威文本，给验证锚点）。

## 缺口 A：双平台冲突检测语义

### A1. Win（已验证，一手：learn.microsoft.com RegisterHotKey 官方页正文 + 本机 MinGW winerror.h）

1. **冲突 = 注册即知，返回 0 + GetLastError = ERROR_HOTKEY_ALREADY_REGISTERED（1409）**（winerror.h:1188）。官方原文：「Typically, RegisterHotKey also fails if the keystrokes specified for the hot key have already been registered for another hot key.」**例外**：OS 预置热键（如 PrintScreen→截图工具）可能被前台窗口应用覆盖注册（Learn 页 Remarks #603）。→ 已验证
2. **hWnd=NULL 合法**：WM_HOTKEY 投递到调用线程消息队列，「must be processed in the message loop」（Learn 页 hWnd 参数段 #569）；匹配命中时系统按窗口/线程投递 WM_HOTKEY（Remarks #605）。→ 已验证
3. 同 hWnd + 同 id 重复注册 = 新热键替换旧热键（Win2003+ 语义，Remarks #609）。→ 已验证
4. id 分段：应用 0x0000–0xBFFF；共享 DLL 0xC000–0xFFFF（GlobalAddAtom 获取，Remarks #608）。→ 已验证
5. **F12 永远保留给调试器，不应注册**（Remarks #607）。→ 已验证
6. MOD_NOREPEAT：按住不触发重复 WM_HOTKEY（Remarks #612）。→ 已验证
7. 注销 = UnregisterHotKey(NULL, id)；配套常量 ERROR_HOTKEY_NOT_REGISTERED（1419，winerror.h:1198）。UnregisterHotKey 官方页本轮不可达，其"未注册时失败/线程退出自动清理"行为标**待验证**（POC 补）。
8. **RegisterHotKey(NULL, 探测id, fsModifiers, vk) 探测法可行**：失败路径统一为返回 0 + 1419/1409 错误码，NULL hWnd 合法（基于 1/2，契约层面成立）。**局限（推断）**：探测-正式注册间存在 TOCTOU 竞态，正式注册失败仍须走 1409 分支。
9. 应用内冲突域（第二冲突域）：OS 不感知应用内快捷键绑定（GLFW 应用内绑定与 OS 无交集），DevDesk 应用内既有绑定冲突需自建注册表检测（**推断**，方案层落）。

### A2. mac（基于 macOS 10.15 SDK 头文件一手文本；Apple 文档官网 robots.txt 拒绝自主抓取 → 官网语义段不可达）

1. **Carbon RegisterEventHotKey：注册期只能机器检测同进程重复；跨进程重复注册默认不报错**。官方 SDK 头文件原文（CarbonEventsCore.h:146-154）：「Returned from RegisterEventHotKey when an attempt is made to register a hotkey that is already registered in the **current process**. (**Note that it is not an error to register the same hotkey in multiple processes.**) Also returned if an attempt is made to register a hotkey using the **kEventHotKeyExclusive** option when another process has already registered the same hotkey with the kEventHotKeyExclusive option.」常量 `eventHotKeyExistsErr = -9878`。→ 已验证（SDK 头文件镜像，一手文本）；**跨 app 冲突 = 不可机器检测**（除非双方都走 kEventHotKeyExclusive，需双方配合，不普适）。
2. **NSEvent.addGlobalMonitor：观察型，无注册期冲突检测概念，不能抢占**。官方 SDK 头文件注释（NSEvent.h addGlobalMonitor 区块）：「receives **copies** of events… you can **only observe** the event; you cannot modify or otherwise prevent the event from being delivered to its original target application」「Key-related events may only be monitored **if accessibility is enabled** or if your application is trusted for accessibility access (AXIsProcessTrusted)」「your handler will not be called for events that are sent to your own application」。注销 = removeMonitor:。→ 已验证（SDK 头文件镜像）
3. **CGEventTap**：官方页 robots 不可达 + SDK 镜像路径 404×3，权威文本未取到，结论为**推断**：tap 为事件流插入点（系统级可监听全部进程），kCGEventTapOptionDefault=活动 tap 可改/吞事件（原理上可抢占），kCGEventTapOptionListenOnly=仅观察；tap 不是"热键注册"接口，**无注册期冲突检测**；运行时自行比对键流可做检测，但不产生"谁占用了该组合"的权威答案。→ 待验证（真机）
4. mac 综合口径：注册期机器检测仅覆盖**同进程重复**（Carbon）；跨 app 冲突注册期不可知 → 产品面只能给"与自身绑定冲突"的硬提示，跨 app 冲突靠运行时行为暴露 + 文档告知（这是平台能力边界，非实现缺陷）。→ 已验证（推导自 1/2，见 PM 输入要点节）

## 缺口 B：键位录制控件模式

### B1. 竞品交互参照（≥3 家，含失败记录）

- **VS Code**（官方文档 getstarted/keybindings，已精读）：「Detecting keyboard shortcut conflicts」节——同快捷键映射多命令时 UI 列出冲突并引导调解；Configure Keybinding 入口（右键命令→配置）；`when` 条件谓词，多规则**首个匹配生效**；系统级触发（扩展）忽略 when。**已验证**
- **PowerToys Keyboard Manager**（learn.microsoft.com，部分抓取）：确认含"重映射快捷键打开 URI / 应用专属快捷键"节，正文截断未取全；Win 系录制控件范式为 "Type key" 捕获框（**推断**泛化）。
- **espanso / Raycast / Alfred**：官方站点均 404 不可达（网络）。espanso 触发器为**文本输入触发**而非全局热键（按产品定义推断），不适用作热键录制参照。
- **通用交互模式归纳**（VS Code 已验证；其余为推断泛化）：a) **按下即捕获**——录制态任意按键组合直接回显；b) **修饰键实时高亮**（按到修饰键即反白预览）；c) **退格/右键清除**；d) **Esc 取消回到旧值、Enter 确认**；e) **无效组合拦截**（单键无修饰、Win 侧 F12）即时报错；f) **冲突即时提示**（注册周期检测到冲突即红字，允许取消/覆盖）。

### B2. EUI-NEO input 组件 keydown 级捕获能力（已验证，判定：录制控件无需新上游能力）

- `EUI-NEO/components/input.h:262`（仓内 submodule，DevDesk 构建用副本；上级 `../EUI-NEO` sibling 同构但行号偏 −23，勿混引）`hit.onKeyEvent(...)`：用户回调**先于内置编辑**执行（:263 注释「用户 passthrough 先于内置编辑：返回 true 已消费，跳过内置处理」，:264-265 `if (onKeyEvent && onKeyEvent(event)) return true;`）→ 任意按键（含会被内置编辑消费的组合）都可在内置处理前截获并消费。
- KeyEvent 字段齐全（`EUI-NEO/core/input/input_types.h:63-72`）：`key`（InputKey 枚举）、`action`（Press/Repeat/Release）、`modifiers`、`scanCode`；`isDown()` = Press||Repeat（:69-71）。input.h:267-268 对非 down 事件直接 return false——录制只看按下，够用。
- `KeyModifiers`（`EUI-NEO/core/input/input_types.h:46-61`）：control / shift / alt / super / capsLock / numLock 六位（:47-52）+ `shortcut()`（mac=super、其余=control，:54-60）→ 「Ctrl+Shift+X」式完整回显字段齐全。
- **明确判定：录制控件不需要新上游能力**（推断仅限两个小项：InputKey→显示名映射表需自建；仅焦点内投递，录制控件为模态弹窗时焦点约束天然满足）。input 组件已提供 keydown 级透传 + 完整修饰键字段；唯一的新上游能力 = 热键缝本身（缺口 C，结论不变）。

## 缺口 C：EUI-NEO 热键缝 API 形状（全部为建议/推断，逐条标注）

> 风格参照：已证事实 window_input_backend.cpp:238（GLFW key callback 单入口）+ dsl.h:750（元素级回调）。平台拆分对齐 DevDesk 平台隔离规则（头文件平台无关接口 + `*_win.cpp`/`*_macos.cpp` 实现拆文件）。

```cpp
// —— 平台无关头文件（建议放 EUI-NEO core 或 app 层）——
struct HotKey { int key; uint32_t modifiers; };          // 平台无关键码/修饰键位掩码，接口层做 Win VK <-> mac keycode 映射（推断：映射表在 *_win.cpp/_macos.cpp 内各自私有）
using HotKeyHandler = std::function<void(const HotKey&)>; // 对齐 EUI-NEO 既有回调风格（建议）
class GlobalHotKey {                                      // 平台无关接口（建议）
 public:
  virtual ~GlobalHotKey() = default;
  virtual bool registerHotKey(const HotKey& hk, HotKeyHandler cb) = 0; // false=失败（Win 可查 1409 冲突）
  virtual bool unregisterHotKey(const HotKey& hk) = 0;
  virtual bool isAvailable(const HotKey& hk) = 0;         // Win=探测法（A1.8）；mac=仅同进程表查（A2.4）
};
// *_win.cpp：RegisterHotKey(NULL, id, mode, vk) + 线程 WM_HOTKEY 消息泵转回调
// *_macos.cpp：首选 addGlobalMonitor(KeyDownMask)（需辅助功能权限）；RegisterEventHotKey 为免权限备选
```

要点（均建议/推断）：
1. 回调线程：Win 热键贴注册线程消息队列、mac monitor 回调在主 RunLoop → 两平台回调都落主线程/主循环，与 EUI-NEO 事件模型天然一致（推断，实现期确认）。
2. Win 侧 id 仓库由实现内部维护（应用段 0x0000–0xBFFF），键空间→id 不暴露给调用方（建议）。
3. **接口必须同时提供应用内冲突域**：DevDesk 已有应用内绑定（Terminal CmdF、todo Shortcut+↓、markdown ?），录制时先查应用内注册表再查 OS（建议；应用内注册表 = DevDesk 自建 map，A1.9）。
4. mac 权限：接口提供 `accessState()` 查询 + DevDesk 设置页授权引导（建议）。
5. Win isAvailable/registerHotKey 依赖线程关联（A1.2），实现内部保证线程一致（建议）。
6. DevDesk 对接：platform 层依赖 core（Result<T> 既有约定），热键事件经 core 事件总线转发 module_*；module_* 间不互依赖的既有规则不受影响（建议，落地阶段定）。

## 给 PM / PRD 的输入要点

1. **两平台冲突提示能力分叉（平台能力，非缺陷）**：Win 可对"组合已被其他应用占用"给确定性硬提示（1409）；mac 只能提示与自身绑定的冲突，跨 app 冲突注册期不可知 → PRD 冲突提示文案/交互必须分平台设计。
2. **mac 必备交互：辅助功能权限引导**（系统设置→隐私与安全性；AXIsProcessTrusted）：addGlobalMonitor 未授权时键事件不投递；免权限备选 RegisterEventHotKey 但限制组合键形态。产品需首次启用引导 + 降级路径（推断）。
3. 录制控件交互对齐 VS Code 范式：按下即捕获 / 修饰键高亮 / 退格清除 / Esc 取消 / Enter 确认 / 冲突即时提示 + 覆盖选项。
4. Win 侧 F12 禁作热键（调试器保留）；抢占 OS 预置热键（PrintScreen 类）在 Win 上被允许但行为受前台窗口影响，产品不应依赖。
5. mac 上"同名组合多 app 并存"是默认行为——若 DevDesk 与 Raycast/Alfred 等撞键，双方都能注册，触发表现取决于系统事件分发，需真机验证后以文档告知用户（推断，跨平台行为待 POC）。

## 来源清单

| # | 来源 | 取用状态 |
|---|------|---------|
| 1 | learn.microsoft.com .../nf-winuser-registerhotkey（官方） | 已抓取正文，精读 |
| 2 | 本机 MinGW `D:\software\msys64\mingw64\include\winerror.h:1188/1198`（一手常量） | 已读 |
| 3 | macOS 10.15 SDK CarbonEventsCore.h（raw.githubusercontent.com/phracker/MacOSX-SDKs，L146-159） | 已抓取，精读（官方头文件一手文本，镜像源） |
| 4 | 同上 NSEvent.h addGlobalMonitor 注释区 | 已抓取，精读 |
| 5 | UnregisterHotKey 官方页 | **不可达**（网络） |
| 6 | developer.apple.com 全站文档 | **不可达**（robots.txt 拒绝自主抓取，附原文证据） |
| 7 | CGEventTap.h / CGEventTapCreate | **不可达**（robots + 镜像 404×3），结论降级为推断 |
| 8 | code.visualstudio.com/docs/getstarted/keybindings | 已抓取，精读 |
| 9 | learn.microsoft.com .../powertoys/keyboard-manager | 部分抓取（标题节） |
| 10 | espanso.org / manual.raycast.com / alfredapp.com | **不可达**（全 404） |
| 11 | EUI-NEO components/input.h:262-269、core/input/input_types.h:46-72（仓内 submodule） | 已读，精读 |

## 遗留 / 待办

- UnregisterHotKey 官方文本 + 线程退出自动注销行为（POC 验证）。
- mac kEventHotKeyExclusive 跨进程独占投递行为真机验证（macOS 27 环境）。
- CGEventTap 结论真机验证。