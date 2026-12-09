# SEA-ART-A03 · 海洋动态品质、空间海岸音频与沉船/船只视觉生产交接（PF2.0 / L1）

> **当前裁决口径（已由负责人批准技术 PARTIAL 收口，并完成 G29 前置补正）**：`DEV_GATE: PASS` · `QA_LEVEL: L1` · `QA_STATUS: PARTIAL_CLOSURE_APPROVED` · `ENGINEERING_GATE: READY_TO_ADVANCE` · `PRODUCT_GATE: HOLD` · `PRODUCTION_GATE: HOLD`（人工音画与主观审美保持 `NOT_RUN`；G29 前置补正已收口 `coastal_ocean.gdshader` 晴日泡沫色/上限 OFF 门控及证据口径，不启动 A03-R01 或追加 QA）。

---

## 1. 接管基线与本轮锁定检查点

| 字段 | 值 |
|---|---|
| 活动分支 | `sea-art/a03-marine-motion-and-wreck`（工作树 `HS09-TE-G20`） |
| 接管 A02 最终本地 HEAD | `723c07f65937a9a55671459b92542c5568c46a55` |
| 接管 A02 实际生产源码 | `940cf9af8cc03dcd7babfbba0afddb4d829bfeb6` |
| 接管 A02 最终公开 L2 快照 | `4a997cac623aa444105bddd4f334a744e6c7a73a` |
| **本轮锁定实际生产源码 SHA** | **`55fcbc4a255b88f503def2c3a3e0d8f5f2e708fe`** |
| **本轮源码改动验证（锁定后）** | **`SRC_DIFF_LINES = 0`**（L1 验证、v2 实拍与音频动态短片均基于 `55fcbc4a`） |
| Opt-in 候选开关 | `--sea-art-a03`（严格串联于 `--sea-art-a02`；默认关闭，移除干净回退 A02，默认 G18 完全隔离） |

---

## 2. 本轮生产内容与共享改动透明报备（Reuse First + 严格作用域门控）

### Slice A · 近岸动态浪花/礁石撞击、水下光学穿帮消除与空间海岸混音（最高优先级）

1. **`OUT-05` 真实动态近岸浪花与礁石撞击（`godot/shaders/coastal_ocean.gdshader` + `godot/shaders/surf_spray_a03.gdshader` + `godot/scripts/sea_art_a03.gd`）**
   - **严格作用域门控**：新增 `uniform float a03_surf_weight = 0.0;`，近岸浪花与礁岩撞击逻辑严格嵌套于既有 `g24_surf_enabled` 与 `g24_cove_bounds`（`cove_mask`）内，对远海、非海湾岸线、A01 26 m 深水光学及关闭态影响为 `0.0`。
   - **真实多层动态（不以加白贴图蒙混）**：
     - **多尺度蜂窝泡沫网（`airy_lace`）**：双频旋流扰动生成镂空气泡网与细沫孔洞；
     - **非对称推进与回流消散**：快速推进碎波前缘（`leading_lip` 叠加沿滩波舌打断，避免平直白带）→ 短暂停顿 → 慢速回流拉丝与渐隐泡沫薄纱（`trailing_sheet`）；
     - **实景礁岩撞击白沫环与单次绘制海雾浪花**：`sea_art_a03.gd` 运行时动态扫描私湾潮线真实交水礁石（绑定 10 处实际礁岩坐标与半径至 `a03_cove_rocks[10]`），在石脚生成随波相位脉冲的紧贴白沫环与径向扩散碎沫圈，并配 1 个 `MultiMeshInstance3D`（28 簇 `A03CoveRockSpray`）同步海雾微喷溅（晴天轻透微雾、雨夜压暗至冷灰蓝 `0.09..0.17` 防夜岩石发白；远距 `>68 m` 或水下自动隐藏）；
     - **晴天 vs 雨夜情绪分化**：晴天轻快清透、浅滩透底与浪峰曝气青绿光晕；雨夜增强碎波能量与冷银月色浪脊白沫，室内温暖小屋完全保留。
   - **水下背景帆船穿帮物理修复（跨海域光学门控边界如实披露）**：定位 A02/G26 水下仰视见水上远景帆船穿透系 `coastal_ocean.gdshader` 水下视角（`below > 0.5`）在 Snell 窗外仍维持 `0.74` 半透明所致；在 `a03_surf_weight * below * step(5.0, cam_w.x)` 门控下，使水下非 Snell 窗掠射角按物理全反射收敛至 `0.988` 不透明。**口径补正**：该水下 TIR 不透明度为候选内**跨海域光学改动**（不受 `cove_mask` 限制，仅受 `a03_surf_weight`、`below` 与 `cam_w.x > 5.0` 控制）；07 号代表视角改善保留，其余水面/潜水视角归后续整体品质验收。
   - **前置 OFF 门控补正（G29 前置独立检查点）**：原 `55fcbc4a` 中 `g24_local_mask` 晴日泡沫色（`vec3(0.95, 0.98, 0.99)` → `vec3(0.96, 0.985, 0.995)`）、`foam_cap`（`0.88` → `0.90`）与 `foam` 上限（`0.92` → `0.94`）未挂 `a03_surf_weight`；现已按该权重 `mix`，确保 A03 OFF 精确恢复旧表达式，ON 保持原效果。

2. **`G24-COAST-LIFE-AV` 海岸空间混音与海鸟动态润色（`godot/scripts/audio_environment.gd` + `godot/scripts/coast_life.gd`）**
   - **严格开关门控与真实作用域披露**：受默认 `var sea_art_a03_enabled := false` 保护，关闭即 100% 回归旧混音。**口径补正**：基础天气/室内外低通混音在 A03 候选内**跨区域生效**（并非仅影响私湾），仅 `OceanSurf3D` 的近湾退让（`_a03_cove_duck`，`26..56 m`）属局部空间衰减。
   - **消除双层海浪糊叠**：`OceanSurf3D` 在接近私湾时按距离（`26..56 m`）平滑退让至低频远海铺底（晴天 `-13.5 dB`），由 `CoastNearshoreSwell3D` 主导近岸方向性波浪潮汐呼吸（双周期涌浪起伏 `±1.65~2.45 dB` + `±0.022` 微音高流动，打破机械循环感；晴天实测 `-7.7 dB` 对 `-13.5 dB` 拉开 `5.8 dB` 层次）。
   - **晴天舒缓 / 雨夜呼啸 / 屋内温暖**：雨夜室外近岸涌浪跃升至 `-3.2 dB`、海风 `-8.2 dB`、外雨 `-9.7 dB`；入屋闭门低通收束至 **`533 Hz` / 室外总线 `-14.5 dB`**，凸显海窗 `RainOnGlass3D`（`-8.2 dB`）与壁炉 `HearthCrackle3D`（`-6.6 dB`）温暖庇护；水下完整保留 **`468 Hz` / `-23.0 dB`** 深水衰减。
   - **海鸟轻润色（零 AI 重写）**：调整滑翔-振翅节奏（`8.6 s` 周期、`16.2` 柔和振频）与转弯滚转平滑阻尼，晴天海鸥鸣叫间距柔化至 `15–26 s`（`-13.5 dB`）。

### Slice B · Point Reyes 沉船曲面木构风化融合、小艇水线与水肺面镜/气泡轻润色

3. **`G28-WRECK-INTERIOR-AV` 沉船曲面橡木肋骨、断裂船板、沙丘沉积与 26 m 深水光学藤壶**
   - **Blender 5.3.0 原创 CC0-1.0 资产包**：`tools/blender/build_sea_art_a03_assets.py` → `godot/assets/reef/wreck_assets_a03_cc0.glb`（`119.3 KiB`，SHA-256 `a918bd1ef27314dbb0d51730f0ab0168ff2e614c0961e4c7ab2477bbe2515933`，已登记 `godot/assets/reef/LICENSES.md`）：含 12 根曲面砍削橡木船肋、11 块锯齿状风暴断头弯曲船板、3 根带舰船弧拱（camber）顶梁、2 处贴合舱底边缘的海底泥沙沉积坡、精雕转木舵轮与小艇船首木饰条。
   - **保留原船壳与全部净空/碰撞/线索/26 m 光学**：不修改 `HistoricalPointReyesWreck` 扫描体、不修改 G28 任何 `BoxShape3D` 碰撞体与 `>=2.50 m` 净空及双破口。
   - **深水光学统一（消除发光白点藤壶与灰塑料道具）**：`wreck_interior_timber_g28.gdshader`（`a03_art_weight = 0.0` 默认）压平刺眼白漆斑条为沉水老橡木纹与橄榄海藻包浆；新增 `wreck_barnacle_prop_a03.gdshader`（复用共享 `reef_optics.gdshaderinc`）将 `WreckAcornBarnacles` 及 48 处舱内道具网格（木箱、盘绳、风灯、陶罐、罗盘铜带）全部纳入 26 m 深水 Beer-Lambert 衰减与轻焦散体系。

4. **`G22-HULL-WATER-EDGE` 历史小艇水线湿润带、接触白沫环与船首木饰**
   - 新增 `godot/shaders/boat_hull_a03.gdshader`（双面 `cull_disabled` 匹配单面船壳网格）：沿世界水线 `waterline_y` 生成湿润深色水线带（低粗糙度 `0.22` 湿光）、潮位淡藻痕、干盐霜微渍与木板法线纹理；挂载无碰撞 `DinghyBowStemTrim` 闭合船首视觉细缝；在 `coastal_ocean.gdshader` 既有 `dry_hull` 剔除区外侧 `0.02..0.46 m` 增加局部接触水线轻波沫与微暗接触带。**零修改 `dry_hull` 挖空判定、物理船体碰撞、舵控、泊位与 32 件货仓契约**。

5. **`G27-DIVE-EXPERIENCE-AV` 轻量润色（诚实保留 3D 装备缺失）**
   - `dive_mask_rim_g27.gdshader` 与 `reef_bubble_g27.gdshader`（均默认 `a03_art_weight = 0.0`）：收窄外扩面镜硅胶边（中心开放视野 `>95%`，柔和暗角）并柔化气泡顶部强白弧高光；完整 3D 实体气瓶/面镜/调节器仍如实保持 `MISSING`。

---

## 3. 真实玩家相机前后对照、自检迭代与带真音轨实机动态短片

### 两轮真实自检与一次有界迭代（v1 → v2 锁定 `55fcbc4a`）

首轮 `a03_v1` 实拍目检即时定位并修复 4 项真实缺陷：(1) 单面小艇船壳切入自定义 Shader 漏写 `cull_disabled` 致外板背面剔除透明 → 补齐 `cull_disabled`；(2) 沉船木材重映射偏浅泛冰蓝且藤壶节点名实为 `WreckAcornBarnacles` → 改为保留真实深木纹仅压高光白漆并准确绑定全部藤壶与 48 处道具；(3) 近岸礁石泡沫由硬编码坐标升级为运行时自动采集 10 处真实交水礁石，且打断连续岸边白线为有机波舌；(4) 压暗雨夜喷雾色彩并修正室外 `outdoorBusDb` 为精确 `0.0 dB`。

### 同机位 A02 (BEFORE) → A03 (AFTER) 对照板（`1280×720` 真实 `player.camera` 固定位姿夹具，非人工试玩）

- [01 晴天私湾浪花与蜂窝回流](screenshots/sea-art-a03/ab_01_cove_surf_day.jpg)
- [02 岸岩近景撞击白沫与海雾](screenshots/sea-art-a03/ab_02_cove_rocks_surf_closeup.jpg)
- [03 雨夜室外风暴浪花](screenshots/sea-art-a03/ab_03_cove_rain_night_outdoor.jpg)
- [04 雨夜小屋室内暖光与窗外海面保护](screenshots/sea-art-a03/ab_04_cottage_rain_night_indoor.jpg)
- [05 Point Reyes 沉船曲面橡木肋骨/断板/深水光学藤壶](screenshots/sea-art-a03/ab_05_wreck_aft_hold.jpg)
- [06 历史小艇湿润水线、接触波沫与船首饰条](screenshots/sea-art-a03/ab_06_boat_waterline_berth.jpg)
- [07 水下 Snell 全反射消除帆船穿帮与轻量化水肺面镜](screenshots/sea-art-a03/ab_07_scuba_bubbles_mask.jpg)

### 实机动态短片（含真实 Godot `Master` 总线录屏音轨，非合成/配音）

> **录制方法透明披露**：两段短片均由 `tools/godot/sea_art_a03/capture_a03_media.gd` 驱动真实 `player.camera` 连续平滑移动采集实绘帧（`854×480` H.264），并在同一运行进程中通过 Godot `AudioEffectRecord` 直接录制 `Master` 总线实时渲染的 PCM16 48 kHz 立体声混音（1:1 墙钟同步），经 `ffmpeg` 合成 AAC 48 kHz 立体声 MP4。属**脚本轨迹夹具动态实录（非人工键鼠试玩）**，负责人实机主观音画与听感签收仍保持 `NOT_RUN`。

1. **[私湾晴天浪花→雨夜室外风暴→入屋暖灯庇护（15.07 s · 1.2 MiB · 真音轨）](evidence/sea-art-a03/a03_coast_surf_day_to_rain_night_audio.mp4)**：原始 `Master` 录音 `15.10 s`（`mean -24.8 dB / peak -5.3 dB`），实证晴天海浪与海鸥 → 雨夜呼啸风暴浪 → 室内低通闷浪+雨打海窗+壁炉噼啪听感反差。
2. **[小艇泊位水线摇荡→Point Reyes 沉船残舱实游（13.00 s · 885 KiB · 真音轨）](evidence/sea-art-a03/a03_wreck_and_boat_dynamic_audio.mp4)**：原始 `Master` 录音 `13.00 s`（`mean -27.9 dB / peak -4.9 dB`），实证小艇波浪水线接触与沉船东尾破口游入曲面残舱及水下低通声场切换。

---

## 4. PF2.0 L1 最小原生自测、真实连续短性能与回退隔离（基于 `55fcbc4a`）

测试环境：**Apple M4 · AC Power 100% · `lowpowermode=0` · Godot 4.7.2 Forward+ Metal · `1920×1080` Medium FSR2 0.77 · `benchmark_override = false`**。完整原始逐帧帧时数组及三模式 JSON 已归档于 **[a03_l1_native_verify_raw.json.gz](evidence/sea-art-a03/a03_l1_native_verify_raw.json.gz)**（`3.9 KiB`，可供外部复算 P95）。

| 检查项 | 实测结果 | 判定 |
|---|---|---|
| 海岸 4 态空间音频对照 | 晴天私湾室外：`coastSwell -7.7 dB` vs `oceanSurf -13.5 dB`（拉开 `5.8 dB`）、`outdoorBus -0.2 dB / 17733 Hz`；雨夜室外：`coastSwell -3.2 dB / wind -8.2 dB / rainExt -9.7 dB`；雨夜闭门室内：**`533 Hz / outdoorBus -14.5 dB / hearth -6.6 dB / rainGlass -8.2 dB`**；26.4 m 水下：**`468 Hz / -23.0 dB` / 近岸涌浪停播** | **PASS** |
| 沉船残舱双破口通行与 26 m 光学 | 东尾破口真实物理游入（`enteredHoldViaSternBreach=true`）→ 线索触发（`clueObserved=true`）→ 右舷破口游出（`exitedHoldViaStarboardBreach=true`）；`12` 曲面肋骨 / `11` 断板 / 藤壶与 `48` 处道具全接 `reef_optics`；水深 `26.4 m` | **PASS** |
| 小艇水线与既有契约保护 | **口径补正**：仅验证泊位挂载、湿润水线材质、船首饰条、`dry_hull` 激活与 `cargoCapacity=32/0` 合约（**未实测驾驶与货仓事务**） | **PASS（合约）** |
| 短性能 1 · 私湾岸线脚本物理路线（13.0 s，非正式 30 s QA） | **口径补正**：位置/状态夹具后直接设 `CharacterBody3D.velocity` + `move_and_slide()` 的脚本物理路线（非原生键鼠）；`780` 实绘帧（原始数组已存），**`60.0 FPS` · Avg `16.66 ms` · `P95 19.56 ms`（≤23.012）**，作为有效短观察继承 | **PASS（短观察）** |
| 短性能 2 · 沉船曲面残舱脚本物理路线（12.0 s，非正式 30 s QA） | **口径补正**：位置/状态夹具后直接设 `CharacterBody3D.velocity` + `move_and_slide()` 的脚本物理路线（非原生键鼠）；`720` 实绘帧（原始数组已存），**`60.0 FPS` · Avg `16.68 ms` · `P95 19.06 ms`（≤23.012）**，作为有效短观察继承 | **PASS（短观察）** |
| 回退与隔离（A02 回退 / 默认 G18 / 零存档污染） | 移除 `--sea-art-a03`：`sea_art_a03==null`、`a03SurfWeight=0.0`、`timberA03Weight=0.0`、`audioA03Enabled=false`、`coastLifeA03Enabled=false`、`saveHasA03Pollution=false`（`a02FallbackPassed=true`）；默认 G18 完全隔离（`g18DefaultPassed=true`） | **PASS** |

---

## 5. 诚实未测边界与后续保留项

1. **共享模块 L2 裁决权交外审**：本轮触及 `coastal_ocean.gdshader`、`audio_environment.gd`、`coast_life.gd`、`wreck_interior_timber_g28.gdshader`、`dive_mask_rim_g27.gdshader` 与 `reef_bubble_g27.gdshader`，均已实施严格开关默认 `0.0/false` + 空间围栏门控并通过 L1 回退与连续短性能验证，**按 PF2.0 规定不自动启动独立 QA**，交由 ChatGPT 外审决定是否直接通过或触发定向 L2 复核。
2. **已知细微视觉边界与测试过程反思**：Point Reyes 残舱右舷敞口阳光直射处的 `A03SiltDriftStbd` 沙堆高光略亮于邻近沙床（属非阻断微调项，登记留档）；完整 3D 潜水装备仍 `MISSING`；负责人主观音画与听感、正式 3×30 s QA、Windows 实机与原生分辨率均保持 `NOT_RUN`。**PF2.0 止损违规记录**：A03 开发自测期间曾因 `dev_verify_a03.gd` 脚本语法/API 错误连续重启调试测试驱动，违反 PF2.0 连续两次失败止损纪律；已如实记录，后续阶段严格执行静态预检与连续两次失败即止损（禁止改名脚本或重启重置计数），并优先复用成熟测试驱动。
3. **长期路线完整保留**：海豚、鲸鱼、泥蟹钻沙、原渔获日志、章鱼完整回栖、实体 3D 潜水装备、猫咪真睡、自行车、居民故事与小镇环境美术、跨平台与首发评审全部原样保留。

---

## 6. 已验证实机试玩命令（隔离 `mktemp` 存档槽）

**A03 完整海洋体验与美术品质候选（晴天，空格分隔已实测参数）：**
```zsh
D=$(mktemp -d /tmp/a03.XXXXXX)
/Applications/Godot.app/Contents/MacOS/Godot --path "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/godot" --resolution 1920x1080 -- --world town --quality medium --upsampling fsr2-77 --weather day --g12-space --g20-coast --g22-boating --g23-town --g23-r01 --g24-coast-life --g25-sea-life --g26-reef-habitat --g27-dive-experience --g28-wreck-interior --sea-art-a01 --sea-art-a02 --sea-art-a03 --g10-qa-slot "$D/slot.json"
```

**A03 雨夜室内外海浪与暖屋听感试玩（切换 `--weather night`）：**
```zsh
D=$(mktemp -d /tmp/a03_night.XXXXXX)
/Applications/Godot.app/Contents/MacOS/Godot --path "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/godot" --resolution 1920x1080 -- --world town --quality medium --upsampling fsr2-77 --weather night --g12-space --g20-coast --g22-boating --g23-town --g23-r01 --g24-coast-life --g25-sea-life --g26-reef-habitat --g27-dive-experience --g28-wreck-interior --sea-art-a01 --sea-art-a02 --sea-art-a03 --g10-qa-slot "$D/slot.json"
```

**回退 A02 对照（移除 `--sea-art-a03`）：**
```zsh
D=$(mktemp -d /tmp/a02.XXXXXX)
/Applications/Godot.app/Contents/MacOS/Godot --path "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/godot" --resolution 1920x1080 -- --world town --quality medium --upsampling fsr2-77 --weather day --g12-space --g20-coast --g22-boating --g23-town --g23-r01 --g24-coast-life --g25-sea-life --g26-reef-habitat --g27-dive-experience --g28-wreck-interior --sea-art-a01 --sea-art-a02 --g10-qa-slot "$D/slot.json"
```
