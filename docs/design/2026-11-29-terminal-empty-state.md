# 终端「零会话」空态重设计（need#511）

- 池条目：need 511（老板 2026-11-29 两条令合并：①「打开软件的时候，不要默认打开一个终端，默认一个都没」②「会有终端会话 +新建会话 这个 UI 重新设计一下，也就是一个终端都没创建的显示内容」）
- 角色：ui-ux-designer｜日期：2026-11-29｜范围：仅终端桌面页空态（层 6）；不改会话后端、不改工具栏、不改网页终端、不动 EUI-NEO
- 配套 demo：`docs/design/2026-11-29-terminal-empty-state.html`（自包含单文件，三变体 + 130% 字号档，仅视觉校准，不是实现蓝图）
- 上位基准：`docs/design/2026-11-07-全站卡片设计基准.md`（字级/锚点链/R6 形态红线）、`docs/design/2026-11-07-dialog-standard-design.md`（间距选档/token 实值）、`docs/design/2026-11-25-need452-terminal-dir-list-design.md`（目录点选弹层与路径截断既有口径）

---

## 1. 设计目标与用户场景

### 1.1 为什么这张空态重要

- 现状：进终端页即自动建第一个会话（`src/module_terminal/module_terminal.cpp:188` `onPageEnter()` → `ensureBackend()` → `startSessionAsync()`），空态**从未被用户看到过**。
- 本次关闭自动建会话（`onStart`/`onPageEnter` 不再建会话）后，**空态成为用户进终端页的默认第一印象**：每次冷启动、每次回到终端页且无会话时都是它。它不再是一个罕见的兜底页，而是终端页的「首页」。
- 现空态（`src/module_terminal/terminal_page.cpp:1415-1448`，层 6）：24px 图标 + 一行「没有终端会话」+ 一行裸文字链「+ 新建会话」，三件散件垂直居中，**没有任何容器、没有主操作权重、不暴露已有的常用目录能力**（用户必须再点一次才看到目录列表）。老板要的「重新设计」= 把这张页从「占位」变成「一张能直接开干的启动台」。

### 1.2 用户场景（三个真实触发）

| 场景 | 用户意图 | 空态必须支持的路径 |
|---|---|---|
| S1 冷启动进终端 | 「我要开个终端干活」 | 一次点击 = 一个会话（默认目录），零思考 |
| S2 多套代码切换 | 「今天在 B 项目，不在默认目录」 | 常用目录直接列出，一次点击进入指定目录 |
| S3 上一次会话崩了 | 「重试 / 换个目录重开」 | 失败覆盖卡（层 7）保留，关闭后干净回到空态 |

### 1.3 设计原则（本卡的三条硬口径）

1. **一个视觉锚点 + 一条动作链**：图标底 + 标题是唯一视觉锚点（600 字重唯一处），其余全 400；动作从「主按钮」到「目录行」到「页脚辅助链」权重递减，纵向一条线，不做左右两坨。
2. **把已有的能力搬到第一屏**：`settings_.startupDirs`（need#452）已在，空态直接把前 3 条列为可点行，不再藏在弹层背后。
3. **不动既有语义**：主按钮 = 工具栏「＋ 新建」左段（默认目录直达）；目录行 = 既有弹层行的同一语义；`term.empty.new` 节点 id 保留（UI driver 场景 `tests/ui_driver/scenes-dev/dev241-terminal-v2.json:52` 仍在等这个 id）。

---

## 2. 事实基线与复用清单

| # | 事实 | 锚点 |
|---|---|---|
| 1 | 页面内容区 = 窗宽 − 侧栏（展开 200 / 折叠 72 / 终端全屏 0）；页高 = 窗高 − 标题条 40 | `src/app_sidebar.h:18-19`、`src/app_sidebar.cpp:134-140`、`:1097-1102` |
| 2 | 终端页内容区（空态坐标原点）= 工具栏下缘：`gridTop = kToolbarH = 44`，`bodyH = screen.height − gridTop` | `src/module_terminal/terminal_page.cpp:107`、`:312-313` |
| 3 | 最小窗 1000×640、初始窗 1600×1000（逻辑） | `src/main.cpp:955-964` |
| 4 | 卡片半透唯一来源 `ui_kit::cardPanel` → `glassFill`（亮 0.94α 绿染 / 暗 0.98α）+ `glassBorder` + `glassShadowColor` | `src/ui_kit/card.h:38-45`、`src/ui_kit/glass.h:20-52` |
| 5 | 按钮三态 helper（Primary=primary/primaryHover/primaryPressed，radius 10，字 14） | `src/ui_kit/button.cpp:34-52`、`:76-107` |
| 6 | 目录行既有形态：36 高、圆角 6、透明底 / hover / primarySoftBg，文件夹图标 14、路径 13、默认徽标 40×18 | `terminal_page.cpp:1645-1690` |
| 7 | 路径省略 `elidedPathForDisplay`（`~` 前缀 → 首段+…+末 2 段 → Ellipsis 兜底） | `src/module_terminal/terminal_dir_menu.cpp:46-74` |
| 8 | 弹层几何 `dirMenuGeometryAbove`（宽 320、向上翻转、顶缘钳 ≥12） | `terminal_dir_menu.cpp:28-38` |
| 9 | 目录上限 12 条 | `src/module_terminal/terminal_settings.h:32` |
| 10 | 新建会话 API：`startSessionAsync()`（默认目录）/ `startSessionAsyncAt(path)`（指定目录，`""`=主目录） | `terminal_session_controller.h:94-96` |
| 11 | 「管理常用目录…」跳设置并滚动：`pendingScrollToDirs_ = true; openSettings();` | `terminal_page.cpp:1730-1740` |
| 12 | 快捷键修饰键文案唯一来源 `core::platform_info::shortcutModifierLabel()`（mac「⌘」/ Win「Ctrl」） | `src/core/platform_info.h:16-18` |
| 13 | 字号缩放唯一入口 `core::theme::scaled()` / `fontScale()`（令牌已乘过，勿双乘） | `src/core/theme.h:123-142` |

**图标码点（Font Awesome，沿用页内既有常量）**：fa-terminal `0xF120`（`:132`）、fa-folder `0xF07B`（`:135`）、fa-house `0xF015`（`:136`）、fa-ellipsis `0xF141`（新引用，无新图标字体）。

---

## 3. 页面级构图

### 3.1 构图三问

| 问 | 答 |
|---|---|
| ① 滚动模型对吗 | 对。终端页外壳不滚（工具栏 44 固定）；空态是一张定宽定高的居中卡，**自身不滚**、内容区也不产生滚动。窗口高度不足的情形由 130% 档预算封死（§9），不引入滚动。 |
| ② 有无大段无效空白 | 无。卡内四段（锚点 / 主按钮 / 常用目录 / 页脚）全部挂内容，卡宽 440 恒定、超宽窗口两侧留白对称，不做 space-between、不做弹性空列。 |
| ③ 密度与权重 | 高频信息（标题、主按钮）在上，次级（目录行）在中，辅助（页脚）在下；字重只有 600（标题、分组头）与 400（其余）两档；同视口唯一主色块 = 主按钮。 |

### 3.2 ASCII 构图（变体 ②，n=3）

```
终端页内容区（原点 = 工具栏下缘；w = 页宽，h = bodyH）
┌──────────────────────────────────────────────────────────────┐
│                    ┌──────── 空态卡 440 ────────┐              │
│                    │        ▢ 图标底 40×40      │  pad 24     │
│                    │      没有终端会话  19/600   │             │
│                    │   选择常用目录开始，或直接  │             │
│                    │        新建会话  13/400     │             │
│                    │      ┌ 新建会话 160×40 ┐    │ 主色唯一块   │
│                    │      └───────────────┘     │             │
│                    │ ─────── 1px borderMuted ─── │             │
│                    │ 常用目录            管理…   │ 12/600 / 400│
│                    │ ▸ 📁 D:\project\gui~~  [默认]│ 行 392×36   │
│                    │ ▸ 📁 D:\…\rs.host          │             │
│                    │ ▸ 📁 D:\…\dotfiles         │             │
│                    │ 在主目录新建          ⌘T 新建│ 页脚 16     │
│                    └────────────────────────────┘              │
└──────────────────────────────────────────────────────────────┘
```

- 卡面 = `ui_kit::cardPanel`（glassFill 半透 + 1px glassBorder + 冷阴影），圆角 `t.sizes.radiusLarge`（14），**不新造 alpha、不新造底色**。
- 整卡在内容区内**水平 + 垂直居中**：`x = (w − W)/2`，`y = (h − H)/2`（W/H 见 §4）。

---

## 4. 布局规格表（精确值）

### 4.1 基准与缩放

- 下表所有数值为 **fontScale = 1.00 基准值**；实现时**每个数值都写成 `scaled(v)`**（含宽、高、x/y、字号、圆角；令牌 `t.sizes.radiusLarge` 取令牌原值，不重复乘）。
- 记 `s = core::theme::fontScale()`。卡宽 `W = scaled(440)`，卡高 `H` 由 §4.2 公式给出（`H` 各分量同样全部 `scaled`）。
- 坐标原点 = 终端页内容区左上（`gridTop` 下缘）；卡内偏移量以**卡左上**为原点。

### 4.2 变体 ②（≥1 常用目录）卡内元素表

| # | 元素 id | x | y | w | h | fontSize | weight | color token | 说明 |
|---|---|---|---|---|---|---|---|---|---|
| C | `term.empty.card` | 卡原点 | 卡原点 | 440 | H | — | — | cardPanel(glassFill/glassBorder/glassShadow) | radius `t.sizes.radiusLarge`(14)，padding 24/24/20 |
| 1 | `term.empty.icon.bg` | 200 | 24 | 40 | 40 | — | — | primarySoftBg | radius `t.sizes.radius`(10) |
| 2 | `term.empty.icon` | 200 | 24 | 40 | 40 | 18 | — | primary | fa-terminal U+F120，水平+垂直居中 |
| 3 | `term.empty.title` | 24 | 80 | 392 | 22 | 19 | 600 | textPrimary | 文案「没有终端会话」，水平居中 |
| 4 | `term.empty.guide` | 24 | 110 | 392 | 18 | 13 | 400 | textSecondary | 「选择常用目录开始，或直接新建会话」，水平居中，单行 |
| 5 | `term.empty.new` | 140 | 144 | 160 | 40 | 14 | 400 | onPrimary / 底 primary | `ui_kit::button` Primary；hover primaryHover / press primaryPressed；radius 10 |
| 6 | `term.empty.divider` | 24 | 200 | 392 | 1 | — | — | borderMuted | 列表区上缘标记 |
| 7 | `term.empty.dirs.title` | 24 | 213 | 120 | 16 | 12 | 600 | textSecondary | 「常用目录」 |
| 8 | `term.empty.dirs.manage` | 316 | 213 | 100 | 16 | 12 | 400 | textPrimary | 「管理常用目录…」右对齐（右缘 416）；命中盒扩到 100×20（y=211） |
| 9 | `term.empty.dirs.row.0` | 24 | 233 | 392 | 36 | 13 | 400 | — | 行命中盒（`.bg`），radius 6 |
| 9a | `term.empty.dirs.row.0.icon` | +12 | +0 | 16 | 36 | 14 | — | textTertiary | fa-folder，垂直居中 |
| 9b | `term.empty.dirs.row.0.path` | +36 | +0 | 296（有徽标）/ 344（无徽标） | 36 | 13 | 400 | textPrimary | 垂直居中，`elidedPathForDisplay` + Ellipsis |
| 9c | `term.empty.dirs.row.0.badge` | +340（行内右锚：392−12 右内距−40；绝对 x=364） | +9 | 40 | 18 | — | — | primarySoftBg | 仅默认目录行，radius `t.sizes.radiusPill` |
| 9d | `term.empty.dirs.row.0.badge.label` | +340 | +9 | 40 | 18 | 12 | 400 | primaryText | 「默认」居中 |
| 10 | `term.empty.dirs.row.1` | 24 | 269 | 392 | 36 | — | — | — | 同 9 结构，行距 36（gap 0） |
| 11 | `term.empty.dirs.row.2` | 24 | 305 | 392 | 36 | — | — | — | 同 9 结构；n>3 时改为 `term.empty.dirs.more` |
| 11m | `term.empty.dirs.more` | 24 | 305 | 392 | 36 | 13 | 400 | textPrimary | n>3 时的第 3 槽：「查看全部 n 个目录…」，图标 fa-ellipsis(14, textTertiary) |
| 12a | `term.empty.home` | 24 | 245+36r（r=3→353 / r=2→317 / r=1→281） | 200 | 16 | 12 | 400 | textPrimary | 「在主目录新建」（左锚，命中盒 200×20，y 再 −2） |
| 12b | `term.empty.shortcut` | 216 | 245+36r（同 12a） | 200 | 16 | 12 | 400 | textTertiary | 「⌘T 新建会话」右对齐（右缘 416） |

卡高公式（base，`r` = 实际渲染行数 = min(n, 3)；页脚 y = 245+36r）：

```
H(r) = 24 + 40 + 16 + 22 + 8 + 18 + 16 + 40 + 16 + 1 + 12 + 16 + 20
       + 4 + 36·r + 12                                      ← 行区 + 行后到页脚
     = 281 + 36·r
```

逐项核算（base，r=3）：24（上内边距）+40（图标底）=64 → +16=80 → +22（标题）=102 → +8=110 → +18（引导句）=128 → +16=144 → +40（主按钮）=184 → +16=200 → +1（分隔线）=201 → +12=213（分组头 y）→ +16=229 → +4=233（首行 y）→ +108（3 行）=341 → +12=353（页脚 y）→ +16=369 → +20（下内边距）=389。**H(3)=389（页脚 y=353）、H(2)=353（页脚 y=317）、H(1)=317（页脚 y=281）**。

### 4.3 变体 ①（0 常用目录）卡内元素表

| # | 元素 id | x | y | w | h | fontSize | weight | color token | 说明 |
|---|---|---|---|---|---|---|---|---|---|
| C | `term.empty.card` | 卡原点 | 卡原点 | 440 | 264 | — | — | cardPanel | 同 §4.2 |
| 1-3 | 图标底 / 图标 / 标题 | 200/200 | 24 | 40/40 | 40 | 18/— | —/600 | primarySoftBg/primary/textPrimary | 与 §4.2 完全同值 |
| 4 | `term.empty.guide` | 24 | 110 | 392 | 18 | 13 | 400 | textSecondary | 「还没有常用目录，新会话将在主目录打开」 |
| 5 | `term.empty.new` | 140 | 144 | 160 | 40 | 14 | 400 | onPrimary / primary | 与 §4.2 同值 |
| 6 | `term.empty.caption` | 24 | 192 | 392 | 16 | 12 | 400 | textTertiary | 「主目录会话与其他目录行为一致」，水平居中 |
| 7 | `term.empty.addDir` | 140 | 216 | 160 | 28 | 13 | 400 | textPrimary | 「添加常用目录…」居中；hover 底 hover / press primarySoftBg，radius 6 |

卡高核算（base）：24+40=64 → +16=80 → +22=102 → +8=110 → +18=128 → +16=144 → +40=184 → +8=192 → +16=208 → +8=216 → +28=244 → +20=264。**H = 264**。

### 4.4 两档窗口的实际算值（100%，变体 ② n=3 与变体 ①）

窗口 A = 1000×640（最小窗）：侧栏 200、标题条 40 → 页宽 **800**、页高 600 → 内容区 **w=800, h=556**。
窗口 B = 1438×801（常见）：页宽 **1238**、页高 761 → 内容区 **w=1238, h=717**。

| 元素 | A：x | A：y | B：x | B：y | w | h |
|---|---|---|---|---|---|---|
| 变体② 卡片 | 180 | 83.5 | 399 | 164 | 440 | 389 |
| 变体② `icon.bg` / `icon` | 380 | 107.5 | 599 | 188 | 40 | 40 |
| 变体② `title` | 204 | 163.5 | 423 | 244 | 392 | 22 |
| 变体② `guide` | 204 | 193.5 | 423 | 274 | 392 | 18 |
| 变体② `new` | 320 | 227.5 | 539 | 308 | 160 | 40 |
| 变体② `divider` | 204 | 283.5 | 423 | 364 | 392 | 1 |
| 变体② `dirs.title` | 204 | 296.5 | 423 | 377 | 120 | 16 |
| 变体② `dirs.manage` | 496 | 296.5 | 715 | 377 | 100 | 16 |
| 变体② `row.0` | 204 | 316.5 | 423 | 397 | 392 | 36 |
| 变体② `row.1` | 204 | 352.5 | 423 | 433 | 392 | 36 |
| 变体② `row.2` | 204 | 388.5 | 423 | 469 | 392 | 36 |
| 变体② `home` | 204 | 436.5 | 423 | 517 | 200 | 16 |
| 变体② `shortcut` | 396 | 436.5 | 615 | 517 | 200 | 16 |
| 变体② n=1 卡片 | 180 | 119.5 | 399 | 200 | 440 | 317 |
| 变体② n=2 卡片 | 180 | 101.5 | 399 | 182 | 440 | 353 |
| 变体① 卡片 | 180 | 146 | 399 | 226.5 | 440 | 264 |
| 变体① `guide` | 204 | 256 | 423 | 336.5 | 392 | 18 |
| 变体① `new` | 320 | 290 | 539 | 370.5 | 160 | 40 |
| 变体① `caption` | 204 | 338 | 423 | 418.5 | 392 | 16 |
| 变体① `addDir` | 320 | 362 | 539 | 442.5 | 160 | 28 |

（两窗共用：`icon.bg` x = 卡 x + 200；`title/guide` x = 卡 x + 24；`new` x = 卡 x + 140。）

### 4.5 三变体卡高汇总

| 变体 | 条件 | 卡 W×H（base） | 卡内行数 |
|---|---|---|---|
| ① | `startupDirs.empty()` | 440×264 | 0 |
| ② | 1 ≤ n ≤ 3 | 440×(281+36n) → 317 / 353 / 389 | n |
| ② | n > 3（n ≤ 12） | 440×389 | 2 目录行 + 1「查看全部 n 个目录…」行 |
| ③ | 建会话失败 | 覆盖卡 360×148（既有，不改） | — |

---

## 5. 两档字重制落实情况（逐元素）

| 元素 | 字重 | 归类判据 |
|---|---|---|
| `term.empty.title`「没有终端会话」 | **600** | 标题行（卡内唯一 600 大字号） |
| `term.empty.dirs.title`「常用目录」 | **600** | 分组标题行 |
| `term.empty.guide` | 400 | 明细（引导句） |
| `term.empty.new` 按钮文字 | 400 | 明细（按钮标签，`ui_kit::button` 默认档） |
| `term.empty.caption` | 400 | 明细 |
| `term.empty.addDir` | 400 | 明细（文字钮） |
| `term.empty.dirs.row.*.path` | 400 | 明细 |
| `term.empty.dirs.row.*.badge.label`「默认」 | 400 | 明细（与既有目录行徽标同档） |
| `term.empty.dirs.manage` | 400 | 明细（文字钮） |
| `term.empty.home` | 400 | 明细（文字钮） |
| `term.empty.shortcut` | 400 | 明细 |
| `term.empty.dirs.more` | 400 | 明细 |
| `term.empty.icon` | 无字重（图标） | 不占字重档 |

结论：全卡只有 2 处 600，无第三档；不存在「同字号同色不同权重」的混乱。

---

## 6. 交互规格

| 元素 | 单击动作 | 常态 | hover | press | 键盘 |
|---|---|---|---|---|---|
| `term.empty.new` | `startSessionAsync()`（默认目录；`startupDir` 失效时沿用既有拦截：toast「默认目录不可用，请重新选择」+ 展开弹层，见 `terminal_page.cpp:1115-1122`） | 底 primary，字 onPrimary | primaryHover | primaryPressed | `⌘T` / `Ctrl+T`（等价）；Tab 焦点可见 2px primary 外环 + 偏移 2 |
| `term.empty.dirs.row.i` | 先 `workDirUsableForSpawn(path)` 校验：可用 → `startSessionAsyncAt(path)`；不可用 → toast「目录不存在或不可进入」，**不建会话、卡不消失**（与 `terminal_page.cpp:1655-1665` 同口径） | 底透明 | 底 hover | 底 primarySoftBg | 指针专属（框架无 Tab 焦点链，见下） |
| `term.empty.dirs.more` | `dirMenuOpen_ = true`，弹层锚点 = 卡片下缘 − 6 向上展开（`dirMenuGeometryAbove`，顶缘钳 ≥12）；弹层含全部目录 + 主目录 + 管理入口 | 底透明 | 底 hover | 底 primarySoftBg | 指针专属 |
| `term.empty.home` | `startSessionAsyncAt("")`（主目录） | 字 textPrimary | 底 hover（radius 6） | 底 primarySoftBg | 指针专属 |
| `term.empty.dirs.manage` | `dirMenuOpen_ = false; pendingScrollToDirs_ = true; openSettings();`（设置面板滚到「常用目录」分组头贴顶） | 字 textPrimary | 底 hover（radius 6） | 底 primarySoftBg | 指针专属 |
| `term.empty.addDir`（变体①） | 同上「管理…」：`pendingScrollToDirs_ = true; openSettings();` | 字 textPrimary | 底 hover | 底 primarySoftBg | 指针专属 |
| `term.empty.caption` / `term.empty.shortcut` / `term.empty.divider` / 图标 | 不可点（无 onClick、无 cursor 变化） | — | — | — | — |

键盘路径说明（不含未实现能力）：

- **唯一新增快捷键**：`{mod}+T` 新建会话（`{mod} = core::platform_info::shortcutModifierLabel()`），落在 `TerminalModule::onKeyEvent`（`src/module_terminal/module_terminal.cpp:208` 与既有 `super+C` 分支相邻），语义 = 空态主按钮；有会话时 = 新建 TAB（与工具栏「＋」同义）。文案渲染读同一函数，mac 显示「⌘T」、Windows 显示「Ctrl+T」，**同一套布局不分叉**。
- **不新增**：Tab 焦点循环、方向键在目录行间移动。理由：框架侧焦点链为缺项（need#452 §4.3 已明确「不做键盘导航」口径），设计不承诺未实现能力。
- Esc：空态无面板，Esc 不绑定行为（保持模块既有优先级：设置面板开时 Esc 关面板）。

悬停/按压的公共口径：hover 底色 120ms OutCubic 过渡；目录行与文字钮 press 无缩放（与既有目录弹层行一致，`terminal_page.cpp:1650-1658` `.states(...)` 只有三态底）；主按钮缩放由 `ui_kit::button` 决定，设计不额外叠加。

---

## 7. 三变体规格

### 7.1 变体 ①：0 常用目录（冷启动最常见态）

- 结构：图标底 + 标题 + 引导句 + 主按钮 + 说明行 + 「添加常用目录…」文字钮（§4.3）。
- 主按钮直达主目录（`startSessionAsync()`，`startupDir` 为空时即主目录）；说明行明说「新会话将在主目录打开」，把隐性语义写出来。
- 「添加常用目录…」是**唯一的教育入口**：点了跳设置面板并滚到常用目录分组，用户下次就进入变体②。
- 不显示目录段、不显示页脚快捷键行（避免空页夹两根疏线）。

### 7.2 变体 ②：≥1 常用目录

- **可见条数 N = 3**（含默认目录，顺序 = `settings_.startupDirs` 原序，默认目录不做置顶重排）。
- 溢出处理（n > 3，n ≤ 12）：渲染前 2 条 + 第 3 槽「查看全部 n 个目录…」（fa-ellipsis），点击开既有目录弹层（含全部条目 + 主目录 + 管理入口）。**卡高不随 n 增长**（恒 389），这是 130% 档在最小窗不溢出溢出的前提（§9）。
- 默认目录徽标「默认」：仅该行渲染（40×18，primarySoftBg 底 + primaryText 字），与既有弹层行徽标同参数（`terminal_page.cpp:1680-1698`）。
- 主按钮仍是「新建会话」（默认目录直达），语义与工具栏「＋ 新建」左段一致；换目录走行点击。
- 页脚左「在主目录新建」永久可用（补上目录行列表不覆盖的 `""` 主目录语义）；页脚右是快捷键提示（裁决项 R2 待拍板，不通过则整行只留左侧链接，卡高减 28）。

### 7.3 变体 ③：会话创建失败态（层 7 覆盖卡）

- **保留** `terminal_page.cpp:1462-1591` 的层 7 覆盖卡：360×148 居中卡 + 全屏 scrim（黑 0.35）+「重试/关闭标签」双按钮。理由：失败发生在**会话已占位**之后（`SessionState::Failed`，`sessionCount ≥ 1`），此时层 6 本就不渲染；把它搬进空态会造出「空态里又有会话」的自相矛盾。
- 衔接关系（时间线）：

```
空态（层6，sessionCount==0）
  → 点主按钮 / 目录行 / ⌘T
  → 会话占位 Starting（sessionCount==1）：层 6 消失，层 6.5「正在启动终端…」居中一行（既有，不改）
  → Running：网格接管
  → Failed：层 7 覆盖卡（既有）
  → 点「关闭标签」（closeSession）→ sessionCount 回 0 → 层 6 空态重新出现（同一帧重建，无过渡动画）
```

- 失败态**不在空态里重复报错**：scrim 已经阻断交互，双层错误提示属于重复告知。
- 已知现状口径（不在本卡范围、不做改动）：层 7 标题字号 15 未包 `scaled()`（`terminal_page.cpp:1499-1501`），可见心算 130% 档会偏小一档；本卡只登记不改，避免越界改覆盖卡。
- 变体 ③ 的视觉在 demo 中按「空态 + scrim + 覆盖卡」叠放展示，用于校准层间关系。

---

## 8. 动效

| 对象 | 时长 | 缓动 | 属性 |
|---|---|---|---|
| 卡入场（首次绘制） | 160ms | OutCubic | opacity 0→1 + translateY 8→0 |
| 主按钮 / 文字钮 hover | 120ms | OutCubic | background |
| 目录行 hover | 120ms | OutCubic | background |
| 层 6 → 6.5 切换 | 0ms | — | 直切（无跨态动画，避免会话占位抖动） |
| 减弱动态效果 | 系统开启时 | — | 取消位移与淡入，直接出图 |

不新增：目录行增删动画、数字滚动、骨架屏（空态没有异步数据）。

---

## 9. 自适应（字号两档 + 窗口两档）

`s = fontScale()`；所有尺寸按 §4.1 乘 `s`。卡宽 `W = 440s`、卡内各分量按比例。

| 档 | s | W | H（变体②n=3 / ①） | A 窗 卡 x / y（内容区 800×556） | B 窗 卡 x / y（内容区 1238×717） | 判定 |
|---|---|---|---|---|---|---|
| 85% | 0.85 | 374 | 330.65→331 / 224.4→224 | 213 / 112.5 | 432 / 193 | 成立；卡内文本 19×0.85=16.15，行高 22×0.85=18.7 容纳 |
| 100% | 1.00 | 440 | 389 / 264 | 180 / 83.5（①146） | 399 / 164（①226.5） | 成立 |
| 130% | 1.30 | 572 | 505.7→506 / 343.2→343 | 114 / 25 | 333 / 105.5 | 成立：卡高 506 ≤ 内容高 556，余 50；卡宽 572 ≤ 800−48 |

- 130% 档余量核算（最坏格）：H 506、内容高 556 → 上下各 25；行高 36×1.3=46.8、行内 13×1.3=16.9 文本仍留 29.9 垂直余量；`dirs.title` 与 `manage` 同行左右不重叠（24+120 = 144 < 300，manage 起点 316×1.3=410.8）。
- 窄页（`pageW < 720`，桌面低于最小窗不可达，为侧栏折叠预留）：765 档不需要新逻辑——`W` 最大 572 < 720−48，仍成立；**不做平台/宽度分叉布局**。
- 溢出保护：路径一律 `elidedPathForDisplay` + `TextOverflow::Ellipsis`，行高恒 36（不随内容拉伸）；标题/引导句单行 `wrap=false`。
- 双端一致：本卡不含任何平台条件分支；除快捷键文案（`shortcutModifierLabel()`）外，macOS 与 Windows 参数逐值相同。

---

## 10. 五维预算（本 UI 卡）

| 维度 | 预算 | 落地约束 |
|---|---|---|
| 功能代码量 | **新增 ≤120 行，删除旧空态 34 行（`terminal_page.cpp:1415-1448`），净增 ≤ 86 行**。拆分：样式常量 8 行、卡与头部 26 行、目录段（行循环 + 溢出行）44 行、页脚 10 行、变体①两行 8 行、`⌘T` 键分支 6 行 | 不新增组件、不新增 ui_kit helper、不动 `empty_state.h` |
| 注释量 | **≤8 行，只写 why**：① 为什么行数封 3（130% 最小窗高度预算）；② 为什么主按钮不复用旧文字链语义；③ 为什么目录行不做实时存在性校验（避免每帧 FS IO）。不写「此处绘制标题」这类 what | 与仓内注释纪律一致 |
| 进页 CPU | **新增 0**：无 `onFrame`、无 `setActive` 低频泵、无定时器、无 IO；空态纯静态一帧。稳态空转仍为 0 帧（层 8 仅在 `anyRunning/anyStarting` 时挂泵，空态两条件都假） | 绘制节点 ≤ 24（变体②n=3），与首页卡同量级 |
| 内存 | **常驻 0 新增**：不新增成员变量（复用 `settings_.startupDirs`、`dirMenuOpen_`、`pendingScrollToDirs_`）；单帧仅 3 条路径省略临时串，复用 `elidedPathForDisplay` | 无新缓存、无新容器 |
| 线程 | **0 新增** | 全部在主 compose 线程内同步绘制 |
| 节点/绘制预算 | 变体②n=3 静态节点 24 个（卡 1 + 图标 2 + 标题/引导 2 + 按钮 3 + 分隔 1 + 分组 2 + 行 9~11 + 页脚 2）；变体① 15 个 | 页切换 ≤20ms 预算不受影响（空态无列表重建逻辑） |

---

## 11. 与现有代码的对齐关系

### 11.1 复用（不另造）

| 复用项 | 用法 |
|---|---|
| `ui_kit::cardPanel`（`ui_kit/card.h:38`） | 卡片唯一半透面（glassFill + glassBorder + glassShadow），圆角 `t.sizes.radiusLarge` |
| `ui_kit::button` Primary（`ui_kit/button.cpp`） | 主按钮（三态 + radius 10 + 字 14）；**不新画按钮** |
| `ui_kit::cachedTextWidth` + `elidedPathForDisplay` | 路径省略与「默认」徽标宽度口径 |
| `settings_.startupDirs` / `workDirUsableForSpawn` | 数据源 + 点击前校验 |
| `SessionController::startSessionAsync() / startSessionAsyncAt()` | 建会话唯一通道 |
| `dirMenuOpen_` + `dirMenuGeometryAbove` | 溢出行打开的既有弹层 |
| `pendingScrollToDirs_` + `openSettings()` | 「管理常用目录…」「添加常用目录…」 |
| `toast_.show(...)` | 失效目录 / 默认目录不可用 |
| `core::platform_info::shortcutModifierLabel()` | ⌘T / Ctrl+T 文案 |
| `core::theme::scaled()` | 全部尺寸与字号缩放 |

### 11.2 为什么不复用 `ui_kit::emptyState`（三理由，均不可绕）

1. **尺寸不缩放**：`empty_state.cpp` 的 `kEmptyStateIconBox 40 / kEmptyStateMsgH 20 / kEmptyStateGuideH 18 / kEmptyStateActionGap 16 / kEmptyStateButtonW 100` 全是未包 `scaled()` 的常量，只有字号缩放；130% 档 19 号以外的 14→18.2 文本塞进 20 高盒、13→16.9 塞进 18 高盒，会裁切。本卡要求「所有尺寸乘 scaled」，复用即继承该缺口。
2. **无卡面**：`emptyState` 明确「不外套大白卡」（`empty_state.h:39-44` 注释口径），本设计需要 glassFill 半透卡承载目录列表。
3. **只有单行动入口**：`action` 只支持一个 Secondary 100 宽按钮，本卡需要主按钮 + N 行目录 + 页脚两条文字钮。

结论：**空态本体不复用 `emptyState`**；但视觉语法完全沿用（40×40 图标底 / 24-16-8 节奏 / 主句-引导句-就近按钮顺序），保证与全站其它页空态不割裂。`emptyState` 与层 6.5、层 7 的现有调用点**一律不动**。

### 11.3 新写元素与 id 清单

新写（均为既有 `rect/text/stack/button` 组合，无新组件）：

```
term.empty                  卡根 stack（新增，承载整卡）
term.empty.card             cardPanel（新增）
term.empty.icon.bg          rect（沿用旧 id 语义）
term.empty.icon             text（沿用旧 id）
term.empty.title            text（新增；旧 term.empty.text 退役）
term.empty.guide            text（新增）
term.empty.new              ui_kit::button Primary（id 保留，语义由文字链→主按钮）
term.empty.caption          text（变体①，新增）
term.empty.addDir           rect+text（变体①，新增）
term.empty.divider          rect（变体②，新增）
term.empty.dirs.title       text（变体②，新增）
term.empty.dirs.manage      rect+text（变体②，新增）
term.empty.dirs.row.{i}     row 命中盒 rect（i=0..2，新增）
term.empty.dirs.row.{i}.icon / .path / .badge / .badge.label（新增）
term.empty.dirs.more        row（变体②n>3，新增）
term.empty.home             rect+text（页脚左，新增）
term.empty.shortcut         text（页脚右，新增）
```

退役：`term.empty.text`（被 `term.empty.title` 取代）。id 迁移只有在 UI driver 场景用到 `term.empty.new` 时才需要关注——该 id **保留**，`tests/ui_driver/scenes-dev/dev241-terminal-v2.json:52` 零改动继续通过（行为差异：≥1 目录时点击旧链开弹层，新主按钮直达默认目录；场景环境为 0 目录，行为一致）。

---

## 12. 先验验证清单（功能 × 场景 × 边界）

| 格子 | 交互（demo 钉住） | 边界 | 平台差异 |
|---|---|---|---|
| G1 变体① | 主按钮一次点击 → 会话占位；「添加常用目录…」→ 设置面板滚到目录分组 | 默认目录失效 → toast + 展开弹层 | 无 |
| G2 变体② n=1/2/3 | 行点击按目录建会话；默认行带徽标；页脚「在主目录新建」可用 | 单条 / 满 3 条卡高分别 317/353/389 | 无 |
| G3 变体② n=4..12 | 前 2 条 + 「查看全部 n 个目录…」→ 既有弹层 | 卡高恒 389 不随 n 变；弹层顶缘钳 ≥12 | 无 |
| G4 130% 档 | 全尺寸 ×1.3 | 最小窗内容高 556 ≥ 卡高 506，余 50；卡宽 572 ≤ 752 | 无 |
| G5 85% 档 | 全尺寸 ×0.85 | 卡 374×331，行内文本不裁切 | 无 |
| G6 变体③ | 空态 → Starting 一行 → 失败覆盖卡 → 关闭标签回空态 | scrim 阻断点击；重试走 `restartSession` | 无 |
| G7 键盘 | ⌘T / Ctrl+T = 主按钮语义 | 有会话时 = 新建 TAB；文案随平台 | 文案差异，布局不分叉 |
| G8 亮暗两套 | 卡面 glassFill 双档自动切换 | 徽标/描边/阴影两套可读 | 无 |

---

## 13. 需老板裁决项（真正的拍板点）

> **老板 2026-11-29 已裁决（AskUserQuestion，全按推荐）**：
> R1 = **3 条**（超出折「查看全部 n 个目录…」）；R2 = **保留**页脚快捷键提示行；
> R3 = **新增** ⌘T / Ctrl+T 新建会话；R4 = **不做**「恢复上次会话」；
> R5 = **保留**「添加常用目录…」入口；R6 = **主按钮不改**文案（不带目录名）。
> 以下表格为原始建议留档，实现以本裁决为准。



| # | 议题 | 设计建议 | 影响面 |
|---|---|---|---|
| R1 | 常用目录在空态最多列几条 | **3 条**（超出折「查看全部 n 个目录…」，卡高恒 389，130% 最小窗不溢出）。备选：4 条会把 130% 最小窗余量压到 3.5px，不建议 | §4.2 / §9 高度预算 |
| R2 | 是否保留页脚右侧一行快捷键提示「⌘T 新建会话」 | **建议保留**（首次进页没有别的途径学会快捷键）；不保留则页脚只留「在主目录新建」，卡高 −28 | §4.2 第 12 行、§10 |
| R3 | 是否新增全局 `⌘T` / `Ctrl+T` 快捷键（现在没有） | **建议新增**（空态是唯一「还没东西」的页面，键盘直达成本最低）；不新增则页脚快捷键提示随 R2 一并去掉 | §6 键盘、§10 预算（+6 行） |
| R4 | 是否要「恢复上次会话」入口 | **建议不做**：会话不持久化（进程退出即销毁），没有可恢复对象；做出来只能做成「按上次目录新建」，语义易误解 | 若要做，卡高 +36、需新增持久字段（超本卡预算） |
| R5 | 变体①是否保留「添加常用目录…」入口（跳设置面板） | **建议保留**（这是从①进化到②的唯一引导）；去掉后①只剩按钮，下次仍是① | §4.3 第 7 行 |
| R6 | 主按钮是否改为带目录名的文案（如「在 ~/proj 新建」） | **建议不改**：目录名长度不可控（130% 档会撑破 160 宽按钮），且与工具栏「＋ 新建」文案不一致；默认目录名已由徽标承担 | 若改，按钮宽 160→按需自适应，破 R2「弹性区唯一」 |

---

## 14. 禁止项自查

- 两档字重制：仅 2 处 600（标题、分组标题），其余 400，无第三档 ✓（§5 全量清单）
- 卡片半透：唯一来源 `ui_kit::cardPanel`/`glassFill`，未新造 alpha、未新造底色 token ✓
- 字号缩放：所有数值用 `scaled()`，130% / 85% 双档核算通过（§9）✓
- 双端一致：无 `#ifdef`、无平台布局分叉，唯一差异是快捷键文案来源函数 ✓
- 禁 emoji：图标全走 Font Awesome 码点（U+F120 / U+F07B / U+F015 / U+F141）✓
- 五维预算显式列出（§10），零新线程、零新常驻内存、空态零空转帧 ✓
- 形态红线 R6：卡 440×389（高:宽 0.88）、行 392×36（横带），无细高窄列、无全宽发丝条 ✓
- 无「适当/约/大概」类不可执行描述；全部数值可逐格对照 ✓
- 未承诺框架不存在的能力：无 Tab 焦点链、无新增滚动、无 backdrop-filter ✓
