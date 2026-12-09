# TE-G30 · ASSET-INTEGRATION — 成熟猫咪资产适配（A 轨完成 / B 轨待授权资产）

- **日期**：2026-12-10 · **分支**：`te-g30/cat-companion` · **工作树**：`/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20`
- **策略**：双轨并行（A 轨适配开发 + B 轨正版采购），坚持「换身体、不换大脑」。
- **锁定 A 轨生产源码 SHA**：`ac3fbd8185f1bcfd4d4468dce0af8a3ab62274ed`（仅修改 `godot/assets/data/cat_archetype_g30.json` 与 `godot/scripts/cat_companion.gd`，零改 `main.gd` / `world_loader.gd` / 存档契约）。
- **门禁状态**：
  - `ADAPTER_STATUS`：`COMPLETE_TRACK_A`（适配契约、启动真剪辑校验、多段起卧/睡眠队列、三态抚摸与安全回退已合入；原创无头契约夹具 4/7 PASS + 3/7 因夹具 `queue_free()` 同帧残影触发 `_has_lying_space()` 按 PF2.0 止损留证，真实小屋 `g30-experience` 10/10 与 `g30-restore` PASS）
  - `LICENSE_STATUS`：`UNVERIFIED`（旧 `.unitypackage` 仅作来源记录，未用于动态预览或生产）
  - `DYNAMIC_PREVIEW`：`NOT_RUN_WAITING_AUTHORIZED_ASSET`
  - `TRUE_SLEEP`：`BLOCKED_WAITING_AUTHORIZED_ASSET`
  - `WORKSPACE_GATE`：`PASS`（`13.19 GiB` 零大文件增长，`51 GiB` 可用，3 worktrees）
  - **G30 六项既有门禁不变**：`DEV_GATE=PASS`（非阻塞切片）、`QA_LEVEL=L1`、`QA_STATUS=DEFERRED_TO_EXTERNAL_REVIEW`、`ENGINEERING_GATE=READY_FOR_REVIEW`、`PRODUCT_GATE=HOLD`、`PRODUCTION_GATE=HOLD`。
- **B 轨接续入口**：待负责人提供官方正版 Radik Bilalov / Red Deer *Cats Pack*（或等效含完整睡眠链正版单猫）及订单/许可后，直接按本文第 4 节执行本地确定性 FBX→GLB 导出（含 Smoothness→Roughness 转换、`Cat_Simple` 成年狸花与 `eyelid.L/R` 实机验证）并放置至 `res://assets/glb/cat_g30_sleep_local.glb`，无需再开预审轮次。
