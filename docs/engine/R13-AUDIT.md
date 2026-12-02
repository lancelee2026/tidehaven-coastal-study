# R13 · Tidehaven Engine 1.0 RC1 独立建筑生产验证审计报告

> **自评状态**：`READY_FOR_OWNER_REVIEW`（R13 独立建筑生产验证已完成，引擎整体维持 `PARTIAL`，不自动宣告 `PASS`，不启动 TE04 / N05，不解除全量正式美术冻结，由负责人及外审最终决策）。

---

## 1. 基线、冻结完整性与零引擎改动证明（F01）

- **冻结 RC1 候选基线**：本地提交 `cc645d8205fe057b1f5b04408591edc83ab73735`（公开快照 `2bebb014ffb332a6cebbe84b3e081cd21d96c9c3`）。
- **独立工作树 / 分支 / 端口**：`HS09-R13-GROCERY` / `te03/r13-grocery` / `http://127.0.0.1:4212`（`4211` N04 及 `4207–4210` 冻结历史入口均保持原样未改）。
- **预登记先于首次渲染**：验收预登记在首次烘焙或渲染 `coastal_grocery_01` 任何画面之前提交为独立提交 `d969c33`（[R13-PREREGISTRATION.md](R13-PREREGISTRATION.md)、[R13-PREREGISTRATION.json](R13-PREREGISTRATION.json)）。
- **前后哈希与 Diff 实证**：
  - [R13-FROZEN-HASHES.json](R13-FROZEN-HASHES.json) 记录全部 `70` 个冻结文件（`web/engine/*`、`web/vendor/*`、`tools/blender/bake_te02.py`、`generate_te03_sky.py`、`calibrate_te03.py`、历史验证脚本、`coastal_cafe_01.json`、`rendering_lab_01.json`、`coastal_town_01.json`、`web/assets/te01/*`、`web/assets/te03/*` 及全部 6 组历史 `lab*/cafe*` 烘焙包）。
  - 交付前复验结果（[R13-REGRESSION-F09.json](R13-REGRESSION-F09.json)）：**`70/70` 文件 SHA-256 逐字节一致**（`sha256Mismatches: []`），`git diff cc645d8205fe057b1f5b04408591edc83ab73735 -- <all frozen paths>` 输出 **`0` 字节**。
  - `web/worlds/transport.json` 仅在末尾追加 `coastal_grocery_01` 键，原有 `rendering_lab_01` 与 `coastal_cafe_01` 零改动。

---

## 2. 本轮真实暴露的 RC1 冻结边界与管线阻断（未修改引擎、如实记录）

在不修改任何冻结代码的前提下，独立生产 `coastal_grocery_01` 真实暴露出 **3 项 RC1 接口/管线限制** 与 **1 项材质物理偏差**（均已登记至 [QUALITY_BACKLOG.md](../../art/QUALITY_BACKLOG.md)）：

| 编号 | 所在冻结位置 | 真实阻断 / 现象 | 最小复现 | 本轮合规处置 |
|---|---|---|---|---|
| **ENG-06** | `web/engine/start.js:13` | `WORLD_FILES` 硬编码 `{lab, cafe, town}`，新建筑无法通过 `/te01.html?world=grocery` 加载 | 访问 `http://127.0.0.1:4212/te01.html?world=grocery` 实测报错：`Error: Unknown world: grocery at start (engine/start.js:192:16)`（见 `R13-WEBGL-VERIFY.json:rc1InterfaceRepro`） | 不改 `start.js`；在 `web/engine/` 之外新建数据驱动入口 `web/r13.html` + `web/r13-entry.js`，仅导入未修改的冻结 `/engine/*.js` 模块提供单建筑与三栋共存入口 |
| **ENG-07** | `tools/blender/bake_te02.py:28` & `web/engine/assets.js:11-20` | `PACKS` 硬编码为 `('kit', 'props')` 且全部烘焙包以全局 `assetsSHA256` 绑定这两份 GLB；无法新增独立 `grocery.glb`（验证报错 `Unknown asset`），若往 `kit.glb`/`props.glb` 追加新货架/商品网格则会使全部 6 组冻结历史包哈希失效 | 任何引用非 `kit.glb`/`props.glb` 资产的布局会在 `bake_te02.py:571` 触发 `ValueError: Unknown asset` | 严格保留冻结 `kit.glb`/`props.glb` 与 `catalog.json` 不变，使用既有 21 个规范资产模块完成 `coastal_grocery_01` 搭建（如实记录无法独立扩展货架/罐头 GLB 的管线阻断） |
| **ENG-08** | `tools/blender/bake_te02.py:30` | `WORLD_IDS` 硬编码 `{'lab', 'cafe'}`，导致 `--references` 无法直接渲染新世界 Cycles 参考（不影响 `--validate-only` 与烘焙） | `--references` 查表 `WORLD_IDS['grocery']` 报 `KeyError` | 新建独立对照脚本 `tools/blender/render_r13_cycles.py`，复用 `bake_te02.py` 未修改辅助函数渲染 12 组 32-bit EXR |
| **物理观察** | `web/engine/materials.js`（双面叶片间接光） | 雨夜可移动盆栽 `window_bench_plant` 在 `sales-window-materials-night` 实测 `webglY=0.0368` 对 `cyclesY=0.0149`（`+0.0219 Y` / `146.7%`），双面叶片在粗探针网格下缺少叶片间自遮挡而偏亮 | 见 `R13-LINEAR-COMPARISON.json` `sales-window-materials-night / window_bench_plant` | 未调材质或阈值，原样保留数值供后续评估 |

---

## 3. 新建筑 `coastal_grocery_01` 生产范围、资产复用与实际效率（F02 / F07）

### 3.1 建筑结构（与咖啡馆布局独立）
- **文件**：[coastal_grocery_01.json](../../web/worlds/coastal_grocery_01.json)、[transport.json](../../web/worlds/transport.json)（仅新增 `coastal_grocery_01`）、[r13_coexist.json](../../web/worlds/r13_coexist.json)。
- **空间构成**：`7.2 m × 4.8 m`（3×2 开间），**西侧 2 开间营业区**（`sales-room`, `x ∈ [-3.6, +1.2]`）+ **东侧 1 开间后方储藏间**（`storage-room`, `x ∈ [+1.2, +3.6]`），方向与开间比例与 `cafe-partitioned` 相反；外门在西南（`[-2.4, 0, 2.4]`）带雨棚与石板门廊，室内门洞在隔墙北半部（`[1.2, 0, -1.2]`），营业区设南橱窗/西转角窗/北窗，储藏间仅留北侧单窗；配置 **3 盏独立规范吊灯**（`pendant-sales-w` 30 cd、`pendant-sales-e` 34 cd、`pendant-storage` 24 cd）及 `17` 组完整碰撞体；预烘两态布局 `default`（`grocery`，开门）与 `closed`（`grocery-closed`，封墙）。

### 3.2 资产复用与许可台账
- **实例与复用统计**：总计 `70` 个实例、`3` 盏灯具、`17` 组碰撞体；共使用 `21 / 21` 个现有规范目录资产 ID（含 LOD `shared_cove_olive_mid`），**资产 ID 复用率 `100.0%`（21 复用 / 0 新增）**。
- **许可与溯源**：全部 21 项规范资产均来自冻结基线 `web/assets/te01/kit.glb` 与 `props.glb`，原始来源与商用许可（CC0 / Poly Haven / 原创工程建模）已完整登记在 [art/asset-manifest.json](../../art/asset-manifest.json) 与 [catalog.json](../../web/assets/te01/catalog.json)，无新增未授权外部文件或占位块。

| 类别 | 复用资产 ID（数量） | 打包来源 |
|---|---|---|
| 建筑结构 | `coastal_lime_wall`(6), `coastal_window_bay`(4), `coastal_entry_bay`(2), `coastal_oak_floor`(6), `coastal_roof_bay`(3), `coastal_pitched_gable`(3), `coastal_stone_paving`(2), `coastal_porch_shade`(1), `coastal_gravel_terrain`(1) | `kit.glb`（冻结） |
| 店铺家具与灯具 | `cafe_service_counter`(1), `cafe_window_bench`(2), `cafe_bistro_table`(3), `coastal_opal_pendant`(3) | `kit.glb`（冻结） |
| 商品与环境道具 | `shared_cove_stoneware`(8), `shared_cove_linen`(3), `shared_cove_aspidistra`(5), `shared_cove_chair`(3), `shared_coastal_rock`(2), `shared_cove_olive_near`(2 + LOD `mid`), `shared_cove_grass`(10) | `props.glb`（冻结） |

### 3.3 实际生产耗时与烘焙可复现性（F02）
- **场景布局配置与数据编写**：约 `8 分钟`（含预登记、建筑 JSON、`transport.json` 扩展、共存配置与独立 HTML/JS 入口）。
- **冻结预检命令**：`/Applications/Blender.app/Contents/MacOS/Blender -b --python-exit-code 1 -P tools/blender/bake_te02.py -- --validate-only` → 首轮一次通过（`grocery` 70 实例 / 3 灯具、`grocery-closed` 70 实例 / 3 灯具，耗时 **`2.6 s`**，0 次失败与修正）。
- **冻结双态烘焙命令**：`/Applications/Blender.app/Contents/MacOS/Blender -b -t 8 --python-exit-code 1 -P tools/blender/bake_te02.py -- --only grocery grocery-closed --samples 64 --reflection-samples 64` → 总耗时 **`64.93 s`**（单变体约 `32.5 s`）；产出 8 个文件共 `5,450,529 B`（`5.20 MiB`，每个变体漫反射场 `86,400 B` / 289 有效探针 + 双室 HDR 反射包 `2,621,440 B`）。
- **同源可复现性**：独立重烘 `grocery` 至 `/tmp/r13-repro`（[R13-REPRO-CHECK.json](R13-REPRO-CHECK.json)），4 个文件 **`grocery.json`、`grocery.rgba16f`、`grocery-refl.json`、`grocery-refl.rgba16f` 100% SHA-256 逐字节一致**（`maxAbsFloatDiff = 0.0`）。
- **陈旧/损坏包拒绝校验**：内存中篡改 `fixtures[0].intensity + 1` 调用冻结 `loadRegion` / `loadReflections`，两者均明确抛错拒绝：`Directional bake is stale: fixtures`、`Local reflection bake is stale: fixtures`（见 [R13-WEBGL-VERIFY.json](R13-WEBGL-VERIFY.json)）。
- **运行时控制台错误**：`0`。

---

## 4. 预登记验收矩阵结果（F01–F09）

| 项目 | 状态（自评） | 实测核心数据与原始证据 |
|---|---|---|
| **F01 冻结完整性** | **PASS（待复核）** | `70/70` 冻结文件 SHA-256 一致，`git diff` = `0 B`；全部旧回归完整执行（[R13-REGRESSION-F09.json](R13-REGRESSION-F09.json)） |
| **F02 生产可复现** | **PASS（受 ENG-06/07 约束）** | 冻结预检 `2.6 s` 一次过、双态烘焙 `64.93 s`、重烘 SHA-256 逐字节一致、陈旧包明确拒绝、零运行报错；同时暴露 `start.js:WORLD_FILES` 与 `bake_te02.py:PACKS` 阻断 |
| **F03 自然采光** | **PARTIAL（35/41 达 30% 线，6 项超线保留）** | 12 视图 × 46 预登记 3D 锚点 ROI（WebGL RGBA32F vs Cycles 32-bit EXR 64 spp，[R13-LINEAR-COMPARISON.json](R13-LINEAR-COMPARISON.json)）：41 个 `cyclesY >= 0.01` 有意义 ROI 中位相对误差 **`12.86%`**、均值 **`18.38%`**，**`35/41`（`85.4%`）在 `30%` 观察线内**，6 项超线逐项保留如下；5 个 `Y < 0.01` 极暗 ROI 最大绝对差 `0.0062 Y`，雨夜室外非发光墙 `cyclesY=0.00101` vs `webglY=0.00054` 无异常发亮；无穿顶/穿墙/固定黑斑 |
| **F04 空间隔离** | **PASS（静态两态，待复核）** | 2 漫反射区 + 2 反射区；开态门洞 13 点场轨迹 `0.0152 -> 0.0270` 最大相邻相对步差 `11.1%`（`<35%` 观察线），镜像球 `indirect` 轨迹最大步差 `0.0036 Y`；封态 `grocery-closed` `joinOpen=0`，隔墙处独立跳变（`0.0224 -> 0.0277`）且双室反射探针显著分离（不宣称动态门） |
| **F05 材质复用** | **PASS（待复核）** | 涵盖木材/金属五金/内外玻璃/陶器/亚麻/绿植/岩石；将 `test-chair` 与 `test-plant` 在 `indoor-sales -> front-doorway -> porch-canopy -> outdoor-sun` 四站移动，**`zeroMaterialEdits = true`**；晴天亮度 `0.2118 -> 0.1550 -> 0.3056 -> 0.3800`，室外 `no-local-refl === beauty`，雨夜 `0.4797 -> 0.0887 -> 0.0327 -> 0.00045` |
| **F06 建筑共存** | **PASS（含 2 项既有边界观察）** | `r13_coexist.json` 同屏 `grocery-main + cafe-duplex + lab-studio`；关闭 `grocery-main` 灯组后铺内降 `8,116×`（`0.6181 -> 0.000076`），邻栋 `cafe-duplex` 与 `lab-studio` 串扰均为 **`0.000000`**；6 候选聚光灯稳锁 4 槽；`maxActive 3->2->3` 淘汰与恢复后窗面/室内/曝光差值全为 **`0.0`**，GPU VRAM `2.21 MiB -> 0 -> 2.21 MiB`，经 3 轮复测确认首轮 `+3` 为一次性占位纹理初始化、后续周期稳定 `57 -> 55 -> 57` 无累积泄漏。注：`r13_coexist.json` 将共享地形挂在左栋 `grocery-main`（`x=-11.5`）导致右栋 `lab-studio` 下方露出海面底色，属数据配置摆放细节，按预登记未事后改动 |
| **F07 生产范围** | **PASS（受 ENG-07 约束）** | 正式双室海岸杂货铺切片，无 NPC/交易/无意义占位堆叠，21/21 资产 ID 复用率 `100%`、许可齐全；如实记录因 `ENG-07` 未制作独立货架 GLB |
| **F08 运行预算** | **PASS（M4 60 Hz 达标，待复核）** | M4 `1280×720 DPR 1` 默认 `medium` 独立无并发运行（[R13-PERF-M4.json](R13-PERF-M4.json)）：单建筑 3×60 s 晴天 + 1×60 s 雨夜全程 **`60.00 fps`**，**`rAF P95 = 16.70 ms`（`<= 16.9 ms`）**，GPU `P95 = 12.68–14.56 ms` / `P99 = 13.14–15.05 ms`，Submit `P95 = 5.10–5.30 ms`，热状态全程 **`Nominal`**；三栋共存 30 s 晴/夜亦维持 **`60.00 fps`**（`rAF P95 = 16.70 ms`，`858–859` calls，`940,924` tris，`Nominal`）；移动端仍 `NOT_RUN` |
| **F09 历史回归** | **PASS（零退化，保留既有 PARTIAL）** | 36 组标准件 **36/36 SHA-256 与 N04 一致且 `Failures: []`**；N02 11 组阴影 **11/11 SHA-256 一致**；修复后 `verify-n03-reflections.cjs`、`verify-te02.cjs`、`verify-n04-engine.cjs` 全部退出码 `0` |

### 4.1 F03 超出 `30%` 观察线的 6 项 ROI 逐项留存（未删改、未重调）

| 视图 | ROI（类别） | Cycles Y | WebGL Y | 绝对差 Y | 相对误差 | 归因分析 |
|---|---|---:|---:|---:|---:|---|
| `sales-overview-day` | `sales_oak_floor`（室内木地板） | `0.01887` | `0.02597` | `+0.00710` | `37.6%` | 位于直射光斑与椅子阴影边缘的暗橡木面，绝对差仅 `0.007 Y` |
| `storage-interior-night` | `storage_partition_side`（储藏间墙） | `0.78315` | `0.50613` | `-0.27702` | `35.4%` | `pendant-storage` 聚光锥边缘处 Three.js 与 Cycles 衰减曲线略有差异 |
| `storage-closed-day` | `storage_closed_sealed_wall`（封墙面） | `0.01402` | `0.02028` | `+0.00625` | `44.6%` | 逼近 `0.01` 阈值的暗墙区，6×5×6 粗网格角部插值偏高 `0.006 Y` |
| `sales-window-materials-day` | `shopfront_glass_int`（室内玻璃） | `0.08215` | `0.05219` | `-0.02995` | `36.5%` | 单次透射+盒投影 PMREM 近似对比 Cycles 多反弹玻璃折射的已知差异 |
| `sales-window-materials-night` | `window_bench_linen`（窗凳亚麻） | `0.04210` | `0.05608` | `+0.01398` | `33.2%` | 远离吊灯的墙角可移动织物受 6×5×6 网格插值略偏亮 `+0.014 Y` |
| `sales-window-materials-night` | `window_bench_plant`（窗凳盆栽） | `0.01492` | `0.03680` | `+0.02188` | **`146.7%`** | **真实缺陷**：雨夜双面叶片缺少叶片间自遮挡且采样未遮蔽探针，显著高于 Cycles 路径追踪 |

### 4.2 5 项极暗测区（`cyclesY < 0.01`）原始记录
`sales-overview-day`: `sales_counter_top` (`0.00577` vs `0.00898`, `+0.00321`), `sales_counter_stoneware` (`0.00983` vs `0.01599`, `+0.00616`), `sales_counter_linen` (`0.00494` vs `0.00793`, `+0.00300`)；`doorway-threshold-night`: `exterior_south_wall` (`0.00101` vs `0.00054`, `-0.00047`)；`storage-interior-day`: `storage_partition_side` (`0.00626` vs `0.00801`, `+0.00175`)。

### 4.3 F08 正式 M4 性能原始摘要（`1280×720 DPR 1`，`medium` PCSS）

| 场景 | 时长 | 均值 FPS | rAF P50 / P95 / P99 (ms) | GPU P50 / P95 / P99 (ms) | Submit P50 / P95 / P99 (ms) | Calls / Tris | 热状态前→后 |
|---|---:|---:|---|---|---|---:|---|
| `grocery-solo-day #1` | 60 s | `60.00` | `16.70 / 16.70 / 16.80` | `12.78 / 14.09 / 14.54` | `4.50 / 5.10 / 5.30` | `303 / 319,108` | `Nominal → Nominal` |
| `grocery-solo-day #2` | 60 s | `60.00` | `16.70 / 16.70 / 16.80` | `13.17 / 14.56 / 15.05` | `4.50 / 5.10 / 5.30` | `303 / 319,108` | `Nominal → Nominal` |
| `grocery-solo-day #3` | 60 s | `60.00` | `16.70 / 16.70 / 16.80` | `11.12 / 12.68 / 13.14` | `4.80 / 5.30 / 5.50` | `303 / 319,108` | `Nominal → Nominal` |
| `grocery-solo-night #1` | 60 s | `60.00` | `16.70 / 16.70 / 16.80` | `12.39 / 13.86 / 14.42` | `4.50 / 5.10 / 5.40` | `304 / 319,108` | `Nominal → Nominal` |
| `r13-coexist-3bld-day` | 30 s | `60.00` | `16.70 / 16.70 / 16.80` | `12.73 / 14.25 / 14.66` | `8.50 / 9.00 / 9.30` | `858 / 940,924` | `Nominal → Nominal` |
| `r13-coexist-3bld-night` | 30 s | `60.00` | `16.70 / 16.70 / 16.80` | `11.46 / 12.80 / 13.28` | `8.80 / 9.30 / 9.70` | `859 / 940,924` | `Nominal → Nominal` |

---

## 5. 原 R01–R15 门禁台账（完整保留，不删改、不降级）

R01–R15 沿用 [TE03-N04-AUDIT.md](TE03-N04-AUDIT.md) 全部状态，本轮仅补充 R13 实证：
- **R01, R02, R04, R05, R11, R12, R15**：既有自检通过且 F09 回归零退化（待最终验收）。
- **R03, R06, R07, R08, R09, R10, R14**：维持 `PARTIAL`（含面积光不支持、单建筑 1–2 反射区 / 1–4 漫反射区、静态预烘开封门、20 栋未合批 15 fps `ENG-05`、移动端未测等既有边界）。
- **R13（本轮新增实证）**：`READY_FOR_OWNER_REVIEW`（冻结 RC1 核心渲染引擎在零引擎改动下独立生产双室三灯杂货铺并满足 M4 60 fps 与多建筑共存；同时暴露 `ENG-06`/`ENG-07`/`ENG-08` 三处工具/入口硬编码与夜间盆栽叶片间接偏亮项）。

---

## 6. 复现命令与交付入口

- **实机入口（端口 `4212`，独立工作树 `HS09-R13-GROCERY`）**：
  - 单建筑开门：`http://127.0.0.1:4212/r13.html?mode=solo`
  - 单建筑封门：`http://127.0.0.1:4212/r13.html?mode=solo&layout=closed`
  - 三栋共存：`http://127.0.0.1:4212/r13.html?mode=coexist`
  - 冻结基线入口保留：`4211`（N04 RC1）、`4210`（TE03）、`4209`（TE02）、`4208`（TE01）、`4207`（A8.7）。
- **回退说明**：R13 全部改动隔离在分支 `te03/r13-grocery` 与工作树 `HS09-R13-GROCERY`，原 `te03/neon-continuation`（`2bebb01`）与 `te03/physical-rendering-calibration`（`fcb7dbd`）未动；任一时刻直接切回 `cc645d8` / `2bebb01` 即恢复纯 N04 RC1。
- **关键复现命令**：
  ```sh
  /Applications/Blender.app/Contents/MacOS/Blender -b --python-exit-code 1 -P tools/blender/bake_te02.py -- --validate-only
  /Applications/Blender.app/Contents/MacOS/Blender -b -t 8 --python-exit-code 1 -P tools/blender/bake_te02.py -- --only grocery grocery-closed --samples 64 --reflection-samples 64
  /Applications/Blender.app/Contents/MacOS/Blender -b -t 8 --python-exit-code 1 -P tools/blender/render_r13_cycles.py -- --output /tmp/r13-cycles
  node tools/visual/verify-r13-grocery.cjs http://127.0.0.1:4212 /tmp/r13-webgl
  python3 tools/visual/compare_r13_grocery.py /tmp/r13-cycles /tmp/r13-webgl docs/engine/R13-LINEAR-COMPARISON.json
  node tools/visual/benchmark-r13.cjs http://127.0.0.1:4212 docs/engine/R13-PERF-M4.json
  ```
- **真实实机图集**：[handoff/screenshots/r13/INDEX.md](../../handoff/screenshots/r13/INDEX.md)（5 张真实 Chrome JPEG）。

## 7. 候选版本建议
- **引擎渲染内核**：冻结 RC1 的物理天空、PCSS 阴影、双室漫反射与局部 HDR 反射、动态阴影调度与多建筑资源预算在未调参的新建筑 `coastal_grocery_01` 上已具备生产可用性（中位误差 `12.86%`、M4 稳定 `60.00 fps`、零跨栋串扰、零回归）。
- **建议的下一授权动作**：在进入多建筑正式美术生产之前，先由负责人单独授权一轮小型 **RC2 工具/入口补丁**，依次解除 `ENG-06`（`start.js` 数据驱动世界路由）、`ENG-07`（`bake_te02.py` + `assets.js` 按世界/按包哈希支持独立扩展 GLB）、`ENG-08`（`--references` 泛化）并复核夜间双面叶片间接光偏亮问题，随后再用未见新资产复验。
