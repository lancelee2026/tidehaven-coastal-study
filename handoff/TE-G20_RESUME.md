# TE-G20-COAST-PRODUCTION · 独立 QA PARTIAL

本轮在独立工作树 `HS09-TE-G20`（分支 `te-g20/coast-production`，基于 G19 最终提交本地 `a50c29b` / [公开 `625d4b3`](https://github.com/lancelee2026/tidehaven-coastal-study/commit/625d4b3f6b6df9424757459f5de6a21fecc14e3d)）完成近岸人工地形生产、可编辑自然过渡带与冻结 G19 程序化远海核心的无缝合流，并提供隔离海岸切片与可回退正式试玩候选（`--g20-coast`）。

开发源码检查点：本地 `f910e9c8ddaca1085c9b45c297f3be6586cc9c2c` / [公开 `ba6ab2c`](https://github.com/lancelee2026/tidehaven-coastal-study/commit/ba6ab2cbaeca8157d0ebb4c8192d905f18379c7d)（开发实机原件可从该固定提交恢复）。默认 G18 正式试玩入口（不带 `--g20-coast`）与冻结 G19 实验核心（`godot/experiments/g19/`）均保持原样未改，**本轮维持 G18 为正式默认，不切换默认地图，不启动 G21**。

---

## 启动命令

从 `HS09-TE-G20` 根目录执行（Apple Silicon macOS, Godot 4.7.2-stable）：

```zsh
G=/Applications/Godot.app/Contents/MacOS/Godot

# 1. 隔离 G20 海岸切片（近岸人工地形 + 扫描岩 + G19 远海无缝合流，零游戏存档）
"$G" --path godot --resolution 1280x720 res://experiments/g20/coast_slice.tscn

# 2. 可回退正式小镇 + G20 海岸候选（必须显式 --g20-coast，自动隔离至 tidehaven_g20_candidate_save.json）
"$G" --path godot --resolution 1920x1080 -- --world town --g20-coast --upsampling fsr2-77

# 3. G18 正式默认回退（100% 保持原样，不启用 G20）
"$G" --path godot --resolution 1920x1080 -- --world town --upsampling fsr2-77

# 4. 冻结 G19 纯海床实验（100% 保持原样）
"$G" --path godot --resolution 1920x1080 res://experiments/g19/world.tscn

# 5. 开发复跑最小真实键鼠验证（切片 + 生产候选 + G18 回退核对）
"$G" --path godot --resolution 1280x720 --script "$PWD/tools/godot/g20/slice_smoke.gd" -- --out-dir /tmp/g20-slice-smoke
"$G" --path godot --resolution 1920x1080 --script "$PWD/tools/godot/g20/prod_smoke.gd" -- --world town --g20-coast --upsampling fsr2-77 --g10-qa-slot /tmp/g20-prod-smoke/qa_save.json --out-dir /tmp/g20-prod-smoke
"$G" --path godot --resolution 1280x720 --script "$PWD/tools/godot/g20/prod_smoke.gd" -- --world town --check-g18-default --out-dir /tmp/g20-prod-smoke
```

重生成可编辑近岸地形源数据、等高图与剖面图（纯 Python 确定性构建，无隐藏手工状态）：

```zsh
python3 tools/godot/g20/build_coast_terrain.py --plot /tmp/g20-design/contour_and_profiles.png
```

---

## 坐标桥接、等高图与剖面

唯一可逆坐标转换实现在 [`godot/scripts/coast_coords.gd`](../godot/scripts/coast_coords.gd)（行列式 `+1`，刚体 90° 旋转+平移，零镜像）：

| 坐标系 | 水面高度 `Y` | 转换关系 |
|---|---|---|
| 正式小镇生产世界 `W` (`ground-height.bin` / `coastal_town_01.json` / `reef-canyon-waters.json` / `coast.json`) | `0.034 m` | `W = (79.0 - R.z, R.y - 8.966, R.x + 9.2)` |
| 冻结 G19 程序化远海 `R` (`experiments/g19/survey.gd`, 原 Web Reef Canyon) | `9.000 m` | `R = (W.z - 9.2, W.y + 8.966, 79.0 - W.x)` |
| 历史 T01 (`95d766b:t01/geo.js`) | `0.0 m` | 原 `HOME(0,15,72)` 仅留存 G19 隔离实验，本轮不再作为正式小镇海岸母体 |

- **可编辑地形源与生成产物**：[`tools/godot/g20/coast_design.json`](../tools/godot/g20/coast_design.json) + [`tools/godot/g20/build_coast_terrain.py`](../tools/godot/g20/build_coast_terrain.py) 生成 `209×177` 精对齐 G19 整米格点数据 [`godot/assets/coast_g20/coast_height.bin`](../godot/assets/coast_g20/coast_height.bin)（144 KiB）、四通道材质遮罩 [`godot/assets/coast_g20/coast_mask.bin`](../godot/assets/coast_g20/coast_mask.bin)（144 KiB，`R=岩/陡坡, G=草坡, B=碎石径, A=过渡权重`）与元数据 [`godot/assets/coast_g20/coast_meta.json`](../godot/assets/coast_g20/coast_meta.json)，覆盖正式世界 `W.x ∈ [-49, 127]`, `W.z ∈ [-102.8, 105.2]`。
- **地形等高图与 4 条代表剖面（`P1–P4`）**：[`docs/terrain/te-g20-contour-and-profiles.jpg`](../docs/terrain/te-g20-contour-and-profiles.jpg)。采用精确 2D 欧氏距离场（EDT）从现有真实小镇岸线向外自然延展浅滩、西南/北缓坡岬角与浅礁沙道，根治旧 G17/G18/G19 在 `W.x=21` 处 `22 m` 断槽及长段直立挡墙。
- **锚点与外圈边界精度**（见 [`handoff/evidence/te-g20/development.json`](evidence/te-g20/development.json)）：
  - 外圈接缝误差（相对冻结 G19 `bed_vertex`）：**`0.000000 m`**（32 m 分块边界完全连续）。
  - 全部 7 处正式小镇地标/码头/小屋锚点高差：**`0.0000–0.0101 m`**（`<= 1.01 cm`）。
  - 全部 9 处水下稳定采样点（6 处浅礁 `reef_canyon_*` + 3 处沉船区 `reef_coast_s2_*`）高差：**`0.0000–0.0130 m`**（`<= 1.30 cm`），沉船底床 `-26.830 m`、船体 `-24.320 m`。

---

## 本轮改动与资产复用

- **公共地形流式与单一真相源**：[`godot/scripts/coast_world_stream.gd`](../godot/scripts/coast_world_stream.gd) 复用冻结 G19 `survey.gd` + `reef-profiles.bin` + `reef-canyon-ecology.glb`，在生产世界坐标下运行 `17×17` 分块流式、2 圈同源碰撞与生态、3 圈滞回释放、工作线程数组构建与缺块回撤（`passage_ready`），并向 `coastal_ocean.gdshader` 注入同源 `177×209 FORMAT_RF` 水深图。
- **多材质自然海岸与去拉伸岩石**：
  - 新增 [`godot/shaders/coast_surface.gdshader`](../godot/shaders/coast_surface.gdshader)，复用既有草地/沙地/碎石径/扫描岸岩/礁砂与波面焦散图集，陡坡与岩石走世界空间三平面投影（Triplanar），消除纯砂覆盖与竖向拉伸。
  - 升级 [`godot/shaders/reef_substrate.gdshader`](../godot/shaders/reef_substrate.gdshader) 增加 `triplanar_stone = true`，消除 G19 `north-depth.jpg` 暴露的深水岩壁竖向 UV 拉伸（默认向后兼容）。
  - 复用 `godot/assets/town/g11a-coast-scans.glb`（Poly Haven CC0）在南/西南/北岬角嵌入 14 处扫描岸岩，采用 5 点底盘最低地表埋入（消除首版切片截图暴露的 2 处下坡边缘轻悬空）。
- **可回退正式生产候选接入（`--g20-coast`）**：最小增量接入 `main.gd`、`world_loader.gd`、`reef_water.gd`、`player_controller.gd`、`shore_foraging.gd` 与 `coastal_ocean.gdshader`（`outside_bed_y` 默认保持 `-5.0`，仅 G20 设为 `-23.5`）。在 `--g20-coast` 下移除静态 `Bed_0..6` 与旧 `Coast_s*`，保留 13 块历史浅礁 `ReefBank_0..12`、恢复历史 `s2_0.glb` 沉船外体 `ReefTimber` 与发现手记、保留 21 处完整采集点（12 岸边 + 6 浅礁 + 3 沉船区），并自动隔离测试存档为 `user://tidehaven_g20_candidate_save.json`（不改正式用户 `tidehaven_save_v2.json`）。
- **零新购资产、零重研渲染**：未引入第三方付费或新下载素材，未改动 GI/阴影/渲染后端与默认画质。

---

## 开发最小真实输入验证结果（macOS M4, Godot 4.7.2 Forward+）

原始 JSON 见 [`handoff/evidence/te-g20/development.json`](evidence/te-g20/development.json)，精选 5 张实机 JPEG（总计 `1.35 MiB`，加等高图总计 `1.52 MiB`）见 [`handoff/screenshots/te-g20/`](screenshots/te-g20/)：

1. **隔离海岸切片（`slice_smoke.gd`, 1280×720, 真实键鼠）**：
   - 6 处跨地貌（陆地、潮线、浅礁、原西南失败角、西南水下缓坡、深礁谷）物理射线 vs 同源查询偏差均为 **`0.0000 m`**；
   - 成功入水潜游并安全返回水面（`returnedAboveWater=true`）；5 点底盘埋入修复后，首版截图中的岸岩悬空已复验消除；深水岩壁三平面无竖向拉伸；进程退出零告警。
2. **可回退生产候选（`prod_smoke.gd --world town --g20-coast --upsampling fsr2-77`, 1920×1080）**：
   - 6 栋正式建筑、猫咪、3 名居民全部存活；`legacyStaticBedsCount=0`、`legacyCoastSectorsActive=0`、`historicalReefBanksKept=13`、`historicalWreckMounted=true`、`totalForageNodes=21`；
   - 开放海床 4 处采样（`x=21.93` 接缝、浅礁 `(38,9.8)`、西南水下 `(32,36)`、旧 G18 边界外深海 `(196,140)`）射线与同源查询偏差均为 **`0.0000 m`**，沉船位置 `(64,60)` 命中船体 `-25.0335 m`（底床 `-26.830 m`）并触发 `沉木湾的旧船` 发现记录；
   - 越过旧 G18 边界至 `(196, 140)` 分块就绪、返回小屋海滩陆地成功、隔离存档写出成功；累计分块 `loads=480 / releases=164 / active=316 / pending=0`；
   - 针对生产首跑截图中发现的 `Far meadow` 西南角浅绿切块与 `s2_0` 挂载日志报错已完成单次定向修复并复测消除（`04-prod-sw-coast-natural-slope.jpg` 已无绿切块、无挡墙）。
3. **G18 默认入口回归核对（`--world town --check-g18-default`）**：
   - 确认 `g20CoastMode=false`、`g20StreamNull=true`、`sessionPath="user://tidehaven_save_v2.json"`、6 栋建筑 + 猫 + 3 居民 100% 沿用 G18 生产基线。

---

## 已知局限与交接 Sol Medium 独立 QA 清单

以下项诚实标为未执行或未关闭，请 Sol Medium 独立 QA 接手核验：

- **待 Sol Medium 独立 QA 执行（`NOT_RUN`）**：
  1. `1920×1080` FSR2 0.77 正式 30 s M4 性能门禁（含新分块流式加载期间帧率/P95/P99 与小屋雨夜基线复测）；
  2. 2–3 趟远海往返分块卸载/重建内存与 RID 驻留验证 + 缺块故障注入（`--g20-fail-east`）安全回撤验证；
  3. `--g20-coast` 跨进程保存/重开存档验证，以及与 G18 默认入口互相切换零污染核查；
  4. 独立多角度海岸审查（小屋门廊→海滩→浅礁回望小镇→西南/北岬角→沉船→远海）。
- **已知残余观察项**：
  - 从水下浅礁低仰角（如 `(35.6, -2.44, 9.83)`）紧贴海床回望 `W.x = 21.93`（旧 `Ground` `0.519 m` 网格与 G20 `1.0 m` 网格接缝线）时，可见约 1 像素级细微虚线接缝（碰撞 `deltaM = 0.0000 m`，岸上视角与西南坡视角不可见），留待 QA 评估是否作为后续精修项；
  - 既有 G18 正式进程退出 `7 Texture RID` 告警未在本轮修改，维持历史基线状态；
  - Windows 实机、人工听感、猫咪/居民历史项及负责人最终自然美术签收均为 `NOT_RUN` / `PARTIAL`。

---

## 独立 QA · PARTIAL

实际被测源码为 `f910e9c`（零修改引擎/地形源码），由独立测试脚本 [`tools/godot/g20/qa.gd`](../tools/godot/g20/qa.gd)（连续 `InputEventKey` / `InputEventMouseMotion` 驱动，含真实开门出屋路线）与既有 [`tools/godot/qa_g17_cottage.gd`](../tools/godot/qa_g17_cottage.gd) 在 Apple M4 Metal 4.0 Forward+（Godot 4.7.2-stable，G12-A + FSR2 0.77，`1478×831 -> 1920×1080`）完成独立验证。明确区分**隔离实验切片**与**可回退正式候选**证据：

### 1. 隔离海岸切片（`res://experiments/g20/coast_slice.tscn`）
- **自然海岸与非预设角度 PASS（待负责人最终美术签收）**：实跑陆地→北侧非预设岬角→海面回望海湾→西南原 G19 失败角水下→深礁谷（`13.9 m`）回望 5 角度，见 [`01-qa-slice-north-headland.jpg`](screenshots/te-g20/01-qa-slice-north-headland.jpg) 与 [`02-qa-slice-deep-triplanar.jpg`](screenshots/te-g20/02-qa-slice-deep-triplanar.jpg)。草坡/沙滩/岩岸分层自然、浪花水线贴合、扫描岸岩接地无悬空、彻底消除长段人工挡墙与深水岩石竖向 UV 拉伸。6 处跨地貌射线与同源高程查询差均为 **`0.0000 m`**，退出零告警。原始数据：[`qa-slice.json`](evidence/te-g20/qa-slice.json)。

### 2. 可回退正式生产整合候选（`--world town --g20-coast --upsampling fsr2-77`）
- **全流程玩法、历史契约与跨进程读档 PASS**：
  - 真实开门出屋→海滩→北侧非预设沿岸→浅礁→西南水下→越过旧 G18 边界（`W.x = 182.2`）→发现沉船（`arrive:coast_wreck_point_reyes` / `沉木湾的旧船`，船体碰撞 `Wreck` 于 `-25.0335 m`）→实采历史稳定 ID `reef_coast_s2_0_wreck_conch`（连按两次 `E` 仅计 `reef_conch = 1`，无重复奖励）→返岸上陆（`water_mode = LAND`）→失败兑换原子回滚（`GRANT_ROLLED_BACK`，保留 `reef_conch = 1`）→正常兑换 `offer_stoneware_cup` 得 `decor_stoneware_cup`（手记保留 `reef_conch: 1` 与沉船发现）→`J/Esc` 手记开关→`F5` 写入隔离档 `/tmp/g20-qa/prod_loop_save.json`。
  - **独立新进程重开验证 PASS**（OS PID `22915`，[`qa-relaunch.json`](evidence/te-g20/qa-relaunch.json)）：`F9` 恢复后沉船发现、手记、已扣海螺余额与再生状态（`generation: 1`, `available: false`, `nextAt: 280.85`）完全一致，不因世界重建产生重复奖励。
- **两趟往返资源回收与缺块回撤 PASS**：
  - 监测分块 `(0, 8)` 在两趟远海航行（`W.x = 182.2` 及 `W.x = 182.2, Z = 46.9`）中均真实卸载（`releases: 0 -> 90 -> 158 -> 239 -> 310`）并在返回同一中心 `(0, 1)` 后重建（新 `instance_id`，`bed_hash = 477757970` 完全一致）。
  - 同一中心稳定采样（`origin_start -> trip1_return -> trip2_return`）：`active 324 -> 319 -> 323`、`near 36 -> 31 -> 35`、`pending 0 -> 0 -> 0`、`nodes 2580 -> 2497 -> 2530`、`resources 1909 -> 1909 -> 1909`、`video_mem 2282.80 -> 2282.83 -> 2283.08 MiB`、`static_mem 235.57 -> 241.47 -> 246.66 MiB`，无无界累积（[`qa-prod.json.gz`](evidence/te-g20/qa-prod.json.gz)）。
  - 故障注入 `--g20-fail-east`（[`qa-fault.json`](evidence/te-g20/qa-fault.json)）：缺失分块 `(0, -1)` 前安全停在 `X = 78.999 m`，向西回撤至 `X = 60.889 m` 并命中就绪海床（`deltaM = 0.0000 m`）。
- **生产整合海岸视觉 PARTIAL（发现非预设视角材质接缝）**：
  - 岸边水线、浅礁回望、原西南失败角（[`04-qa-prod-sw-underwater.jpg`](screenshots/te-g20/04-qa-prod-sw-underwater.jpg)）与沉船盆地（[`05-qa-prod-wreck-discovery.jpg`](screenshots/te-g20/05-qa-prod-wreck-discovery.jpg)）自然流畅、无挡墙无拉伸。
  - **北侧非预设视角新发现**（[`03-qa-prod-north-coast-seam.jpg`](screenshots/te-g20/03-qa-prod-north-coast-seam.jpg)）：从北侧海面回望鹈鹕岬（Pelican Point）时，沿 `W.x = 21.93` 陆上接缝可见较明显的直边色差（旧 `Ground` 浅绿草面与 G20 较深褐岩坡材质不连续）；连同水下极低仰角 `x = 21.93` 1 像素级细缝一并记为 `PARTIAL` 待后续收口。
- **1080p FSR2 0.77 性能门禁 FAIL（`--g20-coast` 候选退化，G18 默认对照 PASS）**：
  - **跨区流式 30 s（`--g20-coast`）**：`29.991 s`，`1,048` 采样，**`34.94 FPS`**、**`P95 38.268 ms`**、`P99 39.753 ms`、`Max 67.164 ms`（期间新载 `85` 块，`max_gen_us = 11.32 ms`，`max_commit_us = 0.39 ms`）——**未达 `>= 45 FPS / P95 <= 33.3 ms` 门禁（FAIL）**。
  - **小屋雨夜带猫且自购灯亮 30 s（`--g20-coast`，`town_default-table_lamp-5` 实亮，`panel_frames = 0`）**：**`35.41 FPS`**、**`P95 44.426 ms`**、`P99 45.633 ms`、`Max 315.765 ms`（[`qa-rain-g20.json.gz`](evidence/te-g20/qa-rain-g20.json.gz)）——**未达 `>= 45 FPS / P95 <= 23.012 ms` 门禁（FAIL）**。
  - **同会话 G18 默认对照（不带 `--g20-coast`，同一存档与同亮自购灯）**：**`50.41 FPS`**、**`P95 20.788 ms`**（[`qa-rain-g18-control.json.gz`](evidence/te-g20/qa-rain-g18-control.json.gz)）——**PASS**。A/B 对照实证 `-15.0 FPS / +23.6 ms P95` 退化直接源于 `--g20-coast` 常驻可见的 324 块三平面 `coast_surface.gdshader` 海床分块与完整小镇/小屋灯光并发提交，属架构/着色器分档问题，按分工交回开发与外审评估（后续可对远海分块回退轻量单面 `reef_substrate.gdshader` 并在室内/陆上按需裁切水下分块）。
- **退出告警与未测项**：正式进程退出仍报既有 `7 Texture RID` + `10–23 ObjectDB`（`FAIL` 未变）；Windows、原生渲染比例、人工听感与负责人最终自然美术签收仍为 `NOT_RUN`。

