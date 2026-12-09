# TE-G30 · 猫咪动作资产验货与采购决策简报（Reuse First）

日期：2026-12-09 · 分支：`te-g30/cat-companion`

## 1. 结论摘要

- **真实睡眠（入卧 → 稳定侧/伏卧呼吸与闭眼 → 自然起身）动作资产仍 `BLOCKED`（`WAITING_OWNER_ASSET_DECISION`）**。
- 严格遵循 `TE-G30-CAT-COMPANION-PRODUCTION.md` 第 3 节：
  - **禁止**再次大规模手调 G14 已证实失败的 32 骨无眼睑骨架（`cat_domestic_tabby.glb` / `cat_g14_local.glb`）；
  - **禁止**把静坐改名 `sleep`、静态侧躺、缩放整猫或硬切冒充真实睡眠；
  - **禁止**未经负责人批准擅自购买或下载受限商业资产；
  - 保留既有安全坐姿与全部有效能力，先在 `--g30-cat-companion` 下交付不依赖新商业骨架的真实陪伴体验、更顺滑的转向/启停步态、轻细柔美真实公域短喵与即插即用真睡扩展接口（缺新骨架时清晰上报并安全回退，零崩溃）。

## 2. 实际核查清单（本地、历史仓与合法免费来源）

| 来源 | 实际核查结果 | 能否满足 G30 真睡 |
|---|---|---|
| 本地 `godot/assets/glb/cat_domestic_tabby.glb` | Paweł Wałasiewicz BlenderKit Royalty-Free（32 骨，9,024 顶，无眼睑骨/闭眼形变）；9 套历史动作（`idle/walk/turn_left/turn_right/sit/rest/sleep/stand_up/pet_reaction`），其中 G04 旧 `rest/sleep` 姿态已在 G06 下线；G14 派生 `cat_g14_local.glb` 已因起卧悬浮、爪僵、缺眼睑确认 `BLOCKED` 且当前工作树仅留 `.import` 缓存 | **否**（缺完整自然起卧与闭眼骨架） |
| 历史仓 `bluetime` / `tidehaven` / `HS09-TE-G04..G06` | 仅存在同源 `blenderkit_domestic_cat_rigged.blend` 缓存，无其他猫咪资产 | **否** |
| Sketchfab 公开 API（`animated=true&downloadable=true`, CC0 / CC-BY） | CC0 检索 `cat walk sleep` 返回 **0** 项；CC-BY 仅 1 项低多边形卡通猫（`Low Poly Cat - Rigged & Animated`），风格与本作写实海边小屋冲突 | **否** |
| BlenderKit Free API（`cat rigged is_free:true`） | 仅 2 项写实免费猫：`Domestic cat (rigged)`（即当前已用模型）与 `Ginger Cat (rigged with IK)`（无动画静态绑定）；其余带动作写实猫均为付费计划（`isFree=False`） | **否** |
| 音频资产（Wikimedia Commons 公域实录） | 核查并采纳 `File:Meow_of_a_pleading_cat.oga`（**Public Domain**, Heismark Own work，SHA-256 `fdbfa1c5...`）第 `6.66–7.42 s` 段：基频 `1627 Hz`、质心 `2191 Hz`、`SNR 33.6 dB`（较现行 `765 Hz` 暹罗猫叫轻细柔和约一个八度），制成 `godot/assets/audio/cat_mew_soft_g30_pd.wav`（`66 KiB`），仅在 `--g30-cat-companion` 启用 | **音频可独立交付** |

## 3. 历史已审商业候选（待负责人决定是否授权采购，本轮未购买/未下载）

> 价格沿用 G14.1 2026-12-05 Fab 接口核对（美元未税），最终价格与许可档以负责人结账页为准。商业资产仅留本地并随编译游戏分发，严禁上传原始模型/贴图至公开 GitHub 仓库。

| 候选 | 参考价格（Personal / Pro） | 动作覆盖与适配风险 | 建议顺序 |
|---|---|---|---|
| **1. Cats Pack · Radik Bilalov**<br>https://www.fab.com/listings/43c831f0-fc9f-499d-8d53-9596047dbb5e | USD 59.99 / 179.99（Fab Standard） | 4 体型共享 50 骨、12k 面、4 LOD、2K PBR；公开说明含**分段进入/循环/退出**的侧卧/伏卧睡眠、坐、走、90°/180° 转向（含原地与根运动），FBX/Blender。风险：闭眼实现与抚摸响应需购后验货；狸花毛色需从 4 体型/贴图选配；接入门槛约 0.5–1 开发日（现行 `cat_archetype_g30.json` 与 `CatCompanion` 接口已预留直接替换）。 | **首选（推荐）** |
| **2. 8 Cats Pack + Animations · KasitStudio**<br>https://www.fab.com/listings/194ab6ac-dfcd-47da-a200-e0911ba7ed34 | USD 16.99 / 40.99（Fab Standard / Superhive） | 24 动作，公开明确列出**侧睡、伏睡、仰睡、睡中翻身、打哈欠、从伏卧起身、闭眼**，FBX/Blender。风险：公开页未披露骨数、LOD、原地 90°/180° 转向与侧卧独立入卧/起身拆分，购后须先验货确认过渡自然度；接入门槛约 1–2 开发日。 | **备选（低预算优先闭眼）** |

## 4. 接入准备（免返工）

`--g30-cat-companion` 已在 `godot/scripts/cat_companion.gd` 预留数据驱动 `g30_sleep_glb_res_path`（及 `cat_archetype_g30.json` 配置位）：一旦负责人批准并本地放入验货通过的同骨架 GLB，仅需配置路径与动画名映射即可直接启用真实 `lie_down → side_sleep → rise` 闭环，无需重写行为机、导航、碰撞或存档契约。
