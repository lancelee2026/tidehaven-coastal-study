# TE-PERF-RENDER-02-DIAGNOSTIC｜公共渲染转向尖峰有界 L3 根因诊断交接

- **日期**：2026-12-17
- **唯一正式生产树 / 分支**：`HS09-TE-G20` / `te-g31/home-life`（共享对象库 `HS09-T01.6/.git`，`0` 生产 remote，`3` 登记 worktree，`0` 临时 worktree，Mac 可用约 `35 GiB`，公开镜像 `../.hs09-github-snapshot`，归档 `../_ARCHIVE`）
- **锁定生产源码 SHA（零改动）**：`b58ff448c307ac7fa614f312c768b80d82def9f4`（与 R02 `1f0ebac9226e87ed2738f9582195a9c8bff5e37c` 的 `godot/` 树 SHA `dd938212d912b6078f36865830dc282142431ffd` 及 474/474 Blob 逐字节一致；公开过滤 `godot/` 467/467 Blob，树 SHA `096cef7722a9c4d088953b2dd752ba87fa73b6c6`）
- **前序固定锚点**：本地独立 QA HEAD `e387faf933c6308f5005c4c98d314c4181a7d30b` · 公开父快照 `fa192d6b189115425778b6a3b62bff6f0d018a4e` · 已拒绝历史候选 `cba49922210124209b7a5b0041650c387b8e87c7`
- **前序 ROLLBACK 正式收口同步**：研发总控二次实际 GitHub 外审 `APPROVED_SCOPED`，Lance 已批准；`PERF-VIS-CULL-01`、`PERF-VIS-G21-01`、`PERF-GI-OCCLUSION-01` 正式 `CLOSED_VERIFIED_SCOPED`（仅限已证范围；保留开发与 QA 原始 `false`、`gameExit=1`、333/437 精确匹配、104 点号名未逐项匹配等限制，无 ROLLBACK-R01，与本轮一并发布、未建过渡快照）。
- **会话与预算披露**：Antigravity Gemini 4 Neon (High)，未调用 Astra High 或额外高推理子 Agent；生产代码/资产/场景/着色器/画质改动 **`0`**；有效受监督游戏进程 **`1/1`**（`gamePid=94464`, `loggerPid=94466`, `gameExit=0`, `loggerExit=0`, `stop=null`, 8/8 `nominal + AC_FULL`, `pmsetThermWarn=false`, `manifestErrors=[]`）；技术补跑 **`1/1`**（新脚本启动前 GDScript 语法拼写 `physics_process_priority → process_physics_priority` 致 `0` 帧退出，`gamePid=94411`，已保全原件）；`/usr/bin/sample` **`1/1`**（3 s / 1 ms，`exitCode=0`，PID/出生时间前后一致）；正式 `45/30 s` 性能重跑 **`0`**、10 min 热测 **`0`**、系统开关消融 **`0`**、Xcode 安装 **`0`**、遗留后台进程 **`0`**。

---

## 1. 分项诊断裁决

- **`DIAGNOSTIC_EXECUTION = PASS_SCOPED`**
- **`TURN_REPRODUCTION = OBSERVED`**
- **`CPU_STACK_EVIDENCE = SCOPED`**
- **`GPU_CHANNEL_TIMING = UNKNOWN`**（`viewport_get_measured_render_time_gpu` 844/844 帧为 `0.0`，无 Xcode/`xctrace`）
- **`ROOT_CAUSE_STATUS = SUSPECTED`**（未经单变量因果验证不宣称 `CONFIRMED`，不代表修复）

---

## 2. 关键实测结果与证据区分

1. **原路线短窗复现（16.504 s ≤ 20 s，原 4 航点真实输入，仅诊断 `DIAGNOSTIC_ONLY`）**：`844` 帧、`51.140 FPS`、`mean 19.554 ms`、`P50 19.076 ms`、`P95(fl/NR) 25.226 / 25.227 ms`、`max 108.871 ms`、`>33.333 ms = 8`、`>50 ms = 4`、**`>100 ms = 1`**。
   - 目标折返 **`f=594`**（Leg 5, `yaw=-135.43°`, `dyaw=-10.08°`, `feet=[18.956,-0.517,7.183]`, 紧接 `f=593` `dc` 骤增 `1,735→2,447`）：**`wallMs = 108.871 ms`**，其中 `sceneProcSpanMs = 1.088 ms`（全部生产 `Node._process`）、`physSpanSumMs = 1.092 ms`（7 次追赶步）、**`procEndToPfMs = 107.754 ms`（99.0%）**、`rCpuMs` 跳升 3.9×（`1.220→4.810 ms`）、分块挂卸 `0`、室内挂卸 `0`、`fft=882→883`；次帧 `f=595` 同视角回落至 `28.161 ms`（`f=597..602` `18.6–21.9 ms`）。探针正对照 `f=477`（Leg 4 分块前 1 帧）捕获 `sceneProcSpanMs = 36.391 ms`，证实探针有效。
2. **三点时钟桥接与采样扰动**：`window_start → sample_trigger` 漂移 `-0.011 ms`、`window_end` 漂移 `+0.005 ms`；`/usr/bin/sample`（`Date/Time: 19:44:43.006 +0800`）严格覆盖 `windowMs 10408.2..13408.2 ms`，精确包裹 `f=594`（`11360.35..11469.22 ms`，前后余量 `+952.2 ms / +1939.0 ms`）。Leg 4 直行采样前均值 `19.746 ms` vs 采样中 `19.918 ms`（`+0.172 ms`，`DIAGNOSTIC_CONTAMINATION_SUSPECTED=false`，仍披露 1 ms 采样轻扰动且不代正式门禁）。
3. **`/usr/bin/sample` 28 线程实测分布（OBSERVED）**：
   - 无独立 RenderThread；Godot 于 `com.apple.main-thread` 单线程渲染（`0x771fc0` 占 `1,123/1,295 = 86.7%`）。
   - 主线程 **`996/1,295`（`76.9%`）** 阻塞于三处 GPU/显示同步等待：`IOSurfaceSharedEvent waitUntilSignaledValue` **`662`** (`51.1%`)、`CAMetalLayer nextDrawable` **`276`** (`21.3%`)、**`_MTLCommandBuffer waitUntilCompleted` `58`** (`4.5%`, 约 `134 ms` 墙钟等效)；`AGXMetalG16G_B0` 编码 `40` (`3.1%`)、场景准备/裁剪 `59` (`4.6%`)；`SceneTree::process` `134` (`10.3%`)、`physics` `31` (`2.4%`)。
   - Metal 驱动提交队列 `com.Metal.CommandQueueDispatch`（DQ_265/278）占 **`71`** 样本于 `IOGPUCommandQueueSubmitCommandBuffers`。
   - `WorkerThread 0..9` 合计 **`12,902/12,950`（`99.63%`）空闲**（活跃仅 `37` 样本 `0.29%`；`SpaceBudget` 仅 `2,493` 遮挡三角）；`MTLCompiler` / `new*PipelineState*` **`0` 命中**。
4. **推断与未知**：**INFERRED（`SUSPECTED`）** — `yaw=-125°→-135°` 视锥突入约 18 m 外小屋（481 投影件/1.08M 面）+ `SpaceBudget` 阴影批次，叠加唯一活跃光源 `WorldSun` 4 级联 2048² CSM，引发 `+712` DC 骤增、`rCpu` 3.9× 跳升与 `107.75 ms` 主线程 GPU/驱动同步阻塞。**UNKNOWN** — Metal GPU 分通道耗时、3 s 聚合栈中单帧 `f=594` 精确归属及 Godot 剥离内部符号。

---

## 3. 唯一后续候选、Xcode 成本与成本收益建议（均待新审批，未执行）

- **唯一优先候选**：`DIAG-CAND-01` — 单进程纯诊断 `WorldSun` 4 级联 CSM A/B/A 隔离（`sun_csm_diag`，零生产改动、绝不作为生产关阴影方案、1 进程 ~60 s / 0 GiB 盘）。若 `T` 消除/腰斩 `>100 ms` 尖峰则因果锁定 CSM 阴影提交（后续 L3 走阴影 LOD/代理优化）；若仍复现则干净证伪 CSM，转向主前向高模或 Xcode Trace。
- **备选 Xcode 成本评估**：当前 Mac 可用 **`35–36 GiB`**（WSL-05 预警 `<30 GiB`、暂停扩容 `<15 GiB`）；安装完整 Xcode 瞬时需 `15–30 GiB`、常驻 `12–20 GiB`，将触发磁盘预警并有跌破 15 GiB 风险（须先清理宿主磁盘），耗 20–45 min，但可提供唯一真实 M4 逐 GPU Pass 时间线。
- **成本收益建议**：优先批准 1 次 `~1 min` `sun_csm_diag`；若负责人更优先猫/海核心品质，可在维持整体 `HOLD` 与不关闭 P1 前提下，单独审批有界范围例外推进不受海面 Leg 4→5 阻断的猫动作/商业许可评估或浅礁水柱光学（`REEF-OPTICS`/`OP-14`）。

---

## 4. 保护、授权锁与继承门禁

- **19 路径真实存档保护**：只读前后规范聚合 SHA-256 均为 `1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412`（1 存在 / 18 缺席，零改动）。
- **授权与总体门禁**：`L3_AUTHORIZED=true`（仅限本轮 D0/D1/D2 有界诊断）· `PRODUCTION_CODE_CHANGE_AUTHORIZED=false` · `FORMAL_PERF_RERUN_AUTHORIZED=false` · `XCODE_INSTALL_AUTHORIZED=false` · `FOLLOWUP_ABLATION_AUTHORIZED=false` · **`ENGINEERING_GATE=HOLD` · `PRODUCT_GATE=HOLD` · `PRODUCTION_GATE=HOLD` · `LANCE_ART_SIGNOFF=NOT_RUN` · `WORKSPACE_GATE=PASS`** · `POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL` · `RENDER-TURN-SPIKE-01` P1 OPEN（`SUSPECTED`）· `RENDER-JITTER-01` P0 OPEN/INTERMITTENT（严格分账）· 历史 OA01/PERF-RENDER-01 FAIL、R01/R02 `APPROVED_SCOPED`、长期热 `NOT_RUN`、`RESOURCE_RESIDENCE_GATE=PARTIAL`、`ENG-12`（退出仍见 7 Texture RID / 5 ObjectDB）、`OP-01..25` 及猫商用许可 P0 阻断全部保留。
- **证据与工具（总公开增量 `0.2624 MiB <= 5 MiB`，完整本地原件保全于 `.cache/perf-render-02-diagnostic-local-raw/`）**：[报告](evidence/perf-render-02-diagnostic/report.md) · [门禁](evidence/perf-render-02-diagnostic/gates.json) · [D0 能力矩阵](evidence/perf-render-02-diagnostic/d0-capability-and-plan.json) · [D1 实测与时钟对齐](evidence/perf-render-02-diagnostic/d1-summary-and-clock-alignment.json) · [D1 采样栈分析](evidence/perf-render-02-diagnostic/d1-sample-analysis.json) · [D2 裁决与提案](evidence/perf-render-02-diagnostic/d2-verdict-and-proposal.json) · [总索引](evidence/perf-render-02-diagnostic/index.json) · [过滤帧原件](evidence/perf-render-02-diagnostic/raw/d1_frames_and_telemetry.json.gz) · [过滤采样栈](evidence/perf-render-02-diagnostic/raw/d1_sample_filtered.txt.gz) · 工具 `tools/godot/perf_render_02_diagnostic/{diag_turn_spike.gd,sampler_arm.py,run_diag.sh,build_evidence.py}`。
- **复现命令**：`bash tools/godot/perf_render_02_diagnostic/run_diag.sh`
- **停机**：完成第一次许可过滤公开快照及匿名核验后立即停机，等待研发总控实际 GitHub 外审。
