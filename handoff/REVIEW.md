# TE-RC2-FINAL 复核 · 整体照明根因诊断、最后收口与 Plan A / Plan B 决策对照

**状态：整体 G1/G2/G3 仍 `PARTIAL`；Plan A 在 F1 有限收口后三建筑晴天 `44.54 fps < 45 fps` 且引入 `N03` 夜窗反射回归，已冻结 Plan A 并完成 Plan B（Godot 4.7.2 Forward+ Metal）同资产同机位最小实机对照，提交路线决策权衡。**

- **F0 根因查明**：(1) 原玻璃运行时半分辨率透射使窗景暗化 `-45%` 并翻倍 Draw Calls，离线烘焙未绕过 `Is Diffuse Ray` 阻挡 `71%` 直接天光；但**纯 Cycles 无玻璃**室内墙面在 `0 EV` 仍仅 `0.0197 Y`（室外日照灰泥 `0.8315 Y`），证实白天偏暗主因是 `3.8–5.4 EV` 室内外动态范围落差缺物理眼适应。(2) 逐灯拆解定位台灯无阴影补光穿桌（`3.00×`）、烛台过亮及点光波点噪环、吊灯 `penumbra` 烘焙/运行不一致，及 Plan A 盲盒反弹缺反照率/遮挡响应。
- **Plan A F1 收口实测（`4214`）**：换薄玻璃+眼适应+双开口灯罩+射线反照率反弹后，6 项夜间 ROI 误差收敛至 **`4.0%–30.2%`**（`left_wall_indirect` `4.0%`、`upper_wall_bounce` `9.3%`），单栋咖啡馆/杂货铺均稳锁 **`60.00 fps`**，天气切换保持 `16.8 ms`；但三栋晴天 **`44.54 fps < 45 fps`**、风动影与家具遮挡近似仍受限、且透明玻璃导致 `N03` 夜窗局部反射退化（`ENG-10`），`ENG-08b` 仍 `OPEN`。
- **Plan B Godot 4.7 Forward+ 最小对照**：复用全部既有 GLB、世界 JSON 与 `luminaires.json`，0 离线烘焙下实测晴/夜多跳自然反弹、家具遮挡 **`-90.7%`**（对 Cycles `-92.2%`）、天气切换 `16.66 ms`、单栋 **`60.00 fps`**、三栋共存 **`59.90 / 60.00 fps`**；代价为 Web Compatibility 不支持 SDFGI/SSIL 及 2 张旧贴图需重导标准格式。
- **建议**：若主面向 Steam/原生桌面，建议批准转向 Godot Forward+；仅当浏览器免安装为硬约束时保留 Plan A（需接受上述代价与 TE04 合批成本）。未获批准前不启动迁移、TE04 或正式美术。

[RC2-FINAL 审计与 A/B 决策](../docs/engine/RC2-FINAL-AUDIT.md) · [预登记](../docs/engine/RC2-FINAL-PREREGISTRATION.md) · [5 张对比图集](screenshots/rc2-final/INDEX.md) · [Plan A 性能](../docs/engine/RC2-FINAL-PERF-M4.json) · [Plan B Godot 数据](../docs/engine/RC2-FINAL-PLANB-GODOT.json) · [质量待办](../art/QUALITY_BACKLOG.md)
