# TE-G19 · READY_FOR_QA

生产基线本地 9a4a1ef，G18 交接 1cdfc97 / [公开 520a162](https://github.com/lancelee2026/tidehaven-coastal-study/commit/520a1625a9ed753c7d45fef9726809558f3c4b1d)。实验分支 te-g19/world-core，本地源码 bda13b14fada1e63736f357ddb068ae82a9c9dac，[公开源码 74eeaae](https://github.com/lancelee2026/tidehaven-coastal-study/commit/74eeaaefac5c3563f2f25b926ead30c39d282fe0)。源码检查点相对 1cdfc97 的 godot/ 变动全部位于 experiments/g19。实验全程无游戏存档；原项目默认入口或 git switch te-g18/coast-journal 可回退。公开快照按原项目规则，完整运行使用本地已有资源和导入缓存。

## 启动

从 HS09-TE-G11-B 根目录执行。WASD 和鼠标游动，空格上浮、Ctrl 下潜、Shift 加速、Esc 释放鼠标。纯海底从原浅礁出发。实验默认使用公共平衡档、G12-A 与 FSR2 0.77，--native 可作原生参考。独立场景没有建筑实例供 G12 合批。
```zsh
G=/Applications/Godot.app/Contents/MacOS/Godot
"$G" --path godot --resolution 1920x1080 res://experiments/g19/world.tscn
"$G" --path godot --resolution 1920x1080 res://experiments/g19/world.tscn -- --coast
"$G" --headless --path godot --script "$PWD/tools/godot/g19/compare.gd"
```
--offshore 可从另一片外海冷启动。--g19-fail-west 在调试构建保留一个未就绪邻块。复跑短输入以 --script "$PWD/tools/godot/g19/smoke.gd" 替换场景参数，追加 -- --output "$D" 和可选 --coast 或 --g19-fail-west，其中 D 为新建临时目录。

## 来源与适配

[Web 纯海底](https://github.com/lancelee2026/bluetime/tree/72c124f6d396ff4caee53944c37db42bcc63d807/apps/blue-hour/studies/reef-canyon) 的 open-water、landscape、engine 与本地冻结源码逐字节一致。Chrome 实跑纯海底，2 m，晴天浅礁。T01 本地 build-t01 双画布 ready，geo.js 及 world.js 与[指定提交](https://github.com/lancelee2026/tidehaven/tree/95d766ba8e51bf6cc111c126832e98349aebce28/t01)一致，参考为北岬屋内朝海入口。未做外海同机位 Web 截图。

坐标沿用原版米制、Y 向上、北为 −Z，海面 Y9。以真实 TS 编译执行输出作 fixture。32 位取模及移位、负坐标 floor、1 米格点、按 ceil(Z) 的三角插值、halo 法线及世界 UV 已移植；Godot 三角正面绕序反转。10 块比较全部生态记录和每块四个网格样本，另验 32 个点、整条相邻边、岸区外沿及 HOME 平台。零离散差异，最大数值差 9.51e−7。原 bedTile 的自定义 reefOcclusion 属性未接入 Godot 公共材质。

原 7×7 的 OceanTiles 改为同分辨率 17×17 生成窗口，额外一圈留存滞回。按坐标距离排队，一个工作任务仅生成数组，主线程安装 ArrayMesh、延后两物理帧放行。近侧 2 圈安装同源三角碰撞与生态，超过 3 圈释放。分块变化时重排队列，过期结果丢弃。没有地形 GLB 清单。可观测 tiles.loads / releases / pending / last_generate_us / last_commit_us；后者只统计单块安装，不含中心切换时批量近场调整。

复用 G07 的原海草网格和材质贴图、G11 水下光学及公共光照，渲染代表性 kelp/seagrass。植物槽与礁群位置按原种子；岩体按 landscape.outcropSolids 布局，使用原 rockMesh 的四个简化扫描轮廓，共享材质和同面碰撞。岩体坡度微变、全套轮廓、附件、藤壶和其他动态物种仍为部分继承。来源许可沿用 [G07 台账](../docs/engine/TE-G07-HISTORICAL-INHERITANCE.md) 与 [Reef 许可](../godot/assets/reef/LICENSES.md)，轮廓来源 Poly Haven CC0；生成物、算法和生态组合来自项目冻结源码。未增加第三方包。

```zsh
git -C ../HS09-Tidehaven show 95d766b:t01/geo.js > /tmp/g19-geo.mjs
node tools/godot/g19/reference.mjs /tmp/hs09-g07-history/source/apps/blue-hour/studies/reef-canyon ../../XHS游戏工厂/海下拾光/apps/blue-hour /tmp/g19-geo.mjs
```

## 开发实测与停止点

[四次短程原始记录](evidence/te-g19/development.json) · [五张实机](screenshots/te-g19)

- **生成与近场接触 PASS（最小验证）**。M4 Metal Forward+，Godot 4.7.2，原生窗口内注入键鼠事件。浅礁脚底触地，射线 6.01228 m，查询 6.01225 m。向西抵达 X−49.78 后游回起点附近，再向北潜至 Z−35.91，生成累计 391、释放 70。未预制区射线与海床查询相符。初次近乎填满 289 块用约 5.1–5.7 s。故障注入西块 (−1,1)，玩家停于 X0.336，反向游回 X6.704。
- **岸线适配 PARTIAL**。以 T01 HOME(0,15,72) 与 ground 的原格点作为可选有限岛屿锚点。coast-art 只绘制抵达 6.9 m 的面，首候选直接采用其深部高程，在浅礁旁造成陡槽。唯一修正从原潮线向外延长坡脚并平滑接入 Reef 床面，共用渲染与碰撞。实机同路点的床面从 −0.60 m 变为 5.88 m，建筑锚点射线 Y15，深水回望触底 Y−14.38。近岸右侧仍陡、陆地只铺砂质，完整自然品质留外审。边界视觉与方向转换须独立 QA 复核。
- **交给 Sol Medium**。验证较远新块、掉头、返程同 ID 重现、贴地与水面两向、分块缺失边界、重入和回收；至少一次真实加载新块期间做 30 s 门禁和 2–3 次往返。同步记录首载与正常生成/安装时延、相机方向、实际后端缓冲、最大帧与排队变化。正式场景 G18 回退雨夜 30 s 仍 NOT_RUN，沿用原门槛。本轮独立 QA、性能、Windows、大坐标实机精度和负责人音画签收均 NOT_RUN。旧退出告警与 G18 自然接续 FAIL 留账。当前只交付隔离实验，正式整合需负责人裁决。
