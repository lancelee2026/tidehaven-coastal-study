# TE-PERF-RENDER-01-ROLLBACK｜独立 L2 定向 QA 报告

- **日期**：2026-12-17
- **执行会话与局限披露**：干净独立 Antigravity Gemini 4 Neon (Medium) 会话；与开发阶段（Gemini 4 Neon High）属同一模型家族，按工程令第 0 节诚实披露，未调用 Astra High 或额外高推理子 Agent。
- **固定锚点**：锁定生产源码 `b58ff448c307ac7fa614f312c768b80d82def9f4` · 本地开发交接 HEAD `fd3e50dc9dd57b11831b35b402b938d5da8b57f3` · R02 参照 `1f0ebac9226e87ed2738f9582195a9c8bff5e37c` · 已撤回候选 `cba49922210124209b7a5b0041650c387b8e87c7` · 公开开发父快照 `2f49614e27ed38beb903cc3289bda7ac6a4bbc77` · 唯一正式生产树 `HS09-TE-G20`（分支 `te-g31/home-life`，生产修改 `0`，历史工具/证据修改 `0`）。
- **运行预算与热监督**：有效受监督默认生产游戏进程 **`1/1`**（`gamePid=93132`, `loggerPid=93134`, `loggerExit=0`, `stop=null`, `6/6` 采样 `nominal + AC_FULL`, `pmsetThermWarn=false`, 峰值 RSS `967.5 MiB`），技术补跑 **`0/1`**，正式 `45/30 s` 性能重跑 **`0`**，10 分钟热测 **`0`**，关闭 SDFGI **`0`**，L3 采样 **`0`**，未传任何 `--no-perf-render-01*` 参数。

## 1. QA-0 离线复核与开发勘误

- **源码等价性（`PASS_SCOPED`，两口径严格分列）**：
  - 本地完整 `godot/` 树：锁定生产 `b58ff448`、开发 HEAD `fd3e50dc` 与 R02 `1f0ebac9` 树哈希均为 `dd938212d912b6078f36865830dc282142431ffd`（**474/474 Blob** 完全一致，`git diff --exit-code` 为 `0`，0 未跟踪文件，0 残留 `perf_render_01` / `_perf_gi_demoted_meshes` / `_perf_offshore_town_cull` 符号）。
  - 公开过滤 `godot/` 树：公开开发快照 `2f49614e` 与 R02 公开树 `a2ade2b9` 树哈希均为 `096cef7722a9c4d088953b2dd752ba87fa73b6c6`（**467/467 Blob** 完全一致）。
  - 历史工具与证据（`perf_render_01`、`perf_render_01_qa`、`perf_render_01_rollback`）Blob 完整零改动。
- **保留开发原始记录并追加四项勘误**（严禁改写开发原始 `rbCGiModesExactR02=false`、`rbDIsolatedSavePass=false`、`gameExit=1`、`loggerExit=0` 及启动前拒收记录 `perf-render-01-rb-dev.EsEyc8tC`）：
  1. **GI 分类方法勘误**：开发 `verify_rollback.gd` 以名称子串 `"glass" in nm` 将 `glass lamp` 误归入 `GLASS_DISABLED`，并在日间关灯态按运行时 `emission_energy_multiplier > 0.25` 重判发光体，导致 5 个桶多处失配。生产 `asset_library.gd:_configure_cottage_subtree` 实际按加载时材质语义与优先级分类：`casement glass → DISABLED (4)`、`a5/a85 light | a5 bedside linen | glass lamp → DYNAMIC (8)`、`curtain/curtains_open → DYNAMIC (8)`、`door/pocket/chair/cup/book/kettle/aspidistra → DYNAMIC (89)`、其余 `STATIC (328)`，合计 `437`。
  2. **4 个网格去向勘误（纠正开发误判）**：开发文档误称 `world_loader.gd:370-374`（`_apply_town_scenery_cut`）在 town 装配时剔除了 4 个旧远景网格。实查源码：在 `g23_town_enabled=true` 时 `world_loader.gd:228-233` 仅对 `retiredPanoramaGroups` 调用 `node.hide()`，根本未调用 `_apply_town_scenery_cut`。实装 `cottage_glb_root` 少 4 个网格（`437 → 433`、`328 → 324 STATIC`）的真实原因是 `_setup_cottage_doors`（`world_loader.gd:1348-1354`、`cottage_a87_phase1.json:400-404`）将 **4 个前门视觉网格**（`A85 | retained Sash | Porch elevation · Sea green`、`Sash | fitted brass lever set`、`Sash | fitted brass lever set.001`、`Sash | Porch elevation · Warm wood`）reparent 至同级节点 `cottage_front_door_Hinge`；本轮实机已证实该 4 网格均存活且为 `GI_MODE_STATIC`，合并计数精确为 **`437/437 = 328 STATIC / 105 DYNAMIC / 4 DISABLED`**。
  3. **开发 F5/F9 未改变玩家状态**：开发脚本 F5 后立即 F9，仅证明文件哈希不变；本轮 QA-D 已补齐原生位移+转向变更后 F9 真实恢复证据。
  4. **开发图像统计口径来源说明**：开发 `verification-summary.json`（日间 MAD `2.793`、雨夜 `meanLum 26.29 / MAD 1.452`）基于 `media/` 下 quality=84 重编码 JPEG 计算，而 `RESUME.md`（日间 MAD `2.538`、雨夜 `meanLum 26.27 / MAD 1.475`）引自 `/tmp` 原始 quality=92 抓图；属良性重编码差异，非光照退化。

## 2. 单进程定向实机结果（QA-A / B / C / D）

- **诚实披露本轮 QA 原始 `gameExit=1`**：`qa_rollback_runner.gd` 原始退出码为 `1`（`loggerExit=0`），唯一原因是 Godot GLTF 导入器会将 104 个含 `.` 的 Blender 节点名规范化为 `_`（如 `Burner base.001 → Burner base_001`），导致精确字符串字典命中 `333/333` 非点号节点（**`0` 失配**），其余 `104` 个全含 `.` 的节点记入 `unrecognizedNodes`（离线已核对 104/104 `missingFromLive` 均含 `.`）。原始 `run.json` 与 `gameExit=1` 原样留档，不消耗第二次启动。

| 模块 | 对应缺陷 | 独立 QA 裁决 | 关键实测证据（锁定 `b58ff448`，默认生产启动） |
|---|---|---|---|
| **QA-A 远景** | `PERF-VIS-CULL-01` | `PASS_SCOPED` · 建议 **`CLOSED_VERIFIED_SCOPED_RECOMMENDED`**（不自行关闭） | 离岸 `(55, 1.85, -14)`（[qa_rb_offshore_town.jpg](media/qa_rb_offshore_town.jpg)）及跨原 `z=-22` 5 点往返全程 `farTownCull=false`、`townUplandVisible=true`、`townProdBuildingsVisible=23/23`（屏幕视锥内 `23` 栋，区分树可见与屏幕可见）、`mountedBuildingsHiddenIds=[]`、`spaceBudgetCulledAreas=[]`；小屋室内保留原 S2-A `indoors=true → farTownCull=true` 预算 |
| **QA-B 浅水** | `PERF-VIS-G21-01` | `PASS_SCOPED` · 建议 **`CLOSED_VERIFIED_SCOPED_RECOMMENDED`**（不自行关闭） | 浅水干净浮游机位 `(39.5, 0.44, 11)`（`waterline=0.034 m`, `waterBlend=0.0`, 无镜头水线分割，[qa_rb_shallow_g21.jpg](media/qa_rb_shallow_g21.jpg)）实证 `aboveWaterFar=false`、`daylightOutcropShadows=true`、`nearMeshShadowOn=28`、`nearG21Visible=35`（`hidden=0`）、`tile (0,1)` `g21NodeVisible=true`、活体螃蟹 `crabsVisibleInTree=5` / 视锥内 `3` 只且实拍可见；高空 `wl+1.80` 保留原 G20.1 `aboveWaterFar=true / deepHiddenTiles>0` 预算，下潜/上浮全程稳定。诚实注明 `tile (0,1)` `seagrassVisibleInTree=false` 不泛化为全部浅草恢复 |
| **QA-C 光照与 GI** | `PERF-GI-OCCLUSION-01` | `PASS_SCOPED` · 建议 **`CLOSED_VERIFIED_SCOPED_RECOMMENDED`**（不自行关闭） | 实装 `cottage_glb_root` (`433 = 324 STATIC / 105 DYNAMIC / 4 DISABLED`) + reparent `cottage_front_door_Hinge` (`4 = 4 STATIC`) = **`437/437` (`328/105/4`)**；333 个非点号节点按身份精确命中 `0` 失配；**21/21** 关键遮挡件（含全部 5 个 `A85 retained Sash` 窗框、壁炉火膛/过梁/石饰/炭腔/火砖、餐桌与门廊吊灯、厨房台面）全 `STATIC`；**12/12** `OutdoorsA8` MultiMesh（`1,587` 实例，含 `153` 岩块/石阶）全 `STATIC`；SDFGI 保持启用（3 级联、`0.14` cell、`occlusion=true`）。真实室内日间 100 帧（[qa_rb_indoor_hearth_day.jpg](media/qa_rb_indoor_hearth_day.jpg)）对比历史 QA `GI_OFF` `meanLum 66.87 vs 67.14 (-0.4%, MAD 2.793/255)`，消除失败 `GI_ON 87.72` 过曝；雨夜 130 帧（[qa_rb_indoor_hearth_rain_night.jpg](media/qa_rb_indoor_hearth_rain_night.jpg)）`meanLum 26.26 vs 26.2 (0.2%, MAD 1.411/255)`，消除失败 `GI_ON 58.64` 遮挡失真。未测其他房间，不宣称全屋人工签收 |
| **QA-D 真实 F5/F9 与保护** | 存档与契约保护 | `PASS_SCOPED` | 19 路径真实存档只读前后规范聚合 SHA-256 均为 `1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412`（1 存在 / 18 缺席，零改动）。隔离 `/tmp` C 槽真实 `F5` 写入合法档（`8362 B`, `schemaVersion=2.1.0`, `townStory=g33b`, `world=town`, 提示 `已安全保存进度（含备份校验、背包、布置与猫咪状态）`）→ 原生 `W/D` 移动与鼠标转向改变合法玩家状态 **`4.037 m` / `35.29°`**（不覆盖存档）→ 真实原生 `F9` 恢复（提示 `已恢复存档进度`, `f9Sha256Stable=true`），位置与朝向恢复误差 **`0.0 m` / `0.0°`**；紧邻 F5 前与 F9 后实采 GI 均为 `437/437 = 328/105/4`、`21/21` 关键遮挡件 `STATIC`、`12/12` `OutdoorsA8` `STATIC`。R02 默认 ON 着色器 `coastal_ocean_oa01.gdshader`、权重 `1.0/1.0/1.0`、FFT `128x128 2C 30Hz`、Medium/FSR2 0.77/SDFGI 完好；历史 `(3.0, 9.5)` 返岸 `0.5542 m` 继承 |

## 3. 保留阻断、未测范围与停机声明

- 三个新增 P1（`PERF-VIS-CULL-01`、`PERF-VIS-G21-01`、`PERF-GI-OCCLUSION-01`）仅给出受测范围 `CLOSED_VERIFIED_SCOPED_RECOMMENDED` 建议，**未自行关闭**，台账维持 `FIXED_PENDING_INDEPENDENT_QA` 待总控最终外审与 Lance 审批。
- 永久保留历史 `PERF-RENDER-01` `QA_STATUS=FAIL`（`23.037 ms` 为已撤回候选失败实测，`24.406 ms` 仅作历史对照，均非 `b58ff448` 新实测）、`POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL`、`HISTORICAL_OA01_QA_STATUS=FAIL`、`LEGACY_SHORE_LOOP_GATE=FAIL`、`TURN_SPIKE_SUBGATE=FAIL`、`RENDER-TURN-SPIKE-01`（P1 `OPEN/UNKNOWN`，`drawWaitMs` 仅墙钟残差，Metal GPU 计时 `UNKNOWN`）、`RENDER-JITTER-01`（P0 `OPEN/INTERMITTENT`）、`LONG_THERMAL_E01_10MIN_GATE=NOT_RUN`、`RESOURCE_RESIDENCE_GATE=PARTIAL`、`ENG-12`、猫商业许可 P0 及全部历史债。
- **`ENGINEERING_GATE=HOLD` · `PRODUCT_GATE=HOLD` · `PRODUCTION_GATE=HOLD` · `LANCE_ART_SIGNOFF=NOT_RUN` · `L3_AUTHORIZED=false`**。
- 立即停机，不启动 L3 / PERF-R01 / OA01-R03 / OA02 / CAT-ART，不安装 Xcode，等待研发总控实际最终外审。
