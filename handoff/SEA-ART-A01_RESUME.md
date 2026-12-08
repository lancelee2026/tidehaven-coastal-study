# SEA-ART-A01 · 海岸与浅礁视觉品质样板生产交接（PF2.0 / L1）

**`DEV_GATE: PASS` · `QA_LEVEL: L1`（已如实披露共享着色器/环境变更面供外审裁决是否升 L2 定向 QA，不擅自启动独立 QA）· `QA_STATUS: DEFERRED_TO_EXTERNAL_REVIEW` · `ENGINEERING_GATE: READY_FOR_REVIEW` · `PRODUCT_GATE: HOLD` · `PRODUCTION_GATE: HOLD` · 等待 ChatGPT 外审与负责人签收**

---

## 一、接管基线与检查点

- **工作树**：`/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20`
- **开发分支**：`sea-art/a01-visual-quality`
- **接管基线（SEA-01 最终冻结检查点）**：
  - 本地 HEAD：`c4cfc6be70ff2057501dc5c542a439369180f251`（`qa/sea-01`）
  - 原实际生产源码：`a2363b72a8983e95b9ca6d763bfda80725325e67`
  - 原公开快照：`18400ae011428c71879fe1066561a203523d5afd`
- **SEA-01 口径补正与 A01 归档纯文档检查点**：`5fefe65396d433f2f37b5bf718a466e8298d4867`（补正 `SEA-01` 资源离返冷/热非等价与原 JSON `pass=false`、`SEA-01-D` 代表夹具恢复与实际航行档未复测、登记 `max=114.385 ms` 未归因长帧，未重跑 `SEA-01` QA）
- **本轮实际生产源码提交**：`d1d88ef76fdfa3faeda40d1f07e0881d09fba9d1`
- **最终本地 HEAD 与公开开发快照 SHA**：见本次唯一许可过滤开发快照提交说明。

---

## 二、视觉根因诊断与两处实机品质样板（`--sea-art-a01`）

全部修改均严格受显式候选开关 `--sea-art-a01`（串联在 `--g28-wreck-interior` 之上）与默认 `a01_art_weight = 0.0` 控制；**零新增外部二进制资产**（100% 复用本地既有合法 CC0 / 已校验资产 `outdoors_a8.glb`、`g11a-coast-scans.glb`、`coast_stream.rock_profiles`、`herring-color.jpg`、`wave-focus.webp`），零改动家镇建筑布局、原泊位、12 处赶海点、存档契约及 26 m 沉船深水氛围。

### 样板 1：私人小屋自然海岸（`A01-1`）
- **实机根因**：旧晴天天空（`lighting_env.gd` `cloud_coverage=0.53` + `physical-day.exr` 灰蓝底色）与海面反射参数（`sky_zenith=(0.18,0.39,0.64)`、`fog_color=(0.58,0.71,0.78)`）导致海天均显阴沉灰调；`shore_alpha = smoothstep(0.004, 0.14, depth)` 使 14 cm 浅水即 97% 不透明，岸边缺少清澈浅滩透底感；近岸湿沙高光偏哑，岸岩与上滩草簇零散。
- **生产提升**：
  - `coastal_sky.gdshader` + `lighting_env.gd`（仅 `day` 天气生效，`overcast/night` 为 `0.0`）：提亮晴天为清澈阳光蔚蓝天顶与轻盈暖白流云，降低海天灰雾（`fog_density 0.0014`）。
  - `coastal_ocean.gdshader`（`night` 强制 `a01_art_weight = 0.0`）：升级晴天 Beer-Lambert 水体由近岸清澈祖母绿/青绿（`0.06..1.55 m` 透明透底可见鹅卵石与阳光沙床）平滑过渡至远海宝石蓝，新增浪峰阳光次表面散射、细锐阳光波光与通透泡沫色。
  - `coastal_terrain.gdshader` + `coast_surface.gdshader`：提暖晴天细沙并提升潮间带湿沙镜面光泽（`ROUGHNESS 0.19 / SPECULAR 0.68`），倒映晴空。
  - `godot/scripts/sea_art_a01.gd`：复用 `g11a-coast-scans.glb` 布置 `19` 处高低嵌套岸岩与湿鹅卵石（贴地无碰撞阻挡、避开步道/泊位/赶海点），复用 `outdoors_a8.glb` 在高潮线以上（`y >= 0.62 m`）成簇布置 `40` 处海边草、低灌、雏菊与薰衣草。

### 样板 2：浅礁生态环境与水下纵深（`A01-2`）
- **实机根因**：旧 `reef_optics.gdshaderinc` 在 `3 m` 浅水红光衰减仅 `exp(-0.096)=0.91`，使近景沙床与礁石亮如干沙地而远景骤暗割裂；`reef-canyon-ecology.glb` 海草网格呈硬折片条状；`DropoffHerringBaitball` 直接沿用 `pacific-herring.glb` 未接入 `reef_optics` 的默认材质导致鱼群泛白；海龟腹面高光偏白；脑珊瑚近景纹理平滑缺微浮雕。
- **生产提升**：
  - `reef_optics.gdshaderinc` + `reef_water.gd` + `coast_surface.gdshader` / `reef_substrate.gdshader`：在 `0..11 m` 浅水区间增强红光水柱吸收与双频动态焦散网（在 `11..22 m` 平滑收敛回原深水衰减，**完整保留 26 m 沉船深水氛围**），补足水下沙波纹微法线、礁石海洋微苔色调及 `underwater_env` 青蓝环境反弹与近中远平滑水雾层次。
  - `godot/scripts/sea_art_a01.gd` + `reef_foliage.gdshader`：程序构造光滑 6 段弯曲渐尖自然海草簇网格（每簇 11 条柔和弧形叶片）替换硬折片状海草，新增根部 AO、水流 S 形柔和波摆与透光背光，并在礁岩基脚新增 `17` 处贴边海草簇与 `30` 处钙质碎石（保留中央采摘留白通道）。
  - `godot/shaders/reef_herring_a01.gdshader`：为 `24` 处鲱鱼实例（含礁缘诱饵鱼群）接入 `reef_optics` 透射/焦散与银蓝背腹反荫着色，彻底消除水下发白鱼体。
  - `reef_coral_g26.gdshader`、`reef_fish_g26.gdshader`、`reef_turtle.gdshader`：新增珊瑚钙质微浮雕与隙缝暗部柔和化、热带鱼湿润菲涅尔光泽、海龟腹面水下青蓝落地着色；并增加仅在水下晴天浅礁启用的软圆形浮游微粒（72 粒，零方形伪影）。

### 真实玩家相机同机位 A/B 对照与首轮自检迭代（v1 → v2）
所有前后对照均由 `tools/godot/sea_art_a01/capture_ab.gd` 驱动真实 `player.camera`（挂接真实 `WorldEnvironment` / `underwater_env`，1080p/720p Medium FSR2 0.77，零滤镜后处理）在完全一致坐标、朝向、FOV 与天气下采集。首轮实拍后主动执行一次有界画质迭代修正了 4 项真实瑕疵：(1) 加深晴天天空蔚蓝与远海宝石蓝并降低海天灰雾；(2) 用 32×32 程序径向柔圆贴图替换默认方片消除浮游微粒小白方块；(3) 改为遍历 `sea_life` 全部 `GeometryInstance3D` 使海龟腹面着色实际生效；(4) 调整前景贴边海草避开中央引导沙道并按高潮线过滤上滩植物。

- [私人海岸 BEFORE vs AFTER 同机位对照](screenshots/sea-art-a01/ab_01_private_coast_before_after.jpg)
- [浅礁生态 BEFORE vs AFTER 同机位对照](screenshots/sea-art-a01/ab_02_shallow_reef_before_after.jpg)
- [单张实机：阳光海湾与清澈浅滩](screenshots/sea-art-a01/after_01_coast_cove_native.jpg)
- [单张实机：浅礁海草、焦散与银蓝鱼群](screenshots/sea-art-a01/after_02_shallow_reef_native.jpg)
- [单张实机：雨夜温暖小屋保护核验（`a01_art_weight = 0.0`）](screenshots/sea-art-a01/after_03_rain_night_cottage_protect_native.jpg)

---

## 三、PF2.0 L1 最小原生自测、受影响短观察与回退隔离

运行环境：Apple M4 / AC Power (`100%`) / `lowpowermode=0` / Godot `4.7.2.stable` / Forward+ Metal / `1920×1080` Medium FSR2 `0.77`（单进程，无并发渲染）。

| 检查项 | 实测结果 | 证据文件 |
|---|---|---|
| A01 实装与受影响路线 | `sea_art_a01` 挂载通过（19 岸岩 / 40 海岸植簇 / 24 鲱鱼材质升级 / 光滑海草替换 + 17 贴边簇 / 30 浅礁碎石）；浅礁原生 `KEY_E` 实采 `reef_canyon_conch_01`（`0→1`）PASS；原私人泊位 `(17.26, -0.01, -23.80)` 无阻挡可达 PASS | [dev_verify_summary.json](evidence/sea-art-a01/dev_verify_summary.json) |
| 受影响短性能观察 1 · 阳光私人海岸（12.02 s / 716 帧） | **`59.59 FPS` · `P95 19.538 ms`**（`P99 24.645 ms` / `max 39.186 ms` / 均 `199.1` DC / `oceanA01Weight=1.0`）— **短观察，非正式 30 s QA** | [a01_coast_cove_walk.json.gz](evidence/sea-art-a01/a01_coast_cove_walk.json.gz) |
| 受影响短性能观察 2 · 浅礁全生态潜游（12.00 s / 720 帧） | **`59.99 FPS` · `P95 18.261 ms`**（`P99 20.340 ms` / `max 23.983 ms` / 均 `417.5` DC / `oceanA01Weight=1.0`）— **短观察，非正式 30 s QA** | [a01_shallow_reef_dive.json.gz](evidence/sea-art-a01/a01_shallow_reef_dive.json.gz) |
| 受影响短性能观察 3 · 雨夜小屋保护（12.02 s / 663 帧） | **`55.18 FPS` · `P95 20.136 ms`**（`P99 21.319 ms` / `max 22.779 ms` / 均 `753.0` DC / **`oceanA01Weight=0.0`**）— **短观察，非正式 30 s QA** | [a01_rain_night_cottage.json.gz](evidence/sea-art-a01/a01_rain_night_cottage.json.gz) |
| G28 回退合约（移除 `--sea-art-a01`） | **PASS**：`seaArtA01NodeNull=true`、`lightingA01Enabled=false`、`reefWaterA01Enabled=false`、`ocean/sky/terrain a01_art_weight=0.000` | [fallback_g28.json](evidence/sea-art-a01/fallback_g28.json) |
| 默认 G18 隔离（`--world town`） | **PASS**：`g20CoastEnabled=false`、`g28Enabled=false`、`seaArtA01Enabled=false`、全权重 `0.000`、零存档污染 | [isolation_g18.json](evidence/sea-art-a01/isolation_g18.json) |

---

## 四、风险升级披露与未测项边界

1. **共享着色器风险披露（供外审决定是否升 L2）**：本轮修改了公共着色器（`coastal_sky`、`coastal_ocean`、`coastal_terrain`、`coast_surface`、`reef_optics.gdshaderinc`、`reef_substrate`、`reef_foliage`、`reef_coral_g26`、`reef_fish_g26`、`reef_turtle`）及 `lighting_env.gd` / `reef_water.gd`。所有新增路径均由默认 `0.0` 的 `a01_art_weight` / `sea_art_a01_enabled` 严格隔离并通过 G28 回退与 G18 隔离实测；按 PF2.0 规则如实向 ChatGPT 外审报告该变更面，由外审与负责人决定是否触发定向 L2 独立 QA，本轮**未自动启动独立 QA**。
2. **诚实保留的观察项**：`01_cottage_sea_view` 左前景碎石坡坎的几何折棱来自冻结的 `cottage_a87_phase1.glb` 地形网格，未在本轮篡改冻结主建筑包，已登记 `SEA-ART-A01-BERM-MESH`（P2）供后续庭院微雕批次处理。
3. **未测项与保留**：负责人实机主观审美与音画签收、正式 3×30 s QA、Windows、Native 100% 均保持 `NOT_RUN`；保留历史 `ENG-12` 退出 `7 Texture RID` 告警与全部历史未完成产品路线及质量待办；未启动 `A02`、`G29` 或切换默认世界。

---

## 五、本机可验证试玩与回退命令（macOS · `mktemp` 独立槽位）

**试玩 SEA-ART-A01 完整候选（私人海岸 + 浅礁品质样板）**：
```bash
D=$(mktemp -d /tmp/a01.XXXXXX); /Applications/Godot.app/Contents/MacOS/Godot --path "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/godot" --resolution 1920x1080 -- --world town --quality medium --upsampling fsr2-77 --weather day --g12-space --g20-coast --g22-boating --g23-town --g23-r01 --g24-coast-life --g25-sea-life --g26-reef-habitat --g27-dive-experience --g28-wreck-interior --sea-art-a01 --g10-qa-slot "$D/slot.json"
```

**一键回退至 SEA-01 / G28 基线（移除 `--sea-art-a01`）**：
```bash
D=$(mktemp -d /tmp/g28.XXXXXX); /Applications/Godot.app/Contents/MacOS/Godot --path "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/godot" --resolution 1920x1080 -- --world town --quality medium --upsampling fsr2-77 --weather day --g12-space --g20-coast --g22-boating --g23-town --g23-r01 --g24-coast-life --g25-sea-life --g26-reef-habitat --g27-dive-experience --g28-wreck-interior --g10-qa-slot "$D/slot.json"
```
