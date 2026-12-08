# SEA-ART-A02 · 场景实体、自然岸线与生态资产品质生产交接（PF2.0 / 有限 L2 道路作用域收口）

- **状态**：`QA_LEVEL: L2` · `QA_STATUS: PARTIAL_PASS` · `ENGINEERING_GATE: READY_TO_ADVANCE（建议）` · `PRODUCT_GATE: HOLD` · `PRODUCTION_GATE: HOLD`
- **治理制度**：Production First 2.0（仅执行第 1–3 节有限 L2 道路作用域收口，停止等待 ChatGPT 外审与负责人裁决；未启动 A03、G29 或切换默认世界）
- **分支与工作树**：`sea-art/a02-environment-geometry` · `HS09-TE-G20`
- **开发接管基线（A02 L1 开发交接）**：
  - 开发本地 HEAD：`516411d3d7a6760cb57581ae3616fbe4d3ec7eab`
  - 原开发生产源码：`4aa8c4aceb900f55151c2ee8b7c5ad06e5917935`
  - 原公开开发快照：`adf8f247f41503161fc3fe9c77f64b38ec17d653`
  - 冻结 A01 L2 对照：`6397f304fde35f6abb42b5ca3d412b8ea453ae56`（源码 `355206f4503b6fcb62944eb3b6cf9569ef4bd1be`）
- **L2 有界修复后最终实际被测生产源码 SHA**：`940cf9af8cc03dcd7babfbba0afddb4d829bfeb6`（仅改 `godot/scripts/coastal_town.gd` `+19/-10` 行）
- **L2 最终本地 HEAD 与唯一许可过滤 QA 快照 SHA**：见本次 GitHub L2 QA 快照提交说明与交付汇总。

---

## 0. 有限 L2 道路作用域收口与外审口径补正（本次新增）

### 0.1 道路与材质作用域有界收敛（`940cf9af8cc03dcd7babfbba0afddb4d829bfeb6`）
- **外审识别风险**：原 `4aa8c4ac` 中 `coastal_town.gd` 在 `_walkable_strip` 与 `_build_shoulders` 全局判断 `sea_art_a02_enabled`，且对共享 `track` / `verge_track` 全局写入 `a02_art_weight = 1.0`，导致 A02 道路样条、6 阶路肩与材质越界作用于盐风通勤路、北坊、潮讯站、咖啡馆及杂货铺入口（曾由 G23-R01-S3 专项验收）。
- **有界收敛修复**（[差异补丁](evidence/sea-art-a02-l2/l2_road_scope_fix.patch)）：
  - 在 `coastal_town.gd` 定义明确白名单 `const A02_COAST_ROAD_IDS := ["coast_walk"]`，将局部布尔参数 `a02_coast_profile` 传入 `_walkable_strip` 与 `_build_shoulders`。
  - 保持共享 `track` / `verge_track` 维持 A01/G23 原值（`a02_art_weight = 0.0`），仅为 `coast_walk` 分配独立副本 `a02_coast_track` / `a02_coast_verge_track`（`a02_art_weight = 1.0` 并注册雨湿响应）。
- **结构对比验证（A02 OFF vs A02 ON）**（[结构审计 JSON](evidence/sea-art-a02-l2/l2_road_scope_diff.json)）：
  - 全图 15 条道路/店铺入口中，**14/15 远端镇区道路与入口**（`cafe_wharf_entry`、`grocery_harbor_entry`、`harbor_reading_room_entry`、`headland_promenade`、`north_court`、`overlook_path`、`residential_lane`、`saltwind_commute`、`saltwind_crossing`、`saltwind_tide_hall_entry`、`shore_walk`、`south_court`、`tide_court`、`wharf_ramp`）以及共享 `track`、`verge_track`、`NorthHeadlandUpland` 的顶面/路肩面数、AABB、碰撞面数、导航多边形数与 `a02_art_weight = 0.0` **100% 逐项一致于冻结 A01**。
  - **仅 1/15（`coast_walk`）** 启用 A02 样条（`204` 面）、6 阶路肩（`6,876` 面）与 `a02_art_weight = 1.0`，且近岸几何语义与 `4aa8c4ac` 完全一致；按第 3 节规范**继承既有近岸步行 `44.76 m / 12/12` 与 1080p 短观察性能证据**（近岸 `59.0 FPS / P95 22.16 ms`，浅礁 `60.0 FPS / P95 19.00 ms`），不重跑 G23/SEA-01 或做美术返工。

### 0.2 复用历史 S3 驱动验证代表性镇区入口（PASS）
- 直接复用历史驱动 `tools/godot/g23/r01/access_development.gd`（经 `seed-access` 定位夹具 F9 切入各入口区域，所有计分移动与交互使用 Godot 原生键鼠注入，如实标注）在完整 `--sea-art-a01 --sea-art-a02` 栈下实测 `940cf9af`（[S3 入口实测 JSON](evidence/sea-art-a02-l2/l2_s3_town_entrances.json)）：
  - **北坊杂货铺原卡点 `(-26.64688, -213.8344)` 双向 + 偏轴通达（PASS）**：进店实过 `(-26.64424, 7.318411, -213.8362)`（误差 `3.2 mm`）、进店对话与商店面板开启（`grocery_dialogue=true, grocery_shop_panel=true`）、返巷再过 `(-26.64875, 7.318836, -213.8378)`（误差 `3.9 mm`）、偏轴 `±0.29 m` 双向全通（`grocery_oblique_both_directions=true`）。[杂货铺北坊实拍](screenshots/sea-art-a02-l2/01-grocery-north-court.jpg)
  - **咖啡馆门廊接驳与停留态（PASS）**：`cafe_crossed_with_dwell=true`、`cafe_dialogue=true`、`cafe_old_dwell_migrated=true`、`cafe_native_f5=true`。[咖啡馆门廊实拍](screenshots/sea-art-a02-l2/02-cafe-porch.jpg)
  - **潮讯站入口接驳双向（PASS）**：`tide_hall_both_directions=true`（5/5 进出路点全通）。[潮讯站接驳实拍](screenshots/sea-art-a02-l2/03-tide-hall-unchanged-apron.jpg)

### 0.3 A02 外审证据口径补正（按第 2 节如实收口）
- `SEA-ART-A01-BERM-MESH`：按代表视角的硬折坡坎问题关闭，整体地貌自然度仍待负责人实机签收。
- `SEA-ART-A01-ROCK-COLLIDER`：按 A02 候选中 13/13 碰撞体配置、代表岩石（`south_cove_main`）原生撞击及主路线通过关闭，不宣称全部岩石已逐个实测零穿透。
- A02 L1 证据 `a02_l1_dev_verify.json.gz` 仅含汇总统计（无逐帧原始序列，不独立复算 P95）；冠螺采集为定位夹具后的独立原生 `E` 输入；三档回退为运行时开关合约校验（非完整旧版画面对照）；99 处海滨植簇中 79 处有射线贴坡记录（不泛称全部贴地）；新珊瑚避免旧 UV 拼贴但仍见程序化沟纹、海草根部/密度/软质感仍需后续打磨、水下仰视帆船待核实光学与视角关系、雨夜单图保留暖光（不宣称 100% 零影响）；负责人主观音画签收保持 `NOT_RUN`。

---

## 1. 本轮核心实装与视觉根因修复（`--sea-art-a02`，叠加于 `--sea-art-a01`）

### A02-1 · 私人海湾自然地形、植被群落与岸岩物理碰撞
1. **硬折坡坎与不自然岸线根因修复**：实查 `cottage_a87_phase1.glb` 与 `coastal_town.gd` 后确认，A01 门廊/海窗实拍中突兀的多边形碎石梯形路基来自 `coastal_town.gd` 的 `_walkable_strip()`（粗段折线）与单段直线斜面 `_build_shoulders()`（`GradedVerge`），而非冻结小屋模型本身。本轮在 `town.sea_art_a02_enabled`（默认 `false`）门控下对 `earth_shoulders` 路径启用 Catmull-Rom 样条平滑细分、6 阶零斜率路肩顶五次平滑（quintic smootherstep）+ 微起伏自然土坡剖面及同步简化 `StaticBody3D` 碰撞，并在 `coastal_track.gdshader` 增设默认 `0.0` 的 `a02_art_weight` 有机碎石-草坡过渡。
2. **自然海滨植被群落与蓝底清除**：使用 Blender 5.3.0 制作 100% 原创 CC0-1.0 资产包 `godot/assets/town/coast_assets_a02_cc0.glb`（`149.2 KiB`）与顶点色海岸植被着色器 `coast_flora_a02.gdshader`（接入 `lighting.register_terrain_material` 确保雨夜无过亮）：包含 3D 弧形 V 截面海滨沙滩草（`CoastMarramGrass_Tall`）、海滨羊茅簇（`CoastFescue_Tuft`）、木质分枝地中海迷迭香低灌（`CoastRosemaryScrub`）与海滨石竹花丛（`CoastSeaThrift`）。经首轮实拍自查（v1 发现植被埋于 `GradedVerge` 下、v2 发现层 1 射线误击屋檐）后在 v3 改用 `collision_mask = 2` 严格射线贴地（`79/99` 干坡贴合 `GradedVerge` 与左岬土坡），并同步收紧小屋 `A8_MM_lavender`/`A8_MM_daisies` 的 `alpha_scissor_threshold = 0.78` 彻底消除踏步石旁的浅蓝底边。
3. **层理岸岩升级与关闭 `SEA-ART-A01-ROCK-COLLIDER`**：隐藏 A01 纯视觉无碰撞岸岩，替换为 13 处层理风化灰岩露头（`CoastLimestone_OutcropA/B`）与复用合法 Poly Haven 扫描岩（`g11a-coast-scans.glb`），外加 11 处潮间带鹅卵石簇（`CoastCobble_Cluster`）与 2 处漂流木（`CoastDriftwood_Log`）；全部 13 处具显著体积岸岩均挂接简化 `StaticBody3D` 碰撞体（`collision_layer = 3`，`a02_rock_collider = true`），并强制避让 `coast_walk` 中心线、小屋踏步、私用泊位与全部 12 处赶海点。

### A02-2 · 浅礁代表性海草草甸、无缝脑珊瑚与自然礁岩微群落
1. **代表性海草草甸与海洋海带替换**：使用 Blender 5.3.0 制作 100% 原创 CC0-1.0 浅礁资产包 `godot/assets/reef/reef_assets_a02_cc0.glb`（`145.0 KiB`）：3 档植物形态海草簇（`Seagrass_CoreTall`、`Seagrass_MidCluster`、`Seagrass_EdgeShoots`：3 顶点弧形 V 截面叶片 + 根状茎基鞘 + 顺流自然倾角 + 外叶老叶色变）与真实海带飘带（`Kelp_OceanFrond`）。同步升级 `reef_water.ecology` 历史节点（40 处重贴 G20 权威海床并替换陆地芭蕉/玉米秆状旧海带）、G26 `DropoffKelp` 与 16 个 G20/G21 流式分块草丛，并新建 206 簇 3 档有机聚散海草草甸，完整保留中央冠螺采摘沙道、3 处花园鳗群落、海葵与章鱼通道。
2. **脑珊瑚拼贴接缝根治**：定位 `massive-color.webp` UV 图集拼贴块为硬伤后，替换为 Blender 雕塑有机脑珊瑚半球（`BrainCoral_DomeA/B`）+ 无缝 3D 过程迷宫脊沟着色器 `reef_brain_coral_a02.gdshader`（复用 `reef_optics.gdshaderinc`，全曲面零 UV 拼贴缝，共升级 35 株脑珊瑚），彻底消除拼贴块与纯棕空白补丁。
3. **层状礁岩与盘状珊瑚微群落**：增配 10 处层状钙质盘珊瑚（`PlateCoral_Shelf`，`plate_mode = true`）、10 处层理海蚀灰岩微岩架（`ReefStratified_Ledge`）与 46 处多尺度岩脚碎石扇，保持 26 m 深水沉船光学与雨夜小屋 100% 不受影响。

---

## 2. 真实 `player.camera` 前后对照与有界美术迭代记录

- **采集口径**：全部对照图均采用真实 `player.camera` 与实时 `WorldEnvironment` / `underwater_env`，显式标明 **`REAL_PLAYER_CAMERA_FIXED_POSE_FIXTURE_1280x720_NOT_MANUAL_PLAYTEST`**（同机位、同 1280×720 Medium FSR2 0.77、同晴天/雨夜条件）。
- **有界三轮目视自检迭代**：
  - `v1`：确认路基平滑、芭蕉状海带消失与无缝脑珊瑚成型；检出植被埋于 `GradedVerge` 下方、小屋旁薰衣草残留蓝边、流式分块旧海草残留。
  - `v2`：接入射线贴地与流式分块替换，`05_seagrass` 成型且薰衣草蓝边清除；检出射线 `collision_mask = 3` 从 `y=12 m` 误击屋檐导致岩石/草浮空，以及强行下移 `ReefBank_12` 导致 1 株鹿角珊瑚悬空。
  - `v3 → final（锁码 4aa8c4ac）`：修正地面射线 `collision_mask = 2`（`y <= 4.2 m`）并调暖脑珊瑚/盘珊瑚色温、打散路肩草丛间隔使远海透出自然留白，零浮空、零穿模、雨夜小屋 100% 保护。
- **交付图集（共 7 张，`1.54 MiB <= 2 MiB`）**：
  - [私人海岸 A01→A02 三视角对照](screenshots/sea-art-a02/a02_ab_private_coast.jpg)
  - [浅礁海草与珊瑚礁 A01→A02 双视角对照](screenshots/sea-art-a02/a02_ab_shallow_reef.jpg)
  - [A02 实机单张：小屋门口望海](screenshots/sea-art-a02/a02_after_01_cottage_doorway.jpg) · [海湾岸线与左岬](screenshots/sea-art-a02/a02_after_04_cove_shoreline.jpg) · [浅礁海草草甸](screenshots/sea-art-a02/a02_after_05_reef_seagrass_meadow.jpg) · [北礁台脑珊瑚与盘珊瑚](screenshots/sea-art-a02/a02_after_06_reef_coral_colony.jpg) · [雨夜小屋保护](screenshots/sea-art-a02/a02_after_07_rain_night_protect.jpg)

---

## 3. L1 最小原生自测、真实连续短性能观察与回退隔离

全部验证均针对锁定生产源码 **`4aa8c4aceb900f55151c2ee8b7c5ad06e5917935`** 执行（Apple M4 AC Power / `lowpowermode=0` / Metal Forward+ / 1920×1080 Medium FSR2 0.77 / `benchmark_override = false` 真实原生 `KEY_W` / `KEY_E`，明确标注为 **L1 受影响范围短观察，非正式 30 s QA**）：

| 验证项 | 实测数据 | 判定 |
|---|---|---|
| 近岸步道→私用泊位真实原生行走 + 短性能 | `15.53 s` / `917` 帧 / `44.76 m` / `12/12` 路点抵 `east_wharf` 泊位（终距 `2.58 m`）· **`59.0 FPS` / `P95 22.16 ms`**（`P99 24.70 ms`，`max 52.97 ms`） | **PASS**（L1 短观察） |
| `SEA-ART-A01-ROCK-COLLIDER` 岸岩实体物理验证 | 13/13 岸岩带 `StaticBody3D`；原生 `KEY_W` 直行撞击 `south_cove_main` 实录 `slideHitA02Rock = true`、`rayHitA02Rock = true`、`physicallyBlockedOrSupported = true`（零穿体） | **PASS** |
| 浅礁真实原生连续潜游 + 短性能 | `13.00 s` / `780` 帧 / `13.22 m` · **`60.0 FPS` / `P95 19.00 ms`**（`P99 19.91 ms`，`max 21.27 ms`） | **PASS**（L1 短观察） |
| 浅礁真实原生 `KEY_E` 冠螺采摘 | 独立 `foraging_only` 切片同锁定源码实测 `reef_canyon_conch_01`：`0 → 1` | **PASS** |
| 存档结构隔离 | `save_session_state()` 写入成功，`containsA02Key = false` | **PASS** |
| 回退与旧版隔离（`a01_only` / `g28_only` / `default_g18`） | `a01_only`: `a01=true, a02=false, a02NodeNull=true, townA02=false, trackA02Weight=0.0`；`g28_only` 与 `default_g18` 均 `a01=false, a02=false, trackA02Weight=0.0` | **PASS** |

- 原始证据：[a02_l1_dev_verify.json.gz](evidence/sea-art-a02/a02_l1_dev_verify.json.gz)
- 新增 CC0 资产脚本与许可：[tools/blender/build_sea_art_a02_assets.py](../tools/blender/build_sea_art_a02_assets.py) · [town/LICENSES.md](../godot/assets/town/LICENSES.md) · [reef/LICENSES.md](../godot/assets/reef/LICENSES.md)

---

## 4. 共享模块风险透明报备与未测项

- **共享模块变更披露（按 PF2.0 报备供外审判断是否需要有限 L2，不自动启动 QA）**：本轮在 `godot/scripts/coastal_town.gd`（门控 `sea_art_a02_enabled = false`）、`godot/shaders/coastal_track.gdshader`（`a02_art_weight = 0.0`）与 `godot/shaders/reef_foliage.gdshader`（`a02_meadow_mode = 0.0`）加入了默认关闭的 A02 门控分支；关闭开关回退隔离已实测通过。
- **未测项与保留状态**：负责人实机主观音画与审美签收、正式 3×30 s QA、Windows 与原生 100% 分辨率均保持 `NOT_RUN`；A03（沉船木构/扫描融合、船首水线、气泡/面镜/3D 潜水装备、近岸浪花与海鸟混音）及全部长期产品路线（海豚、鲸鱼、泥蟹钻沙、原渔获日志、章鱼回栖节奏、猫真睡、自行车、居民故事、小镇美术、跨平台与发行决策）完整保留；未启动独立 QA、A03、G29 或切换默认世界。

---

## 5. 可直接复制的实机试玩与回退命令

### 5.1 开启 `SEA-ART-A02` 候选实机试玩（使用临时独立存档槽）
```bash
D=$(mktemp -d /tmp/a02.XXXXXX); /Applications/Godot.app/Contents/MacOS/Godot --path "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/godot" --resolution 1920x1080 -- --world town --quality medium --upsampling fsr2-77 --weather day --g12-space --g20-coast --g22-boating --g23-town --g23-r01 --g24-coast-life --g25-sea-life --g26-reef-habitat --g27-dive-experience --g28-wreck-interior --sea-art-a01 --sea-art-a02 --g10-qa-slot "$D/slot.json"
```

### 5.2 移除 `--sea-art-a02` 回退至 `SEA-ART-A01`
```bash
D=$(mktemp -d /tmp/a01.XXXXXX); /Applications/Godot.app/Contents/MacOS/Godot --path "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/godot" --resolution 1920x1080 -- --world town --quality medium --upsampling fsr2-77 --weather day --g12-space --g20-coast --g22-boating --g23-town --g23-r01 --g24-coast-life --g25-sea-life --g26-reef-habitat --g27-dive-experience --g28-wreck-interior --sea-art-a01 --g10-qa-slot "$D/slot.json"
```
