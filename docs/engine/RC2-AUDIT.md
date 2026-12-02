# TE-RC2 · 产品级照明、可摆放发光物品与引擎路线决策审计报告

> **各目标自评状态（不以 `READY_FOR_OWNER_REVIEW` 等同 `PASS`）**：
> - **G1 整体光照与动态照明**：`PARTIAL / READY_FOR_OWNER_REVIEW`（G1a/G1b/G1c 达标，G1d 单建筑咖啡馆 60.00 fps 达标、单建筑 7 灯杂货铺 `55.35 fps`、三栋共存含动态灯 `38.05–41.31 fps` 低于 45 fps 预登记线；移动端 `NOT_RUN`）
> - **G2 正式灯具资产候选**：`READY_FOR_OWNER_REVIEW`（5 类正式灯具可入库；历史树/礁石/床品等全量场景 G2 待办保留未放行）
> - **G3 跨建筑复用与管线**：`PARTIAL / READY_FOR_OWNER_REVIEW`（`ENG-06`/`ENG-07`/`ENG-08a` 已修复并跨 Lab/Cafe/Grocery/Coexist 验证，全部历史回归通过；`ENG-08b` 夜间盆栽 `window_bench_plant` 仍 `OPEN`）
> - **路线建议**：**建议采用 Plan A（保留 Three.js 底座）**进入下一阶段，暂不启动 Plan B 引擎迁移；最终由负责人实机走动、移动灯具、切换天气后签收决策。

---

## 1. 基线保留与隔离环境
- **保留历史基线（零覆盖）**：N04 RC1（`2bebb01`，端口 `4211`）、R13 杂货铺快照（`7cabfa5`，端口 `4212`）及 `4207–4210` 全部独立运行。
- **RC2 工作树 / 分支 / 端口**：`HS09-TE-RC2` / `te-rc2/product-lighting` / `http://127.0.0.1:4213`。
- **预登记先于实施**：A0 实测诊断与 RC2 验收预登记先期锁定于提交 `5d6768f`（[RC2-A0-DIAGNOSIS.json](RC2-A0-DIAGNOSIS.json)、[RC2-PREREGISTRATION.md](RC2-PREREGISTRATION.md)）。
- **全部历史待办保留**：R01–R15、A8.7.1、A8.8、ENG-01–08 及长期延期事项（流式加载/合批、LOD、远景灯光、碰撞、海洋天气、雨窗、火焰、资产缺陷与完整玩法）均完整登记于 [QUALITY_BACKLOG.md](../../art/QUALITY_BACKLOG.md)。

---

## 2. 阶段 A0 实测根因与阶段 A1 公共修复对照（共 3 项核心根因）

| 根因编号 | 4212（RC1）A0 复现实测 | 4213（RC2）A1 公共修复 | 修复后实测证据 |
|---|---|---|---|
| **RC-01 阴影锯齿与植物影蠕动** | `shadows.js:278` 小半影退化为 5 次最近邻 `step()` + 屏幕 IGN，且 `start.js:165` 每 `0.24 s` 强制重绘阴影贴图叠加叶片微摆 → 墙面锯齿明显，静止机位盆栽区 `worstPixelJump=0.315` | `shadows.js` 接入精简 2×2 双线性深度比较 PCF（`medium` 6 blocker / 4 bilinear = 16 缓存采样），移除 5-tap 退化与盲目 4 Hz 静态重绘，`environment.js` 加入太阳正交世界纹素对齐与 `1024` 活跃聚光阴影 | 墙面雨棚影与石板椅影平滑抗锯齿（[rc2-cafe-day-smooth-shadows.jpg](../../handoff/screenshots/rc2/rc2-cafe-day-smooth-shadows.jpg)）；纯阴影静态测区 `wallShadowRoi` / `pavingShadowRoi` 帧间跳变 **`maxAbsY = 0.000000`**（[RC2-SHADOW-STABILITY.json](RC2-SHADOW-STABILITY.json)） |
| **RC-02 天气切换 `383–866 ms` 卡顿** | `environment.js:48` 与 `shadows.js:78` 在 `day→overcast` 翻转 `sun.castShadow` 与固定灯阴影位，触发同步编译 `29–57` 套 Shader：`cafe` **`383.4 ms`**、`grocery` **`449.9 ms`**、`coexist` **`866.6 ms`** | 保持方向光与固定灯 `castShadow` 结构恒定 + 零光强片元 PCSS 提前返回（零纹理采样）+ `reflections.js` 按 `(weather, fixtureLevel)` 缓存 PMREM + 启动预编译预热 | 三组场景冷/暖切换最大帧间隔全部降至 **`16.8 ms`**（`programsDelta = 0`，`pmremMs = 0.0`，暖态 P95 **`16.7–16.8 ms <= 33.3 ms`**，零超 `50 ms` 尖刺，[RC2-A1-DIAGNOSIS.json](RC2-A1-DIAGNOSIS.json)） |
| **RC-03 静态烘焙无法支持可摆放灯具 + 玻璃发雾 + ENG-06/07/08** | `Window_glazing` `roughness=0.14` 配半分辨率透射呈浴室磨砂雾感；吊灯裸 `penumbra=0.49` 贴墙生硬光斑；无动态灯具契约/局部间接光；`start.js` 与 `bake_te02.py` 硬编码阻断扩展 | 新建可移植声明式灯具契约 `luminaires.json` + 公共运行层 `luminaires.js`（支持房间级墙体隔离动态局部间接光与手电射线 VPL 反弹）；Blender 产出 4 款正式灯具 `luminaires.glb`；透明窗玻璃 `roughness` 修正至 `0.035`；吊灯 `penumbra=0.72`；修复 `ENG-06/07/08a` | 5 类灯具配光各异、玻璃通透、动态移动/旋转/开关/移除/跨室/跨栋/保存恢复全通（[RC2-VERIFY-ALL.json](RC2-VERIFY-ALL.json)） |

---

## 3. 公共可移植灯具契约与 5 款正式灯具资产清单（G2 / G3）

- **契约文件**：[web/assets/rc2/luminaires.json](../../web/assets/rc2/luminaires.json)（schema `tidehaven-portable-luminaire-v1`，与 Three.js 解耦，可直接映射至 Godot / Babylon.js / Cycles）。
- **声明字段**：`assetId`、`pack`、`localEmitterAnchor`、`localDirection`、`lightType`、`physicalRadiusM`、`intensity`（相对光强，符合 `RENDERING_CONTRACT.md` `Cycles W = 4πI`）、`kelvin`、`color`、`beam`（`angle`/`penumbra`/`distance`/`upwardFillRatio`）、`shade`（遮罩/透光类与灯罩自发光）、`emissiveMeshHints`、`shadowPolicy`、`indirectPolicy`。
- **单态驱动防双计**：模型实例变换自动同步至主光、灯罩透光补光与局部反弹 VPL；单一 `enabled`/`intensityScale` 同步驱动发光网格、灯罩透光与真实光照；固定烘焙吊灯使用静态 `teField` 不重复计入 `teDynBounce`。

| 资产 ID | 类型与配光特征 | 实测尺寸 (m) | 打包位置 | 源文件与许可 |
|---|---|---|---|---|
| `coastal_opal_pendant` | 既有搪瓷乳白吊灯（升级柔和 `penumbra=0.72` + 乳白罩） | `0.470×0.805×0.470` | `web/assets/te01/kit.glb`（冻结保留） | `tools/blender/te01_kit.py`（CC0 / 原创） |
| `shared_coastal_table_lamp` | 海绿釉陶座 + 暖亚麻鼓罩（下照明池 + 灯罩透光/上浮 + 房间间接反弹） | `0.284×0.478×0.284` | `web/assets/rc2/luminaires.glb` | `tools/blender/build_rc2_luminaires.py`（Project-original MIT） |
| `shared_coastal_floor_lamp` | 车削橡木黄铜落地灯 + 宽锥亚麻罩（阅读光池 + 顶棚漫反射反弹） | `0.406×1.532×0.406` | `web/assets/rc2/luminaires.glb` | `tools/blender/build_rc2_luminaires.py`（Project-original MIT） |
| `shared_coastal_flashlight` | 海风阳极金属黄铜手电（`0.38 rad` 定向光束 + 射线命中墙面实时 VPL 反弹） | `0.062×0.062×0.233` | `web/assets/rc2/luminaires.glb` | `tools/blender/build_rc2_luminaires.py`（Project-original MIT） |
| `shared_coastal_candlestick` | 陶釉带柄烛碟 + 蜂蜡柱烛（`2050 K` 全向近场点光 + 局部柔反；动态火焰留 A8.8） | `0.167×0.211×0.140` | `web/assets/rc2/luminaires.glb` | `tools/blender/build_rc2_luminaires.py`（Project-original MIT） |

- `luminaires.glb` 体积 `203,736 B`（SHA-256 `00e0b07c71b1076e1385ac11442ab1b51edf3468392cf154d2e8c36301e0b98d`），通过 `ENG-07` 按包哈希校验接入 `catalog.json` 与 `art/asset-manifest.json`，**零破坏既有 `lab`/`cafe`/`grocery` 冻结烘焙包**。

---

## 4. 预登记门禁实测结果（G1a–G1d / G2 / G3）

### 4.1 G1a / G1b / G1c 实测指标（[RC2-VERIFY-ALL.json](RC2-VERIFY-ALL.json)、[RC2-CYCLES-DYNAMIC-COMPARE.json](RC2-CYCLES-DYNAMIC-COMPARE.json)）
- **动态局部间接光与隔离**：
  - 关固定吊灯后单摆 `shared_coastal_table_lamp`：邻墙纯 `indirect` 增益 **`+0.01768 Y`**（要求 `>= 0.005`）；
  - 旋转 `shared_coastal_flashlight` 180°（照向西墙 vs 背离西墙）：西墙定向 `indirect` 变化 **`+0.14606 Y`**；
  - 移除 `shared_coastal_candlestick`：移除后残光 **`0.000000 Y`**（要求 `<= 0.0002`）；
  - `grocery&layout=closed` 封闭隔墙测试（营业区贴墙放置台灯+落地灯）：储藏间墙面穿透 **`0.000000 Y`**（要求 `<= 0.0005`），移入储藏间后立增 **`+0.05841 Y`**；
  - 最小状态保存/恢复（ID / transform / enabled / intensityScale）：`saveToStorage → clearAll → loadFromStorage` 精确一致（`exactMatch = true`）；
  - 负载与超预算降级（`0 / 1 / 3 / 6 / 8` 盏动态灯）：`8` 盏时按优先级稳定降级 `2` 盏（`degradedCount = 2`），活跃聚光阴影稳锁 `<= 4` 槽、零错槽、零报错。
- **动态灯具 Cycles 32-bit EXR 线性对照（零离线重烘）**：
  - 咖啡馆夜间关固定吊灯、仅开 4 盏动态灯具（台灯+落地灯+烛台+手电）：全画幅线性均值 **Cycles `0.18209` 对 WebGL `0.14579`**（P50/P95 `0.093/0.538` 对 `0.061/0.478`）；近场落地灯墙面 `22.9%`、中央地面反弹 `27.6%`、烛台桌面 `30.1%`、台灯光池 `35.8%`，高处顶墙多反弹区 `45.2%`（单次实时反弹对比 Cycles 5 次弹射的预期近似差）。
- **阴影与天气切换（G1c）**：
  - 墙面/石板纯影区静态帧间跳变 `maxAbsY = 0.000000`；
  - 晴↔阴↔夜连续 3 轮切换：`cafe`/`grocery`/`coexist` 冷启动与暖态最大帧间隔均为 **`16.7–16.8 ms`**（`programsDelta = 0`）。

### 4.2 G1d 正式 M4 性能实测（Apple M4，`1280×720 DPR 1`，默认 `medium`，独立无并发，[RC2-PERF-M4.json](RC2-PERF-M4.json)）

| 场景 | 时长 | 动态灯 | 均值 FPS | rAF P50 / P95 / Max (ms) | GPU P50 / P95 / P99 (ms) | Submit P95 (ms) | Calls / Tris | 热态前→后 |
|---|---:|---:|---:|---|---|---|---|---|
| `rc2-cafe-dyn-night #1` | 60 s | 4 (+2固定) | **`60.00`** | `16.70 / 16.70 / 16.80` | `12.99 / 13.82 / 14.26` | `4.40` | `327 / 331,158` | `Nominal→Nominal` |
| `rc2-cafe-dyn-night #2` | 60 s | 4 (+2固定) | **`60.00`** | `16.70 / 16.80 / 16.80` | `11.37 / 12.71 / 13.01` | `4.70` | `327 / 331,158` | `Nominal→Nominal` |
| `rc2-cafe-dyn-night #3` | 60 s | 4 (+2固定) | **`60.00`** | `16.70 / 16.70 / 16.80` | `13.04 / 14.09 / 14.60` | `4.70` | `327 / 331,158` | `Nominal→Nominal` |
| `rc2-cafe-day #1` | 60 s | 4 | **`60.00`** | `16.70 / 16.70 / 16.80` | `11.39 / 13.17 / 13.69` | `4.80` | `326 / 331,158` | `Nominal→Nominal` |
| `rc2-grocery-dyn-night` | 60 s | 4 (+3固定) | `55.35` | `16.70 / 33.30 / 33.50` | `14.35 / 15.67 / 16.11` | `19.20` | `369 / 348,898` | `Nominal→Nominal` |
| `rc2-coexist-3bld-dyn-day` | 30 s | 3 | `38.05` | `16.70 / 33.40 / 33.50` | `25.10 / 26.04 / 26.50` | `29.10` | `892 / 954,908` | `Nominal→Nominal` |
| `rc2-coexist-3bld-dyn-night` | 30 s | 3 (+6固定) | `41.31` | `16.70 / 33.40 / 33.40` | `21.70 / 22.42 / 23.00` | `26.60` | `893 / 954,908` | `Nominal→Nominal` |

- **坦诚性能分析**：单建筑咖啡馆（含 6 盏同时点亮灯具）稳定 **`60.00 fps`**；双室杂货铺 7 盏灯为 `55.35 fps`（GPU `P95 = 15.67 ms` 接近 60 Hz 临界）；三栋共存（`892` 未合批 Draw Calls + 双线性 PCSS + 动态反弹）降至 `38.05–41.31 fps`，低于 45 fps 预登记线（主因仍是 `ENG-05` 未合批高 Draw Call 叠加双线性阴影采样，需在 TE04 合批/外壳 LOD 阶段彻底释放）。移动端标记 **`NOT_RUN`**。

### 4.3 G3 历史回归与有意变化说明（[RC2-REGRESSION-G3.json](RC2-REGRESSION-G3.json)）
- `bake_te02.py --validate-only`：`8/8` 布局（含 `luminaires.glb` 加载）全部通过，零旧包失效。
- 36 组 TE03 标准件：**`Measurements: 36 Failures: []`**。
- N02 11 组尺寸感知阴影：因有意升级为 2×2 双线性 PCSS，像素哈希不再与旧最近邻版本相同，但全部 5 族尺寸单调性与半影宽度完整保持（`point 0.025→0.45 m`: `0.37% → 1.02% → 1.42%`，`point-r032` `diffVsCycles = 0.000417 / 0.000470`）。
- N03 反射矩阵、TE02 回归、N04 多室/多建筑引擎回归（`N04_VERIFY_ALL_PASS`，且夜间运动视角时间步差由 `0.0227` 改善至 `0.0203`）全部通过。
- **未闭环项如实报告（`ENG-08b`）**：R13 杂货铺 `window_bench_plant` 复测仍为 `0.0368` 对 Cycles `0.01492`（`146.7%`），因 `props.glb` 中 `shared_cove_aspidistra` 的网格材质分类并非 `foliage`，故本轮对 `foliage` 的室内自遮挡系数未作用于该盆栽；`ENG-08b` 保持 **`OPEN`**。

---

## 5. Plan A vs Plan B 引擎路线决策矩阵（§5 / §6）

| 评估维度 | Plan A：现有 Three.js WebGL2（TE-RC2 实测） | Plan B-1：Godot 4 原生 Forward+（VoxelGI/SDFGI） | Plan B-2：Babylon.js Web（RSM / 阴影） |
|---|---|---|---|
| **核心照明与动态灯具（G1a/G1b）** | **已实测达标**：5 类灯具、房间级墙体隔离动态局部反弹（`0.000000` 封墙穿透）、手电定向反弹、0 离线重烘 | 理论上限更高（原生 VoxelGI/SDFGI 多反弹与反射），但 Web Compatibility **不支持** VoxelGI/SDFGI | RSM 对多点光/室内薄墙遮挡近似有限，仍需自建多室管理 |
| **阴影稳定性与天气切换（G1c）** | **已实测达标**：双线性 PCSS 纯影零蠕动（`0.000000`），冷/暖切换 **`16.8 ms`**（零卡顿） | 原生驱动与着色器管线成熟，无 ANGLE/Metal 限制 | 同受 WebGL2/ANGLE 约束，无本质代差 |
| **性能表现（G1d）** | 单建筑咖啡馆 **60.00 fps**、杂货铺 55.35 fps、3 栋未合批 38–41 fps（受 `ENG-05` 合批限制） | 原生渲染管线 Draw Call 开销远低于浏览器 | 与 Three.js 同量级，且缺失既有探针预算/合批基础设施 |
| **资产与工作流复用（G2/G3）** | **100% 复用**全部 N01–N04/R13 工具链、glTF 资产与可移植 `luminaires.json`；**0 迁移成本** | 需重建场景加载、碰撞、天气、UI 与材质绑定（中等迁移成本，且放弃浏览器即点试玩） | 需重写全部引擎层，收益不覆盖迁移成本 |
| **当前决策建议** | **推荐保留 Plan A**（满足核心动态灯具、视觉与跨建筑复用，且保持浏览器免安装试玩；后续在 TE04 解决 `ENG-05` 合批即可释放多建筑 60 fps） | **保留作备选**：仅当负责人明确转向纯 Steam 原生且要求硬件多反弹 VoxelGI/SDFGI 时，另行授权 2 小时最小对照实验 | 不建议（与 Three.js 收益差不足以覆盖重写成本） |

---

## 6. 实机验收入口与复现命令
- **本地实机试玩入口（端口 `4213`，支持右上角实时摆放/移动/旋转/开关/移除/保存/恢复 4 类动态灯具，`R` 切天气、`L` 切固定吊灯）**：
  - 咖啡馆（预摆 4 类动态灯具）：`http://127.0.0.1:4213/te01.html?world=cafe&weather=night&luminaires=sample`
  - 咖啡馆晴天（清晰玻璃+平滑阴影）：`http://127.0.0.1:4213/te01.html?world=cafe&weather=day`
  - 杂货铺（原生 `ENG-06` 路由 + 动态灯具）：`http://127.0.0.1:4213/te01.html?world=grocery&weather=night&luminaires=sample`
  - Rendering Lab（动态灯具跨建筑）：`http://127.0.0.1:4213/te01.html?world=lab&weather=night&luminaires=sample`
  - 三栋共存（铺+馆+Lab）：`http://127.0.0.1:4213/te01.html?world=coexist&weather=night`
- **历史保留入口**：`4212`（R13）、`4211`（N04 RC1）、`4210`（TE03）、`4209`（TE02）、`4208`（TE01）、`4207`（A8.7）。
- **回退方式**：切回 `te03/r13-grocery`（`7cabfa5`）或 `te03/neon-continuation`（`2bebb01`）即完全回退。
