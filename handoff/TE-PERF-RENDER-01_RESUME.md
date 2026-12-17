# TE-PERF-RENDER-01｜公共渲染预算与转向卡顿集中治理 · L2 开发第一阶段交接

- **日期**：2026-12-17
- **执行树 / 分支**：唯一正式生产树 `HS09-TE-G20` / `te-g31/home-life`（共享对象库 `HS09-T01.6/.git`，`0` remote，`3` 登记 worktree，`0` 临时 worktree）
- **锁定最终受测生产源码 SHA**：`cba49922210124209b7a5b0041650c387b8e87c7`（锁定后 `godot/` 零改动）
- **前序锁定生产源码 SHA（R02）**：`1f0ebac9226e87ed2738f9582195a9c8bff5e37c`（R01 回退契约与 R02 着色器专门化子项均已正式 `APPROVED_SCOPED` 收口，不启 OA01-R03）
- **前序本地独立 QA HEAD**：`3c3c4929468c060b664d24d7cfb92d0fcce1a898`
- **前序公开父快照 SHA**：`a2ade2b9332ee59d159a8e49c04b0dcd6a17a7eb`
- **会话与分离披露**：Antigravity Gemini 4 Neon (High)，未调用 Astra High 或额外高推理子 Agent；本会话承接自 R02 独立 QA 收口后经上下文压缩开启开发工作，严守开发/独立 QA 分离（本轮 `QA_STATUS=NOT_RUN`，独立定向 QA 留待后续独立干净会话）。

---

## 1. 门禁裁决汇总（全部由原始数据自动复算）

| 门禁项 | 裁决 | 实测依据（锁定源码 `cba49922`） |
|---|---|---|
| `QA_LEVEL` / 本轮 `QA_STATUS` | `L2` / **`NOT_RUN`** | 仅开发第一阶段；前序 OA01 整体 `QA_STATUS=FAIL` 与 `LEGACY_SHORE_LOOP_GATE=FAIL` 永久保留 |
| `SHORT_ATTRIBUTION_GATE` | **`PARTIAL`** | Class 1 `vis_budget` 漂移 `0.000/0.012 ms`、净降 `-1.324 ms` P95；合并 `candidate_aba` 因同进程运行时切换 264 网格 `gi_mode` 引发 `C2` 漂移 `1.781 ms > 0.5 ms`（独立进程正式运行无运行时切换） |
| `SURFACE_PERFORMANCE_GATE (OA01 ON)` | **`FAIL`** | 45 s：`55.187 FPS`（`>=45`），`mean 18.120 ms`，`P95(fl/NR) = 23.037 / 23.037 ms`（较同批 OFF `24.406/24.423 ms` 降 **`-1.369 / -1.386 ms`**，较 R02 `24.455 ms` 降 **`-1.418 ms`**，但仍超 `<=23.012 ms` **`+0.025 ms`**），且含 `3` 帧 `>100 ms` 折返尖峰 |
| `SURFACE_PERFORMANCE_GATE (OA01 OFF)` | **持续 `PASS` / 转向 `FAIL`** | 45 s：`57.827 FPS`，`mean 17.293 ms`，**`P95(fl/NR) = 22.137 / 22.139 ms`**（较 R02 `23.375 ms` 降 **`-1.238 ms`**，低于 `23.012 ms` `-0.875 ms`），但仍有 `2` 帧 `>100 ms`（`max 129.960 ms`） |
| `TURN_SPIKE_SUBGATE` (`RENDER-TURN-SPIKE-01`) | **`FAIL`** | 第 5/9/13 航腿 `yaw ≈ -135°` 折返在 `surface_on` 复现 `135.383 / 145.638 / 115.914 ms`（`surface_off` `119.277 ms`，`surface_oa_off` `129.960 ms`） |
| `REEF_PROTECTION_GATE` | **`PASS`** | 30 s：`59.832 FPS`，`P95 = 19.786 / 19.812 ms`，`max 44.444 ms`（`>50 ms = 0`），17/17 原生玩法与隔离 F5/F9（`schemaVersion=2.1.0, townStory=g33b`）全通 |
| `RAIN_NIGHT_PROTECTION_GATE (30s)` | **`PASS`** | 30 s：`52.411 FPS`，`P95 = 20.473 / 20.478 ms`，`max 24.025 ms`（`>33 ms = 0`），5 投影灯/11 可见灯、炉火/雨丝/猫（`lie_down→sleep`）完好；**仅 30 s 保护，不替代 E01 10 分钟热长测（OP-25 仍 OPEN）** |
| `CROSS_SYSTEM_PROTECTION_GATE` | **`PASS`** | `(3.0, 9.5)` 返岸夹具、`V08` 原泊位登艇/航行 `13.86 m`/复登同艇/`dry_hull`、FFT 远镇暂停 `0`/返海恢复 `+67`、6 张零试用猫实拍对比全通 |
| `REAL_SAVES_19_PATHS_GATE` | **`PASS`** | 19 路径聚合 SHA-256 前后一致：`1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412`（1 存在 / 18 缺席，零改动） |
| `ENGINEERING_GATE` | **`HOLD`** | 海面 OA01 ON P95 触线超 `+0.025 ms` 且 `RENDER-TURN-SPIKE-01` P1 未消除；保留局部持续收益待总控外审与 L3 扩范围审批 |
| `PRODUCT_GATE` / `PRODUCTION_GATE` / `LANCE_ART_SIGNOFF` | **`HOLD`** / **`HOLD`** / **`NOT_RUN`** | 全部既有历史债务、猫商用许可 P0 与 OA01 历史 `FAIL` 原样保留 |

---

## 2. P0 / P1 / P2 有界因果归因与根因表

### 2.1 P0 轻量诊断与双类定向 A/B/A 消融（6/6 短段，零越界）
- **P0 轻量 45 s 基线诊断**（`1f0ebac9`，`nominal`，`exit=0/0`，`2,428` 帧）：`mean 18.822 ms / P95 24.461(fl) 24.464(nr) ms / max 117.210 ms`。关键发现：
  1. 第 5/9/13 航腿折返在固定朝向 `yaw ≈ -135°`、坐标 `[19.0, -0.4, 7.2]` 均复现单帧尖峰（`80.71 / 117.21 / 46.03 ms`），此时分块挂卸 `= 0`、室内挂卸 `= 0`、QA 输入单调无隔帧振荡（`dyaw = -10.1°`），而 `DC` 骤升至 `2,116–2,255`（`PoseA` 场景树审计查出 230 m 外被岬角完全遮挡的 `grocery_harbor` 311 网格/245 投影、`cafe_wharf` 125 网格/64 投影、`CoastalTown` 193 网格与 6 个非小屋 `SpaceBudget` 区域均保持可见；同时 `coast_world_stream` 在海面浮游时因 `in_water = y < wl+0.65` 将 281 块深海海床与水上露头阴影全开）。
  2. 即使东北开阔海面（Leg 2/6/10/14，`DC 210–480`）也呈现 `mean 20.14 ms / P95 25.17 ms` 与每约 `0.56 m` 游动一次 `+5–8 ms` 凸起，恰好对应 `lighting_env.gd` `sdfgi_min_cell_size = 0.14 m` 的 4 格级联滚动步距；静态 GLB 审计查出 `cottage_a87_phase1.glb` 总计 `1,079,567` 三角面中高达 `858,353` 面（`79.5%`）为室内地毯/床品/花瓶/茶具/蕨类等非结构饰品，且与 `cottage_outdoors_a8.json` 的 `1,585` 个室外草木散布实例一并标为 `GI_MODE_STATIC`。
- **Ablation Class 1（`vis_budget`，同进程 3×12.2 s 含第 5 航腿折返，`C1/C2` 漂移 `0.000 ms` mean / `0.012 ms` P95）**：
  - 裁除被岬角遮挡远镇 + 水上深海（`max_y <= -4.5 m`）与水上 G20 露头阴影：`mean 18.880 → 18.084 ms`（**`-0.796 ms`**），`P95 24.586 → 23.262 ms`（**`-1.324 ms`**，`NR -1.335 ms`），`PoseA` 陆岸/小屋/灯塔/浅海折射视觉逐项无丢失。
  - **关键证伪**：微秒级 `_process` 切分证明 `100.16 ms` 折返尖峰中 `gdProcMs = 0.02 ms`、`physMs = 0.56 ms`、`rCpuMs = 1.47 ms`，`100.14 ms` 全在 `RenderingServer::draw()`/GPU 侧，且远镇裁除未消除该尖峰。
- **Ablation Class 2（`sdfgi_off_diag`，`DIAGNOSTIC_ONLY`，同进程 3×12.2 s，漂移 `0.011 ms` mean / `0.267 ms` P95，生产绝不关闭 SDFGI）**：
  - 仅诊断关闭 `sdfgi_enabled`：`mean 18.784 → 17.205 ms`（`-1.579 ms`），**`P95 24.500 → 19.003 ms`（`-5.497 ms`）**，全航腿周期性凸起完全消失；但第 5 航腿 `yaw = -139.9°` 仍出现 `71.72 ms` 单帧尖峰（`drawWait 71.70 ms`）。

### 2.2 因果根因表

| ID | 症状 | 调用链 | 时间相关证据 | 单变量反证 | 可信度 | 可修范围 | 风险 |
|---|---|---|---|---|---|---|---|
| `RC-01` | 全方向持续 P95 超线（含开阔海面 `25.17 ms`）及每 `~0.56 m` `+5–8 ms` 凸起 | `lighting_env.gd` (`sdfgi_min_cell_size=0.14`, 3 级联) + `asset_library.gd::_configure_cottage_subtree` (251 非结构饰品 `GI_MODE_STATIC`) + `world_loader.gd::_mount_outdoors_a8` (1,585 草木散布 `GI_MODE_STATIC`) | P0 凸起间距聚于 `~0.56 m`；GLB 审计 858k 室内软装/饰品全静态体素化 | Class 2 `sdfgi_off_diag` P95 净降 `-5.497 ms`（`24.50 → 19.00 ms`） | `CONFIRMED` | **部分 L2 + 剩余 L3**（L2 仅修正非结构静态 GI 标记，保留 SDFGI） | 低（结构墙/地/顶/柜/窗/地形保持 `GI_MODE_STATIC`，室内外视觉一致） |
| `RC-02` | 海面浮游时向西北提交 500+ 遮挡远镇 DC、281 块不可见深海海床与水上露头阴影入 4 级联 CSM | `world_loader.gd::update_energy_visibility` + `reef_water.gd::update_view` → `coast_world_stream.gd::update_runtime_budget` | P0 审计证实 230 m 外 `grocery_harbor`/`cafe_wharf` 可见、`g20OutcropShadows=True` 且 `visible=306/306` | Class 1 `vis_budget` 零漂移净降 `-0.796 ms` mean / `-1.324 ms` P95，`PoseA` 无可见差异 | `CONFIRMED` | **L2**（`--no-perf-render-01-vis` 物理滞回） | 低（下潜立即全量恢复 306 块与露头阴影） |
| `RC-03` | `RENDER-TURN-SPIKE-01`：第 5/9/13 航腿 `yaw≈-135°~-140°` 单帧 `80–146 ms` 尖峰，次帧同视角即回落 `19–24 ms` | `RenderingServer::draw()` / Metal Forward+ 通道（GDScript `0.02 ms`、物理 `0.5 ms`、`rCpu 1.2–2.1 ms`、分块挂卸 `0`、室内挂卸 `0`） | P0/Class1/Class2/正式三窗均于同朝向复现；Metal GPU 计时 `NOT_AVAILABLE`（`UNKNOWN`） | 证伪非 GDScript/物理/流送/OA01 着色器/远镇裁除/单一 SDFGI（各变量隔离后仍 `71.7–145.6 ms`） | `SUSPECTED_ENGINE_GPU_OR_OCCLUSION_STALL` | **`SCOPE_EXPANSION_REQUIRED`（L3）** | 当前阶段 P1 阻断，维持 `ENGINEERING_GATE=HOLD` |

---

## 3. P3 有界生产施工（锁定 SHA `cba49922210124209b7a5b0041650c387b8e87c7`）

相对 `1f0ebac9` 仅增量改动 5 个生产脚本（`+87 / -10` 行），冻结的 R02 着色器变体、FFT `128×128/2C/30 Hz`、`vertex()`、浮力、`dry_hull`、水柱光学、岸浪、LA01/02/03、`lighting_env.gd`（SDFGI/SSAO/太阳阴影/夜灯参数）、猫、地形碰撞、剧本与存档均**零改动**：

1. **分项 1（`--no-perf-render-01-vis`）**：
   - `godot/scripts/world_loader.gd`：在既有 S2-A `update_energy_visibility` 内增加近海私湾物理滞回（入 `not indoors and x>=11.5 and z>=-16.0`、出 `indoors or x<=9.5 or z<=-22.0`），仅裁除被岬角完全遮挡的 170–240 m 外盐风镇建筑与对应非小屋 `SpaceBudget` 区域，完整保留小屋、灯塔、海岸岩、橄榄树、码头、小艇与自行车。
   - `godot/scripts/reef_water.gd` + `godot/scripts/coast_world_stream.gd`：在既有 G20.1 `update_runtime_budget` 中以物理水线滞回（`water_blend > 0.15 or y < wl+0.08` 入水、`y >= wl+0.12` 出水）区分真实海面浮游与水下潜游：浮游态仅隐藏光学不可见的深海海床（`max_y <= -4.5 m`，100% 保留浅中礁海床供屏幕折射）并关闭冗余水上 G20 露头阴影（与 `reef_water.gd` 既有 `water_blend > 0.4` 阴影契约对齐）；下潜瞬间恢复全量 306 分块、G21 生态与露头阴影。
2. **分项 2（`--no-perf-render-01-gi`）**：
   - `godot/scripts/asset_library.gd` + `godot/scripts/world_loader.gd`：保留 SDFGI 全量开启，将 `cottage_a87_phase1.glb` 内 `251` 个非结构装饰软装网格（`Furniture/Collected/Botanical/A3/A5/A6/A87` 及非结构 `A85` 细件，建筑 `Structure/Land/Joinery/Pergola/Cabinet/Landmark/Sash/shutters` 全保 `GI_MODE_STATIC`）及 `OutdoorsA8` 室外草木散布 `MultiMesh` 由 `GI_MODE_STATIC` 纠正为 `GI_MODE_DYNAMIC`（与 `asset_library.gd:234` 既有植物 GI 规范一致，仍 100% 接收 SDFGI 间接光）。
3. **总回退开关（`--no-perf-render-01`）**：同时关闭上述两项，100% 恢复 R02 `1f0ebac9` 运行时行为（绝不借 `--no-ocean-art-01` 冒充）。

---

## 4. 正式性能与保护结果（全部同锁源码 `cba49922`，M4 Metal Forward+ 1080p Medium FSR2 `0.77` `1478×832` VSync cap60 `nominal` `AC_FULL`）

| 正式运行（独立进程） | 时长 | 帧数 | Avg FPS | Mean (ms) | P50 (ms) | P95 Floor (ms) | P95 NR (ms) | P99 (ms) | Max (ms) | `>23.012` | `>33.3` | `>50` | `>100` | DC 均值/峰 | 热态 / 退出 | 门禁 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|---|---|
| **`surface_on` (PERF ON + OA01 ON)** | 45.77 s | 2,526 | **55.187** | **18.120** | **17.603** | **23.037** | **23.037** | 25.881 | **145.638** | 128 | 8 | 6 | **3** | 501 / 1,766 | `nominal` / `0,0` | **`FAIL`**（P95 `+0.025 ms` + 3 帧 `>100 ms`） |
| `surface_off` (PERF OFF + OA01 ON 对照) | 45.69 s | 2,435 | 53.289 | 18.766 | 18.360 | 24.406 | 24.423 | 26.227 | 119.277 | 215 | 7 | 2 | 1 | 672 / 2,253 | `nominal` / `0,0` | 对照（`FAIL`） |
| **`surface_oa_off` (PERF ON + OA01 OFF)** | 45.77 s | 2,647 | **57.827** | **17.293** | **16.750** | **22.137** | **22.139** | 24.322 | **129.960** | 65 | 7 | 4 | **2** | 502 / 1,730 | `nominal` / `0,0` | 持续 **PASS** / 转向 **`FAIL`** |
| **`reef_on` (PERF ON + OA01 ON)** | 30.82 s | 1,844 | **59.832** | 16.713 | 16.684 | **19.786** | **19.812** | 21.545 | 44.444 | 7 | 4 | 0 | 0 | 350 / 499 | `nominal` / `0,0` | **`PASS`** |
| **`rain_night_on` (PERF ON + OA01 ON 30s)** | 30.66 s | 1,607 | **52.411** | 19.080 | 18.966 | **20.473** | **20.478** | 21.098 | **24.025** | 1 | 0 | 0 | 0 | 1,073 / 1,100 | `nominal` / `0,0` | **`PASS`**（30s 保护） |
| *`rain_night_on_invalid_neg`（保留负样本）* | 30.61 s | 1,568 | *51.217* | *19.525* | *19.356* | *21.055* | *21.060* | *24.015* | *63.130* | *22* | *3* | *1* | *0* | — | `nominal` / `1,0` | **技术无效**（`t=26.4 s` 暂停菜单弹出，已用 1/1 补跑） |

- **GPU 计时声明**：Godot 4.7.2 Metal `viewport_get_measured_render_time_gpu` 恒返回 `0.0`（`NOT_AVAILABLE`），全部按 `UNKNOWN` 记录，不解释为 `0 ms`。
- **净收益结论**：在独立进程同批实测下，本轮两项 L2 公共预算优化在零降画质、零损生态、零改冻结系统前提下带来 **`+1.898 FPS`、`-0.646 ms` mean、`-1.369(fl) / -1.386(nr) ms` P95、`-40.5%` 超线帧（`215 → 128`）**，并将 `OA01 OFF` 公共历史路径 P95 压至 `22.137 ms`（首次过线 `-0.875 ms`）；`OA01 ON` P95 由 `24.455 ms` 压至 `23.037 ms`（仅差 `0.025 ms`），但仍严格触线未过且 `RENDER-TURN-SPIKE-01` 仍未消除。

---

## 5. 缺陷分账与 L3 扩范围最小提案（`SCOPE_EXPANSION_REQUIRED`）

- **缺陷分账**：新增登记 **`RENDER-TURN-SPIKE-01`（当前阶段 P1 阻断，OPEN）**，关联历史 **`RENDER-JITTER-01`（P0，OPEN/INTERMITTENT）**；不认定同一根因，不关闭或降级原 P0。全部历史债务（`PERF-THERMAL-01 / OP-25`、`ENG-12` 退出 7 Texture RID / 5 ObjectDB、`SEA-01-LIFECYCLE-EQUIV`、`OUT-05`、`REEF-OPTICS`、`OP-11/14/16/17/25`、`G30-GTM-COMMERCIAL-CAT-LICENSE` P0、原 OA01 `QA_STATUS=FAIL`、`LEGACY_SHORE_LOOP_GATE=FAIL`）原样保留。
- **L3 最小扩范围提案（待审批，未实施）**：
  1. 使用 Xcode Metal System Trace / Instruments 对 `yaw ≈ -135°` 单帧 `115–145 ms` 尖峰做真实 GPU/驱动级剖析，重点隔离 `SpaceBudget` Embree 软件遮挡光栅化、`cottage_a87_phase1.glb` 1.08M 面室内未分级 LOD 资产（`library braided dining rug` 100k 面等）及 `WorldSun` 4 级联 CSM 视锥突变。
  2. 为远海开阔水域评估资产/室内距离流式或建筑级代理 LOD 与可信 SDFGI 级联预算方案（以在不关闭 SDFGI 的前提下将 `OA01 ON` 45 s P95 稳定压至 `<= 21.5 ms` 并消除 `>100 ms` 折返尖峰）。

---

## 6. 证据索引

- [总索引](evidence/perf-render-01/index.json) · [门禁](evidence/perf-render-01/gates.json) · [归因与根因表](evidence/perf-render-01/attribution.json) · [转向长帧事件](evidence/perf-render-01/turn-events.json) · [正式性能汇总](evidence/perf-render-01/performance.json) · [保护与视觉清点](evidence/perf-render-01/protection.json)
- 视觉对照（6 张公开许可安全 JPEG，全部经人工目视复核零试用猫）：`media/{surface_poseA_on,surface_poseA_off,indoor_cottage_day_on,indoor_cottage_day_off,reef_underwater_on,rain_night_window_on}.jpg`
- 原始遥测压缩包（10 组，含全部 P0/消融/候选短窗/正式窗与保留负样本）：`raw/*.json.gz`
- 工具脚本：`tools/godot/perf_render_01/{p0_diag.gd,ablation.gd,formal_perf.gd,run_perf.sh,build_evidence.py}`

---

## 7. HOLD 状态独立 L2 定向 QA 复验与勘误（2026-12-17 · 零生产改动复验 `cba49922`）

- **独立性披露**：干净独立 Antigravity Gemini 4 Neon (High) 会话（零前序开发上下文、未用 Astra High 或额外高推理子 Agent；披露同模型家族限制，未用 Codex Medium）。严格零改动生产源码（`cba49922`）、资产、场景、着色器、历史工具、历史证据及真实存档。
- **预算执行**：`3/3` 独立进程、`3/3` 约 `12.2 s` 短性能段、`0` 次正式 `45/30 s` 重跑、`0` 次 10 min 长测、`0` 次关 SDFGI、`1/1` 技术性启动补跑（`p1_parse_err_neg`，`qa_runner.gd` 类型推断语法错于启动前退出 `1`，零计时帧，原件保留）。
- **新增分项门禁与处置建议**：
  - `VISIBILITY_QA = FAIL` → **VIS 分项建议 `REVERT_RECOMMENDED`**：实机近相位第一人称对照（`dt = 0.183–0.193 s`）证实两项直接可见 P1 回归：(1) **P1-VIS-01** 离岸船高 `(55.0, 1.85, -14.0)` 与近边界 `(28.0, 1.85, -15.5)`（均在 `x>=11.5, z>=-16.0` 内）将地平线清晰可见的盐风镇屋顶群（`23` 座建筑 + 咖啡馆/杂货铺）、整个 `NorthHeadlandUpland` 山体与岬角橄榄树整片裁除，留空中悬空道路线并在跨 `z=-22` 时整片弹出；(2) **P1-VIS-02** `_above_water_far` 下调至 `wl+0.12`（`0.154 m`）在正常海面浮游（`y=0.177–0.384 m`）时无差别隐藏全部 `35–36` 块 `G21Life` 与 `28–33` 露头投影，浅水实拍 `(39.5, 0.35, 11.0)` 证实 2 只活体浅滩招潮蟹（`tile (0,1)`）在清澈浅水中凭空消失，且 `wl+0.05..0.12` 滞回带落入波浪起伏区。
  - `GI_CONTRIBUTION_QA = FAIL` → **GI 分项建议 `REVERT_RECOMMENDED`**：全量 GLB 与运行期核验查出 `251` 降级网格（实际 `616,975` 面，非 `858,353`）误筛 `5` 个 `A85 | retained Sash` 窗框、整套壁炉火膛/过梁/石饰/炉膛砖与两段厨房台面，`OutdoorsA8` 实为 `12` MultiMesh / `1,587` 实例（非 `13` / `1,585`）且误含 `153` 个岩块/石阶实例（`steps=1, ledge=31, weathered=121`）。独立启动级真实室内（`is_player_indoors=true`，95–130 帧等待）对照证实 SDFGI 遮挡丢失致雨夜壁炉亮度 `+124%`（`meanLum 26.18→58.63`, `MAD 31.36/255`, `87.5%` 像素偏差 `>15/255`）、日间 `+31%`、卧室 `+57%`（开发原 `indoor_cottage_day` 机位在南墙外且仅等 16 帧，不能证明室内等价）。
  - `GI_INCREMENTAL_COST_QA = PASS_SCOPED_DIAGNOSTIC_ONLY`：固定 `VIS=ON` 三独立进程启动级括号（`P1 GI_OFF_1: 55.566 / 17.997 / P95 23.255(fl) 23.256(nr)` → `P2 GI_ON: 56.031 / 17.847 / P95 22.814(fl&nr)` → `P3 GI_OFF_2: 55.983 / 17.863 / P95 23.179(fl) 23.199(nr)`，跨进程漂移 `-0.134 / -0.076 ms <= 0.5 ms`，全 `nominal + AC_FULL / exit=0,0`）测得 GI 单项净变化仅 **`-0.083 ms` mean / `-0.403(fl) -0.413(nr) ms` P95（`+0.257 FPS`）**，短诊断不代正式门禁，GPU 计时 `UNKNOWN`。
  - `PERF_ROLLBACK_QA = PASS_SCOPED`：静态核验全部开关及 R02 着色器/画质不变，实机核验 `--no-perf-render-01-gi` 与运行期全 OFF 完整恢复；披露 `--no-s2a-energy-opt` 仅阻断远镇 VIS 半段而不阻断水线 VIS 半段。
  - `PROTECTION_QA = PASS_SCOPED`：19 路径真实存档指纹前后一致（`1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412`）；R02 `(3.0, 9.5)` 返岸 PASS（`0.5576 m`）；隔离 `F5/F9`（`schemaVersion=2.1.0, townStory=g33b`）保持 `251/251` 有效引用（静态指出 `clear_world()` 未清空 `_perf_gi_demoted_meshes`）。
- **QA-0 勘误与 L3 审查**：修正 `drawWaitMs` 为残差而非 GPU 实测、`RENDER-TURN-SPIKE-01` 根因仍 `UNKNOWN/SUSPECTED`；核验本机未安装 `/Applications/Xcode.app`（`xctrace` 退出码 `1`，`/usr/bin/sample` 可用），L3 提案须先补齐平台 Trace 条件或改走单变量可逆诊断（`occlusion` 或 `CSM/几何提交` 择一）。**L3 未获授权、未执行。**
- **整体门禁维持**：`PERF_RENDER_01_INDEPENDENT_QA_STATUS=FAIL`、`QA_STATUS=FAIL`、`SURFACE_PERFORMANCE_GATE_OA01_ON=FAIL`、`TURN_SPIKE_SUBGATE=FAIL`、`ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE=HOLD`、`LANCE_ART_SIGNOFF=NOT_RUN`、`WORKSPACE_GATE=PASS`（根占 `14 GiB` / 可用 `37 GiB` / `0` 临时树）。
- **独立 QA 证据**：[独立报告](evidence/perf-render-01-qa/report.md) · [门禁](evidence/perf-render-01-qa/gates.json) · [QA-0 勘误](evidence/perf-render-01-qa/errata-and-qa0.json) · [VIS 与回退](evidence/perf-render-01-qa/visibility-and-rollback.json) · [GI 审计与三进程归因](evidence/perf-render-01-qa/gi-audit-and-attribution.json) · [251 降级全名单](evidence/perf-render-01-qa/gi-demoted-meshes-full.json) · [L3 审查](evidence/perf-render-01-qa/turn-and-l3-review.json) · [索引](evidence/perf-render-01-qa/index.json)
