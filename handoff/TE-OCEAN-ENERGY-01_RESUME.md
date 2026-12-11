# TE-OCEAN-ENERGY-01 · S1 — 海洋参考恢复、成熟方案选型与持续能效基线交接

**`STAGE: TE-OCEAN-ENERGY-01 · S1（仅 S1，S2 未启动）` · `DEV_GATE: PASS（仅代表 S1 诊断、复现与选型研究完成；不等于海洋已修复，不等于 G30 性能/交互/音频正式签收）` · `QA_LEVEL: L1（研究与诊断，零生产渲染/物理改码，未启动独立 QA）` · `QA_STATUS: NOT_APPLICABLE_S1_DIAGNOSTIC` · `ENGINEERING_GATE: READY_FOR_SELECTION_REVIEW` · `PRODUCT_GATE: HOLD` · `PRODUCTION_GATE: HOLD` · `WORKSPACE_GATE: PASS` · 等待负责人 Lance 选型拍板与 ChatGPT 研发总控外审（严禁自动启动 S2、G31、A04、资产采购或切换默认世界）**

---

## 一页选型决策简报（Executive Summary）

1. **G30 猫咪收口与冻结**：负责人实机确认 `5fbcb2204d1b656b9f604ee0b40ddc0662ffbc3c` 在移动、转向、避障及暗处表现整体明显改善，已将 G30 猫咪标记为 **`OWNER_PLAYTEST_ACCEPTED_FROZEN`**（不再继续打磨猫咪；不等于全量交互/音频/性能正式 PASS；`LICENSE_STATUS = AUTHORIZED_TRIAL` 与 P0 发行阻断门禁 `G30-GTM-COMMERCIAL-CAT-LICENSE` 完整保留）。
2. **S1-A 生产版持续能效基线（苹果 M4 Air 16 GB，AC 电源，无风扇，零生产源码改动）**：
   - **雨夜小屋（壁炉 + 自购阴影灯 + 活跃猫）连续 10 分钟**：第 1–2 分钟均值 **`54.06 FPS`**（`P95 20.11 ms`）→ 第 5 分钟 macOS 热压力由 **`nominal` 升至 `fair`** 并持续至第 10 分钟 → 第 9–10 分钟均值 **`51.40 FPS`**（`P95 21.77 ms`，**衰减 `-5.0%`**）。持续**整机墙插输入功率**稳定在 **`17.14–17.19 W`**（待机约 `6.4–8.6 W`，净增 `+8.5~10.8 W`，显式标明为系统总功耗而非游戏独占功耗）；静态 10 分钟零资源泄漏（`objectCount 9,079→9,080`、`resourceCount 2,126→2,126`、`VRAM 2,354→2,362 MiB`），存在 3 次未归因约 1 s 单帧尖峰（`0.047%`）。
   - **60 / 45 / 30 FPS 上限策略实测（同画质、同机位、60 Hz VSync=1）**：`60Hz VSync` 为 `55.22 FPS / std 0.97 ms`；**`45 FPS` 上限在 60 Hz VSync 下严重抖动并量化跌至 `30.86 FPS`（`std 33.76 ms`、`max 1045.5 ms`）——不可行**；**`30 FPS` 上限节奏极稳（`30.00 FPS / P50 33.33 ms / std 0.42 ms`、`CPU 49.1%→36.2%`）**，可作为后续**可选**低功耗模式（与 `>=45 FPS` 性能门禁严格分开）。
   - **A/B/A 瓶颈归因 Top 3（零画质下降即可释放巨大能效红利！）**：
     1. **#1 动态阴影灯爆炸（占全帧 80.0% Draw Calls 与 80.4% 三角面！）**：雨夜室内竟有 **11 盏投影灯**同时激活（含夜间弱 `WorldSun` 4 级 CSM、**200+ m 外小镇的 `tide_station_ceiling`**、及 5 盏 `OmniLight3D` 6 面阴影 = 36+ 阴影面/帧）。诊断关阴影使帧率 **`56.22 → 73.48 FPS（+17.26 FPS, P95 -4.94 ms）`**、Draw Calls **`1,408 → 289（-1,119）`**、三角面 **`3.12 M → 611k（-2.51 M）`**！在 S2 做**距离与室内可见性阴影剔除**可在**不降任何室内观感画质**前提下砍掉大部分无用 GPU 发热。
     2. **#2 夜间 SDFGI 开销**：诊断关 SDFGI 提升 **`+10.08 FPS / P95 -3.67 ms`**（保留画质前提下可评估级联/更新频率优化，绝不关闭降质）。
     3. **#3 室内不可见室外网格持续渲染**：室内隐藏海洋（`+4.62 FPS, -118 dc`）、室外雨/玻璃（`+3.78 FPS`）、远端小镇建筑（`+2.48 FPS, -130 dc`）、浅礁/海生物流式（`+2.38 FPS`）。
3. **S1-B 历史参考 `bluetime@72c124f`（6.5–7/10）vs 现行 Godot 海洋（4/10）根因差距**：
   - 已从本地归档实跑 `bluetime@72c124f` WebGL（[04_ref_bluetime_72c124f_web.jpg](screenshots/te-ocean-energy-01/04_ref_bluetime_72c124f_web.jpg)）并逐文件审计：`coastal_ocean.gdshader` 源自 A7 简化 5 波解析面（`unshaded`、无天空全景反射、无 `hint_depth_texture/hint_screen_texture` 真实水深折射、无 3D 浪体自阴影、无镜头水线弯月面、平面刷白沫），因而失去 `bluetime` 的水体通透感、立体波光与层次；而 `bluetime` 原版泡沫本身已获评“仍假”，须替换为物理驱动泡沫。
4. **S1-C 开源候选 `GodotOceanWaves@a171446f` M4/Metal 实测（零报错渲染实证）**：
   - 在临时目录实测发现 2 处 Godot 4.3→4.7.2 Metal RD API 兼容改动（4 个 compute shader `PushConstants` 16 字节对齐补齐 + `wave_generator.gd` 拆出独立 `spectrum_modulate_set` 描述符集），补丁后 **`ERROR_LINES = 0`、`gpuTextureReuseVerified = true`**（纯 GPU `Texture2DArrayRD` 零 CPU 读回），成功渲染真实 3D 立体涌浪（[05_demo_godot_ocean_waves_256_m4.jpg](screenshots/te-ocean-energy-01/05_demo_godot_ocean_waves_256_m4.jpg)）。
   - **档位结论**：`1024×1024 / 3 级联 / 50 Hz` 独立 Demo 已推高至 `P95 22.59 ms / VRAM 795.1 MiB`（过重）；**`256×256 / 3 级联 / 30 Hz` 为最佳甜点**（**`59.92 FPS / P50 16.68 ms / P95 17.53 ms / 0 帧 >50 ms / VRAM 525.0 MiB`，较 1024 省 `270 MiB`**）；`128×128 / 2 级联 / 30 Hz` 为轻量备用（`61.01 FPS / P95 17.70 ms / VRAM 518.1 MiB`）。
   - **明确缺口**：`GodotOceanWaves` 仅为**不透明远海表面**（缺深度透底/折射/水柱光学/焦散/水下 Snell 窗/岸线碎浪/CPU 波高查询），且其音频与 `sea_spray.png` 无明确许可、**不得导入**；Water Wizard（\$5.99）与 Tidewater（\$2.99）本轮均**不采购、不集成**（后者记 `NOT_RUN`）。
5. **S2 推荐方案与风险定级（待负责人二选一拍板）**：
   - **推荐方案 A（主推，冲击 8/10 目标）**：**单一权威融合海洋** = `GodotOceanWaves` MIT GPU FFT（`256×256` 2–3 级联 @ `30 Hz`，零 CPU 读回）提供 3D 波体/法线/Jacobian 物理演进泡沫 + **`bluetime@72c124f` 光学栈**（摄影全景天空反射、`hint_depth_texture`/`hint_screen_texture` 真实水深与海床折射、Beer-Lambert 水柱吸收、48 帧阴影调制焦散、镜头水线弯月面、Snell 窗 + TIR）+ **共享低频解析涌浪基座契约**（CPU 船浮力/玩家水线与 GPU 低频主波 1:1 同步，叠加零均值 GPU FFT 细节）+ **S2 零降质阴影/室内遮挡能效优化**。
   - **备选方案 B（低风险保底）**：不接 GPU FFT，先恢复完整 `bluetime@72c124f` 光学栈 + 升级多向解析 Gerstner/TMA 波形 + 蜂窝/时间演进近岸泡沫 + S2 零降质阴影/室内遮挡优化（开发复杂度与 GPU 计算开销更低，但远海立体浪感上限略低于方案 A）。
   - **S2 风险级别**：涉及公共波高、船浮力、水线及海洋渲染契约，按 PF2.0 定级为 **`QA_LEVEL = L3`**（由独立 L3 QA 覆盖受影响路线、正式 3×30 s 性能、跨进程恢复与离返资源生命周期，不能由开发自行降级）。

---

## 0. 接管核验与生产源码零改动确认

| 核验项 | 实测值 |
|---|---|
| 正式工作树 | `/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20` |
| 共享 Git 对象库 | `/Users/lancelee/Desktop/编程/海边小屋/HS09-T01.6/.git`（`WORKTREES = 3`，零新增 worktree） |
| 当前分支 | `te-ocean-energy/s1-baseline`（自 G30 最终本地 HEAD `51c6e06300a9a843c622ea107f3a9539c5898751` 干净建枝，零 reset） |
| 锁定生产源码 SHA | **`5fbcb2204d1b656b9f604ee0b40ddc0662ffbc3c`**（`git diff 5fbcb2204d1b656b9f604ee0b40ddc0662ffbc3c -- godot/` = **`0` 行**，`SRC_DIFF_LINES == 0`） |
| 上一已核实公开快照 | `cfcc6f053e4560fd80849d33723bd16b329e24dd`（`te-g30/cat-companion`） |
| G30 冻结与黄金参考治理检查点 | `c806c750b06b05dbd0d281406aaa7bfe7bcb12ee`（`AGENTS.md` + `docs/engine/TE-OCEAN-ENERGY-01.md` + G30 冻结登记） |
| S1-A 能效基线与归因检查点 | `8a5a7c07e74640b517d68cf4320dc4b57268c675`（`tools/godot/ocean_energy_s1/` + S1-A 原始 JSON 与 3 张实机图） |

---

## 1. S1-A：现行完整生产版持续运行、发热与瓶颈归因基线

### 1.1 固定测试条件与测量局限（诚实披露）
- **硬件/系统**：Apple MacBook Air M4 16 GB（无风扇），macOS `27.2.1 (26B131)`，AC 35W USB-C 供电（电池 100%），`lowpowermode = 0`，单渲染进程，独立 `/tmp` 临时存档，无额外后台渲染/录屏进程干扰。
- **游戏配置**：Godot `4.7.2.stable` Forward+ Metal 4.0，`1920×1080`，`Medium` + `FSR2 0.77`（内部约 `1478×831`），`VSync = 1`，完整开启 `--g12-space --g20-coast --g22-boating --g23-town --g23-r01 --g24-coast-life --g25-sea-life --g26-reef-habitat --g27-dive-experience --g28-wreck-interior --sea-art-a01 --sea-art-a02 --sea-art-a03 --g29-bicycle-transit --g30-cat-companion`（锁定源码 `5fbcb220`，零修改）。
- **明确测量局限**：
  - `RenderingServer.viewport_get_measured_render_time_gpu()` 在 Godot 4.7.2 Metal 下恒返 `0.00 ms`（标 **`GPU_TIME = NOT_AVAILABLE`**；结合 `cpuRenderMs P50 = 1.51–1.56 ms` vs `frameMs P50 = 18.21–18.72 ms` 可确认约 90% 为 GPU 瓶颈）。
  - 非 root 权限下 `ioreg AppleSmartBattery SystemPowerIn / SystemLoad` 读数为**整机系统总功率**（含屏幕、CPU、GPU、内存与系统后台，**不得**当作游戏独占功耗）；SoC 绝对温度、环境室温与屏幕亮度标 **`NOT_AVAILABLE`**（未强求 `sudo`）。
  - `RenderingServer` 的 `RENDER_VIDEO_MEM_USED`（`~2.35 GiB`）准确有效；`texMemMiB` 在 Godot 4.7.2 Metal 上出现无符号下溢异常值（`17592186042497.9`），报告中明确忽略不采信。

### 1.2 雨夜小屋连续 10 分钟基线 + 晴天海岸 / 浅礁 30 s 基线

| 场景 | 时长 | Avg FPS | P50 (ms) | P95 (ms) | P99 (ms) | Max (ms) | `>50ms` 帧 | Draw Calls | Triangles | VRAM (MiB) | 热状态 / 整机墙插功率 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| **雨夜小屋 Min 1–2（早段）** | 120 s | **54.06** | 18.17–18.21 | 20.11–20.14 | 21.18 | 1039.61 | 3（Min 1） | 1,407 | 3.11 M | 2,354.4 | `nominal` / `10.31→17.14 W` |
| **雨夜小屋 Min 9–10（尾段）** | 120 s | **51.40** (`-5.0%`) | 18.72 | 21.64–21.77 | 23.77 | 1028.45 | 3（Min 10） | 1,407 | 3.11 M | 2,362.5 | **`fair`（Min 5 起）** / `17.14–17.19 W` |
| **晴天海岸（30 s 原生路线）** | 30 s | **59.94** | 16.63 | 18.66 | 21.60 | 25.09 | 0 | 981 | 1.04 M | 2,313.3 | `15.62 W` / CPU `47.3%` |
| **浅礁潜游（30 s 原生路线）** | 30 s | **58.10** | 17.01 | 18.90 | 20.27 | 83.99 | 1 | 488 | 1.44 M | 2,325.1 | `15.88 W` / CPU `43.1%` |

- **资源驻留稳定性**：雨夜静态 10 分钟内 `nodeCount = 3,583→3,583`、`objectCount = 9,079→9,080`、`resourceCount = 2,126→2,126`、`staticMem = 286.2→286.6 MiB`、`VRAM = 2,354.4→2,362.5 MiB`，无持续泄漏；共出现 3 次孤立 ~1 s 单帧尖峰（总 `>50ms` 15 / ~31,800 帧 = `0.047%`，未归因 OS/Metal 顿挫，保留追踪）。
- **原始数据**：[s1a_rain_night_10min.json](evidence/te-ocean-energy-01/s1a_rain_night_10min.json) · [s1a_rain_night_10min_host.json](evidence/te-ocean-energy-01/s1a_rain_night_10min_host.json) · [s1a_sunny_and_reef.json](evidence/te-ocean-energy-01/s1a_sunny_and_reef.json) · [s1a_sunny_and_reef_host.json](evidence/te-ocean-energy-01/s1a_sunny_and_reef_host.json)

### 1.3 同画质同机位 60 / 45 / 30 FPS 上限策略对照（雨夜小屋，60 Hz VSync=1）

| 策略 | 实测 Avg FPS | P50 (ms) | P95 (ms) | Std (ms) | Max (ms) | `>50ms` | Godot %CPU | 结论 |
|---|---:|---:|---:|---:|---:|---:|---:|---|
| **`cap_60_vsync`（默认）** | **55.22** | 17.96 | 19.53 | **0.97** | 43.57 | 0 | 49.1% | 现行默认基线（满足 `>=45 FPS / P95<=23.012 ms` 门禁，但无风扇持续运行升至 `fair`） |
| **`cap_45`（60 Hz VSync）** | **30.86** | 33.01 | 36.61 | **33.76** | **1045.48** | 4 | — | **不可行！**在 60 Hz 固定刷新率屏幕 + VSync 下严重拍频并量化跌至 30 FPS |
| **`cap_30`（低功耗候选）** | **30.00** | 33.33 | 34.03 | **0.42** | 35.56 | 0 | **36.2%**（`-26%`） | **节奏极稳，可作为产品“可选安静/省电模式”**；与 `>=45 FPS` 性能门禁严格分离，绝不拿 30 FPS 宣称达标 |

### 1.4 雨夜小屋 A/B/A 有界瓶颈归因（诊断开关，零修改生产代码）

| A/B/A 诊断切片（仅测归因，正式版必须保留内容与画质） | Avg FPS | ΔFPS vs Base | P95 (ms) | ΔP95 (ms) | Draw Calls | Triangles | 诊断意义 |
|---|---:|---:|---:|---:|---:|---:|---|
| `attrib_baseline_A`（完整生产版） | 56.22 | — | 19.45 | — | 1,408 | 3.12 M | 基准 |
| **`attrib_disable_shadows_diag`（#1 瓶颈）** | **73.48** | **`+17.26`** | **14.51** | **`-4.94`** | **289 (`-1,119`)** | **611k (`-2.51 M`)** | **80% Draw Calls 与 80.4% 三角面来自 11 盏动态投影灯**（含 200+ m 外 `tide_station_ceiling`、夜间弱 `WorldSun` 4 级联及 5 盏 Omni 6 面阴影） |
| **`attrib_disable_sdfgi_diag`（#2 瓶颈）** | **66.30** | **`+10.08`** | **15.78** | **`-3.67`** | 1,407 (`-1`) | 3.11 M | 夜间全尺寸 SDFGI 占第二大 GPU 成本 |
| **`attrib_hide_ocean_meshes`（#3a 室内不可见室外）** | **60.84** | **`+4.62`** | **17.12** | **`-2.33`** | 1,290 (`-118`) | 2.94 M | 57 个海面相关网格在室内背窗/遮挡时仍在重绘 |
| `attrib_hide_rain_and_glass`（#3b） | 60.00 | `+3.78` | 17.41 | `-2.04` | 1,348 (`-60`) | 3.09 M | 102 个雨丝与透明玻璃网格 |
| `attrib_hide_town_exterior`（#3c） | 58.70 | `+2.48` | 17.70 | `-1.75` | 1,278 (`-130`) | 2.94 M | 室内完全不可见的 200 m 外小镇建筑壳体 |
| `attrib_hide_reef_sealife_stream`（#3d） | 58.60 | `+2.38` | 17.65 | `-1.80` | 1,364 (`-44`) | 3.06 M | 室内不可见的水下生态残留网格 |
| `attrib_hide_cat_and_residents` | 58.44 | `+2.22` | 17.74 | `-1.71` | 1,401 (`-7`) | 3.05 M | 角色自身几何占比小（远小于阴影重绘开销） |
| `attrib_baseline_A_restored`（恢复复核） | 57.84 | `+1.62` | 17.99 | `-1.46` | 1,407 | 3.11 M | A/B/A 回环有效 |

- **原始数据**：[s1a_caps_and_attrib.json](evidence/te-ocean-energy-01/s1a_caps_and_attrib.json) · [s1a_caps_and_attrib_host.json](evidence/te-ocean-energy-01/s1a_caps_and_attrib_host.json)

---

## 2. S1-B：历史黄金参考 `bluetime@72c124f` 复现与逐项能力审计

已复用本地归档 `HS09-Tidehaven/baselines/reef-source.tar.gz` 与 `reef-preview.zip`（零整仓克隆，临时目录测试后即删），通过无头 Chrome Metal ANGLE 实跑 `bluetime@72c124f` 获取实机参照图，并逐行比对现行 Godot `coastal_ocean.gdshader` / `reef_optics.gdshaderinc` / `reef_water.gd` / `coastal_boat.gd`。完整能力映射表已同步登记至 [CAPABILITY_REGISTER.md](../docs/engine/CAPABILITY_REGISTER.md#te-ocean-energy-01--s1-bluetime72c124f-历史海洋能力逐项继承审计)：

| 历史能力 | `bluetime@72c124f` 实装源码/资产 | 现行 Godot 状态 | 分类 | 许可 | S2 建议处理 |
|---|---|---|---|---|---|
| 摄影全景天空与环境反射 | `surface-view.ts`（`daylight-sky.webp` 球面全景 + `atan` 接缝平滑） | `coastal_ocean.gdshader` 仅用 2 色解析梯度 `eval_sky_radiance()`，无云天反射 | **`MISSING`** | 项目内自持/待核原图来源；优先接 Godot `WorldEnvironment` 真实天空立方体贴图/云天采样 | S2 直接采样统一真实云天/环境反射，彻底告别塑料纯色反光 |
| 3D 立体波体与波谷自阴影 | `surface-view.ts`（`waveSlope * 1.46`、`1 - 0.18 * face`、2 步牛顿射线波面求交） | A7 简化 5 波（`0.105 m`，65–130 m 衰减至平），`unshaded`，远海呈扁平胶面 | **`REPLACED/DEGRADED`** | 原创着色算法 | S2 由方案 A（GPU FFT 3D 位移+GGX+SSS）或方案 B（多向 Gerstner/TMA）重建真实立体波面与波谷明暗 |
| 真实水深与海床屏幕折射 | `surface-view.ts`（水柱深度积分 + 海床透射折射） | 仅基于有限 `[-24..14, -24..26]` 高度图做 `blend_mix`（图外固定 `-5.0 m`），**无 `hint_depth_texture` / `hint_screen_texture` 折射** | **`MISSING`** | 原创算法 | S2 启用 `hint_depth_texture` + `hint_screen_texture` 实现全海域真实水深透底、水下物体扭曲折射与 Beer-Lambert 宝石色渐变 |
| 48 帧预烘焙 Snell 动态焦散 | `authoring/bake-wave-focus.py` → `wave-focus.webp`（7.1 s 循环，在直射漫反射上受阴影调制 + `1.58×` 沙石标定） | `reef_optics.gdshaderinc` 已导入图集与 7.1 s 循环（A01 加双频），但未按直射光阴影调制，缺沙石分项标定 | **`PARTIAL`** | 项目原创 CC0/自有管线 | S2 保留并校准直射光阴影调制与深度衰减曲线 |
| 镜头水线弯月面过渡 | `surface-view.ts` `lensWaterline(eye, ray, t)`（`±19 cm` 真实曲面镜头交线） | `reef_water.gd` 仅用 `smoothstep(0.04, 0.48)` 二值切换水上下环境 | **`MISSING`** | 原创算法 | S2 补齐屏幕/后处理或近裁剪面弯月水线交界，消除上下水生硬跳变 |
| 水下 Snell 窗与全反射透射 | `surface-view.ts` 仰视 Snell 窗折射真实天空 + 全反射暗青底色 | A03 已修 TIR 不透明度消除远景帆船穿帮，但缺真实天空折射与波法线扭曲 | **`PARTIAL`** | 原创算法 | S2 在水下底侧着色器接入统一波法线与真实天空 Snell 透射 |
| 立体浪尖泡沫与海岸涌浪 | `surface-foam.ts`（3D 抬升泡沫带 + 卷唇；但负责人评价原版白沫**仍假**） | `coastal_ocean.gdshader` 平面 2D 白沫（A03 仅在私湾做蜂窝纹理，仍缺物理立体波与漂移演进） | **`REPLACED/UNSATISFACTORY`** | 原创算法 | **不得照搬 bluetime 假白沫**；S2 改用 Jacobian 压缩演进泡沫 + 高频蕾丝噪点 + 真实深度岸线/礁石碰撞泡沫 |
| 海面/船只/水线波形共享 | `open-water.ts` 单一波形驱动水面与视角 | `coastal_ocean.gdshader` 与 `reef_water.gd` / `coastal_boat.gd` 各写一套 A7 5 波公式，无统一契约 | **`PARTIAL`** | 项目自有代码 | S2 建立唯一权威低频涌浪契约（CPU/GPU 1:1 共享），严禁两层不同步海面叠加 |

- **跨引擎差异声明**：`bluetime@72c124f` 为 Three.js WebGL 固定浅礁演示，与 Godot 4.7.2 Forward+ 完整大陆海岸的地形、相机曝光与时相不同，不做逐像素等同宣称，仅对比光学机制与视觉层级。

---

## 3. S1-C：`GodotOceanWaves@a171446f` 独立 M4/Metal 实测与合规审计

### 3.1 许可与资产清点（逐项隔离，绝不整仓当 MIT）
- **仓库固定提交**：`https://github.com/2Retr0/GodotOceanWaves/tree/a171446f8174348895aaafc426576c26261058b9`（tarball `29 MiB` / 解压 `62 MiB`，测试后 `/tmp/s1c_gow` 已完全清理）。
- **可合法复用（MIT / CC0，保留署名）**：
  - 核心脚本与计算着色器：`assets/render_context.gd`、`assets/water/{water.gd, wave_generator.gd, wave_cascade_parameters.gd}`、`assets/shaders/compute/*.glsl`、`assets/shaders/spatial/water.gdshader`、`clipmap_{high,low}.obj` —— **MIT License（Ethan Truong）**；Stockham OTFFT 算法源自 **Takuya Okahisa（MIT）**。
  - `assets/skybox.png` —— **CC0（Poly Haven）**（本项目已有自有云天，无需导入）。
- **禁止导入（无明确许可或不需要）**：
  - `assets/ocean_loop.wav`、`assets/wind_loop.wav`、`assets/water/sea_spray.png`（仓库未声明独立音频/贴图许可——**严禁导入**）。
  - `addons/imgui-godot/`（第三方 C#/ImGui 演示控件——生产版不需要、实测已剥离）。

### 3.2 Godot 4.7.2 Metal 兼容发现与 3 档 M4 实测（`ERROR_LINES = 0`）
- **重要实证发现**：未修改的原仓（面向 Godot 4.3）在 Godot 4.7.2 Metal RD 上存在两处严格校验不通过：
  1. `fft_compute.glsl`、`transpose.glsl`、`spectrum_modulate.glsl`、`spectrum_compute.glsl` 的 `PushConstants` 块分别为 `4/4/20/52` 字节，而 `create_push_constant()` 按 16 字节对齐送出 `16/16/32/64` 字节 → 需在 4 个 GLSL 块补齐 `uint _pad0..2`。
  2. `wave_generator.gd` 将 `spectrum_compute_shader`（`Writable: Y`）创建的 `spectrum_set` 直接复用于 `spectrum_modulate_shader`（SPIR-V 反射 `Writable: N`）→ 需拆出独立 1 行 `spectrum_modulate_set`。
- **补丁后 M4 Air Metal 4.0（`1920×1080`, `VSync = 1`, `DEMO_CAMERA`, 零报错）3 档实测**：

| 档位（独立 Demo，**不可代表完整游戏性能**） | Avg FPS | P50 (ms) | P95 (ms) | P99 (ms) | Max (ms) | `>50ms` | Draw Calls | Triangles | Peak VRAM | Godot CPU / RSS | GPU 零读回复用 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
| **Tier 1**：`1024×1024`, 3 级联, `50 Hz`, HIGH, Spray ON | 60.03 | 16.78 | **22.59** | 22.92 | 23.56 | 0 | 2 | 66.8k | **795.1 MiB** | `15.0%` / `387 MiB` | **`true`** |
| **Tier 2（推荐甜点）**：`256×256`, 3 级联, `30 Hz`, HIGH, Spray OFF | **59.92** | **16.68** | **17.53** | **18.32** | 42.69 | **0** | 2 | 66.8k | **525.0 MiB** (`-270`) | `17.3%` / `418 MiB` | **`true`** |
| **Tier 3（轻量备用）**：`128×128`, 2 级联, `30 Hz`, LOW, Spray OFF | 61.01 | 16.67 | 17.70 | 18.29 | 59.36 | 1 | 2 | 67.0k | **518.1 MiB** | `18.2%` / `399 MiB` | **`true`** |

- **原始数据与实拍**：[s1c_gow_benchmark.json](evidence/te-ocean-energy-01/s1c_gow_benchmark.json) · [s1c_gow_benchmark_host.json](evidence/te-ocean-energy-01/s1c_gow_benchmark_host.json) · [05_demo_godot_ocean_waves_256_m4.jpg](screenshots/te-ocean-energy-01/05_demo_godot_ocean_waves_256_m4.jpg)（`waterRegionMeanLuma = 0.3975`, `waterRegionLumaStd = 0.1145`，实拍确认 3D 立体涌浪渲染正常；同时诚实指出默认 `foam_amount=8.0` 前景白沫偏团块，接入生产须叠高频蕾丝细节噪点）。

---

## 4. 六场景横向对比与视觉证据索引

| 评价场景 | 现行生产版（4/10） | `bluetime@72c124f`（6.5–7/10） | `GodotOceanWaves@a171446f`（独立 Demo） | Water Wizard / Tidewater |
|---|---|---|---|---|
| **1. 小屋窗前远海（晴/雨夜）** | 扁平 2 色梯度、无云天反射、远海塑料平片（[01 实拍](screenshots/te-ocean-energy-01/01_prod_cottage_window_sea_day.jpg)） | 有全景天空反射与立体波光；无小屋实景（`MISSING`） | 3D 立体波体、GGX 闪光与地平线层次出色（[05 实拍](screenshots/te-ocean-energy-01/05_demo_godot_ocean_waves_256_m4.jpg)） | `NOT_PURCHASED` / `NOT_RUN` |
| **2. 近岸斜坡 / 礁石** | 平面刷白沫、浅水边界生硬（[02 实拍](screenshots/te-ocean-energy-01/02_prod_coast_surf_day.jpg)） | 3D 卷唇泡沫带但白沫本身偏假 | `MISSING`（纯远海，无地形/礁石交互） | `NOT_PURCHASED` / `NOT_RUN` |
| **3. 海面低视角及上下水线** | 二值跳变（`smoothstep(0.04, 0.48)`），无弯月面 | `lensWaterline` `±19 cm` 真实水线曲面过渡 | `MISSING`（无水下/水线过渡） | `NOT_PURCHASED` / `NOT_RUN` |
| **4. 船上与船舷尾流** | G22/A03 有小艇水线与干舱挖空，波形浅平 | `MISSING` | `MISSING`（无 CPU 波高查询） | `NOT_PURCHASED` / `NOT_RUN` |
| **5. 浅礁 1–5 m** | 有 A01–A02 生态与双频焦散，缺真实水深折射与阴影焦散调制（[03 实拍](screenshots/te-ocean-energy-01/03_prod_shallow_reef_underwater.jpg)） | 清晰阴影调制 48 帧焦散与清澈水柱层次（[04 实拍](screenshots/te-ocean-energy-01/04_ref_bluetime_72c124f_web.jpg)） | `MISSING` | `NOT_PURCHASED` / `NOT_RUN` |
| **6. 深水 26 m 沉船** | A01 L2 已隔离保护 26 m 深水雾与手电层次 | `MISSING`（独立浅礁演示） | `MISSING` | `NOT_PURCHASED` / `NOT_RUN` |

- **相机类型严格标注（5 张公开许可安全 JPEG，零受限猫/道具入镜）**：
  - `player.camera`（真实生产版现行 4/10 基线）：`01_prod_cottage_window_sea_day.jpg`、`02_prod_coast_surf_day.jpg`、`03_prod_shallow_reef_underwater.jpg`
  - `HISTORICAL_WEB_REFERENCE`（冻结 `bluetime@72c124f` 真实 WebGL 运行）：`04_ref_bluetime_72c124f_web.jpg`
  - `DEMO_CAMERA`（独立 `GodotOceanWaves@a171446f` `256×256` 3c 30Hz M4 Metal 运行）：`05_demo_godot_ocean_waves_256_m4.jpg`

---

## 5. S2 统一生产接入计划（仅计划，等待审批；严禁两层不同步海面叠加）

### 5.1 推荐方案 A（主推，追求 8/10）与备选方案 B（低风险保底）
- **方案 A（推荐）**：以**单一海洋表面着色器 + 单一权威波场接口**统一融合：
  1. **GPU FFT 浪体/法线/泡沫层（MIT `GodotOceanWaves` 精简核心）**：采用 `256×256`、2–3 级联（中远涌浪 + 近景细浪）、`30 Hz` 分帧更新（每帧 1 级联），含 S1-C 验证的 2 处 Godot 4.7.2 Metal RD 补丁；直接以 `Texture2DArrayRD` 供片元/顶点采样，**零每帧 GPU→CPU 全纹理读回**；按水深 `smoothstep(0.0, 4.0, depth)` 平滑衰减近岸垂直振幅防止干地穿插。
  2. **`bluetime@72c124f` 光学与水下纵深层**：接入真实天空/环境反射、`hint_depth_texture` + `hint_screen_texture` 全海域真实水深与海床折射、Beer-Lambert 祖母绿→宝石蓝吸收、48 帧焦散阴影调制、水下底侧 Snell 窗 + 波法线全反射、`±19 cm` 镜头弯月水线，并严格保留 A01 L2 确立的 `11→22 m` 深水沉船光学隔离与雨夜深海氛围。
  3. **物理演进 + 岸线礁石泡沫层**：以 FFT Jacobian 累积/指数衰减泡沫为主驱动，叠高频蕾丝泡沫纹理（根治 demo 团块感）+ 深度驱动的近岸波舌冲刷/回流丝网 + 礁岩与船舷接触泡沫环（零两层叠片）。
  4. **S2 零降质能效优化（同步解决 M4 Air 发热）**：
     - 实施**基于距离与室内外可见性的阴影灯调度**（室内关闭 200+ m 外小镇灯阴影与夜弱太阳多余远级联，严格保留壁炉、室内台灯/阅读灯/吊灯及玩家自购灯阴影与暖光观感），预期回收 S1-A 证实的大量冗余阴影 Draw Calls（`1,408` 基准中有 `1,119` 为阴影提交）。
     - 实施**室内遮挡门控**（室内闭窗/背窗不可见时暂停外海/远镇/水下生态提交，开窗望海即时恢复）。
     - 提供**可选 30 FPS 安静/省电模式**（明确标示为可选低功耗档，不替代 `>=45 FPS` 标准门禁）。
- **方案 B（备选，纯解析升级）**：若负责人倾向更低 S2 工程风险或更小 GPU 计算增量，可不引入 Compute FFT，改以多向 8–10 波解析 Gerstner/TMA 波形 + 完整 `bluetime@72c124f` 光学栈 + 蜂窝时间演进岸线泡沫 + 上述 S2 零降质能效优化。

### 5.2 权威波高 / 法线 / 泡沫 / 浮力契约（避免每帧 GPU→CPU 读回）
- **单一事实源接口** `OceanWaveContract`（由 `reef_water.gd` / `ocean_field.gd` 统一驱动时间 `t`、风向、天气海况权重与世界坐标 `(x, z)`）：
  - **低频权威主波基座（4–5 组解析涌浪）**：CPU（`coastal_boat.gd` 四角浮力/横纵摇、`player_controller.gd` 游动水线/呼吸判定、`coast_life.gd` 岸线音频）与 GPU 海洋顶点主位移运行**逐公式一致的同一组低频波**（误差 = `0.00 m`），彻底根治船体/干舱/水线与海面脱节。
  - **高频零均值 FFT 细节层（仅方案 A）**：GPU FFT 生成的 `displacement_map` 与 `normal_map` 聚焦中短波细节、波峰卷曲与 Jacobian 泡沫（在船体与浅滩近岸按 `dry_hull` / 水深做平滑权控），确保船舱干区不进水、无需任何每帧 GPU→CPU 纹理读回。
- **完整继承与回退契约**：S2 新增显式候选开关（如 `--ocean-s2`），默认 G18 与现行全栈开关均可一键干净回退；100% 保留连续海床、G22 小艇/泊位/32 货仓/返船、赶海与潜捕、交易、稳定 ID、存档、天气、雨夜温暖小屋、G25–G28 海洋生态与沉船、G29 自行车与冻结的 G30 猫咪。
- **S2 风险定级与验收门禁**：若批准方案 A 或方案 B 改动公共波形/水线/渲染契约，依 PF2.0 强制按 **`QA_LEVEL = L3`** 执行独立 QA（受影响海上/浅礁/沉船/驾船/雨夜小屋路线、三段正式 30 s 性能 + 雨夜 10 分钟持续热/能效复测、跨进程 `F5/F9` 恢复与离返资源生命周期）。

---

## 6. 可复现命令（零修改生产源码）

- **S1-A 雨夜 10 分钟持续能效基线**：
  `GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot` + `tools/godot/ocean_energy_s1/s1a_energy_baseline.gd`（`--s1a-mode=rain10m` / `caps_attrib` / `sunny_reef`）搭配 `tools/godot/ocean_energy_s1/host_telemetry.py <godot_pid> <out.json> <marker> 5.0`。
- **当前冻结生产版手动试玩入口（含 G30 猫咪，零海洋修改）**：
  `D=$(mktemp -d /tmp/g30.XXXXXX) && /Applications/Godot.app/Contents/MacOS/Godot --path "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/godot" --resolution 1920x1080 -- --world town --quality medium --upsampling fsr2-77 --g12-space --g20-coast --g22-boating --g23-town --g23-r01 --g24-coast-life --g25-sea-life --g26-reef-habitat --g27-dive-experience --g28-wreck-interior --sea-art-a01 --sea-art-a02 --sea-art-a03 --g29-bicycle-transit --g30-cat-companion --g10-qa-slot "$D/slot.json"`

---

## 7. 六项门禁、长期延期项与 `WORKSPACE_GATE`

- **六项门禁**：`DEV_GATE: PASS（仅 S1 诊断与选型）`｜`QA_LEVEL: L1`｜`QA_STATUS: NOT_APPLICABLE_S1_DIAGNOSTIC`｜`ENGINEERING_GATE: READY_FOR_SELECTION_REVIEW`｜`PRODUCT_GATE: HOLD`｜`PRODUCTION_GATE: HOLD`。
- **完整保留长期延期与历史未关闭项（本轮零删除、零自动启动）**：`G30-GTM-COMMERCIAL-CAT-LICENSE`（P0 商业许可阻断门禁）、`CAT-SLEEP-RESTORE-01`（P2）、`OUT-05` / `REEF-OPTICS`（含现行海洋 4/10 整体 P1 品质评估）、`G07-PERF-NIGHT`、`G21-RAIN-HEADROOM`、`ENG-12/13`、`RENDER-JITTER-01`（P0 `OPEN / INTERMITTENT`）、海洋未迁移物种（海豚/鲸鱼等）、泥蟹钻沙、章鱼完整回栖、完整 3D 水肺、原渔获日志、更多海域、海草/珊瑚/鱼群/岸岩/远岸/船舷/海岸音频精修、跨平台 Windows/原生分辨率、RC2 dirty 历史树与外置备份、陆地小镇生活/居民故事/手工/居所/家具/可选双人，以及 G31 / A04 后续批次。
- **`WORKSPACE_GATE: PASS`**：单一正式工作树 `HS09-TE-G20`（`WORKTREES = 3`，零新增仓库/工程副本）、根目录占用保持 `~13.19 GiB` WSL1.0 基线、`/tmp` 全部 S1 临时缓存与提取目录已清空、零遗留 Godot/Blender 后台进程、无受限试用猫资产进入公开快照。

---

## 8. 2026-12-10 负责人试玩补充与生态继承核查增量（仅需求与台账合并，未启动 S2）

已归档补充文件 [TE-OCEAN-ENERGY-01-S2-SUPPLEMENT.md](../docs/engine/TE-OCEAN-ENERGY-01-S2-SUPPLEMENT.md) 并增量合并至 `AGENTS.md`、`docs/PRODUCT_NORTH_STAR.md`、`docs/PRODUCT_ROADMAP.md`、`docs/engine/CAPABILITY_REGISTER.md`、`art/QUALITY_BACKLOG.md`、`handoff/REVIEW.md` 与 `handoff/review.json`（`godot/` 生产源码保持 `SRC_DIFF_LINES == 0`）：

1. **S2-A 能效优先（先于 S2-B 海洋替换）与测量口径修正**：
   - 新增水下静止发热子项 **`OCEAN-ENERGY-UW-IDLE`**（P1）：S2-A 须补测**浅礁水下静止 10 分钟**与**海面漂浮**观察并分项审计水下仍活跃的陆地/远镇灯与阴影、海面/水下双侧渲染、生态/MultiMesh、焦散、透明材质、GI、流式与不可见节点更新，**不将雨夜阴影归因自动套用于水下**，严禁冻结海洋或关全阴影/GI/降分辨率冒充通过。
   - **S1 数据口径严格更正**：A/B/A 报告的 `80%` 为关闭全部阴影时的 Draw Calls 诊断差值，**不是可无损回收量**，且各单项消融收益**不可相加**；`SystemPowerIn` 为 macOS `AppleSmartBattery` OS API 读数，非外置功率计实测、非游戏独占瓦数；GPU 时间未得时**不宣称精确 GPU 占比**。
   - **诊断脚本修复**：已更新 [host_telemetry.py](../tools/godot/ocean_energy_s1/host_telemetry.py)（通过 `--self-test`）：修正 macOS 64 位无符号负数二补码解码、过滤 `>200 W` 异常值、显式拆分 `powerMode`（`AC_FULL / AC_CHARGING / BATTERY_DISCHARGE`）与 `batteryChargeApiW / batteryDischargeApiW`，供后续 S2-A 实测复用。
2. **S2-B 统一海洋验收增补**：
   - 负责人试玩具体缺陷全部归入 `OUT-05` / `REEF-OPTICS`（不因 A03 PARTIAL 关闭）：远海缺可见白浪、岸边白沫马赛克贴图感、礁石飞溅像加湿器雾团、海面膜感、仰视点阵/方格感（S2-B 须分项对照原生分辨率与 FSR2/法线/纹理频率/LOD/网格/时序）、水下陆地模型感。
   - 固化 9 处 S2-B 验收机位：**`SEA-V01` 海面平视、`V02` 浅水俯视、`V03` 水底平视、`V04` 水底俯视、`V05` 水底仰视、`V06` 连续上下水、`V07` 岸线及礁石动态、`V08` 船上与浮力、`V09` 小屋窗前**（晴/雨夜代表条件 + 动态短片或负责人现场试玩，静帧不冒充动态通过）。
   - S2-A 与 S2-B 分开增量源码检查点，最终受影响范围按 **L3** 独立 QA（实际独立 QA 才发二次快照）。
3. **负责人上传截图参考索引（待本地接收原图后补全元数据）**：
   - 负责人提交的 `bluetime` 3 张、`Godot` 4 张及新增岸线/海面 3 张反馈截图当前尚未以文件形式送达本地工作树，已预留索引条目；后续获得原图文件后由本地补登参考入口、机位、天气、深度、启动参数与源码 SHA，严禁凭静态截图推断动态物理或 GPU 根因。
4. **21 物种海洋生物本地源码实查闭环（已写入 `CAPABILITY_REGISTER.md`）**：
   - 逐项对照本地 `HS09-TE-G20/godot/` 与 `bluetime@72c124f`（`reef-source.tar.gz`）：确认 **`铜带蝶鱼`**（Dsanchez13，**CC BY 4.0 必须署名**）、**`皱纹盘鲍`**（ffish.asia，CC0）、**`宽吻海豚`**（Grab3D，CC0）、**`座头鲸`**（Grab3D，CC0）在本地 `godot/` 中均无生产模型、贴图与运行接入，原始资产均完整保存在本地归档 `reef-source.tar.gz`，归口 **`G34`**（海豚/鲸鱼优先，恢复前再次源码+实机双核查）。
   - 猫咪残余 P2（`CAT-GAIT-01` 轻微滑步、`CAT-TURN-01` 切换过猛/过快归 `CORE-01`，不重开 G30）与海龟跷跷板（`G25-SEA-LIFE-AV` P2）、海草似陆地草（`G26-REEF-HABITAT-AV` P2）均已登记至唯一 `QUALITY_BACKLOG.md`。
   - **路线图外文件缺口披露**：补充中提及的 `Tidehaven-PRODUCT-ROADMAP-2026-12-10.md` 未出现在本地工作区或 `交接/` 目录，若含未覆盖条目，待负责人提供后再增量补齐。**当前仍严格停止于 S1 选型，等待正式 S2 执行令。**

---

## 9. TE-OCEAN-ENERGY-01 · S2-A — 公共引擎持续能效优化开发交接（PF2.0 / 风险约束 L2）

**`STAGE: TE-OCEAN-ENERGY-01 · S2-A（仅 S2-A，S2-B / CORE-01 / G31 未启动）` · `DEV_GATE: PASS（有界生产优化与同条件复测完成；持续热压诚实 PARTIAL）` · `QA_LEVEL: L2（共享灯影与可见性调度；先交开发自测与一次公开开发快照，不自行开启独立 QA）` · `QA_STATUS: NOT_RUN / DEFERRED_TO_EXTERNAL_REVIEW` · `ENGINEERING_GATE: READY_FOR_REVIEW` · `PRODUCT_GATE: HOLD` · `PRODUCTION_GATE: HOLD` · `WORKSPACE_GATE: PASS` · 锁定生产源码 SHA：`ef70b8f960ea5615e7bbb8f8bc20ba4b13becaf2` · 分支：`te-ocean-energy/s2a-energy`**

### 9.1 一页 S2-A 结论（瓶颈、已采改动、未采方案与 S2-B 真实预算）

1. **水下与雨夜主瓶颈截然不同（独立实证，未将雨夜 11 灯归因套用于水下）**：
   - **水下静止（E02）**：实查白昼水下仅有 **1 盏投影灯**（`WorldSun`）；5 组单因素 A/B/A 归因证实首要几何浪费是 **1,834 个被水雾完全遮挡的陆上小屋、`OutdoorsA8` 与 25 栋远端盐风街网格 + `SpaceBudget` 阴影合批 + 4 级太阳 CSM** 仍在后台渲染（隐藏陆镇单因素即可将帧时由 `15.98 → 7.84 ms`、DC `436 → 140`、三角面 `1.45M → 746k`）。同时定位到 macOS Metal 非前台窗口在 `Engine.max_fps = 0` 时出现 VSync 失效飙帧（PRE M08 飙至 `69.40 FPS`，开发初测曾飙至 `125 FPS`），将省下的 GPU 余量全部烧成无效热量。
   - **雨夜小屋（E01）**：在 S1-A 11 盏投影灯基础上逐灯探针定位，除 6 盏 200+ m 外远镇店铺灯外，夜间极弱 `WorldSun`（`energy=0.095`）仍占 `-345 dc / -626k tris`，`HearthFireLight` 6 面 `SHADOW_CUBE` 占 `-207 dc / -745k tris`（切换 2 面 `SHADOW_DUAL_PARABOLOID` 保留完整 360° 投影即可立省 `-108 dc / -421k tris`）。
   - **未归因与无风扇物理天花板（诚实披露）**：在将 E02 水下压至 **`46 dc / 182k tris`**（`-90.0% / -88.8%`）后，1080p Medium FSR2 0.77 @ 60 FPS 仍消耗 **`~22.1–23.4 W`** `systemLoadApiW`（末段 `CPU 36.3%`）并在 M02–M10 出现 `fair`（退出即回 `nominal`）；E01 雨夜压至 **`943 dc / 1.98M tris`**（`-33.0% / -36.6%`）后，早段拉满 `59.92 FPS` 仍触及无风扇 M4 Air 被动散热天花板（`~20.5 W` 稳态于 `~48 FPS`）。这直接证明：**剩余持续发热已不再由 Draw Call/几何冗余主导，而是全屏像素着色 + SDFGI + FSR2 + 水下/雨窗透明叠加 + ~36–45% 主循环在 60 FPS 下的基线功耗**；`GPU_TIME` 与 SoC 绝对温度在 Godot 4.7.2 Metal 非 root 下仍为 `NOT_AVAILABLE`。
2. **实际采取的 4 项有界零降质生产改动（6 个文件 `+208/-6` 行，锁定源码 `ef70b8f9`）**：
   - **Commit `11ed5767`**：(a) `lighting_env.gd:update_energy_budget()` 滞回距离/深水固定灯与阴影调度（远镇灯 `>46 m` 藏/`<=38 m` 复、远镇影 `>26 m` 或 `water_blend>=0.85` 关/`<=20 m` 复；100% 保护小屋所有灯光与阴影）；(b) `world_loader.gd:update_energy_visibility()` + `coastal_town.gd:set_far_district_culled()` 小屋室内仅隐藏 `z<-60 m` 远镇区（窗海/岸线/小艇/自行车/海鸥 100% 保留），深水潜入（`water_blend>=0.85`, `cam.y<=wl-0.80`, `cam.x>=10`）隐藏不可见陆上小屋/OutdoorsA8/小镇（保留 `CoastalBoat` 完整可见）并跳过陆上风摆 CPU 循环；(c) `main.gd` 新增即时回退开关 `--no-s2a-energy-opt` 与可选低功耗档 `--low-power-30fps`。
   - **Commit `d57c446b`**：`space_render_budget.gd:set_area_culled()` 同步剔除被隐藏建筑的 `SpaceBudget` 阴影代理合批；`main.gd` 将默认 `Engine.max_fps` 锚定原生屏幕刷新率（60 Hz M4 Air 锁 `60`，`--uncapped-fps` 或 `--no-s2a-energy-opt` 可关闭）根治非前台 Metal VSync 飙帧。
   - **Commit `ef70b8f9`（最终锁定生产源码）**：`lighting_env.gd` 在夜间风暴（`26 m`）与深水（`28 m`）将 `WorldSun` 切换为单面 `SHADOW_ORTHOGONAL`（白昼陆上保持完整 4 级 `SHADOW_PARALLEL_4_SPLITS` `62 m`）；`world_loader.gd` 与 `luminaire_system.gd` 将壁炉与可摆放 `OmniLight3D` 切为 2 面 `SHADOW_DUAL_PARABOLOID`（保留完整 360° 投影，减半点光阴影提交）。
3. **明确未采用的方案及原因**：
   - 未关闭 SDFGI、未降低 FSR2/分辨率、未删除任何室内灯光或猫/家具阴影、未冻结可见生态/海浪、未强制 30 FPS 冒充默认达标（全部违反不降画质红线）；未修改任何海洋着色器/波高/船浮力/水线/猫咪/存档契约（严格留给 S2-B 与既有冻结基线）。
4. **对 S2-B 新海洋的真实可用余量（严禁将独立 Demo FPS 与消融收益相加）**：
   - S2-A 在浅礁水下（E02）与海面漂浮（E03）已净腾出 **~400–450 Draw Calls**、**~0.95M–1.45M 三角面**、**~200 MiB VRAM** 及 **`-3.28 W`** 末段系统负载余量（E02 P95 稳定在 `17.6–18.5 ms`，距 `23.012 ms` 门禁有约 **`4.5–5.4 ms`** 真实帧时余量；E03 P95 `17.37 ms`，余量 **`~5.6 ms`**）；同时须警惕无风扇 M4 Air 的 ~18–22 W 持续热包络——S2-B 接入 MIT FFT（`256×256` 2–3 级联 `30 Hz`）+ `bluetime` 屏幕折射/光学时，必须严控全屏片元指令数与水下/水面过绘，避免把已省出的几何余量全部被全屏片元吞噬。

### 9.2 优化前后同条件实测总表（M4 Air 16 GB，1080p Medium FSR2 0.77 + G12-space，VSync=1，锁定源码 `ef70b8f9`）

> 测量声明：`systemLoadApiW` / `systemPowerInApiW` 为 macOS `ioreg AppleSmartBattery` OS API 读数（非外置功率计、非游戏独占功耗；该机连接 ~18 W USB-C 适配器，系统负载 >17.2 W 时电池参与补差 `batteryDischargeApiW`）；`GPU_TIME`、SoC 温度、室温与屏幕亮度均为 **`NOT_AVAILABLE`**；所有采样均使用隔离 `/tmp` 槽位与真实 `player.camera`，明确区分热起点与电源模式，不同供电态标记 **`NOT_COMPARABLE`**。

| 场景与方法 | 版本 / 条件 | 时长 | 供电模式 / 热态轨迹 | Avg FPS（早→晚） | P50 / P95 / P99 / Max (ms) | `>50 / >100 / >=1s` | Draw Calls / Tris | VRAM (MiB) | CPU%（末段） | OS API `systemLoadApiW`（末段） | 原始证据 |
|---|---|---:|---|---|---|---|---|---|---|---|---|
| **E01 雨夜小屋**（壁炉+自购灯+活跃猫，真实相机静态观察） | **PRE**（S1 `5fbcb220`） | 10 min | `LEGACY_V1 (AC_FULL)` / `nominal→fair` (267.5s) | `54.06 → 51.40` (`-5.0%`) | M10: `18.72 / 21.77 / 23.77 / 1039.6` | `15 / — / 3` | `1,407 / 3.11 M` | `2,362.5` | `45.2%` (`43.2%`) | `27.84 W` (`29.14 W`) | [s1a_rain_night_10min.json](evidence/te-ocean-energy-01/s1a_rain_night_10min.json) |
| **E01 雨夜小屋** | **POST**（`ef70b8f9`） | 10 min | **`AC_CHARGING`**（**功率/热起步 `NOT_COMPARABLE`**）/ `nominal→fair` (60.6s) | **`59.02 → 47.94`**（全 10m `>=45`） | M01 `16.62/18.17`；M10 `20.76/22.94/24.73/75.0` | **`1 / 0 / 0`** | **`943 (-33.0%) / 1.98 M (-36.6%)`** | **`2,150.3` (`-212`)** | `44.0%` (`49.8%`) | `22.34 W` (`20.76 W`，`NOT_COMPARABLE`) | [e01_post.json](evidence/te-ocean-energy-01/s2a/e01_rain_night_10m_post.json) · [host](evidence/te-ocean-energy-01/s2a/e01_rain_night_10m_post_host.json) |
| **E02 晴天浅礁水下静止**（真实玩家相机+可见鱼群珊瑚） | **PRE**（`5fbcb220`） | 10 min | `AC_FULL` / `nominal→fair` (297.9s) | `59.84 → 59.62`（M08 飙 `69.40`） | `16.65 / 17.29–22.71 / 28.89 / 1015.4` | `19 / 4 / 1` | `493`（峰 `1,769`）/ `1.63 M` | `2,325.4` | `42.2%` (`42.7%`) | `26.66 W` (**`25.84 W`**，电池补差 `9.03 W`) | [e02_pre.json](evidence/te-ocean-energy-01/s2a/e02_underwater_10m_pre.json) · [host](evidence/te-ocean-energy-01/s2a/e02_underwater_10m_pre_host.json) |
| **E02 晴天浅礁水下静止** | **POST**（`ef70b8f9`） | 10 min | `AC_FULL` (M1–M4) → `AC_CHARGING` flag (`chg=0.00W`, 补差 `5.32W`) / `nominal→fair` (111.1s)，退出回 `nominal` | **`59.98 → 59.96` (`0.0%` 衰减)** | **`16.68 / 17.58–18.54 / 19.52 / 90.1`** | **`4 / 0 / 0`** | **`46 (-90.0%) / 182k (-88.8%)`** | **`2,123.8` (`-202`)** | **`37.7%` (`36.3%`)** | `24.58 W` (**`22.56 W`, `-3.28 W / -12.7%`**) | [e02_post.json](evidence/te-ocean-energy-01/s2a/e02_underwater_10m_post.json) · [host](evidence/te-ocean-energy-01/s2a/e02_underwater_10m_post_host.json) |
| **E03 海面静止漂浮**（真实玩家相机） | **PRE**（`5fbcb220`） | 45 s | `AC_FULL` / `nominal` | `59.98` | `16.65 / 17.64 / 18.58 / 24.49` | `0 / 0 / 0` | `447 / 1.28 M` | `2,324.3` | `42.6%` | `25.69 W` | [e03_pre.json](evidence/te-ocean-energy-01/s2a/e03_float_and_uw_attrib_pre.json) · [host](evidence/te-ocean-energy-01/s2a/e03_float_and_uw_attrib_pre_host.json) |
| **E03 海面静止漂浮** | **POST**（`ef70b8f9`） | 45 s | `AC_FULL` / `nominal` | **`60.02`** | **`16.66 / 17.37 / 17.83 / 20.09`** | **`0 / 0 / 0`** | **`56 (-87.5%) / 320k (-74.9%)`** | **`2,123.8` (`-201`)** | **`41.7%`** | `25.91 W`（45 s 短窗噪声内） | [e03_post.json](evidence/te-ocean-energy-01/s2a/e03_float_and_uw_attrib_post.json) · [host](evidence/te-ocean-energy-01/s2a/e03_float_and_uw_attrib_post_host.json) |
| **E04 动态海陆/水线过渡 + 进镇/回屋 + 回退对照**（脚本定位+物理行走/入水） | **POST** vs **`--no-s2a-energy-opt` 回退**（`ef70b8f9`） | 30 s + 5 审计点 | `nominal` | **`59.60`**（回退 `59.46`） | `16.75 / 19.11 / 21.32 / 158.98`（入水 t=5.8s 同回退 `153.72`） | `1 / 1 / 0` | 末端 `16 / 144k`；雨夜 `5` 影灯（回退复原 `10`）；进镇 `966/966` 网格复原 | `2,118.5` | — | — | [e04_post.json](evidence/te-ocean-energy-01/s2a/e04_transitions_post.json) · [rollback](evidence/te-ocean-energy-01/s2a/e04_transitions_rollback.json) |

- **合规视觉对照证据（均为真实 `player.camera`，零试用猫入公开仓）**：
  - 水下固定机位前后对照：[e02_underwater_pre.jpg](screenshots/te-ocean-energy-01/s2a/e02_underwater_pre.jpg) vs [e02_underwater_post.jpg](screenshots/te-ocean-energy-01/s2a/e02_underwater_post.jpg)（鱼群、珊瑚、海草、海面底侧与 1-split 正交太阳阴影一致）。
  - 海面漂浮前后对照：[e03_surface_float_pre.jpg](screenshots/te-ocean-energy-01/s2a/e03_surface_float_pre.jpg) vs [e03_surface_float_post.jpg](screenshots/te-ocean-energy-01/s2a/e03_surface_float_post.jpg)。
  - 晴天小屋海窗景与回退对照：[e04_cottage_window_day_post.jpg](screenshots/te-ocean-energy-01/s2a/e04_cottage_window_day_post.jpg) vs [e04_cottage_window_day_rollback.jpg](screenshots/te-ocean-energy-01/s2a/e04_cottage_window_day_rollback.jpg)（海滩/岸岩/海面/帆船/远岬完整保留）。
  - 雨夜小屋 POST 实拍因含 G30 试用猫，严格保存在本地私有目录 `handoff/g30_trial_evidence/e01_rain_night_cottage_post.jpg`（已人工核对暖光、壁炉/餐椅/摇椅/篮筐阴影与雨窗无退化，绝不上传公开仓）。
- **S2-A0 止损实证**：`host_telemetry.py --self-test`（`SELF_TEST_PASS`）与受控 Godot 即时止损实测 [s2a0_abort_response_test.json](evidence/te-ocean-energy-01/s2a/s2a0_abort_response_test.json)（`pass: true`, `stoppedAfterSec: 0.0`）。
- **待负责人签收事项**：现行雨夜/水下/进出镇实机主观光影手感与发热体感（`MANUAL_PLAYTEST: NOT_RUN`），以及基于本报告决定是否放行 S2-B 或提前安排定向 L2 QA。

### 9.3 关键源码 Diff、可复现与一键回退命令、路线图合并与许可核查

- **S2-A 生产源码 Diff（`5caf5e06..ef70b8f9 -- godot/`，`6 files changed, 208 insertions(+), 6 deletions(-)`）**：
  - `godot/scripts/lighting_env.gd`（`+94/-4`）：距离/深水固定灯与阴影滞回调度 + 夜间/深水 `WorldSun` 单面正交影。
  - `godot/scripts/world_loader.gd`（`+60/-1`）：室内远镇剔除、深水陆上剔除、跳过不可见陆上风摆、`HearthFireLight` Dual Paraboloid 阴影。
  - `godot/scripts/coastal_town.gd`（`+29/-0`）：`set_far_district_culled(culled)`（仅隐藏 `z < -60 m` 远镇区）。
  - `godot/scripts/main.gd`（`+16/-1`）：原生屏幕刷新率上限、`--no-s2a-energy-opt`、`--uncapped-fps`、`--low-power-30fps`。
  - `godot/scripts/space_render_budget.gd`（`+8/-0`）：`set_area_culled(area_id, culled)` 避免隐藏区阴影代理继续提交。
  - `godot/scripts/luminaire_system.gd`（`+1/-0`）：可摆放 `OmniLight3D` 改用 `SHADOW_DUAL_PARABOLOID`。
- **测试工具与归档**：升级 `tools/godot/ocean_energy_s1/host_telemetry.py`（v1/v2 `normalize_sample` + 热止损策略）、新增 `tools/godot/ocean_energy_s1/s2a_energy_runner.gd`；完整归档 `docs/engine/TE-OCEAN-ENERGY-01-S2-A.md` 与 `docs/engine/Tidehaven-PRODUCT-ROADMAP-2026-12-10.md` 并增量合并长期 12 阶段路线与防遗漏机制至 `AGENTS.md`、`PRODUCT_NORTH_STAR.md`、`PRODUCT_ROADMAP.md`、`CAPABILITY_REGISTER.md`、`QUALITY_BACKLOG.md`。
- **一键试玩（含 S2-A 默认优化）**：
  `D=$(mktemp -d /tmp/s2a.XXXXXX) && /Applications/Godot.app/Contents/MacOS/Godot --path "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/godot" --resolution 1920x1080 -- --world town --quality medium --upsampling fsr2-77 --g12-space --g20-coast --g22-boating --g23-town --g23-r01 --g24-coast-life --g25-sea-life --g26-reef-habitat --g27-dive-experience --g28-wreck-interior --sea-art-a01 --sea-art-a02 --sea-art-a03 --g29-bicycle-transit --g30-cat-companion --g10-qa-slot "$D/slot.json"`
- **运行时一键回退（零改代码还原 S2-A 前调度行为）**：在上述命令追加 `--no-s2a-energy-opt`（可选安静省电模式追加 `--low-power-30fps`）；Git 级回退至 S1 锁定生产源码：`git checkout 5fbcb2204d1b656b9f604ee0b40ddc0662ffbc3c -- godot/`。
- **许可与隐私隔离核查**：本次公开开发快照零包含任何 `Cat_Simple` 试用模型/贴图/动画/视频、零包含含试用猫的雨夜截屏（已移至 `handoff/g30_trial_evidence/`）、零真实存档或凭据；`G30-GTM-COMMERCIAL-CAT-LICENSE`（P0）继续保留。

### 9.4 S2-A 六项门禁与 `WORKSPACE_GATE`

| 门禁 | S2-A 状态 |
|---|---|
| **`DEV_GATE`** | **`PASS`（S2-A 有界生产优化与真全栈定向补正完成；持续热压改善诚实记 `PARTIAL`）** |
| **`QA_LEVEL`** | **`L2`（共享灯影与可见性调度风险约束；本轮不自行开启独立 QA，由总控外审决定是否提前定向 QA；S2 整体海洋接入后按 `L3`）** |
| **`QA_STATUS`** | **`NOT_RUN / DEFERRED_TO_EXTERNAL_REVIEW`** |
| **`ENGINEERING_GATE`** | **`READY_FOR_REVIEW`** |
| **`PRODUCT_GATE`** | **`HOLD`（待负责人主观试玩签收与 S2-B 审批）** |
| **`PRODUCTION_GATE`** | **`HOLD`（不切换默认 G18、不启动 S2-B / CORE-01 / G31 / 商业发行）** |
| **`WORKSPACE_GATE`** | **`PASS`（唯一正式树 `HS09-TE-G20`、`WORKTREES=3`、零新副本、临时文件与进程已清空）** |

---

## 10. S2-A 研发总控初步外审 · 定向证据补正（零生产源码修改，锁定 `ef70b8f9`）

本节直接回应总控外审 5 项疑点，**未修改 `godot/` 任何生产源码**（`git diff ef70b8f960ea5615e7bbb8f8bc20ba4b13becaf2 -- godot/ == 0` 行），在 `tools/godot/ocean_energy_s1/s2a_energy_runner.gd` 增补 `_audit_runtime_manifest()`、生态/MultiMesh 分桶统计、`--s2a-force-cap` 控制帧率上限、真实地面夜间远镇灯影恢复与水线显隐过渡检查，并废止/替换上轮 `c9c35a7e` 中失准的 POST 持续数据。

### 10.1 疑点 1 根因核查：`nodeCount 3879→2051` 为测试命令漏参（零生产生态误剔除）

- **查明根因**：`godot/scripts/main.gd:170-191` 中 `--g20-coast` 至 `--g30-cat-companion` 逐级串联，且 FSR2 标志为 `--upsampling fsr2-77`。上轮 `c9c35a7e` 的 POST 启动命令误只传 `--g30-cat-companion --g12-space --quality medium --fsr2 0.77`，导致全部 `g20..g30` 标志求值为 `false`、`upsamplingEnabled = false`，实际静默启动了 **G18 默认世界原生 1080p**（从而 `nodeCount = 2,013–2,051`、无 G25/G26/A02 生态 MultiMesh、`playerPos.y = -3.60`、且 `z = -205` 处无 G23-R01 镇区地面致 E04 跌落水中 `Y = -10.98`）。上轮 9.1–9.2 中基于该失准 POST 跑出的 `-90% DC` / `-88.8% tris` / `46 DC` / `943 DC` 全部作废，以本节真全栈实测数据为唯一权威口径。
- **零生态误剔除实证（真全栈 `nodeCount = 3,879`，同机位 `playerPos = [24.38, -2.64, 4.16]`）**：
  - `ON_CAP60` vs `OFF_CAP60` vs `OFF_RAW` 全部保持 `nodeCount = 3,879`、`upsamplingEnabled = true (0.77)`、`g20..g30 = true`。
  - 水下可见 MultiMesh 分桶逐项一致：**`coast_stream: 50 (359 inst)`、`g25_sea_life: 1 (20 inst)`、`g26_reef_habitat: 5 (58 inst)`、`sea_art_a02: 12 (390 inst)`**——**68/68 水下生态 MultiMesh（827 实例）与 `CoastalBoat`（6 网格）100% 完整保留，零误剔除**；仅精确隐藏 13 个水下完全不可见的陆上/远镇 MultiMesh（`cottage_outdoors: 12 / 1,587 inst → 0`、`coastal_town: 1 / 599 inst → 0`）。
  - 同机位真全栈 ON vs OFF 视觉对照：[e02_underwater_audit_on_cap60.jpg](screenshots/te-ocean-energy-01/s2a/e02_underwater_audit_on_cap60.jpg) vs [e02_underwater_audit_off_cap60.jpg](screenshots/te-ocean-energy-01/s2a/e02_underwater_audit_off_cap60.jpg)（泥蟹、扇贝、海草、珊瑚、蓝吊、焦散与水下局部太阳影一致）。

### 10.2 疑点 2 补测：锁定源码 `ef70b8f9` 真全栈 ON vs OFF 控变量对照（20 s 精确剥离 `max_fps`）

全部三组使用**完全一致**的完整启动参数（`--world town --quality medium --upsampling fsr2-77 --g12-space --g20-coast --g22-boating --g23-town --g23-r01 --g24-coast-life --g25-sea-life --g26-reef-habitat --g27-dive-experience --g28-wreck-interior --sea-art-a01 --sea-art-a02 --sea-art-a03 --g29-bicycle-transit --g30-cat-companion`）、相同隔离存档 `/tmp/s2a_audit_slot.json` 与同机位，通过 `OFF_CAP60`（`--no-s2a-energy-opt --s2a-force-cap 60`）严格控制 `max_fps = 60` 变量：

| 场景（20 s，真全栈 `nodeCount = 3,879`，FSR2 0.77） | 条件 | `max_fps` | Avg FPS | P50 / P95 / Max (ms) | `cpuRender` (ms) | 投影灯 | Draw Calls | Triangles | 可见网格 / MultiMesh (实例) | VRAM (MiB) |
|---|---|---:|---:|---|---:|---:|---:|---:|---|---:|
| **E02 浅礁水下** | **`ON_CAP60`**（S2-A ON） | 60 | **60.04** | `16.68 / 17.73 / 18.33` | 0.791 | 1 | **383 (`-21.2%`)** | **1,103,131 (`-23.0%`)** | **709 / 68 (827)** | 2,321.4 |
| **E02 浅礁水下** | **`OFF_CAP60`**（S2-A OFF，锁同 60） | 60 | 59.94 | `16.64 / 17.84 / 20.52` | 0.866 | 1 | 486 | 1,433,353 | 1,748 / 81 (3,013) | 2,324.6 |
| **E02 浅礁水下** | **`OFF_RAW`**（S2-A OFF，原始无上限） | 0 | 59.40 | `16.73 / 18.06 / 25.30` | 0.932 | 1 | 486 | 1,434,476 | 1,745 / 81 (3,013) | 2,324.6 |
| **E01 雨夜小屋** | **`ON_CAP60`**（S2-A ON） | 60 | **59.84 (`+3.90`)** | **`16.70 / 17.82` / 25.54** | 1.513 | **5** | **1,087 (`-22.7%`)** | **2,151,999 (`-30.8%`)** | **641 / 39 (4,820)** | 2,349.9 |
| **E01 雨夜小屋** | **`OFF_CAP60`**（S2-A OFF，锁同 60） | 60 | 55.94 | `17.77 / 19.21 / 22.04` | 1.651 | 11 | 1,407 | 3,107,831 | 1,190 / 39 (4,820) | 2,366.1 |
| **E01 雨夜小屋** | **`OFF_RAW`**（S2-A OFF，原始无上限） | 0 | 50.70 | `19.50 / 22.26 / 24.82` | 1.763 | 11 | 1,407 | 3,107,831 | 1,190 / 39 (4,820) | 2,366.1 |
| **E03 海面漂浮** | **`ON_CAP60`** vs **`OFF_CAP60`** | 60 / 60 | 60.02 vs 59.82 | `17.76` vs `17.86` (P95) | 0.978 vs 0.901 | 1 / 1 | 413 vs 408 | 1.27M vs 1.27M | 1,740 vs 1,757 / 82 (3,041) | 2,321.4 vs 2,324.6 |

- **原始证据**：[s2a_audit_ab_on_cap60.json](evidence/te-ocean-energy-01/s2a/s2a_audit_ab_on_cap60.json) · [s2a_audit_ab_off_cap60.json](evidence/te-ocean-energy-01/s2a/s2a_audit_ab_off_cap60.json) · [s2a_audit_ab_off_raw.json](evidence/te-ocean-energy-01/s2a/s2a_audit_ab_off_raw.json)。

### 10.3 疑点 3 补测：真实地面夜间远镇灯影恢复与水线显隐过渡（均在 `ON_CAP60` 真全栈验证）

- **夜间真实地面远镇灯影恢复（全部 `weather == "night"`、`submerged == false`、`onFloor == true`）**：
  1. `cottage_interior_night` `[-6.2, 2.68, -1.3]`：`farCull=True`，`visL=11 / shdL=5`（`WorldSun`, `HearthFireLight`, `cottage_dining`, `cottage_porch`, `cottage_reading`），6 盏远镇阴影灯全部关闭。
  2. `saltwind_tide_hall_ground_night` `[-27.8, 8.34, -187.0]`（`submerged=False, onFloor=True`）：`farCull=False`，镇区网格恢复 **`130/130`**，`visL=6 / shdL=3`（`WorldSun`, `HearthFireLight`, **`tide_station_ceiling`** 灯光与阴影精确恢复）。
  3. `saltwind_north_grocery_ground_night` `[-26.6, 7.32, -213.8]`（`submerged=False, onFloor=True`）：`farCull=False`，镇区网格 **`130/130`**，`visL=8 / shdL=7`（`WorldSun`, `HearthFireLight`, **`@OmniLight3D@378/379/485/486/487` 全部 5 盏北坊杂货铺/咖啡馆吊灯阴影精确恢复**，远距小屋 `cottage_dining/porch/reading` 自动关闭）。*如实附注：`HearthFireLight` 独立于 `fixed_lights` 管理，故在远镇仍保持开启，属非阻断既有行为，未改生产码。*
  4. `return_cottage_interior_night` `[-6.2, 2.68, -1.3]`：`farCull=True`，精确恢复 5 盏小屋阴影灯，远镇灯影重新关闭。
- **水线显隐过渡（`ON_CAP60`）**：`deep_underwater [24.38, -2.64, 4.16]`（`energySubmergedCull=True`, `cottageGlbVisible=False`, `outdoorsA8Visible=False`, `boatVisible=True`, `a02Visible=True`）→ `surface_float [24.0, -0.4, 4.0]`（`energySubmergedCull=False`, `cottageGlbVisible=True`, `outdoorsA8Visible=True`, `boatVisible=True`, `a02Visible=True`）→ `shore_land [3.5, 0.1, 9.0]`（全部 `True`），切换完整无残留。*(说明：原 `e04_transitions_post/rollback.json` 为 G18 漏参产物，已由上述 `s2a_audit_ab_*.json` 取代。)*

### 10.4 真全栈 10 分钟持续补测与疑点 4 测量口径更正（替换作废 G18 POST 持续数据）

因上轮 POST 10 分钟 JSON 实跑 G18 原生而失效，已在锁定源码 `ef70b8f9` + **真全栈（`nodeCount = 3,879 / 3,583`, `upsampling = 0.77`）** + 精确 PID 绑定 `host_telemetry.py` 下补齐 E01 10 min、E02 10 min 与 E03 45 s POST：

| 真全栈持续场景（`ef70b8f9`） | 时长 | `nodeCount` | 供电模式 / 热态 | Avg FPS（早→晚） | P95 范围 / Max (ms) | `>50 / >100 / >=1s` | Draw Calls / Tris | VRAM (MiB) | 末段 CPU% / OS API `systemLoadApiW`（口径） | 原始证据 |
|---|---:|---:|---|---|---|---|---|---|---|---|
| **E01 雨夜 POST（真全栈）** | 10 min | **3,583**（= S1 PRE） | `AC_CHARGING`（含 `+2.6–5.7 W` 充电热）/ `nominal→fair` (M01) | `56.80 → 51.16`（M01 `59.68`，全 10m `>=49.72`） | M01–09 `17.67–22.68`；**M10 `24.13`** / `114.3` | `18 / 4 / 0`（PRE `>=1s`: `3`） | **`1,089 (-22.6%) / 2.26M (-27.2%)`** | **2,321.6 MiB**（M02–10 零增长） | `39.8%` / `22.34 W`（**`NOT_COMPARABLE`** vs S1 `AC_FULL`） | [e01_post.json](evidence/te-ocean-energy-01/s2a/e01_rain_night_10m_post.json) · [host](evidence/te-ocean-energy-01/s2a/e01_rain_night_10m_post_host.json) |
| **E02 水下 POST（真全栈）** | 10 min | **3,879**（= PRE） | `AC_CHARGING`（含 `+2.8–3.7 W` 充电热）/ `nominal→fair` (96.0s) | `59.20 → 51.62`（全 10m `>=48.76`） | M01–04/06–08 `18.16–22.54`；**M05 `23.36` / M09 `23.48` / M10 `24.66`** / `116.5` | `9 / 2 / 0`（PRE `19 / 4 / 1`） | **`360–407` / `1.09–1.12M`**（68/68 生态 MultiMesh） | **2,305.3 MiB**（M02–10 零增长） | `32.7%` / `22.45 W`（**仅观察值 / `NOT_COMPARABLE`** vs PRE `AC_FULL` `25.84 W`） | [e02_post.json](evidence/te-ocean-energy-01/s2a/e02_underwater_10m_post.json) · [host](evidence/te-ocean-energy-01/s2a/e02_underwater_10m_post_host.json) · [实拍](screenshots/te-ocean-energy-01/s2a/e02_underwater_post.jpg) |
| **E03 海面漂浮 POST（真全栈）** | 45 s | **3,879**（= PRE） | `AC_CHARGING` / `nominal` | **60.00** | `17.38` / `20.1` | `0 / 0 / 0` | `448 / 1.26M`（设计不剔除） | **2,321.2 MiB** | `41.9%` / `28.53 W`（观察值） | [e03_post.json](evidence/te-ocean-energy-01/s2a/e03_float_and_uw_attrib_post.json) · [host](evidence/te-ocean-energy-01/s2a/e03_float_and_uw_attrib_post_host.json) · [实拍](screenshots/te-ocean-energy-01/s2a/e03_surface_float_post.jpg) |

- **严格口径更正（回应疑点 4）**：
  1. **撤销“严格同条件节能 12.7%”表述**：PRE 为 `AC_FULL` 而 POST 处于 `AC_CHARGING`（叠加 `+2.6–5.7 W` 电池充电热），`systemLoadApiW`（`25.84 W → 22.45 W`）存在供电模式差异，**仅为观察值（`NOT_COMPARABLE`）**。
  2. **撤销“已证实剩余热负载源于全屏着色/GI/FSR2”断言**：在 Godot 4.7.2 Metal 缺少硬件 GPU 计时器（`GPU_TIME = NOT_AVAILABLE`）且未做全屏/GI/FSR2 持续功耗对照的情况下，**剩余持续热负载根因尚未充分证实（`REMAINING_HEAT_CAUSE_UNPROVEN`）**。
  3. **如实保留全部 P95 超线点**：本次真全栈 `AC_CHARGING` 持续测试中如实保留 E01 M10 `24.13 ms` 与 E02 M05/M09/M10 `23.36 / 23.48 / 24.66 ms`（并保留上轮作废 G18 样本曾出现 M07 `23.025 ms` 的审计记录）；VRAM 统一使用 **`MiB`**；所有含 G30 试用猫的雨夜截屏严格留存于本地私有目录 `handoff/g30_trial_evidence/`，零进入公开仓。
  4. **对 S2-B 余量的修正估计**：真全栈下 S2-A 在浅礁水下实际净回收约 **~103 Draw Calls（`-21.2%`）与 ~330k 三角面（`-23.0%`）**，在雨夜小屋净回收约 **~320 Draw Calls（`-22.7%`）、~956k 三角面（`-30.8%`）与 `+3.90 FPS`**；持续 10 min 在 `AC_CHARGING` 下仍出现 `fair` 与尾段 P95 轻微越过 `23.012 ms`，S2-B 接入新海洋须严格控制新增开销并在 `AC_FULL` 同供电条件下由独立 L3 QA 复验。

---

## 11. TE-OCEAN-ENERGY-01 · S2-B：新一代统一海洋生产开发交接（锁定源码 `02e0da4b`）

### 11.1 六项门禁、检查点与工作区状态

- **`DEV_GATE: PASS（S2-B B0–B4 实际可玩统一海洋、动态证据与全栈持续性能自测完成；不等于独立 L3 QA 或负责人主观 8/10 签收）`**
- **`QA_LEVEL: L3`**（涉及公共波面、时钟、船浮力、水线与海洋着色器契约；仅授权开发及开发自测）
- **`QA_STATUS: NOT_RUN / WAITING_INDEPENDENT_QA`**（等待总控外审后在独立窗口执行 L3 QA 与第二次公开快照）
- **`ENGINEERING_GATE: READY_FOR_REVIEW`**
- **`PRODUCT_GATE: HOLD`**（负责人实机试玩、主观 8/10 海洋评分、人工音画、Windows 与原生分辨率均保持 `NOT_RUN`）
- **`PRODUCTION_GATE: HOLD`**（严禁自行启动独立 QA、CORE-01、G31、G34、A04、资产采购或切换默认 G18 世界）
- **`WORKSPACE_GATE: PASS`**（唯一正式生产工作树 `HS09-TE-G20`，共享 `.git`：`HS09-T01.6/.git`，`WORKTREES = 3`，零新增 worktree，零整仓复制，零 reset）

| 检核项 | 实际值 |
|---|---|
| 接管基线（S2-A） | 本地 HEAD `644b1aa667a032da7749cbd5137d65166e4c0ff6` / 生产源码 `ef70b8f960ea5615e7bbb8f8bc20ba4b13becaf2` / 公开快照 `b48f9cb938b54ed2ec1b9548cd134cd23ea7e98d` |
| 本轮分支 | `te-ocean-energy/s2b-ocean` |
| 增量生产检查点谱系 | **B0** `3ce9fb8`（`AGENTS.md` Runtime Manifest 永久纪律 + `run_fullstack.sh` + `s2b_ocean_runner.gd`）→ **B1** `9361c3c`（独立可回退 `bluetime` 水体光学）→ **B2** `790e0f0`（`OceanWaveContract` + MIT FFT `128×128 / 2c / 30 Hz`）→ **B3** `02e0da4`（远海 Jacobian 白浪 + 斜坡蕾丝岸线 + 弹道礁石飞溅 + 实时波高水线） |
| **锁定最终生产源码 SHA** | **`02e0da4b5cb40fcce2578e5d9d9ab9497b30afaa`**（`git diff 02e0da4b -- godot/` = **`0` 行**） |
| 一键回退参数 | `--no-ocean-s2b`（已实证 `rollbackClean = true`，`ocean_s2b == null`，`s2b_optics_weight = 0.0`，`s2b_fft_weight = 0.0`，礁石飞溅回归 `A03_LEGACY_WISPS`） |
| 许可与资产合规 | `godot/assets/ocean/LICENSES.md` 完整保留 Ethan Truong (`GodotOceanWaves@a171446f8174348895aaafc426576c26261058b9`, MIT) 与 Takuya Okahisa (OTFFT, MIT) 声明；严格未导入 `ocean_loop.wav`/`wind_loop.wav`/`sea_spray.png`/`skybox.png`/`imgui-godot`；G30 试用猫资产仅留本地、零入公开发布 |

### 11.2 方案选型与核心工程实现（采用方案 A：`128×128 / 2 级联 / 30 Hz`）

1. **选型决策**：成功落地**方案 A（`bluetime@72c124f` 水体光学 + `GodotOceanWaves@a171446f` MIT GPU FFT 核心 + 共享低频解析基座契约）**。经 M4 Air 真全栈实测，`128×128 / 2 级联 / 30 Hz` 已呈现真实 3D 远海涌浪、波谷自阴影与波峰透光，且 VRAM 仅 `+1.5 MiB`、海面漂浮 `P95 = 18.59 ms`、10 min 持续运行全程无超线；依据执行令第 5.2 节（仅当画质显著收益且能效有余量才升 256×256 3c），将 `128×128 / 2 级联 / 30 Hz` 锁定为生产默认以保护无风扇 MacBook Air M4 持续热余量，同时保留 `--ocean-s2b-256` 可选试验开关。
2. **B0 唯一全栈启动器与 Runtime Manifest 硬校验**：新增 `tools/godot/ocean_energy_s1/run_fullstack.sh`（bash/zsh 原生数组 `"${FULL_FLAGS[@]}"` 防参数折叠）与 `s2b_ocean_runner.gd` 采样前自动硬校验（缺关键开关/错分辨率/错 `upsampling`/缺核心节点即 `exit 2` 拒绝采样），并合入 `AGENTS.md` 作为永久纪律。负样本拒绝（`manifest_fail_b0_neg.json`, `RC=2`）与正样本通过（`b0_manifest_pass_b0_pos.json`, `RC=0`）均已验证。
3. **B1 恢复 `bluetime@72c124f` 水体光学（独立检查点 `9361c3c`）**：
   - `coastal_ocean.gdshader` 接入 Godot 4.7 Metal Reverse-Z `hint_depth_texture` + `hint_screen_texture` 前景防渗漏海床折射、全海域 Beer-Lambert 光谱吸收、波面自阴影与波峰翡翠透光、云天同步反射、波面连续弯月水线；
   - `reef_optics.gdshaderinc` / `reef_substrate.gdshader` / `coast_surface.gdshader` 接入 `bluetime` 波长选择性水柱距离衰减与定向散射，严格以 `1 - smoothstep(12, 22, depth)` 与晴天门控保护 26 m 深水沉船与夜手电契约，彻底消除水下“陆地模型感”；
   - 水下仰视改用 `textureLod` 低/中频抗混叠波法线与 `bluetime` Snell 窗 + TIR，彻底根除仰视点阵/方格观感。
4. **B2 单一权威 `OceanWaveContract` 与 MIT GPU FFT 核心（检查点 `790e0f0`）**：
   - `ocean_wave_contract.gd` 统一提供时钟、水线与 5 波低频基座，由 `coastal_boat.gd`、`reef_water.gd` 与 `coastal_ocean.gdshader` 1:1 共享（`waveContractSync` 5 测点误差 **`0.000 m / 0.000 s`**）；
   - `ocean_s2b.gd` + `ocean_fft/` 驱动纯 GPU `Texture2DArrayRD`（零 CPU 读回、零新增 RID 泄漏、室内深处自动暂停 compute 调度与 S2-A 协同），并升级渐进海岸-远海网格与 `depth_draw_always`（`render_priority = -3`）根除 3D 波峰自遮挡尖刺；近岸与 `dry_hull` 附近平滑衰减 FFT 垂直振幅保小艇 100% 干舱。
5. **B3 远海白浪、斜坡蕾丝岸线与弹道礁石飞溅（锁定检查点 `02e0da4b`）**：
   - 远海白浪由 FFT Jacobian 压缩 + 陡峰 + 风向拉丝驱动（晴天克制、雨夜活跃，零静止白点）；
   - 岸线碎浪由真实海床梯度、水深与来波相位驱动不规则波舌与镂空蕾丝回流（清晰透出沙石），并将礁岩泡沫改为向海面非对称撞击扩散（消除圆形套环与糊带）；
   - `rock_splash_s2b.gdshader` + `sea_art_a03.gd` 以单 MultiMesh（126 实例、`visibility_range_end = 56 m`）实现各礁岩按真实波传播相位错峰触发的弹道水滴与破碎水幕（真实重力抛物起落、波间静默无持续雾团）。

### 11.3 视觉、动态证据（`SEA-V01..V09`）与诚实局限

全部公开图像与动态短片均以真实 `player.camera` 拍摄、严格零试用猫入镜（`final_s2b_v01_v09_manifest.json`）：

- **晴天九机位实拍**：[V01 海面平视](screenshots/te-ocean-energy-01/s2b/final_s2b_V01_surface_day.jpg) · [V02 浅水斜俯](screenshots/te-ocean-energy-01/s2b/final_s2b_V02_shallow_day.jpg) · [V03 海底平视](screenshots/te-ocean-energy-01/s2b/final_s2b_V03_seabed_level_day.jpg) · [V04 海底俯视](screenshots/te-ocean-energy-01/s2b/final_s2b_V04_seabed_down_day.jpg) · [V05 海底仰视 Snell 窗](screenshots/te-ocean-energy-01/s2b/final_s2b_V05_seabed_up_snell_day.jpg) · [V06 水线弯月面](screenshots/te-ocean-energy-01/s2b/final_s2b_V06_waterline_meniscus_day.jpg) · [V07 岸线与礁石](screenshots/te-ocean-energy-01/s2b/final_s2b_V07_shore_rocks_day.jpg) · [V08 小艇水线干舱](screenshots/te-ocean-energy-01/s2b/final_s2b_V08_boat_waterline_day.jpg) · [V09 小屋窗景晴](screenshots/te-ocean-energy-01/s2b/final_s2b_V09_cottage_window_day.jpg)
- **雨夜海景实拍（零猫）**：[V09 小屋窗景雨夜](screenshots/te-ocean-energy-01/s2b/final_s2b_V09_cottage_window_rain_night.jpg) · [V01 海面雨夜](screenshots/te-ocean-energy-01/s2b/final_s2b_V01_surface_rain_night.jpg)
- **动态实机短片（720p H.264，无音轨，已如实标注）**：[V06 水线上下起伏 6.2 s](screenshots/te-ocean-energy-01/s2b/s2b_dyn_V06_waterline.mp4) · [V07 岸浪推进回流与礁石飞溅 8.0 s](screenshots/te-ocean-energy-01/s2b/s2b_dyn_V07_shore_splash.mp4)（波峰对比 [a](screenshots/te-ocean-energy-01/s2b/s2b_final_V07_splash_peak_a.jpg) / [b](screenshots/te-ocean-energy-01/s2b/s2b_final_V07_splash_peak_b.jpg)）· [V08 小艇摇荡与干舱 7.0 s](screenshots/te-ocean-energy-01/s2b/s2b_dyn_V08_boat_buoyancy.mp4)
- **诚实局限**：上述 MP4 均为无音轨视频序列；负责人主观 8/10 观感评分、现场试玩与听感保持 `NOT_RUN`；V07 弹道水滴粒子尺寸（`5.5–12.5 cm`）在中远景偏克制细密，后续可按负责人试玩意见微调显著度。

### 11.4 真全栈性能、持续能效、同步与功能集成实测（相对 S2-A `b48f9cb9` 真全栈基线）

测试条件：Apple MacBook Air M4 16 GB（无风扇），macOS 27.2.1，Godot 4.7.2 Forward+ Metal 4.0，`1920×1080` Medium + `FSR2 0.77`（内部分辨率 `1478×832`），`VSync = 1`，全栈 G12+G20–G30，锁定源码 `02e0da4b`：

| 场景 | 时长 | Avg FPS（早→晚） | P50 (ms) | P95 (ms)（门禁 `<=23.012`） | Max (ms) / `>50ms` 帧 | Draw Calls | VRAM (MiB) | 资源漂移 | 宿主功率 / 热态与口径说明 |
|---|---:|---:|---:|---:|---:|---:|---:|---|---|
| **E01 雨夜小屋（S2-B）** | 10 min | **58.92 → 51.42** | 16.66 → 19.23 | **17.56 → 21.65（全 10 分钟 PASS）** | 1041.5（M01 1 帧）/ **M02–M10 0 帧** | 1,089 | **2,367.1 → 2,367.1** (`+0.0`) | `nodes 3585→3585`, `res 2133→2133` | 漏传 `--telem-out`（现已补 `--telemetry` 别名），E01 宿主 JSON `NOT_AVAILABLE`（如实披露，待 L3 QA 补采） |
| *对照：S2-A 真全栈 E01* | 10 min | 56.80 → 51.16 | — | 17.67 → 24.13（M10 超线） | 114.3 / 0 个 >=1s | 1,089 | 2,321.6 | 零增长 | `AC_CHARGING`（与 `AC_FULL` `NOT_COMPARABLE`） |
| **E02 浅礁水下（S2-B）** | 10 min | **59.70 → 57.26** | 16.67 → 17.31 | **17.92 → 19.85（全 10 分钟 PASS）** | 105.3 / 共 3 帧（M08:2, M10:1） | 360–404 | **2,342.7 → 2,342.7** (`+0.0`) | `nodes 3881→3881`, `res 2133→2133` | `AC_FULL` 111 样本：整机 `systemLoadApiW` **`23.13 → 19.63 W`**（非游戏独占）、`godotCpuPct 38.8→37.6%`、`pmsetThermWarn=false`、结束后直采 `/tmp/check_thermal=nominal`（注：脚本探测路径名差异致逐样 `thermalState=NOT_AVAILABLE`） |
| *对照：S2-A 真全栈 E02* | 10 min | 59.20 → 51.62 | — | 18.16 → 24.66（M05/09/10 超线） | 116.5 / 0 个 >=1s | 360–407 | 2,305.3 | 零增长 | `AC_CHARGING`（`NOT_COMPARABLE`） |
| **E03 海面漂浮（S2-B）** | 45 s | **57.20** | 17.46 | **18.59（PASS）** | **22.73 / 0 帧** | 446 | 2,342.5 | 零异常 | 对比 S2-A E03（`60.00 FPS / P95 17.38 ms / 448 DC`），完整 3D FFT+折射+白浪+飞溅仅 `+1.21 ms` P95、`-2` DC |
| **E04 连续真实路线（S2-B）** | 30 s | **59.57** | 16.63 | **20.59（PASS）** | 55.57 / 1 帧（`0` 帧 >100ms） | 176 | 2,343.5 | 零异常 | 原生键鼠由干沙滩 `x=4.84` 连续走→入水→游→潜→上浮至 `x=80.28`（`75.4 m`） |

- **功能、同步与保护全量集成核查（[final_s2b_b4_integration.json](evidence/te-ocean-energy-01/s2b/final_s2b_b4_integration.json) & [rollback_check_final_s2b.json](evidence/te-ocean-energy-01/s2b/rollback_check_final_s2b.json)）**：
  - **波高与时钟同步**：`clockDiffS = 0.0`、`meanAbsErrM = 0.0`、`maxAbsErrM = 0.0`（nearshore / shallow_reef / offshore_open / boat_bow / boat_stern 5 测点全 `0.0 m`）；
  - **真实键鼠水陆通行**：`modesSeen = [0, 1, 2, 1]`（`LAND → SURFACE_SWIM → SUBMERGED → SURFACE_SWIM`），`distanceTraveledX = +16.68 m`，`reachedSubmerged = true`，`surfacedCleanly = true`；
  - **小艇与存档契约**：`boarded = true`、`dryHullActive = true`、实测波浪摇荡 `heaveSamplesM = [-0.005..+0.067 m]`、离船入水（`"已入水 · 上浮并面向船体可返回"`）→下潜（`y=-0.96 m`）→上浮返**同一条船**（`canReboardSameBoat = true`, `reboardedSameBoat = true`）、32 件货仓存取（`shell_scallop` stow/take 均 `true`）与 `validate_snapshot = true` 全通；
  - **S2-A 兼容性与资产保护**：水下生态 68/68 MultiMesh 与小艇完整保留；真实地面夜间镇区 `(-16.0, 2.5, -195.0)` `submerged = false`、`energyFarTownCull = false`、`7` 盏灯 / `2` 投影灯恢复；雨夜小屋 `hearthEnabled = true`、`5` 投影灯、冻结 G30 成熟猫（`catMatureBodyActive = true`, `51` 动作）零退化；4 天气切换 `deltaResourceCount = 0`；`--no-ocean-s2b` 回退 `rollbackClean = true`。
  - **测量诚实披露**：`GPU_TIME = NOT_AVAILABLE`（Godot 4.7.2 Metal API 恒返 `0.0`）；SoC 绝对温度与环境室温 `NOT_AVAILABLE`；OS 功率为整机总负载非游戏独占；E01/E02 与 S2-A `AC_CHARGING` 历史数据因供电模式不同标记 `NOT_COMPARABLE`。

### 11.5 本地试玩、复现与一键回退命令

```bash
cd "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20"

# 1. 推荐本地交互试玩（唯一规范全栈入口，1080p Medium FSR2 0.77 + S2-B MIT FFT 128x128 2c 30Hz）
bash tools/godot/ocean_energy_s1/run_fullstack.sh

# 2. 一键回退至 S2-A 旧海洋（即时关闭 S2-B 光学/FFT/弹道飞溅）
bash tools/godot/ocean_energy_s1/run_fullstack.sh -- --no-ocean-s2b

# 3. 复现 S2-B B4 功能/同步集成自测
bash tools/godot/ocean_energy_s1/run_fullstack.sh --runner ../tools/godot/ocean_energy_s1/s2b_ocean_runner.gd -- --s2b-mode b4-integration --s2b-tag verify
```

---

## 12. TE-OCEAN-ENERGY-01 · S2-B-R01：负责人试玩反馈合并与有界核心补正（锁定源码 `18f06735`）

### 12.1 六项门禁、工作区与检查点

| 门禁 / 字段 | 结论 |
|---|---|
| `DEV_GATE` | **`PASS`**（`OP-01..OP-25` 全量归档入账 + 5 文件最小核心补正与受影响切片自测通过；原 S2-B 持续基线保留） |
| `QA_LEVEL` | **`L3`**（继承 S2-B 公共海洋/水线契约风险定级；本轮仅开发补正自测，不自行开启独立 QA） |
| `QA_STATUS` | **`NOT_RUN / WAITING_INDEPENDENT_QA`** |
| `ENGINEERING_GATE` | **`READY_FOR_REVIEW`**（待 ChatGPT 研发总控外审并放行独立 L3 QA） |
| `PRODUCT_GATE` | **`HOLD`**（负责人主观音画、水下仰视复验与海洋 8/10 目标均保持 `NOT_RUN`） |
| `PRODUCTION_GATE` | **`HOLD`**（保持 G18 默认，不切换入口，不发行） |
| `WORKSPACE_GATE` | **`PASS`**（唯一正式树 `HS09-TE-G20`，`WORKTREES = 3`，零新建 worktree，零 reset，零试用猫资产公开） |

- **接管基线**：本地 HEAD `f8bff4227bb82b4791d1cfa49116d409aaee1280` / 原 S2-B 锁定源码 `02e0da4b5cb40fcce2578e5d9d9ab9497b30afaa` / 原开发公开快照 `441630fc7fe8889c577852e8e196f26c8f19fc71`。
- **本轮锁定生产源码 SHA**：**`18f0673549c76159bc0996bb7adc2266c89b1c71`**（仅 5 个生产文件 `+77/-28` 行：`godot/shaders/coastal_ocean.gdshader`、`godot/scripts/reef_water.gd`、`godot/scripts/world_loader.gd`、`godot/scripts/player_controller.gd`、`godot/scripts/life_loop_ui.gd`；`git diff 18f06735 -- godot/` = `0` 行）。
- **已归档输入文档**：`docs/engine/Tidehaven-OWNER-PLAYTEST-2026-12-11.md`（原样归档；全部 `OP-01..OP-25` + `PERF-THERMAL-01` + 更新路线顺序已无遗漏合并至唯一 `art/QUALITY_BACKLOG.md`、`docs/engine/CAPABILITY_REGISTER.md`、`docs/PRODUCT_ROADMAP.md`，零新建平行台账）。

### 12.2 四项授权核查与有界核心补正结果

1. **真实运行环境、自行车（`OP-21`）、水肺（`OP-22`）及近期回归快查（`OP-03` / `OP-14`）**：
   - 唯一规范启动器 `run_fullstack.sh` 实测 Manifest 完整启用 G12+G20–G30、`1920×1080` Medium、`FSR2 0.77`（`1478×832`）与 `/tmp` 隔离槽；
   - **自行车（`OP-21`）**：功能完好无回归，停放于小屋院侧 `(-3.20, 2.54, 4.26)`，`bodyVisible=true`、`clearanceM=0.21`、走近提示 `"按 E 骑上海岸自行车"`、`B` 键响铃 `bellRang=true`（[实拍](screenshots/te-ocean-energy-01/s2b/pre_s2b_fsr2_op21_bicycle_yard.jpg)）；已补入 Esc 操作指引 `E 骑车(院侧) · B 车铃`，更醒目场景指引转 `UIUX`；
   - **水肺（`OP-22`）**：功能完好无回归，`N` 键水肺呼吸音与气泡（4 s 实测 `breathsSynced=1 / bubblesSpawned=152`）及 `Y` 键面镜边切换均通过；已修复原入水 HUD 漏提问题（`water_notice` 补入 `"海面 · Ctrl 潜入 · N 水肺"` / `"潜游 · 空格上浮 · Ctrl 下潜 · N 水肺 · Y 面镜"`，操作指引补入 `N 切换水肺 · Y 面镜边`）。正式 3D 气瓶/面镜/调节器仍 `MISSING` 归 `G34`；
   - **近期回归快查（`OP-03` / `OP-14`）**：三态对照（`pre_s2b_fsr2` vs `pre_s2a_ocean` vs `pre_legacy_no_s2a`）证实卧室墙底白昼亮线与浅礁标本发白均 **100% 为既有历史问题、非 S2-A/S2-B 近期回退**，分别如实留档 `LIGHT-ART`（`ENV-ART`）与 `LIFE-ART` 全物种共因审计，未扩修。
2. **水下仰视油膜感（`OP-11`）动态对照与单次有界修复**：
   - **根因证据**：对比 [S2-B 修前 4 s 动态](evidence/te-ocean-energy-01/s2b/r01_pre_s2b_V05_upward.mp4)、[S2-A 4 s 动态](evidence/te-ocean-energy-01/s2b/r01_s2a_V05_upward.mp4) 及同机位 [修前 FSR2](screenshots/te-ocean-energy-01/s2b/pre_s2b_fsr2_op11_V05_upward.jpg) vs [修前 Native 1080p](screenshots/te-ocean-energy-01/s2b/pre_s2b_native_op11_V05_upward.jpg)，两张修前图纹路完全一致，证实油膜感 **100% 属着色器而非 FSR2**（原 `coastal_ocean.gdshader:597-600` 抛弃了已计算的实时 `fft_slope`，改以 `uw_lod=log2(fwidth*10)` 叠加 17 m 域扭曲慢速 `ripples`）；
   - **单次局部修复（`18f06735`）**：不新增 FFT 级联、不增加噪声堆砌，直接以已绑定 30 Hz `s2b_fft_normals` + `v_slope` + 去扭曲快移细波驱动物理 Snell 折射（`cos_c=0.661`）、透射云天/太阳闪烁、Snell 边界青银亮边与动态深蓝 TIR 波谷对比；
   - **修后实证**：[修后 FSR2 V05 晴](screenshots/te-ocean-energy-01/s2b/post_s2b_fsr2_op11_V05_upward.jpg) · [修后 Native V05 晴](screenshots/te-ocean-energy-01/s2b/post_s2b_native_op11_V05_upward.jpg) · [修后 V05 雨夜](screenshots/te-ocean-energy-01/s2b/post_s2b_fsr2_op11_V05_upward_night.jpg) · [修后 4 s 动态短片（无音轨）](evidence/te-ocean-energy-01/s2b/r01_post_s2b_V05_upward.mp4)，晴天油膜带彻底消除且零点阵方格、雨夜保持自然深暗。
3. **B4 原始 JSON 疑点、波面同步口径与回退范围核实**：
   - **`reef_water` 断线修复**：`world_loader.gd` 将 `reef_water` 挂在 `bld_root`（`cottage_a87_phase1`）下，导致原 `get_parent().get("ocean_s2b")` 恒为空。显式接线 `reef_water.ocean_s2b_ctrl = ocean_s2b` 后实测 `reefEcologyVisibleAtSurface: false → true` 且实波水线生效；
   - **`deepIndoorFftPaused` 核实**：原 B4 测试机位 `y=2.68` 致脚部处于地板下（`1.08 < 2.2`）；在真实室内眼高 `(-9.4, 4.32, -2.5)` 复测 **`realIndoorsTrue = true`、`realFarTownCullTrue = true`、`realDeepIndoorFftPaused = true`**；
   - **波面物理/视觉口径补正**：明确 `0.000 m / 0.000 s` 仅代表 **CPU 基波契约自洽**（`OceanWaveContract` vs `CoastalBoat._wave` vs `ReefWater.sample_surface_y`）；实测岸线与 `dry_hull (17.26,-23.80)` `2.4 m` 内 `gpuFftMask = 0.0`（视觉面 = 基波契约），浅礁 `(24, 4)` `gpuFftMask = 0.002`，远海 `(95, 12)` `gpuFftMask = 1.0` 叠加纯 GPU 零读回 2 级联 FFT 位移（`c0=0.24 / c1=0.10`，不读回 CPU、不宣称全链路 0 m 视觉/物理误差）；`player_controller.gd` 水面浮游与上浮切换已接入 `reef.sample_surface_y()`，进出岸滞回刻意保留静态均值 `waterline()` 防岸线抖动；
   - **回退范围核实**：`--no-ocean-s2b` 实测 `rollbackClean = true`（[rollback_check_r01_post_rb.json](evidence/te-ocean-energy-01/s2b/rollback_check_r01_post_rb.json)），仅 `coastal_ocean.gdshader` 全局保留 `render_mode depth_draw_always`（已对比 `pre_s2a_ocean` 静图与 4 s 动态短片确认无半透明/排序退化）。
4. **受影响切片短性能自测（锁定源码 `18f06735`，1080p Medium FSR2 0.77；正式持续复验留独立 L3 QA）**：
   - [r01_post_perf_short_verify.json](evidence/te-ocean-energy-01/s2b/r01_post_perf_short_verify.json)：
     - **E02 浅礁水下 20 s**：**`60.06 FPS / P95 17.186 ms / max 19.074 ms / 0 帧 >50 ms / 385 DC / 68/68 生态 MultiMesh / VRAM 2,342.7 MiB`**；
     - **E03 海面漂浮 20 s**：**`55.58 FPS / P95 19.139 ms / max 28.559 ms / 0 帧 >50 ms / 457 DC / VRAM 2,342.7 MiB`**；
     - **E01 雨夜小屋 20 s**：**`59.96 FPS / P95 17.421 ms / max 19.363 ms / 0 帧 >50 ms / 1,087 DC / 5 投影灯`**。
   - **审计 JSON**：[pre_s2b_fsr2_r01_audit.json](evidence/te-ocean-energy-01/s2b/pre_s2b_fsr2_r01_audit.json) · [pre_s2b_native_r01_audit.json](evidence/te-ocean-energy-01/s2b/pre_s2b_native_r01_audit.json) · [pre_s2a_ocean_r01_audit.json](evidence/te-ocean-energy-01/s2b/pre_s2a_ocean_r01_audit.json) · [post_s2b_fsr2_r01_audit.json](evidence/te-ocean-energy-01/s2b/post_s2b_fsr2_r01_audit.json) · [post_s2b_native_r01_audit.json](evidence/te-ocean-energy-01/s2b/post_s2b_native_r01_audit.json)。

### 12.3 复现、本地试玩与一键回退命令

```bash
cd "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20"

# 1. 本地规范全栈试玩（小屋院侧 (-3.20, 4.26) 按 E 骑车 / B 响铃；入水按 N 切换水肺 / Y 面镜边）
bash tools/godot/ocean_energy_s1/run_fullstack.sh

# 2. 一键回退至 S2-A 旧海洋（即时关闭 S2-B 光学/FFT/弹道飞溅）
bash tools/godot/ocean_energy_s1/run_fullstack.sh -- --no-ocean-s2b

# 3. 复现 S2-B-R01 审计与受影响短性能核验
RUNNER="$PWD/tools/godot/ocean_energy_s1/s2b_ocean_runner.gd"
bash tools/godot/ocean_energy_s1/run_fullstack.sh --runner "$RUNNER" -- --s2b-mode r01-audit --s2b-tag verify --s2b-require-ocean
bash tools/godot/ocean_energy_s1/run_fullstack.sh --runner "$RUNNER" -- --s2b-mode b1-b2-short --s2b-tag verify_perf --s2b-require-ocean
```

---

## 13. TE-OCEAN-ENERGY-01 · S2 最终联合独立 L3 QA 报告（零生产改码验证 `18f06735`）

### 13.1 六项门禁、工作区与固定检查点

| 门禁 / 字段 | 结论 |
|---|---|
| `DEV_GATE` | **`PASS`**（继承开发锁定生产源码 `18f0673549c76159bc0996bb7adc2266c89b1c71`） |
| `QA_LEVEL` | **`L3`**（S2-A / S2-B / S2-B-R01 联合独立 QA） |
| `QA_STATUS` | **`PARTIAL_PASS`**（QA-0/A/B/C 全部工程门禁通过、零 P0/当前阻断 P1；因 GPU FFT 零读回设计、全局 `depth_draw_always` 回退边界、E02 5 次间歇 `>50ms` 帧与 `+8.1 MiB` M05 阶跃及历史未关闭项诚实标 `PARTIAL_PASS`） |
| `ENGINEERING_GATE` | **`READY_TO_ADVANCE`**（建议技术 PARTIAL 收口，尽快交还 `CORE-01` 主线） |
| `PRODUCT_GATE` | **`HOLD`**（负责人主观音画、海洋 8/10 目标及人工试玩保持 `NOT_RUN`） |
| `PRODUCTION_GATE` | **`HOLD`**（保持 G18 默认，不切换入口，不发行；GTM P0 `G30-GTM-COMMERCIAL-CAT-LICENSE` 保留） |
| `WORKSPACE_GATE` | **`PASS`**（唯一正式树 `HS09-TE-G20`，`WORKTREES = 3`，`SRC_DIFF_LINES = 0`，零新建 worktree，零试用猫资产/截图公开） |

- **锁定生产源码 SHA（QA 零改码）**：`18f0673549c76159bc0996bb7adc2266c89b1c71`（`git diff 18f06735 -- godot/` = `0` 行）
- **接管开发本地 HEAD / 公开快照**：`23b902aa8cc3ceab246246892885551d9ff3df12` / `1dc3ab649d96c023b221284ffa2802f3c36a46cb`
- **文档治理增量**：已在 [PRODUCT_NORTH_STAR.md](../docs/PRODUCT_NORTH_STAR.md) 增量合并负责人确认的三大核心玩法支柱（自由休闲养猫与装点私人小屋；赶海/浮潜获取物产并换物资；故事情节与居民关系；沿用自愿循环与无强制签到/饥饿惩罚）。

### 13.2 QA-0 / QA-A / QA-B 独立实测结果

- **QA-0 环境与 Manifest**：全部测试均通过唯一规范启动器 `bash tools/godot/ocean_energy_s1/run_fullstack.sh` 启动，校验 `world=town`、完整 G12+G20–G30、S2-A ON、S2-B MIT FFT `128×128 / 2c / 30 Hz`、Forward+ Metal 4.0、`1920×1080` Medium `FSR2 0.77`（`1478×832`）、`maxFpsCap=60 / VSync=1` 及 `/tmp` 隔离存档槽；宿主供电 `AC_FULL`、启动前 `/tmp/check_thermal=0`（`nominal`）、`pmsetThermWarn=false`；屏亮/环境室温/GPU 渲染时间如实标 `NOT_AVAILABLE`。
- **QA-A 真实原生输入核心闭环与跨进程恢复（PASS）**：
  - **切片 A1（自行车通勤 + 冻结猫，[qa_a_commute.json](evidence/te-ocean-energy-01/s2-l3-qa/qa_a_commute.json)）**：院侧起点夹具后全程原生键位——`KEY_E` 上车（`true`）、`KEY_B` 响铃（`true`）、`KEY_W` 骑行 **`7.14 m`**、`KEY_SPACE` 制动、`KEY_E` 安全下车（`true`）并步行 `4.86 m`；冻结 G30 成熟猫完好（`catPresent=true, catMatureBodyActive=true, catClipCount=51`）。
  - **切片 A2（岸线滞回 + 真实登艇航海/潜捕/水肺/回同船/货仓/F5，[qa_a_sea_loop.json](evidence/te-ocean-energy-01/s2-l3-qa/qa_a_sea_loop.json)）**：岸线原生 `W/S` 进出 `modes=[0,1,0]`（`transitionCount=2`，零抖动）；泊位起点后全程原生键位——`KEY_E` 登艇（`true`、`dryHullActive=true`）、`KEY_W` 驶出 **`34.76 m`** 至开放海 `(52.02, -0.02, -23.80)`（实测摇荡 `heaveRangeM = 0.372 m`，`-0.204..+0.168 m`，船舱全干见 [qa_v08_boat_offshore_day.jpg](screenshots/te-ocean-energy-01/s2-l3-qa/qa_v08_boat_offshore_day.jpg)）→ `KEY_E` 下水（`mode=1 SURFACE_SWIM`）→ `KEY_CTRL` 下潜至 `y=-1.66 m`（`waterNotice="潜游 · 空格上浮 · Ctrl 下潜 · N 水肺 · Y 面镜"`）→ `KEY_N` 水肺 ON（4.2 s 实测 `breathsSynced=1 / bubblesSpawned=152`）→ `KEY_Y` 面镜边 OFF→ON → `KEY_N` 切回自由潜 → `KEY_SPACE` 上浮 → 游回同船（`1.26→1.02 m`）→ `KEY_E` 再登同船（`true`）→ 货仓双向存取（`stow=1 / take=0 / persist=1`）→ `KEY_F5` 存盘（`true`）。
  - **切片 A3（跨进程 `F9` 恢复，[qa_a_restore.json](evidence/te-ocean-energy-01/s2-l3-qa/qa_a_restore.json)）**：全新 Godot 进程原生 `KEY_F9` 加载 `/tmp/s2_l3_qa_save.json`，船位由泊位 `(17.26,-23.80)` 精准恢复至外海 `(52.04,-23.80)`（**`boatAnchorRestoreErrM = 0.00 m`**），货仓 `shell_scallop = 1` 完整还原（`crossProcessRestorePass = true`）。
- **QA-B 波面、光学、调度、热稳态生命周期与回退（PASS，附诚实边界）**：
  - **真实波面口径（[qa_b_waves_optics.json](evidence/te-ocean-energy-01/s2-l3-qa/qa_b_waves_optics.json)）**：CPU 基波自洽 `0.000 m / 0.000 s`；GPU FFT `displacement_map` 按零读回设计未开 `CAN_COPY_FROM`，诚实标 **`NOT_AVAILABLE_ZERO_READBACK_TEXTURE_BY_DESIGN`**（不以空数组或 0 冒充零误差）；代码推导着色器包络（`CODE_DERIVED_NOT_GPU_READBACK`）：岸线与 `dry_hull` `2.4 m` 内 `mask=0.0`，浅礁 `mask=0.002`，远海 `mask=1.0`（晴 `c0=0.24 / c1=0.10`，雨夜 `c0=0.3312 / c1=0.138`）；动态航行与水线实拍未见穿浪、干舱失效或岸线抖动。
  - **光学、FFT 暂停恢复与夜间灯影**：俯视浅礁生态 `surfaceLookingDownReefEcologyVisible = true`（[qa_surface_reef_ecology_day.jpg](screenshots/te-ocean-energy-01/s2-l3-qa/qa_surface_reef_ecology_day.jpg)）；水下仰视 V05 晴天清晰自然（[qa_v05_upward_day.jpg](screenshots/te-ocean-energy-01/s2-l3-qa/qa_v05_upward_day.jpg)）；水线连续（[qa_v06_waterline_day.jpg](screenshots/te-ocean-energy-01/s2-l3-qa/qa_v06_waterline_day.jpg)）；深室内与远镇 FFT 均暂停（`dispatchDelta = 0`），返海窗立即恢复（`dispatchDelta = +36`）；真实地面夜间北坊杂货铺（`7` 影灯/`8` 灯）与潮讯站（`3` 影灯）均恢复，返屋恢复 `5` 影灯。
  - **等价热稳态生命周期**：同热稳态岸边机位天气切换（`day→overcast→night→day`）`deltaNodes=0 / deltaResources=0 / deltaVram=-5.2 MiB`；2× 等价热稳态离返（岸→镇→岸 ×2）`deltaNodes=0 / deltaResources=0 / deltaLoadedChunks=0 / deltaVram=-0.1 MiB`；退出仍仅见历史既有 `7 Texture RID`（`ENG-12`），零新增泄漏。
  - **回退（[qa_b_rollback.json](evidence/te-ocean-energy-01/s2-l3-qa/qa_b_rollback.json)）**：`--no-ocean-s2b` `functionalRollbackClean = true`、`saveSnapshotValid = true`（[qa_b_rollback_no_ocean_s2b_day.jpg](screenshots/te-ocean-energy-01/s2-l3-qa/qa_b_rollback_no_ocean_s2b_day.jpg)），明确披露 `globalDepthDrawAlwaysRetainedInShader = true`、`fullPixelIdenticalS2ARestoration = false`。

### 13.3 QA-C 锁定 `18f06735` 正式持续与动态性能实测（4/4 PASS）

环境：Apple M4 Air 16 GB（无风扇），macOS 27.2.1，Godot 4.7.2 Forward+ Metal，`1920×1080` Medium `FSR2 0.77`（`1478×832`），`VSync=1 / maxFpsCap=60`，供电全程 `AC_FULL`，两段 10 分钟前均确认 `/tmp/check_thermal=0 (nominal)` 且中间留 120 s 散热间隔；`GPU_TIME` / SoC 温度 / 屏亮 / 室温标 `NOT_AVAILABLE`：

| 场景 | 时长 | Avg FPS（早→晚） | P50 (ms) | P95 (ms)（门禁） | Max / `>50` / `>100` / `>=1s` | Draw Calls | VRAM (MiB) | 真实 PID & 逐样 `thermalState` 遥测（`AC_FULL`） |
|---|---:|---:|---:|---:|---|---:|---:|---|
| **E01 雨夜小屋** | 10 min | **59.88 → 51.26** | 16.68 → 19.05 | **17.756 → 22.811**（`<=23.012` **10/10 PASS**） | `48.6 ms` / **`0` / `0` / `0`** | 1,089–1,092 | **2,359.0 → 2,359.0** (`+0.0`) | `n=121`，`firstFairSec=106.1 s`（0 serious/critical），`systemLoadApiW 24.02→20.87 W`，`CPU 54.5→47.2%`，[E01 JSON](evidence/te-ocean-energy-01/s2-l3-qa/e01_rain_night_10m_qa.json) · [Host](evidence/te-ocean-energy-01/s2-l3-qa/e01_rain_night_10m_qa_host.json) |
| **E02 浅礁水下** | 10 min | **60.00 → 57.68** | 16.60 → 17.12 | **17.902 → 19.404**（`<=23.012` **10/10 PASS**） | `129.2 ms` / `5` / `2` / **`0`** | 361–407 | `2,342.7 → 2,350.8` (`+8.1` M05 后平稳) | `n=122`，`firstFairSec=121.2 s`（0 serious/critical），`systemLoadApiW` 末 10 均 `19.97 W`，`CPU 55.1→37.3%`，[E02 JSON](evidence/te-ocean-energy-01/s2-l3-qa/e02_underwater_10m_qa.json) · [Host](evidence/te-ocean-energy-01/s2-l3-qa/e02_underwater_10m_qa_host.json) |
| **E03 海面漂浮** | 45 s | **56.36** | 17.73 | **18.930**（`<=23.012` **PASS**） | `22.06 ms` / **`0` / `0` / `0`** | 455 | 2,342.5 | `AC_FULL` `nominal`，[E03 JSON](evidence/te-ocean-energy-01/s2-l3-qa/e03_float_45s_qa.json) · [Host](evidence/te-ocean-energy-01/s2-l3-qa/e03_float_45s_qa_host.json) |
| **E04 自然动态路线** | 30 s | **59.57** | 16.60 | **20.655**（`<=33.3` **PASS**） | `60.85 ms` / `1` / **`0` / `0`** | 177 | 2,343.4 | 原生键鼠 `x=4.84→80.22 m`，[E04 JSON](evidence/te-ocean-energy-01/s2-l3-qa/e04_route_30s_qa.json) · [Host](evidence/te-ocean-energy-01/s2-l3-qa/e04_route_30s_qa_host.json) |

- **历史长帧与未关闭项诚实保留**：保留 S2-B 开发版 E01 首分 `1041.537 ms` 记录、`RENDER-JITTER-01`（P0 间歇未复现）、`PERF-THERMAL-01`（无风扇长时热舒适度 P1 计划态，本轮未做全引擎深度热归因）、`ENG-12`（退出 `7 Texture RID`）、`G30-GTM-COMMERCIAL-CAT-LICENSE`（P0 发行阻断）及全部 `OP-01..OP-25` 品质待办；负责人主观海洋 `8/10` 签收仍 `NOT_RUN`。独立 QA 至此完成并停止，等待研发总控外审与负责人裁决（未启动 `CORE-01`、`PERF-THERMAL-01` 或 G31）。

## 14. 负责人决定（2026-12-11）

S2 联合专项以技术 PARTIAL 收口，ENGINEERING_GATE=READY_TO_ADVANCE，产品和发行 HOLD。锁定源码与既有 L3 证据按第 13 节保留，承接阶段为 [CORE-01](CORE-01_RESUME.md)。保留旧报告中的历史裁决过程及验证限制。
