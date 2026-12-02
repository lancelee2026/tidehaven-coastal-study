# TE-G02 复核 · Godot 正式生产转轨与海边小屋迁移（第一阶段）

**状态：`READY_FOR_OWNER_REVIEW`（整体 `G1 / G2 / G3` 维持 `PARTIAL`；Three.js `4207–4214` 冻结基线与全部历史质量待办原样保留，未启动海洋/雨窗/壁炉/小镇/全量美术精修）。**

- **P0 独立发行自包含与双端导出**：`tools/godot/sync_godot_resources.py` 单一源确定性同步全部数据/天空/GLB/SHA-256 与许可清单至 `godot/assets/`，7 个 GDScript（`2,831` 行 `wc -l`）彻底移除 `repo_root`；实际导出 **macOS Universal `.app`（`332 MB`）** 与 **Windows x86_64 `.exe`（`273 MB`）**。macOS `.app` 复制至仓库外 `/tmp/te-g02-detached-app/` 脱离源码启动冒烟全部通过（首启 `13.49 s` 含 Metal 首次编译，二次启动 `2.23–2.65 s`，存档 `5/5 exactMatch`，`0` 资源报错）；10× 三场景重载（30 次）`nodeCount=490 / objectCount=2436 / vram=1101.0 MB` 零泄漏（退出时 Godot 4.7.2 Metal 恒定 `7` 纹理 RID 告警留档 `ENG-12`）。
- **P0 公共物品摆放契约与手持手电共享**：建立 `items_contract.json` v1.0.0，`player_controller.gd` 手持手电 100% 共享契约零硬编码；原生射线 + 支撑面类型白名单 + `BoxShape3D` 重叠 + 高台面四角防悬空校验 9/9 通过，彻底废除无命中固定高度 fallback，失败移动保留原位，跨世界存档零串档。
- **P1 海边小屋一期迁移与跨建筑回归**：从只读 `A3/A5/A8.5/A8.7` 资产确定性装配 `cottage_a87_phase1.glb`（415 真实网格，剔除 165 旧替换节点与 115 废止花簇/碎裂岩体，继承床架/床单修复，零白盒、零小屋专属 GI/曝光/补光），接入 `HeightMapShape3D` 坡地碰撞与前门/卧室移门（拦截并修复 `AnimatableBody3D` 开门残留碰撞 Bug，真实物理行走自庭院沿石阶/门廊穿门入室通过）；咖啡馆/杂货铺/三建筑共存全量回归通过。
- **独立 macOS `.app` M4 性能（单调墙钟，热态无降频）**：720p 小屋 60 s 真实物理行走 **`112.52 fps`**、夜间 14 灯 **`79.16 fps`**、Low 档（`0.75×`+2 级联 SDFGI） **`119.24 fps`**、三建筑共存 60 s 回归 **`118.34 fps`**；1080p 小屋晴天行走 **`59.34 fps`**、三建筑晴天 **`60.00 fps`**、小屋夜间 14 灯 High **`43.22 fps`**（如实记入 `ENG-12`，含小屋 215 未合图贴图 `1.93–2.09 GB` VRAM 待办）；Windows/低配/移动均为 `NOT_RUN`。

[TE-G02 审计与历史继承矩阵](../docs/engine/TE-G02-AUDIT.md) · [脱离仓库冒烟](../docs/engine/TE-G02-DETACHED-SMOKE.json) · [小屋迁移审计](../docs/engine/TE-G02-COTTAGE-MIGRATION-AUDIT.json) · [全量验证与 10× 重载](../docs/engine/TE-G02-VERIFY.json) · [M4 720p 性能](../docs/engine/TE-G02-PERF-M4.json) · [M4 1080p 性能](../docs/engine/TE-G02-PERF-1080P.json) · [5 张运行对比图集](screenshots/te-g02/INDEX.md) · [质量待办](../art/QUALITY_BACKLOG.md)
