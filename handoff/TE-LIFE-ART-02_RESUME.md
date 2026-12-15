# TE-LIFE-ART-02 · 海洋生物行为与生命感品质生产（L2 开发交接）

- **日期 / 执行方**：2026-12-15 · Antigravity 正式接管（以实际工程文件、Git 历史、`AGENTS.md`、既有 `RESUME` 与质量台账为事实源）
- **正式生产工作树与分支**：`HS09-TE-G20` · `te-g31/home-life`（唯一生产工作树，新增完整 worktree = `0`）
- **最终锁定生产源码 SHA**：`3215def3b1618ddf51c46ace694d0d3e1b63c24a`（相对锁定基线 `c62fffdeea0519a3cfb441d9c8f7b5912c022b60` 仅改 5 个 `godot/scripts/*.gd` 文件，`+533 / -47` 行；零着色器、零公共海洋/地形/存档/冻结剧本/二进制资产修改）
- **继承锚点**：上一轮锁定生产源码 `c62fffdeea0519a3cfb441d9c8f7b5912c022b60` · 上一轮本地 QA HEAD `1d7037092a624a94056329fbfb0cad63ff07565a` · 上一轮公开快照父节点 `25b0e65318e5f4c66845b4de1fa95da62a7bef71`
- **前序收口同步**：Lance 已批准 **LIFE-ART-01 技术 `APPROVED_PARTIAL` 收口**（独立 L2 `PARTIAL`、存档与双水域正式性能 `PASS_SCOPED`、美术样本与资源常驻 `PARTIAL`、Lance 人工美术签收 `NOT_RUN`、开发复合断言失败与无效样本保留、G34-C 原 `FAIL` / R01 独立 `PASS_SCOPED` / `G34C_SAVE_ROLLBACK_01` `CLOSED_VERIFIED_SCOPED` 保留；不启材质 R01，不重开 ENV/G34）。
- **本轮门禁总表**：`DEV_GATE=PASS_SCOPED` · `QA_LEVEL=L2` · `QA_STATUS=NOT_RUN` · `ENGINEERING_GATE=READY_FOR_REVIEW` · `PRODUCT_GATE=HOLD` · `PRODUCTION_GATE=HOLD` · `WORKSPACE_GATE=PASS` · `LANCE_ART_SIGNOFF=NOT_RUN`

---

## 1. B0｜实际根因与历史 `bluetime@72c124f` 对照

全部代码审计以本地 `HS09-TE-G20` 与只读归档 `HS09-Tidehaven/baselines/reef-source.tar.gz`（`lancelee2026/bluetime@72c124f6d396ff4caee53944c37db42bcc63d807`）为据：

| 工作包 | 实际对象与数量 | B0 实机根因（`c62fffde` / `--no-life-art-02` 实测） | 历史 `bluetime@72c124f` 对照 |
|---|---|---|---|
| **OP-13 · 残舱鲱鱼** | `wreck_interior_g28.gd` · 6 条 `pacific-herring.glb`（沿用 LA01 真实材质与尺度锚点） | 网格头部朝 **`+X`** 且内置 `StrokeSin` / `StrokeCos` 两个尾摆 BlendShape。旧实现 `node.rotation.y = atan2(vel.x, vel.z)` 将 **`+Z` 鱼侧身**对准速度方向，导致全部 6 条鲱鱼长期 **`90.70°` 横向漂移**，且从未驱动两个 BlendShape（始终 `0.000 / 0.000`）。现有残舱椭圆轨迹自身碰撞为 `0/130`。 | `sea-life.ts` 使用推进方向切线朝向 + 正弦/余弦双形态尾摆（与 G26 断崖鲱鱼同类机制），头朝前推进并随转弯倾斜。 |
| **OP-15 · 海龟划水** | `reef_g25_life.gd` · 2 只海龟（`turtle_shallow_cruiser`、`turtle_dropoff_glider`） | 网格头部朝 `+X`（`rot.z` 为俯仰，`rot.x` 为横滚）。旧实现把 `0.055*cos(cycle*TAU)` 浮沉与床高写入 `_eval_turtle_pos()`，再对 `0.25 s` 前后位移差做 `atan2(vel.y, horiz_spd)`，直接把每个划水周期的上下浮沉求导进俯仰，造成 `±18.4°` 满幅跷跷板（跨度 `36.8°`，单步跳变 `15.0°–17.4°`，22 s 内反转 `17` 次）；且未探测礁岩露头，实测撞岩 **`54/201`**（`reef_rim_south`）与 **`86/201`**（`octopus_shelter_east`）。 | `turtle-swim.ts` 与 `engine.ts:759-762` 将游动周期 `bob` 与俯仰完全解耦，`turtleClimb` 仅来自 `steerAboveReef()` 地形抬升，绝不对 `bob` 求导。 |
| **OP-16 · 近礁鱼群避障** | `reef_g26_habitat.gd`（21 蓝吊、6 小丑鱼、12 断崖鲱鱼）+ `reef_marine_g34b.gd`（4 铜带蝶鱼），共 43 条近礁鱼 | 全部礁岩露头/阶梯岩/`coast_world_stream` 巨石均为 `collision_layer=3` 的精确 1:1 `ConcavePolygonShape3D`（无底层物理架构错配）。旧 G26 蓝吊/小丑鱼仅查平滑沙床 `_sample_bed()`，断崖鲱鱼固定 `Y=-2.35`，201 采样帧（~22 s）检出 **`2,898`** 次鱼体 3D 包络穿岩（`blue_tang: 1,088`、`clownfish: 1,193`、`dropoff_herring: 617`）；旧 G34-B 蝶鱼仅做 `±0.24 m` 无前瞻探测，检出 **`2`** 次撞岩（`@StaticBody3D@93`）。 | `landscape.ts` 使用 `steerAboveReef()` / `reefPassHeight()` 提前抬升轨迹并保持平滑越岩，不靠高频重射线或僵硬瞬移。 |

---

## 2. B1｜有界生产补正与可逆开关（`3215def3b1618ddf51c46ace694d0d3e1b63c24a`）

仅修改 5 个脚本，**零新增永久节点、纹理、网格、投影灯**，零修改共享海洋、着色器、地形、存档结构、冻结剧本、外海鲸豚与猫咪：

1. **`godot/scripts/main.gd`（`+14` 行）**：新增独立开关 `life_art_02_enabled`（仅在完整候选链 `g34c_enabled` 且未传 `--no-life-art-02` 时启用，另保留 `--no-la02-herring / --no-la02-turtle / --no-la02-avoid` 诊断控制），向 `wreck_interior`、`sea_life`、`reef_habitat`、`g34b_marine` 透传；关闭 `--no-life-art-02` 精确恢复 `c62fffde` 运动/碰撞分支而不触碰 LIFE-ART-01 材质绑定。
2. **`godot/scripts/wreck_interior_g28.gd`（OP-13）**：主动爆发-滑行速度调制，用右手正交基 `Basis(cur_dir, up_v, across)` 将 `+X` 鱼头对齐速度并叠加自然转弯滚转与柔和俯仰，按实速驱动内置 `StrokeSin` / `StrokeCos` 尾摆 BlendShape；原 6 条鱼身份、尺度、锚点与 LA01 材质 100% 保留。
3. **`godot/scripts/reef_g25_life.gd`（OP-15）**：恢复 `0.44 Hz` 舒缓划水-滑行节律，将 `bob` 浮沉彻底移至平滑巡航高度之后（不再求导进俯仰），以平滑偏航/俯仰/转弯滚转 + `±2.6°` 划水微仰取代满幅跷跷板；每 `0.12 s` 执行全鳍展宽度（`±1.10 m`）+ `1.45/2.75 m` 前瞻礁岩探测，结合 `1.45 m/s` 爬升速率上限与 `waterline - 0.58 m` 安全水下净空上限实现提前柔和越岩。
4. **`godot/scripts/reef_g26_habitat.gd`（OP-16）**：在浅礁区建立固定有界 `72×52` `float32` 惰性 `O(1)` 礁顶缓存（固定 `14.98 KiB`，`0.5 m` 网格，离区/复返自动重置），为 21 蓝吊、6 小丑鱼、12 断崖鲱鱼提供前瞻柔和抬升与浅顶向海侧偏；原数量、分布与中央采摘留白零改动。
5. **`godot/scripts/reef_marine_g34b.gd`（OP-16）**：仅为 4 条近礁铜带蝶鱼增加 6 向足迹+前瞻平滑越岩（零修改外海宽吻海豚与座头鲸）。

---

## 3. B2｜L2 实机自测矩阵与原始证据（最终锁定源码 `3215def3`）

### 3.1 行为与 3D 鱼体包络对照（`LA02-A01..A04`）

全部使用真实玩家相机（`pilot.camera` + `reef.underwater_env`，固定诊断观测点已显式标注，不替代原生路线）：

| 指标 | B0 基线 (`c62fffde`) | 配对 OFF (`3215def3 --no-life-art-02`) | 配对 ON (`3215def3`) | 判定 |
|---|---|---|---|---|
| **OP-13 残舱 6 鲱鱼朝向误差（中位 / P95）** | `90.50° / 93.70°` | `90.70° / 94.30°` | **`1.70° / 7.80°`** | 消除横漂 |
| **OP-13 尾摆 BlendShape 峰值 `(Sin, Cos)`** | `(0.000, 0.000)` | `(0.000, 0.000)` | **`(0.959, 0.958)`** | 主动摆尾 |
| **OP-13 残舱碰撞事件** | `0 / 131` | `0 / 131` | **`0 / 132`** | 零穿模 |
| **OP-15 `turtle_shallow_cruiser` 俯仰跨度 / 最大步跳 / 反转** | `36.8° / 13.60° / 26` | `36.8° / 15.00° / 17` | **`23.0° / 1.60° / 5`** | 消除跷跷板，非冻结 |
| **OP-15 `turtle_shallow_cruiser` 撞岩帧** | `52 / 200` | `54 / 201` | **`0 / 200`** | 零撞岩 |
| **OP-15 `turtle_dropoff_glider` 俯仰跨度 / 最大步跳 / 峰值速** | `36.8° / 17.40° / 0.85 m/s` | `36.8° / 17.40° / 0.85 m/s` | **`13.4° / 2.40° / 1.27 m/s`** | 平滑越岩无突跳 |
| **OP-15 `turtle_dropoff_glider` 撞岩帧** | `86 / 200` | `86 / 201` | **`0 / 200`** | 零撞岩 |
| **OP-16 蓝吊 (21) 3D 包络穿岩事件** | `525` | `1,088` | **`0`** | 显著消除 |
| **OP-16 小丑鱼 (6) 3D 包络穿岩事件** | `543` | `1,193` | **`0`** | 显著消除 |
| **OP-16 断崖鲱鱼 (12) 3D 包络穿岩事件** | `275` | `617` | **`0`** | 显著消除 |
| **OP-16 铜带蝶鱼 (4) 3D 包络穿岩事件** | `1` | `2` | **`0`** | 显著消除 |
| **OP-16 近礁 43 鱼总穿岩事件（~22 s / 200+ ticks）** | `1,344` | `2,900` | **`0`** | `PASS_SCOPED` |

并排动态对比片与实机静帧（全部零猫入镜、真实玩家相机）：
- [herring-before-after.mp4](evidence/life-art-02/media/herring-before-after.mp4) · [herring-before-near.jpg](evidence/life-art-02/media/herring-before-near.jpg) · [herring-after-near.jpg](evidence/life-art-02/media/herring-after-near.jpg) · [wreck-native-headlamp-on.jpg](evidence/life-art-02/media/wreck-native-headlamp-on.jpg)
- [turtle-before-after.mp4](evidence/life-art-02/media/turtle-before-after.mp4) · [turtle-after-clearance.jpg](evidence/life-art-02/media/turtle-after-clearance.jpg)
- [reef-avoidance-before-after.mp4](evidence/life-art-02/media/reef-avoidance-before-after.mp4) · [reef-fish-after-avoidance.jpg](evidence/life-art-02/media/reef-fish-after-avoidance.jpg)

### 3.2 正式配对 30 秒原画质性能（`LA02-A07`，全部最终源码 `3215def3`）

环境：M4 16GB · Godot 4.7.2 Metal Forward+ · `1920×1080` Medium FSR2 `0.77` · `60 cap / VSync` · 完整 G12/G20–G34C/CORE/A01–A03/S2-B/ENV R01/LA01；全部通过 `tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run` 严格热监督。
**供电与热态诚实披露**：四段正式窗入/出窗热态全部为 **`nominal`**，供电全部为 **`AC_CHARGING`（`100%` 外接 AC、`finishing charge` 涓流补电）**——ON 与 OFF 之间热态及供电严格等价；与历史 LA01 `AC_FULL` 基线的供电标签差异如实披露，未修改或掩饰任何 `host.json` 原始字段。外海未改代码，继承 G34-B/C 正式 30 s 证据。

| 场景 / 开关 | 时长 / 帧数 | FPS (`N*1000/sum`) | P95 floor / nearest-rank (ms) | P99 floor / nearest-rank (ms) | Max / `>33.333` / `>50` / `>100` ms | 移动 / 深度 / 视锥可见 | DC / Tris / Nodes / VRAM / RSS峰 | 30 s 动物更新与射线增量 |
|---|---|---|---|---|---|---|---|---|
| **近礁 ON** | `30.804 s / 1840` | **`59.732`** | `20.391 / 20.391` | `22.468 / 22.509` | `125.983` / `2` / `1` / `1` | `67.06 m` / `0.68–0.84 m` / `107/143` | `275 / 776k / 4117 / 2926.7 MiB / 962.6 MiB` | G26 鱼更新 `75,855`（仅 `578` 惰性射线，`1075/3744` 格）；G25 龟更新 `3,890`（`5,368` 射线）；G34B 射线 `7,800` |
| **近礁 OFF** | `30.805 s / 1838` | `59.667` | `20.702 / 20.704` | `22.974 / 23.096` | `88.145` / `3` / `2` / `0` | `67.11 m` / `0.68–0.84 m` / `107/143` | `275 / 776k / 4117 / 2926.7 MiB / 1042.7 MiB` | `0 / 0 / 0`（恢复 `c62fffde`） |
| **残舱 ON** | `30.754 s / 1838` | **`59.764`** | `19.219 / 19.223` | `22.134 / 22.140` | `34.356` / `1` / `0` / `0` | `46.68 m` / `25.47–25.84 m` / `72/143` | `190 / 491k / 3981 / 2958.7 MiB / 982.3 MiB` | G28 鲱鱼更新 `11,442`（6 条全程活跃驱动） |
| **残舱 OFF** | `30.829 s / 1840` | `59.685` | `19.334 / 19.334` | `22.285 / 22.354` | `43.155` / `1` / `0` / `0` | `46.64 m` / `25.47–25.84 m` / `69/143` | `185 / 489k / 3981 / 2990.7 MiB / 1026.3 MiB` | `0`（恢复 `c62fffde`） |

- 四窗全部满足 **`>= 45 FPS`** 且 **`P95 <= 23.012 ms`**，ON 相对 OFF 无帧率或 P95 退化（近礁 `+0.065 FPS / -0.311 ms P95`、残舱 `+0.079 FPS / -0.115 ms P95`），节点数与资源数零净增。GPU 帧时在 Metal 4.7.2 `NOT_AVAILABLE`（如实标 `NA`）；CPU 渲染均值 `0.700–0.778 ms`。
- 诚实保留记录：近礁 ON 单次 `125.983 ms`（及 OFF 单次 `88.145 ms`）瞬时尖峰及退出 `7 Texture RID / 5 ObjectDB` 告警，沿用既有 `OP-25 / SEA-01-LIFECYCLE-EQUIV / ENG-12` 与资源常驻 `PARTIAL`。另说明：`b2_perf_reef_on` 进程返回码 `1` 仅因初版将诊断布尔 `acFullAtEntry=false` 误放入 `checks` 字典触发 `life_runner` 严格全真校验，全部 14 项功能/性能检查均为 `true` 且 `errors=[]`；其余三段已迁入 `powerMeta` 均返回 `0`，全部原件（含先前 11 次失败/中间诊断）均在 `index.json` 如实登记。

### 3.3 原生操作、隔离存档、离返与可逆保护（`LA02-A05` / `LA02-A06`）

- **原生操作**：`N/Y`（水肺/面镜）、`Ctrl` 下潜、蝶鱼 `J` 观察、近礁盘鲍与冠螺 `E` 采集、残舱 `F` 手电与旧扇贝 `E` 采集全通。
- **隔离 `F5/F9`**：同一运行拆分验证 `schemaVersion=2.1.0 / townStory=g33b / residentLife v3 / diveJournal=g34c`、`.bak` 轮转、非空物品与观察保全、水下 `F9` 同水柱安全上浮（`toast` 含「上浮」）、上浮后真实水面 `W` 移动（`>= 1.0 m`）、二次 `F9` 与主备字节零变化（7/7 子项全真）。完整故障注入保留上一轮 `1d703709` `PASS_SCOPED`。
- **真实离区/返回**：原生步行离岸至 `x=8.34` 再返回 `x=42` 重新下潜，动物数量（龟 2、蓝吊 21、小丑鱼 6、断崖鲱鱼 12、残舱 12、G34B 7）、`cachedMeshes=4` 与 LA01 刺参材质绑定 100% 守恒，G26 礁顶缓存有界无泄漏。
- **2×2 + 旧入口开关隔离**：
  - 完整栈 ON：`lifeArt02Enabled=true`（4 模块全开），LA01 `lifeBindings={herring:6, wreck_sand_star:2, wreck_pencil_urchin:4, conch:1, cucumber:1}`。
  - `--no-life-art-02`（LA02 OFF + LA01 ON）：`lifeArt02Enabled=false`（4 模块全关，鲱鱼回归 `90.70°` & `(0,0)`），**LA01 材质 100% 原样保留**。
  - `--no-life-art-01`（LA01 OFF + LA02 ON）：`lifeBindings={}`，**LA02 4 模块保持全开且驱动鲱鱼尾摆**。
  - `--no-g34c-dive-journal`（旧入口）：`lifeBindings={}` 且 `lifeArt02Enabled=false`。
- **19 个真实存档路径指纹**：全部逐字节一致（`realSavePathsUnchanged=true`，仅 `tidehaven_save_v2.json` 存在 `5273 B`，sha256 `2ee30d2dcfef6fd9bedca6d0e3f8fd20133771f1485a4c4bd385f69ca967e78a`，其余 18 路径缺失）。冻结剧本与资产零改动。

---

## 4. OP-13 / OP-15 / OP-16 分项裁决与残余债（`LA02-A08`）

- **`OP-13`（残舱鲱鱼行为）**：开发自测 `PASS_SCOPED`（待独立 L2 QA 与 Lance 人工观感签收后方可最终关闭）；LA01 材质偏亮留项维持原口径。
- **`OP-15`（海龟跷跷板与绕岩）**：开发自测 `PASS_SCOPED`（待独立 L2 QA 与 Lance 人工观感签收）；超长多周期轨迹相位边缘留待独立 QA 观察。
- **`OP-16`（近礁鱼群穿礁）**：开发自测 `PASS_SCOPED`（200+ ticks 从 `2,900` 次降至 `0` 次，待独立 L2 QA 与 Lance 人工观感签收）。
- **明确保留不关闭**：`OP-14` 材质余项、海草/海带/珊瑚形态（LIFE-ART-03）、章鱼完整回栖、海洋公共光学、猫咪 `G30-GTM-COMMERCIAL-CAT-LICENSE` P0 发行阻断、OP-01～25 其余条目、`PERF-THERMAL-01`、`RENDER-JITTER-01`、`SEA-01-LIFECYCLE-EQUIV`、`ENG-12`、资源常驻 `PARTIAL`、Lance 人工音画签收 `NOT_RUN`。

---

## 5. 复现命令、回退与 WSL1.0 统计

```bash
cd "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20"
SRC=3215def3b1618ddf51c46ace694d0d3e1b63c24a
# 1. 行为与 3D 避障配对诊断（ON / OFF）
bash tools/godot/life_art_02/run.sh "$(mktemp -d /tmp/la02-on.XXXXXXXX)" "$SRC" --b0 --la02-tag after
bash tools/godot/life_art_02/run.sh "$(mktemp -d /tmp/la02-off.XXXXXXXX)" "$SRC" --b0 --no-life-art-02 --la02-tag before
# 2. 开关组合与旧入口隔离
bash tools/godot/life_art_02/run.sh "$(mktemp -d /tmp/la02-la01off.XXXXXXXX)" "$SRC" --b0 --no-life-art-01 --la02-only flags
bash tools/godot/life_art_02/run.sh "$(mktemp -d /tmp/la02-legacy.XXXXXXXX)" "$SRC" --legacy --la02-only flags
# 3. 正式配对 30 s 原生性能与玩法/隔离存档/离返
bash tools/godot/life_art_02/run.sh "$(mktemp -d /tmp/la02-reef-on.XXXXXXXX)" "$SRC" --native --life-art-case reef
bash tools/godot/life_art_02/run.sh "$(mktemp -d /tmp/la02-reef-off.XXXXXXXX)" "$SRC" --native --life-art-case reef --no-life-art-02
bash tools/godot/life_art_02/run.sh "$(mktemp -d /tmp/la02-wreck-on.XXXXXXXX)" "$SRC" --native --life-art-case wreck
bash tools/godot/life_art_02/run.sh "$(mktemp -d /tmp/la02-wreck-off.XXXXXXXX)" "$SRC" --native --life-art-case wreck --no-life-art-02
```

- **单开关即时回退**：运行期追加 `--no-life-art-02`（不影响 LIFE-ART-01）；源码级回退可按 5 文件增量 revert 回 `c62fffde`。
- **WSL1.0**：登记工作树仍为 3 个（`HS09-T01.6`、`HS09-TE-G20`、`HS09-TE-RC2-FINAL`），新增完整 worktree = `0`；工作空间根目录 `14,597,352 KiB`（`~13.92 GiB`，较起手 `+7.8 MiB`），磁盘可用 `42 GiB`；本轮 `handoff/evidence/life-art-02/` 净体量 `7.68 MiB`。
- **原始证据入口**：[index.json](evidence/life-art-02/index.json) · [gates.json](evidence/life-art-02/gates.json) · [behavior-before-after.json](evidence/life-art-02/behavior-before-after.json) · [obstacles-before-after.json](evidence/life-art-02/obstacles-before-after.json) · [performance.json](evidence/life-art-02/performance.json) · [isolated-replay.json](evidence/life-art-02/isolated-replay.json) · [protection.json](evidence/life-art-02/protection.json) · [real-save-fingerprints.json](evidence/life-art-02/real-save-fingerprints.json)

**停机声明**：本轮开发交接与第一次许可过滤 GitHub 快照发布后立即停止，等待研发总控实际外审与 Lance 审阅；未自行启动独立 QA 或任何后续阶段。

---

## 6. 独立 L2 定向 QA 复验与 QA-0 勘误（2026-12-15 · 零生产改动验证 `3215def3`）

- **独立门禁裁决**：`DEV_GATE=PASS_SCOPED`（开发原记录保留，附 QA-0 勘误）· `QA_LEVEL=L2` · **`QA_STATUS=PARTIAL`** · **`ENGINEERING_GATE=READY_TO_ADVANCE_RECOMMENDED`** · `PRODUCT_GATE=HOLD` · `PRODUCTION_GATE=HOLD` · `WORKSPACE_GATE=PASS` · `LANCE_ART_SIGNOFF=NOT_RUN`
- **锁定与保护**：相对 `3215def3b1618ddf51c46ace694d0d3e1b63c24a` 生产源码、场景、资产、着色器、海洋/地形/存档/冻结剧本零差异；19 个真实存档路径前后逐字节一致；工作树 3 个、新增完整 worktree = `0`。
- **QA-0 勘误（不修改开发原始文件）**：开发正文曾混入中间诊断数，以最终原始 gzip 复算为准：近礁异常总事件 B0=`2,800`（200 ticks：蓝吊 997、小丑 1,188、断崖鲱鱼 614、蝶鱼 1）、OFF=`2,940`（204 ticks：1,115 / 1,209 / 614 / 2，其中 `1,508` 仅中心低净空、`447` 仅包络、`985` 兼具、另含 2 次非岩体 layer 16 `ReefCaptureShape`）、ON=`0`（200 ticks）；OFF 双龟最大步变实为 `14.60°/19.80°`、命中 `54/87`（204 样本）；G26 缓存 `3,744×4=14,976 B` 实为 `14.625 KiB`（非 14.98 KiB）；`b2_perf_reef_on` 原始 `gameExit=1`（`acFullAtEntry=false`，`stop=null`），11 项失败/中间诊断均已核验本地存在。
- **QA-A / QA-B / QA-C 独立实测**：
  - **OP-13 鲱鱼（`PASS_SCOPED`）**：`StrokeSin/Cos` 峰值 `(0.960, 0.960)`，右手正交基 `det=1.000 / maxDot=0.0000`，`+X` 朝向中位 `1.80°`（OFF `91.10°`），船体碰撞 `0/996`（15 次为停驻玩家 layer 4 胶囊）。
  - **OP-15 双海龟（`PASS_SCOPED`）**：连续 `30.89 s / 13.64` 完整划水周期，水平朝向中位 `0.60° / 0.10°`（最大 `2.00° / 1.80°`；澄清开发 `19.1°/73.9°` 系 3D 速度混入 `vel.y`），躯干与左右鳍尖岩体命中均 `0`，玩家靠近避让激活（`0→0.369 m`）。
  - **OP-16 近礁 43 鱼与 G26 缓存（`PARTIAL`，新发现非阻断 P2）**：`33.62 s / 9,804` 样本真岩体命中 `0`、低净空 `0`、出水 `0`（最小水线净空 `0.697 m`）、栖息深度分层保持；G26 缓存抽检 63/27 格与新鲜射线偏差 `0.000 m`，水上暂停与离岸返区 2 次往返均正常清空重建。独立检出 `143/9,804`（1.46%）陡崖肩部垂向突跳（`|vy|>1.8 m/s`，蓝吊峰 `13.36 m/s`、断崖鲱鱼 `3.61 m/s`），源于硬下限 `maxf(smooth_y, hard_y - 0.02)`，登记为非阻断 P2 归 `OP-16`。
  - **原生控制、隔离 `F5/F9`、离返与回退矩阵（`PASS_SCOPED`）**：全部原生输入、7/7 隔离 `F5/F9`、原生离返、2×2+旧入口开关隔离及外海无污染全通。
- **QA-D 四窗正式 30 秒性能（`PASS_SCOPED`，全部 `gameExit=0`、`nominal`、`AC_FULL`）**：
  - 近礁 ON（相机深 `1.21–1.29 m`，移动 `65.45 m`）：`59.825 FPS / P95 20.150 ms / Max 103.602 ms`（30 s 生产射线 `13,714` 次 ≈ `448/s`）vs 近礁 OFF `59.894 FPS / P95 19.945 ms / Max 69.785 ms`。
  - 残舱 ON（深 `25.47–25.84 m`，移动 `46.63 m`）：`59.846 FPS / P95 19.851 ms / Max 29.679 ms` vs 残舱 OFF `59.662 FPS / P95 19.268 ms / Max 31.113 ms`。另观测残舱下潜时 G25/G26 仍在水平预算半径内执行更新与射线（非阻断 P3）。保留 3 份独立 QA 负样本/失败记录（解析错误、礁石阻挡航段、热态 `fair` 入口拦截）。
- **独立 QA 证据入口**：[独立报告](evidence/life-art-02/qa/REVIEW.md) · [独立门禁](evidence/life-art-02/qa/gates.json) · [QA-0 勘误](evidence/life-art-02/qa/qa0-errata.json) · [行为与避障](evidence/life-art-02/qa/behavior-clearance.json) · [性能](evidence/life-art-02/qa/performance.json) · [回退与保护](evidence/life-art-02/qa/protection-rollback.json) · [索引](evidence/life-art-02/qa/index.json)
- **复现命令**：
```bash
cd "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20"
SRC=3215def3b1618ddf51c46ace694d0d3e1b63c24a
bash tools/godot/life_art_02/qa_run.sh "$(mktemp -d /tmp/la02-qa-suite.XXXXXXXX)" "$SRC" --suite --la02-tag qa_on
bash tools/godot/life_art_02/qa_run.sh "$(mktemp -d /tmp/la02-qa-perf-reef.XXXXXXXX)" "$SRC" --perf --life-art-case reef
bash tools/godot/life_art_02/qa_run.sh "$(mktemp -d /tmp/la02-qa-perf-wreck.XXXXXXXX)" "$SRC" --perf --life-art-case wreck
```
- **独立 QA 停机声明**：完成第二次许可过滤 GitHub 快照及匿名 SHA256 核验后立即停止，等待研发总控最终外审与 Lance 审批；未改任何生产源码或资产，未启动 LIFE-ART-03。

---

## 7. 最终技术收口裁决（2026-12-16 · Lance 批准 `APPROVED_PARTIAL`）

- **最终裁决**：Lance 正式批准 **TE-LIFE-ART-02 技术 `APPROVED_PARTIAL` 收口**（锁定生产源码 `3215def3b1618ddf51c46ace694d0d3e1b63c24a` · 本地独立 QA HEAD `037c8cebe716ea1459cbb123a38ffa288483d37b` · 公开父快照 `89f61c96396f7a2d465279b16cde277e511ecd5f`），不启动 LA02-R01，正式授权进入 **TE-LIFE-ART-03**。
- **收口门禁**：`ENGINEERING_GATE=READY_TO_ADVANCE` · `QA_LEVEL=L2` · `QA_STATUS=PARTIAL` · `LANCE_ART_SIGNOFF=NOT_RUN` · `PRODUCT_GATE=HOLD` · `PRODUCTION_GATE=HOLD` · `WORKSPACE_GATE=PASS`。
- **保留留项**：完整保留 QA-0 开发口径勘误、`OP-16` 陡崖垂向突跳非阻断 P2（`143/9,804 = 1.46%`、蓝吊峰 `13.36 m/s`、断崖鲱鱼 `3.61 m/s`）、残舱深潜期间 G25/G26 水平预算半径内更新 P3 观察项、近礁 ON 单次 `103.602 ms` 尖峰、3 份独立 QA 负样本及全部既有历史债务。
