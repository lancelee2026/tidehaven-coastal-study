# TE-G32 · 小镇居民自主生活

G32 技术 PARTIAL 已由总控批准收口。独立 L3 QA 为 PARTIAL，工程 READY_TO_ADVANCE，产品和发行 HOLD。固定生产 bda9662，独立公开 c21119a。历史失败与 OP-25 继续保留。

现行独立裁决见文末。以下开发记录保留。

## R01-E2 · 固定候选原档与跨进程复验

**DEV_GATE=PARTIAL · R01-E2=PASS_SCOPED · ENGINEERING_GATE=READY_FOR_REVIEW · QA_LEVEL=L3 · QA_STATUS=NOT_RUN_PENDING_EXTERNAL_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · RUNTIME_GATE=ATTESTED**

固定源码 `bda9662e323b0d08b3d926436147e8f6b273bdf4`，E2 的 godot/ 增量为零。运行 HEAD `87a6254c8edb2fcc653ea46ad91c29a7afcf01ba`，启动 2/3 次，全程 strict 5 秒采样、210 秒上限、M4 / Metal Forward+ / 1920×1080 Medium FSR2 0.77 / 60 cap + VSync。进程 PID 与出生时间独立，采样均为 nominal / AC_FULL，无热中止。验证结束后原生进程已清，保持既有 3 棵工作树。真实主档、G31/G32 候选及备份共 6 路径存在性和 SHA256 前后一致，原 07 源档哈希未变。

| 验证 | PID | F9 同步耗时（ms） | 三人最大 P0 XZ 误差（m） | 最大 P0 支撑差（m） | 陈汐接地到达半径（m） | 完整宿主样本 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 01-original-f9-and-f5 | 59201 | 5.410 | 0.000 | 0.000756 | 0.302540 | 3 |
| 02-independent-f9 | 59527 | 4.734 | 0.000 | 0.000756 | 0.302540 | 3 |

- 原 07 F9 三人同步 P0 带支撑且胶囊无重叠。yaw 与保存高度误差在浮点精度内，target、phase、point、dwell 与原档相符。三人各保留四个首批物理步，陈汐接续原 index 5 并接地进入 work。
- 在陈汐实际 travel、target 5、dwell 0 时用 F5 另存隔离文件。原 07 SHA256 为 `4e10d2c8e77100e97e9e6866c59a4e3688c5d5bfcb98e09ef227862cca863dc6`。F5 新文件 SHA256 为 `b9b2340b2db247711899060bd745cea192e17d6d2595ce2bd3a710eb88abed73`，实际由第二个进程作为输入使用。
- 新进程 F9 重复通过相同门槛，文件及备份状态未变，无 .corrupt。家具 UID、位置与角度、库存、猫碗、关系、任务、故事事实、舟车位置与船仓字段在两轮均通过。空中无支撑负控拒绝局部恢复且不变更角色。
- 测试驱动增量明确记录保存高度差、实际支撑差、关系和 F5 精确脚点。沿用其余 P0、首步和到达阈值，未设置演员位置、目标、速度或碰撞。

两次验证覆盖同布局 v3、已挂载城镇居民和两份实档。跨场景未挂载→挂载、门状态跨世界顺序、无安全点时 F9 提示与存档一致性，以及临时角色碰撞仍待定向 QA。R01-D 的座椅、拒读拒写、避雨、分层和短窗继续按旧源码范围引用。G31 fair FAIL、OP-25 P1 OPEN、家内动态覆盖不足和镇区短窗 NOT_RUN 保留。

[本轮运行索引](evidence/g32/r01/pose_closure_e2/index.json)含启动时刻、退出、PID / birth、runner SHA256、档位衔接 SHA256 与监督遥测。原始隔离档和完整引擎日志仅留本机。可申请总控审核独立 L3 QA。产品和生产保持 HOLD。

---

## R01-E · 居民跨进程位置连续性

**DEV_GATE=PARTIAL · QA_LEVEL=L3 · QA_STATUS=NOT_RUN_PENDING_EXTERNAL_REVIEW · ENGINEERING_GATE=HOLD · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · RUNTIME_GATE=ATTESTED_DIAGNOSIS_ONLY**

候选生产源码 `bda9662e323b0d08b3d926436147e8f6b273bdf4`，提交前记录的工作 HEAD `bda9662e323b0d08b3d926436147e8f6b273bdf4`。唯一正式树 HS09-TE-G20，共享对象库 HS09-T01.6/.git，Git 树 3 棵，运行结束后可用 46.92 GiB。主档、G31/G32 候选及各备份共 6 个路径前后存在性及 SHA256 一致。07 原始 F5 SHA256 为 `4e10d2c8e77100e97e9e6866c59a4e3688c5d5bfcb98e09ef227862cca863dc6`，全程使用隔离副本。

### 根因与实机测量

旧版以建筑边界和室内缩进判断地面恢复。陈汐保存的潮讯站门槛点在大厅边界内，但在室内缩进带以外。F9 内两次 restore 都从同一个磁盘位置计算同一干燥外缘，因此位移未累加，却在下一物理帧前已横移 **0.950617 m**。F9 同步返回耗时 6.58 ms，同一物理帧内观测到 P0。原点支撑面高度与脚点仅差 0.000347 m，支撑面法线向上，实际胶囊无重叠。下一物理采样水平位移为 0.000 m，之后才有恢复行走和坡面碰撞。原 08 的 0.888 m 读数是同步外移后又开始往回走的结果。

| Resident | 磁盘→P0 水平偏移 | P0 锚点 / phase / target / dwell |
| --- | ---: | --- |
| 林岚 | 0.000000 m | cafe.counter / 0 / 0 / 9.417 s |
| 周砚 | 0.000000 m | grocery.porch / 1 / 3 / 0 s |
| 陈汐 | 0.950617 m | r01.marker / 2 / 5 / 0 s |

### 候选补正与边界

同布局 v3 且 G32 已启用时，加载在应用保存的门状态后检查居民实际脚下支撑和胶囊空间。支撑成立时保持 XZ，必要时对 Y 作小幅向上对齐。无支撑或穿透时只采用 1.20 m 内且通过同一物理检查的旧地形返回点，无有效恢复点时保留已挂载角色当前姿态与行为。合并同一次 F9 的位姿与日程数据，保留 yaw、phase、target、dwell 及行走目标。旧版档、旧布局与旧咖啡馆门廊继续走既有迁移路径。当前修改仅涉及 main.gd、resident_life.gd、resident_actor.gd 的加载链。未用修订后源码重跑旧保护矩阵、天气、分层、性能或独立 QA。

本轮 3/4 次 Godot 启动。第一次是仅记录输入、修正和赋值的诊断提交 `88d826a`，原缺陷已复现。第二次遇到测试脚本多行表达式语法错误。第三次遇到生产脚本对布尔条件的类型推断错误，由监督器回收。两处均已修正，最终 5 个 GDScript 文件通过离线语法解析，shell 通过 bash -n。连续两次启动未完成实机复核，按止损保留 1 次未使用。最终候选尚未经 Godot 语义编译或 F9 运行验证，原档复验与新 F5→独立 F9 仍是开项。初轮源码哈希与最终候选哈希分别列在运行记录。

| 次数 | 模式 | 退出 | 宿主完整样本 | 结论 |
| --- | --- | ---: | ---: | --- |
| 1 | 原行为＋定点诊断 | 1 | 3 | 复现 P0 外移，归因成立 |
| 2 | 修复候选原 F9 档 | 1 | 1 | 测试脚本解析失败，未进入 F9 |
| 3 | 修复候选原 F9 并准备新 F5 | 3 | 13 | 生产脚本初始化失败，由 supervisor 回收 |

生产 / 产品 HOLD，L3 独立 QA 待总控。R01-D 已通过的验证按原源码范围引用。G31 fair FAIL、G32 家内动态覆盖不足、镇区短窗未跑以及 OP-25/PERF-THERMAL-01 P1 OPEN 保留。候选及默认入口沿现行参数。下一次获准验证时用 canonical strict wrapper，传入 `restore --pose-closure --source bda9662e323b0d08b3d926436147e8f6b273bdf4`、原 07 隔离档以及 `-- --pose-input-sha <SHA> --pose-save-copy`，只有首轮复核通过才使用新的独立 F5 输出做 F9。

[位置连续性证据索引](evidence/g32/r01/pose_closure/index.json)含只读几何计算、热监督前置、三个进程的 PID/出生时间和过滤后的诊断数据。完整日志、实际存档和试用素材留本机许可隔离区。

---

**GLM 静态交接历史状态（2026-12-12）：DEV_GATE=PARTIAL · QA_LEVEL=L3 · QA_STATUS=NOT_RUN_PENDING_EXTERNAL_REVIEW · ENGINEERING_GATE=HOLD · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · RUNTIME_GATE=BLOCKED_HOST_POLICY**

R01 固定生产源码 `2766cd86d328fb7c8b44feb95f26f3c1e0b671d7`（`godot/` 相对 G32 `f6aa192` 增量 3 文件 +133/−39：`main.gd`、`resident_actor.gd`、`resident_life.gd`），测试驱动提交 `b17ad67`。下方 G32 首轮正文保留为历史记录，与本节冲突处以本节为准。

## R01-D · Codex 受监督运行接力

**DEV_GATE=PARTIAL · QA_LEVEL=L3 · QA_STATUS=NOT_RUN_PENDING_EXTERNAL_REVIEW · ENGINEERING_GATE=HOLD · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · RUNTIME_GATE=ATTESTED**

固定生产源码 2766cd86d328fb7c8b44feb95f26f3c1e0b671d7，与接力起点的 godot/ 内容相同。本轮修改测试驱动与 wrapper，保留第一轮的直线受阻和旧档停留未结束证据。全部 8 次已用，停止追加原生运行。接力起点 4634a4d，编制交接前本地 HEAD 2747d8a9ee9051b191ea4a536ac4994034e3eaaf。共享对象库 HS09-T01.6/.git，既有 3 棵工作树，可用 46.92 GiB。抽验原本地保全样本 3 份及公开基线的 5 个关键文件，原 123 件保全目录沿用。真实主档及 G31/G32 候选、备份共 6 项的存在性和可读项 SHA256 前后一致。

普通工具沙箱的 ps 仍受限，随后在获授权原生环境以非 Godot 睡眠进程核验出生时间、CPU/RSS、nominal 热态、电源与系统告警。退出标记缺失的负控触发 PID_ENDED_BEFORE_RECORDED_EXIT。补齐正常协议后正常退出，模拟止损由监督器回收。全部 Godot 用唯一目录和 canonical thermal-run，5 秒采样、210 秒单次上限，无 headless/import 开销。

- 存档保护为 PASS_SCOPED。G31 开、G32 关时，实物椅堵住后 C/F5 拒绝且主档不变，清障后站姿可保存。两套候选组合验证旧版坏档合法恢复及 G32 不兼容的主档、仅备份、坏主档配 G32 备份、缺 G32 标记 v3。代表 F9/F5 真输入及 API reason 均留证据。
- 天气用 R 键从 day 切到 overcast，再回到 day。三人身体接地，锚点水平距离为 bay_fisher 0.313 m, cafe_keeper 0.308 m, grocery_keeper 0.309 m。采样观察到未到达时继续走最后一段，晴天恢复各自中断的 phase。
- 按实走道路观察三人各自 far→mid→near，far 关物理，mid 恢复物理且动画速率为 0，near 恢复速率。全程各过渡间未越位。
- 陈汐走向 index 5 时 F5 新写 v3，独立 F9 恢复同一目标和 phase 后继续行走。首个采样延迟 104 ms，水平偏移 0.888 m，高度相对地面校正差 0.119 m，位置连续性 FAIL。旧通用地面恢复有合法边缘纠偏路径，本次未证明该点属于获准纠偏。保持生产源码和原始记录供定点复核。
- G31 副本的屋内家具、猫碗、背包与门状态核对通过的范围见运行索引。启动命令沿现有全栈入口，打开候选用 --g31-home-life --g32-resident-life，回退用 --no-g32-resident-life。复跑用 bash tools/godot/g32/r01_run.sh，档案使用隔离副本。

| 启动 | 运行 | 候选 | PID | 退出 | 完整宿主样本 |
| --- | --- | --- | --- | --- | --- |
| 1 | tidehaven-g32-r01.safety.jR1mmf | g32-off | 34891 | 0 | 3 |
| 2 | tidehaven-g32-r01.rollback.2Wu6Ws | both-off | 35266 | 0 | 2 |
| 3 | tidehaven-g32-r01.weather.iOgUez | on | 35430 | 0 | 6 |
| 4 | tidehaven-g32-r01.tiers.pnV621 | on | 35681 | 1 | 24 |
| 5 | tidehaven-g32-r01.save.CpplSC | on | 36473 | 1 | 22 |
| 6 | tidehaven-g32-r01.perf_home.DUBgjQ | on | 37266 | 1 | 17 |
| 7 | tidehaven-g32-r01.save_and_tiers.oE3T1C | on | 37847 | 0 | 21 |
| 8 | tidehaven-g32-r01.restore.Nf9zgK | on | 38556 | 1 | 3 |

家内短窗使用 M4 Forward+ Metal 1920×1080 Medium FSR2 .77，60 FPS / VSync。窗内结果见下表。动态路径累计 9.58 m，本轮运行器的动态覆盖判据为 12 m，帧时结果与路线覆盖分别登记。镇区另测受预算限制，保持 NOT_RUN。v1 居民段兼容、双开时的完整堵椅重复矩阵、雨中临时障碍以及镇区可交互性复核未跑。未开展独立 QA、Windows、人工音画或长期热态。G31 fair 动态 FAIL 和旧 G32 无监督历史样本沿原判。OP-25 / PERF-THERMAL-01 仍为 P1 OPEN / DIAGNOSED_PARTIAL。

| 窗口 | 秒 | FPS | P95 / P99 / Max（ms） | 结果 |
| --- | ---: | ---: | --- | --- |
| g32_home_rain_far | 31.01 | 57.30 | 19.214 / 20.428 / 22.072 | PASS |
| g32_home_rain_walk | 31.08 | 59.68 | 18.164 / 20.556 / 25.947 | PARTIAL · 帧时达线，路线不足 |

[原生运行与监督索引](evidence/g32/r01/runtime/index.json)记录锁定源码、运行 HEAD、runner SHA、时刻与宿主。完整日志和隔离档留本机许可区。范围包括 G32-R01 开发自测。待总控裁决是否进入独立 L3 QA，G33 待授权。

---

## R01 · 公共契约补正（开发自检，非独立 QA）

**本轮 Godot 启动 0 次（上限 8，含 headless / 失败 / 中断）。** 宿主策略拒绝 `ps`（`lstart` / `%cpu` / `rss` 均 `operation not permitted`），严格监督所需的 PID+birth 与进程采样不可得；`thermalState`（nominal）、电源、`kill(pid,0)` 可读。按令不使用无监督 fallback，`RUNTIME_GATE=BLOCKED_HOST_POLICY`，所有实机项 `NOT_RUN`。补正仅为静态修改 + 非 Godot 静态检查，故 `ENGINEERING_GATE=HOLD`。

| 项 | 事实 |
| --- | --- |
| 基线 | 生产树 `HS09-TE-G20`，分支 `te-g31/home-life`，开工 HEAD `03b11bb6eca8956b96fce808079dd388d7e12a99` 且干净；共享对象库 `HS09-T01.6/.git`；3 棵既有工作树，零新增 |
| 证据保全 | `/tmp/tidehaven-g32-*/` 与 `/tmp/g32` 现存 123 文件（2,674,310 B）逐文件 SHA256 后只读复制到本地忽略区 `handoff/g30_trial_evidence/g32/r01_private_raw/`（含 `PRESERVATION_MANIFEST.json`）；原件未动 |
| 天气 8/8 原件 | `/tmp/tidehaven-g32-weather.pOTlpp/run.json` 存在并已保全：源码 `a9dd2e1d0e20382f01c2caefb432af5d545f92d5`、PID 75143（manifest 自报，`pidAttested=false`）、03:43:21、8/8、无宿主遥测。判 `UNATTESTED_SHORT_WINDOW` 且**判据无效**（`target == shelterIndex`），不可继承为到达证据 |
| 启动数对账 | 磁盘可见 37 个带产物的启动目录（35 份 `run.json` + 2 个仅有 host/supervisor）；报告的 65 次中 28 次在上述目录无产物，记 `UNKNOWN`，未重跑。原索引 12 条 / 14 份 gzip，解压后与 `/tmp/g32` 定稿原件逐份 SHA 一致；01 为 G31 QA HEAD 上的只读审计，不是 G32 测试 |
| 热机 47 FPS | 仅存终端摘要文字，逐帧与 PID 遗失，`REPORTED_ONLY`，原 `run.json` 已被同名覆盖 |
| 三段性能 | P95 20.282 / 20.235 / 18.916 ms 无宿主热监督，统一改标 `UNATTESTED_SHORT_WINDOW`，不是受监督 PASS |
| 积分 | `UNKNOWN`（Agent 不可见） |
| 宿主异常（未解） | 推送后在本 Agent 沙箱内，本地 Git 对本轮新提交的对象查找间歇性失败（`bad object` / `could not get object info`，数十秒窗口交替；同一命令内 Python 可直接读取并解压该 loose 对象）。原因 `UNKNOWN`（`ps` 被阻断，无法枚举进程）。不影响已推送的公开快照：20 个增量文件已匿名 HTTP + SHA256 全量核对 |

### 已修（静态，全部 `NOT_RUN`）

- **A1** `save_session_state`：G31 动态座椅 F5 安全 guard 重新回到 `home_life != null` 之下，`residentSchedule` 标记单独设置，不再依赖 G32 候选。
- **A2** 主档 / 备份统一不兼容语义：`INCOMPATIBLE_HOME_LIFE` 与 `INCOMPATIBLE_RESIDENT_SCHEDULE` 在拒写、缺主档读备份、主档无效读备份三条路径一致拒绝，给出真实 reason 与对应提示；不兼容档不再归档为 `.corrupt`。缺 marker 的 v3 居民段在候选关闭时按不兼容处理。
- **B1** 避雨到达改为身体事实：接地且位于遮蔽锚点 0.32 m 到达半径内才算避雨，`shelter_legs` 记录实际走过的走廊段数；目标 index 不再等于到达。中途转向不再跳过未到达的 waypoint；`resume_phase` 在进入避雨时捕获，雨停回到被打断的活动点；雨中阻塞恢复可以执行。天气信号沿用 `lighting.set_weather` 的既有雨强度耦合（day 0 / overcast 0.36 / night 0.95），不是代理。
- **B2** near / mid / far 各自幂等：mid 物理保持开启，far→mid 不再留下一具冻结的身体。
- **B3** 日程行与位姿按同一解析路线长度校验（陈汐走廊解析为 6 点，原表 5 点，原实现在陈汐前往 `r01.marker` 时拒绝 F5）；途中的居民在对话结束与读档后继续走向目标，不再被记为已到达；未新增存档必需字段，v1/v2/v3 读取路径不变。
- **驱动** `life_runner.gd` 删除 `--g32-out` 无监督 fallback（无严格监督目录即退出）；避雨判据改为身体状态，归途在中景带停靠以真实经过 far→mid。新增 `tools/godot/g32/r01_run.sh`：每次唯一 `mktemp` 目录、要求已提交的干净源码、只走 `--thermal-run`。

完整逐条审查表（含 8 项额外发现与保留项）：[static-review.json](evidence/g32/r01/static-review.json)。

### 未施工（PARTIAL，登记待办）

远区逻辑节流；避雨进出防抖不对称（2 s 进、首帧出）；中景 `speed_scale=0` 期间骨骼冻结而身体可滑行；v3 行内 point 与 phase 的矛盾交叉校验；非 QA 路径下切换候选时不导入对方候选档且无提示（原 G32 隔离设计，提请总控确认）。有效主档 + 不兼容备份时备份被正常滚动覆盖，与 G31 语义一致，未改。

### 待验证（宿主 `ps` 可用后，经 `r01_run.sh`，仍受 8 次上限）

| 序 | 组合 | 命令（均 `tools/godot/g32/r01_run.sh <mode> …`） | 状态 |
| --- | --- | --- | --- |
| 1 | G31 on / G32 off：座椅堵塞与清除、F5 安全 | `rollback --g32-off --fixture <G32 槽>`；座椅安全复用 `tools/godot/g31/safety_qa.gd` + 真实 C/F5 | NOT_RUN |
| 2 | 两者 on：避雨最后一段、恢复原活动点、far→mid→near | `weather`；`tiers`（中景站位可用 `-- --g32-mid-stand x,z` 覆盖） | NOT_RUN |
| 3 | 活动中 F5 → 新进程 F9（含途中居民） | `save`，再 `restore --fixture <save 输出槽>` | NOT_RUN |
| 4 | 候选关闭主 / 备份矩阵其余组合 | 现有 `rollback` 仅覆盖「G32 槽 + 候选全关」与「仅关 G32」，其余组合未建夹具 | NOT_RUN |

旧 8/8、G32-E/F 通过记录均不作为上述各项的通过证据。

### 公开快照（R01 补正开发交接，非 QA 快照）

- 公开仓 `github.com/lancelee2026/tidehaven-coastal-study`，既有分支 `te-g31/home-life`，基线 `5bda5fdf8d58bc02c38d7039d06b984f2e54afac`（`91cdd47→5bda5fd` 仅 `TE-G32_RESUME.md`）；远端默认分支仍为 `checkpoint/t01.6.2-pre-asset-library`，未创建或删除任何分支标签，未强推。
- R01 公开提交 `824ba43caa3953e8d923f3633188c81a4ecf58b4`，20 文件 +1038/−84：`.gd` 4、`.sh` 1、`.md` 6、`.json` 4、证据 `.gz` 5。生产源码 3 个 `.gd` 与锁定生产提交 `2766cd86` 逐字节一致。
- 过滤：无试用猫模型与媒体、无私有存档、无原始私有日志、无凭据、无缓存；新增内容不含本地绝对路径。公开的 3 组早期记录为 gzip 字节等价衍生品，原件与映射表留在本地忽略区。
- 匿名核验：20 个文件逐一经匿名 HTTP 取回并与本地生产文件 SHA256 比对，20/20 一致。

---

固定生产源码 `f6aa192c9576aa5fbf1f635ed5fa12582ead7682`（`godot/` 相对 G31 `170cacda` 增量 6 文件 618 增 / 116 删），基础为 G31 生产源码 `170cacda7a5bbfb17d22ddb5b5e2e962fb57b631` 与 G31 QA HEAD `039c5d6706c04293f742d10f21fff69da25023b0`。唯一生产树 `HS09-TE-G20`，共享 Git 对象库 `HS09-T01.6/.git`。

## G32-0 · 基线审计

| 项 | 事实 |
| --- | --- |
| 三人 | 林岚 `cafe_keeper`、周砚 `grocery_keeper`、陈汐 `bay_fisher`；名字 / ID / 关系 / 旧任务 / 事实 / 奖励 / 模型 / 许可全部保留 |
| 现有 clip | 仅 `Idle / Walk / Talk / Wave / Drink`；**无 Sit / Work**，只有咖啡馆有 `Think`。日程的 work/rest/observe 只映射到实际存在的 clip |
| 路线不同源（实测为真） | `resident_actor._move_toward_route()` 用 `specification["route"][target]` 取门 ID，移动却用解析后的 `route[target]`；陈汐两者分别是 **44 点与 6 点**，索引语义完全不同。潮讯站门未注册为可交互门，故当时没关门卡死，但取门路径本身是错的 |
| 逻辑时钟 | `inventory.simulated_seconds`，起始 0.126 s |
| 天气 | 只有 `day / overcast / night`，无独立雨态 |
| 主档 | `user://tidehaven_save_v2.json`，SHA256 `2ee30d2dcfef6fd9bedca6d0e3f8fd20133771f1485a4c4bd385f69ca967e78a` |

审计器 `tools/godot/g32/audit.gd` 为只读，证据 `evidence/g32/01-baseline-audit.*`。

## G32-A/B · 统一解析 + 三点生活

每人一份「解析后 waypoint」事实源（stable point ID、world/local/building、door、activity、lookYaw、dwell、indoor、shelter），校验 / 运行 / 回档共用同一份，不再出现门与行走两张表。

| 人物 | 三点（活动） | 停留 s | 解析路线 | 门 |
| --- | --- | ---: | ---: | --- |
| 林岚 | `cafe.counter`(work,户内) → `cafe.porch`(rest) → `cafe.apron`(observe) | 34 / 24 / 18 | 6 点 | `cafe_wharf.door.2.40.2.40` |
| 周砚 | `grocery.counter`(work,户内) → `grocery.porch`(rest) → `grocery.apron`(observe) | 40 / 22 / 16 | 6 点 | `grocery_harbor.door.-2.40.2.40` |
| 陈汐 | `r01.street.0`(observe) → `r01.landing`(rest,户内) → `r01.marker`(work,户内) | 26 / 20 / 45（初始 260） | 6 点（原 44 点 spec 降为同一份） | 潮讯站未注册门，保留空 door |

- 落点实测接地：`groundGap` 最大 0.06 m（射线 +0.12 → -1.4），无悬空、无穿墙。
- 到达半径：普通 0.18 m，日程点 0.32 m（柜台前 0.25 m 净空不再反复 blocked）。
- 三人在缩短停留夹具下各自然到达并离开 3 点，`blockedShare` 全为 0.0，`residentsNotSynchronised=true`。
- 生产停留窗口内陈汐按 260 s 初始停留**不离站**，属正确行为；判定改为 `longDwellRespected`（生产停留超过窗口者必须仍在首点），三点到达由缩短停留切片证明，未放宽标准。

## G32-C · 天气响应

只用 `current_weather != "day"` 作坏天气，2 s 防抖（`WEATHER_HOLD`）。避雨沿解析走廊逐点步行回 `shelterAt`，不直线冲刺。

**本轮定稿复跑 PARTIAL**：R 键输入未送达，`wetRequested` 仍为 `day`，避雨链路未触发（`wetWeather / shelterUsesRoute / everyResidentSheltered=false`），属 `TEST_INVALID`。**R01 更正**：早前一次 8/8 通过的运行源码是 `a9dd2e1d0e20382f01c2caefb432af5d545f92d5`，不是同源码——其 `godot/` 相对 `f6aa192` 在 `resident_life.gd` 有 +34/−22（校验诊断、一个计数器、一个上报字段；`resident_actor.gd` 逐字节相同），且 8/8 的判据是 `target == shelterIndex`，不能证明实际到达。该原件未入原索引，R01 已保全并单列于 [evidence/g32/r01](evidence/g32/r01/index.json)。两次运行都保留，不以一次通过覆盖一次未触发。

## G32-D · 对话

对话仍是原 E 交互与原文案，只加一行日常状态语境（`contextLines`）。

- 周砚：语境「秤刚校过。你把拾到的东西放上来就行。」在交谈中显示，`driftWhileTalking = 0.0`，状态 `conversation`，看兑换清单照常打开商店。
- 关闭后回原活动与原语义点（`grocery.counter`，dwell 继续走）。
- 陈汐：室内合法站位接住原对话，「聊聊浅礁 / 今天只想看海」选项保留，语境行显示。
- 未重写故事、未加签到、未改奖励。

## G32-E · 存档 v3

`residentLife.version = 3`，新增 `schedules{point, phase, dwell, index}`；主档在候选开启时写 `residentSchedule: "g32"`。

- F5 → 新进程 F9：语义点与停留逐人还原（`259.87 / 33.87 / 39.87`），三人齐、无瞬移。
- 关闭候选：F9 拒读并保留原档，F5 前后 SHA256 不变（`922b088b…c99f`）。
- 两个候选同时关闭时，拒读信息命中家装门（「此存档需要开启小屋家装候选，原档保留」）。
- **仅关闭居民日程**（`--g31-home-life --no-g32-resident-life`）时，命中本轮新增门：`INCOMPATIBLE_RESIDENT_SCHEDULE`，原档 SHA 同样不变。
- 真实主档 `tidehaven_save_v2.json` 全程未被写入，SHA256 仍为 `2ee30d2d…e78a`；无 `.bak` 生成。
- JSON 读回为 float，版本与相位按整值接受（`int()` 比较 / 接受整值 float），不放松语义。

## G32-F · 分层调度（远镇与近景）

near（全物理 + 动画）/ mid（停骨骼 `speed_scale=0`，物理保留）/ far（停物理）三层，30 / 26 m 与 60 / 54 m 滞回，`Web=0`，无远处常驻全速、无无界轮询。

离返两次有限生命周期实测：near 3 人 → 步行 100 m 外出（相机到 `[-37.64, 11.64, -122.14]`）→ 全部 mid→far，物理关、动画冻结 → 步行返回 → 全部 near、物理恢复、动画 `1.0`。累计转换 6 → 12 → 18（每人每程 2 次，无抖动），远→近位置漂移 `0.0 m`。

家中（cottage 世界）时镇区 `districtAwake = 0`，无近层、无全速日程。

## 启动与复跑

```sh
bash tools/godot/ocean_energy_s1/run_fullstack.sh \
  --runner "$PWD/tools/godot/g32/life_runner.gd" --slot /tmp/g32/slot.json \
  -- --g31-home-life --g32-resident-life --g32-check life --g32-out /tmp/g32 \
  --g32-source "$(git rev-parse HEAD)"
```

- `--g32-check`：`life | life_fast | weather | talk | save | restore | rollback | tiers | perf_home | perf_town`。
- 隔离槽必须位于监督运行目录内（`slot.json`），否则 manifest 报 `DISPLAY_OR_SLOT_MISMATCH`。
- 回退：把 `--g32-resident-life` 换成 `--no-g32-resident-life`（同时关闭家装用 `--no-g31-home-life`）。
- **R01 更正**：原先「`ps` 被阻断，严格 supervisor 只能走 `--g32-out` 无监督模式」的做法已撤销，属工程违规而非允许的 fallback。现只能经 `tools/godot/g32/r01_run.sh <mode>` 启动（唯一 `mktemp` 目录 + `--thermal-run`），无监督启动一律拒绝。宿主 `ps` 仍被策略阻断时结果为 `RUNTIME_GATE=BLOCKED_HOST_POLICY`，不启动。

## 门禁

| 门禁 | 结果 | 依据 |
| --- | --- | --- |
| G32-0 | PASS | 基线矩阵、clip 实况、双路线源缺陷实证、旧档 SHA |
| G32-A | PASS | 三人 ID / 角色 / 模型 / 许可 / 旧任务不变；三点解析、接地 ≤0.06 m、门与路线同源 |
| G32-B | PASS | 缩短停留切片三人各到达并离开 3 点，阻塞 0.0，不同步 |
| G32-C | **PARTIAL → R01 FAIL（静态已修，待验）** | 定稿复跑 R 输入未送达（`wetRequested=day`）；早前一次 8/8 发生在 `a9dd2e1`（非定稿 SHA），且判据是目标 index 而非实际到达。R01 静态修复最后一段与恢复，实机 `NOT_RUN` |
| G32-D | PASS | 语境行、零位移、商店照常、关闭回原语义点；陈汐原任务选项保留 |
| G32-E | R01 更正：**FAIL（静态已修，待验）** | 原记 PASS。R01 静态审查确认：陈汐前往 `r01.marker` 时 F5 被拒；候选关闭时不兼容主档被当作损坏档；G31 座椅 guard 被跳过。均已静态修复，实机 `NOT_RUN` |
| G32-F | R01 更正：**PARTIAL** | 原记 PASS。far→mid 未恢复物理；原离返实测未在中景带停靠，不能证明该转换。已静态修复，实机 `NOT_RUN` |
| 性能 | R01 更标 `UNATTESTED_SHORT_WINDOW` | 原记 PASS（有界短窗）。三窗均无宿主热监督与 PID 佐证 |
| WORKSPACE_GATE | PASS | 3 棵 Git 工作树（生产树 2.0 GiB，可用约 48 GiB），无残留 Godot / supervisor；公开过滤快照已推送至 `te-g31/home-life` @ `91cdd47`，匿名哈希 5 项 + 2 份证据全通过 |

### 性能两窗（定稿源码）

M4 16 GB、Godot 4.7.2 Debug、Forward+ Metal、1920×1080 Medium / FSR2 0.77（内部 1478×832）、60 cap + VSync。

| 窗口 | 秒 | FPS | P95 / P99 / Max (ms) | 场景 |
| --- | ---: | ---: | --- | --- |
| 家内雨夜远镇 | 31.10 | 54.8 | 20.282 / 20.785 / 21.560 | cottage 夜景，镇区无人近层 |
| 家内动态 | 31.12 | 56.5 | 20.235 / 22.412 / 91.936 | 实走 9.63 m / 4 航点，含一次 91.9 ms 长帧 |
| 镇中走动 | 31.08 | 59.3 | 18.916 / 25.550 / 47.300 | 实走 13.72 m / 2 航点，三人 near，含一次真实对话 |

阈值 FPS ≥45、P95 ≤23.012 ms。热态无法取证，不引用 G31 fair 结论。窗口标签沿 G22 惯例写作「雨夜」，引擎只有 `day/overcast/night`，实测 `weather=night`，无独立雨态。

**热机复跑记录（保留，不掩盖）**：家内动态窗曾为 47.0 FPS / P95 24.659 ms（p99 26.193 / max 28.549，`distanceM=0.0`，即该窗玩家实际未移动）。该次运行=源码 `4f70437`、04:06:44 启动的 `perf_home`，其 `run.json` 已被 04:18–04:19 定稿窗口同名覆盖；**逐帧序列与 PID 不可复算**，仅存当日 04:10:03 终端摘要文字。数值如实登记，说明本机型短窗对机温敏感，与 OP-25 一致。

## 未完成 / 待外审

- G32-C 天气响应需一次干净复跑（R 输入送达）才能判定，当前 PARTIAL。
- 人工观感（居民日常生活自然度、雨避行为观感、远景停留）未签收，归 LIFE-ART。
- 长时间热稳态、等价 Release、可靠 GPU 帧时继续归 PERF-THERMAL-01 / OP-25（P1 OPEN / DIAGNOSED_PARTIAL），本轮不重开。
- 产品门与发行门 HOLD；未启动独立 QA、G33/G34、能效专项、ENV-ART、发行入口切换。
- 早期运行证据：R01 已把 `/tmp/tidehaven-g32-*/` 与 `/tmp/g32` 现存 123 份文件保全到本地忽略区（系统重启不再丢失），其中 3 组小型必要记录脱敏核对后进入公开 `evidence/g32/r01/`。早期通过记录仍不进入原索引，也不作为通过证据。

## 公开快照（第一次许可过滤交接）

- 公开仓 `github.com/lancelee2026/tidehaven-coastal-study`，既有分支 `te-g31/home-life`，基线 `6f23a2d`（G31 QA）。
- 本轮提交 `91cdd470e8a0ec35dcca4dd855d3a02c4bcedf44`，29 文件 +2593/−183；生产源码增量 6 文件与 `f6aa192` 逐字节一致（匿名比对通过）。
- 过滤：仅 `.gd` / `.json` / `.md` / 证据 `.gz`；无试用猫模型与媒体、无私有存档、无凭据、无缓存、无还原包。`.gitignore` 既有 `cat_domestic_tabby.glb` 规则未动。
- 匿名核验：`resident_life.gd`、`TE-G32_RESUME.md`、`evidence/g32/index.json`、`life_runner.gd`、`CAPABILITY_REGISTER.md`、两份证据 `.gz`、`review.json` 的 SHA256 全部与本地一致。
- 误推说明：首次推送误用 `HEAD:main`，在远端新建了一个同名分支；已确认远端默认分支为 `checkpoint/t01.6.2-pre-asset-library`，随即 `--delete main` 复原，未改写任何历史、未强推、未触碰既有分支标签。

私有存档、试用猫媒体与本机日志始终留在本地许可区。

[证据索引](evidence/g32/index.json)

## 独立 L3 QA · 锁定 bda9662

**DEV_GATE=PARTIAL · QA_LEVEL=L3 · QA_STATUS=PARTIAL · ENGINEERING_GATE=READY_TO_ADVANCE · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · RUNTIME_GATE=ATTESTED**

生产源码 `bda9662e323b0d08b3d926436147e8f6b273bdf4`，实际开发交接和本轮运行 checkout `a9b56ad231b8ae164268b98a3fd17de14af47e57`，E2 开发运行 HEAD `87a6254c8edb2fcc653ea46ad91c29a7afcf01ba`。开发公开 [ff5844b](https://github.com/lancelee2026/tidehaven-coastal-study/commit/ff5844bd733e3dad0648f09d62ba63b949f8ef6d)。相对 c423c34 的 16 文件增量与本次独立 QA 的生产目录 diff 均为零。真实主档、两候选与各备份六档的存在性与哈希前后一致。原有三树、共享主库 `HS09-T01.6/.git`，约 13.32 GiB、可用约 45 GiB，无新增 worktree 和残留运行。实际使用 8/8 次严格监督 Godot 启动，包含测试夹具失败。

| 切片 | 独立裁决 | 证据与范围 |
|---|---|---|
| QA-0 | PASS_SCOPED | 复核上游三索引及对应 gzip、可取得的私有哈希、运行 HEAD/diff、runner SHA、PID、宿主相位与六档指纹。非 Godot 监督先验通过，再使用 M4/Metal Forward+ 全栈、1080p Medium FSR2 .77、60/VSync、严格 5s/210s。原三人 ID 与角色保持，模型使用现有 Idle/Walk/Talk 等，Think 仅林岚，Sit/Work 缺失。 |
| QA-A | PARTIAL | G31 on/G32 off 真实隔离档 C/F5，阻挡时拒绝起身/保存、清障后通过。新保护矩阵的两次组合在准备阶段未认可夹具，未执行矩阵，按两次止损；R01-D 同负控的拒读、拒写、兼容备份恢复及真实按键证据在拒读写 gate 未变范围继承。不能把新版成功 F9 的应用链推定为旧档所有字段均已独立复验。自动奖励回滚、全套 v1/v2 迁移 NOT_RUN。 |
| QA-B | PARTIAL | 实际 R 触发 day → overcast → day，玩家起点与缩短 dwell 明确标注。三人各真实走完避雨末段，接地距锚点约 .308–.313 m，均恢复原被打断 phase。镇区短窗前用真实 E 与周砚对话并退出。林岚在生产参数镇区窗实际移动 2.7 m 并到达一次。 生产停留全周期、全员多语境、全部商店/任务入口与临时阻挡后的路线恢复未全测。 |
| QA-C | PASS_SCOPED / 降级提示 PARTIAL | 独立真实 E2 新档副本 F9 同步 P0 三人 XZ 为 0，距离和朝向、支撑与穿透、四个初始物理采样及陈汐实际继续到达通过。E2 的旧档原 F5→新进程 F9 链由原件复算继承，新轮未写自然 travel F5。town 的店铺为连续地图内嵌柜台；独立切到单独小屋只用 API 夹具。随后真实 F9 回 town，三人跨挂载 P0 XZ 都为 0、支撑/日程通过，保存门状态匹配。首次跨场景驱动误用已卸载 town，保留原错误；第 8 次修正先 F9 后测量。+4 m 故障档实测保留陈汐安全现位、原文件不变、另槽 F5 与现位一致；引擎报无支撑，玩家仍收到通用成功提示。临时角色碰撞及受控近处纠偏未独立验证。 |
| QA-D | PARTIAL | 独立实走两向道路，三人各观察到约 30/26、60/54 m 滞回，far 停物理、mid 恢复物理但骨骼暂停、near 恢复动画。回近区后两秒移动判据未成立，保留失败，未由此推断永久卡住。独立镇区走动 31.017 s、13.70 m（2 个路点）、59.999 FPS / P95 18.809 ms / P99 19.840 / max 25.862，无 >50 ms，逐样 nominal / AC_FULL，首末有焦点，GPU 帧时缺测。 家内沿用 R01-D 静态 57.297 FPS / P95 19.214 ms，动态 59.682 FPS / P95 18.164 ms 仅 9.58 m，低于 12 m，独立补窗未执行。原 G31 fair 动态 P95 26.174 ms FAIL 保留，OP-25 / PERF-THERMAL-01 仍 P1 OPEN / DIAGNOSED_PARTIAL。 |

独立 E2 复算从磁盘和同步 P0 坐标提取，开发两次 P0 高度及 XZ 误差、yaw 误差均为 0，最大支撑差 0.000756 m，陈汐接地距锚点 0.302540 m。开发实际 travel F5 的脚点误差 0，target=5、dwell=0，另一个进程确实读取相同哈希。独立 F9 复跑入口如下，私有档仅用本机哈希匹配原件，启动器会另建隔离副本。

```sh
bash tools/godot/g32/r01_run.sh restore --pose-closure \
  --fixture "$verified_e2_f5" \
  --source bda9662e323b0d08b3d926436147e8f6b273bdf4 \
  --pose-input-sha b9b2340b2db247711899060bd745cea192e17d6d2595ce2bd3a710eb88abed73
```

受监督的本地试玩可使用同一正式树的 canonical 入口，使用全新 `/tmp` 目录与相应 QA runner，复跑默认不切 G18、不覆盖用户进度。执行令内的 API/故障夹具仅用于验证跨场景和不可能档案。公开仅过滤事件、统计、可复算工具及增量文档。历史 R01 的中景滑行、远区逻辑节流、ENG-12、RENDER-JITTER-01、猫用品及许可、OP-01..25 均保留。受测合法存档和通路未发现新增 P0 或当前阻断 P1，建议技术 PARTIAL 收口。停等总控外审与负责人，G33/G34、能效与美术建设均待另行授权。

[独立证据索引](evidence/g32/independent/index.json) · [开发谱系与复算](evidence/g32/independent/development-audit.json) · [宿主预检与六档一致性](evidence/g32/independent/preflight.json)

### 本机候选试玩

在 `HS09-TE-G20` 使用新存档槽，按需要复制已核验的本地候选档到该槽后用 F9。以下是人工试玩入口，自动 QA 使用上面的受监督命令。

```sh
play_dir="$(mktemp -d /tmp/tidehaven-g32-play.XXXXXX)"
bash tools/godot/ocean_energy_s1/run_fullstack.sh --slot "$play_dir/slot.json" --g31-home-life --g32-resident-life
```
