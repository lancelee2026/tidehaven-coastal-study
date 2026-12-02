# R13 复核 · Tidehaven Engine 1.0 RC1 独立建筑生产验证（海边小镇杂货铺）

**`READY_FOR_OWNER_REVIEW`（引擎整体维持 `PARTIAL`，不自动宣告 `PASS`，不启动 TE04 / N05，正式全量美术继续冻结，A8.7.1/A8.8 与 ENG-01–05 全部保留）。**

- **冻结零改动证明（F01）**：在独立工作树 `HS09-R13-GROCERY`（分支 `te03/r13-grocery`，端口 `4212`）基于 N04 RC1（`cc645d8` / 公开 `2bebb01`）执行；全部 `70` 个冻结文件 SHA-256 逐字节一致，`git diff` = `0 B`；先提交验收预登记 `d969c33`，再首次烘焙与渲染。
- **新建筑生产与烘焙（F02 / F07）**：搭建双室三灯 `coastal_grocery_01`（西 2 开间营业区 + 东 1 开间储藏间，`70` 实例、`3` 吊灯、`21/21` 目录资产 ID `100%` 复用、许可齐全）；未修改的冻结 `bake_te02.py` 预检 `2.6 s` 一次通过、双态烘焙（`grocery` / `grocery-closed`）耗时 `64.93 s`，重烘 SHA-256 逐字节一致，陈旧包明确拒绝，零运行报错。
- **线性对照、隔离、迁移与共存（F03–F06）**：12 视图 × 46 预登记 3D 锚点 ROI（Chrome RGBA32F vs Cycles 32-bit EXR 64 spp），41 个有意义亮度 ROI 中位相对误差 `12.86%`、均值 `18.38%`，`35/41` 落在 `30%` 观察线内（6 项超线含夜间盆栽叶片 `146.7%` 偏亮逐项保留）；双室门洞平滑过渡（最大步差 `11.1%`）、封门独立隔离；同道具四站零材质改动迁移；三栋共存（杂货铺 + 咖啡馆 + Lab）独立灯组零串扰（`0.000000`），淘汰/恢复窗面与曝光差值 `0.0` 且多轮无纹理泄漏。
- **正式性能与零回归（F08 / F09）**：M4 `1280×720 DPR 1` 默认 `medium` 独立跑满 `3×60 s` 晴天 + `1×60 s` 雨夜均 **`60.00 fps`**（`rAF P95 = 16.70 ms <= 16.9 ms`，GPU `P95 = 12.68–14.56 ms`，全程 `Nominal`），三栋共存 30 s 晴/夜亦 `60.00 fps`；原 36 组标准件（`36/36` 位级一致、`Failures: []`）、N02 11 组阴影（`11/11` 位级一致）、修复后 N03、TE02 与 N04 全量零退化。
- **如实暴露的 RC1 边界**：`ENG-06`（`start.js` 硬编码 `WORLD_FILES` 阻断 `/te01.html?world=grocery`）、`ENG-07`（`bake_te02.py` 硬编码 `PACKS` + 全局 `assetsSHA256` 阻断独立新增 `grocery.glb`）、`ENG-08`（`WORLD_IDS` 硬编码）。

[R13 审计报告](../docs/engine/R13-AUDIT.md) · [R13 预登记](../docs/engine/R13-PREREGISTRATION.md) · [R13 真实截图集](screenshots/r13/INDEX.md) · [线性比对 JSON](../docs/engine/R13-LINEAR-COMPARISON.json) · [M4 性能 JSON](../docs/engine/R13-PERF-M4.json) · [N04 基线审计](../docs/engine/TE03-N04-AUDIT.md) · [质量待办](../art/QUALITY_BACKLOG.md) · [接力](TE03_RESUME.md)
