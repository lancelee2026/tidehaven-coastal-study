# TE-G11-B.1 · PARTIAL

从 [G11-B](https://github.com/lancelee2026/tidehaven-coastal-study/commit/26909f4a015504a5e60abb8c5028b10eb50cbcf8) 继承历史 Reef Canyon。连续键鼠走通下潜、捕捞、返岸、咖啡馆对话。晴天峡谷可辨中景，雨夜手电照得出近处海草及砂纹。公共探针改为提供镜面反射，人物侧脸恢复可辨，窗上大片白核与灯罩白沿消失。模块补木质屋顶铺板，小屋与模块共用雨窗。

- 最终 `4402edc`，M4 1080p 平衡档。浅礁 **60.00 FPS / P95 19.04 ms，PASS**。咖啡馆雨夜 **42.21 FPS / P95 25.99 ms，FAIL**，低于 45 FPS。23.012 ms 为历史小屋室内参考。
- **PARTIAL**。深水雨夜远处仍暗，树冠、壁炉、卧室与雨珠动态仍待验。退出残留可复现，增长趋势、人工听感、Windows 和历史矩阵 **NOT_RUN**。G11-C 未启动。
- **试玩** `godot --path godot -- --world town`。WASD、E，R 切天气，Ctrl 下潜，空格上浮，F 手电。本地原 B 分支 `te-g11/b-living-world` 保留。

[陆上](screenshots/te-g11b1/01-grounded-coast.jpg) · [浅礁](screenshots/te-g11b1/02-sunlit-reef.jpg) · [峡谷](screenshots/te-g11b1/03-canyon.jpg) · [小屋](screenshots/te-g11b1/04-cottage-rain.jpg) · [咖啡馆](screenshots/te-g11b1/05-cafe-rain-resident.jpg)

[源码与证据索引](review.json) · [原始帧时间](evidence/te-g11b1/final-samples.json) · [接力](TE-G11_RESUME.md)
