# Tidehaven 公共技术能力台账

历史入口是证据，不代表负责人已验收。状态用于当前公共运行时。VERIFIED 为已实测，PARTIAL 为部分验证，REGRESSED 为新版丢失，DEFERRED 为有明确归属，BLOCKED 为有当前阻碍。

| 能力 | 历史源码、数据与提交 | TE01 | TE02 处理 | 验证与状态 |
|---|---|---|---|---|
| 六方向漫反射 | A4 `8891da0`，`bake_a4.py:65–150` 白 Lambert 六面，`lighting-a4.js:138–186,239–252` 采样并送入 BRDF，`lighting-a4/daylight.rgba16f` 26 KiB | REGRESSED，六方向取均值 | 恢复线性白 Lambert 六向取样与法线权重 | L01/L08，VERIFIED，Chrome 对向法线及移动实例 |
| 三维局部光场 | A4.1 `ccaa48f`，`bake_a41.py:104–191` 跳过固体并写有效位，`lighting-house.js:32–139` 主屋/卧室连续网格，两个半浮点体积各 179 KiB | PARTIAL，单房间八点，无有效位 | 可配置网格、合法探针及内墙局部遮挡 | L02/L06/L07，PARTIAL，跨建筑和开口已验证，跨房间可见性待实现 |
| 天空与太阳反弹 | A4 `bake_a4.py:190–207` 两次取样分离直射太阳；A4.1 `bake_a41.py:240–250` 延续该方式 | REGRESSED，天空有取样，太阳反弹缺失 | 天空含透过开口的天光与反弹，另烘仅间接的太阳分量 | L02/L04/L06，VERIFIED，晴天门洞与独立旋转重烘 |
| 夜间固定灯反弹 | A5 `4c61acd`，`bake_a5.py:69–86`，A8.5 `0b2763f` 的 `stage_a85.py:152–227`，`details-a85/night.rgba16f` 和 `calibration.json`。旧日夜天空系数含经验补偿 | REGRESSED，实时 SpotLight 无固定灯反弹 | 继承分烘，统一灯位、方向、能量以及运行时组开关 | L03/L05，PARTIAL，开关同步已验证，咖啡馆个别位置能量有残差 |
| 室内外及门洞 | A4.1 `lighting-house.js:42–77,115–139` 和实际门洞、两组室内点阵 | PARTIAL，单房间门洞近似 | 保留连续过渡；把门洞及遮挡定义写为建筑局部数据 | L02/L07，PARTIAL，单开间门洞通过，外部碎石偏亮 |
| 接触阴影与 AO | A4 `lighting-a4.js:73–136,188–205` 从地底采动态家具投影，`floor-ao.png` 为静态层；A8/A8.7 `groundlight_a8.py`、`ground-material.js:50`、`vegetation-a87/ground-light.png` 为室外遮蔽 | PARTIAL，标准实时投影和 glTF AO，动态间接接触层未接入 | 恢复通用地板深度采集，仅衰减探针漫反射。glTF AO 接收面跳过此层 | L08/L09，PARTIAL，移动足迹读回已验证，室外历史地面 AO 尚未迁移 |
| 局部反射与玻璃 | A4 `lighting-a4.js:53–63` PMREM；A6 `318e18e`，`stage_a6.py` 及 `windows-a6.js:119–207,261–309` 房间全景与近场灯；A8.5 有实际雨夜反射数据 | PARTIAL，标准玻璃与天空镜面 IBL，无局部反射 | 核查烘焙玻璃与窗口透光；反射采样路径单独迁移 | L09，当前薄玻璃透光已检查，局部反射 DEFERRED 到 TE03，待负责人验收；A8.7 入口照常对照 |
| 海水、雨、植被 | A7 `9fb68fc` `coast-weather-a7.js`、`water-a7.js`；A6 `rain-a6.js`；A8/A8.7 `21607ec/f18b9cc` 的 `botany.js`、`outdoors-a8.js`、`vegetation-a87.js` 与对应 GLB/遮罩 | PARTIAL，天气状态和 PBR 植物保留，水、雨、LOD 使用公共简化；旧专用效果在独立入口 | 保持标准植被夜间零自发光、遮挡、LOD 与暂停；海水/雨窗继承安排在 TE04 | L09/L10，PARTIAL，标准植被零发光及 LOD 往返已验证；专用效果 DEFERRED 到 TE04，老缺陷由质量待办追踪 |

冻结运行参照为 A8.7 本地 `a68f754` / 公开 `a450565` 和 TE01 本地 `69074b3` / 公开 `a7da07e`。旧场景的材质名修正、固定坐标补光和经验系数只视为历史对照。TE02 冻结两套建筑资产，保留 A8.7.1 与 A8.8 的开放项。

本轮逐项实机、Cycles 和数值见 [TE02 审计](TE02-AUDIT.md)。负责人验收仍待确认。

## TE03 扩展

| 能力 | 沿用来源 | TE03 状态与证据 |
|---|---|---|
| 线性 HDR、输入量纲及共同显示 | TE02 的线性白 Lambert、标定与独立显示 | VERIFIED（标准件），R01/R02，float WebGL、EXR、IEC sRGB 与独立解析量。绝对自然光量纲待实测 |
| 统一天空及太阳能量 | A7 天候分类、TE02 天空与太阳分烘 | PARTIAL（N01 进阶），R03/R10，无太阳盘线性 HDR 天空与独立线性太阳已统一进入标准件和生产 Lab/Cafe，移除 `HemisphereLight` 双重叠加并补齐 `occluder/canopy` 解析天空可见度；绝对 lux 标定待实测 |
| 固定灯配光与烘焙组 | A8.5 立体灯照、TE02 固定灯组 | PARTIAL，R02/R04，标准灯轴和锥肩、Cornell 色反弹、双室开封门与生产 5 分量场已测。实际生产范围与有限体积光未校准 |
| 局部镜面环境 | A4 的 `bake_a4.py:bake_reflections`、A4 `lighting-a4.js` 的 PMREM，A6 `windows-a6.js` 的室内视差与天空混合 | PARTIAL（N03/N04 推进），R05/R06/R07/R11。`web/engine/reflections.js` 支持单室与双室（`version: 2`）5 分量线性 HDR 烘焙、天气/每建筑独立 `L` 实时合成 + `PMREMGenerator` CubeUV、盒投影 + 坡屋顶视差及门户混合，`materials.js` 实现漫/镜分离与双面玻璃自动归属。已修复 N03 方向断言漏洞并复测通过；局限：静态探针不含动态道具、单建筑反射上限 2 室、待负责人验收 |
| 相邻房间可见性 | A4.1 单屋体门户、TE02 单开间连续区域 | PARTIAL（N04 进阶），R09。生产双室咖啡馆（`cafe-partitioned` 开门 / `partitioned-closed` 封门）与 4 栋多建筑联调（`world=town`）已实测通过：双室独立光场/反射、门洞穿行最大步差 `0.01045`、封门太阳反弹降 `256×`、每建筑独立灯组零串扰；动态门采用预烘两态，待负责人验收 |
| 有限光源半影 | TE02 PCF、接触遮蔽、材质 AO | PARTIAL（N02/N04 进阶），R08。`web/engine/shadows.js` 公共 WebGL2 PCSS 新增视锥/距离/光强/滞回动态调度（7 候选聚光灯动态分配 4 槽零错位，降级即释放 `shadow.map`）并通过 20 帧移动视角时间稳定性实测（`ENG-01`/`ENG-02` 转 REVIEW）；11 组 N02 阴影回归 SHA-256 位级一致；不支持 `RectAreaLight` 阴影，待负责人验收 |
| 生产预检和失效 | TE01 资产 ID 与再现源，TE02 布局和 SHA | PARTIAL（N04 进阶），R12。完整固化单室/多室数据契约与可重复生产命令（[PRODUCTION_PIPELINE.md](PRODUCTION_PIPELINE.md)），覆盖 6 套布局漫反射+反射 SHA-256 严格失效校验，以及 `probe-cache.js` / `building-manager.js` 加载、LRU 淘汰、重载与零泄漏释放；R13 独立盲测冻结待批准 |
| 质量等级与性能 | TE02 Chrome 测量 | PARTIAL（N04 进阶），R14。完成 M4 `1280×720 DPR 1` 正式 3×60 s 单建筑（GPU P99 `13.43–13.89 ms`，Submit P99 `4.6–5.5 ms`，60 fps，Nominal 热态）、双室及 1/5/10/20 栋真实多建筑扩展实测：探针+反射 VRAM 严格封顶 `7.74 MiB`，1–5 栋同屏 60 fps、10 栋 30 fps、20 栋同屏受未合批 `4,940` Draw Calls 限制为 15 fps（记入 `ENG-05`）；移动端 30 fps `NOT_RUN`（无真机） |

## TE-RC2 / TE-RC2-FINAL 扩展（Plan A 收口与 Plan B 最小对照）

| 能力 | 实现与验证路径 | 当前状态与边界 |
|---|---|---|
| 可移植声明式灯具契约与 5 类正式灯具 | `web/assets/rc2/luminaires.json`、`web/assets/rc2/luminaires.glb`、`tools/blender/build_rc2_luminaires.py`；Plan A (`luminaires.js`) 与 Plan B (`experiments/planb-godot/main.gd`) 共用同一 JSON 与 GLB | VERIFIED（跨建筑 Lab/Cafe/Grocery 与跨引擎 Three.js/Godot/Cycles 复用已实测）；资产正式签收待负责人 |
| 动态灯具实时局部间接光与遮挡 | Plan A F1：`luminaires.js` 缓存 `THREE.Raycaster` 反照率采样 + 房间隔离 + 双开口灯罩（6 项夜间 ROI 误差 `4.0%–30.2%`，黑墙 `-83.3%`，红墙 `15.98×`）；Plan B：`Godot 4.7 Forward+` 原生实时 `SDFGI + SSIL`（0 烘焙，家具遮挡 `-90.7%` 对 Cycles `-92.2%`） | Plan A PARTIAL（4 轴家具遮挡近似受限）；Plan B VERIFIED（原生桌面端，Web Compatibility 不支持 SDFGI/SSIL） |
| 清晰薄玻璃与离线漫射透光 | Plan A F1：`materials.js` 薄透明玻璃（砍半 Draw Calls、窗景清晰度 `+47%`）+ `bake_te02.py` 绕过 `Is Shadow + Is Diffuse`（直天光 `+250%`） | REGRESSED on N03（`ENG-10`：透明 `opacity=0.12` 同步削弱夜间窗面室内反射）；Plan B 原生 Alpha 透明保留完整菲涅尔反射 |
| 物理相机眼适应（Auto-Exposure） | Plan A F1：`environment.js:updateEyeAdaptation`（晴天室内 `2.45` / 室外 `1.0`，夜间锁 `1.0`，`lockExposure=1` 与 `captureLinear` 零干扰）；Plan B：`CameraAttributesPractical` | VERIFIED（解决 F0 证实的 Cycles/WebGL 同源 `3.8–5.4 EV` 室内外动态范围落差，不改变线性物理量纲） |
| 天气切换零顿挫与多建筑性能 | Plan A F1：天气冷/暖切换 `16.8 ms / 0` 重编译；单栋 Cafe/Grocery 均 `60.00 fps`，慢走/移灯 `60.06/60.08 fps`，三栋晴天 `44.54 fps`（未过 45 fps 门禁 `ENG-09`）；Plan B Godot 4.7：天气切换 `16.66 ms`，单栋 `60.00 fps`，三栋共存 `59.90 / 60.00 fps` | Plan A PARTIAL（已冻结待路线决策）；Plan B VERIFIED（原生 Metal M4；移动端 `NOT_RUN`） |

## TE-G01 扩展（Godot 4.7.2 Forward+ 独立原生生产候选，未批准全量迁移）

| 能力 | 实现与验证路径 | 当前状态与边界 |
|---|---|---|
| 干净检出可运行工程与 glTF 2.0 标准化资产管线 | `godot/`（7 脚本共 `2,124` 行 `wc -l`，零绝对路径、`preload()` 零缓存依赖）+ `tools/godot/prepare_godot_assets.py`（`225` 行）输出 `godot/assets/glb/`，冻结 `web/assets/` 零修改 | VERIFIED（25/25 目录资产、64/64 咖啡馆、70/70 杂货铺、0 贴图报错、0 缺失、`122–248 ms` 冷加载；保留 1 条 `props.glb` 双 UV 告警与退出 7 纹理 RID 警告待迁入） |
| 第一人称碰撞交互、铰链门与玩家动态灯具全流程 | `player_controller.gd`（`CharacterBody3D` 鼠标环视/WASD/Shift/碰撞/手持手电 `F`）、`world_loader.gd`（可开关铰链门 `E`）、`luminaire_system.gd`（5 类正式灯具 `1-4/P/G/Q/T/X` + `F5/F9` `user://` 存档） | VERIFIED（4/4 存取 `exactMatch=true`、全移除残光 `0.0000`、咖啡馆/杂货铺/三建筑共存零特供代码） |
| 校准自然光/夜海雾/清漆玻璃反射、SDFGI vs VoxelGI 边界与阴影稳定性 | `lighting_env.gd`（有界自动曝光 vs `0 EV`、天气切换 SDFGI 级联刷新、夜间清漆玻璃直接高光+盒投影 `ReflectionProbe`、局部 `VoxelGI` `571.3 ms` 对照） | PARTIAL / 原生替代待验证（静止阴影 `0` 像素越界、杂货铺封墙 `4.6×` 隔离；如实披露 SDFGI 动态家具 `-0.0013` 与旋转门不重算静态体素边界，记 `ENG-11`） |
| 单调墙钟长时性能（Apple M4 720p / 1080p / Low 档） | `benchmark_runner.gd`（`Time.get_ticks_usec()` + 原生 CPU 计时 + `pmset -g therm`）：720p 单栋 `3×60s` & 三栋昼/夜各 `60s` 均 `60.00 fps`，互动+6 次切天气 `59.94 fps`（峰值 `21.26 ms`），Low 档省 `-306 MB` VRAM；1080p 三栋晴 `60.06 fps`、单栋 6 灯夜 `57.16 fps` | PARTIAL（M4 原生达标；Godot Metal `gpuMs=0.0` API 局限；Windows/独显/核显/移动均 `NOT_RUN`） |

## TE-G02 扩展（Godot 4.7.2 Forward+ 正式生产转轨与海边小屋第一阶段迁移）

| 能力 | 实现与验证路径 | 当前状态与边界 |
|---|---|---|
| 脱离仓库独立发行管线与双端打包 | `tools/godot/sync_godot_resources.py` + `godot/export_presets.cfg` + `godot/assets/data/manifest.json`；实际导出 macOS Universal `.app`（`332 MB`）与 Windows x86_64 `.exe`（`273 MB`） | VERIFIED on macOS（已复制至 `/tmp/te-g02-detached-app/` 脱离源码启动，冒烟 5/5 存档与三场景切换通过，10× 重载零泄漏）；Windows 导出成功、实机 `NOT_RUN`；退出 7 纹理 RID 告警留档 `ENG-12` |
| 统一物品/灯具摆放物理契约与手持手电共享 | `godot/assets/data/items_contract.json` v1.0.0 + `luminaire_system.gd:validate_placement()` + `player_controller.gd:bind_held_flashlight_contract()` | VERIFIED（9/9 合法/天空 miss/竖墙/跨面/固定吊灯/贴墙穿模/移动失败保原位/跨世界防串档全部通过，零固定高度 fallback，手持手电 100% 共享契约） |
| 海边小屋第一阶段迁移（客厅/卧室/餐厨/门廊/坡地庭院） | `tools/godot/build_cottage_phase1_glb.py` -> `cottage_a87_phase1.glb`（415 有效网格）+ `world_loader.gd`（`HeightMapShape3D` 坡地 + 前门/卧室移门 + A8.5 实灯，零小屋特供渲染） | PARTIAL / READY_FOR_OWNER_REVIEW（真实物理走动从坡地经石阶/门廊穿前门进入客厅通过；720p 真实行走 `112.52 fps`、夜 14 灯 `79.16 fps`、三建筑回归 `118.34 fps`；1080p 夜 14 灯 `43.22 fps` 与 2 GB VRAM 记 `ENG-12`；海洋/雨窗/壁炉火焰/植被精修/猫咪保留至后续阶段） |
| **TE-G03 海边小屋完整环境与生活体验**（A7 海洋/浪花、A8 海岸地表与 1,587 户外植被/岩石、3D 屋顶遮挡雨、公共雨窗、7 舌壁炉 `H`、5 轨 CC0 空间音频低通遮挡、门板常驻真实碰撞、落座 `C` 与全量会话存档） | `godot/shaders/{coastal_ocean,coastal_terrain,rain_drops,rain_window,hearth_fire}.gdshader` + `audio_environment.gd` + 升级版 `world_loader.gd` / `lighting_env.gd` / `player_controller.gd` / `main.gd` + `cottage_a87_phase1.glb`（6 层美术恢复+贴图压缩）+ `outdoors_a8.glb` | **PARTIAL / READY_FOR_OWNER_REVIEW**（脱离仓库 macOS `.app` 实测通过：`allDoorShapesAlwaysEnabled=true`、前门开态门板物理阻挡 `PASS`、9/9 摆放契约 `PASS`、5/5 CC0 音频低通遮挡 `640→3702→18000 Hz`、壁炉关零残留 `-80 dB`、VRAM 降至 `1.55 GB`；M4 720p High `57.83 fps`，1080p Medium 晴天海岸 `59.46 fps` / 雨夜壁炉全灯 `46.46 fps`；Windows 运行态 `NOT_RUN`；待负责人最终美术签收，未启动 `G04` 猫咪/小镇） |
| **TE-G04 公共可复用写实动物陪伴框架、门状态联动导航与 C0 环境收口**（32 骨 9 动画写实狸花猫、CC0 呼噜/轻叫音频、原生 `NavigationRegion3D/NavigationLink3D` 实时门开关联动、克制互动与深睡/危险边界、跨建筑 Cafe 复用、C0 公共反射探针与白昼采光收口） | `godot/scenes/CatCompanion.tscn` + `godot/scripts/cat_companion.gd` + `godot/assets/data/{cat_archetype,cat_license_manifest}.json` + `tools/godot/{fetch_and_build_cat_asset,generate_cat_audio}.py` + `world_loader.gd`（共顶点导航网格 + `_create_room_reflection_probe()`） | **PARTIAL / READY_FOR_OWNER_REVIEW**（脱离仓库 macOS `.app` `281 MB` 全量实测通过：BlenderKit Royalty-Free 合规校验且公开仓隔离原始模型、0 贴图报错、12/12 交互通过、卧室/前门开闭联动导航全通、Cafe 零改码复用通过、10 分钟压测 `600.0 s / 67.07 m / 48 状态切换 / 20/20 onFloor / 零泄漏`；同条件 Cat ON vs OFF：1080p Medium 晴 `57.24` vs `58.02 fps`、夜 `48.80` vs `52.40 fps`，720p High 晴 `57.84` vs `57.94 fps`、夜 `57.56` vs `59.68 fps`；夜间动态阴影重绘记 `ENG-13`，Windows `NOT_RUN`，未启动 `G05` 玩法/NPC/小镇） |
| **TE-G05 微型海边生活闭环、猫咪 P0 修复、有限 `ENG-13` 预算与 W0 Web 早期评估**（潮间带 12 处岸边拾取、数据驱动背包与真实所有权契约、`items_contract.json v1.1.0` 灯具+非灯具装饰品、显式小屋↔杂货铺切场与原子兑换、原子 `v2` 存档+v1 迁移/损坏恢复、猫 `sleep/rest` 去扭曲接地 + 隔墙抚摸拦截 + 平滑转向 + 语义座椅解耦、`ENG-13` 夜间阴影预算、真实 Chrome 158 WebGL2 W0 评估） | `godot/assets/data/{items_catalog,items_contract}.json` + `godot/scripts/{inventory_system,shore_foraging,life_loop_ui,g05_verify_runner}.gd` + `tools/godot/{generate_g05_audio.py,verify_web_w0.mjs}` + 更新版 `main.gd / cat_companion.gd / luminaire_system.gd / world_loader.gd / lighting_env.gd` | **PARTIAL / READY_FOR_OWNER_REVIEW**（W0 裁决 **`WEB_LIMITED`**——Chrome 158 可运行 5 Shader+猫+IndexedDB 但 `.pck=118.86 MiB`、20 Mbps 冷启 `59.97 s`、无 LightmapGI 白昼室内塌陷且未加密 PCK 具 BlenderKit 拆包风险，维持原生+Cloudflare R2+发卡主线；原生脱离仓库 `.app` `281 MB` 实测 `3/3` 完整生活闭环 PASS、生产模式关无限刷物、G04 100% 回归 PASS、`1080p Med` 雨夜由 `48.80 fps / 2,561 DC` 提升至 `57.14 fps / 1,940 DC`（`-24.2% DC`），`720p High` 雨夜 `59.68 fps`；Windows/Safari/移动 `NOT_RUN`，猫最终美术与 `WET-01/PROP-07/ENG-12/ENG-13` 均维持原状态待负责人签收） |
| **TE-G06 正式产品品质收口与 W1 Chrome WebGL2 原生 `LightmapGI` 最小烘焙验证**（隔离工程官方 UV2+GPU 昼/夜烘焙、精确子集求等价兑换+7/7 回滚、原子事务存档 10/10 失败注入+3 进程断电恢复、跨场景 `world_states` 持久、3D 射线隔墙拾取拦截、`coastal_entry_bay` 隐形门洞碰撞修复、正式产品菜单/轻引导/零开发杂讯、SIL OFL `NotoSansSC` 字体、云天/地貌/三层雨窗/壁炉火星/原创 CC0 贝壳与杂货铺陈列、Wikimedia PD/CC0 真实猫声与贴地静坐收口、真实键鼠全流程录屏与 60 s 压测） | `experiments/w1-web-lightmap/` + `tools/godot/{verify_web_w1.mjs,build_g06_coastal_props.py}` + `godot/assets/{fonts/NotoSansSC-Regular.otf,glb/coastal_forage_props.glb,audio/cat_{purr,chirp}.wav}` + `godot/shaders/coastal_sky.gdshader` + `godot/scripts/g06_verify_runner.gd` + 升级版 `inventory_system / main / shore_foraging / life_loop_ui / cat_companion / lighting_env / world_loader.gd` | **PARTIAL / READY_FOR_OWNER_REVIEW**（W1 裁决 **`WEB_ROOM_CANDIDATE`**——Chrome 158 真实 `LightmapGI` 总 gzip `74.88 MiB`、本地冷启 `4.89 s` / 20 Mbps `33.31 s`、60 s 真实键鼠 `60.01 fps`、`p95=18.3 ms`、生产 QA 隔离 PASS，诚实保留单房间边界与 `index.pck` 许可限制；原生脱离仓库 `.app` `289 MB` 实测 `allCoreRealInputPass = true` (`58.12 fps`)、7/7 兑换回滚、10/10 存档注入+3 OS 进程恢复 PASS、1080p Med `57.94 / 53.46 fps`、720p High `57.92 / 59.70 fps`、G04/G05 100% 回归与 30× 重载零泄漏；猫真实蜷缩睡眠仍 `OPEN`，Windows/Safari/移动 `NOT_RUN`，Metal GPU timer `NOT_AVAILABLE`） |

## G07 水下世界继承

[产品路线](../PRODUCT_ROADMAP.md) · [历史实物与许可证矩阵](TE-G07-HISTORICAL-INHERITANCE.md) · [G07 预登记](TE-G07-PREREGISTRATION.md) · [G07 实测](TE-G07-AUDIT.md)

| 能力 | 来源与边界 | 状态 |
|---|---|---|
| Reef Canyon 浅礁、礁谷及海床 | 原 Web 地形、Poly Haven 扫描轮廓与历史生态转换。原始全海域分块、沉船与更多生态待迁 | PARTIAL |
| 浮潜、自由潜、返岸 | 转译原方向推进与安全返回，复用 CharacterBody，水肺装备归未来阶段 | PARTIAL |
| 捕捞与岸边赶海 | 可采 IDs 接入同一背包、兑换、所有权和事务。旧 Web 积分留在原版 | PARTIAL |
| 灯塔、栈桥、小舟与船舱 | T01 Web 管线及运行证据保留，Godot 套件与碰撞待 G08 授权 | DEFERRED |
| 小镇、剧情、交通、经营及可选双人 | 产品路线保留阶段、依赖和验收入口 | DEFERRED |

## G08 连续街区

[历史继承增量](TE-G08-HISTORICAL-INHERITANCE.md) · [预登记](TE-G08-PREREGISTRATION.md) · [接力](../../handoff/TE-G08_RESUME.md)

| 能力 | 恢复范围 | 状态 |
|---|---|---|
| 真实步行与同一海岸 | 三栋生产建筑通过步道、入口、原 T01 桥艇和 G07 水域连续运行 | PARTIAL |
| 建筑身份和持久化 | 稳定实例、模板、门、柜台及局部坐标。沿用 G06/G07 交易、持有、摆放和事务 | PARTIAL |
| 区块和导航语义 | 公共街道和桥面导航，港区异步资源、实体释放及滞回。G09 居民、对话和任务等待授权 | PARTIAL |
| 原艇货仓与航行 | T01 证据留档。当前支持开放泊位艇登离船。原驾驶和货仓行为留待后续 | DEFERRED |

## G09 居民基础

| 能力 | 实现与核验入口 | 状态 |
|---|---|---|
| 三名居民人形及动作 | 同一 Godot 实体控制、许可明确的 Rocketbox 衍生资产、米制局部或世界活动路线 | PARTIAL |
| 对话与任务 | `resident_life.gd`、可校验本地数据，复用可选玩法、捕捞记录、背包及事务存档 | PARTIAL |
| 公共空间运行 | 既有建筑实例、门联动、物理避障，待多角色扩展和动态阴影门禁 | PARTIAL |

[预登记](TE-G09-PREREGISTRATION.md) · [接力](../../handoff/TE-G09_RESUME.md) · [资产许可](../../godot/assets/residents/LICENSES.md)

## G10 序章与持续海边生活

| 能力 | 实现 | 状态 |
|---|---|---|
| 三幕序章、自由收束 | 数据定义章节与可跳过读信，任意居民次序，零交易也能收束 | PARTIAL |
| 公共剧情事件与关系 | 成功业务事件、有限聚合、标签关系、G09 v1 只读迁移 | PARTIAL |
| 最小浅礁再生 | 正常模拟时钟、离水远离、稳定点位和代次、原交易和事务 | PARTIAL |
| 第一帧加载提示与避雨 | 原生启动 UI 与数据避雨点，性能历史门槛继续保留 | PARTIAL |

[预登记](TE-G10-PREREGISTRATION.md) · [序章](../narrative/TE-G10_PROLOGUE.md) · [接力](../../handoff/TE-G10_RESUME.md)

## G11-A 光照与陆上环境

| 继承能力 | 本轮生产 | 状态 |
|---|---|---|
| A4.1 昼雨连续、A5 灯与 A8.5 壁炉、G06 可摆放台灯 | 公共固定灯构造，扩散灯具与定向手电分别保留，壁炉恢复遮挡与短距离暖光，继续使用原天空、环境与 GI | PARTIAL，最终美术及 G11-B 壁炉视觉待验收 |
| A8 原岸岩和植被，G08 小镇与 T01 海岬航标 | 恢复原扫描的纹理及连续表面，原路径重修码头坡度，消除旧远景塔身重复内容。可复现资产与许可见 [合规记录](../../godot/assets/town/LICENSES.md) | PARTIAL，斜坡双向和旧档上坡实机通过。完整海岸与水下品质待验收 |
| G10 序章、可持续捕捞与父级存档 | 保持历史键鼠操作及剧情契约。操作说明收进菜单，摆位提示使用中文和明确失败原因 | 延续 G10 证据，交易与任务未改动 |

## G11-B 动态水下与资产质量

| 继承能力 | B 生产路径 | 状态 |
|---|---|---|
| G07 历史 Reef Canyon、G08 砂石起伏、G10 水下采集与再生 | 原试玩焦散图集，公共水柱及海草材质、原水下地形和碰撞、共享表面可见光。保留稳定采集与交易记录 | PARTIAL，视效及完整生态待验 |
| A8 原岸岩与植被、G11-A 地表和码头 | 资产目录替换模块破面，地表采样接地，近远 LOD 与可踏道路侧坡，维持原码头路由 | PARTIAL，人工全角度验收待做 |
| G06 环境声、G09 居民和既有猫 | 连续浮潜声场、室内外遮挡和咖啡馆兼容动作，保留已验猫姿势与行为 | PARTIAL，人工听感、工作、坐姿与猫真睡仍开放 |

### TE-G11-B.1 公共光学与玻璃

- 继承 Reef Canyon 的地貌、路线、砂石贴图、海草图集、原波面聚光生产链。共享水体分开太阳入射和相机视线衰减。历史浅礁对照和 B.1 当前证据见 [交接](../../handoff/REVIEW.md)。水下美术保持 PARTIAL。
- 原箱形探针保留镜面反射。漫反射回到现有公共 GI 与环境。住宅和模块建筑使用同一雨窗着色器，模块屋顶与降雨遮挡沿用公共装配，居民继续使用原角色资产与稳定 ID。

### TE-G11-C.0 稳定性检查点

- 保留 G11-B.1 的光学、探针、原档渲染、房间和稳定资产 ID。记录了室内灯具投影与 SDFGI 的原生逐项测量。失败的投影范围候选留在 Git 检查点，生产使用原投影路径。
- 正常退出将循环环境音交回音频线程回收。保留关闭窗口和菜单的退出入口。资源类型、短程复用与残余问题见 [接力](../../handoff/TE-G11_RESUME.md)。

### TE-G11-C.0.1 阴影与配光继承

- `54d66cd` 的小屋 G05 定向餐灯和门廊灯从 G11-A `open-shade` 数据走原单面 Spot。床头 Omni 3.9 m，原样无实时阴影。壁炉继续为 3.2 m 独立阴影 Omni。玩家灯具、省电以外的全部角色投影和水下手电继续走原公共路径。
- 有金属灯罩的模块吊灯宽角 Spot 样本虽提高咖啡馆 FPS，同位画面出现配光断带，已回退。保留六面 Omni 和原配光，使用原生距离淡出处理远处模块灯阴影，雨夜方向光保留近处四级投影。两个候选的边界和实际结果见 [接力](../../handoff/TE-G11_RESUME.md)。

## TE-G12-SPACE

候选 A 的空间遮挡与静态投影合批可复现降低提交。原生小屋和浅礁通过，咖啡馆失败。默认沿用 C.0.1 渲染路径。5 分钟跨区复测完成，进程退出仍有 7 Texture RID 与 11 个对象告警。B 绑定成功，净收益不足，邻区切换退化，BLOCKED。[独立 QA](../../handoff/TE-G12_SPACE_RESUME.md)

## TE-G13 产品画质

独立 FSR 2 0.77 与 G12-A 组合通过所测 M4 性能门禁，内部 1478×831，输出 1920×1080。真实动态画质为 PARTIAL。原生咖啡馆旧门禁维持 FAIL。[独立 QA](../../handoff/TE-G13_RESUME.md)

## TE-G14 猫咪陪伴

沿用 G04–G06 骨架、物理交互、语义导航及空间音频。G14 独立实测覆盖自然接近、主动休息、关门导航、E 抚摸及猫存档跨进程恢复。侧卧预览已实跑，但贴地动作未达标，正式睡眠 BLOCKED。[开发接力](../../handoff/TE-G14_RESUME.md)

G14.1 保留原猫骨架、语义导航、互动遮挡和存档字段。直走同步改用实际求解位移，空间声音继续汇入 Master。音频分轨、蒙皮足端与 Godot 轨迹可复现。急转自然度 PARTIAL、真睡 BLOCKED、独立听感与性能 NOT_RUN。[开发接力](../../handoff/TE-G14_1_RESUME.md)

## TE-G15 浅礁生态一期

继承 Reef Canyon 的历史鱼、扇贝、海草、焦散、水域和 G10 可再生资源。鱼群沿短路线使用真实海床净空及尾部形变，活扇贝复用公共交互、库存、交易及存档契约。开发已实走入水、捕捞与返岸。完整日志、更多物种和独立门禁继续保留。[接力](../../handoff/TE-G15_RESUME.md)

G15 独立实机验证活扇贝与冠螺共同进入 3 值兑换、跨进程恢复及离区再生。小屋和浅礁原性能门禁通过，人工听感 NOT_RUN。 [独立 QA](../../handoff/TE-G15_RESUME.md)

[G16 有限连续水域与历史体验继承](../../handoff/TE-G16_RESUME.md) 独立 QA 已完成，整体 PARTIAL。跨区、往返和两段性能已过本轮门槛，旧远景斜壁保留待办。旧浅礁扩展至相邻深水，历史种子与资产复用，新增区域暂无持久采集点。历史延期项目保持原状态。

[TE-G17 沉船探索一期](../../handoff/TE-G17_RESUME.md) 独立 QA 完成，整体 PARTIAL，正式美术待评审。恢复历史沉船外部、岸架接续、一次发现及三处可再生资源。沉船舱内、旧日志、水肺、章鱼洞及剩余历史物种仍属后续。

[TE-G18](../../handoff/TE-G18_RESUME.md) 独立 QA PARTIAL。WORLD-REEF P0 自然接续 FAIL，候选原朝向右侧仍见床面硬截，已回退 G17 地形并暂停扩张。PLAY-CATCH 手记通过两代实采、重复拒绝、兑换保留、旧档与重启。退出资源告警及原有延期项继续开放。

[G19 隔离世界核心](../../handoff/TE-G19_RESUME.md) 独立 QA PARTIAL。bluetime 72c124f 海床算法、两向扩展、分块及生态重建通过。tidehaven 95d766b 的岸线锚点通过，侧向陡壁导致自然岸线 FAIL。正式试玩继续沿用 G18 回退版 520a162，暂停正式整合。

## TE-G20 海岸地形制作与可回退世界整合

[TE-G20 独立 QA 接力](../../handoff/TE-G20_RESUME.md) **PARTIAL**（维持 G18 默认不切换）。冻结 G19 远海核心不动，新增可逆坐标桥（`coast_coords.gd`）、可编辑 EDT 海岸高程/材质源（`coast_design.json` + `build_coast_terrain.py` -> `coast_height.bin`/`coast_mask.bin`）、多材质三平面海岸着色器（`coast_surface.gdshader` + `reef_substrate.gdshader` 去拉伸）、14 处 5 点接地扫描岸岩与统一流式世界（`coast_world_stream.gd`）。独立 QA 实测：隔离切片自然海岸与碰撞通过；`--g20-coast` 候选全流程出屋/下水/跨区/沉船发现/实采无重复/原子兑换/手记/新进程读档、两趟往返卸载重建及 `--g20-fail-east` 缺块回撤全部通过。两项未过项交回外审：(1) 1080p FSR2 0.77 跨区 30 s `34.94 FPS / P95 38.27 ms`、雨夜带猫亮灯小屋 `35.41 FPS / P95 44.43 ms`（FAIL；同会话 G18 默认对照 `50.41 FPS / P95 20.79 ms` PASS，定位为 324 块常驻三平面海岸分块并发提交开销）；(2) 北侧非预设视角鹈鹕岬 `W.x=21.93` 陆上接缝存在直边材质色差。

### TE-G20.1 海岸运行时预算与接缝收口（独立 QA PARTIAL，性能门禁全通过）

[TE-G20.1 独立 QA 接力](../../handoff/TE-G20_1_RESUME.md) **PARTIAL**（两段 30 s 性能门禁与受影响契约全部 **PASS**，维持 G18 默认待负责人批准）。完成同进程 A/B/A 因果消融、地理材质分档（25 近岸块 `coast_surface` + 297 远海块轻量 `reef_substrate` + 陆/水分支跳过）、物理水线滞回可见性预算（水上/浅滩 `max_y > -4.5m` 永保可见，干地内陆推迟纯深水外海块生成）及 `W.x=21.93` 窄色域过渡与 `-0.012 m` 裙边修正。独立 QA 实测（1080p FSR2 0.77, G12-A）：跨区 30 s 动态加载（85 块）`59.94 FPS / P95 18.91 ms` PASS；雨夜带猫亮自购灯小屋 30 s `49.80 FPS / P95 21.31 ms / Max 25.82 ms` PASS（同会话 G18 对照 `49.84 FPS / P95 21.30 ms`）；两趟往返卸载重建、缺块回撤、稳定 ID/沉船/原子交易/新进程读档全通；水下细缝消除，北侧鹈鹕岬大幅收敛仅留极轻微脊线明暗差。偶发高频视角交替抖动 `RENDER-JITTER-01` 经 70+ 场景诊断与负责人 F8 人工试玩均未复现，按外审决议记 `OPEN / INTERMITTENT`（根因 `UNKNOWN`、`NOT_REPRODUCED`，不标 `FIXED`/`PASS`），F8 实时抓帧脚本已持久化至 `tools/godot/g20/diag_live_capture.gd`。

[TE-G21 开发接力](../../handoff/TE-G21_RESUME.md) **`READY_FOR_QA`**（历史海洋生命与可选水肺音频恢复一期，限定 `--g20-coast` 候选世界，维持 G18 默认不切换）。从冻结 `bluetime@72c124f` 恢复两种互补海洋生命：(1) 底栖可捕捞**礁岸泥蟹**（`mudflat-crab.glb` + `crab-color.webp`，CC-BY-4.0 `ffish.asia`，4 关节雕塑螯 + 8 足三节步态贴地 IK + 自主漫步/举螯警示/侧逃，接入 `CoastWorldStream` 分块、`ShoreForaging` `E` 键捕捞与继承水下 ping 音、`InventorySystem` `reef_crab` 贝壳值 2、潜海手记 `J`、杂货铺兑换与卸载重入不刷物）；(2) 浮游纯观赏**海月水母**（项目原创双层伞体 + 4 粉红马蹄生殖腺 + 4 褶皱口腕 + 16 辐管 + 72 触须 + `moon_jelly.gdshader` GPU 搏动，严格钳位水层且不可捕捞）；(3) 浅礁代表区 `tile (0, 1)` 弯扭多叶片海草草甸；(4) 默认关闭的可选 CC0 水肺呼吸音效模式（`N` / `--scuba-audio`，`scuba_breath_01..04.mp3`，零氧气惩罚，附 14 s 真实 Master 混音样带，人工听感 `NOT_RUN`）。开发核查均通，室内 `_above_water_far` 全隐藏 `G21Life`（同条件绘制增量未测），正式 30 s 性能门禁（需插电关闭 `lowpowermode`）与完整键鼠实操留待独立 QA。

[G21 独立 QA](../../handoff/TE-G21_RESUME.md) PARTIAL。泥蟹两代真实捕捞、实体重建、店内兑换与跨进程手记恢复 PASS。现有泥蟹未继承历史显式礁石避障，水母近身拒捕与人工音画未签收。已通过两段性能门禁，雨夜补样 P95 22.873 ms 接近 23.012 ms 门槛。G18 默认隔离复验通过。


- G21 公共 QA 输入：阻尼反馈、容忍区、输入处理等待及跨静止帧角度反转诊断已在真实 Godot 验证；不改变正式玩家控制。旧 1.187 差值来源 UNKNOWN，正式 RENDER-JITTER-01 保持 OPEN。详见 [G21 接力](../../handoff/TE-G21_RESUME.md)。

- **DS-R01 · G22 集成核查 PARTIAL**。已审源 c960bda，独立树交接 a6f311f。原生 A/B 双方均为 2498 帧，修复 0/2498（2501 为旧台账笔误）；独立复跑中心侵入 107→0、足迹指标 1411→0。8 点查询环 0.24 m + 球半径 0.06 m，属于抽样探测范围，已验证姿态的实际外缘约 0.32–0.50 m；独立动态外缘仍见局部交叠。三个开发 JPEG 原件均 1920×1080。59.36→59.38 FPS 仅代表局部 A/B 帧窗；独立合成最坏约 10–15 ms/蟹，不外推到正常跨区。旧完整回归结果为留存 JSON，原命令未完全绑定至相同回归入口，G22 未重做。见 [G21 收口](../../handoff/TE-G21_RESUME.md)。

## TE-G22 海上交通一期 · 独立 QA PARTIAL

[源码与原生接力](../../handoff/TE-G22_RESUME.md)。T01 原始导航、世界状态和历史船体在 95d766b；G08 原件与许可见 [G08 历史矩阵](TE-G08-HISTORICAL-INHERITANCE.md)。原船体/泊位/栈桥复用，3.15 m/s 历史前进参考及独立环顾；现有 G20 权威床高、分块预取、形状查询、G21 潜捕和公共水面共用。原船 32 件上限继承，增加按件双向转移，只有随身袋参加精确兑换。旧档默认船位、新进程船状态、交易回滚与默认隔离均有定向证据。开发跨区短测为 59.87 FPS / P95 19.828 ms。历史 G21 PARTIAL、退出 FAIL、RENDER-JITTER-01 OPEN 保留。

独立 QA 复验 BOAT-01～05 均 PASS。两条键鼠注入路线包含栈桥离靠、潜捕返同艇及两次约 47 m 真实游离后的实体挂卸。持久化、事务及定向障碍与缺块通过。正式晴天连续航行 94.53 m，59.80 FPS / P95 19.295 ms；雨夜自购投影灯与猫，49.57 FPS / P95 21.801 ms。人工舒适度和音画 NOT_RUN，雨夜退出告警仍见，历史 RENDER-JITTER-01 保留 OPEN。建议 READY_TO_ADVANCE，待最终外审与负责人裁决。[独立 QA 门禁与原始证据](../../handoff/TE-G22_RESUME.md)

## TE-G23 海边小镇主体建设一期

在 G22 独立 QA 本地检查点之上扩建，保留 G18 默认和 G21/G22 回退。平面数据位于 [G23 候选布局](../../godot/assets/data/worlds/coastal_town_g23.json)。原三栋可进入建筑和实体灯塔继承。新增八栋建筑使用五类屋顶与门面形态，复用有据可查的 G08/G11 石材、灰泥和木纹。同组几何按建筑与材料合批，细节按距离收束，阅览室进入 G12-A 空间装配。新增区渔人沿用原任务和身份，候选追加路线。船只、货仓、公共流式、海面及生态脚本继承。

T01 的临岸建筑、路径与港区语义见固定 95d766b 的 geo.js、world-driver.js 和 coast-art.js。G23 使用 Godot 原地理与现行物理路网，保留米制、入口、地面支撑和岸线动线。地面配准、原生路线、存档证据见 [开发接力](../../handoff/TE-G23_RESUME.md)。

v3 继承上述八栋的稳定 ID、模块、海岬阅览室和原有承载修正。独立盐风街增加十五栋及通勤路，原世界三栋与新增二十三栋按新口径计数；灯塔留作导航地标。沿用 G20 坐标和 G12-A 装配，候选陆地承载另有只在 G23 启用的可编辑路网数据。新增渔人潮讯站室内，复用原对话及任务 ID，供应近区家具并在远区释放渲染实例，保留缓存。旧存档可迁入，v3 存档标记限制在候选入口使用。[布局与蓝图语义](TE-G23-TOWN-LAYOUT.md) · [原始验证记录](../../handoff/TE-G23_RESUME.md)

独立 QA 复核 26 栋有效规模及 5 栋室内承诺，确认 23 栋新增、镇中心 15 栋及六种新增形态。渔人旧对话在潮讯站可触发，G22 原生海上档和含活动任务、摆放灯具的重叠位置夹具均迁入，G22/G21/G18 回退模式拒载候选档。街区、雨夜及晴天驾船三段正式 30 秒性能通过。近家住宅支路反向碰撞为阻断，局部修复试验失败后撤回。[独立 QA 原始证据](../../handoff/evidence/te-g23-v3-qa/) · [接力](../../handoff/TE-G23_RESUME.md)

### G23-R01 S1 · 空间能力继承

基于冻结 G23 v3 原生测绘，保留 26 栋、23 栋 G23 新增、六种形态和五处可进入室内的工程能力。S1 提交十栋迁入独立盐风街的总平面，保留原十五栋镇区、小屋、G22 私用泊位与交互、海洋与存档能力。四张原生固定视角记录现状，方案通过独立体块分析检查。近家产品 P1 与旧住宅支路通行 P1 均待关闭，S2 施工及迁移后功能须由后续验证。[S1 总平面与原始证据](TE-G23-R01-S1.md)

### G23-R01 S2 · 私人小屋与自然镇区

R01 候选复用 26 栋、六种形态、五处室内，独立镇区集中 25 栋。迁移集中于候选布局、步行接驳、真实门和居民锚点。公共海床、渲染、角色胶囊、船与货仓保持。实际输入通过一期家镇往返、五处室内门槛、三栋迁移室内交互和原泊位短航。v3 旧档局部变换、所有权、关系、任务及旧版拒载证据保存。正式性能、双趟生命周期及产品实机签收待后续门禁。[实际布局、验证与复现](TE-G23-R01-S2.md)

R01 独立 QA 复核原近家受阻点双向与同泊位短航。限定修复潮讯站门外路肩，原生复跑通过。北坊杂货铺原生 UI 成交并保留货仓，出店后到主巷的接驳仍有碰撞失败。咖啡馆可用海窗长凳并恢复站姿，独立门廊双向受店员阻挡。两次同进程通勤资源样本和三段正式性能通过，工程门禁保持 HOLD。v3 存档空间变换、延迟迁移和四个回退入口留有独立证据。[QA 接力](../../handoff/TE-G23_RESUME.md)

### G23-R01 S3 · 旧店入口局部修复

杂货铺旧门保留稳定 ID，R01 旧店接驳只改本地坡面控制点，显示、碰撞与导航沿用同一几何。原生输入走通主巷至门内、反向及偏轴，保留对话与兑换界面。咖啡馆保留五个路线索引、店员、活动与 24 秒门廊停留，原生双向过门、对话及旧停留位姿的 F5/F9 跨进程恢复通过，随后自然返回柜台。原潮讯站接驳双向复查。已核对早先晴航样本的采样链及生产树，沿用此前正式样本。历史空间、船只货仓、生态、双趟生命周期和旧存档证据继续有效于其原检查点。阶段候选等待开发预审，产品签收及生产 HOLD。[S3 接力与证据](../../handoff/TE-G23_RESUME.md#r01-s3--局部施工与原生交接)

S3 最终定向独立 QA（零生产源码修改，实测 `b929db8b619287442f7e6bb0f175aa89d54b4e18`）复核通过：北坊杂货铺原卡点双向（3.2 / 3.9 mm）与偏轴通行、361 物理帧着地与接驳碰撞、原生 UI 兑换（陶杯 0→1、贝壳值 8→6、货仓不变）通过；咖啡馆柜台与新门廊 24 s 停留两时相双向进出、对话、坐立离店、往返门口让行无卡死、旧 R01 S2 档旧停位兼容恢复、跨进程 F5/F9、避雨及恢复晴天正常活动通过；潮讯站双向、北坊 9 路点短观察及 v3/G22/G21/G18 隔离拒载均通过。工程门禁建议 `READY_TO_ADVANCE`，负责人产品签收、人工音画与 Windows 仍 `NOT_RUN`。[S3 独立 QA 证据](../../handoff/TE-G23_RESUME.md#r01-s3--最终定向独立-qa-交接)

## TE-G24-COAST-LIFE · 自然海岸生活一期（独立 QA `PARTIAL` / 工程门禁 `PASS`）

负责人已批准 G23-R01 技术收口与现行家镇布局并授权进入 `TE-G24-COAST-LIFE`（分支 `te-g24/coast-life`）。新增显式候选开关 `--g24-coast-life`（移除干净回退 G23-R01，默认 G18 不变），由非持久模块 `godot/scripts/coast_life.gd` 与 `godot/assets/data/coast_life_g24.json` 装配：(1) S1 复用 7 处实测接地 Poly Haven CC0 扫描岸岩与 13 处 A8 上滩草簇，保留海窗视野、12 处赶海点与原泊位；(2) S2 在 Blender 自制原创 CC0 关节海鸥 `seabird_gull.glb`（1,056 三角面 / 46 KiB），实现 4 只盘旋海鸥 + 1 只南湾礁石栖息海鸥（走近惊飞、远离回落）及从冻结 `bluetime@72c124f6` 提取的 CC0 海鸥实录 3D 低频鸣叫（雨夜隐藏静音、离岸进镇挂起、暂停同步）；(3) S3 在 `coastal_ocean.gdshader` 增加默认关闭的近岸波组破浪与回流丝网，并提取 `bluetime@72c124f6` CC0 海浪实录沿 9 点近岸样条追踪玩家，走 `AmbienceOutdoor` 自动继承室内低通与水下衰减。

**独立 QA 复核（最终被测生产源码 `a97fb1de3069eb967e625a833cb46024134cae99`）**：经外审授权完成一次 Shader 隔离修复（关闭 G24 恢复 `min(0.82, foam)` 与旧色值；开启 G24 后色值/上限/增量泡沫均受 `cove_mask` 限制并平滑过渡，海湾外像素差 `<= 0.0022`）。COAST-01～05 全部工程门禁实测 PASS：7 岩/13 草零悬浮、12 赶海点完整且实际 `E` 拾取贝壳 `0→1`、4 盘旋海鸥振翅滑翔无穿模、栖岩海鸥完整惊飞回落（`8.5 s / 误差 1 mm`）、室内闭窗/开窗/室外/潜水/天气/暂停声场通过、同进程两次离岸（`>106 m` 隐藏停音挂起、`<92 m` 恢复，区分挂起与 `CoastWorldStream` 真卸载）零节点/对象/资源/分块/显存增长、登艇驾行 `13.11 m` 返泊离艇与原生 `F5/F9` 零存档污染、5 级回退隔离（R01/v3/G22/G21/G18）全通；最终源码 3×30 s 正式性能门禁全过（近岸步行 `59.70 FPS / P95 21.580 ms`、雨夜带猫自购投影灯 `51.95 FPS / P95 20.588 ms`、晴天驾船跨区 `59.24 FPS / P95 20.296 ms`），盐风街 18 s 短观察 `59.61 FPS / P95 20.145 ms`。工程门禁建议 `READY_TO_ADVANCE`，产品门禁 `HOLD`，负责人主观音画与 Windows 仍 `NOT_RUN`。[独立 QA 接力与原始证据](../../handoff/TE-G24_RESUME.md)

## TE-G25-SEA-LIFE-PRODUCTION · 海洋生命与水下自然观察一期（PF2.0 / `QA_LEVEL=L1` 开发交接）

负责人已批准 Production First 2.0 永久生产制度及 G24 技术外审 PARTIAL 收口，授权从 `8443e8c8` 启动 `TE-G25-SEA-LIFE-PRODUCTION`（分支 `te-g25/sea-life-production`，最终被测生产源码 `cf67c96282bbc1a12e3ed7907d1a928015a133d4`）。新增显式候选开关 `--g25-sea-life`（移除干净回退 G24，默认 G18 不变），由非持久模块 `godot/scripts/reef_g25_life.gd` + `godot/assets/data/sea_life_g25.json` + 5 个水下着色器（复用 `reef_optics.gdshaderinc` 透射/焦散与 `CoastWorldStream` 权威床高/礁岩轮廓，零改写全局海床与存档结构）恢复 4 类冻结 `bluetime@72c124f6` CC0/原创海洋生命：(1) **2 只海龟**（Grab3D CC0-1.0，GPU 4 鳍完整划水滑行周期 + 床面/水面净空 + 近身轻柔避让）；(2) **2 只普通章鱼**（Innerscene CC0-1.0，`resting→alert→retreating→sheltered→returning` 五态 + 物理球探针绕岩寻庇 + 原版 `chromatophores` 皮肤变色 + 8 腕呼吸尾流）；(3) **14 株泡尖海葵**（项目原创双配色 89 触手，14/14 射线贴岩对齐 + Near/Far LOD + GPU 水流摆动）；(4) **3 处斑点花园鳗群落 / 28 只**（项目原创程序鳗体与沙洞口 + CC0 纹理 + 近身缩洞、远离渐进探出）。

**PF2.0 L1 最小原生自测**：M4 Metal 1080p Medium FSR2 0.77 原生走通小屋→浅滩→下潜观察四物种→游回上岸全流程；15.72 s 浅礁短观察 **`58.9 FPS / P95 20.47 ms`**（非正式 30 s QA）；室内/离水/盐风街远距自动挂起零绘制，返回水下零重复；三项回退与零存档污染合约全通。`DEV_GATE: PASS`，`QA_STATUS: DEFERRED_TO_MILESTONE`，`ENGINEERING_GATE: READY_FOR_REVIEW`，`PRODUCT_GATE: HOLD`，`PRODUCTION_GATE: HOLD`；负责人主观音画、Windows 及原生分辨率保持 `NOT_RUN`。[开发接力与证据](../../handoff/TE-G25_RESUME.md)

## TE-G26-REEF-HABITAT-PRODUCTION · 浅礁生态栖息地与海底景观一期（PF2.0 / `QA_LEVEL=L1` 开发交接）

负责人批准 G25 技术收口（独立 QA 延期至 `SEA-01` 里程碑）并授权从 `24372820` 启动 `TE-G26-REEF-HABITAT-PRODUCTION`（分支 `te-g26/reef-habitat`，最终被测生产源码 `85fc7d4cc9e116c650955c571fb98c7047443303`）。新增显式候选开关 `--g26-reef-habitat`（移除干净回退 G25，默认 G18 不变），由独立非持久模块 `godot/scripts/reef_g26_habitat.gd` + `godot/assets/data/reef_habitat_g26.json` + 2 个水下着色器（复用 `reef_optics.gdshaderinc`）构筑小屋东侧 5 分带连续浅礁栖息地（入口沙床与海草过渡、北侧珊瑚海葵台、中央受保护采摘留白区、东侧章鱼掩体与南侧珊瑚园、礁缘断崖海带观景带）。复用本地既有 CC0-1.0 Smithsonian 鹿角/脑珊瑚（22 株射线贴岩）、海草/断崖海带（14+9）、`pacific-herring.glb` 礁缘诱饵鱼群（12 条）及 12 块阶梯礁岩；另从冻结 `bluetime@72c124f6` 提取 4 类 CC0-1.0 资产——蓝吊热带鱼（2 群共 21 条，RGBA 透明鳍 + GPU 摆尾 + 轻柔避让潜水员）、海葵共生小丑鱼（6 条）、砂海星（4 只）及岩缝铅笔海胆（8 只射线贴岩），并在 G26 开关态启用海葵局部有机哑光质感改善。

**PF2.0 L1 最小原生自测**：M4 Metal 1080p Medium FSR2 0.77 原生键鼠走通下海游览 5 分带、实采既有 `reef_canyon_conch_01`（`0→1`）与返岸挂起；5 张实拍均使用真实第一人称 `player.camera`（挂接 `underwater_env` 蓝绿深水光学）；15 s 浅礁满载短观察 **`56.7 FPS / P95 21.43 ms`**（非正式 30 s QA 门禁）；三项回退与零存档污染合约全通。`DEV_GATE: PASS`，`QA_STATUS: DEFERRED_TO_MILESTONE`（并入 `SEA-01`），`ENGINEERING_GATE: READY_FOR_REVIEW`，`PRODUCT_GATE: HOLD`，`PRODUCTION_GATE: HOLD`；负责人主观音画、Windows 及原生分辨率保持 `NOT_RUN`。[开发接力与证据](../../handoff/TE-G26_RESUME.md)

## TE-G27-DIVE-EXPERIENCE-PRODUCTION · 可选潜水体验与呼吸同步气泡一期（PF2.0 / `QA_LEVEL=L1` · 技术 PARTIAL 收口）

负责人批准 G26 技术 PARTIAL 收口（G25/G26 独立 QA 继续延期至 `SEA-01`）并授权从 `c490a104` 启动 `TE-G27-DIVE-EXPERIENCE-PRODUCTION`（分支 `te-g27/dive-experience`，最终被测生产源码 `5e2171c93ccd04126398f04df9ed1e702c28edfb`，本地 HEAD `fc288858`，公开快照 `7fd9086c`）。增量将**真实玩家相机视觉证据规则**固化至 `AGENTS.md`。新增显式候选开关 `--g27-dive-experience`（移除干净回退 G26 与旧版 `N` / `--scuba-audio`，默认 G18 不变），100% 复用 G21 本地 CC0-1.0 真实呼吸录音（`audio_environment.gd` 增补 3 行只读 `scuba_breath_started` 信号），由非持久模块 `godot/scripts/dive_experience_g27.gd` 移植 `bluetime@72c124f6` 原创 `DiverBubbles`（固定 `420` 实例 `MultiMesh` 单绘制池 + `reef_bubble_g27.gdshader` Snell 折射全反射与扁球形摆动），并在历史 3D 装备模型缺失前提下提供低遮挡可关闭第一人称面镜边（按 `Y` 键随时开关，>92% 中心视野无遮挡）。保留无压力安静自由潜，切回自由潜停止新气泡并令存量自然消散，出水立即清理，零氧气倒计时、零生存惩罚、零新存档字段。

**PF2.0 L1 最小原生自测与技术收口**：M4 Metal 1080p Medium FSR2 0.77 原生键鼠与真实 `player.camera` 走通自由潜（0 气泡）→ 按 `N` 开启水肺并验证 2 轮完整呼吸脉冲（`152 → 0 → 137` 活跃气泡）→ 按 `Y` 关面镜边 → `Esc` 暂停冻结/恢复 → 按 `N` 切回自由潜并上浮返岸清理；水下全生态+气泡短观察按原始 `dev-verify-summary.json` 实为 **`16.79 s / 953 实绘帧 / 56.8 FPS / P95 21.76 ms`**（非正式 30 s QA，未复算 gzip）；三项回退与零存档污染合约全通。负责人已批准 G27 技术 PARTIAL 收口，`QA_STATUS: DEFERRED_TO_MILESTONE`（与 G25/G26 并入 `SEA-01`），实体装备缺失、气泡高光与面镜黑边偏重归 `QUALITY_BACKLOG`，负责人主观音画/水肺听感、Windows 与原生分辨率保持 `NOT_RUN`。[开发接力与证据](../../handoff/TE-G27_RESUME.md)

## TE-G28-WRECK-INTERIOR-PRODUCTION · 沉船内部探索一期（PF2.0 / `QA_LEVEL=L1` 开发交接）

负责人批准 G27 技术 PARTIAL 收口（G25/G26/G27 独立 QA 继续延期至 `SEA-01`）并授权从 `fc288858` 启动 `TE-G28-WRECK-INTERIOR-PRODUCTION`（分支 `te-g28/wreck-interior`，G27 文档补正与 G28 归档检查点 `fd9e1cf9`，最终被测生产源码 `a2363b72a8983e95b9ca6d763bfda80725325e67`）。实测现行 G20 连续世界 `HistoricalPointReyesWreck` 变换、开口、海床高程（与 `CoastWorldStream` 误差 `0.00 m`）及玩家胶囊后，保留原有扫描外壳、碰撞、发现 ID（`coast_wreck_point_reyes`）与三处可再生采集点零改动，在扫描东段真实船尾大破口（`X=65.35..70.34`）内新增显式候选开关 `--g28-wreck-interior`（移除干净回退 G27，默认 G18 不变）。由独立非持久模块 `godot/scripts/wreck_interior_g28.gd` + 2 个水下着色器构筑垂向净高 `>= 2.50 m`、双向可逆（东尾破口 + 右舷 `2.4 m` 宽破口 + 露天顶口）的半敞开木构残舱，复用 Poly Haven CC0 木纹与 `reef_optics.gdshaderinc`、移植 `bluetime@72c124f6` 原版 `hullBarnacles`（137 枚单绘制池）、复用合法 CC0 `coastal_forage_props.glb` 及本地 CC0 海胆/海星/6 条栖息鲱鱼，并提供接入既有 `J` 潜海手记的非持久观察线索，零存档字段、零氧气/恐怖压力、远距 `> 54 m` 与室内自动挂起。

**PF2.0 L1 最小原生自测**：M4 Metal 1080p Medium FSR2 0.77（披露沉船湾海面起点夹具 `(74.8, -0.45, 58.2)`，此后全程未修改胶囊真实物理与原生键鼠）真实 `player.camera` 走通下潜接近发现沉船 → 东尾破口游入 → 航海箱观察点触发非持久线索与 `J` 手记 → 舱内 `N` 键水肺气泡（峰值 `152`）并切回自由潜 → 右舷宽破口可逆游出 → 原生 `E` 实采既有 `reef_coast_s2_0_wreck_scallop`（`0→1`）→ 空格安全上浮；15.22 s（`913` 实绘帧）全栈沉船短观察 **`60.0 FPS / P95 18.42 ms`**（非正式 30 s QA）；9/9 胶囊净空路点与三项隔离回退合约全通。负责人已批准 G28 技术 PARTIAL 收口并并入 `SEA-01` 里程碑 L3 集成验收。[开发接力与证据](../../handoff/TE-G28_RESUME.md)

## SEA-01 · 海洋体验里程碑集成验收（G25–G28 · PF2.0 / `QA_LEVEL=L3` · 技术 PARTIAL 收口）

负责人批准 G28 技术 PARTIAL 收口并启动 `SEA-01` 海洋里程碑 L3 集成验收（分支 `qa/sea-01`，公开快照 `18400ae0`，零生产改码验证生产源码 `a2363b72a8983e95b9ca6d763bfda80725325e67`），随后批准 **SEA-01 技术 PARTIAL 收口**并进入 `SEA-ART-A01`（人工音画与产品门禁仍 `HOLD / NOT_RUN`）。四类门禁补正口径：(A) 单进程海洋大闭环 PASS，北坊杂货铺兑换为真实航行档派生的北坊位置夹具独立短切片（非连续步行进镇）；(B) 浅礁全生态共存、花园鳗 `reemerged`、水肺与沉船双通道 PASS，章鱼 14 s 自然窗达 `returning` 未落回 `resting` 记 `PARTIAL`；(C) 三段 30 s 正式性能 **3/3 PASS**（浅礁 `58.57 / P95 20.333 ms / Max 114.385 ms`、晴航 `59.72 / 19.124`、雨夜 `51.79 / 20.743`），资源离返按冷态 `63` 块与返家 `255` 块非等价及原 `sea01-lifecycle.json` `pass=false` 记 `PARTIAL`（确认 `resourceCount=2020` 不变、释放 `119` 块、远端挂起，不宣称稳态无增长或长期无泄漏）；(D) 代表夹具 `F5/F9` 与 `G28→G24`/`G18` 拒载契约 PASS，实际航行 `F5` 档精确跨进程恢复 `NOT_RUN`（汇总 `PARTIAL`）。[SEA-01 交接与全量证据](../../handoff/SEA-01_RESUME.md)

## SEA-ART-A01 · 海岸与浅礁视觉品质样板生产（PF2.0 / `QA_LEVEL=L1`，共享着色器风险已报备）

负责人批准 `SEA-01` 技术 PARTIAL 收口后启动 `SEA-ART-A01`（分支 `sea-art/a01-visual-quality`，SEA-01 口径补正检查点 `5fefe653`，实际生产源码 `d1d88ef76fdfa3faeda40d1f07e0881d09fba9d1`）。新增显式候选开关 `--sea-art-a01`（默认关闭且全部着色器受 `a01_art_weight = 0.0` 门控，零新增外部二进制资产，零改写存档与建筑布局），由独立非持久模块 `godot/scripts/sea_art_a01.gd` + `godot/shaders/reef_herring_a01.gdshader` 及门控增强的晴天海岸/浅礁公共着色器构建两处连贯实机品质样板：(1) **私人海岸**：晴天蔚蓝天空与轻云、近岸清澈浅滩透底至远海宝石蓝渐变、浪峰次表面散射、湿沙镜面反光、复用 `g11a-coast-scans.glb` 19 处嵌套岸岩/鹅卵石及 `outdoors_a8.glb` 高潮线以上 40 处海边草簇/低灌/花丛，雨夜小屋强制 `a01_art_weight=0.0` 零改动；(2) **浅礁环境**：`0..11 m` 浅水红光衰减与双频动态焦散网（平滑收敛回 26 m 深水暗度）、程序 6 段光滑弯曲海草替代硬折片状海草（+17 处岩脚海草与 30 处碎石）、24 处鲱鱼接入 `reef_optics` 银蓝着色消除泛白、珊瑚钙质微浮雕、热带鱼湿润光泽、海龟腹面落地着色及软圆水下浮游微粒。

**PF2.0 L1 最小原生自测与口径补正**：原开发 A/B 对照为 `1280×720` Medium FSR2 0.77 FOV 59 固定位置夹具（非人工试玩，动态相位未锁定）；`dev_verify.gd` 三段 12 s 样本（`59.59/19.538`、`59.99/18.261`、`55.18/20.136`）启用了 `benchmark_override=true` 与逐帧插值，属原生渲染位置夹具短观察（非真实连续走/游或正式 30 s QA）；原 `berthReachable` 仅核验艇锚点距泊位 `<0.2 m`，冠螺采摘为定位夹具后真实 `KEY_E` 输入。

**PF2.0 有限 L2 定向确认与有界局部修复（最终实际生产源码 `355206f4503b6fcb62944eb3b6cf9569ef4bd1be`）**：L2 实测确认旧版开关关闭隔离（近岸/浅礁/雨夜）与雨夜温暖小屋保护 PASS；同时在 26 m Point Reyes 沉船实测检出 A01 水下环境光与雾密度向深水与夜/阴天泄漏（`uwFogDensity` 晴/阴/夜分别升至 `0.0533/0.0593/0.0703`）。经一次有界修复（`reef_water.gd`、`coast_surface.gdshader`、`reef_substrate.gdshader` 增补 `1 - smoothstep(11, 22, depth)` 与仅晴天门控）后，26 m 晴/阴/夜全部雾与环境参数 100% 回归旧 G28 契约且手电照明层次清晰；完成既有 `coast_walk` → `east_wharf` 16 路点真实原生短通行（`benchmark_override=false`，`49.88 m`，`1044/1044` 着地，距新增岸岩最小净距 `1.20 m`）及修复后 1080p 真实连续原生浅礁短游 12.01 s（`37.08 m` / `57.68 FPS` / `P95 21.282 ms`，短观察非正式 30 s QA）；偏离步道北湾潮线纯视觉岸岩无碰撞穿透（`0.50 m`）诚实登记 P2 `SEA-ART-A01-ROCK-COLLIDER` 交 A02-1。负责人已批准 A01 最终技术 PARTIAL 收口（公开快照 `6397f304`），人工音画、Windows 与原生分辨率保持 `NOT_RUN`。[A01 L2 交接与证据](../../handoff/SEA-ART-A01_RESUME.md)

## SEA-ART-A02 · 场景实体、自然岸线与生态资产品质生产（PF2.0 / `QA_LEVEL=L1` 开发交接）

负责人批准 `SEA-ART-A01` 最终技术 PARTIAL 收口后启动 `SEA-ART-A02`（分支 `sea-art/a02-environment-geometry`，接管 A01 L2 本地 HEAD `b014bcfd` / 公开快照 `6397f304`，本轮实际被测生产源码 `4aa8c4aceb900f55151c2ee8b7c5ad06e5917935`）。新增显式候选开关 `--sea-art-a02`（叠加于 `--sea-art-a01`，默认关闭），通过 Blender 5.3.0 确定性脚本 `tools/blender/build_sea_art_a02_assets.py` 生成 2 套原创 CC0-1.0 资产包（`coast_assets_a02_cc0.glb` `149.2 KiB`、`reef_assets_a02_cc0.glb` `145.0 KiB`），由非持久模块 `godot/scripts/sea_art_a02.gd` 与 2 个专用着色器（`coast_flora_a02.gdshader`、`reef_brain_coral_a02.gdshader`）及默认关闭门控的 `coastal_town.gd` / `coastal_track.gdshader` / `reef_foliage.gdshader` 实现：(1) **私人海湾**：Catmull-Rom 平滑 `coast_walk` + 6 阶零斜率路肩五次平滑土坡根治多边形梯形路基；79 处海滨沙滩草/羊茅/木质迷迭香/海滨石竹经 `collision_mask = 2` 射线贴合 `GradedVerge` 与左岬土坡并清除小屋薰衣草蓝底；13 处层理灰岩露头与扫描岩全部挂接简化 `StaticBody3D` 碰撞（关闭 `SEA-ART-A01-ROCK-COLLIDER`）并避让道路/泊位/赶海点；(2) **浅礁栖息地**：3 档 V 截面带根鞘海草草甸（206 簇）与海洋海带飘带同步替换 `reef_water.ecology`（40 处重贴海床）、G26 与 16 个 G20/G21 流式分块，彻底消除陆地芭蕉/玉米秆状海带与僵硬竖条；35 株雕塑脑珊瑚接入无缝 3D 迷宫着色器根治 `massive-color.webp` 拼贴缝，增配 10 处盘珊瑚、10 处层理微岩架与 46 处碎石扇；完整保留 A01 海水/天空/26 m 深水隔离与雨夜温暖小屋。

**PF2.0 L1 最小原生自测与口径补正**：M4 AC `lowpowermode=0` 1080p Medium FSR2 0.77、`benchmark_override = false` 真实 `KEY_W`/`KEY_E`（短观察非正式 30 s QA，gzip 仅含汇总指标、无逐帧序列）：近岸→私用泊位 `12/12` 路点（`15.53 s / 44.76 m`）**`59.0 FPS / P95 22.16 ms`**；代表岸岩 `south_cove_main` 实测 `slideHitA02Rock = true` / `rayHitA02Rock = true` 零穿体（13/13 碰撞体已配，不宣称逐岩实测）；浅礁实游 `13.00 s`（`13.22 m`）**`60.0 FPS / P95 19.00 ms`**；定位夹具后原生 `KEY_E` 实采 `reef_canyon_conch_01`（`0→1`）；存档零 `a02` 字段；`a01_only` / `g28_only` / `default_g18` 三档隔离为合约校验全通。

**PF2.0 有限 L2 道路作用域收敛（最终实际被测生产源码 `940cf9af8cc03dcd7babfbba0afddb4d829bfeb6`）**：外审识别原 `4aa8c4ac` 对全镇 `earth_shoulders` 道路与共享 `track`/`verge_track` 越界启用 A02 权重。L2 有界修复（仅改 `coastal_town.gd` `+19/-10` 行）将 A02 样条、6 阶路肩与独立副本材质（`a02_coast_track` / `a02_coast_verge_track`）严格限定于 `A02_COAST_ROAD_IDS := ["coast_walk"]`，共享材质保持 `0.0`。结构审计证实 14/15 远端镇区道路与店铺入口及 `NorthHeadlandUpland` 与冻结 A01 100% 逐项一致；复用历史 `tools/godot/g23/r01/access_development.gd`（F9 位置夹具 + 原生键鼠输入）实测北坊杂货铺原卡点 `(-26.64688, -213.8344)` 双向/偏轴、咖啡馆门廊停留态与潮讯站入口双向 22/22 步全通；`coast_walk` 几何语义不变，合法继承既有近岸步行与性能证据。负责人已批准 A02 最终技术 PARTIAL 收口（公开快照 `4a997cac`），人工音画/Windows/原生分辨率保持 `NOT_RUN`。[A02 L2 交接与证据](../../handoff/SEA-ART-A02_RESUME.md)

## SEA-ART-A03 · 海洋动态品质、空间海岸音频与沉船/船只视觉生产（PF2.0 / `QA_LEVEL=L1` 开发交接）

负责人批准 `SEA-ART-A02` 最终技术 PARTIAL 收口后启动 `SEA-ART-A03`（分支 `sea-art/a03-marine-motion-and-wreck`，接管 A02 L2 本地 HEAD `723c07f6` / 生产源码 `940cf9af` / 公开快照 `4a997cac`，本轮锁定实际被测生产源码 `55fcbc4a255b88f503def2c3a3e0d8f5f2e708fe`）。新增显式候选开关 `--sea-art-a03`（严格串联于 `--sea-art-a02`，默认关闭），生成 Blender 5.3.0 原创 CC0-1.0 资产包 `godot/assets/reef/wreck_assets_a03_cc0.glb`（`119.3 KiB`），由非持久模块 `godot/scripts/sea_art_a03.gd` + 3 个专用着色器（`surf_spray_a03.gdshader`、`wreck_barnacle_prop_a03.gdshader`、`boat_hull_a03.gdshader`）及默认关闭/空间围栏门控的 `coastal_ocean.gdshader` / `audio_environment.gd` / `coast_life.gd` / `wreck_interior_timber_g28.gdshader` / `dive_mask_rim_g27.gdshader` / `reef_bubble_g27.gdshader` 实现：(1) **近岸动态浪花与水下 Snell 光学**：私湾内蜂窝镂空气泡网、非对称波舌推进与慢回流消散、动态绑定 10 处真实交水岸岩的脉冲白沫环 + 单次绘制 28 簇海雾喷溅（`A03CoveRockSpray`），以及水下非 Snell 窗全反射不透明度修正消除远景帆船穿帮；(2) **空间海岸混音**：近岸自动退让 `OceanSurf3D` 消除与 `CoastNearshoreSwell3D` 双层糊叠，实现晴天舒缓、雨夜室外风暴呼啸、雨夜闭门室内温暖（`533 Hz / -14.5 dB` 室外低通 + 炉火 `-6.6 dB` + 雨窗 `-8.2 dB`）与水下低通（`468 Hz / -23.0 dB`）层次，并平滑海鸥滑翔转弯；(3) **沉船曲面木构、小艇水线与水肺润色**：Point Reyes 东尾破口残舱替换 12 根曲面橡木肋骨、11 块锯齿断板、3 根弧拱顶梁、2 处舱底泥沙坡与精雕舵轮（保留原船壳/碰撞体/`>=2.50 m` 净空），全部 `WreckAcornBarnacles` 与 48 处道具纳入 `reef_optics` 26 m 深水光学；小艇接入双面湿润水线着色器、船首饰条与局部接触波沫（零改 `dry_hull` 挖空/碰撞/32 货仓）；水肺面镜边收窄至 >95% 中心视野并柔化气泡高光。

**PF2.0 L1 最小自测、前置 OFF 门控补正与技术 PARTIAL 收口**：负责人已批准 A03 有效成果技术 PARTIAL 收口（公开快照 `528c0173`，原生产源码 `55fcbc4a`，不启动 A04 或追加 QA）。G29 前置检查点 `c4a85277` 已将 `coastal_ocean.gdshader` 中晴日泡沫色（`0.95→0.96`）、`foam_cap`（`0.88→0.90`）与 `foam` 上限（`0.92→0.94`）全部按 `a03_surf_weight` `mix` 门控以精确恢复 OFF 旧表达式；并补正口径：(1) 水下 TIR 不透明度与基础音频混音属候选内跨区域改动（仅浪花与近湾 duck 局部）；(2) M4 AC `lowpowermode=0` 1080p Medium FSR2 0.77 两段短观察（私湾 `13.0 s / 780 帧 / P95 19.56 ms`、沉船 `12.0 s / 720 帧 / P95 19.06 ms`，原始数组已存 gz）为位置/状态夹具后直接设 `CharacterBody3D.velocity` + `move_and_slide()` 的脚本物理路线（非原生键鼠、非正式 30 s QA）；(3) 小艇检查为挂载/`dry_hull`/容量合约（未测驾驶与货仓事务）；(4) 登记 A03 测试驱动反复重启违反止损纪律。`PRODUCT_GATE/PRODUCTION_GATE: HOLD`，3D 水肺装备仍 `MISSING`，负责人主观音画/Windows/原生分辨率保持 `NOT_RUN`。[A03 交接与证据](../../handoff/SEA-ART-A03_RESUME.md)

## TE-G29-BICYCLE-TRANSIT · 自行车与家镇自然通勤一期（PF2.0 / 暂定 `QA_LEVEL=L2` 开发交接）

负责人批准 `SEA-ART-A03` 有效成果 PARTIAL 收口后启动 `TE-G29-BICYCLE-TRANSIT`（分支 `te-g29/bicycle-transit`，前置 A03 门控/口径补正检查点 `c4a85277`，本轮锁定实际被测生产源码 `3d269acb4b1942dc834d33a092193f856b7062bc`）。历史资产审计确认 `bluetime` / `tidehaven` / `godot/assets` 无自行车资产后，经 Blender 5.3.0 脚本 `tools/blender/build_g29_bicycle_asset.py` 生成原创 CC0-1.0 26 英寸海岸巡航车 `godot/assets/town/coastal_bicycle_g29_cc0.glb`（`115.7 KiB`，6 个运行时可动节点），由显式候选开关 `--g29-bicycle-transit`（串联 `--sea-art-a03`）挂接单状态源 `godot/scripts/coastal_bicycle.gd`（`ID = "cottage_coastal_bicycle"`，`BIKE_LAYER = 64`，`collision_mask = 1 | 32`）。提供小屋院侧默认停放、`E` 上下车、`WASD`/方向键骑行、`Shift` 轻快（`5.35 m/s`）、`Space` 刹车、`B` 程序 CC0 黄铜车铃、轻柔滚轮声、零镜头晃动/滚转与自由鼠标环视、禁入水域与室内、暂停/失焦控制释放、7 候选位全胶囊安全下车、远距流式卸挂（`42 / 54 m`）及向后兼容可选存档字段 `worldStates["town"]["coastalBicycle"]`（骑行中存档自动落位安全站立）。零改动既有小屋、223 m 通勤路、14 条冻结镇区道路、店铺接驳、泊位/小艇与海洋能力。

**PF2.0 最小开发自测与口径补正**：M4 AC `lowpowermode=0` 1080p Medium FSR2 0.77、`benchmark_override = false`（复用 `tools/godot/g22/route.gd` 原生输入基座，`MANUAL_PLAYTEST: NOT_RUN`）：去程原生输入完整实骑 `220.4 m` 抵盐风街 `tide_court` 停车步行返回同车并返程实骑 `205.4 m`（总 `425.8 m`，原 `commute_report.json` 实为 13 布尔项 `12 true / 1 false`，返程最后小屋弯道未落回 `3.5 m` 半径并按连续 2 次失败止损）；风铃坡原生骑行短观察 `16.83 s / 1,003 帧 / 59.58 FPS / P95 20.381 ms`；前轮镇区停车档由直接 `save_session_state()` 写入、恢复用原生 `F9`；回退仅证候选关闭隔离（关闭后再保存将丢弃 `coastalBicycle`）。

**PF2.0 有限 L2 定向独立 QA 与单次有界修复（最终实际被测源码 `0c9dd53766f25c58ec7f4beecd8615494bf7bd9f`，负责人已批准最终技术 PARTIAL 收口）**：基线实测复现原 `3d269acb` 阻塞下车时 `F5`/直接 API 覆写主档与 `.bak` 及单胶囊东墙前篮穿窗（`0.39 m`）。经单次有界局部修复（`main.gd` `+9/-1` 增加 `find_safe_dismount_pos().ok` 拒存保护；`coastal_bicycle.gd` `+24/-5` 升级全骑手高 `1.62 m` + 前篮/后架三胶囊碰撞体与水线高程方向脱困）后定向复测全通：(A) `saltwind_commute (-6.95, -10.52)` 夹具起点后原生低速/制动完成返家末段 7/7（`26.60 m`、0 撞墙）停车下车并步行进屋；(B) 阻塞全部 7 处下车位时原生 `E`/`F5` 与直接 API 均拒存（`BIKE_UNSAFE_DISMOUNT_SPOT`）且主档与 `.bak` 逐字节不变，脱困 `3.06 m` 后可下车，跨进程 `F9` 恢复正常骑行档站立 `0.98 m`；(C) 干沙滩驶抵潮线 `2.04 m` 真实触发水域阻挡并保持干地后脱离 `4.50 m`，东墙净距增至 `0.772 m`（零穿窗）且 `A02RockCollider_south_cove_main` 岸岩实心阻挡并脱离；修复后 16.44 s 原生骑行短观察 **`59.75 FPS / P95 20.477 ms`**（982 帧原表归档）。`QA_LEVEL: L2`，`QA_STATUS: PARTIAL_CLOSURE_APPROVED`（户外 NPC 因白昼均在室内记 `npcTested=false`，并已补记 L2 过程纪律），`ENGINEERING_GATE: READY_TO_ADVANCE`，`PRODUCT_GATE/PRODUCTION_GATE: HOLD`，人工骑行手感/音画/雨夜/Windows/原生分辨率 `NOT_RUN`。[G29 L2 交接与证据](../../handoff/TE-G29_RESUME.md)

## TE-G30-CAT-COMPANION · 猫咪与私人陪伴一期（PF2.0 / `QA_LEVEL=L1` 开发交接）

负责人批准 `TE-G29` 最终技术 PARTIAL 收口后启动 `TE-G30-CAT-COMPANION`（分支 `te-g30/cat-companion`，前置客厅树冠穿模修复检查点 `e13df20a`，资产审计/Public Domain 轻柔猫叫检查点 `bedd7a64`，**锁定实际被测生产源码 `122cf4a100d53ff0a162d29307fcaecd42540ff9`**）。(1) **Pre-G30 客厅树冠穿模修复**：定位 `world_loader.gd:_retain_cottage_site_planting()` 错误保留退役 `cafe_wharf` 两条 `siteRelocations` 橄榄树（落入客厅中央与穿东窗），增补 `+7/-1` 行室内包络 + `2.75 m` 树冠净空门控（`INTRUDING_OLIVE_COUNT = 0`），保留全部原生 A8 海岸橄榄与窗外海景；(2) **Reuse First 资产审计与诚实 `BLOCKED`**：核查本地、`HS09-TE-G04..G06`、Sketchfab API 与 BlenderKit Free API，确认无合法免费写实带真睡/闭眼同骨架猫模型；严守禁令不手调失败 32 骨旧骨架、不伪装真睡、不擅自采购，在 [TE-G30-CAT-ASSET-AUDIT.md](TE-G30-CAT-ASSET-AUDIT.md) 提交 Fab 商业决策简报，真实睡眠诚实保持 `BLOCKED_WAITING_OWNER_ASSET_DECISION`；(3) **G30 候选实现（`--g30-cat-companion`，严格串联 `--g29-bicycle-transit`）**：数据文件 `cat_archetype_g30.json` 预留 `cat_g30_sleep_local.glb` 即插即用入口（缺失安全降级 `MISSING_FALLBACK_SAFE_SIT`），引入 Wikimedia Commons **Public Domain** 轻柔高频猫叫 `cat_mew_soft_g30_pd.wav`（`1627 Hz` 峰、`SNR 33.6 dB`），新增大角度原地转向（`turn_left / turn_right`）+ 起停速度缓坡（保留 G14.1 直线步速同步）、不打扰归家迎门（`65%` 概率 / `45 s` 冷却）与零新增字段读档清理，保留自由生活节奏与零压力陪伴。

**PF2.0 L1 最小原生自测与真机短性能**：全部 4 模式在锁定源码 `122cf4a1` 上实跑全通（`SRC_DIFF_LINES = 0`）：`g30-experience` 10/10 PASS（自主 `idle/roam` 着地、室内 `turnsInPlace=3` 实测 `["walk","turn_right"]`、`1.988 m`、原生 `KEY_B` 抚摸、`softMewPlayed=true`、`homecomingsTriggered=1`、原生 `F5` 安全落盘 `state="idle"`，附真实 `player.camera` 截屏与 `8.27 s` 真实 Master 音轨短片 `-30.5/-13.0 dB`）；`g30-rain-night-perf` 在 M4 AC `lowpowermode=0` 1080p Medium FSR2 0.77 + `--g12-space`、`benchmarkOverride=false` 下雨夜壁炉 + 自购阴影灯 `luminaireCount=5` + 活跃猫实走 `3.88 m` 录得 **`15.29 s / 737 帧 / 48.20 FPS / P95 22.105 ms`**（短观察，非正式 30 s QA）；`g30-restore` 跨进程原生 `F9` 精确恢复 PASS；`g30-fallback-g29` 关闭开关加载合成 `sleep/sideLying` 档安全降级 `sit` 零崩溃 PASS。`DEV_GATE: PASS（限定非阻塞切片；真睡 BLOCKED）`，`QA_LEVEL: L1`（已透明披露共享脚本改动），`QA_STATUS: DEFERRED_TO_EXTERNAL_REVIEW`，`PRODUCT_GATE/PRODUCTION_GATE: HOLD`，人工试玩与主观音画 `NOT_RUN`。[TE-G30 交接与证据](../../handoff/TE-G30_RESUME.md)

**G30-CAT-LIVING-POLISH 定向滑步修复与场景化生活动作（2026-12-10，源码 `820bff12`）**：接入 49 条精选 `_IP` 动作及 3 件本地私有道具（`CatBowls`、`CatScratchingPost`、`CatBed`），新增睡醒伸懒腰（`CatSimple_Idle_4`）、多样梳理/洗脸、猫碗进食饮水与猫抓板磨爪；`CAT-SLEEP-RESTORE-01` 登记 P2，`G30-GTM-COMMERCIAL-CAT-LICENSE` 发行阻断门禁继续保留。

**G30-CAT-MOTION-LIGHT-CLOSURE 定向修复与负责人试玩冻结（2026-12-10，最终锁定源码 `5fbcb2204d1b656b9f604ee0b40ddc0662ffbc3c`，仅改 `cat_companion.gd`、`cat_archetype_g30.json`、`build_g30_cat_simple_glb.py`，保持 L1）**：(1) **`CAT-GAIT-01`**：按 `Walk_F_RM = 0.5893 m/s` 标定并切 `ANIMATION_CALLBACK_MODE_PROCESS_MANUAL` 同帧锁步位移、去 `min_walk_rate=0.22` 钳制、加 `0.05 s` 起步混合窗，真支撑相中位数 `0.004 m/s`（`0.2 cm/步`）、均值 `0.055 m/s`（`2.4 cm/步`）、同口径 32 mm 阈值三项齐降（`p50 0.006 / mean 0.140 / p95 0.663 m/s`），诚实保留支撑↔摆动换向单帧 `p95 = 0.480 m/s`；(2) **`CAT-TURN-01`**（5/5 PASS）：扩至 51 条 `_IP` 动作（增补 `Walk_L/R_IP` 弧线行走）、大角度先刹停再锁定 90°/180° 剪辑按 RM 角位移曲线旋转（`turnMidClipSwitches=0`）、消除猫碗/猫抓板/猫窝 3 处 `rotation.y` 瞬旋（`anchorYawSnaps=0`）；(3) **`CAT-AVOID-01`**（3/3 PASS）：全方向墙体/玩家前向探测与拒绝贴墙横滑，沙发边缘/家具拐角/玩家阻挡 `maxContinuousLateralSlideM = 0.000 m`、`minPlayerDistM = 0.48 m`、`stuckRecoveries = 0`；(4) **`CAT-LIGHT-01`**（PASS）：根除 GLB `alphaMode: BLEND` 与人为 `rim`/`albedo>1`，恢复不透明哑光 PBR（保留 ORM 眼部高光），实测雨夜闭炉无直光下猫体亮度 `mean 0.002 / p95 0.004` 与暗室地面 `0.003` 一致。**2026-12-10 负责人试玩收口**：确认移动、转向、避障及暗处整体明显改善，状态转为 **`OWNER_PLAYTEST_ACCEPTED_FROZEN`**（冻结当前猫咪成果不再重打磨；不等于全部交互/音频/性能正式 PASS；`G30-GTM-COMMERCIAL-CAT-LICENSE` P0 发行阻断门禁与 `AUTHORIZED_TRIAL` 隔离不变）。[运动避障 JSON](../../handoff/g30_dev_evidence/g30_motion_light_closure.json) · [三态光照 JSON](../../handoff/g30_dev_evidence/g30_light_ab.json)

## TE-OCEAN-ENERGY-01 · S1 — 黄金海洋参考审计、开源选型与持续能效基线（PF2.0 / `QA_LEVEL=L1`，零生产源码修改）

分支 `te-ocean-energy/s1-baseline`，锁定生产源码 `5fbcb2204d1b656b9f604ee0b40ddc0662ffbc3c`（`SRC_DIFF_LINES = 0`）。负责人实机主观评分：现行海洋 `4/10`、`bluetime@72c124f` `6.5–7/10`（立体/水体感/光影较好，白沫仍假）、`GodotOceanWaves@a171446f` Demo 更有吸引力；Water Wizard / Tidewater 均不采购、不集成（后者 `NOT_RUN`）。本轮仅交付 S1 诊断、复现与选型方案（不替换生产海洋、不启动 S2/G31/独立 QA）。[S1 完整选型与基线交接](../../handoff/TE-OCEAN-ENERGY-01_RESUME.md)

### TE-OCEAN-ENERGY-01 · S1 `bluetime@72c124f` 历史海洋能力逐项继承审计

黄金参考入口：`https://github.com/lancelee2026/bluetime/tree/72c124f6d396ff4caee53944c37db42bcc63d807`（本地归档复用 `HS09-Tidehaven/baselines/reef-source.tar.gz` + `reef-preview.zip`，实机参照图 `handoff/screenshots/te-ocean-energy-01/04_ref_bluetime_72c124f_web.jpg`）；对比现行 Godot `coastal_ocean.gdshader`、`reef_optics.gdshaderinc`、`reef_water.gd`、`coastal_boat.gd`：

| 历史能力 | 原文件与固定 SHA | 现行 Godot 实现 | 继承状态 | 许可 | 可复用方法与验证 | 后续批次 |
|---|---|---|---|---|---|---|
| 摄影全景天空与环境反射 | `bluetime@72c124f` `surface-view.ts`（`daylight-sky.webp` 球面全景 + `atan` 接缝平滑） | `coastal_ocean.gdshader` 仅用 2 色解析梯度 `eval_sky_radiance()`，无云天反射 | `MISSING` | 算法自有；生产优先采样 Godot 统一云天/IBL | S1-B 源码+实跑核实；S2 改采真实天空反射 | S2（L3） |
| 3D 立体波体与波谷自阴影 | `bluetime@72c124f` `surface-view.ts`（`waveSlope * 1.46`、`1 - 0.18 * face`、2 步牛顿射线求交） | A7 简化 5 波（`0.105 m`，65–130 m 衰减至平），`unshaded` | `REPLACED`（画质退化） | 原创着色算法 | S1-B 源码+实拍对照；S2 用 GPU FFT（方案 A）或升级解析波（方案 B）恢复 | S2（L3） |
| 真实水深与海床屏幕折射 | `bluetime@72c124f` `surface-view.ts`（水柱深度积分与折射透底） | 仅用有限 `[-24..14,-24..26]` 高度图做 `blend_mix`（图外固定 `-5 m`），无 `hint_depth_texture/hint_screen_texture` | `MISSING` | 原创着色算法 | S1-B 源码核实；S2 接入屏幕深度+屏幕颜色折射与 Beer-Lambert 吸收 | S2（L3） |
| 48 帧预烘焙 Snell 动态焦散 | `bluetime@72c124f` `authoring/bake-wave-focus.py` → `wave-focus.webp`（直射阴影调制 + `1.58×` 沙石标定） | `reef_optics.gdshaderinc` 已有图集与 7.1 s 循环（A01 加双频），缺直射光阴影调制与沙石分项标定 | `PARTIAL` | 项目原创管线 | S1-B 实拍对照；S2 补直射阴影调制与浅/深水衰减校准 | S2（L3） |
| 镜头水线弯月面过渡 | `bluetime@72c124f` `surface-view.ts` `lensWaterline(eye, ray, t)`（`±19 cm` 曲面交线） | `reef_water.gd` 仅以 `smoothstep(0.04, 0.48)` 二值切换水上下环境 | `MISSING` | 原创算法 | S1-B 源码核实；S2 补近水面连续弯月交线 | S2（L3） |
| 水下 Snell 窗与全反射透射 | `bluetime@72c124f` `surface-view.ts` 仰视 Snell 窗折射天空 + 全反射暗青底 | A03 已修 TIR 不透明度消除远景帆船穿帮，仍缺真实天空折射与波法线扭曲 | `PARTIAL` | 原创算法 | S1-B 源码核实；S2 接入统一波法线与真实天空 Snell 透射 | S2（L3） |
| 立体浪尖泡沫与海岸涌浪 | `bluetime@72c124f` `surface-foam.ts`（3D 抬升泡沫带；负责人评价原版白沫仍假） | `coastal_ocean.gdshader` 平面 2D 白沫（A03 私湾蜂窝贴图，缺物理演进） | `REPLACED`（双方均未达标） | 原创算法 | **不照搬原版假白沫**；S2 改用 Jacobian 物理演进泡沫 + 蕾丝高频噪点 + 深度岸线/礁石泡沫 | S2（L3） |
| 海面/船/水线权威波形共享 | `bluetime@72c124f` `open-water.ts` 单一波形驱动 | `coastal_ocean.gdshader` 与 `reef_water.gd`/`coastal_boat.gd` 各自独立实现 A7 5 波 | `PARTIAL` | 项目自有代码 | S2 建立 CPU/GPU 1:1 共享低频涌浪契约 + 零均值 GPU FFT 细节（零每帧 GPU→CPU 读回） | S2（L3） |

### TE-OCEAN-ENERGY-01 · S1 开源候选实测与能效诊断摘要

- **`GodotOceanWaves@a171446f` M4/Metal 独立实测**：MIT 核心脚本/Compute Shader（Ethan Truong + OTFFT Takuya Okahisa MIT；音频/`sea_spray.png`/`addons/imgui-godot` 无明确许可或不需要，禁止导入）。经 2 处 Godot 4.3→4.7.2 Metal RD 兼容补丁（4 个 GLSL `PushConstants` 16 字节对齐 + `wave_generator.gd` 拆出独立 `spectrum_modulate_set`）后 `ERROR_LINES = 0`、`gpuTextureReuseVerified = true`：甜点档 **`256×256 / 3 级联 / 30 Hz`** 达 **`59.92 FPS / P95 17.53 ms / 0 帧 >50 ms / VRAM 525.0 MiB`**（较 `1024×1024` 省 `270 MiB` VRAM 且 P95 降 `5.06 ms`）；`128×128 / 2 级联 / 30 Hz` 为 `61.01 FPS / P95 17.70 ms / 518.1 MiB`。仅提供不透明远海，须与 `bluetime@72c124f` 光学栈及共享低频解析涌浪契约统一融合。
- **S1-A 现行生产版 M4 Air 无风扇持续能效基线**：雨夜小屋连续 10 分钟由 `54.06 FPS` 衰减 `-5.0%` 至 `51.40 FPS`（Min 5 热态 `nominal → fair`，`AppleSmartBattery` OS API 读数 `~17.17 W`、非外置功率计/非游戏独占，静态零资源泄漏）；`45 FPS` 上限在 60 Hz VSync 下拍频跌至 `30.86 FPS`（不可行），`30 FPS` 上限极稳（`30.00 FPS / std 0.42 ms`，仅作可选低功耗档，不降默认性能门禁）；A/B/A 归因证实关闭全部 11 盏动态阴影灯的 Draw Calls 差值为 80%（`1,408→289`）与 80.4% 三角面（`3.12M→611k`，`+17.26 FPS`；**注：为全关阴影诊断差值而非无损可回收量，各消融收益不可相加**），#2 夜间 SDFGI（`+10.08 FPS`），#3 室内不可见室外网格（海面 `+4.62` / 雨玻璃 `+3.78` / 远镇 `+2.48` / 水下生态 `+2.38 FPS`）。已按 2026-12-10 试玩补充修正 `tools/godot/ocean_energy_s1/host_telemetry.py`（64 位无符号负数解析、`>200 W` 异常值过滤、AC 充电与电池放电分离、OS API 口径修正）并新增水下静止发热子项 `OCEAN-ENERGY-UW-IDLE` 待 S2-A 优先实测。

### TE-OCEAN-ENERGY-01 · 海洋生物与历史生态全量继承核查（本地 `HS09-TE-G20` + `bluetime@72c124f` 源码实查，2026-12-10）

对照冻结 `bluetime@72c124f`（`AUDITED_MODELS.json`、`ART_ASSETS.md`、`turtle-swim.ts`、`ecology.ts`、`sea-life.ts`、`catch-log.ts`，本地归档 `HS09-Tidehaven/baselines/reef-source.tar.gz`）与当前本地生产仓 `HS09-TE-G20/godot/` 实际资产与运行脚本逐物种核查（区分“资产存在”与“生产实际加载/行为复用”；G34 恢复前须再次对照原源码与实机运行复核）：

| 物种 / 体系 | 历史资产来源（`bluetime@72c124f`） | 许可 | 原行为 / 动画 | 当前 Godot 实际入口 | 迁移状态 | 实机证据 | 剩余待办与目标阶段 |
|---|---|---|---|---|---|---|---|
| **太平洋鲱鱼** | ffish.asia / floraZia.com 扫描（`1,016` tris） | CC0 | 群游绕礁、尾鳍变形 | `godot/assets/reef/pacific-herring.glb` + `reef_g26_habitat.gd` + `reef_herring_a01.gdshader` | `PARTIAL` | G15/G26/SEA-01/A01 | 完整原版群游行为与旧日志未全迁；**G34** |
| **佛罗里达冠螺** | Smithsonian NMNH USNM 877275 扫描 | CC0 | 潮间/浅礁采摘 + 旧 `catch-log.ts` | `reef-canyon-specimens.glb`（`conch`）+ `reef_water.gd` + `shore_foraging.gd` | `PARTIAL` | G07/G10/G15/SEA-01 | 现行手记不等同完整 `catch-log.ts`；**G34** |
| **刺参** | ffish.asia / floraZia.com 扫描（`6,500` tris） | CC0 | 浅礁底栖采摘 + 旧日志 | `reef-canyon-specimens.glb`（`cucumber`）+ `reef_water.gd` + `shore_foraging.gd` | `PARTIAL` | G07/G11-B/G15/SEA-01 | 对照旧行为、尺度与旧日志；**G34** |
| **扇贝** | Tyler Jackson Sketchfab 扫描（`2,900` tris） | **CC BY 4.0**（须署名） | 活体闭壳交互 + 采摘 + 旧日志 | `reef-canyon-specimens.glb`（`scallop`）+ `reef_water.gd` + `shore_foraging.gd` | `PARTIAL` | G15/G17/G18/SEA-01 | 完整原版行为/日志对照；**G34** |
| **礁岸泥蟹** | ffish.asia / floraZia.com 扫描（`5,382` tris） | **CC BY 4.0**（须署名） | 8 足步态、礁石避障、警示侧逃、钻沙 | `mudflat-crab.glb` + `crab-color.webp` + `coast_world_stream.gd` / `shore_foraging.gd` | `PARTIAL` | G21/DS-R01 | 外缘避障交叠与钻沙行为不完整；**G34** |
| **海月水母** | 项目原创双层伞体/4 生殖腺/16 辐管/72 触须 | 项目原创 CC0 | 伞体 GPU 搏动、水层漂浮散射 | `coast_world_stream.gd` + `moon_jelly.gdshader`（Godot 重建） | `PARTIAL` | G21/SEA-01 | 透明胶质感与近身拒捕复核；**LIFE-ART** |
| **海龟** | Grab3D Sea Turtle（AI 草稿+Blender 修整） | CC0-1.0 | `turtleCycle`/`routeTime` 4 鳍划水滑行 + 绕礁路线 | `sea_turtle_cc0.glb` + `reef_g25_life.gd` + `reef_turtle.gdshader` | `PARTIAL` | G25/SEA-01 | **`G25-SEA-LIFE-AV` 海龟跷跷板俯仰 P2**（查轨迹导数/海床跟随/划水 bob 耦合/姿态平滑，保原鳍变形）；**G34/LIFE-ART** |
| **普通章鱼** | Innerscene CC0 扫描 | CC0-1.0 | 变色 `chromatophores`、五态回栖、24 节物理吸附腕 + 192 吸盘 | `common_octopus_cc0.glb` + `reef_g25_life.gd` + `reef_octopus.gdshader` | `PARTIAL` | G25/SEA-01 | 24 节物理腕/192 吸盘未完整移植；`SEA-01-OCTO-RETURN` 完整落回 `resting` 未验；**G34** |
| **泡尖海葵** | 项目原创双配色 89 触手 | 项目原创 CC0 | 贴岩水流摆动 | `reef_g25_life.gd` + `reef_anemone.gdshader` | `PARTIAL` | G25/G26/SEA-01 | 触手形态与水流自然度精修；**G34/LIFE-ART** |
| **斑点花园鳗** | 项目原创网格 + `make-eel-texture.py` | 项目原创 CC0 | 群落沙洞探出/受惊缩洞/远离重现 | `reef_g25_life.gd` + `eel_{color,normal}_cc0.webp` + `reef_eel.gdshader` | `PARTIAL` | G25/SEA-01 | 细节质感与群落节奏打磨；**G34/LIFE-ART** |
| **蓝吊** | World Fish *Paracanthurus hepatus*（`@nachat_dayo`） | CC0（保留署名） | 礁区小群游动 | `blue_tang_cc0.glb` + `tang_albedo_cc0.webp` + `reef_g26_habitat.gd` | `PARTIAL` | G26/SEA-01 | 统一水下光学后复核鱼体亮度与自然群游；**G34/LIFE-ART** |
| **小丑鱼** | Grab3D Clownfish | CC0-1.0 | 伴生海葵近距游动 | `clownfish_cc0.glb` + `clownfish_albedo_cc0.webp` + `reef_g26_habitat.gd` | `PARTIAL` | G26/SEA-01 | 伴生海葵互动节奏与水下着色复核；**G34/LIFE-ART** |
| **砂海星** | ffish.asia / floraZia.com 扫描（`8,156` tris） | CC0 | 沙地贴床栖息（纠正口面朝下） | `sand_star_cc0.glb` + `star_albedo_cc0.webp` + `reef_g26_habitat.gd` | `PARTIAL` | G26/SEA-01 | 生态分布与水下着色统一复核；**G34/LIFE-ART** |
| **铅笔海胆** | Emily Hauf / PRI *Heterocentrotus mamillatus*（`10,500` tris） | CC0 | 礁壁缝隙栖息 | `pencil_urchin_cc0.glb` + `urchin_albedo_cc0.webp` + `reef_g26_habitat.gd` | `PARTIAL` | G26/SEA-01 | 礁缝贴合与水下着色复核；**G34/LIFE-ART** |
| **鹿角/脑珊瑚** | Smithsonian NMNH（CC0）+ TheRLab 马尔代夫样本（CC BY 4.0） | CC0 / **CC BY 4.0** | 礁台生态构筑 | `reef-canyon-ecology.glb` + `reef_assets_a02_cc0.glb` + `reef_brain_coral_a02.gdshader` | `PARTIAL`（A02 部分替换） | G26/A01/A02 | A02 脑珊瑚程序沟纹感精修，核对历史新鲜扫描复原；**G34/LIFE-ART** |
| **海草与大型海带** | 原创带状鳗草 + 巨藻浮囊/褶皱藻片 + 纤维背光着色 | 项目原创 CC0 | 细窄带状叶片/巨藻浮囊/背光透亮/水流摇曳 | `reef-canyon-ecology.glb` + `reef_assets_a02_cc0.glb` + `reef_foliage.gdshader` | `PARTIAL`（A01/A02 替换重建） | G21/A01/A02 | **`G26-REEF-HABITAT-AV` 海草似陆地草 P2**：待 S2 新海洋光学稳定后恢复历史海洋植物叶片/浮囊/背光与水流；**G34/LIFE-ART** |
| **宽吻海豚** | Grab3D Dolphin（`art-source/dolphin/dolphin.glb` + `dolphin-{color,normal}.jpg`） | CC0-1.0 | 顶点尾鳍摆动、深水/开阔海游弋 | 本地 `godot/` **无生产资产与运行接入**（仅 `g19/survey.gd:61` 保留旧布尔种子键 `"dolphins"`） | **`MISSING`（本地已实查确认）** | 仅 `bluetime@72c124f` 历史归档 | **G34 优先恢复** |
| **座头鲸** | Grab3D Humpback Whale（`art-source/models/whale.glb` + `whale.jpg` + `src/art/whale.ts`） | CC0-1.0 | 远海深水巡游与鲸鸣氛围 | 本地 `godot/` **无生产资产与运行接入**（仅 `shore_foraging.gd:57` 注释提及 `non-whale ping`） | **`MISSING`（本地已实查确认）** | 仅 `bluetime@72c124f` 历史归档 | **G34 优先恢复** |
| **铜带蝶鱼** | Dsanchez13 Sketchfab *Chelmon rostratus*（`3,688` tris，`butterfly-color.png`/`butterfly-normal.jpg`） | **CC BY 4.0（恢复必须署名）** | 珊瑚礁近距离游弋 | 本地 `godot/` 全目录实查确认 **0 模型 / 0 贴图 / 0 脚本引用** | **`MISSING`（原 `NEEDS_INHERITANCE_AUDIT` 已本地实查确认缺位；源归档保留于 `reef-source.tar.gz`）** | 仅 `bluetime@72c124f` 历史归档 | **G34 核查恢复并落实 CC BY 4.0 署名** |
| **皱纹盘鲍** | ffish.asia / floraZia.com *Haliotis discus hannai*（`8,188` tris，`abalone-color.jpg`） | CC0 | 礁壁附着/底栖生态与采摘候选 | 本地 `godot/` 全目录实查确认 **0 模型 / 0 贴图 / 0 脚本引用** | **`MISSING`（原 `NEEDS_INHERITANCE_AUDIT` 已本地实查确认缺位；源归档保留于 `reef-source.tar.gz`）** | 仅 `bluetime@72c124f` 历史归档 | **G34 核查资产/行为及是否接入采摘与生态** |
| **历史配套体系** | 原渔获日志 `catch-log.ts`、水肺实体装备、Point Reyes 沉船（CC BY 4.0）、海床动态生态密度、海鸟/海浪实录 | 见各自既有台账 | 完整渔获条目/尺寸记录、实体装备与自然声景 | 沉船外部/残舱（G17/G28/A03）、海鸟/近岸浪音（G24/A03）、简版手记 `J`（G18/G21）已局部接入；3D 水肺装备与完整 `catch-log.ts` 缺失 | `PARTIAL / MISSING` | G17/G24/G27/G28/SEA-01/A03 | 不将现行手记等同完整旧日志；按现有台账编号归口 S2 / G34 / ENV-ART / LIFE-ART 持续推进 |

## TE-OCEAN-ENERGY-01 · S2-A — 公共引擎持续能效优化（PF2.0 / 风险约束 L2 开发交接）

分支 `te-ocean-energy/s2a-energy`，接管 S1 最终本地 HEAD `5caf5e06`（原生产源码 `5fbcb220`、公开快照 `9b245e78`），本轮锁定最终生产源码 SHA **`ef70b8f960ea5615e7bbb8f8bc20ba4b13becaf2`**（仅 6 个共享调度脚本 `+208/-6` 行，零改海洋着色器/波高/浮力/水线/猫咪/存档/画质档位）。默认开启并内置一键回退开关 `--no-s2a-energy-opt`（另提供可选节能开关 `--low-power-30fps` 与解锁开关 `--uncapped-fps`，不替代 `>=45 FPS / P95<=23.012 ms` 默认正式门禁）：

| 能力 | 实际实现路径 | 验证与边界 | 状态 |
|---|---|---|---|
| **S2-A0 遥测兼容与热压力止损响应** | `tools/godot/ocean_energy_s1/host_telemetry.py`（v1/v2 `normalize_sample()` 兼容、`evaluate_thermal_stop()`：`critical` 1 次 / `serious` 连续 2 次 / `pmsetThermWarn` 即刻落盘止损标记）+ `s2a_energy_runner.gd`（0.25 s 轮询即时退出 + `>50/100/250ms` & `>=1s` 尖峰时间戳） | `--self-test` PASS；`s2a0_abort_response_test.json` 实测受控 Godot 进程 `0.0 s` 响应退出 PASS；OS 读数保持非外置功率计/非游戏独占口径，GPU 时间与 SoC 温度标 `NOT_AVAILABLE` | `VERIFIED（开发自测）` |
| **距离与水下固定灯/阴影调度** | `godot/scripts/lighting_env.gd:update_energy_budget()` + `world_loader.gd` + `luminaire_system.gd`：按滞回距离隐藏 200+ m 外远镇店铺灯（`>46 m` 藏 / `<=38 m` 恢复）与远镇阴影（`>26 m` 或深水 `water_blend>=0.85` 关 / `<=20 m` 恢复）；夜间/深水 `WorldSun` 切 `SHADOW_ORTHOGONAL`（26/28 m，晴天陆上保持全 4 级 CSM 62 m）；`HearthFireLight` 及可摆放 `OmniLight3D` 切 `SHADOW_DUAL_PARABOLOID`（2 面替代 6 面保留 360° 投影） | 真全栈（`nodeCount=3,879/3,583`, FSR2 0.77）控同 `max_fps=60` ON/OFF 实测：E01 雨夜投影灯 `11→5`、`+3.90 FPS`（`55.94→59.84`）、DC `1,407→1,087`（`-22.7%`）、三角面 `3.11M→2.15M`（`-30.8%`）；真实地面夜间潮讯站 `(-27.8, 8.34, -187.0)` 与北坊杂货铺 `(-26.6, 7.32, -213.8)` 均实证恢复 `tide_station_ceiling` 与 5 盏店铺吊灯阴影（注：`HearthFireLight` 独立于 `fixed_lights`，远镇仍亮未改） | `VERIFIED（真全栈开发自测，待外审/L3）` |
| **室内/深水不可见陆镇与 `SpaceBudget` 阴影合批剔除** | `world_loader.gd:update_energy_visibility()` + `coastal_town.gd:set_far_district_culled()` + `space_render_budget.gd:set_area_culled()`：小屋室内仅隐藏 `z < -60 m` 远镇区及远镇阴影合批（保留小屋/海岸/海窗/海面/小艇/自行车/海鸥 100% 可见）；深水潜入（`water_blend>=0.85` 且 `cam.y<=wl-0.80` 且 `cam.x>=10`）隐藏不可见陆上小屋/OutdoorsA8/小镇（保留 `CoastalBoat` 完整可见）并跳过陆上风摆 CPU 循环 | 真全栈（`nodeCount=3,879`）控同 `max_fps=60` ON/OFF 实测：E02 水下 68/68 水下生态 MultiMesh（`827` 实例：`coast_stream 50/359`、`g25 1/20`、`g26 5/58`、`sea_art_a02 12/390`）与 `CoastalBoat` **100% 保留零误剔除**，仅隐藏 13 个不可见陆镇 MultiMesh（`-2,186` 实例），净降 DC `486→383`（`-21.2%`）、三角面 `1.43M→1.10M`（`-23.0%`）；E03 海面漂浮按设计不剔除（`413 vs 408` DC）；水线深水→海面→岸上显隐与镇区 `130/130` 网格恢复全通 | `VERIFIED（真全栈开发自测，待外审/L3）` |
| **原生显示器刷新率上限防护** | `main.gd`：默认将 `Engine.max_fps` 锚定原生屏幕刷新率（60 Hz M4 Air 锁 `60`，可用 `--uncapped-fps` 或 `--no-s2a-energy-opt` 关闭），防止 macOS Metal 非前台窗口 VSync 失效导致 68–125 FPS 飙帧将 GPU 余量白白烧成热量 | E02 消除 M08 `69.40 FPS` 飙帧，10 分钟全程锁 `59.98→59.96 FPS`（`0.0%` 衰减），零 `>100ms` 与 `>=1s` 尖峰 | `VERIFIED（开发自测）` |

- **黄金参考登记索引（合并 `Tidehaven-PRODUCT-ROADMAP-2026-12-10.md` 第 6.2 节）**：(1) 海洋水体黄金参考：`bluetime@72c124f6d396ff4caee53944c37db42bcc63d807`（负责人主观 6.5–7/10，认可水体/立体感/焦散，白沫仍假；本地实跑参照 `04_ref_bluetime_72c124f_web.jpg`）；(2) 原小屋历史参照：`northlight-watch-house@05ac67bb5b30ecea7e99ec30c792a36a2b600cac`；(3) 现行最新认可基线：雨夜温暖小屋 + 冻结 G30 猫咪（`5fbcb220`，试用媒体仅本地）+ S2-A 能效优化（`ef70b8f9`）+ S2-B 统一海洋候选（`02e0da4b`，待外审/试玩/L3 QA）。[S2-A/S2-B 完整交接与原始证据](../../handoff/TE-OCEAN-ENERGY-01_RESUME.md)

## TE-OCEAN-ENERGY-01 · S2-B — 新一代统一海洋生产（PF2.0 / 风险定级 L3，开发自测交接）

分支 `te-ocean-energy/s2b-ocean`，接管 S2-A 最终本地 HEAD `644b1aa6`（生产源码 `ef70b8f9`、公开快照 `b48f9cb9`），本轮完成 B0–B4 增量开发并锁定最终生产源码 SHA **`02e0da4b5cb40fcce2578e5d9d9ab9497b30afaa`**（默认随 `--sea-art-a03` 激活，提供一键回退 `--no-ocean-s2b` 及可选高配试验开关 `--ocean-s2b-256`）：

| 能力 | 实际实现路径 | 验证与边界 | 状态 |
|---|---|---|---|
| **B0 唯一全栈启动器与 Runtime Manifest 硬校验** | `tools/godot/ocean_energy_s1/run_fullstack.sh`（bash/zsh 原生数组参数展开）+ `s2b_ocean_runner.gd:_validate_runtime_manifest_or_fail()` + 永久纪律合入 `AGENTS.md` | 负样本（缺参数/错分辨率）`exit 2` 硬拒绝 PASS（`manifest_fail_b0_neg.json`）；正样本全栈 G12+G20–G30 / `1920×1080` / FSR2 `0.77` / `/tmp` 隔离槽 PASS（`b0_manifest_pass_b0_pos.json`） | `VERIFIED（开发自测）` |
| **B1 恢复 `bluetime@72c124f` 水体光学、屏幕折射、水柱吸收与防方格 Snell 窗** | `godot/shaders/{coastal_ocean,reef_substrate,coast_surface}.gdshader` + `reef_optics.gdshaderinc` + `world_loader.gd`（独立检查点 `9361c3c`）：Godot 4.7 Metal Reverse-Z `hint_depth_texture`+`hint_screen_texture` 前景防渗漏海床折射、全海域 Beer-Lambert 光谱吸收、波谷自阴影与波峰透光、云天反射、水下浅层水柱定向散射（12–22 m 门控保护 26 m 深水沉船与夜手电）、`textureLod` 低中频抗混叠水下 Snell 窗与 TIR（根除仰视点阵方格）、波面连续弯月水线 | `b1_optics_short_verify.json` 全栈 E02 `60.06 FPS / P95 17.13 ms`、E03 `58.30 FPS / P95 18.18 ms`、E01 `59.84 FPS / P95 17.63 ms`；`final_s2b_V01..V06/V09` 实拍证实海面膜感、水下陆地模型感与仰视方格消除 | `VERIFIED（开发自测，待外审/L3 QA 与主观评分）` |
| **B2 单一权威 `OceanWaveContract` 与受控 MIT GPU FFT 核心（方案 A）** | `godot/scripts/{ocean_wave_contract,ocean_s2b}.gd` + `godot/scripts/ocean_fft/{render_context,wave_cascade_parameters,wave_generator}.gd` + `godot/shaders/ocean_fft/*.glsl`（`GodotOceanWaves@a171446f` MIT + OTFFT MIT，含 `godot/assets/ocean/LICENSES.md` 完整署名并严格剔除未授权音频/`sea_spray.png`/imgui；保留 S1 Metal RD 16B `PushConstants` 对齐与独立 `spectrum_modulate_set`）+ 渐进加密海洋网格 + `depth_draw_always`（`render_priority=-3` 防波峰自遮挡穿帮）+ `coastal_boat.gd` 共享契约（检查点 `790e0f0`） | 默认 **`128×128 / 2 级联 / 30 Hz`** 纯 GPU `Texture2DArrayRD` 零 CPU 读回、零新增 RID 泄漏；近岸/船舱包络平滑衰减保 `dry_hull` 100% 干燥；室内深处自动暂停 FFT 调度与 S2-A 协同；`waveContractSync` 5 测点 CPU/GPU 基波与时钟误差均为 **`0.000 m / 0.000 s`** | `VERIFIED（开发自测，待独立 L3 QA）` |
| **B3 远海 Jacobian 白浪、斜坡蕾丝岸线碎浪与弹道礁石水滴飞溅** | `coastal_ocean.gdshader`（FFT Jacobian 压缩+陡峰拉丝白浪+通气青晕；海床梯度驱动不规则波舌与镂空蕾丝回流；非对称向海面岩体撞击白沫，消除圆形套环与马赛克雾带）+ `godot/shaders/rock_splash_s2b.gdshader` + `sea_art_a03.gd`（单 MultiMesh 126 实例波峰触发弹道水滴/水幕，按各岩波传播相位错峰起落与真实重力抛物下落，无持续雾团）+ `reef_water.gd` 实时波高水线与浅水折射生态可见性（锁定检查点 `02e0da4b`） | `final_s2b_V01..V09` 晴/雨夜 11 静图 + 3 段 `player.camera` 720p H.264 动态短片（V06 水线/V07 岸岩浪花/V08 小艇浮力）+ `b4-integration` 全通（真实键鼠岸→水线→游→潜→浮 `modes=[0,1,2,1]`、登艇/摇荡/干舱/入水/潜游/返同艇/货仓/存档校验全 `true`、真实地面夜间远镇灯恢复、雨夜小屋+冻结 51 动作 G30 猫完好、4 天气切换零资源增长、`--no-ocean-s2b` 回退 `rollbackClean=true`） | `VERIFIED（开发自测，待外审、主观评分与独立 L3 QA）` |

### TE-OCEAN-ENERGY-01 · S2-B-R01 — 负责人试玩反馈全量入账与最小核心补正（锁定源码 `18f0673549c76159bc0996bb7adc2266c89b1c71`）

分支 `te-ocean-energy/s2b-ocean`，基于 `f8bff422`（原 S2-B 源码 `02e0da4b`）做 `5 files, +77/-28` 行最小核心补正，归档 [Tidehaven-OWNER-PLAYTEST-2026-12-11.md](Tidehaven-OWNER-PLAYTEST-2026-12-11.md) 并将 `OP-01..OP-25` 全量合并至唯一三台账：

| 补正/核实项 | 实际实现与代码位置 | 实测结果与精确口径边界 | 状态 |
|---|---|---|---|
| **OP-11 水下仰视油膜感定向补正** | `godot/shaders/coastal_ocean.gdshader:594-638`：移除原 17 m 域扭曲慢速 `ripples` 与 `uw_lod=log2(fwidth*10)` 过糊；接入已绑定 30 Hz `s2b_fft_normals`（无新增 FFT 级联）+ `v_slope` + 去扭曲细波，物理 Snell 折射（`cos_c=0.661`）+ 云天/太阳闪烁 + 动态深蓝 TIR 波谷 | 修前 FSR2 vs Native 1080p 对照证 100% 属着色器成因（非 FSR2）；修后晴/雨夜 V05 静图与 4 s 动态短片油膜带消除且零方格点阵；受影响短性能 E02 `60.06 FPS / P95 17.186 ms`、E03 `55.58 / 19.139 ms`、E01 `59.96 / 17.421 ms`（零 `>50ms` 帧） | `DEV_VERIFIED（待负责人主观复验与 L3 QA）` |
| **B4 `reef_water` 接线修复与室内 FFT 暂停核实** | `godot/scripts/reef_water.gd` 新增 `ocean_s2b_ctrl` 与 `sample_surface_y()`；`world_loader.gd` 于 `ocean_s2b.setup()` 后显式接线（`clear_all()` 置空） | 修复原 `get_parent()` 返回 `cottage_a87_phase1` 导致的断线：`reefEcologyVisibleAtSurface: false → true` 且实波水线恢复生效；真实室内眼高 `(-9.4, 4.32, -2.5)` 证实 `realDeepIndoorFftPaused = true`（原 B4 `false` 系测试眼高 `2.68` 穿入地板夹具误设） | `DEV_VERIFIED（待 L3 QA）` |
| **波面同步、玩家水线与回退范围精确口径** | `godot/scripts/player_controller.gd`：`SURFACE_SWIM` 浮力与上浮切换接入 `reef.sample_surface_y()`；进出岸滞回刻意维持均值 `waterline()` | 明确区分：**CPU 基波契约自洽**（`OceanWaveContract` vs `CoastalBoat._wave` vs `ReefWater.sample_surface_y`）为 `0.000 m / 0.000 s`；岸线与 `dry_hull (17.26,-23.80)` `2.4 m` 内 `gpuFftMask=0.0`（视觉 = 基波）；远海 `x=95 m` `gpuFftMask=1.0` 叠加纯 GPU 零读回 2 级联 FFT（`c0=0.24 / c1=0.10`，不宣称全链路 0 m 视觉/物理误差）。`--no-ocean-s2b` 实测 `rollbackClean=true`，并明确披露 `coastal_ocean.gdshader` 全局保留 `depth_draw_always`（已证 `--no-ocean-s2b` 零退化） | `DEV_VERIFIED（口径已补正，待 L3 QA）` |
| **OP-21 自行车 / OP-22 水肺 / OP-03 / OP-14 回归核实与入口提示** | `godot/scripts/player_controller.gd:468` 与 `life_loop_ui.gd:320-324` 补入 `N 水肺 · Y 面镜` 与 `E 骑车(院侧) · B 车铃` | 自行车停放小屋院侧 `(-3.20, 2.54, 4.26)` 可见可骑响铃（无回归，转 `UIUX`）；水肺 `N` 呼吸气泡（`152` 泡）与 `Y` 面镜边正常（无回归，3D 实体装备仍 `MISSING` 归 `G34`）；`OP-03` 卧室墙底亮线在 S2-B / S2-A / `--no-s2a-energy-opt` 三态 100% 一致（非近期回退，归 `LIGHT-ART`）；`OP-14` 浅礁标本发白在 S2-B / `--no-ocean-s2b` 完全一致（历史 `StandardMaterial3D` 缺 `reef_optics` 吸收，归 `LIFE-ART` 全物种共因审计） | `VERIFIED（开发自测）` |
| **`PERF-THERMAL-01` 独立持续能效/发热专项（计划态）** | 登记于 `art/QUALITY_BACKLOG.md` 与 `docs/PRODUCT_ROADMAP.md`（不于本轮启动） | 排期建议 `CORE-01` 后、`G31` 前；覆盖空闲/空 Godot/DEBUG vs Release 同口径基线与受控 A/B/A 单变量诊断，严禁通过降质/强制 30 FPS 冒充优化 | `PLANNED（NOT_STARTED）` |

### TE-OCEAN-ENERGY-01 · S2 最终联合独立 L3 QA（零生产改码验证锁定源码 `18f0673549c76159bc0996bb7adc2266c89b1c71`）

独立 QA 在零生产改码（`SRC_DIFF_LINES = 0`）下完成 S2-A / S2-B / S2-B-R01 联合 L3 验收，结果 **`QA_STATUS: PARTIAL_PASS`**、**`ENGINEERING_GATE: READY_TO_ADVANCE`**、**`PRODUCT_GATE/PRODUCTION_GATE: HOLD`**（未启动 `CORE-01` / `PERF-THERMAL-01` / G31）：
- **QA-0 & QA-A（真实原生输入核心闭环 + 跨进程 `F9` 恢复）**：全栈 Manifest（G12+G20–G30、`1920×1080` Medium `FSR2 0.77`、`/tmp` 隔离槽）全通；自行车真实 `E/B/W/Space/E` 骑行 `7.14 m` 停车步行 + 冻结 51 动作 G30 猫完好；岸线入退滞回 `modes=[0,1,0]`（`transitionCount=2`）零抖动；真实 `E` 登艇驶出 `34.76 m` 至 `(52.02,-23.80)`（`dry_hull` 干舱、`heaveRange 0.372 m`）→`E` 入水→`Ctrl` 下潜→`N` 水肺（`152` 泡）/`Y` 面镜→`Space` 上浮→游回同船 `E` 再登艇→货仓双向存取→`F5` 存盘与新进程 `F9` 恢复（`boatAnchorRestoreErrM = 0.00 m`、货仓 `1` 扇贝还原）。
- **QA-B（波面诚实口径、光学、调度、等价热稳态生命周期与回退）**：CPU 基波自洽 `0.000 m / 0.000 s`；GPU FFT 贴图零读回设计诚实标 `NOT_AVAILABLE_ZERO_READBACK_TEXTURE_BY_DESIGN`（代码推导 mask 与动态实机观察并列）；俯视浅礁生态 `true`；深室内/远镇 FFT 暂停 `dispatchDelta=0`、返窗恢复 `+36`；真实地面夜间潮讯站（3 影灯）/北坊杂货铺（7 影灯）灯影恢复与返屋 5 影灯；等价热稳态天气切换与 2× 离返 `deltaNodes=0 / deltaResources=0 / deltaLoadedChunks=0 / deltaVram -0.1 MiB`；`--no-ocean-s2b` `functionalRollbackClean=true`（保留全局 `depth_draw_always` 边界已明示）。
- **QA-C（锁定 `18f06735` 正式持续与动态性能 + 真实 PID/逐样 `thermalState` 遥测）**：`AC_FULL`、初始 `thermalState=nominal` 下 4/4 过门禁——E01 10 min `59.88→51.26 FPS / P95 17.756–22.811 ms / 0 帧 >50 ms / VRAM +0.0 MiB / firstFairSec=106.1 s`；E02 10 min `60.00→57.68 FPS / P95 17.902–19.404 ms / 5 帧 >50 ms（max 129.2 ms）/ 0 帧 >=1s / VRAM +8.1 MiB（M05 后平稳）/ firstFairSec=121.2 s`；E03 45 s `56.36 FPS / P95 18.930 ms / 0 帧 >50 ms`；E04 30 s `59.57 FPS / P95 20.655 ms / 0 帧 >100 ms`。`PERF-THERMAL-01`、`RENDER-JITTER-01`、`G30-GTM-COMMERCIAL-CAT-LICENSE` 与主观海洋 `8/10` 签收如实保留。已在 `docs/PRODUCT_NORTH_STAR.md` 增量合并负责人确认的三大玩法支柱。[独立 L3 QA 完整报告](../../handoff/TE-OCEAN-ENERGY-01_RESUME.md#13-te-ocean-energy-01--s2-最终联合独立-l3-qa-报告零生产改码验证-18f06735)

### CORE-01 接管（2026-12-11）

S2 联合技术 PARTIAL 收口获负责人批准，独立 QA 验证源码 `18f06735`，公开 QA 快照 `6c6fe648`。产品及发行继续 HOLD，GPU FFT 完整位移量化与长期热归因未获得验证。CORE-01 通过 [接力记录](../../handoff/CORE-01_RESUME.md) 核对 C0 实际能力与本阶段验证。

CORE-01 锁定源码 `20a53fc`。本地候选新增空/有状态食碗与水碗、猫自主吃喝、站姿主动邀请及一处相邻沙发锚点。原生输入已证两碗及主动邀请；沙发回应尚未稳定验证。跨阶段复用的赶海、自由潜返泊、家镇往返、精确兑换、家具所有权和可选居民对话均在实际纵切复跑。分进程 F9 恢复实际茶杯与水碗、库存、居民事实及交通位置。

独立 L3 QA（`20a53fc` 零生产差异）确认两碗原生补充及各自主消费一次、邀请可接受或自然结束、普通 B 抚摸通过。局部相邻陪伴一次完整通过，一次未观察到，保留 PARTIAL。交易档副本上的非法/合法摆放、回收、重摆、跨进程 F9、旧 G29 与候选回退均通过所测范围。赶海、潜捕返同船、438.23 m 往返、可选故事与短性能继承零漂移实测。建议技术 PARTIAL 收口，产品与生产 HOLD。[独立 QA 接力](../../handoff/CORE-01_RESUME.md#2026-12-11--有界独立-l3-qa)

2026-12-12，负责人批准 CORE-01 技术 PARTIAL 收口，沿用独立 L3 证据与 20a53fc 生产源码。性能热负载的历史 S2 和 CORE 样本按各自固定机位记录，承接 [PERF-THERMAL-01](../../handoff/PERF-THERMAL-01_RESUME.md)。

- PERF-THERMAL-01 实测工具已具备单次独立 phase/abort、PID 校验、5 秒宿主时序、明确缺测与公开原始帧时归档。M4 生产短段雨夜 59.95 FPS / 17.938 ms，浅礁 58.96 FPS / 18.145 ms。整机 GPU 忙时支持考察更新频率，短窗口瓦数受 AppleSmartBattery 读数滞后和热态混杂，零生产改动。[专项接力](../../handoff/PERF-THERMAL-01_RESUME.md)

PERF-THERMAL-01 独立 L2 QA 锁定现行生产源码 `20a53fc`，确认 CORE 已批准技术 PARTIAL，历史 S2 正式样本仍按其验证源码引用。完成独立帧时和遥测复算、nominal 全栈模拟止损及监控缺失夹具复核。短窗帧时达门槛，端到端持续热压、等价 Release、GPU 帧时与细分根因仍待验证。建议技术 PARTIAL 收口。[QA 接力](../../handoff/PERF-THERMAL-01_RESUME.md)

### 2026-12-12 · G31 接续

负责人批准 PERF-THERMAL-01 技术 PARTIAL 收口。OP-25 保持 P1 OPEN / DIAGNOSED_PARTIAL，继续登记等价 Release、可靠 GPU 帧时与长期热感。G31 复用 CORE-01 的物品、交易、行为和存档能力。[基线与验证](../../handoff/TE-G31_RESUME.md)

G31 候选 170cacd 增量提供家具最终姿态、稳定实例、可移动坐席、私人生活交互与候选存档边界。12 项商品。fair 动态 P95 26.174 ms 超过门槛。独立 L3 QA 待外审。[开发证据](../../handoff/TE-G31_RESUME.md)

G31 独立 QA（`170cacd` 零生产差异）验证真实交易、读书饮茶、Q/E 最终角碰撞、临时障碍后的提交重验、稳定 ID、坐姿安全 F5、跨进程 F9 与关闭候选时主档和备份保护。两碗自主使用、普通抚摸、站姿邀请与动态用品锚点撤销通过，新增自然抓挠/玩具到访保留 PARTIAL。fair 动态超线及 OP-25 保留。建议技术 PARTIAL 收口，产品与发行 HOLD。[G31 QA](../../handoff/TE-G31_RESUME.md)

### 2026-12-12 · G32 居民自主生活

G32 在 G31 候选之上给三名镇居民一份统一「解析后 waypoint」事实源（point ID / world·local·building / door / activity / lookYaw / dwell / indoor / shelter），校验、运行、回档共用同一份。G32-0 实测的「门元数据取 spec、移动取解析点列」缺陷（陈汐 44 点 vs 6 点）已消除。三人保留原名、ID、关系、旧任务与模型许可，各 3 个真实活动点，落点接地误差 ≤0.06 m，到达半径 0.18 m（日程点 0.32 m）。

天气只用 `current_weather != "day"` 作坏天气并加 2 s 防抖，避雨沿解析走廊逐点步行。对话沿用原 E 与原文案，仅加一行状态语境。存档升到 `residentLife.version=3` + `residentSchedule:"g32"`；两个候选关闭、以及仅关闭居民日程两种情形各自拒读拒写，真实主档 SHA 未变。分层 near/mid/far（30/26、60/54 滞回，`Web=0`）以离返 100 m 两次有限生命周期验证，转换 6+6、远→近位移 0 m、家中近层 0 人。有界短窗家内 54.8/56.5 FPS（P95 20.282/20.235 ms）、镇中 59.3 FPS（P95 18.916 ms）。

天气响应本轮复跑 R 输入未送达，登记 PARTIAL；人工观感归 LIFE-ART；OP-25 与 PERF-THERMAL-01 维持 P1 OPEN / DIAGNOSED_PARTIAL。产品和发行 HOLD，独立 QA 待外审。[G32 接力](../../handoff/TE-G32_RESUME.md)

### 2026-12-12 · G32-R01 公共契约补正（静态，待验）

生产源码 `2766cd86d328fb7c8b44feb95f26f3c1e0b671d7`。恢复 G31 动态座椅 F5 guard 的独立性；主档 / 备份对家装与居民日程两类不兼容档统一拒读拒写；避雨到达改为接地 + 锚点半径的身体事实，归位到被打断的活动点；far→mid 恢复物理；日程行与位姿按同一解析路线长度校验；途中居民在对话与读档后继续赶路。测试驱动删除无监督 fallback。宿主 `ps` 被策略阻断，本轮 Godot 启动 0 次，全部实机项 `NOT_RUN`，`ENGINEERING_GATE=HOLD`；G32-C / G32-E 改判静态确认 FAIL（已修待验），G32-F 改判 PARTIAL。角色、故事、交易、美术、海洋、猫、交通、G31 家装、默认画质与 G18 默认入口未改。[G32 接力](../../handoff/TE-G32_RESUME.md)

G32-R01-D 固定 2766cd86，继承静态补正并新增受监督运行证据。按实走道路观察三人各自 far→mid→near，far 关物理，mid 恢复物理且动画速率为 0，near 恢复速率。全程各过渡间未越位。陈汐走向 index 5 时 F5 新写 v3，独立 F9 恢复同一目标和 phase 后继续行走。首个采样延迟 104 ms，水平偏移 0.888 m，高度相对地面校正差 0.119 m，位置连续性 FAIL。旧通用地面恢复有合法边缘纠偏路径，本次未证明该点属于获准纠偏。保持生产源码和原始记录供定点复核。 [运行索引](../../handoff/evidence/g32/r01/runtime/index.json)

G32-R01-E 基线同步 F9 记录潮讯站门槛位移 0.951 m。候选 bda9662e 将同布局 v3 恢复保护绑定真实支撑与胶囊。最终候选待实机验收。[证据](../../handoff/evidence/g32/r01/pose_closure/index.json)

G32-R01-E2 固定 bda9662。同布局 v3 的原档及新 F5 独立进程读回，三人 P0 水平误差均为 0，陈汐两次均接地到达 index 5。跨场景加载与其他高风险读档契约按范围留待独立 QA。[证据](../../handoff/evidence/g32/r01/pose_closure_e2/index.json)

G32 独立 QA 固定 `bda9662`，同镇与跨挂载 F9 的三名居民同步 P0 XZ 为 0，保存门状态匹配。三人真实避雨接地后恢复阶段，近中远滞回实测，回近区两秒内移动未出现。镇区步行短窗通过，家内动态覆盖仍不足。建议技术 PARTIAL 收口，产品与发行 HOLD。[QA 接力](../../handoff/TE-G32_RESUME.md)

G32 技术 PARTIAL 已由总控批准收口。独立 L3 QA 为 PARTIAL，工程 READY_TO_ADVANCE，产品和发行 HOLD。固定生产 bda9662，独立公开 c21119a。历史失败与 OP-25 继续保留。

### G33-A 可选故事与存档保护

固定候选 `c6bb1c9`。原居民系统承载 19 个新增对话节点和 9 个有限关系标签，保留原章节触发、事实及存档结构。真实 F5/F9 跨进程续聊和 G33-off 主备拒读拒写已验证。镇区全栈短窗 60.00 FPS，P95 18.971 ms，步行 13.70 m。GPU 帧时缺测，家内引擎能力按 G32 证据适用范围引用。[开发证据](../../handoff/evidence/g33/a/index.json)

G33-B 三位新居民和三处服务需另行实现。当前建筑只提供位置依据，正式模型、动画和音频、可进入的室内支撑与碰撞、角色驻点及资源许可仍待核实。

G33-A 独立 QA 固定 `c6bb1c9`，零生产差异。周砚对侧、实际换茶、原生 F5/F9 同文件续聊、OFF 主备份不覆盖及旧档只读导入通过受测范围。镇区复算 P95 18.971 ms。建议技术 PARTIAL 收口。[接力](../../handoff/TE-G33_RESUME.md)

### UIUX-READABILITY-01 · 正式界面字号和布局

固定源码 `05ec513`，正式 UI 根据实际 viewport 更新字号、对话宽度和滚动区域。1080p 对话正文／选项 25／23，720p 20／18，两个实测窗口的 UI 到纹理像素均为 1:1。原生 E、鼠标、键盘、Esc、合法兑换和隔离 F5/F9 通过定向开发复验。18.650 秒镇区短窗平均 60.00 FPS，P95 18.593 ms。GPU 帧时缺测。独立 L2 技术 PARTIAL。双向 resize、隔离交易及原档保护实测，静音复选框仍为 16 px，人工可读性与实鼠待签收。[独立 QA](../../handoff/evidence/uiux/readability-01/independent/index.json)[实测](../../handoff/evidence/uiux/readability-01/index.json)

### G33-B 阶段资产和文本接续

负责人批准以成熟 Rocketbox 资产恢复主体生产。三个独立资源及旧三人的指纹经静态核对，继承 Gate 0 裁剪、80 关节及 Idle/Walk/Talk；当前 Godot 导入与动态证据待验证。六人最终美术归既有唯一台账的 LIFE-ART-NPC-COHERENCE-01。冻结 v0.3 以原字节归档，以 2026-12-14 正式执行令记录批准事实。[定稿](../story/Tidehaven-G33B-NARRATIVE-SCRIPT-v0.3.md) · [Gate 0 证据](../../handoff/evidence/g33b/gate0-static.json)

### G33-B 独立 L2 验证

锁定 `04234fb5`，保存按 L3 严格度。两种历史 A 进度只读导入，独立 B 跨进程恢复，A/off 主备拒绝、真实十路径保护均取得独立实机证据。三店双向与 E、代表分支、旧交易、六人避雨和三层离返加载实测；雨夜 30 秒正式门槛通过。现行 QA / ENGINEERING 为 PARTIAL，PRODUCT / PRODUCTION 为 HOLD。人工美术与存档提示留项见唯一质量待办。[独立证据](../../handoff/evidence/g33b/independent/index.json)

G33-B 获批准技术 PARTIAL 收口，工程 READY_TO_ADVANCE。真实槽启动、异版备份轮转、自然六人同屏、正文滚动末尾和人工签收仍保留；原 QA PARTIAL 与证据不变。[收口依据](../../handoff/TE-G33B_RESUME.md)

### G34-A · W01 空间继承

A0 在原 Point Reyes、G28 与 A03 全栈复测确认原船壳 12.812×3.587 m、现行尾舱约 5×3.5 m、原三采集点与波面/海床处于同一运行。历史外部扫描及藤壶已继承，连续多空间仍为本轮建设目标。[A0](../../handoff/TE-G34A_RESUME.md)

G34-A 生产 `03920011` 候选新增相邻货舱与前部骨架。原尾仓、原双破口、三采集点、N/Y、E/J、舟艇、B 槽与海床继承。24.77 m 路线正反游通，独立 F5/F9 与开关跨进程读回按原水柱上浮策略运行。开发短窗 60.064 FPS / P95 19.729 ms。候选默认关闭，依 PF2.0 L2 交预审。[G34-A 开发交接](../../handoff/TE-G34A_RESUME.md)

独立 L2 复核 `03920011` 的双向游动、原泊位返同艇、W01 局部物理卸载、候选跨进程 B 档互读和原发现／E/J／N/Y／F／扇贝采集。正式 31.205 秒 59.382 FPS / P95 18.732 ms。首挂载 90.406 ms，长周期热态和完整资源回收继续留在现有条目。 [独立证据](../../handoff/evidence/g34a/independent/index.json)

G34-A 工程 READY_TO_ADVANCE，批准技术 APPROVED_PARTIAL；原独立 QA PASS_SCOPED 和全部历史失败证据保留，产品与生产 HOLD，OP-12 OPEN。成熟完整船体替换可行性并入现有 OP-12 / ENV-ART。[收口](../../handoff/TE-G34A_RESUME.md)

### G34-B · 海豚、鲸、铜带蝶鱼、盘鲍与泥蟹

从固定 BlueTime 迁入四种合法历史网格及既有游动谱，G21 泥蟹继承同 ID 的再武装、概率钻沙、拒捕及再现。外海两只海豚和一鲸、近礁四蝶鱼和三盘鲍有正常正式生产候选实例。盘鲍仅观察，实采映射待批准。OP-13/14 当前范围为受影响材质核对，历史全物种质量继续留待批次。正式 QA 未运行，开发 READY_FOR_REVIEW。[证据](../../handoff/TE-G34B_RESUME.md)

G34-B 独立 L2 确认正常水域的鲸豚尺度、原航线与返同艇，真实附岩及组离返，原 E 采蟹 0→1、同 ID 复挂防重复，旧 B 档 ON→OFF→ON 互读。近礁一处保守包络命中及返陆再生留有限证据，QA PARTIAL。鲸鸣与盘鲍实采延期。 [独立证据](../../handoff/evidence/g34b/independent/index.json)

Lance 批准 G34-B 技术 APPROVED_PARTIAL，工程 READY_TO_ADVANCE。保留独立 QA、栖息地及生态 PARTIAL，正式性能通过，产品和生产 HOLD。

### G34-C · Gate C0

现役 G27/A03 呼吸、420 气泡池和 N/Y 可复用。旧 J 实测打开、滚动容器存在，Esc 后视角鼠标模式恢复断言 false。旧读档器拒绝含新盘鲍的背包与货仓数据，仅留盘鲍历史及未知标记时可接受；本阶段提出独立 C 槽与状态保护并申请 L3。装备上游为 CC0 候选，源码和冻结剧本维持锁定。 [C0 证据与最小方案](../../handoff/TE-G34C_RESUME.md)

正式获批后，候选通过 `--g34c-dive-journal` 接入 CC0 门廊 3D 装备、原 N/Y 与呼吸气泡、J 三页及 Esc 输入恢复。盘鲍按三处既有附岩 ID 接入 InventorySystem、ShoreForaging、32 件既有货仓和原精确兑换，值 2、叠加 99、90 模拟秒且返陆距锚点 >22 m 再生。C 独立主备隔离，`2.1.0 / g33b / residentLife v3` 延续，B 只读导入，观察保存白名单。开发验证及未覆盖项逐门禁列明，独立 L3 未启动。 [开发证据](../../handoff/evidence/g34c/development/REVIEW.md)

G34-C 独立 L3 实机复核候选源码 `1e0019e7`。正常主备轮转/B 只读导入、C-off 槽保护、三页手记基础操作、近礁真实观察、隔离货仓兑换和冷档盘鲍再生分别有作用域证据。C 写入在轮转和恢复双故障下丢失旧主档唯一副本，工程 BLOCKED。原画质外海及近礁 30 秒达线，OP-25 和历史失败保留。 [独立 QA](../../handoff/evidence/g34c/independent/REVIEW.md)

G34-C R01 锁定 `4bb8b582`。C 槽事务保全以及手记模态定向补正。小屋至原泊位通过。出海、潜捕、货仓和原泊位上岸通过。港至杂货铺通过。实兑并生成回家接力档通过。成交后回家通过。同一因果链通过。历史独立 QA 的 P1 SAVE_GATE=FAIL、已通过的正式 30 秒及其余有界证据继续留档。 [R01](../../handoff/TE-G34C_RESUME.md)

G34-C R01 独立 L3 复核确认不同字节 A/B/C 事务保护、两处真实中断重启、只读 F9 与人工维护后正常 F5。双分辨率 J 守卫及背包手记按钮有效。中心线补验小屋至泊位、泊位至杂货铺、交易和存档语义。完整开发链与原性能继承，原 G34-C FAIL 留档。 [独立复验](../../handoff/evidence/g34c/r01/independent/REVIEW.md)

### G34-C 最终收口与品质基线（2026-12-15）

锁定 `4bb8b582`。Lance 批准 G34-C 技术 APPROVED_PARTIAL、ENGINEERING_GATE=READY_TO_ADVANCE。R01 独立 L3 PASS_SCOPED 确认存档阻断关闭、J 模态和作用域路线。完整生活链继承开发四段原生接力与独立陆路/交易字段验证，木椅按正常距离实际落座起身通过。原 G34-C 独立 FAIL 永久保留。历史图鉴及完整渔获、生态能力未迁移部分、全部稳定 ID 与批准 schema 保全。

现役 H01/V01/T01 机位已按严格热监督取景。G34-A 船舱、G34-B 近礁和外海、G33-B 三店及 S2 光学、BlueTime 与 G30 认可猫资料作为分版本黄金参考。保护北极星的猫与海，明确 ENV/LIGHT/LIFE/UIUX/AUDIO 依赖。本次 QA_LEVEL=L1，产品与生产 HOLD。 [R01 独立证据](../../handoff/evidence/g34c/r01/independent/REVIEW.md) · [现役品质规划与黄金参考](../../handoff/TE-ENV-ART-00_RESUME.md)

### ENV-ART-01 · 私湾可见层样板（2026-12-15）

Lance 已批准 ENV-ART-00 技术审计收口和私湾三个工作包。受测 `611cbb38` 定向复用 G23-R01 近家道路和 A02、G11 素材。交叠路面与肩区共享磨耗过渡，几何折线及其旧碰撞受保护，另提交 L2 报批。原 A02 门廊植被重排与南湾一处岩石干湿材质通过受测可见范围。原岸岩体积、两路网格／碰撞／导航、坡面剖面、原泊位、冻结剧本、猫模型动作、223 m 通勤、采集点和 19 真实存档工件均保全。L1 晴雨双向脚程、门廊与自行车、上原船和隔离 F5/F9 通过。既有完整生活循环、G34-C 两个海上正式短窗、R01 独立通过及原失败按历史裁决继承。退回开关已实跑。ART_SAMPLE_GATE=PARTIAL，灯光等排程与长期品质、许可债仍在原台账，样板等待人工外审。 [范围与复现](../../handoff/TE-ENV-ART-01_RESUME.md) · [证据](../../handoff/evidence/env-art-01/index.json)

### ENV-ART-01-R01 · 私湾陆侧路肩（2026-12-15）

Lance 授权 L2 局部肩面与对应碰撞。最终 c7078db 将原海岸／盐风两个 GradedVerge 局部接续并裁去冗余支撑。道路顶面、导航顶点和多边形、泊位、地形合同及 B/C 原成果不变。晴雨双向跨接缝、原艇登船、正常自行车、旧 C 档到候选原生 F9、候选 F5/F9 及回退跨进程通过。原画质正式步行 30.453 s、57.992 FPS / P95 22.317 ms，组合预算 +528 三角/+4 draw calls，常驻内存目标仍 PARTIAL。前景折痕和道路间互叠留 OP-17。总控外审、Lance 美术签收及独立 L2 待授权。 [证据](../../handoff/TE-ENV-ART-01-R01_RESUME.md)

ENV-ART-01-R01 独立 L2 已确认两肩实际运行支撑、晴雨与骑行、隔离存档双级回退及同版 ON/OFF 30 秒原画质门槛。保留旧裂折、法线差异及内存边界。 [独立原始证据](../../handoff/evidence/env-art-01/r01/qa/index.json)

### LIFE-ART-01 · 海洋材质与水下光学接入（2026-12-15）

继承批准 ENV-ART-01/R01 技术 APPROVED_PARTIAL 及独立 L2 PASS_SCOPED。现役 c62fffd 将 G28 六鲱鱼和六旧底栖从 A03 道具覆盖中按实际身份分离，恢复原有 CC0 贴图；冠螺和刺参沿原生成入口应用现有水柱传输及 PBR，采集与位置索引、两瓣扇贝、G34B/C、A02、S2 和旧入口保全。原生产先点验，最终源码开关前后取七阶段实际绑定和 12 个玩家相机。近礁、残舱原画质四窗达底线，残舱热态不等价。实际 N/Y、观察 J、冠螺/盘鲍/扇贝 E、流送离返和回退有证据，F5/F9 两次复合断言未全通过，旧水柱安全上浮、字节、非空字段的实证另列。OP-13 行为、OP-14 余下美术、海龟、礁岩、植物和章鱼保留。L2 开发 PARTIAL，独立 QA NOT_RUN，产品、生产 HOLD。 [生产及验收](../../handoff/TE-LIFE-ART-01_RESUME.md)

LIFE-ART-01 独立 L2 复核实际 active material、旧入口、流送离返、存档安全上浮和原生输入。短窗计数与资源常驻分别裁决。 [独立证据](../../handoff/evidence/life-art-01/qa/index.json)

### LIFE-ART-01 收口与 LIFE-ART-02 · 海洋生物行为与近礁避障（2026-12-15）

Lance 已批准 **LIFE-ART-01 技术 `APPROVED_PARTIAL` 收口**（`c62fffde` / `1d703709` / 公开 `25b0e653`），保留独立 L2 `PARTIAL`、存档与性能 `PASS_SCOPED`、美术与常驻 `PARTIAL`、人工签收 `NOT_RUN` 及既有历史裁决，不启材质 R01。

**TE-LIFE-ART-02**（Antigravity 接管，锁定生产源码 `3215def3b1618ddf51c46ace694d0d3e1b63c24a`，独立 `--no-life-art-02` 回退且不影响 LA01 材质，仅改 5 个 `godot/scripts/*.gd`，零新增永久节点/纹理/网格/灯光）：(1) `wreck_interior_g28.gd`（OP-13）修正 6 条残舱太平洋鲱鱼 `+X` 朝向（`90.70°→1.70°` 中位误差）、驱动内置 `StrokeSin/StrokeCos` 尾摆并加入爆发-滑行与转弯倾侧（`0/132` 碰撞）；(2) `reef_g25_life.gd`（OP-15）解耦 2 只海龟浮沉与俯仰消除 `±18.4°` 跷跷板（最大单步跳变 `15.0°–17.4°→1.60°–2.40°`），增配全鳍宽前瞻越岩（撞岩 `54/201`、`86/201` → `0/200`）；(3) `reef_g26_habitat.gd` 与 `reef_marine_g34b.gd`（OP-16）以固定 `14.98 KiB`（`72×52`）惰性 `O(1)` 礁顶缓存及蝶鱼 6 向足迹+前瞻将近礁 43 条鱼 3D 包络穿岩由 `2,900` 次降至 `0` 次（零改动外海鲸豚）。配对 30 s 原画质实游（`nominal + AC_CHARGING 100%` 如实记录）近礁 ON `59.732 / P95 20.391 ms`（OFF `59.667 / 20.702`）、残舱 ON `59.764 / P95 19.219 ms`（OFF `59.685 / 19.334`），原生控制、隔离 `F5/F9`、离返、2×2+旧入口开关隔离及 19 真实路径指纹全通。`DEV_GATE=PASS_SCOPED`，`QA_LEVEL=L2 / QA_STATUS=NOT_RUN`，`ENGINEERING_GATE=READY_FOR_REVIEW`，`PRODUCT_GATE/PRODUCTION_GATE=HOLD`，待研发总控外审与 Lance 签收。 [开发交接与证据](../../handoff/TE-LIFE-ART-02_RESUME.md)

**TE-LIFE-ART-02 独立 L2 定向 QA（2026-12-15，零生产改动验证 `3215def3`）**：`QA_STATUS=PARTIAL`，`ENGINEERING_GATE=READY_TO_ADVANCE_RECOMMENDED`，`PRODUCT_GATE/PRODUCTION_GATE=HOLD`，`LANCE_ART_SIGNOFF=NOT_RUN`。完成 QA-0 开发原件复算勘误（最终近礁异常事件 B0=2,800 / OFF=2,940 [51.3% 仅低净空 + 2 次 layer 16 非岩体] / ON=0；G26 缓存 `14,976 B = 14.625 KiB`）；独立实测 OP-13 鲱鱼（`1.80°` 中位、`StrokeSin/Cos 0.960`、`det=1.000`、`0` 穿舱）与 OP-15 双海龟（`30.89 s / 13.64` 完整周期水平朝向 `0.60°/0.10°`、躯干及左右鳍尖 `0` 撞岩、玩家避让激活）`PASS_SCOPED`；OP-16 近礁 43 鱼 `33.62 s / 9,804` 样本 `0` 真岩体命中、`0` 出水（最小 `0.697 m`）、分层保持、G26 缓存两次往返 `0.000 m` 偏差，独立新记陡崖硬下限引发 `143/9,804`（1.46%）垂向突跳非阻断 P2 归 `OP-16`。原生控制、7/7 隔离 `F5/F9`、离返、2×2+旧入口回退、19 真实档指纹及四窗 `exit=0 / nominal / AC_FULL` 30 s 正式性能全部通过（近礁 ON `59.825 / 20.150 ms` vs OFF `59.894 / 19.945 ms`；残舱 ON `59.846 / 19.851 ms` vs OFF `59.662 / 19.268 ms`）。 [独立 QA 报告](../../handoff/evidence/life-art-02/qa/REVIEW.md)

### LIFE-ART-02 收口与 LIFE-ART-03 · 海底植物与珊瑚品质生产（2026-12-16）

Lance 已批准 **TE-LIFE-ART-02 技术 `APPROVED_PARTIAL` 收口**（`3215def3` / `037c8ceb` / 公开 `89f61c96`，`ENGINEERING_GATE=READY_TO_ADVANCE`，不启 LA02-R01，保留 `OP-16` 垂向突跳 P2 `143/9,804 (1.46%)` 与 QA-0 勘误）。

**TE-LIFE-ART-03**（锁定生产源码 `473df3822a494d2b8b3e25f64319b7d0c3b7fdf2`，独立 `--no-life-art-03` 可逆回退，共改 9 文件含原创 CC0-1.0 资产包 `reef_flora_coral_la03_cc0.glb` `260.16 KiB` 及 Blender 5.3 脚本，保持 MultiMesh 合批与运行期零逐帧植物物理查询，零改共享海洋/FFT/`reef_optics.gdshaderinc`/地形/存档/猫咪/LA01/LA02）：(1) 浅礁 206 丛海草换为带状弯曲 `Zostera/Posidonia` 簇与根锁单叶错相行波/弧长守恒着色，岩下掩埋 `50→0`，4 处采摘留白完整；(2) 分化浅中水无气囊 `Laminaria` 海带与深水断崖 9 株带气囊 `Macrocystis` 巨藻并修复 `broad_frond` 行波，掩埋 `1→0` 且 `minTopToWaterlineM=1.506 m`；(3) 消除 `reef_brain_coral_a02.gdshader` `floor(world_point*0.5)` 中缝横切，改用各向同性 3D Gyroid 细密生物沟纹与 4 层盘珊瑚，脑/盘珊瑚岩下掩埋 `8→0 / 10→0` 并解除 `PlateCoralShelves[1]` 穿刺，保护 12+20 株 TheRLab `BranchingCorals`；(4) 启动一次性贴岩 `422` 射线，30 s 运行窗内物理查询增量 `= 0`。四窗正式 30 s 原画质实游（`nominal + AC_FULL + exit=0`）浅礁 ON `59.363 FPS / P95 19.609 ms`（OFF `59.898 / 19.841`）、断崖 ON `59.684 FPS / P95 21.094 ms`（OFF `59.859 / 20.923`），原生 16/16 操作、7/7 隔离 `F5/F9`、两类离返、6 组合开关隔离及 19 真实档指纹全通。`DEV_GATE=PASS_SCOPED`，`QA_LEVEL=L2 / QA_STATUS=NOT_RUN`，`ENGINEERING_GATE=READY_FOR_EXTERNAL_REVIEW`，`PRODUCT_GATE/PRODUCTION_GATE=HOLD`，待研发总控外审与 Lance 签收。 [开发交接与证据](../../handoff/TE-LIFE-ART-03_RESUME.md)

**TE-LIFE-ART-03 独立 L2 定向 QA（2026-12-16，零生产改动验证 `473df382`）**：`QA_STATUS=PARTIAL`、`ART_SAMPLE_GATE=PARTIAL`、`RESOURCE_RESIDENCE_GATE=PARTIAL`、`ENGINEERING_GATE=READY_TO_ADVANCE_RECOMMENDED`、`PRODUCT_GATE/PRODUCTION_GATE=HOLD`、`LANCE_ART_SIGNOFF=NOT_RUN`。完成 QA-0 许可勘误（`LICENSES.md` 旧哈希 `8b677d6b/b195d060` vs 实际 `36978ab7/e1ed6d86`，已证 100% 原创 CC0-1.0，待开发受控补正）；核验 206 海草/8 脑/10 盘/9 巨藻真实 shader/uniform/顶点色与零中心掩埋/零全包络出水，独立登记 20 对珊瑚 3D AABB 重叠与陡坡 5 点边缘高差非阻断 P2；验证 6 组回退、16/16 原生控制、7/7 隔离 `F5/F9`、真实流式分块卸载重挂（`+5` 块）与 19 真实档保护；四窗独立非对称路线全 `exit=0 / nominal / AC_FULL` 过线（浅礁 ON `59.869 / 19.758 ms` vs OFF `59.968 / 19.711`；断崖 ON `59.821 / 20.686` vs OFF `59.996 / 20.907`），460 帧周期长帧消失，3 固定机位 DC 差仅 `-2..+0`。 [独立 QA 报告](../../handoff/evidence/life-art-03/qa/REVIEW.md)

### LIFE-ART-03 正式技术收口与 OCEAN-ART-01 · 海面与水下仰视光学品质生产（2026-12-16）

研发总控已核验通过 `TE-LIFE-ART-03-METADATA-CLOSURE`（`8848c1f2` / 公开 `0296d6c2`），正式裁决 **TE-LIFE-ART-03 技术 `APPROVED_PARTIAL` 收口**（`LICENSE_METADATA_GATE=PASS`、`ENGINEERING_GATE=READY_TO_ADVANCE`，不启 `LA03-R01`）。

**TE-OCEAN-ART-01**（锁定生产源码 `11f9ac060c4beb33ad23804d4b56cabf2d2fdda9`，独立 `--no-ocean-art-01` 可逆开关与默认 `0.0` 双门控 `oa01_optics_weight * s2b_optics_weight`，仅改 `main.gd`、`world_loader.gd`、`coastal_ocean.gdshader`，零新增纹理/网格/节点/RenderPass，零改动 FFT 契约、海面顶点位移、`dry_hull`、浪花泡沫、`reef_optics.gdshaderinc`、`reef_water.gd`、地形、存档、猫咪与 LA01/02/03）：(1) O0 单变量 FSR2 `0.77` vs Native `1.0` 消融证实 FSR2 非根因；(2) V01/V02/V09 升级 2 阶旋转平滑大气天光反射、真实水介质 Schlick 菲涅尔（`F0=0.02`）、物理 GGX 太阳高光、黄金比例旋转级联 1 FFT 采样、各向异性屏幕足迹抗锯齿、解析风浪与深度差衰减折射，消除奶牛白斑、浅滩奶膜、4:1 条纹、夜间 8-bit 量化环与近岩折射鬼影；(3) V05 日/夜水下仰视升级精确内部介质菲涅尔（`cos_c=0.661`）、出射余弦地平线消融、立体液态 TIR 浪底、`tir_alpha 0.985..0.996` 零天空直漏与雨夜稀疏雨滴凹痕；(4) 片段 ALU 快速路径实现四段原画质正式实游零退化（海面 45 s ON `51.81 FPS / P95 25.028 ms` vs OFF `51.35 / 25.050`；浅礁 30 s ON `59.96 / P95 21.159 ms` vs OFF `59.96 / 21.161`），V06 3/3 跨水线、V08 泊位驶出 `13.90 m` 下水复登同艇、V09 雨夜 15 s、FFT 暂停/恢复、6 组开关隔离、17/17 浅礁控制+隔离 `F5/F9`+LA03 离返及 19 真实档指纹全通；V07 岸浪飞溅与 V03/V04 水柱泛白仅做共因诊断不擅改冻结范围。`DEV_GATE=PASS_SCOPED`、`QA_LEVEL=L2 / QA_STATUS=NOT_RUN`、`ENGINEERING_GATE=READY_FOR_EXTERNAL_REVIEW`、`PRODUCT_GATE/PRODUCTION_GATE=HOLD`，待研发总控实际外审。 [开发交接与证据](../../handoff/TE-OCEAN-ART-01_RESUME.md)

### OA01 独立 L2 · 2026-12-17 · 修订开发结论

11f9ac06 全栈实跑，FFT 128²/2C/目标 30 Hz、网格、vertex、LA 绑定、G20 深块显隐、FSR2 .77 与 S2-A 路径仍在，远镇暂停和返海恢复有实证。开关 OFF 仍有浪谷与颜色公式变更，回退等价性 FAIL。海面双窗 P95 超线，转身重复卡顿与持续负载分列。V09 短窗有相对风险。原生三次水线、同艇、隔离 C 档受测通过，连续返岸目标失败。观察与计数不足以证明 GPU 增量为零、历史等价、油膜消除或超越蓝时。工程 HOLD。[技术诊断](../../handoff/evidence/ocean-art-01-qa/diagnosis.md)

### TE-OCEAN-ART-01-R01 / R01 独立 QA 与 TE-OCEAN-ART-01-R02 · 海洋着色器编译期专门化（2026-12-17）

- **R01 回退契约补正与独立定向 QA（`26b08b63`）**：R01 回退子项获批 `APPROVED_SCOPED`（22/22 端点误差 `0.0`），OA01 整体维持 `QA_STATUS=FAIL` / `ENGINEERING_GATE=HOLD`；R01 独立 QA 单进程 V01 A/B/A 证实合并着色器 OFF 较历史 `8848c1f2` 存在约 `+2.0 ms` 均值 / `+2.3 ms` P95 可逆开销，并定位既有返岸失败为旧路线落入 `A02RockCollider_berm_anchor_n1` 及浅床 `-0.915 m`。
- **R02 编译期端点专门化（锁定受测源码 `1f0ebac9226e87ed2738f9582195a9c8bff5e37c`，L2 开发第一阶段）**：以 `coastal_ocean_common.gdshaderinc` 单源 `#include` + `coastal_ocean.gdshader`（OFF，与 `8848c1f2` 归一化等价）与 `coastal_ocean_oa01.gdshader`（ON，精简 `-26.7%`）替换单着色器运行时大分支，经 `world_loader.gd`（`+3/-2`）一次性按既有开关绑定；`vertex()`、FFT `128²/2C/30 Hz`、浮力、`dry_hull`、公共光学、地形碰撞与生态全部冻结零改动。V01 五短窗实证 OFF 追平历史（`O−H: -0.203/-0.471 ms`）、ON 净降 `-0.716 mean / -0.843(fl)/-0.841(nr) ms P95`；7 机位视觉对照、2 短片、V06/V08/FFT/LA/隔离 F5-F9（`reef-on` 窗后 16/16）、19 真实档保护、私用无岩沙滩 `(3.0, 9.5)` ON/OFF 返岸与干净 G34-C OFF 短探针均 PASS。正式 45 s 海面 ON `53.058 FPS / P95 24.455 ms`（较 R01 ON `-0.803 ms`）、OFF `55.550 / 23.375 ms`（较 R01 合并 OFF `-1.686 ms` 且紧贴历史 `23.300 ms`）仍双超 `23.012 ms` 绝对门槛且共现第 5 航腿 `>100 ms` 公共尖峰（浅礁 ON/OFF `19.913/19.864 ms` PASS，V09 15 s 筛查 `20.677 ms` 仅诊断，Metal GPU 分通道 `UNKNOWN`）。维持 `ENGINEERING_GATE=HOLD`、`R02 QA_STATUS=NOT_RUN`（原 OA01 `FAIL` 保留），等待总控外审。[R02 交接与证据](../../handoff/TE-OCEAN-ART-01-R02_RESUME.md)
- **R02 HOLD 独立定向 QA（L2 · 零生产改动验证 `1f0ebac9`）**：独立展开核实 OFF 全 9 函数归一化源码与 `8848c1f2` 100% 一致、`vertex()` 逐字节一致、`oa01_optics_weight/s2b_optics_weight` 零加载后非端点写入、`a01_art_weight` 三天气非二值（实测 `1.0/0.30/0.0`）、`town` 单海面材质 `CoastalOceanA7`；修正开发口径，明确区分 22 组局部 `body` 转译、ON 近零阈值近似差异（`full_submerged`、`sky_storm_w` 含 `==0.999` 边界 `0.000793` 差、`detail>0.0001`）、非一致分支 `ripples` 隐式导数风险、源码字节与 GPU 指令数（`UNKNOWN`）及 `protect_on`（`12/16`, `exit=1`）与 `reef_on`（顶层 `16/16` + 嵌套 `7/7`, `exit=0`）口径。单进程固定 V01 `C1/N/C2` 独立复验 ON 收益 `-0.862 ms` 均值 / `-1.178 ms` P95（floor/NR 一致）；近相位 `0.059–0.092 s` 视觉对消除开发 V05 8.28 s 失同步疑点（`MAD 39.524→8.577/255`）；`(3.0, 9.5)` ON/OFF 返岸与 ON 存 → OFF 读非空隔离档及 19 真实档保护通过（`R02_VARIANT_SUBITEM_QA_STATUS=PASS_SCOPED`）。继承海面正式 `SURFACE_PERFORMANCE_GATE=FAIL` 与全部历史债务，维持整体 `QA_STATUS=FAIL`、`ENGINEERING_GATE=HOLD`。[独立 QA 报告](../../handoff/evidence/ocean-art-01-r02-qa/report.md)

### TE-PERF-RENDER-01 · 公共渲染预算与转向卡顿集中治理（2026-12-17 · L2 开发第一阶段）

- **前序正式收口**：R01 回退契约与 R02 着色器编译期专门化子项均已由总控正式 `APPROVED_SCOPED` 收口（不启 OA01-R03，原 OA01 `QA_STATUS=FAIL` 与历史债务保留）。
- **公共渲染预算增量（锁定生产源码 `cba49922210124209b7a5b0041650c387b8e87c7`，独立开关 `--no-perf-render-01` / `--no-perf-render-01-vis` / `--no-perf-render-01-gi`，仅改 5 脚本 `+87/-10`，零改冻结系统）**：(1) 扩展既有 S2-A `world_loader.gd::update_energy_visibility` 与 G20.1 `reef_water.gd`/`coast_world_stream.gd` 物理滞回预算，在近海私湾浮游态裁除被岬角遮挡的 230 m 外盐风镇建筑/对应非小屋 `SpaceBudget` 区域、光学不可见深海海床（`max_y <= -4.5 m`）与冗余水上露头阴影，下潜瞬间全量恢复 306 块与阴影；(2) 保留 SDFGI 全量开启，纠正 `asset_library.gd` 251 个小屋非结构软装/饰品及 `world_loader.gd` `OutdoorsA8` 1,585 个草木散布的误标 `GI_MODE_STATIC` → `GI_MODE_DYNAMIC`（建筑结构与地形保持 `GI_MODE_STATIC`）。
- **实证结果与边界**：独立进程 45 s 正式海面 `PERF ON + OA01 ON` 为 `55.187 FPS / P95 23.037(fl&nr) ms`（较同批 OFF `53.289 / 24.406(fl) 24.423(nr) ms` 净降 `-1.369/-1.386 ms` P95、`+1.898 FPS`，仍超 `23.012 ms` `+0.025 ms` 且含 3 帧 `>100 ms` 折返尖峰 → `FAIL`）；`PERF ON + OA01 OFF` 持续达 `57.827 FPS / P95 22.137(fl) 22.139(nr) ms`（持续 PASS，2 帧 `>100 ms` 转向 FAIL）；浅礁 30 s `59.832 / 19.786 ms`（17/17 保护 + 隔离 F5/F9）、雨夜 30 s `52.411 / 20.473 ms / max 24.025 ms`（仅 30 s 保护，非 E01 10 min）、`(3.0, 9.5)` 返岸、V08 小艇/`dry_hull`、FFT 暂停恢复、6 张零试用猫视觉对与 19 真实档保护全通。新增 `RENDER-TURN-SPIKE-01`（P1，关联但不等同/不关闭 `RENDER-JITTER-01` P0）并提交 L3 扩范围提案（Metal GPU trace / `SpaceBudget` Embree / 小屋 1.08M 面室内资产 LOD），维持 `QA_STATUS=NOT_RUN`、`ENGINEERING_GATE=HOLD`。[交接与原始证据](../../handoff/TE-PERF-RENDER-01_RESUME.md)
- **独立 L2 定向 QA 复验与勘误（2026-12-17 · 零生产改动复验 `cba49922`）**：`VISIBILITY_QA=FAIL`（建议 `REVERT_RECOMMENDED`：离岸/近边界船高裁除可见盐风镇天际线、`NorthHeadlandUpland` 与橄榄树留悬空道路线；海面浮游态无差别隐藏浅水 `G21Life` 招潮蟹/海草与 Near 露头阴影）；`GI_CONTRIBUTION_QA=FAIL` 与 `GI_INCREMENTAL_COST_QA=PASS_SCOPED_DIAGNOSTIC_ONLY`（建议 `REVERT_RECOMMENDED`：`251` 网格/`616,975` 面误筛 `5` 窗框、壁炉火膛/过梁/石饰、厨房台面，且 `OutdoorsA8` `12` MultiMesh/`1,587` 实例误含 `153` 岩块/石阶；真实室内雨夜壁炉 `+124%` 亮度 / `MAD 31.36/255`、日间 `+31%`、卧室 `+57%`；三进程启动级 GI 单项仅 `-0.083 ms` mean / `-0.403(fl) -0.413(nr) ms` P95）；`PERF_ROLLBACK_QA=PASS_SCOPED`（披露 `--no-s2a-energy-opt` 非对称耦合与 `clear_world()` 未清 `_perf_gi_demoted_meshes`）；`PROTECTION_QA=PASS_SCOPED`（19 真实档、R02 返岸、隔离 `F5/F9` 全通）。勘误 `drawWaitMs` 仅残差、Metal GPU 计时与转向尖峰根因 `UNKNOWN`，实核本机未装 Xcode（`xctrace` 不可用），维持整体 `QA_STATUS=FAIL` 与 `ENGINEERING_GATE=HOLD`。[独立 QA 报告](../../handoff/evidence/perf-render-01-qa/report.md)
