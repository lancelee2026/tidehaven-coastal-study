# TE-OCEAN-ART-01-R02｜着色器专门化 HOLD 状态独立定向 QA 报告（L2）

- **日期**：2026-12-17
- **裁决总览**：`VARIANT_SPECIALIZATION_QA=PASS_SCOPED` · `ROLLBACK_EQUIVALENCE_QA=PASS_SCOPED` · `ON_OPTICAL_BOUNDARY_QA=PASS_SCOPED` · `CNC_SHORT_ATTRIBUTION_QA=PASS_SCOPED_DIAGNOSTIC_ONLY` · `VISUAL_BOUNDARY_QA=PASS_SCOPED` · `FIXED_FIXTURE_SHORE_LOOP_QA=PASS_SCOPED` · `CROSS_VARIANT_ISOLATED_SAVE_QA=PASS_SCOPED` · `G34C_OFF_CASCADE_QA=PASS_SCOPED`（复用开发干净实证 + 静态审计）· `LEGACY_SHORE_LOOP_GATE=FAIL` · `SURFACE_PERFORMANCE_GATE=FAIL` · `REEF_PERFORMANCE_GATE=PASS_SCOPED`（继承开发）· `V09_RISK_SCREEN_15S=PASS_DIAGNOSTIC_ONLY`（继承开发）· `RESOURCE_RESIDENCE_GATE=PARTIAL` · `WORKSPACE_GATE=PASS` · **`QA_LEVEL=L2` · `R02_VARIANT_SUBITEM_QA_STATUS=PASS_SCOPED` · `QA_STATUS=FAIL`**（整体 OA01/R02 正式门禁维持 FAIL，保留原 OA01 `QA_STATUS=FAIL` 与 R01 回退子项 `APPROVED_SCOPED`）· **`ENGINEERING_GATE=HOLD` · `PRODUCT_GATE=HOLD` · `PRODUCTION_GATE=HOLD` · `LANCE_ART_SIGNOFF=NOT_RUN`**
- **锁定锚点**：锁定生产源码 `1f0ebac9226e87ed2738f9582195a9c8bff5e37c` · 本地开发交接 HEAD `8d008215177f723fa3d00924835a9e2dfc57459b` · 第一阶段公开开发快照 `2d45f4b4ee10abee29304116a13648866d8b7f4f`（父快照 `27aaccfdc82ae13ac45baffdbac698270d8caa24`）· R01 受测源码 `26b08b63a9db1f0c3e27241d77d334912c94aa9d` · 历史基准本地 `8848c1f22a7bd1fa1d2f4b584a629fd587a4a5cf` / 公开 `0296d6c20f1ddc6149a0e090f701776409ab3262`
- **工作树与零修改**：唯一正式生产工作树 `HS09-TE-G20`（分支 `te-g31/home-life`，共享对象库 `HS09-T01.6/.git`，注册工作树 `3` 棵，零新增完整 worktree，生产库 `0` remote）。相对 `1f0ebac9` 对 `godot/` 零改动（相对 `26b08b63` 仅变更授权的 4 个生产文件），相对 `8d008215` 对既有工具与历史原始证据目录零改动。根目录磁盘占用 `14 GiB`（基线 `13.19 GiB`，预警线 `18.19 GiB`），Mac 可用空间 `37 GiB`。
- **独立性与预算披露**：本次 QA 在干净独立的 Antigravity 会话（Gemini 4 Neon High，零原开发会话上下文）内执行，未调用 Astra High 或额外高推理子 Agent；未启用 Codex Medium，按第 0 节如实披露**同厂商模型家族独立性边界**。本轮仅执行 3 次短监督启动（1 次 `C1/N/C2` 短诊断 + 1 次 ON 视觉/夹具/隔离档 + 1 次 OFF 绑定/跨变体读档/夹具），**0 次正式 45/30 s 性能窗重跑、0 次长时热测、0 次补跑重试**。

---

## 1. QA-A：独立静态预处理、真实绑定与 ON 光学边界核验

通过独立只读脚本 [audit_variants_and_boundaries.py](../../../tools/godot/ocean_art_01_r02_qa/audit_variants_and_boundaries.py) 产出 [static-and-optical-audit.json](static-and-optical-audit.json)：

1. **预处理与历史 OFF 等价性**：
   - 独立展开 `coastal_ocean.gdshader`（OFF，`35,072 B`）与 `coastal_ocean_oa01.gdshader`（ON，`40,988 B`，相对 R01 合并版 `55,933 B` 文本长度 `-26.7%`）。**严格区分文本长度与 GPU 指令数**：字节缩减仅代表预处理源码长度，Metal GPU 指令数、VGPR 与 occupancy 未测得，保持 `UNKNOWN`。
   - `vertex()` 在 `8848c1f2`、`26b08b63`、R02 OFF、R02 ON 四版间逐字节一致（SHA-256 `18e1d5b3a12e9631b8aa0ceae9d1ed1825964447bbf8e5b77f0c39f832551c22`）。
   - OFF 变体全部 9 个函数（`ocean_shape`、`bed_height`、`_s2b_hash21`、`_s2b_noise2`、`eval_s2b_water_light`、`eval_sky_radiance`、`eval_s2b_sky_reflection`、`vertex()`、`fragment()`）归一化源码与历史 `8848c1f2` **100% 一致**；相对 `8848c1f2` 仅新增 1 条未在函数体引用的兼容声明 `uniform float oa01_optics_weight = 0.0;`（及无语义影响的 helper 定义先后顺序调整）；零 OA01 符号残留。ON 变体中历史死函数 `eval_sky_radiance` / `eval_s2b_sky_reflection` / `oa01_w` 均已编译期剔除。
2. **选择器、Uniform 写入与实际材质数审计**：
   - `world_loader.gd:784-793` 在加载期一次性按 `ocean_s2b_enabled and ocean_art_01_enabled` 选择 `coastal_ocean_oa01.gdshader` 或 `coastal_ocean.gdshader`；`main.gd:240,262-277` 级联语义（`--no-ocean-s2b`、`--no-ocean-art-01`、`--no-g34c-dive-journal`）静态闭环。
   - 全 `godot/scripts/` 扫描确认：`oa01_optics_weight` 仅单点加载写入（`world_loader.gd:793`，`0/1`），`s2b_optics_weight` 仅加载写入（`world_loader.gd:792`、`ocean_s2b.gd:42`），**零加载后非端点写入**；`a01_art_weight` 保留 `lighting_env.gd` 非二值运行时状态（并在 `qa_b_cnc` 窗后实机复验 `day=1.0 / overcast=0.30 / night=0.0`，全程保持同一 `coastal_ocean_oa01.gdshader`）；`add_ocean_plane()` 仅用于 `cafe/grocery/coexist/lab`，`town` 实机场景仅存在 **1 个**海面网格与材质（`/root/Main/WorldLoader/cottage_a87_phase1/CoastalOceanA7`，`coastalOceanPlaneCount=0`），零逐帧切换或重复绘制。
   - 实际启动绑定核验覆盖：默认 ON（`qa_b_cnc` 与 `qa_c_on`，绑定 `res://shaders/coastal_ocean_oa01.gdshader`，`s2b=1.0, oa=1.0, fft=1.0`）、`--no-ocean-art-01` OFF（`qa_c_off`，绑定 `res://shaders/coastal_ocean.gdshader`，`s2b=1.0, oa=0.0, fft=1.0`），并复核复用开发干净 `g34c_off` 实证（`--no-g34c-dive-journal --g34c-case outer-off`，`gameExit=0, loggerExit=0, manifestErrors=[]`，绑定 `coastal_ocean.gdshader`，`g34cEnabled=false, oceanS2bEnabled=true, oceanArt01Enabled=false, lifeArt02/03=false`）。
3. **ON 光学边界独立审计（区分三类事实，不将近似阈值称严格恒等）**：
   - **22 组转译范围边界**：22 组端点复算（OFF 对 `8848c1f2` 误差 `0.0`，ON 对 `26b08b63 ON` 误差 `0.0`）**仅覆盖 `if (below < 0.95)` 内局部浪谷/浪冠/颜色 `body` 段**，不能代表整段 `fragment()` 或 GPU 像素恒等。
   - **已证数学差异（相对 `26b08b63 ON`）**：
     - `full_submerged = (uw_mask >= 0.999)`（L769/L813）：在 `uw_mask ∈ [0.999, 1.0)`（`cam_w.x >= 5.0` 时水线下方约 `7 mm` 极窄过渡带）跳过水面着色，最大线性色差与 Alpha 差 `<= 0.001 * |surf - under|`（约 `<= 0.001`）；`[0.95, 0.999)` 弯月面仍完整保留 Beer-Lambert 回退。
     - `eval_oa01_sky_reflection` 的 `sky_storm_w < 0.999 / > 0.001 / > 0.999`（L205–221）：纯晴（`0.0`）与纯雨夜（`1.0`）误差为 `0.0`，但**过渡天气并非严格恒等**——`(0, 0.001]` 与 `(0.999, 1.0)` 存在 `<= 0.001 * |day - storm|` 误差；且精确等于 `sky_storm_w == 0.999` 时同时不满足 `< 0.999` 与 `> 0.999`，落入 `mix(vec3(0), storm_sky, 0.999)`（实算最大线性 RGB 差 `0.000793`，属轻微非完备边界划分，不致黑屏但应如实记录）。
     - `detail > 0.0001`（L820/L974）：`dist >= 78.0 m` 严格等价 `0.0`；在 `dist ∈ [77.63 m, 78.0 m)` 跳过近岸波纹/泡沫（误差 `<= 1e-4`）；`a03_hull_collar > 0.001` 条件显式保留 `78 m` 外船体水线波纹采样。
     - `foam > 0.0001`（L1102）、`storm < 0.999`（L901/L914）、`sunlight > 0.001`（L951）：端点严格等价，极窄过渡带截断误差 `<= ~0.001`。
     - 预计算方向常量（`_oa01_capillary_slope` `1.0007508`/`1.0023583`、`moon_dir`）与 `pow`/倒数改写：float32 ULP 级差异（`~1e-7..1e-6`）。
     - ON `fragment()` 硬编码 `s2b=1, oa01=1`：在 `world_loader.gd:784` 选择约束下安全，但若未来外部代码对 ON 变体写入非 1 权重将被片元静默忽略。
   - **导数与潜在可见边界风险**：`ripples` 声明为 `filter_linear_mipmap`，R02 ON 将原本位于一致控制流顶部的 `bands/riffle/lace = texture(ripples, ...)` 移入非一致分支 `if (!full_submerged)` 与 `if (detail > 0.0001 || a03_hull_collar > 0.001)`，在跨水线与 `78 m`/船体领口 2×2 quad 边界上隐式 LOD 导数按 GLSL/MSL 规范属未定义行为（因两处边界权重均 `<= 0.001` 而在实机视觉中被高度衰减，实测未见可见伪影，但属真实规范差异）。相对地，水下 `uw_mip` 改用一致流提升的 `abs(dpx)+abs(dpy)` 替代原非一致分支内的 `fwidth(p)` 属于正向改进。
   - **未知 GPU 微架构**：Godot 4.7.2 Metal `viewport_get_measured_render_time_gpu` 全为 `0.0`，无 Metal ISA / 寄存器 / occupancy 数据，不对微架构根因作猜测。

---

## 2. QA-B：有界同进程 C1/N/C2 ON 收益复验与继承正式门禁

独立驱动 [qa_b_cnc.gd](../../../tools/godot/ocean_art_01_r02_qa/qa_b_cnc.gd) 在固定 V01 晴海玩家相机 `(24.0, 0.55, 4.0) → (58.0, 0.2, -6.0)`、M4 Metal `1920×1080` Medium FSR2 `0.77`（内部 `1478×832`）、VSync cap60、同进程 `gamePid=83312, gameExit=0, loggerExit=0, stop=null`、14/14 宿主采样全 `nominal / AC_FULL`、`289` 活动/可见分块（`0` 加载/释放）、恒定 `2,955.9 MiB` VRAM、每段 `3.0 s` 隔离预热 + `12.2 s` 计时窗下完成复验（[cnc-attribution.json](cnc-attribution.json)）：

| 稳态窗（12.2 s，同进程 V01） | 实际 Shader | 帧 / 秒 | FPS | Mean (ms) | P50 (ms) | P95 floor / NR (ms) | P99 (ms) | Max (ms) | 预热峰值 / FFT Δ / DC |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| **C1 (`qa_C1_r01_on`)** | R01 `26b08b63` ON（内存对照） | 579 / 12.227 | 47.353 | 21.118 | 21.054 | **23.103 / 23.103** | 24.325 | 35.761 | `23.301 ms` / `+580` / `487→461` |
| **N (`qa_N_r02_on`)** | R02 `coastal_ocean_oa01.gdshader` | 610 / 12.348 | **49.402** | **20.242** | 20.339 | **21.805 / 21.805** | 22.543 | 23.427 | `23.304 ms` / `+611` / `461→454` |
| **C2 (`qa_C2_r01_on`)** | R01 `26b08b63` ON（内存回切） | 588 / 12.401 | 47.416 | 21.090 | 21.185 | **22.862 / 22.862** | 23.750 | 24.927 | `23.276 ms` / `+589` / `452→502` |

- **复验结论（`CNC_SHORT_ATTRIBUTION_QA=PASS_SCOPED_DIAGNOSTIC_ONLY`）**：
  - 首尾漂移 `C2 − C1` = **`-0.028 ms` 均值 / `-0.241 ms` P95（floor 与 NR 一致）**，均远小于 `0.500 ms` 漂移门槛，配对有效。
  - `N vs avg(C1, C2)` = **`-0.862 ms` 均值 / `-1.178 ms` P95（floor 与 NR 均为 `-1.178 ms`）/ `+2.017 FPS`**，均值与 P95 同时超过 `-0.800 ms` 收益门槛且无退化，独立复验并强于开发短窗（开发为 `-0.716 ms` 均值 / `-0.843(fl) / -0.841(nr) ms` P95）。
  - **诚实局限**：本轮 V01 绝对基线（`C1/C2 ~21.10 ms`）较开发会话（`~19.91 ms`）高约 `1.1 ms`，说明跨会话宿主/海钟/生态相位存在绝对漂移，也进一步印证短窗不能替代正式门禁；海钟与生态未冻结；Metal 分通道 GPU 计时全 `0.0`（`UNKNOWN`）；SMC 整机功耗非游戏独占功耗。
- **继承正式性能门禁（离线从开发 `raw/*.json.gz` 独立复算一致，未重跑 4×45/30 s）**：
  - **Surface ON 45 s**：`53.058 FPS / mean 18.847 ms / P95 24.455 ms`（`206` 帧 `>23.012 ms`，`max 139.758 ms`）→ **`FAIL`**（超门槛 `+1.443 ms`）。
  - **Surface OFF 45 s**：`55.550 FPS / mean 18.002 ms / P95 23.375 ms`（`159` 帧 `>23.012 ms`，`max 129.105 ms`）→ **`FAIL`**（超门槛 `+0.363 ms`）。
  - **Reef ON / OFF 30 s**：`59.837 FPS / P95 19.913 ms` 与 `59.999 FPS / P95 19.864 ms` → **`PASS_SCOPED`**（继承开发）。
  - **V09 ON 15 s**：`51.873 FPS / P95 20.677 ms` → 仅诊断，不替代 E01 10 min 长测。
  - 第 5 航腿 `>100 ms` 转向长帧继续登记 `RENDER-JITTER-01` P0，不作未经证实的阴影/FFT/流送单因归因。**绝不以短窗收益解除 `SURFACE_PERFORMANCE_GATE=FAIL` 或 `ENGINEERING_GATE=HOLD`。**

---

## 3. QA-C：近相位视觉边界、返岸夹具与跨变体隔离存档

独立执行 `qa_c_on`（[qa_c_on.gd](../../../tools/godot/ocean_art_01_r02_qa/qa_c_on.gd)，`gameExit=0, loggerExit=0`，`19/19` 布尔全通）与 `qa_c_off`（[qa_c_off.gd](../../../tools/godot/ocean_art_01_r02_qa/qa_c_off.gd)，`loggerExit=0`，详见下述 `gameExit=1` 口径披露），汇总于 [visual-fixture-save.json](visual-fixture-save.json)：

1. **近相位视觉边界复核（解决开发 V05 8.28 s 失同步疑点）**：
   - 在 `qa_c_on` 中去除 8.2 s 短片夹塞，以真实 `player.camera` 同进程 `0.059–0.092 s` 近相位切换对比 R02 ON vs R01 ON（不宣称像素恒等，保留海钟未冻结披露）：
     - `V01_surface_day`：`dt=0.092 s`，`MAD=7.985/255`（开发为 `8.349 s / 19.052`），公开代表图 [V01_surface_day_qa_r02_vs_r01_on.jpg](media/V01_surface_day_qa_r02_vs_r01_on.jpg)。
     - `V05_seabed_up_day`：`dt=0.059 s`，`MAD=8.577/255`（开发为 `8.284 s / 39.524`），公开代表图 [V05_seabed_up_day_qa_r02_vs_r01_on.jpg](media/V05_seabed_up_day_qa_r02_vs_r01_on.jpg)——实机目视证实两侧 Snell 窗、折射天空、深青色 TIR 浪底与礁石明暗色域一致，**明确排除开发 V05 失同步图造成的疑似着色器回归疑点**。
     - 本地补充观察 4 个光学边界机位（不额外公开超额图）：`V06_waterline_meniscus`（`dt=0.079 s, MAD=5.440`，跨水线连续无裂痕/无明显 mip 伪影）、`V01_overcast_transition`（`dt=0.085 s, MAD=7.762`，`storm=0.48, sunlight=0.22, a01_art_weight=0.30`）、`V07_shore_foam_day`（`dt=0.083 s, MAD=4.248`）、`V08_hull_collar_day`（`dt=0.082 s, MAD=5.320`，`dry_hull` 与船体浪领口一致）。
   - 两张公开对比图经目视确认**零试用猫出镜**；整体美术签收仍归 Lance（`LANCE_ART_SIGNOFF=NOT_RUN`）。
2. **已修正私有返岸夹具 `(3.0, 9.5)` ON/OFF 独立复验（历史 FAIL 保留）**：
   - 历史 `(4.5, 2.2)` 路线 **`LEGACY_SHORE_LOOP_GATE=FAIL` 原样保留**。R02 新路线将入水时长由 `5.0 s` 调整为 `8.5 s` 属夹具几何适配，按独立受测范围核验（严格保留 `-1.35 m` 下潜、`0.65 m` 返岸半径、`14.0 s` 时限、原生键鼠输入、初始定位后零传送、零碰撞修改）。
   - **ON 实测 PASS**：预检 `bedStartY=+0.195 m`（高出 `waterlineY=0.034 m` `+0.161 m`）、`CoastalTerrainCollider`、`capsuleOverlapCount=0`、`x=31 m` 海床 `-3.137 m`；下潜至 `y=-1.652 m <= -1.35 m`（`_descend` 实机校验 `SUBMERGED`），原生返岸至 `[3.549, 0.092, 9.528]`（`finalDistXZ=0.5493 m <= 0.65 m`，`LAND`）。
   - **OFF 实测 PASS**：下潜至 `y=-1.636 m <= -1.35 m`，原生返岸至 `[3.554, 0.091, 9.529]`（`finalDistXZ=0.5551 m <= 0.65 m`，`LAND`）。
   - 注：开发 `r2_r3_protect.gd` 与 QA `qa_c_on/off.gd` 中字典字段 `afterDownMode/afterRiseMode` 均因在返岸后构造字典而读取到最终 `LAND (0)`，实际下潜与上浮水态已由 `_descend()`（`WaterMode.SUBMERGED=2`）与 `_rise()`（`checks.nativeSurface=true`, `WaterMode.SURFACE_SWIM=1`）实时断言。
3. **原生玩法、跨变体隔离存档（ON 存 → OFF 读）与 19 真实存档保护**：
   - **ON 原生浅礁与隔离存档（`qa_c_on`，`gameExit=0`）**：`nativeDiveReef / reefReady / torch / observedButterfly / nativeAbalone / nativeConch / nativeJournal / nativeIsolatedF5F9 / boatPreserved` 全部 `true`，嵌套 `isolated.checks` `7/7` 全 `true`，写入非空隔离档（`reef_abalone=1, reef_conch=1, observed=[blue_tang, butterfly], schemaVersion=2.1.0, townStory=g33b, diveJournal=g34c`）。
   - **跨变体 ON 存 → OFF 读兼容（`qa_c_off`，`loggerExit=0, gameExit=1` 如实保留）**：将 `qa_c_on` 写入的非空隔离 `slot.json` 预置到 `qa_c_off` 独立 `/tmp/` 目录，在 `--no-ocean-art-01`（`res://shaders/coastal_ocean.gdshader`）下按原生 `F9` 读取并再执行 OFF 下 `F5/F9` 往返：实机确认 `afterF9Abalone=1, afterF9Conch=1, afterF9Observed=[blue_tang, butterfly], afterF9BoatPreserved=true, afterF9SlotBytesUnchanged=true, afterF9ShaderStillOff=true, offRoundtripF9BytesStable=true, offRoundtripAbalone=1, offRoundtripConch=1`。原始 `gameExit=1` 仅因 QA 脚本误查键名 `schema`/`story`（实际键名为 `schemaVersion`/`townStory`），已离线核验两份隔离槽 JSON 均含 `schemaVersion="2.1.0", townStory="g33b", diveJournal="g34c"` 且 23 个顶层键完全一致；按零补跑原则原样保留 `gameExit=1` 原始记录。
   - **19 条真实存档路径零改动**：QA 运行前后 `saves.py` 聚合 SHA-256 均为 `1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412`（`1` 存在 / `18` 不存在），逐字节一致；不公开单文件哈希与存档正文。
   - **明确区分本轮独立实测与继承开发证据**：本轮独立实测了 ON/OFF 启动绑定、`a01_art_weight` 三天气非二值切换、V01 `C1/N/C2`、近相位 V01/V05 及 4 个边界机位、`(3.0, 9.5)` ON/OFF 返岸、浅礁原生采集与 ON→OFF 跨变体隔离存档、`lifeArt02/03` & `catClips=51` 保留；**继承开发证据（本轮未重跑）**：`g34c_off` 实机探针、V06 `3/3` 跨水线循环、V08 `13.86 m` 泊船生命周期、FFT 远镇暂停/返海恢复、4×45/30 s 正式性能窗及 V09 15 s 诊断窗。

---

## 4. 开发阶段报告证据口径修正清单（保留所有历史原件）

1. **`protect_on` 与 `reef_on` 拆分口径**：开发 `protect_on` 顶层 `12/16`（`nativeAbalone / nativeConch / nativeIsolatedF5F9 / observedButterfly` 4 项为 `false`，`gameExit=1`）原样保留；`reef_on` 窗后补证为独立进程，原件顶层 `16/16` 布尔全 `true`（覆盖浅礁窗口与窗后采集/手电/泊船/隔离档，**不含** V06/V08/FFT/返岸）并另有 `isolated.checks` `7/7`，二者并非同一运行的“16/16 全通”。
2. **ON 光学近似阈值不得称“严格恒等”**：修正开发注释与报告将 22 组局部 `body` 转译及 `sky_storm_w` 跳分支外推为全局“exact identity”的口径；明确区分端点 `0.0` 等价、过渡区 `<= 0.001` 近似误差、exact `0.999` 边界小瑕疵与非一致分支纹理隐式导数风险。
3. **源码体积 ≠ GPU 指令数**：修正 `-26.7%` 仅指预处理源码字节缩减，GPU 指令/寄存器/分通道计时保持 `UNKNOWN`。
4. **开发 V01/V05 ON 失同步图不可直接证明视觉无回归**：开发 `views_on` 因夹塞 8.2 s 短片导致 `V05` 间隔 `8.284 s / MAD 39.524`，不足以自证等价；本轮已由 `0.059–0.092 s` 近相位对照补齐证据。
5. **开发短窗边际裕度披露**：开发 R1 `N vs avg(C1,C2)` P95 仅超 `-0.800 ms` 门槛 `0.041 ms`；本轮独立复验取得 `-0.862 ms` 均值 / `-1.178 ms` P95，仍仅作短窗归因，绝不替代正式门禁。
6. **开发 RESUME 路径笔误修正**：开发 `TE-OCEAN-ART-01-R02_RESUME.md` L114 写为 `raw/r2_views_off_aborted_supervisor.json.gz`，实际原件路径为 `handoff/evidence/ocean-art-01-r02/raw/views_off_aborted_supervisor.json.gz`。

---

## 5. 最终门禁裁决、继承债务与停机建议

- **维持 HOLD**：`SURFACE_PERFORMANCE_GATE=FAIL`、`LEGACY_SHORE_LOOP_GATE=FAIL`、`PRIOR_OA01_QA_STATUS=FAIL`、`QA_STATUS=FAIL`（整体）、`ENGINEERING_GATE=HOLD`、`PRODUCT_GATE=HOLD`、`PRODUCTION_GATE=HOLD`、`LANCE_ART_SIGNOFF=NOT_RUN`。
- **继承全部既有债务**：`RENDER-JITTER-01`（P0）、`PERF-THERMAL-01`、`ENG-12`（本次 QA 退出亦见 7 Texture RID / 5 ObjectDB 警告）、`SEA-01-LIFECYCLE-EQUIV`、`OUT-05`、`REEF-OPTICS`、`OP-11/14/16/17/25`、以及 `G30-GTM-COMMERCIAL-CAT-LICENSE`（P0）。
- **建议下一步（仅待审批，不自行启动）**：R02 生产源码 `1f0ebac9` 的单源编译期变体专门化（OFF 历史等价恢复 + ON 可复现短窗收益 + 视觉/夹具/跨变体隔离存档验证）已通过独立定向核验（`R02_VARIANT_SUBITEM_QA_STATUS=PASS_SCOPED`）。建议研发总控与 Lance 批准**保留 `1f0ebac9` 作为局部受控优化**，并在后续审批下转入**有界公共海面性能治理**（优先解决 `RENDER-JITTER-01` P0 与 ON/OFF 共同超线的公共海面帧预算）。本会话完成第二次许可过滤 GitHub 快照发布与匿名校验后**立即停止**，不自行启动 R03、公共性能治理、OA02、CAT-ART 或修改生产默认路径。
