# TE-G05 正式审计报告 · 微型海边生活闭环、猫咪 P0 修复与 Web 自主发行可行性

- **状态**：`READY_FOR_OWNER_REVIEW`（整体 `G1 / G2 / G3` 维持 `PARTIAL`；最终审美、猫咪动画签收与发行路径拍板归负责人）
- **开发工作树与分支**：`/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G05` · 分支 `te-g05/life-loop-web`
- **基线提交**：TE-G04 本地 `6e95fede7721ccdf15c907cba00fc32ac595e238` / 公开 `d121f6fdcdc02ca765d2766edb783aaa8d3dda4d`
- **预登记基线**：[TE-G05-PREREGISTRATION.md](./TE-G05-PREREGISTRATION.md)（提交 `75f0af6`，所有代码变更前冻结门禁）
- **锁定引擎**：`Godot Engine v4.7.2.stable.official.ed1daf0bf`
  - 原生桌面主线：`Forward+ (Metal 4.0)`，硬件 `Apple M4 (Apple9)`，全程 `pmset -g therm` 无降频记录
  - W0 Web 实测：`Compatibility (WebGL2)` 单线程导出，真实 `Google Chrome 158.0.8127.89`（macOS arm64），本地 HTTP `127.0.0.1:4215`
- **未触碰冻结资产**：`HS09-TE-G04`、`HS09-TE-G03`、`HS09-TE-G02`、`HS09-TE-G01`、冻结 Web 端口 `4207–4214`、`web/` 只读源码、Blender 历史源脚本；未启动 `G06`、完整小镇、NPC 对话/任务系统、多人联机、真实支付或对外 Cloudflare 部署。

---

## 1. 总览与三项核心结论

1. **W0 Web 自主发行早期可行性裁决：`WEB_LIMITED`**（详报告见 [TE-G05-W0-WEB-FEASIBILITY.md](./TE-G05-W0-WEB-FEASIBILITY.md) 与原始数据 [TE-G05-W0-WEB-DATA.json](./TE-G05-W0-WEB-DATA.json)）。
   - **已验证能力**：真实 Godot 4.7.2 单线程 WebGL2 导出可在 Chrome 158 完整运行全部 5 个自定义 Shader（海洋、海岸地表、3D 雨、雨窗、7 舌壁炉）、32 骨 9 动画狸花猫、WebAudio 与 `IndexedDB` 刷新后存档恢复（`Page.reload()` `savedOk=true, loadedAfterPageReload=true, weatherRestoredOvercast=true`）。
   - **限制原因（为何不替代原生）**：未裁剪整包 `.pck` 达 `118.86 MiB`（`126.55 MiB` 总 gzip，超 Cloudflare Pages `25 MiB` 单文件上限 `4.75×`），20 Mbps 限速冷启耗时 `59.97 s`（参考上限 `45 s`）；720p 中档 60 s 平均 `38.78 fps` 但帧耗时长尾偏高（`p95=57.6 ms, max=1,525.5 ms`）；白天室内在无离线烘焙 `LightmapGI` 时出现严重暗部塌陷（Godot 4.7.2 `LightmapGI.bake()` 仅限 Editor UI 且需静态网格 UV2 预处理，在 W0 90 分钟预算内如实标为 `PARTIAL/NOT_BAKED`，严禁自研 Web GI）；且未加密 Web `.pck` 存在 BlenderKit Royalty-Free 资产被前端拆包提取的合规风险。
   - **架构建议**：维持 **原生桌面版（macOS / Windows）经 Cloudflare Pages + R2 + 发卡平台自主发行** 为主线，Web 仅作为未来瘦身 Demo/试玩渠道（待贴图去重裁剪、Editor 离线 `LightmapGI` 烘焙与 Web-safe CC0 动物角色替换后重启评估）。
2. **G05-A 首个真实可玩的微型海边生活闭环（`3/3` 连续端到端闭环 `PASS`）**：
   - 在现有海边小屋潮间带海滩与海边杂货铺之间打通 **岸边拾取（12 个潮间带收集物，3 类：扇贝壳/海螺/海玻璃，明示为岸边拾取而非浮潜捕捞）→ 显式路牌切场至海边杂货铺（绝不伪称无缝完整小镇）→ 杂货铺中文兑换柜台（严格原子扣减与资源不足拒兑）→ 返回小屋真实所有权摆放（含灯具 + 2 件非灯具装饰品 `shared_cove_aspidistra` / `shared_cove_stoneware`）→ 夜间使用/开关灯/回收复放 → 原子 `schemaVersion: 2` 存档恢复（含 G04 v1 迁移备份与损坏存档安全自愈）**。
   - 生产模式默认彻底关闭无限刷物测试快捷键（`productionDevToolsDisabled=true`，仅 `--dev-tools` 开发参数启用），统一中文准星提示与键位（`E/I/Z/Q/G/R/H/C/F/Esc`），UI 打开时阻断场景输入。
3. **G05-B 猫咪 P0 姿态修复、语义解耦与有限 `ENG-13` 阴影预算（夜间 `1080p Medium` 从 `48.80 fps` 跃升至 `57.14 fps`）**：
   - 修复 G04 猫咪 `sleep`/`rest`/`stand_up` 躯干滚转扭曲（移除 `roll_Y = +14°`）与疑似悬浮问题，Blender 逐关键帧校验四爪接地（`min_z ≈ 0.000`, 运行期 `y = 2.68 m`）；新增抚摸真实物理射线隔墙遮挡（`OCCLUDED` by `CottageWallColliders`）、平滑转向（无瞬移扭头）、家具语义标签解耦（移除 `window_bench`/`living_sofa` 硬编码）、地板摆放物物理碰撞兼容与玩家自购灯具天气切换保护。
   - 在严格保留猫咪于太阳、主吊灯、阅读灯、门廊灯、壁炉及全部玩家灯具下真实阴影的前提下，实施有限 `ENG-13` 阴影预算（`cottage_dining` 与 `cottage_porch` 吊灯由 6 面 `OmniLight3D` 转为 1 面下照宽角 `SpotLight3D`、`cottage_bedside` 作用半径收束至卧室内 `3.9 m`），使 `1080p Medium` 雨夜全灯壁炉 60 s 平均 Draw Calls 从 `2,561.26` 降至 `1,940.44`（**-24.2%**），帧率从 `48.80 fps` 提升至 **`57.14 fps`**（`+8.34 fps`, `wallMs p95` `22.32 → 19.02 ms`）。
   - **诚实保留审美未签收**：低视角实拍确认 `sleep`/`rest` 扭曲与悬浮已消除，但受限于原 32 骨 IK 几何约束，腹部仍呈轻度伏卧弓起而非完全贴地蜷缩，且壁炉逆光夜拍下猫体轮廓偏暗；因此严格保持 `TE-G04-CAT` 为 `READY_FOR_OWNER_REVIEW`，由负责人最终签收。

---

## 2. 预登记门禁逐项核验（`W0-01..07` & `G05-01..10`）

### 2.1 W0 · Web 早期可行性门禁（`W0-01..07`）

| 门禁 ID | 结论 | 实测数据与证据路径 |
|---|---|---|
| `W0-01` | **PASS** | 真实 Godot `4.7.2-stable` 单线程 WebGL2 导出 `dist/web-te-g05/`，本地 gzip HTTP `127.0.0.1:4215`，真实 `Chrome 158.0.8127.89` 加载渲染（零桌面图冒充），见 [TE-G05-W0-WEB-DATA.json](./TE-G05-W0-WEB-DATA.json)。 |
| `W0-02` | **PARTIAL** | A（原生 Forward+）vs B（Web 无烘焙 Compatibility）同机位双曝光实拍完成，见 [03-w0-native-vs-chrome-webgl2.jpg](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te-g05/03-w0-native-vs-chrome-webgl2.jpg)；C（离线 `LightmapGI`）因 Godot 4.7.2 无 GDScript `bake()` API 且缺静态网格 UV2，超出 W0 预算如实标 `PARTIAL/NOT_BAKED`。 |
| `W0-03` | **PARTIAL** | 5 自定义 Shader、玻璃、海洋、雨窗、壁炉、32 骨猫、物理行走、WebAudio 解锁均在 Chrome 通过；自动化脚本 `move_table_lamp` 因旧灯具 ID 命名不匹配返回 `ok: false`（已在 W0 报告如实记录）。 |
| `W0-04` | **FAIL (超参考阈值)** | 包体：`.pck = 118.86 MiB`（磁盘）/ `116.80 MiB`（gzip），总计 `156.87 MiB` 磁盘 / `126.55 MiB` gzip（> 80 MiB）；20 Mbps 限速冷启 `59.97 s`（> 45 s），热重载 `9.62 s`；720p Med 60 s `38.78 fps` 但 `p95=57.6 ms`（> 40 ms，尖峰 `1,525.5 ms`）；1080p Med `33.43 fps`；IndexedDB 刷新恢复 **PASS**；Safari/Windows/移动 `NOT_RUN`。 |
| `W0-05` | **PASS (风险透明)** | 对 `index.pck` 做 564 条目完整目录审计：含 `0` 个 `.glb/.gltf/.blend` 文件，猫为编译态 `.scn`（`681.8 KiB`）+ `.ctex`（`987 KiB`），但 GDPC v4 未加密在 Web 端易被提取；如实标明 BlenderKit Royalty-Free 合规边界，绝不宣称“打包即必然合规”。 |
| `W0-06` | **PASS** | 在 [TE-G05-W0-WEB-FEASIBILITY.md](./TE-G05-W0-WEB-FEASIBILITY.md) 完成 Cloudflare Pages（核实 `25 MiB` 上限）+ R2 大文件/CORS/版本号分发 + 发卡平台授权 API 架构设计（仅设计，未部署、未付费）。 |
| `W0-07` | **PASS** | 依据实测输出明确三选一裁决：**`WEB_LIMITED`**。 |

### 2.2 G05-A · 微型海边生活闭环门禁（`G05-01..05`）

| 门禁 ID | 结论 | 脱离仓库 `.app` 实测证据（[TE-G05-VERIFY.json](./TE-G05-VERIFY.json)） |
|---|---|---|
| `G05-01` | **PASS** | `shore_foraging.gd` 在小屋潮间带布置 `12` 处可拾取收集物（3 类：扇贝壳/海螺/海玻璃），明示为岸边拾取；拾取触发提示与 `forage_pickup.wav`（`CC0-1.0` 原创合成），拒绝重复拾取同实例（3/3 `duplicateForageRejected=true`），支持跨日/潮汐刷新接口。 |
| `G05-02` | **PASS** | `items_catalog.json` 数据驱动定义稳定 `item_id`、图标、中文名、堆叠、兑换值、支撑面与许可；`items_contract.json` 升至 `v1.1.0`，新增 2 件非灯具可摆放装饰品（`shared_cove_aspidistra` 海湾盆栽、`shared_cove_stoneware` 粗陶手冲杯）并与既有正式灯具统一复用 `LuminaireSystem`；生产模式关闭无限刷物（`productionDevToolsDisabled=true`，3/3 `prodGuardOk=true`）。 |
| `G05-03` | **PASS** | 小屋海滩入口放置中文路牌（显式按 `E` 切至海边杂货铺，绝不伪称无缝完整小镇），杂货铺内设中文兑换柜台（`3` 壳值换装饰品、`5` 壳值换台灯/`3` 壳值换蜂蜡烛），精准高面额优先找零，资源不足严格拒兑（3/3 `insufficientTradeRejected=true`），成功原子扣减并播放 `trade_chime.wav`。 |
| `G05-04` | **PASS** | 合法摆放才扣背包，非法落点绝不扣减（3/3 `illegalPlaceNoDeduct=true`）；回收恢复同一实例与属性（3/3 `reclaimSameInstanceRestored=true`）；统一准星提示与无冲突键位（`E/I/Z/Q/G/R/H/C/F/Esc`），UI 打开阻断场景输入；`user://tidehaven_save_v2.json` 原子写入（`.tmp` + rename + `.bak`），自动兼容迁移 G04 v1 存档并验证损坏存档安全自愈（3/3 `corruptSaveRecovered=true`）。 |
| `G05-05` | **PASS** | 新档连续跑通 **3/3 完整闭环**（Cycle 1：`offer_coastal_plant + offer_table_lamp`；Cycle 2：`offer_stoneware_cup + offer_table_lamp`；Cycle 3：`offer_coastal_plant + offer_beeswax_candle`），跨场景背包一致、重启精确还原、天气切换不改动玩家灯具开关、猫咪全程存活。 |

### 2.3 G05-B · 猫咪修正、语义解耦与环境有限收口门禁（`G05-06..10`）

| 门禁 ID | 结论 | 实测证据与诚实边界 |
|---|---|---|
| `G05-06` | **PASS (P0 修复) / 审美待签收** | `tools/godot/fetch_and_build_cat_asset.py` 移除 `sleep` 躯干 `roll_Y = +14°` 扭曲并自动校平四爪接地（`min_z ≈ 0.000`）；低视角 5 机位实拍见 [02-g05-cat-fixed-poses-low-angle.jpg](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te-g05/02-g05-cat-fixed-poses-low-angle.jpg) 与 [04-g05-cottage-night-lighting-and-eng13.jpg](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te-g05/04-g05-cottage-night-lighting-and-eng13.jpg)。诚实保留：`sleep`/`rest` 腹部轻度弓起与壁炉夜拍逆光偏暗，`TE-G04-CAT` 保持 `READY_FOR_OWNER_REVIEW`。 |
| `G05-07` | **PASS** | `cat_companion.gd:try_pet()` 新增 3D 物理射线遮挡检测，隔墙触发严格返回 `OCCLUDED`（`blocker="CottageWallColliders"`, `pettingWallOccludedRejected=true`），正面无遮挡放行（`pettingClearAccepted=true`）；新增平滑 Yaw 转向（`smoothTurnEngaged=true`）；诚实标注音频为原创 `CC0-1.0` 程序合成、第一人称抚摸手部 IK 暂缓。 |
| `G05-08` | **PASS** | `cottage_a87_phase1.json` 全部座椅添加通用 `semanticTags`（`allSeatsHaveSemanticTags=true`），`cat_companion.gd` 彻底移除 `window_bench`/`living_sofa` 硬编码；咖啡馆跨建筑回归通过（`cafeCrossBuildingReuse=true`, `catOnFloor=true`, `cafeCatLuma=0.4457`）；地面摆放物写入 `LAYER_WALLS\|LAYER_ITEMS` 物理碰撞体并与猫咪行进兼容（3/3 `floorColliderBlocksCat=true`；诚实注明静态 `NavigationRegion3D` 网格不随单件小道具实时重建，依赖物理滑动与脱困机制）。 |
| `G05-09` | **PASS** | 保留猫咪在太阳、餐厅吊灯、阅读灯、门廊灯、壁炉及全部玩家自购灯下的真实阴影；有限 `ENG-13` 阴影预算将 `1080p Med` 雨夜平均 Draw Calls 由 `2,561.26` 降至 `1,940.44`（**-24.2%**）；玩家自购灯具天气切换保持原开关态（3/3 `weatherPreservedOwnedLamp=true`）；6 次连续天气切换长尾如实记录（`switchCallMs 0.02–0.54 ms`，切换后 `p95 27.10–37.68 ms`，单帧峰值 `27.74–67.60 ms`）。 |
| `G05-10` | **PASS** | 同条件 Apple M4 60 s 压测全面达标（详见 §3，夜间性能大幅优于 G04）；G04 全量回归 100% 通过（[TE-G05-G04-REGRESSION.json](./TE-G05-G04-REGRESSION.json)）：12/12 猫交互、卧室/前门联动导航、9/9 摆放契约、门板常驻碰撞、壁炉零残光、5+2 轨音频、30 次重载零泄漏（VRAM `1231.5 → 1248.3 MB`）、独立 `.app` 脱离仓库启动全通（[TE-G05-STANDALONE-SMOKE.json](./TE-G05-STANDALONE-SMOKE.json)）。 |

---

## 3. 原生性能与 `ENG-13` 前后同条件对照（脱离仓库 `.app`，Apple M4 60 s 无竞争）

硬件：`Apple M4 (Apple9)`，Godot `4.7.2-stable` Forward+ (Metal 4.0)，`caffeinate -d -i`，全程 `pmset -g therm` 无热警告。**Metal GPU 计时器：`NOT_AVAILABLE`**（Godot 4.7 Metal API 返回 `0.0`）。

| 测试项（60 s 相同路径 `scripted_matched_tour`） | G04 基线 FPS / p95 / DC | G05 实测 FPS / p95 / DC | 变化与门禁判定 |
|---|---:|---:|---|
| `1920×1080` Medium · Cat ON · 晴天 (`day`) | `57.24 fps` / `18.44 ms` / `1,282.14 DC` | **`58.00 fps` / `18.64 ms` / `1,286.70 DC`** | `+0.76 fps`，p95 `+1.1%`（<= 110% 门禁 **PASS**），VRAM `1,697.3 MB` |
| `1920×1080` Medium · Cat ON · 雨夜壁炉全灯 (`night`) | `48.80 fps` / `22.32 ms` / `2,561.26 DC` | **`57.14 fps` / `19.02 ms` / `1,940.44 DC`** | **`+8.34 fps (+17.1%)`，p95 `-14.8%`，DC `-24.2%`（>= 45 fps 门禁 PASS）**，max `27.44 ms`（G04 `1,028.68 ms`） |
| `1280×720` High · Cat ON · 晴天 (`day`) | `57.84 fps` / `18.16 ms` / `1,277.80 DC` | **`57.86 fps` / `18.48 ms` / `1,288.86 DC`** | `+0.02 fps`，p95 `+1.8%`（<= 110% 门禁 **PASS**），VRAM `1,741.0 MB` |
| `1280×720` High · Cat ON · 雨夜壁炉全灯 (`night`) | `57.56 fps` / `19.18 ms` / `2,576.04 DC` | **`59.68 fps` / `17.52 ms` / `1,944.38 DC`** | **`+2.12 fps`，p95 `-8.7%`，DC `-24.5%`（接近 60 fps 上限）**，max `23.90 ms` |

> 原始 JSON：[TE-G05-PERF-1080P-MED-CAT-ON.json](./TE-G05-PERF-1080P-MED-CAT-ON.json) · [TE-G05-PERF-720P-HIGH-CAT-ON.json](./TE-G05-PERF-720P-HIGH-CAT-ON.json)。  
> **6 次连续天气切换长尾（`TE-G05-VERIFY.json`）**：`overcast → night → day → overcast → night → day`，单次 `set_weather()` 调用 `0.02–0.54 ms`，切后 34 帧 `wallMs p95 = 27.10–37.68 ms`、`max = 27.74–67.60 ms`（首切阴雨 `67.60 ms` 为反射探针重渲单帧尖峰）。

---

## 4. 代码规模、产物与资产许可诚实说明

- **Godot 源码总量（`wc -l` 实测）**：14 个 GDScript 共 `7,398` 行 + 5 个自定义 Shader 共 `505` 行 = **`7,903` 行**（新增 `inventory_system.gd` 251 行、`shore_foraging.gd` 332 行、`life_loop_ui.gd` 294 行、`g05_verify_runner.gd` 514 行）。
- **独立构建产物（仅本地 `dist/`，不推送公开仓）**：
  - macOS Universal `.app`：`dist/Tidehaven-TE-G05-macOS.app`（`281 MB`，已复制至 `/tmp/te-g05-detached-app/` 脱离源码仓库运行全部验证、压测与视频录制）。
  - Windows x86_64 `.exe`：`dist/Tidehaven-TE-G05-Windows.exe`（`223 MB`，导出成功，**Windows 运行态 `NOT_RUN`**）。
  - W0 Web 构建：`dist/web-te-g05/`（`156.87 MiB` 磁盘 / `126.55 MiB` gzip，本地 HTTP + Chrome 158 实测完成）。
- **资产与音频许可清单**：
  - 写实狸花猫：`BlenderKit Royalty-Free`（`Domestic cat (rigged)` by Paweł Wałasiewicz，原 `.blend` SHA-256 `db053bd3...` 与导出 `godot/assets/glb/cat_domestic_tabby.glb` **严格留在本地，绝不进入公开 GitHub 仓库**；公开分发前需按 W0-05 审计结论单独完成许可确认或替换为自研/CC0 动物资产）。
  - G05 新增音效：`godot/assets/audio/forage_pickup.wav`（`16,802 B`）与 `trade_chime.wav`（`25,622 B`），均由 `tools/godot/generate_g05_audio.py` 原创程序合成（`CC0-1.0`，非外部录音），详见 [g05_audio_licenses.json](../../godot/assets/audio/g05_audio_licenses.json)。
  - 既有海岸/猫咪音频与装饰模型：延续 G03/G04 `CC0-1.0` 音频及既有项目资产（`shared_cove_aspidistra`、`shared_cove_stoneware`、`shared_coastal_table_lamp`、`shared_beeswax_candle`）。
- **明确已知边界与保留未关闭项**：
  1. **`coexist` 场景资产范围声明**：回归截图与测试中的 `coexist` 为 **模块化 3 建筑共存**（`coastal_cafe_01 + coastal_grocery_01 + rendering_lab_01`，`isCottageActive=false`），**不是** 完整 A 系列海边小屋 + 咖啡馆 + 杂货铺同图共存。
  2. **UI 字体微小观察**：macOS 默认系统字体回退下，3D 场景 `Label3D` 中文标牌中“杂”字出现偶发缺字空白（显示为“前往海边 货铺”/“海边 货铺兑换柜台”），不影响功能，后续打包嵌入式 CJK 字体（如思源黑体子集）即可一并根治。
  3. **跨平台与硬件边界**：Windows / Safari / 低配核显 / 移动端均为 `NOT_RUN`；Godot 4.7.2 Metal 退出时仍存在底层 `1 ParticlesShaderRD + 7 Texture RID` 告警（运行期 30 次重载零泄漏已证实）。
  4. **严格保留全部历史未关闭项**：`TE-G04-CAT`（`READY_FOR_OWNER_REVIEW`，未签收）、`TE-G03-ART`（`READY_FOR_OWNER_REVIEW`）、`WET-01`（`OPEN`）、`PROP-07`（`OPEN`）、`ENG-12`（`OPEN`）、`ENG-13`（`OPEN`，已降 -24.2% DC，保留至多动物/多 NPC 阶段）、`GTM-OPT`（`OPEN`）及全部 `OUT-01..05 / PROP-01..15 / ARCH-01..03 / LGT-01..04 / ENG-01..11`。

---

## 5. 证据索引

- 独立报告：[TE-G05-W0-WEB-FEASIBILITY.md](./TE-G05-W0-WEB-FEASIBILITY.md) · [TE-G05-PREREGISTRATION.md](./TE-G05-PREREGISTRATION.md)
- 原始 JSON：[TE-G05-W0-WEB-DATA.json](./TE-G05-W0-WEB-DATA.json) · [TE-G05-STANDALONE-SMOKE.json](./TE-G05-STANDALONE-SMOKE.json) · [TE-G05-VERIFY.json](./TE-G05-VERIFY.json) · [TE-G05-G04-REGRESSION.json](./TE-G05-G04-REGRESSION.json) · [TE-G05-PERF-1080P-MED-CAT-ON.json](./TE-G05-PERF-1080P-MED-CAT-ON.json) · [TE-G05-PERF-720P-HIGH-CAT-ON.json](./TE-G05-PERF-720P-HIGH-CAT-ON.json) · [TE-G05-VIDEO-META.json](./TE-G05-VIDEO-META.json)
- 视觉与动态证据：[5 张精选审阅图集](../../handoff/screenshots/te-g05/INDEX.md) · [28 秒实机生活闭环与猫咪视频（8.2 MB）](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/videos/te-g05-life-loop-and-cat.mp4)
