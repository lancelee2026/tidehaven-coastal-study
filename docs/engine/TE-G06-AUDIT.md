# TE-G06 审计报告 · 正式产品品质收口与 Web 最小烘焙验证

- **任务代号**：`TE-G06`（分支 `te-g06/product-quality`，独立工作树 `/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G06`）
- **开发基线**：TE-G05（本地 `54d66cd4a7abe69494e7434103ff9d5e4f7cdb13` / 公开 `4a59024102dab924f63bc23446baa8f91e041b8c`；冻结工作树 `HS09-TE-G05`、`HS09-TE-G04`、`HS09-TE-G03`、`HS09-TE-G02`、`HS09-TE-G01` 及端口 `4207–4215` 与 `web/` 均原样保留零改动）
- **预登记基线**：[`docs/engine/TE-G06-PREREGISTRATION.md`](TE-G06-PREREGISTRATION.md)（先于代码修改提交于 `cb90c13`）
- **引擎与硬件**：Godot `4.7.2-stable (official)` · 原生桌面 `Forward+ (Metal 4.0)` · W1 Web `Compatibility (WebGL2 single-threaded)` · Apple M4 (`Apple9`, macOS) · Google Chrome `158.0.8127.89`
- **阶段结论**：**`READY_FOR_OWNER_REVIEW`（整体 `G1 / G2 / G3` 维持 `PARTIAL`；W1 裁决 `WEB_ROOM_CANDIDATE`；最终主观审美、猫咪蜷缩真睡资产采购及自主商业发行路径拍板均归负责人；未启动 `G07`、完整小镇、NPC 对话/任务、联机、真实支付或对外 Cloudflare 公网部署）**

---

## 1. 门禁验收总览（严格按预登记与脱离仓库 `.app` / 真机 Chrome 实测）

| 门禁 | 结论 | 核心实测证据与诚实边界 |
| --- | --- | --- |
| **W1-01** 真机 Chrome WebGL2 原生 `LightmapGI` 烘焙与 A/B/C 同条件对照 | **PASS (`WEB_ROOM_CANDIDATE`)** | 在隔离工程 `experiments/w1-web-lightmap/` 用官方 Godot 4.7.2 `EditorScenePostImport` 生成 `425` 个静态网格 UV2，桌面 Editor Metal GPU 真实烘焙 `w1_day.lmbake` (`43.39 s`) 与 `w1_night.lmbake` (`19.75 s`)，零删减室内遮挡体；真机 Chrome 158 WebGL2（`127.0.0.1:4216`）完整完成 A/B/C 三组对照、动态台灯移动照明、`IndexedDB` 刷新恢复与生产 QA 桥隔离验证（`qaEnabledFlag=false, qaCmdExposed=false`）。详阅 [`TE-G06-W1-WEB-LIGHTMAP.md`](TE-G06-W1-WEB-LIGHTMAP.md) 与 [`TE-G06-W1-WEB-DATA.json`](TE-G06-W1-WEB-DATA.json)。 |
| **W1-02** Web 包体、加载、60s 性能与自主发行边界 | **PASS (带边界)** | 总 gzip 传输 **`74.88 MiB <= 80 MiB`**（`index.pck` 磁盘 `109.76 MiB` / gzip `65.15 MiB`，单文件仍超 Cloudflare Pages `25 MiB` 上限，需经 Cloudflare R2 分发）；本地冷启 **`4.89 s`**、20 Mbps 限速冷启 **`33.31 s <= 45 s`**、二次热启 **`1.82 s`**；Chrome 158 60 s 真实 CDP 键鼠操作 **`60.01 fps`**（`wallMs p95=18.3 ms, p99=18.6 ms, max=20.7 ms, VRAM=152.3 MB, consoleErrors=[]`）、60 s 白天脚本 **`60.00 fps`**、30 s 夜间动态灯 **`60.01 fps`**。诚实说明：仅单房间验证不外推完整游戏、昼夜切换贴图顿挫 `3.59 s`、白墙存在轻度 UV2 纹素斜纹、未加密 `.pck` 具 BlenderKit 提取风险、Safari/Windows/移动 `NOT_RUN`。**不擅自将 Web 定义为“只能免费试玩”，同时明确短时下载链接 ≠ 客户端激活/DRM。** |
| **G06-01** 等价兑换精确子集求与原子事务回滚 | **PASS (7/7)** | [`TE-G06-VERIFY.json`](TE-G06-VERIFY.json)：`inventory_system.gd` 改用受限精确子集求，仅持 3 枚价值 2 海螺兑换奇数价 5 严格返回 `EXACT_CHANGE_UNAVAILABLE` 且零扣减；混合面额（价值 7）精确扣除 5 剩余 2；余额不足、奖励堆叠满、发放失败、摆放生成失败、回收满格全部原子回滚（7/7 PASS）。 |
| **G06-02** 原子事务存档、失败注入与真实 3 进程退出重开恢复 | **PASS (10/10 + 3/3 进程)** | [`TE-G06-VERIFY.json`](TE-G06-VERIFY.json)（10/10 失败注入 PASS：`.tmp` 写失败/校验失败/重命名失败绝不报告成功且完好保留旧主档；成功提交前才将已校验旧主档晋升 `.bak`；非法 schema/负数/重复 instanceId 拒绝；无备份损坏标记 `unrecoverable=true` 且不覆盖原档；v1 迁移保留原档与 `.v1.bak`）+ [`TE-G06-SAVE-RECOVERY-TEST.json`](TE-G06-SAVE-RECOVERY-TEST.json)（**真实 3 次独立 OS 进程退出重开**：进程 1 杂货铺存状态 A → 进程 2 验证恢复并存状态 B 晋升 `.bak` → 外部截断破坏主档 B → 进程 3 自动从 `.bak` 恢复真实状态 A 的杂货铺场景、4 贝壳值、小屋猫位 `delta=0.0 m`、壁炉开与门开态，`allStepsPass = true`）。 |
| **G06-03** 跨场景完整状态持久、物理遮挡交互、真实键鼠实操与生产隔离 | **PASS (7/7 + 9/9 实操)** | [`TE-G06-VERIFY.json`](TE-G06-VERIFY.json)：`world_states` 跨场景持久保存小屋猫咪/壁炉/门状态（切往杂货铺再返回 `crossSceneCatDeltaM = 0.0`）；拾取与交互区启用真实 3D 物理射线遮挡 + 严格前向视锥（隔墙/背后均拒交互）；生产版默认无开发 HUD 与 QA 桥。**额外发现并修复 P0 实机缺陷**：真实键鼠实操测试暴露 `world_loader.gd:1178` 曾对 `coastal_entry_bay` 误附整块 AABB 实心碰撞盒（封死杂货铺与咖啡馆敞开门洞），已移除重复 AABB 仅保留精确门框 `WallColliders` 与活动门扇 `DoorLeafCollider`，真实 WASD 玩家畅通进出杂货铺！[`TE-G06-VIDEO-META.json`](TE-G06-VIDEO-META.json) 与 [`TE-G06-PERF-REAL-INPUT.json`](TE-G06-PERF-REAL-INPUT.json) 均实测 **`allCoreRealInputPass = true`**（9/9 全链路真实键鼠通过）。 |
| **G06-04** 猫咪表现收口与合法真实猫声替换 | **PARTIAL / READY_FOR_OWNER_REVIEW** | 检索开源合法写实带骨骼猫资产，免费 CC0 均偏低模卡通风、写实四足蜷缩真睡包为付费（未获支出授权，不擅自购买）。本轮务实收口：(1) 运行时全面下线扭曲扑击态 `sleep`/`rest`，改用经过接地验证的自然贴地静坐 `sit`（降速平静呼吸），消除画面低视角扭曲/悬浮缺陷；(2) **诚实保留“真实蜷缩睡眠动画”为未解决项 (`OPEN`，见 `TE-G04-CAT`)**；(3) 升级眼角膜清漆高光与毛发暖轮廓提亮；(4) 弃用程序合成猫叫，替换为经核验的 **Wikimedia Commons Public Domain / CC0 真实猫录音**（`cat_purr.wav` / `cat_chirp.wav` + 试听样带 [`handoff/audio/te-g06-natural-cat-audio-sample.mp3`](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/audio/te-g06-natural-cat-audio-sample.mp3) + `cat_audio_licenses.json` v2.0.0）。 |
| **G06-05** 正式美术资产、环境、字体与室内光影打磨 | **PARTIAL / READY_FOR_OWNER_REVIEW** | (1) 嵌入合法 **SIL OFL 1.1 `NotoSansSC-Regular.otf`**（+ `OFL.txt`），彻底解决 2D UI 与 3D `Label3D` 的“杂”字及其他中文字形缺失；(2) 新增 `coastal_sky.gdshader`（柔和流动海边云层 + 海天衔接）、升级 `coastal_terrain.gdshader`（多尺度草丛/干草/岸岩过渡）；(3) Blender 原创精雕 CC0 道具包 `godot/assets/glb/coastal_forage_props.glb`（11 肋纹扇贝、4 旋螺旋海螺、海磨玻璃、杂货铺三层陈列货架、板条木箱、草编篮、药瓶组）；(4) 升级 `rain_window.gdshader`（第三层重水痕滑落）与 `hearth_fire.gdshader`（上飘火星颗粒 + 关闭零残光）；(5) 校准 `lighting_env.gd` 消除客厅地面直射高光过曝并保持卧室无灯日光 `0.3686 >= 0.30`。全部同镜头前后对比与无拼图单帧原图见 [`handoff/screenshots/te-g06/INDEX.md`](../../handoff/screenshots/te-g06/INDEX.md)。 |
| **G06-06** 正式产品 UI、无干扰基准压测、全量回归与可追踪独立包 | **PASS (macOS) / Windows `NOT_RUN`** | 正式海边主菜单/暂停菜单（画质/音量/可关闭轻引导开关，零任务/零打卡/零调试字样）；Apple M4 无并发占用 60 s 同条件基准全部达标，G04/G05 全部历史回归 100% 通过；导出脱离仓库可运行的 `macOS .app`（`289 MB`）与 `Windows .exe`（`231 MB`，运行态 `NOT_RUN`），附完整 SHA-256 与许可清册。 |

---

## 2. 真实键鼠实操录屏与无干扰性能对比（脱离源码仓库独立 `.app`，Apple M4）

- **测试条件**：全部性能采集均在脱离仓库路径 `/tmp/te-g06-detached-app/Tidehaven-TE-G06-macOS.app` 独占运行，使用 `caffeinate -d -i` 防休眠，前后均通过 `pmset -g therm` 确认零降频（`CPU_Speed_Limit = 100`）；使用单调时钟 `Time.get_ticks_usec()` 计墙钟帧耗时；Godot 4.7.2 Metal GPU timer 持续返回 `0.0`，诚实标注 `gpuRenderMs = NOT_AVAILABLE`。

| 场景 / 档位 | 输入方式 | 时长 | 平均 FPS | `wallMs` p50 / p95 / p99 | Draw Calls 均值 | VRAM (MB) | 对比 G05 p95 变化 | 原始数据 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **1080p Medium · 白天海岸（Cat ON）** | 物理行走（同 G05） | 60.0 s | **57.94 fps** | `16.84 / 19.38 / 22.84 ms` | 1,279 | 1,691.5 | `+4.0%` (`18.64 → 19.38`) | [`TE-G06-PERF-1080P-MED-CAT-ON.json`](TE-G06-PERF-1080P-MED-CAT-ON.json) |
| **1080p Medium · 雨夜壁炉全灯（Cat ON）** | 物理行走（同 G05） | 60.0 s | **53.46 fps** (`>= 45`) | `18.30 / 20.92 / 24.44 ms` | 1,937 | 1,731.0 | `+10.0%` (`19.02 → 20.92`，云天/火星/三层雨窗+精雕拾物开销，仍在 `>= 45 fps` 门禁内) | [`TE-G06-PERF-1080P-MED-CAT-ON.json`](TE-G06-PERF-1080P-MED-CAT-ON.json) |
| **720p High · 白天海岸（Cat ON）** | 物理行走（同 G05） | 60.0 s | **57.92 fps** | `16.92 / 20.08 / 23.02 ms` | 1,281 | 1,731.1 | `+8.7%` (`18.48 → 20.08`) | [`TE-G06-PERF-720P-HIGH-CAT-ON.json`](TE-G06-PERF-720P-HIGH-CAT-ON.json) |
| **720p High · 雨夜壁炉全灯（Cat ON）** | 物理行走（同 G05） | 60.0 s | **59.70 fps** | `16.70 / 18.44 / 21.14 ms` | 1,936 | 1,774.4 | `+5.3%` (`17.52 → 18.44`) | [`TE-G06-PERF-720P-HIGH-CAT-ON.json`](TE-G06-PERF-720P-HIGH-CAT-ON.json) |
| **720p Medium · 真实键鼠全流程（跨场+拾荒+兑换+摆放+夜游）** | **真实 `InputEventKey / MouseMotion`** | 60.18 s | **58.12 fps** | `16.70 / 19.66 / 24.34 ms`（含同步切场单帧峰值 `1621.54 ms`） | 857 | 1,675.7 | 新增 G06 真实操作基准（`allCoreRealInputPass = true`） | [`TE-G06-PERF-REAL-INPUT.json`](TE-G06-PERF-REAL-INPUT.json) |
| **W1 Chrome 158 WebGL2 · 客厅真烘焙 LightmapGI（白天）** | **真实 CDP 键鼠** | 60.0 s | **60.01 fps** | `16.7 / 18.3 / 18.6 ms` | 1,196 | 152.3 (Web) | 对比 W0 (`38.78 fps, p95=57.6 ms`) 大幅改善 | [`TE-G06-W1-WEB-DATA.json`](TE-G06-W1-WEB-DATA.json) |

### 历史全量回归结果（脱离仓库 `.app` 实测）

- **独立冒烟** ([`TE-G06-STANDALONE-SMOKE.json`](TE-G06-STANDALONE-SMOKE.json))：`coldLoadTimeMs = 1741 ms`, `catLoaded = true (9 anims)`, `catPosDeltaAfterReloadM = 0.0`, `sessionSaved/Loaded = true`, `selfContainedResOnly = true`。
- **G05 生活闭环回归** ([`TE-G06-G05-REGRESSION.json`](TE-G06-G05-REGRESSION.json))：3/3 连续生活闭环 PASS、猫咪 P0 检查全 PASS、6× 天气切换长尾 `p95 = 27.54–34.62 ms / max = 29.20–63.08 ms`。
- **G04 完整回归** ([`TE-G06-G04-REGRESSION.json`](TE-G06-G04-REGRESSION.json))：`catInteractions` **12/12 PASS**、`placementContract` **9/9 PASS**、门状态联动导航全 PASS、卧室白天全关灯 `0.3686 >= 0.30` / 客厅 `0.4097`、壁炉关零残光 `zeroResidualLight = true`、G03 音频/门碰撞全 PASS、咖啡馆跨建筑零改码猫复用 PASS、**30 次三场景重载压测**（`VRAM 1237.8 → 1238.2 MB`, `+0.4 MB` 稳定零泄漏）。注：10 分钟连续压测（600 s）原始证据沿用冻结 G04 `TE-G04-SOAK-10MIN.json`（G06 未改动导航寻路核心，并新验证 30 次重载与 5×60 s 长稳运行）。
- **三建筑共存 (`coexist`) 范围说明**：`coexist` 为模块化建筑共存测试（咖啡馆 + 杂货铺 + Lab），海边小屋（`cottage`）通过显式路牌场景切换与杂货铺互通，不宣称全场景无缝开放世界流式加载。

---

## 3. 代码规模、独立包清单（SHA-256）与新增资产许可台账

### Godot 源码行数（`wc -l`，共 `9,415` 行）
- `godot/scripts/`（15 个脚本，共 `8,792` 行）：`main.gd` (1372), `world_loader.gd` (1491), `benchmark_runner.gd` (837), `cat_companion.gd` (726), `g06_verify_runner.gd` (679), `g05_verify_runner.gd` (514), `lighting_env.gd` (490), `life_loop_ui.gd` (472), `luminaire_system.gd` (461), `shore_foraging.gd` (403), `inventory_system.gd` (343), `player_controller.gd` (307), `audio_environment.gd` (254), `c0_ablation.gd` (228), `asset_library.gd` (215)。
- `godot/shaders/`（6 个 Shader，共 `623` 行）：`coastal_ocean.gdshader` (164), `rain_window.gdshader` (141), `coastal_terrain.gdshader` (107), `coastal_sky.gdshader` (80), `rain_drops.gdshader` (68), `hearth_fire.gdshader` (63)。

### 构建与交付产物清单（SHA-256）

| 产物 | 位置（本地 `dist/` 不入公开仓） | 大小 | SHA-256 | 运行态验证 |
| --- | --- | --- | --- | --- |
| macOS 独立原生包 | `dist/Tidehaven-TE-G06-macOS.app` (`.pck`) | 289 MB | `99332f2f6324ed74e655117b8bebb70fa65fed329e9a9ab93c3cc13661730ff6` | **VERIFIED**（脱离仓库实测全项通过） |
| Windows 独立原生包 | `dist/Tidehaven-TE-G06-Windows.exe` | 231 MB | `eb22730d1602f0b8decbd1fd5441542e5da8fa62300f79bf205bcac767dbe267` | **`NOT_RUN`**（导出成功，无 Windows 实机） |
| W1 Web 生产包 | `dist/web-te-g06-w1-prod/` (`index.pck`) | 148 MB (gz 74.88 MiB) | `35e0dea6882c2d822b9e818b6ea573584dabc98dc576d44252ca7ed830892554` | **VERIFIED on Chrome 158 macOS**；Safari/Win/Mobile `NOT_RUN` |
| 真实键鼠操作录屏 | `handoff/videos/te-g06-real-input-life-loop.mp4` | 6.3 MB | `b36980436bb8b70ef81b01761799f8d3330822975be8c864b7ba8e8415672958` | 279 帧 @ 15 fps + 海浪与真实猫声混音 |
| 真实猫声试听样带 | `handoff/audio/te-g06-natural-cat-audio-sample.mp3` | 143 KB | `3e9e4f984c8b5782f5dd4f71ccfda4bd2b584e2661a6f39370e7603d295c073f` | Wikimedia Commons PD/CC0 原始录音转制 |

### G06 新增/替换资产许可清册

| 资产 | 路径 | 来源与许可 | SHA-256 | 公开仓策略 |
| --- | --- | --- | --- | --- |
| 简体中文字体 | `godot/assets/fonts/NotoSansSC-Regular.otf` (+ `OFL.txt`) | Google Fonts Noto Sans SC · **SIL Open Font License 1.1** | `faa6c9df652116dde789d351359f3d7e5d2285a2b2a1f04a2d7244df706d5ea9` | 随仓公开 |
| 海岸拾物与杂货铺陈列精雕 GLB | `godot/assets/glb/coastal_forage_props.glb`（由 `tools/godot/build_g06_coastal_props.py` 生成） | 本项目原创 Blender 建模与 PBR 烘焙 · **CC0-1.0** | `488319fe18dc3253ebd323d1ec280e38626efc1cfdf6a818af6c4c03235f0503` | 随仓公开 |
| 真实猫咪呼噜录音 | `godot/assets/audio/cat_purr.wav` | Wikimedia Commons `File:Purring_cat_bertie.ogg` · **Public Domain** | `b68e3623aaa271e90b5649907fa8314145d49210b9fce0dae13d8e59076c6059` | 随仓公开（详阅 `cat_audio_licenses.json`） |
| 真实猫咪轻叫录音 | `godot/assets/audio/cat_chirp.wav` | Wikimedia Commons `File:Meow_of_a_Siamese_cat_-_freemaster2.wav` · **CC0 1.0** | `88d07fe1b1e70a787276d6089502593ae3f7ec512823478924a243d873484070` | 随仓公开（详阅 `cat_audio_licenses.json`） |
| 写实狸花猫 3D 模型（沿用 G04） | 本地 `godot/assets/glb/cat_domestic_tabby.glb` | BlenderKit Royalty-Free（仅限集成在游戏包内分发，禁止公开分发原始网格） | 见 `cat_license_manifest.json` | **严格隔离不入公开仓（HTTP 404 校验）** |

---

## 4. 诚实保留局限与未关闭历史事项

1. **猫咪真实蜷缩睡眠姿态 (`TE-G04-CAT`)**：G06 运行时已下线扭曲扑击态 `sleep`/`rest` 改为贴地静坐，避免了低视角失真，但**未引入新的写实蜷缩真睡骨骼动画**，诚实保留 `OPEN` 待负责人审批商用动画预算或定制。
2. **卧室墙脚微弱接缝与光影美学签收**：卧室高背光底板贴合处存在轻微细线接缝（源于历史 A8.7 小屋原网格）及最终光影冷暖主观审美，仍维持 `READY_FOR_OWNER_REVIEW`。
3. **跨平台与硬件边界**：Windows 运行态、Safari / Firefox、中低配核显、移动端及 Apple Metal GPU 硬件计时器均仍为 `NOT_RUN` / `NOT_AVAILABLE`；Godot 4.7.2 Metal 进程退出时底层 `7 RIDs of type "Texture"` + `1 ParticlesShaderRD` 退出告警延续记录在 `ENG-12`。
4. **W1 Web 路线边界**：`WEB_ROOM_CANDIDATE` 仅代表单房间离线烘焙在桌面 Chrome WebGL2 上可实现 `60 fps` 与可用间接光，尚未验证完整多场景、Safari/移动兼容性及 CC0 猫替身，且 `index.pck` (`65.15 MiB` gzip) 需通过 R2 提供下载并严防 BlenderKit 资产裸露。
5. **所有既有历史质量待办原样保留**：`OUT-01..05`、`PROP-01..15`、`ARCH-01..03`、`LGT-01..04`、`WET-01`、`ENG-01..13`、`GTM-OPT`、`TE-G03-ART`、`TE-G04-CAT`、`W0-WEB`、`TE-G05-LOOP` 均在 [`art/QUALITY_BACKLOG.md`](../../art/QUALITY_BACKLOG.md) 中保留历史记录与显式状态，不静默清空。
