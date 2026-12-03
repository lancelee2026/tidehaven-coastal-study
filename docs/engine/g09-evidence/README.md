# G09 原生证据

Apple M4、Godot 4.7.2 Forward+ / Metal。输入记录使用 Godot 鼠标事件和按键，经游戏正常输入与物理接口。事务异常、旧档及数据验证是隔离诊断。录像在原生帧、原始时钟和游戏音频基础上编码，留本机。五张实机 JPEG 留公开交接。人工美术、操控感与听感由负责人另行验收。

- `initial-*` 保留首轮奖励写后重读拒绝、回滚及测试脚本点错模型物品的失败记录。
- `native-*` 为正常输入和独立进程恢复。`residents-and-transactions.json` 为角色路径采样、鼠标画质、档位保存和危险事务的核验。模拟事务夹具不会写入正式用户存档。
- `street-1080-*` 为同一路线、三档居民数量的原始性能。`reef-1080-night.json` 使用原水下持续输入。`stress.json` 保存长测每帧时间和每轮状态。`cottage-cat-*.json` 使用同一旧小屋相机路径。Metal GPU timer 若空，按 NOT_AVAILABLE。Windows 仅导出。

`Godot --path godot --script "$PWD/tools/godot/verify_g09_residents.gd" -- --world town --check route --g07-evidence /tmp/g09/route` 可执行可选任务路线。另起进程 `--check restart --g07-evidence /tmp/g09/restart` 回读同一隔离槽。附 `--g07-video` 可捕获连续录像，编码沿用 `tools/godot/encode_g07_evidence.py`，在录像目录将 `g08_input.json` 同内容链接为 `g07_input.json`。
