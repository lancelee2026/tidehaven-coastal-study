# TE-G01 审计报告 · Godot 4.7.2 Forward+ 原生生产候选验证

> **阶段定位**：在冻结 Plan A（Three.js 公共引擎，公开基线 `80398d9` / 端口 `4214`）后，开展 **Godot 4.7.2 Forward+ 原生生产候选验证（Pilot）**。本轮**不启动全量迁移、不解冻正式美术、不进入 TE04/完整玩法**，仅提供可独立复现、可真机游玩、数据诚实的引擎迁徙决策依据。
> **状态自评**：**`READY_FOR_OWNER_REVIEW`**（整体项目 `G1 / G2 / G3` 维持 **`PARTIAL`**，最终由负责人实机游玩与外部评审裁决；`READY_FOR_OWNER_REVIEW` 不等同于 `PASS`）。

---

## 1. 基线、隔离环境与时间/代码诚实核算

- **分支与工作树**：独立工作树 `HS09-TE-G01`，分支 `te-g01/godot-pilot`，起点为冻结 `TE-RC2-FINAL`（本地 `a5c996e` / 公开 `80398d9`）。
- **历史入口零破坏**：`4207`（A8.7）、`4208`（TE01）、`4209`（TE02）、`4210`（TE03）、`4211`（N04 RC1 `2bebb01`）、`4212`（R13 `7cabfa5`）、`4213`（RC2 `47fd5e9`）、`4214`（RC2-FINAL `80398d9`）全部原样保留，冻结目录 `web/assets/`、`web/engine/`、`web/worlds/` 零修改。
- **干净检出启动验证**：删除 `godot/.godot` 缓存后直接运行：
  ```sh
  /Applications/Godot.app/Contents/MacOS/Godot --path godot --resolution 1280x720
  ```
  - 所有脚本均使用显式 `preload("res://scripts/...")`，零依赖 `.godot/global_script_class_cache.cfg`；
  - 仓库路径通过 `ProjectSettings.globalize_path("res://").path_join("..")` 相对解析，**零开发者本机绝对路径**。
- **代码行数诚实核对（`wc -l` 实测）**：
  - **纠正上一轮误报**：`TE-RC2-FINAL` 中误将 `experiments/planb-godot/main.gd` 记作 `260` 行，实际 `wc -l` 为 **`718` 行**（已如实登记纠偏）。
  - 本轮 TE-G01 生产候选模块化源码精确行数：

| 文件 | `wc -l` 行数 | 职责 |
| --- | ---: | --- |
| `godot/scripts/asset_library.gd` | `132` | 严格 glTF 2.0 资产库、零静默跳过校验、材质配置（透明清漆窗玻璃/植被 alpha scissor/静态 vs 动态 GI）、退出清理 |
| `godot/scripts/lighting_env.gd` | `241` | 物理天空 EXR、SDFGI/VoxelGI/Low 切换、天气切换 SDFGI 级联刷新、夜间海雾校正、锁定 `0 EV` vs 有界自动曝光、盒投影 `ReflectionProbe` 刷新 |
| `godot/scripts/world_loader.gd` | `299` | 数据驱动多建筑加载（`cafe` / `grocery` / `lab` / `coexist` + `closed` 变体）、`StaticBody3D` 碰撞、可交互铰链门、分层放置射线体、风动植被 |
| `godot/scripts/luminaire_system.gd` | `293` | `luminaires.json` 声明式 5 类正式灯具运行时、单状态驱动自发光/灯罩/实光、`user://` 存档保存与重载 |
| `godot/scripts/player_controller.gd` | `146` | `CharacterBody3D` 第一人称鼠标环视、WASD+Shift 行走碰撞、手持手电（`F`）、桌/柜/地面射线落点计算 |
| `godot/scripts/main.gd` | `337` | 交互入口、中文 HUD 面板、快捷键调度与验证/压测路由 |
| `godot/scripts/benchmark_runner.gd` | `676` | 28 阶段视觉/边界/阴影稳定性自动化验证 + 单调墙钟 `Time.get_ticks_usec()` 与原生 CPU 渲染计时器基准测试 |
| **Godot 源码小计** | **`2,124`** | **无任何单建筑/单房间/单道具特供渲染代码** |
| `tools/godot/prepare_godot_assets.py` | `225` | 离线 glTF 2.0 Core-Spec 贴图标准化导出器（保持冻结 `web/assets/` 只读） |

- **时间与预算核算**：TE-G01 于 `2026-12-02 20:59:50+08:00` 启动，至 `21:26+08:00` 完成全部编码、视觉校准、无竞争 720p/1080p 基准与审计文档，总耗时约 `26 min`（其中主动工程开发与排查约 `18 min`，无竞争基准等待约 `8 min`），严格落在 120 min 主动预算内。

---

## 2. 标准化资产导入与完整性审计（`TE-G01-ASSET-AUDIT.json`）

针对 `TE-RC2-FINAL` 暴露的 `ENG-10(b)`（`kit.glb` `img[7] rocky_trail` 与 `props.glb` `img[10] bark` 在 Godot libjpeg-turbo 报 `JPEG decoding error` 且使用 `EXT_texture_webp`），本轮编写并运行了 `tools/godot/prepare_godot_assets.py`：

- 在**不修改冻结 `web/assets/`** 的前提下，将三个正式包全部重编码为 **glTF 2.0 Core Spec**（基线非渐进 RGB JPEG / RGBA PNG，剥离 `EXT_texture_webp`），输出至 `godot/assets/glb/{kit.glb, props.glb, luminaires.glb}`；
- `AssetLibrary.initialize()` 严格核对 `web/assets/te01/catalog.json` 全部资产 ID，遇到缺失直接 `push_error` + `assert(false)`，**零静默跳过、零白盒占位**：

| 审计项 | 实测结果 | 备注 |
| --- | --- | --- |
| 目录资产完整性 | **`25 / 25`**（100%） | `kit.glb` + `props.glb` + `luminaires.glb` 全量入库 |
| 咖啡馆 (`coastal_cafe_01`) 实例挂载 | **`64 / 64`**（0 缺失） | 全部建筑、门窗、家具、餐具、植被完整 |
| 杂货铺 (`coastal_grocery_01`) 实例挂载 | **`70 / 70`**（0 缺失） | 跨建筑 100% 自动复用，支持 `default` / `closed` 双变体 |
| 实验间 (`rendering_lab_01`) + 5 类灯具 | **100%**（0 缺失） | 5 类正式灯具 `luminaires.glb` 全部通过契约校验 |
| glTF 贴图解码错误 | **`0` 条** | 原碎石地、树干、岩体与瓦片全部正常显纹（见图 5） |
| 保留的上游警告 | **`1` 条** | `props.glb` 历史法线/底色双 UV 告警（上游资产自带，已如实记录待正式美术阶段统一 UV0） |
| 退出清理检查 | `0` ObjectDB 泄漏；`7` 条 `Texture` RID 警告 | 退出时引擎日志仍报 `7 RIDs of type "Texture" were leaked`（来自 GLTFDocument/Sky 资源在 `quit()` 终结顺序释放），需在正式迁移阶段彻底清零 |

---

## 3. 自然光照、玻璃反射、灯具与视觉校准（`TE-G01-VERIFY.json`）

### 3.1 统一光源参数映射（零逐建筑/逐房间特调）

全部建筑固定吊灯与 5 类可摆放灯具均由 `web/worlds/*.json`、`web/engine/environment-presets.json` 与 `web/assets/rc2/luminaires.json` 统一驱动，仅存在一套公开记录的全局比例映射：

| 光源类型 | 契约字段来源 | Godot 4.7 节点与全局系数 | 说明 |
| --- | --- | --- | --- |
| 太阳光 | `environment-presets.json:sunNormal` | `DirectionalLight3D`, `SUN_ENERGY_SCALE = 0.90`, `indirect = 1.0`, `angular_distance = 0.53°` | 4 级联阴影 `55 m`，`shadow_bias = 0.025`, `shadow_normal_bias = 0.65` |
| 建筑固定吊灯 | `worlds/*.json:fixtures[]` | `SpotLight3D`, `FIXED_SPOT_ENERGY_SCALE = 0.24`, `indirect = 1.25`, `light_size = 0.06 m` | 统一驱动咖啡馆/杂货铺/实验间，无单栋覆盖 |
| 可摆放聚光灯具（台灯/落地灯/手电） | `luminaires.json` | `SpotLight3D`, `SPOT_ENERGY_SCALE = 0.30`, `primary_indirect = 1.35`, `shade_up_indirect = 1.45` | 上下双开口灯罩按 `upwardFillRatio` 能量守恒拆分，禁止灯罩/灯泡自发光与实光双重叠加 |
| 可摆放点光灯具（烛台） | `luminaires.json` | `OmniLight3D`, `OMNI_ENERGY_SCALE = 0.34`, `indirect = 1.35`, `light_size = 0.018 m` | 物理点光半径自然软影 |

> **测量量纲诚实说明**：Godot 4.7 `get_viewport().get_texture().get_image()` 读回的是 **ACES 色调映射后的显示 sRGB（0..1）**，本报告所有像素读数均显式标注为 `displaySrgbMeanY`（显示亮度），**绝不将其经逆 sRGB 伪装为 HDR 场景线性辐射亮度**。

### 3.2 上轮视觉问题核查与本轮校准实测

1. **白天自然采光与室外不过曝（图 1A–1D）**：
   - 校准 `sdfgi_bounce_feedback = 0.38`、`sdfgi_min_cell_size = 0.14` 与有界自动曝光（`CameraAttributesPractical`: `scale=0.24`, `min=80`, `max=320`）。
   - **锁定 `0 EV` 对照（1B）**：远端内墙 `displaySrgbMeanY = 0.2663`，窗外海天 `0.5702`；
   - **产品有界自动曝光（1A）**：远端内墙 `0.4881`（自然暖白，无过橘溢出），窗外海天 `0.7402`，纯室外日照墙面 `0.8099`（无惨白过曝，见图 1C）。
   - **屋顶山墙角细缝归因**：图 1A/1D 左上角山墙与墙体交界处可见 3 px 天空细缝，在 SDFGI 与 VoxelGI 下完全一致，经确认属于上游冻结 `kit.glb` 山墙几何接缝（归属建筑资产 `ARCH` 改进，非 GI 漏光）。
2. **夜间窗外海面灰蓝亮带根除**：
   - 首轮实拍发现：在 `day -> overcast -> night` 运行时切换天气后，SDFGI 级联仍缓存着白天远场天空辐照度，加之夜间雾气 `fog_light_energy=1.0`，导致窗外海面呈明显亮灰蓝带。
   - 根治方案：在 `LightingEnvironment.set_weather()` 中将夜间 `sdfgi_read_sky_light = false`、`fog_light_energy = 0.04` 并在天气切换时刷新 SDFGI 级联。复拍证实夜间窗外海面彻底恢复深邃无月海夜（见图 2A–2F、3A/3C/3D）。
3. **透明玻璃与夜间室内镜面反射（解决 Plan A `ENG-10` 回归，图 1C / 3A）**：
   - 窗玻璃采用透明物理清漆材质（`alpha=0.09`, `roughness=0.025`, `clearcoat=0.85`, `cast_shadow=OFF`, `gi_mode=DISABLED`）配每建筑盒投影 `ReflectionProbe`。
   - 白天清晰无雾（图 1C 室外可直视室内桌椅）；夜间（图 3A）玻璃表面清晰映出烛火亮点、台灯与落地灯暖光斑及手电光柱的实时镜面高光。
   - **诚实记录 `ReflectionProbe` 开关差分**：实测 `probeOn = 0.2036` vs `probeOff = 0.2060`（`-0.0024`），说明夜间窗面最显著的烛火与灯斑反射来自 Forward+ 聚类直接光在清漆玻璃上的实时高光，而 `interior=true` 的 `ReflectionProbe` 仅贡献柔和室内环境反射并遮蔽极微弱夜空背景（故略降 `0.0024`）。
4. **5 类正式灯具逐一单灯验收与零残光（图 2A–2F）**：
   - `pendant_only`（全画幅 `0.1056`）、`table_lamp_only`（上墙 `0.1157`、清晰桌面与椅影）、`floor_lamp_only`（角落上下漫射与地影 `0.0816`）、`flashlight_only`（窄锥定向光斑 `0.0362`）、`candlestick_only`（温暖全向近景光晕 `0.0403`）均配光清晰可辨；
   - 移除全部动态灯后（图 2F），室内 `removalResidualDisplaySrgb = 0.0000`（`RGB [0.0002, 0, 0]`），**零残留假光**。
5. **动态摆放/移动/旋转/存档恢复与跨建筑复用（图 3C–3D、4A–4B）**：
   - 实时互换台灯/烛台位置、移位落地灯并旋转手电指向，直射影、灯罩辉光、墙面间接反弹与窗面高光同步实时更新；`save_to_disk()` -> `clear_all()` -> `load_from_disk()` 实测 `4 / 4` 精确一致（`exactMatch: true`）。
   - `coastal_grocery_01` 零引擎改动直接挂载（图 4A），切换 `closed` 封墙变体后营业区开 2 盏灯、封堵储藏间仅 `0.0570`，将台灯移入储藏间立即升至 `0.2616`（**`4.6×` 隔墙隔离**，图 4B）。

---

## 4. Godot SDFGI 动态支持边界、VoxelGI 对照与阴影稳定性

本轮严格按计划实测并如实披露 Godot 4.7 SDFGI 的工程边界：

| 边界验证项 | 实测数据（`TE-G01-VERIFY.json`） | 诚实工程结论 |
| --- | --- | --- |
| **本地 `VoxelGI` 对照**（图 1D / 3B） | 单栋 `SUBDIV_128` 一次性体素化耗时 **`571.3 ms`**；晴天远墙 `0.5636`（SDFGI `0.4881`），夜间左墙 `0.1767` | **发现**：在单栋小室内空间，局部 `VoxelGI` 的漫反射反弹更饱满且无薄墙级联粒度问题，但需要逐建筑配置体素盒与一次烘焙；SDFGI 零烘焙且天然覆盖开放世界大地形。未来正式版可采用「室外大世界 SDFGI + 关键室内可选局部 VoxelGI/精细 SDFGI」策略。 |
| **SDFGI 动态家具遮挡边界** | 夜间台灯与西墙间放置 `GI_MODE_DYNAMIC` 高隔板 vs 移走：`0.0134` vs `0.0121`（`delta = -0.0013`） | **明确边界**：Godot SDFGI **仅将 `GI_MODE_STATIC` 几何体素化**。标记为 `GI_MODE_DYNAMIC` 的可移动家具能即时投射**直接光阴影**，但**不会实时阻挡 SDFGI 间接光反弹**（且不会像大型静态隔墙那样重烘 SDF 场）。 |
| **SDFGI 实时开关门边界** | 铰链门（`coastal_entry_bay` 静态节点内旋转门扇）开 `0.0625` -> 关 `0.0923`（`+0.0298`） | **明确边界**：实时旋转铰链门可立即阻挡太阳直射光与玩家物理通行，但不会触发静态 SDFGI 场重新体素化；若需要门扇彻底阻断间接天光，须在正式版结合动态 `VoxelGI`/区域遮挡或关闭时切换门洞遮挡态。 |
| **阴影稳定性三组拆解** | ① 冻结风动静止镜头：`worstMaxDiff = 0.0036`, `meanDiff = 0.00000`, **`pixelsOver004 = 0`**；② 实时风动：`meanDiff = 0.00014`, `208` 变动像素（仅树叶边缘）；③ 慢速走动原始帧差：`meanDiff = 0.04849` | **通过**：静止阴影零闪烁（完全消除 Plan A 早期阴影蠕动与风动耦合）；动态植被风动仅限于真实树冠投影边缘；慢速行走需在未来引入对齐重投影评估或高分辨率级联以进一步压低远景边缘走样。 |

---

## 5. Apple M4 实机性能测试（单调墙钟 + 原生 CPU 计时 + 热态监控）

测试平台：**Apple M4（Apple9 Metal 4.0）· 16 GB 统一内存 · 无并行重任务竞争**；测试前后 `pmset -g therm` 均为 **无热警告 / 无降频**；冷加载 **`122–125 ms`**。

> **计时器与 macOS 合成器诚实说明**：
> 1. 所有帧间隔均由单调墙钟 `Time.get_ticks_usec()` 统计，不再使用 `_process(delta)`；
> 2. Godot 4.7.2 macOS Metal 后端 `viewport_get_measured_render_time_gpu()` 恒返回 **`0.00 ms`**（已知 Metal API 局限，未伪造 GPU 时间），`cpuRenderMs` 读数正常（`0.80–2.10 ms`）；
> 3. macOS 窗口化 `CAMetalLayer` 在 GPU 帧时 `< 16.6 ms` 时仍受系统合成器 60 Hz 节流（即使传 `--disable-vsync`）；但 **1080p 咖啡馆 6 灯夜间档**真实落到 **`57.16 fps`（均值 `17.50 ms`）**，如实暴露了 M4 在 1080p 全高画质下的真实 GPU 边界。

| 测试场景 | 分辨率 | 墙钟时长 | 帧数 | 均值 FPS | 墙钟 P50 / P95 / P99 / Max (ms) | CPU 渲染 P95 (ms) | Draw Calls | 三角面 | VRAM (MB) |
| --- | --- | ---: | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 单栋咖啡馆 6 灯夜 Run 1 (`VSync`) | 1280×720 | `60.0 s` | 3600 | **`60.00`** | `16.66 / 17.72 / 18.18 / 20.12` | `1.34` | 597 | 852,632 | `981.6` |
| 单栋咖啡馆 6 灯夜 Run 2 (`VSync`) | 1280×720 | `60.0 s` | 3601 | **`60.00`** | `16.66 / 17.52 / 17.90 / 23.22` | `1.34` | 596 | 852,568 | `981.6` |
| 单栋咖啡馆 6 灯夜 Run 3 (`VSync`) | 1280×720 | `60.0 s` | 3601 | **`60.00`** | `16.66 / 17.60 / 17.96 / 22.32` | `1.32` | 597 | 852,632 | `981.6` |
| 三建筑共存晴天 (`VSync`) | 1280×720 | `60.0 s` | 3601 | **`60.00`** | `16.66 / 18.26 / 20.62 / 24.50` | `1.76` | 1,081 | 2,615,466 | `1,048.4` |
| 三建筑共存夜间 (`VSync`) | 1280×720 | `60.0 s` | 3601 | **`60.00`** | `16.64 / 18.20 / 23.22 / 26.56` | `1.90` | 1,015 | 2,131,458 | `1,048.4` |
| 互动走动 + 移灯 + 6 次天气切换 | 1280×720 | `20.0 s` | 1199 | **`59.94`** | `16.94 / 19.66 / 22.26 / 24.34` | `1.38` | 878 | 1,764,308 | `1,048.4` |
| 三建筑晴天 **低画质档**（关 SDFGI/SSIL/SSAO） | 1280×720 | `15.0 s` | 900 | **`60.00`** | `16.62 / 17.88 / 18.34 / 18.76` | `1.88` | 1,026 | 2,328,018 | **`742.3`** (`-306 MB`) |
| 三建筑共存晴天 (`--disable-vsync`) | **1920×1080** | `15.0 s` | 901 | **`60.06`** | `16.58 / 17.52 / 22.62 / 23.88` | `1.72` | 1,026 | 2,327,954 | `1,221.4` |
| 单栋咖啡馆 6 灯夜 (`--disable-vsync`) | **1920×1080** | `15.0 s` | 858 | **`57.16`** | `17.50 / 18.10 / 18.42 / 19.10` | `1.00` | 614 | 1,021,436 | `1,154.6` |
| Windows 中端独显 / 核显 / 移动端 | — | — | — | **`NOT_RUN`** | 无目标硬件实机，禁止外推 | — | — | — | — |

- **6 次实时天气切换单帧峰值**：`18.96 / 20.74 / 21.26 / 18.82 / 20.98 / 20.94 ms`（即使含 SDFGI 级联刷新，也全程 `< 22 ms`，零着色器重编译顿挫）。
- **静态 RAM 占用**：`70.1–78.9 MB`；VRAM 在高画质 `981–1221 MB`（若面向中低配与集显，正式版需提供关闭 SSIL、降低 SDFGI 级联/阴影贴图分辨率与 MSAA 的清晰画质档位）。

---

## 6. 历史资产、技术能力与技术债处置台账（严禁自动关闭）

| 能力 / 台账项 | 处置状态 | 详细说明与当前依据 |
| --- | --- | --- |
| `catalog.json` / `worlds/*.json` / `luminaires.json` / `environment-presets.json` / `physical-*.exr` | **`已继承`** | Godot 生产候选 100% 复用仓库既有数据契约与 EXR 天空，零重复造轮子 |
| 5 类正式灯具（吊灯/台灯/落地灯/手电/烛台）与动态摆放/存档 | **`已继承`** | `luminaire_system.gd` 全量复用 `luminaires.json` + 标准化 `luminaires.glb`，支持摆放/移位/旋转/开关/移除/`user://` 存取 |
| 咖啡馆 + 杂货铺 + 实验间 + 三栋共存复用（`R13` 跨建筑原则） | **`已继承`** | 零单建筑渲染代码自动挂载并验证隔墙隔离 |
| 实时多跳间接光 / 动态阴影 / 盒投影反射 / 物理眼适应（对应 `R03–R09`） | **`原生替代待验证`** | Godot Forward+ 原生 `SDFGI/VoxelGI` + `Directional/Spot/Omni` 软影 + `ReflectionProbe` + `CameraAttributesPractical` 替代 Three.js 离线烘焙光场；需在正式迁移阶段补齐 Windows/中低配档位验证与动态门/家具间接遮挡策略 |
| `R01 / R02 / R10–R12 / R14 / R15` 门禁体系 | **`待迁移`** | Three.js `4207–4214` 历史门禁完整冻结保留；若批准转向 Godot，需为 Godot 建立对应的自动化线性/视觉/资源预算回归套件 |
| `A7 / A8 / A8.7 / A8.8` 海水、雨窗、壁炉火焰、植被生态与 `OUT-01..05 / PROP-01..15 / ARCH-01..03 / LGT-01..04 / WET-01` | **`待迁移`**（全部保持 `OPEN` / `REVIEW` 原态） | **禁止因换引擎自动关闭**；海水浪花、动态雨窗水滴合并、壁炉真实火膛、植被精细度、山墙接缝与枕头/床头阴影核查均原样保留至后续正式美术与特化迁移阶段 |
| `ENG-01..04` / `ENG-06..08a`（Three.js 公共引擎补丁） | **`不适用`（Three.js 冻结态）** | 已在 Three.js 冻结分支 `4211–4214` 保留并待复核；Godot 原生多光调度与资产管线无 4 槽阴影上限 |
| `ENG-05`（20 栋合批与流式）、`ENG-08b`（夜间盆栽材质分类）、`ENG-09`（多建筑帧率）、`ENG-10`（玻璃反射与旧 GLB 贴图） | **`部分原生替代 / 部分待迁移`** | Godot 解决 `ENG-09`（720p 三栋 `60.00 fps`、1080p `60.06 fps`）与 `ENG-10`（清漆玻璃夜反 + 核心规范 GLB 导出）；`ENG-05`（20 栋小镇流式/LOD/遮挡剔除）与 `ENG-08b`（盆栽双面叶材质）**继续保持 `OPEN`**，在后续小镇阶段处理 |

---

## 7. 实机游玩核验说明与迁移决策建议

### 7.1 负责人实机游玩命令（无需任何预配置）

```sh
cd /Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G01
/Applications/Godot.app/Contents/MacOS/Godot --path godot --resolution 1280x720
```

- **基础操作**：左键点击画面锁定鼠标环视（`ESC` 释放操作右侧面板） · `WASD` 行走 · `Shift` 冲刺 · `E` 开关真实门扇 · `F` 手持手电。
- **照明与画质**：`R` 切晴/阴雨/夜 · `L` 开关固定吊灯 · `V` 切 `SDFGI / VoxelGI / Low` · `O` 切锁定 `0 EV` / 自动曝光 · `K` 冻结/恢复风动。
- **动态灯具**：`1–4` 选灯型（台灯/落地灯/手电/烛台） · `P` 摆放至准星落点 · `G` 移动选中灯具 · `Q` 旋转 +45° · `T` 开关 · `X` 移除 · `F5` 保存 / `F9` 读取恢复；右侧下拉框可直接切换 `cafe / grocery / coexist`。

### 7.2 迁移成本、主要风险与最终建议

- **建议结论**：**建议负责人实机试玩后批准分阶段转向 Godot 4.7 Forward+ 作为《海下拾光》原生桌面端（Steam / macOS / Windows）正式生产引擎**，同时保留 Three.js `4207–4214` 全部冻结基线与历史对照资产。
- **必须正视的迁移成本与风险**：
  1. **平台边界**：Godot Forward+（SDFGI/SSIL）仅面向原生桌面端（Vulkan / Metal / D3D12），**不支持浏览器 WebGL 免安装直玩**；
  2. **中低配与 1080p 预算压力**：M4 1080p 下 6 灯夜间全开 SDFGI+SSIL+SSAO+MSAA 2× 实测 `57.16 fps`、`1.15–1.22 GB` VRAM；正式迁移第一阶段必须建立高中低三档画质（低/中档关 SSIL、降 SDFGI/阴影尺寸）并在 Windows 中端独显/核显上补做实机压测（当前 `NOT_RUN`）；
  3. **SDFGI 动态遮挡局限**：可移动家具与旋转门扇不实时重算静态 SDFGI 体素，室内重点房间需结合局部 `VoxelGI` 或门洞遮挡策略；
  4. **上游 Blender 导出标准化**：需将 `tools/godot/prepare_godot_assets.py` 的基线 JPEG/PNG 规范合并回 `te01_kit.py` 等 Blender 导出脚本，并修复 `props.glb` 双 UV 告警与退出时的 `7` 个纹理 RID 残留；
  5. **海洋/雨窗/壁炉/小镇流式重建成本**：A7/A8 定制效果与 20 栋小镇流式/LOD/碰撞仍需在 Godot 中按计划分阶段实现。

---

**关联证据**：[预登记](TE-G01-PREREGISTRATION.md) · [资产审计 JSON](TE-G01-ASSET-AUDIT.json) · [视觉与边界实测 JSON](TE-G01-VERIFY.json) · [M4 720p 长时性能 JSON](TE-G01-PERF-M4.json) · [M4 1080p 性能 JSON](TE-G01-PERF-1080P.json) · [5 张外审对比图集](../../handoff/screenshots/te-g01/INDEX.md) · [质量待办](../../art/QUALITY_BACKLOG.md)
