# TE-HOME-ART-00 · 住宅现状测绘与空间适配评估

**静态调查已完成，提交研发总控外审。工程、产品、生产维持 HOLD。**

现屋名义平面 12.85 × 7.35 m。前门与门廊朝 +Z，主海窗朝 +X。建议保留原址和主体，先验证窗榻及沙发雨夜视线，再择用成熟门窗、廊檐和陈设。整屋采购暂缓。原泊位、通镇路及存档锚点属于保护对象。

[接力与外审口径](TE-HOME-ART-00_RESUME.md) · [完整测绘报告](evidence/home-art-00/TE-HOME-ART-00-REPORT.md) · [测绘值和证据索引](evidence/home-art-00/index.json)

---

# TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC · 独立离线证据 QA 复核、勘误与冻结建议 · 2026-12-18

**SUN_SHADOW_DIAGNOSTIC_EXECUTION_QA=PASS_SCOPED · RAW_ABA_RECOMPUTE_QA=PASS_SCOPED · ABA_PROTOCOL_VALIDITY_QA=PARTIAL · ABA_CONTROL_REPRODUCTION_QA=PARTIAL · TOGGLE_INTEGRITY_QA=PASS_SCOPED · SHADOW_RESTORATION_QA=PASS_SCOPED · PROTECTION_QA=PASS_SCOPED · ATTRIBUTION_BOUNDARY_QA=PASS_SCOPED · DIRECTIONAL_SHADOW_HYPOTHESIS=INCONCLUSIVE · DIAGNOSTIC_INDEPENDENT_QA_STATUS=PARTIAL · GPU_CHANNEL_TIMING=UNKNOWN · ROOT_CAUSE_STATUS=SUSPECTED · RECOMMENDED_CLOSURE=APPROVED_PARTIAL_RECOMMENDED · RECOMMENDED_PERF_GOVERNANCE=FROZEN_PENDING_LANCE_APPROVAL（仅建议不自批）· WORKSPACE_GATE=PASS · ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE=HOLD · LANCE_ART_SIGNOFF=NOT_RUN。**

研发总控第一次 GitHub 外审裁决 `ACCEPTED_PARTIAL / READY_FOR_OFFLINE_QA`。独立离线会话（Antigravity Gemini 4 Neon Medium，与前序 `TE-PERF-RENDER-02-DIAGNOSTIC` 离线 QA 同线程、零本轮开发上下文，已披露同模型家族边界，全量确定性 Python 原始复算）严格离线完成 QA-0/A/B/C（`0` Godot/headless、`0` sample/xctrace、`0` 正式窗/热测/新消融、`0` Xcode、`0` 生产与历史改动）。核验本地 `godot/` 474 Blob（`dd938212...`）与公开过滤 467 Blob（`096cef77...`）均与锁定 `b58ff448`/R02 一致，19 路径真实档聚合指纹不变（`1cef8283...`），预注册协议 SHA `583aca26...` 与 `.cache` 6 份保全原件 100% 吻合（同时披露未归档 stdout 及单提交合入导致的纯时间预注册证明局限）。直接解压 `raw/e1_sun_csm_aba.json.gz` 独立复算全 `2,638` 个完整帧间隔（`C1=871/16.739404 s`、`T=900/16.583956 s`、`C2=867/16.511385 s`，连续误差 `0.000 ms`），确认主事件峰 `126.229 / 123.048 / 57.407 ms`、Leg 4 直行 `27/30/28` 与 `C1↔C2` 漂移 `0.402 ms`、逐帧阴影开关 100% 一致及 11 项已采 `WorldSun` 属性 100% 相等。**追加勘误**：(1) 累计 `49.834745 s` 超计划 `49.5 s` `+0.334745 s` 源自继承 `_window()` `0.23 s` 轮询量化，不能称严格未超 `49.5 s`；(2) `C1` 11 块分块挂载（`295→306`）违反全窗约束不可豁免，波相未重置（`feet.y` 仅代理），与 `C2=57.407 < 80 ms` 共同决定唯一正式裁决 **`INCONCLUSIVE`**；(3) `sun_csm_aba.gd:469` 的 `restoredExactly` 仅核对 `present` 与 `shadowEnabled` 且未采属性不在证明范围，`build_evidence.py` 硬编码字面量（含 `105 s` vs `host.json` `100.151 s`）已改由原始证据独立核验；(4) `T=123.048 ms` 属直接工程反例说明关方向光阴影未消除症状，但不证 CSM 零贡献或锁定他因。建议本阶段 `APPROVED_PARTIAL` 收口、公共性能集中治理 `FROZEN_PENDING_LANCE_APPROVAL`，不重启已收口阶段、不启 `PERF-RENDER-04`/R01/Xcode/猫海切片，维持全部历史 FAIL/债与整体 HOLD。新增公开证据仅 `0.0475 MiB`，完成第二次许可过滤快照与匿名校验后立即停机，等待总控实际最终外审及 Lance 审批。

[独立 QA 报告](evidence/perf-render-03-sun-csm-diagnostic-qa/report.md) · [独立门禁](evidence/perf-render-03-sun-csm-diagnostic-qa/gates.json) · [QA-A 原始复算](evidence/perf-render-03-sun-csm-diagnostic-qa/raw-aba-recompute.json) · [QA-0/B/C 协议与恢复审计](evidence/perf-render-03-sun-csm-diagnostic-qa/protocol-and-protection-audit.json) · [独立索引](evidence/perf-render-03-sun-csm-diagnostic-qa/index.json) · [接力追加](TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC_RESUME.md#4-独立离线证据-qa-复核勘误与收口建议2026-12-18--零运行--零生产改动)

---

# TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC · WorldSun 方向光阴影单变量有界 L3 诊断（同步 DIAGNOSTIC 批准收口）· 2026-12-18

**PRIOR_DIAGNOSTIC=APPROVED_PARTIAL（保留独立离线 QA PARTIAL 与 D0/D1/D2 授权 EXHAUSTED，无 R01）· SUN_SHADOW_DIAGNOSTIC_EXECUTION=PASS_SCOPED · ABA_PROTOCOL_VALIDITY=PARTIAL · ABA_CONTROL_REPRODUCTION=PARTIAL · TOGGLE_INTEGRITY=PASS · DIRECTIONAL_SHADOW_HYPOTHESIS=INCONCLUSIVE · SHADOW_RESTORATION_GATE=PASS · PROTECTION_GATE=PASS · GPU_CHANNEL_TIMING=UNKNOWN · ROOT_CAUSE_STATUS=SUSPECTED · DIAGNOSTIC_INDEPENDENT_QA_STATUS=NOT_RUN · WORKSPACE_GATE=PASS · ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE=HOLD · LANCE_ART_SIGNOFF=NOT_RUN。**

零生产改动、零 profiler/`sample`/`xctrace` 单进程受监督完成 `WorldSun.shadow_enabled` `C1 ON → T OFF → C2 ON`（各完整 `16.5 s` 原路线，锁定源码 `b58ff448`，`1/1` 进程 `gameExit=0 / loggerExit=0 / 21/21 nominal+AC_FULL / 105 s <= 180 s`，`0/1` 补跑，19 路径真实档 SHA 不变 `1cef8283...`，预注册协议 SHA `583aca26...`）。逐帧校验阴影切换 100% 准确、退出 100% 恢复，`C1↔C2` Leg 4 直行漂移 `0.402 ms <= 0.5 ms`。主事件窗 `[tTurn, tTurn+800 ms]` 峰值：**`C1=126.229 ms`**（`dc=2,171`）、**`T=123.048 ms`**（`yaw=-134.82°`, `dc=1,075` 降 `-50.5%`, `306/306` 分块零挂载）、**`C2=57.407 ms`**（`yaw=-134.70°`, `dc=2,112`）。因 `C2<80 ms` 且 `C1` 在 `wMs=8946..9126 ms` 挂载 11 块远端分块，严格按预注册规则判 `INCONCLUSIVE`（禁止补刷）；同时实测 `T` 关阴影后仍于同折返点触发 `123.048 ms` 长帧，表明关方向光阴影不足以消除尖峰（且永不作生产修复）。本轮授权已耗尽，建议冻结公共性能专项、保留全部历史 FAIL/债与整体 `HOLD`，呈报 Lance 裁决猫/海品质范围例外。新增公开证据 `0.2515 MiB <= 1 MiB`，立即停机等待总控实际 GitHub 外审。

[诊断接力](TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC_RESUME.md) · [预注册协议](evidence/perf-render-03-sun-csm-diagnostic/preregistered-protocol.json) · [A/B/A 分析](evidence/perf-render-03-sun-csm-diagnostic/aba-analysis.json) · [门禁](evidence/perf-render-03-sun-csm-diagnostic/gates.json) · [报告](evidence/perf-render-03-sun-csm-diagnostic/report.md) · [总索引](evidence/perf-render-03-sun-csm-diagnostic/index.json)

---

# TE-PERF-RENDER-02-DIAGNOSTIC · 独立离线证据 QA 复核与勘误 · 2026-12-18

**SOURCE_PROTECTION_QA=PASS_SCOPED · FRAME_RECOMPUTE_QA=PASS_SCOPED · CLOCK_ALIGNMENT_QA=PARTIAL · PROBE_SEMANTICS_QA=PARTIAL · STACK_EVIDENCE_QA=PARTIAL · CSM_PROPOSAL_REVIEW=PARTIAL · DIAGNOSTIC_INDEPENDENT_QA_STATUS=PARTIAL · TURN_REPRODUCTION=OBSERVED（既有 D1 原始帧，非新实机复现）· GPU_CHANNEL_TIMING=UNKNOWN · ROOT_CAUSE_STATUS=SUSPECTED · ROLLBACK=APPROVED_SCOPED（三项 P1 保持 CLOSED_VERIFIED_SCOPED 不重启）· POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL · TURN_SPIKE_SUBGATE=FAIL · WORKSPACE_GATE=PASS · ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE=HOLD · LANCE_ART_SIGNOFF=NOT_RUN。**

研发总控第一次 GitHub 外审裁决 `ACCEPTED_PARTIAL / READY_FOR_OFFLINE_QA`。干净独立会话（Antigravity Gemini 4 Neon High，零前序上下文，已披露同模型家族局限，全量确定性 Python 原始文件复算）严格离线完成 QA-A/B/C/D（`0` Godot、`0` sample/xctrace、`0` 正式窗/热测/消融、`0` 生产/历史改动、`0` 新 worktree、`0` Xcode 安装）。核验本地 `godot/` 474 Blob（`dd938212...`）与公开过滤 `godot/` 467 Blob（`096cef77...`）均与锁定 `b58ff448`/R02 一致，19 路径真实存档聚合指纹不变（`1cef8283...`）。**QA-A**：由 `raw/d1_frames_and_telemetry.json.gz` 独立复算全 844 帧（`16.503726 s`、`mean 19.554 ms`、`P95 fl/NR 25.226/25.227 ms`、`max 108.871 ms` @ `f=594`、`>33.333=8 / >50=4 / >100=1`、1 有效/1 补跑/1 sample/`0/0` 退出/8/8 `nominal+AC_FULL`），勘误 FPS 舍入（`51.140` vs `51.139`）、偶数 P50 口径（真中位数 `19.073` / floor `19.070` vs 上中位数 `19.076`）及 `f=0` 非完整起点（剔除后 `n=843` 与 `windows[0]` 一致）。**QA-B**：证实 `process_frame` 先于 `_process`（`godot/` 0 处自定义 priority），勘误 `diag_turn_spike.gd` 中 `interToProcStartMs` 文档矛盾与 `drawSyncOtherResidualMs` 公式失效（842/843 帧归零，仅 `f=542` 因触发文件写盘 `0.550 ms` 得 `0.219 ms`），追加 `f=594` 修正非 `_process`/非 `_physics_process` 残差 `106.662 ms`（仍非 GPU 独占计时），指明记录 `i` 存在 `yaw`/`dc`/`renderCpuMs` 跨帧偏移及内部采样扰动子集并非严格同一场景/路线阶段的可比样本。**QA-C**：核实主线程 `1,295` 分母、三处互斥等待 `662+276+58=996/1,295 (76.91%)`、驱动提交 `71` 与 `0` 编译命中，勘误线程数实为 `35` 调用图条目 / `27` 独立 OS 线程 ID（非 35/28 物理线程）、worker `12,902` 与 `118` 互斥等待存在 `112` 嵌套不可相加、`0x3ff6430` 直接 `AGXMetal` 命中 `26/40`、`SpaceBudget` 8 区实为 `2,503` 遮挡 / `60,115` 阴影三角（非 `2,493 / 59,815`），并澄清 `481/1.08M` 属资产/子树总量而非当帧 CSM 提交。**QA-D（仅审查不执行）**：收紧唯一候选 `DIAG-CAND-01`（`WorldSun.shadow_enabled` 单变量、完整 16.5 s 原路线、无 profiler、排除转换期、双控制 `>=80 ms` 且 `T<50 ms` 并双侧降 `>=50%`、`INCONCLUSIVE` 禁补刷），标明 Xcode 为粗估并调和磁盘读数（`36/35/37.65 GiB`）。维持全部历史 FAIL/债与整体 HOLD，新增证据仅 `0.0779 MiB`，完成第二次许可过滤公开快照与匿名校验后立即停机，等待总控实际最终外审及 Lance 审批。

[独立 QA 报告](evidence/perf-render-02-diagnostic-qa/report.md) · [门禁](evidence/perf-render-02-diagnostic-qa/gates.json) · [QA-A 帧复算](evidence/perf-render-02-diagnostic-qa/frame-recompute.json) · [QA-B 探针时钟勘误](evidence/perf-render-02-diagnostic-qa/probe-and-clock-audit.json) · [QA-C 采样资产核查](evidence/perf-render-02-diagnostic-qa/sample-and-asset-audit.json) · [QA-D 提案审查](evidence/perf-render-02-diagnostic-qa/csm-proposal-review.json) · [索引](evidence/perf-render-02-diagnostic-qa/index.json) · [接力追加](TE-PERF-RENDER-02-DIAGNOSTIC_RESUME.md#5-独立离线证据-qa-复核与勘误追加2026-12-18--零运行--零生产改动)

---

# TE-PERF-RENDER-02-DIAGNOSTIC · 公共渲染转向尖峰有界 L3 根因诊断（同步 ROLLBACK 批准收口）· 2026-12-17

**ROLLBACK=APPROVED_SCOPED（Lance 批准，`PERF-VIS-CULL-01`/`PERF-VIS-G21-01`/`PERF-GI-OCCLUSION-01` 正式 `CLOSED_VERIFIED_SCOPED`，保留原始 `false`/`gameExit=1`/333/437 限制，无 R01）· DIAGNOSTIC_EXECUTION=PASS_SCOPED · TURN_REPRODUCTION=OBSERVED · CPU_STACK_EVIDENCE=SCOPED · GPU_CHANNEL_TIMING=UNKNOWN · ROOT_CAUSE_STATUS=SUSPECTED · L3_AUTHORIZED=true（仅本轮诊断）· PRODUCTION_CODE_CHANGE_AUTHORIZED=false · POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL · WORKSPACE_GATE=PASS · ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE=HOLD · LANCE_ART_SIGNOFF=NOT_RUN。**

零生产改动诊断锁定源码 **`b58ff448c307ac7fa614f312c768b80d82def9f4`**（本地 `godot/` 474/474 Blob 零差异；有效受监督进程 `1/1` `gameExit=0 / loggerExit=0 / 8/8 nominal+AC_FULL`，另保留 `1/1` 启动前语法错 0 帧补跑；19 真实档 SHA 不变 `1cef8283...`）。原路线 16.504 s 短窗（844 帧，仅诊断）在 Leg 5 `f=594`（`yaw=-135.43°`, 紧接 `f=593` `dc` 骤增 `1,735→2,447`）复现 **`108.871 ms`**（次帧 `28.161 ms`），四时间戳分解证 `sceneProcSpanMs=1.088 ms`、`physSpanSumMs=1.092 ms`、`procEndToPfMs=107.754 ms`、`rCpuMs` 跳升 3.9×（`4.810 ms`）、分块/室内挂卸 `0`。精确包裹 `f=594` 的 3 s `/usr/bin/sample`（漂移 `<0.011 ms`、直行扰动 `+0.172 ms`）证实：Godot 主线程单线程渲染（`86.7%`），`76.9%`（`996/1,295`）阻塞于 `IOSurfaceSharedEvent waitUntilSignaledValue`（`662`）、`CAMetalLayer nextDrawable`（`276`）与 `_MTLCommandBuffer waitUntilCompleted`（`58`），驱动提交 `71`、`WorkerThread 0..9` `99.63%` 空闲、`MTLCompiler` `0` 命中、Metal GPU 计时 `UNKNOWN`。提出唯一优先候选 `DIAG-CAND-01`（`WorldSun` 4 级联 CSM 纯诊断 A/B/A 隔离，未执行）及 Xcode 磁盘成本评估（35–36 GiB 可用 vs 15–30 GiB 瞬时需求）。`RENDER-TURN-SPIKE-01` P1 与 `RENDER-JITTER-01` P0 严格分账、全部历史 FAIL/债及整体 HOLD 不变。公开证据共 `0.2624 MiB`，立即停机等待总控实际 GitHub 外审。

[诊断接力](TE-PERF-RENDER-02-DIAGNOSTIC_RESUME.md) · [报告](evidence/perf-render-02-diagnostic/report.md) · [门禁](evidence/perf-render-02-diagnostic/gates.json) · [D0 能力矩阵](evidence/perf-render-02-diagnostic/d0-capability-and-plan.json) · [D1 实测](evidence/perf-render-02-diagnostic/d1-summary-and-clock-alignment.json) · [D1 采样栈](evidence/perf-render-02-diagnostic/d1-sample-analysis.json) · [D2 裁决与提案](evidence/perf-render-02-diagnostic/d2-verdict-and-proposal.json) · [总索引](evidence/perf-render-02-diagnostic/index.json)

---

# TE-PERF-RENDER-01-ROLLBACK · 独立 L2 定向 QA 复验 · 2026-12-17

**ROLLBACK_SOURCE_EQUIVALENCE_QA_GATE=PASS_SCOPED · ROLLBACK_VIS_TOWN_QA_GATE=PASS_SCOPED · ROLLBACK_VIS_G21_QA_GATE=PASS_SCOPED · ROLLBACK_GI_LIGHTING_QA_GATE=PASS_SCOPED · ROLLBACK_F5_F9_PROTECTION_QA_GATE=PASS_SCOPED · ROLLBACK_INDEPENDENT_QA_STATUS=PASS_SCOPED · WORKSPACE_GATE=PASS · HISTORICAL_PERF_RENDER_01_QA_STATUS=FAIL · POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL · TURN_SPIKE_SUBGATE=FAIL · LEGACY_SHORE_LOOP_GATE=FAIL · LONG_THERMAL_E01_10MIN_GATE=NOT_RUN · RESOURCE_RESIDENCE_GATE=PARTIAL · ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE=HOLD · LANCE_ART_SIGNOFF=NOT_RUN · L3_AUTHORIZED=false。**

零生产改动独立复验锁定源码 **`b58ff448c307ac7fa614f312c768b80d82def9f4`**（Antigravity Gemini 4 Neon Medium 独立会话，已披露同模型家族局限；`1/1` 受监督默认生产进程、`0/1` 补跑、`0` 正式窗重跑、`nominal+AC_FULL`、`loggerExit=0`，诚实保留原始 `gameExit=1` 源于 Godot GLTF 导入器将 104 个含 `.` 节点名规范化为 `_`，333/333 非点号节点 `0` 失配）。**QA-0**：本地 `godot/` 474/474 Blob 与 R02 一致、公开 `godot/` 467/467 Blob 与 R02 一致；保留开发原始两项 `false`/`gameExit=1` 并追加 4 项勘误（纠正开发 GI 分类与 `cottage_glb_root` 少 4 网格归因——实为 `_setup_cottage_doors` reparent 4 个前门视觉网格至 `cottage_front_door_Hinge`；说明开发 `RESUME` 与 `verification-summary.json` 的 quality=92 vs 84 重编码 MAD 差异）。**QA-A/B/C**：远景盐风镇 `23/23`、浅水 `G21Life`/活体螃蟹/Near 阴影（无镜头水线分割）、合并 `437/437 (328/105/4)` + 21/21 关键遮挡件（含全部 5 个 `A85 retained Sash`）+ 12/12 `OutdoorsA8` 与真实室内日间 (`66.87 vs 67.14, -0.4%`) / 雨夜 (`26.26 vs 26.20, +0.2%`) 均恢复；三个新增 P1 分别建议 `CLOSED_VERIFIED_SCOPED_RECOMMENDED` 但不自行关闭。**QA-D**：19 真实档指纹不变（`1cef8283...`），隔离 C 槽真实 `F5`→原生移动转向 `4.037 m / 35.29°`→`F9` 恢复误差 `0.0 m / 0.0°`，前后实采 GI 不变。4 张零试用猫实拍与证据共 `0.992 MiB`。保留全部历史 FAIL/债，维持 HOLD，立即停机等待总控最终外审。

[独立 QA 报告](evidence/perf-render-01-rollback-qa/report.md) · [门禁](evidence/perf-render-01-rollback-qa/gates.json) · [QA-0 静态对照](evidence/perf-render-01-rollback-qa/qa0-static-and-gi-reference.json) · [实机汇总](evidence/perf-render-01-rollback-qa/verification-summary.json) · [索引](evidence/perf-render-01-rollback-qa/index.json)

---

# TE-PERF-RENDER-01-ROLLBACK · VIS / GI 双项受控撤回（L2 开发第一阶段）· 2026-12-17

**ROLLBACK_SOURCE_EQUIVALENCE_GATE=PASS_SCOPED · ROLLBACK_VIS_TOWN_GATE=PASS_SCOPED · ROLLBACK_VIS_G21_GATE=PASS_SCOPED · ROLLBACK_GI_LIGHTING_GATE=PASS_SCOPED · ROLLBACK_PROTECTION_GATE=PASS_SCOPED · WORKSPACE_GATE=PASS · DEV_GATE=READY_FOR_REVIEW · QA_LEVEL=L2 · ROLLBACK_INDEPENDENT_QA_STATUS=NOT_RUN · HISTORICAL_PERF_RENDER_01_QA_STATUS=FAIL（永久留档，撤回后正式性能未重测继承阻断）· ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE=HOLD · LANCE_ART_SIGNOFF=NOT_RUN · L3_AUTHORIZED=false。**

仅针对失败候选 `cba49922` 的 5 个生产脚本（`asset_library/coast_world_stream/main/reef_water/world_loader.gd`，`+10/-87`）执行安全反向补丁，锁定新受测生产源码 **`b58ff448c307ac7fa614f312c768b80d82def9f4`**（与前序 R02 `1f0ebac9` 的 `godot/` 树哈希 `dd938212d912b6078f36865830dc282142431ffd` 及 474/474 Blob 逐字节一致，0 残留 `perf_render_01` 符号，同时移除 `_perf_gi_demoted_meshes` 生命周期风险与 S2-A 非对称 VIS 耦合）。不回退仓库/台账/历史工具与证据，不重跑五段正式性能，不试探新 VIS/GI，不启 L3。

单进程受监督默认生产自测（1/1 有效进程、0 补跑、10/10 `nominal + AC_FULL`、`loggerExit=0`，另保留 1 次启动前监督拒收记录；诚实披露 `gameExit=1` 源于脚本两项硬编码常量并已离线复算）：**RB-A** 离岸 `(55,1.85,-14)` / `(28,1.85,-15.5)` 与跨原 `z=-22` 盐风镇 `23/23` 建筑、`NorthHeadlandUpland`、橄榄树及道路完整恢复（保留小屋室内 S2-A 预算）；**RB-B** 浅水 `(39.5,0.35,11)` 恢复 `aboveWaterFar=false`、`nearMeshShadowOn=28`、`nearG21Visible=35/35`、活体招潮蟹 `5/5`（保留高空 `wl+1.80` G20.1 预算）；**RB-C** SDFGI 启用、20/20 误筛遮挡件与 12/12 `OutdoorsA8`（153 岩块/石阶）恢复 `STATIC`（保留 105 处合法 `DYNAMIC`），真实室内日间 100 帧 `meanLum 66.94 vs QA GI_OFF 67.14 (-0.3%)`、雨夜 130 帧 `26.27 vs 26.20 (+0.3%)`；**RB-D** 19 真实档指纹不变（`1cef8283...`）、隔离 C 槽 `F5/F9` 稳定、R02 `(3.0,9.5)` 返岸 `0.5542 m <= 0.65 m` 及 R02 默认 ON 着色器/FFT 完好。新增三项 P1（`PERF-VIS-CULL-01`/`PERF-VIS-G21-01`/`PERF-GI-OCCLUSION-01`）仅标修复待独立复验不自行关闭；`RENDER-TURN-SPIKE-01` P1、`RENDER-JITTER-01` P0、猫商业许可 P0、原 OA01/PERF-RENDER-01 FAIL 等全部保留。5 张零试用猫实拍与证据包总计 `1.371 MiB`。立即停机，等待研发总控实际 GitHub 外审。

[撤回接力](TE-PERF-RENDER-01-ROLLBACK_RESUME.md) · [门禁](evidence/perf-render-01-rollback/gates.json) · [源码等价性](evidence/perf-render-01-rollback/source-equivalence.json) · [自测汇总](evidence/perf-render-01-rollback/verification-summary.json) · [索引](evidence/perf-render-01-rollback/index.json)

---

# TE-PERF-RENDER-01 · HOLD 状态独立定向 QA（L2）· 2026-12-17

**VISIBILITY_QA=FAIL · GI_CONTRIBUTION_QA=FAIL · GI_INCREMENTAL_COST_QA=PASS_SCOPED_DIAGNOSTIC_ONLY · PERF_ROLLBACK_QA=PASS_SCOPED · PROTECTION_QA=PASS_SCOPED · VIS_RECOMMENDATION=REVERT_RECOMMENDED · GI_RECOMMENDATION=REVERT_RECOMMENDED · SURFACE_PERFORMANCE_GATE_OA01_ON=FAIL（继承 `23.037 ms > 23.012 ms`, 3 帧 `>100 ms`）· TURN_SPIKE_SUBGATE=FAIL · LEGACY_SHORE_LOOP_GATE=FAIL（历史保留）· RESOURCE_RESIDENCE_GATE=PARTIAL · LONG_THERMAL_E01_10MIN_GATE=NOT_RUN · WORKSPACE_GATE=PASS · QA_LEVEL=L2 · PERF_RENDER_01_INDEPENDENT_QA_STATUS=FAIL · QA_STATUS=FAIL · ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE=HOLD · LANCE_ART_SIGNOFF=NOT_RUN。**

零生产改动复验锁定源码 `cba49922210124209b7a5b0041650c387b8e87c7`（本地开发 HEAD `47796fc3`，第一阶段公开快照 `20c39096`，前序 R02 源码 `1f0ebac9`；干净独立 Antigravity Neon 会话，已披露同模型家族限制；`3/3` 独立进程、`3/3` 12.2 s 短窗、`0` 正式窗重跑、`1/1` 解析启动负样本保留）。修正开发口径：`ablation.gd` 的 `drawWaitMs` 是残差非 GPU 独占实测、Metal GPU 计时 `UNKNOWN`、转向尖峰根因仍 `UNKNOWN/SUSPECTED`；开发 `indoor_cottage_day` 机位在小屋南墙外（`z=1.2`）仅等 16 帧；实际降级为 `251` 网格/`616,975` 面（非 `858,353`）与 `OutdoorsA8` `12` MultiMesh/`1,587` 实例（非 `13`/`1,585`）。

**QA-A（`VISIBILITY_QA=FAIL`，建议 `REVERT_RECOMMENDED`）**：近相位第一人称对照（`dt=0.183–0.193 s`）证实两项直接可见 P1 回归：(1) 离岸船高 `(55.0, 1.85, -14.0)` 与近边界 `(28.0, 1.85, -15.5)`（`x>=11.5, z>=-16.0`）整片裁除可见盐风镇屋顶群、`NorthHeadlandUpland` 山体与岬角橄榄树，留悬空道路细线；(2) `_above_water_far` 下调至 `wl+0.12` 在海面浮游时无差别隐藏全部 `35–36` 块 `G21Life` 与 `28–33` 露头阴影，实拍浅水 `(39.5, 0.35, 11.0)` 两只活体招潮蟹凭空消失。R02 `(3.0, 9.5)` 返岸 PASS（`0.5576 m`），`--no-s2a-energy-opt` 仅旁路远镇 VIS 半段。

**QA-B（`GI_CONTRIBUTION_QA=FAIL` · `GI_INCREMENTAL_COST_QA=PASS_SCOPED_DIAGNOSTIC_ONLY`，建议 `REVERT_RECOMMENDED`）**：`cat_tok` 误筛 `5` 个 `A85 | retained Sash` 窗框、壁炉火膛/过梁/石饰、2 段厨房台面及 `153` 个 `OutdoorsA8` 岩块/石阶；独立启动级真实室内（`is_player_indoors=true`，95–130 帧稳定）实拍证实 SDFGI 遮挡丢失致雨夜壁炉亮度 `+124%`（`MAD 31.36/255`）、日间 `+31%`、卧室 `+57%`。固定 `VIS=ON` 三进程启动级括号（全 `nominal + AC_FULL / exit=0,0`，漂移 `-0.134/-0.076 ms`）测得 GI 单项仅 **`-0.083 ms` mean / `-0.403(fl) -0.413(nr) ms` P95（`+0.257 FPS`）**。19 真实档指纹（`1cef8283...`）与隔离 `F5/F9` 全通（8 张公开对照图均零试用猫）。核实本机未装 Xcode（`xctrace` 不可用，`/usr/bin/sample` 可用），已审查 L3 最小诊断提案（未授权、未执行），维持 HOLD 并立即停止。

[独立 QA 报告](evidence/perf-render-01-qa/report.md) · [门禁](evidence/perf-render-01-qa/gates.json) · [QA-0 勘误](evidence/perf-render-01-qa/errata-and-qa0.json) · [VIS 与回退](evidence/perf-render-01-qa/visibility-and-rollback.json) · [GI 审计与三进程归因](evidence/perf-render-01-qa/gi-audit-and-attribution.json) · [L3 审查](evidence/perf-render-01-qa/turn-and-l3-review.json) · [索引](evidence/perf-render-01-qa/index.json)

---

# TE-PERF-RENDER-01 · 公共渲染预算与转向卡顿集中治理（L2 开发第一阶段）· 2026-12-17

**SHORT_ATTRIBUTION_GATE=PARTIAL · SURFACE_PERFORMANCE_GATE_OA01_ON=FAIL · SURFACE_PERFORMANCE_GATE_OA01_OFF_SUSTAINED=PASS（转向 FAIL）· TURN_SPIKE_SUBGATE=FAIL（`RENDER-TURN-SPIKE-01` P1）· REEF_PROTECTION_GATE=PASS · RAIN_NIGHT_PROTECTION_GATE_30S=PASS · CROSS_SYSTEM_PROTECTION_GATE=PASS · REAL_SAVES_19_PATHS_GATE=PASS · LEGACY_SHORE_LOOP_GATE=FAIL（历史保留）· QA_LEVEL=L2 · QA_STATUS=NOT_RUN（本轮；原 OA01 FAIL 保留，R01 回退与 R02 着色器子项均已 APPROVED_SCOPED 收口）· ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE=HOLD · LANCE_ART_SIGNOFF=NOT_RUN。**

锁定受测生产源码 `cba49922210124209b7a5b0041650c387b8e87c7`（相对 R02 `1f0ebac9` 仅增量改动 `godot/scripts/{main,asset_library,world_loader,reef_water,coast_world_stream}.gd` `+87/-10`，提供总开关 `--no-perf-render-01` 与分项开关 `--no-perf-render-01-vis` / `--no-perf-render-01-gi`，零改动 R02 着色器/FFT/`vertex()`/水柱/LA01-03/`lighting_env.gd`/猫/地形碰撞/存档/剧本）。P0 诊断（2,428 帧）+ 两类同进程 A/B/A 消融（6/6 短段）证实：(1) 裁除 230 m 外被岬角完全遮挡的盐风镇 + 水上深海海床（`max_y <= -4.5 m`）与水上 G20 露头阴影（`vis_budget`，漂移 `0.000/0.012 ms`）净降 `-0.796 ms` mean / `-1.324 ms` P95；(2) 纯诊断 `sdfgi_off_diag` 净降 `-5.497 ms` P95（`24.50 → 19.00 ms`），GLB 审计查出小屋 251 个非结构软装/饰品（`~858k` 面）与 1,585 个 `OutdoorsA8` 草木散布被误标 `GI_MODE_STATIC`，遂在不关 SDFGI 前提下纠正为 `GI_MODE_DYNAMIC`（保留结构静态 GI 弹射）；(3) 微秒切分证实第 5/9/13 航腿 `yaw≈-135°` 百毫秒长帧中 GDScript 仅 `0.02 ms`、物理 `0.5 ms`、`rCpu 1.2–2.1 ms`、分块/室内挂卸均为 `0`，且隔离远镇或 SDFGI 后仍存 `71.7–145.6 ms`（Metal GPU timer `UNKNOWN`）。

五组独立进程正式实游全 `nominal + AC_FULL`、`exit=0/0`（另保留 1 份暂停菜单中断的雨夜技术无效负样本，已用 1/1 补跑）：**Surface ON（PERF ON + OA01 ON，45 s）`55.187 FPS / mean 18.120 ms / P95 23.037(fl&nr) ms / max 145.638 ms`（较同批 OFF `53.289 FPS / 24.406(fl) 24.423(nr) ms` 净降 `-1.369/-1.386 ms` P95、`+1.898 FPS`，但仍超 `23.012 ms` `+0.025 ms` 且含 3 帧 `>100 ms` 折返尖峰 → `FAIL`）**；**Surface OA01 OFF（PERF ON + OA01 OFF，45 s）`57.827 FPS / P95 22.137(fl) 22.139(nr) ms / max 129.960 ms`（持续过线 `-0.875 ms`，2 帧 `>100 ms` 转向 FAIL）**；Reef ON 30 s `59.832 FPS / P95 19.786(fl) 19.812(nr) ms`（17/17 原生与隔离 F5/F9 `schemaVersion=2.1.0, townStory=g33b` 全通）；Rain-Night ON 30 s `52.411 FPS / P95 20.473(fl) 20.478(nr) ms / max 24.025 ms`（仅 30 s 保护，非 E01 10 分钟热长测）；`(3.0, 9.5)` 返岸、V08 原泊位小艇/`dry_hull`、FFT 远镇暂停恢复、6 张零试用猫视觉对比及 19 真实档指纹（`1cef8283...`）全部通过。新增登记 `RENDER-TURN-SPIKE-01`（P1，关联但不等同/不关闭历史 `RENDER-JITTER-01` P0），维持 `ENGINEERING_GATE=HOLD`，提交 L3 扩范围提案后立即停机，等待研发总控实际 GitHub 外审。

[PERF-RENDER-01 接力](TE-PERF-RENDER-01_RESUME.md) · [门禁](evidence/perf-render-01/gates.json) · [归因](evidence/perf-render-01/attribution.json) · [转向事件](evidence/perf-render-01/turn-events.json) · [正式性能](evidence/perf-render-01/performance.json) · [保护](evidence/perf-render-01/protection.json) · [索引](evidence/perf-render-01/index.json)

---

# TE-OCEAN-ART-01-R02 · HOLD 状态独立定向 QA（L2）· 2026-12-17

**VARIANT_SPECIALIZATION_QA=PASS_SCOPED · ROLLBACK_EQUIVALENCE_QA=PASS_SCOPED · ON_OPTICAL_BOUNDARY_QA=PASS_SCOPED · CNC_SHORT_ATTRIBUTION_QA=PASS_SCOPED_DIAGNOSTIC_ONLY · VISUAL_BOUNDARY_QA=PASS_SCOPED · FIXED_FIXTURE_SHORE_LOOP_QA=PASS_SCOPED · CROSS_VARIANT_ISOLATED_SAVE_QA=PASS_SCOPED · G34C_OFF_CASCADE_QA=PASS_SCOPED · LEGACY_SHORE_LOOP_GATE=FAIL · SURFACE_PERFORMANCE_GATE=FAIL · REEF_PERFORMANCE_GATE=PASS_SCOPED（继承）· RESOURCE_RESIDENCE_GATE=PARTIAL · WORKSPACE_GATE=PASS · QA_LEVEL=L2 · R02_VARIANT_SUBITEM_QA_STATUS=PASS_SCOPED · QA_STATUS=FAIL（整体，原 OA01 FAIL 保留）· ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE=HOLD · LANCE_ART_SIGNOFF=NOT_RUN。**

零生产改动复验锁定源码 `1f0ebac9226e87ed2738f9582195a9c8bff5e37c`（本地开发 HEAD `8d008215`，第一阶段公开快照 `2d45f4b4`；干净独立 Antigravity Neon 会话，已披露同模型家族边界；0 次正式 45/30 s 窗重跑，0 次补跑）。独立展开两变体验证 `vertex()` 逐字节一致、OFF 全 9 函数归一化源码与 `8848c1f2` 100% 一致（零 OA01 符号）、`oa01_optics_weight/s2b_optics_weight` 零加载后非端点写入、`a01_art_weight` 三天气非二值（实测 `1.0/0.30/0.0`）、`town` 仅 1 个海面材质 `CoastalOceanA7`。修正开发口径：22 组转译仅覆局部 `body`，ON `full_submerged` / `sky_storm_w`（含 `==0.999` 边界 `0.000793` 线性差）/ `detail>0.0001` 属窄过渡近似截断（`<=0.001`）非全局严格恒等，非一致分支 `ripples` 隐式导数已单列风险；`-26.7%` 仅源码字节而非 GPU 指令数（分通道 `UNKNOWN`）；拆清开发 `protect_on`（`12/16`, `4 false`, `exit=1`）与 `reef_on`（顶层 `16/16` + 嵌套 `7/7`, `exit=0`）。

同进程固定 V01 `C1/N/C2`（`gameExit=0, loggerExit=0`，14/14 `nominal / AC_FULL`，漂移 `-0.028/-0.241 ms`）复验 ON 收益 **`-0.862 ms` 均值 / `-1.178 ms` P95（fl/NR 同值）/ `+2.017 FPS`**；近相位 `0.059–0.092 s` 视觉对消除开发 `V05` 8.28 s 失同步疑点（`MAD 39.524 → 8.577/255`，2 张新代表图零试用猫）；`(3.0, 9.5)` ON/OFF 返岸 PASS（`0.5493/0.5551 m`, `LAND`，保留历史 `(4.5, 2.2)` FAIL）；ON 写 → OFF 读非空隔离档（`schemaVersion=2.1.0, townStory=g33b`）与 19 真实档指纹（`1cef8283...`）全通（保留 `qa_c_off` 键名笔误致 `exit=1, loggerExit=0`）。继承 45 s 海面 ON `24.455 ms` / OFF `23.375 ms` FAIL 与 `RENDER-JITTER-01` P0、猫商业许可 P0 等全部既有债务，维持 HOLD，建议保留 `1f0ebac9` 待审批转入有界公共性能治理。立即停止。

[独立 QA 报告](evidence/ocean-art-01-r02-qa/report.md) · [门禁](evidence/ocean-art-01-r02-qa/gates.json) · [静态与光学边界](evidence/ocean-art-01-r02-qa/static-and-optical-audit.json) · [C1/N/C2 复验](evidence/ocean-art-01-r02-qa/cnc-attribution.json) · [视觉/夹具/存档](evidence/ocean-art-01-r02-qa/visual-fixture-save.json) · [索引](evidence/ocean-art-01-r02-qa/index.json)

---

# TE-OCEAN-ART-01-R02 · 海洋着色器执行效率定向攻坚（L2 开发第一阶段）· 2026-12-17

**VARIANT_SPECIALIZATION_GATE=PASS_SCOPED · ROLLBACK_EQUIVALENCE=PASS_SCOPED · R1_SHORT_ATTRIBUTION_GATE=PASS · R2_VISUAL_AND_PROTECTION_GATE=PASS_SCOPED · R3_FIXED_FIXTURE_SHORE_LOOP_GATE=PASS_SCOPED · R3_G34C_OFF_PROBE_GATE=PASS · LEGACY_SHORE_LOOP_GATE=FAIL（历史保留）· SURFACE_PERFORMANCE_GATE=FAIL · REEF_PERFORMANCE_GATE=PASS · V09_RISK_SCREEN_15S=PASS_DIAGNOSTIC_ONLY · RESOURCE_RESIDENCE_GATE=PARTIAL · WORKSPACE_GATE=PASS · QA_STATUS=NOT_RUN（R02；原 OA01 FAIL 保留，R01 回退子项 APPROVED_SCOPED）· ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE=HOLD · LANCE_ART_SIGNOFF=NOT_RUN。**

锁定受测生产源码 `1f0ebac9226e87ed2738f9582195a9c8bff5e37c`（相对 R01 `26b08b63` 仅改 `godot/` 下 4 文件：`coastal_ocean_common.gdshaderinc`、`coastal_ocean.gdshader`、`coastal_ocean_oa01.gdshader`、`world_loader.gd` `+3/-2`，`main.gd`、`vertex()` 及全部冻结系统零改动；本地交接 HEAD 相对受测源码 `godot/` 零差异）。采用单源 `#include` + `#define OCEAN_OA01_VARIANT` 编译期端点专门化：OFF 预处理 `35,072 B`（片元归一化代码与历史 `8848c1f2` 100% 一致），ON 预处理 `40,988 B`（较 R01 合并版 `-26.7%`），22/22 端点数学误差 `0.0`。

R1 同机位 V01 五短窗（全 `nominal + AC_FULL`、`exit=0/0`）全过提前停止门槛：`O − H = -0.203 ms` 均值 / `-0.471 ms` P95（`+0.643 FPS`）；`N vs avg(C1, C2) = -0.716 ms` 均值 / **`-0.843(fl)/-0.841(nr) ms` P95（`+1.874 FPS`）**，`C1↔C2` 漂移 `0.076/0.287 ms <= 0.5 ms`。R2 7 机位 `O vs H` 与 `N vs C` 对照、2 段 720p 短片（零试用猫，诚实披露实机海钟未冻结）、V06 3/3、V08 `13.86 m` 复登同艇与 `dry_hull`、FFT 暂停 `0` / 恢复 `+63`、LA01/02/03、隔离非空档 F5/F9（于 `reef-on` 窗后 16/16 全通）及 19/19 真实存档指纹未变全部通过。R3 仅改私有诊断夹具（零改生产碰撞/地形、保留 `-1.35 m / 0.65 m / 14.0 s` 判据）：无岩开阔沙滩 `(3.0, 9.5)` 预检与 ON/OFF 返岸均 PASS（`0.5487 / 0.5486 m`，`LAND`），干净 G34-C OFF 短探针（`--no-g34c-dive-journal --g34c-case outer-off`）`gameExit=0, loggerExit=0` PASS。

R4 四段独立进程正式窗 + 可选 V09 15 s 筛查全 `nominal + AC_FULL`、`exit=0/0`（GPU 分通道 `UNKNOWN`）：**Surface ON `53.058 FPS / P95 24.455 ms / max 139.758 ms`（FAIL，较 R01 ON `-0.803 ms`）**、**Surface OFF `55.550 FPS / P95 23.375 ms / max 129.105 ms`（FAIL，较 R01 合并 OFF `-1.686 ms` 且紧贴历史 `8848c1f2` `23.300 ms`）**、Reef ON `59.837 FPS / P95 19.913 ms`（PASS）、Reef OFF `59.999 FPS / P95 19.864 ms`（PASS）、V09 ON 15 s 筛查 `51.873 FPS / P95 20.677 ms`（仅诊断，不替代 E01 10 min）。两段 45 s 海面仍超 `23.012 ms` 绝对门槛并复现公共第 5 航腿 `>100 ms` 尖峰，按硬门槛维持 `ENGINEERING_GATE=HOLD`，保留 `RENDER-JITTER-01` P0、猫商业许可 P0 及全部历史债务。使用 1/1 次解析无效重试（已留档），0 次性能重试。立即停机，等待研发总控实际 GitHub 外审。

[R02 接力](TE-OCEAN-ART-01-R02_RESUME.md) · [门禁](evidence/ocean-art-01-r02/gates.json) · [变体绑定](evidence/ocean-art-01-r02/variant-bindings.json) · [五短窗归因](evidence/ocean-art-01-r02/short-attribution.json) · [正式性能](evidence/ocean-art-01-r02/performance.json) · [夹具分诊](evidence/ocean-art-01-r02/fixture-triage.json) · [索引](evidence/ocean-art-01-r02/index.json)

---

# TE-OCEAN-ART-01-R01 · HOLD 状态独立定向 QA（L2）· 2026-12-17

**ROLLBACK_EQUIVALENCE=PASS_SCOPED · SURFACE_PERFORMANCE_GATE=FAIL · SHORE_LOOP=FAIL · V06_V08_PROTECTION=PASS_SCOPED · RESOURCE_RESIDENCE_GATE=PARTIAL · WORKSPACE_GATE=PASS · QA_LEVEL=L2 · QA_STATUS=FAIL（原 OA01 FAIL 保留）· ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE=HOLD · LANCE_ART_SIGNOFF=NOT_RUN。**

零生产改动复验锁定源码 `26b08b63a9db1f0c3e27241d77d334912c94aa9d`（首次公开开发快照 `e511ba49`，本地开发 HEAD `71edf1ca`；干净独立 Antigravity Neon 会话，已披露模型独立性边界，0 次重试，4 组 QA 运行全 `loggerExit=0`）。直接解析原始 GLSL 源码完成 22 组端点核验（`R01 OFF == 8848c1f2`、`R01 ON == 11f9ac06`，误差 `0.0`）并查验全片元其余分支与 7 张三联图；无冲突 flag 的 G34-C OFF 短探针实证级联绑定正确，并定位 `gameExit=2` 为继承守卫 `g34c/independent_performance.gd:5` 仅认 `outer-off`（`G34C_OFF_PROBE_EXIT=PARTIAL`）。

继承三方 45 s 正式海面性能全 **FAIL**（A `23.300` / B `25.061` / C `25.258 ms > 23.012 ms`）。单进程 V01 固定机位 A/B/A 12.2 s 短诊断（100% `nominal + AC_FULL`、289 块、4045 节点）干净复现并反转合并着色器 OFF 相对历史着色器的 **`+2.0 ms` 均值 / `+2.3 ms` P95** 开销（A1 `56.441 FPS / P95 18.618 ms` → B `50.695 / 20.946 ms` → A2 `56.407 / 18.585 ms`，GPU 分通道仍 `UNKNOWN`，不解除 HOLD）。ON/OFF 配对返岸分诊实证两项失败均为既有诊断路线与世界实体不匹配（5 s 入水点海床 `CoastalTerrainCollider` 位于 `-0.915/-0.911 m` 高于 `-1.35 m`；目标 `(4.5, 2.2)` 落入 `A02RockCollider_berm_anchor_n1` 内部导致停于 `0.936 m > 0.65 m`），非 OA01/R01 回归，`SHORE_LOOP` 按原判据维持 `FAIL`。19 项真实存档 100% 未变。建议在审批后并行评估着色器路径拆分与已证公共瓶颈治理。立即停止，等待研发总控实际外审与 Lance 审批。

[独立报告](evidence/ocean-art-01-r01-qa/report.md) · [门禁](evidence/ocean-art-01-r01-qa/gates.json) · [GLSL 核查](evidence/ocean-art-01-r01-qa/glsl-equivalence.json) · [A/B/A 归因](evidence/ocean-art-01-r01-qa/aba-attribution.json) · [返岸分诊](evidence/ocean-art-01-r01-qa/shore-triage.json) · [索引](evidence/ocean-art-01-r01-qa/index.json)

---

# TE-OCEAN-ART-01-R01 · 回退契约定向补正 L2 开发交接 · 2026-12-17

**ROLLBACK_EQUIVALENCE=PASS_SCOPED · SURFACE_PERFORMANCE_GATE=FAIL · SHORE_LOOP=FAIL · V06_V08_PROTECTION=PASS_SCOPED · RESOURCE_RESIDENCE_GATE=PARTIAL · WORKSPACE_GATE=PASS · QA_STATUS=NOT_RUN（原 OA01 FAIL 保留）· ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE=HOLD · LANCE_ART_SIGNOFF=NOT_RUN。**

锁定生产源码 `26b08b63a9db1f0c3e27241d77d334912c94aa9d`（相对 `11f9ac06` 仅改 `godot/shaders/coastal_ocean.gdshader` `+9/-7` 行，`vertex()` 与其余冻结生产文件零改动）。R0 将 18 项未门控浪谷/浪冠/混色/雨夜底色参数收口至 `oa01_w`，12 组晴雨与边界反例证明 `R01 OFF == 8848c1f2` 且 `R01 ON == 11f9ac06`（误差 `0.0`），V01/V02/V05/V07/V09 视觉三方对照与 S2-B/G34-C 级联实测通过。

M4 Metal 1080p Medium FSR2 `0.77` 全程 `nominal + AC_FULL` 三方 45 s 海面实测全部 **FAIL** `P95 ≤ 23.012 ms`：A（历史 `8848c1f2` 诊断绑定）`56.092 FPS / P95 23.300 ms / max 103.933 ms`；B（R01 OFF）`52.199 FPS / P95 25.061 ms / max 101.937 ms`；C（R01 ON）`52.213 FPS / P95 25.258 ms / max 118.351 ms`。三方均复现第 5 腿转向 `>100 ms` 尖峰，且合并着色器 B/C 较独立历史着色器 A 额外慢 `+1.76–1.96 ms` P95（GPU 分通道计时 `UNKNOWN`，本轮不做性能优化）。独立保护 V06 3/3、V08 同艇复登 `13.86 m`、FFT 远镇暂停 `0` / 恢复 `+62` 及 19 项真实存档未变通过；`shoreLoop` 复现 `0.9356 m > 0.65 m`（`LAND, gameExit=1`）原样保留。立即停机，等待研发总控实际 GitHub 外审。

[R01 接力](TE-OCEAN-ART-01-R01_RESUME.md) · [R01 门禁](evidence/ocean-art-01-r01/gates.json) · [R01 性能](evidence/ocean-art-01-r01/performance.json) · [R0 等价证明](evidence/ocean-art-01-r01/r0-equivalence.json) · [R01 索引](evidence/ocean-art-01-r01/index.json)

---

# TE-OCEAN-ART-01 · 独立 L2 复验 · 2026-12-17

**QA_STATUS=FAIL，PERFORMANCE_GATE=FAIL，ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE=HOLD。** 开发外审 ACCEPTED_PARTIAL。WORKSPACE_GATE=PASS，Lance 美术 NOT_RUN。

锁定 11f9ac06，原画质晴海 ON/OFF 的 P95 为 25.671/25.832 ms，均超过 23.012 ms。开发和复验十次百毫秒长帧均在同类折返。浅礁数值过线，V09 短窗相对恶化待查。关闭 OA01 仍有新着色公式。建议保留 ON，先申请补正回退，再按共同瓶颈证据裁决。未实施修复，等待总控 GitHub 外审和 Lance 审批。

[独立报告](evidence/ocean-art-01-qa/REVIEW.md) · [诊断](evidence/ocean-art-01-qa/diagnosis.md) · [提案](evidence/ocean-art-01-qa/proposal.md) · [接力](TE-OCEAN-ART-01_RESUME.md)

下方开发自述及历次结论仅供追溯。

---

# TE-OCEAN-ART-01 · 海面与水下仰视光学品质生产 L2 开发交接

**DEV_GATE=PASS_SCOPED · QA_LEVEL=L2 · QA_STATUS=NOT_RUN · ENGINEERING_GATE=READY_FOR_EXTERNAL_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · LANCE_ART_SIGNOFF=NOT_RUN**

2026-12-16 · 同步 **TE-LIFE-ART-03 技术 `APPROVED_PARTIAL` 正式收口**（`LICENSE_METADATA_GATE=PASS`、`ENGINEERING_GATE=READY_TO_ADVANCE`、不启 LA03-R01，保留 `8848c1f2` 许可补正、四项总控勘误与全部历史债）。

本轮锁定生产源码 `11f9ac060c4beb33ad23804d4b56cabf2d2fdda9`（相对 `8848c1f2` 仅改 3 文件：`main.gd +4`、`world_loader.gd +2`、`coastal_ocean.gdshader +345/-28`，新增默认 `0.0` 双门控 `oa01_optics_weight` 与独立回退开关 `--no-ocean-art-01`；零改动 FFT 契约、海面网格/顶点位移、浪花泡沫、`reef_optics.gdshaderinc`、`reef_water.gd`、地形、存档、猫咪与 LA01/02/03）。O0 单变量 FSR2 `0.77`（`1478×832`）vs Native `1.0`（`1920×1080`）消融证实 FSR2 非根因，缺陷全部在 `coastal_ocean.gdshader`。(1) **V01/V02/V09 海面光学**：替换 2 阶白斑云反射为 2 阶旋转平滑大气天光+真水介质 Schlick 菲涅尔（`F0=0.02`）+物理 GGX 太阳高光+浪谷/浪冠次表面立体感；复用既有 `s2b_fft_normals` 级联 1 黄金比例旋转采样与各向异性足迹/解析风浪消除 4:1 平行条纹、夜间 8-bit 量化环与近岩折射鬼影；(2) **V05 水下仰视（日/夜）**：精确内部介质菲涅尔（`cos_c=0.661`）+出射余弦衰减消除白边轮廓与云条涂抹，雕刻立体 TIR 浪底，锁定 `tir_alpha 0.985..0.996` 杜绝天空直漏，雨夜补克制稀疏雨滴凹痕；(3) **V07 岸浪/飞溅与 V03/V04 水柱/泛白**：仅完成共因诊断不擅改冻结范围，分别归独立 `OCEAN-ART-02` 与水柱提案。

四段同源码原画质正式实游（M4 Metal `1920×1080` FSR2 `0.77`，全 `exit=0 / entry=nominal / AC_FULL`，持续负载均等价 `nominal→fair`）全部无退化过线：海面 45 s ON **`51.81 FPS / P95 25.028 ms`**（OFF `51.35 / 25.050`，`ΔFPS +0.46 / ΔP95 -0.022 ms`），浅礁 30 s ON **`59.96 FPS / P95 21.159 ms / P99 22.839 ms / 0 帧 >33.333 ms`**（OFF `59.96 / 21.161 / 23.161`）；V09 雨夜 15 s 保护窗 `39.65 FPS / P95 27.548 ms`（无猫），V05 固定机位 ON−OFF 资源增量 `DC +0 / Nodes +0 / Res +0 / Tris +0`。V06 3/3 跨水线、V08 泊位登艇驶出 `13.90 m` 下水复登同艇、FFT 远镇暂停（`Δ=0`）与返海恢复（`Δ=50`）、6 组开关隔离、17/17 浅礁原生玩法+隔离 `F5/F9`+船档保护+LA03 离返及 19 真实档指纹全通；全部摘要数值与 21 条中间/失败记录均经脚本复算核验。等待研发总控实际外审，已立即停止。

[RESUME](TE-OCEAN-ART-01_RESUME.md) · [原始证据索引](evidence/ocean-art-01/index.json) · [门禁](evidence/ocean-art-01/gates.json) · [性能](evidence/ocean-art-01/performance.json)

---

# TE-LIFE-ART-03 · 受控元数据补正（`TE-LIFE-ART-03-METADATA-CLOSURE`）

**CONTROLLER_VERDICT=APPROVE_PARTIAL_CONDITIONAL · TESTED_PROD_SHA=473df382 · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · LANCE_ART_SIGNOFF=NOT_RUN**

2026-12-16 · 仅执行受控元数据补正与总控终审勘误（零运行、零重导、零逻辑改动、零新 worktree，保留全部开发与独立 QA 历史原件）：(1) 修正 `godot/assets/reef/LICENSES.md` 中 LA03 资产与生成器指纹为实际锁定值（GLB `266,408 B / 260.16 KiB / 36978ab7...`；生成器 `29,980 B / e1ed6d86...`），核实除 `LICENSES.md` 外全部 Godot 代码/资产/场景/着色器及生成器 Blob SHA 与受测源码 `473df382` 完全一致；(2) 追加四项总控勘误：独立草甸 ON 原始检查为 `15/15`（查询零增量另有计数证据）；流式升级累计 `25→30` 但逐分块检测为 `0`，完整重挂降为 `PARTIAL`；珊瑚 AABB 重叠与外围高差属几何风险指标而非已证网格穿刺/悬空；固定机位资源结论仅限受测范围。不将元数据提交冒充重测源码，等待总控核验与 Lance 最终审批。

[元数据勘误](evidence/life-art-03/qa/metadata-closure-errata.json) · [独立报告](evidence/life-art-03/qa/REVIEW.md#6-总控最终外审勘误与受控元数据补正te-life-art-03-metadata-closure--2026-12-16) · [RESUME](TE-LIFE-ART-03_RESUME.md#6-受控元数据补正与总控终审勘误te-life-art-03-metadata-closure--2026-12-16)

---

# TE-LIFE-ART-03 · 独立 L2 定向 QA

**QA_LEVEL=L2 · QA_STATUS=PARTIAL · ART_SAMPLE_GATE=PARTIAL · RESOURCE_RESIDENCE_GATE=PARTIAL · ENGINEERING_GATE=READY_TO_ADVANCE_RECOMMENDED · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · LANCE_ART_SIGNOFF=NOT_RUN**

2026-12-16 · 零生产源码/资产/生成器/着色器/`LICENSES.md`/冻结剧本改动验证锁定源码 `473df3822a494d2b8b3e25f64319b7d0c3b7fdf2`（开发公开快照 `e3b15ecc`）。QA-0 核实 `LICENSES.md` 仍记旧哈希（`235.87 KiB / 8b677d6b / b195d060` vs 实际 `260.16 KiB / 36978ab7 / e1ed6d86`），生成器确属 100% 原创 CC0-1.0 无外部导入，勘误留待开发方受控补正；11 项开发失败/中间样本本地全在。

QA-A 独立实测 PARTIAL：206 海草、8 脑、10 盘、9 巨藻真实 shader/uniform/顶点色与 TheRLab 枝珊瑚保护核验通过，中心掩埋/悬空与全 8 角包络出水均 0（最小水线净空 `0.978–2.055 m`），4 采摘留白根中心侵入 0；新记非阻断 P2/ART 留项为 20 对珊瑚仍有 3D AABB 重叠（含 `brain_0_vs_plate_1`）、陡坡 5 点边缘高差 `>0.35 m` 及近景视觉待 Lance 签收。QA-B PASS_SCOPED：6 组回退矩阵（实际网格+uniform）、16/16 原生控制、7/7 隔离 `F5/F9`、两类离返、真实流式分块卸载重挂（`streamedTilesUpgraded 25→30`）及 19 真实档指纹全通。QA-C PARTIAL：四窗独立非对称路线全 `exit=0 / nominal / AC_FULL / groundingQueryDelta=0` 过线（浅礁 ON `59.869 / P95 19.758 ms` vs OFF `59.968 / 19.711`；断崖 ON `59.821 / 20.686` vs OFF `59.996 / 20.907`）；证实开发 460 帧长帧与固定 3 航腿 `x≈39.0` 折返强相关，独立非对称路线上周期消失（保留 ON 单次 `90.806 ms` 偶发尖峰未完全隔离）；3 固定机位 ON−OFF 实测 `DC -2..+0 / Tris +4.2k..5.7k / VRAM +0.08..0.20 MiB`。建议技术 PARTIAL 收口，等待研发总控最终外审与 Lance 审批。

[独立报告](evidence/life-art-03/qa/REVIEW.md) · [独立门禁](evidence/life-art-03/qa/gates.json) · [QA-0 勘误](evidence/life-art-03/qa/qa0-errata.json) · [独立索引](evidence/life-art-03/qa/index.json) · [RESUME](TE-LIFE-ART-03_RESUME.md#5-独立-l2-定向-qa-复验与-qa-0-勘误2026-12-16--零生产改动验证-473df382)

---

# TE-LIFE-ART-03 · 海底植物与珊瑚品质生产 L2 开发交接

**DEV_GATE=PASS_SCOPED · QA_LEVEL=L2 · QA_STATUS=NOT_RUN · ENGINEERING_GATE=READY_FOR_EXTERNAL_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · LANCE_ART_SIGNOFF=NOT_RUN**

2026-12-16 · 同步 Lance 批准 **TE-LIFE-ART-02 技术 `APPROVED_PARTIAL` 收口**（`ENGINEERING_GATE=READY_TO_ADVANCE`，不启 LA02-R01，保留 `OP-16` 垂向突跳 P2 `143/9,804 (1.46%)`、QA-0 勘误与全部历史债）。

本轮锁定生产源码 `473df3822a494d2b8b3e25f64319b7d0c3b7fdf2`（相对 `3215def3` 共改 9 文件 `+1,190/-52` 行，含原创 CC0-1.0 资产包 `reef_flora_coral_la03_cc0.glb` `260.16 KiB` 及 Blender 5.3 脚本；零修改共享海洋/FFT/`reef_optics.gdshaderinc`/地形/存档/冻结剧本/猫咪/LA01/LA02，新增独立开关 `--no-life-art-03`）。重点完成：(1) 浅礁 206 丛海草换为带状弯曲 `Zostera/Posidonia` 簇与根锁单叶错相行波/弧长守恒着色，岩下掩埋 `50→0`，4 处采摘留白完整；(2) 分化浅中水无气囊 `Laminaria` 海带与深水断崖 9 株带气囊 `Macrocystis` 巨藻并修复 `broad_frond` 行波，断崖巨藻掩埋 `1→0` 且 `minTopToWaterlineM=1.506 m`；(3) 消除脑珊瑚 `floor(world_point*0.5)` 中缝横切，改用各向同性 3D Gyroid 细密生物沟纹与 4 层盘珊瑚，脑珊瑚/盘珊瑚岩下掩埋 `8→0 / 10→0` 并解除 `PlateCoralShelves[1]` 穿刺，`BranchingCorals` 12+20 株原样保护；(4) 启动一次性贴岩 `422` 射线，**运行期逐帧植物物理查询 `= 0`**。

四窗正式 30 s 原画质实游（M4 Metal `1920×1080` Medium FSR2 `0.77`，全 `exit=0 / nominal / AC_FULL`）全部过线：浅礁草甸 ON `59.363 FPS / P95 19.609 ms`（OFF `59.898 / 19.841`），断崖巨藻 ON `59.684 FPS / P95 21.094 ms`（OFF `59.859 / 20.923`），诚实披露浅礁 ON 4 次等间隔长帧（`max 130.927 ms`）及 11 次中间/失败运行。原生 16/16 操作、7/7 隔离 `F5/F9`、干岸显隐+离返两类生命周期、6 组合开关隔离及 19 真实档指纹全通；全部摘要数据经脚本直接由最终原件复算核验。等待研发总控实际外审，已立即停止。

[RESUME](TE-LIFE-ART-03_RESUME.md) · [原始证据索引](evidence/life-art-03/index.json) · [门禁](evidence/life-art-03/gates.json) · [性能](evidence/life-art-03/performance.json)

---

# TE-LIFE-ART-02 · 独立 L2 定向 QA

**QA_LEVEL=L2 · QA_STATUS=PARTIAL · ENGINEERING_GATE=READY_TO_ADVANCE_RECOMMENDED · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · LANCE_ART_SIGNOFF=NOT_RUN**

2026-12-15 · 零生产源码/资产/冻结剧本改动验证锁定源码 `3215def3b1618ddf51c46ace694d0d3e1b63c24a`（开发公开快照 `2ea631ac`）。QA-0 复算勘误开发摘要旧值（最终近礁异常事件 B0=2,800、OFF=2,940 [51.3% 仅低净空 + 2 次 layer 16 非岩体]、ON=0；OFF 龟最大步变 14.60°/19.80°；G26 缓存 14.625 KiB；`b2_perf_reef_on` exit 1 与 supervisor 键映射；11 项失败记录本地全在）。

QA-A 独立实测 PASS_SCOPED：6 鲱鱼 `StrokeSin/Cos` 峰值 0.960、右手正交 `det=1.000`、`+X` 朝向中位 `1.80°`、船体碰撞 0；双龟 30.89 s / 13.64 完整周期水平朝向中位 `0.60°/0.10°`、躯干及左右鳍尖 0 撞岩、玩家避让激活。QA-B PARTIAL：43 鱼 33.62 s / 9,804 样本真岩体 0 命中、0 出水（最小 0.697 m）、栖息分层保持、G26 缓存两次往返 0.000 m 偏差；新发现非阻断 P2 为陡崖硬下限引发 143/9,804（1.46%）垂向突跳（蓝吊峰 13.36 m/s），归入 `OP-16`。QA-C 原生控制、7/7 隔离 `F5/F9`、离返、2×2+旧入口回退及 19 真实档指纹全通。QA-D 四窗正式 30 s 全 `exit=0 / nominal / AC_FULL` 过线（近礁 ON `59.825 FPS / P95 20.150 ms` vs OFF `59.894 / 19.945`；残舱 ON `59.846 / 19.851` vs OFF `59.662 / 19.268`），保留单次 `103.602 ms` 尖峰、3 份 QA 负样本、资源常驻 PARTIAL 与全部历史债务。建议技术 PARTIAL 收口，等待研发总控最终外审与 Lance 审批。

[独立报告](evidence/life-art-02/qa/REVIEW.md) · [独立门禁](evidence/life-art-02/qa/gates.json) · [QA-0 勘误](evidence/life-art-02/qa/qa0-errata.json) · [独立索引](evidence/life-art-02/qa/index.json) · [RESUME](TE-LIFE-ART-02_RESUME.md#6-独立-l2-定向-qa-复验与-qa-0-勘误2026-12-15--零生产改动验证-3215def3)

---

# TE-LIFE-ART-02 · 海洋生物行为与生命感 L2 开发交接

**DEV_GATE=PASS_SCOPED · QA_LEVEL=L2 · QA_STATUS=NOT_RUN · ENGINEERING_GATE=READY_FOR_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · LANCE_ART_SIGNOFF=NOT_RUN**

2026-12-15（Antigravity 接管）· 同步 Lance 批准 **LIFE-ART-01 技术 `APPROVED_PARTIAL` 收口**（独立 L2 `PARTIAL`、存档与双水域正式性能 `PASS_SCOPED`、美术与常驻 `PARTIAL`、人工签收 `NOT_RUN`，不启材质 R01，保留 G34-C 原 FAIL 与 R01 关闭状态）。

本轮锁定生产源码 `3215def3b1618ddf51c46ace694d0d3e1b63c24a`（仅改 5 个 `godot/scripts/*.gd`，零着色器/海洋/地形/存档/剧本/资产改动，新增 `--no-life-art-02` 独立回退且保留 LA01 材质）。OP-13 六残舱鲱鱼由 `90.70°` 横漂与零尾摆修正为 `1.70°` 中位朝向、内置 `StrokeSin/Cos` 尾摆活跃且 `0/132` 碰撞；OP-15 两只海龟解耦浮沉与俯仰（单步跳变 `15.0°–17.4°→1.60°–2.40°`）并全鳍宽前瞻越岩（撞岩 `54/201`、`86/201` 均降为 `0/200`）；OP-16 近礁 43 条鱼以 15 KiB 惰性 `O(1)` 礁顶缓存与蝶鱼前瞻将 3D 包络穿岩由 `2,900` 次降至 `0` 次。

四段同源码 30 s 正式实游（M4 Metal 1080p Medium FSR2 0.77，热态均 `nominal`，供电均 `AC_CHARGING 100%` 如实披露）全部过线且零退化：近礁 ON `59.732 FPS / P95 20.391 ms`（OFF `59.667 / 20.702`），残舱 ON `59.764 FPS / P95 19.219 ms`（OFF `59.685 / 19.334`）。原生 `N/Y`、观察、三种 `E` 采集、隔离 `F5/F9`、真实离返、2×2+旧入口隔离及 19 个真实存档指纹全通。OP-13/15/16 开发 `PASS_SCOPED`，待独立 L2 QA 与 Lance 人工签收；猫商业许可 P0、OP-25、抖动及剩余质量债原样保留。等待研发总控外审，已立即停止。

[RESUME](TE-LIFE-ART-02_RESUME.md) · [原始证据索引](evidence/life-art-02/index.json) · [门禁](evidence/life-art-02/gates.json)

---

# TE-LIFE-ART-01 · 独立 L2 定向复验

2026-12-15 · QA **PARTIAL**，工程 **READY_TO_ADVANCE_RECOMMENDED**，产品与生产 **HOLD**，Lance 美术签收 **NOT_RUN**。锁定生产 c62fffdeea0519a3cfb441d9c8f7b5912c022b60，第一次许可过滤开发快照 432f60affdf730e183ca6b42fcaa11dcb5558395。

已复核实际材质绑定及回退、原生离返、存档安全上浮、数据保全和原生游离。新鲜 C 档跨进程 **PASS_SCOPED**。近礁 30 秒 **PASS_SCOPED**，残舱 30 秒 **PASS_SCOPED**，热态等价 **PASS_SCOPED**。美术样本和资源常驻 **PARTIAL**。19 个真实路径前后相同，生产源码、资产和冻结剧本零差异。

[独立报告](evidence/life-art-01/qa/REVIEW.md) · [原始证据索引](evidence/life-art-01/qa/index.json) · [独立门禁](evidence/life-art-01/qa/gates.json)

---

# TE-LIFE-ART-01 · 海洋材质 L2 开发交接

**DEV_GATE=PARTIAL · QA_LEVEL=L2 · QA_STATUS=NOT_RUN · ENGINEERING_GATE=READY_FOR_REVIEW · PRODUCT_GATE/PRODUCTION_GATE=HOLD**

ENV-ART-01/R01 技术 APPROVED_PARTIAL，原 A 美术／常驻 PARTIAL，OP-17 OPEN。c62fffd 恢复六残舱鲱鱼与六底栖材质，两类旧采集扫描接入现有光学。123 个表面变体可查。原画质四窗达线，残舱 ON 热态进入 fair。原生观察与三种采集、离返回退通过，隔离 F5/F9 有字节和字段证据而复合路线断言仍失败。19 个实际路径和冻结剧本一致。等总控外审及 Lance 美术判断。

[RESUME](TE-LIFE-ART-01_RESUME.md) · [原始证据](evidence/life-art-01/index.json) · [门禁](evidence/life-art-01/gates.json)

---

# TE-ENV-ART-01-R01 · 独立 L2

**QA_STATUS=PASS_SCOPED · ART_SAMPLE_GATE=PARTIAL · RESOURCE_RESIDENCE_GATE=PARTIAL · PRODUCT/PRODUCTION=HOLD**

独立复验确认限定肩面的实际支撑、晴雨和骑行通行、原泊位、C 存档及双级回退。同版 ON/OFF 正式 30 秒达线，九机位组合预算通过。原折痕、道路叠层与 OP-17 保留。建议技术 APPROVE_PARTIAL，等待总控最终外审与 Lance 审批。

[RESUME](TE-ENV-ART-01-R01_RESUME.md) · [独立证据](evidence/env-art-01/r01/qa/index.json) · [门禁](evidence/env-art-01/r01/qa/gates.json)

---

# TE-ENV-ART-01-R01 · 私湾陆侧路肩 L2 开发交接

**ART_SAMPLE_GATE=PARTIAL · DEV_GATE=PARTIAL · QA_LEVEL=L2 · QA_STATUS=NOT_RUN · ENGINEERING_GATE=READY_FOR_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD**

最终 c7078db。在原 GradedVerge 内接顺限定陆侧肩面并清除部分重复支撑，碰撞来自同一面。前景原黑折痕和道路顶面交叠留下，B/C 实机保留。晴雨双向步行、原泊位登船、正常骑行、旧 C 档、接缝 F5/F9 与关闭后加载通过。原画质 30.453 秒、57.992 FPS、P95 22.317 ms，合计 +528 渲染三角/+4 draw calls。19 个真实路径一致，冻结剧本零差异。等总控外审与 Lance 判断。

[RESUME](TE-ENV-ART-01-R01_RESUME.md) · [原始证据](evidence/env-art-01/r01/index.json) · [门禁](evidence/env-art-01/r01/gates.json)

---

# TE-ENV-ART-01 · 私人海湾样板开发交接

**ART_SAMPLE_GATE=PARTIAL · DEV_GATE=PARTIAL · QA_LEVEL=L1 · QA_STATUS=NOT_RUN · ENGINEERING_GATE=READY_FOR_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD**

受测 `611cbb38`。A 路肩碎石、土、草过渡连续，既有三角折线仍可见，几何待批 L2。B 重排门廊低草与高株，海窗和家具保留。C 原岸岩增加干面与潮湿接触层。双向晴雨路、原泊位上船、回退与隔离 F5/F9 通过。候选 12.190 秒 57.999 FPS，P95 21.735 ms，现有画质。19 个真实路径指纹一致，冻结剧本零差异。样板待总控外审与 Lance 美术判断。

[RESUME](TE-ENV-ART-01_RESUME.md) · [实机对照](evidence/env-art-01/index.json) · [门禁](evidence/env-art-01/gates.json)

---

# TE-ENV-ART-00 · 集中品质建设规划交接

**G34C_CLOSEOUT=APPROVED_PARTIAL · DEV_GATE=READY_FOR_REVIEW · QA_LEVEL=L1 · QA_STATUS=NOT_RUN · ENGINEERING_GATE=READY_FOR_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD**

G34-C 原独立 FAIL 保留，R01 独立 L3 PASS_SCOPED 与 P1 当前阻断解除已登记。锁定 `4bb8b582`，生产零差异。OP-01～25、历史欠账及发行阻断已对账。现役三个晴天玩家相机与已有七个场景样本组成基线，首批建议仅门廊外缘、一处近家道路过渡和岸岩。等总控外审及 Lance 批准具体施工。

[RESUME 与完整规划](TE-ENV-ART-00_RESUME.md) · [相机与原始证据](evidence/env-art-00/index.json) · [门禁](evidence/env-art-00/gates.json)

---

# TE-G34C-R01 · 第二次许可过滤交接

**独立 L3 · SAVE_GATE=PASS_SCOPED · QA_STATUS=PASS_SCOPED · ENGINEERING_GATE=READY_TO_ADVANCE（QA 建议） · PRODUCT/PRODUCTION=HOLD**

两次真实进程中断、双故障、跨进程只读 F9、连续 F5 拒绝及归档后人工解除保护均取得逐字节证据。1080p 与 720p 模态和背包手记按钮通过。独立补验小屋至原泊位、栈桥至杂货铺、F9 接力状态、真实兑换和正常坐下。完整生活链继承开发四段的原始哈希链。原 G34-C 的独立 FAIL 保留。等待总控最终外审与 Lance 裁决。

[RESUME](TE-G34C_RESUME.md#r01-第二次许可过滤交接--独立-l3-qa) · [独立裁决](evidence/g34c/r01/independent/REVIEW.md) · [证据索引](evidence/g34c/r01/independent/index.json)

---

# TE-G34C-R01 · 定向补正开发交接

**DEV_GATE=READY_FOR_REVIEW · QA_LEVEL=L3 · QA_STATUS=NOT_RUN · ENGINEERING_GATE=READY_FOR_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD**

生产源码 `4bb8b58264cc9100f7009f48ba095d116e8b3198`。原双故障保住旧主档与旧备份。实际改名后校验失败、回滚失败、中断跨进程和反复 F5/F9 均通过开发矩阵。1080p 和 720p 均通过暂停、手记三页滚动、键鼠切页、焦点返回、背包手记按钮及其他排他模态。小屋至原泊位通过。出海、潜捕、货仓和原泊位上岸通过。港至杂货铺通过。实兑并生成回家接力档通过。成交后回家通过。同一因果链通过。 十二个真实主备路径及七个辅助路径仅取指纹，冻结剧本零差异。继承外海、近礁正式 30 秒。历史 QA 的 SAVE_GATE=FAIL、OP-25、新海域、美术债和发行阻断保留。等待研发总控外审。

[接力](TE-G34C_RESUME.md) · [门禁](handoff/evidence/g34c/r01/gates.json) · [原始证据](handoff/evidence/g34c/r01/index.json)

---

# TE-G34C · 独立 L3 QA 交接

**QA_LEVEL=L3 · SAVE_GATE=FAIL · ENGINEERING_GATE=BLOCKED · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD**

锁定源码 `1e0019e7683d526d362ba7b2369095e458efe9b1`。隔离探针证实备份轮转和回滚双故障会删除旧主档唯一的待恢复副本，P1 当前阻断。外海连续 30.695 秒 / P95 22.265 ms，近礁连续 30.784 秒 / P95 20.577 ms，本轮两段正式原画质窗口均达线。原泊位用原生输入停稳与 E 上栈桥通过分段实测。开发 PARTIAL 和所有历史失败保留。等待研发总控最终外审。

[接力与复现](TE-G34C_RESUME.md#第二次许可过滤交接--独立-l3-qa) · [独立裁决](evidence/g34c/independent/REVIEW.md) · [原始证据索引](evidence/g34c/independent/index.json)

---

# TE-G34C · 第一次许可过滤开发交接

**C0_APPROVAL=APPROVED_WITH_CONSTRAINTS · DEV_GATE=PARTIAL · QA_LEVEL=L3 · QA_STATUS=NOT_RUN · ENGINEERING_GATE=READY_FOR_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD**

正式生产候选 `1e0019e7683d526d362ba7b2369095e458efe9b1`。实体装备、J 三页与焦点恢复、真实观察、盘鲍原生采集与精确兑换、独立 C 主备已有开发实证。近礁短窗通过，外海两次 P95 为 25.053／27.664 ms，超 23.012 ms 门限。连续生活循环部分验证，原泊位返港上岸未通过。十二个真实档路径前后指纹一致，冻结剧本未变。保留 G34-B 技术 APPROVED_PARTIAL、全部既有债务与发行阻断，等待研发总控外审。

[RESUME](TE-G34C_RESUME.md) · [C0 批准](evidence/g34c/C0-APPROVAL.md) · [开发门禁](evidence/g34c/development/REVIEW.md) · [原始运行索引](evidence/g34c/development/index.json)

---

# TE-G34B · 独立 L2 QA 交接

**QA_STATUS=PARTIAL · ENGINEERING_GATE=READY_FOR_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD**

外海 30.694 秒 / 54.148 FPS / P95 22.457 ms；近礁 30.818 秒 / 59.803 FPS / P95 20.987 ms。原泊位航行、观察鲸豚、返同艇及外海真实离返均取得独立证据。近礁第三条蝶鱼一次包络命中，归 OP-16。三鲍附岩、泥蟹钻沙再现与采后跨块防重复通过。隐匿中跨块卸载以及返陆再生的独立阈值取证留项。旧 B 档跨三个进程互读通过。 锁定生产源码、资产与冻结剧本零差异，十真实档路径一致。盘鲍实采及鲸鸣延期，OP-25 保持开放。等待总控最终外审。

[RESUME](TE-G34B_RESUME.md#独立-l2-qa--第二次许可过滤交接) · [独立证据索引](evidence/g34b/independent/index.json)

---

# TE-G34B · 海洋生态恢复开发交接

**DEV_GATE=READY_FOR_REVIEW · QA_LEVEL=L2 · QA_STATUS=NOT_RUN · ENGINEERING_GATE=READY_FOR_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD**

两只宽吻海豚、15.40 m 座头鲸、铜带蝶鱼、岩面盘鲍已在现有水域运行。泥蟹真实重复惊吓加独立 RNG 夹具，验证钻沙、拒捕、再现和旧捕捞。原泊位至外海、沉船原路线、旧存档开关互读通过开发测量。外海 P95 23.006 ms、近礁 21.185 ms，均为开发短窗。盘鲍实采待批，未找到合法真实鲸鸣。等待研发总控预审。

[RESUME](TE-G34B_RESUME.md) · [证据索引](evidence/g34b/index.json) · [资产许可](../godot/assets/reef/LICENSES.md)

---

# TE-G34A · 独立 L2 QA 交接

**G33B_CLOSEOUT=PARTIAL_CLOSURE_APPROVED · INHERITANCE_GATE=PASS_SCOPED · LAYOUT_GATE=PASS_SCOPED · ASSET_GATE=PASS_SCOPED · DEV_GATE=READY_FOR_REVIEW · QA_LEVEL=L2 · QA_STATUS=PASS_SCOPED · ENGINEERING_GATE=PASS_SCOPED · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · RUNTIME_GATE=ATTESTED**

锁定生产 `03920011`。沉船三段双向游通，原胶囊十段双向净空；加大规格两段受旧尾舱梁约束。原泊位实航、货舱偏轴退出、返同艇、实际离返和碰撞卸载复验通过。首次挂载帧 90.406 ms。正式水下游动 31.205 秒、59.382 FPS、P95 18.732 ms、Max 123.829 ms。候选跨进程恢复成功，生产零差异、10 条真实存档路径一致。货舱与前段重复木肋、留白多，OP-12 OPEN。人工实鼠、音画及 Windows 待测，等待总控最终外审。

[RESUME](TE-G34A_RESUME.md) · [独立证据索引](evidence/g34a/independent/index.json) · [正式逐帧数据](evidence/g34a/independent/route-3-run.json.gz)

---

# TE-G34A · 沉木湾探索开发交接

**DEV_GATE=READY_FOR_REVIEW · QA_LEVEL=L2 · QA_STATUS=NOT_RUN · ENGINEERING_GATE=READY_FOR_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD**

原尾舱的右舷破口接续两个相邻残段。约 24.77 m 路线，三处空间、东尾和西侧可逆出入。十段双向胶囊扫掠、原采集/手记/水肺、回同船与原 B 存档开关互读通过受测路径。正式 30 秒独立 QA 待审，开发短窗 781 帧、60.064 FPS / P95 19.729 ms。十个真实档指纹一致。等待研发总控预审。

[RESUME](TE-G34A_RESUME.md) · [开发证据](evidence/g34a/index.json) · [同机位对照](evidence/g34a/05_fixed_camera_on_off.jpg)

---

# TE-G33B · 独立 L2 QA

**SCRIPT_GATE=PASS_SCOPED · ASSET_GATE=PASS_SCOPED · ART_SIGNOFF=DEFERRED_LIFE_ART · DEV_GATE=READY_FOR_REVIEW · QA_LEVEL=L2（存档 L3 严格度）· QA_STATUS=PARTIAL · ENGINEERING_GATE=PARTIAL · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · RUNTIME_GATE=ATTESTED**

两份 A 档只读迁入，B 跨进程回读，A/off 混合主备份保护，十真实路径一致，生产零差异。仅坏备份时 F5 建立新主档并保全原备份，提示留项。三店道路双向、原生 E、场景再捕获及旧兑换通过，六人实走避雨，三店离返陈设释放再挂载。正式雨夜 1,804 帧，59.897 FPS、P95 19.593 ms。晴天照明和职业陈设分别记入 LIGHT-ART 与 ENV-ART。自然六人同屏、正文滚动末端、正常真实槽启动和人工音画签收留项。等待研发总控最终外审。

[独立证据索引](evidence/g33b/independent/index.json) · [RESUME](TE-G33B_RESUME.md)

---

# TE-G33B · 盐风街首次开发外审

**SCRIPT_GATE=PASS_SCOPED · ASSET_GATE=PASS_SCOPED · ART_SIGNOFF=DEFERRED_LIFE_ART · DEV_GATE=READY_FOR_REVIEW · QA_LEVEL=L2 · QA_STATUS=NOT_RUN · ENGINEERING_GATE=PARTIAL · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · RUNTIME_GATE=ATTESTED**

三店原生双向通行与真实 E 已测，六人挂载并实走避雨，放晴退出避雨。24 节点、9 标签、12 语境逐字核查。既有 A 只读导入、独立 B F5/F9、跨进程回读及 A/off 主备份拒绝已测，真实档指纹一致。雨夜三店短窗 59.735 FPS / P95 18.724 ms。六人最终美术与独立正式验收待外审。

[RESUME](TE-G33B_RESUME.md) · [原始证据索引](evidence/g33b/index.json)

---

# UIUX-READABILITY-01 · 独立 L2 QA

**DEV_GATE=PASS_SCOPED · QA_LEVEL=L2 · QA_STATUS=PARTIAL · ENGINEERING_GATE=READY_TO_ADVANCE · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · RUNTIME_GATE=ATTESTED**

生产源码 `05ec513ba4017bc22575fd17a347e5cbdecfa703` 与定稿零差异。两次受监督运行覆盖实际 1080p/720p、打开的对话双向缩放、720p 两段序章与四选项、原生交易及隔离 F5/F9。背包与兑换列表实际滚轮到末项，末项激活留待核验。静音复选框可切换，仍为 16 px，记入 OP-02。两次运行无热止损，8 条真实档与备份路径一致。独立复算开发短窗 60.000705 FPS、P95 18.593 ms。人工观看距离、实鼠与 G33-off 运行待验。建议技术 PARTIAL 收口，等待研发总控外审。

[交接与隔离试玩](TE-UIUX-READABILITY-01_RESUME.md) · [独立运行、开发核对与图证](evidence/uiux/readability-01/independent/index.json)

---

# UIUX-READABILITY-01 · OP-02 可读性开发交接

**DEV_GATE=PASS_SCOPED · QA_LEVEL=L2 · QA_STATUS=NOT_RUN_PENDING_EXTERNAL_REVIEW · ENGINEERING_GATE=READY_FOR_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · RUNTIME_GATE=ATTESTED**

固定源码 `05ec513ba4017bc22575fd17a347e5cbdecfa703`，实测 1080p 正文 25／选项 23，720p 正文 20／选项 18。最长对白、4 个可见选项、滚动、键盘焦点及世界重捕获通过。实机成交余额 3→2、柠檬海盐茶 0→1；隔离 F5/F9 与真实档指纹通过。三次受监督运行，保留首次 5 项失败；后两轮 73 项与 7 项通过。开发提交时产品人工签收与独立 L2 待验。

[交接与隔离试玩](TE-UIUX-READABILITY-01_RESUME.md) · [运行与图证](evidence/uiux/readability-01/index.json)

---

# G33-A · 独立 L3 QA

**DEV_GATE=PASS_SCOPED · QA_LEVEL=L3 · QA_STATUS=PARTIAL · ENGINEERING_GATE=READY_TO_ADVANCE · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · RUNTIME_GATE=ATTESTED**

固定生产源码 `c6bb1c9908336355a0c2c63fb66bb70ae1a227e2`，剧本与生产零改动。周砚兑换、Esc 后 E 重开和对侧故事经注入指针独立通过，另进程同一 F5 档真实 F9 后正确续聊。OFF 主备档保护通过。继承最终源码镇区 60.000 FPS / P95 18.971 ms。独立浅礁正例与人工鼠标/观感留项。建议技术 PARTIAL 收口，等外审。

[门禁与复跑](TE-G33_RESUME.md) · [独立证据](evidence/g33/independent/)

---

# G33-A · 小镇故事开发交接

**DEV_GATE=PASS_SCOPED · QA_LEVEL=L3 · QA_STATUS=NOT_RUN_PENDING_EXTERNAL_REVIEW · ENGINEERING_GATE=READY_FOR_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · RUNTIME_GATE=ATTESTED**

固定源码 `c6bb1c9908336355a0c2c63fb66bb70ae1a227e2`。原生输入完成林岚、周砚和陈汐的三条可选故事。林岚未完成分支经 F5 → 独立进程 F9 恢复，旧交易入口、浅礁任务和唯一赠杯通过定向复验。G33-off 主备档保持指纹且提示拒绝，8 个真实存档路径未变化。31.017 秒镇区实走 13.70 米，60.00 FPS，P95 18.971 ms。6 次受监督启动，保留首轮类型错误和第二轮自动指针失败。人工鼠标、语气和音画签收待验，G33-B 与 G34 保持待授权。

[完整接力与试玩](TE-G33_RESUME.md) · [运行证据](evidence/g33/a/index.json) · [文案核对](evidence/g33/a/text-fields.json)

---

> G32 技术 PARTIAL 已由总控批准收口。独立 L3 QA 为 PARTIAL，工程 READY_TO_ADVANCE，产品和发行 HOLD。固定生产 bda9662，独立公开 c21119a。历史失败与 OP-25 继续保留。

# G32 · 独立 L3 QA

**DEV_GATE=PARTIAL · QA_LEVEL=L3 · QA_STATUS=PARTIAL · ENGINEERING_GATE=READY_TO_ADVANCE · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · RUNTIME_GATE=ATTESTED**

8 次受监督启动，锁定生产源码 `bda9662e323b0d08b3d926436147e8f6b273bdf4`，零生产改码。真实 E2 档同镇与跨挂载 F9 均维持三人同步位置，镇区步行短窗达标，三人避雨接地后恢复日程。G31 受阻坐席保护实测通过；拒读拒写矩阵仅在未改动的守卫范围继承，独立夹具失败保留。家内动态覆盖未补齐，G31 fair FAIL 与 OP-25 保留。建议技术 PARTIAL 收口，待总控外审。

[门禁与复跑](TE-G32_RESUME.md) · [独立证据](evidence/g32/independent/)

---

# TE-G32-R01-E2 · 固定候选定点实机交接

**DEV_GATE=PARTIAL · R01-E2=PASS_SCOPED · ENGINEERING_GATE=READY_FOR_REVIEW · QA_LEVEL=L3 · QA_STATUS=NOT_RUN_PENDING_EXTERNAL_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · RUNTIME_GATE=ATTESTED**

原档 F9 与新 F5 跨进程 F9 均通过。三名居民同步 P0 水平误差均为 0，支撑与胶囊、朝向和日程字段有效。陈汐两次均连续走向 index 5，接地进入工作状态。真实档指纹未变。只运行必要的 2 次 Godot，固定源码 `bda9662e323b0d08b3d926436147e8f6b273bdf4`。

两次验证覆盖同布局 v3、已挂载城镇居民和两份实档。跨场景未挂载→挂载、门状态跨世界顺序、无安全点时 F9 提示与存档一致性，以及临时角色碰撞仍待定向 QA。R01-D 的座椅、拒读拒写、避雨、分层和短窗继续按旧源码范围引用。G31 fair FAIL、OP-25 P1 OPEN、家内动态覆盖不足和镇区短窗 NOT_RUN 保留。

[接力详情](TE-G32_RESUME.md) · [监督与实机证据](evidence/g32/r01/pose_closure_e2/index.json)

---

# TE-G32-R01-E · 居民位置连续性开发交接

**DEV_GATE=PARTIAL · QA_LEVEL=L3 · QA_STATUS=NOT_RUN_PENDING_EXTERNAL_REVIEW · ENGINEERING_GATE=HOLD · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · RUNTIME_GATE=ATTESTED_DIAGNOSIS_ONLY**

基线复现中，真实 F9 同步返回时陈汐已被旧布局地面纠偏横移 **0.950617 m**。磁盘脚点有物理支撑，胶囊无重叠。同布局 v3 的候选补正已提交。后续两次受监督启动分别遇到测试脚本语法和生产脚本类型推断错误，均已修正，最终候选的实机验收待复核。三次启动中的诊断结果与启动失败均留证据。

[完整接力](TE-G32_RESUME.md) · [位置连续性证据](evidence/g32/r01/pose_closure/index.json)

---

# TE-G32-R01-D · 受监督开发验证交接

**DEV_GATE=PARTIAL · QA_LEVEL=L3 · QA_STATUS=NOT_RUN_PENDING_EXTERNAL_REVIEW · ENGINEERING_GATE=HOLD · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · RUNTIME_GATE=ATTESTED**

生产源码 2766cd86d328fb7c8b44feb95f26f3c1e0b671d7。8/8 次受监督启动。阻断级存档保护和三居民避雨最后一段已实测。按实走道路观察三人各自 far→mid→near，far 关物理，mid 恢复物理且动画速率为 0，near 恢复速率。全程各过渡间未越位。陈汐走向 index 5 时 F5 新写 v3，独立 F9 恢复同一目标和 phase 后继续行走。首个采样延迟 104 ms，水平偏移 0.888 m，高度相对地面校正差 0.119 m，位置连续性 FAIL。旧通用地面恢复有合法边缘纠偏路径，本次未证明该点属于获准纠偏。保持生产源码和原始记录供定点复核。

家内雨夜静态帧时达门槛。动态有真实位移，距离未到本轮运行器的覆盖值，镇区正式短窗待验证。发热保持 P1 OPEN。

[接力与复跑](TE-G32_RESUME.md) · [运行、退出和遥测索引](evidence/g32/r01/runtime/index.json)

---

# TE-G32-R01 · 公共契约补正 · 开发交接

**DEV_GATE=PARTIAL · QA_LEVEL=L3 · QA_STATUS=NOT_RUN_PENDING_EXTERNAL_REVIEW · ENGINEERING_GATE=HOLD · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · RUNTIME_GATE=BLOCKED_HOST_POLICY**

固定生产源码 `2766cd86d328fb7c8b44feb95f26f3c1e0b671d7`（`godot/` 相对 G32 `f6aa192` 增量 3 文件 +133/−39）。本轮 Godot 启动 0 次：宿主策略拒绝 `ps`，严格监督的 PID+birth 与进程采样不可得，按令不走无监督 fallback，以下全部为静态补正 + 非 Godot 静态解析，实机项 `NOT_RUN`，因此 `ENGINEERING_GATE=HOLD`。

- **已修**：G31 动态座椅 F5 guard 不再依赖 G32 候选；主档 / 备份对两类不兼容档统一拒读拒写并给出真实 reason，不再归档为 `.corrupt`；避雨到达改为接地 + 锚点半径的身体事实，中途转向不跳 waypoint，雨停回到被打断的活动点；far→mid 恢复物理；日程行与位姿同源校验（陈汐前往 `r01.marker` 时 F5 被拒）；途中居民在对话与读档后继续赶路。
- **驱动**：删除 `--g32-out` 无监督 fallback，新增唯一目录 + 严格监督启动器 `tools/godot/g32/r01_run.sh`。
- **证据保全**：现存 123 份早期 G32 临时证据已 SHA256 并复制到本地忽略区；天气 8/8 原件（`a9dd2e1`、PID 75143）存在，判 `UNATTESTED_SHORT_WINDOW` 且判据无效。
- **保留 / 更正**：G32-C、G32-E 改判静态确认 FAIL（已修待验），G32-F 改判 PARTIAL，三段性能改标 `UNATTESTED_SHORT_WINDOW`；G31 fair 动态 26.174 ms FAIL、OP-25 / PERF-THERMAL-01 P1 OPEN、ENG-12、RENDER-JITTER-01、OP-01..25、猫用品 / LIFE-ART 与 GTM 猫商业许可 P0 均不变。
- **未施工（PARTIAL）**：远区节流、避雨防抖对称性、中景滑行观感、point/phase 交叉校验、非 QA 路径候选切换提示。

[完整接力与待验命令](TE-G32_RESUME.md) · [R01 证据索引](evidence/g32/r01/index.json) · [逐条审查表](evidence/g32/r01/static-review.json)

---

# TE-G32 · 小镇居民自主生活 · 开发交接

**DEV_GATE=PARTIAL · QA_LEVEL=L3 · QA_STATUS=NOT_RUN_PENDING_EXTERNAL_REVIEW · ENGINEERING_GATE=HOLD（R01 更正，原 READY_FOR_REVIEW）· PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS**

固定生产源码 `f6aa192c9576aa5fbf1f635ed5fa12582ead7682`，`godot/` 相对 G31 `170cacda` 增量 6 文件 618 增 / 116 删。三人（林岚 / 周砚 / 陈汐）保留原名、ID、关系、旧任务与模型许可，各得 3 个真实活动点（工作 / 休息 / 观察 / 避雨），校验、运行、回档共用同一份解析后 waypoint，修掉 G32-0 实测的「门元数据与行走点列不同源」缺陷（陈汐 44 点 vs 6 点）。

- 生产停留窗口内陈汐按 260 s 初始停留不离站；缩短停留夹具（0.14）下三人各自然到达并离开 3 点，阻塞占比 0.0，未同步。
- 分层 near/mid/far（30/26、60/54 滞回）：离返 100 m 各一次，转换 6+6，远→近位移 0.0 m，家中镇区 `districtAwake=0`。
- 对话沿用原 E 与原文案，加一行状态语境，交谈零位移，关闭回原语义点；陈汐「聊聊浅礁」保留。
- 存档 v3：F5 → 新进程 F9 还原语义点与停留 259.87/33.87/39.87；两个候选关闭、以及仅关闭居民日程两种情形各自拒读拒写，原档 SHA 不变；真实主档 `2ee30d2d…e78a` 全程未动。
- 性能两窗达门槛：家内雨夜 54.8 FPS / P95 20.282 ms，家内动态 56.5 FPS / P95 20.235 ms，镇中走动 59.3 FPS / P95 18.916 ms。

**保留问题**：G32-C 天气响应本轮复跑 R 输入未送达（`wetRequested=day`）判 PARTIAL，同源码早前一次 8/8 通过，两次证据都在；热机复跑家内动态窗曾 47.0 FPS / P95 24.659 ms 超线，数值登记不掩盖；人工观感未签收，归 LIFE-ART；OP-25 维持 P1 OPEN。

[完整交接与启动命令](TE-G32_RESUME.md) · [证据索引](evidence/g32/index.json)

---

# G31 · 独立 L3 QA 交接

**DEV_GATE=PARTIAL · QA_LEVEL=L3 · QA_STATUS=PARTIAL · ENGINEERING_GATE=READY_TO_ADVANCE · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS**

锁定生产源码 `170cacda7a5bbfb17d22ddb5b5e2e962fb57b631`，QA 对生产目录零差异。核对 22 次开发记录与 65 份原始 gzip。独立通过真实茶饮交易、最终旋转拒绝、移动取消、所有权、动态座椅、跨进程 F5/F9 与候选关闭主档/备份保护。猫的两碗、普通抚摸与邀请通过。新用品锚点和撤销通过，新增抓挠与玩具到访保持 PARTIAL。

fair 动态 P95 26.174 ms 超 23.012 ms，冷却后动态 18.829 ms，保留失败。未发现新增 P0 或当前阻断 P1，建议技术 PARTIAL 收口，等待总控外审。

[完整裁决与工作区](TE-G31_RESUME.md) · [独立原始证据和谱系](evidence/g31/independent/)

---

# TE-G31 · 私人生活与自由家装 · 开发交接

**DEV_GATE=PARTIAL · QA_LEVEL=L3 · QA_STATUS=NOT_RUN_PENDING_EXTERNAL_REVIEW · ENGINEERING_GATE=READY_FOR_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS**

新增 7 项商品，总计 12 项。原生复核了五笔支付、家具移动与回收、坐下读书和饮用。跨进程 F9 还原 3 件家具、库存、两碗、居民事实和交通状态，候选关闭保护同一档。猫能选择两种动态锚点并开始自主行走。原实装和清空接近路线的样本均未见完成抓挠或玩具到访。

连续两个宿主 nominal 预检后的同档复测达门槛。 冷却后雨夜 **59.95 FPS / P95 17.923 ms**，动态 **58.96 FPS / P95 18.829 ms**。fair 动态 **49.13 FPS / P95 26.174 ms** 超线，OP-25 发热 P1 OPEN。生产源码 170cacda7a5bbfb17d22ddb5b5e2e962fb57b631。

[完整交接与启动命令](TE-G31_RESUME.md) · [原始数据索引](evidence/g31/index.json)

---

# PERF-THERMAL-01 · 独立 L2 QA 交接

**DEV_GATE=PARTIAL · QA_LEVEL=L2 · QA_STATUS=PARTIAL · ENGINEERING_GATE=READY_TO_ADVANCE · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS**

36 份 gzip 独立核对与复算，锁定生产源码 `20a53fcce00e10d151827db01f6b3890a81d4198`，生产目录无差异。雨夜海窗 59.947 FPS / P95 17.938 ms，浅礁 58.961 FPS / P95 18.145 ms。60→30 仅提供排查线索，功率读数滞留且热态不同，未补跑 A/B/A。短探针通过模拟止损，严格启动器已补监控退出保护，原 CORE 档 F9 证据有效。

未发现新增 P0 或当前阻断 P1，建议技术 PARTIAL 收口。持续发热、等价 Release、可靠 GPU 帧时与剩余根因继续保留，等待外审。

[门禁和后续边界](PERF-THERMAL-01_RESUME.md) · [独立证据](evidence/perf-thermal-01/independent/)

---

# PERF-THERMAL-01 · 开发交接

**DEV_GATE=PARTIAL · QA_LEVEL=L2 · QA_STATUS=NOT_RUN_PENDING_EXTERNAL_REVIEW · ENGINEERING_GATE=READY_FOR_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS**

源码 `20a53fcce00e10d151827db01f6b3890a81d4198`，Godot 生产零改动。桌面、空 3D、雨夜海窗和浅礁基线有效，Release 等价测试 BLOCKED。两段完整游戏短测达到原性能门槛，模型和许可证只在本地使用。雨夜 60→30 诊断中整机 GPU 忙时中位 98%→84%，供电 API 更新滞后且热态变化，节电量不可判定。SDFGI、FFT、像素方式的短诊断未定位可安全优化的根因。实际 CORE 档 F9 通过，原始副本哈希相同。

[基线、门禁和复现](PERF-THERMAL-01_RESUME.md) · [原始帧时与宿主遥测](evidence/perf-thermal-01/)

---

# CORE-01 · 独立 L3 QA 交接

**DEV_GATE=PARTIAL · QA_LEVEL=L3 · QA_STATUS=PARTIAL · ENGINEERING_GATE=READY_TO_ADVANCE · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS**

零生产改码，固定源码 `20a53fcce00e10d151827db01f6b3890a81d4198`，运行 HEAD `1fc3e27193c14e14d4b0146a858b6cf9392e8a41`。未发现新增 P0 或当前阻断 P1，建议技术 PARTIAL 收口，待研发总控和负责人裁决。

- 两碗添满、重复无损和自主吃喝均实测。主动邀请可接受、可不回应并自行退出，普通 B 抚摸通过。沙发样板一次完成全链，一次未出现可回应窗口，猫窝接触观感仍待签收。
- 继承赶海、潜捕返同船和 438.23 m 自行车往返，以及实际交易和可选故事。独立验证非法摆放、餐桌摆放、回收、重摆与 F9 后陶杯碟始终一份，旧档与候选回退通过所测范围。
- 继承雨夜与骑行短性能。两段均达门槛，雨夜夜景含自主活动，未形成稳定坐姿陪伴。长期热专项与 G31 保持待启动。

[范围、A–F 与工作区](CORE-01_RESUME.md#2026-12-11--有界独立-l3-qa) · [独立证据](evidence/core-01/independent/) · [开发公开快照](https://github.com/lancelee2026/tidehaven-coastal-study/commit/f98b79935dfb5b1df8b871b645cee0a742e4758c)

---

# CORE-01 · 开发候选交接

**DEV_GATE=PARTIAL · QA_LEVEL=L3 · QA_STATUS=NOT_RUN_PENDING_EXTERNAL_REVIEW · ENGINEERING_GATE=READY_FOR_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS**

源码 `20a53fcce00e10d151827db01f6b3890a81d4198`，开发分支 `te-core/core-01`。S2 已按负责人决定以技术 PARTIAL 收口。CORE-01 开发自测以 Godot 键鼠输入和实际隔离档串联。

- 家中可以添粮添水，猫各自主用过一次。已验证猫主动求陪伴及轻叫。沙发路径曾看到猫到达邻位，现有证据还未覆盖就坐后稳定接受抚摸及退出。
- 小屋出门实采海螺、潜捕活扇贝、回同一艇返泊，再骑同一辆自行车往返盐风街。海螺换得陶杯。已在餐桌通过 I/E 摆放陶杯碟。Z 回收后可再次摆放，杯的所有权保持一份。同一实际生活档另起进程 F9 恢复摆放、资源和居民事实。
- 林岚与杂货铺可选对话已实际触发。新旧档分进程读取，雨夜与骑行短性能均达到对应门槛。

[试玩、回退与 A–F 结果](CORE-01_RESUME.md) · [测量和事件](evidence/core-01/) · [五张实拍](screenshots/core-01/)。待研发总控外审后决定独立 QA。

---

# TE-OCEAN-ENERGY-01 · S2 最终联合独立 L3 QA 交接（S2-A / S2-B / S2-B-R01 · 零生产改码验证 `18f06735`）

**`DEV_GATE: PASS（继承开发锁定源码 18f06735）` · `QA_LEVEL: L3` · `QA_STATUS: PARTIAL_PASS（QA-0/A/B/C 全部技术门禁通过，零 P0/当前阻断 P1，保留既定技术边界与历史开放项）` · `ENGINEERING_GATE: READY_TO_ADVANCE（建议技术 PARTIAL 收口并交还 CORE-01 主线）` · `PRODUCT_GATE: HOLD` · `PRODUCTION_GATE: HOLD` · `WORKSPACE_GATE: PASS` · 独立 QA 完成并停止，等待 ChatGPT 研发总控外审与负责人 Lance 裁决（严禁自动启动 CORE-01、PERF-THERMAL-01、G31 或切换默认世界）**

分支 `te-ocean-energy/s2b-ocean`，唯一正式工作树 `HS09-TE-G20`（零新建 worktree，零 reset）。**独立 QA 零生产改码验证锁定生产源码 SHA：`18f0673549c76159bc0996bb7adc2266c89b1c71`**（`git diff 18f06735 -- godot/` = `0` 行；接管开发本地 HEAD `23b902aa` / 开发公开快照 `1dc3ab64`）。已在 [PRODUCT_NORTH_STAR.md](../docs/PRODUCT_NORTH_STAR.md) 增量合并负责人确认的三大玩法支柱（养猫装屋、赶海浮潜换物资、故事与居民关系，沿用自愿循环无惩罚）。

- **QA-A 真实原生输入闭环与跨进程恢复（PASS）**：(1) 院侧自行车真实 `E` 上车/`B` 铃/骑行 `7.14 m`/`Space` 刹车/`E` 下车/步行 `4.86 m` + 冻结 51 动作猫完好（[qa_a_commute.json](evidence/te-ocean-energy-01/s2-l3-qa/qa_a_commute.json)）；(2) 岸线原生 `W/S` 滞回 `modes=[0,1,0]` 零抖动；真实 `E` 登艇出海 `34.76 m` 至 `(52.02,-23.80)`（`dry_hull` 干舱、`heaveRange 0.372 m`，[qa_v08_boat_offshore_day.jpg](screenshots/te-ocean-energy-01/s2-l3-qa/qa_v08_boat_offshore_day.jpg)）→ `E` 入水 → `Ctrl` 下潜 → `N` 水肺（`152` 泡）/`Y` 面镜 → `Space` 上浮 → 游回同船 `E` 再登艇 → 货仓双向存取 → `F5` 存盘（[qa_a_sea_loop.json](evidence/te-ocean-energy-01/s2-l3-qa/qa_a_sea_loop.json)）；(3) 全新进程 `F9` 恢复外海船位误差 **`0.00 m`**、货仓 `1` 扇贝还原（[qa_a_restore.json](evidence/te-ocean-energy-01/s2-l3-qa/qa_a_restore.json)）。
- **QA-B 波面诚实口径、光学、调度、等价热稳态生命周期与回退（PASS，附边界）**：CPU 基波自洽 `0.000 m / 0.000 s`；GPU FFT `displacement_map` 零读回设计诚实标 `NOT_AVAILABLE_ZERO_READBACK_TEXTURE_BY_DESIGN`（代码推导 mask 与动态观察并列）；俯视浅礁生态 `true`（[qa_surface_reef_ecology_day.jpg](screenshots/te-ocean-energy-01/s2-l3-qa/qa_surface_reef_ecology_day.jpg)）、V05 仰视晴（[qa_v05_upward_day.jpg](screenshots/te-ocean-energy-01/s2-l3-qa/qa_v05_upward_day.jpg)）、V06 水线（[qa_v06_waterline_day.jpg](screenshots/te-ocean-energy-01/s2-l3-qa/qa_v06_waterline_day.jpg)）；深室内/远镇 FFT 暂停（`dispatchDelta=0`）且返窗恢复（`+36`）；真实地面夜间北坊（7 影灯）/潮讯站（3 影灯）灯影恢复与返屋 5 影灯；等价热稳态天气切换与 2× 离返 `deltaNodes=0 / deltaResources=0 / deltaLoadedChunks=0 / deltaVram -0.1 MiB`（[qa_b_waves_optics.json](evidence/te-ocean-energy-01/s2-l3-qa/qa_b_waves_optics.json)）；`--no-ocean-s2b` `functionalRollbackClean=true`、`saveSnapshotValid=true`，明确披露全局保留 `depth_draw_always`（[qa_b_rollback.json](evidence/te-ocean-energy-01/s2-l3-qa/qa_b_rollback.json) · [回退实拍](screenshots/te-ocean-energy-01/s2-l3-qa/qa_b_rollback_no_ocean_s2b_day.jpg)）。
- **QA-C 正式持续与动态性能（4/4 PASS，`1080p Medium FSR2 0.77`、`AC_FULL`、初始 `nominal` + 真实 PID/逐样 `thermalState` 遥测）**：
  - **E01 雨夜小屋 10 min**：10/10 分钟 PASS（`59.88 → 51.26 FPS` / **`P95 17.756–22.811 ms`** / **`0` 帧 `>50 ms`** / `max 48.6 ms` / `VRAM 2,359.0→2,359.0 MiB` / `firstFairSec 106.1 s` / `systemLoadApiW 24.02→20.87 W`）。[E01](evidence/te-ocean-energy-01/s2-l3-qa/e01_rain_night_10m_qa.json) · [Host](evidence/te-ocean-energy-01/s2-l3-qa/e01_rain_night_10m_qa_host.json)
  - **E02 浅礁水下 10 min**（120 s 散热回 `nominal` 后）：10/10 分钟 PASS（`60.00 → 57.68 FPS` / **`P95 17.902–19.404 ms`** / 间歇 `5` 帧 `>50 ms` 峰 `129.2 ms`、`0` 帧 `>=1s` / `VRAM 2,342.7→2,350.8 MiB` M05 后平稳 / `firstFairSec 121.2 s` / 末 10 均 `19.97 W`）。[E02](evidence/te-ocean-energy-01/s2-l3-qa/e02_underwater_10m_qa.json) · [Host](evidence/te-ocean-energy-01/s2-l3-qa/e02_underwater_10m_qa_host.json)
  - **E03 海面 45 s**：**`56.36 FPS / P95 18.930 ms / max 22.06 ms / 0 帧 >50 ms`**（PASS）。[E03](evidence/te-ocean-energy-01/s2-l3-qa/e03_float_45s_qa.json)
  - **E04 动态路线 30 s**：**`59.57 FPS / P95 20.655 ms / max 60.85 ms / 0 帧 >100 ms`**（PASS）。[E04](evidence/te-ocean-energy-01/s2-l3-qa/e04_route_30s_qa.json) · [完整独立 L3 QA 报告](TE-OCEAN-ENERGY-01_RESUME.md#13-te-ocean-energy-01--s2-最终联合独立-l3-qa-报告零生产改码验证-18f06735)

---

# TE-OCEAN-ENERGY-01 · S2-B-R01 — 负责人试玩反馈合并与有界核心补正交接（PF2.0 / 风险定级 L3，等待外审与独立 L3 QA）

**`DEV_GATE: PASS（OP-01..OP-25 全量归档合并至唯一三台账 + 5 文件最小核心补正与受影响切片自测通过）` · `QA_LEVEL: L3（继承 S2-B 公共海洋/水线风险，仅开发补正自测，不自行开启独立 QA）` · `QA_STATUS: NOT_RUN / WAITING_INDEPENDENT_QA` · `ENGINEERING_GATE: READY_FOR_REVIEW` · `PRODUCT_GATE: HOLD` · `PRODUCTION_GATE: HOLD` · `WORKSPACE_GATE: PASS` · 等待 ChatGPT 研发总控外审与负责人 Lance 审批（严禁自动启动独立 QA、CORE-01、`PERF-THERMAL-01`、G31、G34、ENV-ART、LIFE-ART、采购或切换默认世界）**

分支 `te-ocean-energy/s2b-ocean`，唯一正式工作树 `HS09-TE-G20`（接管 S2-B 本地 HEAD `f8bff422` / 原 S2-B 源码 `02e0da4b` / 原公开快照 `441630fc`；零新建 worktree，零 reset）。**本轮锁定最终生产源码 SHA：`18f0673549c76159bc0996bb7adc2266c89b1c71`**（仅 5 文件 `+77/-28` 行，`git diff 18f06735 -- godot/` = `0` 行；`--no-ocean-s2b` 一键回退清洁）。

- **全量反馈合并（零新建平行台账）**：原样归档 [Tidehaven-OWNER-PLAYTEST-2026-12-11.md](../docs/engine/Tidehaven-OWNER-PLAYTEST-2026-12-11.md)，将 `OP-01..OP-25`、独立计划态专项 `PERF-THERMAL-01` 与更新路线顺序无遗漏合入 `art/QUALITY_BACKLOG.md`、`docs/engine/CAPABILITY_REGISTER.md` 与 `docs/PRODUCT_ROADMAP.md`（保留全部历史状态与未完成路线；负责人原图含试用猫，绝不推公开仓）。
- **入口核实与回归快查**：全栈 Manifest 验证通过；**自行车（`OP-21`）**完好停放小屋院侧 `(-3.20, 2.54, 4.26)` 可见/可骑/响铃（[实拍](screenshots/te-ocean-energy-01/s2b/pre_s2b_fsr2_op21_bicycle_yard.jpg)，无回归，已补入操作指引并登记 `UIUX`）；**水肺（`OP-22`）** `N` 呼吸气泡（`152` 泡）与 `Y` 面镜边正常（无回归，已补入实时入水 HUD `N 水肺 · Y 面镜` 与操作指引；3D 实体装备仍 `MISSING` 归 `G34`）；三态对照证 **`OP-03` 卧室墙底亮线**与 **`OP-14` 浅礁标本发白**均为历史既有问题（非 S2-A/S2-B 近期回退），分别留档 `LIGHT-ART` 与 `LIFE-ART` 未扩修。
- **`OP-11` 水下仰视油膜感定向修复**：修前 FSR2 vs Native 1080p 对照证 100% 属着色器成因（原 `coastal_ocean.gdshader:597-600` 忽略 `fft_slope` 并以 `uw_lod=log2(fwidth*10)` 叠加 17 m 域扭曲慢速 `ripples`）。`18f06735` 接入已绑定 30 Hz `s2b_fft_normals`（无新增级联）+ `v_slope` + 去扭曲细波，配合真实水→气 Snell 折射（`cos_c=0.661`）与动态深蓝 TIR 波谷（雨夜自然深暗）。对照：[修前 4 s](evidence/te-ocean-energy-01/s2b/r01_pre_s2b_V05_upward.mp4) · [S2-A 4 s](evidence/te-ocean-energy-01/s2b/r01_s2a_V05_upward.mp4) · [修后 4 s（无音轨）](evidence/te-ocean-energy-01/s2b/r01_post_s2b_V05_upward.mp4) · [修后 FSR2 晴](screenshots/te-ocean-energy-01/s2b/post_s2b_fsr2_op11_V05_upward.jpg) · [修后 Native 晴](screenshots/te-ocean-energy-01/s2b/post_s2b_native_op11_V05_upward.jpg) · [修后雨夜](screenshots/te-ocean-energy-01/s2b/post_s2b_fsr2_op11_V05_upward_night.jpg)。
- **B4 疑点修复、口径修正与切片自测**：显式接线 `reef_water.ocean_s2b_ctrl = ocean_s2b` 修复 `reefEcologyVisibleAtSurface: false → true` 与实波水线；真实室内眼高 `(-9.4, 4.32, -2.5)` 证实 `realDeepIndoorFftPaused = true`；补正波面口径（CPU 基波自洽 `0.000 m`，`dry_hull` 2.4 m 内 `gpuFftMask=0.0`，远海 `gpuFftMask=1.0` 叠加零读回 GPU FFT，`player_controller.gd` 浮游接入 `sample_surface_y()`、进出岸滞回刻意保留均值 `waterline()`）；`--no-ocean-s2b` `rollbackClean=true`（明示 `depth_draw_always` 全局保留且 `--no-ocean-s2b` 零退化）；受影响 20 s 短性能 E02 `60.06 FPS / P95 17.186 ms`、E03 `55.58 / 19.139 ms`、E01 `59.96 / 17.421 ms`（零 `>50ms` 帧；正式持续复验留独立 L3 QA）。[R01 审计 JSON](evidence/te-ocean-energy-01/s2b/post_s2b_fsr2_r01_audit.json) · [短性能 JSON](evidence/te-ocean-energy-01/s2b/r01_post_perf_short_verify.json) · [回退 JSON](evidence/te-ocean-energy-01/s2b/rollback_check_r01_post_rb.json) · [完整 S2-B-R01 交接](TE-OCEAN-ENERGY-01_RESUME.md#12-te-ocean-energy-01--s2-b-r01负责人试玩反馈合并与有界核心补正锁定源码-18f06735)

---

# TE-OCEAN-ENERGY-01 · S2-B — 新一代统一海洋生产开发交接（PF2.0 / 风险定级 L3，等待外审与独立 L3 QA）

**`DEV_GATE: PASS（S2-B B0–B4 实际可玩统一海洋、动态证据与全栈持续性能自测完成）` · `QA_LEVEL: L3（涉及公共波形/时钟/船浮力/水线与海洋渲染契约，仅完成开发自测，不自行开启独立 QA）` · `QA_STATUS: NOT_RUN / WAITING_INDEPENDENT_QA` · `ENGINEERING_GATE: READY_FOR_REVIEW` · `PRODUCT_GATE: HOLD` · `PRODUCTION_GATE: HOLD` · `WORKSPACE_GATE: PASS` · 等待 ChatGPT 研发总控外审与负责人 Lance 审批（独立 L3 QA 待批准后于独立窗口启动并完成第二次公开快照；严禁自动启动独立 QA、CORE-01、G31、G34、A04、采购或切换默认世界）**

分支 `te-ocean-energy/s2b-ocean`，唯一正式工作树 `HS09-TE-G20`（接管 S2-A 本地 HEAD `644b1aa6` / 生产源码 `ef70b8f9` / 公开快照 `b48f9cb9`；零新建 worktree，零 reset）。**本轮锁定最终生产源码 SHA：`02e0da4b5cb40fcce2578e5d9d9ab9497b30afaa`**（增量检查点：B0 `3ce9fb8` → B1 `9361c3c` → B2 `790e0f0` → B3 `02e0da4`；`git diff 02e0da4b -- godot/` = `0` 行；`--no-ocean-s2b` 一键回退清洁）。

- **B0 唯一全栈启动器与 Runtime Manifest 永久纪律**：新增 `tools/godot/ocean_energy_s1/run_fullstack.sh`（原生数组防参数折叠）与 `s2b_ocean_runner.gd` 采样前硬校验（合入 `AGENTS.md`）；负样本拒绝（`RC=2`，[manifest_fail_b0_neg.json](evidence/te-ocean-energy-01/s2b/manifest_fail_b0_neg.json)）与正样本全栈通过（[b0_manifest_pass_b0_pos.json](evidence/te-ocean-energy-01/s2b/b0_manifest_pass_b0_pos.json)）均已实证。
- **B1–B3 方案 A 统一海洋落地（`bluetime@72c124f` 光学 + 合规 MIT `GodotOceanWaves@a171446f` `128×128 / 2c / 30 Hz` GPU FFT + 单一 `OceanWaveContract`）**：
  - **水体光学（B1）**：全海域 Metal Reverse-Z `hint_depth_texture`+`hint_screen_texture` 前景防渗漏海床折射、Beer-Lambert 光谱吸收、波谷自阴影/波峰透光、云天反射、水下浅层水柱定向散射（12–22 m 门控保护 26 m 深水沉船与夜手电）、`textureLod` 抗混叠 Snell 窗+TIR（根除仰视点阵方格）与实时波高连续水线。
  - **波面与契约（B2）**：提取并补丁 MIT FFT 核心（完整署名见 `godot/assets/ocean/LICENSES.md`，严剔未授权音频/`sea_spray.png`/imgui），纯 GPU `Texture2DArrayRD` 零读回、零新增 RID 泄漏、室内深处自动暂停 compute；渐进海面网格 + `depth_draw_always` 消除波峰自遮挡；`OceanWaveContract` 供船体/水线/海面 1:1 共享（5 测点 CPU/GPU 误差 **`0.000 m / 0.000 s`**）。
  - **白浪、岸浪与礁石飞溅（B3）**：FFT Jacobian 压缩+陡峰拉丝白浪（晴克制/夜活跃）、海床斜坡驱动不规则波舌与镂空蕾丝回流、向海面非对称岩体撞击白沫，以及单 MultiMesh 126 实例波峰错峰触发弹道水滴/水幕（`rock_splash_s2b.gdshader` 真实重力起落，消除加湿器雾团）。
- **视觉与动态证据（`player.camera`，零试用猫入镜）**：晴天 [V01 海面](screenshots/te-ocean-energy-01/s2b/final_s2b_V01_surface_day.jpg) · [V02 浅水](screenshots/te-ocean-energy-01/s2b/final_s2b_V02_shallow_day.jpg) · [V03 海底平视](screenshots/te-ocean-energy-01/s2b/final_s2b_V03_seabed_level_day.jpg) · [V04 海底俯视](screenshots/te-ocean-energy-01/s2b/final_s2b_V04_seabed_down_day.jpg) · [V05 仰视 Snell 窗](screenshots/te-ocean-energy-01/s2b/final_s2b_V05_seabed_up_snell_day.jpg) · [V06 水线](screenshots/te-ocean-energy-01/s2b/final_s2b_V06_waterline_meniscus_day.jpg) · [V07 岸岩](screenshots/te-ocean-energy-01/s2b/final_s2b_V07_shore_rocks_day.jpg) · [V08 小艇干舱](screenshots/te-ocean-energy-01/s2b/final_s2b_V08_boat_waterline_day.jpg) · [V09 晴窗海](screenshots/te-ocean-energy-01/s2b/final_s2b_V09_cottage_window_day.jpg) · [V09 雨夜窗海](screenshots/te-ocean-energy-01/s2b/final_s2b_V09_cottage_window_rain_night.jpg) · [V01 雨夜海面](screenshots/te-ocean-energy-01/s2b/final_s2b_V01_surface_rain_night.jpg)；无音轨动态短片：[V06 水线 6.2 s](screenshots/te-ocean-energy-01/s2b/s2b_dyn_V06_waterline.mp4) · [V07 岸浪飞溅 8.0 s](screenshots/te-ocean-energy-01/s2b/s2b_dyn_V07_shore_splash.mp4) · [V08 小艇浮力 7.0 s](screenshots/te-ocean-energy-01/s2b/s2b_dyn_V08_boat_buoyancy.mp4)。
- **真全栈持续性能、功能集成与诚实边界（1080p Medium FSR2 0.77，门禁 `>=45 FPS / P95<=23.012 ms`）**：
  - **E01 雨夜 10 min**：**`58.92 → 51.42 FPS`**，全 10 分钟 **`P95 17.56–21.65 ms`**（PASS），M02–M10 **`0` 帧 `>50 ms`**，`VRAM 2,367.1→2,367.1 MiB` 零漂移（漏传 `--telem-out` 致 E01 宿主 JSON `NOT_AVAILABLE`，已补别名待 L3 QA 补采）。[E01 JSON](evidence/te-ocean-energy-01/s2b/e01_rain_night_10m_final_s2b.json)
  - **E02 水下 10 min**：**`59.70 → 57.26 FPS`**，全 10 分钟 **`P95 17.92–19.85 ms`**（PASS），`VRAM 2,342.7→2,342.7 MiB` 零漂移，`AC_FULL` 整机 `systemLoadApiW 23.13→19.63 W`（非游戏独占）、`pmsetThermWarn=false`、20 min 连续结束后直采 `/tmp/check_thermal=nominal`（逐样 `thermalState=NOT_AVAILABLE` 已如实披露）。[E02 JSON](evidence/te-ocean-energy-01/s2b/e02_underwater_10m_final_s2b.json) · [E02 Host](evidence/te-ocean-energy-01/s2b/e02_underwater_10m_final_s2b_host.json)
  - **E03 海面 45 s**：**`57.20 FPS / P95 18.59 ms / max 22.73 ms / 0 帧 >50 ms / 446 DC`**（PASS）。[E03 JSON](evidence/te-ocean-energy-01/s2b/e03_float_45s_final_s2b.json)
  - **E04 30 s 真实输入路线（`4.84→80.28 m` 岸→游→潜→浮）**：**`59.57 FPS / P95 20.59 ms / 0 帧 >100 ms`**（PASS）。[E04 JSON](evidence/te-ocean-energy-01/s2b/e04_route_30s_final_s2b.json)
  - **集成与回退**：真实输入 `modes=[0,1,2,1]`、小艇登/摇荡/干舱/入水/潜游/返同艇/货仓/存档全 `true`、真实地面夜间远镇灯恢复、雨夜小屋与冻结 51 动作 G30 猫完好、4 天气切换零资源增长、`--no-ocean-s2b` 回退 `rollbackClean=true`。[B4 集成 JSON](evidence/te-ocean-energy-01/s2b/final_s2b_b4_integration.json) · [回退 JSON](evidence/te-ocean-energy-01/s2b/rollback_check_final_s2b.json) · [完整 S2-B 交接与试玩命令](TE-OCEAN-ENERGY-01_RESUME.md#11-te-ocean-energy-01--s2-b新一代统一海洋生产开发交接锁定源码-02e0da4b)

---

# TE-OCEAN-ENERGY-01 · S2-A — 公共引擎持续能效优化开发交接与定向证据补正（PF2.0 / 风险约束 L2）

**`DEV_GATE: PASS（有界生产优化与真全栈定向补正完成；持续热压诚实 PARTIAL）` · `QA_LEVEL: L2（共享灯影与可见性调度；先交开发自测与公开开发快照，不自行开启独立 QA）` · `QA_STATUS: NOT_RUN / DEFERRED_TO_EXTERNAL_REVIEW` · `ENGINEERING_GATE: READY_FOR_REVIEW` · `PRODUCT_GATE: HOLD` · `PRODUCTION_GATE: HOLD` · `WORKSPACE_GATE: PASS` · 等待 ChatGPT 研发总控裁决与负责人 Lance 审批（未修改生产源码，严禁自动启动 S2-B、独立 QA、CORE-01、G31、A04、采购或切换默认世界）**

分支 `te-ocean-energy/s2a-energy`，唯一正式工作树 `HS09-TE-G20`（接管 S1 `5caf5e06` / 原源码 `5fbcb220` / 公开快照 `9b245e78`）。**本轮锁定生产源码 SHA 保持不变：`ef70b8f960ea5615e7bbb8f8bc20ba4b13becaf2`**（`6 files, +208/-6` 行，本轮补正 `godot/` diff = `0` 行；`--no-s2a-energy-opt` 一键回退，另提供可选 `--low-power-30fps`）。

- **外审疑点 1 根因核查（零生产生态误剔除）**：核查证实上轮 `c9c35a7e` POST 中 `nodeCount 3879→2051`、`visibleMultiMeshes 81→0`、`playerPos.y -2.64→-3.60` 及 E04 `Y=-10.98` 均源于测试启动命令漏传串联前置开关 `--g20-coast..--g29-bicycle-transit` 且误写 `--fsr2 0.77`（`main.gd` 实认 `--upsampling fsr2-77`），导致静默以 G18 默认世界原生 1080p 启动。在**真全栈（`nodeCount=3,879`、`upsampling=0.77`、完整 G12+G20–G30）**下复测证实：水下 **68/68 水下生态 MultiMesh（`827` 实例：`coast_stream 50/359`、`g25_sea_life 1/20`、`g26_reef_habitat 5/58`、`sea_art_a02 12/390`）与 `CoastalBoat` 100% 完整保留零误剔除**，仅精确隐藏 13 个水下不可见陆镇 MultiMesh（`-2,186` 实例）。[水下 ON 实拍](screenshots/te-ocean-energy-01/s2a/e02_underwater_audit_on_cap60.jpg) · [水下 OFF 实拍](screenshots/te-ocean-energy-01/s2a/e02_underwater_audit_off_cap60.jpg)
- **外审疑点 2 真全栈受控 ON vs OFF 对照（锁定 `ef70b8f9`，控同 `max_fps=60` 排除帧率上限变量）**：
  - **E02 浅礁水下（20 s，`nodeCount=3,879`）**：`ON_CAP60` `60.04 FPS / P95 17.73 ms / 383 DC / 1.10M tris` vs `OFF_CAP60` `59.94 FPS / P95 17.84 ms / 486 DC / 1.43M tris`（`OFF_RAW` `59.40 FPS / P95 18.06 ms`）——纯调度净降 **`-21.2%` DC（`-103`）、`-23.0%` 三角面（`-330k`）、`-59.4%` 可见网格（`-1,039`）**。
  - **E01 雨夜小屋（20 s，`nodeCount=3,879`）**：`ON_CAP60` **`59.84 FPS / P95 17.82 ms / 5 影灯 / 1,087 DC / 2.15M tris`** vs `OFF_CAP60` `55.94 FPS / P95 19.21 ms / 11 影灯 / 1,407 DC / 3.11M tris`（`OFF_RAW` `50.70 FPS / P95 22.26 ms`）——纯调度净增 **`+3.90 FPS`、P95 `-1.39 ms`、`-22.7%` DC（`-320`）、`-30.8%` 三角面（`-956k`）**。
  - **E03 海面漂浮（20 s）**：`ON_CAP60` `60.02 FPS / 413 DC` vs `OFF_CAP60` `59.82 FPS / 408 DC`（岸线与镇景可见，按设计不剔除）。[ON JSON](evidence/te-ocean-energy-01/s2a/s2a_audit_ab_on_cap60.json) · [OFF cap60 JSON](evidence/te-ocean-energy-01/s2a/s2a_audit_ab_off_cap60.json) · [OFF raw JSON](evidence/te-ocean-energy-01/s2a/s2a_audit_ab_off_raw.json)
- **外审疑点 3 真实地面夜间远镇灯影恢复与水线过渡（PASS）**：真全栈 `ON_CAP60` 夜间实测：小屋室内 `5` 投影灯（6 盏远镇灯全关）→ 潮讯站真实地面 `[-27.8, 8.34, -187.0]`（`submerged=false, onFloor=true`）恢复 `tide_station_ceiling` 与 `130/130` 镇区网格 → 北坊杂货铺真实地面 `[-26.6, 7.32, -213.8]`（`submerged=false, onFloor=true`）恢复全部 5 盏北坊店铺吊灯阴影且关闭远距小屋灯 → 返屋复原 5 盏小屋阴影灯；深水→海面→岸上水线显隐过渡全通且 `CoastalBoat` 始终可见（如实附注 `HearthFireLight` 独立于 `fixed_lights`，远镇仍亮未改生产码）。
- **外审疑点 4 真全栈 10 分钟复测与测量口径更正（替换作废 G18 持续数据）**：
  - **E01 真全栈 10 min 雨夜 POST（`nodeCount=3,583` = S1 PRE）**：`1,089 DC`（`-22.6%`）、`2.26M tris`（`-27.2%`）、`VRAM 2,321.6 MiB`（零增长）、`>=1s` 尖峰 `3→0`、`56.80→51.16 FPS`（M01 `59.68 FPS / P95 17.67 ms`，M01–09 `P95 <= 22.68 ms`，**如实保留 M10 `P95 24.13 ms`** 及作废 G18 样本曾录 M07 `23.025 ms`）；全程 `AC_CHARGING`（`NOT_COMPARABLE`）。[E01 POST](evidence/te-ocean-energy-01/s2a/e01_rain_night_10m_post.json)
  - **E02 真全栈 10 min 水下 POST（`nodeCount=3,879` = PRE，68/68 生态 MultiMesh）**：`360–407 DC`、`1.09–1.12M tris`、`VRAM 2,305.3 MiB`（零增长）、`>=1s` 尖峰 `1→0`、`59.20→51.62 FPS`（M01–04/06–08 `P95 <= 22.54 ms`，**如实保留 `AC_CHARGING` 下 M05/M09/M10 `P95 23.36/23.48/24.66 ms`**）；末段 `systemLoadApiW` `22.45 W`（`AC_CHARGING`）相对 PRE `25.84 W`（`AC_FULL`）**仅作观察值（`NOT_COMPARABLE`），不宣称严格同条件节能 12.7%**；`GPU_TIME = NOT_AVAILABLE`，**剩余持续热负载根因尚未充分证实**。所有含试用猫雨夜图仅留本地私有目录 `handoff/g30_trial_evidence/`。[E02 POST](evidence/te-ocean-energy-01/s2a/e02_underwater_10m_post.json) · [E03 45s POST](evidence/te-ocean-energy-01/s2a/e03_float_and_uw_attrib_post.json) · [完整 S2-A 补正交接](TE-OCEAN-ENERGY-01_RESUME.md#10-s2-a-研发总控初步外审--定向证据补正零生产源码修改锁定-ef70b8f9)

---

# TE-OCEAN-ENERGY-01 · S1 — 海洋参考恢复、成熟方案选型与持续能效基线交接（PF2.0 / L1）

**`DEV_GATE: PASS（仅代表 S1 诊断、历史复现与选型完成；不等于海洋已修复或 G30 正式 QA 通过）` · `QA_LEVEL: L1（研究/诊断，零生产渲染与物理改码，未启动独立 QA）` · `QA_STATUS: NOT_APPLICABLE_S1_DIAGNOSTIC` · `ENGINEERING_GATE: READY_FOR_SELECTION_REVIEW` · `PRODUCT_GATE: HOLD` · `PRODUCTION_GATE: HOLD` · `WORKSPACE_GATE: PASS` · 等待负责人 Lance 选型拍板与 ChatGPT 研发总控外审（严禁自动启动 S2、G31、A04、资产采购或切换默认世界）**

分支 `te-ocean-energy/s1-baseline`，工作树 `HS09-TE-G20`（自 G30 最终本地 HEAD `51c6e06300a9a843c622ea107f3a9539c5898751` / 锁定生产源码 `5fbcb2204d1b656b9f604ee0b40ddc0662ffbc3c` / 公开快照 `cfcc6f053e4560fd80849d33723bd16b329e24dd` 干净建枝；**`SRC_DIFF_LINES == 0`**）。前置治理检查点 `c806c750` 已合入 `AGENTS.md` 黄金参考治理并将 G30 猫咪转为 **`OWNER_PLAYTEST_ACCEPTED_FROZEN`**（保留 P0 发行门禁 `G30-GTM-COMMERCIAL-CAT-LICENSE` 与 `AUTHORIZED_TRIAL` 隔离）；S1-A 基线检查点 `8a5a7c07`。

- **S1-A 现行生产版 M4 Air 持续能效与 A/B/A 瓶颈归因（零生产改码）**：M4 Air 16 GB 无风扇 / AC 35W / `lowpowermode=0` / macOS 27.2.1 / Godot 4.7.2 Metal / 1920×1080 Medium FSR2 0.77 / VSync=1。雨夜小屋（壁炉+自购阴影灯+活跃猫）连续 10 分钟由 **`54.06 FPS` 衰减 `-5.0%` 至 `51.40 FPS`**（Min 5 热态 `nominal→fair` 并持续至 Min 10；整机墙插总功率 `~17.17 W`、非游戏独占；静态零资源泄漏；含 3 次未归因 ~1 s 尖峰；`GPU_TIME`/SoC 温度/室温/屏亮记 `NOT_AVAILABLE`）；晴天海岸 30 s `59.94 FPS / P95 18.66 ms`，浅礁 30 s `58.10 FPS / P95 18.90 ms`。同机位帧率上限实测：**`45 FPS` 在 60 Hz VSync 下拍频跌至 `30.86 FPS / std 33.76 ms`（不可行）**；**`30 FPS` 极稳（`30.00 FPS / std 0.42 ms`、`CPU 49.1%→36.2%`）**可作可选低功耗档（与 `>=45 FPS` 门禁分离）。A/B/A 诊断锁定 **Top 3 瓶颈**：**(1) 11 盏动态投影灯占 80% Draw Calls（`1,408→289`）与 80.4% 三角面（`3.12M→611k`，`+17.26 FPS / P95 -4.94 ms`）**（含 200+ m 外 `tide_station_ceiling` 与 5 盏 Omni 6 面阴影）；**(2) 夜间 SDFGI（`+10.08 FPS`）**；**(3) 室内不可见室外网格（海面 `+4.62` / 雨玻璃 `+3.78` / 远镇 `+2.48` / 水下生态 `+2.38 FPS`）**。[10m 基线 JSON](evidence/te-ocean-energy-01/s1a_rain_night_10min.json) · [上限与归因 JSON](evidence/te-ocean-energy-01/s1a_caps_and_attrib.json) · [晴天与浅礁 JSON](evidence/te-ocean-energy-01/s1a_sunny_and_reef.json)
- **S1-B 历史参考 `bluetime@72c124f`（6.5–7/10）实跑复现与逐项审计**：复用本地归档 `reef-source.tar.gz` / `reef-preview.zip` 无头 Chrome 实跑取证并逐项写入 `CAPABILITY_REGISTER.md`，证实当前 `coastal_ocean.gdshader`（4/10）源自 A7 简化 5 波，缺失摄影全景天空反射、3D 波谷自阴影、`hint_depth_texture/hint_screen_texture` 全海域真实水深与海床折射、`±19 cm` 镜头弯月水线、及直射光阴影调制焦散；原版白沫本身偏假，不照搬。[现行窗海](screenshots/te-ocean-energy-01/01_prod_cottage_window_sea_day.jpg) · [现行近岸](screenshots/te-ocean-energy-01/02_prod_coast_surf_day.jpg) · [现行浅礁](screenshots/te-ocean-energy-01/03_prod_shallow_reef_underwater.jpg) · [bluetime 实跑参照](screenshots/te-ocean-energy-01/04_ref_bluetime_72c124f_web.jpg)
- **S1-C 开源候选 `GodotOceanWaves@a171446f` M4/Metal 实测与合规审计**：MIT 核心脚本/Compute Shader（Ethan Truong + OTFFT Takuya Okahisa MIT；音频/`sea_spray.png`/`addons/imgui-godot` 禁止导入）。查明并验证 2 处 Godot 4.3→4.7.2 Metal RD 兼容补丁（4 个 GLSL `PushConstants` 16 字节对齐 + `wave_generator.gd` 拆出 `spectrum_modulate_set`）后实现 **`ERROR_LINES = 0`、`gpuTextureReuseVerified = true`**（纯 GPU `Texture2DArrayRD` 零读回）：甜点档 **`256×256 / 3 级联 / 30 Hz`** 达 **`59.92 FPS / P95 17.53 ms / 0 帧 >50 ms / VRAM 525.0 MiB`**（较 `1024×1024` 省 `270 MiB` VRAM）；仅覆盖不透明远海，缺水下光学/折射/岸线与 CPU 波高查询。Water Wizard / Tidewater 均不采购、不集成（后者 `NOT_RUN`）。[M4 实测 JSON](evidence/te-ocean-energy-01/s1c_gow_benchmark.json) · [256×256 实拍（DEMO_CAMERA）](screenshots/te-ocean-energy-01/05_demo_godot_ocean_waves_256_m4.jpg)
- **S2 推荐统一方案与风险定级（等待审批）**：**主推方案 A** = 单一权威海洋融合（`GodotOceanWaves` MIT `256×256` 2–3c `30 Hz` GPU FFT 浪体/法线/Jacobian 演进泡沫 + `bluetime@72c124f` 全海域真深度折射/天空反射/焦散/水下 Snell/弯月水线光学栈 + CPU/GPU 1:1 共享低频解析涌浪基座契约避免每帧读回 + S2 零降质阴影距离/室内遮挡能效优化）；**备选方案 B** = 纯解析多向波 + `bluetime` 光学栈 + 演进岸线泡沫 + 零降质能效优化。严禁两层不同步海面叠加；S2 涉及公共波形/船浮力/水线/渲染契约，强制按 **`QA_LEVEL = L3`** 执行独立 QA。[完整 S1 决策交接与复现命令](TE-OCEAN-ENERGY-01_RESUME.md)
- **2026-12-10 试玩补充与生态继承核查增量（仅台账合并与工具修正，未启动 S2，`SRC_DIFF_LINES == 0`）**：已归档 [S2 试玩补充](../docs/engine/TE-OCEAN-ENERGY-01-S2-SUPPLEMENT.md) 并合并至 `AGENTS.md`、`PRODUCT_NORTH_STAR.md`、`PRODUCT_ROADMAP.md`、`CAPABILITY_REGISTER.md`（补齐 21 物种全量本地源码继承表，确认铜带蝶鱼 CC BY 4.0、皱纹盘鲍 CC0、海豚、鲸鱼在本地 `godot/` 无生产接入，归口 `G34`）与 `QUALITY_BACKLOG.md`（新增水下静止发热 `OCEAN-ENERGY-UW-IDLE`、补记 6 项海洋观感反馈与 `SEA-V01..V09` 机位、补记猫/海龟/海草残余 P2 并修正 S1 80% 阴影差值与 OS 功率 API 口径）；已修复 `tools/godot/ocean_energy_s1/host_telemetry.py` 64 位负数解析与充放电分离（`--self-test` PASS）。外部文件 `Tidehaven-PRODUCT-ROADMAP-2026-12-10.md` 与负责人 10 张原图尚未在本地目录出现，已如实登记待补。仍停在 S1 选型，等待正式 S2 执行令。

---

# TE-G30 · CAT-COMPANION-PRODUCTION — 猫咪与私人陪伴生产交接（PF2.0 / L1 · 已由负责人试玩冻结）

**`DEV_GATE: PASS（Track A + Track B + G30-CAT-LIVING-POLISH + G30-CAT-MOTION-LIGHT-CLOSURE 本地试用闭环完成；LICENSE_STATUS=AUTHORIZED_TRIAL；GTM 商业许可门禁 P0 保留；CAT-GAIT-01 等主观体验待负责人实机试玩裁决）` · `QA_LEVEL: L1`（本次仅改 `cat_companion.gd`、`cat_archetype_g30.json` 与转换脚本，未动公共光照/导航/碰撞，未提前启动独立 QA）· `QA_STATUS: DEFERRED_TO_EXTERNAL_REVIEW` · `ENGINEERING_GATE: READY_FOR_REVIEW` · `PRODUCT_GATE: HOLD` · `PRODUCTION_GATE: HOLD` · 等待负责人实机试玩与 ChatGPT 精简外审（禁止自动启动独立 QA、G31、A04、商业发行或切换默认世界）**

分支 `te-g30/cat-companion`，工作树 `HS09-TE-G20`（从负责人批准最终技术 PARTIAL 收口的 G29 本地 HEAD `45f50678f11267ee5fb3aae232b745703b49aa9b` / 实际生产源码 `0c9dd53766f25c58ec7f4beecd8615494bf7bd9f` / 公开快照 `3739672bb5f4f588bd73a2b2e98f5a75ba18bf24` 接管）。本轮独立检查点谱系：(1) Pre-G30 客厅树冠穿模修复 + G29 收口登记 `e13df20a7072fe7111d08f42a53ac7720f80e365`；(2) 猫咪动画资产审计/决策简报 + Public Domain 轻柔猫叫素材 `bedd7a641f6c05c6266c0c4019b7d205304f935a`；(3) **锁定实际被测生产源码 `122cf4a100d53ff0a162d29307fcaecd42540ff9`**（`SRC_DIFF_LINES = 0`），最终本地 HEAD 见本次唯一许可过滤开发快照提交说明。

- **Pre-G30 小屋客厅树冠穿模局部修复（PASS，关闭 `G30-PRE-COTTAGE-OLIVE-INTRUSION`）**：核实 `l2_02_walked_into_cottage.jpg` 沙发与茶几大片树冠源自 `world_loader.gd:_retain_cottage_site_planting()` 错误保留 `coastal_town_01.json` 旧 `cafe_wharf` 两条 `siteRelocations` 橄榄树（落于客厅中央 `(-2.40, 2.36, -3.85)` 及穿透东窗 `(+1.15, 2.48, -5.30)`）；以 `+7/-1` 行室内包络 + `2.75 m` 树冠净空门控剔除，保留全部原生 A8 海岸橄榄与窗外海景（`INTRUDING_OLIVE_COUNT = 0`）。[修复后同机位实拍](g30_dev_evidence/pre_01_cottage_living_tree_fixed.jpg)
- **Reuse First 资产审计与真实睡眠诚实 `BLOCKED`**：核查本地、历史仓（`HS09-TE-G04..G06`）、Sketchfab API 与 BlenderKit Free API，确认无合法免费写实带真睡/闭眼同骨架猫模型；遵守禁令不重复手调失败 32 骨旧骨架、不以静坐/占位冒充真睡、不擅自采购，在 [TE-G30-CAT-ASSET-AUDIT.md](../docs/engine/TE-G30-CAT-ASSET-AUDIT.md) 提交 Fab 商业候选决策（首选 Radik Bilalov *Cats Pack* USD 59.99/179.99；备选 KasitStudio *8 Cats Pack* USD 16.99/40.99），同时引入 Wikimedia Commons **Public Domain** 轻柔高频猫叫（`cat_mew_soft_g30_pd.wav`，`1627 Hz` 峰、`SNR 33.6 dB`）。
- **G30 非阻塞陪伴生产与 L1 最小原生自测（4/4 PASS）**：显式开关 `--g30-cat-companion`（串联 `--g29-bicycle-transit`）交付：即插即用真睡 GLB 加载与诚实安全降级（`MISSING_FALLBACK_SAFE_SIT`）、大角度原地转向（`turn_left / turn_right`）+ 起停速度缓坡（保留 G14.1 直线步速同步）、不打扰归家迎门（`65%` 概率 / `45 s` 冷却）、轻柔猫叫与克制呼噜、零新增字段读档状态清理。M4 AC `lowpowermode=0` 1080p Medium FSR2 0.77 + `--g12-space`、`benchmarkOverride=false` 实测：(1) `g30-experience` 10/10 PASS（自主 `idle/roam` 着地、室内 `turnsInPlace=3` 观测 `["walk","turn_right"]`、`1.988 m`、原生 `KEY_B` 抚摸、`softMewPlayed=true`、`homecomingsTriggered=1`、原生 `F5` 安全落盘 `state="idle"`）；(2) `g30-rain-night-perf` 短观察 PASS（雨夜壁炉 + 自购阴影灯 `luminaireCount=5` + 活跃猫走 `3.88 m`：**`15.29 s / 737 帧 / 48.20 FPS / P95 22.105 ms`**，原表留档）；(3) `g30-restore` 跨进程原生 `F9` 精确恢复 PASS；(4) `g30-fallback-g29` 移除开关原生 `F9` 加载合成 `sleep/sideLying` 档安全降级 `sit` 零崩溃 PASS。[01 自主](g30_dev_evidence/01_day_cottage_cat_autonomous.jpg) · [02 近景抚摸](g30_dev_evidence/02_day_cat_closeup_pet.jpg) · [03 雨夜炉火](g30_dev_evidence/03_rain_night_hearth_cat.jpg) · [8.27s 真音轨短片（-30.5/-13.0 dB）](g30_dev_evidence/g30-cat-motion-pet-audio.mp4) · [737 帧原表](g30_dev_evidence/g30_rain_night_perf_raw.json.gz) · [完整 G30 交接与试玩命令](TE-G30_RESUME.md)
- **未测项与边界**：真实睡眠 `BLOCKED_WAITING_OWNER_ASSET_DECISION`；`MANUAL_PLAYTEST`、猫咪主观动作/音频听感、独立 QA、正式 3×30 s 性能、Windows 与原生分辨率保持 `NOT_RUN`；长期未完成路线全部保留。
- **工作区治理（`WORKSPACE_GATE: PASS`，WSL1.0 / 方案 A+，2026-12-09 独立文档提交，不改 G30 六项门禁与锁定源码 `122cf4a1`）**：已将 WSL-01～06 增量合入 `AGENTS.md`；在 `/Users/lancelee/Backups/Tidehaven-Git-Backup-20261209/` 建立完整本地 Git 恢复备份（`3.4 GiB`，67 refs、`fsck`/bundle/独立恢复读取全 PASS）并将 480 个独有历史文件（`343.40 MiB`）SHA-256 校验归档至 `_ARCHIVE/historical-unique-20261209/` 后，以标准 `git worktree remove` 安全卸载 30 个干净历史 worktree，清理 4 个空目录及根 `dist`/`node_modules`；根目录占用由 `45.57 GiB` 降至 **`13.19 GiB`**（净释放 **`32.38 GiB`**，基线 `B = 13.19 GiB`，Mac 可用空间 `20 GiB → 49 GiB`）；剩余 3 个 worktree（`HS09-T01.6` 共享主库、`HS09-TE-G20` 生产树、`HS09-TE-RC2-FINAL` dirty 例外留待负责人处置），共享 Git 目录 `HS09-T01.6/.git`（67 refs）与 `3d-resources` 完整未动。[WSL1.0 清理台账](../docs/engine/Tidehaven-WORKSPACE-LIFECYCLE-v1.0.md)
- **G30-CAT-LIVING-POLISH 滑步修复与场景化生活动作增量（2026-12-10，锁定源码 `820bff121e98367a102d1cf7db0b09bdc9a43847`）**：实测 `Walk_F_RM = 0.5894 m/s`、`Walk_F_IP` 支撑期脚速 `0.494 m/s`、`Turn_L/R_RM = 3.806 rad/s`，标定 `matureBody.locomotion` 并接入 49 条精选 `_IP` 动作与 3 件本地隔离道具（猫碗/猫抓板/猫窝），实机验证进食饮水、磨爪、猫窝睡眠→醒后伸懒腰（`CatSimple_Idle_4`）与多样梳理/洗脸全通；`CAT-SLEEP-RESTORE-01` 登记 P2，保留 `G30-GTM-COMMERCIAL-CAT-LICENSE` 发行门禁。[滑步审计 JSON](g30_dev_evidence/g30_polish_gait_audit.json) · [生活动作 JSON](g30_dev_evidence/g30_polish_verify.json)
- **G30-CAT-MOTION-LIGHT-CLOSURE 定向修复（2026-12-10，最终锁定源码 `5fbcb2204d1b656b9f604ee0b40ddc0662ffbc3c`，`SRC_DIFF_LINES = 0`）**：针对负责人实机试玩反馈的 4 项问题定向闭环（零改公共光照/导航/碰撞/存档，保持 L1）：(1) **`CAT-GAIT-01`**：按 `Walk_F_RM = 0.5893 m/s` 精确标定并切 `ANIMATION_CALLBACK_MODE_PROCESS_MANUAL` 同帧锁步位移推进、移除 `min_walk_rate=0.22` 钳制并加 `0.05 s` 起步混合窗，真支撑相 `p50 = 0.004 m/s`（`0.2 cm/步`）、`mean = 0.055 m/s`（`2.4 cm/步`）、稳态 `mean = 0.038 m/s`、同口径 32 mm 阈值三项齐降（`p50 0.061→0.006`、`mean 0.183→0.140`、`p95 0.851→0.663 m/s`）；诚实披露支撑↔摆动换向单帧过零致 `trueStanceAllMps.p95 = 0.480 m/s`（待负责人试玩裁决）；(2) **`CAT-TURN-01`**（5/5 PASS）：增补 `Walk_L/R_IP` 弧线行走（共 51 动作）、大角度先刹停再锁定 90°/180° 剪辑（`turnMidClipSwitches=0`）并按 RM 归一化角位移曲线驱动、移除猫碗/猫抓板/猫窝 3 处直接 `rotation.y` 瞬旋（`anchorYawSnaps=0`）；(3) **`CAT-AVOID-01`**（3/3 PASS）：全方向前向防撞 + 玩家停步绕行 + 拒绝贴墙横滑，沙发边缘/家具拐角/玩家阻挡 `maxContinuousLateralSlideM = 0.000 m`、`minPlayerDistM = 0.48 m`、`stuckRecoveries = 0`；(4) **`CAT-LIGHT-01`**（PASS）：根除 GLB 误导出 `alphaMode: BLEND` 与人为 `rim`/`albedo>1`，恢复不透明哑光 PBR（保留 ORM 眼部高光），实测雨夜闭炉无直光下猫体均值亮度 `0.002`（`p95 0.004`）与暗室地面 `0.003` 一致，零暗处发光轮廓。[运动避障 JSON](g30_dev_evidence/g30_motion_light_closure.json) · [三态光照 JSON](g30_dev_evidence/g30_light_ab.json) · [G30 交接](TE-G30_RESUME.md)

---

# TE-G29 · BICYCLE TRANSIT — 有限 L2 定向独立 QA 收口交接（PF2.0 / L2）

**`QA_LEVEL: L2` · `QA_STATUS: PARTIAL_CLOSURE_APPROVED` · `ENGINEERING_GATE: READY_TO_ADVANCE` · `PRODUCT_GATE: HOLD` · `PRODUCTION_GATE: HOLD` · 负责人已批准最终技术 PARTIAL 收口（已推进至 TE-G30；补记 L2 末轮过程纪律说明见 `QUALITY_BACKLOG.md`）**

分支 `te-g29/bicycle-transit`，工作树 `HS09-TE-G20`（从开发本地 HEAD `cfbd35b18a5973478b0e90e553cbcadd2bc9d704` / 原生产源码 `3d269acb4b1942dc834d33a092193f856b7062bc` / 首次公开快照 `8f500d40777670892a13bbe3d194b233d2c5ee7e` 接管；A03 前置泡沫补正已外审通过不重跑）。经基线实测复现骑行不安全存档覆写与单胶囊前篮穿墙后，执行**一次有界局部修复**，最终实际被测生产源码 **`0c9dd53766f25c58ec7f4beecd8615494bf7bd9f`**（仅改 `godot/scripts/main.gd` `+9/-1`、`godot/scripts/coastal_bicycle.gd` `+24/-5`，`SRC_DIFF_LINES=0`），最终本地 HEAD 见第二次许可过滤公开快照提交说明。[有界修复补丁](g29_l2_evidence/l2_bounded_fix.patch)

- **Slice A · 返家最后一段与步行回屋（PASS）**：保留既有 `220.4 m` 去程 / `205.4 m` 返程（总 `425.8 m`）及镇区同车证据不重跑；明确 `POSITION_FIXTURE_START` 置于已获验 `saltwind_commute (-6.95, -10.52)`，随后全程原生 Godot 输入低速/制动/转向完成 7/7 路段（`26.60 m`，0 撞墙），停于小屋院侧干地 `(-1.930, 2.571, 3.812)`（距默认点 `1.34 m`），原生 `E` 下车并步行进屋至 `(-6.486, 2.681, -0.996)`。[01 返家停稳](g29_l2_evidence/l2_01_home_return_parked.jpg) · [02 步行回屋](g29_l2_evidence/l2_02_walked_into_cottage.jpg)
- **Slice B · 骑行中存档安全（PASS）**：`main.gd` 新增 `find_safe_dismount_pos(player).ok` 前置门控；隔离槽实证原生 `F5` 正常双档（主档 + `.bak`）创建及跨进程 `F9` 安全站立恢复（分离 `0.98 m`）；三面围挡阻塞全部 7 处下车候选位时，原生 `E` 拒绝下车、原生 `F5` 与明确标注的 `DIRECT_API_CHECK` (`save_session_state()`) 均返回 `BIKE_UNSAFE_DISMOUNT_SPOT` 且主档（`ce13ccf497bfdc72`）与 `.bak`（`1ecc834517998f0f`）SHA-256 逐字节不变，随后原生 `W` 脱困 `3.06 m` 并 `E` 下车成功。[修复前后 JSON](g29_l2_evidence/l2_all_report.json) · [跨进程 F9 恢复](g29_l2_evidence/l2_restore_report.json)
- **Slice C · 潮线真实阻挡脱困、实体碰撞与修复后短性能（PASS，附户外 NPC 诚实披露）**：干沙滩 `(0.83, 1.41, 13.99)` 起点原生驶抵潮线 `2.04 m` 触发 `"前方为水域，自行车只能在干地上骑行"` 并保持干燥（`y=0.643 > 0.034`, `LAND`），随后原生倒车转向脱离 **`4.50 m`**；升级三胶囊碰撞体（全骑手高 `1.62 m` + 前篮/后架防撞胶囊）使东墙中心净距由 `0.39 m`（前篮穿窗）提升至 **`0.772 m`**（零穿墙，倒退脱离 `1.72 m`）；`A02RockCollider_south_cove_main` 岸岩实心阻挡并倒退脱离；三名居民当时处于室内故户外 NPC 记 `npcTested=false`（不虚报）。碰撞体扩容后补测 M4 AC 1080p Medium FSR2 0.77、`benchmark_override=false` 原生骑行 **`16.44 s / 982 帧 / 59.75 FPS / P95 20.477 ms`**（`70.2 m`，原始数组归档）。[修前穿窗](g29_l2_evidence/before_3d269acb_wall_clip.jpg) · [修后零穿墙](g29_l2_evidence/l2_04_wall_collision.jpg) · [潮线实停](g29_l2_evidence/l2_03_waterline_blocked.jpg) · [982 帧原始性能](g29_l2_evidence/l2_short_perf_raw.json.gz)
- **口径补正与未测边界**：更正原 `commute_report.json` 实为 13 个布尔项（`12 true / 1 false`，总 `pass=false`），前轮镇区停车档为直接 `save_session_state()` 生成（恢复为原生 `F9`），前轮回退为候选关闭隔离（关闭后再保存会丢弃 `coastalBicycle`，不宣称任意旧版双向无损）；负责人人工骑行舒适度、动态音画、雨夜骑行、户外动态 NPC、Windows 与原生分辨率保持 `NOT_RUN`；不启动 G30/A04 或切换默认世界。[完整 G29 交接](TE-G29_RESUME.md)

---

# TE-G29 · BICYCLE TRANSIT — 自行车与家镇自然通勤一期开发交接（PF2.0 / 暂定 L2）

**`DEV_GATE: PASS` · `QA_LEVEL: L2`（暂定风险级别，未提前启动独立 QA）· `QA_STATUS: DEFERRED_TO_EXTERNAL_REVIEW` · `ENGINEERING_GATE: READY_FOR_REVIEW` · `PRODUCT_GATE: HOLD` · `PRODUCTION_GATE: HOLD` · 等待 ChatGPT 精简外审与负责人裁决（禁止自动启动独立 QA、A04、G30 或切换默认世界）**

分支 `te-g29/bicycle-transit`，工作树 `HS09-TE-G20`（从负责人批准技术 PARTIAL 收口的 A03 最终本地 HEAD `1b7d1eb06a548f2e8d71aadb51f2aaace9a6aa9f` / 生产源码 `55fcbc4a255b88f503def2c3a3e0d8f5f2e708fe` / 公开快照 `528c01733da24d071859da96969eb5575d6cde50` 接管；先行完成独立前置检查点 `c4a852779a4c9429d65e5282fdb6d5f6379e7160` 补正 A03 `coastal_ocean.gdshader` 晴日泡沫色/上限 OFF 门控及证据口径）。本轮锁定实际被测 G29 生产源码 **`3d269acb4b1942dc834d33a092193f856b7062bc`**（`SRC_DIFF_LINES=0`），最终本地 HEAD 见本次唯一许可过滤开发快照提交说明。

- **原创 CC0-1.0 海岸通勤自行车与自然骑行体验（`--g29-bicycle-transit`，严格串联 `--sea-art-a03`）**：历史资产核查确认 `bluetime` / `tidehaven` / `godot/assets` 均无自行车模型；通过 Blender 5.3.0 确定性脚本 `tools/blender/build_g29_bicycle_asset.py` 生成原创 CC0-1.0 26 英寸海岸巡航车 `godot/assets/town/coastal_bicycle_g29_cc0.glb`（`115.7 KiB`，海雾青钢架/编织藤篮/橡木货架/棕皮鞍座/电镀把与黄铜铃，6 个运行时可动节点）。单状态源 `CoastalBicycle`（`id = "cottage_coastal_bicycle"`）默认停放小屋前院平坦路肩 `(-3.20, 4.25)`，`E` 上下车、`WASD`/方向键加减速转向、`Shift` 轻快（`5.35 m/s`，巡航 `4.55 m/s`）、`Space` 刹车、`B` 黄铜车铃、`F` 手电、`C` 骑行防误坐，**零自动镜头晃动、零强行头部滚转**且保持自由鼠标环视，实时驱动车轮/前叉把/曲柄/脚撑与程序 CC0 车铃/滚轮声；实心碰撞墙岩门板/NPC/小艇（`BIKE_LAYER=64`, `mask=1|32`），禁入水域与室内，暂停/失焦立即释放控制，7 候选位全胶囊安全下车，远距流式卸挂零重复，可选存档 `worldStates["town"]["coastalBicycle"]` 向后兼容旧档并支持骑行中存档安全站立。完整保护小屋、223 m 通勤路、14 条冻结镇区道路、店铺接驳、泊位、小艇与海洋成果，零生存压力或复杂车辆经济。[01 小屋院侧停放](g29_dev_evidence/01-cottage-yard-parked.jpg) · [02 第一人称车把藤篮](g29_dev_evidence/02-mounted-cottage-drive.jpg) · [03 风铃坡骑行望镇](g29_dev_evidence/03-windchime-slope-riding.jpg) · [04 盐风街便民铺停车](g29_dev_evidence/04-saltwind-street-parked.jpg) · [05 返抵小屋海湾坡顶](g29_dev_evidence/05-returned-home-parked.jpg) · [10 s 真实 Master 音轨骑行短片](g29_dev_evidence/g29-riding-demo.mp4)
- **最小开发自测、真实短性能与严格 PF2.0 止损披露**：M4 AC `lowpowermode=0` 1080p Medium FSR2 0.77、`benchmark_override=false`，复用成熟 `tools/godot/g22/route.gd` 原生输入基座（区分 `NATIVE_INPUT_SCRIPTED_DRIVER`、`POSITION_FIXTURE` 及 `MANUAL_PLAYTEST: NOT_RUN`）：(1) **往返通勤 + 15 s 短性能**（`commute-and-perf`）：原生键鼠走通出门→上车→完整去程 **`220.4 m`** 抵盐风街 `tide_court`（最高 `5.47 m/s`）→安全下车→存镇区档→步行进镇回**同一辆车**→上车返程实骑 **`205.4 m`**（总实骑 **`425.8 m`**），13/14 通过；风铃坡原生骑行短观察 **`16.83 s / 1,003 帧 / 59.58 FPS / P95 20.381 ms`**（原始数组归档 [perf_riding_raw.json.gz](g29_dev_evidence/perf_riding_raw.json.gz)）；返程最后小屋转弯路点因脚本转向超调未落回 `3.5 m` 院侧半径（`returnCommuteHome: false`），**严格执行 PF2.0 连续 2 次失败止损未跑第 3 次**，原证完整保留；(2) **安全边界与流式**（`safety-and-saves`）：7/7 PASS（暂停释放、禁入室内、禁入水域、骑行中存档安全站立分离 `0.98 m`、位置夹具流式 `mounts=2/releases=1` 零重复）；(3) **跨进程 `F9` 恢复 ×3**（3/3 PASS：镇区停车精确恢复、骑行档安全站立、无字段旧档默认停回小屋）与 **回退隔离 ×2**（2/2 PASS：A03 回退与默认 G18 均 `bicycleNull=true`、零存档污染）。[完整 G29 交接与试玩命令](TE-G29_RESUME.md)
- **未测项与边界**：人工实机键鼠试玩、主观骑行手感与音画、雨夜骑行、动态居民碰撞/全阻挡下车边角、Windows 与原生分辨率保持 `NOT_RUN`；不提前启动独立 QA、A04、G30 或切换默认世界，长期未完成路线全部保留。

---

# SEA-ART-A03 · 海洋动态品质、空间海岸音频与沉船/船只视觉生产交接（PF2.0 / L1）

**`DEV_GATE: PASS` · `QA_LEVEL: L1` · `QA_STATUS: PARTIAL_CLOSURE_APPROVED` · `ENGINEERING_GATE: READY_TO_ADVANCE` · `PRODUCT_GATE: HOLD` · `PRODUCTION_GATE: HOLD` · 负责人已批准 A03 技术 PARTIAL 收口（已于 G29 前置检查点补正 `coastal_ocean.gdshader` 晴日泡沫色/上限 OFF 门控及证据口径，不启动 A03-R01 或追加 QA）**

分支 `sea-art/a03-marine-motion-and-wreck`，工作树 `HS09-TE-G20`（从负责人批准技术 PARTIAL 收口的 A02 最终本地 HEAD `723c07f65937a9a55671459b92542c5568c46a55` / 实际生产源码 `940cf9af8cc03dcd7babfbba0afddb4d829bfeb6` / 最终公开快照 `4a997cac623aa444105bddd4f334a744e6c7a73a` 接管）。本轮锁定实际被测生产源码 **`55fcbc4a255b88f503def2c3a3e0d8f5f2e708fe`**（`SRC_DIFF_LINES=0`），最终本地 HEAD 见本次唯一许可过滤开发快照提交说明。

- **Slice A · 近岸动态浪花、水下 Snell 光学修正与海岸空间混音（`--sea-art-a03`，叠加 `--sea-art-a02`）**：`coastal_ocean.gdshader`（`a03_surf_weight = 0.0` 默认，严格围栏于 `g24_cove_bounds`）实装蜂窝镂空气泡网、非对称波舌推进与慢回流消散、动态绑定 10 处真实交水岸岩的脉冲白沫环 + 单次绘制 `MultiMesh` 海雾喷溅（28 簇 `A03CoveRockSpray`），以及水下非 Snell 窗全反射不透明度修正（彻底消除水下仰视帆船穿帮）；`audio_environment.gd` + `coast_life.gd`（默认 `sea_art_a03_enabled = false`）在近岸自动退让 `OceanSurf3D` 消除双层海浪糊叠，形成晴天舒缓（`coastSwell -7.7 dB` vs `oceanSurf -13.5 dB`）、雨夜室外呼啸（`-3.2 / -8.2 / -9.7 dB`）、雨夜闭门室内温暖（**`533 Hz / -14.5 dB` 室外低通 + 炉火 `-6.6 dB` + 雨窗 `-8.2 dB`**）与水下低通（`468 Hz / -23.0 dB`）鲜明层次，并润色海鸥滑翔转弯。
- **Slice B · 沉船曲面木构、26 m 深水光学藤壶、小艇水线与水肺润色**：Blender 5.3.0 原创 CC0-1.0 `wreck_assets_a03_cc0.glb`（`119.3 KiB`）为 Point Reyes 东尾破口残舱替换 12 根曲面橡木肋骨、11 块风暴锯齿断板、3 根弧拱顶梁、2 处舱底泥沙坡与精雕舵轮（100% 保留原扫描外壳、碰撞体、`>=2.50 m` 净空与双破口），`wreck_barnacle_prop_a03.gdshader` 将全部 `WreckAcornBarnacles` 与 48 处道具纳入共享 `reef_optics` 消除发白藤壶点；`boat_hull_a03.gdshader`（双面 `cull_disabled`）+ `DinghyBowStemTrim` + `coastal_ocean.gdshader` 局部船体接触波沫改善小艇湿润水线与船首细缝（零改 `dry_hull` 挖空/碰撞/舵控/32 货仓）；`dive_mask_rim_g27`/`reef_bubble_g27` 轻度收窄面镜边（>95% 中心视野）并柔化气泡高光。[01 晴天浪花](screenshots/sea-art-a03/ab_01_cove_surf_day.jpg) · [02 岸岩白沫](screenshots/sea-art-a03/ab_02_cove_rocks_surf_closeup.jpg) · [03 雨夜浪花](screenshots/sea-art-a03/ab_03_cove_rain_night_outdoor.jpg) · [04 雨夜暖屋](screenshots/sea-art-a03/ab_04_cottage_rain_night_indoor.jpg) · [05 沉船曲面残舱](screenshots/sea-art-a03/ab_05_wreck_aft_hold.jpg) · [06 小艇水线](screenshots/sea-art-a03/ab_06_boat_waterline_berth.jpg) · [07 水下光学与面镜](screenshots/sea-art-a03/ab_07_scuba_bubbles_mask.jpg) · [15 s 晴→雨夜室内外真音轨短片](evidence/sea-art-a03/a03_coast_surf_day_to_rain_night_audio.mp4) · [13 s 小艇+沉船真音轨短片](evidence/sea-art-a03/a03_wreck_and_boat_dynamic_audio.mp4)
- **L1 最小原生自测、短性能观察与口径补正**：M4 AC `lowpowermode=0` 1080p Medium FSR2 0.77、`benchmark_override = false`（非正式 30 s QA）：两段性能（私湾 `13.0 s / 780 帧 / 60.0 FPS / P95 19.56 ms`、沉船 `12.0 s / 720 帧 / 60.0 FPS / P95 19.06 ms`）已补正口径为**位置/状态夹具后直接设 `CharacterBody3D.velocity` + `move_and_slide()` 的脚本物理路线（非原生键鼠）**，原始 780/720 样本 P95 继承为短观察；小艇泊位检查为挂载/`dry_hull`/容量合约（未测驾驶与货仓事务）；水下 TIR 与基础音频混音已如实标明为候选内跨区域改动（仅近湾 duck 与浪花局部）；记录 A03 曾反复重启测试驱动违反止损纪律。4 态空间音频对照、沉船双破口通行、A02 回退（前置已补正晴日泡沫色/上限 OFF 门控）、默认 G18 隔离与零存档污染全通。[L1 原始逐帧证据包](evidence/sea-art-a03/a03_l1_native_verify_raw.json.gz) · [完整 A03 交接与试玩命令](SEA-ART-A03_RESUME.md)
- **口径与边界**：A/B 图为 1280×720 真实 `player.camera` 固定位姿夹具，2 段 MP4 为脚本轨 `player.camera` + Godot `AudioEffectRecord` 真实 `Master` 混音录屏（非人工键鼠试玩）；3D 实体水肺装备仍 `MISSING`；负责人主观音画、正式 3×30 s QA、Windows 与原生分辨率保持 `NOT_RUN`；不自动启动独立 QA、G29 或切换默认世界。

---

# SEA-ART-A02 · 道路作用域有限 L2 定向收口交接（PF2.0 / L2）

**`QA_LEVEL: L2` · `QA_STATUS: PARTIAL_PASS` · `ENGINEERING_GATE: READY_TO_ADVANCE（建议）` · `PRODUCT_GATE: HOLD` · `PRODUCTION_GATE: HOLD` · 等待 ChatGPT 外审与负责人裁决（未启动 A03）**

分支 `sea-art/a02-environment-geometry`，工作树 `HS09-TE-G20`（从 A02 开发本地 HEAD `516411d3d7a6760cb57581ae3616fbe4d3ec7eab` / 原开发源码 `4aa8c4aceb900f55151c2ee8b7c5ad06e5917935` / 原公开快照 `adf8f247f41503161fc3fe9c77f64b38ec17d653` 接管）。经一次有界作用域收敛修复后，最终实际被测生产源码 **`940cf9af8cc03dcd7babfbba0afddb4d829bfeb6`**（仅改 `godot/scripts/coastal_town.gd` `+19/-10` 行），最终本地 HEAD 见本次唯一许可过滤 L2 QA 快照提交说明。

- **道路与材质作用域精准收敛至 `coast_walk`（PASS）**：在 `coastal_town.gd` 引入明确白名单 `A02_COAST_ROAD_IDS := ["coast_walk"]` 与局部参数 `a02_coast_profile`，将 Catmull-Rom 样条、6 阶路肩与独立副本材质 `a02_coast_track` / `a02_coast_verge_track`（`a02_art_weight = 1.0`）严格限定于私人海岸 `coast_walk`；共享 `track` / `verge_track` 保持 `a02_art_weight = 0.0`。实测结构对比证实全图 15 条道路中 **14/15 远端镇区道路与店铺入口**及 `NorthHeadlandUpland` 顶面/路肩面数、AABB、碰撞、导航与材质参数 **100% 一致于冻结 A01**；`coast_walk` 几何语义不变，按规范继承既有近岸步行（`44.76 m / 12/12`、`59.0 FPS / P95 22.16 ms`）与浅礁（`60.0 FPS / P95 19.00 ms`）短观察证据。[作用域审计 JSON](evidence/sea-art-a02-l2/l2_road_scope_diff.json) · [修复补丁](evidence/sea-art-a02-l2/l2_road_scope_fix.patch)
- **复用历史 G23-R01-S3 驱动验证代表性镇区入口（PASS）**：复用 `tools/godot/g23/r01/access_development.gd`（F9 位置夹具进入各区域，全部计分通行与交互采用原生 Godot 键鼠输入）在完整 `--sea-art-a01 --sea-art-a02` 栈下 22/22 路点全通：北坊杂货铺原卡点 `(-26.64688, -213.8344)` 双向（误差 `3.2 / 3.9 mm`）与偏轴 `±0.29 m` 双向通过并打开商店面板；咖啡馆门廊接驳与停留态（`cafe_crossed_with_dwell=true`）通过；潮讯站入口双向（`tide_hall_both_directions=true`）通过。[入口实测 JSON](evidence/sea-art-a02-l2/l2_s3_town_entrances.json) · [杂货铺](screenshots/sea-art-a02-l2/01-grocery-north-court.jpg) · [咖啡馆](screenshots/sea-art-a02-l2/02-cafe-porch.jpg) · [潮讯站](screenshots/sea-art-a02-l2/03-tide-hall-unchanged-apron.jpg)
- **外审口径补正与边界**：已按第 2 节如实收口 `SEA-ART-A01-BERM-MESH`（仅代表视角硬折关闭，地貌自然度待签收）、`SEA-ART-A01-ROCK-COLLIDER`（按 13/13 配置 + 代表岩石撞击与主路通过关闭，不宣称逐岩实测）、79/99 射线贴坡、L1 无逐帧序列、定位夹具+原生 `E` 采集、回退为合约校验、珊瑚程序沟纹/海草软质感/水下望帆船/雨夜单图边界，以及负责人主观音画/Windows/原生分辨率 `NOT_RUN`；禁止自动启动 A03。[完整 L2 交接](SEA-ART-A02_RESUME.md)

---

# SEA-ART-A02 · 场景实体、自然岸线与生态资产品质生产交接（PF2.0 / L1）

**`DEV_GATE: PASS` · `QA_LEVEL: L1`（已透明报备 `coastal_town.gd` / `coastal_track.gdshader` / `reef_foliage.gdshader` 门控改动供外审裁决，不自动启动 QA）· `QA_STATUS: DEFERRED_TO_EXTERNAL_REVIEW` · `ENGINEERING_GATE: READY_FOR_REVIEW` · `PRODUCT_GATE: HOLD` · `PRODUCTION_GATE: HOLD` · 等待 ChatGPT 精简外审与负责人签收（未启动独立 QA 或 A03）**

分支 `sea-art/a02-environment-geometry`，工作树 `HS09-TE-G20`（从负责人批准技术 PARTIAL 收口的 A01 有限 L2 最终本地 HEAD `b014bcfd9a3a369b0070699fcbd81a7cae9ba8aa` / 实际生产源码 `355206f4503b6fcb62944eb3b6cf9569ef4bd1be` / 最终公开快照 `6397f304fde35f6abb42b5ca3d412b8ea453ae56` 接管）。本轮实际被测生产源码 **`4aa8c4aceb900f55151c2ee8b7c5ad06e5917935`**，最终本地 HEAD 见本次唯一许可过滤开发快照提交说明。

- **A02-1 私人海湾地形、植被与岸岩物理碰撞（`--sea-art-a02`，叠加 `--sea-art-a01`）**：定位并根治 A01 门廊/海窗中多边形梯形路基源自 `coastal_town.gd` 粗段路带与单段斜面 `GradedVerge`（而非冻结小屋主模型），在 `--sea-art-a02` 下实施 Catmull-Rom 路带平滑 + 6 阶零斜率路肩五次曲线起伏土坡与同步碰撞，叠加 Blender 5.3.0 原创 CC0-1.0 资产包 `coast_assets_a02_cc0.glb`（`149.2 KiB`：沙滩草、羊茅、木质迷迭香、海滨石竹、层理灰岩露头、潮间鹅卵石、漂流木），`79/99` 植被经 `collision_mask = 2` 射线贴合 `GradedVerge` 坡面并消除踏步石旁薰衣草蓝底；全部 13 处大体积岸岩挂接简化 `StaticBody3D` 碰撞体，关闭 `SEA-ART-A01-ROCK-COLLIDER` 且保留道路/泊位/12 赶海点畅通。[私人海岸 A/B 对照](screenshots/sea-art-a02/a02_ab_private_coast.jpg) · [门口望海](screenshots/sea-art-a02/a02_after_01_cottage_doorway.jpg) · [海湾岸线](screenshots/sea-art-a02/a02_after_04_cove_shoreline.jpg)
- **A02-2 浅礁海草草甸、无缝脑珊瑚与自然礁岩群落**：Blender 5.3.0 原创 CC0-1.0 `reef_assets_a02_cc0.glb`（`145.0 KiB`）提供 3 档 V 截面带根鞘海草簇（206 簇有机聚散草甸，保留中央采摘通道与花园鳗）、真实海带飘带（替换历史芭蕉/玉米秆海带，重贴 40 处历史生态与 16 个流式分块）、雕塑脑珊瑚半球 + 无缝 3D 迷宫着色器 `reef_brain_coral_a02.gdshader`（升级 35 株，彻底消除 `massive-color.webp` 拼贴缝），以及 10 处层状盘珊瑚、10 处层理海蚀微岩架与 46 处岩脚碎石扇，保留雨夜小屋与 26 m 深水沉船光学隔离。[浅礁 A/B 对照](screenshots/sea-art-a02/a02_ab_shallow_reef.jpg) · [海草草甸](screenshots/sea-art-a02/a02_after_05_reef_seagrass_meadow.jpg) · [北礁台脑珊瑚](screenshots/sea-art-a02/a02_after_06_reef_coral_colony.jpg) · [雨夜小屋保护](screenshots/sea-art-a02/a02_after_07_rain_night_protect.jpg)
- **L1 最小原生自测、真实连续短观察与回退隔离全通**：M4 AC `lowpowermode=0` 1080p Medium FSR2 0.77、`benchmark_override = false` 真实 `KEY_W`/`KEY_E`（非正式 30 s QA）：近岸 `coast_walk` → `east_wharf` 泊位 `12/12` 路点（`15.53 s / 44.76 m`）**`59.0 FPS / P95 22.16 ms`**；原生撞击 `south_cove_main` 实证 `slideHitA02Rock = true` / `rayHitA02Rock = true` 零穿体；浅礁连续潜游 `13.00 s`（`13.22 m`）**`60.0 FPS / P95 19.00 ms`**；同源码独立 `foraging_only` 原生 `KEY_E` 实采 `reef_canyon_conch_01`（`0→1`）；存档零 `a02` 字段；`a01_only` / `g28_only` / `default_g18` 三档隔离回退全通（`trackA02Weight = 0.0`、`a02NodeNull = true`）。[L1 证据包](evidence/sea-art-a02/a02_l1_dev_verify.json.gz) · [完整 A02 交接与试玩命令](SEA-ART-A02_RESUME.md)
- **未测项与边界**：A/B 图显式标注 1280×720 真实 `player.camera` 固定位姿夹具；负责人主观音画、正式 3×30 s QA、Windows 与原生分辨率保持 `NOT_RUN`；不自动启动独立 QA、A03、G29 或切换默认世界。

---

# SEA-ART-A01 · 有限 L2 定向独立确认交接（PF2.0 / L2）

**`QA_LEVEL: L2` · `QA_STATUS: PARTIAL_PASS` · `ENGINEERING_GATE: READY_TO_ADVANCE（建议）` · `PRODUCT_GATE: HOLD` · `PRODUCTION_GATE: HOLD` · 等待 ChatGPT 最终外审与负责人裁决（未启动 A02）**

分支 `sea-art/a01-visual-quality`，工作树 `HS09-TE-G20`（从 A01 开发最终本地 HEAD `ce60eb48a2c513786328fd1c6731b7fbac506372` / 原生产源码 `d1d88ef7` / 公开快照 `ea375913` 接管）。经 L2 实测发现 26 m 深水与夜/阴天水下雾/环境光泄漏后执行一次有界局部修复，最终被测生产源码 **`355206f4503b6fcb62944eb3b6cf9569ef4bd1be`**（仅改 `reef_water.gd`、`coast_surface.gdshader`、`reef_substrate.gdshader`），最终本地 HEAD 见本次唯一许可过滤 QA 快照提交说明。

- **旧版隔离与雨夜保护（PASS）**：关闭 `--sea-art-a01` 在近岸 `02_shore`、浅礁 `03_reef` 与雨夜小屋参数与实拍均吻合冻结 G28 基线；开启 A01 切回雨夜保持暖灯/雨窗/夜海反差且相关权重 `0.0`（如实注明已挂几何不撤，不宣称全图逐像素零变化）。[旧版隔离对照](screenshots/sea-art-a01-l2/01_legacy_isolation_off_vs_frozen_g28.jpg) · [雨夜保护对照](screenshots/sea-art-a01-l2/03_rain_night_cottage_off_vs_on_fixed.jpg)
- **26 m 深水沉船光学有界修复（PASS）**：修复前实测 `y=-25.4 m` 处 A01 泄漏至深水与夜/阴天（`uwAmbientSource` 变 `COLOR`、`uwFogDensity` 晴/阴/夜分别升至 `0.0533/0.0593/0.0703`）。修复 `355206f4` 为水下环境光、雾与海底着色补齐 `1 - smoothstep(11, 22, depth)` 与仅晴天门控后，26 m 晴/阴/夜雾密度（`0.0435/0.0575/0.0685`）及环境参数 100% 回归旧 G28 契约，手电照明层次恢复（晴天 `SKY` 反射保留候选晴空色温）。[26m 沉船三列对照](screenshots/sea-art-a01-l2/02_deep_wreck_26m_off_vs_on_fixed.jpg) · [修复前后 JSON](evidence/sea-art-a01-l2/)
- **近岸到私用泊位真实原生短通行 & 修复后浅礁真实连续短游（PASS，附 P2 登记）**：`benchmark_override=false` 原生 `KEY_W` 走完既有 `coast_walk` → `east_wharf` 16 路点（`49.88 m`，`1044/1044` 着地，距艇 `1.98 m`，距新增岸岩最小净距 `1.20 m`，`0` 穿模/路障）；另偏离步道沿北湾潮线检出 19 处纯视觉岸岩无碰撞（`A01CoastBoulderClusters_13` 可穿透 `0.50 m`），登记 P2 `SEA-ART-A01-ROCK-COLLIDER` 交 A02-1。修复后 1080p Medium FSR2 0.77 原生 `KEY_W` 连续浅礁实游 12.01 s（`37.08 m` / `693` 帧）录得 **`57.68 FPS / P95 21.282 ms`**（短观察，非正式 30 s QA）。[短游摘要](evidence/sea-art-a01-l2/l2_swim_short_summary.json)
- **证据口径补正与边界**：已按第 2 节更正 A01 原 1280×720 夹具图、原 `benchmark_override` 夹具短观察、原 `berthReachable` 与夹具+真实 `E` 采集口径；保留硬折坡坎/稀疏植被/海草/脑珊瑚拼贴未关闭状态及负责人音画/Windows/原生分辨率 `NOT_RUN`；不启动 A02。[完整 L2 交接](SEA-ART-A01_RESUME.md)

---

# SEA-ART-A01 · 海岸与浅礁视觉品质样板开发交接（PF2.0 / L1）

**`DEV_GATE: PASS` · `QA_LEVEL: L1`（共享着色器变更已如实披露供外审决定是否升 L2，不自动启动 QA）· `QA_STATUS: DEFERRED_TO_EXTERNAL_REVIEW` · `ENGINEERING_GATE: READY_FOR_REVIEW` · `PRODUCT_GATE: HOLD` · `PRODUCTION_GATE: HOLD` · 等待 ChatGPT 外审与负责人签收**

分支 `sea-art/a01-visual-quality`，工作树 `HS09-TE-G20`（从负责人批准技术 PARTIAL 收口的 `SEA-01` 冻结检查点 `c4cfc6be70ff2057501dc5c542a439369180f251` / 生产源码 `a2363b72` / 公开快照 `18400ae0` 接管；先行完成 SEA-01 口径补正纯文档检查点 `5fefe65396d433f2f37b5bf718a466e8298d4867`，未重跑 SEA-01 QA）。本轮实际生产源码提交 `d1d88ef76fdfa3faeda40d1f07e0881d09fba9d1`，最终本地 HEAD 见本次唯一许可过滤开发快照提交说明。

- **两处实机品质样板（`--sea-art-a01`，零新增外部二进制资产）**：(1) **私人小屋自然海岸**：晴天天空提亮为清澈蔚蓝与暖白流云，海水升级近岸清澈浅滩透底（`0.06..1.55 m` 透见鹅卵石与沙床）→ 祖母绿/宝石蓝渐变、浪峰次表面散射与细锐波光，湿沙镜面反光，复用本地 `g11a-coast-scans.glb`（19 处嵌套岸岩与鹅卵石）及 `outdoors_a8.glb`（高潮线以上 40 处海边草、低灌、雏菊与薰衣草），保留小屋/泊位/赶海无阻挡与雨夜温暖小屋零变动（`a01_art_weight=0.0`）；(2) **浅礁生态与水下纵深**：增强 `0..11 m` 浅水红光吸收与双频动态焦散网并平滑收敛回 26 m 深水暗度，程序生成 6 段光滑弯曲海草替换硬折片状海草（+17 处岩脚海草与 30 处钙质碎石），为 24 处鲱鱼接入 `reef_optics` 银蓝着色消除泛白鱼体，升级珊瑚钙质微浮雕、热带鱼湿润光泽、海龟腹面落地着色及软圆形水下浮游微粒。[海岸 A/B 对照](screenshots/sea-art-a01/ab_01_private_coast_before_after.jpg) · [浅礁 A/B 对照](screenshots/sea-art-a01/ab_02_shallow_reef_before_after.jpg) · [阳光海湾单张](screenshots/sea-art-a01/after_01_coast_cove_native.jpg) · [浅礁单张](screenshots/sea-art-a01/after_02_shallow_reef_native.jpg) · [雨夜小屋保护](screenshots/sea-art-a01/after_03_rain_night_cottage_protect_native.jpg)
- **L1 最小原生自测、短性能观察与回退隔离全通**：M4 Metal 1080p Medium FSR2 0.77（AC / `lowpowermode=0`）原生 `KEY_E` 实采 `reef_canyon_conch_01`（`0→1`）与私人泊位可达全通；三段 12 s 受影响短观察（明确非正式 30 s QA）：阳光海岸 **`59.59 FPS / P95 19.538 ms`**、浅礁全生态潜游 **`59.99 FPS / P95 18.261 ms`**、雨夜小屋保护 **`55.18 FPS / P95 20.136 ms`**（`oceanA01Weight=0.0`）；移除 `--sea-art-a01` 干净回退 G28（全权重 `0.000`），默认 G18 完全隔离，零存档污染。[开发验证报告](evidence/sea-art-a01/dev_verify_summary.json) · [G28 回退](evidence/sea-art-a01/fallback_g28.json) · [G18 隔离](evidence/sea-art-a01/isolation_g18.json)
- **风险披露与未测项**：本轮改动共享着色器均受默认 `0.0` 开关门控，按 PF2.0 如实向外部评审披露供决定是否升 L2 定向 QA；冻结 `cottage_a87_phase1.glb` 前景坡坎折棱登记 `SEA-ART-A01-BERM-MESH`；负责人主观音画、正式 3×30 s QA、Windows 与原生分辨率保持 `NOT_RUN`；不自动启动独立 QA、A02、G29 或切换默认世界。[完整 A01 交接与试玩命令](SEA-ART-A01_RESUME.md)

---

# SEA-01 · 海洋体验阶段集成验收交接（G25–G28 里程碑 L3 独立 QA）

**`QA_LEVEL: L3` · `QA_STATUS: PARTIAL_PASS` · `ENGINEERING_GATE: READY_TO_ADVANCE（建议）` · `PRODUCT_GATE: HOLD` · `PRODUCTION_GATE: HOLD` · 等待 ChatGPT 最终外审与负责人裁决**

分支 `qa/sea-01`，工作树 `HS09-TE-G20`（从 G28 最终本地 HEAD `1a89202499cd548977a703e7f5546cd7b7402366` / 公开快照 `5b1ba5bbf4c0e9c979479505f848a0a7f50d9999` 接管；归档与 G28 收口检查点 `c6200c0fcb63d931d2d21e0abeecc40c74040d8e`）。本次 L3 集成验收**零生产源码修改**，实际受测生产源码保持 `a2363b72a8983e95b9ca6d763bfda80725325e67`，最终本地 HEAD 见本次唯一许可过滤 SEA-01 QA 公开快照提交说明。

- **SEA-01-A 真实海洋大闭环 + 杂货铺兑换（PASS）**：单进程从原生小屋出生点起走通出门下潜 → 浅礁冠螺实采（`0→1`）→ 返泊登艇 `east_wharf_dinghy`（`hullInstanceId 337071051255`）→ 驾船 `95.9 m` 跨区抵沉木湾 → 下潜发现旧船 → 东尾入舱/航海箱线索/`J` 手记/`N` 水肺呼吸脉冲切回自由潜/右舷破口游出 → 实采既有扇贝（`0→1`）→ 上浮回**同一艘艇**（同实例 ID、漂移 `0.08 m`）→ 返泊离船 → 原生 `F5` 保存；另经独立短切片（使用该真实 `F5` 存档）在北坊杂货铺原生 UI 完成 `"兑换 (2值)"`（贝壳值 `3→1`，获陶杯碟 `1`，保留扇贝 `1`）。[浅礁共存](screenshots/sea-01/01-sea01-shallow-reef-coexistence.jpg) · [驾船抵沉木湾](screenshots/sea-01/02-sea01-boat-wreck-bay.jpg) · [残舱水肺气泡](screenshots/sea-01/03-sea01-wreck-interior-scuba.jpg) · [上浮回同艇](screenshots/sea-01/04-sea01-return-same-boat.jpg) · [杂货铺原生兑换](screenshots/sea-01/05-sea01-grocery-trade-ui.jpg)
- **SEA-01-B 累计生态与感官（PARTIAL，非阻断）**：浅礁 G25（海龟/章鱼/海葵/花园鳗）与 G26（珊瑚/热带鱼/海胆/海星/海草/海带）同场共存、水肺切换/气泡脉冲/水面清理与沉船双通道/舱外不误触均通过；`octopus_east_alcove` 在 14 s 零干预自然观察窗内走通 `resting→alert→retreating→sheltered→returning` 但尚未完成落回 `resting`（如实标 `PARTIAL`，留待 `SEA-ART`/后续行为调优）。[大闭环证据](evidence/sea-01/sea01-ocean-loop.json) · [杂货铺证据](evidence/sea-01/sea01-grocery-trade.json)
- **SEA-01-C 三段 30 s 独占正式性能（3/3 PASS）与有限资源稳定**：Apple M4 AC/`lowpowermode=0`/Godot `4.7.2.stable`/Forward+ Metal/G12-A/Medium/FSR2 0.77/1920×1080 单进程独占、完整 G12–G28 全栈：(1) **浅礁全生态+水肺气泡潜游**：**`58.57 FPS` / `P95 20.333 ms`**（`30.000 s` / `1,757` 帧，`96.4 m`，`4` 呼气，峰 `154` 泡）；(2) **晴天连续驾船跨区**：**`59.72 FPS` / `P95 19.124 ms`**（`30.004 s` / `1,792` 帧，`94.47 m`，分块释放 `51`）；(3) **雨夜带猫自购投影灯小屋**：**`51.79 FPS` / `P95 20.743 ms`**（`30.005 s` / `1,554` 帧，零关闭生态）。有限离返样本 `resourceCount` 恒定 `2020→2020`，流式释放 `119` 块回落至稳态 `255` 块，G25–G28 返家全挂起（附冷态基线与不外推长期泄漏声明）；历史 `ENG-12` 退出告警无恶化。[性能与生命周期数据](evidence/sea-01/)
- **SEA-01-D 跨进程 `F5/F9` 与回退边界（PASS）**：四独立 OS 进程验证原生 `F5/F9` 准确恢复冠螺/扇贝/沉船发现/原艇位姿、G28 线索按设计非持久、零 G25–G28 存档污染；`G28→G24` 干净可读；默认 `G18` 完全隔离并如实拒载 `INCOMPATIBLE_TOWN_LAYOUT`。[存档与回退证据](evidence/sea-01/sea01-save-fallback.json)
- **未测项与边界**：负责人实机主观音画与听感、Windows、Native 100%、长期压测及 `SEA-ART` 美术打磨均如实保留 `NOT_RUN` / `OPEN`；不自动启动 `SEA-ART` 或 G29。[完整 SEA-01 交接](SEA-01_RESUME.md)

---

# TE-G28-WRECK-INTERIOR-PRODUCTION · 沉船内部探索一期开发交接（PF2.0 / L1）

**`DEV_GATE: PASS` · `QA_LEVEL: L1` · `QA_STATUS: DEFERRED_TO_MILESTONE` · `ENGINEERING_GATE: READY_FOR_REVIEW` · `PRODUCT_GATE: HOLD` · `PRODUCTION_GATE: HOLD` · 等待 ChatGPT 精简外审**

分支 `te-g28/wreck-interior`，工作树 `HS09-TE-G20`（基于负责人批准技术 PARTIAL 收口的 G27 最终本地 HEAD `fc28885854a1c72c43a56b6edd7e0a77b923b855` / 生产源码 `5e2171c93ccd04126398f04df9ed1e702c28edfb` / 公开快照 `7fd9086c5f958d70a3a8e82136edf55beded9e73`；G28 归档与 G27 治理补正纯文档检查点 `fd9e1cf968892e10654809ec11296c5a15e67644`）。最终被测生产源码 `a2363b72a8983e95b9ca6d763bfda80725325e67`，最终本地 HEAD 见本次唯一许可过滤开发快照提交说明。

- **实测测绘与 Reuse First 残舱生产（`--g28-wreck-interior`）**：实测现行 G20 连续世界 `HistoricalPointReyesWreck`（AABB `X=[57.53..70.34], Z=[58.29..61.88]`，与 `CoastWorldStream` 海床及三处采集点高程误差 `0.00 m`），确认前中段内部净高不足 `1.66 m` 胶囊而东尾（`X=65.35..70.34`）天然大破口敞开。100% 保留既有船壳网格/碰撞/发现 ID 与三处资源，在真实船尾破口内构筑半敞开可游木构残舱（垂向净高 `>= 2.50 m`，东尾主破口 + 右舷 `2.4 m` 宽破口 + 露天顶口多向可逆通行），复用 Poly Haven CC0 木纹与 `reef_optics.gdshaderinc`、移植 `bluetime@72c124f6` `hullBarnacles`（137 枚单绘制池）、复用本地合法 CC0 `coastal_forage_props.glb` 与海胆/海星/6 条栖息鲱鱼，并接入非持久 `J` 手记线索，零新增存档字段、零氧气/恐怖压力。[接近外壳与破口](screenshots/te-g28/01-wreck-approach-exterior.jpg) · [东尾游入残舱](screenshots/te-g28/02-breach-entry-ribs.jpg) · [航海箱观察与线索](screenshots/te-g28/03-interior-observation-clue.jpg) · [舱内水肺气泡](screenshots/te-g28/04-interior-scuba-bubbles.jpg) · [右舷破口可逆退出](screenshots/te-g28/05-exit-breach-open-water.jpg)
- **L1 最小原生自测、真实玩家相机与回退隔离全通**：M4 Metal 1080p Medium FSR2 0.77（披露沉船湾海面起点夹具 `(74.8, -0.45, 58.2)`，此后全程未修改胶囊真实物理与原生键鼠），真实 `player.camera` 走通下潜发现 `coast_wreck_point_reyes` → 东尾破口游入 → 观察点触发非持久线索与 `J` 手记 → 舱内 `N` 键水肺气泡（峰值 `152`）并切回自由潜 → 右舷宽破口可逆游出 → 原生 `E` 实采既有 `reef_coast_s2_0_wreck_scallop`（`0→1`）→ 空格安全上浮；15.22 s（`913` 实绘帧）全栈沉船短观察 **`60.0 FPS / P95 18.42 ms`**（非正式 30 s QA）；9/9 胶囊净空路点与三项隔离回退（移除 `--g28-wreck-interior` 回退 G27、默认 G18 隔离、零存档污染）全通。[原生自测报告](evidence/te-g28/dev-verify-summary.json) · [短观察帧时](evidence/te-g28/dev-wreck-short-frames.json.gz)
- **G27 治理补正与未测项**：已顺带完成 G27 文档补正（`16.79 s / 953` 实绘帧、自由潜气泡消散/出水清理、实测 CLI 参数与 `mktemp` 槽、登记 G27 AV 欠账），未重开 G27；G25/G26/G27/G28 独立 QA 均延期至 `SEA-01` 里程碑，负责人主观音画/听感、完整长程通勤、Windows 与原生分辨率保持 `NOT_RUN`；禁止自动启动独立 QA 或 `SEA-01`。[完整接力与试玩命令](TE-G28_RESUME.md)

---

# TE-G27-DIVE-EXPERIENCE-PRODUCTION · 可选潜水体验与呼吸同步气泡一期开发交接（PF2.0 / L1）

**`DEV_GATE: PASS` · `QA_LEVEL: L1` · `QA_STATUS: DEFERRED_TO_MILESTONE` · `ENGINEERING_GATE: READY_FOR_REVIEW` · `PRODUCT_GATE: HOLD` · `PRODUCTION_GATE: HOLD` · 等待 ChatGPT 精简外审**

分支 `te-g27/dive-experience`，工作树 `HS09-TE-G20`（基于负责人批准 PARTIAL 收口的 G26 最终本地 HEAD `c490a1040e1158cf6480a575f646bec6f1e4a70e` / 公开快照 `2658237da54a43dd3196710286edcd1b20377131`；真实玩家相机永久规范检查点 `e74abfdac1c6298ada32bbf4a5746db7f6885096`）。最终被测生产源码 `5e2171c93ccd04126398f04df9ed1e702c28edfb`，最终本地 HEAD 见本次唯一许可过滤开发快照提交说明。

- **可选水肺体验与呼吸同步气泡（`--g27-dive-experience`）**：100% 复用本地 G21 `scuba_breath_01..04.mp3`（CC0-1.0）与 `N` / `--scuba-audio` 节奏，在 `audio_environment.gd` 增加只读 `scuba_breath_started` 信号（+3 行），零氧气倒计时、零生存惩罚、零存档契约改动。完整移植 `bluetime@72c124f6` 项目原创 `DiverBubbles`（固定 `420` 实例 `MultiMesh` 单绘制池 + `reef_bubble_g27.gdshader` Snell 全反射与扁球形摆动气泡）；缺失 3D 气瓶/面镜网格如实标 `MISSING`，提供轻量低遮挡可关闭第一人称面镜边（按无冲突 `Y` 键随时开关，>92% 中心视野无遮挡）。[自由潜基线](screenshots/te-g27/01-freedive-calm-reef.jpg) · [水肺气泡+面镜边](screenshots/te-g27/02-scuba-exhale-bubbles-mask.jpg) · [水肺气泡关面镜边](screenshots/te-g27/03-scuba-bubbles-mask-off.jpg) · [返岸清理](screenshots/te-g27/04-surfaced-return-shore.jpg) · [12 s 真实玩家相机动态短片](evidence/te-g27/dive-scuba-bubbles-dynamic.mp4)
- **L1 最小原生自测、真实玩家相机与回退隔离全通**：M4 Metal 1080p Medium FSR2 0.77 原生键鼠走通下海自由潜（0 气泡）→ 按 `N` 开启水肺并观察 2 轮完整呼吸脉冲（`152 → 0 → 137` 活跃气泡，非连续烟柱）→ 按 `Y` 关闭面镜边 → `Esc` 暂停冻结与恢复 → 按 `N` 切回自由潜并上浮返岸清零；15 s 满载浅礁+气泡短观察 **`56.8 FPS / P95 21.76 ms`**（非正式 30 s QA 门禁）；移除 `--g27-dive-experience` 干净回退 G26 与旧版 `N` 音频，零存档污染。[原生自测报告](evidence/te-g27/dev-verify-summary.json) · [短观察帧时](evidence/te-g27/dev-dive-short-frames.json.gz)
- **规范固化与未测项**：已将**真实玩家相机视觉证据规则**增量固化至 `AGENTS.md`；G25/G26/G27 独立 QA 均延期至 `SEA-01` 里程碑；动态 MP4 仅含实机画面，负责人主观音画/水肺听感、Windows 与原生分辨率仍 `NOT_RUN`；保留全部历史待办与路线，未启动 G28。[完整接力与试玩命令](TE-G27_RESUME.md)

---

# TE-G26-REEF-HABITAT-PRODUCTION · 浅礁生态栖息地与海底景观一期开发交接（PF2.0 / L1）

**`DEV_GATE: PASS` · `QA_LEVEL: L1` · `QA_STATUS: DEFERRED_TO_MILESTONE` · `ENGINEERING_GATE: READY_FOR_REVIEW` · `PRODUCT_GATE: HOLD` · `PRODUCTION_GATE: HOLD` · 等待 ChatGPT 精简外审**

分支 `te-g26/reef-habitat`，工作树 `HS09-TE-G20`（基于负责人批准收口的 G25 最终本地 HEAD `24372820c8d5ab52db785f756386d06987ed7da4` / 公开快照 `543190c34e1b3897954732232c91d9681dcbe557`）。最终被测生产源码 `85fc7d4cc9e116c650955c571fb98c7047443303`，最终本地 HEAD 见本次唯一许可过滤开发快照提交说明。

- **Reuse First 浅礁五分带栖息地（`--g26-reef-habitat`）**：0 字节复用本地 CC0-1.0 Smithsonian 鹿角/脑珊瑚（22 株射线贴岩）、边界过渡海草（14 处）、断崖海带（9 株）、`pacific-herring.glb` 礁缘诱饵鱼群（12 条）与 12 块阶梯礁岩；从冻结 `bluetime@72c124f6` 提取 4 类 CC0-1.0 资产并离线核验指纹——21 条蓝吊热带鱼（2 群 GPU 摆尾 + 轻柔避让潜水员）、6 条海葵共生小丑鱼、4 只沙床海星、8 只岩缝铅笔海胆；并在 G26 开关态启用海葵局部哑光有机质感改善（关闭即零改动）。[许可清单](../godot/assets/reef/g26_reef_habitat_licenses.json) · [入口全景](screenshots/te-g26/01-reef-entry-overview.jpg) · [北台珊瑚海葵](screenshots/te-g26/02-north-coral-anemone-clownfish.jpg) · [中央采摘与蓝吊](screenshots/te-g26/03-central-lagoon-foraging-tangs.jpg) · [礁缘断崖深渊](screenshots/te-g26/04-reef-dropoff-overlook.jpg) · [南北层次](screenshots/te-g26/05-reef-sanctuary-layers.jpg)
- **L1 最小原生自测、真实第一人称画面与回退隔离全通**：M4 Metal 1080p Medium FSR2 0.77 原生键鼠从小屋走出→沙滩下潜→连续游历 5 个浅礁分带→原生 `E` 键实采既有 `reef_canyon_conch_01`（`0→1`）→游回上岸全通；5 张实拍均使用挂接 `underwater_env` 的真实 `player.camera`（澄清了 G25 临时相机缺雾导致远景发白的根因）；15 s 浅礁满载短观察 **`56.7 FPS / P95 21.43 ms`**（非正式 30 s QA 门禁）；室内/离水/盐风街远距自动挂起，移除 `--g26-reef-habitat` 干净回退 G25 与 G18，零存档污染。[原生自测报告](evidence/te-g26/dev-verify-summary.json) · [短观察帧时](evidence/te-g26/dev-reef-habitat-short-frames.json.gz)
- **未测与继承**：按 PF2.0 `L1` 不默认启动独立 QA（与 G25 章鱼回栖复核一并延期至 `SEA-01` 里程碑）；继承 G25/G24/G23-R01/G22 既有有效证据；负责人主观音画、Windows 及原生分辨率仍 `NOT_RUN`；保留全部历史待办与未完成路线，未启动 G27。[完整接力与试玩命令](TE-G26_RESUME.md)

---

# TE-G25-SEA-LIFE-PRODUCTION · 海洋生命与水下自然观察一期开发交接（PF2.0 / L1）

**`DEV_GATE: PASS` · `QA_LEVEL: L1` · `QA_STATUS: DEFERRED_TO_MILESTONE` · `ENGINEERING_GATE: READY_FOR_REVIEW` · `PRODUCT_GATE: HOLD` · `PRODUCTION_GATE: HOLD` · 等待 ChatGPT 精简外审**

分支 `te-g25/sea-life-production`，工作树 `HS09-TE-G20`（基于冻结 G24 最终本地检查点 `8443e8c87bdccc2d0b501f49b915422c2e9e477b` / 公开快照 `d6bbbb3c623d2f6dce95182b695fd1dbf8794952`；PF2.0 纯文档检查点 `3547ace7917582c4f11de439a0f12a0cbdc43572`）。最终被测生产源码 `cf67c96282bbc1a12e3ed7907d1a928015a133d4`，最终本地 HEAD 见本次唯一许可过滤开发快照提交说明。

- **4 类历史 CC0/原创海洋生命实装（`--g25-sea-life`）**：全部从冻结 `bluetime@72c124f6` 复核并离线提取，复用既有 `reef_optics.gdshaderinc` 透射/焦散与 `CoastWorldStream` 床高/礁岩轮廓，零改写全局海床与存档结构。(1) **2 只海龟**（Grab3D CC0-1.0，GPU 4 鳍完整划水滑行周期 + 床面/水面净空 + 近身轻柔避让）；(2) **2 只普通章鱼**（Innerscene CC0-1.0，`resting→alert→retreating→sheltered→returning` 五态 + 物理探针绕岩寻庇 + 原版 `chromatophores` 伪装变色 + 8 腕呼吸尾流）；(3) **14 株泡尖海葵**（项目原创程序双配色 89 触手，14/14 射线贴岩法线对齐 + Near/Far LOD + GPU 水流摆动）；(4) **3 处斑点花园鳗群落 / 28 只**（项目原创程序鳗体与沙洞口 + CC0 斑点纹理 + 潜水员接近缩洞、远离渐进探出）。[许可与指纹](../godot/assets/reef/g25_sea_life_licenses.json) · [海龟图](screenshots/te-g25/04-sea-turtle-glide.jpg) · [章鱼图](screenshots/te-g25/03-common-octopus-reef.jpg) · [海葵图](screenshots/te-g25/02-sea-anemones-reef.jpg) · [花园鳗图](screenshots/te-g25/01-garden-eels-exposed.jpg) · [12 s 720p 动态短片](evidence/te-g25/sea-life-dynamic.mp4)
- **L1 最小原生自测与回退隔离全通**：M4 Metal 1080p Medium FSR2 0.77 原生键鼠从小屋走出→沙滩下潜→依次验证四类物种行为→游回上岸全通；15.72 s 浅礁短性能观察 **`58.9 FPS / P95 20.47 ms`**（明确标注非正式 30 s QA 门禁）；室内/离水/盐风街远距自动挂起零绘制，返回水下零重复；移除 `--g25-sea-life` 干净回退 G24 与 G18，零存档污染。[原生自测报告](evidence/te-g25/dev-verify-summary.json) · [短观察帧时](evidence/te-g25/dev-reef-short-frames.json.gz)
- **未测与继承**：按 PF2.0 `L1` 不默认启动独立 QA（`DEFERRED_TO_MILESTONE`）；继承 G24 3×30 s 正式性能、双趟生命周期、G23-R01 通行与 G22 航行有效证据；负责人主观音画、Windows 及原生分辨率仍 `NOT_RUN`；保留全部历史质量待办与未完成路线，未启动 G26。[完整接力与试玩命令](TE-G25_RESUME.md)

---

# TE-G24-COAST-LIFE · 独立 QA 交接

**独立 QA PARTIAL（工程门禁 COAST-01～05 全部 PASS，建议工程门禁 READY_TO_ADVANCE；产品门禁 HOLD 待负责人实机音画签收）· 等待 ChatGPT 最终外审与负责人批准**

分支 `te-g24/coast-life`，工作树 `HS09-TE-G20`。接管开发 HEAD `822098d4cbe818f328fc36ae4052dd37f0145641` / 公开快照 `e971b689bacad1acc3f2165c5a7c0104ad9fd4d5`。经外审授权完成一次 Shader 隔离修复，最终被测生产源码 `a97fb1de3069eb967e625a833cb46024134cae99`，QA 最终本地 HEAD 见第二次公开快照提交说明。

- **Shader 隔离修复**：`coastal_ocean.gdshader` 关闭 G24 时恢复 `min(0.82, foam)` 与旧色值；开启 G24 后色值、上限与增量泡沫均受 `cove_mask` 局部控制并平滑过渡，海湾外像素差 `<= 0.0022`。[差异](evidence/te-g24-qa/shader-diff-g23-vs-qa.patch) · [A/B 图](screenshots/te-g24-qa/01-shader-isolation-ab.jpg)
- **COAST-01～04 实测全通**：原生键鼠走通小屋→露台→沙滩→礁岸→原泊位→返屋，7 岩/13 草零悬浮，12 赶海点完整且实际 `E` 拾取贝壳 `0→1`；4 盘旋海鸥振翅滑翔无穿模，栖岩海鸥惊飞并 `8.5 s` 完整落回（误差 `1 mm`）；室内闭窗 `641 Hz`→开窗 `3697 Hz`→室外 `18000 Hz`→潜水 `460 Hz`（鸟/涌浪全停）及天气/暂停预算通过；实测登艇驾行 `13.11 m` 返泊离艇、原生 `F5/F9` 零存档污染、5 级回退隔离全通；两次同进程离岸（`>106 m` 挂起隐藏停音、`<92 m` 恢复）节点/对象/资源/分块/显存零增长。[功能报告](evidence/te-g24-qa/qa-coast-functional.json) · [双趟生命周期](evidence/te-g24-qa/qa-lifecycle-2trips.json) · [水下音频](evidence/te-g24-qa/qa-underwater-audio.json) · [回退隔离](evidence/te-g24-qa/qa-fallback-isolation.json) · [海鸥图](screenshots/te-g24-qa/02-cove-player-view-gull.jpg) · [雨夜图](screenshots/te-g24-qa/03-cove-rain-night-qa.jpg) · [船体水线](screenshots/te-g24-qa/04-boat-waterline-coast.jpg)
- **COAST-05 正式性能全通**：M4 AC/`lowpowermode=0`/1080p FSR2 0.77 单进程独占：近岸步行 `59.70 FPS / P95 21.580 ms`（`82.5 m`）、雨夜带猫自购投影灯 `51.95 FPS / P95 20.588 ms`、晴天驾船跨区 `59.24 FPS / P95 20.296 ms`（`94.4 m`）；盐风街 18 s 短观察 `59.61 FPS / P95 20.145 ms`。
- **未测与保留**：负责人主观音画（含新旧海浪双层叠加）、Windows 与原生分辨率仍 `NOT_RUN`；保留 `ENG-12`、`RENDER-JITTER-01`、`OUT-05` 及全部历史未完成能力。[完整接力](TE-G24_RESUME.md)

---

# TE-G24-COAST-LIFE · 自然海岸生活一期开发交接

**READY_FOR_QA · PRODUCTION_GATE: HOLD · 等待 ChatGPT 开发预审**

分支 `te-g24/coast-life`，工作树 `HS09-TE-G20`（基于冻结 G23 最终检查点 `fd8416a63152e620b67f4a2df575083903ff356c`）。实际开发生产源码 `377f4ffb7dd5d0f7277a7dc545f3485be2389a77`，最终本地 HEAD 见第一次公开快照提交说明。

- **S1 局部自然岸线**：新增显式候选开关 `--g24-coast-life`，基于实测高程复用 7 处 Poly Haven CC0 扫描岸岩（带碰撞、贴地埋深）与 13 处 A8 上滩草簇；保留小屋海窗、12 处赶海与原栈桥泊位。[S1 测绘](evidence/te-g24/s1-shore-survey.json) · [窗景](screenshots/te-g24/01-cottage-window-seabirds.jpg) · [露台](screenshots/te-g24/02-porch-to-cove.jpg)
- **S2 海鸟一期**：Blender 制作原创 CC0 关节海鸥（1,056 面 / 46 KiB），装配 4 只盘旋海鸥 + 1 只南湾礁石栖息海鸥（走近惊飞、远离回落），提取 `bluetime@72c124f6` CC0 海鸥实录做 3D 低频空间鸣叫；雨夜归巢静音、离岸进镇自动挂起、暂停同步。[沙滩与海鸥](screenshots/te-g24/03-cove-surf-and-gulls.jpg) · [许可清单](../godot/assets/glb/seabird_gull_license.json)
- **S3 局部浪花与海岸声**：`coastal_ocean.gdshader` 增加默认关闭的近岸波组破浪与回流丝网（零改全局海床与远海色彩），提取 `bluetime@72c124f6` CC0 海浪实录沿近岸样条动态追踪玩家。[720p 动态短片](evidence/te-g24/coast-dynamic.mp4) · [雨夜](screenshots/te-g24/04-cove-rain-night.jpg)
- **最小开发验证与边界**：原生键鼠完成小屋→露台→赶海滩→惊飞点→东栈桥泊位→返屋全路点通过（0 告警，近岸短观察 59.56 FPS / P95 21.9 ms，保留首轮越坡失败记录）；G24 零存档污染，移除开关干净回退 G23-R01 与 G18。正式 3×30 s 性能、两次离返生命周期留待独立 QA；人工音画与 Windows 仍 `NOT_RUN`。[原生报告](evidence/te-g24/dev-native-route.json) · [回退合约](evidence/te-g24/fallback-and-budget.json) · [完整接力](TE-G24_RESUME.md)

---

# G23-R01 S3 · 最终定向独立 QA

**定向 QA PASS（整体 PARTIAL）· 建议 PRODUCTION_GATE: READY_TO_ADVANCE（工程门禁通过，产品实机签收待负责人）· 等待 ChatGPT 最终外审**

分支 `te-g23/town-production`，工作树 `HS09-TE-G20`。实际被测生产源码 `b929db8b619287442f7e6bb0f175aa89d54b4e18`（QA 零生产改动），接管开发 HEAD `01da4d18ad0f31dbdc3287a470d77bdbddaab71d` / 公开快照 `ec4bbdd0faac0b837f3d77c6342533ddf817e139`。最终 QA 本地 HEAD 见第二次公开快照提交说明。

- **北坊杂货铺 P1 可关闭**：原生进店、对话、UI 点选兑换（陶杯 0→1 / 贝壳值 8→6 / 货仓不变）及出门回主巷通过；原停点双向水平误差 3.2 / 3.9 mm，偏轴 0.29 m 双向通过；361 物理帧全程着地并命中 `grocery_harbor_entry_collision`。[动作](evidence/te-g23-r01-s3-qa/grocery-native.json) · [物理帧](evidence/te-g23-r01-s3-qa/grocery-physics.json.gz) · [实机图](screenshots/te-g23-r01-s3-qa/01-grocery-north-court.jpg)
- **咖啡馆门廊 P1 可关闭**：柜台时相双向进出/对话/海窗坐立/离店通过；新门廊休息点 24 s 停留双向进出/对话/F5 通过；新进程 F9 恢复剩余停留与巡逻状态，往返门口让行无卡死，避雨与恢复晴天正常活动通过；旧 R01 S2 档旧门廊停位兼容恢复，v3/G22/G21/G18 拒载且保留原路点。[柜台](evidence/te-g23-r01-s3-qa/cafe-counter.json) · [门廊](evidence/te-g23-r01-s3-qa/cafe-porch-dwell.json) · [跨进程与避雨](evidence/te-g23-r01-s3-qa/cafe-reload-patrol-weather.json) · [隔离合约](evidence/te-g23-r01-s3-qa/save-isolation.json) · [门廊图](screenshots/te-g23-r01-s3-qa/02-cafe-porch.jpg) · [落座图](screenshots/te-g23-r01-s3-qa/04-cafe-seated.jpg)
- **局部回归与继承**：潮讯站接驳双向通过，北坊 9 路点连续通行及 20.45 s 短观察（59.80 FPS / P95 19.378 ms）通过。继承 R01 三段正式 30 s 性能（含已收口的晴航溯源）、双趟生命周期及历史证据。[潮讯站](evidence/te-g23-r01-s3-qa/tide-hall-regression.json) · [北坊](evidence/te-g23-r01-s3-qa/north-court-regression.json) · [潮讯站图](screenshots/te-g23-r01-s3-qa/03-tide-hall-unchanged-apron.jpg)
- **未测与保留**：负责人产品实机签收、人工音画、Windows 与原生分辨率仍 `NOT_RUN`；保留全部旧失败证据及 `ART-TOWN-SKY-ROAD`、`G23-TIDE-HALL-LIGHT`、`G23-CANOPY-RAIN`、`ENG-12`、`RENDER-JITTER-01` 既有状态。

[完整接力](TE-G23_RESUME.md#r01-s3--最终定向独立-qa-交接) · [S3 执行令](../docs/engine/TE-G23-R01-S3-ACCESS-CLOSURE.md) · [本地试玩与回退](../docs/engine/TE-G23-R01-S2.md#本机试玩) · [QA 证据目录](evidence/te-g23-r01-s3-qa/)

---

# G23-R01 S3 · 开发交接

**READY_FOR_QA · 等待 ChatGPT 开发预审 · PRODUCTION_GATE HOLD**

分支 `te-g23/town-production`，本地工作树 `HS09-TE-G20`。实际受测生产源码 `b929db8b619287442f7e6bb0f175aa89d54b4e18`。最终本地 HEAD 见本次公开快照提交说明。

- 北坊杂货铺原路肩卡点、偏轴接驳均原生双向通过，实际对话和兑换界面通过。[原始输入](evidence/te-g23-r01-s3/grocery-access.json) · [实机 JPEG](evidence/te-g23-r01-s3/01-grocery-north-court.jpg)
- 咖啡馆保留 24 秒门廊停留。店员停留期间原生双向通过，旧停留位姿与剩余时间跨进程恢复，店员随后正常返回柜台。潮讯站原接驳双向复查通过。[原始输入](evidence/te-g23-r01-s3/first-native-access.json) · [原生 F9](evidence/te-g23-r01-s3/cafe-reload-and-patrol.json) · [咖啡馆](evidence/te-g23-r01-s3/02-cafe-porch.jpg) · [潮讯站](evidence/te-g23-r01-s3/03-tide-hall-unchanged-apron.jpg)
- 原航行日志的 `39ba5a0b` 与报告 `d57ad946` 同一生产树、同一采样链。继承原 30 秒晴航窗口及历史有效证据。[Git 溯源](evidence/te-g23-r01-s3/sunny-sailing-provenance.txt)

[完整接力](TE-G23_RESUME.md#r01-s3--局部施工与原生交接) · [S3 执行令](../docs/engine/TE-G23-R01-S3-ACCESS-CLOSURE.md) · [本地试玩与回退](../docs/engine/TE-G23-R01-S2.md#本机试玩) · [原始证据目录](evidence/te-g23-r01-s3/)

---

# G23-R01 · 独立 QA

**工程 PARTIAL · 产品实机签收待负责人 · PRODUCTION_GATE: HOLD**

26 栋实装，近家唯一生活建筑为小屋，盐风街 25 栋。原灯塔与泊位保留。近家旧 P1 双向通过，潮讯站出口复现后完成一次局部修复。北坊杂货铺出门回主巷受路肩阻挡，咖啡馆门廊从两侧被店员挡住，工程通行仍 HOLD。两次同进程家镇往返完成，配对节点、资源对象和分块稳定。三段正式 30 秒性能均通过。v3 旧档迁入、真实 F9/F5、延迟迁移和早期入口隔离有原始记录。正常落座未复见旧图的整片浅色窗景，北坊高位绿色远缘保留美术待办。人工音画与 Windows 未签收。

[QA 接力与复演](TE-G23_RESUME.md) · [实际总平面](../docs/engine/TE-G23-R01-S2.md) · [原始数据](evidence/te-g23-r01-qa/)
