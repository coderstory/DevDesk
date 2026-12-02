# DevDesk 测试用例资产审计（need#561 I 项，只读）

> 2026-12-02 · researcher · 只读静态审计：不跑测试、不改 tests/ 文件。判据 = `docs/TESTING-DISCIPLINE.md` 三问（防什么功能回归 / 什么场景 / 卡哪条边界）+ 会红性（删被测代码必红）。
> 方法：全量 `REGISTER_TEST` 扫描（2635 处 / 212 文件）→ 块级解析 2445 例（92.9%；其余 185 例分布在 19 个 `});` 排版风格文件，已做文件级断言密度核验）→ TOP 慢 TU 深读 → 候选逐条原文核验 + 家族聚类。编译秒数取 `build-release/.ninja_log` / `build/.ninja_log` 单 TU 最大时长（前作 2026-12-01-build-speed-bottleneck.md 口径复核一致）。

## 一、总量与分布

| 维度 | 数值 |
|---|---|
| REGISTER_TEST 总数（静态全量） | 2635 处 / 212 文件（src/ 零命中，测试全在 tests/） |
| 运行口径 | CI Total 2814 例 / 109s@4 片（夜批删记忆·上线模块测试**之前**的日志，现为存量减项） |
| 域分布 | test_modules 2155 / test_platform 283 / test_core 187 / 根+unit 10 |
| 断言密度 | 均值 10.0 条 DOCTEST 断言/例；88 条单断言例抽读 8 条全部为强契约断言 |

TOP 编译大头（.ninja_log 单 TU 最大时长；测试 TU 合计 4356s / 234 TU）：

| 文件 | 用例数 | 编译秒 | 审计结论 |
|---|---|---|---|
| test_modules/test_markdown.cpp | 132 | 172.9 | md_module_live 36 例 = 异构交互场景网格（IME/undo/滚动跟随/边界退格…），健康 |
| test_modules/test_todo_ui.cpp | 88 | 122.5 | detail/drag/overdue/search 家族异构，健康 |
| test_modules/test_agent_ui.cpp | 98 | 116.4 | detail 22 例各钉一个子功能（弹层/复制/时间线/摘要），健康 |
| test_modules/test_settings.cpp | 91 | 114.3 | log/window_effect/github_sync 家族异构，健康 |
| test_modules/test_streaming_proxy.cpp | 26 | 105.7 | 26 例全独立流控行为（方言/看门狗/断连），健康 |
| test_modules/test_streaming_stress.cpp | 6 | 93.0 | 压力/内存有界；6 例编 93s 证明编译大头是头包含非用例数 |
| test_modules/test_proxy_router.cpp | 12 | 92.6 | 12 场景网格（200/401/404/不可达/方言/伪头），健康 |
| test_modules/test_release_detail_ui.cpp | — | 62.6 | 文件已随上线模块删除，ninja 为历史条目 |

## 二、删除候选（2 条）

| 用例 | 位置 | 三问缺口（会红性分析） | 风险 |
|---|---|---|---|
| logging_no_crash | tests/test_core/test_logging.cpp:17 | 只调不断言：3 级别 logMessage 调用后零断言，「卡哪条边界」答不出；红性仅剩进程崩溃的间接红（segvHandler 兜底仍在） | 低 |
| schedule_module_start_stop_idempotent | tests/test_modules/test_schedule_ui_list.cpp:431 | 名义钉「幂等」但幂等性零断言——双 onStart 重复装配检测不出，红性同上仅剩 compose 崩溃间接红 | 中；**建议改判：补幂等断言（改造）而非删除**，删除会丢生命周期崩溃回归网 |

## 三、合并候选（2 组 11→2，外加 1 组可选）

| 家族 | 位置 | 合并方案 | 合并后仍防的回归面 |
|---|---|---|---|
| notes_git_should_commit_{null,recent,just_over,well_over,custom_interval} ×5 | tests/test_modules/test_md_note_git.cpp:81-118 | 5→1：同纯函数阈值边界梯（0 / 299s / 恰等 300s / 远超 / 自定义间隔），一用例 5 断言各注释边界值 | 完整保留——每条断言即原边界格，红性逐格等价 |
| agent_task_tpl_{daily_report,env_inspect,profile_inspect,morning_check} ×4 | tests/test_modules/test_agent_task_templates.cpp:148-247 | 4→1：表驱动（kTaskTemplates[0..3] 期望值表：name/cron/触发类型/工具引用合法性）；morning_check 的 6 工具锚点 + 单条通知口径断言并入特例段 | 完整保留（期望值表逐项断言） |
| （可选，收益微）readGitBranch_非git目录 + readGitBranch_空目录 ×2 | tests/test_modules/test_agent_system_prompt.cpp:94-108 | 2→1：两格同期望 ""，合并后双断言 | 保留（空目录路径独立触发） |

## 四、明确不并/不删（初判被原文证伪，防误删）

- **md_preview_materialize_prefix ×5**（test_markdown.cpp:10216-10315）：五个**不同边界格**——字节预算 / 块数预算 / 单块超限且 hash 按截短内容重算 / 小文档零截断 / 零预算防御，各 4-9 条真断言。
- **md_module_live_split_anchor ×3**（test_markdown.cpp:5157-5175）：回车 / `# ` / `- ` 是三条不同解析入口路径，委托 liveSplitAnchorScenario 各自红。
- **mcp_html_ce_* ×11**（test_mcp_html_to_markdown.cpp:233-453）：CE 金样病理页（文档/列表/裸页/未闭合/链接密集），开闭两态逐字节断言——高价值契约。
- **window_visibility ×5**（test_platform/test_window_visibility.cpp:15-44）：三入参真值表合取契约（bug#228 cloak 位防回归）。
- 12 条「零 DOCTEST」检出中 10 条为 `return helper()` 委托型：helper 内含断言或 `return false` 红机制（如 mdBlockModelRenderEquivalence 逐块签名比对 md_block_model.cpp:263-302、module_icons_fa_codepoints 6 项逐检、wallpaper IPC 有界写回归网）——红性成立，保留。
- 88 条单断言（doc=1）用例：mcp_html 转换契约、readGitBranch 三态、paths/router 等均为单条强断言钉契约，合规。

## 五、预估收益（诚实口径）

- **编译时间 ≈ 0**：删/并用例不削同 TU 编译（大头是头包含与模板实例化；test_streaming_stress 6 例编 93s 为实证）。唯一削编译路径是整 TU 删除/合并——但无整删对象（最弱 TU test_window_visibility 5 例也全是真值表契约）；6 个单用例 TU（test_claude 等）合计 41s，占测试 TU 编译 4356s 的 **0.9%**，并入宿主 TU 收益 ≤1% 且引入挪动风险，不值。
- **执行时间 ≈ 0.5s**：2814 例 109s@4 片 ≈ 39ms/例，候选 13 条 ≈ 0.5%，不可测。
- **真实收益是维护面收缩**：~13 条 + 排版风格归一（185 例 `});` 风格与 2445 例 `})` 风格并存，仅风格非性能）。
- **结论**：测试资产纪律执行度高——真弱用例检出率 2/2445（0.08%），精确同体重复全仓仅 2 组。34-44.5% 测试编译占比的解法仍是前作**方案 C（PCH）**，删测试不是编译杠杆；「删掉冗余测试」授权的实际可删面极小，建议按上表执行后关闭本项。

## 六、保守边界（不建议动的域）

SSRF 网格（mcp_fetch 38 例）/ 协议错误码梯（mcp_protocol 32 例）/ 重试与脱敏矩阵（github_api 43 例）/ 壁纸生命周期矩阵（wallpaper_core 28 例）/ window_layout 几何边界族（24 例）/ md_module_live 交互族（36 例）/ CE 金样 / claude 双阶段凭据恢复族——功能×场景×边界契约网格，密度与断言强度全健康。probe 二进制（60 个，ctest -L probe 通道）不在本审计范围。

## 七、方法与账（对照预算）

工具调用 34 次研究 + 3 次落盘（ctx_execute 21 / Grep 3 / Glob 2 / Read 8，其中 3 次 Read 被 context-mode 拦转 ctx_execute）；深读 ~25 个测试文件 ≈ 1700 行（12 条弱用例全文、5 个家族全量原文、19 个未解析 cohort 文件级密度核验、10 个文件用例名谱 ~470 例名）；.ninja_log 双目录解析复用前作口径。零构建、零测试运行、零 tests/ 改动；网络调用 0。

## 来源

一手（本地）：tests/ 全目录静态扫描与逐块解析；tests/test_main.cpp（runner 语义：return false=红、--shard 分片）；tests/test_support.h（夹具体系）；tests/CMakeLists.txt（devdesk_tests 显式清单 + 漏登记守卫 L414-418）；build-release/.ninja_log + build/.ninja_log（单 TU 时长）；docs/TESTING-DISCIPLINE.md（判据）；docs/research/2026-12-01-build-speed-bottleneck.md（编译占比与 TOP 慢 TU 前作，已复核一致）。扫描（外部）：无。
