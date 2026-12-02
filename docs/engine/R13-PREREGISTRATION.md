# R13 独立建筑生产验证预登记（Pre-Registration）

> **声明**：本文件在首次烘焙或渲染 `coastal_grocery_01` 任何画面**之前**锁定并提交。所有机位、3D 锚点 ROI、运动测点、多建筑摆放与阈值均不得在观察渲染结果后修改。

## 1. 基线与冻结契约
- **RC1 候选基线**：本地提交 `cc645d8205fe057b1f5b04408591edc83ab73735`（公开快照 `2bebb014ffb332a6cebbe84b3e081cd21d96c9c3`）
- **独立工作树 / 分支 / 端口**：`HS09-R13-GROCERY` / `te03/r13-grocery` / `http://127.0.0.1:4212`
- **冻结文件哈希清单**：[R13-FROZEN-HASHES.json](R13-FROZEN-HASHES.json)（70 个冻结引擎/工具/依赖/历史世界/资产文件）
- **硬约束**：`web/engine/`、`tools/blender/bake_te02.py`、Three.js 依赖、环境预设、历史世界与旧测试阈值零改动。

## 2. 提前识别的 RC1 冻结边界（不绕过、不修改引擎）
在阅读冻结代码阶段已确认三处真实 RC1 接口/管线边界，将在 R13 审计中附最小复现：
1. `web/engine/start.js:13` 硬编码 `WORLD_FILES = {lab, cafe, town}`，导致 `/te01.html?world=grocery` 无法直接加载；本轮将在 `web/engine/` 之外提供独立数据驱动入口 `web/r13.html` + `web/r13-entry.js`，仅导入未修改的冻结 `/engine/*.js` 模块。
2. `tools/blender/bake_te02.py:28` 硬编码 `PACKS = ('kit', 'props')` 且所有已烘焙包以全局 `assetsSHA256` 绑定这两份 GLB；新增独立 `grocery.glb` 会被冻结烘焙脚本拒绝，修改 `kit.glb`/`props.glb` 会使全部 6 组冻结历史包失效。因此本轮严格保留冻结 GLB 不变，使用既有规范资产组装 `coastal_grocery_01` 并如实登记该管线阻断。
3. `tools/blender/bake_te02.py:30` 硬编码 `WORLD_IDS = {'lab', 'cafe'}` 仅影响 `--references`；验证与烘焙（`--validate-only`、`--only grocery grocery-closed`）完全通过 `transport.json` 动态驱动，Cycles 对照通过独立脚本 `tools/blender/render_r13_cycles.py` 复现。

## 3. 新建筑 `coastal_grocery_01` 架构设计（与咖啡馆结构不同）
- **体量**：3×2 开间（`7.2 m × 4.8 m`），双室布局（西侧 2 开间营业区 + 东侧 1 开间储藏间），与 `cafe-partitioned`（西 1 开间吧台 + 东 2 开间餐区）相反。
- **Zone 0 营业区 (`sales-room`)**：`x ∈ [-3.6, +1.2], z ∈ [-2.4, +2.4]`
  - 西南外门 (`[-2.4, 0, 2.4]`) + 雨棚 (`[-2.4, 0, 2.78]`) + 石板门廊；南侧橱窗 (`[0, 0, 2.4]`)、西侧转角窗 (`[-3.6, 0, -1.2]`)、北侧采光窗 (`[-2.4, 0, -2.4]`)。
  - 北墙固定结账柜台 (`checkout-counter`)、橱窗展示长凳、两张商品陈列台、陶器/亚麻织物/绿植商品、2 盏营业区吊灯 (`pendant-sales-w`, `pendant-sales-e`)。
- **Zone 1 后方储藏间 (`storage-room`)**：`x ∈ [+1.2, +3.6], z ∈ [-2.4, +2.4]`
  - 仅北侧一扇高隐私工具窗 (`[2.4, 0, -2.4]`)，南墙与东墙均为实墙；室内门洞位于北半部 (`[1.2, 0, -1.2]`)。
  - 储藏理货桌、靠墙存货长凳、陶器/亚麻/绿植存货、1 盏储藏间吊灯 (`pendant-storage`)。
  - **两态预烘布局**：`default` (`grocery`，门洞开启 `open: true`) 与 `closed` (`grocery-closed`，门洞替换为 `coastal_lime_wall`，`open: false`)。

## 4. 预登记验收矩阵（F01–F09）
所有机位、3D 锚点 ROI、门洞扫描轨迹、移动道具 4 站点、共存摆放与阈值均锁定在 [R13-PREREGISTRATION.json](R13-PREREGISTRATION.json)：
- **F01 冻结完整性**：冻结文件 SHA-256 及 `git diff` 零字节变化。
- **F02 生产可复现**：仅用冻结 `bake_te02.py --validate-only` 与 `--only grocery grocery-closed --samples 64 --reflection-samples 64` 生成有效包；验证重复烘焙一致性及陈旧/损坏包明确拒绝；零运行时错误。
- **F03 自然采光**：5 个预登记机位（`sales-overview`、`doorway-threshold`、`storage-interior`、`storage-closed`、`sales-window-materials`）覆盖晴/阴雨/雨夜、室内外、门洞与材质，线性 RGBA32F 与 Cycles 32-bit EXR 按 3D 锚点投影对比；参考 `Y >= 0.01` 的测区以 `30%` 相对误差为观察线，逐项保留所有原始值与超差项；`Y < 0.01` 极暗区域报告绝对误差。
- **F04 空间隔离**：营业区↔储藏间门洞 13 点轨迹连续性（开态最大相邻跳变观察线 `<= 35%`）+ 封闭隔墙 `grocery-closed` 独立漫反射/反射隔离验证（静态双态，不宣称动态门）。
- **F05 材质复用**：同材质木材/金属/玻璃/陶瓷/亚麻/植物/岩石响应；将同一 `test-chair` 与 `test-plant` 从营业区 → 前门洞 → 廊下 → 室外移动，零材质改动，记录线性分量、阴影与局部反射变化。
- **F06 建筑共存**：`r13_coexist.json` 同屏加载 `grocery-main` + `cafe-duplex` + `lab-studio`；关闭 `grocery-main` 灯组时验证邻栋零串扰（`< 1e-4`）；`maxActive: 3 -> 2 -> 3` 淘汰/恢复后记录窗面、灯光、曝光与纹理连续性。
- **F07 生产范围**：正式建筑模块复用率、许可证核对与实际生产耗时。
- **F08 运行预算**：M4 `1280×720 DPR 1` 默认 `medium`，单建筑 `3 × 60 s` 晴天 + `1 × 60 s` 夜间（目标 `rAF P95 <= 16.9 ms`），记录 GPU/submit/rAF P50/P95/P99、实际均值 FPS、热状态前后及资源预算；另测 3 栋共存 `30 s` 晴/夜观察值。
- **F09 历史回归**：36 组标准件、11 组阴影、修复后 N03、TE02 与 N04 全量在 `4212` 复跑。
