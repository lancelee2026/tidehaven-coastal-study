# TE03 复核（含 TE03-N01 / TE03-N02 续接检查点）

**PARTIAL，负责人待验收，正式美术继续冻结，R13 独立盲测未启动。**

- **TE03-N02 进展（端口 `4211`，分支 `te03/neon-continuation`）**：在公共引擎层 [shadows.js](../web/engine/shadows.js) 实现 WebGL2 尺寸感知阴影（PCSS），统一覆盖 Directional 太阳角直径、Spot 半径与 Point 立方体半径（不支持 `RectAreaLight`）。原 R08 点光 `0.025 -> 0.32 m` 像素差由 `0%` 修复至 `1.12%`（Cycles `1.27%`），未见 Point（`0.12/0.45 m`）、Spot（`0.02/0.24 m`）、Sun（`0.00918/0.10 rad`）、透明植被与移动道具投影均已实测验证。完成 13 组无并行 Blender 隔离性能拆解，定位 ~14.2 ms GPU 触发的 `submit P99` 背压长尾；默认 `medium`（8/12）档 `cafe-day` GPU P95/P99 `12.34 / 13.19 ms`、Submit P95/P99 `4.7 / 5.3 ms`（优于冻结 4210）。
- **保留与未关闭缺口**：保留 N01 检查点（`5b18ef6`）、原 36 组标准件与 A8.7/TE01/TE02/TE03 冻结入口；R08 标注为 `PARTIAL`（待负责人验收且不含面光源）；R06 局部反射仍为 `NOT_RUN`（当前六向场镜面仅为过渡近似，下一步 N03 实现公共局部探针与盒投影）；R09/R12/R14 生产多室、3×60 s 三轮长测及多建筑预算待 N04；A8.7.1/A8.8 遗留项继续保留。

[N02 审计与性能拆解](../docs/engine/TE03-N02-AUDIT.md) · [N02 图集](screenshots/te03-n02/INDEX.md) · [N01 审计](../docs/engine/TE03-NEON-AUDIT.md) · [N01 图集](screenshots/te03-n01/INDEX.md) · [原 TE03 审计](../docs/engine/TE03-AUDIT.md) · [接力](TE03_RESUME.md)
