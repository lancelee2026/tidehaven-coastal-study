# TE-PERF-RENDER-02-DIAGNOSTIC｜独立离线证据 QA 审查报告与勘误

- **日期**：2026-12-18 · **阶段**：L3 诊断证据独立离线 QA（第二次许可过滤 GitHub 快照，**不授权施工或实机运行**）
- **固定锚点**：唯一正式生产树 `HS09-TE-G20`（分支 `te-g31/home-life`，`0` 生产 remote，`3` 登记 worktree，`0` 临时 worktree）· 锁定生产源码 `b58ff448c307ac7fa614f312c768b80d82def9f4`（与 R02 `1f0ebac9226e87ed2738f9582195a9c8bff5e37c` 零差异）· 本地诊断交接 HEAD `74f0d8c7a04f9ddef13f44f91edce8ddee2a8842` · 公开诊断父快照 `66ad4d01fb26373ba02fee7cb8a2b92d79a666d5`（前序公开父快照 `fa192d6b189115425778b6a3b62bff6f0d018a4e`）
- **双口径生产树核验**：本地全量 `godot/` **`474` Blob**（树 SHA `dd938212d912b6078f36865830dc282142431ffd`）；公开许可过滤 `godot/` **`467` Blob**（树 SHA `096cef7722a9c4d088953b2dd752ba87fa73b6c6`，排除 `7` 项受限/导入 Blob，共享 `467/467` 零差异）
- **独立会话与预算披露**：干净独立会话 **Antigravity Gemini 4 Neon (High)**（零前序开发上下文；无 Astra High 或额外高推理子 Agent；诚实披露与诊断会话同模型家族边界，通过全量确定性 Python 原始文件复算对冲）。**离线预算严格归零**：Godot 启动 `0`、`sample/xctrace` `0`、正式性能窗 `0`、热测 `0`、单变量消融 `0`、生产改动 `0`、新 worktree `0`、Xcode 安装 `0`、遗留目标进程 `0`；历史工具与证据原件 `0` 改动。

---

## 1. 独立离线 QA 分项裁决（诊断交付与根因裁决严格分离）

| 审查项 | 裁决 | 核心依据与限制 |
|---|---|---|
| `SOURCE_PROTECTION_QA` | **`PASS_SCOPED`** | 本地 474 Blob / 公开 467 Blob 树哈希与 R02/`b58ff448` 逐字节一致；历史工具/证据零改动；`index.json` 全量 SHA-256 吻合；19 路径真实存档只读聚合 SHA-256 不变（`1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412`，1 存在 / 18 缺席）；ROLLBACK 三项 P1 保持 `CLOSED_VERIFIED_SCOPED` 不重启 |
| `FRAME_RECOMPUTE_QA` | **`PASS_SCOPED`** | 直接由 `raw/d1_frames_and_telemetry.json.gz` 独立复算全 844 帧：`16.503726 s`、`mean 19.554 ms`、`P95(fl/NR) 25.226/25.227 ms`、`max 108.871 ms` (`f=594`)、`>33.333=8 / >50=4 / >100=1`；有效进程 `1`、补跑 `1`、sample `1`、退出 `0/0`、8/8 `nominal+AC_FULL`。记录 `f=0` 起点、P50 与 FPS 舍入口径勘误 |
| `CLOCK_ALIGNMENT_QA` | **`PARTIAL`** | 3 点桥接漂移 `-0.011 / +0.005 ms`、PID/出生时间、IPC `4.975 ms`、启动至头 `67.282 ms` 及 `10408.220..13408.220 ms` 覆盖 `f=594` 均复算成立；但桥接漂移非逐样本时间精度，且内部采样扰动对比子集并非严格同一场景/路线阶段的可比样本，不能证明 `f=594` 数值完全未受 profiler 影响 |
| `PROBE_SEMANTICS_QA` | **`PARTIAL`** | 实证 `process_frame` 先于 `_process`、`±100000` 优先级完整包裹生产 `_process/_physics_process`（正对照 `f=477` `36.391 ms`）；但检出 `interToProcStartMs` 文档矛盾、`drawSyncOtherResidualMs` 公式失效（842/843 帧归零）及跨帧字段对齐偏移；追加修正残差 `106.662 ms`（仍非 GPU 独占计时） |
| `STACK_EVIDENCE_QA` | **`PARTIAL`** | 独立验证主线程 `1,295` 分母、三处互斥等待 `662+276+58=996/1,295 (76.91%)`、驱动提交 `71`、`0` 编译命中；但勘误线程数 `27` 独立 OS 线程 vs `28`/`35`、worker `12,902` 与 `118` 互斥等待嵌套不可相加、`AGXMetal` 直接命中 `26/40`、`SpaceBudget` 总数 `2,503/60,115` 非 `2,493/59,815` 及 `481/1.08M` 资产口径 |
| `CSM_PROPOSAL_REVIEW` | **`PARTIAL`** | 仅审查不执行 `DIAG-CAND-01`（`WorldSun.shadow_enabled` A/B/A）：收紧为单变量（去备用 `SHADOW_ORTHOGONAL`）、完整 16.5 s 原路线、转换期排除、双控制段 `>=80 ms` 且 `T<50 ms` 并相对两控制段均降 `>=50%` 的保守联合判据、`INCONCLUSIVE` 分支、Xcode 粗估与磁盘口径澄清及范围例外风险 |
| **`DIAGNOSTIC_INDEPENDENT_QA_STATUS`** | **`PARTIAL`** | 离线复核确认 D1 复现与核心方向有效，但须带本轮勘误与严格口径边界生效；**绝不将离线 QA 解释为新实机复现** |

- **核心根因与通道状态维持锁定**：**`TURN_REPRODUCTION=OBSERVED`**（由既有 `b58ff448` D1 原始帧确认）· **`GPU_CHANNEL_TIMING=UNKNOWN`** · **`ROOT_CAUSE_STATUS=SUSPECTED`**（禁止 `CONFIRMED`）。

---

## 2. QA-A 原始帧与预算独立复算及勘误

直接解压 `raw/d1_frames_and_telemetry.json.gz`（`validD1Run.run.diagFrames`，未用 summary 输入）复算：

- **全 844 帧（`f=0..843` 连续）**：`sum(wallMs) = 16503.726 ms`（与 `(ticksUsec[843] - windowT0Usec)` 精确一致，逐帧 ticks/windowMs 误差 `0.000 ms`），`mean = 19.554 ms`，`P95 floor (idx 800) = 25.226 ms`，`P95 nearest-rank (idx 801) = 25.227 ms`（线性插值 `25.22685 ms`），`P99 NR (idx 835) = 31.733 ms`，`max = 108.871 ms`（`f=594`），`>33.333 ms = 8`、`>50 ms = 4`、`>100 ms = 1`。
- **QA-A 勘误 3 项**：
  1. **FPS 舍入差异（`0.001 FPS`）**：精确时长 `16.503726 s` 下 `844 / 16.503726 = 51.140 FPS`（开发报告/RESUME/review.json 口径）；若先舍入 `16.504 s` 再除则为 `51.139 FPS`（`d1-summary-and-clock-alignment.json` 口径）。两者均为 `DIAGNOSTIC_ONLY`，严禁代入正式性能门禁。
  2. **偶数样本 `n=844` 的 P50 口径**：真正统计学中位数 `(s[421]+s[422])/2 = (19.070+19.076)/2 = 19.073 ms`；`floor` / nearest-rank (`idx 421`) = `19.070 ms`；开发 `build_evidence.py:86` 取 `s[n//2] = s[422]`（上中位数）= `19.076 ms`。
  3. **首帧 `f=0` 非完整起点**：`diag_turn_spike.gd:385-386` 在 `_window()`（含 `_audit_window()`）前即置 `_diag_prev_pf_us = _diag_t0_us`，故 `f=0`（`15.814 ms`）非完整相邻 `process_frame` 间隔，且残留前序帧 `_diag_proc_end_us` 致 `interToProcStartMs=-1.0`、`procEndToPfMs=17.149 ms > wallMs`。剔除 `f=0` 后 `n=843` 帧（与继承 `_on_sample_frame_s2a` `windows[0]` 的 843 帧一致）：`mean 19.559 ms`、`P95 fl/NR 25.226 / 25.227 ms`、`max 108.871 ms`、阈值计数不变。
- **预算与保护核实**：有效进程 `1`（`gamePid=94464 / loggerPid=94466 / exit=0,0 / stop=null`）、技术无效补跑 `1`（`gamePid=94411 / exit=1 / 0 帧 / sample 未触发`）、`sample` `1`（`exit=0`）、宿主热样本 `8/8 nominal + AC_FULL + pmsetThermWarn=false`、`manifestErrors=[]`、原 4 航点路线与零系统消融全部核实。

---

## 3. QA-B 探针时间语义勘误与时钟/扰动边界

实读 `diag_turn_spike.gd`、`sampler_arm.py`、`run_diag.sh`、`ocean_art_01/native.gd`、`perf_thermal_01/runner.gd`、`g20/qa.gd` 与 `player_controller.gd`：

1. **真实时间顺序与优先级**：生产代码 `godot/` 中 `0` 处自定义 `process_priority` / `process_physics_priority`（均默认 `0`），`DiagSpanStart/End`（`±100000`）有效包裹生产 `Node._process` / `Node._physics_process`（不含引擎内部 `INTERNAL_PROCESS`）。实测 `f>=1` 恒有 `interToProcStartMs + sceneProcSpanMs + procEndToPfMs == wallMs`（误差 `0.000 ms`），证实 Godot 4 `SceneTree.process_frame` 先于 `Node._process` 发出：顺序为 **`process_frame[i-1] → (~0.03 ms) → Node._process[i-1] (sceneProcSpanMs) → call_deferred + RenderingServer::draw[i-1] + Metal 提交/GPU/VSync 同步 + OS + 下一迭代 physics_process[i] (physSpanSumMs) → process_frame[i]`**。正对照 `f=477`（`sceneProcSpanMs=36.391 ms, pend 0→16`）与末次分块事件（`wMs=9231.284 ms` 紧随 `f=486` `9230.745 ms` 之后）进一步交叉印证。
2. **残差公式勘误（保留原字段，追加正确口径）**：
   - `diag_turn_spike.gd:317-321` 的 `interToProcStartMs` 文档与真实顺序矛盾；`line 203` 的 `drawSyncOtherResidualMs = max(0, interToProcStartMs - physSpanSumMs)` 在当前顺序下**无效**——导致 **842/843 帧（`f>=1`）归零**，唯一非零帧 `f=542`（`0.219 ms`）仅因 `f=541` 在 `_on_diag_frame()` 内写 `sample_trigger.json` 耗时 `0.550 ms` 抬高了 `f=542` 的 `interToProcStartMs`（`0.584 ms`）。
   - **修正后非 `_process`/非 `_physics_process` 残差**为 `max(0, procEndToPfMs - physSpanSumMs)`：在 `f=594` 上为 **`107.754 - 1.092 = 106.662 ms`**（占 `97.97%`）。**严格声明**：`procEndToPfMs` 与修正残差 `106.662 ms` 均**不是 GPU 独占计时**（混含 `call_deferred`、引擎内部更新、`RenderingServer::draw` CPU 录制、驱动提交、GPU/VSync 同步、OS 调度及探针外物理开销）；禁止复用旧 `drawWaitMs` 归因。
3. **跨帧字段语义偏移**：记录 `i` 的 `sceneProcSpanMs` 属上一迭代 `i-1`；`yaw`/`feet` 采于 `process_frame[i]`（在 `await physics_frame` 之后 `_mouse_rel` 刚生效）；`dc` 反映上一已渲染帧（如 `f=592` `yaw` 已转 `-125.34°` 而 `dc` 仍 `1,735`，`f=593` `dc` 才跃至 `2,447`）；`renderCpuMs` 相对 `dc` 存在 1 帧管线延迟（`f=593` `dc=2,447, rCpu=1.220` → `f=594` `rCpu=4.810`）。因此**不能将记录 `i` 的 `yaw`、`dc`、`renderCpuMs` 视为同一 GPU 执行帧**。
4. **时钟桥接与采样扰动可比性**：3 点桥接漂移（`-0.011 / +0.005 ms`）与 `10408.220..13408.220 ms` 覆盖 `f=594`（`11360.348..11469.219 ms`，余量 `+952.128 / +1939.001 ms`）仅证明时间区间包裹，不等于逐样本精度或单帧栈归属。开发对比子集 `leg4StraightPreSample`（`f=458..545`, `dc 291..1593` 均值 `1449.4`, 混入 Leg 3→4 转向交替 `dyaw=0` 长帧 `f=468/476` 与 10 次分块挂载）vs `leg4StraightInSample`（`f=546..586`, `dc 1558..1631` 均值 `1598.3`），以及 `leg5` 采样中（混入折返中 `dyaw=0` 帧）vs 采样后（远海 `dc 477`），**并非严格同一场景/路线阶段的可比样本**（仅取分块后 `f=488..545` 对比差 `+0.033 ms`，但 `dc` 仍单调上升）。历史无 profiler 的同类尖峰支持问题真实存在，但不能证明本轮 `108.871 ms` 数值完全不受 profiler 影响。

---

## 4. QA-C 原始 `/usr/bin/sample` 与资产口径独立核查

直接解析 `raw/d1_sample_filtered.txt.gz`（2,932 行）：

1. **线程与 DispatchQueue 口径勘误**：调用图共 **`35` 个顶层条目**（`d1-sample-analysis.json` 记为 `threadCount=35`），其中 **`27` 个独立数字 OS 线程 ID**（22 个常驻线程 + 5 个 GCD 工作线程，`5×1295 = 6,475 = 6,384 + 91` 样本严格守恒），**`7` 个 `Thread_<multiple>` DispatchQueue 聚合桶**；因 `Thread_13272236` 出现 2 次（常规 `1268` + `DispatchQueue_248` `1`），非 `<multiple>` 条目数为 `28`（即开发报告误写“28 线程”的由来）。**严禁称 35 个或 28 个物理线程**；确认无独立 RenderThread。
2. **主线程互斥等待与编码核验**：主线程分母 **`1295`** 确认准确。`IOSurfaceSharedEvent waitUntilSignaledValue`（`662`）、`CAMetalLayer nextDrawable`（`276`）、`_MTLCommandBuffer waitUntilCompleted`（`58`）三分支严格互斥，合计 **`996/1,295`（`76.91%`）**。勘误：`0x3ff6430` 子树 `40` 样本中直接符号化命中 `AGXMetalG16G_B0` 仅 **`26`** 样本（主线程全计 `36` 样本含 `dealloc` 5 与 `0x3fbdb04` 5）。强调：常态 VSync/drawable 等待本身亦可占高比例；样本比例非精确墙钟或 GPU 耗时；Godot 剥离地址（`0x771fc0`/`0x771ea4`/`0x771cd8` 等）仅按上下文推断而非符号化；3 s 聚合树（~145 帧）无法判定 `f=594` 位于何处。
3. **驱动提交、Worker 嵌套勘误与编译器命中**：`com.Metal.CommandQueueDispatch`（DQ_265 `69` + DQ_278 `2`）合计 **`71`** 样本于 `IOGPUCommandQueueSubmitCommandBuffers`（36 `mach_msg2_trap` + 35 `iokit_user_client_trap`）确认准确。`WorkerThread 0..9`（`12,950` 样本）真实互斥划分：`0x66101d8` 空闲等待 `12,902` (`99.63%`) + `0x66101ac` 活跃任务 `37` (`0.29%`) + 其他循环 `11` (`0.08%`) = `12,950`；**勘误**：开发 JSON 中 `mutexWaitOnWakeSamples=118` 有 `112` 个嵌套在 `0x66101d8`（`std::condition_variable::wait` 唤醒重锁）内，不可与 `12,902` 相加。`MTLCompiler` / `new*PipelineState*` / `MTLLibrary` 确为 **`0` 命中**（仅 1 样本 / 2 嵌套行 `setRenderPipelineState:` 状态绑定）；但未观察到编译栈或 worker 聚合空闲均**不能绝对排除**采样间隔（实际均约 `2.32 ms`）漏过的短时路径或瞬时 CPU burst。
4. **`SpaceBudget`、`WorldSun` 与 `481/1.08M` 资产口径勘误**：
   - 独立汇总 `SpaceBudget` 全部 8 个区域：`sourceSurfaces = 180`、`occluderTriangles = 2503`（开发报 `2,493`，**少算 `10`**）、`shadowTriangles = 60115`（开发报 `59,815`，**少算 `300`**）；其中 `cottage` 仅占 `26` 面 / `10,828` 阴影三角 / `728` 遮挡三角，其余 7 栋属约 230 m 外盐风镇（超出 `WorldSun` `62 m` 阴影距）。
   - `WorldSun` 配置核验：分辨率 `2048` 来自静态 `godot/project.godot:29`（D1 运行期未直查）；模式 `SHADOW_PARALLEL_4_SPLITS (2)` 与距 `62.0 m` 经静态 `lighting_env.gd` 与运行期 `manifest` 双重核实，且 `WorldSun` 为日间海面唯一活跃阴影光源。
   - `481` / `1.08M` 口径澄清：`1,079,567` 三角为 `cottage_a87_phase1.glb` 静态资产总量（437 网格 / 500 图元）；`481` 来自历史 `perf-render-01/attribution.json:188` 的 `WL/cottage_a87_phase1` 整棵子树 `shadowOn` 节点数（D1 未重采）。**资产/子树总量绝不等于当帧 CSM 阴影 Pass 实际提交量**；逐级联阴影提交与 GPU 耗时维持 **`UNKNOWN`**。

---

## 5. QA-D 唯一单变量提案审查（仅审查，不执行）

仅审核 `DIAG-CAND-01`（`WorldSun.shadow_enabled` A/B/A），**禁止本轮执行或混入备用变量**：

1. **归因边界**：开关 `WorldSun.shadow_enabled` 隔离的是**整个方向光阴影路径及其关联 CPU/驱动/GPU/着色负载**，而非单个 CSM 级联 Pass；A/B/A 仅能支持或削弱方向光阴影对症状的因果贡献，不能直接证明 GPU CSM Pass 毫秒数，亦不能彻底排除部分贡献。
2. **收紧后若单独获批的执行契约**：
   - **唯一变量**：仅切 `WorldSun.shadow_enabled`（移除开发提案中 `[or SHADOW_ORTHOGONAL]` 备选项）；确认 `T` 段不调用 `set_weather()`（`lighting_env.gd:489` 会重置 `shadow_enabled=true`），逐帧记录 `shadow_enabled` 并在 `C2` 验证恢复；**严禁挂 profiler**。
   - **三段同路线**：使用完整 **16.5 s 原路线**（不截断为 14 s），相同入口、朝向、速度、转向、天气、波相/流式准备、画质、SDFGI/OA01/R02 与热/电/存档保护；每段相同预热稳定标准，显式记录并**排除** `shadow_enabled` 切换初期可能引发的首次 pipeline/shader-variant/shadow-atlas/cache/资源重配转换帧。
   - **预注册区间与收紧判据**：预注册 Leg 4→5 位置/朝向区间（`feet.x <= 20.5`, `yaw -105°→-155°`）并同时保留完整帧与固定事件窗；要求 `C1↔C2` 直行均值漂移 `<= 0.5 ms`、热态/路线/流式/稳定性一致、且两控制段均复现 `>= 80 ms`。仅当 **`T < 50 ms` 且相对 `C1` 与 `C2` 均下降 `>= 50%`**（保守联合条件）方支持方向光阴影因果贡献；若 `T >= 80 ms` 仅表明关该方向光阴影不足以消除尖峰（非彻底证伪 CSM 贡献）；任一控制未复现、条件漂移、落入 `50..80 ms` 区间或单侧降幅不足，一律裁定 **`INCONCLUSIVE`**，**禁止补刷**。绝不把关阴影当生产修复或正式性能通过。
3. **Xcode 成本、磁盘与范围例外**：开发所列 Xcode `15–30 GiB / 12–20 GiB / 20–45 min` 仅为未经实装核验的粗估，不宣称 `xctrace` 是唯一工具或必然得出逐 Pass 精确毫秒。磁盘 `36 GiB`（D0/报告）、`35 GiB`（RESUME/review.json）与当前只读 `df` `37.64 GiB` 为不同时间点读数；维持 WSL-05 预警（`<30 GiB`）与暂停线（`<15 GiB`），不装 Xcode、不清理用户磁盘。若决策暂缓/冻结 `RENDER-TURN-SPIKE-01`，须保持其 P1 OPEN 与整体 `HOLD`，任何猫/海品质切片须 Lance 单独批准范围例外并承担整体仍 `HOLD`、猫商用许可 P0 未解的阻断风险，绝不自动推进。

---

## 6. 继承门禁、缺陷台账与停机

- **ROLLBACK 已关闭 P1 不重启**：`PERF-VIS-CULL-01`、`PERF-VIS-G21-01`、`PERF-GI-OCCLUSION-01` 维持 `CLOSED_VERIFIED_SCOPED`（`ROLLBACK=APPROVED_SCOPED`）。
- **全部历史阻断与质量债原样保留**：`RENDER-TURN-SPIKE-01` P1 `OPEN`（`SUSPECTED`）、`RENDER-JITTER-01` P0 `OPEN/INTERMITTENT`（严格分账）、`POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL`、历史 OA01/PERF-RENDER-01 `FAIL`、`TURN_SPIKE_SUBGATE=FAIL`、`LEGACY_SHORE_LOOP_GATE=FAIL`、R01/R02 `APPROVED_SCOPED`、长期热 `NOT_RUN`、`RESOURCE_RESIDENCE_GATE=PARTIAL`、`ENG-12`、`OP-01..25`、猫商业许可 P0 阻断全部保留。
- **总体门禁与授权锁**：**`ENGINEERING_GATE=HOLD` · `PRODUCT_GATE=HOLD` · `PRODUCTION_GATE=HOLD` · `LANCE_ART_SIGNOFF=NOT_RUN` · `WORKSPACE_GATE=PASS`**；D0/D1/D2 原授权已耗尽，后续消融、生产修复、安装 Xcode、范围例外切片全部**未授权**。
- 完成本轮独立离线 QA 证据、勘误、台账同步与第二次许可过滤 GitHub 快照匿名核验后**立即停机**，等待研发总控实际最终外审及 Lance 审批。
