# TE-RC2 复核 · 产品级照明、可摆放发光物品与引擎路线决策（Plan A）

**G1：`PARTIAL / READY_FOR_OWNER_REVIEW` · G2（灯具候选）：`READY_FOR_OWNER_REVIEW`（全量场景 G2 冻结）· G3：`PARTIAL / READY_FOR_OWNER_REVIEW` · 路线建议：保留 Plan A（Three.js WebGL2），由负责人实机交互走动最终签收。**

- **A0→A1 核心问题根治**：
  - **天气切换卡顿归零（RC-02）**：保持方向光与固定灯阴影槽位恒定 + 零光强片元 PCSS 提前返回 + PMREM 按状态缓存预热，使 `cafe`/`grocery`/`coexist` 冷切换最大帧间隔从 **`383.4 / 449.9 / 866.6 ms`** 全部降至 **`16.8 ms`**（`programsDelta = 0`，暖态 P95 `16.7–16.8 ms`）。
  - **阴影锯齿与静态蠕动根治（RC-01）**：升级 2×2 双线性深度比较 PCSS + 太阳世界纹素对齐 + 移除盲目 4 Hz 静态重绘，墙面雨棚影与石板椅影平滑抗锯齿，纯阴影静态测区帧间跳变 **`0.000000`**。
  - **清晰窗玻璃与 5 类可摆放正式灯具（RC-03）**：修正透明建筑玻璃粗糙度（`0.14 → 0.035`）；建立可移植声明式灯具契约 [luminaires.json](../web/assets/rc2/luminaires.json) 与公共运行层 [luminaires.js](../web/engine/luminaires.js)，Blender 产出 4 款正式灯具 `web/assets/rc2/luminaires.glb`（台灯、落地灯、手电、烛台）+ 升级既有吊灯，支持自由摆放、移动、旋转、开关、移除、跨室、跨建筑、房间级墙体隔离实时局部间接反弹（封墙穿透 `0.000000`、移除残光 `0.000000`）、0/1/3/6/8 超预算降级与最小状态保存/恢复。
- **性能与回归实证**：
  - M4 `1280×720 DPR 1` 默认 `medium`：带 4 盏动态灯 + 2 盏固定吊灯的 `cafe` 3×60s 雨夜与 60s 晴天均稳锁 **`60.00 fps`**（GPU `P95 = 12.71–14.09 ms`，`Nominal`）；7 灯双室杂货铺 `55.35 fps`；三栋共存含动态灯 `38.05–41.31 fps`（受 `ENG-05` 未合批 892 calls 限制，低于 45 fps 预登记线，已登记 `ENG-09`）；移动端 `NOT_RUN`。
  - `ENG-06`/`ENG-07`/`ENG-08a` 已修复（`/te01.html?world=grocery` 原生可用，新包零破坏旧包），`ENG-08b` 夜间盆栽如实保留 `OPEN`；36 组标准件（`Failures: []`）、N02 11 组尺寸阴影、N03 反射、TE02 与 N04 全量通过。

[RC2 审计与路线决策](../docs/engine/RC2-AUDIT.md) · [RC2 预登记](../docs/engine/RC2-PREREGISTRATION.md) · [RC2 实机图集](screenshots/rc2/INDEX.md) · [可移植灯具契约](../web/assets/rc2/luminaires.json) · [M4 性能 JSON](../docs/engine/RC2-PERF-M4.json) · [质量待办](../art/QUALITY_BACKLOG.md) · [接力](TE03_RESUME.md)
