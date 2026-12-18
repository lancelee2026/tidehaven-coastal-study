# HS09 持久质量待办

本表记录负责人自由走动截图与外审指出的问题。OPEN 为未关闭，REVIEW 为已有实机自检、待负责人验收。负责人验收后记录日期和适用范围。修复提交补在对应条目，跨阶段保留历史。P0 要在产品验收前关闭。 TE01 冻结 A8.7，暂缓未执行的 A8.7.1。追加的复现条件来自 TE01 执行附件。公共 Lab 自检单列，原小屋的人工验收状态按下表保留。

| ID | 优先级 | 目标阶段 | 状态 | 证据与实机验收 | 修复提交 |
|---|---|---|---|---|---|
| OUT-01 | P0 | A8.7，TE02 材质与阴影，TE03 资产，TE05 布景 | OPEN | 门廊、路径、窗沿的白花、紫花穗、蓝白团簇呈多边形，近地发糊。俯视距花约 0.4–1.5 m，检查花瓣、茎叶、地表及茶几、门廊切花。晴雨均检。 换入有材质的雏菊型植被、薰衣草、绣球和扫描草灌，室内外切花贴合原瓶口。Chrome 门廊俯视及站姿看花束已自检。绣球极近看依然偏规整，草地覆盖过稀。待 A8.7 或 A10 前近景复核。 A7、A8、A8.5 同机位复对照。A8.7 增加 6,517 簇贴地草，在原树影旁加入晴雨接地通道。廊柱植株有木质茎，补陶盆土面并打散绣球轮廓。晴雨俯视检查，极近仍能看出绣球花团重复、部分坡面覆盖不均。 原 A8.7.1 补查雨夜植物白边、整体过亮、缺接触阴影及草地颜色、覆盖与接地。按底色、夜间直射和间接、alpha 及有无阴影逐项比较。绣球、藤蔓和盆栽近景保留。 | `21607ec460d236863047c920b08c2798153ce4e7`、`f18b9cc1375044afb7bd9d8b7113309ae83c1700` |
| OUT-02 | P0 | A8.7，TE03 资产质量，TE05 回归 | OPEN | 窗外及路径的树冠出现裸露叶片卡、悬空枝梢和重复轮廓。树下抬头 60–85°，绕树与穿过 LOD 阈值，检查枝叶连接、阴影、藤蔓攀附及雨夜背光。 换两棵双级 LOD 主树，恢复旧树的原始遮罩、裁减约 945 个离枝面并重烘树影。Chrome 由树下仰视、绕树并跨 32 m 阈值。贴近仍可辨部分叶片卡，新增浅色描边、叶片扁平和树皮纹理异常，需同机位对照原资产、导出和实机材质。 源 GLB、Blender 和实机对照确认树皮黑裂网来自源底色，叶缘受原色和缩小贴图影响。两棵橄榄重投影树皮并清理叶图边缘。十一棵旧树按真实枝干支撑重布近层叶簇。实机绕两株橄榄、往返跨 LOD 并仰查十一棵旧树。极近仍有平片轮廓、细枝尖端及部分旧树断枝形态需精修。 原 A8.7.1 补查树冠尖刺、飞线、悬空叶、透明边缘及跨 LOD 往返。需对原 GLB、修改器、导出和实机逐级检查，近景绕行与仰视。 | `21607ec460d236863047c920b08c2798153ce4e7`、`f18b9cc1375044afb7bd9d8b7113309ae83c1700` |
| OUT-03 | P0 | A8 已有岸岩改良，TE03/TE05 破面回归 | OPEN | 沿岸旧圆石与扫描石不一，踏石薄且表面糊。绕礁石、沿步道和潮线行走，检查接地、碰撞、纹理、湿沙和水陆接点。 实机绕礁石两侧、踩踏步道、查看湿沙和水陆交接。152 处岸岩采用两类已有扫描，调整埋入与碰撞；踏石保留原路径并倒圆。待负责人验收。 原 A8.7.1 加入三角孔洞、碎裂和透水。区分扫描开放底面、导出拓扑与实际可见面。绕岩记录潮位、镜头侧向和正反面，禁止以着色补洞。 | `21607ec460d236863047c920b08c2798153ce4e7` |
| OUT-04 | P1 | A8，灯罩 A8.5，远景 A10 | OPEN | 晴天满屏回流白网，暴雨满帆，灯塔灯光不明显，门廊搪瓷罩像整片发光面。分别检查回流和高光、远景航标与门廊内侧。 晴天分开修正回流白网和外海白沫，雨天收帆、灯塔显示暖灯。门廊实机灯罩仍呈整面发亮，本轮与餐区灯罩联合检查。灯塔、帆船简化建模保留 A10。 A8.5 保留两处灯罩外壳，缩小灯泡发光面并降内壁强反射，雨夜从门廊及桌旁仰视可辨灯泡与罩面。远景灯塔、帆船保持 A10。 | `21607ec460d236863047c920b08c2798153ce4e7`、`0b2763f7500a974feee31a1b390fa464f4414661` |
| PROP-01 | P0 | A8 | REVIEW | 海景窗台浅蓝陶罐疑似与木构相交。双侧、俯视、侧面检查，测底面与窗台支撑，区分空间相交与透视。 Blender 检出原陶罐与窗框相交。缩到原尺寸的 83% 并向室内移 49 mm，底座仍由原橡木窗台支承，复测交叠归零。Chrome 已从内外查看。 A8.5 晴天再次从窗内、窗外检查，保留原支撑和 A8 净空。 | `21607ec460d236863047c920b08c2798153ce4e7` |
| PROP-02 | P0 | A8 去相交，盘面 A8.5 | REVIEW | 客厅茶几浅蓝小碟与打开的书疑似交叠，盘面局部异常。核对真实网格、材质排序、法线和各自支撑面。 Blender 检出原小碟与书页相交。碟及内容物移动 180 mm，原台面支撑不变，交叠归零。Chrome 俯看书页与小碟已分开，盘面局部塑料感留 A8.5。 换带足圈的釉陶碟与两件海边拾物，晴雨斜看与俯视可见小碟与书独立支撑。 | `21607ec460d236863047c920b08c2798153ce4e7`、`0b2763f7500a974feee31a1b390fa464f4414661` |
| PROP-03 | P0 | A8.5 | REVIEW | 卧室书桌两摊书交叠，搪瓷杯看似无底且压着书。核对底面、面向、材质透明和深度，移杯到桌面，核验重复书。 清退重叠书，仅留一本带弯曲页和自制内文的书。杯口内见不透明杯底，移杯至桌面从过道圆弧复核。 | `0b2763f7500a974feee31a1b390fa464f4414661` |
| PROP-04 | P1 | A8.5 | REVIEW | 门廊、餐区、客厅拉花像悬浮纸片。斜视观察杯壁、液面、拉花高度、柔和色彩和反光。 三杯共用奶泡底色，杯壁和座底为实体，液面低于杯唇约 11 mm。室内与门廊站姿、斜视自检。 | `0b2763f7500a974feee31a1b390fa464f4414661` |
| PROP-05 | P1 | A8.5，A8.7 整理，A10 复核 | OPEN | 书架书脊如彩块，书页假字重复，摆放机械。验收页块、厚度、封面、版权和生活化排列。 书架使用两组许可明确的书模，增加直立、斜靠和页块。近看部分书位仍可识别重复轮廓。 清掉卧室过道的彩块书、主架的重叠书堆及一组复用排。有支撑的主架图书和窗座读物保留，部分书脊轮廓仍重复。 | `0b2763f7500a974feee31a1b390fa464f4414661`、`f18b9cc1375044afb7bd9d8b7113309ae83c1700` |
| PROP-06 | P1 | A8.5 | REVIEW | 炉头、旋钮、烤箱门近看过简。验收铸铁炉架、搪瓷、金属、玻璃和接缝。 保留 A5 台面与原炉灶位置，用铸铁支架、炉头、旋钮标线及烤箱门框补足结构，晴雨近景可区分玻璃与搪瓷。 | `0b2763f7500a974feee31a1b390fa464f4414661` |
| PROP-07 | P0 | A8.5 结构，A8.8 动态及余烬 | OPEN | 壁炉为 0.66×0.50 m 火焰平面。加深火膛，布置柴薪、炭床及余烬，走近侧看火焰层次和关联暖光。 建成炉内火砖、格栅、柴薪与余烬，由炉内光源克制闪动。实机从两侧可见分层遮挡，近看外焰和尖端仍显程式化，P0 保留。 从原 A8.6 顺延至 A8.8，保留火焰自然度、炭化与动态余烬验收。 | `0b2763f7500a974feee31a1b390fa464f4414661` |
| ARCH-01 | P1 | A8.5 | REVIEW | 护窗为实心板叠凸横条。斜视检查框架、板条或实木构造、五金、哑光漆和窗洞尺寸。 六处窗改为带缝斜百叶、框架及五金。沿外墙斜视可看见叶片厚度与开缝。窗帘和个别重复阴影仍归 LGT-02。 | `0b2763f7500a974feee31a1b390fa464f4414661` |
| ARCH-02 | P1 | A8.5 | REVIEW | 烟囱盒状，石纹转角和顶盖、陶帽过简。绕屋检查石材转角、灰缝、盖板、陶管开口及屋顶交接。 烟囱补石砌转角、压顶、陶管和屋面泛水。沿外墙抬头检查，瓦面与烟囱同时入镜。 | `0b2763f7500a974feee31a1b390fa464f4414661` |
| ARCH-03 | P1 | A8.5 | REVIEW | 卧室门和漆面木作过平、五金简化。检查门框、倒角、拉手、铰链、磨损及通行。 卧室门补内收面板、门缝和黄铜嵌拉手。实机从卧室和过道复核通行与观察。 | `0b2763f7500a974feee31a1b390fa464f4414661` |
| LGT-01 | P0 | A8.7 局部修正，TE03/TE05 回归 | OPEN | 床头栏杆与床单大片黑斑。分别核对 AO、贴图、动态投影及探针，保留正常接触阴影。 分别关闭投影与贴图复测后，确认异常暗斑来自原底色阴影。局部修复木架与床单底色。床头晴雨同机位和自由走动自检保留接触阴影及原枕头位置。 负责人在 A8.5 再报横梁暗斑后复开。雨夜分量对照中，关闭投影及法线仍保留明显木纹暗区，关闭底色后消失。A8.7 按上横梁范围重新均衡底色，晴雨从床尾和侧面复看，保留接触投影。床单边缘另见 PROP-14。 原 A8.7.1 提醒床头暗斑仍需全分量复检，须区别局部木纹底色与枕头黑影（LGT-04）。保留已验证底色证据。 | `0b2763f7500a974feee31a1b390fa464f4414661`、`f18b9cc1375044afb7bd9d8b7113309ae83c1700` |
| LGT-02 | P1 | A10 | OPEN | 窗帘硬、雨夜背光角落深、护窗阴影有重复及锯齿。定向校准后复核冷暖层次和旧接缝。 A8.5 从窗内和逆向走动复核，右区可读性改善。窗帘体态与部分护窗密阴影保留至 A10。 | — |
| LGT-03 | P0 | A8.5 布局，A8.8 阅读灯亮斑 | OPEN | 负责人 A7 全屋雨夜实机中，左侧厨房、餐桌与落地灯有照明，右侧窗座、书架与通行区过暗，吊灯下方发白。验收餐区朝海窗同机位、窗座及反向视角，保留合理暗部。 同机位与反向走动确认右窗座、坐垫、书页、书架与通行区改善，厨房有工作面照明。保留左区暖光及冷雨窗。阅读灯近处仍有局部亮斑，待负责人近景确认。 全屋功能照明保留 A8.5 实机自检，阅读灯近处亮斑纳入原 A8.6 顺延范围，A8.8 复核。 | `0b2763f7500a974feee31a1b390fa464f4414661` |
| WET-01 | P1 | A8.8（原 A8.6） | OPEN | 湿玻璃附着珠与滑落水痕独立叠加。从近景连续观察吞并、头部变大、流痕渐隐及重新聚滴。 原 A8.6 完整顺延，仍需持久状态、真实合并、湿痕衰减与再次聚滴。 | — |
| PROP-08 | P0 | A8.7 | REVIEW | 外窗下沿裂成蓝白条的实物为旧窗台织物，网格包含 Linen 和 Stripes 两组并压过木支架。已清退织物，保留橡木窗台和托架。晴雨从外窗及室内观察。 | `f18b9cc1375044afb7bd9d8b7113309ae83c1700` |
| PROP-09 | P0 | A8.7 | REVIEW | 外窗黑盆属旧 potted-houseplant 盆体和叶片组合，书桌和主架用了同源。换成有独立杯脚、盆口、土面和扎根茎叶的盆栽。检查外窗内外、桌面俯视及高书架支撑。 | `f18b9cc1375044afb7bd9d8b7113309ae83c1700` |
| PROP-10 | P0 | A8.7 | REVIEW | 负责人报告卧室台灯穿帘。复核西窗、北窗与灯罩包围盒，挪灯 86 mm 并向床头 25 mm，灯座仍在柜面，匹配直射灯位。实机复看侧向净空。 | `f18b9cc1375044afb7bd9d8b7113309ae83c1700` |
| PROP-11 | P0 | A8.7 | REVIEW | 卧室柜顶黑团是旧 folded-wool-throw，最低面高于柜顶约 99 mm。已清退，实机在卧室朝柜顶仰看。 | `f18b9cc1375044afb7bd9d8b7113309ae83c1700` |
| PROP-12 | P0 | A8.7 清理，TE05 版本回归 | OPEN | 窗座黑件和线在旧版榉木台灯节点中，台灯直接坐在布垫上。移除旧灯整套，实机晴雨看见完整可坐表面、读物与原 A8.5 阅读壁灯。 原 A8.7.1 补查旧台灯、电线和黑件可能经历史覆盖重新出现。不同入口先确认版本，再核对运行节点、碰撞与支撑。 | `f18b9cc1375044afb7bd9d8b7113309ae83c1700` |
| PROP-13 | P1 | A8.7 | REVIEW | 餐桌果盘的旧纯色占位果换为有凹蒂、果柄和大小色差的果实，保留木碗与布面。斜视核对接触。 | `f18b9cc1375044afb7bd9d8b7113309ae83c1700` |
| PROP-14 | P0 | A8.7 收边，TE03/TE05 回归 | OPEN | 床单头侧原边缘折上床架。局部将头角收进框内，保持其余床品、枕头与垫面，晴雨在床尾和侧边复验。 原 A8.7.1 床单破碎、重复和重叠。实机从床尾及两侧看头角，在 Blender 核对帧间重叠和边界坐标。 | `f18b9cc1375044afb7bd9d8b7113309ae83c1700` |
| OUT-05 | P1 | TE02 水面接口，TE05 海岸回归 | OPEN | 原 A8.7.1 浪花像平面贴图，浅水、海岸冲刷与泡沫深度不自然。从岸岩两侧与沿潮线行走比较晴雨，核对水深、法线、遮挡和泡沫变化。 | — |
| LGT-04 | P0 | TE02 分量诊断，TE03/TE05 枕头回归 | OPEN | 原 A8.7.1 枕头黑影。单独检查底色、AO、法线、实时直射、烘焙间接和枕芯互穿，晴雨及接触视角都需复现。根因待验证。 | — |
| PROP-15 | P1 | TE03 历史资产清单，TE05 摆放 | OPEN | 原 A8.7.1 挂画位置或遮挡异常、对象穿模和假道具。逐项查看画框与墙、窗帘和家具的实际坐标、支撑、半透明排序及旧层残留。原道具问题沿用各自编号。 | — |
| ENG-01 | P1 | TE03-N04 引擎多光调度 | REVIEW | N02 外审登记：公共 PCSS 阴影光源参数静态 4 槽上限。N04 已在 `web/engine/shadows.js` 实现视锥/距离/光强/滞回动态阴影调度器并在降级时显式释放 `shadow.map`，已在 4 栋/20 栋多建筑 7 候选聚光灯场景实测槽位平滑交接（`slotMismatch=false`）。待负责人复核。 | N04（本提交） |
| ENG-02 | P1 | TE03-N04 阴影时间稳定性 | REVIEW | N02 外审登记：屏幕空间 IGN 与 `dFdx/dFdy` 斜率偏移在运动视角下的时间稳定性。N04 已在 `verify-n04-engine.cjs` 完成晴天太阳窗格影与雨夜吊灯半影 20 帧连续行走平移实测（日间均值步差 `0.00177`/最大 `0.00749`，夜间均值 `0.01157`/最大 `0.02273`，无游走与闪烁）。待负责人复核。 | N04（本提交） |
| ENG-03 | P1 | TE03-N03 诊断解耦 | REVIEW | N02 外审登记：`no-probe` 诊断曾因 `if(teProbeOn>0.)` 外层判断同时关闭室外天空遮挡 `teSkyVisibility`。N03 已在 `web/engine/materials.js` 完全解耦 `teProbeOn`、`teSkyOccOn` 与 `teReflOn`，并在 Lab 门廊实测验证 `beauty` 与 `no-probe` 室外亮度一致（`0.26731` vs `0.26731`）、`no-sky-occ` 独立抬升（`0.31720`）。待负责人复核。 | `6ca64b2` |
| ENG-04 | P1 | R13 独立复用盲测 | REVIEW | N02/N04 外审登记：R13 已在独立工作树 `HS09-R13-GROCERY`（分支 `te03/r13-grocery`，端口 `4212`）零引擎改动完成双室三灯 `coastal_grocery_01` 独立生产验证（41 个有意义 ROI 中位误差 `12.86%`、35/41 在 30% 线内、M4 60.00 fps、三栋共存零串扰、全部历史回归零退化），同时实测暴露 `ENG-06`/`ENG-07`/`ENG-08` 与夜间盆栽双面叶片偏亮项（`window_bench_plant` `146.7%`）。详见 `docs/engine/R13-AUDIT.md`，待负责人与外审最终决策。 | R13（本分支） |
| ENG-05 | P1 | TE04 小镇流式与合批 | OPEN | N04 20 栋同屏压力实测定位：光照/探针/反射显存已严格封顶 `7.74 MiB`、阴影封顶 4 盏，但 20 栋未合批全精度建筑同时入镜产生 `4,940` Draw Calls，使 CPU 提交升至 `60.2 ms`（15 fps），且每栋淘汰建筑保留 3 张 `1×1` 占位纹理。需在后续小镇流式阶段引入远景建筑外壳合批/Instancing、建筑级外立面 LOD 与模块级单例占位纹理。 | — |
| ENG-06 | P1 | RC2 入口配置泛化 | REVIEW | R13 冻结验证实测：`web/engine/start.js:13` 硬编码 `WORLD_FILES`。RC2 已改用数据清单 `web/worlds/worlds.json` 动态路由，`/te01.html?world=grocery` 与 `world=coexist` 原生可用。待负责人复核。 | RC2（本分支） |
| ENG-07 | P1 | RC2 资产包可扩展管线 | REVIEW | R13 冻结验证实测：`bake_te02.py:28` 硬编码 `PACKS` 且共用全局 `assetsSHA256`。RC2 已扩展 `assets.js` 与 `bake_te02.py` 支持 `catalog.json` 独立包 SHA-256 校验，新增 `web/assets/rc2/luminaires.glb` 零破坏既有 `lab`/`cafe`/`grocery` 烘焙包。待负责人复核。 | RC2（本分支） |
| ENG-08a | P2 | RC2 离线对照入口泛化 | REVIEW | 原 ENG-08 子项：`bake_te02.py:30` 硬编码 `WORLD_IDS`。RC2 已改为读取 `worlds.json` 动态映射。待负责人复核。 | RC2（本分支） |
| ENG-08b | P2 | 夜间可移动盆栽间接受光 | OPEN | 原 ENG-08 子项：R13 杂货铺雨夜 `window_bench_plant` `webglY=0.0368` 对比 Cycles `0.0149`（`146.7%`）。RC2 复测确认 `props.glb` 内 `shared_cove_aspidistra` 网格未标记为 `foliage`，故 `foliage` 室内自遮挡系数未生效，需后续统一盆栽叶片材质分类或单独校验。 | — |
| ENG-09 | P1 | TE04 多建筑动态灯具性能合批 / Godot 选型 | OPEN | RC2 G1d 实测 3 栋共存含动态灯 `38.05–41.31 fps`（`892` calls）。TE-RC2-FINAL F1 移除窗玻璃冗余半分辨率透射 Pass 后 Draw Calls 降至 `458`，单栋咖啡馆/杂货铺均达 `60.00 fps`，三栋夜间 `45.68 fps`，但三栋晴天仍为 `44.54 fps`（单帧峰值 `66.70 ms`），仍低于 `>= 45 fps` 预登记门禁；TE-G01 Godot 4.7 Forward+ 独立候选在 720p 三建筑晴/夜各 60 s 均达 `60.00 fps`、1080p 三建筑晴天 `60.06 fps`，但 1080p 咖啡馆 6 灯夜全开为 `57.16 fps` 且 Windows/低配/移动 `NOT_RUN`，故保留 `OPEN` 待正式跨平台分档压测后关闭。 | — |
| ENG-10 | P1 | TE-RC2-FINAL Plan A 玻璃回归与 Godot 贴图/资源迁移 | OPEN | (a) Plan A F1 透明玻璃致 `N03` 夜窗局部反射退化（Three.js 冻结态保留）；(b) TE-G01 已通过 `tools/godot/prepare_godot_assets.py` 输出 glTF 2.0 Core-Spec `godot/assets/glb/` 彻底修复 2 张损坏贴图（碎石/树干 0 报错、25/25 资产完整）并经物理清漆玻璃恢复夜间窗面烛火/灯光反射，但上游 `props.glb` 双 UV 告警、Blender 源脚本标准化及退出时 `7` 个 `Texture` RID 警告仍需在正式迁移阶段彻底关闭，故保留 `OPEN`。 | TE-G01（候选修复待迁移） |
| ENG-11 | P1 | Godot 正式迁移：SDFGI 动态遮挡边界与跨平台画质分档 | OPEN | TE-G01/G02 实测确认：(1) Godot SDFGI 仅体素化 `GI_MODE_STATIC`，动态家具与实时门扇不阻断静态 SDFGI 间接反弹（TE-G02 已按决议接受合理边界，门闭直射与碰撞已修复）；(2) Godot 4.7 Metal `viewport_get_measured_render_time_gpu` 返回 `0.0`（标 `NOT_AVAILABLE`）；(3) Windows 中端独显/低配核显/移动端均仍 `NOT_RUN`（TE-G02 已导出 Windows `.exe` 但无实机测试）。 | — |
| ENG-12 | P1 | TE-G02 海边小屋贴图合图（2 GB VRAM）、1080p 多灯预算与 Metal 退出 7 纹理 RID 告警 | OPEN | TE-G02 独立 macOS `.app` 实测暴露三项真实工程待办：(1) `cottage_a87_phase1.glb` 含 `215` 张未合图历史贴图，使小屋 VRAM 达 `1.93–2.09 GB`（对比三建筑模块场景 `1.10 GB`）；(2) `1080p` 小屋夜间 14 灯全开 + High（SSIL+MSAA 2×）落至 `43.22 fps`（720p 为 `79.16 fps`、晴天 1080p 为 `59.34 fps`），需在正式版加入多灯阴影预算或 1080p 默认中档（关 SSIL）；(3) 10× 三场景重载（30 次）已证运行期 `nodeCount=490 / objectCount=2436 / vram=1101.0 MB` 零泄漏，但退出时 Godot 4.7.2 Metal 底层仍恒定报 `7 RIDs of type "Texture" were leaked`，留档持续追踪。 | — |
| GTM-OPT | P2 | 首发 GTM 定位备选（仅登记，不实施） | OPEN | 首发选择“房间陪伴 / 微型海边生活 / 完整小镇”属于未决 GTM 决策，本轮不改变立项或削减长期能力，仅随长期延期事项（流式加载/合批、LOD、远景灯光、碰撞、动态门窗、夜间曝光、海洋/植被/雨窗/火焰、完整玩法）统一登记待负责人拍板。 | — |
| TE-G03-ART | P1 | TE-G03 海边小屋完整环境与生活体验待负责人主观审美签收 | READY_FOR_OWNER_REVIEW | 已完成全局光照校准（移除 `ReflectionProbe.interior` 暗遮 + 清除 30 网格旧暗顶点色）、门板开闭常驻碰撞修复、A7 海岸海洋/浪花、A6 纺织品与 A8.7 道具清理（`PROP-08..14`）、A8 海岸地表与 1,587 户外植被/花岗岩踏步石/海岸岩、3D 遮挡雨、细密雨窗、7 舌壁炉 `H`、5 轨 CC0 空间音频低通遮挡、落座 `C` 及全量会话存档；VRAM 从 `2090 MB` 降至 `1550 MB`。保留未关闭：1080p 雨夜 Medium `46.46 fps` 进一步冲击 60 fps、Godot 4.7.2 Metal 退出时 `1 ParticlesShaderRD + 7 Texture RID` 告警、Windows 实机验证（`NOT_RUN`）及全部历史延期项（`G04` 猫咪、小镇、NPC、玩法）。 | `docs/engine/TE-G03-AUDIT.md` |
| ENG-13 | P1 | 多角色/多点光源夜间动态阴影缓存预算 | OPEN | TE-G04 同条件 Cat ON vs Cat OFF 实测定位：晴天猫咪净开销仅 `+4~10` Draw Calls / `+8~9 MB` VRAM / `+0.08 ms` p95，但雨夜室内多盏启用阴影的 `OmniLight3D` 覆盖范围内，带动态蒙皮骨骼且 `cast_shadow=ON` 的移动猫咪每帧触发静态点光源 6 面阴影贴图重绘，带来约 `+1,290` Draw Calls 与 `+1.4~1.6 ms` p95 增量（720p High `57.56 fps`，1080p Medium `48.80 fps`）。**TE-G05 有限优化进展**：保留猫在太阳/主吊灯/阅读灯/门廊灯/壁炉/全部玩家灯下的真实阴影，将 `cottage_dining` 与 `cottage_porch` 吊灯转为 1 面下照宽角 `SpotLight3D`、收束 `cottage_bedside` 半径至 `3.9 m`，实测 `1080p Med` 雨夜平均 Draw Calls 由 `2,561.26` 降至 `1,940.44`（`-24.2%`），帧率由 `48.80` 升至 `57.14 fps`（`720p High` 达 `59.68 fps`）。保留 `OPEN` 待未来多动物/多 NPC 阶段进一步引入动态阴影调度池。 | `docs/engine/TE-G04-AUDIT.md`、`docs/engine/TE-G05-AUDIT.md` |
| TE-G04-CAT | P1 | TE-G04 写实狸花猫陪伴生产与 C0 环境收口待负责人主观审美签收 | READY_FOR_OWNER_REVIEW (真蜷缩睡眠仍 OPEN) | 已完成 G03 8 项外审差异闭环（卧室全关灯 `0.3730`、公共反射探针统一、三建筑同条件夜 `144.68 fps` 零退化、SDFGI 消融定位探针重渲）、合法可商用写实狸花猫（BlenderKit Royalty-Free 校验通过，公开仓隔离原始模型，32 骨 9 套动画、0 贴图报错、CC0 呼噜/轻叫音频）、公共可复用 `CatCompanion.tscn`、门状态实时联动导航、12/12 交互验证、咖啡馆零改码跨建筑复用、10 分钟（600 s / `67.07 m` / 48 状态切换 / 零泄漏）真实压测及独立包导出。**TE-G05 P0 修复补充**：已移除 `sleep` 躯干滚转扭曲与悬浮并完成四爪接地校验，新增抚摸物理射线隔墙遮挡（`OCCLUDED`）、平滑 Yaw 转向、语义座椅标签解耦与地板摆放物碰撞兼容。**TE-G06 品质收口**：运行时全面下线扭曲扑击态 `sleep`/`rest`，切换为自然贴地静坐 `sit`（降速平静呼吸），升级眼角膜清漆高光与毛发暖轮廓提亮，并将合成猫声替换为 **Wikimedia Commons PD/CC0 真实猫录音**（`cat_purr.wav` / `cat_chirp.wav`，附试听样带）；**真实蜷缩睡眠骨骼动画仍诚实保留 `OPEN`**，待负责人决定是否授权采购商用写实动画包。`WET-01`、`PROP-07`、`ENG-12` 及全部历史项保持原状态，Windows `NOT_RUN`。 | `docs/engine/TE-G04-AUDIT.md`、`docs/engine/TE-G05-AUDIT.md`、`docs/engine/TE-G06-AUDIT.md` |
| W0-WEB | P1 | TE-G05 W0 → TE-G06 W1 Godot Compatibility WebGL2 自主发行评估（`WEB_LIMITED` → `WEB_ROOM_CANDIDATE`） | OPEN | W0 实测未烘焙整包 `.pck` `118.86 MiB`、20 Mbps 冷启 `59.97 s`、`38.78 fps` 且白昼暗部塌陷，裁决 `WEB_LIMITED`。**TE-G06 W1 补测更新（裁决 `WEB_ROOM_CANDIDATE`）**：在隔离工程 `experiments/w1-web-lightmap/` 完成官方 Godot 4.7.2 UV2 (`425` 网格) + 桌面 Editor Metal GPU 真实昼/夜 `LightmapGI` 烘焙（零删室内遮挡）+ 静态预压缩 gzip 与 WebP 优化，Chrome 158 实测总 gzip 降至 **`74.88 MiB <= 80 MiB`**、本地冷启 **`4.89 s`**、20 Mbps 冷启 **`33.31 s <= 45 s`**、60 s 真实键鼠 **`60.01 fps`** (`p95=18.3 ms`)，动态移灯与 `IndexedDB` 恢复及生产 QA 隔离均 PASS；保留单房间范围（不外推完整游戏）、`3.59 s` 昼夜切换顿挫、白墙轻度 UV2 斜纹、未加密 `.pck` 资产许可风险（`index.pck` 需 R2 非 Pages）及 Safari/Windows/移动 `NOT_RUN`，保留 `OPEN` 待负责人拍板。 | `docs/engine/TE-G05-W0-WEB-FEASIBILITY.md`、`docs/engine/TE-G06-W1-WEB-LIGHTMAP.md` |
| TE-G05-LOOP | P1 | TE-G05 微型海边生活闭环（岸边拾取→杂货铺兑换→所有权摆放→v2 原子存档）待负责人审阅 | READY_FOR_OWNER_REVIEW | 已在脱离仓库 macOS `.app` 完成 `3/3` 连续端到端闭环实测（12 处潮间带拾取、显式路牌切场、杂货铺原子兑换、灯具+2 件非灯具装饰品真实所有权摆放与回收复放、生产模式关闭无限刷物、`schemaVersion: 2` 原子存档与 G04 v1 迁移/损坏恢复）、100% G04 回归与 28 秒实机视频。**TE-G06 收口修复**：已嵌入 SIL OFL 1.1 `NotoSansSC` 彻底修复“杂”字等中文缺字，升级精确子集求等价兑换（7/7 回滚）、原子事务存档（10/10 失败注入 + 3 独立 OS 进程断电恢复 PASS）、跨场景 `world_states` 持久（猫位 `delta=0.0 m`）、3D 射线隔墙拾取拦截，并修复实操暴露的 `coastal_entry_bay` 隐形门洞碰撞。 | `docs/engine/TE-G05-AUDIT.md`、`docs/engine/TE-G06-AUDIT.md` |
| TE-G06-PROD | P1 | TE-G06 正式产品品质收口、正式 UI、真实键鼠实操与独立发行包待负责人验收 | READY_FOR_OWNER_REVIEW | 已在脱离仓库 macOS `.app` (`289 MB`) 完成：精确子集求兑换与 7/7 回滚、原子事务存档 10/10 失败注入 + 3 独立 OS 进程断电截断恢复 PASS、跨场景完整状态持久、`coastal_entry_bay` 杂货铺隐形门洞碰撞修复、全链路真实键鼠操作录屏与 60 s 实操压测（`allCoreRealInputPass = true`, `58.12 fps`）、正式产品主/暂停菜单与可关闭轻引导（生产版零开发面板/零 QA 桥）、SIL OFL `NotoSansSC` 字体、云层天空与多尺度海岸地貌 Shader、Blender 原创 CC0 精雕贝壳/海螺/海玻璃与杂货铺货架药瓶木箱、三层雨窗与壁炉火星、客厅高光校准及 Wikimedia PD/CC0 真实猫录音；无干扰 60 s M4 基准 1080p Med (`57.94 / 53.46 fps`)、720p High (`57.92 / 59.70 fps`) 及 G04/G05 100% 回归通过。诚实保留：猫咪真实蜷缩睡眠动画 `OPEN`、卧室底板微弱细线接缝、Windows/Safari/移动 `NOT_RUN`、Metal GPU timer `NOT_AVAILABLE`、退出 7 纹理 RID 告警及全部历史待办，未启动 `G07`/小镇/NPC/支付/公网部署。 | `docs/engine/TE-G06-AUDIT.md` |

## G07 继承与长期产品条目

[唯一产品路线](../docs/PRODUCT_ROADMAP.md) · [实物与许可](../docs/engine/TE-G07-HISTORICAL-INHERITANCE.md) · [运行证据](../docs/engine/TE-G07-AUDIT.md)。下列条目均待负责人签收，原有缺陷及门槛保留。

| ID | 优先级 | 状态 | 依赖、触发条件、后续归属 |
|---|---|---|---|
| WORLD-REEF | P0 | PARTIAL | 当前历史浅礁/峡谷转换及运行证据见 G07 审计。剩余原远海、沉船、生态密度须按资产与性能预算另行批准 |
| PLAY-DIVE | P0 | PARTIAL | 已实跑短程自由潜及上浮返岸。历史可选水肺装备、边界/多设备覆盖及连贯视听保留待验收 |
| PLAY-CATCH | P0 | PARTIAL | 原冠螺、刺参及扇贝。冠螺、刺参与公共换灯路径已经实跑。历史渔获日志、蟹逃跑、更多物种和自然更新继续保留 |
| G07-PERF-NIGHT | P1 | OPEN | 水域两条运行达标。原小屋雨夜未复现 G06 参考，1080p Medium 43.20 FPS / 26.98 ms，720p High P95 23.42 ms。同会话冻结 G06 同样变慢。保留控制样本，后续需隔离 GPU 与资源驻留后重测。见 G07 审计 |
| REEF-OPTICS | P1 | PARTIAL | 已有 Godot 海面底侧、天气雾与历史焦散纹理。浅水光斑、近处材质对比、雨夜视距与连续听感需负责人实机验收 |
| WORLD-COAST-TRANSIT | P1 | OPEN | G08 已验证 T01 外塔、栈桥和开放艇的米制、实际碰撞和登离船。原货仓、航行、灯塔内构仍开放 |
| WORLD-TOWN | P1 | PARTIAL | G08 共享三栋建筑、实际步行、港区加载与建筑局部存档。人工验收、逐栋流式卸载和 NPC 导航留后续 |
| G08-LOAD-01 | P1 | OPEN | G08 性能复验。首次独立包初始化 17.17 秒，录像中峰值 1,463.50 ms。无录制路线峰值 54.26 ms。须隔离启动缓存、焦点与录制开销 |
| G08-UI-01 | P2 | VERIFIED（G09） | G08 原生弹窗失败保留。G09 改为同 Canvas 的三档互斥按钮，实机鼠标 Low/Medium/High 均通过。保存 High、改到 Low 后 F9 恢复 High |
| G08-ASSET-01 | P2 | OPEN | G08 资源收口。港区恢复资产约 16 MiB，超过 12 MiB 预登记。保留源材质，量化合图与压缩画质后复测 |
| NPC-STORY | P1 | OPEN | G09 对话、行为与导航，G10 主线。依赖街区与公共状态 |
| PLAY-TRANSPORT | P2 | OPEN | G22 小艇驾驶、挂卸、货仓与存档已通过独立工程门禁，人工驾驶舒适度待签收。自行车及后续海运沿用公共通行和输入预算 |
| PLAY-MANAGEMENT | P2 | OPEN | 手工、经营与居所。依赖 G07 经济及独立内容授权 |
| PLAY-COOP | P2 | OPEN | 可选双人陪伴。依赖单人核心验收、状态隔离和网络决策 |


## G08 继承补充

- WORLD-TOWN 的回归和性能见 [G08 审计](../docs/engine/TE-G08-AUDIT.md)。门、柜台、道路与室内区域已有数据语义，G09 居民功能留后续阶段。
- WORLD-COAST-TRANSIT 维持 OPEN。历史灯塔、栈桥与开放艇已有真实输入证据。船舱库存和驾驶仍待恢复。
- REEF-OPTICS 与 G07-PERF-NIGHT 保留。固定机位 A/B 已补齐。低负载倒序小屋雨夜 G06 53.72 FPS / 21.60 ms 达标，G07 44.66 / 24.78、G08 43.52 / 24.76 仍未达标。禁水域驻留未改善。旧单场景十次成对重载总计时间单轮最高 1,015.65 ms，单次挂载未独立计量。
- PLAY-CATCH 使用公共资源区域和当前五个稳定 ID，完整生态更新与旧渔获日志仍未完成。

## G09 外审增量

| ID | 优先级 | 状态 | 范围及归属 |
|---|---|---|---|
| ART-CAFE-FRAGMENTS | P2 | OPEN | 咖啡馆柜台侧墙上沿黑色碎片，G09 实机仍可见。排查外部植物、几何穿墙、阴影三项，G11 收口 |
| ART-TOWN-LANDMARK | P2 | OPEN | G08 实机同时可见近、远两处塔形地标。核对旧远景来源及近塔地理设计，G11 场景审查 |
| ART-TOWN-SKY-ROAD | P2 | OPEN | 灰蓝无云天空、坡地和道路硬切、植被，G11 品质收口。G09 源码轮从返岸坡直切旧小屋前道路边缘曾卡住，对应 `unrecorded-return-edge.log`，保留独立成功路线及边缘故障 |
| ART-TOWN-INTERIORS | P2 | OPEN | 店内生活陈设、夜间街景与同路灯体感，G11 品质收口 |
| NPC-ANIM-PROD | P2 | OPEN | 居民站姿与移动态已通过一期实测。完整工作、坐姿、口型、组合避让、角色美术及室内多蒙皮点光阴影留待 G11 或公共扩展 |
| ENG-TOWN-BOUNDS | P1 | OPEN | 共享降雨体积上限 4，单船 dry_hull，三建筑常驻。港区释放实体和碰撞，保留导入缓存。16 MiB 交通资产预算缺口归 G08-ASSET-01 |

REEF-OPTICS 保留原尺寸及水下阴影、GI、浅礁焦散、植物光照、雨夜手电以外近全黑等差距。刺参约 0.91 m 的运行尺度待物种与展陈定标。猫咪真睡、旧小屋雨夜性能和所有其他已知延期继续开放。

G09 仓外首开仍触发 G08-LOAD-01：从进程日志建立至结束约 114 秒，Metal 编译服务最高观察约 418% CPU。运行内初始化 5.836 秒，真实进度显示继续待办。正式操作路线和首次启动分开测量。

G07-PERF-NIGHT 继续 OPEN。G09 同会话带猫 50.68 FPS / P95 21.66 ms 单次过原门槛，关猫诊断 54.12 / 21.82，P95 绘制调用 2,594→1,823。历史未达标数据未撤销。正式设置保持原内容与质量。

## G10 延续与 G11 收口

- `G08-LOAD-01` 保留。G10 原生进程有实际资源读取和打开小镇阶段提示。系统窗口出现之前的启动、Metal 缓存与宿主压力需 G11 同条件复验。
- `G07-PERF-NIGHT`、`ENG-13` 与跨平台保留。常规性能矩阵按永久轻量策略标 NOT_RUN，既有失败和达标样本继续保留。
- `ART-TOWN-SKY-ROAD` 保留地形硬切和材质品质。G10 局部延长原返屋碎石步道支撑，验收独立于美术收口。
- `NPC-ANIM-PROD` 保留职业辨识、工作和坐姿、谈话镜头与大型动态阻挡，G11 合并审查。G08 咖啡馆碎面与双塔、历史外景、织物、书籍、雨珠、壁炉、猫真睡及 `REEF-OPTICS` 均保持历史状态。
- `PLAY-CATCH` 的最小再生仅覆盖现有五个点。更多生态和物种、刺参尺度、原捕捞日志、水肺、沉船与章鱼洞仍延期。原船驾驶、摇荡、货仓和塔内楼梯与光束保持原继承记录。
- `G10-DOCK-01` · P1 · OPEN · G11。栈桥往码头的斜坡上行在约 `(6.37, 2.30, -23.80)` 受阻。另一路线走到海面，经原岸坡和修复后的返屋碎石道通过。保留两份现场证据。原岸坡三角度验收未完成。

## G11-A 陆上视觉与通行

- LGT-03、OUT-04、PROP-07 保留。台灯扩散配光、固定吊灯与壁炉光色接受本轮实机观察。深入火焰、柴薪、余烬、雨窗与猫的自然睡姿归 G11-B。
- ART-TOWN-SKY-ROAD、OUT-03 保留。共用天气云层、米制地表、草簇、碎石道和两类原始岸岩经过本轮生产。全部植物与岸岩自由近观、水下岩壁材质另验。
- ART-CAFE-FRAGMENTS 与 ART-TOWN-LANDMARK 保留历史问题及场景修正。旧咖啡馆树冠顶点进入上部室内，调整后该树 194→0。原小屋远景 Pelican Light 的塔身从正式小镇装配中剔除，同组值守屋保留。T01 近处实体航标继续作为街区地标。
- G10-DOCK-01 保留原失败证据。G11-A 上层坡面和碰撞使用同一条新纵剖面，上部平台跨过横向道路边缘。中心与斜向往返、原 G10 保存点恢复均实机通过，保留人工验收。
- G07-PERF-NIGHT、G08-LOAD-01、ENG-12、ENG-13 继续跟踪。M4 1080p 平衡档雨夜带猫 32 秒单样本 55.56 FPS / P95 19.85 ms。正式性能清账、跨平台、发行仍待 G11-C。G11-B 与 G11-C 未启动。

## G11-B 水下与生活环境

- `REEF-OPTICS`、`WORLD-REEF` 保留。原 48 帧动态焦散和海草图集重新进入 Godot，原砂石的米制纹理与粗糙度继续保留。刺参实际展示约 0.21/0.24 m，资源 ID 与价格不变。深峡谷、完整生态、水肺、沉船、章鱼洞及水面纵深仍待后续覆盖。
- `OUT-03`、`ART-TOWN-SKY-ROAD` 保留。共享街道模块旧裂岩已换为原岸岩家族扫描，树根按地形埋入，启用已有橄榄树 LOD。道路侧坡有对应碰撞，旧 A 码头与高度恢复继续保留。完整植被和岸岩近景待人工验收。
- `PROP-07`、`WET-01`、`LGT-03` 保留。已有火焰层次、发光范围和雨珠融合近似已细化，真实炭化、跨水珠持久吞并、屋顶缝和严苛采光角度继续开放。
- `TE-G04-CAT`、`NPC-ANIM-PROD` 保留。恢复咖啡馆已有同骨架短动作，雨夜避雨下实机播放已确认。近侧人物剪影、成熟坐姿、长期工作循环和猫真睡仍缺合格资产。候选、格式和许可见接力。环境混音调整后的人工听感待验。

## G11-B.1 水下沉浸感与生活环境

- `REEF-OPTICS`、`WORLD-REEF` · PARTIAL。晴天峡谷新增可辨的中景层次，浅礁沿用历史图集并改为沿折射光线投射。夜间手电约 3 m 能照出近处砂地与草根，深处远景仍不可依赖。完整海底生态、远处分带及达到历史美术品质继续待验。
- `ART-TOWN-INTERIORS`、`ART-CAFE-FRAGMENTS` · PARTIAL。公共探针不再覆盖漫反射，玻璃的灯具白核在实机复查中消失。模块木铺板及实际屋脊遮蔽已接入。保留屋顶接头、室内疑似碎片、反射随天气的全场景和保真验收。
- `ART-TOWN-SKY-ROAD`、`OUT-04` · PARTIAL。碎石路肩沿用原扫描并匹配原草地米制纹理。街景仍可辨局部硬边和近处树冠片状感。
- `WET-01`、`PROP-07`、`LGT-01`、`LGT-03`、`NPC-ANIM-PROD` 保持开放。雨窗已共用连续落滴、局部积量和衰减湿痕，需近看确认动态真实感。卧室热点、壁炉火膛与炭化、猫真睡和居民完整坐姿及职业动作仍未签收。人工听感 NOT_RUN。
- `ENG-12`、`ENG-13` · OPEN。最终 1080p 平衡档咖啡馆雨夜 42.21 FPS / P95 25.99 ms，FAIL。小镇短时原地退出仍见 7 个 Texture RID 和 WAV/Playback 对象残留，空原生项目无警告。运行期持续增长与历史矩阵 NOT_RUN。

## G11-C.0 商品候选前置稳定性

- `ENG-13` · FAIL / OPEN。M4、1080p 平衡档、同机位，基线咖啡馆雨夜 42.43 FPS / 25.82 ms。单因素复核显示两盏近处点光的阴影贡献最大，SDFGI 次之；雨窗动画差异较小。按建筑投影范围分组的候选未加速咖啡馆，已撤回。最终 44.95 / 23.93 和 41.33 / 29.13 均未过 45 FPS。
- `G07-PERF-NIGHT` · FAIL / OPEN。本轮小屋原生雨夜机位，猫存在，35.92 FPS / P95 31.87 ms。场景及姿态与历史样本有差异，不能归因为本轮音频退出改动。全浸浅礁同档代表样本 60.00 FPS / 19.40 ms，达原门槛。
- 最终美术、完整雨窗吞并、深礁、猫真睡、居民坐姿与工作动作、全历史矩阵及跨平台门槛继续按原台账保留。正式候选等待外审与阶段批准。
- `ENG-12` · FAIL / OPEN。原位对照直接退出、正常回收音频及提前关闭 SDFGI 后退出，均剩 7 Texture RID 与 11 个零引用 RefCounted。短程出入水三轮对象、资源和显存总体稳定，长程增长 NOT_RUN。历史音频残留在该短时对照未独立复现。

## G11-C.0.1 公共雨夜性能

- `ENG-13` · FAIL / OPEN。G05 定向小屋灯仍有效。A 将模块吊灯改为宽角 Spot 获得局部性能收益，但上墙配光和木顶退化，已回退。B 的距离投影预算在小屋同进程对照有收益，最终原生 1080p 平衡档咖啡馆 41.88 / 43.39 FPS，小屋 44.48 / 42.73 FPS，四段均未达 45 FPS 和 23.012 ms。原门槛保留。
- 旧资源、退出和其他产品问题保持开放。正式候选及跨平台不在本检查点展开。

## TE-G12-SPACE

候选 A 的空间遮挡与静态投影合批可复现降低提交。原生小屋和浅礁通过，咖啡馆失败。默认沿用 C.0.1 渲染路径。5 分钟跨区复测完成，进程退出仍有 7 Texture RID 与 11 个对象告警。B 绑定成功，净收益不足，邻区切换退化，BLOCKED。[独立 QA](../handoff/TE-G12_SPACE_RESUME.md)

## TE-G14 猫咪陪伴

TE-G04-CAT 保持开放。自主陪伴及本轮隔离档跨进程恢复通过独立 QA，局部侧卧试做因支撑与动作观感未签收仅保留诊断，真实睡眠 BLOCKED。[开发接力](../handoff/TE-G14_RESUME.md)

## TE-G14.1 猫咪动作与音频

| ID | 优先级 | 问题 | 状态 | 下一验收 |
|---|---|---|---|---|
| CAT-GAIT-01 | P0 | 直走滑步、后腿机械感、起步与急转支撑 | PARTIAL | 独立近景证实稳定直走多数约 1–2 cm，转向单段爪端横移最高约 21 cm，后肢仍显机械。完整模型与动作候选待负责人决定。 |
| AUD-ROOM-01 | P0 | 室内疑似管道滴水 | READY_FOR_OWNER_REVIEW | 独立分轨和主混音已录，关门雨夜 900–2600 Hz 能量比约 81% 降至 30%。人工听感 NOT_RUN，晴天若仍有异常继续查海浪和风轨。 |
| CAT-AUDIO-01 | P0 | 近景缺少鲜明呼噜与猫叫 | READY_FOR_OWNER_REVIEW | 晴天与雨夜按 E 各录到一次完整呼噜，接近叫声及约 15.3 dB 远近衰减已验证。人工听感 NOT_RUN。 |

原 TE-G04-CAT、G14 真睡 BLOCKED 和 G13 猫毛动态 PARTIAL 继续开放。见 [G14.1 接力](../handoff/TE-G14_1_RESUME.md)。

## TE-G15 浅礁生态一期

- `CAT-GAIT-01` PARTIAL。改用可通行的步行弧线，坐姿轻抚保持朝向。后腿品质和阻挡重选待复核，真实睡眠 BLOCKED。
- `CAT-AUDIO-01` READY_FOR_OWNER_REVIEW。雨天叫声小幅增益。自然触发回归与人工试听 NOT_RUN。`AUD-ROOM-01` 继续开放。
- `WORLD-REEF`、`PLAY-CATCH` PARTIAL。鱼群、扇贝闭壳和第六处公开捕捞已在开发原生入口实跑，近景植物、水边薄边、雨夜能见度、完整渔获日志及更多物种仍开放，两段正式性能 NOT_RUN。

[接力](../handoff/TE-G15_RESUME.md)

G15 独立复测已记录小屋 48.28 FPS、浅礁 59.97 FPS，均满足各自 P95 原门槛。猫急弧与后腿、鱼群循环自然度、旧宽叶及异常流水声仍待外审。 [独立 QA](../handoff/TE-G15_RESUME.md)

## TE-G16 独立 QA 增补

- `WORLD-REEF` · PARTIAL。约 X56 / Z102.6、Y−17.7，朝 +Z 可见旧 Far meadow 黄绿色斜面。关闭该网格的同机位诊断消失，实际海床坐标与测试路径碰撞通过。后续将旧岸架与新海床坡面接续，验证 X35 侧边和实际碰撞。详见 [G16 QA](../handoff/TE-G16_RESUME.md)。

## TE-G17 开发检查点

- `WORLD-REEF` · PARTIAL。G16 Far meadow 黄绿色斜壁在原机位经几何与碰撞接续消除。有限沉船探索和资源进入独立 QA。远侧坡形、宽叶海草、全边界与人工音画留待验。
- 分块失败恢复留待办。G17 退出仍可见 7 Texture RID 与 12–13 ObjectDB，未定位所有者，独立生命周期未测。

G17 独立复查。旧黄色斜壁在原机位消失，西向砂岩陡坡顶部和两侧硬截，岸架自然接续 FAIL。整体美术、人工听感与分块加载失败恢复仍开放。有限往返记录未见节点或资源数量逐趟增长，退出告警保留。[独立证据](../handoff/TE-G17_RESUME.md)

[TE-G18](../handoff/TE-G18_RESUME.md) 独立 QA PARTIAL。WORLD-REEF P0 自然接续 FAIL，候选原朝向右侧仍见床面硬截，已回退 G17 地形并暂停扩张。PLAY-CATCH 手记通过两代实采、重复拒绝、兑换保留、旧档与重启。退出资源告警及原有延期项继续开放。

## TE-G20 独立 QA 检查点（PARTIAL）

- `WORLD-REEF` · PARTIAL。隔离切片自然海岸、西南原失败角、深水三平面岩石与沉船盆地均消除长段直立挡墙与竖向 UV 拉伸，全流程玩法/历史 ID/手记/兑换/新进程读档/两趟往返回收/缺块回撤全部通过。独立 QA 新发现两项保留项：(1) 北侧非预设视角鹈鹕岬 `W.x=21.93` 处旧 `Ground` 与 G20 岩坡陆上接缝有明显材质色差（叠加水下低仰角 1 像素细缝）；(2) `--g20-coast` 在 1080p FSR2 0.77 下跨区 30 s `34.94 FPS / P95 38.27 ms`、雨夜带猫亮灯小屋 `35.41 FPS / P95 44.43 ms`（FAIL；同会话 G18 默认对照 `50.41 FPS / P95 20.79 ms` PASS），源于 324 块常驻三平面海岸分块并发提交。
- **TE-G20.1 独立 QA（PARTIAL，性能与契约门禁全通过）**：地理材质分档、水线滞回可见性预算与干地外海推迟调度通过两段正式 30 s 1080p FSR2 0.77 + G12-A 门禁（跨区动态加载 85 块 `59.94 FPS / P95 18.91 ms` PASS；雨夜带猫亮灯小屋 `49.80 FPS / P95 21.31 ms / Max 25.82 ms` PASS，同会话 G18 对照 `49.84 / 21.30`），两趟往返卸载重建、缺块回撤与新进程读档全通；`W.x=21.93` 水下细缝已消除，北侧鹈鹕岬大幅收敛（仅留极轻微脊线明暗差）。具备默认候选资格，维持 G18 默认待负责人最终音画与切换裁决。见 [TE-G20.1 独立 QA 接力](../handoff/TE-G20_1_RESUME.md)。
- `RENDER-JITTER-01` · P0 · **`OPEN / INTERMITTENT`**（根因 `UNKNOWN` · 复现 `NOT_REPRODUCED`）：负责人实机曾观察到海面与水下高频视角交替抖动（两段手机录屏，外审逐帧确认为相邻帧在两不同视角间规律交替）。开发 70+ 场景零停顿 GPU 环形缓冲诊断及负责人 F8 人工大范围试玩均未复现；按外审决议不得标 `FIXED`/`PASS`，暂不作为 G20.1 阶段唯一阻断项。F8 实时抓帧脚本已持久化至 `tools/godot/g20/diag_live_capture.gd`（启动命令见 `handoff/TE-G20_1_RESUME.md`），后续若复现立即按 F8 抓取原始鼠标/相机/连续帧定向定位。
- 维持 G18 默认入口不切换；既有退出 `7 Texture RID` + `10–23 ObjectDB` 告警、Windows/人工听感及负责人最终自然美术签收继续开放。见 [TE-G20 独立 QA 接力](../handoff/TE-G20_RESUME.md)。

## TE-G21 开发检查点（`READY_FOR_QA`）

- `WORLD-REEF` / `PLAY-CATCH` / `PLAY-DIVE` · PARTIAL（进入独立 QA）。在 `--g20-coast` 候选世界恢复 `bluetime@72c124f` 两种互补海洋生物：可捕捞底栖**礁岸泥蟹**（CC-BY-4.0 扫描甲壳 + 4 关节螯 + 8 足三节步态 IK + 举螯侧逃 + `E` 键水下 ping 捕捞/手记/兑换/隔离存档防重入刷物）与纯观赏浮游**海月水母**（项目原创双层伞体/粉红马蹄生殖腺/口腕/72 触须/GPU 搏动，严格水层净空且不可捕捞）；升级浅礁 `tile (0, 1)` 弯扭多叶片海草草甸；新增默认关闭的可选 CC0 水肺呼吸音效模式（`N` / `--scuba-audio`，零氧气惩罚，附 14 s 真实 Master 混音样带）。
- 保留全部开放项：`RENDER-JITTER-01` 继续 `OPEN / INTERMITTENT`（`NOT_REPRODUCED`）、人工音画签收 `NOT_RUN`、正式 30 s 性能门禁留待独立 QA（插电且关闭 `lowpowermode`）、既有退出 `7 Texture RID` 告警与 G18 默认不切换均原样保留。见 [TE-G21 开发接力](../handoff/TE-G21_RESUME.md)。
- G21 收口已定向修复冒号命名空间的蟹类 ID 被存档校验拒绝。隔离写入及新进程恢复通过，完整实操留独立 QA。既有 256 条再生记录上限在扩域长线存档仍需验证。室内节点隐藏已观察，零增量绘制尚未做同条件对照。
- G21 独立 QA PARTIAL。水下泥蟹选路缺历史礁石网格 clearance/遮挡检测，腿脚贴地与近礁避障待外审。独立水母近身拒捕与人工听感 NOT_RUN。两段性能门禁过线，保留晴天 89.126 ms 长帧与雨夜补样 P95 窄余量。退出 7 Texture RID / 23 ObjectDB FAIL，F8 抖动未复现，根因仍 UNKNOWN。
- RENDER-JITTER-01 定向复现：G21 自动化输入在两方向相机姿态间每两帧交替，鼠标增量同步反号。该次自动化来源已定位，原负责人手机视频与手动试玩的关联仍待验证，保留 OPEN / INTERMITTENT。详见 G21 接力与连续帧。

- `QA-AIM-OSCILLATION-01` · P1 · **PASS / CLOSED（该自动化路线）**：G20 公共自动瞄准的过量反馈导致 G21 自动测试隔帧来回转向；已实现阻尼、容忍区和等待，并在移动抓帧复测。旧请求与接收量约 1.187 倍差异具体来源 UNKNOWN。与 `RENDER-JITTER-01` 正式玩家症状分开跟踪。

### G21 收口与 Production First 裁决

证据锚点为 [DS-R01 原始报告与探针](../handoff/evidence/te-g21-ds-r01) 及 [G21 收口](../handoff/TE-G21_RESUME.md)。

| ID / 批次 | 来源、环境与证据 | 严重度 / 验证 / 阻断 | 归属与触发 |
| --- | --- | --- | --- |
| G21-CRAB-CLEARANCE / ECO | G21 开发与 GLM 独立原生 A/B。泥蟹在扇贝中心停留，独立复跑近壳侧逃 107→0 碰撞球侵入帧 | P2 / 扇贝定向 VERIFIED，完整生态 PARTIAL / G22 非阻断 | 泥蟹避障。历史完整行为集中打磨 |
| G21-CRAB-CLEARANCE-EDGE / ECO | GLM 独立 native、synthetic。足迹 0.30 m 外缘、低矮及高凹体、脱困误放行；腿或钳可重叠，正常卡死未证实 | P2 / PARTIAL / G22 非阻断 | 泥蟹。集中打磨，出现卡死或核心阻断重新分诊 |
| G21-CRAB-QUERY / PERF | GLM 合成密障最坏约 10–15 ms/蟹；普通定向 A/B 接近，密集原生退化 UNKNOWN | P2 / RISK / G22 非阻断 | 密集生态或实测长帧时处理 |
| RENDER-JITTER-01 / PERF | 负责人历史人工高频抖动，G20.1/G21 F8，归因 UNKNOWN | P0 / OPEN、INTERMITTENT、NOT_REPRODUCED / 沿用负责人暂不阻断例外 | 实复现立即 F8 取证并裁决 |
| ENG-12 / ENG、PERF | G21 原生雨夜退出 7 Texture RID / 23 ObjectDB，长期增长 UNKNOWN | 历史 P1 / FAIL、OPEN / 目前退出债不阻断 G22 | 崩溃、持续增长或影响正常退出时处理 |
| G21-RAIN-HEADROOM / PERF | G21 M4 雨夜门禁 PASS 余量窄，晴天 243.146 ms 长帧含诊断窗口、归因 UNKNOWN | P2 / RISK / G22 实际门槛独立验证 | 原生实测违反门禁时处理 |
| WORLD-REEF / PLAY-CATCH / PLAY-DIVE · ECO、ART、UIUX、AUDIO | 沿用水母近身拒捕、完整历史行为、猫动作、水下风格、交互提示 | 原级别保留 / PARTIAL 或 NOT_RUN / G22 非阻断 | 主体完成后分批。负责人音画签收 NOT_RUN |

### G22 非阻断品质债

| ID / 批次 | 来源、环境、现象与证据 | 严重度 / 验证 / 阻断 | 归属与触发 |
| --- | --- | --- | --- |
| G22-DOCK-HORIZON / WORLD | 开发 M4 Metal，栈桥朝船和远岸。返港两轮 JPEG 左缘可见远岸局部悬岩，根因 UNKNOWN，主路线连续通过。见 [返港截图](../handoff/screenshots/te-g22/04-return.jpg) | P2 / OPEN / 当前远景问题，G22 非阻断 | 世界布局批次。若切入可航区域出现地形破裂或路径受阻，重新分诊 |
| G22-HULL-WATER-EDGE / ART | 开发 M4 Metal，靠泊时看木横座两侧，有细水线和局部亮边；艇内无整体浸水，含浪的完整动态观感待独立 QA。见 [返港截图](../handoff/screenshots/te-g22/04-return.jpg) | P3 / OPEN / G22 非阻断 | 船资产与水体接合集中打磨 |
| G22-BOAT-AUDIO / AUDIO | T01 船只输入路径调用公共声音解锁，未发现专用历史合法音轨。G22 使用原公共海岸环境音，人工听感 NOT_RUN。见 [历史回查](../handoff/TE-G22_RESUME.md) | P2 / NOT_RUN（人工） / 基础驾驶反馈已交付 | 音频批次核对速度反馈、配乐及水花 |

独立 M4 Metal QA 复见 `G22-DOCK-HORIZON` 远岸悬空岩块及两栋白色房体，检查的两条临港航线连续可通行。沿用 P2 / OPEN，触发实质通行破坏时重新分诊。 `G22-HULL-WATER-EDGE` 复见艇内细水线及近舷水线，动态样本通过下水及返船，未见持续严重穿模或整艇浸水。沿用 P3 / OPEN。`G22-BOAT-AUDIO` 人工听感继续 NOT_RUN。[返港原片](../handoff/screenshots/te-g22-qa/04-return.jpg) · [独立动态证据](../handoff/evidence/te-g22-qa/native-motion.mp4)

`RENDER-JITTER-01` 代表路线 NOT_REPRODUCED，保留 OPEN / INTERMITTENT 和原暂不阻断例外。 `ENG-12` 雨夜退出复见 7 Texture RID / 23 ObjectDB，历史 FAIL / OPEN；两趟有限挂卸没有第二趟重复增长，长期增长 NOT_RUN。 `G21-RAIN-HEADROOM` G22 正式雨夜 P95 21.801 ms，原风险及历史失败数据保留。[独立 QA 接力](../handoff/TE-G22_RESUME.md)

### G23 主体承载与品质余项

- **G22-DOCK-HORIZON**。G22 原始悬空截图和 P2/OPEN 历史保留。G23 主体范围按 TOWN-02 验收。已定向处理原 Pelican Light 远景组和在 G20 高程之上显著脱离地面的 A8 旧岩石。证据见 [G23 接力](../handoff/TE-G23_RESUME.md)。
- **G23-CANOPY-RAIN** · P2 / 实际雨滴观感 NOT_RUN / 非阻断。候选复用四项街区雨遮挡预算。三间公共建筑屋顶优先，杂货铺一段廊檐未进入候选遮挡列表。ART 集中验收时以小雨贴近杂货铺外廊复查，评估按相机区段挑选遮挡体。

- **G23-ROAD-JOINS / WORLD** · G23 v3 开发 M4 Metal。首次北路接坡、旧住宅支路反向、滨坡横巷及潮讯站出口分别留下受阻证据。最终主街与潮讯站采用同一入口高程，东西横巷定向实跑通过。完整双趟生命周期仍未验证，维持 TOWN-02 PARTIAL。旧住宅支路反向接缝尚未定位，现有近家港街作为返家替代路线。待同版本家镇往返时复核。[原始记录](../handoff/evidence/te-g23-v3/)

- 独立 QA 更新 `G23-ROAD-JOINS`，住宅支路反向为 **P1 / FAIL / 阻断**。原方向与固定朝向实按 W 均复现，后者位移 0 m，命中临港咖啡馆凸窗基脚立面。仅试一次支路局部绕行，原生前向复测在另一位置受阻后撤回。近家港街仍可作为返家通路。[QA 原始复现](../handoff/evidence/te-g23-v3-qa/seam-original.json) · [失败绕行](../handoff/evidence/te-g23-v3-qa/seam-p1-attempt.json)
- `G23-TIDE-HALL-LIGHT` · ART · P2 / OBSERVED / 非阻断。晴天潮讯站内角及家具偏暗，仍可进出及触发渔人对话。判断来自 M4 原生截图，负责人照明观感待签收。集中环境美术时复看。[实机图](../handoff/screenshots/te-g23-v3-qa/04-tide-station.jpg)
- 独立 QA 复见 `ENG-12`。雨夜退出仍有 7 个 Texture RID 和 23 个 ObjectDB 实例告警，保留历史 FAIL / OPEN。代表路线未观察到历史人工连续抖动，`RENDER-JITTER-01` 仍为 OPEN / INTERMITTENT，根因 UNKNOWN，沿用已批准例外。

### G23-R01 S1 · 私人小屋布局纠偏

- **G23-HOME-PRIVATE-SPACE / WORLD / 产品 P1 / OPEN / HOLD** · 负责人确认 G23 v3 的近家 11 栋建筑聚落破坏独居体验。S1 已提交保留小屋与泊位、迁出十栋、集中独立盐风街的米制方案。待负责人确认私人边界、港务保留和固定视域后进入 S2；产品门禁须由负责人确认实际体验。[S1 方案与原始视域](../docs/engine/TE-G23-R01-S1.md)
- **G23-ROAD-JOINS** · 既有工程 P1 保留开放及原始失败。旧版单独修路令停用，待总平面批准后在 S2 与受影响道路一并处理。[原生阻断](../handoff/evidence/te-g23-v3-qa/seam-original.json) · [撤回前复测](../handoff/evidence/te-g23-v3-qa/seam-p1-attempt.json)

### G23-R01 S2 · 开发复核

- **G23-HOME-PRIVATE-SPACE** · 迁出十栋，实际小屋、原泊位和灯塔原地。产品 P1 已施工，等待负责人实际试玩及产品外审，产品门禁 HOLD。[最终原生近家视域](../handoff/evidence/te-g23-r01-s2/home-and-berth.jpg)
- **G23-ROAD-JOINS** · 开发 M4 原生完成一次同进程家镇家及最终版历史卡点定向双向。首趟新增潮讯站广场东缘边坡抵住角色，公共留白西移后复测通过。历史 v3 失败与 R01 首样保留。状态为开发定向通过，待独立 QA。[往返](../handoff/evidence/te-g23-r01-s2/roundtrip.json) · [最终旧点双向](../handoff/evidence/te-g23-r01-s2/berth-development.json) · [首样失败](../handoff/evidence/te-g23-r01-s2/first-tide-court-join.json)
- **ART-TOWN-SKY-ROAD** · 远岸绿色边界在北坊高位俯瞰仍可见。P2 / OBSERVED，沿用环境与岸线集中打磨。ENG-12 开发退出复见 7 Texture RID，历史开放状态保留。[镇区机位](../handoff/evidence/te-g23-r01-s2/saltwind-and-north-court.jpg)

### G23-R01 · 独立 QA

- **G23-ROAD-JOINS** · 历史近家咖啡馆基脚卡点在 R01 原生输入双向通过，对应该原始问题可关闭，保留旧失败。潮讯站独立复现主街路肩卡点，R01 局部提高接驳带后连续进出通过。工程通行门禁仍受另一个北坊接驳点影响。[旧点与私用泊位](../handoff/evidence/te-g23-r01-qa/seam-and-berth.json) · [潮讯站失败](../handoff/evidence/te-g23-r01-qa/first-hall-exit-failure.json) · [修复后实跑](../handoff/evidence/te-g23-r01-qa/second-integrated-route.json)
- **G23-ROAD-JOINS / 北坊杂货铺** · WORLD / P1 / OPEN / 阻断。独立原生进店、打开兑换界面、出门后沿铺前路线回北坊巷道，在 (-26.647, 7.215, -213.834) 停住；前向胶囊查询命中 `north_court/GradedVerge`。单向入店证据有效，旧开发同路点曾出店成功，当前不稳定。保留物理证据，等外审裁决；R01 已用一次有界生产修复。[实机停点](../handoff/evidence/te-g23-r01-qa/grocery-verge-failure.jpg)
- **G23-HOME-PRIVATE-SPACE** · 产品 P1 保留产品门禁 HOLD，等负责人实际签收。候选已实现近家独立小屋、原泊位、灯塔和自然通勤。
- **ART-TOWN-SKY-ROAD** · R01 继续 P2 / OBSERVED。咖啡馆海窗正常落座朝向可见海面、临近带纹理坡地及侧面建筑，旧交互图的大块均匀浅色在最终窗景两次视角核查均未复现。北坊高位绿色远缘仍可见，玩家高度支巷视野下未见与道路缺块相关的异常。材质、LOD 或远岸网格成因仍待环境美术阶段核查。北坊原十五栋规整及街道生活细节在同一批次延期。
- **ENG-12** · 雨夜原样复见 7 Texture RID / 23 ObjectDB 退出告警。历史 FAIL / OPEN 与暂不阻断例外沿用。**RENDER-JITTER-01** · 历史 OPEN / INTERMITTENT 保留，当前代表性输入与窗口未捕捉该现象，负责人实机仍待签收。
- **G23-ROAD-JOINS / 咖啡馆门廊** · WORLD / P1 / OPEN / 阻断复核。分别从室内和北坊以正常输入走向门廊时，自动输入在两侧碰到正在活动的 `cafe_keeper`；胶囊查询方向相反，均命中角色。室内落座、站起和保存恢复通过。按止损规则保留结果，独立门廊双向未通过，店员是否能在人工操作下绕开待复核。[内向外](../handoff/evidence/te-g23-r01-qa/native-cafe.json) · [外向内](../handoff/evidence/te-g23-r01-qa/cafe-door-blocked.json)

### G23-R01 S3 · 局部通行开发复核

- **G23-ROAD-JOINS / 历史近家卡点** · 已关闭，沿用独立 QA 原生双向证据及历史失败记录。[旧点与泊位](../handoff/evidence/te-g23-r01-qa/seam-and-berth.json)
- **G23-ROAD-JOINS / 潮讯站** · 独立 QA 已修复，S3 在相同接驳原生双向通过。[S3 复查](../handoff/evidence/te-g23-r01-s3/first-native-access.json) · [独立 QA 原失败](../handoff/evidence/te-g23-r01-qa/first-hall-exit-failure.json)
- **G23-ROAD-JOINS / 北坊杂货铺** · P1，局部接驳已修，开发定向通过，待预审及独立 QA。原停点双向、偏轴进出、店员对话和兑换界面通过。[S3 原生输入](../handoff/evidence/te-g23-r01-s3/grocery-access.json) · [独立 QA 原失败](../handoff/evidence/te-g23-r01-qa/grocery-verge-failure.jpg)
- **G23-ROAD-JOINS / 咖啡馆门廊** · P1，R01 路线和旧休息位姿兼容已修，开发定向通过，待预审及独立 QA。24 秒活动期间双向通过，保留店员服务与跨进程存档后的正常巡回。[门廊通行](../handoff/evidence/te-g23-r01-s3/first-native-access.json) · [重新读取与巡回](../handoff/evidence/te-g23-r01-s3/cafe-reload-and-patrol.json) · [独立 QA 原失败](../handoff/evidence/te-g23-r01-qa/cafe-door-blocked.json)

### G23-R01 S3 · 最终定向独立 QA 裁决

- **G23-ROAD-JOINS / 北坊杂货铺** · 原 P1 · **CLOSED / VERIFIED（独立 QA 原生实测通过，保留原失败证据）**。源码 `b929db8b619287442f7e6bb0f175aa89d54b4e18`（QA 零生产改动）。从北坊主巷进店、对话、原生 UI 点选兑换（陶杯 0→1、贝壳值 8→6、货仓不变）及出门回主巷通过；原停点 `(-26.64688, 7.215369, -213.8344)` 双向水平误差 0.0032 / 0.0039 m，偏轴 0.29 m 双向通过；361 物理帧全程着地并命中 `grocery_harbor_entry_collision`。[独立 QA 动作](../handoff/evidence/te-g23-r01-s3-qa/grocery-native.json) · [物理帧](../handoff/evidence/te-g23-r01-s3-qa/grocery-physics.json.gz) · [保留原失败](../handoff/evidence/te-g23-r01-qa/grocery-verge-failure.jpg)
- **G23-ROAD-JOINS / 咖啡馆门廊** · 原 P1 · **CLOSED / VERIFIED（独立 QA 原生实测通过，保留原失败证据）**。店员保持原身份、碰撞、对话及 24 秒门廊活动。独立验证柜台时相双向进出/对话/海窗落座起身/离店、新门廊休息点 `[3.18, 0, 3.85]` 停留期间双向进出/对话/F5、跨进程 F9 恢复剩余停留与索引方向、往返门口让行无卡死及完整巡回、雨夜避雨与晴天恢复正常活动、旧 R01 S2 档旧停位兼容恢复及 v3/G22/G21/G18 入口隔离。[柜台](../handoff/evidence/te-g23-r01-s3-qa/cafe-counter.json) · [门廊](../handoff/evidence/te-g23-r01-s3-qa/cafe-porch-dwell.json) · [跨进程与避雨](../handoff/evidence/te-g23-r01-s3-qa/cafe-reload-patrol-weather.json) · [旧档隔离](../handoff/evidence/te-g23-r01-s3-qa/save-isolation.json) · [保留原失败](../handoff/evidence/te-g23-r01-qa/cafe-door-blocked.json)
- **G23-ROAD-JOINS / 潮讯站与北坊局部回归** · **PASS**。潮讯站已修复接驳双向冒烟通过，北坊受影响 9 路点及 20.45 s 短观察（59.80 FPS / P95 19.378 ms）通过。[潮讯站](../handoff/evidence/te-g23-r01-s3-qa/tide-hall-regression.json) · [北坊](../handoff/evidence/te-g23-r01-s3-qa/north-court-regression.json)
- **G23-HOME-PRIVATE-SPACE / ART-TOWN-SKY-ROAD / G23-TIDE-HALL-LIGHT / G23-CANOPY-RAIN / ENG-12 / RENDER-JITTER-01** · 维持既有状态不变；负责人实际产品签收、人工音画、Windows 及原生分辨率仍 `NOT_RUN`。

### TE-G24-COAST-LIFE · 自然海岸生活一期（开发复核 + 独立 QA）

- **G23-HOME-PRIVATE-SPACE** · 负责人已批准 G23-R01 现行家镇空间布局并放行进入 G24；空间纠偏阶段目标已获批准，人工音画与整体最终美术签收继续按原口径保留 `NOT_RUN`。
- **G24-SHADER-ISOLATION / ENG** · 原外审发现 P1 · **CLOSED / VERIFIED（QA 有界修复 `a97fb1de`）**。`coastal_ocean.gdshader` 关闭 G24 时已恢复 `min(0.82, foam)` 与旧版 `foam_col`；开启 G24 后新版色值、上限 `0.82→0.86` 与增量泡沫均严格限制于 `cove_mask` 并平滑过渡，海湾外固定机位差值 `<= 0.0022`。[差异](../handoff/evidence/te-g24-qa/shader-diff-g23-vs-qa.patch) · [A/B 对照](../handoff/screenshots/te-g24-qa/01-shader-isolation-ab.jpg)
- **G24-COAST-LIFE-AV / ART、ECO、AUDIO** · P2 / 工程门禁 `PASS`，主观音画 `NOT_RUN` / 非工程阻断（产品门禁 HOLD 待负责人试玩签收）。独立 QA 完成 COAST-01～05 工程验证，客观记录可延期集中打磨项：(1) 音频：近岸 58 m 内旧版 `OceanSurf3D`（`-7.5/-6.0/-4.2 dB`）与 G24 `CoastNearshoreSwell3D`（`-9.9/-8.4/-6.2 dB`）同走 `AmbienceOutdoor` 叠加播放，功能/低通/水下停音正常，双层混音平衡与听感归 AUDIO 批次并待负责人签收；(2) 美术与生态：沙滩单调、上滩草簇偏疏、礁石组合、海鸥常规姿态自然度与浪花形态细节归 ART/ECO 集中打磨批次，不开启鸟类 AI 重构专项。[功能证据](../handoff/evidence/te-g24-qa/qa-coast-functional.json) · [实机图](../handoff/screenshots/te-g24-qa/02-cove-player-view-gull.jpg)
- **历史待办保留**：`OUT-05`（全局浪花品质）、`G22-HULL-WATER-EDGE`（船舷细边复见无新增退化）、`ART-TOWN-SKY-ROAD`（含远岸绿色边缘及 S3 QA 咖啡馆门廊站姿图可见浅色地形区域，成因未明，正常落座未复现）、`G23-TIDE-HALL-LIGHT`、`G23-CANOPY-RAIN`、`ENG-12`（QA 退出仍复见 7 Texture RID / 23 ObjectDB）、`RENDER-JITTER-01`（`OPEN / INTERMITTENT / NOT_REPRODUCED`，沿用已审例外）及全部未迁移海洋/猫咪/小镇历史项均原样保留。

### TE-G25-SEA-LIFE-PRODUCTION · 海洋生命一期（PF2.0 / L1 开发复核）

- **G25-SEA-LIFE-AV / ART、ECO、AUDIO** · P2 / `DEV_GATE: PASS`，主观音画与独立 QA `NOT_RUN`（PF2.0 `L1` `DEFERRED_TO_MILESTONE`）/ 非工程阻断（产品门禁 HOLD 待负责人试玩签收）。最终生产源码 `cf67c962` 已通过 4 物种原生行为实测与首轮视觉修色（修复泡尖海葵 sRGB→Linear 偏白、章鱼静止腕卷曲、花园鳗沙洞口轮廓及断崖海龟深度上限）。客观记录可延期至后续集中打磨/里程碑验收项：(1) 章鱼腕部当前采用 GPU 轻量参数化波纹与喷射尾流，未移植原 Web 版 24 节逐顶点物理地面吸附与 192 个独立吸盘，观感自然度归 ECO 集中打磨；(2) 水下纯观察物种未新增独立水下生物音效，归 AUDIO 后续评估；(3) 正式 3×30 s QA 性能矩阵与双趟离返内存压测按 PF2.0 L1 留待里程碑集成。[开发接力](../handoff/TE-G25_RESUME.md) · [实机短片](../handoff/evidence/te-g25/sea-life-dynamic.mp4)
- **历史待办与未迁移海洋能力保留**：`G24-COAST-LIFE-AV`、`OUT-05`、`ENG-12`、`RENDER-JITTER-01`、`ART-TOWN-SKY-ROAD`、`G23-TIDE-HALL-LIGHT`、`G23-CANOPY-RAIN` 及剩余历史海洋能力（海豚、鲸鱼、热带鱼群、水肺装备、沉船舱内、原渔获日志等）均原样保留。

### TE-G26-REEF-HABITAT-PRODUCTION · 浅礁生态栖息地一期（PF2.0 / L1 开发复核）

- **G26-REEF-HABITAT-AV / ART、ECO、PERF** · P2 / `DEV_GATE: PASS`（G26 技术 PARTIAL 收口），独立 QA `DEFERRED_TO_MILESTONE`（并入 `SEA-01`），主观音画 `NOT_RUN` / 非工程阻断（产品门禁 HOLD 待负责人试玩签收）。最终生产源码 `85fc7d4c` 通过 5 张真实第一人称实拍核验，已修复脑珊瑚 UV 方向初检问题、蓝吊透明鳍通道、海葵塑料感及潜水员避让。外审与自检客观记录延期至后续 ART/ECO/SEA-01 批次项（如实记录现象，不虚构根因）：(1) 断崖近景中复用 `reef-canyon-ecology.glb` 的脑珊瑚（`massive-color.webp`）表面近看有明显拼贴接缝；(2) 近景海草局部仍略显条状片感；(3) 浅礁部分鱼群观感偏白偏亮；(4) 水下仰视水面时可见远处水面帆船剪影效果待后续光学/构图核对；(5) G25 章鱼从 `returning` 回到 `resting` 的完整循环及多物种正式 3×30 s QA 性能矩阵与双趟内存压测统一留待 `SEA-01` 里程碑 L3 集成验收。[G26 开发接力](../handoff/TE-G26_RESUME.md) · [断崖实拍](../handoff/screenshots/te-g26/04-reef-dropoff-overlook.jpg)
- **历史待办与路线保留**：`G25-SEA-LIFE-AV`、`G24-COAST-LIFE-AV`、`OUT-05`、`ENG-12`、`RENDER-JITTER-01`、`ART-TOWN-SKY-ROAD`、`G23-TIDE-HALL-LIGHT`、`G23-CANOPY-RAIN`、水肺/沉船舱内/海豚/鲸鱼/泥蟹钻沙/原渔获日志、猫真睡、自然海岸、船体、自行车及镇区环境美术均原样保留。

### TE-G27-DIVE-EXPERIENCE-PRODUCTION · 可选潜水体验一期（PF2.0 / L1 开发复核 · 负责人批准技术 PARTIAL 收口）

- **G27-DIVE-EXPERIENCE-AV / ART、AUDIO、UIUX** · P2 / `DEV_GATE: PASS`（G27 技术 PARTIAL 收口），独立 QA `DEFERRED_TO_MILESTONE`（与 G25/G26 并入 `SEA-01`），主观音画与水肺听感 `NOT_RUN` / 非工程阻断（产品门禁 HOLD 待负责人试玩签收）。最终生产源码 `5e2171c9` 已完成真实 `player.camera` 2 轮呼吸同步气泡脉冲、面镜边切换及短观察（按 `dev-verify-summary.json` 实为 `16.79 s / 953 实绘帧 / 56.8 FPS / P95 21.76 ms`，未复算 gzip；切回自由潜停止新气泡、存量自然消散，出水立即清理）。客观登记 AV 品质欠账留待 `SEA-ART` / 后续集中打磨：(1) 完整 3D 实体气瓶/面镜/调节器尚缺（历史源与本地均 `MISSING`），现行仅以可关闭低遮挡第一人称面镜边（按 `Y` 开关）与物理呼气泡表达；(2) 气泡高光偏重；(3) 面镜黑边偏重；(4) 无音轨动态短片 `dive-scuba-bubbles-dynamic.mp4` 不能证明主观听觉同步，真实呼吸音与气泡视觉节拍留待负责人实机试听与 `SEA-01` 验收。[G27 开发接力](../handoff/TE-G27_RESUME.md) · [动态实录](../handoff/evidence/te-g27/dive-scuba-bubbles-dynamic.mp4)
- **历史待办与路线保留**：`G26-REEF-HABITAT-AV`（脑珊瑚图集拼贴接缝、海草条状片感、浅礁鱼体偏白、水下仰视帆船表现待核实）、`G25-SEA-LIFE-AV`（含章鱼完整回栖待验）、`G24-COAST-LIFE-AV`、`OUT-05`、`ENG-12`、`RENDER-JITTER-01`、`ART-TOWN-SKY-ROAD`、`G23-TIDE-HALL-LIGHT`、`G23-CANOPY-RAIN` 及海豚、鲸鱼、泥蟹钻沙、原渔获日志、猫真睡、自行车、居民故事、自然海岸/船体/小镇美术均原样保留。

### TE-G28-WRECK-INTERIOR-PRODUCTION · 沉船内部探索一期（PF2.0 / L1 开发复核）

- **G28-WRECK-INTERIOR-AV / ART、ENV** · P2 / `DEV_GATE: PASS`，独立 QA `DEFERRED_TO_MILESTONE`（与 G25–G27 并入 `SEA-01`），主观音画与空间观感 `NOT_RUN` / 非工程阻断（产品门禁 HOLD 待负责人试玩签收）。最终生产源码 `a2363b72` 已在真实 Point Reyes 船尾破口完成可双向进出的半敞开木构残舱、137 枚橡实藤壶（已实拍复核修复顶梁与藤壶零悬空）及 15.22 s 短观察（`60.0 FPS / P95 18.42 ms`）。客观登记留待 `SEA-ART` 美术集中打磨项：(1) 新增深色湿木残舱与原浅灰漂白摄影测量扫描前船壳在隔舱衔接处的色度与曲面有机过渡仍偏直切，待 `SEA-ART` 统一做扫描-木构风化融合；(2) 橡实藤壶与 `StandardMaterial3D` 舱内道具（陶罐/风灯/盘绳）尚未接入动态焦散投射且藤壶在斜视角下略显灰亮；(3) 完整从家驾船/长程游至沉船与正式 3×30 s QA 性能压测统一留待 `SEA-01` 集成验收。[G28 开发接力](../handoff/TE-G28_RESUME.md) · [外部破口](../handoff/screenshots/te-g28/01-wreck-approach-exterior.jpg) · [残舱内观](../handoff/screenshots/te-g28/03-interior-observation-clue.jpg)
- **历史待办与路线保留**：`G27-DIVE-EXPERIENCE-AV`、`G26-REEF-HABITAT-AV`、`G25-SEA-LIFE-AV`、`G24-COAST-LIFE-AV`、`OUT-05`、`ENG-12`、`RENDER-JITTER-01`、`ART-TOWN-SKY-ROAD`、`G23-TIDE-HALL-LIGHT`、`G23-CANOPY-RAIN` 及海豚、鲸鱼、泥蟹钻沙、原渔获日志、完整 3D 潜水装备、猫真睡、自行车、居民故事与小镇环境美术均原样保留。

### SEA-01 · 海洋体验里程碑 L3 集成验收（G25–G28 组合独立 QA · 技术 PARTIAL 收口）

- **SEA-01-INTEGRATION / ENG、ECO、PERF** · **负责人已批准技术 PARTIAL 收口（公开快照 `18400ae0`，产品/生产门禁保持 `HOLD`）**。零生产改码验证生产源码 `a2363b72`：SEA-01-A 海洋大闭环 PASS（杂货铺兑换为航行档派生位置夹具独立短切片）；SEA-01-C 三段 30 s 正式性能 `3/3 PASS`（浅礁 `58.57 / 20.333 / Max 114.385 ms`、晴航 `59.72 / 19.124`、雨夜 `51.79 / 20.743`），资源离返按冷态 `63` 块与稳态 `255` 块非等价及原 `sea01-lifecycle.json` `pass=false` 记 `PARTIAL`（不宣称稳态无增长或长期无泄漏）；SEA-01-D 代表夹具 `F5/F9` 与 `G28→G24`/`G18` 拒载契约 PASS，实际航行 `F5` 档精确跨进程恢复 `NOT_RUN`（汇总 `PARTIAL`）。
- **SEA-01-PERF-SPIKE / PERF** · P2 / **OPEN（未归因）**。SEA-01 浅礁正式 30 s 性能窗录得 1 次 `max = 114.385 ms` 单帧长帧（均值 `58.57 FPS` / `P95 20.333 ms` 达标），未证实根因，登记留档待后续性能批次排查，不单开专项。[浅礁正式数据](../handoff/evidence/sea-01/perf-reef-dive/formal.json)
- **SEA-01-LIFECYCLE-EQUIV / ENG** · P2 / **PARTIAL / OPEN**。`sea01-lifecycle.json` 原始 `pass=false`（冷态 `63` 块对比返家 `255` 块呈节点 `+289`、静态内存 `+16.92 MiB`、VRAM `+11.3 MiB`，位置夹具触发）；确认 `resourceCount = 2020` 不变、释放 `119` 块与远端挂起，未来资源相关变更或集成时在同机位等价热稳态复核。[资源数据](../handoff/evidence/sea-01/sea01-lifecycle.json)
- **SEA-01-OCTO-RETURN / ECO** · P2 / **PARTIAL（非工程阻断）**。单进程自然观察（零强写状态/时钟、距章鱼 `11.8 m` 持续 14 s）证实 `octopus_east_alcove` 依次经历 `resting → alert → retreating → sheltered → returning`，但在 14 s 窗内尚未落回 `resting`（`returns: 0`）。归 `SEA-ART` / 后续生态节奏打磨，不阻断里程碑技术收口。[大闭环证据](../handoff/evidence/sea-01/sea01-ocean-loop.json)
- **SEA-ART 品质欠账总索引（全部原样保留，本轮未做美术返工）**：`G28-WRECK-INTERIOR-AV`（残舱木构与扫描外壳色度/风化衔接、藤壶/道具动态焦散）、`G27-DIVE-EXPERIENCE-AV`（实体 3D 气瓶/面镜/调节器缺失、气泡高光与面镜黑边偏重、主观水肺听感）、`G26-REEF-HABITAT-AV`（脑珊瑚拼贴、海草片感、鱼体偏白、水下望帆船）、`G25-SEA-LIFE-AV`（章鱼腕物理细节与回栖）、`G24-COAST-LIFE-AV`（近岸海浪/海鸟听感与沙滩细节）、`OUT-05`、`ENG-12`（退出 `7 Texture RID / 23 ObjectDB` 复见无新增）、`RENDER-JITTER-01` 及全部未迁移历史能力（海豚、鲸鱼、泥蟹钻沙、原渔获日志、猫真睡、自行车、居民故事、小镇环境美术）。[SEA-01 交接](../handoff/SEA-01_RESUME.md)

### SEA-ART-A01 · 海岸与浅礁视觉品质样板与有限 L2 定向确认（PF2.0 / L2 `PARTIAL_PASS`）

- **SEA-ART-A01-SAMPLES / ART、ENV** · P1 / **`QA_LEVEL: L2 PARTIAL_PASS`，`PRODUCT_GATE: HOLD`（人工音画与主观审美 `NOT_RUN`）**。保留海水清透、晴天天空提亮、浅水红光吸收、鲱鱼银蓝材质等有效成果；按外审结论如实记录剩余视觉欠账——海岸硬折坡坎、稀疏植被、平面泡沫、海草硬片与礁岩布景感仍明显，脑珊瑚拼贴尚无充分关闭证据，全部对应旧待办（`OUT-05`、`REEF-OPTICS`、`G24-COAST-LIFE-AV`、`G26-REEF-HABITAT-AV`）保持原未关闭状态，交由后续 `A02` 实体几何/资产品质批次与负责人实机签收。[海岸 A/B](../handoff/screenshots/sea-art-a01/ab_01_private_coast_before_after.jpg) · [浅礁 A/B](../handoff/screenshots/sea-art-a01/ab_02_shallow_reef_before_after.jpg) · [A01 L2 交接](../handoff/SEA-ART-A01_RESUME.md)
- **SEA-ART-A01-DEEP-OPTICS-LEAK / ENG、RENDER** · 原 L2 发现 P1 · **CLOSED / VERIFIED（L2 有界局部修复 `355206f4`）**。L2 在 `y=-25.4 m` 沉船位检出 `d1d88ef7` 的 A01 水下环境光与雾密度深度项向 26 m 深水与夜/阴天泄漏（`uwFogDensity` 晴/阴/夜分别抬升至 `0.0533/0.0593/0.0703`，`uwAmbientSource` 变 `COLOR`）。已在 `reef_water.gd`、`coast_surface.gdshader`、`reef_substrate.gdshader` 增补 `1 - smoothstep(11, 22, depth)` 与仅晴天门控，复测 26 m 晴/阴/夜参数 100% 回归旧 G28 契约（`0.0435/0.0575/0.0685`），手电层次恢复。[26m 沉船对照](../handoff/screenshots/sea-art-a01-l2/02_deep_wreck_26m_off_vs_on_fixed.jpg) · [修复后参数](../handoff/evidence/sea-art-a01-l2/l2_on_fixed.json)
- **SEA-ART-A01-ROCK-COLLIDER / WORLD、ART** · 原 P2 · **CLOSED_SCOPED_IN_A02（`4aa8c4ac` / `940cf9af`，按范围关闭）**。A02-1 隐藏 A01 纯视觉岸岩，13/13 具显著体积岸岩已配置简化 `StaticBody3D` 碰撞体；代表岩石 `south_cove_main` 原生撞击（`slideHitA02Rock=true / rayHitA02Rock=true`）及 `coast_walk` → `east_wharf` 泊位主路（`12/12`，`44.76 m`）全通。按该范围关闭，不宣称全部 13 处岩石均已逐个实测零穿透。[A02 L1 证据](../handoff/evidence/sea-art-a02/a02_l1_dev_verify.json.gz)
- **SEA-ART-A01-BERM-MESH / ART** · 原 P2 · **CLOSED_SCOPED_IN_A02（`4aa8c4ac` / `940cf9af`，按代表视角硬折关闭）**。实查确认多边形硬折路基源自 `coastal_town.gd` 粗段路带与单段斜面 `GradedVerge`；A02-1 门控 Catmull-Rom 平滑 + 6 阶五次平滑土坡 + 79/99 射线贴坡海滨植被消除代表视角硬折梯形坡坎与薰衣草蓝底；整体海岸地貌自然度仍待负责人主观签收。[私人海岸 A/B](../handoff/screenshots/sea-art-a02/a02_ab_private_coast.jpg)
- **剩余 SEA-ART 与历史待办保留**：`G28-WRECK-INTERIOR-AV`、`G27-DIVE-EXPERIENCE-AV`、`SEA-01-OCTO-RETURN`、`SEA-01-PERF-SPIKE`、`SEA-01-LIFECYCLE-EQUIV`、`G25-SEA-LIFE-AV`、`ENG-12`（退出 `7 Texture RID` 复见无新增）、`RENDER-JITTER-01`、`ART-TOWN-SKY-ROAD`、`G23-TIDE-HALL-LIGHT`、`G23-CANOPY-RAIN` 及全部未迁移历史能力均原样保留。

### SEA-ART-A02 · 场景实体与有限 L2 道路作用域收口（PF2.0 / L2 `PARTIAL_PASS`）

- **SEA-ART-A02-ROAD-SCOPE / WORLD、ENG** · 原外审范围风险 · **CLOSED / VERIFIED（L2 有界修复 `940cf9af`）**。原 `4aa8c4ac` 对所有 `earth_shoulders` 道路与共享 `track`/`verge_track` 启用 A02 样条及材质权重。`940cf9af` 将 A02 道路几何与独立材质副本严格限定于 `coast_walk`；结构审计证实 14/15 镇区道路与店铺入口及 `NorthHeadlandUpland` 与冻结 A01 100% 逐项一致；复用历史 `access_development.gd`（F9 位置夹具 + 原生键鼠）验证北坊杂货铺原卡点 `(-26.64688, -213.8344)` 双向/偏轴、咖啡馆门廊与潮讯站接驳 22/22 步全通。[作用域审计](../handoff/evidence/sea-art-a02-l2/l2_road_scope_diff.json) · [入口实测](../handoff/evidence/sea-art-a02-l2/l2_s3_town_entrances.json)
- **SEA-ART-A02-ENTITIES / ART、ENV、ECO** · P1 / **`QA_LEVEL: L2 PARTIAL_PASS`，负责人已批准技术 PARTIAL 收口（公开快照 `4a997cac`），`PRODUCT_GATE: HOLD`（人工音画与主观审美 `NOT_RUN`）**。接受坡坎改善、海滨植被、海草/海带形态与珊瑚替换成果；按外审客观保留细化打磨项：(1) 新脑珊瑚避免旧 UV 拼贴但表面仍见明显程序化沟纹；(2) 海草根部、密度与软质感仍待继续打磨；(3) 雨夜单图保留暖光，不宣称 100% 零影响；水下仰视帆船穿帮已转 A03 实装物理全反射修正。[A02 L2 交接](../handoff/SEA-ART-A02_RESUME.md)

### SEA-ART-A03 · 海洋动态品质、空间海岸音频与沉船/船只视觉生产（技术 PARTIAL 收口 + G29 前置补正）

- **OUT-05（私湾动态浪花、礁石撞击与跨海域水下 TIR） / ART、RENDER** · 原 P1 OPEN · **`PARTIAL_CLOSURE_APPROVED / READY_FOR_OWNER_REVIEW（主观审美仍 NOT_RUN）`**。G29 前置检查点已将 `coastal_ocean.gdshader` 晴日泡沫色（`0.95→0.96`）、`foam_cap`（`0.88→0.90`）及上限（`0.92→0.94`）严格按 `a03_surf_weight` 门控确保 OFF 零漂移；近岸蜂窝浪花/礁岩白沫受 `g24_cove_bounds` 局部控制，水下 TIR 不透明度属候选内跨海域光学改动（07 号代表视角有效，其余水面/潜水视角留整体品质验收）。[晴天浪花 A/B](../handoff/screenshots/sea-art-a03/ab_01_cove_surf_day.jpg) · [岸岩白沫 A/B](../handoff/screenshots/sea-art-a03/ab_02_cove_rocks_surf_closeup.jpg) · [水下全反射 A/B](../handoff/screenshots/sea-art-a03/ab_07_scuba_bubbles_mask.jpg) · [15 s 真音轨短片](../handoff/evidence/sea-art-a03/a03_coast_surf_day_to_rain_night_audio.mp4)
- **G24-COAST-LIFE-AV（海岸空间混音与海鸟动态） / AUDIO、ART** · 原 P2 · **`PARTIAL_CLOSURE_APPROVED / READY_FOR_OWNER_REVIEW（主观听感仍 NOT_RUN）`**。基础混音在候选内跨区域生效，近湾 `OceanSurf3D` 退让局部生效；已消除双层海浪糊叠并拉开晴/雨夜/室内外/水下层次，附真实 `AudioEffectRecord` 录音 MP4 供试听。[A03 交接](../handoff/SEA-ART-A03_RESUME.md)
- **G28-WRECK-INTERIOR-AV（沉船曲面残舱与深水光学藤壶） / ART、ENV** · 原 P2 · **`PARTIAL_CLOSURE_APPROVED / READY_FOR_OWNER_REVIEW（主观审美仍 NOT_RUN）`**。通过 Blender 5.3.0 CC0 `wreck_assets_a03_cc0.glb` 替换 12 根曲面橡木肋骨、11 块锯齿断板、3 根弧拱顶梁、2 处舱底泥沙坡与精雕舵轮（保留原船壳/碰撞体/`>=2.50 m` 净空），全部 `WreckAcornBarnacles` 与 48 处道具纳入 `reef_optics` 26 m 深水光学；右舷敞口 `A03SiltDriftStbd` 沙堆阳光高光略亮留档待后续微调。[沉船残舱 A/B](../handoff/screenshots/sea-art-a03/ab_05_wreck_aft_hold.jpg) · [13 s 真音轨短片](../handoff/evidence/sea-art-a03/a03_wreck_and_boat_dynamic_audio.mp4)
- **G22-HULL-WATER-EDGE（小艇水线与船首饰条） / ART** · 原 P2 · **`PARTIAL_CLOSURE_APPROVED / READY_FOR_OWNER_REVIEW（仅泊位挂载/dry_hull/容量合约验证，主观审美仍 NOT_RUN）`**。小艇接入双面 `boat_hull_a03.gdshader` 湿润水线带/藻痕/木板法线、`DinghyBowStemTrim` 闭合船首细缝与 `coastal_ocean.gdshader` 局部接触波沫，零改 `dry_hull` 挖空、物理碰撞、舵控与 32 件货仓。[小艇水线 A/B](../handoff/screenshots/sea-art-a03/ab_06_boat_waterline_berth.jpg)
- **G27-DIVE-EXPERIENCE-AV（水肺面镜与气泡轻润色） / ART、AUDIO** · 原 P2 · **`PARTIAL / READY_FOR_OWNER_REVIEW`**。已收窄面镜边（>95% 中心视野）并柔化气泡顶弧强白高光；完整 3D 实体气瓶/面镜/调节器仍诚实保持 `MISSING`，水肺主观听感保持 `NOT_RUN`。
- **PF2.0-HARNESS-STOPLOSS（A03 过程教训留档） / ENG** · 过程纪律记录：A03 开发自测中曾多次修正并重启测试驱动，违反 PF2.0 连续两次失败止损规则；G29 起严格遵守同一测试方法连续两次失败即止损且不得改名脚本或重启重置计数，严格区分直接物理驱动、位置夹具、原生输入与人工试玩。
- **历史待办与长期路线完整保留**：A02 脑珊瑚程序沟纹与海草软质感细化、`SEA-01-OCTO-RETURN`、`SEA-01-PERF-SPIKE`、`SEA-01-LIFECYCLE-EQUIV`、`G25-SEA-LIFE-AV`、`ENG-12`（退出 `7 Texture RID` 复见无新增）、`RENDER-JITTER-01`、`ART-TOWN-SKY-ROAD`、`G23-TIDE-HALL-LIGHT`、`G23-CANOPY-RAIN` 及海豚、鲸鱼、泥蟹钻沙、原渔获日志、完整 3D 潜水装备、猫真睡、自行车、居民故事、小镇环境美术、跨平台与商业发行全部原样保留。

### TE-G29-BICYCLE-TRANSIT · 自行车与家镇自然通勤一期与有限 L2 定向收口（PF2.0 / L2 `PARTIAL_PASS`）

- **G29-L2-UNSAFE-RIDING-SAVE / ENG、SAVE** · 原 L2 实证 P1 · **CLOSED / VERIFIED（有界修复 `0c9dd537`）**。原 `3d269acb` 骑行存档未校验 `find_safe_dismount_pos().ok`，阻塞下车时原生 `F5` 与直接 API 均覆写主档与 `.bak`。`0c9dd537` 在 `main.gd` 增补前置拒绝（`BIKE_UNSAFE_DISMOUNT_SPOT`），L2 复测证主档与 `.bak` SHA-256 逐字节不变、脱困后可安全下车，且跨进程 `F9` 恢复正常骑行档站立分离 `0.98 m`。[L2 报告](../handoff/g29_l2_evidence/l2_all_report.json)
- **G29-L2-BIKE-WALL-CLIP-AND-WATER / ENG、PHYSICS** · 原 L2 实证 P1 · **CLOSED / VERIFIED（有界修复 `0c9dd537`）**。原单胶囊（`r=0.30, h=1.24`）在东墙测试中中心净距仅 `0.39 m` 致前藤篮穿窗；`0c9dd537` 在 `coastal_bicycle.gd` 扩容为全骑手高 `1.62 m` + 前篮/后架三胶囊碰撞体并加入水线高程方向脱困，复测东墙净距增至 `0.772 m`（零穿窗并倒退 `1.72 m`）、干沙滩驶抵潮线真实触发阻挡并脱离 `4.50 m`、岸岩实心阻挡并脱离、修复后 16.44 s 原生骑行短观察 `59.75 FPS / P95 20.477 ms`。[修前穿窗](../handoff/g29_l2_evidence/before_3d269acb_wall_clip.jpg) · [修后零穿墙](../handoff/g29_l2_evidence/l2_04_wall_collision.jpg) · [潮线实停](../handoff/g29_l2_evidence/l2_03_waterline_blocked.jpg)
- **PLAY-TRANSPORT（G29 海岸自行车自然通勤一期） / TRANSIT、UIUX、ART、AUDIO** · 原 P2 OPEN · **`QA_LEVEL: L2 PARTIAL_PASS`（建议技术 `READY_TO_ADVANCE`，产品/生产门禁 `HOLD`，人工实机骑行手感与音画签收仍 `NOT_RUN`）**。返家末段 `26.60 m` 0 撞墙停院侧并步行进屋 PASS；补正原 `commute_report.json` 实为 13 布尔项（`12 true / 1 false`）及存读档/回退口径（关闭 G29 再保存将丢弃 `coastalBicycle`）。诚实留档非阻断未测项：(1) 负责人人工实机试玩骑行阻尼、坡道响应、铃声与停车观感（`NOT_RUN`）；(2) 户外动态居民迎面碰撞在 `0c9dd537` 上因白昼三居民均在室内记 `npcTested=false`；(3) 雨夜骑行、Windows 与原生 100% 分辨率（`NOT_RUN`）。[G29 L2 交接](../handoff/TE-G29_RESUME.md)
- **G30-PRE-COTTAGE-OLIVE-INTRUSION / WORLD、ENV** · 原 G29 返屋图发现 P1 候选 · **CLOSED / VERIFIED（独立前置检查点修复 `world_loader.gd`）**。核查 `l2_02_walked_into_cottage.jpg` 与 `l2_04_wall_collision.jpg` 确认根因为 `_retain_cottage_site_planting()` 保留 `coastal_town_01.json` 旧 `cafe_wharf`（`yaw = +PI/2`）的两条 `siteRelocations` 橄榄树，变换后分别落于客厅中央 `(-2.40, 2.36, -3.85)`（直穿地毯/茶几/沙发）与东窗外 `(+1.15, 2.48, -5.30)`（5.26 m 树冠穿入窗玻璃 `1.48 m`）。已在 `world_loader.gd:_retain_cottage_site_planting()` 增补小屋室内区 + 2.75 m 树冠净空过滤，保留全部原生 A8 海岸橄榄、岬角树林与窗景，实机复拍确认客厅零树冠侵入（`INTRUDING_OLIVE_COUNT = 0`）。[修复后同机位实拍](../handoff/g30_dev_evidence/pre_01_cottage_living_tree_fixed.jpg)
- **G29-L2-PROCESS-NOTE / ENG** · 过程纪律补记：G29 最终技术 PARTIAL 收口已获批准；补记 L2 末轮曾在两次 post-fix 失败后再次整套运行（其中一次为语法未启动、一次为水线脱离断言修整），保留结果不追加 QA，G30 严格遵守同一测试方法连续两次失败即止损（语法/参数/断言修改均不重置计数）。

### TE-G30-CAT-COMPANION · 猫咪与私人陪伴一期（PF2.0 / L1 开发交接，真实睡眠诚实 `BLOCKED`）

- **TE-G04-CAT / G14-TRUE-SLEEP（猫咪真实躺下、闭眼睡眠与自然起身） / ART、ANIM、ASSET** · 原 P1 `BLOCKED` · **`DEV_VERIFIED_TRIAL_LOCAL / PRODUCT_GATE: HOLD`（锁定源码 `0c4d2f00`，`LICENSE_STATUS=AUTHORIZED_TRIAL`）**。在原作者本地开发试用许可下，选择性导入 `Cat_Simple` 50 骨棕灰狸花（含独立 `eyelid.L/R`、43 条 `_IP` 动作），实机验证行走/原地转身/坐卧/闭眼睡眠（`-52.1°/-56.4°`）/三态抚摸/自主梳理/真实睡眠跨进程 `F5/F9` 与 G29 OFF 安全降级 `sit` 及雨夜短性能（`51.36 FPS / P95 21.001 ms`）4/4 全通；负责人人工主观观感签收仍 `NOT_RUN`。[Track B 集成台账](../docs/engine/TE-G30-ASSET-INTEGRATION.md)
- **G30-GTM-COMMERCIAL-CAT-LICENSE（不可跳过 GTM 商业发行许可门禁） / LEGAL、ASSET、RELEASE** · **P0 RELEASE_BLOCKER（GTM 前不可跳过）**。当前 `Cat_Simple` 仅持 `AUTHORIZED_TRIAL` 本地开发试用许可，严禁公开分发模型/贴图/动画或含试用资产的可运行包；**在 GTM 前必须购买官方正式商业许可、从官方渠道重新下载原始资产、核对版本与动画兼容性、通过 `tools/blender/build_g30_cat_simple_glb.py` 重新导入并完成必要回归验证**。
- **CAT-GAIT-01（猫咪步态滑步、起停与混合相位） / ANIM、AI** · 原 P2 OPEN · **`OWNER_PLAYTEST_ACCEPTED_FROZEN`（锁定源码 `5fbcb220`，2026-12-10 负责人实机确认移动显著改善、冻结当前猫咪成果不再重打磨；保留原 `p95=0.480` 测量记录，不等于全量交互/音频/性能正式 PASS）**。继 `820bff12` 后进一步实测 `Walk_F_RM = 0.5893 m/s` 与 `Walk_F_IP` 纯支撑相脚速（`0.585–0.594 m/s`），切换 `ANIMATION_CALLBACK_MODE_PROCESS_MANUAL` 在 `move_and_slide()` 后按当帧真实位移同帧锁步推进、移除 `min_walk_rate=0.22` 低速钳制并加 `0.05 s` 起步混合窗。实测真支撑相 `n=510` 中位数 **`0.004 m/s`（`0.2 cm/步`）**、均值 **`0.055 m/s`（`2.4 cm/步`）**、稳态均值 `0.038 m/s`、起停中位数 `0.080 m/s`；同口径 32 mm 阈值三项齐降（`p50 0.061→0.006`、`mean 0.183→0.140`、`p95 0.851→0.663 m/s`）。[实测 JSON](../handoff/g30_dev_evidence/g30_motion_light_closure.json)
- **CAT-TURN-01（连续转向生命周期、弧线行走与零锚点瞬旋） / ANIM、AI** · P2 · **`OWNER_PLAYTEST_ACCEPTED_FROZEN`（锁定源码 `5fbcb220`，5/5 PASS，负责人实机确认转向明显改善并冻结）**。增补 `Walk_L_IP`/`Walk_R_IP` 弧线行走（51 动作）用于 `0.24–1.05 rad` 缓转；大角度先刹停再锁定 90°/180° 剪辑（`turnMidClipSwitches=0`）并按 RM 归一化角位移曲线驱动；消除猫碗/猫抓板/猫窝 3 处直接 `rotation.y` 瞬旋（`anchorYawSnaps=0`）。
- **CAT-AVOID-01（主动前向避障与拒绝贴墙横滑） / AI、PHYSICS** · P2 · **`OWNER_PLAYTEST_ACCEPTED_FROZEN`（锁定源码 `5fbcb220`，3/3 PASS，负责人实机确认避障明显改善并冻结）**。全方向墙体/家具前向探测（离地 6 cm 仅判 `|ny|<0.55` 墙面）、玩家 `<0.48 m` 停步绕行及 `move_and_slide()` 撞墙横滑拒绝；遇阻自动试探 `±49°/±77°/±112°` 绕行或重规划/安全坐下，零穿透/零传送/零关碰撞。
- **CAT-LIGHT-01（暗处异常发亮修复） / ART、MATERIAL** · P1 · **`OWNER_PLAYTEST_ACCEPTED_FROZEN`（锁定源码 `5fbcb220`，PASS，负责人实机确认暗处表现明显改善并冻结）**。根除两项根因：修复 GLB 误将不透明 RGB 狸花贴图连入 `Alpha` 导致的 `alphaMode: BLEND`（绕过不透明 SDFGI/SSAO 遮蔽），并移除 `_sanitize_cat_materials()` 的 `rim_enabled=true`、`albedo>1` 与默认高光（改严格 `TRANSPARENCY_DISABLED`、`rim=0`、`albedo=(1,1,1)`、`metallic_specular=0.18`，保留 ORM 眼部自然高光）；确认小屋无异常附加灯。三态同机位实测（`g30_light_ab.json` PASS）：晴天 `0.121`、雨夜开炉 `0.163`、雨夜闭炉无直光 **`0.002`（`p95 0.004`）与暗室地面 `0.003` 一致**。[三态光照 JSON](../handoff/g30_dev_evidence/g30_light_ab.json)
- **CAT-SLEEP-RESTORE-01（伏卧睡眠读档后恢复为侧卧） / SAVE、ANIM** · **P2 OPEN（延期不重构存档）**。因既有存档契约仅存 `state="sleep"` + `sideLying=true` 且不新增字段，伏卧（`belly`）状态存盘跨进程 `F9` 后按默认 `_lie_style="side"` 恢复为闭眼侧卧（`-56.4°`），不阻塞核心体验，留待未来如有存档版本升级再择机记录 `lieStyle`。
- **CAT-AUDIO-01（轻柔猫叫与室内克制呼噜） / AUDIO** · 原 P2 OPEN · **`DEV_GATE: PASS / READY_FOR_REVIEW（L1 待外审；主观听感 NOT_RUN）`**。引入 Wikimedia Commons **Public Domain** 高频清脆猫叫 `cat_mew_soft_g30_pd.wav`（`1627 Hz` 峰、`2191 Hz` 质心、`SNR 33.6 dB`，较旧 `765 Hz` 暹罗叫声轻盈清亮），以晴天 `-6.8 dB` / 雨夜 `-4.5 dB`（`24 s` 冷却）与 `-5.5 dB` 呼噜接入，附真实 `AudioEffectRecord` 录音短片（`-30.5 dB / -13.0 dB`）供负责人人工试听签收。
- **全部历史待办与长期路线原样保留**：`PLAY-TRANSPORT`（G29 人工骑行舒适度/音画/雨夜/户外动态 NPC）、`OUT-05`、`G24-COAST-LIFE-AV`、`G28-WRECK-INTERIOR-AV`、`G22-HULL-WATER-EDGE`、`G27-DIVE-EXPERIENCE-AV`（3D 实体水肺装备仍 `MISSING`）、A02 脑珊瑚程序沟纹与海草软质感、`SEA-01-OCTO-RETURN`、`SEA-01-PERF-SPIKE`、`SEA-01-LIFECYCLE-EQUIV`、`ENG-12`（退出 `7 Texture RID` 复见无新增）、`RENDER-JITTER-01`、`ART-TOWN-SKY-ROAD`、`G23-TIDE-HALL-LIGHT`、`G23-CANOPY-RAIN` 及海豚、鲸鱼、泥蟹钻沙、原渔获日志、居民故事与小镇生活美术、跨平台（Windows/原生分辨率）与商业发行均原样保留。

### TE-OCEAN-ENERGY-01 · S1 海洋参考审计、持续能效诊断与 2026-12-10 负责人试玩补充（PF2.0 / L1，零生产修改）

- **`OUT-05` & `REEF-OPTICS`（复用已有 ID，补记现行海洋整体观感 P1 `4/10` 与 2026-12-10 试玩反馈；不因 A03 历史 PARTIAL 收口而关闭） / ART、RENDER** · **P1 OPEN（归口 TE-OCEAN-ENERGY-01 S2-B 统一海洋专项，不另建重复 ID）**。2026-12-10 负责人实机主观评分：现行生产版海洋整体 **`4/10`**，冻结历史参考 `bluetime@72c124f` 为 **`6.5–7/10`**（水体感、立体波光与焦散层次较好，白沫仍假），`GodotOceanWaves@a171446f` Demo 立体海面更有吸引力；Water Wizard（\$5.99）与 Tidewater（\$2.99）均不采购（后者 `NOT_RUN`）。**负责人实际试玩反馈归入本项**：(1) 远海近乎无可见白浪；(2) 岸边白沫马赛克贴图感；(3) 礁石飞溅像加湿器雾团；(4) 海面膜感；(5) 水下仰视点阵/方格感（S2-B 须分项对照原生分辨率与 FSR2、法线层、纹理频率/LOD、网格与时序，不凭截图认定根因）；(6) 水下有陆地模型感（先统一水下色调/距离衰减/光照/阴影再评估生物亮度）。S2-B 须覆盖验收机位 `SEA-V01..V09`（晴/雨夜及短视频/现场试玩），S2 按 **L3** 验收并力争达负责人主观 `8/10` 目标。[S1 决策交接](../handoff/TE-OCEAN-ENERGY-01_RESUME.md) · [S2 试玩补充](../docs/engine/TE-OCEAN-ENERGY-01-S2-SUPPLEMENT.md)
- **`OCEAN-ENERGY-UW-IDLE`（新建能效子项，查重后挂靠 `G07-PERF-NIGHT` / `ENG-13` 能效家族） / PERF、ENERGY** · **P1 `PARTIAL / OPEN`（S2-A 有界优化完成并完成真全栈证据补正，锁定源码 `ef70b8f9` 零改码）**。S2-A 独立水下 5 组 A/B/A 证实白昼水下仅有 1 盏投影灯（`WorldSun`），首要几何浪费是不可见陆上/远镇网格与 4 级太阳 CSM。**定向补正说明**：首轮 `c9c35a7e` POST 因启动命令漏传串联开关 `--g20-coast..--g29` 且误写 `--fsr2 0.77` 实启 G18 原生（`nodeCount=2,051`），已废止并替换。**真全栈（`nodeCount=3,879`、`upsampling=0.77`、完整 G12+G20–G30）控同 `max_fps=60` 20 s 对照**：68/68 水下生态 MultiMesh（`827` 实例）与 `CoastalBoat` 100% 保留零误剔除，仅隐藏 13 个不可见陆镇 MultiMesh，纯调度净降 Draw Calls **`486→383`（`-21.2%`）**、三角面 **`1.43M→1.10M`（`-23.0%`）**、可见网格 `1,748→709`（`-59.4%`）。**真全栈 E02 10 分钟复测**：DC `360–407`、三角面 `1.09M–1.12M`、VRAM `2,305.3 MiB`（M02–M10 恒定）、`>=1s` 长帧 `1→0`（`max 116.5 ms` vs PRE `1,015.4 ms`）、早段 `59.20 FPS`、全程 `>=48.76 FPS`（末 2 分 `51.62 FPS`）；**诚实保留 `OPEN`**：在 `AC_CHARGING`（叠加 `+2.8–3.7 W` 电池充电热）下 M02 升 `fair` 且 M05/M09/M10 P95 分别为 **`23.36 / 23.48 / 24.66 ms`**（超 `23.012 ms`）；末段 `systemLoadApiW` `22.45 W` 对比 PRE `AC_FULL` `25.84 W` 存在供电模式差异，**仅作观察值（`NOT_COMPARABLE`），不宣称严格同条件节能比例**；因 `GPU_TIME = NOT_AVAILABLE`，**剩余持续热负载根因尚未充分证实**。[ON/OFF 对照](../handoff/evidence/te-ocean-energy-01/s2a/s2a_audit_ab_on_cap60.json) · [E02 PRE](../handoff/evidence/te-ocean-energy-01/s2a/e02_underwater_10m_pre.json) · [E02 POST 真全栈](../handoff/evidence/te-ocean-energy-01/s2a/e02_underwater_10m_post.json)
- **`G07-PERF-NIGHT` / `ENG-13` / `G21-RAIN-HEADROOM`（复用已有 ID，补记 S2-A 真全栈复测与诚实边界） / PERF、ENERGY** · **P1 `PARTIAL / OPEN`（锁定源码 `ef70b8f9` 零改码；继承参考 `ENG-01/05/09/12/13`、`SEA-01-LIFECYCLE-EQUIV`、`SEA-01-PERF-SPIKE`）**。**真全栈（`nodeCount=3,879`、FSR2 0.77）控同 `max_fps=60` 20 s ON/OFF 对照**：投影灯 **`11→5`**（100% 保留小屋灯与壁炉/家具/猫阴影）、FPS **`55.94→59.84`（`+3.90 FPS`）**、P95 **`19.21→17.82 ms`（`-1.39 ms`）**、Draw Calls **`1,407→1,087`（`-22.7%`）**、三角面 **`3.11M→2.15M`（`-30.8%`）**（对比 OFF raw `50.70 FPS / P95 22.26 ms`）。**真全栈 E01 10 分钟复测（`nodeCount=3,583` 与 S1 PRE 逐节点一致）**：DC `1,407→1,089`（`-22.6%`）、三角面 `3.11M→2.26M`（`-27.2%`）、VRAM `2,321.6 MiB`（M02–M10 零增长）、`>=1s` 尖峰 **`3→0`**（`max 114.3 ms` vs PRE `1,039.6 ms`）、M01 `59.68 FPS / P95 17.67 ms`、M01–M09 均 `51.14–59.68 FPS` 且 `P95 <= 22.68 ms`，**如实保留 M10 `49.72 FPS / P95 = 24.13 ms`**（同时留档上轮作废 G18 样本曾记录 M07 `23.025 ms`）；本次运行全程 `AC_CHARGING`（含 `+2.6–5.7 W` 电池充电热），功耗与热起步相对 S1 `AC_FULL` 标 **`NOT_COMPARABLE`**，无风扇 M4 Air 持续 60 FPS 雨夜仍入 `fair` 且剩余热负载根因未完全证实。[E01 真全栈 POST](../handoff/evidence/te-ocean-energy-01/s2a/e01_rain_night_10m_post.json) · [S2-A 补正交接](../handoff/TE-OCEAN-ENERGY-01_RESUME.md)
- **猫与生态残余体验登记（2026-12-10 负责人试玩补充，全部沿用已有编号，不重开 G30、不扩大 S2 海洋范围）**：
  - **`CAT-GAIT-01`** · **残余 P2 OPEN（原整体改善已获人工认可并冻结，不重开 G30）**：保留残余轻微滑步，归口 `CORE-01` 或后续猫咪集中打磨。
  - **`CAT-TURN-01`** · **残余 P2 OPEN（原整体改善已获人工认可并冻结，不重开 G30）**：补记转身与动作切换过猛、过快；后续核查混合窗、起停与动作相位，**禁止靠全局减速掩盖脚掌漂移**。
  - **`G25-SEA-LIFE-AV`** · **补记海龟跷跷板 P2（归口 `G34 / LIFE-ART`）**：检查海龟实际轨迹导数、海床跟随与划水 bob 耦合及姿态平滑，保留原鳍变形。
  - **`G26-REEF-HABITAT-AV`** · **补记海草似陆地草 P2（归口 `G34 / LIFE-ART`）**：待 S2 新海洋光学稳定后，恢复历史海洋植物形态/细窄叶片/巨藻浮囊/背光与水流。
- **既有阻断/开放项完整不变**：`G30-GTM-COMMERCIAL-CAT-LICENSE`（P0 商业许可发行阻断，不阻断本地开发）、`CAT-SLEEP-RESTORE-01`（P2）、`CAT-AUDIO-01`、`RENDER-JITTER-01`（P0 `OPEN / INTERMITTENT`，复现按 F8）、`ENG-01/05/09/12/13`、`SEA-01-LIFECYCLE-EQUIV`、`SEA-01-PERF-SPIKE`、全部未迁移海洋物种（海豚/鲸鱼优先，铜带蝶鱼 CC BY 4.0 与皱纹盘鲍已本地实查确认缺位归 G34）、陆地小镇生活/剧情/居所/双人及 RC2 dirty 历史树外置备份继续按原编号与状态保留。

### TE-OCEAN-ENERGY-01 · S2-B 新一代统一海洋生产开发交接（PF2.0 / 风险定级 L3，等待外审与独立 L3 QA）

- **`OUT-05` & `REEF-OPTICS`（S2-B 方案 A 统一海洋接入，锁定源码 `02e0da4b`） / ART、RENDER** · 原 P1 OPEN · **`DEV_GATE: PASS / READY_FOR_REVIEW_AND_L3_QA（负责人主观 8/10 试玩签收与独立 L3 QA 保持 NOT_RUN，PRODUCT_GATE: HOLD）`**。已恢复 `bluetime@72c124f` 屏幕真深度折射、Beer-Lambert 光谱吸收、水下浅层水柱定向散射（12–22 m 门控保护 26 m 深水沉船）、抗混叠水下 Snell 窗+TIR（消除仰视方格点阵）与波面连续水线；接入许可合规 MIT `GodotOceanWaves@a171446f` `128×128 / 2 级联 / 30 Hz` GPU FFT（纯 GPU 零读回、零新增 RID 泄漏、`depth_draw_always` 消除波峰自遮挡）并建立单一权威 `OceanWaveContract`（CPU/GPU 基波与时钟误差 `0.000 m / 0.000 s`）；实装 FFT Jacobian 远海白浪、海床斜坡驱动镂空蕾丝岸线碎浪与非对称岩体撞击白沫，并以单 MultiMesh 126 实例波峰触发弹道水滴/水幕（`rock_splash_s2b.gdshader`）替换原加湿器雾团。全栈 1080p Medium FSR2 0.77 实测 E01 10 min `58.92→51.42 FPS / P95 17.56–21.65 ms`、E02 10 min `59.70→57.26 FPS / P95 17.92–19.85 ms`、E03 45 s `57.20 FPS / P95 18.59 ms`、E04 30 s 真实输入路线 `59.57 FPS / P95 20.59 ms`；`--no-ocean-s2b` 一键回退清洁。保留后续外审与独立 L3 QA 核验项：(1) 负责人实机主观观感与 8/10 目标评分（`NOT_RUN`）；(2) V07 远距弹道水滴可视显著度可在听取试玩意见后微调；(3) 持续热压与功耗仍按诚实口径保留追踪（`E02` 末段整机 `19.63 W / AC_FULL`，因脚本未传 `--telem-out` 漏采 E01 宿主 JSON 及 `host_telemetry.py` 检测 `/tmp/check_thermal_state` 致 E02 逐样 `thermalState=NOT_AVAILABLE`，但 `pmsetThermWarn=false` 且 20 min 连续结束后直采 `/tmp/check_thermal=nominal`；`OCEAN-ENERGY-UW-IDLE` 与 `G07-PERF-NIGHT` 维持 `PARTIAL / OPEN` 待独立 L3 QA 复验）。[S2-B 交接与 SEA-V01..V09](../handoff/TE-OCEAN-ENERGY-01_RESUME.md#11-te-ocean-energy-01--s2-b新一代统一海洋生产开发交接锁定源码-02e0da4b)

### TE-OCEAN-ENERGY-01 · S2-B-R01 负责人 2026-12-11 试玩反馈全量合并（OP-01..OP-25）、PERF-THERMAL-01 立项与有界核心补正（锁定源码 `18f06735`）

> 归档来源：[Tidehaven-OWNER-PLAYTEST-2026-12-11.md](../docs/engine/Tidehaven-OWNER-PLAYTEST-2026-12-11.md)（负责人 13 张实机图及文字反馈，原图含试用猫仅留私有证据目录、绝不推公开仓）。全部 25 项逐一归入本唯一质量台账并匹配既有条目，保留历史原始状态与证据；仅在 `18f06735` 完成第 3 节授权的最小核心补正，其余项按阶段留档、未扩 scope。

#### 1. 本轮 `S2-B-R01` 已执行有界核查与补正条目

- **`OUT-05` & `REEF-OPTICS`（含 `OP-11` 海底仰视水面油膜感，锁定源码 `18f06735`） / ART、RENDER** · 原核心视觉 P1 · **`DEV_FIXED_BOUNDED / READY_FOR_REVIEW_AND_L3_QA（负责人主观试玩签收与独立 L3 QA 仍 NOT_RUN，PRODUCT_GATE: HOLD）`**。R01 动态对照（[S2-B 修前 4s](../handoff/evidence/te-ocean-energy-01/s2b/r01_pre_s2b_V05_upward.mp4) vs [S2-A 4s](../handoff/evidence/te-ocean-energy-01/s2b/r01_s2a_V05_upward.mp4) vs Native 1080p）证实油膜纹路 **100% 源自着色器而非 FSR2**（`pre_s2b_fsr2` 与 `pre_s2b_native` 逐纹一致）：原 `coastal_ocean.gdshader:597-600` 忽略实时 `fft_slope`，改以 `uw_lod=log2(fwidth*10)` 叠加 `p*0.058` 17 m 域扭曲慢速（`0.27 m/s`）`ripples` 造成油膜带。`18f06735` 改为直接驱动已绑定 30 Hz `s2b_fft_normals`（无新增 FFT 级联）+ `v_slope` + 去扭曲快移细波，结合物理水→气 Snell 折射（`cos_c=0.661`）、晴天透射云天/太阳闪烁与动态深蓝 TIR 波谷对比（雨夜保持自然深暗，无点阵方格）。修后 [FSR2 V05 晴](../handoff/screenshots/te-ocean-energy-01/s2b/post_s2b_fsr2_op11_V05_upward.jpg) · [Native V05 晴](../handoff/screenshots/te-ocean-energy-01/s2b/post_s2b_native_op11_V05_upward.jpg) · [V05 雨夜](../handoff/screenshots/te-ocean-energy-01/s2b/post_s2b_fsr2_op11_V05_upward_night.jpg) · [修后 4s 动态](../handoff/evidence/te-ocean-energy-01/s2b/r01_post_s2b_V05_upward.mp4)；受影响短性能 E02 `60.06 FPS / P95 17.186 ms`、E03 `55.58 / 19.139 ms`、E01 `59.96 / 17.421 ms`（零 `>50ms` 帧）。最终观感待负责人复验，剩余海洋视觉细化归 `LIFE-ART`。
- **`S2-B-R01-WIRING-AND-SYNC`（B4 原始 JSON 疑点、波面口径与回退范围核实，锁定源码 `18f06735`） / ENG、WORLD** · **CLOSED_DEV_SELF_TEST（待独立 L3 QA 复验）**。(1) 修复 `reef_water.gd` 误用 `get_parent().get("ocean_s2b")`（实为 `cottage_a87_phase1`）导致水面俯视浅礁生态不可见的真实缺陷：新增 `reef_water.ocean_s2b_ctrl` 由 `world_loader.gd` 显式接线，复测 `reefEcologyVisibleAtSurface: false → true` 且实波水线恢复生效；(2) 核实 B4 `deepIndoorFftPaused=false` 为测试机位 `y=2.68` 致脚部低于室内地板（`1.08 < 2.2`）的夹具缺陷，真实室内眼高 `(-9.4, 4.32, -2.5)` 实测 `realIndoorsTrue=true`、`realDeepIndoorFftPaused=true`；(3) 补正波面同步口径：5 测点 `0.000 m / 0.000 s` 为 **CPU 基波契约自洽**（`OceanWaveContract` vs `CoastalBoat._wave` vs `ReefWater.sample_surface_y`）；实测在岸线与 `dry_hull (17.26,-23.80)` `2.4 m` 内 `gpuFftMask=0.0`（视觉面 = 基波契约），浅礁 `gpuFftMask=0.002`，远海 `x=95 m` `gpuFftMask=1.0` 叠加纯 GPU 零读回 2 级联 JONSWAP FFT 位移（`c0=0.24 / c1=0.10`，不宣称全链路 0 m 视觉/物理误差）；`player_controller.gd` 水面浮游与上浮切换现已接入 `reef.sample_surface_y()`，进出岸滞回刻意维持静态均值 `waterline()` 防岸线抖动；(4) 回退范围明确：`--no-ocean-s2b` 实测 `rollbackClean=true`（关闭全部 S2-B 光学/FFT/弹道飞溅并恢复 `A03_LEGACY_WISPS`），仅 `coastal_ocean.gdshader` 全局保留 `render_mode depth_draw_always`（已对比 `pre_s2a_ocean` 静图与 4 s 动态短片确认零半透明/排序退化）。[R01 审计 JSON](../handoff/evidence/te-ocean-energy-01/s2b/post_s2b_fsr2_r01_audit.json) · [回退 JSON](../handoff/evidence/te-ocean-energy-01/s2b/rollback_check_r01_post_rb.json)
- **`PLAY-TRANSPORT`（含 `OP-21` 自行车找不到核查） / TRANSIT、UIUX** · **功能无回归（`NOT_REGRESSED`），可发现性转 `UIUX` P2 OPEN**。R01 实测确认全栈下 `cottage_coastal_bicycle` 完好停放于小屋院侧 `(-3.20, 2.54, 4.26)`（`bodyVisible=true`、接地净高 `0.21 m`、走近显示 `"按 E 骑上海岸自行车"`、`B` 键响铃 PASS），已在操作指引补入 `E 骑车(院侧) · B 车铃`；更醒目的场景/地图可发现性归 `UIUX`。[院侧自行车实拍](../handoff/screenshots/te-ocean-energy-01/s2b/pre_s2b_fsr2_op21_bicycle_yard.jpg)
- **`G27-DIVE-EXPERIENCE-AV` & `PLAY-DIVE`（含 `OP-22` 水肺找不到核查） / DIVE、UIUX、G34** · **功能无回归（`NOT_REGRESSED`），HUD 提示已在 `18f06735` 补齐；正式 3D 实体水肺继续 `MISSING` 归 `G34`**。R01 实测确认 `N` 键水肺呼吸音与同步气泡（4 s 内 `breathsSynced=1 / bubblesSpawned=152`）及 `Y` 键面镜边切换完好，但原入水 HUD 提示仅写 `"海面 · Ctrl 潜入"` 导致不可发现；`18f06735` 已在 `player_controller.gd` 实时水下提示补入 `N 水肺 · Y 面镜` 并在 `life_loop_ui.gd` 操作指引补入 `N 切换水肺 · Y 面镜边`。正式 3D 气瓶/面镜/调节器属 `G34` 未完成能力，不记为回退。

#### 2. 独立立项：`PERF-THERMAL-01`（计划态，严禁本轮启动）

- **`PERF-THERMAL-01`（含 `OP-25` 玩游戏仍非常烫、长时间舒适性不足；挂靠 `OCEAN-ENERGY-UW-IDLE` / `G07-PERF-NIGHT` / `ENG-13` / `SEA-01-LIFECYCLE-EQUIV`） / PERF、ENERGY** · **P1 `OPEN（PLANNED_NOT_STARTED，负责人用户反馈，非已测异常温度）`**。计划排期：`CORE-01` 后、`G31` 前（若正常试玩出现热告警、持续严重降帧或系统不稳定由负责人提前）。立项边界：(1) 保留既有证据与边界（S2-A 全栈 DC `-21.2%/-22.7%`；S2-B E01/E02 FPS/P95 达原门禁但 E01 首分 max `1041.537 ms`、E01 宿主遥测缺失、E02 逐样 `thermalState=NOT_AVAILABLE`、`AC_FULL` 整机观察 `19.63 W` 非独占、`AC_CHARGING` 与 `AC_FULL` 不可比、B4 天气切换 VRAM `+13.3 MiB` 不能宣称无泄漏）；(2) 先建同口径空闲桌面 / 空 Godot / DEBUG vs Release 完整游戏基线，受控 A/B/A 单变量排查 CPU、Metal profiler、SDFGI、动态阴影、FFT/折射/焦散、FSR2 与静坐无效调度，必要场景做 20–30 min 热稳态对照；(3) 先批准后改，可研究可选低功耗陪伴档，**严禁靠强制 30 FPS 或关闭核心 GI/阴影/生态降质冒充达标**，保留 `1080p Medium FSR2 0.77` 原门禁与热止损工具。

#### 3. 其余负责人反馈逐项归档与既有台账映射（`OP-01..OP-24`，均不于本轮扩修）

| 交接编号 | 匹配既有 ID / 新挂靠项 | 性质与优先级 | 归属阶段 | R01 核查结论与最小验收意图（保留历史证据） |
|---|---|---|---|---|
| **OP-01** | `LGT-02`（窗帘材质） | 视觉 P2 OPEN | `LIFE-ART` | 窗帘像塑料：织物材质/透光/粗糙度/褶皱真实，保留最新室内色调。 |
| **OP-02** | `UIUX-READABILITY-01` | UI P2 独立 L2 技术 PARTIAL，人工签收待验 | 已提前定向修复默认字号、换行和滚动 | 文字太小看不清。原记录涵盖缩放、对比度、提示时长与可发现性，R01 已补水肺/自行车入口提示。当前 1080p 正文 25／选项 23，720p 正文 20／选项 18，双窗口及实窗缩放已独立验证。静音复选框仍为默认 16 px，切换正常。末项激活、G33-off 运行、实鼠与观看距离验收待验。更广范围的可发现性与体验签收仍 OPEN。[证据](../handoff/TE-UIUX-READABILITY-01_RESUME.md) |
| **OP-03** | `LGT-01` / `LGT-03`（新增 `LIGHT-ART` 墙底漏光） | 缺陷 P1 候选 OPEN | `ENV-ART / LIGHT-ART` | **R01 三态对照实证非近期回退**：`pre_s2b_fsr2`、`pre_s2a_ocean` 与 `pre_legacy_no_s2a`（`--no-s2a-energy-opt`）白昼卧室墙底亮线 100% 一致（雨夜消失，属历史墙地接缝/太阳光透入），归 `LIGHT-ART` 区分几何缝隙/阴影 bias/GI，禁止全局补光掩盖。 |
| **OP-04** | `LGT-03`（次卧采光不合理黑暗） | 视觉/光照 P1 候选 OPEN | `ENV-ART / LIGHT-ART` | 次卧双窗外亮而室内不合理黑暗：核查实际窗洞、天空间接光、GI 遮挡与曝光，同机位对照历史，不改全局色值糊弄。 |
| **OP-05** | `LGT-03` / `PROP-07`（晴天室内光与壁炉光斑） | 视觉/光照 P1 候选 OPEN | `ENV-ART / LIGHT-ART` | 晴天室内光线不合理、壁炉像灯打在墙壁上：核查壁炉光源位置/遮挡/范围/衰减与晴雨反射，核对 S2-A 调度相容性。 |
| **OP-06** | `TE-G04-CAT`（猫咪躺窝穿模） | 缺陷 P2 OPEN（影响核心陪伴可提 P1） | `CORE-01` | 睡眠锚点、猫窝净空、床面接触、起卧转换与存档恢复；**不重打磨已冻结步态**。 |
| **OP-07** | `CORE-CAT-FEEDING`（新功能，区别于自主动画） | 新功能 P1 产品优先 | `CORE-01 / G31` | 主人喂食、喂水未实现/未感知：自主 eat/drink 动画不等于玩家喂养；食碗水碗区分、添粮倒水、可见量变化、猫自主使用，无饥饿惩罚/强制签到。 |
| **OP-08** | `CORE-CAT-LAP-PET`（新功能，需先盘点资产） | 新功能 P1 产品优先 | `CORE-01` 首批样板或 `G31` | 主人坐沙发、猫跳膝盖、伸手摸猫：先盘点 `Cat_Simple` 真实动作、跳跃/落点/坐姿及第一人称手部资产；无合法成熟资产时保留可实现相邻陪伴，不假装完整实现。 |
| **OP-09** | `CAT-AUDIO-01` / `CORE-CAT-AFFECTION` | 新功能/音频 P1 产品优先 | `CORE-01` | 猫咪夹子音/奶声喵叫求哄、互动太少：主动蹭腿、仰头求回应、轻柔叫声、回应后放松/呼噜；保持自主性与冷却不循环索求，按许可选音频。 |
| **OP-10** | `CORE-CAT-SLICE-DESIGN`（新功能设计要求） | 设计需求 | `CORE-01 / G31` | 社区与养猫观察调研 + 50 骨/51 动作与资产包能力矩阵（候选含迎门、蹭腿、眯眼、窗边观鸟、逗猫棒、纸箱、伸展/梳理/抓板、膝上陪伴）；择少数高价值可交付切片，禁擅自采购或公开试用猫资产。 |
| **OP-12** | `G28-WRECK-INTERIOR-AV` | 产品/场景品质 P2 OPEN | `G34` | 沉船太小且敷衍：更可信尺寸、内部探索空间、风化/附着生态、动线/手电/碰撞（非单纯放大），保留现有 G28 入口与历史存档。 |
| **OP-13** | `G26-REEF-HABITAT-AV` / `G28-WRECK-INTERIOR-AV` | 资产/行为 P1 候选与 P2 OPEN | `LIFE-ART` | 沉船鱼像随波漂枯叶且像没贴图：真实材质、主动游动与避障；若属系统性贴图丢失共因则提早最小修复。 |
| **OP-14** | `G26-REEF-HABITAT-AV` / 21 物种矩阵 | 系统性资产 P1 候选 OPEN | `LIFE-ART`（若证共因可于 `CORE-01` 仅修共因） | **R01 对照实证非 S2-B 近期回退**：`pre_s2b_fsr2` 与 `pre_s2a_ocean`（`--no-ocean-s2b`）浅礁标本发白完全一致（历史 `StandardMaterial3D` 标本未接入 `reef_optics` 深度吸收/散射）。后续对 21 物种做全量原模型/UV/BaseColor/sRGB/法线/水下吸收共因审计，不逐个硬改颜色。 |
| **OP-15** | `G25-SEA-LIFE-AV`（海龟跷跷板） | 行为/动画 P2 OPEN | `LIFE-ART` | 对照 `bluetime` 鳍部根骨/周期与轨迹，查 body bob 与方向导数，保持自然姿态，不假定根因。 |
| **OP-16** | `G26-REEF-HABITAT-AV` / `WORLD-REEF`（鱼群穿礁） | 行为/碰撞 P2 OPEN（普遍穿越可提 P1） | `LIFE-ART` | 岸边鱼群穿入礁石：鱼群包络、避障与渲染/碰撞一致，近礁代表实机验证。 |
| **OP-17** | `ART-TOWN-SKY-ROAD` / `SEA-ART-A01-BERM-MESH` | 视觉/几何 P1 候选 OPEN | `ENV-ART` | 地面像折纸、有棱有角、纸片材质/三角翘片 bug：区分 mesh 高度/重叠面/材质混合/法线/LOD；明确 A02 仅收口 `coast_walk` 代表路段、不宣称全域修复；若阻断通行即前置。 |
| **OP-18** | `LGT-02` / `LGT-03`（檐下模糊光斑） | 渲染/建筑 P2 OPEN | `ENV-ART + LIGHT-ART` | 房檐下奇怪模糊光斑：阴影、GI、法线、材质逐项对照，不先假定 FSR2 或 GI 根因。 |
| **OP-19** | `ART-TOWN-SKY-ROAD` / `G23-HOME-PRIVATE-SPACE` | 场景 P2 OPEN | `ENV-ART` | 建筑与坡面摆放紧挤、窗外坡挡视野：地基净空、排水坡与自然过渡，保留小屋原址、泊位与 223 m 通勤。 |
| **OP-20** | `ART-TOWN-SKY-ROAD` / `UIUX`（路牌悬浮） | UI/场景 P2 OPEN | `ENV-ART / UIUX` | 路牌文字悬浮：文字贴合实体牌面、实际透视与可读性，不用悬浮标签替代实体牌。 |
| **OP-23** | `OUT-02` / `ART-TOWN-SKY-ROAD`（树根裸露） | 场景 P2 OPEN | `ENV-ART` | 树根裸露、树干嵌入地形：根部贴地/坡面适配、树干与岩地自然关系，不只换模型。 |
| **OP-24** | `OUT-01` / `OUT-02` / `ART-TOWN-SKY-ROAD` | 整体美术 P2 OPEN | `ENV-ART` | 天空、沿途景色与植被糟糕：天空与海面一致、通勤观景节点、自然坡地/植物群落、近远 LOD；保留独居空间层次，不把小镇搬回家门口。 |

### TE-OCEAN-ENERGY-01 · S2 最终联合独立 L3 QA 裁决（零生产改码验证锁定源码 `18f06735`）

- **S2-L3-QA-INTEGRATION（S2-A / S2-B / S2-B-R01 联合独立 L3 QA） / ENG、PERF、WORLD** · **`QA_LEVEL: L3` · `QA_STATUS: PARTIAL_PASS` · `ENGINEERING_GATE: READY_TO_ADVANCE（建议技术 PARTIAL 收口并交还主线）` · `PRODUCT_GATE: HOLD` · `PRODUCTION_GATE: HOLD`**。零生产改码验证 `18f06735`（`SRC_DIFF_LINES = 0`）：QA-0 全栈 Manifest PASS；QA-A 真实原生输入全通（院侧自行车 `E` 上车/`B` 铃/骑行 `7.14 m`/`E` 下车/步行 `4.86 m` + 冻结 51 动作猫完好；岸线入退滞回 `modes=[0,1,0]` 零抖动；真实 `E` 登艇出海 `34.76 m` 至 `(52.02,-23.80)`/`dry_hull` 干舱/`heaveRange 0.372 m`→`E` 入水→`Ctrl` 下潜→`N` 水肺 `152` 泡/`Y` 面镜→`Space` 上浮→游回同船 `E` 再登艇→货仓双向存取→`F5` 存盘与跨进程 `F9` 恢复误差 **`0.00 m`**、货仓 `1` 扇贝还原）；QA-B 全通（俯视浅礁生态 `true`、深室内/远镇 FFT 暂停 `dispatchDelta=0` 且返窗恢复 `+36`、真实地面夜间潮讯站/北坊灯影恢复与返屋 5 影灯、等价热稳态天气切换与 2× 离返 `deltaNodes=0 / deltaResources=0 / deltaLoadedChunks=0`、`--no-ocean-s2b` 功能回退 `functionalRollbackClean=true` 且明确披露 `depth_draw_always` 全局保留、GPU FFT 贴图因零读回设计标 `NOT_AVAILABLE_ZERO_READBACK_TEXTURE_BY_DESIGN` 不冒充 0 误差）；QA-C 四项正式性能 4/4 过门禁（E01 10 min `59.88→51.26 FPS / P95 17.756–22.811 ms / 0 帧 >50 ms / VRAM +0.0 MiB / firstFairSec 106.1 s`；E02 10 min `60.00→57.68 FPS / P95 17.902–19.404 ms / 5 帧 >50 ms（max 129.2 ms）/ 0 帧 >=1s / VRAM +8.1 MiB（M05 阶跃后平稳）/ firstFairSec 121.2 s`；E03 45 s `56.36 FPS / P95 18.930 ms / 0 帧 >50 ms`；E04 30 s `59.57 FPS / P95 20.655 ms / 0 帧 >100 ms`）。诚实保留未关闭项：`PERF-THERMAL-01`（P1 计划态）、`RENDER-JITTER-01`（P0 间歇未复现）、S2-B E01 历史首分 `1041.537 ms` 长帧、`ENG-12`（退出 `7 Texture RID`）、`G30-GTM-COMMERCIAL-CAT-LICENSE`（P0 发行门禁）、全部 `OP-01..25` 品质欠账及负责人主观海洋 `8/10` 签收（`NOT_RUN`）。[独立 L3 QA 完整证据](../handoff/TE-OCEAN-ENERGY-01_RESUME.md#13-te-ocean-energy-01--s2-最终联合独立-l3-qa-报告零生产改码验证-18f06735)

2026-12-11，S2 联合专项获准技术 PARTIAL 收口。CORE-01 接管 OP-06..10 的有界样板与正常玩法纵切。OP-01..25 各项原证据与阶段归属继续有效；PERF-THERMAL-01 仍为 P1 OPEN / PLANNED_NOT_STARTED，猫商业许可仍为 GTM P0。

- OP-06 猫窝中心接触高度已做有界校准，猫窝到访及既有睡眠/起身有自测信号，接触观感保持待审。OP-07 玩家添粮/水与自主用碗已自测通过。OP-08/09/10 已实测主动邀请及现有轻叫，沙发旁曾到达、独立回应窗口未稳定复现，保留 CORE-01-A PARTIAL。膝上、手部及更多用品仍归 G31 / LIFE-ART。

- 独立 L3 QA（`20a53fc`）复核 OP-07，两碗各自主使用一次、可见量同步且重复添满不扣库存。OP-08/09/10 的相邻沙发样板一次完成 C→自主坐定→B→C、一次未进入可回应窗口。站姿主动邀请、E 接受、不回应自行退出、普通 B 抚摸均实测。局部稳定性、猫窝接触观感（OP-06）、轻叫/呼噜听感、膝上、手部及更多陪伴归原编号和 G31 / LIFE-ART，现阶段无新增阻断。[独立输入证据](../handoff/evidence/core-01/independent/)

- 2026-12-12，CORE-01 技术 PARTIAL 收口获批。相邻陪伴与猫窝接触保留原验证边界。PERF-THERMAL-01 / OP-25 仍为 P1 OPEN，变更至授权诊断状态，原有 OP-01..25 和历史失败记录继续有效。

- PERF-THERMAL-01 / OP-25 仍 P1 OPEN，开发诊断已记录为 PARTIAL。海窗短窗首轮复核达到原帧时门槛，整机 GPU 忙时为后续线索。SDFGI、FFT、像素方式的功率归因未成立，未改变 60 帧或画质。实测仍有 fair 与电池辅助放电，未见 serious/critical，触感待负责人。ENG-12、RENDER-JITTER-01、SEA-01-LIFECYCLE-EQUIV 和 OP-01..25 原有状态及证据继续有效。[热专项原始证据](../handoff/evidence/perf-thermal-01/)

- PERF-THERMAL-01 / OP-25 保留 P1 OPEN / DIAGNOSED_PARTIAL。独立 L2 QA 复算确认帧时达短窗门槛，监控退出保护已补。后续沿用本条目，复核合法等价 Release/Debug、可靠 GPU 帧时/频率/通道与整机功耗、持续热态和触感，按成熟主线负载评估可选节能档及预算优化。默认 60 FPS 延续，候选 45/30 需体验批准。保留 ENG-12、历史抖动、SEA-01-LIFECYCLE-EQUIV、猫商业许可及 OP-01..25。[独立复算](../handoff/evidence/perf-thermal-01/independent/)

- 2026-12-12，负责人批准 PERF-THERMAL-01 技术 PARTIAL 收口。OP-25 保持 P1 OPEN / DIAGNOSED_PARTIAL，维持 60 FPS 与现行画质，持续热感、等价 Release、GPU 帧时和通道归因继续登记。

- G31 延续 OP-06/08/09/10。真实用品锚点可供猫自主选择，有限原生样本未完成新用品到访。接触、音画、膝上与第一人称手部继续归原编号和 LIFE-ART。fair 动态 P95 超原门槛，关联 PERF-THERMAL-01 / OP-25，维持 P1 OPEN / DIAGNOSED_PARTIAL。

- G31 独立 L3 QA 复核 OP-07 两碗、OP-08/09/10 原陪伴样板和动态用品撤销。新增抓挠与玩具到访未完成，沿原编号归 LIFE-ART。OP-25 / PERF-THERMAL-01 保持 P1 OPEN / DIAGNOSED_PARTIAL，保留 fair 动态 26.174 ms 的原始失败。ENG-12 继续登记，普通运行退出 7 Texture RID、开发与独立契约夹具均见 14。既有 OP-01..25 和猫商用许可保留。[证据](../handoff/evidence/g31/independent/)

- G32 居民自主生活：三人三点日程、坏天气避雨、分层调度与存档 v3 已自测。人工观感仍欠：日常生活自然度、避雨行走观感、远景停留是否像「在过日子」，一并归 LIFE-ART，不在本轮签收。天气响应本轮复跑未触发输入，判 PARTIAL 并保留同源码通过记录，不重跑刷分。热机复跑家内动态窗 47.0 FPS / P95 24.659 ms 超线已登记，OP-25 / PERF-THERMAL-01 维持 P1 OPEN / DIAGNOSED_PARTIAL，不降质、不重开专项。[G32 证据](../handoff/evidence/g32/index.json)

- G32-R01（2026-12-12）补正后保留项，均不降级既有条目：① 避雨进出防抖不对称（2 s 进、首帧出，天气仅经离散输入或读档变化）P3；② 中景层骨骼 `speed_scale=0` 期间身体仍可行走的滑行观感，待中景带实机确认 P3；③ v3 日程行 point 与 phase 未做矛盾交叉校验（恢复以合法 phase 为准，确定性且无奖励）P3；④ 非 QA 路径下切换候选不导入对方候选档且无提示（原 G32 隔离设计，提请总控确认）P3；⑤ 远区逻辑未节流（管理器每帧三次距离检查；远层日程为冻结而非后台推进）P2。以上静态修复项（座椅 guard、不兼容档拒读拒写、避雨最后一段与归位、far→mid、陈汐 `r01.marker` 存档被拒、途中居民恢复）全部 `NOT_RUN`，待宿主 `ps` 可用后经 `tools/godot/g32/r01_run.sh` 受监督验证；旧 8/8 与 G32-E/F 记录不作通过证据。OP-25 / PERF-THERMAL-01 P1 OPEN、ENG-12、RENDER-JITTER-01、OP-01..25、猫用品 / LIFE-ART 与 GTM 猫商业许可 P0 状态不变。[R01 证据](../handoff/evidence/g32/r01/index.json)

- G32-R01-D 保留远镇节流、中景滑行、防抖与 v3 矛盾字段的原待办。R01-B 当前阻断为陈汐 index 5 跨进程恢复首采样出现 0.888 m 水平偏移，0.10 m 位置连续性判据 FAIL。待区分安全地面纠偏与当前路径误移。OP-25 / PERF-THERMAL-01 仍为 P1 OPEN，家内短窗仅证明本次运行条件。镇区短性能、人工音画和现有猫商业许可门禁保留。

- G32-POSE-CONTINUITY-01 续前项，P1 OPEN。原生确认旧布局外缘纠偏在 F9 同帧把有支撑的陈汐脚点横移约 0.951 m。候选按同布局物理地面判断；修订后复测未到 F9。沿用 OP-25、性能、动作、灯光和许可原边界。

- G32-POSE-CONTINUITY-01 同布局 v3 原档及新档定点开发复验 PASS_SCOPED，生产候选 bda9662。0.951 m 同步偏移的当前开发阻断解除，独立 QA 待外审。跨场景挂载、门状态以及临时碰撞继续保留验证边界。OP-25 / PERF-THERMAL-01 P1 OPEN 及其余旧项不变。

- G32-POSE-CONTINUITY-01 在锁定候选的同镇及 API 跨挂载真实 F9 未复现原 0.951 m 偏移。人为 +4 m 故障档保留安全姿态且不覆写，通用成功提示缺少部分降级说明，沿该项登记；临时角色碰撞与近处合法纠偏仍待覆盖。OP-25 / PERF-THERMAL-01 P1 OPEN，原 G31 fair FAIL、中景滑行、远区节流、动作与猫许可维持原归属。[独立证据](../handoff/evidence/g32/independent/)

G32 技术 PARTIAL 已由总控批准收口。独立 L3 QA 为 PARTIAL，工程 READY_TO_ADVANCE，产品和发行 HOLD。固定生产 bda9662，独立公开 c21119a。历史失败与 OP-25 继续保留。

### G33-A 对话验收

人工连续鼠标操作、对白可读性、口吻和节奏保持待签收。开发驱动一次未送达周砚按钮，后续用注入指针和原生方向键、回车走通；保留两次输入轨迹，外审请核实真实鼠标操作。继承 `OP-02` 文本与可发现性、`ENG-12` 退出资源告警和原热态与居民运动条目的状态。[实机事件与失败记录](../handoff/evidence/g33/a/index.json)

- G33-A 注入指针在交易后重开及完整对侧故事未确认产品阻断，人工实鼠、多选项与观感待签收，浅礁正分支沿用 API 夹具加 UI 的开发范围。原 OP-25 / PERF-THERMAL-01 P1 OPEN、G31 fair FAIL、家内动态覆盖不足及现有历史项维持。[独立证据](../handoff/evidence/g33/independent/)

### LIFE-ART-NPC-COHERENCE-01 · 六位居民美术统一

P2 OPEN，归 LIFE-ART。Lance 于 2026-12-14 批准 NPC-ASSET-PIPELINE-01-A 技术 PARTIAL 收口。G33-B 暂用经许可与骨架检查的原装 Rocketbox。老陈 Gardener 的面相偏离原画，小满亮色饰边仍显眼，阿禾外观待签收。阶段接受仅覆盖外观差距；发行候选前统一复审六人的东亚沿海生活气质、自然成年比例、轻度日韩半写实方向、脸部年龄、发型、职业工装、专属动作、材质近景可信度、统一动画及性能预算。排除幼态、大眼和 Q 版。合法商业或原创路线均可候选，先核商用与隐私、拓扑、蒙皮、动作、性能和成本。采购须批准。

MPFB 既有验证为 1.730 m 身高、1.745 m 臂展、四个正交视角、53 关节及 28,912 三角面 GLB。合格成品 0/4 BLOCKED，动画及实机 NOT_RUN，保留两次回读断言失败与导出警告。单人 24–44 人时为估算。原画及原件见受控归档 `_ARCHIVE/NPC-ASSET-PIPELINE-01-A-private`。[固定实验交接](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f6e5078f84aef1d538eaa8f67d6014e1bd474f19/handoff/NPC-ASSET-PIPELINE-01-A_RESUME.md)


### LIGHT-ART-G33B-SHOPS-01 · 盐风街三店照明

P2 OPEN，归 LIGHT-ART。总控首次外审发现，独立 QA 在 `04234fb5`、1080p Forward+ Metal 晴天复现。潮声鱼铺与石阶修理铺面部和陈设细节过暗，阿禾工作角侧光偏橙、面部呈色不自然。三处固定灯运行中均存在，实测白昼能量为零，全局固定灯设置已启用。道路进出及原生 E 均通过，当前为非阻断。LIGHT-ART 集中制作时再验证晴雨、材质、自然采光和现有灯预算。[实机与灯状态](../handoff/evidence/g33b/independent/index.json)

### ENV-ART-G33B-SHOPS-01 · 盐风街三店职业陈设

P2 OPEN，归 ENV-ART。总控首次外审发现，独立 QA 在 `04234fb5`、1080p Forward+ Metal 的三个晴天店内视角复现。鱼铺箱柜、修理铺工作区域及阿禾工作面轮廓简化，近看辨识职业细节有限。三店陈设确实挂载，门道进出、E 和离返加载通过，当前为非阻断。ENV-ART 集中制作时复审职业信息、支撑、碰撞和近景效果。[三个店内视角](../handoff/evidence/g33b/independent/index.json)

### G33B-SAVE-BACKUP-NOTICE-01 · 仅损坏备份时的提示

P2 OPEN，归 ENG / 存档。独立 QA 在 `04234fb5` 的 B 隔离槽，仅保留不可解析的备份时，F9 提示暂无进度，F5 建立有效主档并保留坏备份。行为沿用主档缺失时的保存分支，现场未发现可恢复进度被覆盖。下次存档提示专项复审，区分新开局与损坏备份并保留取证文件。[原生 F5/F9 与原件哈希](../handoff/evidence/g33b/independent/index.json)

- **G32-POSE-CONTINUITY-01** 继承 G33-B 独立证据：丰富 A→B 样本中陈汐旧位置、语义日程保留，朝向 +2.481413 rad（约 142°）。测得偏差待既有姿态连续性条目追踪。G33-B 技术 PARTIAL 获负责人批准，三店美术及备份提示继续保留其原 ID。[原始逐字段复算](../handoff/evidence/g33b/independent/save-field-deltas.json)

- **OP-12 / G28-WRECK-INTERIOR-AV** 进展（`03920011`）：原船旁增加相连货舱与前部骨架，三段可实际游历，东尾进、西侧出并可逆。原胶囊十段双向通过；加大胶囊仍有两段受原 G28 舱体限制，保留至独立走查。OP-12 等待总控与负责人，不关闭。OP-13/14/22/25 及 SEA-01-LIFECYCLE-EQUIV 继续按原范围。[同机位与原生路线](../handoff/evidence/g34a/index.json)

- **OP-12 / G28-WRECK-INTERIOR-AV** 独立 L2（`03920011`）保持 **OPEN**。货舱与前段木肋重复、裸露海床和蓝色沉积削弱空间辨识与驻足动机。通行、偏轴退出和上浮已测。加大胶囊两段余量受旧尾舱梁限制，按 P2 记录。首次挂载长帧 90.406 ms，稳态窗孤立尖峰 123.829 ms，续挂 SEA-01-LIFECYCLE-EQUIV / OP-25 记录。 [独立证据](../handoff/evidence/g34a/independent/index.json)

- **OP-12 / G28-WRECK-INTERIOR-AV · ENV-ART**：Lance 批准 G34-A 技术 APPROVED_PARTIAL，OP-12 保持 OPEN。后续评估更成熟的完整船体合法来源与替换可行性，同时复审原址支撑、动线、区域辨识、职业/船用陈设和光学。旧尾舱余量、原 QA 首挂载和长帧继续保留。此条仅归档，当前 G34-B 不施工。[G34-A 收口](../handoff/TE-G34A_RESUME.md)

- **OP-13 / OP-14**：G34-B 的局部材质/光学已审，实机确认 G28 六个残舱鲱鱼原网格含底色与 UV，A03 通用道具覆盖未采样鱼模型底色。该结论限受测残舱鱼，OP-13 行为及 OP-14 全物种质量债继续开放。外海首次挂载函数约 169.863 ms、短窗孤立长帧 117.864 ms 与近礁 84.041 ms 进入既有 SEA-01-LIFECYCLE-EQUIV / OP-25 范围，正式 30 秒与等价长期热态未测。G34-C 盘鲍实采、完整渔获日志与实体水肺继续待批准。[开发原始量测](../handoff/evidence/g34b/index.json)

- **OP-16 / LIFE-ART · P2，局部净空证据，非阻断**。G34-B 独立 L2 下第三条铜带蝶鱼在 (46.013, −1.352, 14.223) 有一次静态体包络命中，前后相邻采样均为空。未由此认定可见模型穿礁，原 OP-16 继续 OPEN。首次挂载、离返及 30 秒双窗复核纳入既有 OP-25 / PERF-THERMAL-01 和 SEA-01-LIFECYCLE-EQUIV。泥蟹采后跨块防刷有实证，隐匿中卸载及独立再生阈值证据未全。OP-12/13/14/15/22、ENG-12、RENDER-JITTER-01、猫发行许可与居民美术债延续。[独立证据](../handoff/evidence/g34b/independent/index.json)

- **G34-B / G34-C 接续**。G34-B 技术 APPROVED_PARTIAL 获批，历史 QA、生态、栖息地仍 PARTIAL，受测性能 PASS_SCOPED。OP-16 一次蝶鱼包络接触、泥蟹现有再生断言 false 和隐匿跨块证据缺口保留。OP-22 实体装备、旧 J 退出鼠标恢复与泥蟹针对性验证归 G34-C 现有范围。OP-12/13/14/15/16/25、SEA-01 生命周期与长帧、ENG-12、RENDER-JITTER-01 P0、G30 猫许可 P0、六居民及三店美术债维持原状态。历史新海域保持 OPEN，等负责人安排。 [C0 只读证据](../handoff/TE-G34C_RESUME.md)

- **G34-C 开发 · OP-22 / OP-25 / SEA-01-LIFECYCLE-EQUIV**。实体装备与手记焦点修复已有作用域开发证据，实鼠与音画签收未做，OP-22 保留。外海两次同门槛 C-on 短窗 P95 25.053 / 27.664 ms，均超过 23.012 ms，正式 30 秒、冷挂载与长期热仍待验证。两次小屋至原泊位连续导航未通，实际分段及采后回家覆盖见交接。历史新海域、OP-12、历史失败、G30 许可与现有美术债原样保留。 [G34-C 逐次原始证据](../handoff/evidence/g34c/development/index.json)

- **G34C-SAVE-ROLLBACK-01 / ENG · P1 FAIL，当前阻断**。独立 L3，受测 `1e0019e7`。隔离故障探针证实备份目标改名失败且回滚临时文件无法打开时，`SAVE_ROLLBACK_FAILED` 后无条件清除 `.g34c-previous`，旧主档唯一版本不可恢复。一次实际备份轮转故障可恢复原主档。已提交后的校验失败分支保留静态风险。归公共 C 保存事务，待总控裁决最小 R01。 [独立存档证据](../handoff/evidence/g34c/independent/save-3-run.json.gz)

- **G34-C 独立 L3 / OP-22 / OP-25 / SEA-01**。两段 M4 Metal 正式短窗达线，长期热态和近礁孤立长帧仍开放。两种分辨率实测 J 在暂停菜单打开时切走模态，正常 Esc 与未捕获入口分别通过。实体气瓶仍部分被椅背遮挡，人工音画与实鼠待签，归已有 OP-22/UIUX。原泊位受测短往返通过，开发外海短窗失败和历史路线失败保留。 [独立门禁](../handoff/evidence/g34c/independent/REVIEW.md)

- **G34C-SAVE-ROLLBACK-01 · R01 开发复验**。原独立 P1 FAIL 保留。原双故障保住旧主档与旧备份。实际改名后校验失败、回滚失败、中断跨进程和反复 F5/F9 均通过开发矩阵。阻断的最终裁决由研发总控外审及独立 L3 复验。原模态失败、OP-25、新海域、全部美术债和发行限制继续按原条目。 [R01 开发原始证据](../handoff/evidence/g34c/r01/index.json)

- **G34C-SAVE-ROLLBACK-01 · R01 独立复验**。原 QA P1 FAIL 作为历史保留。R01 原双故障及提交后边界未丢失对应 A/B 可恢复字节，跨进程只读加载与 F5 保护已验证，建议总控评估关闭当前阻断。清理残留时需要退出、完整归档及人工维护，发行前恢复提示和操作引导留作 UIUX 体验债。原 J 模态阻断复验通过，回家座位按正常距离与提示可用。 [独立证据](../handoff/evidence/g34c/r01/independent/REVIEW.md)

### G34-C 最终批准与 ENV-ART-00 审计（2026-12-15）

- **G34C-SAVE-ROLLBACK-01** · 原 P1 · **CLOSED / VERIFIED_SCOPED，当前阻断解除**。Lance 批准技术 APPROVED_PARTIAL。保留原 `1e0019e7` QA FAIL，`4bb8b582` R01 独立 L3 PASS_SCOPED 另记。人工处置已完成却有残留、未知工件及首存故障的玩家指引仍归现有存档体验债，G33B-SAVE-BACKUP-NOTICE-01 仍 OPEN。 [R01 独立报告](../handoff/evidence/g34c/r01/independent/REVIEW.md)
- **OP-17/19/24、ART-TOWN-SKY-ROAD** · `4bb8b582` 晴天玩家镜头，V01 岸坡/路肩及 T01 近路边可见局部规则硬切。受测自然中心线通过。视觉根因待 ENV 候选逐点查网格、材质及支撑；旧 A02 与 G23 路段关闭裁决继续有效。 [相机与裁决](../handoff/TE-ENV-ART-00_RESUME.md#a1--现役画面与历史黄金参考)
- **OP-01～25** 与历史室内、岸线、生态、人物、音频、能效、性能、抖动和发行留项逐项归并。原 G34-C 的 J 焦点与受测生活循环按 R01 证据继承。猫与海优先，三店照明与职业陈设仍归原 ID。现役小屋门廊气瓶部分被椅背截轮廓，延续 OP-22，通行与主观音画按原边界。 [一次性全量对账](../handoff/TE-ENV-ART-00_RESUME.md#a0--历史需求对账)

### ENV-ART-01 私湾样板 · 本轮证据（2026-12-15）

- **OP-17 / ART-TOWN-SKY-ROAD / SEA-ART-A01-BERM-MESH** · PARTIAL，视觉/几何 P1 候选 OPEN。两条路的原坡肩及路面有实际高度叠层。有限材质过渡消减前景不连续着色，原硬折仍可见。受测晴雨双向正常通行。几何修正申请冻结在现有短交叉陆侧肩部，待审批与 L2。 [实机剖面、对照及申请](../handoff/TE-ENV-ART-01_RESUME.md#a-剩余坡折--待批准的-l2-最小方案)
- **OP-19 / OP-23 / OP-24 / G23-HOME-PRIVATE-SPACE / OUT-02** · 原分级 OPEN。门廊可见草丛在有限窗口内重排与接地，保留海窗、建筑、家具、猫通道及物理；南湾现有一块岩石的干湿层次局部改善。批次本身不关闭其他根部、地基、沿途植被和天空品质。 [B/C 证据](../handoff/TE-ENV-ART-01_RESUME.md#从玩家视点看三个工作包)
- **OP-22 / OP-25 / RENDER-JITTER-01 / OP-12** 与其余 OP-01～25、历史 P0/P1、六居民美术、原成熟沉船路线与更成熟合法沉船提案、新海域、猫咪商业许可发行阻断仍按原条目保留。气瓶与原椅背重合仍可见。短窗性能通过仅记本阶段受测项。上一阶段原 FAIL、R01 独立门禁与 G34-C 当前存档阻断已解除的记录保留。 [纯包白名单及门禁](../handoff/evidence/env-art-01/gates.json)

### ENV-ART-01-R01 私湾路肩 · 本轮证据（2026-12-15）

- **OP-17 / ART-TOWN-SKY-ROAD / SEA-ART-A01-BERM-MESH** · 有界肩面补正，整体 PARTIAL，原 P1 候选 OPEN。旧海岸肩与盐风路面、两路本体和批准边界外黑线有分开的三角归属。仅调整批准包络内陆侧肩面和对应碰撞，中心线、原泊位及道路导航保护。实际双向步行、骑行停车下车和候选保存回退通过开发自测。原前景三角轮廓、深折线及道路顶面叠层需另审。 [坐标、照片、最小范围申请](../handoff/TE-ENV-ART-01-R01_RESUME.md)
- **OP-19/23/24、OP-25、RENDER-JITTER-01** 原留项。B 门廊、C 岸岩、现有合法资产均原样继承；第一版低反向组合 12,568 个渲染三角超预算，保留证据并定向缩减同一补正的密度。最终短路正式窗通过，常驻内存等价尚未证明。长期热、抖动、OP-01～25、新海域、成熟沉船、人物美术、猫商业许可发行阻断及原 G34-C 裁决全部保留。 [门禁及证据](../handoff/evidence/env-art-01/r01/index.json)

- **OP-17 · ENV-ART-01-R01 独立复验**。受测肩面物理、晴雨、骑行和存档回退通过。海岸肩法线差异、包络外原折痕及原道路叠层保留，A 美术 PARTIAL，OP-17 继续 OPEN。实际同版性能与合计预算通过，常驻内存维持 PARTIAL。 [独立证据](../handoff/evidence/env-art-01/r01/qa/REVIEW.md)

### ENV-ART-01/R01 已批准收口与 LIFE-ART-01（2026-12-15）

- **OP-17 / ENV-ART-01-R01** · Lance 批准技术 APPROVED_PARTIAL；独立 L2 PASS_SCOPED，原 A 美术和常驻内存 PARTIAL。OP-17 继续 OPEN，原折线、两路叠层及首版超预算记录仍保留，R02 未获批准。 [裁决与证据](../handoff/TE-ENV-ART-01-R01_RESUME.md)
- **OP-13 / OP-14** · 残舱六鲱鱼、两砂海星、四铅笔海胆恢复真实底色，原舱架、道具、藤壶和轨迹保留；冠螺和刺参保原图、材质参数与现有水下光学绑定，冠螺仍淡，刺参细节仍欠。G26 浅礁和 G34-B/C 正常控制保留。原鱼行为、全局生物美术与人工签收继续 OPEN。 [全量物种和对照](../handoff/TE-LIFE-ART-01_RESUME.md)
- **OP-15 / OP-16 / 海草形态 / SEA-01-OCTO-RETURN** · 原生样本检出浅礁龟姿态变化及鱼中心相对于礁底的异常样本，分别待完整周期、鱼体包络、实际可见性诊断。海草及章鱼留项按原状态。正式近礁两窗达线且热态等价，残舱达线但 ON 出现 fair，显存常驻目标继续 PARTIAL。OP-25、历史抖动、原 G34-C FAIL、R01 PASS_SCOPED、猫许可 P0、六居民、成熟沉船、新海域和所有其他留项保留。 [实机与门禁](../handoff/evidence/life-art-01/index.json)

- **OP-13 / OP-14 · LIFE-ART-01 独立 L2**。实机复核原贴图、浅礁与残舱。保留鲱鱼偏亮、冠螺泛白、刺参细节偏淡和海胆独立近景缺测。常驻 PARTIAL，工程 READY_TO_ADVANCE_RECOMMENDED。 [独立证据](../handoff/evidence/life-art-01/qa/REVIEW.md)

### LIFE-ART-01 已批准收口与 LIFE-ART-02 开发自测（2026-12-15）

- **LIFE-ART-01 · 技术 `APPROVED_PARTIAL` 收口**：Lance 已批准 `c62fffde` / `1d703709` / 公开 `25b0e653` 技术收口并启动 `TE-LIFE-ART-02`；保留独立 L2 `PARTIAL`、存档与双水域性能 `PASS_SCOPED`、美术样本与常驻 `PARTIAL`、人工美术签收 `NOT_RUN`、开发复合断言失败与无效样本、G34-C 原 FAIL 与 `G34C-SAVE-ROLLBACK-01` 关闭记录，不启材质 R01，不重开 ENV/G34。
- **OP-13 · 残舱鲱鱼行为**：开发自测 `PASS_SCOPED`（锁定 `3215def3`），仍 **OPEN 待独立 L2 QA 与 Lance 人工签收**。6 条 `pacific-herring.glb` 修正 `+X` 朝向（中位误差 `90.70°→1.70°`）、驱动内置 `StrokeSin/Cos` 尾摆（`0→0.959/0.958`）与爆发-滑行转弯倾侧，`0/132` 碰撞，保留 LA01 材质与原锚点；LA01 鲱鱼偏亮材质债仍归 `OP-14`。
- **OP-15 · 海龟自然划水与绕岩**：开发自测 `PASS_SCOPED`（锁定 `3215def3`），仍 **OPEN 待独立 L2 QA 与 Lance 人工签收**。2 只海龟浮沉与俯仰解耦（跨度 `36.8°→23.0°/13.4°`、单步最大跳变 `15.0°–17.4°→1.60°–2.40°`、非冻结姿态），全鳍宽前瞻越岩将撞岩由 `54/201`、`86/201` 均降至 `0/200`，峰值速 `<=1.88/1.27 m/s` 无突跳。
- **OP-16 · 近礁鱼群避障**：开发自测 `PASS_SCOPED`（锁定 `3215def3`），仍 **OPEN 待独立 L2 QA 与 Lance 人工签收**。21 蓝吊、6 小丑鱼、12 断崖鲱鱼（15 KiB 惰性 `O(1)` 礁顶缓存）及 4 铜带蝶鱼（6 向足迹+前瞻）3D 包络穿岩由 `2,900` 次（OFF）降至 `0` 次（ON，200 ticks）；近礁/残舱 30 s 配对正式性能全部达线无退化（`nominal + AC_CHARGING 100%` 如实记录）。
- **延续保留**：`OP-14` 材质余项、海草/珊瑚形态（LIFE-ART-03）、章鱼回栖、海洋公共光学、`G30-GTM-COMMERCIAL-CAT-LICENSE` P0 发行阻断、`OP-25 / PERF-THERMAL-01`、`RENDER-JITTER-01`、`SEA-01-LIFECYCLE-EQUIV`、`ENG-12`（退出 `7 Texture RID / 5 ObjectDB`）及资源常驻 `PARTIAL` 原样保留。 [LIFE-ART-02 交接与原始证据](../handoff/TE-LIFE-ART-02_RESUME.md)

### LIFE-ART-02 独立 L2 定向 QA（2026-12-15 · 零生产改码验证 `3215def3`）

- **OP-13 · 残舱鲱鱼行为**：独立 L2 QA `PASS_SCOPED`，仍 **OPEN 待 Lance 人工签收**。实测 6 鲱鱼内置 `StrokeSin/Cos` 峰值 `0.960`、右手正交基 `det=1.000`、`+X` 朝向中位 `1.80°`（OFF `91.10°`）、0 船体碰撞；LA01 偏亮债留 `OP-14`。
- **OP-15 · 海龟划水与绕岩**：独立 L2 QA `PASS_SCOPED`，仍 **OPEN 待 Lance 人工签收**。30.89 s / 13.64 完整周期水平朝向中位 `0.60°/0.10°`（澄清开发 3D 夹角混入 `vel.y`），躯干与左右鳍尖 0 撞岩，玩家靠近避让激活。
- **OP-16 · 近礁 43 鱼避障**：独立 L2 QA **`PARTIAL`**，仍 **OPEN 待 Lance 人工签收**。33.62 s / 9,804 样本真岩体 0 命中、0 出水（最小 0.697 m）、栖息分层保持、G26 缓存 14.625 KiB 两次往返 0.000 m 偏差；**独立新登记非阻断 P2**：陡崖岩肩硬下限 `maxf(smooth_y, hard_y - 0.02)` 致 `143/9,804`（1.46%）垂向突跳（蓝吊峰 `13.36 m/s`、断崖鲱鱼 `3.61 m/s`），留待后续 ECO 打磨。
- **QA-D 与留项**：4/4 正式 30 s 窗全 `exit=0 / nominal / AC_FULL` 过线；另记非阻断 P3 观察项（残舱深潜时 G25/G26 仍在水平预算半径内运行）。保留 QA-0 开发口径勘误、近礁 ON 单次 `103.602 ms` 尖峰、3 份 QA 负样本、资源常驻 `PARTIAL` 及全部既有债务与 P0 发行阻断。 [独立报告](../handoff/evidence/life-art-02/qa/REVIEW.md)

### LIFE-ART-02 已批准收口与 LIFE-ART-03 海底植物与珊瑚 L2 开发自测（2026-12-16）

- **LIFE-ART-02 · 技术 `APPROVED_PARTIAL` 收口**：Lance 已批准 `3215def3` / `037c8ceb` / 公开 `89f61c96` 技术收口（`ENGINEERING_GATE=READY_TO_ADVANCE`，不启 LA02-R01）并授权推进 **TE-LIFE-ART-03**；明确保留独立 QA 新记 `OP-16` 陡崖垂向突跳 P2（`143/9,804 = 1.46%`、蓝吊峰 `13.36 m/s`、断崖鲱鱼 `3.61 m/s`）、残舱 G25/G26 水平预算更新 P3 观察项、QA-0 勘误与全部历史债务。
- **LA03 · 海草/海带/巨藻/脑珊瑚与盘珊瑚品质**：开发自测 `PASS_SCOPED`（锁定生产源码 `473df382`，独立 `--no-life-art-03` 可逆开关），仍 **OPEN 待独立 L2 QA 与 Lance 人工审美签收**。浅礁 206 丛海草换为带状弯曲 `Zostera/Posidonia` 簇与根锁单叶错相行波/弧长守恒着色（岩下掩埋 `50→0`，4 处采摘留白完整）；浅中水无气囊 `Laminaria` 与深水断崖 9 株带气囊 `Macrocystis` 巨藻分化并修复 `broad_frond` 行波（掩埋 `1→0`，`minTopToWaterlineM=1.506 m`）；消除脑珊瑚 `floor(world_point*0.5)` 中缝横切并升级各向同性 3D Gyroid 细密生物沟纹与 4 层盘珊瑚（脑/盘珊瑚岩下掩埋 `8→0 / 10→0`，解除 `PlateCoralShelves[1]` 穿刺，保护 12+20 株 TheRLab `BranchingCorals`）；启动一次性贴岩 `422` 射线，运行期逐帧植物物理查询增量 `= 0`。四窗 30 s 原画质配对实游（`nominal + AC_FULL + exit=0`）全过线（浅礁 ON `59.363 FPS / P95 19.609 ms` vs OFF `59.898 / 19.841`；断崖 ON `59.684 / 21.094` vs OFF `59.859 / 20.923`），原生 16/16 操作、7/7 隔离 `F5/F9`、两类离返、6 组合开关隔离及 19 真实档指纹全通；诚实披露浅礁 ON 4 帧等间隔长帧（`max 130.927 ms`）与 11 次中间/失败记录。
- **延续保留**：`OP-16` 垂向突跳 P2、`OP-13/14/15` 余项、章鱼回栖、海洋公共光学、`G30-GTM-COMMERCIAL-CAT-LICENSE` P0 商业发行阻断、`OP-25 / PERF-THERMAL-01`、`RENDER-JITTER-01`、`SEA-01-LIFECYCLE-EQUIV`、`ENG-12`（退出 `7 Texture RID`）、资源常驻 `PARTIAL` 及全部既有质量债原样保留。 [LIFE-ART-03 交接与原始证据](../handoff/TE-LIFE-ART-03_RESUME.md)

### LIFE-ART-03 独立 L2 定向 QA（2026-12-16 · 零生产改码验证 `473df382`）

- **G26-REEF-HABITAT-AV / REEF-OPTICS / WORLD-REEF（LA03 海底植物与珊瑚）**：独立 L2 QA `PARTIAL`（`ART_SAMPLE_GATE=PARTIAL`、`RESOURCE_RESIDENCE_GATE=PARTIAL`、`ENGINEERING_GATE=READY_TO_ADVANCE_RECOMMENDED`，仍 **OPEN 待 Lance 人工签收**）。206 海草、8 脑、10 盘、9 断崖巨藻真实绑定与 TheRLab 枝珊瑚保护核验通过，中心掩埋/悬空与全 8 角包络出水均 0（最小水线净空 `0.978–2.055 m`），4 采摘留白根中心侵入 0；真实流式分块卸载重挂（`streamedTilesUpgraded 25→30`）、6 组回退、16/16 原生控制、7/7 隔离 `F5/F9` 与 19 真实档保护全通。**独立登记非阻断 P2/元数据留项**：(1) `LICENSES.md` 仍记旧版 GLB/生成器哈希，须开发方后续受控补正（已证原创 CC0-1.0）；(2) 全对 3D AABB 检测仍有 20 对珊瑚重叠（含 `brain_0_vs_plate_1`）及陡坡 5 点边缘高差 `>0.35 m`；(3) 460 帧周期长帧在独立非对称路线上消失（证实与开发固定 3 航腿 `x≈39.0` 折返相关），3 固定机位 DC 差仅 `-2..+0`，但偶发 ON 尾帧（`90.806 ms`）受 Metal GPU timer `NA` 限制留待持续追踪。保留全部历史债务、LA02 `OP-16` P2、`RENDER-JITTER-01` P0 与猫商用许可 P0。 [独立报告](../handoff/evidence/life-art-03/qa/REVIEW.md)

### LIFE-ART-03 正式技术收口与 TE-OCEAN-ART-01 海面与水下仰视光学 L2 开发自测（2026-12-16）

- **LIFE-ART-03 · 正式技术 `APPROVED_PARTIAL` 收口**：研发总控核验通过 `TE-LIFE-ART-03-METADATA-CLOSURE`（`8848c1f2` / 公开 `0296d6c2`），`LICENSE_METADATA_GATE=PASS`、`ENGINEERING_GATE=READY_TO_ADVANCE`，不启 `LA03-R01`；保留全部历史门禁、四项总控勘误与非阻断 P2 风险项。
- **OA01 · 海面与水下仰视光学（V01/V02/V05）**：开发自测 `PASS_SCOPED`（锁定 `11f9ac060c4beb33ad23804d4b56cabf2d2fdda9`，仅改 `main.gd`、`world_loader.gd`、`coastal_ocean.gdshader`，支持独立 `--no-ocean-art-01` 回退），仍 **OPEN 待独立 L2 QA 与 Lance 人工审美签收**。O0 单变量消融证实 FSR2 `0.77` 非根因；已消除 V01/V02 奶牛白斑云块、浅水奶膜感、4:1 平行条纹、夜间 8-bit 量化环、近岩折射鬼影及 V05 油画白条/轮廓白边/16% 天空直漏，并经片段 ALU 快速路径实现四段正式实游零退化（海面 45 s ON `51.81 FPS / P95 25.028 ms` vs OFF `51.35 / 25.050`；浅礁 30 s ON `59.96 / P95 21.159 ms` vs OFF `59.96 / 21.161`）。V06 3/3 跨水线、V08 泊位航行 `13.90 m` 复登同艇、V09 雨夜 15 s、FFT 远镇暂停/返海恢复、6 组开关隔离、17/17 浅礁控制+隔离 `F5/F9`+LA03 离返及 19 真实档指纹全通。 [开发交接与证据](../handoff/TE-OCEAN-ART-01_RESUME.md)
- **OA01 诊断保留候选（仅诊断未改码）**：(1) **V07 岸浪/礁石飞溅/外海白浪**（`OUT-05` 保持 OPEN）建议立项独立 `OCEAN-ART-02`；(2) **V03/V04 水柱纵深与水下生物泛白**（`REEF-OPTICS` / `OP-14` 保持 OPEN：日间 `underwater_env` 环境光 `0.96` 偏高 + `20` 个 `StandardMaterial3D` 枝珊瑚未接光学 + 物种传输未统一）建议独立水柱提案。原样保留 `OP-11/14/16/17/25`、`RENDER-JITTER-01`（45 s 海面 ON/OFF 仍有 `2–3` 帧 `>100 ms` 宿主尾帧）、`ENG-12`、`SEA-01-LIFECYCLE-EQUIV` 及 `G30-GTM-COMMERCIAL-CAT-LICENSE` P0 发行阻断。

### 2026-12-17 · OA01 独立 L2 勘误，覆盖上次开发过线判断

- **OP-11 / OUT-05 / REEF-OPTICS** 保留候选、继续 OPEN。11f9ac06 的 OA01 OFF 在近远浪谷与颜色项不等价于前序 S2-B，回退契约 FAIL，建议仅申请局部补正。V02 更透，V01 柔滑、V05 大块亮暗、V07 白浪与飞溅、V06 水下沙色横带待审。返岸实际 LAND，未到目标 .65 m。未定为新增生产故障。
- **OP-25 / RENDER-JITTER-01** 维持既有严重度，当前性能阻断。海面 ON/OFF 原画质 P95 25.671/25.832 ms，开发与复验共十次 >100 ms 均在同类转身，未证归属于历史抖动。V09 独立短窗 P95 +.150 ms，请求后续 E01 审批。ENG-12、SEA-01-LIFECYCLE-EQUIV、LA03 同块重挂 PARTIAL、OP-14/16/17、章鱼、沉船及全部历史债不变。G30-GTM-COMMERCIAL-CAT-LICENSE 仍为 P0 发行阻断。工程、产品、生产 HOLD。[独立报告](../handoff/evidence/ocean-art-01-qa/REVIEW.md)

### 2026-12-17 · TE-OCEAN-ART-01-R01 回退契约定向补正（L2 开发）

- **OA01 回退契约（`ROLLBACK_EQUIVALENCE=PASS_SCOPED`）**：锁定生产源码 `26b08b63a9db1f0c3e27241d77d334912c94aa9d`，仅改 `godot/shaders/coastal_ocean.gdshader`（`+9/-7` 行）将 18 项未门控浪谷/浪冠/混色/雨夜底色参数收口至 `oa01_w`，12 组确定性边界反例证 `R01 OFF == 8848c1f2` 且 `R01 ON == 11f9ac06`（误差 `0.0`），`vertex()` 及 10 项冻结文件零改动；V01/V02/V05/V07/V09 三方视觉对照与 S2-B/G34-C 级联实测通过。仍待总控外审与后续独立定向 QA。
- **OP-25 / RENDER-JITTER-01 / 海面性能（`SURFACE_PERFORMANCE_GATE=FAIL`，维持 `ENGINEERING_GATE=HOLD`）**：M4 Metal 1080p Medium FSR2 `0.77` 全程 `nominal + AC_FULL` 三方 45 s 海面实测全部未达 `P95 ≤ 23.012 ms`：A（历史 `8848c1f2` 受控诊断绑定）`56.092 FPS / P95 23.300 ms / max 103.933 ms`；B（R01 OFF）`52.199 FPS / P95 25.061 ms / max 101.937 ms`；C（R01 ON）`52.213 FPS / P95 25.258 ms / max 118.351 ms`。三方均复现第 5 腿转向 `>100 ms` 尖峰，且合并着色器 B/C 较独立历史着色器 A 额外慢 `+1.76–1.96 ms` P95（GPU 分通道计时 `UNKNOWN`）。V06 3/3、V08 同艇复登 `13.86 m`、FFT 暂停 `0` / 恢复 `+62` 与 19 项真实存档保护通过；`shoreLoop` 复现 `0.9356 m > 0.65 m`（`LAND, gameExit=1`）原样保留。**不关闭** `RENDER-JITTER-01`、`ENG-12`、`SEA-01-LIFECYCLE-EQUIV`、`REEF-OPTICS`、`OUT-05`、`OP-*`、`G30-GTM-COMMERCIAL-CAT-LICENSE`（P0）及原 OA01 QA FAIL。[R01 交接与证据](../handoff/TE-OCEAN-ART-01-R01_RESUME.md)

### 2026-12-17 · TE-OCEAN-ART-01-R01 HOLD 状态独立定向 QA（L2 · 零生产改码验证 `26b08b63`）

- **回退与性能归因（`ROLLBACK_EQUIVALENCE=PASS_SCOPED` · `SURFACE_PERFORMANCE_GATE=FAIL` · `QA_STATUS=FAIL` · `ENGINEERING_GATE=HOLD`）**：直接读取原始 GLSL 源码复算 22 组端点误差 `0.0`；干净 G34-C OFF 短探针实证级联绑定正确（`gameExit=2` 定位为继承守卫 `g34c/independent_performance.gd:5` 仅认 `outer-off`，`G34C_OFF_PROBE_EXIT=PARTIAL`）。单进程 V01 固定机位 A/B/A 12.2 s 短诊断（100% `nominal + AC_FULL`、`loggerExit=0`）干净复现合并着色器 OFF 相对历史着色器 **`+2.0 ms` 均值 / `+2.3 ms` P95** 可逆开销（A1 `56.441 / 18.618` → B `50.695 / 20.946` → A2 `56.407 / 18.585 ms`，GPU 分通道仍 `UNKNOWN`），支持后续审批评估着色器路径拆分并与既有公共瓶颈（A 正式窗 `+0.288 ms` 与第 5 腿 `>100 ms` 转向尖峰）并行治理。
- **返岸分诊与全量留债（`SHORE_LOOP=FAIL`）**：ON（`0.9362 m`）与 OFF（`0.9359 m`）同型证实两项失败均为既有诊断路线与世界实体不匹配——5 s 入水点海床 `CoastalTerrainCollider` `-0.915/-0.911 m` 高于 `-1.35 m` 下潜目标，且 `(4.5, 2.2)` 位于 `A02RockCollider_berm_anchor_n1` 内部（`y=1.956 m`），非 OA01/R01 回归。19 项真实存档 100% 未变；**原样保留全部历史 FAIL 与既有 P0/P1/P2 质量债**（`RENDER-JITTER-01` P0、`ENG-12`、`OP-25`、`SEA-01-LIFECYCLE-EQUIV`、猫商用许可 P0 等）。[独立报告](../handoff/evidence/ocean-art-01-r01-qa/report.md)

### 2026-12-17 · TE-OCEAN-ART-01-R02 海洋着色器执行效率定向攻坚（L2 开发第一阶段）

- **着色器编译期专门化（`VARIANT_SPECIALIZATION_GATE=PASS_SCOPED` · `R1_SHORT_ATTRIBUTION_GATE=PASS`）**：锁定受测生产源码 `1f0ebac9226e87ed2738f9582195a9c8bff5e37c`（仅改 `coastal_ocean_common.gdshaderinc` / `coastal_ocean.gdshader` / `coastal_ocean_oa01.gdshader` / `world_loader.gd`，`vertex()` 与冻结系统零改动）。OFF 绑定独立历史等价编译路径（22/22 误差 `0.0`，V01 短窗 `O−H = -0.203/-0.471 ms`），ON 精简 `-26.7%`（V01 短窗 `N vs avg(C1,C2) = -0.716 mean / -0.843(fl)/-0.841(nr) ms P95 / +1.874 FPS`）。7 机位对照与 2 短片零退化，V06/V08/FFT/LA01-03/F5-F9（`reef-on` 窗后 16/16）/19 真实档全通。
- **私有夹具修正（`R3_FIXED_FIXTURE_SHORE_LOOP_GATE=PASS_SCOPED` · `R3_G34C_OFF_PROBE_GATE=PASS`）**：零改动生产地形/碰撞、严守 `-1.35 m / 0.65 m / 14.0 s` 判据，私用预检沙滩路线 `(3.0, 9.5)` ON/OFF 返岸均 PASS（`0.5487 / 0.5486 m`，`LAND`），干净 G34-C OFF 短探针 `exit=0/0`；历史 `(4.5, 2.2)` `LEGACY_SHORE_LOOP_GATE=FAIL` 原样保留。
- **OP-25 / RENDER-JITTER-01 / 正式性能（`SURFACE_PERFORMANCE_GATE=FAIL` · `ENGINEERING_GATE=HOLD`）**：四段正式窗全 `nominal + AC_FULL`、`exit=0/0`——**Surface ON `53.058 FPS / P95 24.455 ms / max 139.758 ms`（FAIL，较 R01 ON `-0.803 ms`）**、**Surface OFF `55.550 FPS / P95 23.375 ms / max 129.105 ms`（FAIL，较 R01 合并 OFF `-1.686 ms` 并追平历史 `8848c1f2` `23.300 ms`）**、Reef ON `59.837 / 19.913 ms`（PASS）、Reef OFF `59.999 / 19.864 ms`（PASS），可选 V09 15 s 筛查 `51.873 / 20.677 ms`（不替代 E01 10 min）。两段海面仍超 `23.012 ms` 绝对门槛且共现第 5 航腿 `>100 ms` 转向尖峰，**不关闭** `RENDER-JITTER-01` P0、`OP-11/14/16/17/25`、`OUT-05`、`REEF-OPTICS`、`ENG-12`、`PERF-THERMAL-01`、`SEA-01-LIFECYCLE-EQUIV`、`G30-GTM-COMMERCIAL-CAT-LICENSE` P0 及原 OA01 `QA_STATUS=FAIL`。[R02 交接与证据](../handoff/TE-OCEAN-ART-01-R02_RESUME.md)

### 2026-12-17 · TE-OCEAN-ART-01-R02 HOLD 状态独立定向 QA（L2 · 零生产改码验证 `1f0ebac9`）

- **变体专门化与光学边界独立复核（`R02_VARIANT_SUBITEM_QA_STATUS=PASS_SCOPED` · `QA_STATUS=FAIL` · `ENGINEERING_GATE=HOLD`）**：独立预处理核验 OFF 全 9 函数与 `8848c1f2` 归一化 100% 一致、`vertex()` 逐字节一致、`oa01_optics_weight/s2b_optics_weight` 零加载后非端点写入、`a01_art_weight` 三天气非二值（实测 `1.0/0.30/0.0`）、`town` 单海面材质 `CoastalOceanA7`；登记两项非阻断 P3/Shader 边界留记：(1) `eval_oa01_sky_reflection` 的 `sky_storm_w` 分支在精确 `==0.999` 处存在轻微非完备划分（线性差 `0.000793`）；(2) R02 ON 将 `ripples`（`filter_linear_mipmap`）隐式 LOD 采样移入 `!full_submerged` 与 `detail>0.0001||a03_hull_collar>0.001` 非一致分支，按规范属边界 2×2 quad 隐式导数风险（实机未见可见伪影，因边界权重 `<=0.001`）。GPU 指令数与 Metal 分通道计时继续登记 `UNKNOWN`。
- **短窗收益、近相位视觉、夹具与跨变体隔离存档**：同进程固定 V01 `C1/N/C2`（14/14 `nominal/AC_FULL`、`exit=0/0`）独立复验 `N vs avg(C1,C2) = -0.862 ms 均值 / -1.178 ms P95（fl/NR 同值）/ +2.017 FPS`；近相位 `0.059–0.092 s` 对照消除开发 `V05` 8.28 s 失同步疑点（`MAD 39.524 → 8.577/255`，2 张新代表图零试用猫）；`(3.0, 9.5)` ON/OFF 返岸独立 PASS（`0.5493/0.5551 m`），历史 `(4.5, 2.2)` `LEGACY_SHORE_LOOP_GATE=FAIL` 原样保留；ON 存 → OFF 读非空隔离档（`schemaVersion=2.1.0, townStory=g33b`）与 19 真实档指纹（`1cef8283...`）全通。**全部既有阻断与质量债继续 OPEN**：`SURFACE_PERFORMANCE_GATE=FAIL`、`RENDER-JITTER-01` P0、`PERF-THERMAL-01`、`ENG-12`（本次退出亦见 7 Texture RID / 5 ObjectDB 警告）、`SEA-01-LIFECYCLE-EQUIV`、`OUT-05`、`REEF-OPTICS`、`OP-11/14/16/17/25`、`G30-GTM-COMMERCIAL-CAT-LICENSE` P0 及原 OA01 `QA_STATUS=FAIL`。[独立 QA 报告](../handoff/evidence/ocean-art-01-r02-qa/report.md)

### 2026-12-17 · R01/R02 子项正式收口与 TE-PERF-RENDER-01 公共渲染预算与转向卡顿治理（L2 开发第一阶段）

- **前序正式收口同步**：研发总控完成 R02 最终 GitHub 外审，**R01 回退契约**与 **R02 着色器编译期专门化子项**正式 `APPROVED_SCOPED` 收口，保留 `1f0ebac9` 全部已证成果，不启 `OA01-R03`；OA01 整体 `QA_STATUS=FAIL` 与 `LEGACY_SHORE_LOOP_GATE=FAIL` 继续永久保留。
- **新增登记 · `RENDER-TURN-SPIKE-01`（当前阶段 P1 阻断 · `OPEN` · 关联但不等同于历史 `RENDER-JITTER-01` P0）**：第 5/9/13 航腿折返 `yaw ≈ -135°~-140°`、`feet ≈ [19.0, -0.4, 7.2]` 每圈稳定复现 `80–146 ms` 单帧长帧（本轮正式 `surface_on` `135.383 / 145.638 / 115.914 ms`、`surface_off` `119.277 ms`、`surface_oa_off` `129.960 ms`，次帧同视角即回落 `19–24 ms`）。P0 与双类消融已证伪非 GDScript（`0.02 ms`）、非物理（`0.5 ms`）、非分块/室内挂载（`0`）、非 QA 输入振荡、非 OA01 着色器、非远镇裁除、非单一 SDFGI（`sdfgi_off_diag` 仍 `71.72 ms`）；Metal GPU 计时 `UNKNOWN`。标记 `SCOPE_EXPANSION_REQUIRED` 申请 L3（Metal GPU trace + `SpaceBudget` Embree 遮挡 + `cottage_a87_phase1.glb` 1.08M 面室内未分级 LOD 排查）。**严禁将本条等同或用于关闭/降级历史 `RENDER-JITTER-01` P0（相邻帧交替视角，继续 `OPEN/INTERMITTENT`）。**
- **公共海面渲染预算进展（锁定源码 `cba49922210124209b7a5b0041650c387b8e87c7` · `ENGINEERING_GATE=HOLD`）**：新增独立可逆开关 `--no-perf-render-01`（分项 `--no-perf-render-01-vis` / `--no-perf-render-01-gi`），在不降画质、不关 SDFGI、不改冻结系统前提下：(1) 裁除近海私湾被岬角完全遮挡的 230 m 外盐风镇与水上深海海床（`max_y <= -4.5 m`）/露头阴影（带物理滞回）；(2) 纠正小屋 251 个非结构软装/饰品与 1,585 个 `OutdoorsA8` 草木散布的误标 `GI_MODE_STATIC` → `GI_MODE_DYNAMIC`。独立进程正式 45 s 海面 `PERF ON + OA01 ON` 达 `55.187 FPS / P95 23.037(fl&nr) ms`（较同批 OFF `24.406/24.423 ms` 降 `-1.369/-1.386 ms`，较 R02 `24.455 ms` 降 `-1.418 ms`，但仍超 `23.012 ms` `+0.025 ms` → **`SURFACE_PERFORMANCE_GATE=FAIL`**）；`PERF ON + OA01 OFF` 持续达 `57.827 FPS / P95 22.137(fl) 22.139(nr) ms`（持续过线 `-0.875 ms`，2 帧 `>100 ms` 转向 FAIL）；浅礁 30 s（`59.832 / 19.786 ms`，17/17 保护 + 隔离 F5/F9）、雨夜 30 s（`52.411 / 20.473 ms / max 24.025 ms`，非 E01 10 min）、`(3.0, 9.5)` 返岸、V08 小艇/`dry_hull`、FFT 暂停恢复及 19 真实档指纹全部 PASS。**全部既有质量债与发行阻断原样保留**：`RENDER-JITTER-01` P0、`PERF-THERMAL-01 / OP-25`、`ENG-12`（退出 7 Texture RID / 5–10 ObjectDB）、`SEA-01-LIFECYCLE-EQUIV`、`OUT-05`、`REEF-OPTICS`、`OP-11/14/16/17/25`、`G30-GTM-COMMERCIAL-CAT-LICENSE` P0 及原 OA01 `QA_STATUS=FAIL`。[PERF-RENDER-01 交接与证据](../handoff/TE-PERF-RENDER-01_RESUME.md)

### 2026-12-17 · TE-PERF-RENDER-01 HOLD 状态独立 L2 定向 QA 复验与勘误（零生产改动验证 `cba49922`）

- **新增登记 · `PERF-VIS-CULL-01`（P1 阻断 · `OPEN` · 归 WORLD/PERF · 来源：独立 QA · 锁定 `cba49922`）**：`world_loader.gd:1837-1881` 将离岸远镇裁剪套用于整个 `x>=11.5, z>=-16.0` 半平面且未校海拔/视线，实机近相位第一人称实拍 `(55.0, 1.85, -14.0)`（`dt=0.185 s`）与 `(28.0, 1.85, -15.5)`（`dt=0.193 s`）证实 `VIS=ON` 将地平线可见的盐风镇屋顶群（`23` 建筑 + 咖啡馆/杂货铺）、整个 `NorthHeadlandUpland` 山体与岬角橄榄树整片裁除，留空中悬空道路线并在跨 `z=-22` 时整片弹出。证据：`handoff/evidence/perf-render-01-qa/media/qa_vis_offshore_to_town_vis_{off,on}.jpg`、`visibility-and-rollback.json`。处置建议：VIS 分项 **`REVERT_RECOMMENDED`**（QA 未改动生产）。
- **新增登记 · `PERF-VIS-G21-01`（P1 阻断 · `OPEN` · 归 ECO/PERF · 来源：独立 QA · 锁定 `cba49922`）**：`coast_world_stream.gd:356-360` 将 `_above_water_far` 下调至 `wl+0.12`（`0.154 m`），`_apply_tile_visibility:390` 无差别隐藏全部 `35–36` 块 `G21Life`（不限深海）并关闭 `28–33` 露头阴影。实机浅水浮游近相位对照 `(39.5, 0.35, 11.0)`（`dt=0.183 s`, `MAD=20.165/255`）证实清澈浅水折射下 2 只活体招潮蟹（`tile (0,1)`）凭空消失，且 `wl+0.05..0.12` 滞回带落入波浪上下起伏区间。证据：`handoff/evidence/perf-render-01-qa/media/qa_vis_shallow_refract_vis_{off,on}.jpg`、`visibility-and-rollback.json`。处置建议：VIS 分项 **`REVERT_RECOMMENDED`**。
- **新增登记 · `PERF-GI-OCCLUSION-01`（P1 阻断 · `OPEN` · 归 ART/PERF · 来源：独立 QA · 锁定 `cba49922`）**：`asset_library.gd:249-254` 与 `world_loader.gd:996,1022` 的 `GI_MODE_STATIC→DYNAMIC` 批改误筛 `5` 个 `A85 | retained Sash` 窗框、整套壁炉火膛/过梁/石饰/炉膛砖、2 段厨房台面及 `OutdoorsA8` `153` 个岩块/石阶实例（实际 `251` 网格/`616,975` 面 + `12` MultiMesh/`1,587` 实例）。独立启动级真实室内（`is_player_indoors=true`, 95–130 帧）对照证实 SDFGI 遮挡丢失致雨夜壁炉亮度 `+124%`（`meanLum 26.18→58.63`, `MAD 31.36/255`）、日间 `+31%`、卧室 `+57%`；而固定 `VIS=ON` 三进程启动级括号仅测得 GI 单项 `-0.083 ms` mean / `-0.403(fl) -0.413(nr) ms` P95（漂移 `-0.134/-0.076 ms`）。另记静态生命周期留项 `world_loader.clear_world()` 未清 `library._perf_gi_demoted_meshes`（同世界 F5/F9 保持 `251/251` 有效）。证据：`handoff/evidence/perf-render-01-qa/media/qa_indoor_hearth_{day,rain_night}_gi_{off,on}.jpg`、`gi-audit-and-attribution.json`。处置建议：GI 分项 **`REVERT_RECOMMENDED`**。
- **勘误与 L3 前置记录（`RENDER-TURN-SPIKE-01` 仍 P1 `OPEN`）**：勘误 `ablation.gd` `drawWaitMs` 仅为墙钟残差（非 GPU 实测），Metal GPU 计时与转向尖峰具体通道根因仍 `UNKNOWN/SUSPECTED`（未排除 CPU/提交/同步）；本机未装 `/Applications/Xcode.app`（`xctrace` 退出 `1`，`/usr/bin/sample` 可用），L3 未获授权未实施。**全部既有历史债、猫商用许可 P0、OA01 整体 `FAIL` 与 `LEGACY_SHORE_LOOP_GATE=FAIL` 原样保留。** [独立 QA 报告](../handoff/evidence/perf-render-01-qa/report.md)

### 2026-12-17 · TE-PERF-RENDER-01-ROLLBACK VIS / GI 双项受控撤回（L2 开发第一阶段 · 锁定 `b58ff448`）

- **`PERF-VIS-CULL-01` / `PERF-VIS-G21-01` / `PERF-GI-OCCLUSION-01`（P1 · `FIXED_PENDING_INDEPENDENT_QA`，不自行关闭）**：对锁定失败候选 `cba49922` 仅针对 5 个生产脚本（`asset_library.gd` / `coast_world_stream.gd` / `main.gd` / `reef_water.gd` / `world_loader.gd`，`+10/-87`）执行安全反向补丁并锁定新生产源码 **`b58ff448c307ac7fa614f312c768b80d82def9f4`**，`godot/` Git 树哈希 `dd938212d912b6078f36865830dc282142431ffd`（474/474 Blob）与前序 R02 `1f0ebac9` 完全一致、0 未跟踪文件、0 残留 `perf_render_01` 符号。单进程受监督默认生产自测（1/1 有效进程、0 补跑、0 正式窗重跑、10/10 `nominal + AC_FULL`、`loggerExit=0`，诚实披露原 `gameExit=1` 源于脚本两项硬编码常量并已离线复算）实证：RB-A 离岸 `(55,1.85,-14)` / `(28,1.85,-15.5)` 与跨原 `z=-22` 全程 `farTownCull=false`、`townUplandVisible=true`、`23/23` 建筑与全部 `SpaceBudget` 可见（同时保留小屋室内原 S2-A 预算）；RB-B 浅水 `(39.5,0.35,11)` 恢复 `aboveWaterFar=false`、`nearMeshShadowOn=28`、`nearG21Visible=35/35`、活体招潮蟹 `5/5` 可见（同时保留 `wl+1.80` 原 G20.1 深海预算）；RB-C SDFGI 保持启用、20/20 原误筛关键遮挡件（窗框/壁炉火膛/灯罩/台面）与 12/12 `OutdoorsA8` MultiMesh（含 153 岩块/石阶）恢复 `GI_MODE_STATIC`、保留 105 处历史合法 `DYNAMIC`，真实室内日间 100 帧 `meanLum 66.94 vs QA GI_OFF 67.14 (-0.3%, MAD 2.538/255)`、雨夜 130 帧 `26.27 vs 26.20 (+0.3%, MAD 1.475/255)`；RB-D 19 项真实存档聚合指纹不变（`1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412`）、隔离 C 槽 `F5/F9` 稳定（`324/105/12` 不变）、R02 `(3.0, 9.5)` 返岸 PASS（`0.5542 m <= 0.65 m`）、R02 默认 ON 着色器与 FFT 完好。须待独立 QA 复验且总控批准后方可 `CLOSED_VERIFIED_SCOPED`。
- **GI 生命周期风险与 S2-A 耦合移除范围**：反向补丁已从生产源码彻底移除 `asset_library._perf_gi_demoted_meshes` 引用容器与 `reef_water/coast_world_stream` 对 `--no-s2a-energy-opt` 的非对称 VIS 耦合；**不宣称其他资源常驻问题已解决**（`ENG-12` 与 `RESOURCE_RESIDENCE_GATE=PARTIAL` 继续保留）。
- **永久留档与阻断不变**：`RENDER-TURN-SPIKE-01`（P1 `OPEN / UNKNOWN`，旧开发过强非 CPU/GDScript 归因已被 QA-0 勘误覆盖，`drawWaitMs` 仅墙钟残差，不删历史记录）与 `RENDER-JITTER-01`（P0 `OPEN / INTERMITTENT`）继续严格分账；原 `PERF-RENDER-01` `QA_STATUS=FAIL`（正式 OA01 ON P95 `23.037 ms > 23.012 ms`、`max 145.638 ms`、3 帧 `>100 ms`）永久留档，`24.406 ms` 仅系同批 `PERF OFF` 历史参照（不宣称新 SHA `b58ff448` 已实测此值），撤回后正式性能未重测、继承阻断且不沿用候选 ON 正式成绩；`LONG_THERMAL_E01_10MIN_GATE=NOT_RUN`、`RESOURCE_RESIDENCE_GATE=PARTIAL`、历史 OA01 `FAIL`、`LEGACY_SHORE_LOOP_GATE=FAIL`、R01/R02 `APPROVED_SCOPED`、`G30-GTM-COMMERCIAL-CAT-LICENSE` P0 及全部历史质量债保持不变；`ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE=HOLD`、`LANCE_ART_SIGNOFF=NOT_RUN`、`L3_AUTHORIZED=false`。 [撤回交接与证据](../handoff/TE-PERF-RENDER-01-ROLLBACK_RESUME.md)

### 2026-12-17 · TE-PERF-RENDER-01-ROLLBACK 独立 L2 定向 QA 复验与勘误（零生产改动验证 `b58ff448`）

- **`PERF-VIS-CULL-01` / `PERF-VIS-G21-01` / `PERF-GI-OCCLUSION-01`（维持 `FIXED_PENDING_INDEPENDENT_QA`，独立 QA 分别建议 `CLOSED_VERIFIED_SCOPED_RECOMMENDED`，不自行关闭）**：干净独立 Antigravity Gemini 4 Neon (Medium) 会话（已披露与开发同模型家族局限），`1/1` 受监督默认生产进程（`0/1` 补跑、`0` 正式窗重跑、`nominal+AC_FULL`、`loggerExit=0`，诚实保留原始 `gameExit=1` 源于 Godot GLTF 导入器将 104 个含 `.` 节点名规范化为 `_`，333/333 非点号节点 `0` 失配）。**QA-0** 核实本地 `godot/` 474/474 Blob 与公开 `godot/` 467/467 Blob 均与 R02 一致，保留开发原始两项 `false`/`gameExit=1` 及拒收记录并追加 4 项勘误（纠正开发 GI 分类与 `cottage_glb_root` 少 4 网格归因——实为 `_setup_cottage_doors` reparent 4 个前门视觉网格至 `cottage_front_door_Hinge`；核实 `RESUME` vs `verification-summary.json` 的 quality=92/84 重编码 MAD 差异）。**QA-A** 离岸与跨 `z=-22` 盐风镇 `23/23`、山体与屏幕视锥可见恢复并保留室内 S2-A 预算（`PASS_SCOPED`）；**QA-B** 干净浮游 `(39.5,0.44,11)` 恢复 `G21Life`/活体螃蟹（树+视锥+实拍）/Near 阴影并保留 `wl+1.80` 预算（`PASS_SCOPED`，注明 `tile (0,1)` `seagrassVisibleInTree=false` 不泛化）；**QA-C** 合并 `437/437 (328/105/4)` + 21/21 关键遮挡件（含全部 5 个 `A85 retained Sash`）+ 12/12 `OutdoorsA8` 全 `STATIC`，SDFGI 启用，真实室内日间 `66.87 vs 67.14 (-0.4%, MAD 2.793)` / 雨夜 `26.26 vs 26.20 (+0.2%, MAD 1.411)`（`PASS_SCOPED`，未测其他房间）；**QA-D** 19 真实档指纹不变（`1cef8283...`），隔离 C 槽真实 `F5`→原生移动转向 `4.037 m / 35.29°`→`F9` 恢复误差 `0.0 m / 0.0°` 且前后实采 GI 不变（`PASS_SCOPED`）。全部历史 FAIL/债务不变，整体 **`HOLD`**，待总控最终外审与 Lance 审批。 [独立 QA 报告](../handoff/evidence/perf-render-01-rollback-qa/report.md)

### 2026-12-17 · ROLLBACK 正式批准收口同步与 TE-PERF-RENDER-02-DIAGNOSTIC 有界 L3 诊断（零生产改动 · 锁定 `b58ff448`）

- **前序 ROLLBACK 正式收口同步（`APPROVED_SCOPED`）**：研发总控二次实际 GitHub 外审通过且 Lance 已批准；**`PERF-VIS-CULL-01`、`PERF-VIS-G21-01`、`PERF-GI-OCCLUSION-01`** 均正式更新为 **`CLOSED_VERIFIED_SCOPED`**（仅限本轮已证范围；永久保留原始 QA `false`、`gameExit=1`、333/437 精确身份匹配与 104 个 `.`→`_` 节点未逐项匹配的限制，不改写为原始运行全 PASS，不启动 `ROLLBACK-R01`）。
- **新增 QA 工具规范勘误（仅追加勘误，不改历史脚本）**：后续 GLTF 名称规范化工具必须检测规范化后命名冲突、验证父节点归属与加载时材质语义，不得依赖总数或动态发光常量证明节点身份。
- **`RENDER-TURN-SPIKE-01`（P1 阻断 · `OPEN` · `TURN_REPRODUCTION=OBSERVED` · `ROOT_CAUSE_STATUS=SUSPECTED` · 锁定 `b58ff448`）**：在唯一受监督默认生产进程（`1/1` 有效进程 `gamePid=94464 / gameExit=0 / loggerExit=0 / 8/8 nominal+AC_FULL`，另保留 `1/1` 启动前语法错 0 帧补跑 `gamePid=94411`；19 真实档指纹不变 `1cef8283...`；0 生产改动、0 正式窗重跑、0 系统消融）的 16.504 s 原路线短窗（844 帧，仅诊断 `mean 19.554 / P95 25.226 ms`）中，于 Leg 5 `f=594`（`yaw=-135.43°`, `feet=[18.956,-0.517,7.183]`, 紧接 `f=593` `dc` 骤增 `1,735→2,447`）复现 **`108.871 ms`**（次帧 `f=595` 回落 `28.161 ms`）。四时间戳精确分解证明 `sceneProcSpanMs=1.088 ms`、`physSpanSumMs=1.092 ms`（7 追赶步）、`procEndToPfMs=107.754 ms`（99.0%）、`rCpuMs` 跳升 3.9×（`1.220→4.810 ms`）、分块/室内挂卸 `0`（正对照 `f=477` 测得 `sceneProcSpanMs=36.391 ms` 证实探针有效）。三点时钟桥接（漂移 `-0.011 / +0.005 ms`）精确覆盖 `f=594` 的 3 s `/usr/bin/sample`（直行扰动仅 `+0.172 ms`，`DIAGNOSTIC_CONTAMINATION_SUSPECTED=false`）证实：Godot 在 `com.apple.main-thread` 单线程渲染（`86.7%`，无独立 RenderThread），主线程 `996/1,295`（`76.9%`）阻塞于 `IOSurfaceSharedEvent waitUntilSignaledValue`（`662`）、`CAMetalLayer nextDrawable`（`276`）与 `_MTLCommandBuffer waitUntilCompleted`（`58`），驱动提交 `IOGPUCommandQueueSubmitCommandBuffers` `71` 样本，`WorkerThread 0..9` `99.63%` 空闲（活跃 `37/12,950`），`MTLCompiler` `0` 命中，Metal GPU 计时仍 `UNKNOWN`。提出唯一优先单变量候选 `DIAG-CAND-01`（`WorldSun` 4 级联 CSM 纯诊断 A/B/A 隔离，未执行）及 Xcode 磁盘成本评估（35–36 GiB 可用盘 vs 15–30 GiB 瞬时需求）。
- **严格分账与全部保留阻断**：**`RENDER-JITTER-01` 维持 P0 `OPEN / INTERMITTENT`（绝不混同、降级或关闭）**；`POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL`、历史 OA01/PERF-RENDER-01 FAIL（`23.037 ms > 23.012 ms`, `max 145.638 ms`, 同批 OFF `24.406 ms` 仅历史参照）、`LEGACY_SHORE_LOOP_GATE=FAIL`、R01/R02 `APPROVED_SCOPED`、长期热 `NOT_RUN`、`RESOURCE_RESIDENCE_GATE=PARTIAL`、`ENG-12`（D1 退出仍见 7 Texture RID / 5 ObjectDB）、`OP-01..25` 及 `G30-GTM-COMMERCIAL-CAT-LICENSE` P0 发行阻断原样保留；整体 **`ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE = HOLD`、`LANCE_ART_SIGNOFF=NOT_RUN`**。 [L3 有界诊断接力与报告](../handoff/TE-PERF-RENDER-02-DIAGNOSTIC_RESUME.md)

### 2026-12-18 · TE-PERF-RENDER-02-DIAGNOSTIC 批准收口同步与 TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC 单变量诊断（零生产改动 · 锁定 `b58ff448`）

- **前序裁决正式同步**：`TE-PERF-RENDER-02-DIAGNOSTIC = APPROVED_PARTIAL`（研发总控终审通过、Lance 已批准；保留原独立离线 QA `PARTIAL`、D0/D1/D2 授权 `EXHAUSTED` 与全部四项勘误，不启动 `DIAGNOSTIC-R01`）；`TE-PERF-RENDER-01-ROLLBACK = APPROVED_SCOPED`（三项 P1 `PERF-VIS-CULL-01`/`PERF-VIS-G21-01`/`PERF-GI-OCCLUSION-01` 维持 `CLOSED_VERIFIED_SCOPED`，保留原始限制，不启动 `ROLLBACK-R01`）。
- **`RENDER-TURN-SPIKE-01` · `DIAG-CAND-01`（`WorldSun.shadow_enabled` 单变量 C1 ON → T OFF → C2 ON · 仍 P1 `OPEN` / `SUSPECTED` · 严格预注册裁决 `INCONCLUSIVE`）**：零生产改动、零 profiler/`sample`/`xctrace`、单进程严格热监督一次完成（`1/1` 有效进程 `gamePid=99768 / gameExit=0 / loggerExit=0 / 21/21 nominal+AC_FULL / 105 s <= 180 s`、`0/1` 补跑、19 路径真实档前后 SHA 不变 `1cef8283...`、预注册协议 SHA `583aca26...` 不可篡改）。逐帧校验 `TOGGLE_INTEGRITY=PASS`（`C1 871/871 true`、`T 900/900 false`、`C2 867/867 true`）、`SHADOW_RESTORATION_GATE=PASS`、`PROTECTION_GATE=PASS`、`C1↔C2` Leg 4 直行漂移 `0.402 ms <= 0.5 ms`（`19.590 vs 19.188 ms`）。主事件窗 `[tTurn, tTurn+800 ms]` 峰值：**`C1 = 126.229 ms`**（`yaw=-135.40°`, `dc=2,171`）、**`T = 123.048 ms`**（`yaw=-134.82°`, `dc=1,075` `-50.5%`, `tris=918,631` `-54.0%`, `306/306` 分块零挂载）、**`C2 = 57.407 ms`**（`yaw=-134.70°`, `dc=2,112`）。因 `C2 < 80 ms` 低于预注册双控制门槛且 `C1` 在 `wMs=8945.9..9126.3 ms` 发生 11 块远端分块挂载（`295→306`），严格按预注册规则判 `ABA_PROTOCOL_VALIDITY=PARTIAL`、`ABA_CONTROL_REPRODUCTION=PARTIAL`、**`DIRECTIONAL_SHADOW_HYPOTHESIS=INCONCLUSIVE`**（禁止补刷）；同时直接实测表明关闭方向光阴影（仅诊断，绝不作为生产修复）后 `T` 仍于完全相同折返点触发 `123.048 ms` 长帧，单纯方向光阴影修复不足以消除尖峰。Metal GPU timer `0.0`（`GPU_CHANNEL_TIMING=UNKNOWN`），本轮授权 `EXHAUSTED`，建议冻结公共性能集中治理并提交 Lance 决定是否批准猫/海品质范围例外。
- **必须继承阻断不变**：`RENDER-JITTER-01` P0 `OPEN / INTERMITTENT`（严格分账）、`POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL`、`HISTORICAL_PERF_RENDER_01_QA_STATUS=FAIL`、`TURN_SPIKE_SUBGATE=FAIL`、历史 OA01 FAIL、`LEGACY_SHORE_LOOP_GATE=FAIL`、R01/R02 `APPROVED_SCOPED`、长期热 `NOT_RUN`、资源常驻 `PARTIAL`、`ENG-12`（E1 退出仍见 7 Texture RID / 5 ObjectDB）、`OP-01..25`、`G30-GTM-COMMERCIAL-CAT-LICENSE` P0 及整体 **`ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE = HOLD`、`LANCE_ART_SIGNOFF=NOT_RUN`** 原样保留。 [TE-PERF-RENDER-03 诊断交接与证据](../handoff/TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC_RESUME.md)

### 2026-12-18 · TE-PERF-RENDER-02-DIAGNOSTIC 独立离线证据 QA 复核与勘误（零运行 / 零生产改动 · 锁定 `b58ff448`）

- **`RENDER-TURN-SPIKE-01`（继续 P1 `OPEN` · `TURN_REPRODUCTION=OBSERVED` · `GPU_CHANNEL_TIMING=UNKNOWN` · `ROOT_CAUSE_STATUS=SUSPECTED`，禁止 `CONFIRMED`）**：总控第一次外审 `ACCEPTED_PARTIAL / READY_FOR_OFFLINE_QA` 后，干净独立离线 QA 会话（Antigravity Gemini 4 Neon High，0 Godot / 0 sample / 0 xctrace / 0 生产与历史改动）给出 `SOURCE_PROTECTION_QA=PASS_SCOPED`、`FRAME_RECOMPUTE_QA=PASS_SCOPED`、`CLOCK_ALIGNMENT_QA=PARTIAL`、`PROBE_SEMANTICS_QA=PARTIAL`、`STACK_EVIDENCE_QA=PARTIAL`、`CSM_PROPOSAL_REVIEW=PARTIAL`、`DIAGNOSTIC_INDEPENDENT_QA_STATUS=PARTIAL`。直接从原始 gzip 复算确认 844 帧、`16.503726 s`、`P95 fl/NR 25.226/25.227 ms`、`f=594` `108.871 ms`、主线程三处互斥等待 `996/1,295 (76.91%)`、驱动提交 `71` 与 `0` 编译命中，同时正式登记勘误：(1) `f=0` 非完整起点、偶数 P50 真中位数 `19.073` / floor `19.070` vs 上中位数 `19.076`、FPS `51.140` vs `51.139`；(2) `diag_turn_spike.gd` 中 `drawSyncOtherResidualMs` 公式因 `process_frame` 先于 `_process` 导致 842/843 帧归零，修正非 `_process`/非 `_physics_process` 残差为 `106.662 ms`（仍非 GPU 独占计时），且记录 `i` 的 `yaw`/`dc`/`renderCpuMs` 存在跨帧偏移、内部采样扰动子集非严格可比；(3) `/usr/bin/sample` 实为 `35` 条目 / `27` 个独立 OS 线程 ID（非 35/28 物理线程），worker `12,902` 与 `118` 互斥等待嵌套 `112` 个不可相加，`SpaceBudget` 8 区实为 `2,503` 遮挡 / `60,115` 阴影三角（非 `2,493 / 59,815`），`481/1.08M` 属资产/子树总量非当帧 CSM 提交；(4) 审核并收紧唯一候选 `DIAG-CAND-01`（仅 `WorldSun.shadow_enabled` 单变量、完整 16.5 s 原路线、排除转换期、双控制 `>=80 ms` 且 `T<50 ms` 并双侧降 `>=50%`、`INCONCLUSIVE` 禁补刷，仅审查未执行）。
- **已关闭与保留项零变更**：ROLLBACK 三项已关闭 P1（`PERF-VIS-CULL-01`/`PERF-VIS-G21-01`/`PERF-GI-OCCLUSION-01`）维持 `CLOSED_VERIFIED_SCOPED` 不重启；`RENDER-JITTER-01` P0 `OPEN/INTERMITTENT`、`POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL`、历史 OA01/PERF-RENDER-01 FAIL、`TURN_SPIKE_SUBGATE=FAIL`、长期热 `NOT_RUN`、`RESOURCE_RESIDENCE_GATE=PARTIAL`、`ENG-12`、`OP-01..25`、猫商业许可 P0 与整体 **`HOLD`** 全部原样保留。 [独立离线 QA 报告](../handoff/evidence/perf-render-02-diagnostic-qa/report.md)

### 2026-12-18 · TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC 独立离线证据 QA 复核与冻结建议（零运行 / 零生产改动 · 锁定 `b58ff448`）

- **`RENDER-TURN-SPIKE-01`（继续 P1 `OPEN` · `DIRECTIONAL_SHADOW_HYPOTHESIS=INCONCLUSIVE` · `ROOT_CAUSE_STATUS=SUSPECTED` · `GPU_CHANNEL_TIMING=UNKNOWN`）**：研发总控第一次外审 `ACCEPTED_PARTIAL / READY_FOR_OFFLINE_QA` 后，独立离线 QA（Antigravity Gemini 4 Neon Medium，0 Godot/sample/xctrace/生产与历史改动）给出 `SUN_SHADOW_DIAGNOSTIC_EXECUTION_QA=PASS_SCOPED`、`RAW_ABA_RECOMPUTE_QA=PASS_SCOPED`、`ABA_PROTOCOL_VALIDITY_QA=PARTIAL`、`ABA_CONTROL_REPRODUCTION_QA=PARTIAL`、`TOGGLE_INTEGRITY_QA=PASS_SCOPED`、`SHADOW_RESTORATION_QA=PASS_SCOPED`、`PROTECTION_QA=PASS_SCOPED`、`ATTRIBUTION_BOUNDARY_QA=PASS_SCOPED`、`DIAGNOSTIC_INDEPENDENT_QA_STATUS=PARTIAL`。直接从原始 gzip 复算全 `2,638` 个完整帧间隔（`C1=871/T=900/C2=867`）确认主事件峰 `126.229 / 123.048 / 57.407 ms`、Leg 4 漂移 `0.402 ms` 与 11 项已采 `WorldSun` 属性相等，同时追加勘误：(1) 累计 `49.834745 s` 超计划 `49.5 s` `+0.334745 s` 系继承 `_window()` `0.23 s` 轮询量化；(2) `C1` 11 块分块挂载违反全窗预注册约束不可豁免，波相未重置，预注册协议缺独立预启动 stdout 归档与分提交时间证明；(3) `sun_csm_aba.gd:469` `restoredExactly` 仅核对 `present` 与 `shadowEnabled` 且未采属性不在证明范围，`build_evidence.py` 硬编码字面量（含 `105 s` vs `host.json` `100.151 s`）改由原始证据独立支撑；(4) `T=123.048 ms` 属直接工程反例说明关方向光阴影未消除尖峰，但不证 CSM 零贡献或锁定他因。建议本阶段 `APPROVED_PARTIAL` 收口、公共性能集中治理 `FROZEN_PENDING_LANCE_APPROVAL`（仅建议不自批，不启 `PERF-RENDER-04`/R01/Xcode/猫海切片）。
- **已收口与保留项零变更**：`TE-PERF-RENDER-01-ROLLBACK=APPROVED_SCOPED`（三项 P1 保持 `CLOSED_VERIFIED_SCOPED`）、`TE-PERF-RENDER-02-DIAGNOSTIC=APPROVED_PARTIAL`（D0/D1/D2 `EXHAUSTED`）与 R01/R02 `APPROVED_SCOPED` 均不重启；`RENDER-JITTER-01` P0 `OPEN/INTERMITTENT`、`POST_ROLLBACK_FORMAL_SURFACE_PERFORMANCE_GATE=NOT_RUN_INHERITED_FAIL`、历史 OA01/PERF-RENDER-01 FAIL、`TURN_SPIKE_SUBGATE=FAIL`、`LEGACY_SHORE_LOOP_GATE=FAIL`、长期热 `NOT_RUN`、`RESOURCE_RESIDENCE_GATE=PARTIAL`、`ENG-12`、`OP-01..25`、猫商业许可 P0 及整体 **`HOLD`** 全部原样保留。 [独立离线 QA 报告](../handoff/evidence/perf-render-03-sun-csm-diagnostic-qa/report.md)
