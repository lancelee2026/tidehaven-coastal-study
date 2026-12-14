# TE-ENV-ART-01 · 私人海湾环境品质样板

2026-12-15。Lance 已批准 ENV-ART-00 技术审计收口和本轮三个局部工作包。研发总控已审阅上轮固定快照，并实际查看门廊、近家海岸、盐风街三张玩家相机图。当前开发样板 **PARTIAL**，A 的材质可供审阅，原坡折仍开放，B/C 有受测范围内的工程证据。Lance 美术判断与总控外审待完成。产品、生产 HOLD。

| 固定版本 | SHA |
|---|---|
| 锁定生产 / 初始实机 A0 | `4bb8b58264cc9100f7009f48ba095d116e8b3198` |
| 本地规划交接父提交 | `ed69b8b86a7e71bab68a24953ce34dc457426b7a` |
| 上轮许可过滤父提交 | `6b8a60473c0c195320dced9be043c63fcc49a9f9` |
| 本轮受测生产源码 | `611cbb38bb7bfb71a2e2b22bf135d42ab2636d2b` |

[上轮基线](TE-ENV-ART-00_RESUME.md) · [本轮证据索引及文件指纹](evidence/env-art-01/index.json) · [完整门禁](evidence/env-art-01/gates.json)

## 从玩家视点看三个工作包

三组主图为 1920×1080 原始 JPEG。BEFORE 取自同一候选源码关闭样板的实机回退，另保留锁定生产的 A0 原始运行作交叉核对。九组机位在同一实际 `player.camera` 的眼位、朝向、FOV、天气模式和曝光完全一致。按同一顺序设置晴天及雨夜。波浪、风、雨粒及壁炉动画继续实时运行，子相位存在差异。固定机位以诊断摆位取景，通过性证据来自原生键鼠事件驱动。 [逐机位相机和原始量测](evidence/env-art-01/comparison.json)

| 工作包 | 当前玩家可见变化、边界及留项 | 对照 |
|---|---|---|
| A · 近家路肩 **PARTIAL** | `coast_walk` 与 `saltwind_commute` 的路面和 `GradedVerge` 在分岔附近重叠，且使用各自的 UV 边线。四个可见表面在 **X 0.65～6.35 / Z −11.40～−4.80 m** 的羽化窗内共享磨耗、碎石、土和草过渡，窗外保持原来的着色公式。正视左侧硬色块和近景碎石边缘更连续，反向低视点的双重色带减弱。地面三角轮廓与实际坡折仍能辨认，正视黑色折痕仍可见。双向受测通过。 | [前](evidence/env-art-01/a-before.jpg) · [后](evidence/env-art-01/a-after.jpg) · [反向与雨夜](evidence/env-art-01/a-reverse-rain-b-window.jpg) · [原生步行短片](evidence/env-art-01/a-native-pass.mp4) |
| B · 门廊外缘 **PASS_SCOPED** | 门廊东南外缘七个原有草／海石竹摆位和尺寸沿用 A02 接地。近桌低草、中央细叶和后排竖草之间留出土坡和海景，减少同一高度的尖叶轮廓。高草 46、羊茅 32、迷迭香 11 个实例维持，海石竹由 10 至 11 个，因原候选位置被既有净空筛除，调整后合法入位。房屋、窗帘、家具、装备、车位保持原状，气瓶仍局部被椅背遮挡，归 OP-22。 | [前](evidence/env-art-01/b-before.jpg) · [后](evidence/env-art-01/b-after.jpg) · [海窗晴](evidence/env-art-01/a-reverse-rain-b-window.jpg) · [海窗雨](evidence/env-art-01/b-window-rain-c-near-far.jpg) |
| C · 南湾侧岩 **PASS_SCOPED** | `A02CoastRock_south_cove_side` 中心 **(6.90, −0.2803, 14.60) m**。近岸原几何原位置，复用低处埋入与简化碰撞。石料顶部由暗亮过渡为较暖的粗糙干面，接地和浪沫边仍保留连续的深色湿带，远望岸线轮廓一致。此片是基于固定高程的潮湿材质表现，实时波面、泡沫和潮位继续由原海洋系统运行。附近其他石头仍是原材质。 | [前](evidence/env-art-01/c-before.jpg) · [后](evidence/env-art-01/c-after.jpg) · [近地及远望](evidence/env-art-01/b-window-rain-c-near-far.jpg) |

### A 剩余坡折 · 待批准的 L2 最小方案

在 X2.4～4.9 / Z−8.35～−6.50 m 的交叠路肩局部包络重新核对四条边界，只修正陆侧路肩交界。实测同一 XZ 有多层表面。在 Z−6.50 / X4.20，上层 Y3.089、下层 Y2.984 m。在 Z−7.05 / X4.20，上层 Y3.168、下层 Y3.046 m。Z−6.50 / X3.60 的间距约 8 mm，显示两层面在此收拢。逆向原生行走触及约 41.2° 法线的局部坡面，仍能正常通过。当前视觉几何项维持 OP-17 P1 候选开放，未新增通行阻断裁决。

拟保留交叠区两端的原采样高度，锁定原中心线、道路宽度、边界和导航锚点。在两原肩线的过渡带用一层连续肩面替代重叠支撑，边界高程与邻面吻合，法线和 UV 接续，内部设置与原线等宽的短渐变；若批准改碰撞，仅使这一段原肩碰撞与同一支撑面一致。审批前无候选新几何，新剖面为方案边界。获批后提交旧／新 63 点剖面差、端点高度、胶囊支撑和双向晴雨通行对照，由 L2 定向复核。以独立增量回退还原原肩网格及碰撞。本轮的材质可用运行开关恢复到 A0。公共地形、道路生成器、泊位路径和海洋维持原批准边界。 [原剖面与双向实测](evidence/env-art-01/after-run.json.gz) · [原网格与碰撞指纹](evidence/env-art-01/protection.json)

## 生产增量和许可

仅 `godot/scripts/sea_art_a02.gd`、`godot/shaders/private_bay_junction.gdshader`、`godot/shaders/private_bay_tide_rock.gdshader` 三文件变更。A02 装配在现有 G23-R01 条件下使用样板，`--no-env-art-01` 关闭三项可见层。0 新贴图、0 新外购资源、0 新灯、0 新常驻更新器。两个新增局部材质不接管共享地形或海洋着色。 [生产入口](../godot/scripts/sea_art_a02.gd)

- A 沿用 G08/A8 路权材质引用，Rocky Trail 及法线为 Amal Kumar / Poly Haven CC0；既有 `assets/textures/grass.jpg` 沿用 G11 许可表所列 A8 路肩引用；本轮未新增或单独再分发这张图。
- B 为既有 A02 自制 CC0 植被，同一实例网格、纯顶点颜色与原接地。C 为既有 A02 自制 CC0 `CoastLimestone_OutcropA`，采样 Rob Tuytel、Rico Cilliers / Poly Haven 的 Coast Land Rocks 01 色图及法线。G11 CC0 Coast Rocks 05 和 Namaqualand Boulder 04 继续构成同一岸线，与样板岩一起取景。
- 六张主图、两张补充对照和短片均经可见内容筛查。显示中的项目和已审查资源沿用同一许可。受限试用猫模型与猫媒体留在本地既有管控范围，商业发行阻断保持开放。

[许可来源与已审记录](../godot/assets/town/LICENSES.md)

## 实机、自测与保护

完整候选栈 G12、G20、G22–G34C、A01–03、CORE-01、S2-B。Apple M4 / Forward+ Metal，Godot 4.7.2，1920×1080、Medium、FSR2 0.77、60 FPS cap/VSync、SDFGI；FFT 128² 双级联 30 Hz。每个进程沿用热监督，根据 PID 监测真实热状态并控制退出；每次仅使用唯一隔离 `slot.json`。有效对照和路线进程均正常退出，热状态 nominal、供电 AC_FULL，未触发中止。手动入口静置验证单独记录，末段宿主出现 fair，继续归 OP-25；这次入口验证无同条件基准，不改判长期发热。旧通用字段 currentWorld 取不存在的 loader 属性，原始记录保留该空值。实际验证使用主场景 app.current_world=town、town/reef/stream/船节点和双级联 FFT 的 worldIdentity；没有将旧字段视为通过条件。

- 原中心线从小屋走到分岔，晴天与雨夜均双向经过；受测脚点与原碰撞指纹一致。后续复用 R01 接至原泊位，原船上船通过。动态片段截取候选正常步行段，独立于性能窗口。C 从原有地面支撑起点经运动接近临岸，前向胶囊探针命中旁边原 `south_cove_toe` 岩体。样板岩自己的网格、变换、碰撞盒及边界用运行时指纹比对一致。
- 门、门廊、台阶、原木椅坐起、车上车／铃／下车实测通过。设备与摆位稳定 ID 保护。现有 G30 的 51 动画实载，近家植物继续为无碰撞可见层。只读猫观察为原坐姿，具体植点的猫穿行、人工操作和美术仍待负责人观察。
- 候选与回退均原生 F5/F9。两边均保持隔离槽字节、2.1.0、`g33b`、居民 v3、原船 `east_wharf_dinghy`、装备状态、空背包与空观察日志。候选脚点 XZ 相同，Y 因原船动态相差约 8.8 cm。本次验证限同进程隔离存读；事务和跨进程恢复继承 R01。12 个真实主备加 7 个辅助路径，前后存在性、长度与 SHA-256 完全一致，公开件仅含摘要。
- 生产仅三文件。核对冻结剧本及其数据、资产、建筑/家具场景、世界配置、导航、猫、海洋、存档实现和渔获经济零差异。通勤沿用 **223 m** 已批准布局、26 栋全图／25 栋镇区、六居民和采集点原始记录。完整生活循环、外海及近礁两段正式 30 秒继续继承 G34-C/R01 固定证据。原 G34-C 独立 FAIL 保留，R01 独立 PASS_SCOPED 和当前阻断解除分别保留。
- A0 初轮性能采样回调未接通，0 帧且标为 `TEST_INVALID`，图像、几何与路径证据保留。一次取证脚本类型推断失败留原始日志，修正脚本签名后才取最终数据。原运行时纹理 UID fallback 和退出泄漏警告保留，最终通过运行无新脚本错误。
- 正式树 `HS09-TE-G20`。使用已存在的许可过滤树，登记工作树前后均为 3，新增完整树为 0。交接前根目录约 13.74 GiB、宿主可用约 40.82 GiB，处于 WSL1.0 警戒线内；共享 Git 对象库为 `HS09-T01.6/.git`。开发媒体和日志低于 5 MiB，工具、台账与交接随同一增量。公开路径只含白名单，默认分支保持其原入口。

[运行环境、原始逐帧与失败保留](evidence/env-art-01/index.json) · [回退与隔离验证](evidence/env-art-01/protection.json) · [19 路径指纹](evidence/env-art-01/real-save-fingerprints.json) · [R01 独立复验](evidence/g34c/r01/independent/REVIEW.md) · [历史 G34-C 正式海上性能](evidence/g34c/independent/performance.json)

## 原画质性能

| 受影响普通步行短窗 | 秒 | 实走 | FPS | P95 ms | P99 ms | Max ms | 冷进 READY |
|---|---:|---:|---:|---:|---:|---:|---:|
| 回退 BASE，709 帧 | 12.169 | 20.858 m | 58.264 | 21.994 | 24.100 | 26.081 | 6.297 s |
| 候选，707 帧 | 12.190 | 20.534 m | 57.999 | 21.735 | 24.403 | 33.231 | 6.474 s |

FPS ≥45、P95 ≤23.012 ms，均通过本地短窗。两次均无大于 33.333 ms 或 50 ms 的帧。独立 GPU 帧计时 `NOT_AVAILABLE`，原始 CPU render 计时附后。九机位各 24 帧峰值对照，最大三角面增量 **0**（上限 +12,000），最大 draw calls **+4**（上限 +4，岸岩侧），资源数量峰值逐机位差 **0**。雨夜海窗估计 VRAM 最大增量 **+0.50 MiB**，超过目标零增长；峰值总额 2978.375 MiB 保持一致。原始进程 RSS 峰值（包括启动）938.1／1241.8 MiB，进程采样相位与时长不同，常驻内存等价未建立。短窗覆盖局部改动，不替代 30 秒或长期发热门禁。 [量测及计数](evidence/env-art-01/comparison.json)

## 本地复现和回退

在唯一正式生产树使用现有合法本地候选资产。macOS 热探针来自本仓源码，已生成的同名工具可直接复用。如果需要生成，运行第一行，先检查当前无其他受监督 Godot 采样。公开过滤树适合查看 diff 和运行证据，真实完整栈从正式树进入。

```bash
mkdir -p /tmp/tidehaven-thermal-01
xcrun swiftc tools/godot/perf_thermal_01/check_thermal.swift -o /tmp/tidehaven-thermal-01/check_thermal
SRC=611cbb38bb7bfb71a2e2b22bf135d42ab2636d2b
BAY_RUN="$(mktemp -d /tmp/te-env-art-01.XXXXXXXX)"
bash tools/godot/env_art_01/run.sh "$BAY_RUN" "$SRC"
BAY_BASE="$(mktemp -d /tmp/te-env-art-01-base.XXXXXXXX)"
bash tools/godot/env_art_01/run.sh "$BAY_BASE" "$SRC" --no-env-art-01
BAY_PROTECT="$(mktemp -d /tmp/te-env-art-01-protection.XXXXXXXX)"
bash tools/godot/env_art_01/run.sh "$BAY_PROTECT" "$SRC" --env-art-01-protection
```

可手动操作的试玩入口维持同样严格热监督和隔离槽。最多开放 120 秒，从正常小屋起点沿门廊、近家路肩到原泊位分岔；也可由小屋外绕向南湾岸岩。以下选项只验证该入口能进入玩家视角、正常运行和退出。人工美术签收未执行。

```bash
BAY_PLAY="$(mktemp -d /tmp/te-env-art-01-play.XXXXXXXX)"
bash tools/godot/env_art_01/run.sh "$BAY_PLAY" "$SRC" --env-art-01-manual
```

候选可追加 `--env-art-01-clip` 生成短片图源。整项源码撤回时，仅对 `611cbb38` 做普通增量 revert。回退对照已在同一完整栈核对 A0 原剖面、船和岸岩、本地路线和隔离存读。历史关闭版本留在原 Git 固定节点。

## 交接状态

| 门禁 | 裁决 |
|---|---|
| ART_SAMPLE_GATE / DEV_GATE | PARTIAL。A 材质有改善、原几何待 L2 最小方案批准，美术待 Lance |
| SCOPE_GATE / ASSET_GATE | PASS_SCOPED |
| TRAVERSAL_GATE / SAVE_PROTECTION_GATE / ROLLBACK_GATE / FROZEN_STORY_GATE | PASS_SCOPED |
| PERFORMANCE_GATE | PASS_SCOPED，仅本轮原画质普通步行短窗及匹配视点 |
| QA_LEVEL / QA_STATUS | L1 / NOT_RUN |
| ENGINEERING_GATE | READY_FOR_REVIEW |
| PRODUCT_GATE / PRODUCTION_GATE | HOLD / HOLD |
| WORKSPACE_GATE / HANDOFF_GATE | PASS / SINGLE_FILTERED_DEVELOPMENT_SNAPSHOT |
| OP-25 / RENDER-JITTER-01 / 猫许可 | OPEN / OPEN / BLOCKED |

当前唯一质量待办继续保留 OP-01～25、历史 P0/P1、新海域、成熟沉船、六居民人物品质、长期发热、历史抖动及发行阻断。总控外审及 Lance 实际美术判断是本轮交接后的批准点。 [唯一质量待办](../art/QUALITY_BACKLOG.md) · [路线](../docs/PRODUCT_ROADMAP.md) · [能力台账](../docs/engine/CAPABILITY_REGISTER.md)
