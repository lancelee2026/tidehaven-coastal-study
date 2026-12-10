# TE-G30 · CAT-COMPANION-PRODUCTION 开发交接（PF2.0 / L1）

- **任务**：`TE-G30-CAT-COMPANION-PRODUCTION`（执行令已归档于 [TE-G30-CAT-COMPANION-PRODUCTION.md](../docs/engine/TE-G30-CAT-COMPANION-PRODUCTION.md)）
- **分支 / 工作树**：`te-g30/cat-companion`（`/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20`）
- **接管基线（G29 最终技术 PARTIAL 收口）**：
  - 本地 HEAD：`45f50678f11267ee5fb3aae232b745703b49aa9b`
  - 实际生产源码：`0c9dd53766f25c58ec7f4beecd8615494bf7bd9f`
  - 公开快照：`3739672bb5f4f588bd73a2b2e98f5a75ba18bf24`
- **本轮检查点谱系**：
  - Pre-G30 小屋客厅橄榄树穿模独立修复 + G29 PARTIAL 收口登记：`e13df20a7072fe7111d08f42a53ac7720f80e365`
  - 猫咪动作资产审计/决策简报 + Public Domain 轻柔猫叫素材：`bedd7a641f6c05c6266c0c4019b7d205304f935a`
  - **锁定实际被测 G30 生产源码**：`122cf4a1`（一期）→ `ac3fbd81`（Track A）→ `0c4d2f00`（Track B）→ `820bff12`（G30-CAT-LIVING-POLISH）→ **`5fbcb2204d1b656b9f604ee0b40ddc0662ffbc3c`（G30-CAT-MOTION-LIGHT-CLOSURE：精确 RM 0.5893 m/s 锁步步态 + 51 段含弧线行走与 RM 曲线转向生命周期 + 前向避障去横滑 + 不透明无 Rim 暗室材质修正，验证与交接后 `SRC_DIFF_LINES = 0`）**
  - 历史公开快照：`f35cf02f`（WSL1.0）→ `c9058efe`（Track A）→ `d68e0d91`（Track B）→ `f9648fda`（G30-CAT-LIVING-POLISH）
  - 最终本地 HEAD & 公开快照 SHA：见本轮最终提交与外部回复

## 六项核心门禁与 Track A/B 状态（诚实口径）

- **`ADAPTER_STATUS`**：`COMPLETE_TRACK_A_AND_B_LIVING_POLISH`
- **`LICENSE_STATUS`**：**`AUTHORIZED_TRIAL`**（负责人已取得原作者本地开发试用许可，**严禁标为正式商业授权**；**GTM 不可跳过发行门禁 `G30-GTM-COMMERCIAL-CAT-LICENSE`：发行前必须购买官方正式许可、从官方渠道重新下载、核对兼容性并重新导入回归**）
- **`DYNAMIC_PREVIEW`**：`PASS_LOCAL_TRIAL_PLAYER_CAMERA`（真实 `player.camera` 本地静帧与 Master 音轨短片，仅留本地 `handoff/g30_trial_evidence/`，已 `.gitignore` 绝不公开推送）
- **`TRUE_SLEEP`**：`DEV_VERIFIED_TRIAL_LOCAL`（实机验证站→坐→侧卧/伏卧→闭眼安睡 `-52.1°/-56.4°`→真实睡眠 `F5/F9` 跨进程恢复→醒后自然伸懒腰→G29 OFF 安全降级 `sit` 全通；`CAT-SLEEP-RESTORE-01` 伏卧恢复为侧卧已登记 P2；商业发行前受 GTM 正式许可门禁约束，负责人人工最终签收仍 `NOT_RUN`）

- **`DEV_GATE`**：`PASS`（Track A + Track B + G30-CAT-LIVING-POLISH 本地试用实机闭环通过）
- **`QA_LEVEL`**：`L1`（默认级别；已透明报备共享模块 `cat_companion.gd` 与 `world_loader.gd` 改动，供 ChatGPT 精简外审决定是否需要有限 L2，**未提前启动独立 QA**）
- **`QA_STATUS`**：`DEFERRED_TO_EXTERNAL_REVIEW`
- **`ENGINEERING_GATE`**：`READY_FOR_REVIEW`（`LICENSE_STATUS = AUTHORIZED_TRIAL`，`G30-GTM-COMMERCIAL-CAT-LICENSE` 发行阻断 P0 保留；`CAT-GAIT-01 / CAT-TURN-01 / CAT-AVOID-01 / CAT-LIGHT-01` 完成定向修复并留原始数据待负责人实机试玩裁决）
- **`PRODUCT_GATE`**：`PARTIAL_PLAYTEST_ACCEPTED_FROZEN`（2026-12-10 负责人实机试玩确认成熟猫咪移动、转向、避障与暗处表现显著改善并接受当前品质，**冻结当前猫咪成果、不再重打磨猫咪**；不等于全部交互、音频、性能与商业授权正式 PASS，保留全部旧证据与 `G30-GTM-COMMERCIAL-CAT-LICENSE` P0 发行阻断门禁）
- **`PRODUCTION_GATE`**：`HOLD`（保持 G18 默认世界，禁止自动启动 G31、A04、资产采购或发行）
- **`WORKSPACE_GATE`（WSL-06）**：`PASS`（仅表征工作区治理，不替代上述六项门禁；2026-12-09 已完成方案 A+ 历史工作树清理并将 WSL1.0 合入 `AGENTS.md`）
  - 生产路径：`/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20`（`te-g30/cat-companion`，锁定生产源码 `122cf4a100d53ff0a162d29307fcaecd42540ff9`，`SRC_DIFF_LINES = 0`）
  - 共享 Git 目录：`/Users/lancelee/Desktop/编程/海边小屋/HS09-T01.6/.git`（`66 branches + 1 tag = 67 refs` 完整保留）
  - 公开过滤快照：`/Users/lancelee/Desktop/编程/海边小屋/.hs09-github-snapshot`（`origin = tidehaven-coastal-study.git`）
  - 临时/历史工作树退役：30/30 个干净历史 worktree 已通过标准 `git worktree remove` 安全卸载；剩余 3 个 worktree（`HS09-T01.6` 共享主库、`HS09-TE-G20` 生产树、`HS09-TE-RC2-FINAL` dirty `4/1` 依规保留待决）
  - 磁盘基线（WSL-05）：根目录 `45.57 GiB → 13.19 GiB`（净释放 **`32.38 GiB`**，设新基线 `B = 13.19 GiB`；Mac 可用空间 `20 GiB → 49 GiB`）
  - 独有资产归档：`/Users/lancelee/Desktop/编程/海边小屋/_ARCHIVE/historical-unique-20261209/`（480 文件 / `343.40 MiB`，SHA-256 逐文件校验）
  - 独立本地 Git 恢复备份：`/Users/lancelee/Backups/Tidehaven-Git-Backup-20261209/`（`3.4 GiB`，`fsck` 与 `bundle verify` 及独立恢复读取全 PASS；建议另拷外置存储）

---

## 一、Pre-G30 客厅沙发树冠异常核查与局部修复（`e13df20a`）

1. **根因定位**：核查 G29 返屋实拍 `handoff/g29_l2_evidence/l2_02_walked_into_cottage.jpg` 与 `l2_04_wall_collision.jpg` 确认存在真实室内植被穿模。原因在于 `godot/scripts/world_loader.gd:_retain_cottage_site_planting()` 将 `coastal_town_01.json` 中已退役 `cafe_wharf`（`yaw = +PI/2`）的两条 `siteRelocations`（`shared_cove_olive_near`）错误保留至私人小屋地块：
   - 一棵落于 `(-2.40, 2.36, -3.85)`，直穿客厅中央地毯、茶几与沙发（室内包络 `X in [-12.85..0.0], Z in [-7.35..0.0]`）；
   - 另一棵落于 `(+1.15, 2.48, -5.30)`，5.26 m 宽树冠穿透东窗玻璃达 `1.48 m`。
2. **有界修复**：仅在 `godot/scripts/world_loader.gd:_retain_cottage_site_planting()`（`+7/-1` 行）增补小屋室内包络 + `2.75 m` 树冠净空门控，剔除上述 2 棵穿屋/穿窗树，完整保留所有原生 A8 海岸橄榄、岬角树林与窗外海景。
3. **验证与实拍**：实测 `INTRUDING_OLIVE_COUNT = 0`；同机位真实 `player.camera` 复拍确认沙发/茶几/窗台零树冠侵入：[pre_01_cottage_living_tree_fixed.jpg](g30_dev_evidence/pre_01_cottage_living_tree_fixed.jpg)。同步在 `handoff/TE-G29_RESUME.md` 与 `art/QUALITY_BACKLOG.md` 记录 G29 最终技术 PARTIAL 收口及 L2 过程纪律说明（关闭 `G30-PRE-COTTAGE-OLIVE-INTRUSION`）。

---

## 二、Reuse First 资产审计与真实睡眠 `BLOCKED` 决策简报（`bedd7a64`）

严格遵守禁止大规模手调失败 G14 32 骨旧骨架、禁止静坐/硬切/占位冒充真实睡眠、禁止擅自采购付费资产与禁止推送受限第三方原模的原则，完成全渠道核查（详见 [TE-G30-CAT-ASSET-AUDIT.md](../docs/engine/TE-G30-CAT-ASSET-AUDIT.md)）：

- **本地与兄弟仓（`HS09-TE-G04..G06`）**：仅有 `godot/assets/glb/cat_domestic_tabby.glb`（BlenderKit *Domestic cat (rigged)*，32 骨，无眼睑骨/无眨眼 BlendShape，实测闭眼/躺下支撑悬浮）；历史 `cat_g14_local.glb` 早已标记 `BLOCKED` 且不在仓内。
- **公开合法免费源核查**：
  - Sketchfab API：0 款 CC0 写实带睡眠动画猫；仅 1 款低模卡通风格 CC-BY 猫，与写实海边小屋美术风格不兼容。
  - BlenderKit Free API：仅现用 `Domestic cat (rigged)` 及 1 款无骨架静态 `Ginger Cat`；所有写实带完整动作猫模型均标注 `isFree = False`（付费订阅）。
- **结论（诚实 `BLOCKED`）**：**真实睡眠（`lie_down / side_sleep / rise / eyelids`）保持 `BLOCKED`（`WAITING_OWNER_ASSET_DECISION`）**。
- **已验证付费商业候选（等待负责人裁决，未擅自采购）**：
  1. **首选推荐 · Radik Bilalov *Cats Pack*（Fab）**：Standard ~USD 59.99 / Pro ~USD 179.99；写实家猫含狸花、同骨架成套 `walk / turn / sit / lie_down / sleep / stand_up` 及闭眼/面部能力，与 G30 预留的 `res://assets/glb/cat_g30_sleep_local.glb` 直接对接。
  2. **预算备选 · KasitStudio *8 Cats Pack + Animations*（Fab）**：Standard ~USD 16.99 / Pro ~USD 40.99；多花色写实猫含行走/静坐/躺睡动作集，需入库前确认眼睑闭合与起卧过渡帧质量。
- **合法免费轻柔猫叫素材落地**：从 Wikimedia Commons 获取 **Public Domain** 高频清脆轻柔猫叫 `File:Meow_of_a_pleading_cat.oga`（作者 Heismark Own work，`pd`，原文件 SHA-256 `fdbfa1c5d5f7f18b5713bd58d50387a008133ca5e84606757898228b3521a2ff`），截取并精修 `6.66–7.42 s`（`0.76 s`，基频峰值 `1627 Hz`、频谱质心 `2191 Hz`、`SNR 33.6 dB`，比旧 `765 Hz` 暹罗猫低沉叫声高逾一个八度、更贴近室内温柔小猫），输出 `godot/assets/audio/cat_mew_soft_g30_pd.wav`（`67,110 bytes`，SHA-256 `324bc971cb409bd8e3f95d9c07c3d188358cd68ece49b426e36bc81c28f2da8f`）并登记于 `godot/assets/audio/cat_audio_licenses.json`。

---

## 三、TE-G30 核心实现范围（锁定源码 `122cf4a1`）

全部新能力由显式候选开关 **`--g30-cat-companion`**（严格串联于 `--g29-bicycle-transit`，默认关闭）门控，保持 G14/G14.1 自主节奏、导览、互动、存档结构与零压力陪伴原则（无饥饿/喂养/健康/签到/经济系统）：

1. **数据驱动原型（`godot/assets/data/cat_archetype_g30.json`）**：配置预留真睡模型路径 `res://assets/glb/cat_g30_sleep_local.glb`、轻柔猫叫 `res://assets/audio/cat_mew_soft_g30_pd.wav`、原地转向与加减速参数、克制归家迎门概率与冷却。
2. **即插即用真睡加载与诚实降级（`godot/scripts/cat_companion.gd`）**：检测 `cat_g30_sleep_local.glb`；缺失时明确上报 `g30SleepAssetStatus = "MISSING_FALLBACK_SAFE_SIT"`、`lyingAvailable = false` 并打印 `push_warning`，绝不崩溃、绝不伪装真睡；待负责人批准采购导入后无需重构状态机即可启用真睡循环。
3. **大角度原地转向 + 起停速度缓坡（`godot/scripts/cat_companion.gd`）**：大角度转向（`|yaw_diff| > 0.62 rad`）先播放既有 `turn_left / turn_right` 原地转身，起走采用 `1.15 m/s²` 平滑加速、近目标 `0.65 m` 平滑减速，保留 G14.1 直线 `forward_speed / cycle_speed` 步速防滑步同步。
4. **不打扰的归家迎门与轻柔声音（`godot/scripts/cat_companion.gd`）**：玩家自屋外步入小屋时按 `65%` 概率、`45 s` 冷却轻柔迎向门口并轻叫一声（从不打断深度休息/睡眠）；绑定 Public Domain 轻柔猫叫（晴天 `-6.8 dB` / 雨夜 `-4.5 dB`，`24 s` 冷却）与克制呼噜（`-5.5 dB`）。
5. **读档恢复加固（`godot/scripts/cat_companion.gd:deserialize()`）**：零新增存档字段；读档时清理残留 `nav_agent.target_position`、`pending_next_state`、`target_anchor`、`_g30_move_speed` 与 `_g30_turning_in_place`，并在 `_lying_available == false` 时将 `sleep/rest` 安全降级为 `sit`。

---

## 四、PF2.0 L1 最小原生自测、真实相机证据与短性能（4/4 PASS）

复用原生输入驱动模式新建最小脚本 [tools/godot/g30/dev_verify_g30.gd](../tools/godot/g30/dev_verify_g30.gd)，全部运行于锁定源码 `122cf4a100d53ff0a162d29307fcaecd42540ff9`（`SRC_DIFF_LINES = 0`），严格遵守连续两次失败止损（4 模式中 3 项首次通过，1 项第 2 次通过，无反复重试）。证据包总计 `1.5 MiB`（`handoff/g30_dev_evidence/`）：

| 切片 | 口径标注 | 核心结果 | 证据文件 |
|---|---|---|---|
| **1. `g30-experience`**（Attempt #2） | 自主观察 `NATURAL_AUTONOMOUS_OBSERVATION` + 室内目标 `DIAGNOSTIC_ANCHOR_TARGET` + 原生 `KEY_B` 抚摸 / `KEY_F5` 存档（`NATIVE_INPUT_SCRIPTED_DRIVER`）+ 显式归家门控触发 | **10/10 PASS**：`g30Enabled=true`，`g30SleepAssetStatus="MISSING_FALLBACK_SAFE_SIT"`，`lyingAvailable=false`，`softMewAudioBound=true`；自主态 `["idle","roam"]` 全程着地；原地转向 `turnsInPlace=3`（实测 `animsObserved=["walk","turn_right"]`），室内实走 `1.988 m`；原生 `KEY_B` 抚摸通过（`petAccepted=1`），`softMewPlayed=true`（`chirpsPlayed=1`），`homecomingsTriggered=1`；原生 `KEY_F5` 落盘安全态 `state="idle"`、`pos=[-5.238, 2.68, -2.028]`、`petAcceptedCount=1` | [g30_experience.json](g30_dev_evidence/g30_experience.json) · [01 自主](g30_dev_evidence/01_day_cottage_cat_autonomous.jpg) · [02 近景抚摸](g30_dev_evidence/02_day_cat_closeup_pet.jpg) · [8.27s 真音轨短片](g30_dev_evidence/g30-cat-motion-pet-audio.mp4) |
| **2. `g30-rain-night-perf`**（Attempt #1） | M4 AC `lowpowermode=0`，`1920x1080` Medium FSR2 0.77 + `--g12-space`，`benchmarkOverride=false`（短观察，非正式 30 s QA） | **PASS**：雨夜小屋开启壁炉 + 自购阴影灯 `shared_coastal_table_lamp`（`luminaireCount=5`）+ 活跃 G30 猫实走 `3.88 m`（`["idle","roam","sit","stand_up"]`）：**`15.29 s / 737 帧 / 48.20 FPS / P50 20.644 ms / P95 22.105 ms / P99 23.628 ms / Max 81.737 ms`**（达标 `>= 45 FPS` 与 `P95 <= 23.012 ms`） | [g30_rain_night_perf_summary.json](g30_dev_evidence/g30_rain_night_perf_summary.json) · [737 帧原表](g30_dev_evidence/g30_rain_night_perf_raw.json.gz) · [03 雨夜炉火猫](g30_dev_evidence/03_rain_night_hearth_cat.jpg) |
| **3. `g30-restore`**（Attempt #1） | 独立新 OS 进程原生 `KEY_F9`（`--g30-cat-companion`） | **PASS**：精确恢复 `pos=[-5.24, 2.68, -2.03]`、`yaw=-0.38`、`state="idle"`、`petAcceptedCount=1`、`onFloor=true`、`chirpStreamPath="res://assets/audio/cat_mew_soft_g30_pd.wav"` | [g30_restore.json](g30_dev_evidence/g30_restore.json) |
| **4. `g30-fallback-g29`**（Attempt #1） | 独立新 OS 进程移除 `--g30-cat-companion` 原生 `KEY_F9` 加载合成 `state="sleep", sideLying=true` 存档 | **PASS**：`g30Enabled=false`、`g30SleepAssetStatus="DISABLED"`、`chirpStreamPath="res://assets/audio/cat_chirp.wav"`，安全降级至 `state="sit"`、`petAcceptedCount=1`、`pos=[-5.24, 2.68, -2.03]` 零崩溃 | [g30_fallback_g29.json](g30_dev_evidence/g30_fallback_g29.json) |

- **动态短片音轨核验**：`g30-cat-motion-pet-audio.mp4`（`623 KiB`，`960x540` 20 fps，165 帧 / `8.27 s`，真实 `player.camera` + Godot `AudioEffectRecord` 捕获真实 `Master` 混音 48 kHz AAC），经 `ffmpeg volumedetect` 实测 **`mean_volume = -30.5 dB`、`max_volume = -13.0 dB`**（真实有效音轨，无静音伪造）。

---

## 五、未测边界、披露与可复现试玩命令

- **未测项与诚实边界**：
  1. **真实睡眠（`lie_down / side_sleep / rise / eyelids`）**：`BLOCKED`（`WAITING_OWNER_ASSET_DECISION`），未假装通过；
  2. **人工键鼠试玩与主观音画签收**：`MANUAL_PLAYTEST: NOT_RUN`（猫咪近景转身观感、轻柔猫叫与呼噜室内听感、归家迎门节奏均待负责人实机感受）；
  3. **独立 QA / 3×30 s 正式性能 / Windows / 原生 100% 分辨率**：按 PF2.0 默认 L1 未执行，由 ChatGPT 外审根据 `cat_companion.gd` 与 `world_loader.gd` 实际改动决定是否需要有限 L2。
  4. **禁止自动推进**：未启动独立 QA、G31、A04、资产采购、默认世界切换或商业发行。

### 候选实机试玩命令（G30，隔离存档槽 + `--g12-space`）

```bash
D=$(mktemp -d /tmp/g30.XXXXXX) && /Applications/Godot.app/Contents/MacOS/Godot --path "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/godot" --resolution 1920x1080 -- --world town --quality medium --upsampling fsr2-77 --g12-space --g20-coast --g22-boating --g23-town --g23-r01 --g24-coast-life --g25-sea-life --g26-reef-habitat --g27-dive-experience --g28-wreck-interior --sea-art-a01 --sea-art-a02 --sea-art-a03 --g29-bicycle-transit --g30-cat-companion --g10-qa-slot "$D/slot.json"
```

### 回退命令（关闭 G30 回到 G29 基线，隔离存档槽）

```bash
D=$(mktemp -d /tmp/g29.XXXXXX) && /Applications/Godot.app/Contents/MacOS/Godot --path "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/godot" --resolution 1920x1080 -- --world town --quality medium --upsampling fsr2-77 --g12-space --g20-coast --g22-boating --g23-town --g23-r01 --g24-coast-life --g25-sea-life --g26-reef-habitat --g27-dive-experience --g28-wreck-interior --sea-art-a01 --sea-art-a02 --sea-art-a03 --g29-bicycle-transit --g10-qa-slot "$D/slot.json"
```

---

## 六、TE-G30 · ASSET-INTEGRATION Track A 适配开发增量（2026-12-10，锁定源码 `ac3fbd81`）

在负责人准备正版采购（Track B）的同时，并行完成 Track A「换身体、不换大脑」生产适配代码（仅改 `godot/assets/data/cat_archetype_g30.json` 与 `godot/scripts/cat_companion.gd`，零新增存档字段、零改旧猫骨架、零改公共引擎）：

1. **成熟模型适配契约（`cat_archetype_g30.json` v1.2.0 `matureBody`）**：定义 `glbResPath`（`res://assets/glb/cat_g30_sleep_local.glb`）、`transform`（`yawOffsetRad / scale / groundOffsetM`）、`locomotion`（每体型 `walkCycleSpeedMps` 与 `turn180ThresholdRad`）、`materials`（`eyeNameHints / alphaScissorThreshold / furRoughness / furRim`）、`lod`、`requiredClips`（11 项必需剪辑）及支持变体数组与大小写/库前缀规范化的完整 `CatSimple_*` 映射表（`Idle_1..8`、`Walk_F_IP`、`Turn_L/R_IP`、`Turn180_L/R_IP`、`Sit_start/loop/end`、侧卧与伏卧两套完整 6 段睡眠链、`Trans_Sit_Lie*` 直连、`Caress_idle/sit/lie` 三态抚摸）。
2. **启动真剪辑校验与安全回退（`cat_companion.gd`）**：加载候选模型时校验 `AnimationPlayer` 与全部 11 项 `requiredClips` 实际存在且 `length > 0.01`；缺失或残缺时明确上报 `MISSING_FALLBACK_SAFE_SIT` / `LOAD_ERROR_FALLBACK_SAFE_SIT` / `INCOMPLETE_CLIPS_FALLBACK_SAFE_SIT` 及 `missingRequiredClips`，自动销毁残缺实例并无缝回退至已验证的 `cat_domestic_tabby.glb`（`_lying_available = false`），G29 OFF 保持 `DISABLED`。
3. **单一权威 FSM 多段过渡队列与三态抚摸**：引入轻量 `_transition_queue` 处理 `stand↔sit`、`stand↔rest↔sleep`、`sit↔rest/sleep` 与 `sleep↔rest/sit/idle/roam` 多段连续衔接、过渡中途打断安全收尾及防卡死超时兜底；`try_pet()` 支持站立（`pet_idle`）、坐姿原地（`pet_sit` 播完自动回 `sit`）、清醒卧姿（`pet_lie` 播完自动回卧姿循环）与深睡轻呼噜不强行惊醒（`OK_SLEEP_PURR`）；`deserialize()` 清理队列且零新增存档字段。
4. **Track A 最小验证与 PF2.0 止损诚实披露（锁定源码 `ac3fbd81`，`SRC_DIFF_LINES = 0`）**：
   - **真实小屋世界回归（复用成熟 `dev_verify_g30.gd`）**：
     - `g30-experience`（Attempt #1）：**10/10 PASS**（[g30_track_a_experience_ac3fbd81.json](g30_dev_evidence/g30_track_a_experience_ac3fbd81.json)）
     - `g30-restore`（Attempt #2，跨进程原生 `F9`）：**PASS**（`state="idle"`, `g30Enabled=true`, `status="MISSING_FALLBACK_SAFE_SIT"`, `petAcceptedCount=1`；[g30_track_a_restore_ac3fbd81.json](g30_dev_evidence/g30_track_a_restore_ac3fbd81.json)）
     - `g30-fallback-g29`（Attempt #1）：G29 OFF 加载零崩溃（`g30Enabled=false`, `status="DISABLED"`, `chirp="cat_chirp.wav"`, `petAcceptedCount=1`；因合成改写误改 `worldStates.town.cat` 键位导致未触发合成 `sleep→sit`，记 `pass=false` 并保留原证 [g30_track_a_fallback_g29_ac3fbd81.json](g30_dev_evidence/g30_track_a_fallback_g29_ac3fbd81.json)，不重复刷测）
   - **原创无头控制契约夹具（`tools/godot/g30/track_a_adapter_contract_test.gd`，明确标 `CONTROL_CONTRACT_FIXTURE_ONLY`，不含第三方模型）**：
     - Attempt #1 因 GDScript 类型推断解析报错，Attempt #2 录得 **4/7 PASS**（`1_missingAssetSafeFallback`、`2_incompleteClipRejectionFallback`、`4_midTransitionInterruptSafety`、`7_g29OffIsolation` 全 PASS）与 **3/7 `TEST_HARNESS_BLOCKED`**（根因查明：夹具同帧 `queue_free()` 的前两只测试猫仍停留在 `(0,0,0)` `collision_layer=8`，令真实物理 `_has_lying_space()` 合法判为空间被占而降级 `sit`，非生产代码缺陷）。严格遵守 PF2.0 连续 2 次失败止损，未跑第 3 次，完整留档 [g30_track_a_adapter_contract.json](g30_dev_evidence/g30_track_a_adapter_contract.json)。
   - **Track B 本地开发试用集成（2026-12-10，锁定源码 `0c4d2f00`，`LICENSE_STATUS=AUTHORIZED_TRIAL`）**：
     - 选择性提取 `Cat_Simple` 成年猫（临时解压 `123.7 MiB` 导出后已立即删除），经确定性脚本 `tools/blender/build_g30_cat_simple_glb.py` 导出自然棕灰狸花 `godot/assets/glb/cat_g30_sleep_local.glb`（`7.55 MiB`，50 骨、6,231 顶 / 5,783 面、43 条 `_IP` 动作、实测原动画 `eyelid.L/R` 闭合 `-56.4°/-52.1°`、精确 `0.000 m` 脚掌落地；已 `.gitignore` 绝不公开推送）。
     - 实机验证 4/4 PASS（[tb-showcase](g30_dev_evidence/g30_track_b_showcase.json) 12/12 PASS 含闭眼安睡/三态抚摸/自主 `Scratching`/过渡打断/原生 `F5` 真实睡眠落盘；[tb-sleep-restore](g30_dev_evidence/g30_track_b_sleep_restore.json) 跨进程 `F9` 恢复闭眼安睡 `-56.4°` PASS；[tb-g29-fallback](g30_dev_evidence/g30_track_b_g29_fallback.json) G29 OFF 加载真实睡眠档安全降级 `sit` PASS；[tb-rain-night-perf](g30_dev_evidence/g30_track_b_rain_night_perf_summary.json) + [786 帧原表](g30_dev_evidence/g30_track_b_rain_night_perf_raw.json.gz) `--weather night` `15.30 s / 786 帧 / 51.36 FPS / P95 21.001 ms / Max 22.772 ms` PASS）。
     - 本地试用实拍（仅存本地 `handoff/g30_trial_evidence/`，已 `.gitignore` 绝不推送公开仓或上传 AI）：`tb_01_day_idle_standing.jpg`、`tb_02_sit_caress.jpg`、`tb_03_true_sleep_closeup.jpg`、`tb_04_woke_and_risen.jpg`、`tb_05_rain_night_hearth_cat.jpg` 与 `12.55 s` 真实 Master 音轨短片 `g30_track_b_cat_simple_demo.mp4`（`952 KiB`，`-30.1 dB / -12.5 dB`）。
     - **不可跳过 GTM 发行门禁**：GTM/公开分发前必须购买官方正式商业许可、从官方渠道重新下载、核对兼容性、重新导入并回归验证。
   - **G30-CAT-LIVING-POLISH 定向增量（2026-12-10，锁定源码 `820bff12`）**：
     - **A. 滑步定向修复（`CAT-GAIT-01`）**：在 Blender 实测 `Cat_Simple_anim_RM.fbx` 完整周期位移（`Walk_F_RM = 0.4715 m / 0.800 s = 0.5894 m/s`、`Turn_L/R_RM = 87.2° / 0.400 s = 3.806 rad/s`）与 `Walk_F_IP` 支撑期脚掌后移速度（`0.494 m/s`），将 `matureBody.locomotion` 精确标定为 `walkSpeedMps = 0.44`、`approachSpeedMps = 0.50`、`walkCycleSpeedMps = 0.52`、`turnCycleRadPerSec = 3.81`，并在 `cat_companion.gd` 将 `AnimationPlayer` 设为 `ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS` 与 `CharacterBody3D` 物理帧锁步。实机前后同路实测（[g30_polish_gait_audit.json](g30_dev_evidence/g30_polish_gait_audit.json)）：中位支撑期脚掌滑移由 **`0.392 m/s` 降至 `0.061 m/s`（下降 84.4%）**，平均滑移由 **`0.466 m/s` 降至 `0.183 m/s`（下降 60.7%）**，滑移/步速比由 `1.299` 降至 **`0.419`**，单步漂移由 `20.5 cm` 降至 `8.1 cm`（中位 `2.7 cm`）。
     - **B. 场景化生活动作与 3 件克制道具**：扩展 `cat_g30_sleep_local.glb` 至 **49 条精选 `_IP` 动作**（`8.03 MiB`）并选择性导出本地私有 `cat_g30_props_local.glb`（`2.28 MiB`：`CatBowls`、`CatScratchingPost`、`CatBed`，均 `.gitignore` 隔离）；`--g30-cat-companion` 下挂载 3 处无阻挡室内锚点（`cat_bowl_spot`、`cat_scratch_spot`、`cat_bed_spot`），接入睡醒自然伸懒腰（`CatSimple_Idle_4`）、多样化舔毛/挠痒/坐姿洗脸（`Lick`/`Scratching`/`Sit_loop_4`）、走至猫碗自主进食/饮水（`EatDrink_start→Eating/Drinking→EatDrink_end`）及猫抓板磨爪（`SharpenClaws_Vert`），零饥饿惩罚/养成数值。实机验证（[g30_polish_verify.json](g30_dev_evidence/g30_polish_verify.json) + [g30_polish_gait_audit.json](g30_dev_evidence/g30_polish_gait_audit.json)）：3/3 道具挂载、猫碗进食、猫抓板磨爪、猫窝睡眠→醒后伸懒腰（`CatSimple_Idle_4`, `stretchesPlayed=1`）全通；本地动态证据 `handoff/g30_trial_evidence/g30_polish_gait_and_living.mp4` 及 `polish_01..05_*.jpg` 仅留本地不公开推送。
     - **C. 遗留项与口径**：`CAT-SLEEP-RESTORE-01`（伏卧恢复为侧卧）已登记 P2（不重构存档）；清理本文过时的 `BLOCKED` 旧表述；保留 `G30-GTM-COMMERCIAL-CAT-LICENSE` 发行门禁。
   - **G30-CAT-MOTION-LIGHT-CLOSURE 定向修复（2026-12-10，最终锁定源码 `5fbcb2204d1b656b9f604ee0b40ddc0662ffbc3c`，仅改 `cat_companion.gd`、`cat_archetype_g30.json`、`build_g30_cat_simple_glb.py`，零改公共光照/导航/碰撞/存档，保持 L1）**：
     - **A. `CAT-GAIT-01`（锁步步态与起停混合相位，待负责人试玩裁决）**：实测 `Walk_F_RM = 0.5893 m/s` 且 `Walk_F_IP` 纯支撑相脚速稳定为 `0.585–0.594 m/s`；标定 `walkCycleSpeedMps = 0.5893`、`walkSpeedMps = 0.48`，将成熟体 `AnimationPlayer` 切为 `ANIMATION_CALLBACK_MODE_PROCESS_MANUAL` 在 `move_and_slide()` 之后按当帧真实位移 `actual_forward_disp / 0.5893` 同帧锁步推进，移除 `min_walk_rate = 0.22` 低速钳制，并增加 `0.05 s` 起步混合相位窗先完成 `idle → walk` 混合再加速。实机测量（[g30_motion_light_closure.json](g30_dev_evidence/g30_motion_light_closure.json)，区分真支撑相 ≤ 静立脚高 +8 mm 且 `|vy|<0.08 m/s` 与摆动相 `mean 1.072 / p50 1.140 / p95 1.472 m/s`）：直行真支撑相全段 `n=510` **`p50 = 0.004 m/s`（`0.2 cm/步`）、`mean = 0.055 m/s`（`2.4 cm/步`）、稳态 `mean = 0.038 m/s`、起停 `p50 = 0.080 / mean = 0.203 m/s`**；诚实披露 `trueStanceAllMps.p95 = 0.480 m/s`（核心 `p95 = 0.463 m/s`，源于 30fps 关键帧支撑↔摆动换向瞬时单帧脚速过零，`catGait01Pass` 严格门控记 `false`）；按上轮同口径 32 mm 阈值对照三项指标全线下降：`p50 0.061 → 0.006 m/s`、`mean 0.183 → 0.140 m/s`、**`p95 0.851 → 0.663 m/s`**；弧线行走真支撑相 `p50 = 0.005 / mean = 0.086 / p95 = 0.405 m/s`。
     - **B. `CAT-TURN-01`（连续转向生命周期 + RM 角位移曲线 + 弧线行走 + 零锚点瞬旋，5/5 PASS）**：选择性增补 `CatSimple_Walk_L_IP` 与 `CatSimple_Walk_R_IP`（共 51 条 `_IP` 动作，`8.10 MiB` 本地私有 GLB）；中幅转弯（`0.24–1.05 rad`）自动切换带脊柱弯曲的弧线行走并按 `Walk_L/R_RM` 曲率（`1.9635 rad/s @ 0.640 m/s`）耦合转向；大角度转向（`>= 1.05 rad`）先减速刹停再锁定 `turn_180_left/right`（`>= 2.20 rad`）或 `turn_left/right`，中途永不切换剪辑（`turnMidClipSwitches = 0`），按实测 `Turn_L/R_RM` 与 `Turn180_L/R_RM` 归一化角位移曲线驱动旋转并保持碰撞/危险区检查；移除猫碗/猫抓板/猫窝到达处 3 处直接 `rotation.y = yaw` 瞬旋（`anchorYawSnaps = 0`），改为自然转向对齐后触发进食/磨爪/入睡。实测 `turn90`、`turn180`、`alignBowl`、`alignScratch`、`alignBed` 5/5 PASS（最大单帧转角 `0.052–0.064 rad`）。
     - **C. `CAT-AVOID-01`（主动前向避障与拒绝贴墙横滑，3/3 PASS）**：全方向前向安全探测（`global_transform.translated(UP * 0.06)` + `test_move` 仅判法线 `|ny| < 0.55` 墙体/家具，不误碰地板）+ 玩家个人空间减速/停步（`< 0.48 m` 停步绕行）+ `move_and_slide()` 撞墙横向滑动检测与回退；遇阻优先探测 `±49°/±77°/±112°` 合法净空绕行点并自然转向绕开，无路可绕则重规划或安全坐下。实测沙发边缘、家具拐角、玩家阻挡 3/3 PASS：`avoidanceTriggers = 3`、`blockedPathReplans = 1`、`minPlayerDistM = 0.48 m`、`maxContinuousLateralSlideM = 0.000 m`、`stuckRecoveries = 0`。
     - **D. `CAT-LIGHT-01`（修复暗处异常发亮，PASS）**：查明两大根因：(1) Blender 导出脚本误将全不透明 RGB 狸花贴图连接至 BSDF `Alpha`，生成 `"alphaMode": "BLEND"` 令猫体进入 Forward+ 透明通道并绕过不透明 SDFGI/SSAO 遮蔽；(2) `_sanitize_cat_materials()` 对成熟猫毛开启 `rim_enabled = true (0.24)`、`albedo_color = (1.06, 1.04, 1.01)` 与默认 `0.5` 高光。现改为严格 `TRANSPARENCY_DISABLED`（不透明）+ `CULL_BACK` + `rim_enabled = false` + `albedo_color = (1,1,1)` + `emission = false` + `clearcoat = false` + `metallic_specular = 0.18`（保留 ORM 绿通道自带的毛发 `~0.93` 哑光与眼部 `~0.06` 自然高光）；核查小屋全部灯具无异常附加灯。三态同机位实测（[g30_light_ab.json](g30_dev_evidence/g30_light_ab.json)，`pass = true`）：晴天猫 `mean 0.121 / p50 0.076`（背景 `0.084`），雨夜开炉猫 `mean 0.163 / p50 0.167`（背景 `0.153`），**雨夜闭炉无直接照明猫 `mean 0.002 / p50 0.002 / p95 0.004` 与暗室地面背景 `mean 0.003 / p50 0.003 / p95 0.003` 完全一致**。本地私有实拍（`handoff/g30_trial_evidence/ml_01..04_*.jpg` 与 `g30_motion_light_closure.mp4`）严守许可不公开推送；最终视觉/动态体验待负责人实机试玩裁决。

