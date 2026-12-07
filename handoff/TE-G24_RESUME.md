# TE-G24-COAST-LIFE · 自然海岸生活一期

**独立 QA 状态：PARTIAL（工程门禁 COAST-01～05 全部 PASS，建议工程门禁 READY_TO_ADVANCE；产品门禁 HOLD 待负责人实机音画签收）· 等待 ChatGPT 最终外审与负责人批准。**

---

## 独立 QA 验收交接（第二次交接）

### QA-1. 接管基线与最终被测生产源码

- **工作树**：`/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20`
- **分支**：`te-g24/coast-life`
- **接管开发基线**：开发生产源码 `377f4ffb7dd5d0f7277a7dc545f3485be2389a77` · 开发最终本地 HEAD `822098d4cbe818f328fc36ae4052dd37f0145641` · [第一次公开快照](https://github.com/lancelee2026/tidehaven-coastal-study/commit/e971b689bacad1acc3f2165c5a7c0104ad9fd4d5)
- **QA 有界定向修复（已授权 Shader 隔离缺陷）**：`a97fb1de3069eb967e625a833cb46024134cae99`（`Isolate G24 surf foam color and blend cap to cove_mask`）
  - 修复外审指出的两处隔离缺陷：(1) 关闭 G24 时恢复旧版泡沫混合上限 `min(0.82, foam)` 与旧版 `foam_col`；(2) 开启 G24 后，新版泡沫颜色 `vec3(0.83, 0.87, 0.86)` / `vec3(0.16, 0.20, 0.23)`、混合上限 `0.82 -> 0.86` 与增量泡沫均严格受 `g24_local_mask = cove_mask` 控制并在海湾边界 `6.0 m` 平滑过渡，零泄漏至远海与其他岸线。未修改公共五波海面、全局配色、船体裁切、天空或水下光学。
  - 源码差异与固定机位 A/B 证据：[shader-diff-g23-vs-qa.patch](evidence/te-g24-qa/shader-diff-g23-vs-qa.patch) · [shader-isolation.json](evidence/te-g24-qa/shader-isolation.json) · [固定机位 A/B 对照图](screenshots/te-g24-qa/01-shader-isolation-ab.jpg)（海湾内水体均值变化 `+0.0311 / +0.0228 / +0.0223`，海湾外远海 `<= 0.0022`，小镇外岸线 `<= 0.0006`）。
- **最终被测生产源码 SHA**：`a97fb1de3069eb967e625a833cb46024134cae99`
- **QA 最终本地 HEAD**：见第二次许可过滤公开快照提交说明

### QA-2. COAST-01～05 独立原生门禁结果

运行环境：Apple M4（AC 接电、`lowpowermode=0`）、Godot `4.7.2.stable` Forward+ Metal、G12-A、Medium、FSR2 `0.77`（内部 `1478×831` → 输出 `1920×1080`），隔离 `/tmp` 槽，原生键鼠输入注入沿用 `tools/godot/g20/qa.gd` 阻尼瞄准。

| 门禁 | 独立 QA 结论 | 实测关键指标与原始证据 |
| --- | --- | --- |
| **COAST-01** 自然海岸与通行 | **PASS** | 真实原生键鼠走通小屋→前门→露台→石阶→赶海沙滩→礁岸→`coast_walk`/`wharf_ramp`→原泊位→返屋（`walkOk=true`）。7/7 新增岸岩全部埋地 `-0.22~-0.44 m` 且配齐 7/7 静态碰撞，13/13 草簇埋地 `-0.04 m`，无悬浮/阻断。12/12 `cove_` 赶海点完整，并实际 `E` 拾取 `cove_scallop_02`（`shell_scallop` `0→1`，总贝壳值 `0→1`）。[功能验证报告](evidence/te-g24-qa/qa-coast-functional.json) · [玩家视角沙滩与海鸥](screenshots/te-g24-qa/02-cove-player-view-gull.jpg) |
| **COAST-02** 海鸟生命与资源 | **PASS（工程态）** | 4 只盘旋海鸥 8 s 采样最大位移 `35.31 m`，内翼滚动 `[-0.630, +0.528]` rad、外翼 `[-0.340, +0.620]` rad（振翅+M 滑翔清晰），最小离地 `9.75 m`、最小离相机 `13.45 m`，未穿地/穿岩/穿屋。1 只栖岩海鸥 `gull_perch_01` 实测 `perched (y=0.90)` → 走近惊飞 `fleeing (y=8.70)` → 远离后 `returning (5.3 s)` → 完整落回原岩 `landed (8.5 s, 误差 0.001 m)`。晴(5)/阴(5)/雨夜(0且静音)/恢复晴(5) 及 `Esc` 暂停恢复全通。同进程两次离岸（沿真实 R01 `saltwind_commute`）均在 `>106 m`（`112.1 / 112.24 m`）挂起隐藏并停音、`<92 m`（`91.66 / 91.79 m`）恢复；两趟返回间 `nodeCountDelta=0 / objectCountDelta=0 / resourceCountDelta=0 / activeTilesDelta=0 / vramMiBDelta=0.00`、`seabirdsMounted=5` 零重复创建。**明确口径**：海鸟离岸为隐藏+停音挂起（5 节点常驻），真正资源卸载位于 `CoastWorldStream` 分块流式。主观姿态自然度留待负责人签收。[两趟生命周期](evidence/te-g24-qa/qa-lifecycle-2trips.json) |
| **COAST-03** 动态浪花及环境音 | **PASS（工程态）** | 固定机位证实 G24 OFF 与 G23 语义一致、G24 ON 增量/色值/混合上限严格隔离于 `g24_cove_bounds`。声场链路实测：室内闭门闭窗低通 `641 Hz / -11.5 dB` → 开观海窗 `3697 Hz / -6.7 dB` → 室外沙滩 `18000 Hz / 0.0 dB`（近岸涌浪样条点 `[4.46, 0.38, 9.99]`，触发 6 次海鸥鸣叫）→ 阴天/雨夜涌浪增益 `-8.4 / -6.2 dB` 且雨夜海鸥停音 → 潜水全浸（`waterMix=1.0`）低通 `460 Hz / -23.0 dB`、海鸥与 G24 涌浪双双停止（`-80.0 dB`）→ 暂停同步冻结、离区 `>106 m` 停止。客观记录：近岸 58 m 内旧版 `OceanSurf3D`（`-7.5/-6.0/-4.2 dB`）与 G24 `CoastNearshoreSwell3D`（`-9.9/-8.4/-6.2 dB`）同走 `AmbienceOutdoor` 叠加播放，无爆音/异常循环，最终双层混音听感留待负责人主观签收。[水下音频](evidence/te-g24-qa/qa-underwater-audio.json) · [雨夜岸线](screenshots/te-g24-qa/03-cove-rain-night-qa.jpg) |
| **COAST-04** 既有能力与回退 | **PASS** | 真实登艇（`east_wharf_dinghy` `E`）→ 短程驾驶 `13.11 m` → 水线观察（干舱裁切完好，保留既有 `G22-HULL-WATER-EDGE` 细边无新增退化）→ 返泊（误差 `0.09 m`）→ 离艇着陆。继承 G22 完整航行/潜游/货仓证据。G24 原生 `F5/F9` 读写正常，存档保持 `g23-r01-v1` 且零 G24 字段污染，拾取贝壳持久保留。5 级回退入口（`G23-R01`、`G23 v3`、`G22`、`G21`、`G18` 默认）全数证实 `coast_life == null`、无 G24 鸟/音源/岸岩、`g24_surf_enabled` 未开启，且 `G23-R01` 干净读取 G24 原生存档。[船体水线](screenshots/te-g24-qa/04-boat-waterline-coast.jpg) · [五级回退隔离](evidence/te-g24-qa/qa-fallback-isolation.json) |
| **COAST-05** 正式性能 | **PASS** | 最终修复源码 `a97fb1de` 单 Godot 进程独占、无抓图录像/诊断探针，3×30 s 正式门禁全通过（详见下表），受影响盐风街 18 s 短观察 `59.61 FPS / P95 20.145 ms`（`g24BudgetActive=false`）。退出复见既有 `ENG-12`（7 Texture RID / 23 ObjectDB），`RENDER-JITTER-01` 未复现（`NOT_REPRODUCED`）。 |

### QA-3. COAST-05 正式 3×30 s 性能与镇区短观察（生产 SHA `a97fb1de`）

| 场景 | 时长 / 帧数 | FPS（门槛） | P95 ms（门槛） | P99 / Max ms | 位移 / 环境状态 | 结论与原始证据 |
| --- | --- | --- | --- | --- | --- | --- |
| **1. 近岸真实连续动态步行** | `30.014 s` / `1792` | **`59.70`** (≥45) | **`21.580`** (≤23.012) | `23.457` / `66.659` | 路径 `82.50 m`，晴天，5 只海鸟可见，浪花与涌浪开启 | **PASS** · [摘要](evidence/te-g24-qa/perf-coast-walk.json) · [逐帧 gzip](evidence/te-g24-qa/perf-coast-walk-frames.json.gz) · [条件](evidence/te-g24-qa/perf-coast-walk-conditions.txt) |
| **2. 雨夜小屋（猫活动+自购投影灯）** | `30.012 s` / `1559` | **`51.95`** (≥45) | **`20.588`** (≤23.012) | `21.011` / `22.543` | 猫实际行走 `3.97 m`，自购陶瓷台灯开启并投影（`energy=0.828`），雨夜海鸟归巢 `0` | **PASS** · [摘要](evidence/te-g24-qa/perf-rain-cottage.json) · [逐帧 gzip](evidence/te-g24-qa/perf-rain-cottage-frames.json.gz) · [条件](evidence/te-g24-qa/perf-rain-cottage-conditions.txt) |
| **3. 晴天连续驾船跨区** | `30.015 s` / `1778` | **`59.24`** (≥45) | **`20.296`** (≤33.3) | `23.639` / `54.556` | 位移 `94.42 m`，流式加载 `306→374`、释放 `0→51`，5 只海鸟可见 | **PASS** · [摘要](evidence/te-g24-qa/perf-sunny-sailing.json) · [逐帧 gzip](evidence/te-g24-qa/perf-sunny-sailing-frames.json.gz) · [条件](evidence/te-g24-qa/perf-sunny-sailing-conditions.txt) |
| **受影响镇区短观察（非正式门禁）** | `18.000 s` / `1073` | `59.61` | `20.145` | `22.309` / `51.600` | 盐风街步行，`g24BudgetActive=false`（海鸟 `0`、涌浪停） | **PASS（短观察）** · [摘要](evidence/te-g24-qa/perf-town-short.json) · [逐帧 gzip](evidence/te-g24-qa/perf-town-short-frames.json.gz) |

### QA-4. 门禁区分与停止声明

- **工程门禁（ENGINEERING_GATE）**：`COAST-01～05` 与外审 Shader 隔离修复全部 **PASS** → 建议 `READY_TO_ADVANCE`（整体交付态仍标 **PARTIAL**）。
- **产品门禁（PRODUCT_GATE）**：**HOLD**（负责人主观音画、海鸟自然度、双层海浪混音、沙滩/草地/礁石观感及实际试玩保持 `NOT_RUN`）。
- **未测项**：负责人主观音画、Windows 平台、原生 100% 分辨率均如实标 `NOT_RUN`；`RENDER-JITTER-01` 保持 `OPEN / INTERMITTENT / NOT_REPRODUCED`，`ENG-12` 与 `OUT-05` 及全部历史未完成能力原样保留。
- **独立 QA 复现脚本**：`tools/godot/g24/{qa_shader_isolation.gd,qa_coast_functional.gd,qa_lifecycle_and_underwater.gd,qa_underwater_audio.gd,qa_fallback_matrix.gd,qa_performance.gd,qa_perf_runner.zsh}`。
- **停止声明**：独立 QA 完成即停止，等待 ChatGPT 最终外审与负责人批准；不自行启动 G25、不重做公共渲染、不切换默认世界或正式发行。

### QA-5. 最终外审与收口归档（2026-12-08）

- **外审与批准**：ChatGPT 最终技术外审通过（`READY_TO_ADVANCE`，整体 `PARTIAL`），负责人已批准 G24 收口、Production First 2.0（`AGENTS.md` PF2.0）永久制度及启动 `TE-G25-SEA-LIFE-PRODUCTION`。
- **归档锚点**：最终本地 HEAD `8443e8c87bdccc2d0b501f49b915422c2e9e477b` · 最终生产源码 `a97fb1de3069eb967e625a833cb46024134cae99` · [最终公开快照](https://github.com/lancelee2026/tidehaven-coastal-study/commit/d6bbbb3c623d2f6dce95182b695fd1dbf8794952)。
- **保留项**：不重测、不启动 G24 修复轮；产品主观音画、Windows 与原生分辨率保持 `NOT_RUN`；`G24-COAST-LIFE-AV`、`ENG-12`、`RENDER-JITTER-01`、`OUT-05` 及全部历史未完成能力原样保留。

---

## 开发阶段记录（第一次交接存档）

**原开发交付状态：READY_FOR_QA · PRODUCTION_GATE: HOLD（已由 ChatGPT 预审批准进入独立 QA）。**

负责人已正式批准 G23-R01 S3 技术收口及现行家镇空间布局，并批准启动 `TE-G24-COAST-LIFE`（人工音画及 Windows 等未测项继续如实保留 `NOT_RUN`）。本轮严格沿用冻结基线，不扩建小镇、不改默认世界、不重做公共海床或全局渲染。

## 1. 基线与检查点

- **工作树**：`/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20`
- **当前分支**：`te-g24/coast-life`（自冻结的 `te-g23/town-production` 最终 QA 检查点 `fd8416a63152e620b67f4a2df575083903ff356c` 切出）
- **G23 冻结基线**：生产源码 `b929db8b619287442f7e6bb0f175aa89d54b4e18` · 本地 HEAD `fd8416a63152e620b67f4a2df575083903ff356c` · [G23 第二次公开快照](https://github.com/lancelee2026/tidehaven-coastal-study/commit/fa52b8549d4854ed6977207356b6b42cb44fa722)
- **G24 实际开发生产源码 SHA**：`377f4ffb7dd5d0f7277a7dc545f3485be2389a77`
- **最终本地 HEAD**：见第一次许可过滤公开快照提交说明
- **阶段执行令与点火词**：[TE-G24-COAST-LIFE.md](../docs/engine/TE-G24-COAST-LIFE.md) · [TE-G24-IGNITION.md](../docs/engine/TE-G24-IGNITION.md)

## 2. Reuse First 历史源与本地资产核查

| 资产 / 能力 | 状态 | 事实来源 / 提交 | 许可 | G24 复用与处理决策 |
| --- | --- | --- | --- | --- |
| 海岸五波海面与岸线泡沫 Shader (`coastal_ocean.gdshader`) | `EXISTING` | `HS09-TE-G20` (`b929db8b`, 继承 A7/A8/G03) | 项目原创 | 保留全局海面与色彩不变；新增默认关闭的 `g24_surf_enabled` 与 `g24_cove_bounds` 局部参数，仅在 `--g24-coast-life` 下为可达近岸增加多波组涨落/破碎/回流泡沫节奏 |
| 真实海浪涌动录音 (`recordedSwell`) | `EXISTING`（历史事实源） | `bluetime@72c124f6` `surface-recordings.ts`（Freesound #578524, `SamsterBirdies`） | `CC0-1.0` | 由 `tools/godot/g24/extract_bluetime_coast_audio.py` 提取为 `godot/assets/audio/coast_swell_cc0.mp3`（106.8 KiB / 26.6 s），接入 `AmbienceOutdoor` 沿近岸样条动态追踪玩家 |
| 真实海鸥鸣叫录音 (`recordedGulls`) | `EXISTING`（历史事实源） | `bluetime@72c124f6` `surface-recordings.ts`（Freesound #798340, `AlienXXX`） | `CC0-1.0` | 同脚本提取为 `godot/assets/audio/coast_gulls_cc0.mp3`（40.4 KiB / 10.0 s），由活动盘旋海鸥 3D 位置低频随机触发，走 `AmbienceOutdoor` 自动继承室内低通/水下/暂停衰减 |
| 小屋环境音控制器 (`audio_environment.gd` 与 `ocean_surf.wav` 等) | `EXISTING` | `HS09-TE-G20` (`b929db8b`) | `CC0-1.0` | 全部旧入口保持原样；G24 新增音源统一接入 `AmbienceOutdoor` 总线并在 `main.gd` 暂停与退出链同步启停 |
| 海岸扫描礁石与草簇 (`g11a-coast-scans.glb`、`shared_cove_grass`) | `EXISTING` | `HS09-TE-G20` (`b929db8b`, Poly Haven CC0 + A8/G11-A) | `CC0-1.0` / 项目 | S1 复用 7 处实测接地扫描岸岩（带地形碰撞）与 13 处上滩草簇，严控小屋海窗视域、赶海点与原泊位净空 |
| 海鸟 3D 模型与飞行动画 | `MISSING` | 核查 `bluetime@72c124f6`、`tidehaven@95d766b` 与本地工作树均无现成海鸟模型 | — | 用 `tools/godot/g24/build_seabird_gull_glb.py` 在 Blender 制作项目原创 CC0 关节海鸥 `godot/assets/glb/seabird_gull.glb`（1,056 三角面 / 46 KiB，6 关节含双段翼/头/尾），独立登记许可清单 |
| G20/G20.1 权威海岸高程与分块预算 (`coast_world_stream.gd`) | `EXISTING` | `HS09-TE-G20` (`b929db8b`) | 项目原创 | 全局海床算法与高程零改动；仅查询 `sample_bed_height` 用于岸岩接地与海鸥防穿地净空 |

许可清单：[g24_coast_audio_licenses.json](../godot/assets/audio/g24_coast_audio_licenses.json) · [seabird_gull_license.json](../godot/assets/glb/seabird_gull_license.json)

## 3. S1–S3 生产切片实现

- **显式候选入口与隔离（COAST-04）**：新增 `--g24-coast-life`（挂载于 `--g23-r01` 候选链之上），由独立模块 [coast_life.gd](../godot/scripts/coast_life.gd) 与数据配置 [coast_life_g24.json](../godot/assets/data/coast_life_g24.json) 驱动。全部海岸增量实体为非持久程序化装配，不向存档写入任何 G24 字段（保持 `g23-r01-v1`）；移除 `--g24-coast-life` 即干净回退 G23-R01，默认 G18 不切换。
- **S1 局部自然岸线**：基于 [S1 实测岸线高程](evidence/te-g24/s1-shore-survey.json) 在南湾礁肩与北侧滩背补充 7 处真实接地扫描岸岩（带静态地形碰撞，并在首轮实景审查中修正北侧台岩坡面悬挑，提高埋深贴平沙滩）与 13 处上滩草簇；保留小屋海窗开阔视野、12 处赶海拾取与原栈桥泊位。
- **S2 海鸟一期**：装配 4 只盘旋海鸥（南湾、近海湾、码头湾、外海，椭圆/8 字航线，节奏振翅+M 形滑翔+转弯倾侧，强制地面/屋顶/相机净空，关闭投影以零增量阴影开销）及 1 只南湾礁石栖息海鸥（收翼静息并自然转头张望，玩家走近 `<5.5 m` 自然惊飞盘旋并在远离后回落）。雨夜自动归巢隐藏并静音；离岸 `>106 m`（如进镇）自动挂起隐藏并停音，返回 `<92 m` 恢复。
- **S3 局部浪花与海岸声**：`coastal_ocean.gdshader` 新增默认关闭的近岸浪花节律，在近岸浅水区以双周期波组包络驱动真实随时间变化的破浪白沫与沙滩回流丝网，不改变远海配色、船体干舱裁切与水下光学；`CoastNearshoreSwell3D` 沿 9 点近岸样条追踪玩家位置播放 CC0 实录海浪，自动受距离衰减、晴/阴/雨夜天气增益、室内低通、水下与暂停控制。

## 4. 开发最小原生验证（DEV_GATE）

原生环境：Apple M4 / Metal Forward+ / G12-A / Medium / FSR2 0.77 / 1920×1080，独立 `/tmp` 隔离槽，原生键鼠输入注入沿用 `tools/godot/g20/qa.gd` 阻尼瞄准。

| 门禁 | 开发实测结果 | 原始证据 |
| --- | --- | --- |
| COAST-01（路径、窗景与岸线） | **PASS（开发）**。原生键鼠从小屋室内→前门→露台→石阶→赶海沙滩→礁石点→沿 `coast_walk`/`wharf_ramp` 至东栈桥原泊位（距船体 `2.88 m`）→返屋全路点通过（0 失败、0 引擎报错）；12/12 赶海点完整，窗景自然开阔。保留首轮脚本直爬陡坡失败记录。 | [开发原生往返](evidence/te-g24/dev-native-route.json) · [保留首轮越坡失败](evidence/te-g24/first-route-cliff-attempt.json) · [窗景](screenshots/te-g24/01-cottage-window-seabirds.jpg) · [露台](screenshots/te-g24/02-porch-to-cove.jpg) |
| COAST-02（海鸟活动与预算） | **PASS（开发工程态）**。5/5 海鸥装配并活动（盘旋实测位移 `25.7 m`，栖岩海鸥走近实测惊飞 `mode: fleeing`，实测触发 CC0 海鸥叫声 `gullCallsPlayed: 1`）；原生 `R` 切雨夜 `seabirdsVisible: 0` 且停音，切回晴天恢复 `5`；原生 `Esc` 暂停/恢复正常；无头远距预算进镇 `budgetActive: false / farBirdsVisible: 0 / farSwellPlaying: false`。主观自然度待负责人签收。 | [开发原生往返](evidence/te-g24/dev-native-route.json) · [回退与远距预算](evidence/te-g24/fallback-and-budget.json) · [沙滩与海鸥](screenshots/te-g24/03-cove-surf-and-gulls.jpg) |
| COAST-03（动态浪花与声音） | **PASS（开发工程态）**。同机位间隔 3.5 s 海岸实机像素均值变化 `0.0655`（非静态贴图），附 80 帧编码的 720p 实机动态短片；室内低通 `2718 Hz` → 室外 `18000 Hz`，近岸 CC0 涌浪 `swellAudioPlaying: true` 且随玩家沿岸线追踪；晴天与雨夜色彩及雨线对比正常。人工听感与美学待负责人签收。 | [720p 动态短片](evidence/te-g24/coast-dynamic.mp4) · [雨夜岸线](screenshots/te-g24/04-cove-rain-night.jpg) |
| COAST-04（回退与存档隔离） | **PASS（开发）**。G24 写档不含任何 G24 字段（保持 `g23-r01-v1`）；移除 `--g24-coast-life` 后在 G23-R01 干净读取该档且 `coast_life == null / g24_surf_enabled == false`；默认 G18 零污染。 | [回退与远距预算](evidence/te-g24/fallback-and-budget.json) |
| COAST-05（短性能观察） | **开发短观察 PASS；正式 3×30 s 与两次离返生命周期 NOT_RUN（留独立 QA）**。近岸原生步行短观察 `13.046 s / 777 实绘帧 / 59.56 FPS / P95 21.9 ms`。退出仍复见既有 Metal `7 Texture RID`（归 `ENG-12`）。 | [短观察原始帧](evidence/te-g24/dev-coast-short-frames.json.gz) |

## 5. 本地试玩、逐级回退与复现命令

```bash
cd "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20"
G=/Applications/Godot.app/Contents/MacOS/Godot
QA=$(mktemp -d /tmp/tidehaven-g24.XXXXXX)
"$G" --path godot --log-file "$QA/engine.log" --resolution 1920x1080 -- \
  --world town --g20-coast --g22-boating --g23-town --g23-r01 --g24-coast-life \
  --g12-space --quality medium --upsampling fsr2-77 --g10-qa-slot "$QA/slot.json"
```

- **逐级回退（每次使用新 `/tmp` 槽）**：移除 `--g24-coast-life` 回退 G23-R01 → 再移除 `--g23-r01` 回退 G23 v3 → 移除 `--g23-town` 回退 G22 → 移除 `--g22-boating` 回退 G21 → 移除 `--g20-coast` 回到默认 G18。
- **开发原生验证脚本**：`tools/godot/g24/development_route.gd`（实机键鼠往返）与 `tools/godot/g24/fallback_isolation.gd`（无头回退与远距预算合约）。

## 6. 交付边界与停止声明

- 正式三段 30 秒性能窗口、两次离开海岸再返回资源生命周期、受影响镇区短观察与跨入口完整复核留待独立 QA（需 ChatGPT 开发预审批准后由全新独立会话执行）。
- 负责人主观产品/音画/自然度签收、Windows 与原生分辨率保持 **NOT_RUN**。
- 停止开发，等待 ChatGPT 开发预审；不自动启动独立 QA、不切换默认世界、不启动下一阶段。
