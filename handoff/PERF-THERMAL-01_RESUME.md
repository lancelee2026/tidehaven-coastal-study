# PERF-THERMAL-01 · 持续能效与热负载

2026-12-12 负责人授权，风险按有界 L2 立项。从干净的 CORE-01 独立 QA 本地 HEAD `31a28d3b0b19296bbedf189832a8b1755e6fef7f` 原地创建 `te-perf/thermal-01`。锁定生产源码 `20a53fcce00e10d151827db01f6b3890a81d4198`，核验 Godot 源零漂移。CORE 开发快照 `f98b7993` 与独立 QA 快照 `c7451b10` 为继承依据。共享主库 `HS09-T01.6/.git`，三个既有工作树，约 13.30 GiB、可用 48 GiB，开工未见 Godot 或采样进程。猫试用资产保持本地隔离。

## 仪器与环境

- Mac16,13 / M4 / 16 GiB，macOS 27.2.1 (26B131)，Godot 4.7.2 stable 官方 Universal 编辑器程序直接运行项目。原生 arm64、Forward+ Metal，1920×1080 输出／1478×832 内部，Medium FSR2 0.77、VSync、60 FPS cap。低电量模式关闭。屏亮、室温、机身温度、适配器额定值与实际设备摆放未确认。
- 宿主每 5 秒采真实 PID、相位、采样时钟、CPU%、RSS、整机 AppleSmartBattery API 三字段、供电与热态。AC_FULL 可以伴随电池放电。W 值为整机 API，不可分配给游戏或 GPU。CPU% 为系统 ps 进程读数。缺测和全零 GPU 计时标 NOT_AVAILABLE。共享内存估算与 RSS 分列。
- 模拟 abort marker 在全栈短探针由 runner 实际接收，退出码 3。critical 首样、serious 两个连续 5 秒样本、有效系统告警与读数连续缺失由独立监控处理。真实 PID 与 manifest 对齐，每次 native 运行有独立 phase/abort 目录。无管理员权限调用。 [Apple ProcessInfo 热态](https://developer.apple.com/documentation/foundation/processinfo/thermalstate-swift.property)
- B0 首轮桌面样本跨 AC_CHARGING → AC_FULL，保留为观察。第二次 75 秒桌面全为 AC_FULL/nominal。B1 首次因空场景分支的 typed Array 校验报错中止，不进入比较。修正后以相同画质参数复跑，实际无游戏世界、猫、生态与灯具。
- Debug/Release 对照 BLOCKED。查到 4.7.2 同版 macOS Debug/Release 模板，历史 preset 选择所有资源。作者许可有本地开发试用记录，私有打包的范围未明确，且实码仅在 debug build 接受 `--g10-qa-slot`。此轮有界诊断未建立经实机确认的 Release 隔离档或同等私有资源包。编辑器运行数据独立报告。 [Godot 运行时的 user:// 路径](https://docs.godotengine.org/en/stable/tutorials/io/data_paths.html)

## 复现

在正式树运行，先准备独立的 `/tmp` 目录，每轮串行执行并确认系统 nominal。

```bash
run_root="$(mktemp -d /tmp/tidehaven-thermal.XXXXXX)"
xcrun swiftc -module-cache-path "$run_root/swift-cache" tools/godot/perf_thermal_01/check_thermal.swift -o "$run_root/check_thermal"
export TIDEHAVEN_THERM_HELPER="$run_root/check_thermal"
python3 tools/godot/ocean_energy_s1/host_telemetry.py --self-test
mkdir "$run_root/home"
bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$run_root/home" \
  --runner res://../tools/godot/perf_thermal_01/runner.gd --slot "$run_root/home/slot.json" -- \
  --thermal-scene home --thermal-mode baseline --thermal-seconds 75 --weather night
python3 tools/godot/perf_thermal_01/analyze.py "$run_root"
```

采样模式可选 `empty`、`home`、`reef`。关闭 SDFGI、暂停 FFT、原生比例及 30 帧均仅由开发 runner 调整，报告标记 DIAGNOSTIC_ONLY。小屋通过原生 C 落座，随后使用固定角度夹具面向海窗。第一轮的键鼠瞄准停在偏北方向，保留证据并从正向同机位对照排除。浅礁使用明确位置夹具及原生 Ctrl 切入自由潜，静置采样仅供能效对照。

## 结果

| 场景 | 实采秒 | FPS / P95 ms | 整机 API 中位数、样本 / 不同功率三元组 | 逐样热态 | 整机 GPU 忙时中位数 |
|---|---:|---|---|---|---|
| B0 桌面，无 Godot | 75 | — | 15.480 W，n=15 / 2 个读数组 | nominal 15 | NOT_AVAILABLE |
| B1 空 3D | 75.12 | 60.00 / 17.665 | 16.886 W，n=15 / 3 个读数组 | nominal 15 | NOT_AVAILABLE |
| B2 雨夜，沙发朝海窗 | 75.17 | 59.95 / 17.938 | 34.924 W，n=15 / 2 个读数组 | nominal 2 / fair 13 | 98%（n=15） |
| B3 晴日，浅礁自由潜 | 75.07 | 58.96 / 18.145 | 35.268 W，n=15 / 2 个读数组 | nominal 15 | NOT_AVAILABLE |

B2 座位经原生 C 触发，镜头固定朝东偏北约 1.6°，眼位约 (-2.75, 3.86, -2.15)。B3 固定眼位约 (24.0, -3.195, 4.0)，真实水下环境与活动生态，始末区块 289，68 个可见 MultiMesh，SDFGI 开启。B4 另行晴日海面 NOT_RUN；B5 继承同生产源码的 CORE 骑行 30.02 秒和 128.22 m。B2/B3 仍有既有 7 Texture RID 退出告警，保持 ENG-12 OPEN。GPU 帧时全零视为缺测，设备忙时来自 IOAccelerator，范围包括整机其它应用。

功率读数可连续保留数十秒。同一 FFT 组的 A/B/A 中位值分别为 14.585 / 34.063 / 35.973 W，第一段保留了启动前量级，恢复 A 后依然不同。故短段功率与灰度热态仅观察，未做独占瓦数、节电比例或 J/frame 结论。B0 与 B1 单独记录固定条件，不作游戏独占功率减法。所有有效正式设定短段的 FPS 和 P95 满足原门槛。B2 实测 13.3 秒后首次采到 fair，最长帧 90.117 ms（1 次 >50 ms），AC_FULL 同时测到电池放电，不作温度或适配器故障判断。短窗范围以原始数据为准。

## 归因与生产裁决

| 顺序 | 结论 | 证据、边界与后续 |
|---|---|---|
| 1 | **SUPPORTED**，海窗静坐时的渲染工作频率值得继续排查 | 60.00 → 30.00 FPS 的诊断中，整机 GPU 忙时中位 **98% → 84%**、Godot 进程 CPU 中位 **46.0% → 33.4%**。前后热态 nominal → nominal/fair，设备计数无法拆为单通道功耗。4 秒非 sudo 栈样本 1719 个主线程样本，其中 1215 个经 `CAMetalLayer nextDrawable`。这也可能包含正常 VSync 等待，不能单独判定 GPU 瓶颈。30 FPS 仅诊断，维持 60 FPS 和正常世界更新。 |
| 2 | **INCONCLUSIVE**，浅礁 FFT 派发的独立热贡献 | 单独暂停 FFT 计算时派发 1731 → 0 → 1908，保留水面其余管线，暂冻 FFT 图。P95 18.150 → 18.031 → 20.255 ms；回到 A 时已是 fair，功率 API 延迟使因果不可定量。未测水体透明/全屏通道成本。 |
| 3 | **INCONCLUSIVE**，SDFGI 与 FSR2/像素成本 | SDFGI 开/关/开时 P95 17.626/18.578/17.833 ms、512 DC，机位一致但热态跨 nominal/fair。独立换 1080p 原生时 P95 17.760→17.965 ms。该试验同时改变内部像素和超分方式，未分离 FSR2 重建成本。局部阴影列表逐窗保留，未做单项阴影消融。 |
| 其余 | CPU 脚本/物理、角色和资源热源仍未知 | 原生 CPU 采样成功，但 Godot 大量符号缺失，不能把栈分摊到猫、居民、GDScript 或物理函数。活动猫、生态、节点和区块计数保留。固定镜头中未见区块装卸。B2 的进程 RSS 范围 606.6–959.5 MiB，和 VRAM 分开。短段跨初始驻留与实际内存状态变化，既不证明持续泄漏，也不关闭 ENG-12。 |

T3 保留零生产改码。收益成立的帧率消融会改变正式体验，其他消融未证明有保质且超出波动的生产收益。T4 不重复相同代码作 POST，也未延长到 10 或 20–30 分钟。实际 CORE 生活档副本 F9 检查通过，档案 SHA 未变。现行主线游戏功能、画质、默认帧率与存档契约继续沿用，下一阶段另行裁决。

| 门禁 | 开发结论 |
|---|---|
| THERM-0 | PASS。真实全栈、PID、采样和模拟止损验证。 |
| THERM-1 | PARTIAL。桌面、空 3D、两段完整游戏基线齐，Release 等价对照 BLOCKED。 |
| THERM-2 | PARTIAL。有渲染更新频率旁证。没有可核验的单系统功率归因或可比短窗节电值。 |
| THERM-3 | ZERO_PRODUCTION_DIFF。按诊断结果不采用降帧、关 GI、冻 FFT 或改分辨率。 |
| THERM-4 | SMOKE_PASS / FORMAL_A_B_NOT_APPLICABLE。真实生活档定向读档，继承 CORE/S2 其余证据。 |
| THERM-5 | READY_FOR_REVIEW。证据、唯一台账、源码与工作树已经接力，GitHub 发布记录另行核验。 |

DEV_GATE=PARTIAL · QA_LEVEL=L2（建议，待外审） · QA_STATUS=NOT_RUN_PENDING_EXTERNAL_REVIEW · ENGINEERING_GATE=READY_FOR_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS

公开证据含 [窗同步分析](evidence/perf-thermal-01/summary.json)、原始帧时及宿主遥测 gzip。完整日志、CPU 采样和隔离档留在本地忽略目录 `handoff/g30_trial_evidence/perf-thermal-01/`。无画面或导出包。生产源码 `20a53fcce00e10d151827db01f6b3890a81d4198`。原始 CPU 栈 SHA-256 为 `85783ef6bf73b3a4353c6555e2a2a669eae3d38e0afff1154bd8ca2e7bed5cec`。

交接前实际工作区约 13.30 GiB，可用 47 GiB，仍为三个原 worktree。未见 Godot、sample 或本轮遥测进程。
