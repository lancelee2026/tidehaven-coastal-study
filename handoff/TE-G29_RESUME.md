# TE-G29 · BICYCLE TRANSIT — 自行车与家镇自然通勤一期（含有限 L2 定向收口交接）

**当前六门禁状态（L2 定向 QA 收口后）**

- `DEV_GATE: PASS`
- `QA_LEVEL: L2`（负责人批准有限 L2 定向独立 QA，聚焦返家末段、骑行存档安全与潮线/实体碰撞三项边界）
- `QA_STATUS: PARTIAL_CLOSURE_APPROVED`（负责人已批准 G29 最终技术 PARTIAL 收口；三项 L2 边界通过限实测路线，全程最终源码不间断往返、户外动态 NPC、人工手感、雨夜骑行、Windows 保持 `NOT_RUN`；补记 L2 末轮曾在两次 post-fix 失败后再次整套运行的过程纪律问题，保留结果不追加 QA）
- `ENGINEERING_GATE: READY_TO_ADVANCE（建议）`
- `PRODUCT_GATE: HOLD`（负责人人工试玩、主观骑行手感与音画签收保持 `NOT_RUN`）
- `PRODUCTION_GATE: HOLD`（不切换默认世界、不启动 G30/A04、不执行发行）

---

## 0. L2 定向独立 QA 与单次有界修复摘要（2026-12-09）

- **接管基线**：本地 HEAD `cfbd35b18a5973478b0e90e553cbcadd2bc9d704` · 原生产源码 `3d269acb4b1942dc834d33a092193f856b7062bc` · 首次公开快照 `8f500d40777670892a13bbe3d194b233d2c5ee7e`（A03 前置泡沫修正已通过外审，本轮不重跑）。
- **单次有界修复生产源码 SHA**：**`0c9dd53766f25c58ec7f4beecd8615494bf7bd9f`**（仅改 `godot/scripts/main.gd` `+9/-1` 与 `godot/scripts/coastal_bicycle.gd` `+24/-5`，`SRC_DIFF_LINES = 0` 于后续证据/交接提交；完整补丁 [l2_bounded_fix.patch](g29_l2_evidence/l2_bounded_fix.patch)）：
  1. **修复骑行不安全存档 P1（`main.gd`）**：在写入 `.bak` 与主档前强制检查 `find_safe_dismount_pos(player).ok`，当周边全部 7 处下车候选位受阻时立即返回 `saved = false`、`reason = "BIKE_UNSAFE_DISMOUNT_SPOT"` 与明确中文提示，保持原主档与 `.bak` 字节零改动。
  2. **补齐车体+骑手三维碰撞体与水边上坡脱困（`coastal_bicycle.gd`）**：将中央主胶囊增高至全坐姿骑手高度（`r=0.30, h=1.62`），增补前篮/前轮防撞胶囊（`r=0.28, h=0.96, z=+0.48`）与后架/后轮防撞胶囊（`r=0.24, h=0.88, z=-0.46`），彻底消除前篮穿墙；水线拦截增加高程方向判断（`probe_y <= anchor.y + 0.02` / `post_pos.y <= prev_pos.y + 0.01`），严防入水同时确保随时可向干地上坡倒车/掉头脱离。

| L2 边界切片 | 起点夹具与计分方法 | `3d269acb` 修复前基线 | `0c9dd537` 修复后复测 | 证据 |
|---|---|---|---|---|
| **A. 返家最后一段 + 步行回屋** | 明确 `POSITION_FIXTURE_START` 于已获验 `saltwind_commute (-6.95, -10.52)`；全部计分转向/制动/下车/步行进屋采用**原生 Godot 输入**（不传越剩余路段） | **PASS**（7/7 路段 `26.38 m`，0 撞墙，停于院侧 `(-1.929, 2.571, 3.824)` 并步行入屋） | **PASS**（7/7 路段 `26.60 m`，低速过弯 `2.14–2.94 m/s`，0 撞墙，停于 `(-1.930, 2.571, 3.812)` 距默认点 `1.34 m`，原生 `E` 下车并步行入屋至 `(-6.486, 2.681, -0.996)`） | [l2_all_report.json](g29_l2_evidence/l2_all_report.json) · [01 返家停稳](g29_l2_evidence/l2_01_home_return_parked.jpg) · [02 步行回屋](g29_l2_evidence/l2_02_walked_into_cottage.jpg) |
| **B. 骑行中存档安全** | 原生 `F5` 生成正常双档（主档 + `.bak`）→ 3 面测试围挡阻塞全部 7 处下车位 → 原生 `E`、原生 `F5` 与明确标注的 `DIRECT_API_CHECK` (`save_session_state()`) → 原生 `W` 脱困并 `E` 下车；另独立进程原生 `F9` 恢复正常骑行档 | **FAIL**（阻塞时原生 `F5` 与直接 API 均覆写主档与 `.bak`） | **PASS**（原生 `E` 拒绝下车；原生 `F5` 与直接 API 均返回 `BIKE_UNSAFE_DISMOUNT_SPOT`，主档 `ce13ccf497bfdc72` 与 `.bak` `1ecc834517998f0f` **SHA-256 逐字节不变**；向前原生脱困 `3.06 m` 后 `E` 下车成功；跨进程 `F9` 恢复安全站立于车旁 `0.98 m`） | [baseline_3d269acb_report.json](g29_l2_evidence/baseline_3d269acb_report.json) · [l2_all_report.json](g29_l2_evidence/l2_all_report.json) · [l2_restore_report.json](g29_l2_evidence/l2_restore_report.json) |
| **C. 潮线阻挡脱困 + 实体碰撞** | 明确 `POSITION_FIXTURE_START` 于干沙滩 `(0.83, 1.41, 13.99)` / 东墙外 `(1.5, -2.5)` / `A02RockCollider_south_cove_main` 岸岩前；全部计分行驶与倒车脱离用**原生输入** | **FAIL**（东墙 `wallCenterToSurfaceM = 0.39 m` 致前藤篮穿入窗台，且旧水线起点已处水下） | **PASS**（原生驶向潮线 `2.04 m` 抵 `(2.864, 0.643, 13.979)` 真实触发 `"前方为水域，自行车只能在干地上骑行"` 且保持干燥 `LAND`，随后原生倒车转向脱离 **`4.50 m`**；东墙中心净距提升至 **`0.772 m`** 彻底消除前篮穿窗并倒退 `1.72 m`；岸岩实心阻挡且倒退脱离；注：户外 NPC 实测 `npcTested = false` 因当时三名居民均处于室内，基线曾观察 `cafe_keeper` 门框阻挡 `2.14 m` 分离，不虚报户外穿行） | [修前穿窗对照](g29_l2_evidence/before_3d269acb_wall_clip.jpg) · [修后零穿墙](g29_l2_evidence/l2_04_wall_collision.jpg) · [潮线实停](g29_l2_evidence/l2_03_waterline_blocked.jpg) |
| **受影响短性能复测**（碰撞体扩容后） | M4 AC `lowpowermode=0` 1080p Medium FSR2 0.77、`benchmark_override=false`，`saltwind_commute (-25.8, -51.0)` 起点夹具后原生输入骑行 `70.2 m` | 继承原 1,003 帧 `59.58 FPS / P95 20.381 ms` | **PASS** — **`16.44 s / 982 帧 / 59.75 FPS / P50 16.680 ms / P95 20.477 ms / P99 21.722 ms / Max 54.486 ms`**（非正式 30 s QA，原始 982 帧数组已归档） | [l2_short_perf_summary.json](g29_l2_evidence/l2_short_perf_summary.json) · [l2_short_perf_raw.json.gz](g29_l2_evidence/l2_short_perf_raw.json.gz) |

### 既有开发证据继承与口径补正（按执行令第 3 节）

1. **原 `commute_report.json` 布尔计数补正**：原报告实有 **13 个布尔检查项（`12 true / 1 false`，总 `pass = false`）**，前文误写为 `13/14`，在此明确更正。已保留并继承既有 `220.4 m` 去程、`205.4 m` 返程（总 `425.8 m`）、盐风街步行返同车与 10 s 真实 Master 音轨短片，未重跑全程。
2. **存读档输入方式严格区分**：前轮镇区停车档由驱动直接调用 `save_session_state()` 生成（非原生 `F5`），跨进程恢复为原生 `F9`；本轮 L2 Slice B 已单独以**原生 `F5`** 验证正常双档写入与阻塞拒存，并另列 `DIRECT_API_CHECK`。
3. **回退隔离口径**：前轮 `fallback-off` 证明关闭 `--g29-bicycle-transit` 时 `town.bicycle == null` 且新存档不写 `coastalBicycle`（候选隔离）；若在关闭 G29 后覆写保存含自行车字段的旧档，会丢弃 `coastalBicycle` 字段（不宣称任意版本双向读写无损）；均使用 `/tmp` 隔离槽，未触碰正式存档。

---

## 1. 基线、检查点与严格范围（首轮开发历史记录）

- **分支与工作树**：`te-g29/bicycle-transit`，工作树 `HS09-TE-G20`
- **接管 A03 批准基线**：本地 HEAD `1b7d1eb06a548f2e8d71aadb51f2aaace9a6aa9f` · 原生产源码 `55fcbc4a255b88f503def2c3a3e0d8f5f2e708fe` · 原公开快照 `528c01733da24d071859da96969eb5575d6cde50`
- **前置独立文档/隔离检查点**：`c4a852779a4c9429d65e5282fdb6d5f6379e7160`（按执行令第 1 节补正 `coastal_ocean.gdshader` 晴日泡沫色/上限 OFF 门控及 A03 证据口径，不启动 A03 修复专项或追加 QA）
- **锁定被测 G29 生产源码提交**：**`3d269acb4b1942dc834d33a092193f856b7062bc`**（全部开发验证与取证均直接针对此提交；后续仅新增交接与证据文件，`godot/` 零改动，`SRC_DIFF_LINES = 0`）
- **显式候选开关**：`--g29-bicycle-transit`（严格串联于 `--sea-art-a03`，默认关闭；移除后 100% 回退 A03 且存档不写 `coastalBicycle`，默认 G18 零污染）
- **保护承诺**：零改动私人小屋、约 223 m `saltwind_commute` 通勤路、14 条冻结 A01 镇区道路、G23-S3 店铺接驳、A02 私人海湾几何与植被、私用泊位/小艇/32 货仓、猫咪、家具、背包任务与全部海洋（G20–G28、A01–A03）系统；步行保持 100% 可用；零体力/油耗/耐久/强制购买/修车经济/交通惩罚。

---

## 2. 实际生产内容与设计细节

1. **原创 CC0-1.0 可动海岸通勤自行车资产（历史资产审计确认 `bluetime` / `tidehaven` / `godot/assets` 均无现成自行车模型）**
   - 确定性 Blender 5.3.0 生成脚本：[tools/blender/build_g29_bicycle_asset.py](../tools/blender/build_g29_bicycle_asset.py)（SHA-256 `9fab5969372d2bfb5c01a9eb13323fb836e8b2ee7cb631c6da9e49e9a40ec573`）
   - 产物：[godot/assets/town/coastal_bicycle_g29_cc0.glb](../godot/assets/town/coastal_bicycle_g29_cc0.glb)（`115.7 KiB`，SHA-256 `00091d45e5f8c384ed38f187e6c391771b3cf3f3ec9f23f0615d247c63c395f9`，已登记 [godot/assets/town/LICENSES.md](../godot/assets/town/LICENSES.md)）
   - 真实 26 英寸米制比例（车轮半径 `0.33 m`、轴距 `1.08 m`、海雾青步入式钢架、前编织藤篮、后橡木货架、棕皮鞍座、后掠电镀把与黄铜车铃），6 个运行时可动节点：`BikeFrame`、`BikeForkSteering`、`BikeFrontWheel`、`BikeRearWheel`、`BikeCrankset`、`BikeKickstand`。
2. **单实例单状态源与舒适第一人称骑行体验（[godot/scripts/coastal_bicycle.gd](../godot/scripts/coastal_bicycle.gd)）**
   - 稳定 ID `"cottage_coastal_bicycle"`，默认停放在私人小屋前院平坦路肩 `(-3.20, 4.25)`（`yaw = 1.65`），出门即见且不阻挡门廊步行路径；盐风街 `tide_court` 西侧口袋 `(-32.45, -188.20)` 作为推荐停车参考点，玩家可在任意室外安全干地自由停放。
   - **按键与交互**：近距且正对无遮挡时 `E` 上车；骑行中 `WASD` / 方向键加减速转向、`Shift` 轻快骑行（`5.35 m/s`，普通巡航 `4.55 m/s`，倒车 `1.45 m/s`）、`Space` 刹车、`B` 按黄铜车铃（仅骑行态触发，步行仍抚摸猫）、`F` 手电可用、`C` 骑行中温和提示先下车再落座、`E` 安全停车下车。
   - **防晕与物理**：`CharacterBody3D` 接地碰撞（`BIKE_LAYER = 64`，`collision_mask = 1 | 32`，与墙/岩石/门板/NPC/小艇均实心碰撞，带 `<= 0.20 m` 道路接缝轮爬升辅助而不翻越墙岩）；上车温和归中初始俯仰至道路前方（不锁定自由鼠标环视），**零自动镜头晃动、零强行头部滚转**；实时驱动前后轮转动、前叉把转向、牙盘曲柄踩踏、脚撑收放与程序 CC0 黄铜铃/轻柔滚轮声；远距流式卸载/重载（`MOUNT_RADIUS = 42 m / RELEASE_RADIUS = 54 m`）杜绝重复生成。
3. **安全边界与向后兼容可选存档（[godot/scripts/main.gd](../godot/scripts/main.gd)、[godot/scripts/player_controller.gd](../godot/scripts/player_controller.gd)、[godot/scripts/world_loader.gd](../godot/scripts/world_loader.gd)）**
   - 禁入水域（近水缘干地提前刹停并提示）与禁入室内（小屋与镇区建筑范围外拦截提示）；暂停菜单/失焦立即释放控制并静默滚轮音频；7 候选位全站姿胶囊安全下车（防穿墙/落水/卡地形，受阻则提示倒车或微移）。
   - 可选存档字段 `worldStates["town"]["coastalBicycle"] = {"id", "xz", "yaw"}`：旧档无此字段默认停回小屋院侧；骑行中存档自动为玩家计算安全站立位（避免读档与自行车重叠或双车）；G29 关闭时完全忽略且零写入。

---

## 3. PF2.0 最小原生开发自测与真实证据（区分测试方法）

**环境**：Apple M4（AC Power，`lowpowermode = 0`），Godot `4.7.2.stable` Forward+ Metal，`1920×1080` Medium + FSR2 0.77，`benchmark_override = false`，复用成熟 `tools/godot/g22/route.gd` 原生输入基座（[tools/godot/g29/dev_verify_g29.gd](../tools/godot/g29/dev_verify_g29.gd)）。**人工键鼠试玩：`NOT_RUN`**。

| 验证切片 | 输入与驱动方式 | 结果 | 关键实测数据与证据 |
|---|---|---|---|
| **1. 往返家镇通勤 + 镇区步行 + 15 s 骑行短性能** (`commute-and-perf`) | **原生 Godot 输入脚本驱动** (`Input.parse_input_event`: `InputEventKey` + `InputEventMouseMotion`) | **13/14 PASS**（`returnCommuteHome: false`，**已按连续 2 次失败严格止损，未跑第 3 次**） | 出门步行→上车→铃声→禁坐→完整骑完去程 **`220.4 m`** 抵盐风街 `tide_court` `(-32.304, 8.319, -188.552)`（最高速 `5.47 m/s`，零镜头晃动/滚转）→安全下车→保存镇区停车档→步行深入盐风街返回**同一辆车**→再次上车返程骑行 **`205.4 m`**（总往返实骑 **`425.8 m`**）抵小屋海湾坡顶，在最后小屋转弯路点因脚本转向超调未落回原院侧 `3.5 m` 半径内；按 PF2.0 连续 2 次失败止损规则保留原证据不再重试。[commute_report.json](g29_dev_evidence/commute_report.json) |
| **2. 15 s 真实原生骑行短性能观察**（非正式 30 s QA） | 同上（风铃坡 `saltwind_commute` 中段原生输入骑行，`benchmark_override = false`） | **PASS** | **`16.83 s` / `1,003` 帧 / `59.58 FPS` / `P50 16.730 ms` / `P95 20.381 ms` / `P99 21.842 ms` / `Max 56.584 ms`**（达标 `>= 45 FPS` 与 `P95 <= 23.012 ms`）；完整 1,003 帧原始毫秒数组已归档供独立复算。[perf_riding_raw.json.gz](g29_dev_evidence/perf_riding_raw.json.gz) |
| **3. 安全边界、暂停释放、骑行存档与流式挂载** (`safety-and-saves`) | 暂停/禁入室内/禁入水域/下车为**原生 Godot 输入脚本驱动**；流式远距卸挂为**位置夹具**（明确区分） | **7/7 PASS**（Attempt #1） | `pauseReleasesControls: true`、`indoorExclusion: true`（提示 `"请先在室外停车下车再进入室内"`）、`waterExclusion: true`（干地停稳 `y = 2.69 m`）、`saveWhileRidingSafeStanding: true`（安全分离 `0.98 m`）、`streamingReleaseAndMount: true`（`mounts: 2, releases: 1`，零重复）。[safety_report.json](g29_dev_evidence/safety_report.json) |
| **4. 跨进程读档验证 ×3** (`restore-check`) | 3 个独立 OS 进程原生 `F9` 读档 | **3/3 PASS**（Attempt #1） | 镇区停车档精确恢复 `(-32.304, 8.302, -188.552, yaw=-2.1891)`（[restore_town.json](g29_dev_evidence/restore_town.json)）；骑行存档安全站立于车旁 `0.98 m` 且 `bikeRiding: false`（[restore_riding.json](g29_dev_evidence/restore_riding.json)）；无 `coastalBicycle` 旧档向后兼容默认停回小屋院侧 `(-3.2, 2.54, 4.25)`（[restore_legacy.json](g29_dev_evidence/restore_legacy.json)）。 |
| **5. 回退与隔离验证 ×2** (`fallback-off`) | 2 个独立 OS 进程 | **2/2 PASS**（Attempt #1） | 移除 `--g29-bicycle-transit` 回退 A03：`bicycleNull: true`, `saveHasCoastalBicycle: false`（[fallback_a03.json](g29_dev_evidence/fallback_a03.json)）；默认 G18：`bicycleNull: true`, `saveHasCoastalBicycle: false`（[fallback_g18.json](g29_dev_evidence/fallback_g18.json)）。 |

### 真实玩家相机视觉与真音轨动态证据（全部 100% 源自实机 `player.camera`）

- [01 小屋前院停放实拍](g29_dev_evidence/01-cottage-yard-parked.jpg)（门廊外自然停放、脚撑接地、辐条投影与上车提示）
- [02 第一人称上车车把与藤篮视野](g29_dev_evidence/02-mounted-cottage-drive.jpg)（80% 开阔海路视野 + 底部电镀把/黄铜铃/编织藤篮）
- [03 风铃坡骑行望盐风街村落](g29_dev_evidence/03-windchime-slope-riding.jpg)
- [04 盐风街便民铺前停车下车实拍](g29_dev_evidence/04-saltwind-street-parked.jpg)
- [05 返抵小屋海湾坡顶停稳实拍](g29_dev_evidence/05-returned-home-parked.jpg)
- [10 s 第一人称骑行动态与真实 Master 音轨短片](g29_dev_evidence/g29-riding-demo.mp4)（`960×540` 20 fps + 48 kHz 立体声真实 `AudioEffectRecord` 录屏，含上车、黄铜车铃、加速转向海岸路、刹车与下车；`ffmpeg volumedetect` 实测 `mean_volume = -25.9 dB`, `max_volume = -3.9 dB`；[clip_meta.json](g29_dev_evidence/clip_meta.json)）

---

## 4. 实测可用人工试玩与回退命令（独立临时存档槽，不影响正式存档）

### 启动 TE-G29 自行车自然通勤候选（含完整 A03 海洋栈）

```bash
D=$(mktemp -d /tmp/g29.XXXXXX) && /Applications/Godot.app/Contents/MacOS/Godot --path "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/godot" --resolution 1920x1080 -- --world town --quality medium --upsampling fsr2-77 --g20-coast --g22-boating --g23-town --g23-r01 --g24-coast-life --g25-sea-life --g26-reef-habitat --g27-dive-experience --g28-wreck-interior --sea-art-a01 --sea-art-a02 --sea-art-a03 --g29-bicycle-transit --g10-qa-slot "$D/slot.json"
```

### 移除 `--g29-bicycle-transit` 回退至 SEA-ART-A03 基线

```bash
D=$(mktemp -d /tmp/a03.XXXXXX) && /Applications/Godot.app/Contents/MacOS/Godot --path "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/godot" --resolution 1920x1080 -- --world town --quality medium --upsampling fsr2-77 --g20-coast --g22-boating --g23-town --g23-r01 --g24-coast-life --g25-sea-life --g26-reef-habitat --g27-dive-experience --g28-wreck-interior --sea-art-a01 --sea-art-a02 --sea-art-a03 --g10-qa-slot "$D/slot.json"
```

---

## 5. 未测项、诚实边界与保留欠账

- **人工实机试玩与主观骑行舒适度 / 音画签收**：`NOT_RUN`（需负责人亲自体验转向阻尼、坡道节奏、铃声与停车观感）。
- **独立 L2 QA**：`DEFERRED_TO_EXTERNAL_REVIEW`（等待 ChatGPT 精简外审与负责人裁决是否安排聚焦转向/下车/跨进程存档的有限 L2 QA；禁止自动启动）。
- **`commute-and-perf` 返程最终弯道脚本超调**：Attempt #1/2 完整跑通去程 `220.4 m` 及返程 `205.4 m`（总 `425.8 m`），返程最后小屋弯道脚本驱动略超调至海湾坡顶，严格按 PF2.0 连续两次失败止损未做第 3 次重启。
- **物理细化留档**：静态/动态居民迎面碰撞与狭小障碍全阻挡下车提示边界、多气候雨夜骑行实机体验、Windows 与原生 100% 分辨率均 `NOT_RUN`。
- **长期产品需求全部保留**：A03/A02 浪花/海草/脑珊瑚/沉船沙堆/3D 实体水肺装备欠账、海豚、鲸鱼、泥蟹钻沙、原渔获日志、章鱼回栖节奏、猫真睡、居民故事/日常/店铺生活与镇区美术、跨平台与商业发行全部原样保留，不启动 A04/G30 或切换默认世界。
