# TE-RC2-FINAL · 整体照明根因诊断、最终收口与 Plan A / Plan B 实机对照审计报告

> **最终决策分类（§6 三选一）**：**决策二 — Plan A 在唯一一次有限收口（F1）后仍有核心门禁未达标（三建筑晴天 `44.54 fps < 45 fps`、`N03` 夜间窗面反射退化、动态阴影与家具间接遮挡上限受限），已严格触发停止条件、冻结 Plan A 并完成 Plan B（Godot 4.7.2 Forward+ Metal）同资产同机位最小实机对照，提交完整证据交由负责人权衡批准路线。**
>
> **各目标自评状态（绝不以 `READY_FOR_OWNER_REVIEW` 替代负责人签收）**：
> - **G1 整体光照、动态灯具与性能**：Plan A **`PARTIAL`**（F1 显著改善玻璃、白天曝光适应、五类单灯光型及 6 项夜间 ROI 误差至 `4.0%–30.2%`，单栋咖啡馆/杂货铺均达 `60.00 fps`；但三建筑晴天 `44.54 fps < 45 fps`、实时风动植物影仍 `worstMax=0.38–0.45`、家具间接遮挡近似失效；移动端 `NOT_RUN`）；Plan B Godot Forward+ 同场景在 0 离线烘焙下实测单栋 **`60.00 fps`**、三栋共存 **`59.90 / 60.00 fps`**、天气切换 **`16.66 ms`**、家具间接遮挡 **`-90.7%`**（对 Cycles `-92.2%`），但 `Forward+ SDFGI/SSIL` 不支持 Web 浏览器导出。
> - **G2 正式资产候选**：仅限 5 类灯具 **`READY_FOR_OWNER_REVIEW`**；树、礁石、床品等全量场景正式美术继续冻结。
> - **G3 跨建筑复用与历史回归**：Plan A **`PARTIAL`**（`8/8` 烘焙校验、36 组标准件 `Failures: []`、N02 11 组尺寸阴影、`verify-te02`、`verify-n04` 通过；但 F1 透明玻璃方案导致 `N03` 夜间窗面局部镜面反射回归，且 `ENG-08b` 夜间盆栽保持 `OPEN`）。

---

## 1. 基线核验与全周期工程预算台账（未重置原预算）

- **基线核验**：公开快照 `47fd5e995e4b26895db0c2720c14678177480c22` 与本地提交 `577194ceec5f962d7b0bb5de0c68c307a74ff8d3` 全部追踪源码/资产/文档逐字节一致（仅本地排除目录 `reference/`、`review/`、`cove.glb` 等存在差异）。
- **独立隔离环境**：工作树 `HS09-TE-RC2-FINAL`、分支 `te-rc2/final-lighting`、Plan A 端口 **`4214`**、Plan B 最小工程 `experiments/planb-godot/`；历史入口 `4207–4213` 零覆盖、全部保持在线。
- **预登记先于实施**：[RC2-FINAL-PREREGISTRATION.md](RC2-FINAL-PREREGISTRATION.md) / [RC2-FINAL-PREREGISTRATION.json](RC2-FINAL-PREREGISTRATION.json) 已先期锁定于提交 `065358e`。
- **工程时长与预算核算（如实记录）**：
  - 前序 TE-RC2（A0 + A1）：总墙钟 `50 min`（主动工程 `~35 min`，渲染/基准等待 `~15 min`，额度中断 `0` 次）。
  - 本轮 F0 根因诊断：主动工程 `~12 min`（Cycles + WebGL 运行等待 `~4 min`）。
  - 本轮 F1 唯一一次有限收口（Plan A）：主动工程 `~15 min`（烘焙/基准/回归运行等待 `~12 min`）。
  - 本轮 Plan B 最小同场景对照（Godot 4.7.2 Forward+）：主动工程 `~14 min`（安装/基准运行等待 `~3 min`）。
  - 全部严格控制在原预算上限内，未开启额外 Plan A 修补轮次。

---

## 2. 阶段 F0 根因诊断证据链（[RC2-FINAL-F0-DIAGNOSIS.json](RC2-FINAL-F0-DIAGNOSIS.json)）

### 2.1 F0.1 玻璃三态 × 双端（Cafe 晴天，固定 0 EV，A/B/C 均独立重烘临时探针）

| 固定 ROI（线性 Y 均值） | Cycles A (RC2玻璃) | Cycles A_raw (无绕过) | Cycles B (理想清透薄玻璃) | Cycles C (完全无玻璃) | WebGL A (原包) | WebGL B (清透+重烘) | WebGL C (无玻璃+重烘) |
|---|---:|---:|---:|---:|---:|---:|---:|
| `far_wall_left` | `0.02177` | `0.01011` | `0.01961` | `0.01971` | `0.02813` | `0.02264` | `0.02303` |
| `mid_wall_behind_counter` | `0.01943` | `0.01277` | `0.02265` | `0.02281` | `0.02654` | `0.02647` | `0.02655` |
| `sunlit_floor` | `0.12222` | `0.01286` | `0.09280` | `0.09288` | `0.11825` | `0.09856` | `0.09853` |
| `shaded_floor` | `0.01129` | `0.00766` | `0.01100` | `0.01224` | `0.02070` | `0.01948` | `0.01959` |
| `window_inner_wall` | `0.01950` | `0.01176` | `0.01902` | `0.01920` | `0.02686` | `0.02000` | `0.02044` |
| `upper_wall_ceiling` | `0.00502` | `0.00267` | `0.00545` | `0.00551` | `0.02284` | `0.02271` | `0.02274` |
| `window_view_sea_sky` | `0.13759` | `0.13568` | **`0.18086`** | **`0.19234`** | `0.11744` | **`0.17276`** | **`0.21349`** |
| **探针 `sky_direct` 均值** | `0.00491` | — | **`0.01718`** (+250%) | **`0.01718`** | — | — | — |
| **探针 `sky_total` 均值** | `0.02329` | — | **`0.03022`** (+30%) | **`0.03049`** | — | — | — |
| **室外同材质灰泥对照** | 均值 `0.4050` / P50 `0.2320` / P95 **`0.8315`** | — | — | — | 均值 `0.4013` / P50 `0.2172` / P95 **`0.7944`** | — | — |

**F0.1 & F0.2 确定性结论（根因 #1）**：
1. **玻璃确实存在双重缺陷**：(a) 运行时 Three.js `transmission=0.96` 配半分辨率渲染 + `#d6ecea` 着色使窗外海天暗化 `-45%`、呈磨砂雾感，并**每帧额外执行一整遍全场景不透明 Draw Pass**（使三建筑 Draw Calls 翻倍至 `892`）；(b) 离线 `bake_te02.py:glass_for_transport` 仅绕过 `Is Shadow Ray` 未绕过 `Is Diffuse Ray`，阻挡了 `71%` 直接天光（`0.00491 → 0.01718`）并在 `sun_indirect` 中注入粗糙玻璃焦散噪点。
2. **但室内白天偏暗的主因不是玻璃，也不是 6 向探针漏算**：即便在 **Cycles 5 次弹射 + 完全移除玻璃（`C_no_glass`）** 条件下，锁定 `0 EV` 时室内墙面线性亮度仍仅为 `0.0197–0.0228`（WebGL 重烘吻合至 `0.0204–0.0265`），而室外日照灰泥达 `0.8315`——这是真实的 **`3.8–5.4 EV` 室内外动态范围落差**在无物理相机眼适应（Auto-Exposure）下的必然表现。因此未强行引入静态 Lightmap 管线（F0.2 亦如实记录了 `9×5×7` 低频探针对深色椽木屋顶 `0.0227 vs 0.0055` 的局部过亮局限）。

### 2.2 F0.3 单灯逐一验收、彩色墙反弹与动态阴影根因

- **根因 #2（单灯配光与 Plan A 动态 GI 结构上限）**：
  - 逐灯对比 Cycles 定位：(a) `table_lamp` 原 `fillLight`（无阴影 `PointLight`）穿透实心桌面导致地板光池达 Cycles `3.00×`，而高墙反弹仅 `0.52×`；(b) `candlestick` 原 `intensity=4.5` 过亮如探照灯，且 `shadows.js:teGetPointShadow` 仍用 4-tap 最近邻 `step()` + 屏幕 IGN 导致桌底明显波点噪环；(c) `pendant` 烘焙 `spot_blend=0.49` 与运行 `penumbra=0.72` 不一致导致外墙仅 `0.54×`；(d) 原 `luminaires.js` 动态反弹为盲盒 AABB 近似，对白/黑/红墙颜色和家具遮挡均为 `0%` 响应（Cycles 实测黑墙降 **`-95.3%`**、红墙 `R/G = 10.5×`、家具隔板遮挡降 **`-92.2%`**）。
- **根因 #3（阴影行走微闪与三建筑性能墙）**：
  - 静止冻结风动为 `0.00000`，但屏幕空间 `teShadowIGN(gl_FragCoord.xy)` 使慢速行走中世界坐标对齐 3D 测点仍存在 `meanStep=0.0174 / maxStep=0.168` 采样微闪；实时风动盆栽影边在 `1.66 cm/texel` 下仍有 `worstMax=0.35–0.45`。

---

## 3. 阶段 F1 唯一一次有限收口（Plan A，端口 `4214`）与门禁实测

仅实施 F0 证实的公共修复（零建筑/资产特供 Shader）：
1. **清晰物理菲涅尔薄玻璃（`materials.js`）+ 修正离线漫射透光（`bake_te02.py` 重烘 `cafe`）**：窗外海天恢复锐利清透（`0.1174 → 0.1730`），同时**彻底消除每帧多余半分辨率透射 Pass**，三建筑 Draw Calls 从 `892` 砍半至 `458`。
2. **物理相机眼适应（`environment.js` / `start.js`）**：晴天室内平滑适应至 `2.45`、室外 `1.0`，夜间锁 `1.0`；`?lockExposure=1` 与 `captureLinear` 保持 `0 EV` 线性物理零干扰。
3. **五类灯具统一与场景射线采样动态反弹（`luminaires.json` / `luminaires.js` / `shadows.js`）**：台灯/落地灯改为真实上下双开口聚光（不再穿桌）；烛台降至 `1.55` 并升级平滑点光 PCSS 消除波点噪环；动态灯仅在移动/摆放时执行缓存 `THREE.Raycaster` 采样真实表面线性反照率；阴影相位改为世界空间固定值。

### 3.1 原六项夜间 ROI 逐项对照（无遗漏，含 `left_wall_indirect`，[RC2-FINAL-CYCLES-NIGHT-6ROIS.json](RC2-FINAL-CYCLES-NIGHT-6ROIS.json)）

| ROI（咖啡馆雨夜 4 动态灯，固定灯关，0 离线重烘） | RC2 原误差 | F1 Cycles 线性 Y | F1 WebGL 线性 Y | F1 比值 / 相对误差 |
|---|---:|---:|---:|---|
| `table_lamp_floor_pool` | `+35.8%` (单灯 `3.00×`) | `0.13243` | `0.12035` | **`0.91×` / `9.1%`** |
| `floor_lamp_bench_wall` | `-22.9%` | `0.12781` | `0.08920` | `0.70×` / `30.2%` |
| `candlestick_left_table` | `+30.1%` (过曝) | `0.13231` | `0.16252` | `1.23×` / `22.8%` |
| **`left_wall_indirect`（补齐前轮漏报）** | **`-55.4%` (`0.45×`)** | `0.02217` | `0.02306` | **`1.04×` / `4.0%`** |
| `center_floor_bounce` | `-27.6%` | `0.03966` | `0.04328` | **`1.09×` / `9.1%`** |
| `upper_wall_bounce` | `-45.2%` | `0.07879` | `0.07143` | **`0.91×` / `9.3%`** |
| 全画幅均值 (`_wholeFrame`) | `-19.9%` | `0.09716` | `0.08178` | `0.84×` / `15.8%` |

### 3.2 Plan A F1 未达标项与真实失败记录（触发 Plan B 停止条件）

- **G1d 三建筑晴天性能未达 `>= 45 fps` 门禁（[RC2-FINAL-PERF-M4.json](RC2-FINAL-PERF-M4.json)）**：
  - 单栋咖啡馆 6 灯（3×60 s）**`60.00 / 60.00 / 60.00 fps`**（GPU P95 `11.26–13.11 ms`）、单栋杂货铺 7 灯（60 s）提升至 **`60.00 fps`**（GPU P95 `13.86 ms`）、室内外慢速走动 **`60.06 fps`**、连续移动/旋转灯具 **`60.08 fps`**（全程 `Nominal`）；
  - 但三栋共存晴天实测 **`44.54 fps`**（`rAF P95 = 33.40 ms`，单帧峰值 `66.70 ms`，GPU P95 `21.54 ms`，`458` calls）、夜间 **`45.68 fps`**——按预登记严禁四舍五入或用未来预计合批代替通过，判定 **G1d PARTIAL（未过）**；移动端 `NOT_RUN`。
- **G1b 家具间接遮挡上限**：Plan A 射线反照率已实现黑墙 **`-83.3%`**、红墙 **`R/G = 15.98×`** 及非既有位置 `[-2.75, 0, 1.35]` 增益 `+0.3118 Y` / 移除残光 `0.000000`；但 4 轴距离场近似在复杂家具遮挡布局下无法达到真实体素/场遮挡，且无法提供多跳软反弹。
- **G1c 动态植物与行走阴影**：天气冷/暖切换全部保持 **`16.7–16.8 ms`、`programsDelta = 0`**；冻结风动 `0.00000`；但实时风动盆栽影边仍有 `worstMax=0.381–0.452`（`6–8 px > 0.02`），慢速行走 3D 投影测点仍有 `meanStep=0.0169 / maxStep=0.180`，大半径半影存在轻度 4-tap 同心纹。
- **G3 `N03` 夜间窗面反射回归（[RC2-FINAL-REGRESSION-G3.json](RC2-FINAL-REGRESSION-G3.json)）**：`8/8` 烘焙校验、36 组标准件（`Failures: []`）、N02 11 组尺寸阴影（`diffVsCycles` 优于 RC2 至 `0.000378 / 0.000392`）、TE02、N04 全通；但 F1 透明玻璃 `opacity=0.12` 同时削弱了夜间窗面室内局部镜面反射（`beauty=0.02664 vs noRefl=0.02617`），触发 `verify-n03-reflections.cjs` 失败（已如实登记 `ENG-10`），且 `ENG-08b` 保持 `OPEN`。

---

## 4. 阶段 Plan B 最小同场景实机对照（Godot 4.7.2 Forward+ Metal）

严格按 §5 触发并执行（工程位于 `experiments/planb-godot/`，仅 `260` 行 GDScript，主动耗时 `~14 min`），直接加载仓库既有 `kit.glb`、`props.glb`、`luminaires.glb`、`coastal_cafe_01/grocery/lab.json`、`luminaires.json` 与 `physical-{day,overcast,night}.exr`，在同等 Apple M4、`1280×720`、相同机位与灯具负载下启用 Godot 原生 **Forward+ SDFGI + SSIL + SSAO + 物理自动曝光**（**零离线烘焙、零自定义渲染 Shader**）。原始数据见 [RC2-FINAL-PLANB-GODOT.json](RC2-FINAL-PLANB-GODOT.json)。

### Plan A（Three.js F1, 4214）vs Plan B（Godot 4.7.2 Forward+ Metal）同条件实测矩阵

| 对比维度 | Cycles 参考（离线真值） | Plan A：Three.js WebGL2（TE-RC2-FINAL F1） | Plan B：Godot 4.7.2 Forward+ Metal（实机最小对照） |
|---|---|---|---|
| **晴天室内自然采光与反弹** | 真实 5 跳反弹（需眼适应） | 依赖离线 6 向探针 + 眼适应；椽木顶棚探针偏亮、木地板暖色上反较弱 | **全实时 SDFGI + SSIL + 原生眼适应（0 烘焙）**：日照木地板真实橙暖反弹照亮灰泥墙、柜底与屋顶，接触 AO 自然（见 [day-comparison](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/rc2-final/rc2-final-day-comparison.jpg)） |
| **动态灯具移动/旋转间接光** | 真实多跳（不可实时） | 单 VPL 缓存射线采样（6 项夜间 ROI 误差 `4%–30%`），零离线重烘 | **原生实时多跳 SDFGI + SSIL（0 烘焙）**：移动/旋转 4 盏灯即时更新墙面、桌面与地板多跳反射，软影顺滑无同心纹（见 [godot-dynamic-move](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/rc2-final/rc2-final-planb-godot-dynamic-move.jpg)） |
| **彩色墙反弹与家具遮挡** | 黑墙 `-95.3%` / 红墙 `10.5×` / **家具遮挡 `-92.2%`** | 黑墙 `-83.3%` / 红墙 `15.98×` / **4 轴家具遮挡不稳定** | 黑墙 `-54.8%` / 红墙 `1.96×` / **家具遮挡 `-90.7%`**（开箱即与 Cycles `-92.2%` 几乎一致） |
| **晴↔阴↔夜切换最大帧间隔** | — | **`16.8 ms`**（冷/暖均为 0 重编译） | **`16.66 ms`**（6 轮连续切换零掉帧） |
| **单栋 Cafe 6 灯 M4 性能** | — | **`60.00 fps`**（rAF P95 `16.8 ms`，GPU P95 `11.3–13.1 ms`） | **`60.00 fps`**（P50/P95/P99/Max 全程 **`16.66 ms`**，`60` calls） |
| **三栋共存 M4 性能（`>=45 fps` 门禁）** | — | **未达标**：晴 **`44.54 fps`**（max `66.7 ms`）/ 夜 `45.68 fps`（`458` calls） | **大幅达标**：晴 **`59.90 fps`**（P95 `16.66 ms`, max `22.1 ms`, 174 万面）/ 夜 **`60.00 fps`**（`141` calls） |
| **显存 / 启动 / 引擎代码维护量** | — | 低显存（探针/反射 `<8 MiB`）；需维护 `~2,500` 行自研 GLSL/烘焙/反射/阴影/动态 GI 管线 | 启动 `822 ms`，显存 `663.3 MB`；仅 **`260` 行脚本**零自研渲染 Shader |
| **平台约束与实测迁移摩擦** | — | **原生支持 Web 浏览器免安装即玩**；跨桌面需打包 | **Web Compatibility 不支持 Forward+ SDFGI/SSIL**（仅原生桌面 Steam / macOS / Windows / 移动 Vulkan/Metal）；实测旧 GLB 中 2 张 WebP/JPEG 贴图触发导入报错（需 `te01_kit.py` 重导标准 PNG/JPEG），薄屋顶接缝需注意 SDFGI 单元尺寸与壁厚 |

---

## 5. 最终路线决策建议（供负责人拍板）

1. **若产品首发/主力形态面向 Steam / macOS / Windows 原生桌面（或未来主推高品质可摆放海边生活/房间陪伴体验）——明确建议授权转向 Plan B（Godot 4.7+ Forward+）**：
   - 理由完全基于本轮实测数据：零自研 GI 维护包袱、零离线重烘、晴/夜观感与家具遮挡（`-90.7%` vs Cycles `-92.2%`）代际领先、三建筑带完整动态 GI 稳跑 **`59.9–60.0 fps`**（Plan A 仅 `44.5 fps`），且 100% 复用现有 Blender 资产流水线、世界 JSON 与 `luminaires.json` 契约（只需清理旧 GLB 的 2 张贴图导出格式并做一次原生交互/碰撞/UI 移植，不维护双引擎）。
2. **仅当“浏览器免安装 Web 端运行”为不可让步的硬约束时——才继续保留 Plan A（Three.js `4214`）**：
   - 必须明确接受其代价：需先立项解决 `N03` 透明玻璃夜间反射（`ENG-10`）与 `ENG-05/09` 三建筑合批才能过 45 fps 线，并长期接受单 VPL 动态间接光在家具复杂遮挡上的近似上限及离线烘焙维护成本。
   - 注：未启动 Babylon.js 二次 Web 对照，因本轮已证伪“换 WebGL2 引擎即可解决硬件多跳 GI 或 ANGLE 限制”的假设；如负责人坚持硬性 Web 约束并要求验证 Babylon.js，可另行授权单次 2 小时实验。

---

## 6. 实机验收入口与复现命令

- **Plan A 本地交互入口（端口 `4214`，已验证 HTTP 200）**：
  - 咖啡馆晴天（清晰玻璃 + 物理眼适应）：`http://127.0.0.1:4214/te01.html?world=cafe&weather=day`（加 `&lockExposure=1` 可对照锁定 0 EV）
  - 咖啡馆雨夜（4 类动态灯具实时摆放/移动/旋转/开关/保存）：`http://127.0.0.1:4214/te01.html?world=cafe&weather=night&luminaires=sample`
  - 杂货铺（原生双室）：`http://127.0.0.1:4214/te01.html?world=grocery&weather=night&luminaires=sample`
  - 三建筑共存：`http://127.0.0.1:4214/te01.html?world=coexist&weather=day`
- **Plan B 本地原生实机启动命令（Godot 4.7.2 Forward+，WASD 走动、`R` 切天气、`L` 切吊灯）**：
  ```sh
  /Applications/Godot.app/Contents/MacOS/Godot --path /Users/lancelee/Desktop/编程/海边小屋/HS09-TE-RC2-FINAL/experiments/planb-godot --resolution 1280x720
  # 自动复现完整基准与截图：
  /Applications/Godot.app/Contents/MacOS/Godot --path /Users/lancelee/Desktop/编程/海边小屋/HS09-TE-RC2-FINAL/experiments/planb-godot --resolution 1280x720 -- --benchmark
  ```
- **历史保留入口（零改动）**：`4213`（RC2）、`4212`（R13）、`4211`（N04 RC1）、`4210`（TE03）、`4209`（TE02）、`4208`（TE01）、`4207`（A8.7）。
- **本轮精简实机对照图集（共 5 张 JPEG，每张 < 160 KB）**：见 [handoff/screenshots/rc2-final/INDEX.md](../../handoff/screenshots/rc2-final/INDEX.md)。
