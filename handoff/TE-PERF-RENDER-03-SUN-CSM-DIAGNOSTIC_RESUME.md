# TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC｜WorldSun 方向光阴影单变量有界 L3 诊断交接

- **日期**：2026-12-18
- **唯一正式生产树 / 分支**：`HS09-TE-G20` / `te-g31/home-life`（共享对象库 `HS09-T01.6/.git`，`0` 生产 remote，`3` 登记 worktree，`0` 临时 worktree，Mac 可用约 `38 GiB`，公开镜像 `../.hs09-github-snapshot`，归档 `../_ARCHIVE`）
- **锁定生产源码 SHA（零改动）**：`b58ff448c307ac7fa614f312c768b80d82def9f4`（本地 `godot/` 474/474 Blob，树 SHA `dd938212d912b6078f36865830dc282142431ffd`，与 R02 `1f0ebac9226e87ed2738f9582195a9c8bff5e37c` 零差异；公开过滤 `godot/` 467/467 Blob，树 SHA `096cef7722a9c4d088953b2dd752ba87fa73b6c6`）
- **固定前序锚点**：本地独立 QA HEAD `93d3b3b8e643c65a7abd9f74c23f29e72a5cffa7` · 公开父快照 `0f252b96a41954f37fffd729ff4f44548ed50db6` · 历史失败候选（只读）`cba49922210124209b7a5b0041650c387b8e87c7`
- **不可篡改预注册协议 SHA-256（E1 启动前锁定）**：`583aca26021f1c446f0c7509213abb5979ee70e8bc921c39ffb30d6ad880b78a`
- **前序裁决同步**：`TE-PERF-RENDER-02-DIAGNOSTIC = APPROVED_PARTIAL`（保留独立离线 QA `PARTIAL`、D0/D1/D2 原授权 `EXHAUSTED` 与全部勘误，无 `DIAGNOSTIC-R01`）；`TE-PERF-RENDER-01-ROLLBACK = APPROVED_SCOPED`（`PERF-VIS-CULL-01`/`PERF-VIS-G21-01`/`PERF-GI-OCCLUSION-01` 维持 `CLOSED_VERIFIED_SCOPED`，保留原始限制，无 `ROLLBACK-R01`）。
- **会话与预算披露**：Antigravity Gemini 4 Neon (High)，未调用 Astra High 或额外高推理子 Agent；有效受监督进程 **`1/1`**（`gamePid=99768`, `loggerPid=99770`, `gameExit=0`, `loggerExit=0`, `stop=null`, 总耗时 `105 s <= 180 s`, `21/21` 宿主遥测 `nominal + AC_FULL + pmsetThermWarn=false`, `manifestErrors=[]`）；技术补跑 **`0/1`**；profiler/`sample`/`xctrace` **`0`**；正式 45/30 s 性能重跑与 10 min 热测 **`0`**；生产代码/资产/场景/着色器/历史工具改动 **`0`**；遗留后台进程 **`0`**。

---

## 1. 分项门禁与严格预注册裁决

- **`SUN_SHADOW_DIAGNOSTIC_EXECUTION = PASS_SCOPED`**
- **`ABA_PROTOCOL_VALIDITY = PARTIAL`**（路线/朝向/焦点/水模式/热态/转换期排除/直行漂移 `0.402 ms <= 0.5 ms` 全过；反例：`C1` 起始 `active=295` 并在 `wMs=8945.9..9126.3 ms` 挂载 11 块远端分块至 `306`，而 `T`/`C2` 均为 `306→306` 零挂载，超预注册 `<=2` 与 `0` 挂载阈值；Leg 4 直行及 Leg 4→5 时三段均同为 `306` 块 SHA `8ec9d482...`；波相未重置，均值 `feet.y` 差 `0.021 m <= 0.15 m`）
- **`ABA_CONTROL_REPRODUCTION = PARTIAL`**（`C1` 主事件峰 `126.229 ms >= 80 ms` 通过；`C2` 主事件峰 `57.407 ms < 80 ms`，虽于同角 `yaw=-134.70°` 复现明显尖峰但低于双控制 `>=80 ms` 门槛）
- **`TOGGLE_INTEGRITY = PASS`**（逐帧校验 `C1 871/871 true`、`T 900/900 false`、`C2 867/867 true`，零 `set_weather()` 误重置，其余全部 `WorldSun` 参数全段不变）
- **`DIRECTIONAL_SHADOW_HYPOTHESIS = INCONCLUSIVE`**（严格按预注册规则，因 `C2 < 80 ms` 及 `C1` 分块挂载差判 `INCONCLUSIVE`，禁止补刷或事后改规则）
- **`SHADOW_RESTORATION_GATE = PASS`**（退出前 `WorldSun` 原始属性与 `shadow_enabled=true` 100% 精确恢复）
- **`PROTECTION_GATE = PASS`**（`godot/` 零差异，19 路径真实档前后规范 SHA-256 不变 `1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412`）
- **`DIAGNOSTIC_INDEPENDENT_QA_STATUS = NOT_RUN`** · **`GPU_CHANNEL_TIMING = UNKNOWN`**（`2,638/2,638` 完整帧 `renderGpuMs == 0.0`）· **`ROOT_CAUSE_STATUS = SUSPECTED`**

---

## 2. 关键三段对比与直接工程实测反例

- **C1 (`shadow=ON`)**：完整帧 `871` / `16.739 s` / `52.033 FPS` / `mean 19.219` / `P95(fl/NR) 24.946/24.947 ms`；主事件窗 `[11211, 12011] ms` 峰 **`126.229 ms`**（`idx=605`, `yaw=-135.40°`, `dc=2,171`, `tris=1,996,124`）；Leg 4 直行 `n=27, mean=19.590 ms, dcMean=1,594.9`。
- **T (`shadow=OFF` 仅诊断，绝不作为生产修复)**：完整帧 `900` / `16.584 s` / `54.269 FPS` / `mean 18.427` / `P95(fl/NR) 23.979/23.979 ms`；主事件窗 `[11133, 11933] ms` 峰 **`123.048 ms`**（`idx=626`, `yaw=-134.82°`, `dc=1,075` 降 `-50.5%`, `tris=918,631` 降 `-54.0%`, `active=visible=306/306`, 0 分块挂卸）；Leg 4 直行 `n=30, mean=17.401 ms, dcMean=681.1`。
- **C2 (`shadow=ON` 恢复)**：完整帧 `867` / `16.511 s` / `52.509 FPS` / `mean 19.044` / `P95(fl/NR) 24.747/24.811 ms`；主事件窗 `[11232, 12032] ms` 峰 **`57.407 ms`**（`idx=606`, `yaw=-134.70°`, `dc=2,112`, `tris=1,976,796`, 0 分块挂卸）；Leg 4 直行 `n=28, mean=19.188 ms, dcMean=1,576.1`（`C1↔C2` 漂移 **`0.402 ms <= 0.5 ms`**）。
- **直接工程反例与最终止损建议**：虽然严格预注册 A/B/A 裁决为 `INCONCLUSIVE`，但 **`T` 在 100% 关闭 `WorldSun.shadow_enabled` 且 Draw Calls 砍半（`2,171→1,075`）后，仍在完全相同的 Leg 5 `yaw=-134.82°` 触发 `123.048 ms` 单帧长帧**，直接说明单纯关闭/削减方向光阴影不足以消除 `>100 ms` 尖峰。本轮 `DIAG-CAND-01` 授权已耗尽（无补刷、无新消融、无 Xcode 安装），**建议冻结公共性能集中治理专项**，保留全部历史 FAIL/债与整体 `HOLD`，提交风险及成本收益简述等待研发总控外审及 Lance 裁决是否批准猫/海品质范围例外。

---

## 3. 继承门禁、证据索引与复现/停机

- **必须继承门禁**：`ENGINEERING_GATE=HOLD` · `PRODUCT_GATE=HOLD` · `PRODUCTION_GATE=HOLD` · `LANCE_ART_SIGNOFF=NOT_RUN` · `WORKSPACE_GATE=PASS` · `POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL` · `HISTORICAL_PERF_RENDER_01_QA_STATUS=FAIL` · `TURN_SPIKE_SUBGATE=FAIL` · `RENDER-TURN-SPIKE-01` P1 OPEN · `RENDER-JITTER-01` P0 OPEN/INTERMITTENT（严格分账）· 历史 OA01 FAIL、`LEGACY_SHORE_LOOP_GATE=FAIL`、R01/R02 `APPROVED_SCOPED`、长期热 `NOT_RUN`、资源常驻 `PARTIAL`、`ENG-12`（退出仍见 7 Texture RID / 5 ObjectDB）、`OP-01..25` 及 `G30-GTM-COMMERCIAL-CAT-LICENSE` P0 发行阻断原样保留。
- **证据与工具（总公开证据 `0.2515 MiB <= 1 MiB`，完整本地原件保全于 gitignored `.cache/perf-render-03-sun-csm-diagnostic-local-raw/`）**：[预注册协议](evidence/perf-render-03-sun-csm-diagnostic/preregistered-protocol.json) · [A/B/A 分析](evidence/perf-render-03-sun-csm-diagnostic/aba-analysis.json) · [门禁](evidence/perf-render-03-sun-csm-diagnostic/gates.json) · [报告](evidence/perf-render-03-sun-csm-diagnostic/report.md) · [总索引](evidence/perf-render-03-sun-csm-diagnostic/index.json) · [三段原始帧压缩包](evidence/perf-render-03-sun-csm-diagnostic/raw/e1_sun_csm_aba.json.gz) · 工具 `tools/godot/perf_render_03_sun_csm_diagnostic/{sun_csm_aba.gd,run_aba.sh,build_evidence.py}`。
- **复现命令**：`bash tools/godot/perf_render_03_sun_csm_diagnostic/run_aba.sh`
- **停机**：完成第一次许可过滤公开快照及匿名核验后**立即停机**，等待研发总控实际 GitHub 外审。

---

## 4. 独立离线证据 QA 复核、勘误与收口建议（2026-12-18 · 零运行 / 零生产改动）

- **研发总控第一次 GitHub 外审裁决**：`ACCEPTED_PARTIAL / READY_FOR_OFFLINE_QA`。
- **独立会话与离线预算**：Antigravity Gemini 4 Neon (Medium)（与前序 `TE-PERF-RENDER-02-DIAGNOSTIC` 离线 QA 同线程，零本轮开发执行上下文；无 Astra High 或额外高推理子 Agent；已披露同模型家族边界，通过独立 Python 脚本直接从原始 gzip/源码/Git 树确定性复算对冲）。`0` Godot（含 headless）、`0` sample/xctrace、`0` 正式性能/热测/消融、`0` Xcode、`0` 生产与历史工具/证据改动、`0` 新 worktree、`0` 遗留进程。
- **固定锚点与双口径核验**：本地开发交接 HEAD `127fa327a3eeba5e7596d5c54a3a8508f18fe772` · 公开开发快照 `20450936cdab9b96fc8eaa85a2554a2b66820765` · 锁定生产源码 `b58ff448c307ac7fa614f312c768b80d82def9f4`（本地 `godot/` 474 Blob / `dd938212...`；公开过滤 `godot/` 467 Blob / `096cef77...`）· 预注册协议 SHA-256 `583aca26021f1c446f0c7509213abb5979ee70e8bc921c39ffb30d6ad880b78a` · 19 路径真实档只读聚合 SHA-256 不变（`1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412`，1 存在 / 18 缺席）。
- **独立 QA 分项裁决**：`SUN_SHADOW_DIAGNOSTIC_EXECUTION_QA=PASS_SCOPED` · `RAW_ABA_RECOMPUTE_QA=PASS_SCOPED` · `ABA_PROTOCOL_VALIDITY_QA=PARTIAL` · `ABA_CONTROL_REPRODUCTION_QA=PARTIAL` · `TOGGLE_INTEGRITY_QA=PASS_SCOPED` · `SHADOW_RESTORATION_QA=PASS_SCOPED` · `PROTECTION_QA=PASS_SCOPED` · `ATTRIBUTION_BOUNDARY_QA=PASS_SCOPED` · **`DIRECTIONAL_SHADOW_HYPOTHESIS=INCONCLUSIVE`** · **`DIAGNOSTIC_INDEPENDENT_QA_STATUS=PARTIAL`** · `ROOT_CAUSE_STATUS=SUSPECTED` · `GPU_CHANNEL_TIMING=UNKNOWN`（离线 QA 不构成新实机复现）。
- **关键勘误与边界补充（不修改历史原件）**：
  1. **计时偏差勘误（`49.834745 s` vs 计划 `49.5 s`，`+0.334745 s`）**：独立复算全 `2,638` 个完整帧间隔（`C1=871/16.739404 s`、`T=900/16.583956 s`、`C2=867/16.511385 s`）确认三段主峰 `126.229 / 123.048 / 57.407 ms`、Leg 4 直行 `27/30/28` 与漂移 `0.402 ms`；定位 `+0.334745 s` 源自继承 `runner.gd:243-250` `_window()` 的 `await _pause(0.23)` 离散轮询，不能称严格未超 `49.5 s`（不重跑、不截断、不追认扩预算）。
  2. **协议时间证明、流式与波相边界**：`preregistered-protocol.json` SHA 吻合且 `mtime` 早于首条宿主样本 `35.482 s`，但因 `run_aba.sh` 未归档 stdout 且单提交合入，无法单独构成密码学时间预注册证明；`C1` 11 块分块挂载（`295→306`）违反全窗预注册约束不可豁免；波相未重置，`feet.y` 差 `0.021 m` 仅为高度代理；协议 `WEAKENS` 与 `INCONCLUSIVE` 的字面重叠须按优先级解读，本次因两项独立失败唯一判 `INCONCLUSIVE`。
  3. **恢复断言与硬编码字段勘误**：`sun_csm_aba.gd:469` 的 `restoredExactly` 仅核对 `present` 与 `shadowEnabled`；独立 QA 已确认 `originalWorldSun == finalWorldSun` 全 11 项已采字段相等，但未采属性不在证明范围。另记 `build_evidence.py` 直接赋值的 `protectionGodotAnd19RealSavesPass=True` 及 `totalProcessWallDurationSec=105`（实际 `host.json` 覆盖 `0.040..100.151 s`, `21/21`）均已改由原始证据与 Git 树独立核验。
  4. **反例边界与收口/冻结建议（仅建议，不自批）**：`T=123.048 ms`（关阴影、零挂卸、`dc`/`tris` 砍半）构成直接工程反例但不能证 CSM 零贡献或锁定他因；建议本阶段以 `APPROVED_PARTIAL` 收口、公共性能集中治理 `FROZEN_PENDING_LANCE_APPROVAL`（不启 `PERF-RENDER-04` / `R01` / Xcode / 生产修复 / 猫海切片；维持全部历史 FAIL/债与整体 `HOLD`）。
- **独立 QA 证据与工具（新增 `0.0475 MiB <= 1 MiB`，不复制旧 gzip）**：[独立 QA 报告](evidence/perf-render-03-sun-csm-diagnostic-qa/report.md) · [独立门禁](evidence/perf-render-03-sun-csm-diagnostic-qa/gates.json) · [QA-A 原始复算](evidence/perf-render-03-sun-csm-diagnostic-qa/raw-aba-recompute.json) · [QA-0/B/C 协议与恢复审计](evidence/perf-render-03-sun-csm-diagnostic-qa/protocol-and-protection-audit.json) · [独立索引](evidence/perf-render-03-sun-csm-diagnostic-qa/index.json) · 工具 `tools/godot/perf_render_03_sun_csm_diagnostic_qa/offline_qa_audit.py`。
- **停机**：完成第二次许可过滤快照发布与匿名核验后立即停机，等待研发总控实际最终外审及 Lance 审批。
