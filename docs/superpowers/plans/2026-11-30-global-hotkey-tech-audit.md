# 方案卡独立审计：global-hotkey-tech v1（need 556）

- 日期：2026-11-30。角色：auditor（独立审计员，非实现者；开发者 + 调研员双视角）。
- 对象：doc id=40（slug=global-hotkey-tech, v1）。
- 基线：PRD v7（doc id=39，行为唯一权威，F1-F13 验收在 §十一）；调研报告 docs/superpowers/research/2026-11-30-global-hotkey-research.md（技术事实唯一权威）；设计文档 v3 docs/mockups/hotkey-settings-design.md（视觉/交互参数）。
- 采集方式：doc_get 读两张卡（PRD 经 context-mode 索引回读全文）；代码锚点 Grep/Read/codegraph 实测。

## 一、Findings（位置 = 方案卡节号）

| # | 位置 | 问题 | 影响 | 建议 | 严重度 |
|---|---|---|---|---|---|
| F-1 | §二.3 | 应用内注册表登记「markdown ? markdown_module.cpp:631-666」：实测全模块 InputKey 枚举（markdown_module.cpp:607-666 + md_module_editor.cpp + md_module_preview.cpp）无任何 '?'/Question/Slash 键绑定；:631-666 实为 Ctrl+Shift+P/Ctrl+S/Ctrl+N/Ctrl+C；'?' 仅为快捷键说明按钮（markdown_module.cpp:276/446 tooltip） | 冲突数据源含幻影绑定——用户录组合不会被挡（实际影响小），但暴露「登记清单未以代码为准」的流程风险：其余真实绑定（md Ctrl+F/H/S/N/C、editor B/I/K 等）漏登则用户可录制冲突组合、静默吃掉页面内绑定 | 批 2 落实注册表内容时以代码枚举为准，删 '?' 条目、补齐真实绑定；源头（PRD「已证」）同步更正 | 建议 |
| F-2 | §二.8/§四 | 「键数断言 mcp_settings_save_load_roundtrip_19_keys」测试名不存在：实测 tests/test_modules/test_settings.cpp:501 = settings_save_load_roundtrip，且该测试仅 3 字段 roundtrip、无键数断言；tests/test_modules/test_mcp_settings.cpp 亦无同名用例 | 实现者按名检索扑空；「同步更新」是空指令 | 测试影响栏改指 settings_save_load_roundtrip；键数断言如需（27→31）按「本期新增」而非「更新现存」措辞 | 建议 |
| F-3 | §六 F13 | F13 验收（PRD §11：失联场景出现 toast + 帮助入口）无机制承接：F-ID 表把 F13 挂 §二.7（权限引导，属 F7）+ P6（仅帮助文档的跨进程独占依据），未定义「失联如何被检测、toast 由谁触发」——设计文档 v3 附录明确把「F13 运行态失联探针的触发点与帮助链接目标」留待方案卡，方案卡未应答 | 批 4 实现无从下手，届时返工；mac P2 功能悬空 | 批 4 前补定义：如「窗口聚焦 + 已注册热键 N 秒零回调」探测触发点，或显式降级为仅帮助文档告知并回写 PRD 口径 | 建议 |
| F-4 | §一 | 「镜像 core/platform 既有平台拆文件惯例（context_menu_win.cpp / context_menu_macos.mm / context_menu_stub.cpp、power_events 同构）」——context_menu_* 在 EUI-NEO/core/ 与 DevDesk/src/ 均实测 0 命中，锚点虚构 | 实现期无既有文件可参照，接线方式（EUI-NEO core 的 CMake 平台选文件）未被实证 | 批 1 以实际存在的拆文件为模板（EUI-NEO/DevDesk 平台层 *_win.cpp/*_macos.cpp 写法，CLAUDE.md 明示的模式），fork 先独立编译自测再推 | 建议 |
| F-5 | §二.7 | mac monitor↔RegisterEventHotKey 降级切换的运行时语义未定义：切换时是否先 removeMonitor；未授权态（AXIsProcessTrusted=false）下 Carbon 注册是否仍可用未实证（调研未覆盖）；「轻轮询频率实现期定」可接受但切换原子性未提 | 批 4 切换竞态（monitor 残留回调 + 双注册）可能造成双重触发/无效降级 | 批 4 明确切换序（先 remove 后 Carbon 注册）与半开语义（未授权时降级路径是否真可用，P4 扩展验证） | 建议 |
| R-1 | §一 | 主窗口隐藏期间 GLFW 主循环必须存续，drain（glfw_app_main.cpp:888 旁）与 F2 显隐才成立——方案只列了 hide 通道为核对项，未显式列「隐藏期主循环存续」核对项（托盘恢复通道 :916-922 同循环并存，推断成立） | 若隐藏时循环暂停，F2 与 F9 失效 | 批 1 核对项追加 | 记录 |
| R-2 | §一 | dsl_app.h:213 onKeyEvent 存在双重载（DslAppConfig& :213 / DslWindowConfig& :429）——新增 onGlobalHotKey 需确认挂 DslAppConfig 且不误触窗口级 | 接线错误编译期难暴露 | 批 1 按 :213 同位落实 | 记录 |
| R-3 | §二.8 | 「27 顶层键」数目未独立核实（codegraph 见 windowEffect* 组 + 其余键，load/save 键清单未全文核对）；4 新键（平台后缀隔离）与键存储机制（UPSERT）接承成立 | 非承重描述 | 批 2 以 settings_config.cpp save/load 实际键清单为准 | 记录 |
| R-4 | §二.10/批 1 | fork 推送→DevDesk 消费的先后依赖：批 1 顺序（先推 fork）符合 ADR 0006 + check-eui-neo-version.sh 内容级守卫；补充：推送前 fork 独立编译自测、推送后尽快合 DevDesk 消费（CI 子模块 --remote 取 fork/main 最新，时间窗内并行会话消费新 API 会打破 CI） | 时间窗竞态 | 批 1 排期注明 | 记录 |
| R-5 | §二.1 | 默认组合具体值（Win Ctrl+Alt+D / Ctrl+Alt+T、mac Cmd+Shift+D / Cmd+Option+T）未在方案卡列明，靠 PRD §5.2 承接 | 取数唯一来源明确，无歧义 | 实现期直接从 PRD §5.2 取 | 记录 |
| R-6 | §二.5 | mac monitor 模型下「全局回调 + 页面内绑定」双触发依赖 :1170 让位判定点（Win 由 OS 吞键天然让位）——方案已覆盖（注册表查 → 消费不转发），但 todo/markdown 内页面绑定是否全部经 Router 转发链到达 :1170（router.cpp:43 已证 navigateTo 链）为核对项 | 漏网绑定双触发 | 批 2 按核对项落实，探查 terminal_page.cpp:856 深绑定投递路径 | 记录 |

## 二、逐维结论

**① 工程可行性：通过（已核，无硬伤）**
- 4 层规则：core 新增 global_hotkey_actions.h/global_hotkey_registry.h 为纯数据 + map，零 platform 依赖（Result 无涉）；OS 能力封印在 EUI-NEO 框架内（裁决方向无误）——无冲突。
- Win 泵线程：RegisterHotKey(NULL) 语义（调研 A1.2 一手）、WM_HOTKEY 贴注册线程队列、独立 GetMessage 线程 + 事件队列（互斥+deque）、主循环帧内 drain——标准模式，无死锁（回调永不跨线程触碰渲染态）；线程退出自动注销为 pending 项（P1 覆盖）。时序 ≤1 帧 + OS 消息延迟，可接受。
- mac 双触发（monitor 不抢占）结构上依赖 §二.5 让位点，方案已覆盖（R-6）。
- dsl_app.h:213 链路式扩展点与既有 onKeyEvent 完全同构，合理；公共 API 引 core::hotkey::HotKey 内部头有先例（input.h 用 core::KeyEvent），非硬伤。
- 接线锚点虚构（F-4）：模式正确、示例文件不实，批 1 落地时按真实拆文件模板。

**② 事实一致性：总体属实，4 处锚点失实（F-1/F-2/F-4 + R-3）**
- 已核属实：settings_config.h:58 kModuleIdTerminal、:207 SettingsStore（save settings_config.cpp:736 / load :446）；router.h:25 navigateTo；module_interface.h:75 onKeyEvent；main.cpp:231 mcpStartImpl；todo_module.cpp:1419 onKeyEvent（↑↓ 处理 :1435/:1475 同函数）；dsl_app.h:213 onKeyEvent；input.h:262 用户回调先于内置编辑；win32_window.c 存在（EUI-NEO/3rd/glfw/src/）；todo 绑定行号口径可接受（1419 = 模块入口行）。
- 研究引用准确：1409/1419 常量、A1.2 NULL hWnd、A1.7 遗留（P1 承接）、A2.1 mac 同进程检测、A2.2 monitor 授权语义、B2 录制透传（input.h:262）、C 缺口推断标注——与调研报告逐条一致，未越权把推断当已证。
- 失实：markdown '?' 绑定（F-1）、测试名与键数断言（F-2）、context_menu 惯例文件（F-4）、27 键数（R-3，未证实）。

**③ 契约覆盖：F1-F12 全覆盖，F13 承接缺失（F-3）；关键口径落地正确**
- 2 项动作恒 1+1（窗口开关不可清空 + 直达终端可空）✓、无总开关（绑定即生效/清空即停用）✓、左对齐硬约束（引用设计文档 §1.5，实测 v3 为硬约束）✓、平台后缀隔离持久化（F12 跨平台互不污染）✓、禁绑规则（F12/单修饰键/裸单键）进单测与录制拦截 ✓、F6 分平台口径（Win 硬提示无覆盖 / mac 仅自身绑定）✓、F8 重启用冲突文案与保留待改 ✓、F2 复用托盘恢复通道（主会话已证 :916-922）✓。
- 设计文档引用节号全部属实（§1.5 左对齐、§3.2 权限条仅 mac 区头下首行、§3.3 行高 48、§3.5 提示槽 48→66、无分组/注册表驱动扩展位）。

**④ 风险与盲区：自带 5 条充分（3 条有 POC 实证、2 条核对项），遗漏 1 个承接缺口（F-3）+ 1 个语义缺口（F-5）+ 3 个记录级（R-1/R-4/R-6）**
- POC 清单合理：批 1 前置 Win 关键路径（P1/P2/P5，本地探针级）、批 4 mac 真机（P3/P4）、P6 归 UAT（低风险文档依据项，可接受）；分批顺序（EUI-NEO 缝先行 → DevDesk core → UI → mac → UAT 收口）依赖方向正确，F 依赖无倒置。

**⑤ 范围忠实：无 scope creep、无丢需求**
- 未夹带：无 CGEventTap 抢占（明确放弃项合理）、无宏/重映射、动作集恒 2 项、无总开关/无分组 UI、UI 只做快捷键区。F1-F13 全部在 F-ID 覆盖表承接（F13 弱但未丢条款）。settings_ui_cards.cpp 未读已在卡内自首为核对项，与范围无关。

## 三、整体判定：**有条件过**

条件（实现期落实，不改方案本质，全部落批次内既有核对项/测试栏）：
1. 批 2：应用内注册表内容以代码枚举为准（删 markdown '?' 幻影条目，补真实绑定；联动更正 PRD/调研口径）——F-1。
2. 批 4 前：补 F13 失联触发机制定义（探测触发点或显式降级为文档告知并回写 PRD）——F-3。
3. 批 2：测试影响栏改指 settings_save_load_roundtrip（test_settings.cpp:501），键数断言按本期新增处理——F-2。
4. 批 1：接线以实际存在拆文件为模板（context_menu_* 不实）、fork 推送前独立编译自测——F-4；降级切换序与半开语义批 4 明确——F-5。

不需退回：事实失实均不改变方案主干（管线/队列/drain/注册表/4 键持久化），且全部落在实现期可恪守的核对清单内。