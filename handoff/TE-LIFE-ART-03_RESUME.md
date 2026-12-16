# TE-LIFE-ART-03 · 海底植物与珊瑚品质生产（L2 开发交接）

- **日期 / 执行方**：2026-12-16 · Antigravity（基于实际工程文件、Git 历史、`AGENTS.md`、既有 `RESUME` 与质量台账）
- **正式生产工作树与分支**：`HS09-TE-G20` · `te-g31/home-life`（唯一生产工作树，登记工作树 `3` 个，新增完整 worktree = `0`）
- **最终锁定生产源码 SHA**：`473df3822a494d2b8b3e25f64319b7d0c3b7fdf2`（相对前序锁定基线 `3215def3b1618ddf51c46ace694d0d3e1b63c24a` 共改 9 文件，`+1,190 / -52` 行；含原创 CC0-1.0 程序化资产包 `reef_flora_coral_la03_cc0.glb` `260.16 KiB` 及确定性 Blender 5.3.0 生成脚本 `tools/blender/build_life_art_03_flora_coral.py`；零共享海洋/FFT/光学库 `reef_optics.gdshaderinc`/地形/碰撞/存档/冻结剧本/猫咪/LA01 材质/LA02 动物行为改动）
- **继承锚点**：前序锁定生产源码 `3215def3b1618ddf51c46ace694d0d3e1b63c24a` · 前序本地独立 QA HEAD `037c8cebe716ea1459cbb123a38ffa288483d37b` · 最新公开父快照 `89f61c96396f7a2d465279b16cde277e511ecd5f`
- **前序收口同步**：Lance 已批准 **TE-LIFE-ART-02 技术 `APPROVED_PARTIAL` 收口**（`ENGINEERING_GATE=READY_TO_ADVANCE`，独立 L2 `PARTIAL`，Lance 人工美术签收 `NOT_RUN`，`PRODUCT_GATE/PRODUCTION_GATE=HOLD`，不启动 LA02-R01；明确保留独立 QA 新记 `OP-16` 陡崖垂向突跳 P2 `143/9,804 (1.46%)` — 蓝吊峰 `13.36 m/s`、断崖鲱鱼 `3.61 m/s`、QA-0 勘误与全部历史债务）。
- **本轮门禁总表**：`DEV_GATE=PASS_SCOPED` · `QA_LEVEL=L2` · `QA_STATUS=NOT_RUN` · `ENGINEERING_GATE=READY_FOR_EXTERNAL_REVIEW` · `PRODUCT_GATE=HOLD` · `PRODUCTION_GATE=HOLD` · `WORKSPACE_GATE=PASS` · `LANCE_ART_SIGNOFF=NOT_RUN`

---

## 1. F0｜实际运行时挂载审计与历史 `bluetime@72c124f` 对照

全部 F0 基线数据采自锁定基线 `3215def3`（`/tmp/te-life-art-03-f0.DHhxQPwj`）及只读归档 `HS09-Tidehaven/baselines/reef-source.tar.gz`（`bluetime@72c124f6`）：

| 运行时宿主与网格 | 实例数 | F0 (`3215def3`) 实机根因 | `bluetime@72c124f` 历史成熟参考 |
|---|---|---|---|
| **浅礁三阶海草** (`SeaArtA02`: `A02SeagrassCore/Mid/Edge`) | `72 + 78 + 56 = 206`（另隐藏 G26 `14+17`、legacy `10`、G21 `1`） | 硬直折纸三角片束、单丛统一辐射如陆生草坪、强黑根切面（`root_ao=0.46`）、短缘叶受固定 `blade_height=0.72` 压暗僵直；且 **`50 / 206`** 丛被礁石露头掩埋（`Core 20 / Mid 15 / Edge 15`）。 | `ecology.ts` `meadowGeometry` + `engine.ts` `plantDeform`：细长柔韧带状海草（`Zostera/Posidonia`）、多株错落疏密、根锁弧长守恒行波与柔和叶鞘根部过渡。 |
| **浅中水海带 & 断崖巨藻** (`G26`: `DropoffKelp` 9；`reef_water.ecology` 30；`coast_stream` 活跃近岸 86) | `9` 断崖 + `30` 浅中水 + 流式近岸 | 旧 `Kelp_OceanFrond`（276 tris）直立草丛状，浅水与深水断崖无形态分化；`reef_foliage.gdshader` 仅在 `!broad_frond` 启用行波，海带行波失效；`DropoffKelp[0]` 被 `dropoff_rim_north_Body_0` 掩埋 **`4.881 m`**。 | `ecology.ts` `kelpGeometry`：深水巨藻（`Macrocystis`）具抓附器、曲柄主茎、叶柄接合处泪滴形气囊（pneumatocyst）与螺旋褶边宽叶；浅中水海带（`Laminaria`）无气囊，柔性波浪宽叶。 |
| **脑珊瑚 & 盘珊瑚** (`SeaArtA02`: `A02BrainCoralBoulders` 8、`A02PlateCoralShelves` 10；`G26`: `MassiveCorals` 10、`BranchingCorals` 12；`ecology`: 17 脑 + 20 枝) | 35 脑珊瑚 + 10 盘珊瑚 + 32 保护枝状珊瑚 | `reef_brain_coral_a02.gdshader:56` 的 `floor(world_point * 0.5)` 在 2 m 网格面直接把脑珊瑚一刀横切，粗大低频斑马纹缺乏真实生物沟纹；`A02BrainCoralBoulders` **`8 / 8`**、`A02PlateCoralShelves` **`10 / 10`** 均被岩体掩埋；`PlateCoral_Shelf[1]` 呈惨白低模折纸且穿刺 `BrainCoralBoulders[0]`；TheRLab CC-BY-4.0 `BranchingCorals`（`10,499 tris`）完好需严格保护。 | `CORAL_AUTHORING.json` 群体层次与无缝 3D 有机肌理：无 UV/世界格接缝的细密迷宫沟纹 + 珊瑚萼隔片微浮雕，多层盘状珊瑚真实依附岩肩且与脑珊瑚/枝珊瑚分区错落。 |

---

## 2. F1｜有界品质生产补正与独立开关（`473df3822a494d2b8b3e25f64319b7d0c3b7fdf2`）

严格遵循 MultiMesh 合批、**运行期零逐株逐帧物理查询**、不改共享海洋引擎/光学库/地形/存档/猫咪/LA01/LA02：

1. **原创 CC0-1.0 生物植物与珊瑚资产包**（`tools/blender/build_life_art_03_flora_coral.py` → `godot/assets/reef/reef_flora_coral_la03_cc0.glb`，`266,408 B = 260.16 KiB`，SHA-256 `36978ab73db4039d18cfa7f76dd8f9e01431eca500abf5016565c730a6d5a5d3`，已登记 `godot/assets/reef/LICENSES.md`）：
   - `LA03_Seagrass_Core / Mid / Edge`（`560 / 408 / 248 tris`）：自然弯曲的 `Zostera/Posidonia` 海草带状叶束（顶点色编码 `R=叶龄、G=归一化柔性高程、B=单叶独立相位`），根部柔埋 `-0.05 m` 无悬空。
   - `LA03_Kelp_Laminaria`（`580 tris`）：抓附根须 + 5 枝无气囊柔韧褶边海带叶，用于浅中水与流式近岸。
   - `LA03_Kelp_GiantDropoff`（`2,088 tris`，`4.45 m` 高）：仅用于深水 `G26 DropoffKelp`，含抓附器、16 段弯曲主茎、12 枚黄金角螺旋排列泪滴形气囊及 11 段平滑褶边宽叶。
   - `LA03_BrainCoral_DomeA / B`（`1,280 / 1,280 tris`）与 `LA03_PlateCoral_Shelf`（`1,152 tris`）：多叶瓣有机脑珊瑚半球与 4 层叠加 `Montipora/Turbinaria` 盘珊瑚（UV.x 编码生长边缘梯度）。
2. **植物流体与生物着色升级**（`godot/shaders/reef_foliage.gdshader`）：门控 `la03_flora_mode` 实现单叶错相行波、近岸低频涌浪、根部锁定与弧长守恒压降（不再橡皮拉伸），同步修复 `broad_frond` 海带行波；海草转为半透明海橄榄绿与柔和沙橄榄叶鞘（消除黑根与陆生草坪感），海带/巨藻具纹理透光与金榄气囊高光。
3. **无接缝生物珊瑚着色升级**（`godot/shaders/reef_brain_coral_a02.gdshader`）：门控 `la03_coral_mode` 用 `MODEL_MATRIX[3].xyz` 单群落稳定种子彻底消除 `floor(world_point * 0.5)` 中缝横切，以高频各向同性 3D Gyroid 实现 50/50 圆润迷宫脑沟 + 垂直隔片微浮雕与钙质暖色活体色差；盘珊瑚呈现同心生长纹与暖奶油边缘（消除惨白过曝）。
4. **一次性启动贴岩与去掩埋 + 独立可逆开关**（`godot/scripts/main.gd`、`world_loader.gd`、`sea_art_a02.gd`）：
   - 独立开关 `life_art_03_enabled`（仅在完整候选 `g34c_enabled` 且 `sea_art_a02` 已挂载、未传 `--no-life-art-03` 时开启；附诊断子开关 `--no-la03-flora`、`--no-la03-coral`），传 `--no-life-art-03` 精确回退 `3215def3` 植物与珊瑚表现而不影响 LA01 材质与 LA02 动物行为。
   - `_ground_reef_la03()` 仅在启动第 3 物理帧执行一次（固定 `422` 次启动射线，**30 s 运行窗内物理查询增量 `= 0`**），将 `A02Seagrass` 206 丛、`A02BrainCoralBoulders` 8 处、`A02PlateCoralShelves` 10 处（含 `PlateCoralShelves[1]` 移出 `BrainCoralBoulders[0]` 穿刺位）与 `DropoffKelp` 9 株全部贴实到真实岩面/海床并锁死水线净空 `>= 1.50 m`，完整保留 4 处中央采摘留白与 12+20 株 TheRLab `BranchingCorals`。

---

## 3. F2｜原生 L2 验收与原始证据（全部由 `build_evidence.py` 从最终原件自动复算核验）

### 3.1 运行时挂载、去掩埋与安全净空对照（`LA03-A01..A04`）

全部数值直接提取自最终原始文件 `f0_baseline_3215def3`、`f2_vis_off`（`473df382 --no-life-art-03`）与 `f2_vis_on`（`473df382`）：

| MultiMesh 群组 | 实例数 | F0 (`3215def3`) 岩下掩埋 | 配对 OFF (`--no-life-art-03`) 岩下掩埋 | 配对 ON (`LA03`) 岩下掩埋 | 配对 ON 最小距水线 (`minTopToWaterlineM`) |
|---|---|---|---|---|---|
| `A02SeagrassCore` | `72` | `20` | `20` | **`0`** | `2.289 m` |
| `A02SeagrassMid` | `78` | `15` | `15` | **`0`** | `1.392 m` |
| `A02SeagrassEdge` | `56` | `15` | `15` | **`0`** | `1.509 m` |
| **浅礁海草总计** | **`206`** | **`50`** | **`50`** | **`0`**（48 丛避岩移位，4 采摘留白完整） | `>= 1.392 m` |
| `A02BrainCoralBoulders` | `8` | `8` | `8` | **`0`** | `1.161 m` |
| `A02PlateCoralShelves` | `10` | `10` | `10` | **`0`**（`idx 1` 解除与脑珊瑚穿刺） | `1.215 m` |
| `G26 DropoffKelp` | `9` | `1`（埋深 `4.881 m`） | `1` | **`0`** | **`1.506 m`**（安全 `>= 1.35 m`） |
| `G26 BranchingCorals`（保护） | `12` | `0` | `0` | **`0`**（网格与材质 100% 未动） | `0.855 m` |
| `G26 MassiveCorals` | `10` | `0` | `0` | **`0`** | `1.200 m` |

前后动态对照与 1280×720 实机静帧（全部零猫入镜、真实玩家相机）：
- 并排 15 s 动态对比片（左 BEFORE `--no-life-art-03` ｜ 右 AFTER `LA03 ON`）：[meadow-before-after.mp4](evidence/life-art-03/media/meadow-before-after.mp4)（`4,060.44 KiB`）· [kelp-before-after.mp4](evidence/life-art-03/media/kelp-before-after.mp4)（`1,575.77 KiB`）
- 6 组配对静帧：[v1_before](evidence/life-art-03/media/v1_meadow_sightline_before.jpg) / [v1_after](evidence/life-art-03/media/v1_meadow_sightline_after.jpg) · [v2_before](evidence/life-art-03/media/v2_seagrass_roots_before.jpg) / [v2_after](evidence/life-art-03/media/v2_seagrass_roots_after.jpg) · [v3_before](evidence/life-art-03/media/v3_dropoff_kelp_before.jpg) / [v3_after](evidence/life-art-03/media/v3_dropoff_kelp_after.jpg) · [v4_before](evidence/life-art-03/media/v4_brain_coral_close_before.jpg) / [v4_after](evidence/life-art-03/media/v4_brain_coral_close_after.jpg) · [v5_before](evidence/life-art-03/media/v5_coral_colony_mid_before.jpg) / [v5_after](evidence/life-art-03/media/v5_coral_colony_mid_after.jpg) · [v6_before](evidence/life-art-03/media/v6_foraging_clearing_before.jpg) / [v6_after](evidence/life-art-03/media/v6_foraging_clearing_after.jpg)
- 原生游动路线实拍：[la03-native-meadow.jpg](evidence/life-art-03/media/la03-native-meadow.jpg) · [la03-native-dropoff.jpg](evidence/life-art-03/media/la03-native-dropoff.jpg)

### 3.2 四窗正式配对 30 秒原画质性能（`LA03-A05`，最终锁定源码 `473df382`）

环境：Apple M4 16GB · Godot 4.7.2 Metal Forward+ · `1920×1080` Medium FSR2 `0.77` · `60 cap / VSync` · 完整候选栈；四窗全部经 `run_fullstack.sh --thermal-run` 严格热监督，**四窗全程均满足 `thermalState=nominal`、`powerMode=AC_FULL`、`gameExit=0`、`manifestErrors=[]`、30 s 窗内植物物理查询增量 `= 0`**：

| 路线 / 开关 | 时长 / 帧数 | FPS (`N*1000/sum`) | P95 floor / nearest-rank (ms) | P99 floor / nearest-rank (ms) | Max / `>33.333` / `>50` / `>100` ms | DC / Tris / Nodes / Res | VRAM / RSS峰 / GPU均 / 整机功耗 |
|---|---|---|---|---|---|---|---|
| **浅礁草甸+珊瑚 ON** | `30.726 s / 1824` | **`59.363`** | `19.609 / 19.651` | `21.665 / 21.689` | `130.927` / `4` / `4` / `3` | `367 / 824,805 / 4,126 / 2,262` | `2,958.02 MiB / 880.8 MiB / 90.7% / 11.66 W` |
| **浅礁草甸+珊瑚 OFF** | `30.785 s / 1844` | `59.898` | `19.841 / 19.841` | `21.487 / 21.509` | `48.357` / `2` / `0` / `0` | `329 / 909,885 / 4,126 / 2,260` | `2,957.81 MiB / 1,004.6 MiB / 89.9% / 24.41 W` |
| **浅礁差值 (ON − OFF)** | — | `-0.535 (-0.89%)` | **`-0.232 ms`** | `+0.178 ms` | — | `+38 / -85,080 / 0 / +2` | `+0.21 MiB / -123.8 MiB` |
| **断崖巨藻+珊瑚缘 ON** | `30.611 s / 1827` | **`59.684`** | `21.094 / 21.112` | `22.541 / 22.579` | `33.891` / `1` / `0` / `0` | `297 / 708,635 / 4,068 / 2,219` | `2,959.45 MiB / 590.5 MiB / 96.9% / 9.68 W` |
| **断崖巨藻+珊瑚缘 OFF** | `30.823 s / 1845` | `59.859` | `20.923 / 20.932` | `22.797 / 22.805` | `32.906` / `0` / `0` / `0` | `286 / 701,627 / 4,068 / 2,217` | `2,927.25 MiB / 891.6 MiB / 96.3% / 28.59 W` |
| **断崖差值 (ON − OFF)** | — | `-0.175 (-0.29%)` | `+0.171 ms` | **`-0.256 ms`** | — | `+11 / +7,008 / 0 / +2` | `+32.20 MiB / -301.1 MiB` |

- 四窗全部满足 **`>= 45 FPS`** 与 **`P95 <= 23.012 ms`**，MultiMesh 批处理保持不变，节点数零净增。GPU 帧时在 Metal 4.7.2 下 `NOT_AVAILABLE`。
- **诚实尖峰与告警披露**：`native_meadow_on` 窗口内 4 帧 `>33.333 ms` 恰好落在等间隔第 `429 (111.642 ms)、889 (130.927 ms)、1349 (53.638 ms)、1809 (119.418 ms)` 帧（精准每 `460` 帧出现一次，与运行期植物物理查询增量 `0` 无关，属既有周期流送/腿间转向抖动），99.78% 帧低于 `33.333 ms`；退出 `7 Texture RID` 告警沿用既有 `ENG-12` 与资源常驻 `PARTIAL`。全部 11 次中间/失败运行已在 `index.json` 如实登记。

### 3.3 原生玩法、隔离 `F5/F9`、两类离返与全开关保护矩阵（`LA03-A06` / `LA03-A07`）

- **原生操作（16/16 checks 全真）**：`N/Y`（水肺/面镜）、`Ctrl` 下潜、`W`/鼠标实游、蝶鱼 `J` 观察、盘鲍与冠螺 `E` 实采、手记 `Esc` 退出全通。
- **隔离 `F5/F9`（7/7 子项全真）**：`schemaVersion=2.1.0 / townStory=g33b / residentLife v3 / diveJournal=g34c`；主档与 `.bak` 精确轮转（首存 `8b18785f96b813d6` → 复存主档 `e520df0336e24ea0`、`.bak`=`8b18785f96b813d6`）；水下 `F9` 同水柱安全上浮（`toast="已在存档海域上浮。背包物品已保留。"`）；上浮后真实水面移动 **`3.52 m`**；二次 `F9` 主备字节零变化。
- **两类离返生命周期全通**：
  1. 水面/干岸显隐恢复：水面游泳（`surfaceEyeY=0.254 m`）保持水下草甸可视，原生步行上干岸（`dryShoreEyeY=2.149 m >= 1.2 m`）确认 `A02ShallowReefHabitat` 隐藏（`hiddenAboveWater=true`），返回水下复潜完全恢复（`restoredUnderwater=true`）。
  2. 全程离岸（`x=1.5`）→ 返回浅礁（`x=42`）复潜：`g34b_marine` 正常释放复挂，植物与珊瑚计数（海草 206、脑珊瑚 8、盘珊瑚 10、枝珊瑚 12、G26 巨珊瑚 10、断崖巨藻 9、MultiMesh 7 节点）、LA02 动物数量、LA01 刺参材质绑定与有界 G26 缓存 100% 守恒，零重复挂载。
- **开关隔离矩阵（6 组合全通，`exit=0 / errors=[]`）**：
  - 全栈 ON：`g34c=true / a02=true / la01=5 / la02=true / la03=true`
  - `--no-life-art-03`：`g34c=true / a02=true / la01=5 / la02=true / la03=false`（精确恢复 `3215def3` 植物与珊瑚，LA01/LA02 无损）
  - `--no-life-art-01`：`la01=0 / la02=true / la03=true`
  - `--no-life-art-02`：`la01=5 / la02=false / la03=true`
  - `--no-sea-art-a02`：`a02=false / la03=false`（安全禁用零报错）
  - `--no-g34c-dive-journal`（旧入口）：`g34c=false / la01=0 / la02=false / la03=false`
- **19 个真实存档路径保护**：`real-save-fingerprints.json` 逐字节核验 `19 / 19` 完全不变（`match=true`）。

---

## 4. 质量债务诚实保留、复现命令与 WSL1.0

- **明确保留不关闭**：LA02 独立 QA 新记 `OP-16` 垂向突跳 P2（`143/9,804 = 1.46%`、蓝吊峰 `13.36 m/s`、断崖鲱鱼 `3.61 m/s`）、`OP-13/14/15` 余项与 Lance 人工审美签收（`NOT_RUN`）、章鱼回栖、海洋公共光学、`G30-GTM-COMMERCIAL-CAT-LICENSE` P0 商业发行阻断、`OP-25 / PERF-THERMAL-01`、`RENDER-JITTER-01`、`SEA-01-LIFECYCLE-EQUIV`、`ENG-12`（退出 `7 Texture RID`）、资源常驻 `PARTIAL` 及全部既有质量债。
- **复现命令与单开关回退**：
```bash
cd "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20"
SRC=473df3822a494d2b8b3e25f64319b7d0c3b7fdf2
# 1. 挂载审计、6 机位静帧与 2x15 s 动态对比（ON / OFF）
bash tools/godot/life_art_03/run.sh "$(mktemp -d /tmp/la03-on.XXXXXXXX)" "$SRC" --f0 --la03-tag after
bash tools/godot/life_art_03/run.sh "$(mktemp -d /tmp/la03-off.XXXXXXXX)" "$SRC" --f0 --la03-tag before --no-life-art-03
# 2. 开关隔离矩阵
bash tools/godot/life_art_03/run.sh "$(mktemp -d /tmp/la03-no-la01.XXXXXXXX)" "$SRC" --f0 --la03-only flags --no-life-art-01
bash tools/godot/life_art_03/run.sh "$(mktemp -d /tmp/la03-no-la02.XXXXXXXX)" "$SRC" --f0 --la03-only flags --no-life-art-02
bash tools/godot/life_art_03/run.sh "$(mktemp -d /tmp/la03-no-a02.XXXXXXXX)" "$SRC" --f0 --la03-only flags --no-sea-art-a02
bash tools/godot/life_art_03/run.sh "$(mktemp -d /tmp/la03-legacy.XXXXXXXX)" "$SRC" --legacy --la03-only flags
# 3. 四窗正式 30 s 原生性能与玩法/隔离存档/两类离返
bash tools/godot/life_art_03/run.sh "$(mktemp -d /tmp/la03-meadow-on.XXXXXXXX)" "$SRC" --native --life-art-case meadow
bash tools/godot/life_art_03/run.sh "$(mktemp -d /tmp/la03-meadow-off.XXXXXXXX)" "$SRC" --native --life-art-case meadow --no-life-art-03
bash tools/godot/life_art_03/run.sh "$(mktemp -d /tmp/la03-dropoff-on.XXXXXXXX)" "$SRC" --native --life-art-case dropoff
bash tools/godot/life_art_03/run.sh "$(mktemp -d /tmp/la03-dropoff-off.XXXXXXXX)" "$SRC" --native --life-art-case dropoff --no-life-art-03
```
- **WSL1.0**：登记工作树 `3` 个，新增完整 worktree = `0`；工作空间根目录 `14,652,572 KiB`（`~13.97 GiB`），磁盘可用 `40 GiB`；`handoff/evidence/life-art-03/` 总计 `8,219.82 KiB`（`8.03 MiB`，含 2 段 15 s 并排 MP4、14 张静帧、33 份 gzip 原件与 7 份结构化台账）。
- **原始证据入口**：[index.json](evidence/life-art-03/index.json) · [gates.json](evidence/life-art-03/gates.json) · [flora-coral-audit.json](evidence/life-art-03/flora-coral-audit.json) · [performance.json](evidence/life-art-03/performance.json) · [protection.json](evidence/life-art-03/protection.json) · [isolated-replay.json](evidence/life-art-03/isolated-replay.json) · [real-save-fingerprints.json](evidence/life-art-03/real-save-fingerprints.json)

**停机声明**：完成本轮第一次许可过滤 GitHub 开发快照与匿名 HTTP 200 / SHA-256 逐字节核验后立即停止，等待研发总控实际外审与 Lance 审阅；未自行启动独立 QA、OCEAN-ART、CAT-ART 或任何后续阶段。

---

## 5. 独立 L2 定向 QA 复验与 QA-0 勘误（2026-12-16 · 零生产改动验证 `473df382`）

- **独立门禁裁决**：`DEV_GATE=PASS_SCOPED`（开发原记录保留）· `QA_LEVEL=L2` · **`QA_STATUS=PARTIAL`** · **`ART_SAMPLE_GATE=PARTIAL`** · **`RESOURCE_RESIDENCE_GATE=PARTIAL`** · **`ENGINEERING_GATE=READY_TO_ADVANCE_RECOMMENDED`** · `PRODUCT_GATE=HOLD` · `PRODUCTION_GATE=HOLD` · `WORKSPACE_GATE=PASS` · `LANCE_ART_SIGNOFF=NOT_RUN`
- **锁定与保护**：相对 `473df3822a494d2b8b3e25f64319b7d0c3b7fdf2` 生产源码、场景、资产、生成器、着色器、`LICENSES.md`、共享光学/地形/存档/冻结剧本零差异；19 个真实存档路径前后逐字节一致；工作树 3 个、新增完整 worktree = `0`。
- **QA-0 许可与口径勘误（不修改锁定 `LICENSES.md` 或开发原件）**：
  - `godot/assets/reef/LICENSES.md` 仍记旧版 `235.87 KiB / 8b677d6b... / b195d060...`，实际锁定 `reef_flora_coral_la03_cc0.glb` 为 `266,408 B (260.16 KiB) / 36978ab73db4039d18cfa7f76dd8f9e01431eca500abf5016565c730a6d5a5d3`，生成器 `build_life_art_03_flora_coral.py` 为 `29,980 B / e1ed6d864c34a8b89c5286017084aadd2e665f1a295f9c218fbea06bd0c2ead6`（已核实无外部导入、固定种子、100% 原创 CC0-1.0，须后续开发方受控元数据补正）。
  - 纠正开发 `shader=null` 摘要遗漏、水线「锁死 `>=1.50 m`」口径（全 8 角包络实测 `0.978–2.055 m`，安全无出水）及 `gates.json` 7 项→8 项映射；11 项开发失败/中间运行本地 `11/11` 全部存在。
- **QA-A / QA-B 独立实测**：
  - 实际挂载与保护：206 海草、8 脑珊瑚、10 盘珊瑚、9 断崖巨藻均已绑定真实 LA03 网格/着色器/uniform/顶点色，中心掩埋/悬空均 `0`，全 8 角包络零出水，4 处采摘留白根中心侵入 `0`（外摆 `+0.35 m` 处有 1–6 丛轻触边沿），TheRLab 枝状珊瑚（`10,499 tris`）100% 保护。
  - 独立发现非阻断 P2 / ART 留项：全对 3D AABB 检测显示 ON 仍有 `20` 对珊瑚重叠（含 `brain_0_vs_plate_1` 重叠 `[1.030, 0.905, 1.438] m`，OFF 为 22 对）；陡坡 5 点边缘支撑存在 `>0.35 m` 高差（脑 4/8、盘 7/10、草 28/206、巨藻 9/9）；近景视觉仍需 Lance 签收，故 `ART_SAMPLE_GATE=PARTIAL`。
  - 6 组回退矩阵（实际网格+uniform）、16/16 原生控制、7/7 隔离 `F5/F9`、两类离返及**真实流式分块卸载重挂**（离区至镇区返回后 `streamedTilesUpgraded` 由 `25→30`）全通。
- **QA-C 正式性能、460 帧长帧归因与固定机位资源归因（`PARTIAL`，四窗全 `exit=0 / nominal / AC_FULL / groundingQueryDelta=0`）**：
  - 浅礁 ON（独立非对称路线，移动 `60.59 m`）：`59.869 FPS / P95 19.758 ms / Max 90.806 ms`（0 帧 `>100 ms`）vs OFF `59.968 / 19.711 ms / Max 35.167 ms`。
  - 断崖 ON（移动 `62.88 m`）：`59.821 FPS / P95 20.686 ms / Max 38.063 ms` vs OFF `59.996 / 20.907 ms / Max 35.273 ms`。
  - **460 帧周期长帧归因**：证实开发 `429/889/1349/1809` 全部落在固定 3 航腿折返点 `feet≈[38.9–39.1, -1.48, 9.65–9.71]`；独立非对称路线上 460 帧周期完全消失；偶发 ON 尾帧（`90.806 ms`）受 Metal GPU timer `NA` 限制未彻底隔离，保留 `PARTIAL` 与既有 `RENDER-JITTER-01 P0`。
  - **3 固定机位 ON−OFF 资源归因**：DC `-2..+0`、Tris `+4,232..+5,664`、VRAM `+0.08..+0.20 MiB`、Res `+2`，证实开发 `+38 DC / +32 MiB` 非 LA03 常驻开销。
- **独立 QA 证据入口**：[独立报告](evidence/life-art-03/qa/REVIEW.md) · [独立门禁](evidence/life-art-03/qa/gates.json) · [QA-0 勘误](evidence/life-art-03/qa/qa0-errata.json) · [几何与绑定](evidence/life-art-03/qa/flora-coral-geometry.json) · [性能与长帧归因](evidence/life-art-03/qa/performance-spikes.json) · [回退与保护](evidence/life-art-03/qa/protection-rollback.json) · [索引](evidence/life-art-03/qa/index.json)
- **独立 QA 停机声明**：完成第二次许可过滤 GitHub 快照及匿名 SHA256 核验后立即停止，等待研发总控最终外审与 Lance 审批；未启动 LA03-R01、OCEAN-ART、CAT-ART 或任何后续阶段。

---

## 6. 受控元数据补正与总控终审勘误（`TE-LIFE-ART-03-METADATA-CLOSURE` · 2026-12-16）

- **总控终审裁决**：`APPROVE_PARTIAL_CONDITIONAL`（基于 `d4c5a182b9079acb5f71be4ef83c0bfeb2c9f04d`，不启 LA03-R01，零运行/零重导/零生产逻辑返工）。
- **受测生产源码锚点不变**：实机证据仍锚定 `473df3822a494d2b8b3e25f64319b7d0c3b7fdf2`（本补正仅更新 `godot/assets/reef/LICENSES.md` 与追加勘误，不冒充重测源码版本）。除 `LICENSES.md` 外，全部 Godot 运行时代码、资产、场景、着色器及 Blender 生成器 Blob SHA 与 `473df382` 100% 一致。
- **`LICENSES.md` 已补正**：GLB `266,408 B / 260.16 KiB`（SHA-256 `36978ab73db4039d18cfa7f76dd8f9e01431eca500abf5016565c730a6d5a5d3`）；生成器 `29,980 B`（SHA-256 `e1ed6d864c34a8b89c5286017084aadd2e665f1a295f9c218fbea06bd0c2ead6`）。
- **总控四项勘误（保留原件）**：(1) 独立草甸 ON 原始 `checks` 为 `15/15`（植物查询零增量由 `groundingQueryDelta=0` 另证）；(2) 流式升级累计 `25→30` 但逐分块检测计数均为 `0`，完整重挂证据降为 `PARTIAL`；(3) 珊瑚 AABB 重叠与外围地形高差为几何风险指标，不等同于实际网格穿刺或悬空；(4) 固定机位资源成本结论仅限受测范围。 [元数据补正勘误](evidence/life-art-03/qa/metadata-closure-errata.json)
- **停机声明**：发布单次元数据补正快照并匿名校验后立即停止，等待总控核验与 Lance 最终审批；未启动 OCEAN-ART 或其他阶段。`PRODUCT_GATE/PRODUCTION_GATE=HOLD`。

---

## 7. 研发总控正式技术收口同步（2026-12-16）

- 研发总控已核验通过 `TE-LIFE-ART-03-METADATA-CLOSURE`（本地 `8848c1f22a7bd1fa1d2f4b584a629fd587a4a5cf` / 公开快照 `0296d6c20f1ddc6149a0e090f701776409ab3262`），正式裁决 **TE-LIFE-ART-03 技术 `APPROVED_PARTIAL` 收口**，`LICENSE_METADATA_GATE=PASS`、`ENGINEERING_GATE=READY_TO_ADVANCE`，不启动 `LA03-R01`。
- 保留全部历史开发/独立 QA 原始门禁、四项总控勘误、非阻断 P2 风险指标、及既有质量债与商业发行阻断；Lance 已批准推进下一阶段 **TE-OCEAN-ART-01**（详见 [TE-OCEAN-ART-01_RESUME.md](TE-OCEAN-ART-01_RESUME.md)）。
