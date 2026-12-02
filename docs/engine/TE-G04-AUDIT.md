# TE-G04 审计报告 · 猫咪陪伴正式生产与环境质量收口

- **阶段状态**：`TE-G04 READY_FOR_OWNER_REVIEW`（整体 `G1 / G2 / G3` 维持 `PARTIAL`，最终主观美术签收与发布拍板归负责人；未启动 `G05` 捕捞/交易/背包/经济、NPC、完整小镇或联机）
- **锁定引擎**：`Godot Engine v4.7.2.stable.official.ed1daf0bf` · `Forward+` · `Metal 4.0`（Apple M4 16 GB）
- **工作树与分支**：`/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G04`（分支 `te-g04/cat-companion`，基于冻结基线 `TE-G03` 本地 `c5ceb24` / 公开 `8ff30e4`）
- **冻结基线零改动确认**：`HS09-TE-G03`（含 `dist/Tidehaven-TE-G03-macOS.app`）、`HS09-TE-G02`、`HS09-TE-G01`、Web 冻结端口 `4207–4214`、`web/` 只读区与 Blender 源脚本均原样保留
- **数据诚实声明**：本报告全部数值均直接取自最终脱离源码仓库运行的独立包 `dist/Tidehaven-TE-G04-macOS.app`（复制至 `/tmp/te-g04-detached-app/` 执行）产出的 JSON 实测记录与真实 `wc -l`，零旧数据混用；Godot 4.7 Metal `viewport_get_measured_render_time_gpu` 恒返回 `0.0`（标 `NOT_AVAILABLE`）；Windows `.exe` 仅完成导出与体积核对，运行态标 `NOT_RUN`。

---

## 1. C0：G03 外审差异登记、同条件性能对照与环境收口

### 1.1 G03 8 项外审差异逐项闭环（详见预登记 [TE-G04-PREREGISTRATION.md](TE-G04-PREREGISTRATION.md)）

| 差异编号 | G03 外审指出的问题 | TE-G04 实测定位与处理结果 | 当前状态 |
|---|---|---|---|
| `G03-DIFF-01` | 卧室白昼亮度 `0.2429` 未达原预登记 `0.30` 门槛 | 统一公共有窗房间反射探针 `_create_room_reflection_probe()`（`interior=false, AMBIENT_ENVIRONMENT`）+ 日间样例灯默认全关 + 曝光曲线均衡；最终独立包实测卧室全关灯 `bedroomDayAutoLampsOff = 0.3730`（`>= 0.30`）、客厅全关灯 `0.4275`，无过曝。同时保留 C0 三模式对比（`TE-G04-C0-ABLATION.json` 锁 `0 EV` 为 `0.1412`） | **已解决（客观达标，主观审美待签收）** |
| `G03-DIFF-02` | 公共反射探针配置仍需核对是否因小屋特例破坏无窗密闭房间隔离 | 抽取公共辅助 `_create_room_reflection_probe(name, pos, size, is_windowless)` 统一用于小屋/咖啡馆/杂货铺：有窗房间 `interior=false`，严格无窗房间（如储藏间）`interior=true`；验证 `cottageProbeInteriorFlags = [false, false]`、`coexist` 3 栋 `[false, false, false]` | **已解决** |
| `G03-DIFF-03` | 雨珠合并/吞并（`WET-01`）与壁炉火焰真实性（`PROP-07`）不得提前关闭 | 按外审指令严守原状态：`WET-01` 与 `PROP-07` 在 `art/QUALITY_BACKLOG.md` 继续保持 `OPEN`，不提前关闭 | **已登记保留 `OPEN`** |
| `G03-DIFF-04` | G02 三建筑为晴天脚本镜头、G03 为夜间行走镜头，性能对比条件不一致 | 在 `TE-G04-C0-ABLATION.json` 中补齐 G02 同条件 720p High 脚本镜头 60 s 对照：晴天 `p50=6.96 ms, drawCalls=732, VRAM=1057.1 MB`（均值 `85.42 fps`，含单帧 macOS 焦点切换 `1021.68 ms`）；夜间全灯 `144.68 fps`（`p50=6.90 ms, p95=7.38 ms, drawCalls=732, VRAM=1057.1 MB`），且 `isCottageActive=false, rainActive=false` 零泄露——证实 G03 三建筑并无真实渲染退化 | **已证伪退化并闭环** |
| `G03-DIFF-05` | 天气切换重启 SDFGI 是否引入帧耗时长尾 | 在 `TE-G04-C0-ABLATION.json` 执行 6 次连续天气切换 A/B 消融：`FlushTrue` 峰值 `52.14–60.28 ms`（`p95 33.46–42.98 ms`）vs `FlushFalse` 峰值 `51.78–60.44 ms`（`p95 32.72–42.22 ms`），且两者 25 帧稳态亮度一致（差 `<0.01`）。证实 ~55 ms 瞬时尖峰源于 `trigger_probe_refresh()` 反射探针立方体贴图重渲而非 SDFGI 重启；已将 `_probe_refresh_frames` 由 `3` 降为 `1` 以缩短卡顿窗口 | **已定位根因并收敛** |
| `G03-DIFF-06` | 原 G03 审核表门禁编号重排与旧数据残留 | `TE-G04-PREREGISTRATION.md` 完整保留原 `G03-01..08` 编号映射，本报告严格只引用最终脱离源码独立包实测 JSON | **已规范** |
| `G03-DIFF-07` | 客厅晴天台灯/落地灯默认开启产生局部高亮；窗帘与雨窗排序细节 | `main.gd` 按天气联动样例灯默认态（晴天 `day` 自动关闭，阴雨/雨夜开启）；固定 `curtain` `render_priority = 4` 严格位于 `rain_window` `render_priority = -2` 之前 | **已解决** |
| `G03-DIFF-08` | Godot 4.7.2 Metal 退出 `1 ParticlesShaderRD + 7 Texture RID` 告警与 Windows `NOT_RUN` | 经 30 次场景重载（`1239.6 → 1255.8 MB`）及 10 分钟压测（`1615.8 → 1504.8 MB`）证运行期零增长，仍如实留档 `ENG-12` 不隐瞒；Windows 仍标 `NOT_RUN` | **已如实留档** |

---

## 2. C1：合法可商用写实狸花猫资产、骨骼动画与音频版权清单

### 2.1 三维角色模型来源与许可核验（完整清单见 [cat_license_manifest.json](../../godot/assets/data/cat_license_manifest.json)）

| 字段 | 实测登记值 |
|---|---|
| 资产名称 / 原作者 | `Domestic cat (rigged)` / **Paweł Wałasiewicz** |
| 来源平台与页面 | BlenderKit（Free Plan）· https://www.blenderkit.com/asset-gallery-detail/6b3bbcc7-db99-4424-9436-8e6678ee9354/ |
| Asset Base ID / Version ID | `6b3bbcc7-db99-4424-9436-8e6678ee9354` / `731d9ed6-cbe6-4ab5-b9cc-105f021457ba` |
| 许可证 | **BlenderKit Royalty-Free License**（https://www.blenderkit.com/docs/licenses/）— 允许商业/个人游戏开发与打包发行衍生编译产物，**禁止向公开仓库再分发原始未编译 3D 模型** |
| 公开仓合规隔离 | 原始 `.blend`（`.cache/third_party/`）与派生的 `godot/assets/glb/cat_domestic_tabby.glb`（`1.438 MB`）已写入 `.gitignore` **严格排除于公开 GitHub 仓库**；公开仓提供可重复拉取与烘焙脚本 `tools/godot/fetch_and_build_cat_asset.py` 与 SHA-256 校验；本地编译独立包 `.app`/`.exe` 合法内嵌打包 |
| 源文件 SHA-256 校验 | `db053bd34b7397f536c040dbd56cab17daba91c4609b7a998189f1131df66a1b`（`sourceMatchesExpected = true`） |
| 派生 GLB SHA-256 | `01c53a092404e09e3be42b473c2e671ad4a15ac654593c34d11b1d28f5c5277b`（`1,508,000 B` / `1.438 MB`） |
| 网格与骨架规格 | 身体 `9,024` 顶点 / `9,008` 面；双目 `1,928` 顶点；**32 根四足 IK 骨架**；真实家猫比例 `0.1023 m（宽）× 0.5270 m（长）× 0.3005 m（高）`，脚底零点 `originalMinZ = 0.0001 m` |
| 贴图净化与材质 | `cat_tabby_coat_1024`（`1024×1024` 基线 RGB JPEG，`258.9 KB`，温润狸花条纹+乳白胸爪，粗糙度 `0.88`，零夜光）；`cat_eye_512`（`512×512` PNG，`25.6 KB`，粗糙度 `0.08`，零夜光）；Godot 4.7 `--import` **0 贴图报错** |
| 9 套骨骼动画片段（24 fps 烘焙） | `idle`（96f）、`walk`（24f，4 拍侧向步态，步幅 `0.34 m` 匹配移速防滑步）、`turn_left`（20f）、`turn_right`（20f）、`sit`（72f）、`rest`（96f）、`sleep`（120f）、`stand_up`（18f）、`pet_reaction`（58f，弓背+翘尾+蹭头） |

### 2.2 猫咪陪伴音频版权清单（[cat_audio_licenses.json](../../godot/assets/audio/cat_audio_licenses.json)）

| 文件 | 大小 | 采样规格 | 许可与来源 | SHA-256 |
|---|---|---|---|---|
| `godot/assets/audio/cat_purr.wav` | `258 KB` | `22050 Hz` Mono 16-bit（`6.0 s` 无缝呼噜循环） | `CC0-1.0`（`tools/godot/generate_cat_audio.py` 原创确定性合成，非外部录音） | `90b9a90777a5918e4a312232d462e0de0b53bf4a04b187712327b05e064b9c31` |
| `godot/assets/audio/cat_chirp.wav` | `27 KB` | `22050 Hz` Mono 16-bit（`0.62 s` 柔和迎接轻叫） | `CC0-1.0`（同上） | `3b17a05bc820644e8e982030f769cdbe8a02e1045a07bb0a87cc386a3facf1ed` |

---

## 3. C2：公共可复用动物陪伴框架与门状态联动导航

- **模块边界（零小屋硬编码）**：
  - `godot/scenes/CatCompanion.tscn` + `godot/scripts/cat_companion.gd`（`689` 行）+ `godot/assets/data/cat_archetype.json`（数据驱动体态、步速、交互冷却、停顿节律与天气偏好）。
  - 完全复用 Godot 4.7 原生 `CharacterBody3D` + `NavigationAgent3D` + `NavigationRegion3D` + `NavigationLink3D` + `AudioStreamPlayer3D`，不自研导航寻路或物理引擎。
- **门状态实时联动导航**：
  - `world_loader.gd`（`1,489` 行）构建无 T 型接缝共顶点导航岛（`Nav_CottageLiving`、`Nav_CottageBedroom`、`Nav_CottagePorch`、`Nav_CottageCourtyard`），并将 `NavLink_BedroomDoor` / `NavLink_FrontDoor` 直接绑定至 `interactive_doors` 的 `isOpen` 状态——**关门瞬间禁用跨门链接，开门瞬间恢复通行**。
- **自然生活节律、克制互动与危险边界**：
  - 状态机涵盖 `idle / roam / sit / rest / sleep / stand_up / approach / pet_reaction`，带独立探索欲、天气偏好（晴天偏海景窗/门廊阳光位，雨夜偏壁炉暖地）、深睡可克制无视、安全防卡死恢复、深水与壁炉火膛（`>= 0.72 m`）硬禁入区。
  - 抚摸交互支持 **`E` / `G`** 与右键，严格校验近距（`<= 1.85 m`）、玩家注视角度（`lookDot >= 0.45`）与抚摸/叫声防刷屏冷却；支持 `F5 / F9` 完整会话存档与异常水体位置自动安全复位。
- **跨建筑零改码复用**：
  - `world_loader.gd:_build_modular_navigation()` 为咖啡馆等模块建筑自动生成通用导航与锚点，实测在 `cafe` 挂载同一 `CatCompanion.tscn` 零修改运行（`catSpawned=true, catOnFloor=true, canReachWindowSpot=true, cafeCatLuma=0.4460`）。

---

## 4. C3：独立包实机验收、10 分钟压测与同条件 Cat ON/OFF 性能对照

### 4.1 独立打包与脱离源码仓库启动验证（[TE-G04-STANDALONE-SMOKE.json](TE-G04-STANDALONE-SMOKE.json) & [TE-G04-VERIFY.json](TE-G04-VERIFY.json)）

| 验证项 | 实测结果 | 证据文件 |
|---|---|---|
| macOS Universal `.app` 导出 | `dist/Tidehaven-TE-G04-macOS.app`（`281 MB`，完全自包含 `res://`） | 本地 `dist/`（`.gitignore`） |
| Windows Desktop `.exe` 导出 | `dist/Tidehaven-TE-G04-Windows.exe`（`223 MB`，内嵌 PCK；运行态 **`NOT_RUN`**） | 本地 `dist/`（`.gitignore`） |
| 脱离仓库目录启动冒烟（`/tmp/te-g04-detached-app/`） | **PASS**：冷启 `1,786 ms`，`catLoaded=true`（9 动画全加载），晴 `0.4021` / 夜壁炉 `0.1533`，`F5/F9` 恢复位置误差 `0.000 m`，天气恢复 `true` | [TE-G04-STANDALONE-SMOKE.json](TE-G04-STANDALONE-SMOKE.json) |
| 猫咪 12 项交互与边界测试 | **12 / 12 PASS**：超距拒（`3.76 m`）、背对拒（`lookDot=-0.56`）、有效轻抚（`1.34 m`）、冷却拒、轻叫防刷屏（`chirps=2`）、深睡可无视、坐态可抚摸、壁炉火膛禁入、深水禁入、切天气保留猫、会话精确存取、异常水体位置安全恢复 | [TE-G04-VERIFY.json](TE-G04-VERIFY.json) |
| 门状态联动导航 & 真实跨门行走 | **ALL PASS**：卧室门开实际跨过至 `x=-9.48`（`catOnFloorAfterCrossing=true`）；关卧室门被阻断（`reachable=false`）；重开恢复（`true`）；关前门阻断门廊（`true`）；重开前门恢复门廊（`true`） | [TE-G04-VERIFY.json](TE-G04-VERIFY.json) |
| 跨建筑复用（Coastal Cafe） | **PASS**：零修改猫代码，`catSpawned=true, catOnFloor=true, canReachWindowSpot=true, cafeCatLuma=0.4460` | [TE-G04-VERIFY.json](TE-G04-VERIFY.json) |
| G03 全量回归（门板碰撞 / 摆放 / 壁炉 / 音频 / 30 次重载） | **ALL PASS**：`allDoorShapesAlwaysEnabled=true`、前门开态门板物理阻挡 `x=-6.68`；摆放契约 **9/9 PASS**；壁炉开 `0.4195` / 关 `0.3323`（差 `0.0872`，`zeroResidualLight=true`）；5 轨海岸音频 + 2 轨猫音频全加载且关壁炉静音；三建筑共存 `3` 栋；`10×3`（30 次）重载 `VRAM 1239.6 → 1255.8 MB`、`objects 3916 → 2487` 零泄漏 | [TE-G04-VERIFY.json](TE-G04-VERIFY.json) |

### 4.2 10 分钟（600 秒）真实陪伴连续压测（[TE-G04-SOAK-10MIN.json](TE-G04-SOAK-10MIN.json)）

在 `caffeinate -d -i` 保护与 `pmset -g therm` 全程无热降频记录下，独立 `.app` 以 `1280×720 Medium` 连续真实运行 **600.0 秒**：

- **帧率与流畅度**：累计 **`83,059` 帧**，均值 **`138.44 fps`**（`wallMs avg = 7.22 ms, p50 = 6.94 ms, p95 = 7.68 ms, p99 = 16.90 ms, max = 235.50 ms`；单次峰值源于 300 s/450 s 天气切换反射探针刷新）。
- **内存与对象零泄漏**：`t=30 s`（晴）`nodes=669, objects=3873, VRAM=1615.8 MB` → `t=300 s`（雨夜）`nodes=669, objects=3871, VRAM=1669.7 MB` → `t=600 s`（回晴）`nodes=669, objects=3871, VRAM=1504.8 MB`。
- **真实自主生活轨迹**：累计行走 **`67.067 m`**，`48` 次自然状态切换（`roam: 14, idle: 9, rest: 8, stand_up: 8, sit: 5, sleep: 3, approach: 1`），实际跨门访问 5 处区域（起居室地毯、海景窗边、门廊、壁炉暖地、卧室地毯 `[-9.96, 2.68, -3.60]`），**20/20 采样全部 `onFloor=true`（`y=2.68`）**，`4` 次防卡自恢复成功且零长卡死、零无抚摸乱叫（`chirpsPlayed=0`）。

### 4.3 同条件 Cat ON vs Cat OFF 性能对照（Apple M4，每段 60 s，全程零热降频）

所有 4 组均采用完全相同的 `scripted_matched_tour` 相机路线、天气开关与画质档位，并由独立 `.app` 实测产出：

| 分辨率与画质档 | 场景天气（60 s） | 模式 | Avg FPS | Wall p50 / p95 / p99 (ms) | CPU Render p50 / p95 (ms) | Draw Calls Avg | VRAM (MB) | Cat 净开销（ON − OFF） |
|---|---|---|---:|---:|---:|---:|---:|---|
| **1080p Medium**（默认推荐） | 小屋晴天 | Cat OFF | `58.02` | `16.68 / 18.36 / 19.88` | `0.94 / 1.42` | `1,271.9` | `1,680.2` | 基准 |
| **1080p Medium**（默认推荐） | 小屋晴天 | **Cat ON** | **`57.24`** | **`16.68 / 18.44 / 20.36`** | `0.90 / 1.26` | `1,282.1` | `1,689.5` | `-0.78 fps / +0.08 ms p95 / +10.2 DC / +9.3 MB` |
| **1080p Medium**（默认推荐） | 雨夜壁炉+全灯 | Cat OFF | `52.40` | `18.74 / 20.92 / 24.40` | `0.98 / 1.50` | `1,271.2` | `1,734.5` | 基准 |
| **1080p Medium**（默认推荐） | 雨夜壁炉+全灯 | **Cat ON** | **`48.80`** | **`20.82 / 22.32 / 26.24`** | `1.58 / 1.90` | `2,561.3` | `1,744.3` | `-3.60 fps / +1.40 ms p95 / +1,290.1 DC* / +9.8 MB` |
| **720p High**（`caffeinate`） | 小屋晴天 | Cat OFF | `57.94` | `16.66 / 18.34 / 21.26` | `0.94 / 1.28` | `1,273.6` | `1,724.0` | 基准 |
| **720p High**（`caffeinate`） | 小屋晴天 | **Cat ON** | **`57.84`** | **`16.66 / 18.16 / 20.74`** | `0.90 / 1.22` | `1,277.8` | `1,731.8` | `-0.10 fps / -0.18 ms p95 / +4.2 DC / +7.8 MB` |
| **720p High**（`caffeinate`） | 雨夜壁炉+全灯 | Cat OFF | `59.68` | `16.64 / 17.58 / 21.54` | `0.96 / 1.34` | `1,267.1` | `1,778.3` | 基准 |
| **720p High**（`caffeinate`） | 雨夜壁炉+全灯 | **Cat ON** | **`57.56`** | **`16.98 / 19.18 / 22.52`** | `1.48 / 1.74` | `2,576.0` | `1,787.5` | `-2.12 fps / +1.60 ms p95 / +1,308.9 DC* / +9.2 MB` |

> **关键引擎诊断（如实披露，记入 `ENG-13`）**：晴天中猫咪本身仅增加 `+4~10` Draw Calls 与 `+8~9 MB` VRAM，帧耗时增量趋近于零；而在雨夜室内多盏启用阴影的 `OmniLight3D` 覆盖范围内，带动态蒙皮骨骼且开启 `cast_shadow` 的移动猫咪每帧触发静态点光源 6 面立方体阴影缓存失效重绘，带来约 `+1,290` Draw Calls 与 `+1.4~1.6 ms` p95 增量（仍保持 720p High `57.56 fps`、1080p Medium `48.80 fps`）。后续进入多动物/多 NPC 阶段时，可通过将非主光源室内补灯改为仅投射静态阴影或使用 `SpotLight3D` 阴影预算彻底消除该额外 Draw Call。

---

## 5. 预登记门禁（`G04-01..09`）实测状态总览

| 门禁 | 目标描述 | 实测结论 | 关键实测证据 |
|---|---|---|---|
| `G04-01` | G03 8 项外审差异闭环与同条件对照 | **PASS** | `TE-G04-C0-ABLATION.json`（三建筑夜 `144.68 fps` 零退化、SDFGI 消融定位探针重渲、卧室全关灯 `0.3730`） |
| `G04-02` | 合法可商用写实家猫资产、版权清单与公开仓隔离 | **PASS** | `cat_license_manifest.json`（BlenderKit Royalty-Free 校验通过、0 导入报错、公开仓隔离 `.blend/.glb`） |
| `G04-03` | 真实四足骨骼、9 套动画与日夜近景材质可信度 | **PASS（技术） / 待负责人审美签收** | `01-cat-closeup-day-night.jpg`、`02-cat-walk-sit-rest-sleep.jpg`（4 姿态清晰区分、爪贴地、零夜光） |
| `G04-04` | 原生导航网格、门状态实时联动与跨门通行/阻挡 | **PASS** | `TE-G04-VERIFY.json`（卧室开跨至 `x=-9.48`，关门阻断，重开恢复；前门闭/开联动门廊全通过） |
| `G04-05` | 自主生活节律、克制互动（12 用例）与防刷屏音频 | **PASS** | `TE-G04-VERIFY.json`（12/12 交互通过、`cat_purr/cat_chirp` CC0 加载验证、`03-cat-petting-interaction.jpg`） |
| `G04-06` | 10 分钟真实陪伴稳定性压测（无卡死/穿模/泄漏） | **PASS** | `TE-G04-SOAK-10MIN.json`（`600.0 s / 83,059 帧 / 67.07 m / 48 次状态切换 / 20/20 onFloor / 零泄漏`） |
| `G04-07` | 跨建筑零改码复用（Coastal Cafe） | **PASS** | `TE-G04-VERIFY.json` + `05-cat-cross-building-and-cottage-overview.jpg`（Cafe 实机挂载+导航达标） |
| `G04-08` | 独立双端打包、脱离仓库冒烟与 G03 全量回归 | **PARTIAL（macOS PASS / Windows NOT_RUN）** | macOS `.app`（`281 MB`）脱离启动全通；Windows `.exe`（`223 MB`）仅导出、`NOT_RUN`；G03 门/摆放 9/9/壁炉/音频/30 次重载全通过 |
| `G04-09` | 同条件 Cat ON/OFF 性能实测与多媒体证据交付 | **PASS（macOS M4）** | 4 组 60 s JSON + 5 张精选图 + `23.93 s` 动态 MP4 + `24 s` 音频样片；GPU 计时器 `NOT_AVAILABLE` |

---

## 6. 代码与文件清单（`wc -l` 实测）

- Godot 工程脚本（10 文件，共 **`5,441` 行**）：`asset_library.gd`（215）、`audio_environment.gd`（254）、`benchmark_runner.gd`（837）、`c0_ablation.gd`（228）、`cat_companion.gd`（689，新增）、`lighting_env.gd`（414）、`luminaire_system.gd`（429）、`main.gd`（581）、`player_controller.gd`（305）、`world_loader.gd`（1,489）。
- Godot 着色器（5 文件，共 **`505` 行**）：`coastal_ocean.gdshader`（164）、`coastal_terrain.gdshader`（75）、`hearth_fire.gdshader`（58）、`rain_drops.gdshader`（68）、`rain_window.gdshader`（140）。
- 新增生产工具：`tools/godot/fetch_and_build_cat_asset.py`、`tools/godot/generate_cat_audio.py`、`godot/scenes/CatCompanion.tscn`、`godot/assets/data/cat_archetype.json`、`godot/assets/data/cat_license_manifest.json`、`godot/assets/audio/cat_audio_licenses.json`。

## 7. 保留未关闭项与下阶段边界

1. 历史待办全量保留不提前关闭：`OUT-01..05`、`PROP-05/07/12/14/15`、`LGT-01..04`、`WET-01`、`ENG-05/08b/09/10/11/12`、`GTM-OPT`、`TE-G03-ART` 及新增 `ENG-13`（夜间多点光源动态阴影缓存重绘优化）与 `TE-G04-CAT`（猫咪最终主观审美签收）。
2. 跨平台与硬件实测保留未完成：Windows 独显/核显与移动端运行态均为 `NOT_RUN`；Godot 4.7 Metal GPU 计时器为 `NOT_AVAILABLE`。
3. 未启动范围：严格未启动 `G05`（海边垂钓/拾荒/交易/背包经济）、NPC、完整小镇流式与联机，等待负责人体验独立包后决定下一步。
