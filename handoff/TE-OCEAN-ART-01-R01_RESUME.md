# 《海下拾光》TE-OCEAN-ART-01-R01 · 回退契约定向补正（L2）开发交接

- **日期**：2026-12-17
- **执行工作树**：`/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20`（唯一正式生产工作树，分支 `te-g31/home-life`；公用对象库 `../HS09-T01.6/.git`；过滤发布树 `../.hs09-github-snapshot`；注册工作树 `3` 棵，零新增完整 worktree，生产库零 remote）
- **开工实核本地 HEAD**：`e38167169ae05ad9bd917a95a6c5749fb671de04`（父提交为独立 QA 证据 `b3f9e24cce12477a62876da73d85ba2cc4730f4c`；工作树干净；已核实 `8848c1f2 → 11f9ac06 → 123010e4 → b3f9e24c → e3816716` 线性祖先链）
- **最新公开父快照**：`2280303277ab9939915e20ce63b50418ee947ebd`
- **前序锁定受测生产源码（OA01）**：`11f9ac060c4beb33ad23804d4b56cabf2d2fdda9`
- **OA01 前历史基准**：公开 `0296d6c20f1ddc6149a0e090f701776409ab3262` · 本地元数据补正 `8848c1f22a7bd1fa1d2f4b584a629fd587a4a5cf`
- **本轮锁定生产源码（R01）**：`26b08b63a9db1f0c3e27241d77d334912c94aa9d`（仅改 `godot/shaders/coastal_ocean.gdshader` `+9/-7` 行，其余所有生产源码与资产零改动）
- **总门禁裁决**：`ROLLBACK_EQUIVALENCE=PASS_SCOPED` · `SURFACE_PERFORMANCE_GATE=FAIL` · `V06_V08_PROTECTION=PASS_SCOPED` · `SHORE_LOOP=FAIL` · `RESOURCE_RESIDENCE_GATE=PARTIAL` · `WORKSPACE_GATE=PASS` · `DEV_GATE=PARTIAL` · `QA_LEVEL=L2` · `QA_STATUS=NOT_RUN`（原 OA01 `QA_STATUS=FAIL` 完整保留）· **`ENGINEERING_GATE=HOLD`** · `PRODUCT_GATE=HOLD` · `PRODUCTION_GATE=HOLD` · `LANCE_ART_SIGNOFF=NOT_RUN`

---

## 1. R0：回退契约补正与静态等价证明

仅修改 [coastal_ocean.gdshader](../../godot/shaders/coastal_ocean.gdshader#L543-L570)，使用既有双门控权重 `oa01_w = oa01_optics_weight * s2b_optics_weight`（零新增全局开关、零新增 uniform、零新资源），将独立 QA 证实的 18 项未门控参数全部收口回 `8848c1f2` 与 `11f9ac06` 端点：

| 受影响分支与行号（`26b08b63`） | 历史 `8848c1f2` / `R01 OFF (oa01_w=0)` | `11f9ac06 ON` / `R01 ON (oa01_w=1)` |
|---|---|---|
| 近水浪谷 `trough_fft` / `trough_shade`（L544–545） | `v_fft_height * 0.42`, `clamp[-0.16, 0.16]`, 外界 `[0.70, 1.12]` | `v_fft_height * 0.48`, `clamp[-0.20, 0.18]`, 外界 `[0.60, 1.15]` |
| 近水背光浪冠散射 RGB（L552） | `vec3(0.026, 0.25, 0.24)` | `vec3(0.020, 0.255, 0.235)` |
| 远海浪谷 `trough_fft` / `trough_shade`（L559–560） | `v_fft_height * 0.48`, `clamp[-0.22, 0.20]`, 外界 `[0.64, 1.14]` | `v_fft_height * 0.54`, `clamp[-0.26, 0.22]`, 外界 `[0.54, 1.18]` |
| 远海 `open_body` 混色（L563） | `bands.b * 0.55 + clamp(v_fft_height * 1.4 + 0.45, 0, 1) * 0.45` | `bands.b * 0.45 + clamp(v_fft_height * 1.65 + 0.45, 0, 1) * 0.55` |
| 远海 `open_crest` 阈值与高度系数（L565） | `smoothstep(0.04, 0.34, v_fft_height + dy * 0.6)` | `smoothstep(0.03, 0.30, v_fft_height + dy * 0.65)` |
| 远海浪冠散射 RGB 与基础系数（L568） | `vec3(0.018, 0.24, 0.23)`, `0.32 + 0.72*back` | `vec3(0.016, 0.245, 0.225)`, `0.34 + 0.72*back + 0.25*sun_face` |
| 远海雨夜底色 RGB（L570） | `vec3(0.003, 0.009, 0.016)` | `vec3(0.002, 0.008, 0.015)` |

- **全路径逐式核验与 12 组确定性边界反例**：详见 [r0-equivalence.json](evidence/ocean-art-01-r01/r0-equivalence.json)（验证脚本 [verify_r0_equivalence.py](../../tools/godot/ocean_art_01_r01/verify_r0_equivalence.py)）。完整复现 QA 两项数学反例（修前 `11f9ac06` OFF 相对 `8848c1f2` 近水浪谷 `1.042→1.048`、远海雨夜每通道 `-0.001`、最大体色差 `0.019716`），修后 `R01 OFF` 对 `8848c1f2` 全部 12 组最大绝对误差 **`0.0`**，`R01 ON` 对 `11f9ac06` 全部 12 组最大绝对误差 **`0.0`**；`s2b_optics_weight=0` 完全跳过整段。
- **级联与泡沫说明**：`--no-ocean-art-01` 时 `oa01_w=0` 且 `fft_slope` 走未旋转历史路径，LA01/02/03 保持不变；`oa01_w=1` 时泡沫 L776 读取经级联 1 黄金比例旋转去相关后的 `fft_slope`（与 `11f9ac06` 一致）；`--no-ocean-s2b` 令 `s2b_optics_weight=0, oa01_optics_weight=0` 并级联关 LA02/03；`--no-g34c-dive-journal` 令 `g34c=false, oa01_optics_weight=0, s2b_optics_weight=1.0` 并级联关 LA02/03。**静态代数等价不代表 GPU 编译后逐位一致或编译后性能等价。**
- **冻结文件与指纹保护**：
  - `coastal_ocean.gdshader` SHA-256：历史 `8848c1f2` `13e3d80cc226f8df37a460fa23968620fe9533bb2b5fd4df9c59d347360b7e5f` → 修前 `11f9ac06` `f07bd59304176f2b5613dde817bdf57c729a0005f610719c39b3b94c5d990307` → 修后 `26b08b63` `4f4a35b4630d2b5df46cc2fc76a5f59b8bf958de62c0a75deec84f7a848beb35`。
  - `vertex()` 字节块 SHA-256 三版完全一致：`18e1d5b3a12e9631b8aa0ceae9d1ed1825964447bbf8e5b77f0c39f832551c22`。
  - `main.gd`、`world_loader.gd`、`ocean_s2b.gd`、`ocean_wave_contract.gd`、`ocean_fft/wave_generator.gd`、`reef_water.gd`、`reef_optics.gdshaderinc`、`coast_world_stream.gd`、`lighting_env.gd`、`sea_art_a03.gd` 与 `11f9ac06` 100% 字节一致。

---

## 2. R1.1：最小视觉回退对照与开关绑定诊断

复用独立玩家相机视角（1920×1080 Medium FSR2 `0.77`，内部 `1478×832`，不录视频），在锁定 `26b08b63` 上完成 **A（历史 `8848c1f2` 着色器受控内存诊断绑定）**、**B（R01 OFF）**、**C（R01 ON）** 8 个晴/雨夜机位对照（V01 日/夜、V02 日、V05 日/夜、V07 日、V09 日/夜），全部无试用猫、无脚本/着色器报错：

- **历史着色器 A 受控绑定实证**：内存读取 `git show 8848c1f2:godot/shaders/coastal_ocean.gdshader`（SHA-256 校验通过），`34/34` 个历史 uniform 与纹理全部重绑并核验，`hasOa01Uniform=false`，零污染工作树、零新增 worktree。
- **未锁相诚实声明**：分进程运行海钟跨 A/B/C 偏差 `0.05–0.13 s`（例如 V01 日 `5.638 / 5.573 / 5.505 s`），不宣称逐像素一致；视觉三联图（[V01 日](evidence/ocean-art-01-r01/media/V01_surface_day_abc.jpg) · [V01 夜](evidence/ocean-art-01-r01/media/V01_surface_night_abc.jpg) · [V02](evidence/ocean-art-01-r01/media/V02_shallow_day_abc.jpg) · [V05 日](evidence/ocean-art-01-r01/media/V05_seabed_up_day_abc.jpg) · [V05 夜](evidence/ocean-art-01-r01/media/V05_seabed_up_night_abc.jpg) · [V07](evidence/ocean-art-01-r01/media/V07_shore_rocks_day_abc.jpg) · [V09 夜](evidence/ocean-art-01-r01/media/V09_cottage_window_night_abc.jpg)）显示 B 与 A 视觉恢复一致，C 完整保留 OA01 候选光学效果。V05 仅作短机位诊断，不冒充持续仰视性能。
- **开关级联实测 + 静态合并证据**（[visual-and-flags.json](evidence/ocean-art-01-r01/visual-and-flags.json)）：
  - `flags-s2b-off`（实测，`gameExit=0, manifestErrors=[]`）：`s2bWeight=0.0, oaWeight=0.0, oceanS2bEnabled=false, oceanArt01Enabled=false, la02=false, la03=false`。
  - `flags-g34c-off`（实测，`gameExit=2` 为继承自 `o0_audit.gd` 的 `G34C_CANDIDATE_MISMATCH` 断言，原样保留）：实测绑定 `g34cEnabled=false, s2bWeight=1.0, oaWeight=0.0, oceanArt01Enabled=false, la02=false, la03=false`。
  - LA01/02/03 独立性：`views-off/on` 均实测 `la02=true, la03=true, la01Bound` 完整，且 `main.gd`、`world_loader.gd` 相对 `11f9ac06` 零改动，继承既有 6 组隔离矩阵。

---

## 3. R1.2：三方 45 秒海面性能对照（绝对裁决：全 FAIL）

环境：M4 Metal、Godot 4.7.2 官方调试版、1920×1080 Medium、FSR2 `0.77`（`1478×832`）、VSync cap60、原生态与原灯影、既有四目标晴海路线（含第 2 段与第 4→1 折返，零补跑）。三窗均独立进程、预热 `13.34–13.98 s`、全程 **100% `nominal` + `AC_FULL`**、无热告警、`5/5` 驱动检查通过、`gameExit=0`；正式门禁 `FPS ≥ 45` **且** `P95 ≤ 23.012 ms`（floor 与 nearest-rank 同报并按较严裁决）。GPU 分通道计时为 **`UNKNOWN`**（Godot 4.7.2 Metal `viewport_get_measured_render_time_gpu` 返回 `0.0`）。

| 窗口（分类） | 帧 / 秒 | 行程 (m) | FPS | 均值 (ms) | P50 / P95(floor/NR) / P99(NR) / max (ms) | `>23.012`（允许） | `>33.3 / 50 / 100` | CPU P95 / max | FFT 增量 / 功率 / RSS | 监督退出 | 数值裁决 |
|---|---|---:|---:|---:|---|---:|---|---|---|---:|---|
| **A: `surface-hist`**（历史 `8848c1f2` 诊断） | 2564 / 45.711 | 157.47 | **56.092** | 17.828 | 17.346 / **23.300 / 23.300** / 25.327 / 103.933 | 161 (128) | 4 / 1 / 1 | 1.438 / 6.428 | 2418 / 23.08 W / 1041.5 MiB | `0 / 0` | **FAIL** |
| **B: `surface-off`**（`26b08b63` 正式 OFF） | 2380 / 45.595 | 157.86 | **52.199** | 19.158 | 18.742 / **25.061 / 25.061** / 26.789 / 101.937 | 230 (119) | 6 / 1 / 1 | 1.481 / 5.594 | 2339 / 7.98 W / 974.2 MiB | `0 / -15` | **FAIL** |
| **C: `surface-on`**（`26b08b63` 正式 ON） | 2387 / 45.717 | 158.45 | **52.213** | 19.152 | 18.786 / **25.258 / 25.258** / 26.938 / 118.351 | 225 (119) | 5 / 1 / 1 | 1.514 / 4.398 | 2338 / 27.91 W / 1018.4 MiB | `0 / -15` | **FAIL** |

- **三方差值（仅限受测条件归因，不宣称长期等价）**：
  - `B − A`（合并着色器 R01 OFF 对比独立历史 `8848c1f2`）：`-3.893 FPS`、`+1.330 ms` 均值、`+1.761 ms` P95、`+1.462 ms` P99、`+69` 帧 `>23.012 ms`。尽管代数完全等价，编译进合并着色器后的 `oa01_w=0` 分支仍明显慢于独立历史着色器 A（可能与共享分支外导数/混合指令或合并后 Metal 寄存器占用有关，因缺 GPU pass/ISA 计时仅列待证假设，**未在本轮优化**）。
  - `C − B`（同编译体 ON vs OFF）：`+0.014 FPS`、`-0.005 ms` 均值、`+0.197 ms` P95、`+0.149 ms` P99、`+16.414 ms` max。
  - `C − A`（OA01 ON 对比历史 `8848c1f2`）：`-3.879 FPS`、`+1.324 ms` 均值、`+1.958 ms` P95、`+1.611 ms` P99、`+64` 帧 `>23.012 ms`。
- **分段 P95 与折返尖峰（[turns.json](evidence/ocean-art-01-r01/turns.json)）**：
  - 第 1–4 段 NR P95（ms）：A `22.898 / 23.546 / 22.595 / 24.185`；B `25.509 / 25.914 / 22.776 / 24.638`；C `25.589 / 26.051 / 22.468 / 24.458`。三方第 2 段（中位 DC 252–254）均无 `>100 ms` 尖峰却持续超预算。
  - 第 5 腿（4→1 转向）`>100 ms` 尖峰在**三方全部复现**：A 帧 `633` = `103.933 ms`（起转 `+223 ms`，DC 2127）；B 帧 `590` = `101.937 ms`（`+225 ms`，DC 2119）；C 帧 `592` = `118.351 ms`（`+241 ms`，DC 2123）。
  - **两项清晰分离**：即使独立历史着色器 A 也在本路线微幅超线（P95 `+0.288 ms`）并复现转向尖峰；同时合并着色器 B/C 额外承担了 `+1.76–1.96 ms` P95 开销。A/B 同 FAIL 绝不构成 C 放行理由。

---

## 4. R1.3：返岸定向保护、生命周期与存档指纹

执行一次独立 `protect-on`（复用 `paired.gd` 原 `shoreLoop` 目标 `(4.5, 2.2)` 与 `≤0.65 m` 判据，未修改移动或碰撞；[protection.json](evidence/ocean-art-01-r01/protection.json)）：

- **`shoreLoop`（FAIL，原样保留）**：玩家完整完成干岸→海面→下潜→上浮→返岸（`finalMode=0 LAND`），最终停于 `(5.414, 0.39, 2.001)`，距目标平面距离 **`0.9356 m > 0.65 m`**，`downReached=false / backReached=false / shoreLoop=false / gameExit=1 / loggerExit=0`。与前序独立 QA 结果（`0.934 m`）高度一致，交由总控分诊。
- **`V06 / V08 / FFT` 保护（PASS_SCOPED）**：V06 3/3 周期跨水线（`subBlend=1.0 / subUnderwaterEnv=true → surfBlend=0.0 / surfRestoredEnv=true`）；V08 泊位登艇、`dryHullActive=true`、实驶 **`13.86 m`**、下水游回并同艇复登（`reboardedSameHull=true`、货仓守恒）；FFT 远镇 `(-18, 5.2, -92)` 暂停 `dispatchDelta=0`、返海 `(24, 0.55, 4)` 恢复 `dispatchDelta=62`。
- **19 项真实用户存档保护（PASS）**：运行前后 19 条真实与辅助路径（1 项在盘、18 项不存在）聚合 SHA-256 均为 `1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412`，100% 未变更；不公开存档正文与个人单文件哈希。
- **继承未重跑项**：浅礁 30 s（QA ON `59.967 / 21.134 ms`、OFF `59.315 / 21.635 ms`）与雨夜 V09 15 s（QA ON `49.130 / 22.261 ms`、OFF `49.197 / 22.111 ms`，相对告警 `+0.150 ms`）继承自 OA01 独立 QA（`11f9ac06`），本轮 `NOT_RUN`；E01 10 分钟配对 `NOT_RUN`。

---

## 5. 失败、非零退出、继承债务与复现命令

- **本轮全量记录（0 次补跑）**：[index.json](evidence/ocean-art-01-r01/index.json) 完整保留 9 组监督目录原件、三窗性能 FAIL、`protect-on` 的 `shoreLoop=false (gameExit=1)`、`flags-g34c-off` 的继承断言 `G34C_CANDIDATE_MISMATCH (gameExit=2)`，以及 4 组运行出现的 `loggerExit=-15`（`thermal_supervisor.py` 退出收尾 2 s 超时回收 5 s 睡眠记录器，窗内 host 采样前后完整覆盖，仍单列 `SUPERVISION_EXIT_STATUS=PARTIAL`）。
- **历史原件与边界继承**：原 OA01 独立 QA 的 `FAIL`、阈值漂移勘误、`loggerExit=-15` 记录及历史报告中 5 小时额度中断与接力执行边界完整保留未篡改。`RENDER-JITTER-01`、`ENG-12`、`SEA-01-LIFECYCLE-EQUIV`、`REEF-OPTICS`、`OUT-05`、`OP-*` 及 `G30-GTM-COMMERCIAL-CAT-LICENSE`（P0）均维持原状态未关闭。

```sh
python3 -B tools/godot/ocean_art_01_r01/verify_r0_equivalence.py /tmp/r01_r0_check.json
python3 -B tools/godot/ocean_art_01_r01/series_r01.py views:hist views:off views:on flags:s2b-off flags:g34c-off
python3 -B tools/godot/ocean_art_01_r01/series_r01.py surface:hist surface:off surface:on
python3 -B tools/godot/ocean_art_01_r01/series_r01.py protect:on
python3 -B tools/godot/ocean_art_01_r01/build_r01_evidence.py
```

---

## 6. 门禁汇总与停机声明

| 门禁 | 裁决 | 依据 |
|---|---|---|
| `ROLLBACK_EQUIVALENCE` | **PASS_SCOPED** | R0 18 项参数全部门控，12/12 边界反例 OFF/ON 误差 `0.0`，视觉与级联绑定通过；不宣称 GPU 逐位或编译性能等价 |
| `SURFACE_PERFORMANCE_GATE` | **FAIL** | A `23.300` / B `25.061` / C `25.258 ms` 全部 > `23.012 ms`，三方均复现第 5 腿 `>100 ms` 转向尖峰 |
| `V06_V08_PROTECTION` | **PASS_SCOPED** | V06 3/3、V08 同艇复登 `13.86 m`、FFT 远镇暂停 `0` / 恢复 `+62`、19 存档未变 |
| `SHORE_LOOP` | **FAIL** | 复现 `(4.5, 2.2) ≤ 0.65 m` 未达标（实测 `0.9356 m`、`LAND`、`gameExit=1`） |
| `RESOURCE_RESIDENCE_GATE` | **PARTIAL** | 继承 ENG-12 退出告警，未授权长时热测/常驻等价验证 |
| `WORKSPACE_GATE` | **PASS** | 唯一生产树 `HS09-TE-G20`，3 棵工作树零新增，两树干净 |
| `ENGINEERING_GATE` | **HOLD** | 正式海面性能 FAIL，维持 HOLD |
| `QA_STATUS`（R01） | **NOT_RUN** | 原 OA01 `QA_STATUS=FAIL` 保持不改 |
| `PRODUCT_GATE` / `PRODUCTION_GATE` / `LANCE_ART_SIGNOFF` | **HOLD / HOLD / NOT_RUN** | 未授权推进 |

**停机声明**：完成 R01 第一次许可过滤 GitHub 开发快照推送与匿名 HTTP 200 / SHA-256 核验后**立即停止**，等待研发总控实际 GitHub 外审。未启动 R01 独立 QA、公共性能治理、OA02、CAT-ART 或其他阶段。

---

## 7. 独立 L2 HOLD 定向 QA 复验结论（2026-12-17 · 零生产改码验证 `26b08b63`）

- **执行边界与零改动**：干净独立 Antigravity 会话（Gemini 4 Neon High，零原开发上下文，已披露同厂商模型边界，未调用 Astra High 或额外子 Agent）；`godot/` 全部 `472` 个 Blob 相对 `26b08b63` 零改动，既有 R01/OA01 证据与工具目录相对 `71edf1ca` 零改动；唯一生产树 `HS09-TE-G20`（`3` 棵工作树，根占用 `14 GiB`，可用 `36 GiB`）；`0` 次自动补跑（全部 4 组 QA 运行 `loggerExit=0`）。
- **QA-A（回退契约与保护）**：直接解析执行 `git show` 原始 GLSL 源码，22 组案例（12 开发输入 + 10 QA 边界输入）证 `26b08b63 OFF == 8848c1f2`、`26b08b63 ON == 11f9ac06`（误差 `0.0`），全片元其余分支无越权差异；注明 `26b08b63` 在 `oa01_w=0` 仍保留合并编译体及 L391–397/L448 无条件导数与粗糙度计算（数学等价 ≠ GPU 性能等价）。7 张三联图结构恢复核验通过（无试用猫）。干净 G34-C OFF 短探针排除冲突 flag（`hasConflictingG34cFlags=false, loggerExit=0`），实测级联绑定正确，定位 `gameExit=2` 来自继承守卫 `g34c/independent_performance.gd:5` 仅认 `--g34c-case outer-off`（原样保留为 `G34C_OFF_PROBE_EXIT=PARTIAL`，0 重试）。
- **QA-B（已有正式性能 FAIL + 单进程 V01 A/B/A 归因）**：继承三方 45 s 正式窗全部 FAIL（`A 23.300 / B 25.061 / C 25.258 ms > 23.012 ms`）。新增一次单进程固定 V01 同机位 A/B/A 12.2 s 稳态诊断（100% `nominal + AC_FULL`、289 块、4045 节点、独立 3.0 s 预热、`gameExit=0 / loggerExit=0`）：**A1 历史 `56.441 FPS / 17.718 ms / P95 18.618 ms` → B R01 OFF `50.695 FPS / 19.726 ms / P95 20.946 ms` → A2 历史回切 `56.407 FPS / 17.728 ms / P95 18.585 ms`**（首尾漂移 `-0.034 FPS / -0.033 ms P95`），证实合并着色器 OFF 相对独立历史着色器的 **`+2.0 ms` 均值 / `+2.3 ms` P95** 开销可复现且可逆（GPU 分通道仍 `UNKNOWN`，不解除正式 FAIL 与 HOLD）。
- **QA-C（返岸 ON/OFF 分诊与存档）**：ON（`0.9362 m`）与 OFF（`0.9359 m`）完全同型复现 `downReached=false / backReached=false / finalMode=LAND / gameExit=1 / loggerExit=0`，射线与滑移碰撞实证两项均为既有诊断路线与世界实体不匹配——5 s 入水点水深仅 `~0.92 m`（`CoastalTerrainCollider` 位于 `-0.915/-0.911 m`，高于 `-1.35 m` 目标），且 `(4.5, 2.2)` 位于 `SeaArtA02` 实体礁岩 `A02RockCollider_berm_anchor_n1` 内部（`y=1.956 m`）。非 OA01/R01 回归，`SHORE_LOOP` 维持 **`FAIL`**。19 条真实存档路径前后聚合 SHA-256 均为 `1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412`（100% 未变）。
- **独立 QA 最终门禁与停机**：`ROLLBACK_EQUIVALENCE=PASS_SCOPED` · `SURFACE_PERFORMANCE_GATE=FAIL` · `SHORE_LOOP=FAIL` · `V06_V08_PROTECTION=PASS_SCOPED` · `RESOURCE_RESIDENCE_GATE=PARTIAL` · `WORKSPACE_GATE=PASS` · **`QA_LEVEL=L2` · `QA_STATUS=FAIL`**（原 OA01 FAIL 保留）· **`ENGINEERING_GATE=HOLD` · `PRODUCT_GATE=HOLD` · `PRODUCTION_GATE=HOLD` · `LANCE_ART_SIGNOFF=NOT_RUN`**。详见 [独立报告](evidence/ocean-art-01-r01-qa/report.md) · [门禁](evidence/ocean-art-01-r01-qa/gates.json) · [GLSL 核查](evidence/ocean-art-01-r01-qa/glsl-equivalence.json) · [A/B/A 归因](evidence/ocean-art-01-r01-qa/aba-attribution.json) · [返岸分诊](evidence/ocean-art-01-r01-qa/shore-triage.json) · [索引](evidence/ocean-art-01-r01-qa/index.json)。发布第二次许可过滤快照后立即停止，等待研发总控实际外审与 Lance 审批。
