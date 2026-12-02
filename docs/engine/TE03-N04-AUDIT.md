# TE03-N04 审计报告 · 公共引擎候选版（多空间、多建筑、资源调度与正式性能）

- **阶段与状态**：`TE03-N04`（公共引擎候选版本）· **`PARTIAL`**（工程自检全部完成，**等待负责人及外部评审决定是否进入引擎冻结与 R13 独立建筑复用盲测**；未擅自启动 N05 或 R13；正式美术继续冻结；A8.7.1 与 A8.8 全部遗留项保留）。
- **基线与分支**：以 N03 公开提交 `6ca64b2`（本地 `376cca3`）为起点，分支 `te03/neon-continuation`（端口 `4211`）。冻结基线 `4207`（A8.7）、`4208`（TE01）、`4209`（TE02）、`4210`（原 TE03 `064624a` / 公开 `fcb7dbd`）与 N01（`5b18ef6`）、N02（`00ef531`）、N03（`6ca64b2`）完整保留。
- **运行环境**：Apple M4 · macOS · Chrome 158 Headless WebGL2 (`ANGLE Metal Renderer: Apple M4`) · Node `v22.22.1` · Blender `5.3.0` Cycles · Python `3.14.7`。热状态通过 `NSProcessInfo.processInfo.thermalState` + `pmset -g therm` 实时记录（全程 `0 Nominal`，无热告警）。模型档位/Token 消耗未记录（未知不编造）。

---

## 1. 核心公共能力交付（零逐建筑 / 逐房间 / 逐资产特供 Shader）

### 1.1 公共多房间光场、局部反射探针与门户过渡
- **公共源码**：扩展 [region.js](../../web/engine/region.js)（生产级 `TE_ZONES` 外包络 + 分区寻址 + 门户 `smoothstep` 插值）、[reflections.js](../../web/engine/reflections.js)（`version: 2` 多房间 5 分量线性 HDR 反射探针与 `teSampleLocalReflAt` 门户混合）、[materials.js](../../web/engine/materials.js)（含玻璃按 `teGlassProbePos` 自动归属对应房间）及 [bake_te02.py](../../tools/blender/bake_te02.py)（批量烘焙多区漫反射体积与多区等距反射全景）。
- **可复用生产双室布局（100% 复用现有 `kit.glb` 模块，无新增正式美术）**：在 [transport.json](../../web/worlds/transport.json) 新增 `coastal_cafe_01` 的 `partitioned`（开放室内门洞 `coastal_entry_bay` + 山墙 `coastal_pitched_gable`）与 `partitioned-closed`（封闭隔墙 `coastal_lime_wall`）两套正式布局，含 `counter-room`（Zone 0）与 `dining-room`（Zone 1）及 X 轴 `0.64 m` 门户混合带。
- **实测结果（[TE03-N04-ENGINE-VERIFY.json](TE03-N04-ENGINE-VERIFY.json)）**：
  - Cycles 烘焙证实开放门洞 vs 封闭隔墙的真实光能隔离：Zone 0 太阳反弹均值由 `0.00199` 降至 `0.00000776`（降 **256×**）；Zone 0 与 Zone 1 局部反射探针独立反映各自空间结构与明暗（日间均值 `0.0086` vs `0.0249`，夜间灯具均值 `0.3288` vs `0.1181`）。
  - Chrome 实机穿门洞（`indirect` 隔离，`x = -1.75 -> -0.65 m`）：镜面球反射平滑连续过渡 `0.02491 -> 0.03536 -> 0.04127 -> 0.04529 -> 0.04325 -> 0.04338 -> 0.04553 -> 0.04762 -> 0.04854 -> 0.04858`，最大单步变化 **`0.01045`**；封门版 `teJoinFade = 0`，跨墙零漏光、零跨室反射混合。
  - **显式限制**：当前生产多房间支持 **1–2 个独立反射区/建筑**（漫反射支持 1–4 区）；动态门采用**预烘开关两态**（`partitioned` / `partitioned-closed`），不宣称实时任意几何 GI 重算。

### 1.2 多建筑同世界共存与独立资源管理
- **公共源码**：新增 [building-manager.js](../../web/engine/building-manager.js)、[probe-cache.js](../../web/engine/probe-cache.js)，升级 [assets.js](../../web/engine/assets.js)（跨建筑共享同一份 GLB 几何与基础 PBR 贴图）、[environment.js](../../web/engine/environment.js)（按建筑独立挂载 `mountFixtureGroup`）、[contact.js](../../web/engine/contact.js) 与 [start.js](../../web/engine/start.js)，新增正式联调世界 [coastal_town_01.json](../../web/worlds/coastal_town_01.json)（`world=town`）。
- **4 栋异构建筑共存实测（`cafe-duplex` 双室开门、`lab-studio` 单室、`cafe-west` 旋转、`cafe-east-closed` 双室封门）**：
  - 全部建筑共享 compiled WebGL Shader Programs 与同一份 `kit.glb`/`props.glb` 几何与基础贴图，各自独立维护 `localFromWorld`、漫反射光场、局部反射 PMREM、接触层与灯组。
  - **独立灯组开关实测（夜间）**：关闭 `cafe-duplex` 灯组后，其 `teFixture = 0`、室内金属球亮度下降 **`> 40×`**；相邻 `lab-studio` 的 `teFixture` 保持 `1`，亮度偏差 **`< 2%`**，零跨建筑串扰。

### 1.3 阴影光源动态调度与显存释放（`ENG-01` 修复）
- **公共源码**：升级 [shadows.js](../../web/engine/shadows.js)，在 `sync(scene, camera, renderer)` 中按视锥可见性、距离衰减、光强与 `1.18×` 滞回（防止边界抖动切换）动态分配每类阴影槽位（默认 `dir <= 1, spot <= 4, point <= 2`），严格按 Three.js 场景遍历顺序一对一写入 `te*ShadowParam[0..3]`，并在降级/关灯时显式释放 `light.shadow.map` 与 `mapPass`（杜绝远景灯光阴影显存泄漏）。
- **实测结果**：4 栋建筑夜间共有 **7 盏**候选聚光灯（超过原 4 槽上限），实际激活严格锁在 **`4/7`**（降级 3 盏），相机由西侧移至东侧时激活槽位平滑交接：
  - 西侧：`cafe-duplex/pendant-0, cafe-duplex/pendant-1, cafe-west/pendant-0, cafe-west/pendant-1`
  - 东侧：`cafe-duplex/pendant-1, lab-studio/pendant-0, cafe-east-closed/pendant-0, cafe-east-closed/pendant-1`
  - 全程 `slotMismatch = false`（参数槽零错位）。同时在晴天自动禁用 `intensity = 0` 的室内灯阴影，为单建筑释放约 `1.0–1.5 ms` GPU 裕量。

### 1.4 探针加载、卸载、释放、缓存与预算（`probe-cache.js`）
- **机制**：原始 `.rgba16f`/`.json` 包按 URL 去重与引用计数缓存（同布局建筑复用单份网络缓冲）；GPU 侧按相机位置/视锥/滞回执行活跃建筑预算（默认 `maxActiveBuildings = 4`、`maxGpuVramBytes = 16 MiB`），超预算建筑自动调用 `evict()` 释放 3D 漫反射纹理、CubeUV PMREM RenderTarget、Float32 合成纹理、接触层 RenderTarget 并禁用室内灯，进入视野/范围时 `hydrate()` 无缝重建。
- **实测结果（`renderer.info.memory.textures` 实测）**：
  - 4 栋全激活：`59` 纹理；预算收紧至 2 栋（西侧）：降至 **`54`** 纹理；瞬移东侧：触发 LRU 淘汰 + 水合（`57` 纹理，增量 3 张为首次入镜的 `shared_cove_linen` 基础 PBR 贴图）；折返西侧：`<= 1` 纹理波动（零泄漏）；调用 `disposeAll()` 全卸载后直降至 **`29`**（释放全部 30 张建筑级 GPU 纹理）。

### 1.5 阴影时间稳定性与移动视角验证（`ENG-02` 实测）
- 在 `cafe-day`（太阳窗格地板影）与 `cafe-night`（吊灯聚光半影）下以平滑行走 + 视角平移连续采样 20 帧（640×360 RGBA32F），追踪固定世界坐标 3D 锚点投影的 5×5 像素块帧间亮度变化：
  - `day` 太阳影：`meanFrameStepY = 0.00177`，`maxFrameStepY = 0.00749`
  - `night` 聚光半影：`meanFrameStepY = 0.01157`，`maxFrameStepY = 0.02273`
  - 全程无阴影游走、无 `dFdx/dFdy` 轮廓闪烁与雪花沸腾（静态屏幕空间 IGN 在无 TAA 下保持时间稳定）。

---

## 2. N03 测试断言漏洞修复与事后阈值调整审计

按外审要求，对 [verify-n03-reflections.cjs](../../tools/visual/verify-n03-reflections.cjs) 执行逐项断言审计：

| 断言项 | N03 原代码 / 调整记录 | 审计结论与 N04 处置 | 实测物理值 |
|---|---|---|---|
| **方向性旋转反射（行 354）** | N03 原式 `northY > westY * 1.3 \|\| westY > 0` | **逻辑漏洞（已修复）**：`\|\| westY > 0` 在 `westY > 0` 时恒真，导致方向比值分支实质未生效。N04 改为严格合取 `westY > 0 && northY > westY * 2.5 && eastY > westY * 2.5`，并在 N04 下重跑通过（`N03_FIXED_ASSERTIONS_PASS`） | `northY = 0.1300`，`eastY = 0.1360`，`westY = 0.0301`（真实比值 **4.32× / 4.52×**） |
| **封窗对照（行 395）** | N03 初版断言总亮度降 `>15%`，事后改为蓝红比 `openBR > sealedBR * 1.4` | **物理合理，如实备案**：封掉北窗后替换进入的是受直射阳光照射的暖石灰墙（均值亮度仅降 7.5%），其真实光学特征是窗面冷蓝天反射消失转为暖色墙面（色度反转），改为 `B/R` 比值更忠实于物理现象，原始总亮度亦保留在 JSON 中 | `open B/R = 1.581` vs `sealed B/R = 0.629`（比值 **2.51×**） |
| **夜窗 `beauty` vs `no-local-refl`（行 495）** | N03 初版 `> 3.0x`，事后调整为 `> 1.35x` | **物理合理，如实备案**：`no-local-refl` 仅关闭局部镜面而不关闭 `teProbeOn`，`transmission = 0.96` 玻璃仍保留 4% 非透射室内漫反射（`+0.0052`），叠加局部镜面（`+0.0041`）后相对 `no-local-refl` 为 `1.50×`，而相对无玻璃局部光的 N02 基线（`0.00314`）为 `3.96×` 且与 Cycles（`0.01132`）吻合 `1.06×` | `beauty = 0.01245`、`noRefl = 0.00832`（`1.50×`）、Cycles `0.01132` |
| **夜窗 `L` 关灯降幅（行 497）** | N03 初版 `> 15.0x`，事后调整为 `> 10.0x`（N04 同步修正过时注释） | **物理合理，如实备案**：关灯后窗口仍存在真实无月夜空透射底噪（`0.000846`），实测降幅为 `14.71×`，原 `15.0x` 门槛未扣除夜空透射下限 | `on = 0.01245`、`off = 0.000846`（**14.71×**） |

---

## 3. 正式性能（3×60 s + 热状态）与 1 / 5 / 10 / 20 栋建筑扩展测试

测试条件：Apple M4、`1280×720 DPR 1`、默认 `medium`（8/12）PCSS、单进程无并行 Blender/WebGL、每轮 3 s 预热、热状态全程记录 `NSProcessInfo.thermalState = 0 (Nominal)` & `pmset -g therm` 无告警。原始数据见 [TE03-N04-PERF.json](TE03-N04-PERF.json) 与 [TE03-N04-STRESS-LEGACY.json](TE03-N04-STRESS-LEGACY.json)。

### 3.1 单建筑 3×60 s 正式基准（对比 N03 彻底消除 `submit P99` 尖刺）

| 场景 | 时长 | GPU P50 / P95 / P99 (ms) | CPU Submit P50 / P95 / P99 (ms) | rAF P95 (ms) | Disjoint | 热状态 |
|---|---:|---:|---:|---:|---:|---|
| `cafe-day` 第 1 轮 | 60 s | `12.01 / 13.39 / 13.89` | `3.30 / 4.10 / 4.60` | `16.70` | 0 | Nominal |
| `cafe-day` 第 2 轮 | 60 s | `10.09 / 12.83 / 13.51` | `4.00 / 4.70 / 5.40` | `16.80` | 0 | Nominal |
| `cafe-day` 第 3 轮 | 60 s | `10.67 / 12.39 / 13.43` | `4.00 / 4.80 / 5.50` | `16.70` | 0 | Nominal |
| `cafe-night` | 30 s | `10.79 / 13.26 / 13.89` | `4.10 / 4.90 / 5.40` | `16.70` | 0 | Nominal |
| `cafe-partitioned`（双室晴天） | 30 s | `11.58 / 12.99 / 13.34` | `4.50 / 5.00 / 5.30` | `16.80` | 0 | Nominal |

> **关键结果**：3×60 s `cafe-day` 全部稳定锁定 60 fps（GPU P99 `13.43–13.89 ms`，Submit P99 `4.60–5.50 ms`），较 N03（`submit P99` 偶发 `9.2–16.8 ms`）显著改善，原因在于 `shadows.js` 自动释放零强度灯光阴影渲染。双室 `cafe-partitioned` 与单室帧时基本持平（GPU P99 `13.34 ms`）。

### 3.2 真实多建筑 1 / 5 / 10 / 20 栋扩展测试（独立光场、局部反射、独立灯光与预算调度，`maxActive=4`）

空中俯瞰广角机位（`[16, 18, 30] -> [12, 1.2, -8]`，刻意使全部建筑同时落入视锥进行最坏压力测试）：

| 总建筑数 / 天气 | 可见 / 活跃室内 | 聚光灯阴影 (活跃/候选) | GPU P95 (ms) | Submit P95 (ms) | rAF P95 (ms) | Draw Calls | Peak 纹理数 | 探针+反射 VRAM |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| **1 栋** · `day` | `1 / 1` | `0 / 0` | `13.05` | `5.20` | **`16.70` (60 fps)** | `308` | `35` | `2.11 MiB` |
| **1 栋** · `night` | `1 / 1` | `2 / 2` | `11.26` | `5.70` | **`16.70` (60 fps)** | `309` | `37` | `2.11 MiB` |
| **5 栋** · `day` | `5 / 4` | `0 / 0` | `14.83` | `18.60` | **`16.80` (60 fps)** | `1,374` | `57` | **`7.74 MiB`** |
| **10 栋** · `day` | `10 / 4` | `0 / 0` | `18.52` | `27.80` | **`33.40` (30 fps)** | `2,514` | `72` | **`7.74 MiB`** |
| **20 栋** · `day` | `20 / 4` | `0 / 0` | `24.17` | `60.20` | `66.70` (15 fps) | `4,940` | `102` | **`7.74 MiB`** |
| **20 栋** · `night` | `20 / 4` | **`4 / 7`** | `30.08` | `69.10` | `66.70` (15 fps) | `4,941` | `108` | **`7.74 MiB`** |

对照历史纯几何克隆压力 [TE03-N04-STRESS-LEGACY.json](TE03-N04-STRESS-LEGACY.json)（共享单一材质，1/5/10/20 栋分别可见 1/3/5/10 栋）：rAF P95 保持 `16.7 / 16.8 / 16.7 / 16.8 ms`（Submit P95 `4.6 / 5.2 / 5.6 / 7.1 ms`，draws `290 / 862 / 1434 / 2864`）。

> **如实瓶颈定位（不得宣称当前支持 20 栋同屏 60 fps）**：
> 1. **光照与阴影预算调度完全达标**：从 5 栋扩展至 20 栋，探针 + 局部反射 GPU VRAM 严格封顶在 **`7.74 MiB`**（零增长），夜间聚光灯阴影严格封顶在 **`4`** 盏；
> 2. **20 栋同屏掉帧（66.7 ms / 15 fps）的真实根因是几何提交与合批瓶颈（`4,940` draw calls）**：每栋建筑由 ~245 个未合并的建筑/家具独立 Mesh 组成且各持独立 Material 实例，20 栋全部同时在视锥内导致 CPU 提交与顶点开销飙升；此外每栋被淘汰建筑仍各自持有 3 张 `1×1` 占位纹理（仅 `< 48 B` 显存，但使 `peakTextureCount` 随建筑数 `+3/栋`）。
> 3. 因此 **10–20 栋同屏高帧率** 需要后续 `TE04` 小镇流式管线引入**远景建筑外壳合批/Instancing 与建筑级外立面 LOD**（已登记 `ENG-05`），而非继续扩建光照算法。

---

## 4. 全量回归与 R01–R15 门禁状态及产品级支持边界

### 4.1 历史回归汇总（零退化）
- **原 36 组标准件**（[TE03-N04-LINEAR.json](TE03-N04-LINEAR.json)）：`Measurements: 36 Failures: []`，白炉保持 `0.69971`。
- **N02 11 组阴影矩阵**：11/11 RGBA32F 与 TE03-N02 归档 **SHA-256 位级一致**。
- **N03 反射矩阵（修复漏洞后）**（[TE03-N04-N03-RECHECK.json](TE03-N04-N03-RECHECK.json)）：全部断言通过。
- **TE02 运行时回归**（[TE03-N04-TE02-REGRESSION.json](TE03-N04-TE02-REGRESSION.json)）：`Lab`/`Cafe`/`Rotated`/`Sealed`/冻结 `A8.7` 全项通过，0 JS/Console 错误。

### 4.2 R01–R15 门禁总表（区分工程自检 vs 负责人终审）

| 门禁 | 工程自检状态 | 说明与剩余边界 |
|---|---|---|
| R01 / R02 | **VERIFIED（标准件）** | 36 组标准件 0 失败，线性 HDR、解析单源与白炉无退化 |
| R03 / R10 | **PARTIAL** | 统一无盘物理天空 + 太阳 + 解析天空遮挡已覆盖全部生产场景；采用相对光能，绝对 lux 标定未做 |
| R04 | **PARTIAL** | 固定灯组 5 分量漫反射 + 反射与每建筑独立 `L` 开关通过；有限体积面积灯未校准 |
| R05 / R06 / R07 / R11 | **PARTIAL** | 公共局部 HDR/PMREM、盒投影 + 坡屋顶视差、双面玻璃及多室门户反射通过实测；静态探针不含动态道具、单面透射不含 Cycles 二次内反射；待负责人验收 |
| R08 | **PARTIAL** | PCSS 覆盖太阳/点/聚光且具备动态 4 槽调度与时间稳定性验证；不支持 `RectAreaLight` 阴影；待负责人验收 |
| **R09** | **PARTIAL（N04 进阶）** | 生产双室开门/封门（`cafe-partitioned` / `partitioned-closed`）及 4 栋多建筑共存通过实测；动态门仅支持预烘两态，单建筑反射区上限 2 室 |
| **R12** | **PARTIAL（N04 进阶）** | 可重复生产管线与 SHA-256 严格失效校验覆盖单室与多室（见 [PRODUCTION_PIPELINE.md](PRODUCTION_PIPELINE.md)），探针缓存/淘汰/释放零泄漏；待 R13 新建筑验证 |
| **R13** | **NOT_RUN / FROZEN** | **严格冻结**，须待负责人与外部评审批准引擎冻结后另行启动独立杂货铺盲测 |
| **R14** | **PARTIAL（N04 进阶）** | M4 3×60 s 单建筑及 1–5 栋同屏稳定 60 fps（Nominal 热态），10 栋 30 fps，20 栋同屏受未合批 Draw Calls（4,940）限制降至 15 fps（`ENG-05`）；**移动端 30 fps `NOT_RUN`**（无真机） |
| R15 | **PARTIAL** | 全部冻结入口（`4207–4210`）、N01–N03 检查点与 A8.7.1/A8.8 完整保留；负责人验收未签署 |

### 4.3 产品级支持边界（供引擎冻结评审参考）
1. **已具备生产复用能力**：符合规范的 glTF PBR 资产（`opaque`/`fabric`/`foliage`/`glass`/`water`/`emissive`）在任意单室或双室建筑（任意平移、旋转、均匀缩放）内自动获得一致的自然采光、多室漫反射反弹、盒投影局部镜面反射、双面玻璃反射、动态接触阴影与尺寸感知 PCSS，无需逐建筑/逐物件调光或特供 Shader。
2. **明确边界（不越界宣称）**：
   - 推荐同屏全精度建筑数量：**桌面 60 fps 1–5 栋**（活跃室内 `<= 4` 栋、聚光灯阴影 `<= 4` 盏、探针+反射 VRAM `<= 8 MiB`）；超过 5 栋同屏需配合小镇流式遮挡剔除或 `TE04` 外壳合批 LOD；
   - 单建筑默认支持 1–2 个独立局部反射区（漫反射 1–4 区）；动态门采用预烘状态切换而非实时全局 GI 重算；
   - 静态局部探针不反射可移动动态道具；不支持 `RectAreaLight` 实时阴影；暴雨动态窗水珠归 `TE04`（`WET-01`）；移动端性能尚未真机实测。

---

## 5. 可复现入口与交付索引
- 本地预览（端口 `4211`）：
  - 多建筑联调（4 栋）：`http://127.0.0.1:4211/te01.html?world=town`（支持 `&buildings=5` / `&weather=night` / `&maxActive=4`）
  - 双室咖啡馆（开门 / 封门）：`http://127.0.0.1:4211/te01.html?world=cafe&layout=partitioned` · `http://127.0.0.1:4211/te01.html?world=cafe&layout=partitioned-closed`
  - 单建筑与标准件：`http://127.0.0.1:4211/te01.html?world=cafe` · `http://127.0.0.1:4211/te01.html?world=lab` · `http://127.0.0.1:4211/te03.html`
- 生产流程规范：[PRODUCTION_PIPELINE.md](PRODUCTION_PIPELINE.md)
- N04 实机图集：[handoff/screenshots/te03-n04/INDEX.md](../../handoff/screenshots/te03-n04/INDEX.md)
