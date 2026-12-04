# TE-G11-C.0 · PARTIAL

实际源码 `8789f2b`，原生 M4 Forward+ Metal、1080p 平衡档。咖啡馆雨夜两次 **44.95 / 23.93**、**41.33 / 29.13**（FPS / P95 ms），均 **FAIL**。小屋雨夜 **35.92 / 31.87，FAIL**。浅礁 **60.00 / 19.40，PASS**。

消融显示近处点光阴影为最大测得贡献，SDFGI 次之。按建筑范围收紧投影的候选未改善咖啡馆，已撤回。最终保留 B.1 人物受光、玻璃、木顶与水体。三轮水面往返未见持续资源增长。正常退出显式回收环境音，仍见 7 个 Texture RID 与 11 个零引用对象。

分段键鼠通过捕捞、对话、原价兑换、放灯和新进程读档。 人工听感、长测、跨平台 **NOT_RUN**。建议先评审「微型海边生活」范围。C.1 仍待批准。

试玩 `godot --path godot -- --world town`。WASD、E，R 切天气，Ctrl 下潜，空格上浮。B.1 原分支 `te-g11/b1-immersion`。

[基线](screenshots/te-g11c0/01-b1-cafe-same-view.jpg) · [同位](screenshots/te-g11c0/02-c0-cafe-same-view.jpg) · [咖啡馆](screenshots/te-g11c0/03-c0-cafe-face-and-windows.jpg) · [小屋](screenshots/te-g11c0/04-c0-cottage-rain.jpg) · [浅礁](screenshots/te-g11c0/05-c0-shallow-reef.jpg)

[索引](review.json) · [原始帧时间](evidence/te-g11c0/final-performance.json) · [接力](TE-G11_RESUME.md)
