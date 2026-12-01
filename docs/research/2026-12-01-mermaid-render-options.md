# mermaid 渲染路线调研（need#559 前置）

> 2026-12-01 · researcher · 范围：md 预览内渲染 mermaid 代码块，目标类型 flowchart(LR/TD) + erDiagram，其余降级代码块。
> 方法：GitHub 仓库/代码检索 + 一手 README/源码/官方许可页精读。网络走代理 + ospenssl 通道，共约 20 次 API/raw 调用。
> 本报告全部结论均有链接证据；「待验证」项明确标注。

## 结论（5 条）

1. **纯 C/C++ 的现成 mermaid 渲染引擎只有一家：`pthom/imgui_rich_md`（MIT，C++17，49★，2026-11-30 活跃）**，内置完整 mermaid 后端（parse 55KB + layout 95KB + draw 30KB，backends/mermaid/）。flowchart 全形态（TD/TB/BT/LR/RL、全部 node 形状、链/组/嵌套 subgraph）开箱即用；sequence/class 也有。**erDiagram 明确不支持**（docs/mermaid.md 逐型列表）。其余 C/C++「mermaid」仓库全是 JS 包装或生成器（过滤证据见排除清单）。
2. **无 webview 的桌面应用中渲染 mermaid，业界只有三种已被验证的模式**：① 原生 C++ 引擎直绘（imgui_rich_md 是唯一成品）；② QProcess 调 mmdc/mermaid-cli + SHA1 磁盘缓存（Qt 编辑器 md-editor v2.10 生产先例，diagramrenderer.cpp 一手源码）；③ 系统 WebView 承载 mermaid.js（Rust 应用 md-preview，5MB 二进制不捆 Chromium）。凡选择 mermaid.js 本身的应用都逃不掉 web 容器——因为 mermaid.js 硬依赖 DOM（Node 侧必须垫 svgdom/jsdom/dompurify，见 isomorphic-mermaid 的 README "under the hood it wires up svgdom, jsdom, dompurify"）。
3. **graphviz 现行为 EPL-2.0**（官网 /license/ 页一手 = "Eclipse Public License - v 2.0"；Fedora rawhide spec 标 epl-1.0/cpl-1.0——EPL 家族一致；仓库根 LICENSE 文件是 GPLv2 历史遗留，不以之为据）。弱 copyleft 可链接闭源应用，但专有分发需附 EPL 文本+免责声明。**mermaid→dot 转换器只有 2015 年停更的 `utensil/mermaid2dot`**（23★，MIT，JS）→ 映射层必须自研；MinGW 静态编译 graphviz 未见先例（MSYS2 只有动态包 mingw-w64-graphviz 16.1.2）。路线 C 可行性弱。
4. **mermaid.js 的离线执行底线是 Node 运行时**：mermaid-cli 最新版（mermaid 12.2.x）仍以 `puppeteer` 为 peerDependency（npm registry 一手），即 Node + Chromium/Edge；轻量替代 `isomorphic-mermaid`（15★，svgdom+jsdom 免浏览器）也要 Node。**QuickJS/WASM 内嵌执行 mermaid.js 无任何工作先例**（GitHub 检索零命中；WASM 方向只剩停更的 oovm/mermaid-wasm 3★ 与 Rust 系引擎自带的 WASM 出图——后者与无 webview 场景无关）。mermaid 包本体 npm unpackedSize 已 125MB，加上 Node 与依赖，任何 Node 侧路线安装面 ≥ 150MB 量级。
5. **预渲染路线有生产先例可抄**：保存/打开时后台跑渲染器 → SVG/PNG 缓存 → 预览消费缓存（md-editor 的 QProcess+mmdc+sha1 缓存就是此模式；SSG 侧 mdbook-mermaid-ssr、pandoc mermaid-filter 552★/timofurrer 90★ 为构建期预渲染先例）。**但 EUI-NEO 的 SVG 能力是 NanoSVG（3rd/nanosvg.h）——全文 grep 零处 text 支持，mermaid 出 SVG 全是 `<text>` 标签，直接喂会丢全部标签**（本机代码实证）。预渲染落 **PNG**（mmdc 原生支持 `-t dark -b transparent --size`）则完全绕开此坑，走 DevDesk 既有图片贴图路径（应该可行的依据）。

## 路线对比

| 路线 | 依赖/体积 | 双平台风险 | License | 工作量 | 主要风险 |
|---|---|---|---|---|---|
| **A. vendor imgui_rich_md mermaid 后端（C++17）→ EUI-NEO 适配层** | 零运行时；源码 ~200KB vendor 入仓；ImDrawList/ImFont 需 shim（~10 个绘图原语 + 文本测宽回调） | 低（纯 C++17，现有 MinGW/Clang 工具链，CI 零改动） | MIT（含 imgui_md LICENSE） | **M**（适配层）+ **M**（erDiagram 二期自补） | 布局是「可读性优先」自研风格，非 mermaid.js 像素级（docs/mermaid.md 明示）；ER 无现成 → 二期移植 erDb.ts(13KB)+erRenderer-unified.ts(3.4KB)，布局复用其自身 dagre 等价物；CJK 标签测宽需 POC 验证 |
| **D. 预渲染：保存时 QProcess → node+isomorphic-mermaid（或 mmdc 用系统 Edge）→ PNG 缓存 → EUI-NEO 贴图** | +Node 运行时 +npm 依赖 ≈ 150MB（isomorphic 线）/ >300MB（mmdc+Chromium 线）；mac/win 各带一份 | 中（需要双平台 node 分发与隔离执行；保存/打开首帧延迟 0.3~1.5s） | MIT 系（mermaid MIT、isomorphic MIT） | **S**（机制照抄 md-editor：QProcess+sha1 缓存+贴图） | 安装体重、依赖第三方运行时（DevDesk 轻资产原则冲突）；渲染结果与观感 = mermaid.js 官方 100% 一致；PNG 放大糊（可用 2x 出图）；node 版本漂移 |
| **B. Rust 引擎 embedding（frankenmermaid 或 selkie）** | +Rust 工具链（staticlib 双 target：x86_64-pc-windows-gnu / aarch64-apple-darwin）+ C ABI 胶水 + SVG→EUI-NEO 仍缺 text → 还得补文字层或 resvg | 中高（C++/Rust 双工具链进 CI；上游 10 个月龄高频变动） | frankenmermaid MIT+OpenAI/Anthropic Rider（非标准条款）；selkie MIT | **M+** | frankenmermaid 66★ 2026-02 才建仓、每日变动，锁版本追上游成本高；selkie（34★）2026-07-07 后 5 个月无提交且 **erDiagram 仅 parse 无 render**（src/diagrams/er/ 只有 mod/parser/types 三个文件） |
| **C. graphviz C 库布局 + 自映射 + 自绘** | EPL-2.0 弱 copyleft；静态 MinGW 未实证（官方 Windows 构建为 MSVC；MSYS2 仅动态包）；体积估 5–15MB 子集 | 高（Windows 构建链即门槛） | EPL-2.0 | **L** | mermaid→dot 转换器停更（2015）；自研 parse+映射+绘制三层；EPL 静态链接合规需翻倍小心 |
| **E. 系统 WebView（WebView2/WKWebView）+ mermaid.js** | 零自担体积但引入 web 容器 | 中 | MIT | **M** | 与 DevDesk 自绘 GUI（OpenGL 无 HWND 控件树）架构冲突：合成/焦点/输入穿透是已知深坑；md-preview 先例证明该模式只适合全窗口 webview 应用 |
| **F. QuickJS/WASM 内嵌 mermaid.js** | — | — | — | **L（其实不可行）** | 零工作先例；mermaid 硬依赖 DOM API，连 Node 都要 jsdom 垫片 —— 无 webview 前提下 QuickJS 违背事实，排除 |
| **G. 全自研引擎** | 零依赖 | — | — | **L+** | 用户明令最后兜底；imgui_rich_md 已证明现成 C++ 引擎存在，「两找」未排除前不可自研 |

## 推荐

**主推 A：vendor `pthom/imgui_rich_md` 的 mermaid 后端 + EUI-NEO 适配层，erDiagram 作二期补齐（补齐前 ER 块保持代码块显示）。**

- 落地依据：纯 C++17、MIT、活跃、有完整 corpus 测试（tests/mermaid/corpus/*.mmd 覆盖 flowchart LR/TD 全部方向与形状、嵌套 subgraph、错误降级路径）；与 EUI-NEO 同为 OpenGL/GLFW 系自绘栈，绘图原语（圆角矩形/线/折线/多边形/文本测宽/贴图）DevDesk 现有模块已具备（图标/桌宠/图表均为自绘），适配面 = ImDrawList 子集 shim + 字体测宽回调，无需新能力。
- 接入步骤粒度：① `third_party/imgui_rich_md_mermaid/` vendor 四文件 + LICENSE（锚点 release tag v1.0.0）；② 适配层 `src/platform/` 或 module 内实现 ImDrawList shim（~10 API）与字体测宽接口（EUI-NEO 文本 API 映射）；③ md4c CodeFence(mermaid) → `RichMd::Mermaid::parse+layout`，主线程外布局、逐图缓存 layout 结果；④ 降级策略：parse 失败/不支持类型 → 现有高亮代码块（imgui 后端对错误行还有行号提示可借鉴）；⑤ 二期：按 mermaid.js `packages/mermaid/src/diagrams/er/`（erDb.ts 13KB + erRenderer-unified.ts 3.4KB + styles.ts）移植 ER，布局复用自身 flowchart 的层级布局；⑥ POC 验收项：用户真实笔记 3–5 张 flowchart 对比 mermaid-live 观感、CJK 标签测宽、100 节点性能、暗色主题配色。
- 已知取舍（明示）：A 的布局与 mermaid.js 不逐像素一致（官方文档自述 "The goal is a readable diagram, not a copy of mermaid.js"）——若 POC 验收不过，**切 D**（预渲染 PNG，S 级工作量、观感 100% 一致，代价是 ~150MB Node 运行时进门）。

**备选 D**（若老板要「两周内全量效果优先」）：机制照抄 md-editor（QProcess + mmdc + sha1 缓存，diagramrenderer.cpp 一手）；出图走 PNG 绕开 NanoSVG 无 text 的硬伤；mac/win 各打包 node 运行时。D 与 A 不互斥——D 可作 A 落地前的临时通道，A 验收后再决定去留。

## 排除清单（含证据）

- **selkie（btucker/selkie）**：ER 仅 parse 无渲染（src/diagrams/er/ 目录只有 mod.rs/parser.rs/types.rs + er.pest）；pushed_at 2026-07-07（5 个月静默）；README 自标 "Still actively under development"。→ 不可作为 B 路线的 ER 完整实现。
- **frrankenmermaid（Dicklesworthstone/frankenmermaid）**：不是排除，是 B 路线唯一活体（66★、2026-12-01 仍在推进、ER 有 er_relationships.mmd fixture + golden 测试、CLI SVG 已实现）；其 license 为 MIT + OpenAI/Anthropic Rider（Restricted Parties 条款 → 非标准、vendor 需法务过目）→ B 的候选不因功能排除，因工程代价降级为备选。
- **名字带 mermaid 的 C/C++ 仓库（问题 1 甄别）**：pthom/imgui_rich_md 之外，`mermaid c++` 检索命中均为 Python/C#/JS 生成器（clustering-playbook、Formatter、mermaid-copy…）或 Qt 编辑器（ManuelAriasCalleja/Markdown-editor，GPL-3.0 且机制=QProcess 调 mmdc，源码 diagramrenderer.cpp 一手实锤）；无第二个真 C++ 渲染引擎。
- **nullean/mermaider（C#，65★）**：纯 .NET parser+layout+renderer、AOT ready —— 证明「原生重实现 mermaid」可行且有人在做，但 C# 无法静态接入 C++20 工程（需 .NET 运行时），仅作架构参考（其 dagre 移植思路与 A 路线二期 ER 同构）。
- **QuickJS/WASM 内嵌（问题 4）**：GitHub repo+code 检索「quickjs mermaid」零工作先例；结构证据 = mermaid-cli 官方至今用 puppeteer（peerDependency 一手），Node 侧也需 svgdom/jsdom/dompurify 垫片（isomorphic-mermaid README 一手）——mermaid 是 DOM 程序，不是纯 JS。
- **oovm/mermaid-wasm**：3★、2020 停更、MPL-2.0，无产出可查。
- **mermaid to dot：utensil/mermaid2dot**：23★、MIT、最后 push 2015-05-19（11 年未维护）→ 路线 C 的「现成映射」不存在。
- **graphviz 静态链接**：官方 Windows 构建为 MSVC 系；MSYS2 仅动态包（packages.msys2.org 一手：mingw-w64-graphviz 16.1.2，mingw64/ucrt64/clang64 repos）；MinGW 静态自编未检索到先例 → 列「待验证（POC 实证）」而非「确认可行」。
- **EUI-NEO 消费 mermaid SVG**：3rd/nanosvg.h 全文无 text 解析（本机 grep 实证：0 命中）→ 任何「SVG 进预览」路线（B/D 的 SVG 变体）都缺文字层，等价于自研 SVG text 或改用 PNG/resvg（resvg=Rust，引入即回到 B 的工具链成本）。

## 遗留 / 待验证

1. A 路线适配层工作量精确化：读 imgui_rich_md 实际 ImDrawList 调用面（预计 10–15 个原语）→ POC 头三日产出精确清单。
2. A 布局观感验收：用用户真实笔记 3–5 张对抗 mermaid-live（决定 A 去留/切 D）。
3. ER 二期移植工作量（暂估 1–2 周内，含测试）；或评估直接照 mermaid.js ER 输出形态自绘。
4. graphviz MinGW 静态构建可行性（仅当走 C 路线才需要；当前不推荐，不投入）。
5. D 路线 Linux 用户？（DevDesk 目标平台仅 macOS/Windows，无此问题）。
6. waist：EUI-NEO 文本测宽 API 名称与能力（md 换行/截断已有），POC 核对。

## 来源（关键一手）

精读：
- pthom/imgui_rich_md — README + docs/mermaid.md + backends/mermaid/*（mermaid_parse.cpp 55KB / mermaid_layout.cpp 95KB / mermaid_draw.cpp 30KB / mermaid_model.h）+ tests/mermaid/corpus/（flowchart_* 全方向、error_* 降级路径）。MIT，v1.0.0 tag。star49，pushed 2026-11-30。
- ManuelAriasCalleja/Markdown-editor — src/diagram/diagramrenderer.cpp（QProcess→mmdc/plantuml + QCryptographicHash(sha1) 缓存）。GPL-3.0（不可复用、只抄模式）。
- graphviz.org/license/ — "Eclipse Public License - v 2.0"（官方一手）；Fedora rawhide graphviz.spec License 行 = epl-1.0 AND cpl-1.0 …（二手交叉）；仓库 master LICENSE blob = GPLv2 历史遗留（git sparse 实证）。
- registry.npmjs.org（一手）：@mermaid-js/mermaid-cli peerDependencies.puppeteer=^25.0.0、deps mermaid=^12.2.0；mermaid dist.unpackedSize=130,831,486 B。
- tani/isomorphic-mermaid — README（svgdom+jsdom+dompurify，Node 免浏览器）。
- btucker/selkie — src/diagrams/er/（无 render）+ repo meta（pushed 2026-07-07）。
- Dicklesworthstone/frankenmermaid — README 能力表 + LICENSE（MIT+Rider 全文）+ crates/fm-{cli,core,layout} + fixtures/er_relationships.mmd。
- EUI-NEO/3rd/nanosvg.h — grep "text" 0 命中（本机实证）。
- msys2 包仓库 packages.msys2.org/api/search?query=graphviz（一手：mingw-w64-graphviz 16.1.2 动态包）。

扫描（二手线索，仅作引子）：
- vorojar/md-preview（Rust+系统 WebView，~5MB）／badboy/mdbook-mermaid 454★ + CommanderStorm/mdbook-mermaid-ssr（构建期预渲染）／raghur/mermaid-filter 552★ + timofurrer/pandoc-mermaid-filter 90★（pandoc 预渲染）／neongreen/mermaid-ast、abhinav/goldmark-mermaid（结构参考）。