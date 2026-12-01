# DevDesk 编译/测试速度瓶颈定位与提速方案（need#561）

> 2026-12-01 · researcher · 只读调研。范围：全流程（构建→测试→守卫→启动）分环节耗时量化 + 方案 A–J 对比与推荐（含追加 G/H/I/J 与外部指南 8 项核对）。
> 方法：本地一手（.ninja_log 双构建目录解析 / build.ninja / CMakeCache / CI 双平台日志 / ccache -s / 脚本源码结构）+ 外网一手文档（代理通道 12 次调用）。结论分级：已确认 / 待验证 / 推测。

## 结论（5 条）

1. **10 分钟基线的大头是守卫链，不是编译也不是链接（已确认）**。`scripts/check-module-isolation.sh:244-260` 是「模块 × 模块 × 逐文件」三层循环，每个文件 spawn 一次 grep——15 模块 × 14 对 × ~35 文件 ≈ **7000+ 次 MSYS2 进程 spawn**（每次 150-250ms）≈ 20 分钟级。实测：后台计时 >20 分钟未完成即中止（同期有在飞构建共享 CPU，此为下界）；脚本自注释 `build-test-run.sh:1156-1159` 亦承认守卫链「单次 10 分钟以上」；用户 560s 超时掐在守卫段与此吻合。
2. **「162MB 单体分钟级重链」假设不成立（已确认）**。Windows 链接器已是 lld（need#552：`build-test-run.sh:200-209` CMAKE_LINKER_TYPE=LLD 默认开；build.ninja 全线 `-fuse-ld=lld`）。实测 strip 后 60MB 的 devdesk_tests.exe 重链 **1.0-6.5s**、DevDesk.exe 5.7s。真正巨物是 Debug 580MB（未 strip -g），也有 lld 兜底；bfd 时代慢链接（ld 峰值 2.1-3.5GB 内存 + `--no-keep-memory`，见 `CMakeLists.txt:33-37` 注释）已被 need#552 化解。**方案 D 已是现状；G（模块 DLL 化）的前提「链接贵」不成立**。
3. **编译侧真身 = 测试二进制（已确认）**。devdesk_tests 一目标吃掉全仓编译量 34%（Debug：2882s / 253 TU / 均 11.4s）～ 44.5%（Release 历史聚合：6890s / 449 条目）；TOP 慢命令清一色测试 TU。**全仓零 PCH**（grep 零命中）——C 是真空白。
4. **EUI-NEO 是增量杀手（已确认）**。submodule 自身编译只占 ~2%（45-59 TU），但其头被 **613 个文件直连**（含 212 个测试文件）→ EUI-NEO 头一动 ≈ 近全量重编（本地实测一次 1145 TU / ~19 min，ccache 大面积 miss）。ccache 全程命中率 66.4%、13.7/20G。
5. **分环节基线**：冷全量 CI 6m27s（4 分片推 4 核）/ 本地 ~19 min（6-8 作业）；增量改 1 测试 TU ≈ 编 8-20s + 链 1-2s（**开发内循环本身不慢**）；全量测试 2814 用例 109s@4 片并行（本地默认 6 片，`build-test-run.sh:825-846`），但 **--filter 定点强制回退串行**（`build-test-run.sh:818-821`）；UI probe 本地时长无数据（待验证）；构建锁实测排队 270s（with-build-lock.sh 锁覆盖整脚本、30min 超时——守卫持锁 20min 会放大成全员等待）。

## 瓶颈量化表（一轮完整「编译+测试」）

| 环节 | 实测 | 等级 | 证据 |
|---|---|---|---|
| configure | 15s | 已确认 | ci-win 01:13:26→:41 |
| 冷全量构建 | CI 6m27s；本地 ~19 min | 已确认 | CI 日志；.ninja_log 12-01 12:26 会话（1145 TU / 1143s wall / 9512s cmd） |
| 增量构建（改 1 测试 TU） | ~10-25s | 已确认 | 12-01 18:38 会话：obj 18:38:31 → exe 18:38:32 |
| 重链（lld） | tests.exe 1.0-6.5s；reconfigure 触发 367 exe 重链风暴 ~18-25s | 已确认 | .ninja_log 11 条历史链接记录 |
| 全量测试 | 2814 例 109s@4 片；本地 6 片估 ~2 min | 已确认/推测 | ci-win L2986-2991 |
| --filter 串行（202 例） | 未单独计时 | 待验证 | need558-todo-all.log 无时间戳 |
| UI probe 段 | 无本地数据 | 待验证 | LastTest.log 空 |
| 守卫：module isolation | **>20 min 未完成（下界）** | 已确认（结构+下界实测） | 后台计时中止；脚本 L244-260 |
| 守卫：std include | awk 单遍 1049 文件，秒-分钟级 | 推测（结构判断） | check-std-includes.sh 无逐文件 spawn |
| 守卫：secret/glass/toolguard/docs | 秒级（脚本自述「同款秒级 grep」） | 已确认（自述） | build-test-run.sh:1196-1259 |
| 守卫自检链 | 40-60s | 已确认（自述） | build-test-run.sh:1268 |
| 守卫：Windows 交叉编译 | 本地已门控跳过（2026-11-30） | 已确认 | build-test-run.sh:1220-1221 |
| 构建锁排队 | 270s 实测（他人持锁） | 已确认 | tmp/need558-todo-all.log |
| app 启动+截屏 | 未测 | 待验证 | — |

## TOP 慢 TU（Release .ninja_log，单次编译时长）

test_markdown.cpp **173s** · test_todo_ui.cpp 122s · test_agent_ui.cpp 116s · test_settings.cpp 114s · test_streaming_proxy.cpp 94s · test_todo_ui（变体）94/89s · test_streaming_stress 68s · test_proxy_router 67s · notepad_probe 65s · github_api.cpp 65s——前 10 名 9 个是 devdesk_tests 的测试 TU。

## 方案对比（A-J + 新增 K）

| 方案 | 现状判定 | 预估收益 | 工作量 | 风险/备注 | 推荐 |
|---|---|---|---|---|---|
| A 模块库拆分 | **已实现**：module_* 全是 STATIC lib、显式文件列表（CMakeLists.txt:257-274；module_markdown/CMakeLists.txt:1-22） | — | — | — | 无需做 |
| B 测试二进制拆分 | 未做；但链接已 lld（1-6.5s）、分片并行已有（6 片）、壳层 8 文件被 tests 直编（tests/CMakeLists.txt:6-15，ccache 命中 0.15s/miss 23s） | 小（省秒级链接） | M | 每 exe 需 main/夹具、fail-fast 语义变化 | 观察后再定 |
| C PCH | **全仓零 PCH（真空白）** | 测试 TU 11-15s → 估 -30~50%；冷全量 19min → ~10-12min；EUI-NEO 变更日收益最大 | S-M | ccache 配套 `sloppiness = pch_defines,time_macros`；CMake target_precompile_headers 双平台成熟 | **第 3 顺位** |
| D 链接器 lld | **need#552 已做**（默认 LLD） | — | — | — | 无需做 |
| E unity build | 未做 | TU 数减，但与 ccache 正面冲突（任一源变→整 unity TU 重编）；本仓 **630 个匿名 namespace + 171 个 using namespace**，改造面大 | M-L | ODR/名字冲突（CMake UNITY_BUILD 文档语义） | 不推荐 |
| F ccache 调优 | 已配 BASEDIR/hash_dir=false/20G；命中率 66.4% | 小 | S | include_file_mtime 是「正确性换速度」（manual 明示 opt-out of safety measure），不建议 | 仅随 C 加 pch_defines,time_macros |
| G 模块 DLL 化 | 前提不成立（重链已 1-6.5s，省不动） | ≈0 | M-L | 违反 DEVDESK_STATIC=ON「单 exe 零外部 DLL」发布形态守卫（AGENTS.md §三）+ Inno/DMG 打包改造 + dylib 加载路径 | 不推荐 |
| H 测试迁 JS/TS | 未做 | 纯逻辑域可绕 C++ 编译 | L+ | C++ 实现无 JS 绑定基建（napi/ffi 对 C++ 类不可行）→ 只能测「规格」不测「实现」，覆盖面损失本质性；UI/GL 域不可迁 | 不推荐；长期纯算法抽核后仍在 C++ 侧测 |
| I 删冗余测试 | 2887 例（test_modules 2399） | 省执行秒级（全量并行才 2 min） | M | 删除须 qa-tester 把关（测试纪律三问） | 转测试资产治理议题 |
| J 合并测试 | 未做 | 执行层省 setup 开销（小）；编译层 unity 同 E 冲突 | M | 同 E | 低优先 |
| **K 守卫链工程化（新增）** | module isolation 逐文件 grep spawn | **>20min → <30s**（7000+ spawn → ~210 次或单遍组合扫）；连带缩短锁持有时间 | **S** | 零语义风险（同 pattern 同文件集；守卫自检链兜底验证仍活） | **第 1 顺位** |

**外部指南 8 项核对**：LTO 全仓未开（无白送点）；gc-sections 已配（EUI-NEO/CMakeLists.txt:177-188 非 Debug 档 + DevDesk.exe 链接 flags）；mold 不支持 PE——Windows 侧正确候选 lld（**已在用**），macOS 侧 ld64 现状即可；Defender/企业 AV 加白——本机 Defender 服务不可程序化查询（Get-MpPreference 0x800106ba，疑企业第三方 AV 接管），**建议人工确认一次** `D:\project\gui\DevDesk\build\`、`build-release\`、`D:\software\ccache-devdesk\` 加白（零代码成本，业界常见 20-30%+，指南转述值、待验证）；盘已是 NVMe SSD（Get-PhysicalDisk 实测）；RAM disk 对 20G ccache 不现实（低价值）；IWYU 长期 P3（613 文件 EUI-NEO 头依赖是最大头，与 C 互补）。

## 推荐组合（拍板顺序，对照「编译测试就没低于 10 分钟」基线）

1. **K1（S）**：check-module-isolation.sh 单遍化——per（own,other）对一次 `grep -rnF` 替代逐文件循环，或单次组合 pattern 扫 src/。**唯一动一处就破 10 分钟基线的杠杆**。
2. **K2（S，纪律）**：开发内循环统一 `--dev`（2026-11-26 老板令已是口径）；守卫只在收口/QA 轮跑（`--dev` / DEVDESK_FAST_TEST 机制已在，属执行纪律确认）。
3. **C（S-M）**：devdesk_tests + 各模块目标 PCH（EUI-NEO 头 + core 头 + doctest 头）；ccache 同步加 `sloppiness = pch_defines,time_macros`。
4. **观察后再定**：测试侧编译仍痛才评估 B；I/J 转测试资产治理。

**目标值**：
- 收口完整门禁轮：560s 超时 → **~5-7 min**（增量构建 30s + 测试 2 min + probe 1-2 min + 守卫 <1.5 min + 启动）
- 开发内循环（--dev）：改 1 TU → **10-30s**（现状已达标——内循环不慢，慢在全量轮与守卫）
- 冷全量（EUI-NEO 变更日）：本地 19 min → **~10-12 min**（PCH 后）；CI 6.5 min → ~4-5 min

## 待验证清单

1. module isolation 单遍化后的实测（当前 >20min 是共享 CPU 下的下界）
2. PCH 实际收益 POC（单目标 PCH on/off 各编 20 TU 对比）
3. UI probe 段本地时长（CI 无 GUI 全跳过、本地无日志）
4. Defender/企业 AV 加白前后实测（服务不可程序化查询，需人工）
5. --filter 串行 202 例的实际秒数
6. CI ccache（workspace 1G）是否真命中（CI 构建 6.5 min 疑似全 miss，命中则 CI 还能降）
7. .ninja_log v7 同 output 多条目语义（本报告 duration 均取自实际运行记录；个别历史条目与文件 mtime 有出入，不影响结论量级）

## 来源

**一手（本地）**：build-release/.ninja_log（2719 条解析：会话聚类/TOP20/per-target 聚合/链接分布）、build/.ninja_log（1773 条）、build-release/build.ninja（链接边 248 obj、LINK_FLAGS）、CMakeCache.txt、tmp/ci-win-4583c837.log（时间戳分段）、tmp/ci-mac-4583c837.log、tmp/need558-todo-all.log、ccache -s、scripts/build-test-run.sh:200-209/818-846/1156-1268、scripts/check-module-isolation.sh:244-260、scripts/check-std-includes.sh（结构）、scripts/with-build-lock.sh:5、CMakeLists.txt:33-37/257-274、tests/CMakeLists.txt:3-386/595。
**外部（代理通道 12 次调用，均已成功取回正文）**：
- LLVM CMake 文档（LLVM_BUILD_LLVM_DYLIB：大项目以「少量大库」而非多 dll 控链接/加载成本——G 的旁证）https://llvm.org/docs/CMake.html
- llvm-mingw（lld 是 Windows/MinGW 成熟默认链接器及差异清单）https://github.com/mstorsjo/llvm-mingw
- ccache 官方 manual（sloppiness 各项语义/代价；pch_defines、time_macros 用法）https://github.com/ccache/ccache/blob/master/doc/manual.adoc
- CMake UNITY_BUILD 文档（unity 批量构建机制与语义）https://cmake.org/cmake/help/latest/prop_tgt/UNITY_BUILD.html
- ninja build_log.cc（日志按 output 记录、重跑更新——测量口径依据）https://github.com/ninja-build/ninja/blob/master/src/build_log.cc

## 数据附录

**A1. Release 会话表（.ninja_log × 文件 mtime 聚类，节选）**：10-30 09:52（58 cmd）；11-25 15:54（155 cmd / 990s wall）；**12-01 12:26（1276 cmd / 1143s wall / 9512s cmd ≈ 近全量重编）**；12-01 14:51（102 cmd / 255s）；12-01 15:13（397 cmd，其中 367 个 exe 重链 / 18s——reconfigure 触发）；12-01 18:38（1 TU 重编 + 重链，增量最小环）。

**A2. Debug 会话表（节选）**：11-30 18:50（36 编 + 59 链 / 334s）；11-30 19:03（1 编 + 1 链）；**12-01 19:07（486 编 + 6 归档，145s wall——在飞任务实测，ccache 大面积命中）**。

**A3. per-target 编译聚合（Release，sum/n/avg/share）**：devdesk_tests 6890s/449/15.3s/44.5%；libgit2 607s/268；devdesk_platform 443s/40；module_todo 411s/21/19.6s；module_release 397s/28；module_markdown 343s/29；agent 323s/30；eui_neo 309s/45（2.0%）；schedule 262s；memory 243s；settings 233s；ui_kit 217s；terminal 208s；core 190s。（Debug：devdesk_tests 2882s/253/11.4s/34%；eui_neo 328s/59。）注：Release 的 449 条目含 command 变体历史重跑，Debug 253 与源文件数一致。

**A4. 链接分布（Release，382 条 exe 链接记录）**：p50=1.5s、p90=2.0s、max=6.5s（devdesk_tests.exe）、DevDesk.exe 5.7s、ui_driver 1.4s；静态库归档全部 ≤3.6s。

**A5. ccache -s**：cacheable 99.47%；hits 66.36%（direct 77.5%）；misses 33.64%；cache 13.7/20G。

**A6. 规模底数**：devdesk_tests 源 253 文件（显式列表 tests/CMakeLists.txt:3-386）；REGISTER_TEST 2887 例 / 298 文件（test_modules 2399）；probe exe 60 个 + tests/ui_driver（build-release/tests 实测 62 个 exe）；EUI-NEO 头直连 613 文件（tests 212）；匿名 namespace 630 处 + using namespace 171 处。

**A7. 工具与读取（对照预算）**：Bash 15 次（grep/计时/磁盘/Defender 查询）；ctx_execute 16 次（大文件解析 12 + 网络 4 批）；Read 6 次；后台守卫计时 1 次（中止）。网络调用 12 次（含通道探测），4 篇一手文档取回成功；无 WebFetch/WebSearch。
