# TE-OCEAN-ART-01-R02 · 海洋着色器执行效率定向攻坚（L2 开发第一阶段）

日期：2026-12-17 · 分支：`te-g31/home-life` · 唯一正式生产工作树：`HS09-TE-G20`  
主开发模型：Antigravity Gemini 4 Neon High（未调用 Astra High 或额外高推理子 Agent）

---

## 0. 门禁裁决与固定锚点

| 门禁 / 锚点 | 状态 / 值 |
|---|---|
| **本轮锁定受测生产源码 SHA** | `1f0ebac9226e87ed2738f9582195a9c8bff5e37c` |
| 前序 R01 锁定生产源码 SHA | `26b08b63a9db1f0c3e27241d77d334912c94aa9d` |
| 前序本地独立 QA HEAD | `2f08d0c6a45f97add122410841cf549e20be742f` |
| 前序公开父快照 SHA | `27aaccfdc82ae13ac45baffdbac698270d8caa24` |
| 原 OA01 受测生产源码 SHA | `11f9ac060c4beb33ad23804d4b56cabf2d2fdda9` |
| OA01 前历史生产基准 | 本地 `8848c1f22a7bd1fa1d2f4b584a629fd587a4a5cf` / 公开 `0296d6c20f1ddc6149a0e090f701776409ab3262` |
| **VARIANT_SPECIALIZATION_GATE** | **`PASS_SCOPED`**（单源 `#include` 编译期专门化，OFF=历史等价路径，ON 减重 `-26.7%`） |
| **ROLLBACK_EQUIVALENCE** | **`PASS_SCOPED`**（22/22 端点误差 `0.0`，OFF 归一化源码与 `8848c1f2` 100% 一致） |
| **R1_SHORT_ATTRIBUTION_GATE** | **`PASS`**（`O-H: -0.203/-0.471 ms`；`N vs avg(C1,C2): -0.716 mean / -0.843(fl)/-0.841(nr) ms P95`） |
| **R2_VISUAL_AND_PROTECTION_GATE** | **`PASS_SCOPED`**（7 机位对照 + 2 短片零退化，V06/V08/FFT/LA01-03/F5-F9/19 真实档全通） |
| **R3_FIXED_FIXTURE_SHORE_LOOP_GATE** | **`PASS_SCOPED`**（私用 `(3.0, 9.5)` 预检夹具 ON `0.5487 m` / OFF `0.5486 m` 均 `LAND`，未改碰撞/未放宽容差） |
| **R3_G34C_OFF_PROBE_GATE** | **`PASS`**（`--no-g34c-dive-journal --g34c-case outer-off`，`gameExit=0, loggerExit=0`） |
| **LEGACY_SHORE_LOOP_GATE** | **`FAIL`**（历史 `(4.5, 2.2)` 诊断夹具失败记录原样保留） |
| **SURFACE_PERFORMANCE_GATE** | **`FAIL`**（45 s 正式海面 ON `P95 24.455 ms` / OFF `P95 23.375 ms` 均超过 `23.012 ms` 绝对门槛，且保留第 5 航腿 `>100 ms` 公共尖峰） |
| **REEF_PERFORMANCE_GATE** | **`PASS`**（30 s 正式浅礁 ON `59.837 FPS / P95 19.913 ms`，OFF `59.999 FPS / P95 19.864 ms`） |
| **V09_RISK_SCREEN_15S** | **`PASS_DIAGNOSTIC_ONLY`**（`51.873 FPS / P95 20.677 ms`，不替代 E01 10 min 长时门禁） |
| **RESOURCE_RESIDENCE_GATE** | **`PARTIAL`** |
| **WORKSPACE_GATE** | **`PASS`**（无新 worktree、生产库 0 remote、19/19 真实存档未变） |
| **R02 QA_STATUS** | **`NOT_RUN`**（原 OA01 `QA_STATUS=FAIL` 保留；R01 回退子项 `APPROVED_SCOPED` 区分记录） |
| **ENGINEERING_GATE** | **`HOLD`**（绝对海面性能门禁未通过；是否保留局部候选供后续公共瓶颈治理复用待研发总控裁决） |
| **PRODUCT_GATE / PRODUCTION_GATE** | **`HOLD`**（保留 `G30-GTM-COMMERCIAL-CAT-LICENSE` P0 等全部既有发行阻断） |
| **LANCE_ART_SIGNOFF** | **`NOT_RUN`** |

---

## 1. R0：单源编译期专门化实现与绑定证据

相对 R01 锁定生产源码 `26b08b63`，本轮在 `godot/` 下仅变更 **4 个文件**（`main.gd` 及全部冻结系统零改动）：
1. `godot/shaders/coastal_ocean_common.gdshaderinc`（`67,149 B`，共享唯一源）：完整保留 `vertex()`（SHA-256 `18e1d5b3a12e9631b8aa0ceae9d1ed1825964447bbf8e5b77f0c39f832551c22`，与 `8848c1f2` / `26b08b63` 逐字节一致），通过 `#ifdef OCEAN_OA01_VARIANT` 在编译期将 OFF 与 ON 彻底拆分为两条独立片元路径。
2. `godot/shaders/coastal_ocean.gdshader`（`327 B` 包装文件，未定义 `OCEAN_OA01_VARIANT`）：预处理后 `35,072 B`，片元归一化代码与历史 `8848c1f2` 100% 一致，零 `oa01_*` 符号参与计算；仅保留未引用兼容声明 `uniform float oa01_optics_weight = 0.0;` 以兼容既有审计脚本参数检查。
3. `godot/shaders/coastal_ocean_oa01.gdshader`（`388 B` 包装文件，`#define OCEAN_OA01_VARIANT`）：预处理后 `40,988 B`（较 R01 合并版 `55,933 B` 精简 `-26.7%`），编译期剔除死函数 `eval_sky_radiance` / `eval_s2b_sky_reflection`、45 行 S2-B 水下分支与旧版混色死分支；水面分支跳过被完全覆写的旧版 Beer-Lambert/Fresnel/水下计算；在 `dist >= 78 m`（`detail == 0`）跳过无贡献的 `riffle`/`lace`/近岸泡沫计算；按晴/雨夜跳过未用的另一半天空评估；提取共享 GGX 半程向量；在 `full_submerged` 像素跳过水上着色。
4. `godot/scripts/world_loader.gd`（`+3/-2` 行，L784–792）：按既有 `ocean_s2b_enabled and ocean_art_01_enabled` 开关在加载期一次性选择 `coastal_ocean_oa01.gdshader` 或 `coastal_ocean.gdshader`，零逐帧切换/重编译、零额外渲染通道或常驻节点。

静态核查（`tools/godot/ocean_art_01_r02/verify_r02_variants.py` → `variant-bindings.json`）：
- 全代码库核查所有海洋开关调用点：`oa01_optics_weight` 仅二进制 `0/1`（单调用点 `world_loader.gd:792`）；`a01_art_weight` 具非二值状态（`1.0/0.30/0.0`），保持运行时 uniform 未误专门化；`s2b_optics_weight` / `g24_surf_enabled` / `s2b_fft_*` 保持原运行时语义。
- 22 组端点数学验证：`r02OffMaxAbsErrVs8848c1f2 = 0.0`，`r02OnMaxAbsErrVs26b08b63On = 0.0`。

---

## 2. R1：V01 固定机位五短窗归因（严格满足提前停止门槛）

在同硬件、M4 Metal 1080p Medium FSR2 `0.77`、VSync cap60、全程 `nominal + AC_FULL`、`gameExit=0, loggerExit=0` 下拆分为两个同进程配对完成 5×12.2 s 短窗（每次切换隔离 3.0 s 预热，完整数据见 `short-attribution.json`）：

| 进程 | 窗口 | 实际 Shader | Frames | FPS | Mean (ms) | P50 (ms) | P95 floor / nr (ms) | P99 (ms) | Max (ms) |
|---|---|---|---:|---:|---:|---:|---:|---:|---:|
| P1 (`r1-ho`) | **H**（历史 `8848c1f2`） | 运行时历史对照 | 684 | 55.953 | 17.872 | 17.760 | 19.307 / 19.307 | 20.172 | 23.074 |
| P1 (`r1-ho`) | **O**（R02 OFF） | `coastal_ocean.gdshader` | 691 | 56.596 | 17.669 | 17.582 | 18.836 / 18.836 | 20.499 | 21.153 |
| P2 (`r1-cnc`) | **C1**（R01 `26b08b63` ON） | 运行时 R01 对照 | 623 | 50.319 | 19.873 | 19.768 | 21.015 / 21.015 | 22.195 | 27.483 |
| P2 (`r1-cnc`) | **N**（R02 ON） | `coastal_ocean_oa01.gdshader` | 639 | 52.097 | 19.195 | 19.170 | 20.316 / 20.316 | 20.902 | 21.367 |
| P2 (`r1-cnc`) | **C2**（R01 `26b08b63` ON） | 运行时 R01 对照 | 620 | 50.127 | 19.949 | 19.813 | 21.302 / 21.299 | 23.107 | 30.994 |

- **H / O 验收 PASS**：`O − H = -0.203 ms` 均值 / `-0.471 ms` P95（`+0.643 FPS`），显著优于 `<= +0.5 ms` 门槛，证实 OFF 恢复真实轻量历史编译路径。
- **C1 / N / C2 验收 PASS**：`C1↔C2` 漂移仅 `0.076 ms` 均值 / `0.287 (fl) / 0.284 (nr) ms` P95（`<= 0.5 ms` 有效）；`N vs avg(C1, C2) = -0.716 ms` 均值 / **`-0.843 (fl) / -0.841 (nr) ms` P95（`+1.874 FPS`）**，达到 `<= -0.8 ms` 门槛且均值同向改善。
- **诚实披露**：海钟/FFT 相位与生态游动未逐帧冻结；Godot 4.7.2 Metal 分通道 GPU 计时 `UNKNOWN`；SMC 整机功耗非游戏独占功耗；短窗仅用于归因与资源决策，不豁免正式门槛。

---

## 3. R2：真实视觉对照与核心保护

- **固定机位视觉对照**（`views-off` 与 `views-on`，均 `gameExit=0, loggerExit=0, allPhotosSaved=true`，见 `visual-and-protection.json` 与 `media/`）：覆盖 V01 晴海、V02 浅水、V05 水下仰视（日/夜）、V07 岸岩浪花、V09 窗景（日/夜）全部 7 机位配对（`O vs H` 与 `N vs C`）及 2 段 720p 代表短片（`v01_day_r02_on.mp4`、`v05_day_r02_on.mp4`）。公开媒体经人工目视复查**零试用猫出镜**。因实机海钟/FFT 与云鱼未冻结（静帧间隔 `0.10–0.14 s`，含短片机位间隔 `~8.3 s`），**不宣称实机像素恒等**；画面无波面、反射、折射、TIR 或浪花退化。
- **核心保护**：
  - **V06 跨水线 3/3**：`subBlend=1.0 / subUnderwaterEnv=true → surfBlend=0.0 / surfRestoredEnv=true` 全通。
  - **V08 泊船生命周期**：`canBoardInitial=true`、`sailDistanceM=13.86 m`、`dryHullActive=true`、`reboardedSameHull=true` 全通。
  - **FFT 暂停/恢复**：远镇暂停 `awayDispatchDelta=0`，返海恢复 `backDispatchDelta=+63`，规格 `128×128 / 2 cascades / 30 Hz` 未变。
  - **LA01/02/03 & 猫/剧本**：`lifeArt02Enabled=true`、`lifeArt03Enabled=true`、`catG30Active=true`、`catClips=51` 全保持。
  - **隔离非空存档 F5/F9 + 浅礁原生采集 + 手电 + 泊船守恒**：于 `reef-on` 窗后实测 `16/16` 全通（`nativeIsolatedF5F9=true`、`nativeAbalone=true`、`nativeConch=true`、`observedButterfly=true`、`torch=true`、`boatPreserved=true`）。诚实记录 `protect-on` 进程因在岸边误调依赖浅礁采集的 `_controls_and_save()` 导致 `gameExit=1`（其海洋保护与返岸项全部为 `true`，`loggerExit=0`），已按 `paired.gd` 原逻辑归位至 `reef-on` 窗后完整复证。
  - **19/19 真实存档零改动**：前后总指纹逐字节一致（`1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412`，1 存在 / 18 不存在，不公开单档哈希与存档正文）。

---

## 4. R3：仅修正私有诊断夹具（零生产碰撞/地形改动）

- **历史 `SHORE_LOOP=FAIL` 原样保留**：既有 `(4.5, 2.2)` 夹具错配原因保持不变。
- **R02 私有返岸夹具**（`tools/godot/ocean_art_01_r02/r2_r3_protect.gd`，未修改任何生产碰撞/地形，严格保留 `-1.35 m` 下潜目标、`0.65 m` 返岸半径、`14.0 s` 超时、零途中传送）：
  - 路线在执行前经射线+玩家胶囊预检锁定于无岩开阔沙滩 `(3.0, 9.5)`：`bedStartY=+0.195 m`（高出 `waterlineY=0.034 m` 净空 `+0.161 m`），`verticalRayCollider=CoastalTerrainCollider`，`capsuleOverlapCount=0`，`x=31 m` 海床 `-3.137 m`（低于 `-1.35 m` 目标 `1.787 m`）。
  - **ON 实测 PASS**：下潜至 `y=-1.635 m <= -1.35 m`，原生返岸至 `[3.548, 0.093, 9.528]`（`finalDistXZ=0.5487 m <= 0.65 m`，`LAND`）。
  - **OFF 实测 PASS**（`gameExit=0, loggerExit=0`）：下潜至 `y=-1.627 m <= -1.35 m`，原生返岸至 `[3.548, 0.093, 9.528]`（`finalDistXZ=0.5486 m <= 0.65 m`，`LAND`）。
- **干净 G34-C OFF 短探针 PASS**（`r3_g34c_off.gd`）：仅传 `--no-g34c-dive-journal --g34c-case outer-off`（零冲突 flag），实测 `gameExit=0, loggerExit=0, manifestErrors=[]`，绑定 `res://shaders/coastal_ocean.gdshader`，`g34cEnabled=false`、`oceanS2bEnabled=true`、`oceanArt01Enabled=false`、`lifeArt02/03=false`、`s2bWeight=1.0`、`oaWeight=0.0`。

---

## 5. R4：正式性能验收与门禁结论

四段独立进程正式窗 + 一段可选 V09 15 s 风险筛查全部在 M4 Metal `1920×1080` Medium FSR2 `0.77`（内部分辨率 `1478×832`）、VSync cap60、**100% `nominal + AC_FULL`、`gameExit=0, loggerExit=0`** 下完成（完整数据见 `performance.json` 与 `turns.json`）：

| 窗口 | 时长 | 实际 Shader | Frames | FPS | Mean | P50 | P95 (fl / nr) | P99 (fl / nr) | Max | >23.012 / >33.333 / >50 / >100 ms | 绝对门禁 (FPS>=45 & P95<=23.012) |
|---|---:|---|---:|---:|---:|---:|---:|---:|---:|---|---|
| **Surface ON** | 45.65 s | `coastal_ocean_oa01.gdshader` | 2,422 | 53.058 | 18.847 | 18.406 | **24.455 / 24.455** | 28.709 / 28.709 | 139.758 | 206 / 12 / 3 / 1 | **FAIL**（超 `+1.443 ms`） |
| **Surface OFF** | 45.62 s | `coastal_ocean.gdshader` | 2,534 | 55.550 | 18.002 | 17.399 | **23.375 / 23.375** | 26.055 / 26.055 | 129.105 | 159 / 9 / 5 / 2 | **FAIL**（超 `+0.363 ms`） |
| **Reef ON** | 30.80 s | `coastal_ocean_oa01.gdshader` | 1,843 | 59.837 | 16.712 | 16.681 | **19.913 / 19.913** | 21.530 / 21.530 | 55.439 | 6 / 2 / 1 / 0 | **PASS** |
| **Reef OFF** | 30.78 s | `coastal_ocean.gdshader` | 1,847 | 59.999 | 16.667 | 16.613 | **19.864 / 19.864** | 21.378 / 21.378 | 29.085 | 2 / 0 / 0 / 0 | **PASS** |
| V09 ON (15 s 筛查) | 15.56 s | `coastal_ocean_oa01.gdshader` | 807 | 51.873 | 19.278 | 19.142 | 20.677 / 20.677 | 21.410 / 21.410 | 25.490 | 1 / 0 / 0 / 0 | 仅诊断筛查，不替代 E01 10 min |

**核心对照与诚实裁决**：
1. **R02 OFF 完整追回历史性能**：正式 45 s 海面较 R01 合并 OFF（`52.199 FPS / P95 25.061 ms`）改善 **`+3.351 FPS / -1.686 ms P95`**，与 R01 实测历史基准 `8848c1f2`（`56.092 FPS / P95 23.300 ms`）差值仅 `+0.075 ms P95`。
2. **R02 ON 取得可复现执行收益**：正式 45 s 海面较 R01 ON（`52.213 FPS / P95 25.258 ms`）改善 **`+0.845 FPS / -0.803 ms P95`**（`mean -1.04 ms`），且在浅礁 30 s 与 V09 15 s 均保持余裕。
3. **公共瓶颈独立决定 HOLD**：即便在 R02 OFF（历史等价轻量路径）下，正式 45 s 海面 `P95 23.375 ms` 仍高于 `23.012 ms` 且复现第 5 航腿转向 `>100 ms` 公共长帧（ON `139.758 ms`，OFF `129.105 / 121.848 ms`）。按工程令硬门槛，**不得以相对改善或短窗替代绝对门禁**，故 `SURFACE_PERFORMANCE_GATE=FAIL`、`ENGINEERING_GATE=HOLD`，保留 `RENDER-JITTER-01` P0 及全部历史债。

---

## 6. 额度执行、负样本披露与待审事项

- **执行纪律**：1 次候选实现、1 轮 5 短窗、4 段正式窗 + 1 段可选 V09 15 s 筛查、1 对返岸、1 次 G34-C OFF；**0 次性能重跑**；使用 **1/1 次**技术无效重试（`views-off.LV5NacHn`，因 `_mode` 与父类成员重名致加载前 GDScript 解析报错，已保留原件于 `raw/r2_views_off_aborted_supervisor.json.gz` 并在 `index.json` 诚实登记）。
- **全部历史债务保留**：`OP-11/14/16/17/25`、`OUT-05`、`REEF-OPTICS`、`RENDER-JITTER-01` P0、`ENG-12`、`PERF-THERMAL-01`、`SEA-01-LIFECYCLE-EQUIV`、`G30-GTM-COMMERCIAL-CAT-LICENSE` P0 及原 OA01 `QA_STATUS=FAIL` 均原样保留。
- **下一步**：立即停机，等待研发总控实际 GitHub 外审与 Lance 审批裁决（是否保留 `1f0ebac9` 编译期专门化成果并进入独立 QA 或公共海面瓶颈治理）。禁止自行启动独立 QA、R03、PERF 公共治理、OA02 或 CAT-ART。
