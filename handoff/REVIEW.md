# TE-G03 复核 · 海边小屋完整环境生产与生活体验

**状态：`READY_FOR_OWNER_REVIEW`（整体 `G1 / G2 / G3` 维持 `PARTIAL`，最终主观美术签收归负责人；冻结基线 `HS09-TE-G02`、`4207–4214` 与全部历史待办原样保留，未启动 `G04` 猫咪/小镇/经济/联机）。**

- **全局光照校准与门板常驻碰撞修复**：查明并移除 `ReflectionProbe.interior=true` 屏蔽天空环境光的公共根因，清除 30 个室内网格旧烘焙暗顶点色，统一校准全局 SDFGI/太阳/固定灯映射（零逐房间隐藏补光）：卧室白昼恢复自然采光（`0.2429`），客厅晴天无过曝（`clipped=0.08%`），雨夜暗部与灯具热点均衡。彻底删除 `world_loader.gd:426` 开门禁用碰撞代码，前门真门体+执手与卧室移门在开/闭态均保持常驻真实物理碰撞（实测开门洞通行、侧撞已开门板阻挡、关门阻挡全通过）。
- **E1 海洋/三天气/3D 雨 + E2 小屋美术与 VRAM 优化**：完整移植 A7 5 波海面 + `ground-height.bin` GPU 水深 + 浅深渐变 + 有机碎浪花 + 深水边界阻挡；GPU 2400 实例 3D 斜雨带屋顶/门廊解析遮挡零室内漏雨；合并 A6 纺织品（枕头/窗帘/毛巾）+ A8.7 道具清理（移除外窗台条纹布 `PROP-08`、旧黑盆 `PROP-09`、旧毛毯/旧灯等 17 项）+ A8 地表三混合 PBR + `outdoors_a8.glb` 1,587 个户外植被/花岗岩踏步石/海岸岩 MultiMesh 实例（修复 `A8 reuse` 白块，零夜光）；VRAM 从 G02 `2090 MB` 降至 `1466–1581 MB`。
- **E3 雨窗/壁炉/CC0 空间音频/生活体验**：公共 `rain_window.gdshader` 晴天清透零残痕、雨天 4–10 mm 折射水珠+垂直拭清轨道且位于纱帘之后；A8.5 7 舌分层壁炉+余烬+暖光+木柴噼啪声单键 `H` 联动，关闭零残留（`-80 dB`）；5 轨 CC0 原创无缝 WAV 随室内外及开关门窗动态低通遮挡（`640 → 3702 → 18000 Hz`）；支持落座 `C`、门窗 `E`、静音 `M`、`F1` 隐藏 HUD、`F12` 截图与 `F5/F9` 完整会话存档恢复。
- **独立双端导出与 Apple M4 实机性能（脱离仓库 `.app`）**：导出 macOS Universal `.app`（`279 MB`）与 Windows `.exe`（`221 MB`，运行态 `NOT_RUN`）；M4 720p High 小屋 60 s 真实行走 **`57.83 fps`**（`p50=16.65 ms`）、三建筑共存 **`41.84 fps`**；1080p Medium 晴天海岸 **`59.46 fps`**、雨夜壁炉+全灯 60 s **`46.46 fps`**（`VRAM=1550 MB`）；9/9 摆放契约、10× 重载零泄漏与咖啡馆/杂货铺/三建筑回归全通过。

[TE-G03 完整审计报告](../docs/engine/TE-G03-AUDIT.md) · [预登记](../docs/engine/TE-G03-PREREGISTRATION.md) · [美术合并审计](../docs/engine/TE-G03-COTTAGE-ART-AUDIT.json) · [脱离仓库冒烟](../docs/engine/TE-G03-STANDALONE-SMOKE.json) · [全量验收](../docs/engine/TE-G03-VERIFY.json) · [M4 720p 性能](../docs/engine/TE-G03-PERF-720P-HIGH.json) · [M4 1080p Medium 性能](../docs/engine/TE-G03-PERF-1080P-MEDIUM.json) · [M4 1080p High 性能](../docs/engine/TE-G03-PERF-1080P-HIGH.json) · [5 张精选实机图集](screenshots/te-g03/INDEX.md)
