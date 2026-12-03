# G08 原生机器证据

Apple M4，Godot 4.7.2 Forward+ Metal。所有最终截图、连续录像及测量对应 `te-g08-coastal-town-04`，源码 `70f7462`。历史 G07 和交叉控制单独标记。测试为真实引擎键鼠输入或狭义接口诊断，人工审美待负责人。

- `native-recorded.json`、`native-unrecorded.json` 记录步行、登艇、游泳、渔获、交易、放灯与 F5 的现场进度、原始帧时间和录制时钟。`native-restart.json` 是新 PID 的 F9 恢复。
- `street-1080-day.json`、`street-1080-night.json`、`street-720-night.json` 和 `reef-1080-night.json` 是独立连续输入测量。墙钟统计包括帧间隔，各自确认时间窗和采集帧数。
- `cottage-*.json` 为同一脚本路径的 G06/G07/G08 旧屋对照和水域驻留诊断。GPU timer 归 NOT_AVAILABLE；静态计数与渲染计数属于引擎估计，Apple M4 是共享内存。热状态通过系统事件观察。
- `stress.json` 为街区滚动输入长测。两栋灯具存档隔离和港区生命周期在 `invariants.json` 用隔离夹具验证。真实走门与碰撞数据独立列项。当前港区分区不等同全镇卸载。
- `g06-*.json` 是原事务门禁、隔离与恢复。陈列模型等本轮未改部分沿历史；G04/G05 另附回归结果。独立包与本地连续录像的字节数、文件及 SHA-256 见 `artifacts.json`。

## 实机复测入口

`qa_g08` 指独立 macOS Debug QA app，`out_g08` 指可写证据目录。以顺序新进程运行，生产包的默认体验入口为 `town`，QA 自动操作开关只在 Debug 生效。

```bash
open -n -W -a "$qa_g08" --args --resolution 1280x720 -- --g08-input --g07-evidence "$out_g08/route"
open -n -W -a "$qa_g08" --args --resolution 1280x720 -- --g08-reload --g07-evidence "$out_g08/restart"
open -n -W -a "$qa_g08" --args --resolution 1920x1080 -- --g08-street-perf --weather night --g07-evidence "$out_g08/street"
Godot --path godot --script "$PWD/tools/godot/verify_g08_closeout.gd" -- --world town --evidence "$out_g08/closeout"
```

完整录像需在首个命令增加 `--g07-video`，编码沿用 `tools/godot/encode_g07_evidence.py`，在录像目录为 `g08_input.json` 建立 `g07_input.json` 同内容链接后运行。录像和正常运行样本分开。街区 `raw_frame_ms` 保存逐帧墙钟样本。历史小屋测试沿用老版统计输出，包含 P50/P95/P99/max、样本数、draw calls、内存计数和确认的采样窗。

- `reverse-cottage-*` 为倒序结果与同机可观测负载。`reef-materials.json` 保留机位漂移失败，`reef-fixed-camera.json` 为冻结两次曝光后重拍。`menu-native.json` 保留鼠标点选失败。`water-safety.json` 是实际水域往返与隔离检查。
