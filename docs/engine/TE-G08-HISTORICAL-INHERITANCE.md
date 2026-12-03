# G08 历史继承增量

依据 [G07 完整矩阵](TE-G07-HISTORICAL-INHERITANCE.md) 和原 T01 `95d766ba8e51bf6cc111c126832e98349aebce28`，只核对街区涉及的历史实物。逐文件见 [T01 指纹](../../godot/assets/town/t01-coastal-transit.source.json)、[材质指纹](../../godot/assets/town/material-sources.json) 和 [许可](../../godot/assets/town/LICENSES.md)。

| 资产或能力 | 原来源及实际证据 | G08 继承和限制 |
|---|---|---|
| 灯塔 | `t01/coast-art.js:lighthouse`、`geo.js:TOWER`、`qa/t01/02-lighthouse.jpg`。原塔外壳约 12.7 m，无内梯 | MIGRATED。复跑原几何，保留米制和塔脚构造。实体基座、人物碰撞及公共天气灯具材质。旧旋转光束和塔内楼梯 OPEN |
| 栈桥 | `quay`、`geo.js:dockHeight` 和 `qa/t01/03-pier.jpg`。原 39 块甲板、木桩和斜面 | MIGRATED。原约 8.06 m 中线和 2.10 m 板宽通过刚体定位接岸。Godot 连续碰撞和导航面，沿同一水域入水 |
| 小艇 | `dinghy`、`world-driver.js` 的登离船与基础航行、`qa/t01/04-boat.jpg`。原长度约 4.74 m | PARTIAL。原外壳、横木、舷缘、艇底。实际沿甲板登艇，再从艇端入水。原驾驶和摇荡参数保留 |
| 原“船舱”和航运 | `world-driver.js` 的 `transferToBoat(...,32)`、`qa/t01/07-cargo.jpg`、`inventory.json` 和 `route.json`。原开放艇货物清单，未找到封闭几何 | DEFERRED。G08 沿用公共背包及所有权。货仓行为、航行与封闭船舱继续保留 |
| 浅礁、捕捞 | G07 PCK、原 Reef Canyon 试玩、`REEF_SURFACES.json` 与 `engine.ts` 的 packed relief R 高度、G 粗糙度 | PARTIAL。保留水面、礁体、五个稳定一次性 ID 与控制，恢复原 relief 的运行采样。生态更新、原捕捞日志、水肺、沉船、章鱼洞 OPEN |
| 小屋、杂货铺、咖啡馆 | G07/G06 原生建筑数据与冻结包 | MIGRATED。使用实际入口和原家具、同一环境。旧入口保留。街区门独立编号，物品用建筑局部保存坐标。NPC、故事和跨平台后续验证 |

历史图中的远景帆船仍是远景物件。可登小艇来自实际 T01 网格。原 Northlight、旧 Reef、T01 归档只读，公开仅符合许可的结果。
