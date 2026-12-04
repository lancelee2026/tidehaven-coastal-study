# TE-G11-C.0.1 · PARTIAL

最终运行 `e7e9f2c`，M4、1080p 原生平衡档。FPS / P95 ms：

- 咖啡馆雨夜 **41.88 / 25.92、43.39 / 25.47，FAIL**。
- 小屋带猫雨夜 **44.48 / 25.03、42.73 / 26.07，FAIL**。
- 全浸浅礁 **60.00 / 19.09，PASS**。

G05 小屋定向灯及床头灯范围仍生效。模块吊灯改 Spot 后上墙出现断带、木顶变暗，已回退。保留远处投影淡出，小屋同进程短测有收益，正式样本仍未过门槛。保留猫、居民、自购灯的实时阴影和原画质。

键鼠走通捕捞、兑换、摆灯、保存及新进程读档，咖啡馆门可开关通行。正常退出仍有 7 个 Texture RID、11 个零引用对象。听感、长期资源和跨平台 NOT_RUN。C.1 等待批准。

试玩 `godot --path godot -- --world town`，回退 `git switch te-g11/c0-stability`。

[咖啡馆同位基线](screenshots/te-g11c01/01-c0-cafe-same-position.jpg) · [最终同位](screenshots/te-g11c01/02-c01-cafe-same-position.jpg) · [小屋与猫](screenshots/te-g11c01/03-c01-cottage-rain.jpg) · [居民雨窗](screenshots/te-g11c01/04-c01-resident-and-rain-window.jpg) · [浅礁](screenshots/te-g11c01/05-c01-shallow-reef.jpg)

[测试索引](review.json) · [原始数据](evidence/te-g11c01) · [接力](TE-G11_RESUME.md)
