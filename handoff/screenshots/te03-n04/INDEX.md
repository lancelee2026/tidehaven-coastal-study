# TE03-N04 实机截图与多空间/多建筑对照索引

本目录收录 `TE03-N04` 在 Apple M4 + Chrome 158 WebGL2（端口 `4211`）上采集的多房间与多建筑真实运行截图，全部由共享公共引擎渲染（零逐建筑/逐房间特供 Shader）。原始验证数据见 [TE03-N04-ENGINE-VERIFY.json](../../../docs/engine/TE03-N04-ENGINE-VERIFY.json)、[TE03-N04-PERF.json](../../../docs/engine/TE03-N04-PERF.json) 与 [TE03-N04-AUDIT.md](../../../docs/engine/TE03-N04-AUDIT.md)。

| 截图 | 场景 / 条件 | 验证重点 |
|---|---|---|
| [n04-cafe-partitioned-day.jpg](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te03-n04/n04-cafe-partitioned-day.jpg) | 双室咖啡馆（开门）· 晴天 | 餐区（Zone 1）日光穿门洞照入较暗的吧台间（Zone 0），两室独立光场与局部反射平滑衔接 |
| [n04-cafe-partitioned-night.jpg](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te03-n04/n04-cafe-partitioned-night.jpg) | 双室咖啡馆（开门）· 雨夜 | 从餐区望向开放室内门洞与吧台间暖光，北窗呈现真实室内反射 |
| [n04-cafe-partitioned-room0-night.jpg](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te03-n04/n04-cafe-partitioned-room0-night.jpg) | 双室咖啡馆（开门）· 吧台间内视角 · 雨夜 | 从 Zone 0 吧台间经门洞回望 Zone 1 餐区、吊灯与夜窗，跨室层次自然 |
| [n04-cafe-partitioned-closed-day.jpg](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te03-n04/n04-cafe-partitioned-closed-day.jpg) / [n04-cafe-partitioned-closed-night.jpg](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te03-n04/n04-cafe-partitioned-closed-night.jpg) | 双室咖啡馆（封门）· 晴天 / 雨夜 | 封闭隔墙严格阻断跨室漫反射与反射混合（`teJoinFade = 0`），无跨墙漏光 |
| [n04-town-overview-day.jpg](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te03-n04/n04-town-overview-day.jpg) | 多建筑联调区（4 栋）· 晴天 | 双室咖啡馆与 Lab 工作室同屏共存于海岸场地，共享基础 GLB 资产与物理天空，独立管理光场与反射 |
| [n04-town-overview-night.jpg](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te03-n04/n04-town-overview-night.jpg) | 多建筑联调区（4 栋）· 雨夜 | 4 栋建筑（7 盏候选聚光灯）同屏雨夜实机，独立灯组控制与动态 4 槽阴影调度协同生效 |
