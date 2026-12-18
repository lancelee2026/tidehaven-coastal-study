# TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC｜WorldSun 方向光阴影单变量有界 L3 诊断报告

- **日期**：2026-12-18 · **阶段**：E0 / E1 / E2（第一次许可过滤开发诊断交接，`DIAGNOSTIC_INDEPENDENT_QA_STATUS=NOT_RUN`）
- **锁定生产源码（零改动）**：`b58ff448c307ac7fa614f312c768b80d82def9f4`（本地 `godot/` 474 Blob，树 SHA `dd938212d912b6078f36865830dc282142431ffd`，与 R02 `1f0ebac9226e87ed2738f9582195a9c8bff5e37c` 零差异；公开过滤 `godot/` 467 Blob，树 SHA `096cef7722a9c4d088953b2dd752ba87fa73b6c6`）
- **固定前序锚点**：本地独立 QA HEAD `93d3b3b8e643c65a7abd9f74c23f29e72a5cffa7` · 公开父快照 `0f252b96a41954f37fffd729ff4f44548ed50db6` · 不可篡改预注册协议 SHA-256 `583aca26021f1c446f0c7509213abb5979ee70e8bc921c39ffb30d6ad880b78a`
- **前序裁决同步**：`TE-PERF-RENDER-02-DIAGNOSTIC = APPROVED_PARTIAL`（保留独立离线 QA `PARTIAL`、D0/D1/D2 授权 `EXHAUSTED` 与全部勘误，无 `DIAGNOSTIC-R01`）；`TE-PERF-RENDER-01-ROLLBACK = APPROVED_SCOPED`（三项 P1 维持 `CLOSED_VERIFIED_SCOPED`，保留原始限制，无 `ROLLBACK-R01`）。
- **预算与保护**：Antigravity Gemini 4 Neon (High)，无 Astra High / 额外高推理子 Agent；有效受监督进程 **`1/1`**（`gamePid=99768`, `loggerPid=99770`, `gameExit=0`, `loggerExit=0`, `stop=null`, 总耗时 `105 s <= 180 s`, `21/21` 宿主遥测全 `nominal + AC_FULL + pmsetThermWarn=false`, `manifestErrors=[]`）、技术补跑 **`0/1`**、profiler/`sample`/`xctrace` **`0`**、正式性能/10 min 热测 **`0`**、生产与历史工具改动 **`0`**、遗留进程 **`0`**、19 路径真实档前后规范 SHA-256 不变（`1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412`）。

---

## 1. 分项门禁与严格预注册裁决

| 门禁 / 裁决项 | 状态 | 依据 |
|---|---|---|
| `SUN_SHADOW_DIAGNOSTIC_EXECUTION` | **`PASS_SCOPED`** | 单进程严格监督一次完成 `C1 ON → T OFF → C2 ON`（各完整 `16.5 s` 原路线，合计完整计时 `49.835 s`），无异常中止与遗留进程 |
| `ABA_PROTOCOL_VALIDITY` | **`PARTIAL`** | 路线/朝向/焦点/水模式/热态/转换期排除/直行漂移（`0.402 ms <= 0.5 ms`）均通过；**反例**：`C1` 起始 `active=295` 并在 `wMs=8945.9..9126.3 ms` 挂载 11 块远端分块至 `306`（`T`/`C2` 均为 `306→306` 零挂载），超预注册 `<=2` 与 `0` 挂载阈值（Leg 4 直行及 Leg 4→5 时三段均已同为 `306` 块、树 SHA `8ec9d482...`）；波相如实披露未重置（`feet.y` 均值差 `0.021 m <= 0.15 m`） |
| `ABA_CONTROL_REPRODUCTION` | **`PARTIAL`** | `C1` 主事件窗峰 **`126.229 ms >= 80 ms`**（通过）；**`C2` 主事件窗峰 `57.407 ms < 80 ms`**（在同角度 `yaw=-134.70°` 复现明显尖峰但低于预注册双控制 `>=80 ms` 门槛） |
| `TOGGLE_INTEGRITY` | **`PASS`** | 逐帧实测 `C1 871/871 true`、`T 900/900 false`、`C2 867/867 true`，零 `set_weather()` 误重置，其余全部 `WorldSun` 参数全段不变 |
| `DIRECTIONAL_SHADOW_HYPOTHESIS` | **`INCONCLUSIVE`** | 严格按预注册规则：因 `C2=57.407 ms < 80 ms` 且 `C1` 存在 11 块分块挂载差，正式假设裁决必须判 **`INCONCLUSIVE`**，禁止补刷或事后改阈值 |
| `SHADOW_RESTORATION_GATE` | **`PASS`** | 退出前 `WorldSun` 节点身份、位置/朝向/能量/模式及 `shadow_enabled=true` 100% 精确恢复 |
| `PROTECTION_GATE` | **`PASS`** | `godot/` 零差异（474 Blob）、历史工具/证据零差异、19 路径真实档聚合 SHA-256 不变 |
| `GPU_CHANNEL_TIMING` / `ROOT_CAUSE_STATUS` | **`UNKNOWN`** / **`SUSPECTED`** | Metal GPU timer 在 `2,638/2,638` 完整帧均为 `0.0`；不升级 `CONFIRMED` |

---

## 2. 三段原始复算对照（首帧不完整间隔已剔除、转换期已排除）

| 指标 | C1 (`shadow=ON`) | T (`shadow=OFF` 仅诊断) | C2 (`shadow=ON` 恢复) |
|---|---:|---:|---:|
| 排除转换期帧数 / max (ms) | 281 / 19.469 | 298 / 20.501 | 283 / 19.912 |
| 完整帧间隔数 `n` / 精确时长 (s) | 871 / 16.739404 | 900 / 16.583956 | 867 / 16.511385 |
| 精确 FPS / Mean / True Median (ms) | 52.033 / 19.219 / 18.755 | 54.269 / 18.427 / 17.730 | 52.509 / 19.044 / 18.737 |
| P95 Floor / P95 NR / P99 NR (ms) | 24.946 / 24.947 / 26.621 | 23.979 / 23.979 / 26.284 | 24.747 / 24.811 / 25.902 |
| 全窗 `max` / `>33.333` / `>50` / `>100 ms` | **126.229** / 3 / 1 / 1 | **123.048** / 3 / 1 / 1 | **57.407** / 1 / 1 / 0 |
| `tTurn` (ms) / 主事件窗 `[tTurn, tTurn+800]` 帧数 | 11211.0 / 36 | 11133.0 / 39 | 11232.0 / 41 |
| **主事件窗峰值 `primaryMax` (ms)** | **`126.229`** (`idx=605`) | **`123.048`** (`idx=626`) | **`57.407`** (`idx=606`) |
| 峰值时刻姿态 (`yaw°` / `feet XZ`) | `-135.40°` / `(19.01, 7.19)` | `-134.82°` / `(19.05, 7.21)` | `-134.70°` / `(19.13, 7.28)` |
| 峰值帧 `dc` / `tris` / `rCpuMs` *(跨帧偏移)* | 2,171 / 1,996,124 / 1.424 | **1,075 / 918,631** / 1.886 | 2,112 / 1,976,796 / 1.457 |
| 邻近上下文 `[-250,0)` / `(800,1050]` max (ms) | 25.044 / 24.394 | 23.464 / 24.412 | 25.723 / 23.610 |
| Leg 4 直行 `[21.0, 22.8]` `n` / mean (ms) / `dcMean` | 27 / **19.590** / 1,594.9 | 30 / **17.401** / 681.1 | 28 / **19.188** / 1,576.1 |
| `C1↔C2` 直行漂移 / 分块挂卸 / 逐帧阴影一致 | **漂移 `0.402 ms <= 0.5 ms`** / 11 挂 / 100% `true` | — / 0 挂 / 100% `false` | 基准同左 / 0 挂 / 100% `true` |

---

## 3. 工程事实解读与冻结建议（不自动发起新消融或修复）

1. **与正式 `INCONCLUSIVE` 并列的直接实测反例**：尽管因 `C2=57.407 ms < 80 ms` 及 `C1` 早期 11 块分块挂载差而按预注册规则严格判 `INCONCLUSIVE`，但 **`T` 段在 100% 关掉 `WorldSun.shadow_enabled`（306/306 分块稳态、0 挂卸、`dc` 砍半 `2,171→1,075`、`tris` 砍半 `2.00M→0.92M`、Leg 4 直行均值降 `-2.189 ms`）的条件下，仍于完全相同的 Leg 5 `yaw=-134.82°` / `feet=[19.05,-0.32,7.21]` 触发 `123.048 ms` 单帧长帧**（较 `C1 126.229 ms` 仅差 `-2.52%`）。这直接证明：**仅关闭方向光阴影不足以消除 `>100 ms` 折返尖峰**；单纯针对方向光阴影的修复无法根治 `RENDER-TURN-SPIKE-01`。
2. **最终止损与成本收益建议**：
   - 本轮 `DIAG-CAND-01` 授权已彻底耗尽（0 补刷、0 新消融、0 Xcode 安装）。
   - **建议正式冻结公共性能集中治理专项**：继续保留 `RENDER-TURN-SPIKE-01`（P1 OPEN）、`RENDER-JITTER-01`（P0 OPEN/INTERMITTENT）、`POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL` 及整体 **`ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE = HOLD`**，不伪称已修复。
   - **风险与收益**：继续追查百毫秒长帧需要安装完整 Xcode（38 GiB 可用盘逼近 WSL-05 30 GiB 预警线）或大范围重构资产/渲染管线，工程成本高且与当前“猫与海核心品质优先”收益不对称；建议由研发总控外审后交由 **Lance 裁决是否批准有界范围例外**（在维持整体 `HOLD` 前提下，转向不受海面折返阻断的猫品质/商用许可评估或浅礁 60 FPS 水柱光学品质建设）。

---

## 4. 必须继承的门禁与停机

- `ENGINEERING_GATE=HOLD` · `PRODUCT_GATE=HOLD` · `PRODUCTION_GATE=HOLD` · `LANCE_ART_SIGNOFF=NOT_RUN` · `WORKSPACE_GATE=PASS`
- `POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL` · `HISTORICAL_PERF_RENDER_01_QA_STATUS=FAIL`（`23.037 > 23.012 ms`, `max 145.638 ms`, `3 帧 >100 ms`；`24.406 ms` 仅历史 PERF OFF 参照；D1 `108.871 ms` 仅历史诊断）· `TURN_SPIKE_SUBGATE=FAIL` · `RENDER-TURN-SPIKE-01` P1 OPEN · `RENDER-JITTER-01` P0 OPEN/INTERMITTENT · 历史 OA01 FAIL、`LEGACY_SHORE_LOOP_GATE=FAIL`、R01/R02 `APPROVED_SCOPED`、`LONG_THERMAL_E01_10MIN_GATE=NOT_RUN`、`RESOURCE_RESIDENCE_GATE=PARTIAL`、`ENG-12`（退出仍见 7 Texture RID / 5 ObjectDB）、`OP-01..25` 及 `G30-GTM-COMMERCIAL-CAT-LICENSE` P0 发行阻断原样保留。
- 完成第一次许可过滤 GitHub 快照发布及匿名核验后**立即停机**，等待研发总控实际 GitHub 外审。
