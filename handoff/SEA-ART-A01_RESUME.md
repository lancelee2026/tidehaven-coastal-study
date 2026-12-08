# SEA-ART-A01 · 海岸与浅礁视觉品质样板生产与有限 L2 定向确认交接

**`DEV_GATE: PASS` · `QA_LEVEL: L2` · `QA_STATUS: PARTIAL_PASS（定向 L2 核心门禁全通 + 1 次有界深水/夜间光学局部修复）` · `ENGINEERING_GATE: READY_TO_ADVANCE（建议）` · `PRODUCT_GATE: HOLD` · `PRODUCTION_GATE: HOLD` · 等待 ChatGPT 外审与负责人裁决（禁止自动启动 A02）**

---

## 一、接管基线与检查点

- **工作树**：`/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20`
- **分支**：`sea-art/a01-visual-quality`
- **接管基线（A01 开发收口）**：
  - 本地 HEAD：`ce60eb48a2c513786328fd1c6731b7fbac506372`
  - 原开发生产源码：`d1d88ef76fdfa3faeda40d1f07e0881d09fba9d1`
  - 开发公开快照：`ea37591394ba032305bfdef0fde60f625e3ba7ad`
  - SEA-01 / G28 冻结基线：本地 `c4cfc6be70ff2057501dc5c542a439369180f251` / 生产 `a2363b72a8983e95b9ca6d763bfda80725325e67` / 公开 `18400ae011428c71879fe1066561a203523d5afd`
- **本轮 L2 有界局部修复实际生产源码提交**：`355206f4503b6fcb62944eb3b6cf9569ef4bd1be`（仅修改 `godot/scripts/reef_water.gd`、`godot/shaders/coast_surface.gdshader`、`godot/shaders/reef_substrate.gdshader` 三文件）
- **最终 L2 QA 本地 HEAD 与公开快照 SHA**：见本次唯一许可过滤 QA 快照提交说明。

---

## 二、A01 原开发证据口径补正（按执行令第 2 节更正，不重跑 SEA-01）

1. **A/B 对照图条件与边界**：原开发前后对照图实际为 **`1280×720`**、Medium FSR2 `0.77`、FOV `59`，同标称机位/朝向/天气下由真实 `player.camera` 捕获的**固定位置夹具**截图，不等于人工试玩；太阳、波浪与动物实时相位未锁定，不作逐像素等价推论。
2. **保留有效成果与未关闭美术项**：保留海水清透、晴天天空提亮、浅水红光吸收、鲱鱼银蓝材质等有效成果；但海岸硬折坡坎、稀疏植被、平面泡沫、海草硬片与礁岩布景感仍明显，脑珊瑚拼贴尚无充分关闭证据。负责人主观审美与产品签收维持 `NOT_RUN / HOLD`。
3. **开发 L1 性能、泊位与采集证据口径**：
   - 原 `dev_verify.gd` `_sample_perf_slice` 启用了 `benchmark_override = true` 并每帧插值设置玩家坐标，三段 12 s 样本（`59.59 FPS / P95 19.538 ms`、`59.99 / 18.261`、`55.18 / 20.136`）属于**原生渲染位置夹具短观察**，不能称真实连续走/游性能（原数值保留，并在下方 L2 补测一次 12 s 真实连续原生浅礁短游）。
   - 原 `berthReachable` 仅检查 `boat.anchor.distance_to(berth) < 0.2 m`，并非真实通行证明（现已在下方 L2 补做近岸到私用泊位 16 路点真实原生短通行）。
   - 原 `reef_canyon_conch_01` 采集使用定位夹具后注入真实 `KEY_E` 输入（如实标明，不重跑完整闭环）。
4. **开关零权重与雨夜边界声明**：原 `fallback_g28.json` / `isolation_g18.json` 仅证明部分开关/参数为 `0.0`，不等于所有像素与所有材质逻辑自动逐像素等价；`sea_art_a01.gd` 夜间置部分权重为 `0` 而不撤销已挂载几何/材质，零海面权重不等于雨夜全图逐像素零变化。

---

## 三、L2 有限定向独立确认与一次有界局部修复（执行令第 3 节）

| L2 核查项 | 修复前（`d1d88ef7`）实测 | 修复后（`355206f4`）实测 | 结论与证据 |
|---|---|---|---|
| 1. 关闭 A01 旧版美术隔离（`--sea-art-a01` OFF vs 冻结 G28 基线） | 近岸 `02_shore`、浅礁 `03_reef`、雨夜 `05_night` 与 26 m 沉船全着色器/环境参数与旧 G28 一致，实机观感吻合（动态波浪/动物相位不作逐像素门槛） | 同上，关闭开关保持旧 G28 契约 | **PASS** · [旧版隔离对照](screenshots/sea-art-a01-l2/01_legacy_isolation_off_vs_frozen_g28.jpg) · [l2_off.json](evidence/sea-art-a01-l2/l2_off.json) |
| 2. 26 m 深水沉船光学 & 夜/阴天水下雾边界（A01 ON vs OFF） | **实测确认退化**：`y = -25.4 m` 沉船处 `uwAmbientSource` 被改为 `COLOR`（`[0.16, 0.44, 0.54]`，`energy=0.96`），`uwFogDensity` 在晴/阴/夜分别抬升 `0.0435→0.0533`、`0.0575→0.0593`、`0.0685→0.0703`；`coast_surface`/`reef_substrate` 未按深度衰减 | **一次有界修复 `355206f4`**：以 `a01_shallow = 1 - smoothstep(11, 22, depth)` 仅在晴天浅水启用 A01 水下环境光/雾/海底着色。复测 `y=-25.4 m` 晴/阴/夜全部 `uwFogDensity`（`0.0435 / 0.0575 / 0.0685`）、`uwFogColor`、`uwFogEnergy` 与 `uwAmbient*` 均 100% 回归旧 G28 数值，手电照明与远景层次清晰（注：晴天 `SKY` 反射仍自然携带候选晴空蔚蓝倾向，属有意晴空升级） | **PASS（修复后关闭）** · [26m 沉船三列对照](screenshots/sea-art-a01-l2/02_deep_wreck_26m_off_vs_on_fixed.jpg) · [修复前参数](evidence/sea-art-a01-l2/l2_on_prefixed_and_traversal.json) · [修复后参数](evidence/sea-art-a01-l2/l2_on_fixed.json) |
| 3. 雨夜温暖小屋保护（A01 ON vs OFF） | 暖灯、雨窗、夜海反差保持，`ocean/sky/stone/surface a01_art_weight=0.0`，`worldFogDensity=0.0085` | 同上（如实注明 A01 几何节点仍驻留，不宣称全图逐像素零差异） | **PASS** · [雨夜保护对照](screenshots/sea-art-a01-l2/03_rain_night_cottage_off_vs_on_fixed.jpg) |
| 4. 近岸到私用泊位真实原生短通行（`benchmark_override=false`，原生 `KEY_W`） | 沿既有 `coast_walk` → `east_wharf` 16 路点连续步行 **`49.88 m`**，`16/16` 通过，`1044/1044` 物理帧着地，抵泊位距小艇 `1.98 m`，距新增岸岩最小净距 `1.20 m`（`0` 穿模/阻挡）；另在偏离步道的北湾潮线步行检出纯视觉岸岩 `A01CoastBoulderClusters_13` 无碰撞可穿透 `0.50 m`（19 处 A01 岸岩 `withColliderCount=0`） | 通行泊位无阻挡；非主路潮线岸岩无碰撞穿透诚实登记 P2 `SEA-ART-A01-ROCK-COLLIDER` 交 `A02-1` 岸岩物理包络批次处理 | **PASS（附 P2 登记）** · [通行与岩距数据](evidence/sea-art-a01-l2/l2_on_prefixed_and_traversal.json) |
| 5. 修复后受影响浅礁真实连续短游（`12.01 s`，1080p Medium FSR2 0.77，M4 AC `lowpowermode=0`） | — | `benchmark_override=false`、原生 `KEY_W` 连续实游 **`37.08 m`**（`693` 帧）：**`57.68 FPS` · `P95 21.282 ms`**（`P99 24.174 ms` / `max 44.632 ms` / 均 `857.0` DC）— **短观察，非正式 30 s QA** | **PASS** · [l2_swim_short_summary.json](evidence/sea-art-a01-l2/l2_swim_short_summary.json) · [帧时 gzip](evidence/sea-art-a01-l2/l2_swim_short_frames.json.gz) |

---

## 四、原开发阶段内容摘要（保留追溯）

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
