# need541 波2 未提交 diff 只读审查（2026-12-04）

HEAD=a60ec5d8｜工作树 12 文件 +273/-56｜审查者：code-reviewer（只读）
基线公理采信不重查；与基线一致行为不报。模块隔离守卫实跑 PASS。

## 维度结论
- 架构分层（core 不依赖 platform / 模块隔离）：已核，未发现问题。core 新增 collapseAnchor/dragTarget/platePress 均纯函数；app 层调 core::window 合规；check-module-isolation.sh PASS；logoTitlebarHit→logoSteady 更名零残留。
- 平台宏进业务代码：已核，未发现（守卫含「业务代码零平台宏」PASS）。
- 注释纪律：1 处契约注释失准（F3）；新增注释多为契约/反重构警告，合规。
- 测试纪律（会红性）：4 新单测对纯函数均会红；但 D 需求调用点无回归守卫（F6）、W6 探针 D7 断言近恒真（F7）。
- 正确性/边界：1 项 P0（F1 双击被拖动 cancel 吞）、1 项跨平台 P2（F2）、1 项边缘 P2（F8）、1 项历史 D7 缺口（F9）。
- 范围：showTrayStyledMenu 外链接非必要（F5）；native 双击接线成死代码（F4，历史）。

## findings（ranked）

### F1 [P0] 需求交付物缺陷 | lens=正确性
src/app_logo_collapse.cpp:339-344（plate onDrag）
问题：普通 rect.onDrag 的派发条件是 `pressed && (deltaX!=0 || deltaY!=0 || state.drag)`（EUI-NEO/core/runtime/runtime_input.h:756-757），**dragThreshold(默认2.0) 不参与该分支**——任意 ≥1 物理px 移动即触发 onDrag。plate onDrag 无 slop 守卫，直接 g_plateClick.cancel() + setWindowPos。
后果：真实双击几乎必带 ≥1px 抖动 → 第一击按下后微移即 cancel 半程 → 第二击重新武装为「第一击」→ 双击展开永不成立；且每次点击抖动把 72 小窗移 1px（漂移）。clue#356③ 头号修复在真实输入下失效。探针 probe::click 合成零位移、SendInput 未跑 → 恰落在未验证缝。
建议：onDrag 内先判 `hypot(totalX,totalY) > kClickSlop*scale` 才 cancel+移窗（slop 内当点击抖动忽略）；或改用阈值保护的 dragStart 语义。
If we skip it：双击展开（本波核心需求）真机不可用，logo 态点击还会漂移窗位。

### F2 [P2] 需求交付物缺陷 | lens=正确性/设计
src/core/logo_collapse_anim.h:35 dragTarget / app_logo_collapse.cpp:343
问题：getWindowPos/setWindowPos 单位 Win=物理像素、mac=内容点（window_backend.h:51-52 + setWindowSizeLimits 注释）；DragEvent.totalX 两平台恒 Physical（dsl_core.h:107）。dragTarget 把物理 delta 直加窗位 → macOS Retina(contentScale=2) 拖动 2× 过冲。头注释「同物理空间」仅 Win 成立。
影响：Windows（主目标）正确；mac 启用即坏，跨平台演进债。mac 可达性未实证。
建议：按平台把 total delta 折窗单位（mac 除 contentScale），或显式文档 Windows-only。

### F3 [P2] 本次引入非需求 | lens=可维护性/注释纪律
src/app_logo_collapse.cpp:167
问题：注释「整窗面接管拖动与 hover（E6）：拖拽交系统原生，双击接到展开」与本波 caption 让位客户区 + plate onDrag/onPress 承接的新事实矛盾（chrome surface 回调 Windows no-op，基线 window_backend.cpp:1859）。失准契约注释误导后续 AI「恢复原生拖动」破坏双击链。
建议：更新注释反映 plate 承接 + chrome surface 平台 no-op。

### F4 [P2] 历史遗留 | lens=可维护性
src/app_logo_collapse.cpp:173,182
问题：chrome surface 双击回调 + setWindowCaptionDoubleClickHandler 在 logo 稳态 caption 恒 false 后不可达（无 HTCAPTION→无 WM_NCLBUTTONDBLCLK）。 earlier need541 提交引入，本波致死。
证据：diff 旧码 logoTitlebarHit 稳态返 true（原生双击可达），新码 logoSteady 返 false。
建议：后续清理，不在本波修（范围纪律）。

### F5 [P2] 本次引入非需求 | lens=可维护性/过度设计
src/main.cpp:931（showTrayStyledMenu 移出匿名 namespace）
问题：grep 实证仅 main.cpp 消费（:1104 托盘 + :1210 注入）；handler 注入在同 TU 取地址，匿名 namespace 内链接即可，外链接非必要。注释「外部链接…复用」理由不成立（logo TU 走注入不 extern）。
建议：还原匿名 namespace 或修正注释。

### F6 [P2] 需求交付物缺陷 | lens=测试纪律
tests/test_core/test_logo_collapse_state.cpp:571（logo_collapse_anchor_live_not_snapshot）
问题：单测只钉 collapseAnchor 纯公式；D 需求本质（startAnimation 用 getWindowPos 而非 snap.rect）在调用点，无自动化守卫——回退调用点为快照全 suite 仍绿。W6 探针 g_handle 未就绪到不了 Logo 稳态，SendInput 未跑。
建议：补到达 Logo 稳态的探针/真窗验证钉活窗位落点。

### F7 [P2] 本次引入非需求 | lens=测试纪律
tests/probes/logo_collapse_win_probe.cpp:526（W6 动画期按下忽略）
问题：单击在 Collapsing 期无论 D7 守卫存在与否都不展开（单击不成双击）→ 断言近恒真，未真正钉 D7。单测 logo_plate_press 已正确钉守卫，探针补充弱。
建议：Collapsing 期连点两次断言不展开。

### F8 [P2] 需求交付物缺陷 | lens=正确性（边缘）
src/app_logo_collapse.cpp:332-335（onPress 无条件记 g_plateDragOrigin）
问题：动画期按下也记 origin=动画中途窗位；按住穿过动画完成进 Logo 后继续拖 → dragTarget 用陈旧 origin + 累计 delta → 窗跳变。
建议：仅 state==Logo 时记 origin。

### F9 [P2] 历史遗留 | lens=正确性
src/app_titlebar.cpp captionHitDecision 动画期几何 fall-through
问题：动画期 logoSteady=false → 顶条带内仍可能返 HTCAPTION → 原生 SC_MOVE 拖动未被 D7 忽略，与逐帧 applyRect 打架。
证据：diff 旧码同样 fall-through（logoTitlebarHit 动画期 false），本波未改动画期口径 → pre-existing。
建议：台账记录，后续 D7 收口。

## 核销
- 双击修复链 platePress→Expand→startAnimation：纯函数会红性 OK；真机交互见 F1（P0）。
- 需求A 右击菜单：onContextMenu 逻辑坐标×scale→物理锚换算正确（runtime_input.h:682-695 实证 Logical）；注入解耦合规。
- 需求B 去底色：plateAlpha 稳态0/hover1、动画 Expanding 1-p / Collapsing p 正确；Expanded 早退不画 plate。
- 需求C 去x：drawTitlebar 仅 logoSteady 早退，不误伤 Expanded/动画。
- 需求D 落点：collapseAnchor 公式正确、handle 守卫在（:119）；最大化落原位=基线接受口径不报；调用点守卫缺见 F6。
- 窗环跳过：!logoSteady() 仅稳态跳过，动画/Expanded 仍画，正确。
- 4 新单测会红性：platePress（删守卫/去scale换算/去兜底必红）、anchor（删函数编译红/去scale红）、captionHit（删 logoSteady 分支红）、dragTarget（去delta/反号红）——均会红。

Lean: -12 lines possible.
总判定：需重审（F1 P0 真机双击失效，合入前必修）。
