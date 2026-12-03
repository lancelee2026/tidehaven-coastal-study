# G07 运行数据

最终运行构建为 `te-g07-reef-recovery-05`，同一运行源码 `ecfc421` 分别导出 release 和 QA 包。发布包默认关闭调试面板，G07 自动输入只在 debug 包开放。

| 数据 | 记录范围 |
|---|---|
| [连续输入](native-input-with-recording.json) · [无录制重跑](native-input-unrecorded.json) | macOS 独立 QA 包经实际 Godot 输入处理。逐步记录水陆坐标、通过状态、场景挂载和墙钟帧时间 |
| [退出后 F9 重启](native-restore-f9.json) | 新进程从同一路线产出的 QA 存档恢复。独立进程的 PID 和 F9 结果可核对。中间检查点首次菜单点击未送达，原失败记录留在本机 v3 快照 |
| [1080p 晴天水域](water-1080-day.json) · [720p 雨夜水域](water-720-night.json) | 各约 60 秒，Medium，VSync 1。原始帧间隔、分位数、静态内存、渲染内存及抽样 draw calls |
| [1080p 小屋](cottage-1080-medium.json) · [720p 小屋](cottage-720-high.json) | 沿用 G06 同一镜头脚本与昼夜条件的对照汇总。各天气实际运行 60 秒 |
| [水域安全与资源趋势](water-safety-and-soak.json) | 同源码 Forward+ 运行。分别记录物理遮挡、背包保护、低帧率、暂停和水中恢复数据。独立记录切换循环与长期运行 |
| [发布包冒烟](detached-smoke.json) · [G06 回归](g06-verify.json) · [G05 回归](g05-verify.json) · [G04 回归](g04-verify.json) | macOS 独立 release 包。游戏生产与调试隔离信息保留于原始记录 |
| [G06 岸边真实输入](g06-shore-real-input.json) · [跨进程事务恢复](g06-process-recovery.json) | 岸边循环和旧事务门禁各自验证，断档只施加于临时 QA 样本 |
| [历史 Chrome 复跑](historical-chrome.json) | 在保留的原试玩归档以原按键运行，原始手势及观测深度和 G07 分开记录 |
| [构建与媒体指纹](artifacts.json) | 文件 SHA-256、字节数、采集来源。独立原生包、连续视频及原画面只保留本机 |

`wall_ms` 是墙钟帧间隔。`peak_static_bytes` 和 `peak_video_bytes` 来自 Godot 计数器。Apple M4 为共享内存，渲染计数不能视作独立显存实占。Metal GPU 计时器在本轮返回 0，标为 `NOT_AVAILABLE`。单次 `pmset -g therm` 无告警。连续温度与跨平台真机仍待验证。录像开启时会增加读回、合成和音频写盘成本。性能以无录制轮和两条专用水域路线为准。

同会话冻结 G06 对照记录见 [1080p](perf-frozen-g06-1080-same-session.json) 及 [720p](perf-frozen-g06-720-same-session.json)。1080p 冻结版首段零样本，保留原始观察。G07 的灯光/壁炉事务与运行画面通过，雨夜性能仍按历史门槛判定。
