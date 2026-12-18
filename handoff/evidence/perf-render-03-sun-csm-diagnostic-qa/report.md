# TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC｜独立离线证据 QA 审查报告与勘误

- **日期**：2026-12-18 · **阶段**：单变量 `WorldSun.shadow_enabled` A/B/A 独立离线证据 QA（第二次许可过滤 GitHub 快照；**研发总控第一次外审 `ACCEPTED_PARTIAL / READY_FOR_OFFLINE_QA`**）
- **固定锚点**：唯一正式生产树 `HS09-TE-G20`（分支 `te-g31/home-life`，`0` 生产 remote，`3` 登记 worktree，`0` 临时 worktree）· 锁定生产源码 `b58ff448c307ac7fa614f312c768b80d82def9f4`（与 R02 `1f0ebac9226e87ed2738f9582195a9c8bff5e37c` 零差异）· 本地开发交接 HEAD `127fa327a3eeba5e7596d5c54a3a8508f18fe772` · 公开开发父快照 `20450936cdab9b96fc8eaa85a2554a2b66820765`（前序父 `0f252b96a41954f37fffd729ff4f44548ed50db6`）· 预注册协议 SHA-256 `583aca26021f1c446f0c7509213abb5979ee70e8bc921c39ffb30d6ad880b78a`
- **双口径生产树核验**：本地全量 `godot/` **`474` Blob**（树 SHA `dd938212d912b6078f36865830dc282142431ffd`）；公开许可过滤 `godot/` **`467` Blob**（树 SHA `096cef7722a9c4d088953b2dd752ba87fa73b6c6`）
- **独立会话与离线预算披露**：**Antigravity Gemini 4 Neon (Medium)**（与前序 `TE-PERF-RENDER-02-DIAGNOSTIC` 离线 QA 同对话线程，零本轮开发执行上下文；无 Astra High 或额外高推理子 Agent；诚实披露与开发同模型家族边界，通过独立 Python 脚本直接从原始 gzip/源码/Git 树全量确定性复算对冲）。**离线预算严格归零**：Godot 启动 `0`（含 headless）、`sample/xctrace` `0`、正式性能窗 `0`、热测 `0`、新消融 `0`、Xcode 安装 `0`、生产与历史工具/证据改动 `0`、新 worktree `0`、遗留进程 `0`。

---

## 1. 独立离线 QA 分项裁决

| 审查项 | 裁决 | 核心依据与勘误边界 |
|---|---|---|
| `SUN_SHADOW_DIAGNOSTIC_EXECUTION_QA` | **`PASS_SCOPED`** | `1/1` 有效受监督进程（`gamePid=99768 / loggerPid=99770 / exit=0,0 / stop=null`）、`0` 技术补跑、`21/21 nominal+AC_FULL+pmsetThermWarn=false`、0 profiler/遗留进程；披露 `+0.334745 s` 轮询超时勘误及 `105 s` 硬编码口径（`host.json` 覆盖 `0.040..100.151 s`） |
| `RAW_ABA_RECOMPUTE_QA` | **`PASS_SCOPED`** | 直接由 `raw/e1_sun_csm_aba.json.gz` 独立复算全 `2,638` 个完整帧间隔（`C1=871 / T=900 / C2=867`，连续误差 `0.000 ms`），全部统计量、主事件峰 `126.229 / 123.048 / 57.407 ms`、Leg 4 直行 `27/30/28` 与 `0.402 ms` 漂移逐项吻合 |
| `ABA_PROTOCOL_VALIDITY_QA` | **`PARTIAL`** | 两项全窗预注册硬约束未豁免：(1) `C1` 起始 `active=295` 并在 `wMs=8945.9..9126.3 ms` 挂载 11 块分块至 `306`（超 `<=2` 与 `0` 挂载阈值，不可因主事件前已稳态而豁免）；(2) 累计完整计时 `49.834745 s` 超计划 `49.5 s` `+0.334745 s`；另披露波相未重置（`feet.y` 仅高度代理）及预注册时间证明局限 |
| `ABA_CONTROL_REPRODUCTION_QA` | **`PARTIAL`** | `C1` 主事件峰 `126.229 ms >= 80 ms` 通过；`C2` 主事件峰 `57.407 ms < 80 ms` 未达双控制 `>=80 ms` 门槛（禁止事后下调阈值） |
| `TOGGLE_INTEGRITY_QA` | **`PASS_SCOPED`** | 逐帧实证 `C1 871/871 true`、`T 900/900 false`、`C2 867/867 true`，首帧与转换期均一致，10 项非阴影已采属性全段快照不变，零 `set_weather()` 重置，默认画质/SDFGI/OA01/原路线完整；仅限已采字段，不推论未采属性逐帧不变 |
| `SHADOW_RESTORATION_QA` | **`PASS_SCOPED`** | 独立比对 `originalWorldSun == finalWorldSun` 全 11 项已采字段完全相等；**勘误**：`sun_csm_aba.gd:469` 的 `restoredExactly` 仅核对 `present` 与 `shadowEnabled`，不能单独代表全部属性恢复，且未采属性不在证明范围内 |
| `PROTECTION_QA` | **`PASS_SCOPED`** | 本地 474 / 公开 467 Blob 与 `b58ff448`/R02 零差异；历史工具/证据完整；19 路径真实档只读聚合 SHA-256 不变（`1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412`，1 存在 / 18 缺席）；**勘误**：指出 `build_evidence.py` 直接字面量赋值字段须由原始/Git 独立核验支撑 |
| `ATTRIBUTION_BOUNDARY_QA` | **`PASS_SCOPED`** | `T` 关阴影且零分块挂卸仍出现 `123.048 ms` 属直接工程反例，说明关阴影未在本次消除尖峰；但不证明 CSM 零贡献或锁定他因，`dc`/`tris` 为跨帧渲染统计非单级 CSM 提交 |
| **`DIRECTIONAL_SHADOW_HYPOTHESIS`** | **`INCONCLUSIVE`** | 严格维持预注册唯一正式裁决（两项前置/控制失败）；禁止补刷或改判据 |
| **`DIAGNOSTIC_INDEPENDENT_QA_STATUS`** | **`PARTIAL`** | 离线 QA 不构成新实机复现；维持 **`ROOT_CAUSE_STATUS=SUSPECTED`** · **`GPU_CHANNEL_TIMING=UNKNOWN`**（`2,638/2,638` 帧 `renderGpuMs == 0.0`） |

---

## 2. QA-0 保护、预注册协议与本地原件核验

- **资产与索引完整性**：`index.json` 所列 5 份公开文件与 `.cache/perf-render-03-sun-csm-diagnostic-local-raw/` 6 份本地保全原件 SHA-256 及字节数 100% 吻合；19 路径真实存档只读聚合 SHA-256 前后及当前一致（`1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412`）。
- **预注册协议时间证明边界（诚实披露）**：`preregistered-protocol.json` 实际 SHA-256 与固定锚点 `583aca26...` 及压缩包字段一致，本地文件 `mtime` 早于首条宿主样本 `35.482 s`；但 `run_aba.sh` 仅将协议 SHA 打印至 stdout 未归档日志文件至 `.cache`，且协议与 E1/E2 同在单次提交 `127fa327` 合入。因此 SHA 一致与 `mtime` 无法单独构成密码学级时间预注册证明，不推造时间证明。

---

## 3. QA-A 原始 gzip 独立复算与核心勘误

直接解压 `raw/e1_sun_csm_aba.json.gz`（未调用开发 `build_evidence.py`），逐帧复算 `2,638` 个完整帧间隔（`wallMs` 误差 `0.000 ms`、帧间隔缝隙 `0 us`、首帧不完整间隔与转换期均分账）：

| 指标 | C1 (`shadow=ON`) | T (`shadow=OFF` 仅诊断) | C2 (`shadow=ON` 恢复) |
|---|---:|---:|---:|
| 完整帧 `n` / 精确时长 (s) / 超 16.5 s | 871 / 16.739404 / `+0.239404` | 900 / 16.583956 / `+0.083956` | 867 / 16.511385 / `+0.011385` |
| 精确 FPS / Mean / True Median (ms) | 52.033 / 19.219 / 18.755 | 54.269 / 18.427 / 17.730 | 52.509 / 19.044 / 18.737 |
| P95 Floor / P95 NR / P99 NR (ms) | 24.946 / 24.947 / 26.621 | 23.979 / 23.979 / 26.284 | 24.747 / 24.811 / 25.902 |
| `tTurn` (ms) / 主事件窗帧数 / **主峰 (ms)** | 11211.0 / 36 / **`126.229`** (`#605`) | 11133.0 / 39 / **`123.048`** (`#626`) | 11232.0 / 41 / **`57.407`** (`#606`) |
| 峰值 `yaw°` / `dc` / `tris` *(跨帧偏移)* | `-135.40°` / 2,171 / 1,996,124 | `-134.82°` / **1,075 / 918,631** | `-134.70°` / 2,112 / 1,976,796 |
| 邻近上下文 `[-250,0)` / `(800,1050]` max | 25.044 / 24.394 | 23.464 / 24.412 | 25.723 / 23.610 |
| Leg 4 直行 `n` / Mean (ms) / `dcMean` | 27 / **19.590** / 1,594.9 | 30 / **17.401** / 681.1 | 28 / **19.188** / 1,576.1 |
| 排除转换期帧数 / max (ms) / 分块挂载 | 281 / 19.469 / **11 挂载 (`295→306`)** | 298 / 20.501 / 0 (`306→306`) | 283 / 19.912 / 0 (`306→306`) |

- **QA-A 关键勘误与协议审查**：
  1. **计时偏差勘误（`49.834745 s` vs 计划 `49.5 s`，`+0.334745 s`）**：定位为继承 `tools/godot/perf_thermal_01/runner.gd:243-250` `_window()` 使用 `await _pause(0.23)` 离散轮询（~230 ms 量化粒度）所致，逐段超时分别为 `C1 +0.239404 s`、`T +0.083956 s`、`C2 +0.011385 s`。不能宣称严格未超 `49.5 s`；按预算纪律不重跑、不事后截断主事件、不篡改原件、不追认扩大预算。
  2. **流式与波相可比性**：`C1` 在 `wMs=8945.9..9126.3 ms` 挂载 11 块远端分块至 `306`（`[8,4]..[8,9]`），违反全窗预注册约束（`<=2` 活跃差与 `0` 挂载），不可因主事件前已达同组 `306` 块（SHA `8ec9d482...`）而豁免。海洋波相未重置（`surfaceClock` 连续推进），三段 `feet.y` 均值差 `0.021 m <= 0.15 m` 仅为高度代理，不等价同波相。
  3. **跨帧偏移与规则优先级**：三段峰值邻域 `-2..+2` 一致呈现 `idx-2` 转向 → `idx-1` `dc` 骤增 → `idx` 长帧峰值，印证 `dc`/`tris`/`rCpuMs` 与当前姿态存在跨帧管线偏移。协议文本中 `WEAKENS (T>=80)` 与 `INCONCLUSIVE` 的泛化“降幅 `<50%`”存在字面重叠，需按 `SUPPORTS → WEAKENS → INCONCLUSIVE` 优先级解释；本次因两项独立前置/控制失败，唯一正式结果 **`INCONCLUSIVE`** 不受优先级影响。
  4. **直行漂移与反例边界**：Leg 4 直行 `C1↔C2` 漂移 **`0.402 ms`**（精确 `0.402102 ms <= 0.5 ms`）。`T` 在 `shadow_enabled=false`、`306/306` 零挂卸、`dc`/`tris` 砍半条件下仍于同角触发 **`123.048 ms`**，构成直接工程反例（关方向光阴影未消除症状），但不证明 CSM 零贡献或锁定他因。

---

## 4. QA-B 单变量、恢复语义与硬编码字段勘误

1. **恢复断言语义勘误**：`sun_csm_aba.gd:469` 的 `restoredExactly` 布尔仅判定 `after.present && after.shadowEnabled == orig.shadowEnabled`，不能单独证明全部属性恢复。独立 QA 逐项比对 `originalWorldSun` 与 `finalWorldSun` 确认全 11 项已采字段（含 `instanceId`、`path`、`directionalShadowMode=2`、`directionalShadowMaxDistance=62.0`、`lightEnergy=2.0339`、`lightColor`、`lightAngularDistance`、`forwardDir`、`shadowEnabled=true`）100% 相等；但未采集属性（如 `shadow_bias`/`shadow_normal_bias`/`shadow_blur`/`light_indirect_energy`/`position`）不宣称全量证明，亦不由逐帧 `sunShadowEnabled` 推论每帧全部属性不变。
2. **开发脚本直接赋值字段勘误**：`build_evidence.py:376` 的 `protectionGodotAnd19RealSavesPass=True` 及 `lines 411-419` 的 `budgetAccounting`（含 `totalProcessWallDurationSec=105` 等）系脚本字面量赋值；独立 QA 已改以实际原始 `host.json`（`0.040..100.151 s`, `21/21`）、`supervisor.json`、`git diff` 与只读 19 路径存档指纹直接验证。

---

## 5. QA-C 最终收口建议、冻结止损与继承门禁

- **阶段收口建议（仅建议，不自批）**：建议 `TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC` 以 **`APPROVED_PARTIAL`** 收口；建议将**公共性能集中治理专项**转为 **`FROZEN_PENDING_LANCE_APPROVAL`**（未经研发总控实际最终外审与 Lance 审批，不得自行同步冻结批准，不得启动 `PERF-RENDER-04`、`R01`、Xcode 安装或任何生产修复，亦不得自动启动猫/海品质切片或由冻结推导产品放行）。
- **全部历史门禁与债务原样保持**：
  - `ENGINEERING_GATE=HOLD` · `PRODUCT_GATE=HOLD` · `PRODUCTION_GATE=HOLD` · `LANCE_ART_SIGNOFF=NOT_RUN` · `WORKSPACE_GATE=PASS`
  - `POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL` · `TURN_SPIKE_SUBGATE=FAIL` · `HISTORICAL_PERF_RENDER_01_QA_STATUS=FAIL` · `OA01_HISTORICAL_QA_STATUS=FAIL` · `LEGACY_SHORE_LOOP_GATE=FAIL` · `LONG_THERMAL_E01_10MIN_GATE=NOT_RUN` · `RESOURCE_RESIDENCE_GATE=PARTIAL`
  - 已收口阶段不重启：`TE-PERF-RENDER-01-ROLLBACK=APPROVED_SCOPED`（三项 P1 保持 `CLOSED_VERIFIED_SCOPED`）、`TE-PERF-RENDER-02-DIAGNOSTIC=APPROVED_PARTIAL`（D0/D1/D2 授权 `EXHAUSTED`）、`R01/R02=APPROVED_SCOPED`。
  - 缺陷台账严格保持：`RENDER-TURN-SPIKE-01` P1 `OPEN`（`SUSPECTED`）与 `RENDER-JITTER-01` P0 `OPEN/INTERMITTENT` 严格分账；`ENG-12`、`OP-01..25`、`G30-GTM-COMMERCIAL-CAT-LICENSE`（P0 商业发行阻断）全部保留。
- 完成本轮独立离线 QA 证据、台账追加、第二次许可过滤快照发布与匿名核验后**立即停机**，等待研发总控实际最终外审及 Lance 审批。
