# TE-PERF-RENDER-01｜HOLD 状态独立 L2 定向 QA 报告

- **日期**：2026-12-17
- **执行角色与独立性披露**：独立干净 Antigravity Gemini 4 Neon (High) 会话（零前序开发上下文、未调用 Astra High 或额外高推理子 Agent；披露同模型家族限制，未用 Codex Medium）。
- **唯一正式生产树 / 分支**：`HS09-TE-G20` / `te-g31/home-life`（共享对象库 `HS09-T01.6/.git`，`0` remote，`3` 登记 worktree，`0` 临时 worktree）
- **锁定受测生产源码 SHA**：`cba49922210124209b7a5b0041650c387b8e87c7`（本轮零改动 `godot/`、历史工具、历史证据及真实存档）
- **开发本地交接 HEAD / 第一阶段公开快照**：`47796fc33dd4897b00b54f90b0fb4d8582e37ed8` / `20c390969d2ba5e833ad8a2a828b637016621c8c`（父公开快照 `a2ade2b9332ee59d159a8e49c04b0dcd6a17a7eb`；前序 R02 锁定源码 `1f0ebac9226e87ed2738f9582195a9c8bff5e37c`）
- **执行预算遵守**：独立游戏进程 **`3/3`**、短性能段 **`3/3`（每段 `12.2 s`）**、正式 `45 s / 30 s` 重跑 **`0`**、10 分钟长测 **`0`**、关 SDFGI 运行 **`0`**、技术性启动补跑 **`1/1`**（`p1_parse_err_neg`：`qa_runner.gd` 类型推断语法错于启动前退出 `1`，零计时帧，原件已保留）。

---

## 1. 分项门禁裁决与分项处置建议

| 门禁 / 分项 | 独立 QA 裁决 | 依据摘要 |
|---|---|---|
| **`VISIBILITY_QA`** | **`FAIL`** | 实机近相位第一人称对照证实两项直接可见 P1 回归：(1) 离岸/船上（`x>=11.5, z>=-16.0`）可见的盐风镇屋顶天际线、`NorthHeadlandUpland` 山体与岬角橄榄树被整片裁除并留悬空道路线；(2) 海面浮游态 `_above_water_far` 下调至 `wl+0.12` 导致浅水折射下清晰可见的 `G21Life` 招潮蟹/浅海草与 Near 露头阴影全被隐藏 |
| **`GI_CONTRIBUTION_QA`** | **`FAIL`** | 静态+实机证实 `cat_tok` 误筛 `5` 个 `A85 \| retained Sash` 窗框、整套壁炉火膛/过梁/石饰/炉膛砖、两段厨房台面及 `OutdoorsA8` `153` 个岩块/石阶实例；独立启动级真实室内（`is_player_indoors=true`）实拍证实 SDFGI 遮挡丢失引发大幅未签收光照漂移（雨夜壁炉 `+124%` 亮度 / `MAD 31.36/255`，日间 `+31%`，卧室 `+57%`） |
| **`GI_INCREMENTAL_COST_QA`** | **`PASS_SCOPED_DIAGNOSTIC_ONLY`** | 固定 `VIS=ON` 三独立进程启动级括号（`GI_OFF_1 → GI_ON → GI_OFF_2`，漂移 `-0.134/-0.076 ms <= 0.5 ms`）测得 GI 单项仅 **`-0.083 ms` mean / `-0.403(fl) -0.413(nr) ms` P95（`+0.257 FPS`）**，仅短诊断不代正式门禁，GPU 通道 `UNKNOWN` |
| **`PERF_ROLLBACK_QA`** | **`PASS_SCOPED`** | 静态核验全部 flag 绑定及 R02 着色器/画质不变；实机核验 `--no-perf-render-01-gi` 与运行期全 OFF 恢复；披露 `--no-s2a-energy-opt` 仅阻断远镇 VIS 半段而不阻断水线 VIS 半段的非对称耦合；其余组合在 3 进程预算内以静态证明 |
| **`PROTECTION_QA`** | **`PASS_SCOPED`** | 19 路径真实存档指纹前后一致（`1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412`，1 存在/18 缺席）；R02 `(3.0, 9.5)` 返岸夹具 PASS（`0.5576 m`）；隔离 `F5/F9`（`schemaVersion=2.1.0, townStory=g33b`）通过；继承开发 V08/FFT/17-17 浅礁；10 分钟热长测 `NOT_RUN`，资源常驻 `PARTIAL` |
| **VIS 分项建议** | **`REVERT_RECOMMENDED`** | 建议撤回/禁用当前 VIS 实现；后续仅可在审批后拆分为“不隐藏浅水 `G21Life` 且避开波浪抖动带的纯深海海床裁剪”与“经海拔/视线实证绝不裁除可见天际线与山体的远景策略” |
| **GI 分项建议** | **`REVERT_RECOMMENDED`** | 建议撤回当前 `GI_MODE_STATIC→DYNAMIC` 批改：仅换取 `-0.083 ms` mean / `-0.403 ms` P95 微弱收益，却造成结构/壁炉/窗框/岩块误筛与 `+31%..+124%` 未签收室内光照破坏 |
| **整体门禁（原样维持）** | **`QA_STATUS=FAIL` · `ENGINEERING/PRODUCT/PRODUCTION=HOLD`** | 继承正式海面 OA01 ON **`FAIL`（`55.187 FPS / P95 23.037 ms > 23.012 ms`，`128` 超预算帧，`3` 帧 `>100 ms`，`max 145.638 ms`）** 与 `TURN_SPIKE_SUBGATE=FAIL`；保留全部历史质量债与 `LANCE_ART_SIGNOFF=NOT_RUN`；不启 L3 |

---

## 2. QA-0 继承数据核验与开发口径勘误

离线直接复算 `handoff/evidence/perf-render-01/raw/*.json.gz` 全部 10 份原始包，五段有效正式窗热态均为 `nominal`、退出 `0/0`、`timerGpuMs` 全 `0.0`（`UNKNOWN`），数值与总控外审完全一致，并固化以下 5 项勘误（详见 [errata-and-qa0.json](errata-and-qa0.json)）：

1. **`drawWaitMs` 是残差而非 GPU 独占实测**：`ablation.gd:44-75` 中 `gdProcMs` 仅量测 `process_frame` 到 `call_deferred` 间隔（非全脚本执行时间），`drawWaitMs = max(0, wallMs - prev_gd)` 为未归因墙钟残差，混含 CPU/渲染线程/驱动提交/同步/VSync 与 GPU 耗时；Metal GPU timer 恒 `0/NA` 必须记 `UNKNOWN`。
2. **消融与候选短窗边界**：Class 1 `vis_budget`（`-1.324 ms` P95）同时隐藏远镇、建筑、SpaceBudget、深海、Near 阴影与 `G21Life`，无法拆分单组归因；`candidate_aba` 同进程热切 264 网格后漂移 `+1.781 ms` mean / `+2.689 ms` P95（`PARTIAL`），禁止用于宣称稳态 GI 收益。
3. **开发 `indoor_cottage_day` 实拍机位在屋外**：开发机位 `(-2.6, 4.15, 1.2)` 位于小屋南墙外（室内 `Z ∈ [-7.45, 0.08]`）且仅等 16 帧，不足以证明室内 GI 等价。
4. **GI 受影响对象精确盘点勘误**：实测 `cottage_a87_phase1.glb` 新增降级为 **`251` 网格 / `616,975` 三角面（`57.15%`）**（非 `858,353` 面），且误含 `5` 个 `A85 | retained Sash` 窗框、整套壁炉火膛/过梁/石饰及厨房台面；`OutdoorsA8` 实为 **`12` 个 MultiMesh / `1,587` 实例**（非 `13` / `1,585`），其中 **`153` 个为海岸岩块/石阶**（`steps=1, ledge=31, weathered=121`）。
5. **转向尖峰根因仍 `UNKNOWN/SUSPECTED`**：`surface_on` 3 帧 `>100 ms`（`135.383 / 145.638 / 115.914 ms`）较 `surface_off` 1 帧（`119.277 ms`）更差，单批不足以断定新增因果回归，但未达 25% 改善目标，未排除 CPU/提交/同步路径，`TURN_SPIKE_SUBGATE=FAIL` 原样保留。

---

## 3. QA-A 可见性边界与回退核查（`VISIBILITY_QA=FAIL` · `PERF_ROLLBACK_QA=PASS_SCOPED`）

在 Process 2（滞回矩阵 + R02 返岸）与 Process 3 计时外（5 机位近相位 `dt=0.183–0.217 s` VIS ON vs OFF 实拍）中实测（详见 [visibility-and-rollback.json](visibility-and-rollback.json)）：

1. **P1-VIS-01（误裁可见远镇天际线、山体与橄榄树）**：
   - 离岸船高机位 `(55.0, 1.85, -14.0)`（位于 `x>=11.5, z>=-16.0` 裁剪区内，`dt=0.185 s`，`DC 690 → 267`）：`VIS=OFF` 地平线清晰可见盐风镇红/蓝/米色屋顶群、`NorthHeadlandUpland` 整个北岬角山体与树丛；`VIS=ON` 将 `23` 座镇区建筑、`upland`、`coastal_cafe_01`、`coastal_grocery_01` 及 `7` 个 `SpaceBudget` 区域全部隐藏，山体与镇区消失并在空中留下悬空道路细线（[VIS OFF](media/qa_vis_offshore_to_town_vis_off.jpg) vs [VIS ON](media/qa_vis_offshore_to_town_vis_on.jpg)）。
   - 近边界机位 `(28.0, 1.85, -15.5)`（`dt=0.193 s`，紧邻灯塔与泊位）：`VIS=ON` 同样裁除灯塔旁可见山体与橄榄树林，跨 `z=-22.0` 时整片弹出。
2. **P1-VIS-02（海面浮游误裁可见浅水 `G21Life` 与露头阴影）**：
   - `coast_world_stream.gd:356-360` 将 `_above_water_far` 下调至 `wl+0.12`（`0.154 m`），`_apply_tile_visibility:390` 在 `_above_water_far=true` 时无差别隐藏全部 `35–36` 个 `G21Life`（不限深海）并关闭 `28–33` 个 Near 露头投影。
   - 浅礁浮游实拍 `(39.5, 0.35, 11.0)`（`dt=0.183 s`，`MAD=20.165/255`，`tile (0,1)` `max_y=-0.234 m`）：`VIS=OFF` 清澈浅水折射下清晰可见 2 只带阴影的活体招潮蟹与浅水海草；`VIS=ON` 下 2 只蟹与全部 `G21Life` 凭空消失（[VIS OFF](media/qa_vis_shallow_refract_vis_off.jpg) vs [VIS ON](media/qa_vis_shallow_refract_vis_on.jpg)）。且 `wl+0.05..0.12` 滞回带落入真实海浪上下起伏区间。
3. **滞回、返岸与回退**：`x=9.5/11.5`、`z=-22/-16` 与垂直滞回逻辑按代码触发；小屋窗景（`vis_cottage_window`）与私湾近岸（`vis_boat_to_shore`）未见私湾岸线截断；R02 `(3.0, 9.5)` 返岸 PASS（`finalDistXZ=0.5576 m`，下潜恢复 `306/306` 块、`36/36` G21Life、`33` 投影，返岸恢复 `offshoreTownCull=False`）；运行期全 OFF 完整恢复全部节点与静态 GI。披露耦合：`--no-s2a-energy-opt` 仅旁路 `world_loader` 远镇裁剪而不旁路 `reef_water/coast_world_stream` 水线裁剪。

---

## 4. QA-B GI 单项收益与真实室内光照核查（`GI_CONTRIBUTION_QA=FAIL` · `GI_INCREMENTAL_COST_QA=PASS_SCOPED_DIAGNOSTIC_ONLY`）

1. **三进程独立启动级 GI 归因（固定 `VIS=ON`，零同进程热切，全 `nominal + AC_FULL`，`exit=0/0`，详见 [gi-audit-and-attribution.json](gi-audit-and-attribution.json)）**：

| 独立进程 | 启动 GI | 帧数 | Avg FPS | Mean (ms) | P50 (ms) | P95 Floor (ms) | P95 NR (ms) | Max (ms) | `>23.012` | DC 均值/峰 | GPU Timer |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
| `P1 (p1_gi_off_1)` | `OFF` | 686 | 55.566 | 17.997 | 17.575 | 23.255 | 23.256 | 96.673 | 40 | 546.9 / 1664 | `UNKNOWN` |
| `P2 (p2_gi_on)` | `ON` | 693 | 56.031 | 17.847 | 17.524 | 22.814 | 22.814 | 45.148 | 29 | 556.5 / 1644 | `UNKNOWN` |
| `P3 (p3_gi_off_2)` | `OFF` | 693 | 55.983 | 17.863 | 17.488 | 23.179 | 23.199 | 54.087 | 38 | 545.9 / 1675 | `UNKNOWN` |

- **跨进程首尾漂移（`P3 − P1`）**：`mean -0.134 ms` / `P95 -0.076(fl) / -0.057(nr) ms`（`<= 0.5 ms` 有效）。
- **GI 单项净变化（`P2 − avg(P1, P3)`）**：**`mean -0.083 ms`（`+0.256 FPS`），`P95 -0.403(fl) / -0.413(nr) ms`**。短诊断仅作归因参考，不替代 45 s 正式验收。

2. **真实室内日间与雨夜光照对照（`is_player_indoors=true`，独立启动 GI，95–130 帧稳定等待）**：
   - **雨夜壁炉/餐厅**（[GI OFF](media/qa_indoor_hearth_rain_night_gi_off.jpg) vs [GI ON](media/qa_indoor_hearth_rain_night_gi_on.jpg)）：`meanLum 26.18 → 58.63`（**`+124.0%`**），`MAD = 31.362/255`，**`87.48%`** 像素偏差 `>15/255`。因壁炉火膛（`firebrick returns / charcoal cavity / hearth lintel / fireplace dressing`）与餐桌吊灯罩被降级为 `GI_MODE_DYNAMIC`，SDFGI 体素遮挡失效，炉火与吊灯光穿透火膛/灯罩漫射至整面墙与屋梁，彻底破坏已校准雨夜暗调氛围。
   - **日间壁炉/餐厅**（[GI OFF](media/qa_indoor_hearth_day_gi_off.jpg) vs [GI ON](media/qa_indoor_hearth_day_gi_on.jpg)）：`meanLum 67.15 → 87.73`（**`+30.6%`**），`MAD = 20.512/255`，`81.90%` 像素偏差 `>15/255`。
   - **日间卧室 / 雨夜客厅（本地记录，客厅底边见试用猫耳尖故不公开图片）**：卧室 `meanLum 26.25 → 41.12`（`+56.7%`，`MAD 14.626/255`）；雨夜客厅 `41.97 → 63.99`（`+52.5%`，`MAD 21.747/255`）；室外草木岩块日间仅 `+1.71`（`MAD 7.449/255`），反证剧烈漂移确实源于室内 SDFGI 遮挡与贡献被移出。
   - **GI 作用域实证**：仅 `SDFGI` 启用（3 级联、`min_cell_size=0.14`、`use_occlusion=true`、`bounce_feedback=0.66`）；`3` 个 `VoxelGI` 节点均 `visible=false / hasData=false`；`4` 个 `ReflectionProbe` 为 `UPDATE_ONCE + AMBIENT_DISABLED`（仅镜面反射）。
   - **保存/恢复与引用有界**：同世界 `F5/F9` 隔离存档保持 `251/251` 有效引用（`schemaVersion=2.1.0, townStory=g33b`），静态审出 `world_loader.clear_world()` 未清空 `library._perf_gi_demoted_meshes`，跨世界重挂会累积失效引用。

---

## 5. QA-C 转向证据与 L3 最小提案审查（未授权、未执行）

- **平台工具实核**：本机未安装 `/Applications/Xcode.app`（`xcode-select` 指向 `/Library/Developer/CommandLineTools`，`xctrace` 退出码 `1`），故开发 L3 提案第 1 项“立即跑 Xcode Metal System Trace”当前**不可直接执行**；`/usr/bin/sample` 用户态 CPU/渲染线程采样器可用（详见 [turn-and-l3-review.json](turn-and-l3-review.json)）。
- **最小 L3 下一步诊断建议（须总控与 Lance 批准后方可实施）**：
  1. **首选一次同路线真实 Trace**：安装/授权 Xcode 后在 Leg 4→5 `yaw≈-135°` 折返做单次受监督 Metal System Trace + Time Profiler；若暂不装 Xcode，先做单次 `/usr/bin/sample` CPU/render-thread 栈采样分离主线程/渲染线程/驱动提交与 GPU 停顿（缺测 GPU 计数器绝不造数）。
  2. **备选可逆单变量诊断（每次仅选一项，严禁组合）**：(A) `SpaceBudget` 软件遮挡光栅化单变量 `A/B/A`（仅切 `viewport.use_occlusion_culling`）；或 (B) `WorldSun` CSM 视锥/单组高面室内几何提交单变量 `A/B/A`。严禁以关 SDFGI、降阴影、降分辨率、隐藏可见生态、压低帧率上限或改测试路线规避尖峰。

---

## 6. 证据索引与工作区治理

- [门禁裁决](gates.json) · [QA-0 与勘误](errata-and-qa0.json) · [VIS 与回退审计](visibility-and-rollback.json) · [GI 审计与三进程归因](gi-audit-and-attribution.json) · [251 降级网格全名单](gi-demoted-meshes-full.json) · [静态全量摘要](static-audit-summary.json) · [QA-C 与 L3 审查](turn-and-l3-review.json) · [索引](index.json)
- 原始遥测压缩包（含 1/1 启动解析负样本）：`raw/{p1_gi_off_1,p2_gi_on,p3_gi_off_2,p1_parse_err_neg}.json.gz`
- 公开视觉对照（8 张均经人工目视确认零试用猫）：`media/{qa_vis_offshore_to_town_vis_off,qa_vis_offshore_to_town_vis_on,qa_vis_shallow_refract_vis_off,qa_vis_shallow_refract_vis_on,qa_indoor_hearth_rain_night_gi_off,qa_indoor_hearth_rain_night_gi_on,qa_indoor_hearth_day_gi_off,qa_indoor_hearth_day_gi_on}.jpg`
- 独立 QA 工具：`tools/godot/perf_render_01_qa/{static_audit.py,qa_runner.gd,run_qa.sh,build_qa_evidence.py}`
