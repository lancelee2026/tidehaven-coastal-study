# TE-G01 复核 · Godot 4.7.2 Forward+ 原生生产候选验证

**状态：`READY_FOR_OWNER_REVIEW`（整体 G1/G2/G3 仍 `PARTIAL`；冻结 Three.js `4207–4214` 历史基线未动；未启动全量迁移、TE04 或正式美术）。**

- **干净检出与完整资产管线**：`godot/` 下模块化实现（7 脚本实测 `2,124` 行 `wc -l`，零本机绝对路径，纠正上轮 `experiments/planb-godot/main.gd` 实为 `718` 行）；`tools/godot/prepare_godot_assets.py` 输出 glTF 2.0 Core-Spec `godot/assets/glb/`，在不改冻结 `web/assets/` 的前提下彻底修复 `kit.glb`/`props.glb` 2 张损坏贴图，25/25 资产、64/64 咖啡馆与 70/70 杂货铺零缺失、零白盒、零贴图报错（保留上游 1 条 `props.glb` 双 UV 告警与退出 7 纹理 RID 警告）。
- **可游玩第一人称与动态照明**：完整接入 `CharacterBody3D` 鼠标环视/WASD/碰撞、可交互铰链门（`E`）、手持手电（`F`）、5 类正式灯具摆放/移位/旋转/开关/移除及 `user://` 存档恢复（`4/4 exactMatch`）、全移除夜间残光 `0.0000`；根除夜间海面灰蓝亮带（天气切换刷新 SDFGI 级联 + 夜间关天光读入与低雾能），窗玻璃兼顾白天清透与夜间烛火/灯斑反射，杂货铺封墙储藏间 `4.6×` 隔离，静止阴影零闪烁（`pixelsOver004 = 0`）。
- **诚实边界与 M4 单调墙钟长时压测**：实测记录 SDFGI 动态家具（`-0.0013`）与实时门扇不阻断静态体素间接反弹（`ENG-11`），并提供局部 `VoxelGI`（`571.3 ms` 烘焙）对照；Apple M4 无竞争 `Time.get_ticks_usec()` 实测 720p 单栋 `3×60 s` 与三建筑昼/夜各 `60 s` 均 **`60.00 fps`**、互动+6 次切天气 **`59.94 fps`**（单帧峰值 `21.26 ms`）、Low 档省 `-306 MB` VRAM；1080p 三建筑晴 **`60.06 fps`**，单栋 6 灯夜 **`57.16 fps`**（`1.15 GB` VRAM）；Windows/低配/移动均 `NOT_RUN`。
- **决策建议**：建议负责人实机试玩后批准分阶段转向 Godot 4.7 Forward+（面向原生桌面），并优先排入中低配画质分档、Windows 实机压测与重点室内局部 `VoxelGI`/门洞遮挡策略。

[TE-G01 审计报告](../docs/engine/TE-G01-AUDIT.md) · [预登记](../docs/engine/TE-G01-PREREGISTRATION.md) · [资产审计](../docs/engine/TE-G01-ASSET-AUDIT.json) · [视觉与边界数据](../docs/engine/TE-G01-VERIFY.json) · [M4 720p 性能](../docs/engine/TE-G01-PERF-M4.json) · [M4 1080p 性能](../docs/engine/TE-G01-PERF-1080P.json) · [5 张外审对比图集](screenshots/te-g01/INDEX.md) · [质量待办](../art/QUALITY_BACKLOG.md)
