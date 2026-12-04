# need541 主窗 logo 坍缩态——真机验证准备卡

- 池条目：need 541｜日期：2026-12-04｜性质：**验证准备文档（只写文档，未执行任何构建/测试）**
- 依据：设计 `docs/design/2026-12-03-need541-logo-collapse-design.md`、平台事实 `docs/research/2026-12-03-need541-logo-collapse-platform.md`、池 PRD/tech 卡（v4）、探针源码 `tests/probes/logo_collapse_win_probe.cpp`、`tests/probes/logo_collapse_probe_macos_probe.cpp`
- 覆盖裁决：D1~D11 全部（D1 不置顶 / D2 拖动位置展开即忘 / D3 最大化可收起还原 / D4 显示入口一律展开 / D5 减弱动态直切 / D6 不跨重启 / D7 反向请求挂起一条、同向忽略、动画期输入屏蔽 / D8 侧栏宽 0 入口不可用 / D9 Dock 图标点击展开 / D10 无标题栏不可缩放 / D11 外部激活含 Alt+Tab 一律展开）
- 本卡不含 Mac 本机执行（Mac 侧另有全量测试在跑，勿碰 build 目录）；Mac 探针命令只作对照记录（§1.6）
- 编号口径：`W-xx` = Windows 机执行项；`M-xx` = 老板人工走查项（双平台，非技术语言）

---

## 1. Windows 真机执行卡（给 Windows 机上的 AI 会话照跑）

### 1.1 前置：同步与构建

```sh
# 1) 同步远端（AGENTS.md §二：不锁 submodule 指针，取 fork/main 最新）
git fetch --all --prune
git pull --ff-only
git submodule update --init --remote -- EUI-NEO
git -C EUI-NEO log --oneline -1        # 记录实际 HEAD，写进证据 meta

# 2) 编探针（单目标；--target 必须配 --no-test）
bash scripts/build-test-run.sh --probes-on --target logo_collapse_win_probe --no-test --no-run

# 3) 编真 app（Debug 增量，不跑测试、不启动）
bash scripts/build-test-run.sh --dev --no-test --no-run
```

- 产物路径：`build/tests/logo_collapse_win_probe.exe`、`build/DevDesk.exe`（`tests/CMakeLists.txt:607-609` 平台门：`_win_probe` 仅 WIN32 编）。
- 会话必须**有真实桌面与任务栏**（本地控制台，或已解锁的 RDP 桌面）；无任务栏会话探针会以 77 跳过（`tests/probes/logo_collapse_win_probe.cpp:89-93`）。
- 探针需要操作者手点任务栏三次（外部输入，不可脚本化伪造）；AI 会话若无鼠标控制能力，**必须请机上操作者配合并在证据里注明「人工手点」**，不得把未手点写成 PASS。

### 1.2 探针运行命令（源码核实原文 + 路径修正）

**源码注释原文**（`tests/probes/logo_collapse_win_probe.cpp:11`）：

```
// 运行（Windows 机）：cd <build> && ./tests/probes/logo_collapse_win_probe
```

**核实结论：该路径已过期。** 探针由 `tests/CMakeLists.txt:575` 的 `probes/*.cpp` glob 生成目标，注册路径为 `<build>/tests/<probe 名>`（`tests/CMakeLists.txt:783`；Mac 实测产物同为 `build/tests/logo_collapse_probe_macos_probe`）。故实际运行命令为：

```sh
# 仓库根执行（图标字体等资源按 exe 所在目录定位，不依赖 cwd）
DEVDESK_PROBE_VISIBLE=1 bash .zcode/armory/evidence-capture.sh need541-win-probe -- \
  ./build/tests/logo_collapse_win_probe.exe
```

- `DEVDESK_PROBE_VISIBLE=1` 是硬前提（`tests/probes/probe_harness.h:261-263` + 探针 `:89-93`）；不带则 exit 77（`PROBE_SKIP`）。
- 探针自建窗口，标题 = `need541_logo_collapse_win`（`logo_collapse_win_probe.cpp:97`）。**手点时认这个任务栏按钮，不是 DevDesk 的按钮。**
- 三态录制每态 6 秒窗口（`:155`），共约 18 秒，需连续配合三次点击。

**预期输出骨架**（`:116-182`）：

```
[W4] min=max=72 锁尺寸
  PASS W4 程序化 setWindowRect 到 72x72 生效（min=max 等价锁尺寸）
[W3] 逐帧 setWindowRect 帧时（40 帧，min=72 生效）
  avg=<x>ms max=<y>ms
  PASS W3 平均帧时 ≤5ms（逐帧缩放可行）
[W1/W2] 任务栏三态手点录制（每态 6 秒窗口）
  阶段 1：请在 6 秒内点任务栏上本窗按钮...
    消息数=<n> WA_CLICKACTIVE=<0|1> SC_MINIMIZE=<0|1>
    0x.... 0x.... ...
  ...（阶段 2 额外打印「W1 前台点击是否发 SC_MINIMIZE = 是（E4 否决适用）/否（走激活路径）」）
  ...（阶段 3 只打消息数与序列，无 W1 行）
logo_collapse_win_probe: PASS        # 或 FAIL；exit 0 / 1
```

**退出码**：0 = 全部断言过；1 = 有 FAIL 或建窗失败；77 = 无可见会话/无任务栏（环境问题，不是产品红）。

**探针 FAIL 的读法（重要）**：`W2 任务栏点击激活应带 WA_CLICKACTIVE` 是「待证假设」的断言，阶段 2、3 都会检查（`logo_collapse_win_probe.cpp:172-175`，阶段 1 豁免）。若实测 `WA_CLICKACTIVE=0` 并导致末尾 FAIL，这表示**假设被证伪**（任务栏点击实际只发 `WA_ACTIVE`，不带 `WA_CLICKACTIVE`），不是发版红：整段输出原样入证据并回池，禁止改断言凑绿。

### 1.3 待真机验证检查单

| 编号 | 检查内容 | 操作步骤 | 证据采集 | 通过判据（一行） |
|---|---|---|---|---|
| W-01 | 探针自动断言总成（W4 锁尺寸 / W3 帧时 / W2 激活位） | 按 §1.2 跑探针并完成三次手点 | `output.log`（wrapper 自动落盘）+ 末行 PASS/FAIL | 输出无 `FAIL` 行、末行 `PASS`、exit 0；W3 `avg ≤5ms`、W4 终态 72×72 |
| W-02 | 任务栏 · 窗在后台 → 点任务栏按钮 | 阶段 1 的 6 秒内先点一下别的窗口（让探针窗退到后台），再点任务栏上 `need541_logo_collapse_win` 按钮 | 探针输出的阶段 1 十六进制消息序 + 截图 | 序列含 `WM_ACTIVATE` + `WM_SETFOCUS`，窗口被带到前台（真 app 场景下应同步展开） |
| W-03 | 任务栏 · 窗在前台 → 点任务栏按钮（是否发 SC_MINIMIZE） | 阶段 2 的 6 秒内点探针窗按钮 | 探针「W1 前台点击是否发 SC_MINIMIZE = 是/否」行 + 消息序 | 记录事实：发 `WM_SYSCOMMAND(SC_MINIMIZE)` = E4 否决钩子前提成立；不发 = 回池改路径（不判产品红，判假设） |
| W-04 | 任务栏 · 窗已最小化 → 点任务栏按钮 | 阶段 3 的 6 秒内确认探针窗处于最小化（阶段 2 若已把它最小化就直接用；否则先点最小化按钮），再点任务栏按钮 | 阶段 3 消息序（关注 `WM_QUERYOPEN` → `WM_ACTIVATE` → `WM_SIZE`） | 窗口被还原到前台；真 app 场景下应一并将 logo 态展开 |
| W-05 | 真 app 逐帧缩窗有无闪烁 / 撕裂 | 启动 `build/DevDesk.exe` → 双击侧栏 logo 收起，同时录屏 | 录屏（§1.4）抽 20~30 帧 + `devdesk.log` 两条状态行 | 240ms 内窗口矩形单调缩小，无白帧/黑帧/残影/边缘撕裂，终态 72×72 |
| W-06 | 最大化态：收起 → logo 态 → 展开还原链 | 主窗最大化 → 双击侧栏 logo → 双击小窗 | 收起/展开前后截图 + 窗口矩形测量（§1.4）+ 日志 | 展开后仍为最大化；点「还原」得到坍缩前的普通窗口矩形（±1 逻辑像素） |
| W-07 | D11 外部激活展开（Alt+Tab / Win+Tab） | logo 态 → Alt+Tab 切到别的应用 → 再切回 DevDesk（或 Win+Tab 选中后回车） | 录屏 + 日志「logo 坍缩：已展开」 | 只要不是窗内鼠标按下引发的激活，切回即展开；只激活不展开 = 失败 |
| W-08 | 显示入口接管（托盘 / 热键 / 二次启动 / 打开文件） | logo 态依次：托盘「显示主窗口」；`Ctrl+Alt+D`；再运行一次 `DevDesk.exe`；双击一个已关联的 `.md` | 每次操作截图 + 日志 + 文件是否打开 | 四路都展开且不丢请求（打开文件在展开后的主窗呈现）；展开态下四路行为与旧版一致 |
| W-09 | D7：动画期点任务栏 / 外部激活挂起一条 | 双击 logo 收起后 240ms 内连点任务栏按钮 3 次 | 录屏 + 日志时间线 | 收起动画不中断；结束后只补一次展开；无重复动画、无卡中间帧 |
| W-10 | logo 态外观 / 不可缩放 / 圆角阴影保留 | logo 态下：找标题栏与窗口钮；拖四边；观察圆角与阴影；看任务栏按钮与运行指示 | 截图（含窗口边缘特写）+ 任务栏截图 | 无标题栏/无窗口钮；拖边缘尺寸不变；Win11 圆角(8)与系统阴影在（A-3 成立），否则记缺陷 |

### 1.4 证据采集法（Windows）

- 探针输出：`bash .zcode/armory/evidence-capture.sh need541-win-probe -- ./build/tests/logo_collapse_win_probe.exe` 自动生成 `evidence/<YYYYMMDD>-need541-win-probe/output.log` 与 `meta.txt`（含 rc）。证据目录已 git-ignore。
- 截图（PowerShell，存到同一证据目录）：

```powershell
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
$dir="$PWD\evidence\20261204-need541-win-probe"
New-Item -ItemType Directory -Force $dir | Out-Null
$b=[System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$bmp=New-Object System.Drawing.Bitmap $b.Width,$b.Height
$g=[System.Drawing.Graphics]::FromImage($bmp)
$g.CopyFromScreen($b.Location,[System.Drawing.Point]::Empty,$b.Size)
$bmp.Save("$dir\shot.png"); $g.Dispose(); $bmp.Dispose()
```

- 录屏：有 ffmpeg 用 `ffmpeg -f gdigrab -framerate 60 -i desktop -t 3 "$dir\collapse.mp4"`；无则 `Win+G` 录屏，事后抽帧。
- 逐帧连拍（不依赖录屏）：把上段截图逻辑包进 30 次循环（间隔 20ms），落 `frame-00.png … frame-29.png`。
- 日志：`Get-Content "$env:USERPROFILE\DevDesk\logs\devdesk.log" -Tail 200 -Encoding UTF8 | Tee-Object "$dir\app-log.txt"`（路径定义 `src/core/paths.cpp:143`；关键行：`logo 坍缩：进入 logo 态` / `logo 坍缩：已展开` / `logo 坍缩：主窗句柄未就绪`，`src/app_logo_collapse.cpp:115,175,192`）。
- 窗口矩形测量（判断 ±1 逻辑像素，PowerShell P/Invoke）：

```powershell
Add-Type @"
using System;using System.Runtime.InteropServices;
public struct R{public int L,T,Rr,B;}
public class W{[DllImport("user32.dll")]public static extern bool GetWindowRect(IntPtr h,out R r);}
"@
# 用法：$p=Get-Process DevDesk; $r=New-Object R; [W]::GetWindowRect($p.MainWindowHandle,[ref]$r); "$r.L,$r.T,$($r.Rr-$r.L),$($r.B-$r.T)"
```

### 1.5 结果回单格式（Windows 侧）

- 每个 W 项一行：`W-01 通过/不通过/环境跳过｜证据：evidence/…/output.log；一句话现象`。
- 探针假设证伪（W-03 `SC_MINIMIZE=否` / W-02 `WA_CLICKACTIVE=0`）单独列「假设记录」，不算通过项也不算产品缺陷。
- 新增缺陷按 `BUG-<n>`（现象 / 关联 F-ID / 证据路径）入池，未到终态则迭代不可关闭。

### 1.6 对照：mac 侧探针命令（只记录，本轮不跑）

**源码注释原文**（`tests/probes/logo_collapse_probe_macos_probe.cpp:9-11`）：

```
// 运行：DEVDESK_DATA_ROOT=/tmp/devdesk-541-probe cd <build> &&
//      ./tests/probes/logo_collapse_probe_macos_probe --screenshot /tmp/need541-logo.png
```

同样受 `probes/` 路径过期影响，实际产物在 `<build>/tests/`；该探针默认隐藏建窗（`request.visible = probe::probeWindowVisible()`，`:133`），`--screenshot` 走进程内 glReadPixels，不依赖屏幕录制权限，且"起点帧"另存为同路径 `.orig.png`。

---

## 2. 老板人工走查清单（双平台，非技术语言）

### 2.1 走查前准备

- 打开 DevDesk 主窗，侧栏处于展开（宽 200）状态；准备一个记事本/浏览器窗口用来遮挡。
- 需要改系统设置的两项先记住位置：Windows「设置 > 辅助功能 > 视觉效果 > 动画效果」；macOS「系统设置 > 辅助功能 > 显示 > 减少动态效果」。
- 每项按「做一遍 → 看是不是预期」打勾；不符合就记下现象（截图/一句话），不用管技术原因。

### 2.2 D1~D11 逐条

| 编号 | 裁决 | 怎么操作 | 预期看到什么 |
|---|---|---|---|
| M-01 | D1 不置顶 | 双击侧栏 logo 收起 → 打开浏览器盖住它 | logo 小窗被盖住/被遮住，不浮在最上层；从任务栏/Dock/托盘能重新展开找回 |
| M-02 | D2 拖动位置展开即忘 | 把 logo 小窗拖到屏幕右下角 → 双击展开 → 再双击侧栏 logo 收起 | 展开回坍缩前原位与尺寸；再次收起时 logo 出现在侧栏 logo 原位，不是右下角 |
| M-03 | D3 最大化可收可还 | 主窗最大化 → 双击侧栏 logo 收起 → 双击小窗展开 → 点「还原」 | 收得起；展开后仍是最大化；再还原得到最大化之前的普通窗口大小 |
| M-04 | D4 显示入口一律展开 | logo 态依次试：托盘「显示主窗口」、热键（Win `Ctrl+Alt+D` / mac `Cmd+Shift+D`）、再启动一次程序、双击一个关联文件 | 每次都是展开（热键不把窗口藏起来），文件在展开后的主窗里打开、不丢 |
| M-05 | D5 减弱动态直切 | 开系统「减少动态效果/关闭动画效果」→ 双击 logo → 双击小窗；再关掉开关重试 | 开时：瞬间变成小窗、瞬间展开，无 240ms 过渡；关时：动画恢复 |
| M-06 | D6 不跨重启 | 停在 logo 态直接退出程序 → 重新打开 | 启动就是完整展开窗口，不是小窗；窗口回到默认位置 |
| M-07 | D7 动画中触发 | 双击 logo 收起后立刻（0.2 秒内）连点任务栏/Dock 图标 3 次；另试收起过程中再双击 logo | 收起不被打断，结束后只自动展开一次；连点不会多次展开；收起中双击无反应（输入被屏蔽） |
| M-08 | D8 侧栏宽 0 | 进入全屏（侧栏隐藏） | 看不到 logo，也就无法触发收起；退出全屏后功能恢复 |
| M-09 | D9 图标点击展开 | logo 态点任务栏按钮（Win）/ Dock 上的 DevDesk 图标（mac） | 一律展开；Windows 前台点击也是展开，不是最小化 |
| M-10 | D10 无标题栏不可缩放 | 观察 logo 小窗：找标题栏、关闭/最小化钮；拖四条边；按住窗内任意处拖动 | 没有标题栏和窗口钮；拖边缘大小不变；按住任意位置都能拖走整个小窗；悬停有底色、按下变浅绿并轻微缩小回弹 |
| M-11 | D11 外部激活展开 | logo 态用 Alt+Tab / Cmd+Tab 切到别的应用，再切回 DevDesk | 切回来就展开，不停留在小窗；展开态下 Alt+Tab 行为与以前一样 |

### 2.3 Mac 补充项

| 编号 | 项目 | 怎么操作 | 预期看到什么 |
|---|---|---|---|
| M-12 | Dock 图标点击展开（D9） | logo 态点 Dock 上的 DevDesk 图标；再在展开态点一次 | logo 态点 = 展开；展开态点 = 系统默认，不发生变化 |
| M-13 | Dock 最小化缩略图 | logo 态把窗口最小化 → 点 Dock 上的窗口缩略图；再点 Dock 应用图标 | 点缩略图 = 回到 logo 小窗原样（不展开）；点应用图标 = 展开 |
| M-14 | 三档材质小窗观感 | 设置里窗口效果依次切「关闭（默认）/ 半透 / 磨砂（Mica）」，每档收起一次；再切浅色/深色主题 | 小窗都有底板、不是透明空洞；留白看得见；主题切换颜色即时跟随；磨砂档小窗不发灰、不过实（异常就记现象） |
| M-15 | macOS 15+ 边缘平铺行为 | 把 logo 小窗拖到屏幕左/右/上边缘并停留 | 不应触发系统平铺/分屏/全屏；若触发了，记下系统版本与现象 |
| M-16 | 减弱动态效果（mac 细节） | 系统设置 > 辅助功能 > 显示 > 打开「减少动态效果」；收起/展开各一次；程序不重开直接关掉该开关再试 | 开时 0ms 直切，按压缩小回弹也取消（只保留换色）；关掉开关后立即恢复动画 |

### 2.4 回单口径

- 每项给「通过 / 不通过 + 一句话现象」，不通过附截图或录屏文件名。
- 走查结论只认实操：未做的项标「未走查」，不得默认通过。
