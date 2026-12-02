# TE-G02 审计报告 · Godot 正式生产转轨与海边小屋迁移（第一阶段）

> **阶段定位**：在负责人批准 Godot Forward+ 成为《海下拾光》原生桌面完整版主力生产引擎并冻结 Three.js 公共渲染研发后，执行 **TE-G02 正式生产转轨与海边小屋第一阶段迁移**。本轮**不建设新实验室、不启动完整小镇/NPC/捕捞交易/联网、不强制全量美术精修**。
> **状态自评**：**`READY_FOR_OWNER_REVIEW`**（整体 `G1 / G2 / G3` 维持 **`PARTIAL`**；区分自动测试、截图与负责人实机体验，最终签收权归负责人）。

---

## 1. 锁定基线、版本、代码量与预算核算

- **起点基线**：TE-G01 公开提交 `ad7ea8055eb72d43dcfeca051d1b1867625e5763`（本地 `8d7d23b`）；冻结 Plan A（`4214` / `80398d9`）与全部历史入口（`4207–4213`）、原 Blender 源文件及 `web/` 全部只读零改动（`git diff 8d7d23b -- web/` = `0 B`）。
- **独立工作树与分支**：`HS09-TE-G02`，分支 `te-g02/production-transition`。
- **锁定引擎与渲染后端**：`Godot Engine v4.7.2.stable.official.ed1daf0bf` · `Forward+` · `Metal 4.0`（Apple M4 `Apple9`, 16 GB 统一内存），官方匹配版本导出模板安装于 `~/Library/Application Support/Godot/export_templates/4.7.2.stable/`。
- **精确源码行数（`wc -l` 实测）**：

| 文件 | `wc -l` 行数 | 职责 |
| --- | ---: | --- |
| `godot/scripts/asset_library.gd` | `215` | 100% `res://` 资产库（优先原生 `ResourceLoader.load()` 导入 `.scn/.ctex`，无 `repo_root`），统一配置模块与小屋材质 |
| `godot/scripts/lighting_env.gd` | `280` | `res://` 物理天空/预设、全局统一灯具系数、High/Medium/Low 原生画质分档、SDFGI 天气刷新 |
| `godot/scripts/luminaire_system.gd` | `421` | `items_contract.json` v1.0.0 公共物品/灯具运行时、原生射线+支撑面类型+`BoxShape3D` 碰撞+悬空四角校验、分场景隔离存档 |
| `godot/scripts/player_controller.gd` | `210` | `CharacterBody3D` 坡地/台阶行走碰撞、手持手电 100% 共享物品契约、实时放置绿/红预览、真实物理行走驱动 |
| `godot/scripts/world_loader.gd` | `708` | 统一挂载模块建筑（`cafe`/`grocery`/`lab`/`coexist`）与整体迁移海边小屋（`HeightMapShape3D` 坡地、前后双门、实灯与探针） |
| `godot/scripts/main.gd` | `370` | 独立发行主入口（默认启动 `cottage`）、中文 HUD、严格摆放拒止提示与场景/画质/天气交互 |
| `godot/scripts/benchmark_runner.gd` | `627` | 独立包冒烟、全量验证、10× 重载压测、SDFGI 暂态采样与单调墙钟 720p/1080p 基准 |
| **Godot 源码小计** | **`2,831`** | **零单建筑专属 GI / 曝光 / 隐藏补光代码** |
| `tools/godot/build_cottage_phase1_glb.py` | `205` | Blender 5.3 确定性装配 A3/A5/A8.5/A8.7 海边小屋 GLB 并输出迁移审计 JSON |
| `tools/godot/prepare_godot_assets.py` | `225` | glTF 2.0 Core-Spec 贴图基线化消毒器 |
| `tools/godot/sync_godot_resources.py` | `383` | 单一源到 `godot/assets/` 确定性同步脚本（含 `items_contract.json`、`cottage_a87_phase1.json` 与 SHA-256 + 许可 `manifest.json`） |

- **时间与预算核算**：TE-G02 于 `2026-12-02 21:43:34+08:00` 启动，至 `22:15+08:00` 完成全部同步、编码、双端导出、脱离仓库冒烟/验证与无竞争 720p/1080p 基准，总墙钟约 `31 min`（主动工程开发与排查约 `23 min`，导出模板下载及无竞争压测等待约 `8 min`），严格落在 120 min 主动预算内。

---

## 2. P0 · 发行工程自包含、双端导出与 10× 重载资源核查

### 2.1 单一源同步与自包含验证

- 运行 `python3 tools/godot/sync_godot_resources.py` 将只读源（`web/` 与 `art/credits.json`）确定性同步至 `godot/assets/`（共 `16` 源文件，`75.97 MB`），自动生成：
  - `godot/assets/data/manifest.json`（全量 SHA-256 校验、文件大小与来自 `art/credits.json` 的资产许可统计）；
  - `godot/assets/data/items_contract.json`（公共物品与灯具契约 v1.0.0）；
  - `godot/assets/data/worlds/cottage_a87_phase1.json`（海边小屋一期数据清单）。
- 全部 7 个 GDScript 已彻底删除 `repo_root` 与 `..` 父目录访问，100% 通过 `res://` 与 `user://` 运行；`godot/export_presets.cfg` 显式配置非资源过滤 `include_filter="assets/data/*.json,assets/data/worlds/*.json,assets/data/*.bin"` 并开启 `import_s3tc_bptc=true` 与 `import_etc2_astc=true`。

### 2.2 双端实际导出与脱离仓库独立启动验真（`TE-G02-DETACHED-SMOKE.json`）

| 导出目标 | 本地输出路径（不强推大包至 Git） | 包体大小 | 导出结果 | 实机运行验证 |
| --- | --- | ---: | --- | --- |
| **macOS Universal `.app`** | `HS09-TE-G02/dist/Tidehaven-TE-G02-macOS.app` | **`332 MB`** | 成功（`0` 错误） | **已复制至 `/tmp/te-g02-detached-app/` 脱离源码仓库直接启动 PASS** |
| **Windows x86_64 `.exe`** | `HS09-TE-G02/dist/Tidehaven-TE-G02-Windows.exe` | **`273 MB`** | 成功（嵌入式 `.pck`，`0` 错误） | **`NOT_RUN`（无 Windows 实机，严禁标 PASS）** |

- **脱离仓库启动实测**（可执行路径 `/private/tmp/te-g02-detached-app/Tidehaven-TE-G02-macOS.app/Contents/MacOS/Tidehaven TE-G02`）：
  - **首次冷启动（Metal 着色器管线未缓存）**：`13,493 ms`；
  - **二次冷启动（Metal 管线已缓存，全新进程）**：**`2,229–2,648 ms`**（含 415 网格海边小屋 + 3 套模块包完整加载）；
  - **零资源报错（`importErrors: []`）**；切天气、摆灯、保存至 `user://te_g02_items_cottage_default.json`、清空重载 `5 / 5 exactMatch = true`、切换 `cafe` 与 `grocery` 全部通过。

### 2.3 10× 重复三场景重载与 7 个 Texture RID 告警定性（`TE-G02-VERIFY.json`）

在独立 macOS `.app` 内连续循环 `cottage -> cafe -> grocery` 共 **10 轮（30 次完整场景重载）**，每轮结束记录驻留资源：
- **第 1 轮 → 第 10 轮**：`nodeCount = 490 -> 490`（零增长）、`objectCount = 2436 -> 2436`（零增长）、`vramMB = 1100.9 -> 1101.0 MB`（30 次完整重载总差 `+0.1 MB`，**证明运行期零持续泄漏**）。
- **退出时 `WARNING: 7 RIDs of type "Texture" were leaked` 定性**：切换为 Godot 原生 `ResourceLoader.load()`（零运行时 `GLTFDocument`）且历经 30 次场景重载后，退出告警数量**恒定为 7 个**（从未随重载次数累积），证实属于 Godot 4.7.2 macOS Metal `RenderingDevice::finalize()` 引擎底层退出清理告警而非项目脚本运行期泄漏；已作为独立问题留档于 `ENG-12` 持续跟踪，不伪装已修复。

---

## 3. P0 · 公共物品与灯具摆放契约（`items_contract.json` v1.0.0）

- **统一契约与手持手电共享**：`godot/assets/data/items_contract.json` 统一定义 `assetId`、`category`、`placeableByPlayer`、`holdableByPlayer`、`allowedSurfaces`、`halfExtentsM`、`bottomAnchorY`、`minClearanceM`、`maxPlaceDistM` 与完整 `luminaire` 配光块。`player_controller.gd::bind_held_flashlight_contract()` 直接读取 `shared_coastal_flashlight`（`#fff4e0`, `intensity=22.0 -> energy=6.6`, `range=11.5 m`, `angle=20.63°`, `radius=0.026 m`），彻底消除硬编码。
- **原生 Godot 物理校验（零固定高度 fallback）**：`luminaire_system.gd::validate_placement()` 执行 3 步原生校验——① 射线命中校验（无命中立即拒绝）、② 法线坡度 `normal.y >= 0.90` 与目标 `surface_type` 白名单校验、③ `BoxShape3D` `intersect_shape` 墙体/物品重叠检测 + 高台面四角防悬空下探射线；移动失败自动保留原位；交互中显示绿色合法 / 红色拒绝实时预览圆盘。
- **9/9 自动化契约实测结果（`TE-G02-VERIFY.json`）**：

| 用例 | 实测结果 | 判定 |
| --- | --- | --- |
| 桌面台灯摆在餐桌 (`tabletop`) | `valid=true`, `at=(1.55, 0.758, -1.03)` | PASS |
| 落地灯摆在地面 (`floor`) | `valid=true`, `at=(2.60, 0.0, -0.40)` | PASS |
| 指向天空无命中（旧版会固定高度悬空） | `valid=false`, `NO_SURFACE_HIT_OUT_OF_RANGE` | PASS（正确拒绝） |
| 指向竖直墙面 | `valid=false`, `SURFACE_TOO_STEEP_OR_WALL` | PASS（正确拒绝） |
| 落地灯试图摆上餐桌 | `valid=false`, `DISALLOWED_SURFACE:tabletop` | PASS（正确拒绝） |
| 固定安装吊灯试图由玩家随地摆放 | `valid=false`, `NOT_PLACEABLE_FIXED_TYPE` | PASS（正确拒绝） |
| 贴墙边缘重叠穿模 | `valid=false`, `OVERLAP_OR_CLIPPING:Surface_wall` | PASS（正确拒绝） |
| 移动至非法目标后原状态保护 | `moveCheckValid=false`, `positionUnchanged=true` | PASS |
| 存档读写与跨世界防串档 | `saved=2, reloaded=2, exactMatch=true, noBleedIntoOtherWorld=true` | PASS |

---

## 4. P1 · 海边小屋第一阶段迁移（`TE-G02-COTTAGE-MIGRATION-AUDIT.json`）

- **有效历史资产审计与装配**：从只读源 `cove.glb` + `a3-interior.glb` + `a5-interior.glb` + `details-a85/details.glb` 确定性装配 `cottage_a87_phase1.glb`（`67 MB` Core-Spec glTF 2.0，零贴图报错）：
  - 精确移除 `A3 (48)` + `A5 (33)` + `A8.5 (84)` 全部 `165` 个被替换旧节点；
  - 继承 `10` 处 `A85 reuse` 材质复用与 `A8.5/A8.7` `bed-frame.jpg` / `bed-sheet.jpg` 贴图修复；
  - 剔除 `115` 个已废止多边形花簇、碎裂岩体扫描与 65 MB 未实例化重复旧树（均按 `OUT-01/02/03` 保留延期，绝不直接拿碎裂网格充数），庭院橄榄树改为通过公共 `AssetLibrary` 复用；
  - 最终保留 **`415` 个真实有效网格**（覆盖客厅与壁炉结构、卧室与移门、餐厨与炉灶水槽、海景窗座与书架、木格栅门廊与百叶窗、坡地海岸庭院与灯塔地标），**零白盒替代**。
- **真实坡地碰撞、双门交互与实机穿行排错**：
  - 从 `ground-height.bin`（`239×211`）生成 Godot 原生 `HeightMapShape3D` 坡地碰撞 + 室内 `Y=2.68 m` 地板 + 木门廊 + 石阶斜坡 + `survey.json` 全量墙/家具碰撞体（薄墙 `2.95 m` / 家具腰高 `0.72 m` 使桌面开放摆放）；
  - 接入前门（铰链旋转）与卧室移门（A8.5 滑轨平推）；**实机物理行走测试成功拦截并修复了一处 `AnimatableBody3D` 默认 `sync_to_physics=true` 导致开态前门在 `z=0` 残留隐形碰撞的 Bug**，修复后真实 `CharacterBody3D` 实测从坡地庭院（`y=2.62, z=3.32`）→ 石阶（`y=2.72`）→ 木门廊（`y=2.68`）→ 穿过前门进入客厅（`z=-1.72, y=2.68, onFloor=true`），全程不踩空气。
- **视觉实拍核查（图 1–3）与诚实记录未精修缺陷**：
  - 客厅日/夜、卧室日/夜、餐厨壁炉、室外门廊均直接走公共 `LightingEnvironment` + `SDFGI` + 每室盒投影 `ReflectionProbe`，**零小屋特供 GI/曝光/隐藏补光**；
  - 实拍确认外窗台历史 `PROP-08` 旧蓝白布条（原在 `vegetation-a87.js` 运行时隐藏）、卧室挂画/窗帘/枕头细节与动态壁炉火焰均按计划留待后续阶段与原 backlog 跟踪，本轮不谎称已精修。

---

## 5. Apple M4 实机性能、画质分档与 SDFGI 暂态检查

全部性能数据均直接取自 **脱离仓库的独立 macOS `.app`（Release 导出，单调墙钟 `Time.get_ticks_usec()`，无竞争状态，前后 `pmset -g therm` 全程无热警告/无降频）**；严格区分 **`real_physics_walk`** 与 **`scripted_camera`**；Godot 4.7 Metal `gpuMs` 返回 `0.0` 如实标为 **`NOT_AVAILABLE`**。

| 场景 | 分辨率（实际渲染） | 运动类型 | 画质档 | 墙钟时长 | 均值 FPS | 墙钟 P50 / P95 / P99 / Max (ms) | CPU 渲染 P95 (ms) | Draw Calls | 三角面 | VRAM (MB) |
| --- | --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 海边小屋晴天自由走动 | 1280×720 (`1.0×`) | **`real_physics_walk`** | High | `60.0 s` | **`112.52`** | `8.78 / 11.58 / 14.96 / 34.02` | `1.10` | 1,566 | 1,675,574 | `1,929.5` |
| 海边小屋夜间 14 灯全开 | 1280×720 (`1.0×`) | `scripted_camera` | High | `60.0 s` | **`79.16`** | `12.16 / 17.78 / 20.18 / 96.52` | `1.06` | 217 | 508,020 | `1,958.9` |
| 海边小屋晴天中画质档 | 1280×720 (`1.0×`) | `scripted_camera` | Medium（关 SSIL, 3 级联） | `15.0 s` | **`107.92`** | `8.80 / 12.02 / 18.98 / 85.86` | `0.92` | 555 | 980,132 | `1,895.5` |
| 海边小屋晴天低画质档 | 1280×720 (`960×540`) | `scripted_camera` | Low（`0.75×`, 2 级联, 关 MSAA/SSAO/SSIL） | `15.0 s` | **`119.24`** | `8.30 / 10.28 / 14.18 / 26.86` | `1.08` | 704 | 1,166,893 | `1,773.3` |
| 三建筑共存晴天回归 | 1280×720 (`1.0×`) | `scripted_camera` | High | `60.0 s` | **`118.34`** | `8.14 / 9.60 / 14.56 / 27.16` | `1.18` | 1,133 | 2,420,284 | `1,104.6` |
| 小屋互动转灯 + 6 次切天气 | 1280×720 (`1.0×`) | `scripted_camera` | High | `20.0 s` | **`70.74`** | `10.68 / 27.88 / 29.32 / 33.66` | `0.86` | 579 | 1,017,231 | `1,997.2` |
| 海边小屋晴天自由走动 | **1920×1080** (`1.0×`) | **`real_physics_walk`** | High | `15.0 s` | **`59.34`** | `16.72 / 18.12 / 22.88 / 25.54` | `0.96` | 229 | 549,900 | `2,064.4` |
| 海边小屋夜间 14 灯全开 | **1920×1080** (`1.0×`) | `scripted_camera` | High | `15.0 s` | **`43.22`** | `22.98 / 25.38 / 29.86 / 31.34` | `0.92` | 238 | 559,232 | `2,094.0` |
| 三建筑共存晴天回归 | **1920×1080** (`1.0×`) | `scripted_camera` | High | `15.0 s` | **`60.00`** | `16.66 / 18.42 / 20.72 / 23.64` | `1.66` | 1,051 | 2,207,246 | `1,218.6` |
| Windows 独显 / 低配核显 / 移动端 | — | — | — | — | **`NOT_RUN`** | 无目标硬件实机，严禁外推 | — | — | — | — |

- **画质分档同机位对照（图 1A vs 1B）**：Low 档保留 2 级联 SDFGI（而非简单关闭 GI 造成室内死黑），整帧显示亮度维持一致（High `0.3139` / Medium `0.3141` / Low `0.3233`），代价是 `0.75×` 缩放带来远景边缘轻微柔化与关 SSAO 后家具脚部接触阴影偏轻。
- **SDFGI 天气切换 15 帧暂态实测（`TE-G02-VERIFY.json`）**：
  - `day -> night`（15 帧逐帧整帧 sRGB Y）：`0.2278 -> 0.2396 -> ... -> 0.2104`（**无闪黑、无剧烈跳亮**，约 10–15 帧平滑收敛；单帧峰值 `24.36–30.90 ms`）；
  - `night -> day`（15 帧逐帧整帧 sRGB Y）：`0.2577 -> 0.2554 -> ... -> 0.2505`（单调平稳收敛，零闪黑）。
- **必须正视的两项实测瓶颈（记入 `ENG-12`）**：
  1. **小屋 VRAM `1.93–2.09 GB`**（比三建筑模块场景 `1.10 GB` 高约 `850 MB`），根因是 `cottage_a87_phase1.glb` 含 `215` 张未合图历史独立贴图，正式美术阶段须做贴图合图与 VRAM 压缩裁剪；
  2. **1080p 小屋夜间 14 灯全开 + High（SSIL + MSAA 2×）实测 `43.22 fps`**（`wallP95 = 25.38 ms`），后续在 1080p 默认档位需对多灯阴影数设预算或默认采用 Medium（关 SSIL）。

---

## 6. 历史继承、原编号保留与长期延期总台账（绝不自动关闭）

| 类别 / 原编号 | 状态归属 | 当前事实与恢复条件 / 目标阶段 |
| --- | --- | --- |
| 建筑数据/灯具契约/物理天空 EXR / `cafe` / `grocery` / `lab` / `coexist` | **`已继承`** | 100% 同步进 `godot/assets/`，脱离仓库独立运行与跨建筑回归全部验证通过 |
| 5 类正式灯具 + 公共摆放物理契约 + 手持手电共享 + 分世界存档 | **`已继承`** | `items_contract.json` v1.0.0 与 `luminaire_system.gd` 9/9 实测通过 |
| 海边小屋建筑壳/客厅/卧室/餐厨/门廊/坡地庭院/双门/A8.5 实灯 | **`已继承（一期）`** | `cottage_a87_phase1.glb` 415 网格 + 真实 `HeightMapShape3D` 坡地碰撞已实机可走动；外窗台旧布条清理与深度美术精修留后续 |
| `R03–R09`（多跳间接光/软影/局部反射/眼适应） | **`原生替代待验证`** | Godot Forward+ SDFGI/SSIL/Shadow/ReflectionProbe/CameraAttributes 承担主力；接受动态家具/门扇不重算静态 SDFGI 边界；夜窗真实环境镜像仍待进一步主观测评 |
| `R01–R02 / R10–R15` 自动化门禁体系 | **`待迁移`** | Three.js `4207–4214` 历史门禁原样冻结；Godot 端已建立独立包冒烟/放置契约/10× 重载/性能验证，完整线性标定回归按需在后续阶段补齐 |
| `OUT-01..05`（花草/树木/礁石碎裂/门廊远景/海水浪花） | **`待迁移`（全 `OPEN`）** | 下一阶段（小屋环境：海洋、风雨、植被）按 Godot 原生 Shader 与合法资产重建 |
| `WET-01`（雨珠吞并/流痕）与 `PROP-07`（壁炉动态火焰与余烬） | **`待迁移`（全 `OPEN`）** | 留待下一阶段（小屋环境：雨窗与壁炉）用 Godot Shader 恢复 |
| `PROP-01..06 / PROP-08..15 / ARCH-01..03 / LGT-01..04` | **`待迁移`（保持原 `OPEN`/`REVIEW`）** | 继承了 A8.5/A8.7 床架/床单贴图修复，但严禁因换引擎自动关闭任何历史美术待办，统一留待「正式美术与猫咪」阶段逐项关闭 |
| `ENG-01..04 / ENG-06..08a`（Three.js 补丁） | **`仅旧后端不适用`** | 保留在冻结 Three.js 分支 `4211–4214`；Godot 原生不存在 WebGL2 4 槽阴影上限 |
| `ENG-05`（20 栋小镇流式/LOD/合批）、`ENG-08b`（盆栽叶）、`ENG-09..12`（跨平台分档/小屋 VRAM 2GB & 1080p 14 灯/7 Metal 退出 RID 告警） | **`OPEN`（待后续阶段）** | 严禁提前越界实施；按「小屋环境 → 正式美术与猫咪 → 可玩生活闭环 → 小镇扩展」顺序推进；Web 轻量 GTM 入口冻结保留 |

---

## 7. 负责人本地实机试玩入口（无需源码目录）

1. **直接双击或命令行启动独立 macOS `.app`（可任意复制到桌面或 `/tmp` 运行）**：
   ```sh
   open "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G02/dist/Tidehaven-TE-G02-macOS.app"
   ```
2. **源码直接运行（`HS09-TE-G02`）**：
   ```sh
   cd /Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G02
   /Applications/Godot.app/Contents/MacOS/Godot --path godot --resolution 1280x720
   ```
- **操作**：左键环视（`ESC` 释放） · `WASD` 行走 · `Shift` 冲刺 · `E` 开关前门/卧室移门 · `F` 手持手电 · `R` 晴/阴雨/夜 · `L` 固定灯 · `U` 画质 `High/Medium/Low` · `V` `SDFGI/VoxelGI` · `1–4` 选灯 · `P` 摆放（绿圈合法 / 红圈拒绝）· `G` 移动 · `Q` 旋转 · `T` 开关 · `X` 移除 · `F5/F9` 独立存档保存与恢复 · 右侧下拉切换 `cottage / cafe / grocery / coexist`。

---

**关联证据**：[脱离仓库冒烟 JSON](TE-G02-DETACHED-SMOKE.json) · [小屋迁移审计 JSON](TE-G02-COTTAGE-MIGRATION-AUDIT.json) · [全量验证与 10× 重载 JSON](TE-G02-VERIFY.json) · [M4 720p 性能 JSON](TE-G02-PERF-M4.json) · [M4 1080p 性能 JSON](TE-G02-PERF-1080P.json) · [资源与许可清单](../../godot/assets/data/manifest.json) · [5 张运行对比图集](../../handoff/screenshots/te-g02/INDEX.md) · [质量待办](../../art/QUALITY_BACKLOG.md)
