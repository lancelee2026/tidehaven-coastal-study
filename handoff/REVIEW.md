# TE03 复核 · 公共引擎候选版（含 N01 / N02 / N03 / N04 检查点）

**PARTIAL，等待负责人与外部评审决定是否进入引擎冻结及 R13 独立建筑复用盲测；正式美术与 R13 继续冻结，A8.7.1/A8.8 保留。**

- **TE03-N04 公共引擎候选版（端口 `4211`，分支 `te03/neon-continuation`）**：
  - **多房间与门户**：扩展 [region.js](../web/engine/region.js)、[reflections.js](../web/engine/reflections.js)、[materials.js](../web/engine/materials.js) 与 [bake_te02.py](../tools/blender/bake_te02.py)，以现有 `kit.glb` 模块产出可复用双室咖啡馆（`partitioned` 开门 / `partitioned-closed` 封门），实测门洞过渡平滑（最大单步 `0.01045`）、封门跨室太阳反弹降 `256×`。
  - **多建筑共存、动态阴影调度与资源缓存**：新增 [building-manager.js](../web/engine/building-manager.js)、[probe-cache.js](../web/engine/probe-cache.js) 与 `world=town`（4 栋异构建筑共存），验证独立灯组零串扰、7 候选聚光灯动态 4 槽交接与降级释放 `shadow.map`（[shadows.js](../web/engine/shadows.js)）、LRU 淘汰/重载/全卸载零纹理泄漏，以及 20 帧移动视角阴影时间稳定性。
  - **N03 断言修复与正式性能**：修复 `verify-n03-reflections.cjs` 方向断言逻辑漏洞并完成事后阈值审计；M4 3×60 s 正式 `cafe-day`（全程 Nominal 热态）稳定 60 fps（GPU P99 `13.43–13.89 ms`，Submit P99 `4.60–5.50 ms`）；1/5/10/20 栋真实多建筑扩展测试探针+反射 VRAM 严格封顶 `7.74 MiB`，明确产品支持边界为 **1–5 栋同屏 60 fps / 10 栋 30 fps**（20 栋同屏受未合批 `4,940` Draw Calls 限制降至 15 fps，已登记 `ENG-05`；移动端 30 fps `NOT_RUN`）。
  - **零回归**：原 36 组标准件（`Failures: []`）、N02 11 组阴影（SHA-256 位级一致）、修复后 N03 反射矩阵与 `verify-te02.cjs` 全项通过。

[N04 审计与支持边界](../docs/engine/TE03-N04-AUDIT.md) · [生产流程规范](../docs/engine/PRODUCTION_PIPELINE.md) · [N04 图集](screenshots/te03-n04/INDEX.md) · [能力台账](../docs/engine/CAPABILITY_REGISTER.md) · [质量待办](../art/QUALITY_BACKLOG.md) · [接力](TE03_RESUME.md)
