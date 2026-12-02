# TE-G01 · Godot 4.7.2 Forward+ 原生生产候选验证预登记

- **登记状态**：先于资产清洗、Godot 工程搭建及任何性能/光照测量前锁定。
- **继承与纠偏基线**：公开提交 `80398d99c00e1e8b67379d54f4ccc6649b7e749f` ↔ 本地 `a5c996e961897586dc3decd442e503c973614403`；Plan A F1（`4214`）及历史 `4207–4213` 全部冻结保留。已核实并纠正上轮报告中的四项偏差（`main.gd` 实为 `718` 行、600 帧 `_process(delta)` 非独立墙钟/GPU 计时、严禁 sRGB 逆算冒充 HDR 场景线性辐射度、严禁缺 `assetId` 静默跳过或白模占位）。
- **锁定引擎与后端**：Godot `4.7.2.stable.official.ed1daf0bf` + `Forward+ (Metal 4.0, Apple M4)`；独立工作树 `HS09-TE-G01`、分支 `te-g01/godot-pilot`、工程目录 `godot/`（零绝对路径依赖，clean checkout 可直接运行）。
- **工程预算**：主动工程上限 `120 min`（加至多一次明确证据驱动的 `60 min` 收口），测试等待单独计时。
- **验收门禁与试验矩阵**：见 [TE-G01-PREREGISTRATION.json](TE-G01-PREREGISTRATION.json)——包含零报错资产导入核对、真实第一人称鼠标环视/碰撞/门开合/灯具交互存档、锁 `0 EV` 与产品自动曝光双对照、五类单灯逐验、SDFGI vs VoxelGI 动态遮挡/门窗/隔墙边界实测、以及 M4 单调墙钟 + GPU/CPU 时间戳的 `3×60 s` 单栋、`60 s` 晴/夜三栋（`>= 45 fps`）、无锁帧容量、`1080p` 与低画质档实测。Windows/低端/移动端诚实标 `NOT_RUN`。
