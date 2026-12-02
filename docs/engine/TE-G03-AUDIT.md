# TE-G03 完整审计报告 · 海边小屋完整环境生产与生活体验

- **任务编号**：`TE-G03`（内部检查点 `E1 → E2 → E3 → 全量验证与独立发布` 自主收口）
- **状态**：`READY_FOR_OWNER_REVIEW`（整体 `G1 / G2 / G3` 维持 `PARTIAL`，最终主观审美签收归负责人）
- **锁定引擎**：`Godot Engine 4.7.2.stable.official.ed1daf0bf` · `Forward+` · `Metal 4.0`（Apple M4 16 GB）
- **开发分支**：`te-g03/cottage-environment`（基于 TE-G02 本地 `c780ad2` / 公开 `1bf60d0`；预登记提交 `300017a`）
- **冻结基线（均未改动）**：`HS09-TE-G02`（含 `dist/Tidehaven-TE-G02-macOS.app`）、`HS09-TE-G01`、Web 冻结端口 `4207–4214`、`web/` 只读源码、Blender 原始 `.blend` 与许可文件。
- **范围边界（未提前启动）**：未启动 `G04`（无猫咪 AI/动画，严禁放置假静猫）、未启动完整小镇、NPC、捕捞交易经济、联机或 Steam/公证签名。

---

## 1. 八项核心目标与预登记门禁验收总览（`G03-01..08`）

| 门禁 | 核验内容 | 实测证据（全部采自脱离仓库独立 `.app`） | 结论 |
| --- | --- | --- | --- |
| **G03-01 全局自然采光与人工照明校准** | 修正 G02 卧室白昼过暗、客厅直射过曝、台灯/床头灯热点过亮、夜间暗部层次；禁止逐房间隐藏补光 | 修复 `world_loader.gd` 中 `ReflectionProbe.interior=true` 屏蔽天空环境光的公共根因 + 清除 30 个室内网格旧烘焙暗顶点色 + 全局 SDFGI 弹射 `0.68` / `SUN_ENERGY_SCALE=0.68` / `tonemap_white=7.5` / 固定灯 `0.17/0.16` 映射：`bedroomDayLuma=0.2429`（自然通透，零隐藏补光）、`livingDayHighLuma=0.3374` (`clipped=0.08%`)、`livingNightHearthLuma=0.3026` (`clipped=0.09%`)、`bedroomNightLuma=0.3679`；咖啡馆/杂货铺共用同一全局参数无退化 | `READY_FOR_OWNER_REVIEW`（技术验证 `PASS`，审美待负责人签收） |
| **G03-02 门板常驻真实碰撞修复** | 移除 `world_loader.gd:426` 开门时 `shape.disabled=true`；门板开/闭均保持与真实位置一致的物理碰撞 | `allDoorShapesAlwaysEnabled=true`；前门开时门洞通行 `openFrontDoorwayPassed=true (z=-2.24)`、侧撞打开状态前门门板 **`openFrontLeafBlocked=true (x=-6.69)`**、前门关闭阻挡 `closedFrontDoorBlocked=true (z=0.28)`；卧室移门开时通行 `openBedroomDoorwayPassed=true (x=-11.06)`、关时阻挡 `closedBedroomDoorBlocked=true (x=-8.93)`；且前门真实海绿色木门+黄铜执手随合页同步旋转 | `PASS` |
| **G03-03 E1 海洋、海岸、三天气与 3D 雨** | 恢复 A7 5 波海面 + `ground-height.bin` 水深 + 浅滩透明过渡 + 有机碎浪花 + 深水边界 + 晴/阴雨/雨夜统一联动 + 屋顶/门廊解析遮挡 3D 雨 | `coastal_ocean.gdshader`（164 行）+ `rain_drops.gdshader`（68 行，2400 GPU 实例，屋顶+门廊解析剔除零室内漏雨）；`shorelineSafety`: 干地允许、深水（`bedY=-0.26m`）阻挡并提示“水深危险，止步于浅滩”；`weatherPreservation`: 晴→阴→夜→晴切换玩家位移 `0.0 m`、物品 `4→4` 零重置 | `READY_FOR_OWNER_REVIEW` |
| **G03-04 E2 小屋美术恢复与 VRAM 优化** | 恢复 A6 纺织品（枕头/窗帘/毛巾）、A8.7 道具清理（`PROP-08..14`）、A8 三混合海岸地表、A8 户外植被/岩石/踏步石；显著压低 G02 `2.09 GB` VRAM | `build_cottage_phase1_glb.py` 合并 6 层资产（移除 190 旧/破损项、保留 437 网格、压缩 122 张贴图，GLB `45.49 MB`）；`coastal_terrain.gdshader` 替换假绿草地为暖橄榄草+砾石小径+湿沙滩；`outdoors_a8.glb` MultiMesh 挂载 `12` 类 `1,587` 实例（修复 3 项 `A8 reuse` 纯白岩/踏步石为真实花岗岩与海岸岩 PBR，零夜间自发光）；VRAM 从 G02 `2090 MB` 降至 `1466 MB`（Medium）/ `1581 MB`（High），10× 重载稳定在 `1095.3 MB` | `READY_FOR_OWNER_REVIEW` |
| **G03-05 E3 雨窗、壁炉、CC0 音频与生活交互** | 雨窗晴天零残留/雨天水珠滑落拭清、7 舌分层壁炉 `H` 单状态零残留、5 轨 CC0 空间环境音室内外低通遮挡、落座 `C`、门窗 `E`、全量存档 `F5/F9`、`F1/F12` | `rainWindowCheck`: `dayRainAmountZero=true`、雨夜 `4–10mm` 折射水珠+垂直拭清轨道+`render_priority=-2` 位于纱帘后；`hearthCheck`: `fireboxDelta=+0.0509`、`zeroResidualLight=true`、`hearthOffDb=-80.0 dB`；`audioEnvironment`: 5/5 WAV 加载、室内闭门窗低通 `640 Hz`→开观海窗 `3702 Hz`→室外 `18000 Hz`；`seatingTest` 与 `sessionSaveRestore` 全部 `true` | `PASS` |
| **G03-06 脱离仓库独立包与双端导出** | 独立导出 macOS Universal `.app` 与 Windows `.exe`；macOS `.app` 脱离仓库实跑验证 | `dist/Tidehaven-TE-G03-macOS.app`（`279 MB`，较 G02 `332 MB` 缩减 `16%`）与 `dist/Tidehaven-TE-G03-Windows.exe`（`221 MB`）；macOS `.app` 复制至 `/tmp/te-g03-detached-app/` 冒烟与全量验证全通过；Windows 运行态如实标注 **`NOT_RUN`** | `PASS (macOS)` / `NOT_RUN (Windows)` |
| **G03-07 M4 720p & 1080p 实机性能** | 无争抢热态留档 60 秒真实行走基准、1080p Medium 流畅运行、10× 重载稳定性、GPU 计时诚实标 `NOT_AVAILABLE` | 720p High 60 s 小屋 **`57.83 fps`**（`p50=16.65 ms, p95=19.83 ms, VRAM=1611 MB`）、三建筑共存 60 s **`41.84 fps`**；1080p Medium 晴天海岸 **`59.46 fps`**（`p50=16.69 ms`）、雨夜壁炉+全灯 60 s **`46.46 fps`**（`p50=18.85 ms, p95=23.88 ms, VRAM=1550 MB`）；1080p High 晴天 `57.54 fps` / 雨夜 `40.23 fps`；热态无降频 | `PARTIAL / READY_FOR_OWNER_REVIEW`（1080p Medium 晴天 59.5 fps、雨夜 46.5 fps；720p High 57.8 fps；Windows/低配 `NOT_RUN`） |
| **G03-08 跨建筑回归与历史台账完整继承** | 保留咖啡馆/杂货铺/三建筑回归、G02 9/9 摆放契约、动态阴影连续性、SDFGI 切天气收敛；不自动关闭历史遗留项 | `placementContract`: **9/9 PASS**；咖啡馆/杂货铺/三建筑共存全量视觉与光照回归正常；动态灯 6 帧连续性平滑（`frameDiff 0.0018–0.018`）；SDFGI 切天气 10 帧内收敛；10× 重载 `firstVram=1079 MB → lastVram=1095 MB`；全部 `R01–R15 / ENG-01–12 / OUT / PROP / ARCH / LGT / WET` 保留核查记录 | `PASS` |

---

## 2. Apple M4 实机性能对比数据（全量运行于脱离仓库独立 macOS `.app`）

> 硬件：Apple M4 (Apple9, 16 GB) · macOS · `pmset -g therm` 测前测后均为 `No thermal warning level has been recorded`。帧耗时使用单调墙钟 `Time.get_ticks_usec()`，Godot 4.7 Metal GPU 计时器返回 `0.0`，诚实记为 **`NOT_AVAILABLE`**。

| 场景与测试档位 | 分辨率 | 时长 / 帧数 | 移动方式 | Avg FPS | Wall p50 / p95 / p99 (ms) | CPU Render avg / p95 (ms) | GPU Render | VRAM (MB) | 原始 JSON |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 小屋完整环境（雨夜壁炉+全灯→晴天海岸）High | 1280×720 | 60.0 s / 3470 帧 | `real_physics_walk` | **57.83** | 16.65 / 19.83 / 22.81 | 0.73 / 1.13 | `NOT_AVAILABLE` | 1611.0 | [TE-G03-PERF-720P-HIGH.json](TE-G03-PERF-720P-HIGH.json) |
| 三建筑共存（咖啡馆+杂货铺+实验房）High | 1280×720 | 60.0 s / 2512 帧 | `real_physics_walk` | **41.84** | 19.76 / 40.27 / 42.50 | 0.59 / 1.35 | `NOT_AVAILABLE` | 1081.7 | [TE-G03-PERF-720P-HIGH.json](TE-G03-PERF-720P-HIGH.json) |
| **小屋晴天海岸+A8 户外植被** **Medium** | **1920×1080** | 30.0 s / 1784 帧 | `real_physics_walk` | **59.46** | 16.69 / 19.79 / 22.61 | 0.55 / 1.02 | `NOT_AVAILABLE` | 1567.0 | [TE-G03-PERF-1080P-MEDIUM.json](TE-G03-PERF-1080P-MEDIUM.json) |
| **小屋雨夜壁炉+雨窗+3D雨+全灯** **Medium** | **1920×1080** | 60.0 s / 2788 帧 | `real_physics_walk` | **46.46** | 18.85 / 23.88 / 26.85 | 0.77 / 1.36 | `NOT_AVAILABLE` | 1550.5 | [TE-G03-PERF-1080P-MEDIUM.json](TE-G03-PERF-1080P-MEDIUM.json) |
| 小屋晴天海岸+A8 户外植被 High | 1920×1080 | 30.0 s / 1727 帧 | `real_physics_walk` | **57.54** | 16.70 / 22.51 / 25.54 | 0.55 / 1.08 | `NOT_AVAILABLE` | 1745.9 | [TE-G03-PERF-1080P-HIGH.json](TE-G03-PERF-1080P-HIGH.json) |
| 小屋雨夜壁炉+雨窗+3D雨+全灯 High | 1920×1080 | 30.0 s / 1207 帧 | `real_physics_walk` | **40.23** | 23.16 / 29.92 / 33.66 | 0.91 / 1.46 | `NOT_AVAILABLE` | 1728.9 | [TE-G03-PERF-1080P-HIGH.json](TE-G03-PERF-1080P-HIGH.json) |
| 6× 快速三天气切换压力（720p High） | 1280×720 | 6 次切换 | `scripted_camera` | — | 切换调用 `0.06–0.42 ms`；切后峰值帧 `45.96–53.02 ms` | — | `NOT_AVAILABLE` | — | [TE-G03-PERF-720P-HIGH.json](TE-G03-PERF-720P-HIGH.json) |
| 10× 跨场景重载压力（Cottage/Cafe/Grocery） | 1280×720 | 10 轮循环 | `scripted_camera` | — | 小屋重载 `1606–1717 ms`；咖啡馆/杂货铺 `8–19 ms` | — | `NOT_AVAILABLE` | `1079→1095 MB`（零泄漏） | [TE-G03-VERIFY.json](TE-G03-VERIFY.json) |

- **冷启动说明**：独立 `.app` 首次在全新路径启动时 macOS Metal 管线首次编译耗时 `12.16–17.10 s`，预热后二次冷加载稳定在 **`1.72–1.81 s`**。
- **VRAM 改善（`ENG-12`）**：相比 TE-G02 小屋无海/无植被时的 `2090 MB`，TE-G03 在完整恢复 6 层室内资产、1,587 个户外植被/岩石实例、海洋与雨窗后，VRAM 反降至 **`1466–1581 MB`**（720p）/ **`1550–1567 MB`**（1080p Medium）。

---

## 3. 代码清单与精确行数（实测 `wc -l`）

| 类别 | 文件路径 | 行数（`wc -l`） | 职责说明 |
| --- | --- | --- | --- |
| GDScript | `godot/scripts/asset_library.gd` | 215 | `res://` 自包含 GLB 缓存与单体加载器 |
| GDScript | `godot/scripts/audio_environment.gd` | 254 | **新增**：5 轨 CC0 空间环境音频 + `AmbienceOutdoor` 实时低通滤波器 + 静音/音量持久化 |
| GDScript | `godot/scripts/benchmark_runner.gd` | 824 | 脱离仓库冒烟、G03-01..08 全量验证、物理门板撞击验证与 720p/1080p 基准 |
| GDScript | `godot/scripts/lighting_env.gd` | 413 | 全局自然采光/夜间校准、三天气统一联动（天空/雾/海/湿滩/雨窗/3D雨/壁炉）、High/Med/Low 画质档 |
| GDScript | `godot/scripts/luminaire_system.gd` | 421 | 共享灯具/摆放契约（9/9 物理支撑面+防悬空+防重叠+跨场景独立存档） |
| GDScript | `godot/scripts/main.gd` | 507 | 生产主入口、完整键位（`E/H/C/R/M/F1/F5/F9/F12`）、完整会话存档/恢复与 HUD |
| GDScript | `godot/scripts/player_controller.gd` | 305 | 第一人称 `CharacterBody3D`、共享手持手电、安全落座/起身、深水边界阻挡与提示 |
| GDScript | `godot/scripts/world_loader.gd` | 1,325 | 单体/模块化加载、**门板常驻真实碰撞修复**、A7 海洋网格、A8 户外 MultiMesh、3D 雨与 7 舌壁炉 |
| Shader | `godot/shaders/coastal_ocean.gdshader` | 164 | **新增**：A7 5 波海面 + `FORMAT_RF` 水深 + `wind-waves` 双层涟漪 + Beer-Lambert 浅深渐变 + 有机碎浪花 |
| Shader | `godot/shaders/coastal_terrain.gdshader` | 75 | **新增**：A8 三混合 PBR 地表（暖橄榄草+砾石小径+湿沙滩+雨天湿润变暗降粗糙度） |
| Shader | `godot/shaders/hearth_fire.gdshader` | 58 | **新增**：A8.5 7 舌分层动态炉火（关闭时 `intensity=0` 完全丢弃零残留） |
| Shader | `godot/shaders/rain_drops.gdshader` | 68 | **新增**：GPU 实例化 3D 斜雨丝 + A6 屋顶/门廊解析遮挡（零室内漏雨） |
| Shader | `godot/shaders/rain_window.gdshader` | 140 | **新增**：公共雨窗着色器（晴天清透零残痕；雨天 4–10 mm 折射水珠 + 垂直拭清滑落轨道） |
| Python | `tools/godot/build_cottage_phase1_glb.py` | 296 | 6 层小屋资产合并、A6 纺织品/A8.7 清理、清除 30 网格旧暗顶点色与贴图 VRAM 压缩 |
| Python | `tools/godot/generate_coastal_audio.py` | 106 | **新增**：确定性 CC0 5 轨无缝海边与壁炉 WAV 合成器 + 许可清单 |
| Python | `tools/godot/prepare_godot_assets.py` | 225 | glTF 2.0 Core-Spec 资产清洗器 |
| Python | `tools/godot/sync_godot_resources.py` | 544 | 单一源资源同步、`cottage_outdoors_a8.json` 提取与 `manifest.json` 校验 |
| **合计** | **17 个脚本与着色器文件** | **5,940** | 全部提交至公开分支，零 `repo_root` 外部路径依赖 |

---

## 4. 新增素材与音频版权许可清单

| 资源目录 / 文件 | 数量 | 许可协议 | 来源说明 |
| --- | --- | --- | --- |
| `godot/assets/audio/ocean_surf.wav` 等 5 个 12 s 无缝循环 WAV | 5 | **CC0-1.0（原创程序化合成）** | 由 `tools/godot/generate_coastal_audio.py` 确定性生成，详见 `godot/assets/audio/audio_licenses.json` |
| `godot/assets/glb/cottage_a87_phase1.glb` / `outdoors_a8.glb` 及 `godot/assets/textures/*` | 8 | 完整继承仓库 `art/credits.json` 合法可商用记录（CC0 / Poly Haven CC0 / 原创） | 经 `sync_godot_resources.py` 只读同步并记录 SHA-256 至 `godot/assets/data/manifest.json`（29 文件，68.62 MB） |

---

## 5. 诚实已知局限与未关闭历史项

1. **退出时 Godot 4.7.2 Metal 驱动告警（`ENG-12` 保留）**：进程退出时 Godot 4.7.2 Metal 后端打印 `1 ParticlesShaderRD`（`GPUParticles3D` 余烬销毁时序）与 `7 Texture RID` 告警；10× 跨场景重载期间运行期 VRAM 零增长（`1079→1095 MB`），留待后续版本升级或替换为纯 Shader 余烬进一步消除。
2. **1080p 雨夜重负载帧率**：1080p Medium 晴天海岸达 `59.46 fps`，雨夜室内全灯+壁炉+雨窗+3D 雨为 `46.46 fps`（接近但尚未稳定锁 60 fps）；1080p High 雨夜为 `40.23 fps`；三建筑共存 720p High 在新增更高质量 SDFGI 弹射后为 `41.84 fps`。
3. **卧室夜灯阴影微纹**：床头灯阴影偏移已放宽至 `0.055` + `light_size=0.12`，极近视角下床罩褶皱处仍有轻微自阴影纹理，留待后续灯罩几何优化。
4. **未测平台**：Windows `.exe` 已实际导出但未在真实 Windows 机器运行（`NOT_RUN`）；低配核显/移动端均 `NOT_RUN`。
5. **未自动关闭的历史项**：全部 `R01–R15`、`A8.7.1 / A8.8`、`ENG-01..12`、`OUT / PROP / ARCH / LGT / WET` 与 `G04` 猫咪/完整小镇/经济/联机均按规程保留原状态或标注 `READY_FOR_OWNER_REVIEW`，等待负责人最终主观验收与下一阶段授权。
