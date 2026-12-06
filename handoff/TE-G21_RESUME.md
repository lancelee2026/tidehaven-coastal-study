# TE-G21-REEF-LIFE-RECOVERY · 独立 QA PARTIAL

- **状态** `PARTIAL`。独立 QA 完成，等待外审。下方保留开发记录及接管快照。
- **工作树 / 分支**：`/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20` · `te-g21/reef-life-recovery`
- **基线提交**：本地 `c13faaa3c5c845f18d52448538167e5413732374` / 公开 `7bc61f2c75f14a2db8694bf2385c1d71a3c1c336`（TE-G20.1 独立 QA 基线，已冻结地形与渲染架构）
- **历史事实源**：只读本地冻结仓 `bluetime@72c124f6d396ff4caee53944c37db42bcc63d807`（`apps/blue-hour/studies/reef-canyon/` 与 `apps/blue-hour/src/audio.ts`）
- **默认地图**：**继续保持 G18 默认不切换**；全部 G21 海洋生命仅挂载于 `--g20-coast` 候选世界的 `CoastWorldStream` 公共分块生命周期，零污染 G18 默认地图与正式用户存档 `user://tidehaven_save_v2.json`。

- **接管保护提交** `1f59891561fb6200d30274c5e424c9c29b96bae4`。实际候选源码 `3243353f80b004c91059edca125f37a9d15dc4d6`，其中存档定向修复为 `b2a96a1`。公开源码检查点 [`887ef91`](https://github.com/lancelee2026/tidehaven-coastal-study/commit/887ef91416b429da35aae4e17a852b422eab0e38)。最终公开交接见本分支当前提交。
- **收口复核**。已核对原生日志、五张 1080p JPEG、4.33 秒 720p H.264 动态短片和 14.03 秒 48 kHz 立体声 Master 混音。蟹模型、贴图和四条呼吸音轨与溯源哈希一致。历史泥蟹归档标 CC BY 4.0，当前 Sketchfab API 显示 CC0，保留原归档署名和修改说明。既有公开快照过滤继续有效，受限猫模型仅在本地运行。四条 MP3 的导入配置沿用既有规则，由 Godot 生成，不提交缓存。
- **最小修复 PASS**。原校验会拒绝 `g21_crab:0:1:0`，前次证据只能证明同进程重挂载。现在仅接受规范的蟹类坐标/槽位 ID。原生写入后新进程读回库存 1、手记 1 和耗尽状态，非法槽位仍被拒绝。捕捞通过业务 API 构造，未替代独立键鼠测试。长期采集仍受既有 256 条再生记录上限约束。重现使用 `tools/godot/g21/check_crab_save.gd`，附 `--g20-coast --g10-qa-slot /tmp/g21-close-<唯一目录>/slot.json`，第二次另附 `--g21-read`。[定向实测](evidence/te-g21/closure_save_smoke.json)
- **此前短测环境**。4 秒 24.1 FPS 和复用旧脚本的 10 秒 25.54 FPS 是原开发记录，后者保留[原始 JSON](evidence/te-g21/dev_rain_10s.json)。电池与低电量模式来自原开发记录，未找到同机位 AC/电池 A/B 或同时段功耗日志。接管查询显示 AC Power、93% 且 discharging、AC 配置 lowpowermode=0，只代表当前。正式性能、零室内增量及主观听感尚未验收。

---

## 一、快速试玩与复测命令

```bash
cd /Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20
G=/Applications/Godot.app/Contents/MacOS/Godot

# 1. TE-G21 候选世界（自由潜默认关闭水肺音效；按 N 随时开关可选水肺呼吸音效）
"$G" --path godot --resolution 1920x1080 -- --world town --g20-coast --g12-space --quality medium --upsampling fsr2-77

# 2. TE-G21 启动时直接开启可选水肺呼吸音效（仍无氧气倒计时、无死亡惩罚）
"$G" --path godot --resolution 1920x1080 -- --world town --g20-coast --g12-space --quality medium --upsampling fsr2-77 --scuba-audio

# 3. G18 默认回退对照（无 G20/G21 挂载）
"$G" --path godot --resolution 1920x1080 -- --world town --g12-space --quality medium --upsampling fsr2-77

# 4. 偶发抖动 F8 实时抓帧诊断包装器（沿用 G20.1）
"$G" --path godot --resolution 1920x1080 --script "$PWD/tools/godot/g20/diag_live_capture.gd" -- --world town --g20-coast --g12-space --quality medium --upsampling fsr2-77

# 5. 开发最小核查与音频混音采集脚本（不替代独立 QA 30s 性能与手操验证）
"$G" --path godot --resolution 1920x1080 --script "$PWD/tools/godot/g21/dev_verify_g21.gd" -- --world town --g20-coast --g12-space --quality medium --upsampling fsr2-77 --g10-qa-slot /tmp/g21_dev_save.json --cat on
"$G" --headless --path godot --script "$PWD/tools/godot/g21/dev_verify_g21.gd" -- --g18-fallback-smoke --world town --g10-qa-slot /tmp/g21_fallback_save.json
"$G" --path godot --resolution 960x540 --script "$PWD/tools/godot/g21/capture_g21_audio_mix.gd" -- --world town --g20-coast --g12-space --quality medium --upsampling fsr2-77
```

---

## 二、历史继承与差异对照表（`bluetime@72c124f` → `HS09-TE-G20`）

| 模块 | 历史来源（`bluetime@72c124f`） | 本轮 Godot 恢复实现 | 已知取舍与差异 |
|---|---|---|---|
| **底栖可捕捞物种：礁岸泥蟹 (`Chasmagnathus convexus`)** | `audited-models.ts` 扫描甲壳 + `shore-models.ts` 雕塑螯与 8 足三节步态 IK + `shallow-life.ts` 自主巡游/举螯警示/侧逃 | `tools/godot/g21/build_g21_assets.py` 重建可复现 `mudflat-crab.glb`（分级骨骼节点 `Carapace → Arm/Forearm/Palm/Finger`）与 `crab-color.webp`（保留 `flipY=false` 原始 UV，校准线空间钳掌色偏）；`godot/scripts/reef_g21_life.gd` 实现 8 足三节 `MultiMesh`（16 股胫节 + 8 尖趾节，仅 2 Draw Calls/蟹）真步态贴地 IK、自主漫步、`0.24 s` 举螯警示、`1.85 s` 侧逃避障；接入 `CoastWorldStream` 分块生命周期、`ShoreForaging`（`E` 键射线+锥角+遮挡）、`InventorySystem`（`reef_crab`，贝壳值 2，55 s 离岸再生）、潜海手记 `J` 与杂货铺兑换 | 暂未移植历史微粒沙尘喷射 `Sediment` 与连续 2 次惊吓钻沙离场；采用 `MultiMesh` 关节节段替代每帧 CPU 顶点重写以保持零 GC 与高帧率 |
| **浮游观赏物种：海月水母 (`Aurelia`)** | `moon-jellies.ts` 双层花瓣伞体、4 组马蹄形生殖腺、4 条褶皱口腕、16 条辐管、72 条交错边缘触须与 GPU 伞体搏动 Shader | `godot/scripts/reef_g21_life.gd` 忠实移植静态共享 `ArrayMesh`（`bell` + `tissue`，Godot 顺时针正面绕序），`godot/shaders/moon_jelly.gdshader` 完整移植搏动波形 `pow(0.5+0.5*cos(wave), 3.1)`、trailing 触须波、Fresnel 透明胶质、粉红马蹄生殖腺与 `reef_optics.gdshaderinc` 透射焦散；严格约束在 `[bed + 0.85 m, waterline - 0.95 m]` 水层缓慢漂移；**纯观赏不可捕捞** | 绑定到 `CoastWorldStream` Near 环分块生命周期及 `_above_water_far` 可见性预算，室内干地零绘制开销 |
| **代表性生态区水下植被升级** | `ecology.ts` `meadowGeometry()` 多叶片弯曲扭转海草簇 | 在小屋下水浅礁代表生态区 `tile (0, 1)`（`W.x ∈ [31..48.5], W.z ∈ [4.5..18.5]`）新增 `G21ShallowSeagrassMeadow` `MultiMesh`（复现弯扭多叶片海草并复用 `reef_foliage.gdshader`），仅 +1 Draw Call 且随 `_above_water_far` 在室内完全隐藏 | 严格按执行令限定为单一代表生态区定点优化，不重建全局地形/全海植被 |
| **历史捕捞操作与反馈音** | 源码核查证实：`studies/reef-canyon/snorkel.ts` **无独立捕捞音效**（仅视觉锁定环与提示）；早期 `apps/blue-hour/src/audio.ts` 含 `OceanAudio.ping(false)`（`660→440 Hz`, `0.35 s`） | 保留并复用已继承的 `shore_foraging.gd:_dive_ping()`，所有水下捕捞（含新增 `reef_crab`）触发清澈水下音脉冲，与陆地 `forage_pickup.wav` 清晰区分；维持现有 `E` 键向前锥角 `>= 0.94` + 3D 物理遮挡校验 | 无强行自造夸张电子音效 |
| **可选水肺呼吸音效模式** | `scuba-recording.ts`（`timsc / Freesound 274491 / CC0-1.0`）+ `dive-sound.ts`（`period = 8.0 - 2.0 * swim_effort` 非重复随机节律，入水激活、出水平滑淡出） | 解码 4 段真实 CC0 剪辑呼吸（`scuba_breath_01..04.mp3`，总计 ~126 KiB）；**默认关闭**（自由潜零呼吸声），按 `N` 或传 `--scuba-audio` 可选开启；仅在 `scuba_gear_mode == true && water_mix > 0.55` 播放，`water_mix <= 0.45` 平滑淡出并停止；**零氧气倒计时、零装备损耗、零死亡惩罚** | 未做 3D 水肺背包模型与水面气泡粒子（归后续装备可视化扩展） |

---

## 三、物种分工表（观赏 vs 可捕捞）

| 物种 | 角色 | 稳定 ID 契约 | 生态区与高度约束 | 交互与经济去向 |
|---|---|---|---|---|
| **礁岸泥蟹 (`reef_crab`)** | 可捕捞底栖生物 | `g21_crab:<tx>:<tz>:<slot>` | 浅礁至中浅砂岩底（水深 `0.70–10.5 m`，坡度 `<= 0.42`），含 `(0, 1)` 标志性浅礁蟹床 | 靠近 `< 2.15 m` 触发举螯警示与侧逃；水下准星对准 `< 2.6 m` 按 `E` 捕捞（水下 ping 音，+2 贝壳值，55 s 离岸再生）；写入潜海手记 `J`、杂货铺兑换、隔离存档防卸载重入刷物 |
| **海月水母 (`Aurelia`)** | 纯观赏浮游生物 | `g21_jelly:<tx>:<tz>:<member>` | 浅礁陡坡至远海中层水柱（底深 `>= 2.35 m`），严格钳位 `[bed + 0.85 m, waterline - 0.95 m]` | **不可捕捞**（准星瞄准无拾取提示、不进背包/手记），保持中层漂移、GPU 伞体搏动与水面/底面安全净空 |
| **既有历史海洋生物** | 全部原样保留 | 原 `reef_canyon_*` / `reef_coast_*` 稳定 ID | 鲱鱼群、扇贝、冠螺、刺参、沉船发现全部保持原样 | 零破坏、零改动 |

---

## 四、开发最小实机核查结果（区分已观察 / 环境约束 / `NOT_RUN`）

### 4.1 自动化实机核查（Apple M4, Godot 4.7.2-stable Forward+ Metal, `1920×1080`, `--world town --g20-coast --g12-space --quality medium --upsampling fsr2-77`）

完整原始记录见 [`dev_verify_report.json`](evidence/te-g21/dev_verify_report.json)、[`g18_fallback_smoke.json`](evidence/te-g21/g18_fallback_smoke.json) 与 [`g21_audio_mix_metrics.json`](evidence/te-g21/g21_audio_mix_metrics.json)：

- **礁岸泥蟹 (`mudflat_crab`)**：`PASS`
  - 标志性浅礁蟹 `g21_crab:0:1:0` 贴底误差 **`0.0 m`**，具备全部 8 关节螯节点 + 16 节步足股胫 + 8 节尖趾；
  - 触发真实惊吓躲避（`escapes: 2`，举螯防御峰值 `defensePeak: 1.0`，侧逃位移 **`2.54 m`**）；
  - 水下瞄准实采成功（`catchOk: true`，播放继承水下 ping 音 `usedUnderwaterPing: true`），`reef_crab` 背包 `= 1`、手记 `= 1`；
  - 连按重复采拒绝（`doubleCatchRejected: true`）；同进程移出 `> 180 m` 强制卸载分块再返航重载，`staysCollectedAfterTileRemount: true`（零重入刷物）。
- **海月水母 (`moon_jelly`)**：`PASS`
  - 近场挂载 `38–46` 只，实测全部满足水面下净空 **`>= 0.95 m`**、离海底净空 **`>= 1.46 m`**（零露出水面、零穿底）；
  - 动态帧位移 `0.41 m` + 伞体实时 GPU 搏动；水下近距离直瞄 `observationOnlyNonCatchable: true`。
- **浅礁海草草甸 (`shallow_seagrass_meadow`)**：`PASS`（`tile 0:1` 实挂弯曲多叶片草簇，贴地无浮空）。
- **室内生物可见性预算 + 4 s / 10 s 电量环境说明**：
  - 室内雨夜实测 `aboveWaterFar: true`、`allG21LifeHiddenIndoors: true`（全部 `G21Life` 节点隐藏），绘制调用 `avgDrawCalls: 905.5–1093.6`（`visibleTiles: 20`，已观察到新增生物节点隐藏，增量 Draw Calls 待同条件复测）；
  - **诚实环境披露（关键）**：本轮开发短测期间宿主机处于 **macOS 电池供电 + 低电量模式（`Battery Power`, `lowpowermode=1`）**，短测读数为 **`24.1–25.54 FPS`（复用 G20.1 测试脚本的另一份短测为 `25.54 FPS / 905.5 draw calls`）**。**请独立 QA 务必在插电且关闭低电量模式下执行正式 30 s 性能门禁！**
- **可选水肺音频与真实 Master 混音试听样带**：
  - 默认 `scuba_gear_mode == false`，自由潜段 `freediveScubaBreaths: 0`；开启后水下触发真实 CC0 呼吸 `scubaModeBreathsPlayed: 1`，上浮自动平滑淡出并停止（`scubaStoppedOnSurface: true`）；
  - 已通过 `AudioEffectRecord` 录制 `14.03 s` 真实 48 kHz 立体声主混音并压制为 [`g21_audio_mix_sample.mp3`](evidence/te-g21/g21_audio_mix_sample.mp3)（`110.1 KiB`），客观分段电平：
    - 岸面自由潜关闭（`0.2–2.4 s`）：RMS `-32.16 dBFS` / Peak `-16.77 dBFS`
    - 水下自由潜关闭（`2.7–5.4 s`）：RMS `-57.81 dBFS` / Peak `-41.09 dBFS`
    - 水下开启水肺 + 捕捞音（`5.7–11.4 s`）：RMS `-43.77 dBFS` / Peak `-20.85 dBFS`
    - 返岸水面淡出恢复（`11.7–14.03 s`）：RMS `-32.19 dBFS` / Peak `-16.76 dBFS`
  - **人工主观听感与最终美术签收**：明确记录 **`NOT_RUN`**（不以 `is_playing` 或电平代表听感合格）。
- **G18 默认地图非污染烟测**：`PASS`（`g20CoastMode: false`, `g20StreamNull: true`, `scubaDefaultOff: true`）。

### 4.2 轻量交接媒体清单（总增量 **`3.04 MiB <= 5.00 MiB`**）

- 5 张实机 1080p JPEG（均经人工视觉审阅，已修复首轮发现的 `crab-color` `flipY=false` UV 翻转与钳掌蓝偏）：
  - [`01_mudflat_crab_closeup.jpg`](https://github.com/lancelee2026/tidehaven-coastal-study/blob/c1f3a6322423ebd56d9e9741942b0d6c393d65a8/handoff/screenshots/te-g21/01_mudflat_crab_closeup.jpg) — 浅礁砂地泥蟹近景（完整 8 足、扫描甲壳、实时 `[E] 捕捞 礁岸泥蟹（+2 贝壳值）` 提示）
  - [`02_mudflat_crab_defense_flee.jpg`](https://github.com/lancelee2026/tidehaven-coastal-study/blob/c1f3a6322423ebd56d9e9741942b0d6c393d65a8/handoff/screenshots/te-g21/02_mudflat_crab_defense_flee.jpg) — 泥蟹受惊举螯警示与侧逃姿态
  - [`03_moon_jellies_pelagic.jpg`](screenshots/te-g21/03_moon_jellies_pelagic.jpg) — 海月水母双层透明伞体、内部粉红马蹄生殖腺、褶皱口腕与边缘触须（远景为小屋与灯塔）
  - [`04_shallow_reef_ecosystem.jpg`](https://github.com/lancelee2026/tidehaven-coastal-study/blob/c1f3a6322423ebd56d9e9741942b0d6c393d65a8/handoff/screenshots/te-g21/04_shallow_reef_ecosystem.jpg) — 浅礁综合生态（弯扭海草草甸 + 双泥蟹 + 冠螺/扇贝/珊瑚/海带/帆船）
  - [`05_rain_night_cottage_budget.jpg`](https://github.com/lancelee2026/tidehaven-coastal-study/blob/c1f3a6322423ebd56d9e9741942b0d6c393d65a8/handoff/screenshots/te-g21/05_rain_night_cottage_budget.jpg) — 雨夜小屋窗景与室内预算隐藏校验
- 1 段 720p 动态观察短视频：[`g21_life_motion_clip.mp4`](evidence/te-g21/g21_life_motion_clip.mp4)（`1.23 MiB`，展示泥蟹举螯侧逃步态 + 海月水母伞体搏动漂移）
- 1 段主混音试听样带：[`g21_audio_mix_sample.mp3`](evidence/te-g21/g21_audio_mix_sample.mp3)（`110.1 KiB`）

---

## 五、资产来源、许可与 SHA-256

完整机器清单见 [`godot/assets/reef/g21_provenance.json`](../godot/assets/reef/g21_provenance.json) 与 [`godot/assets/reef/LICENSES.md`](../godot/assets/reef/LICENSES.md)：
- **`mudflat-crab.glb` + `crab-color.webp`**：*Mudflat crab (`Chasmagnathus convexus`), male*，作者 `ffish.asia / floraZia.com`，**CC-BY-4.0**（Sketchfab `18274b2d31cb4c58aba07c5f9c6fa950`，上游 SHA-256 `ea6cb330576fdbbf0845bde94a2332a3538bba542a4a8dfa7b14c50e80dd9e49`）；保留衍生转换脚本 `tools/godot/g21/build_g21_assets.py`，本次未重建资产。
- **海月水母 & 浅礁海草草甸**：项目原创程序化几何与 Shader（MIT / Tidehaven），无第三方许可限制。
- **`scuba_breath_01..04.mp3`**：*Under water sounds while scuba diving*，作者 `timsc`（Freesound `274491`），**CC0-1.0**（上游 SHA-256 `fac0c26fe3c7ded27bd063c45f88d958ed94b58d3f93239c73fd89ed7419f56b`）。
- 受限猫咪原始模型 `cat_domestic_tabby.glb` 继续与公开镜像隔离。

---

## 六、保留开放项（未在本轮误标关闭）

- `RENDER-JITTER-01`（P0）：保持 **`OPEN / INTERMITTENT`**（根因 `UNKNOWN`，复现 `NOT_REPRODUCED`，保留 F8 诊断工具）。
- 既有退出告警（`7 Texture RID` / `ObjectDB`）、Windows / 原生分辨率 / 人工主观音画最终签收、猫咪真蜷缩睡眠、`G1/G2/G3 PARTIAL` 全部保持原状态。

---

## 七、独立 QA 接管检查清单

1. **先确认宿主机插电且关闭 macOS 低电量模式（`lowpowermode=0`）**，复核分支 `te-g21/reef-life-recovery` 与 `git status` 洁净。
2. 真实连续键鼠验证：出屋→入水→观察浅礁海草与泥蟹自主漫步→靠近触发举螯侧逃→`E` 键捕捞（含隔墙/背身/重复 `E` 拦截、水下 ping 音）→观察海月水母中层搏动且不可捕捞→继续往远海验证历史鲱鱼/扇贝/冠螺/刺参/沉船无退化→返岸进杂货铺用 `reef_crab` 兑换→打开 `J` 潜海手记→`F5` 隔离存档→新进程 `F9` 读档且重返分块零重复奖励。
3. 验证可选水肺音效默认关闭（自由潜零呼吸声）、按 `N` 开启后仅水下播放且上浮平滑停止、无氧气倒计时/死亡机制；提供人工听感反馈或明确标 `NOT_RUN`。
4. 在插电 + `lowpowermode=0`、M4 Forward+ Metal 1080p FSR2 0.77 + G12-A 下复核正式 30 s 跨区动态加载（`>= 45 FPS / P95 <= 33.3 ms`）与雨夜带猫亮自购灯小屋（`>= 45 FPS / P95 <= 23.012 ms`）无性能退化。
5. 复核 G18 默认入口无污染；不切换默认地图，不启动 G22。

## 独立 QA 进度

被测候选源码 3243353，开发公开源码 887ef91，开发交接 c1f3a63。雨夜原始 30 s 采样已保全。原生 M4 Metal，实绘 1485 帧 / 30.000 s，49.50 FPS，P95 21.672 ms / P99 22.381 ms / 最大 51.187 ms。插电，AC lowpowermode=0，灯自购、实际亮且投影，猫走 4.077 m，菜单 0 帧。FSR2 输出 1920×1080，内部 1478×831。与 G20.1 49.80 FPS / 21.306 ms 接近。退出 7 Texture RID / 23 ObjectDB，与 G20.1 相同。[雨夜原始数据](evidence/te-g21/qa-rain.json.gz)
- 已核对固定历史源码浅滩生物、蟹模型、海月水母、水肺录音，文件与冻结本地副本逐字节一致。独立轮从小屋连续键鼠下水，面对蟹、实际捕捞与转看水母的短动态证据已保全。原版两次惊吓钻沙及沙尘仍未迁移。现有蟹选路检查海床高程/坡度，独立礁石碰撞规避未见对应探测，留专项验收。
- 晴天跨区独立采样已保全。30 秒窗口实绘 1791 帧，59.73 FPS，P95 19.193 ms，P99 21.118 ms，最大 89.126 ms，新装 34 块。水下键鼠移动，无菜单，活动约 306 块，新增海月水母可见 44→59、泥蟹可见 4→0。两趟远游后起始格的近场生命实例已释放并重建，9 个 ID 不变。两次回程资源/节点/碰撞/音频对象数均相等。原始序列见 [跨区数据](evidence/te-g21/qa-sea.json.gz)。
- **捕捞与保存 PASS**。原生键鼠出屋、入水，接近 `g21_crab:0:1:0` 后触发举螯和侧逃。背身 E 保持 0。第一、第二代均一次成功并立即复按 E，单代只记一次，两趟累计手记 2。第一次耗尽随浅礁 Near 实例重挂载保留，上岸后才记录可再采，随后同 ID 进入第二代。水下拾取播放器使用历史 ping。通过正式业务 API 另验发奖失败回滚和等值兑换。真实 J/F5 保存，新进程 F9 恢复蟹 1、陶杯 1、手记 2 和代次 2。[新进程数据](evidence/te-g21/qa-reload.json.gz)
- **历史生态 PARTIAL**。新旧海草、礁石与新增物种在浅礁与远海同场可见。泥蟹双螯、腿部活动与侧逃由独立短片记录。两次追逐测得约 1.58 m 位移、举螯峰值 1.0。新水母群记录到 0.69 m 漂移，终端生物 ID 无采集注册。独立 E 检查距离约 8.8 m，近身瞄准仍待覆盖。开发近景短片用于伞体和触须细节参考。蟹路线未继承原版礁石 clearance/遮挡选路和多次惊吓钻沙，局部脚步接地和障碍边缘的自然程度留外审。鱼群与扇贝的全场视觉回归沿用已有证据。
- **潜水音频技术 PASS，人工听感 NOT_RUN**。独立自由潜阶段未播放呼吸。真实 N 开启后 9 次事件全部在深潜，水体混合权重 0.997–1.0；回到水面停止，单个呼吸播放器随状态保留。开发 Master 样段继续供试听，未独立签收叠音、自然性或音色。源代码与输入检查未见氧气倒计时或生存惩罚。
- **有限生命周期 PASS**。两趟往返新增生物的 Near 实例均释放并按 5 蟹、4 水母的同一组 ID 与蟹初始坐标重建，远处保留该格的床面属于渲染预算。回程活动分块 306、近场 30、节点 2834、静态碰撞体 46、资源 1939、音频播放对象 4，队列皆清空。静态内存 247.07→247.33 MiB。两趟数据不用于长期泄漏结论。G18 默认入口在临时槽复验未挂载 G20/G21，呼吸默认关闭。正式用户存档未写入。
- **雨夜完整计数补样 PASS**。首次采样器缺新增生态计数，独立补一段 30.023 s。1435 实绘帧，47.80 FPS，P95 22.873 ms / P99 23.714 ms / 最大 25.327 ms。63 活动块、20 可见块、226 待处理、15 蟹和 33 水母挂载，父层处于室内隐藏预算。计数中的 visible 是生物局部属性，实际父节点隐藏。G20.1 雨夜 49.80 FPS / 21.306 ms，补样 P95 仅比门槛低 0.139 ms，保留余量收窄风险。两轮均插电且 AC lowpowermode=0，没有调低画质或关闭生态。晴天跨区与旧基线接近，但最长帧 89.126 ms，高于旧 49.677 ms，记录后续观察，不从单次峰值归因。[补样原始数据](evidence/te-g21/qa-rain-final.json.gz)
- **遗留**。两段雨夜均为 7 Texture RID / 23 ObjectDB 退出告警，退出清理继续 FAIL。晴天路线退出记录 7 Texture RID。RENDER-JITTER-01 继续 OPEN / INTERMITTENT，根因 UNKNOWN，本轮观察未复现，F8 入口保留。无人工最终音画签收，未启动 G22。
- **真实店内兑换 PASS**。从主线隔离档另复制一份，原生窗口按 F9 恢复，键鼠从返岸点走入杂货铺，面对柜台按 E，再点击 2 值兑换按钮。蟹库存 1→0，陶杯 1→2，手记 2 与再生代次 2 保持。[店内实操记录](evidence/te-g21/qa-shop.json.gz)
- **复跑入口**。原命令加 `--script "$PWD/tools/godot/g21/qa.gd"`（放在 `--` 前），并提供 `--out-dir /tmp/g21qa/sea --g10-qa-slot /tmp/g21qa/sea/slot.json`。正常路线从空槽开始。另复制隔离档后使用 `--qa-mode reload` 或 `--qa-mode shop`，默认对照使用空槽、去掉 `--g20-coast` 并用 `--qa-mode default`。雨夜脚本 `tools/godot/g21/qa_rain.gd` 使用带猫及自购亮灯存档。测试代码与原生生产源码相互独立。

## RENDER-JITTER-01 · 自动化输入定向排查

负责人观察 G21 自动化时出现高频交替。原运行使用 `--script tools/godot/g21/qa.gd`，未加载 F8 诊断。原 /tmp/p0_live_capture 不存在，原按键无抓帧。该运行未改变正式源码。

在同一 Godot、参数和自动化路线中继承 qa.gd，接入原 diag_live_capture.gd 的同一帧抓取函数，于水下动态采样开始后 3 秒自动触发（并保留 F8 输入）。连续帧、24 帧姿态和鼠标事件记录见 [诊断报告](evidence/te-g21/jitter/report.json)，六帧 f08–f13 位于同目录。单相机 ID 未切换、玩家坐标连续，yaw 在 −1.3853 与 −1.7508 rad 之间反复交替，13 条鼠标相对增量在 [−166.14,10.11] 和 [166.14,−10.11] 两值间每两帧反转。证据直接定位该次测试画面交替来自自动化鼠标输入与相机姿态，不足以排除其他情况下独立存在的渲染问题。

qa.gd 继承 g20/qa.gd 的 _aim_player_toward，每两帧根据当前朝向重新注入鼠标，限制每次请求 ±140。抓帧收到 ±166.14，约为 140 的 1.187 倍，具体输入缩放来源还需独立确认。该函数在水下目标上持续过冲并纠正，引入约 20.94° 的来回转向。原诊断的 yaw_flips 阈值基于连续帧，会漏掉隔帧交替，本次以原始帧与鼠标列表为准。未改正式游戏代码。用户可手动体验验证，RENDER-JITTER-01 继续 OPEN / INTERMITTENT，原始负责人手机视频是否同因仍待对照。新增脚本 `tools/godot/g21/qa_jitter.gd` 可用 G21 同参数替换 qa.gd 复现，自动在跨区采样内触发，也支持 F8。此次抓帧来自新一轮模拟而非负责人刚才按键。

## QA 输入振荡修复检查点

本地工具源码 `3b38424`（生产 `godot/` 无差异）；最终独立 QA：工具振荡子问题 PASS，G21 整体 PARTIAL。公共 G20 直接输入瞄准加 0.25 比例反馈、0.015 rad 容忍区、鼠标限幅和两帧处理等待；G20/G21 诊断记录忽略无角度变化帧后的连续转向及反向数。相同东向海底路线在上浮跨越浅礁后恢复下潜，避免修复后的直线碰撞卡住。原单帧差分漏报：旧 24 帧含 11 次非零转向、10 次反向；新移动帧玩家前进 1.207 m、24 帧 yaw 恒为 -1.5564 rad、零反向。固定前证据 [`jitter/report.json`](evidence/te-g21/jitter/report.json)，修复后 [`moving-report.json`](evidence/te-g21/qa-input-fix/moving-report.json)、[动态生态](evidence/te-g21/qa-input-fix/ecology-motion.mp4)。自动化注入是真实 Godot 输入事件，并非人工键鼠。

单次 viewport 探针 [`input-probe.json`](evidence/te-g21/qa-input-fix/input-probe.json)：请求 (80,20)，`_input` 和 `_unhandled_input` 均 (80,20)，`screen_relative` 为 (0,0)，玩家 yaw -0.176 rad，恰等于 80 × 灵敏度 0.0022。窗口和 viewport 都为 1920×1080，stretch 为单位矩阵。故旧的 166.14/140 ≈ 1.187 并非已证实的通用 viewport 缩放；旧抓帧没有同步记录发送序列，事件聚合/时序等来源仍 UNKNOWN，禁止硬编码补偿。保留老帧并记录原因为未知，不将自动输入原因推广至负责人历史手动症状。`RENDER-JITTER-01` 继续 OPEN / INTERMITTENT。


### 最终定向复测（本地源码 c577db7）

`QA-AIM-OSCILLATION-01` **PASS / CLOSED**：真实 Godot 探针 11 次输入单向收敛、零反向，最终 yaw -0.79877 rad，目标 -0.78540 rad，误差 0.01337 rad（容忍 0.015）；原始轨迹见 [收敛探针](evidence/te-g21/qa-input-fix/convergence-probe.json)。修复后跨区 24 帧移动 1.207 m，yaw 恒为 -1.5568 rad，无非零转向反转，见 [独占进程动态抓帧](evidence/te-g21/qa-input-fix/clean-moving-report.json)。此结论仅覆盖该工具及本轮路线；旧 1.187 差值的确切来源仍 UNKNOWN。

晴天跨区 **PASS（FSR2 0.77，上采样非原生）**：Apple M4、AC / AC lowpowermode=0、Godot 4.7.2 Forward+ Metal，1920×1080 输出；30 秒 1782 实绘帧，59.432 FPS / P95 19.159 ms / P99 20.738 ms / 最长 243.146 ms；实际水下移动约 91.4 m，新加载 51 块、菜单 0 帧、可见水母 45→57。与 G20.1 59.94 / 18.909 ms 接近。该次诊断抓帧处于采样内，最长帧可能含抓帧开销，未做无插桩长帧归因。数据：[帧时间与生态](evidence/te-g21/qa-input-fix/clean-performance.json.gz)、[供电](evidence/te-g21/qa-input-fix/clean-power.txt)。第一次修复后采样发现另一个历史 Godot 诊断进程仍在运行，已停止，受背景负载影响的数据单独留存 [背景负载采样](evidence/te-g21/qa-input-fix/background-load-run.json.gz)，不作同条件正式结论。雨夜沿用上文有效证据。

复测入口（用独立临时存档；原生 macOS Godot）：`godot --path godot --resolution 1920x1080 --script "$PWD/tools/godot/g21/qa_jitter.gd" -- --world town --weather day --quality medium --g12-space --upsampling fsr2-77 --g20-coast --qa-mode performance --out-dir /tmp/g21qa/retest --g10-qa-slot /tmp/g21qa/retest/slot.json`。自动输入经过真实事件处理；未替代人工感官签收。未改 `godot/` 生产源码。RENDER-JITTER-01 继续 OPEN / INTERMITTENT，历史手动现象归因 UNKNOWN；海洋生物完整历史行为 PARTIAL、人工音画 NOT_RUN、退出 RID/ObjectDB FAIL。无 G22。

## Production First 轻量收口

G21 历史交付 PARTIAL。正式工作树从冻结 b627c774 开 G22；被测生产源码 3243353，公共工具 c577db7，[公开冻结检查点](https://github.com/lancelee2026/tidehaven-coastal-study/commit/ce9816238863349074c5cae7ea6e9bc6995845a2)。R01 两个生产文件按 a6f311f 对 b627c774 的实际差异集成，独立源树保留。本地 refs、工作树和目录定向检查未见 DS-R02。G21 非阻断例外、人工 NOT_RUN 与退出 FAIL 继承。

独立 QA PARTIAL，扇贝定向修复有效。原 2498/2501 更正为双方 2498；足迹覆盖、采样边界及局部原生性能范围见能力台账。原生与合成独立结果在仓内，唯一日志、探针及媒体归档于工程父目录 交接/TE-G21-R01-evidence-20261207.tar.gz（76 项，SHA-256 7e4cdd79646f7c1704b7a7d99fa59a44f0be87e70a7b3dfda807fffd5d8adc58；排除临时存档）。两处临时来源均存在。原综合回归 JSON 为历史留存，A–F 入口不覆盖全套。

本工作树最小 headless PhysicsServer3D A–F 复测 6/6 PASS，原始结果见 evidence/te-g21-ds-r01/integration-smoke.json。
