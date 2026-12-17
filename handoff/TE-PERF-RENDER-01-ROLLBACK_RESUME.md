# TE-PERF-RENDER-01-ROLLBACK｜VIS / GI 双项受控撤回 · L2 开发第一阶段交接

- **日期**：2026-12-17
- **执行树 / 分支**：唯一正式生产树 `/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20` / `te-g31/home-life`（共享对象库 `HS09-T01.6/.git`，`0` remote，`3` 登记 worktree，`0` 临时 worktree，根占 `14 GiB` / Mac 可用 `37 GiB`，公开镜像 `../.hs09-github-snapshot`，归档 `../_ARCHIVE`）
- **锁定新受测生产源码 SHA**：`b58ff448c307ac7fa614f312c768b80d82def9f4`（本轮交接提交与该 SHA 的 `godot/` 零差异）
- **目标行为参照（前序 R02 生产源码）**：`1f0ebac9226e87ed2738f9582195a9c8bff5e37c`（`godot/` Git 树哈希同为 `dd938212d912b6078f36865830dc282142431ffd`，474/474 Blob 逐字节一致）
- **已撤回失败候选生产源码 SHA**：`cba49922210124209b7a5b0041650c387b8e87c7`
- **前序本地独立 QA HEAD / 公开父快照 SHA**：`c8783b50b4f9e25a5fccd815c2530376c560c602` / `b56e98ed5bc7052f19cadb045b648e7ea64cc8ea`
- **会话与预算披露**：Antigravity Gemini 4 Neon (High)，未调用 Astra High 或额外高推理子 Agent；有效游戏进程 **`1/1`**、技术补跑 **`0/1`**（另有 `1` 次启动前监督拒收 `perf-render-01-rb-dev.EsEyc8tC`，因 `saves_before.json` 初次写入了运行目录被 `thermal_supervisor.py` 严格拦截，0 次 Godot 启动，原件保留）、正式 `45/30 s` 性能重跑 **`0`**、10 分钟热测 **`0`**、关 SDFGI **`0`**、L3 采样 **`0`**。**未自行启动独立 QA 或任何后续阶段。**

---

## 1. 反向补丁与源码等价性（`ROLLBACK_SOURCE_EQUIVALENCE_GATE=PASS_SCOPED`）

1. 核验 `git diff --name-status 1f0ebac9226e87ed2738f9582195a9c8bff5e37c cba49922210124209b7a5b0041650c387b8e87c7 -- godot/` 确为预期 5 个脚本（`+87/-10`），检查完整 diff 确认无应保留的非 VIS/GI 生产变更。
2. 构造二进制前向增量并在唯一临时目录通过 `git apply -R --check` 后安全执行 `git apply -R`，仅反向改动 5 个生产脚本（`+10/-87`），锁定提交 `b58ff448c307ac7fa614f312c768b80d82def9f4`：
   - `godot/scripts/asset_library.gd`（移除 `perf_render_01_gi_enabled`、`_perf_gi_demoted_meshes`、`is_non_structural_prop` 批改及运行期切换，消除 `_perf_gi_demoted_meshes` 生命周期引用风险）
   - `godot/scripts/coast_world_stream.gd`（移除 `perf_render_01_vis_enabled` 与 `wl+0.05/0.12` 低水线裁剪，恢复原 `wl+0.65/1.15` 滞回）
   - `godot/scripts/main.gd`（移除 `--no-perf-render-01*` 解析与绑定）
   - `godot/scripts/reef_water.gd`（移除 `perf_render_01_vis_enabled`、`set_perf_render_01_vis_runtime` 及 `wl+0.08` 低水线判据，消除与 S2-A 开关的非对称耦合）
   - `godot/scripts/world_loader.gd`（移除 `_perf_offshore_town_cull` 近海远镇半平面裁剪、`OutdoorsA8` GI 降级及 `set_perf_render_01_runtime`）
3. 静态与运行期双重核验：
   - `git diff --exit-code 1f0ebac9226e87ed2738f9582195a9c8bff5e37c b58ff448c307ac7fa614f312c768b80d82def9f4 -- godot/` 退出码 `0`；未跟踪生产文件 `0`；474/474 Blob 树哈希完全一致（`dd938212d912b6078f36865830dc282142431ffd`）。
   - `git grep` 在 `godot/` 内对 `perf_render_01`、`_perf_gi_demoted_meshes`、`_perf_offshore_town_cull` 返回 `0` 命中；运行期 Manifest 核验 9/9 候选属性/方法均真实不存在。
   - 保留 R01/R02 着色器变体、S2-A/S2-B、G20.1、海洋画质/FFT、全部历史合法 `DYNAMIC` 物体、历史诊断工具（`perf_render_01` 与 `perf_render_01_qa` 原件未改，仅适用旧 SHA）、原始数据与历史质量债。

---

## 2. 单进程受监督定向开发自测（RB-A / RB-B / RB-C / RB-D）

通过规范全栈入口 `tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run` 在正常生产默认参数下运行唯一有效进程（`gamePid=92109`，`loggerPid=92111`，`loggerExit=0`，10/10 采样 `nominal` + `AC_FULL`，`pmsetThermWarn=false`，`runtimeManifestErrors=[]`，未传任何 `--no-perf-render-01*` 开关）：

- **诚实披露原始退出码**：单进程 `gameExit=1` 仅源于自测脚本 `verify_rollback.gd` 中两处过于严苛的硬编码断言（将 `town` 装载经 `world_loader.gd:370-374` 剔除 4 个旧远景网格后的实际 `324 STATIC` 误写为原始 GLB 的 `328`，并在日间关灯态重判 `is_emissive`）；进程内全部 RB-A/B/C/D 实测数据、5 张 `player.camera` 截图、20/20 关键遮挡件、12/12 `OutdoorsA8` MultiMesh、隔离 `F5/F9` 与 R02 `(3.0, 9.5)` 返岸均已完整落盘，按 PF2.0 差异继承离线复算，不额外消耗第二个游戏进程。

| 检查 | 门禁 | 实测证据（锁定生产 SHA `b58ff448`，默认生产启动） |
|---|---|---|
| **RB-A 远景** | `ROLLBACK_VIS_TOWN_GATE=PASS_SCOPED` | 离岸 `(55, 1.85, -14)`（[rb_offshore_to_town.jpg](evidence/perf-render-01-rollback/media/rb_offshore_to_town.jpg)）、近边界 `(28, 1.85, -15.5)`（[rb_z_boundary_town.jpg](evidence/perf-render-01-rollback/media/rb_z_boundary_town.jpg)）及跨原 `z=-22` 6 点往返与返岸全程 `farTownCull=false`、`townUplandVisible=true`、`townProdBuildingsVisible=23/23`、`mountedBuildingsHiddenIds=[]`、`spaceBudgetCulledAreas=[]`，零整片消失/弹出；同时小屋室内 `(-1.45, 4.25, -2.85)` 保持原 S2-A `indoors=true → farTownCull=true` 预算不变 |
| **RB-B 浅水** | `ROLLBACK_VIS_G21_GATE=PASS_SCOPED` | 浅水 `(39.5, 0.35, 11)` 正常浮游（[rb_shallow_refract.jpg](evidence/perf-render-01-rollback/media/rb_shallow_refract.jpg)）实测 `waterline=0.034 m`、`aboveWaterFar=false`、`daylightOutcropShadows=true`、`nearMeshShadowOn=28`、`nearG21Visible=35/35`（`hidden=0`）、`visibleTiles=activeTiles=251`、`tile (0,1)` `g21NodeVisible=true / crabsCount=5 / crabsVisibleInTree=5`；垂直水线矩阵证实高空 `wl+1.80` 保留原 G20.1 `aboveWaterFar=true / deepHiddenTiles>0` 预算，`wl+0.35 / wl+0.14 / wl-0.35 / 上浮 wl+0.35` 全程稳定 `aboveWaterFar=false` |
| **RB-C 可信光照** | `ROLLBACK_GI_LIGHTING_GATE=PASS_SCOPED` | SDFGI 保持启用（3 级联、`min_cell_size=0.14`、`use_occlusion=true`、`bounce_feedback=0.66`、`energy=1.65`）；实装小屋 433 网格为 `324 STATIC / 105 DYNAMIC / 4 DISABLED`（20/20 原误筛关键遮挡件——4 处实装 `A85 retained Sash` 窗框、壁炉火膛/过梁/石饰/炭腔、餐桌与门廊吊灯罩、厨房台面——全部恢复 `STATIC`，原 105 处历史合法 `DYNAMIC` 门/道具/发光/窗帘原样保留），`OutdoorsA8` 12/12 MultiMesh / 1,587 实例（含 153 岩块/石阶）全恢复 `STATIC`。真实室内（`is_player_indoors=true`）对比公开 QA `GI_OFF` 基线：日间 100 帧（[rb_indoor_hearth_day.jpg](evidence/perf-render-01-rollback/media/rb_indoor_hearth_day.jpg)）`meanLum 66.94 vs 67.14 (-0.3%, MAD 2.538/255)`，消除失败 `GI_ON 87.72` `+30.6%` 过曝；雨夜 130 帧（[rb_indoor_hearth_rain_night.jpg](evidence/perf-render-01-rollback/media/rb_indoor_hearth_rain_night.jpg)）`meanLum 26.27 vs 26.20 (+0.3%, MAD 1.475/255)`，消除失败 `GI_ON 58.64` `+124.0%` 遮挡失真 |
| **RB-D 保护** | `ROLLBACK_PROTECTION_GATE=PASS_SCOPED` | 真实 19 路径只读前后规范聚合 SHA-256 完全一致：`1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412`（1 存在 / 18 缺席，零改动）；隔离 `/tmp` C 槽真实 `F5/F9` 非空合法（`8,363 B`, `schemaVersion=2.1.0`, `townStory=g33b`, `world=town`, `f9Sha256Stable=true`，重载前后 GI 计数 `324/105/12` 不变）；R02 `(3.0, 9.5)` 原生动作返岸 PASS（`LAND→SURFACE_SWIM→SUBMERGED→SURFACE_SWIM→LAND`, `finalDistXZ=0.5542 m <= 0.65 m`）；R02 默认 ON 着色器 `coastal_ocean_oa01.gdshader`、`oa01_optics_weight=1.0`、`s2b_optics_weight=1.0`、`s2b_fft_weight=1.0`、`MIT_FFT_128x128_2C_30HZ` 及 Medium/FSR2 0.77/SDFGI 全部完好 |

---

## 3. 分项门禁与保留裁决（不关闭新增 P1、不解除 HOLD）

- **本轮开发自测门禁**：`ROLLBACK_SOURCE_EQUIVALENCE_GATE=PASS_SCOPED` · `ROLLBACK_VIS_TOWN_GATE=PASS_SCOPED` · `ROLLBACK_VIS_G21_GATE=PASS_SCOPED` · `ROLLBACK_GI_LIGHTING_GATE=PASS_SCOPED` · `ROLLBACK_PROTECTION_GATE=PASS_SCOPED` · `WORKSPACE_GATE=PASS` · **`DEV_GATE=READY_FOR_REVIEW`** · `QA_LEVEL=L2` · `ROLLBACK_INDEPENDENT_QA_STATUS=NOT_RUN`。
- **三个新增 P1 状态（仅标修复待独立复验，不自行关闭）**：`PERF-VIS-CULL-01`、`PERF-VIS-G21-01`、`PERF-GI-OCCLUSION-01` 均标 **`FIXED_PENDING_INDEPENDENT_QA`**；须待独立 QA 复验且总控批准后方可 `CLOSED_VERIFIED_SCOPED`。
- **永久保留与未测范围**：
  - 历史 `PERF-RENDER-01` `QA_STATUS=FAIL`（OA01 ON 正式 45 s P95 `23.037 ms > 23.012 ms`、`max 145.638 ms`、3 帧 `>100 ms`）永久留档；同批 `24.406 ms` 仅作历史 `PERF OFF` 参照，不宣称新 SHA `b58ff448` 已实测此值；撤回后正式性能门禁未重测（`POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL`），继承阻断。
  - `RENDER-TURN-SPIKE-01` 维持 P1 `OPEN / UNKNOWN`（勘误 `drawWaitMs` 仅为墙钟残差，Metal GPU 计时 `UNKNOWN`），`RENDER-JITTER-01` 维持 P0 `OPEN / INTERMITTENT`，严格分账。
  - `LONG_THERMAL_E01_10MIN_GATE=NOT_RUN`、`RESOURCE_RESIDENCE_GATE=PARTIAL`、历史 OA01 `FAIL`、`LEGACY_SHORE_LOOP_GATE=FAIL`、R01/R02 `APPROVED_SCOPED`、`G30-GTM-COMMERCIAL-CAT-LICENSE` P0 及全部历史质量债原样保留。
  - **`ENGINEERING_GATE=HOLD` · `PRODUCT_GATE=HOLD` · `PRODUCTION_GATE=HOLD` · `LANCE_ART_SIGNOFF=NOT_RUN` · `L3_AUTHORIZED=false`**。

---

## 4. 证据索引与复现/回退命令

- [门禁](evidence/perf-render-01-rollback/gates.json) · [源码等价性](evidence/perf-render-01-rollback/source-equivalence.json) · [开发自测汇总](evidence/perf-render-01-rollback/verification-summary.json) · [总索引](evidence/perf-render-01-rollback/index.json) · [原始遥测](evidence/perf-render-01-rollback/raw/rb_dev_verify.json.gz)
- 公开视觉实拍（5 张 100% 真实 `player.camera`，均经人工目视确认零试用猫，总证据 `1.371 MiB <= 5 MiB`）：`media/{rb_offshore_to_town,rb_z_boundary_town,rb_shallow_refract,rb_indoor_hearth_day,rb_indoor_hearth_rain_night}.jpg`
- 工具脚本：`tools/godot/perf_render_01_rollback/{verify_rollback.gd,run_verify.sh,build_evidence.py}`
- **复现命令**：`bash tools/godot/perf_render_01_rollback/run_verify.sh`
- **回退指引**：本提交本身即对 `cba49922` 的受控反向补丁，恢复前序 R02 `1f0ebac9` 等价生产行为；如需比对失败候选，仅以只读 `git diff b58ff448 cba49922 -- godot/` 查阅，不以 `reset` 改写历史。
- **下一步**：停机等待研发总控实际 GitHub 外审及后续独立 QA 点火令；禁止自行启动独立 QA 或 L3。

---

## 5. 独立 L2 定向 QA 复验与勘误（2026-12-17 · 零生产改动验证 `b58ff448`）

- **会话与预算披露**：干净独立 Antigravity Gemini 4 Neon (Medium) 会话（与开发阶段 Gemini 4 Neon High 属同模型家族，已披露局限），未调用 Astra High 或额外高推理子 Agent；生产源码、历史工具及旧证据修改 `0`。有效受监督默认生产游戏进程 **`1/1`**（`gamePid=93132`, `loggerPid=93134`, `loggerExit=0`, `stop=null`, 采样全 `nominal + AC_FULL`, `pmsetThermWarn=false`），技术补跑 **`0/1`**，正式 `45/30 s` 性能重跑 **`0`**，10 分钟热测 **`0`**，关闭 SDFGI **`0`**，L3 采样 **`0`**。
- **QA-0 源码等价性与开发勘误（`ROLLBACK_SOURCE_EQUIVALENCE_QA_GATE=PASS_SCOPED`）**：
  - 本地完整 `godot/` 树 `dd938212d912b6078f36865830dc282142431ffd`（474/474 Blob）与 R02 `1f0ebac9`、开发 HEAD `fd3e50dc` 完全一致；公开过滤 `godot/` 树 `096cef7722a9c4d088953b2dd752ba87fa73b6c6`（467/467 Blob）与 R02 公开树一致；0 残留候选符号，旧工具与证据完好。
  - 保留开发原始两项 `false`、`gameExit=1`、`loggerExit=0` 及启动前拒收记录 `perf-render-01-rb-dev.EsEyc8tC` 并追加 4 项勘误：（1）开发 GI 分类误用 `"glass" in nm` 与日间关灯态运行时 `emission_energy_multiplier`，独立 QA 已按 `asset_library.gd:_configure_cottage_subtree` 加载时材质语义建立 437 网格节点身份对照；（2）纠正开发关于 `world_loader.gd:370-374` 剔除 4 个旧远景网格的误判——在 `g23_town_enabled=true` 时 `_apply_town_scenery_cut` 并未被调用，`cottage_glb_root` 少 4 网格（`437→433`）实为 `_setup_cottage_doors`（`world_loader.gd:1348-1354`, `cottage_a87_phase1.json:400-404`）将 4 个前门视觉网格 reparent 至同级节点 `cottage_front_door_Hinge`（实机确认全为 `STATIC`，合并 `437/437 = 328/105/4`）；（3）补齐开发缺失的 F5→原生状态变更→F9 真实恢复证据；（4）核实开发 `verification-summary.json`（日间 MAD `2.793`、雨夜 `26.29 / MAD 1.452`）源自 `media/` quality=84 重编码图，而上文 `RESUME`（`2.538`、`26.27 / 1.475`）源自 `/tmp` 原始图。
- **单进程实机复验（QA-A/B/C/D 全部 `PASS_SCOPED`，诚实披露 QA 原始 `gameExit=1`）**：原始 `gameExit=1` 仅因 Godot GLTF 导入器将 104 个含 `.` 的 Blender 节点名规范化为 `_`（333/333 非点号节点 `0` 失配，104/104 `missingFromLive` 均含 `.`，原件留档不补跑）。
  - **QA-A (`PERF-VIS-CULL-01`)**：`PASS_SCOPED`，建议 **`CLOSED_VERIFIED_SCOPED_RECOMMENDED`**（不自行关闭）。离岸 `(55,1.85,-14)` 与跨 `z=-22` 往返全程 `farTownCull=false`、`23/23` 建筑可见且屏幕视锥内可见，小屋室内保留 S2-A `farTownCull=true`。
  - **QA-B (`PERF-VIS-G21-01`)**：`PASS_SCOPED`，建议 **`CLOSED_VERIFIED_SCOPED_RECOMMENDED`**（不自行关闭）。干净浮游机位 `(39.5,0.44,11)`（无镜头水线分割）实证 `aboveWaterFar=false`、`nearMeshShadowOn>0`、`G21Life` 与活体螃蟹（树可见+视锥内+实拍可见）恢复，高空 `wl+1.80` 保留原 G20.1 预算；诚实注明 `tile (0,1)` `seagrassVisibleInTree=false` 不泛化。
  - **QA-C (`PERF-GI-OCCLUSION-01`)**：`PASS_SCOPED`，建议 **`CLOSED_VERIFIED_SCOPED_RECOMMENDED`**（不自行关闭）。合并 `cottage_glb_root (433) + cottage_front_door_Hinge (4) = 437 (328 STATIC / 105 DYNAMIC / 4 DISABLED)`、21/21 关键遮挡件（含全部 5 个 `A85 retained Sash`）与 12/12 `OutdoorsA8`（1,587 实例）全 `STATIC`、SDFGI 启用；真实室内日间 `meanLum 66.87 vs 67.14 (-0.4%, MAD 2.793)`、雨夜 `26.26 vs 26.20 (+0.2%, MAD 1.411)`。未测其他房间。
  - **QA-D (F5/F9 与保护)**：`PASS_SCOPED`。19 路径真实档聚合 SHA-256 前后不变（`1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412`）；隔离 `/tmp` C 槽真实 `F5` → 原生移动/转向改变玩家状态 **`4.037 m / 35.29°`** → 真实 `F9` 恢复误差 **`0.0 m / 0.0°`**（原生提示 `已恢复存档进度`，`f9Sha256Stable=true`），紧邻 F5 前/F9 后实采 GI 均为 `437 (328/105/4)` + `21/21` + `12/12`；R02 默认 ON 着色器/FFT 完好，旧 `(3.0, 9.5)` 返岸 `0.5542 m` 继承。
- **独立 QA 门禁与停机**：`ROLLBACK_INDEPENDENT_QA_STATUS=PASS_SCOPED`；三个新增 P1 保持 `FIXED_PENDING_INDEPENDENT_QA` 不自行关闭；`POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL`、`RENDER-TURN-SPIKE-01` P1、`RENDER-JITTER-01` P0、`ENG-12`、猫商业许可 P0 及全部历史债保留；**`ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE=HOLD` · `LANCE_ART_SIGNOFF=NOT_RUN` · `L3_AUTHORIZED=false`**。
- **独立 QA 证据（总计 `0.992 MiB <= 5 MiB`，4 张零试用猫实拍）**：[报告](evidence/perf-render-01-rollback-qa/report.md) · [门禁](evidence/perf-render-01-rollback-qa/gates.json) · [QA-0 静态与 GI 对照](evidence/perf-render-01-rollback-qa/qa0-static-and-gi-reference.json) · [实机汇总](evidence/perf-render-01-rollback-qa/verification-summary.json) · [索引](evidence/perf-render-01-rollback-qa/index.json) · [原始遥测](evidence/perf-render-01-rollback-qa/raw/qa_rb_verify.json.gz) · 工具 `tools/godot/perf_render_01_rollback_qa/`。立即停机等待总控最终外审。

---

## 6. 研发总控二次外审与 Lance 正式批准收口同步（2026-12-17）

- **最终技术裁决**：研发总控已完成 ROLLBACK 第二次实际 GitHub 外审，技术裁决 **`APPROVED_SCOPED`**，Lance 已正式批准；不启动 `ROLLBACK-R01`，不进行第三次复验。本同步随 `TE-PERF-RENDER-02-DIAGNOSTIC` 第一次诊断快照一并发布（未额外创建过渡公开快照）。
- **三项新增 P1 正式收口（仅限已证范围）**：`PERF-VIS-CULL-01`、`PERF-VIS-G21-01`、`PERF-GI-OCCLUSION-01` 均由 `FIXED_PENDING_INDEPENDENT_QA` 正式更新为 **`CLOSED_VERIFIED_SCOPED`**。
- **永久保留限制（不改写为原始运行全 PASS）**：保留开发原始两项 `false`/`gameExit=1`、启动前拒收记录、独立 QA 原始 `gameExit=1` 与 333/437 精确节点身份匹配及 104 个含 `.` 节点名经 Godot GLTF 导入器规范化为 `_` 未逐项匹配的限制；保留全部历史 FAIL、`POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL`、`RENDER-TURN-SPIKE-01` P1、`RENDER-JITTER-01` P0、猫商用许可 P0 及整体 `ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE = HOLD`。
- **新增 QA 工具规范勘误（不改历史脚本）**：后续 GLTF 名称规范化校验必须检测命名冲突、验证父节点归属与加载时材质语义，不得仅靠总数或动态发光常量证明节点身份。
