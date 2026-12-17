# TE-PERF-RENDER-02-DIAGNOSTIC｜公共渲染转向尖峰有界 L3 根因诊断报告

- **日期**：2026-12-17 · **阶段**：D0 / D1 / D2 有界 L3 根因诊断（第一次许可过滤开发/诊断交接）
- **锁定生产源码 SHA**：`b58ff448c307ac7fa614f312c768b80d82def9f4`（与 R02 `1f0ebac9226e87ed2738f9582195a9c8bff5e37c` 的 `godot/` 零差异，474/474 Blob，树 SHA `dd938212d912b6078f36865830dc282142431ffd`；公开过滤 `godot/` 467/467 Blob，树 SHA `096cef7722a9c4d088953b2dd752ba87fa73b6c6`）
- **前序锚点**：本地独立 QA HEAD `e387faf933c6308f5005c4c98d314c4181a7d30b` · 公开父快照 `fa192d6b189115425778b6a3b62bff6f0d018a4e`
- **前序 ROLLBACK 正式收口同步**：研发总控二次实际 GitHub 外审裁决 `APPROVED_SCOPED`，Lance 已批准；`PERF-VIS-CULL-01`、`PERF-VIS-G21-01`、`PERF-GI-OCCLUSION-01` 正式 `CLOSED_VERIFIED_SCOPED`（仅限已证范围；保留原开发/QA 原始 `false`、`gameExit=1`、333/437 精确匹配与 104 点号名未逐项匹配限制，无 ROLLBACK-R01）。
- **会话与预算披露**：Antigravity Gemini 4 Neon (High)，未调用 Astra High 或额外高推理子 Agent；生产改动 `0`、有效受监督游戏进程 **`1/1`**、技术补跑 **`1/1`**（启动前 GDScript 语法拼写 `physics_process_priority → process_physics_priority` 致 `0` 帧退出，已保全原件 `gamePid=94411`）、`/usr/bin/sample` **`1/1`**（3 s / 1 ms，严格 `<= 5 s`）、正式 `45/30 s` 性能重跑 **`0`**、10 min 热测 **`0`**、系统开关消融 **`0`**、Xcode 安装 **`0`**、遗留后台进程 **`0`**。

---

## 1. 核心裁决（分项独立报告）

| 裁决项 | 状态 | 依据 |
|---|---|---|
| `DIAGNOSTIC_EXECUTION` | **`PASS_SCOPED`** | 单进程严格热监督（`gamePid=94464`, `loggerPid=94466`, `gameExit=0`, `loggerExit=0`, `stop=null`, 8/8 `nominal + AC_FULL`, `pmsetThermWarn=false`, `manifestErrors=[]`），19 路径真实存档前后规范 SHA-256 不变（`1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412`） |
| `TURN_REPRODUCTION` | **`OBSERVED`** | 锁定 `b58ff448` 原路线 16.504 s 窗（844 帧）于 **Leg 5 `f=594`（`yaw=-135.43°`, `feet=[18.956,-0.517,7.183]`）** 稳定复现 **`108.871 ms`**（`>100 ms` 1 帧、`>50 ms` 4 帧、`>33.333 ms` 8 帧），次帧 `f=595` 同视角回落至 `28.161 ms` |
| `CPU_STACK_EVIDENCE` | **`SCOPED`** | `/usr/bin/sample 94464 3 1 -mayDie`（`exitCode=0`, PID/出生时间前后一致，覆盖 `windowMs 10408.2..13408.2 ms`，精确包裹 `f=594` `11360.35..11469.22 ms`）；获 28 线程完整系统框架/Metal/AGX/IOGPU/IOSurface/QuartzCore 符号栈，但为 3 s 聚合树且 Godot 内部 C++ 符号已剥离 |
| `GPU_CHANNEL_TIMING` | **`UNKNOWN`** | `viewport_get_measured_render_time_gpu` 在 844/844 帧恒返回 `0.0`；未装 Xcode/`xctrace`，无 Metal System Trace；不以 GPU busy% 换算 |
| `ROOT_CAUSE_STATUS` | **`SUSPECTED`** | 有强关联证据指向“单线程渲染主线程在视锥骤增期遭遇 GPU/驱动同步等待”，但尚未经受控单变量因果验证，**不得宣称 `CONFIRMED`，更不代表修复** |

---

## 2. D0 离线核查与历史口径澄清

1. 核查 `p0_diag.json.gz` 与 `ablation.gd` 发现：历史 `ablation.gd` 的 `gdProcMs` 仅测 `SceneTree.process_frame` 到 `call_deferred` 的微秒间隔（`~0.016 ms`），并未覆盖 `Node._process()`；`drawWaitMs` 只是墙钟残差而非 GPU 独占计时。同时 `p0_diag` 中 Godot 1 Hz `Performance.TIME_PROCESS` 在 Leg 5 (`80.71 ms`) 与 Leg 9 (`117.21 ms`) 尖峰后分别跳至 `79.546 ms` 与 `115.781 ms`。
2. 静态核查 `/Applications/Godot.app/Contents/MacOS/Godot` 为 Hardened Runtime 通用二进制（无 DWARF 调试段，13,837 导出文本符号）；`/usr/bin/sample` 具 `com.apple.system-task-ports.read` 权限，免 sudo 可采样，但输出 3 s 聚合调用树；`/Applications/Xcode.app` 未安装（`xctrace` 退出 `1`）。
3. 原路线（`(19.5,6.2)` 起游，4 航点循环）在 `t ≈ 11.47 s` 抵达 Leg 4→5 折返，因此单窗 `16.5 s`（`<= 20 s`）无需改路线、无需瞬移或变速即可完整包含控制直行（Leg 1–3）、转前直行（Leg 4）、目标折返（Leg 4→5）与同视角恢复（Leg 5–6）。

---

## 3. D1 实测数据、时钟对齐与采样扰动评估

- **短窗统计（仅诊断 `DIAGNOSTIC_ONLY`，绝不替代正式门禁或作无 profiler A/B）**：`844` 帧 / `16.504 s` / `51.140 FPS` / `mean 19.554 ms` / `P50 19.076 ms` / `P95(fl/NR) 25.226 / 25.227 ms` / `max 108.871 ms` / `>33.333 ms = 8` / `>50 ms = 4` / `>100 ms = 1`。
- **三点单调—UTC 时钟桥接**：`window_start → sample_trigger` 漂移 **`-0.011 ms`**，`window_start → window_end` 漂移 **`+0.005 ms`**。Leg 4 `x <= 22.8`（`f=541`, `wMs=10326.17 ms`, 写触发文件耗时 `0.550 ms`）触发 `sampler_arm.py`（IPC 延迟 `4.975 ms`，启动至 `sample` 头部 `Date/Time: 19:44:43.006 +0800` 差 `67.3 ms`），确认采样严格覆盖 **`windowMs 10408.2..13408.2 ms`**，距 `f=594` 起点余量 **`+952.2 ms`**、距终点余量 **`+1939.0 ms`**。
- **采样扰动评估（`DIAGNOSTIC_CONTAMINATION_SUSPECTED = false`）**：Leg 4 采样前直行（`n=73`）均值 `19.746 ms` vs 采样中直行（`n=41`）均值 `19.918 ms`（`+0.172 ms`）；Leg 5 采样中非尖峰直行（`n=81`）`19.886 ms` vs 采样后直行（`n=41`）`20.204 ms`。1 ms 线程挂起采样带来轻微抖动，已如实披露，但远不足以制造 `108.871 ms` 折返尖峰。
- **目标尖峰前后逐帧关键切分（四时间戳精确分解）**：
  - `f=592` (`yaw=-125.34°`, `dyaw=-10.08°`): `wall=19.688 ms`, `proc=1.120`, `p2pf=18.540`, `rCpu=1.253`, `dc=1,735`
  - `f=593` (`yaw=-125.34°`, `dyaw=0.00°`): `wall=21.001 ms`, `proc=1.178`, `p2pf=19.788`, `rCpu=1.220`, **`dc=2,447`（单帧骤增 `+712`）**
  - **`f=594` (`yaw=-135.43°`, `dyaw=-10.08°`, `feet=[18.956,-0.517,7.183]`)**: **`wall=108.871 ms`**, `inter=0.029`, **`sceneProcSpanMs=1.088 ms`**, **`physSpanSumMs=1.092 ms`（7 次补步）**, **`procEndToPfMs=107.754 ms`（占 99.0%）**, **`rCpu=4.810 ms`（跳升 3.9×）**, `dc=2,157`, `tris=2,026,698`, 分块挂卸 `0`, 室内挂卸 `0`, `fft=882→883`
  - `f=595` (`yaw=-135.43°`): `wall=28.161 ms`, `rCpu=2.029`, `dc=2,179` → `f=597..602` 回落 `18.6–21.9 ms`
  - **探针正对照**：`f=477`（Leg 4 10 块分块挂载前 1 帧，`wall=41.072 ms`）测得 `sceneProcSpanMs=36.391 ms / p2pf=4.652 ms`，实证本探针能准确捕获真实 GDScript `_process` 耗时，反证 `f=594` 的 `107.754 ms` 绝不在生产 `_process` 内。

---

## 4. D2 证据矩阵（严格区分 OBSERVED / INFERRED / UNKNOWN）

| 路径 | 分类 | 实际观察 / 推断 / 未知 | 反例与局限 |
|---|---|---|---|
| 主线程生产 `Node._process()` | **`OBSERVED`** | `f=594` 仅 `1.088 ms`；3 s `sample` `0x771ea4` 占 `134/1,295` (`10.3%`)；正对照 `f=477` 测出 `36.391 ms` | 排除生产 `_process` 为 Leg 5 百毫秒主因；Leg 4 分块预备仍有单独 `36.4 ms` 次级峰值 |
| 主线程 `Node._physics_process()` 与输入 | **`OBSERVED`** | `f=594` `1.092 ms`（长帧后 7 次追赶步）；`dyaw=-10.08°` 单调、焦点完整、无菜单、`SURFACE_SWIM`；`0x771cd8` 占 `31/1,295` (`2.4%`) | 排除物理步长与 QA 输入振荡 |
| 分块 / 室内流式 / FFT | **`OBSERVED`** | Leg 4→5 期间分块挂卸 `0`（Leg 4 10 块于 `f=487` 早 2.24 s 完成）、室内挂卸 `0`、FFT 正常 `+1` | 排除流式挂载事件 |
| 独立渲染线程 | **`OBSERVED`** | 进程内 **无独立 RenderThread**；Godot 在 `com.apple.main-thread` 单线程执行渲染循环（`0x771fc0` 占 `1,123/1,295 = 86.7%`） | 主线程直接承担编码、提交与全部 GPU/显示同步等待 |
| 主线程 GPU 围栏 / 同步等待与交换链等待 | **`OBSERVED`** | `com.apple.main-thread` `996/1,295` (`76.9%`) 阻塞于三处同步等待：`IOSurfaceSharedEvent waitUntilSignaledValue` **`662`** (`51.1%`), `CAMetalLayer nextDrawable` **`276`** (`21.3%`), **`_MTLCommandBuffer waitUntilCompleted` `58`** (`4.5%`, 约 `134 ms` 墙钟等效) | 3 s 聚合树不能唯一证明 `f=594` 落在哪一处等待或 `waitUntilCompleted` 是否每帧触发；Godot 调用栈地址 `0x1d64448`/`0x1d5dc14` 无内部符号 |
| 主线程 Metal 编码与场景准备 | **`OBSERVED`** | `AGXMetalG16G_B0` 编码 `40/1,295` (`3.1%`)；场景准备/裁剪 `0x3fbdb04` `59/1,295` (`4.6%`, 含 3 次 `IOGPUResourceCreate`)；`f=594` `rCpuMs` 跳至 `4.810 ms`（`f=467` `7.183 ms`） | CPU 录制本身 `<5 ms`，但与 `+712` DC 骤增同步出现 |
| Metal 驱动提交队列 | **`OBSERVED`** | `com.Metal.CommandQueueDispatch`（DQ_265/278）占 **`71`** 样本于 `IOGPUCommandQueueSubmitCommandBuffers`（36 `mach_msg2_trap` + 35 `iokit_user_client_trap`） | 无法由 3 s 聚合区分单帧驱动卡顿与常态高频提交 |
| WorkerThread 0..9（含软件遮挡/并行裁剪） | **`OBSERVED`** | 10 线程合计 `12,902/12,950` (**`99.63%`**) 处于 `condition_variable::wait` 空闲；活跃任务仅 **`37/12,950` (`0.29%`)**；主线程等待 worker `0x3fa91d8` 仅 `10/1,295` (`0.77%`)；`SpaceBudget` 总遮挡面仅 `2,493` 三角 | 不支持“持续多线程 Embree 饱和”；无法完全排除 `rCpu=4.81 ms` 内的极短单帧突发 |
| 运行期 Metal Shader/PSO 编译 | **`OBSERVED`** | 全 28 线程 `MTLCompiler` / `new*PipelineState*` **`0` 命中** | 排除运行期着色器/管线编译尖峰 |
| 视锥突入阴影/高模提交引发 GPU/驱动同步阻塞 | **`INFERRED`** | `yaw=-125°→-135°` 距小屋约 18 m，唯一活跃光源 `WorldSun`（4 级联 2048² CSM、62 m、小屋 481 投影件 + `SpaceBudget` 59,815 阴影三角）与小屋 1.08M 面突入视锥，`dc` 骤增至 `2,447`，主线程随即在 GPU/驱动同步等待上卡顿 `107.75 ms` | 仅推断（`SUSPECTED`），需单变量消融或 Metal System Trace 实证 |
| Metal GPU 分通道真实耗时 | **`UNKNOWN`** | Metal GPU timer `0.0`，无 Xcode `xctrace` | 无法区分 CSM、Opaque、SDFGI、Ocean 各 GPU Pass 精确毫秒 |

---

## 5. 唯一优先后续单变量诊断候选、Xcode 成本评估与成本收益建议

1. **唯一优先后续单变量诊断候选（待审批，未执行）：`DIAG-CAND-01` — `WorldSun` 4 级联 CSM 单变量纯诊断隔离（`sun_csm_diag`）**
   - **理由**：D1 已排除 GDScript、物理、流式、Shader 编译与持续 Worker/Embree 饱和，历史已排除 OA01 着色器、远镇裁剪与单一 SDFGI；唯一活跃光源 `WorldSun` 4 级联 CSM 在 `yaw=-125°→-135°` 视锥骤扫小屋 481 投影件时 `dc` 暴涨 `+712`、`rCpu` 跳升 3.9× 并伴随 `107.75 ms` GPU/驱动同步等待，信息增益最高且成本最低。
   - **最小可逆方法**：零生产改动，单进程无 profiler 同进程 A/B/A（`C1 默认 → T 仅临时关 WorldSun.shadow_enabled（纯诊断，绝不作为生产方案）→ C2 恢复默认`，3×14 s 覆盖原 Leg 4→5，漂移 `<= 0.5 ms`）。
   - **预算与保护**：1 个受监督进程（~60 s）、0 GiB 额外磁盘、0 正式窗重跑、19 路径真实档保护、`nominal + AC_FULL`。
   - **可证伪判据**：若 `C1/C2` 均复现 `>80–100 ms` 而 `T` 消除 `>50 ms` 或降幅 `>= 50%`，则因果锁定 CSM 阴影提交/GPU 通道（后续 L3 走投影 LOD/代理优化而非关阴影）；若 `T` 仍 `>80–100 ms`，则干净证伪 CSM，直接收窄至主前向高模或驱动同步，再决定是否上 Xcode。
2. **备选路线成本评估（完整 Xcode / Instruments `xctrace` Metal System Trace，未安装、未编译）**：
   - 当前 Mac 可用磁盘 **`36 GiB`**（WSL-05 预警线 `< 30 GiB`，暂停扩容线 `< 15 GiB`）。
   - 完整 Xcode 下载解压瞬时需约 **`15–30 GiB`**、安装后常驻 **`12–20 GiB`**，将立即跌破 30 GiB 预警线并有触发 15 GiB 暂停扩容线风险，且需 20–45 min 安装与额外清理宿主磁盘；但其是唯一能给出 Apple M4 逐 GPU Pass 真实时间线的工具。
3. **成本收益与范围例外建议（不自行解除 HOLD）**：
   - **建议 A**：先批准 1 次 `~1 min / 0 GiB` 的 `sun_csm_diag` 单变量纯诊断；若未定位再评估是否清理磁盘装 Xcode 或暂冻该项。
   - **建议 B（若优先核心猫/海体验）**：保留 `RENDER-TURN-SPIKE-01` P1、`POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL` 及整体 **`ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE = HOLD`** 不变，由总控与 Lance 单独批准有界范围例外，并行推进不受海面 Leg 4→5 折返阻断的切片（如猫咪步态/真睡/商用许可评估 `CAT-GAIT-01`/`G30-GTM-COMMERCIAL-CAT-LICENSE`，或浅礁 60 FPS 水柱光学与生物打磨 `REEF-OPTICS`/`OP-14`）。
4. **新增 QA 工具规范勘误（已同步 `art/QUALITY_BACKLOG.md`）**：GLTF 名称规范化校验必须检测命名冲突、核验父节点归属与加载时材质语义，不得依赖总数或运行期动态发光常量证明节点身份（仅追加勘误，不修改历史脚本）。

---

## 6. 门禁继承与停机

- `ENGINEERING_GATE=HOLD` · `PRODUCT_GATE=HOLD` · `PRODUCTION_GATE=HOLD` · `LANCE_ART_SIGNOFF=NOT_RUN` · `WORKSPACE_GATE=PASS`
- `L3_AUTHORIZED=true`（仅限本轮 D0/D1/D2 有界诊断）· `PRODUCTION_CODE_CHANGE_AUTHORIZED=false` · `FORMAL_PERF_RERUN_AUTHORIZED=false` · `XCODE_INSTALL_AUTHORIZED=false` · `FOLLOWUP_ABLATION_AUTHORIZED=false`
- `POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL` · `HISTORICAL_PERF_RENDER_01_QA_STATUS=FAIL` · `RENDER-TURN-SPIKE-01` P1 OPEN（`SUSPECTED`）· `RENDER-JITTER-01` P0 OPEN/INTERMITTENT（严格分账）· `ENG-12`（退出仍见 7 Texture RID / 5 ObjectDB）· 全部历史质量债与猫商用许可 P0 阻断原样保留。
- 完成本轮许可过滤公开快照与匿名核验后**立即停机**，等待研发总控实际 GitHub 外审。
