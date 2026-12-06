# TE-G23 海边小镇主体建设一期

G22 基线为本地 QA 检查点 09d68fe718538f4ded01ea23b7f212d75f5dc22e，生产源码 ef0f8b9936d0f010aec8f00c69ba28cd2cfcbfd2。负责人批准 G22 PARTIAL 收口并进入 G23。原 BOAT-01～05 工程通过、人工作业与跨平台未测、历史缺陷状态保留。[G22 最终公开快照](https://github.com/lancelee2026/tidehaven-coastal-study/commit/05a7ca24ebca1812dab540ec26341452102a4697)

S1 布局使用独立候选开关、现有地形查询和道路实体，新增山坡支路与海岬步道。布局文件登记两条通路、三片区和八栋新增建筑用地。海岬更新以 G20 权威高程处理原 A8 外景悬岩，退役已由可访问灯塔取代的旧远景建筑组。S1 后仍须验证画面、通行及建筑承载。

S2 八栋新增建筑已在候选实际装配。五种屋顶及临街形态使用现有 G08 石材、木材、灰泥与自制米制几何；阅览室有真实门洞、书架、长凳及街道入口。新增基础在每栋 footprint 取 49 个高程样本，床高最低处以下留埋入量，建筑和基础带实体碰撞。首次启动发现新增房间缺公共 role 字段导致采集初始化报错，补字段后 headless 候选正常启动。路线、室内观感和实际清单待 S3 原生复核。

S3 接入原渔人新增滨海潮汐停留点，保留原角色、对话、任务与旧路点索引。候选档独立，旧户外保存点若落入新基础则取邻近干燥边缘。首轮真实输入通过小屋、主路和住宅支路，在阅览室前渔人站在步行主线上受阻。原始失败见 [首轮步行](evidence/te-g23/first-walk.json)。定向将停留点移到独立步行凹位，并修复原生截图暴露的索引与非索引屋顶面混批。复核用同一路线，旧生产状态与 G22 验证继承。

第二轮通过新增区域的渔人停留点，阅览室入口遇到角色胶囊先于脚尖接触基础立面，留下 [第二轮证据](evidence/te-g23/second-walk.json)。入口坡面现于墙前抵达室内标高并保留水平门槛；新增道路按 G20 高程沿路细分以消除同一段实测图中材质被地形遮住的问题。保留原道路构建和港区逻辑。

道路加密构建在住宅支路与主路交接处实跑受阻，保留 [道路加密失败](evidence/te-g23/road-profile-walk.json)。恢复已走通的公共长段路面拓扑，仅对地形盖住路面的住宅支路节点作高程微调。返回存档仍使用同一版路面高程。

原生连续路线已通过住宅替代线、渔人对话、阅览室进出、杂货铺、港区短驾返泊及沿主街回小屋。该轮咖啡馆入口受阻，留证后分段复核。阅览室截图精确定位了两栋滨海底座与外墙平面相交的另一问题：修具间旋转 footprint 前界 Z 约 -36.42 m，与阅览室后界 Z -37.55 m 重叠。移置修具间至独立靠地位置，补充阅览室新原生视角复核。原始数据见 [主线](evidence/te-g23/main-route.json)。

## 开发交接与复测入口

生产源码 **0119b3feea7d5fa9bb905c1eba8311976d4e76a9**，分支 te-g23/town-production。**READY_FOR_QA，PRODUCTION_GATE: HOLD**。等待公开开发预审及独立 QA。TOWN-05 的正式街区及雨夜性能仍 NOT_RUN。湾内附加同屏建筑增加，独立 QA 按执行令重验受影响的晴天驾船性能。负责人主观音画、Windows、原生比例仍 NOT_RUN。

| 门禁 | 开发记录 |
| --- | --- |
| TOWN-01 | 12 栋（既有小屋、咖啡馆、杂货铺及实体灯塔，另八栋新增）。新增 5 种形态，三功能区，4 栋真实可进入。运行清单记录挂载和基础，不计远景、栈桥或船。 |
| TOWN-02 | 原生输入走通住宅替代线、原主街与滨海节点、四处进出和返家。咖啡馆初次入口停住保留主线原始失败，复用 G08 入口停位分段实跑进出通过，初次停住根因未证实。阅览室支撑和相邻修具间已分开，最终室内实拍通过。港区原视域定向截图未再见旧白房和悬岩。 |
| TOWN-03 | 实际面向渔人在阅览室外按 E 打开原对话。三居民、猫、旧 G22 位置、持有且已放置灯具、关系、艇位和库存用独立进程验证；交易为合约调用，非玩家 UI 交易证据。 |
| TOWN-04 | 实际登艇、短驾、倒回、离艇及沿街返屋。货仓余额、原艇 ID、原泊位及新进程恢复有测试档夹具；G22 完整出海潜游、货仓事务和海洋证据继承。 |
| TOWN-05 | M4 / Metal Forward+ / Medium / G12-A / FSR2 0.77 / 1080p。住宅街巷短样 515 帧、8.563 秒、60.14 FPS、P95 20.207 ms、最长 22.618 ms。观察段外抓图。正式 30 秒街区、雨夜和受影响航行 NOT_RUN。退出复见 7 Texture RID；历史 ENG-12 及 RENDER-JITTER-01 状态保留。 |
| TOWN-06 | 独立隔离副本从 G22 写、G23 新进程读。G22 保存点被新地基占用时恢复到相邻干地。G23 实际 F5 槽另进程 F9 恢复；G18、G21、G22 三模式分别启动验证。 |

- [主路线及保留原失败](evidence/te-g23/main-route.json) · [咖啡馆分段](evidence/te-g23/cafe-route.json) · [修具间避让后阅览室路线](evidence/te-g23/reading-room-route.json)。
- [实际八栋运行清单](evidence/te-g23/buildings.json) · [布局数据](../godot/assets/data/worlds/coastal_town_g23.json) · [旧档与回退](evidence/te-g23/save-isolation.json) · [实际 F5/F9 进程接力](evidence/te-g23/isolated-f9-restart.json)。
- [压缩原始帧时间](evidence/te-g23/walk-dev-frames.json.gz) · [AC 与低电量模式记录](evidence/te-g23/native-power.txt) · [室内相交原图](evidence/te-g23/room-overlap-before.jpg)。
- 实机 JPEG 分别为 [主街与海岬](screenshots/te-g23/01-main-street.jpg)、[住宅商铺支路](screenshots/te-g23/02-terrace-lane.jpg)、[阅览室](screenshots/te-g23/03-reading-room.jpg)、[返港与原悬浮视域](screenshots/te-g23/04-harbor-return.jpg)、[咖啡馆](screenshots/te-g23/05-cafe-entry.jpg)。主线与咖啡馆先验证，末次源码只移动两栋外观建筑并重跑可进入阅览室及滨海步行，保留各自原始报告。
- 原资产许可及来源沿用 [G08/G11 小镇资产记录](../godot/assets/town/LICENSES.md)。新增是工程内建几何与既有贴图，无额外资产采购或第三方模型。

~~~bash
cd "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20"
G=/Applications/Godot.app/Contents/MacOS/Godot
QA=$(mktemp -d /tmp/tidehaven-g23.XXXXXX)
"$G" --path godot --log-file "$QA/engine.log" --resolution 1920x1080 -- \
  --world town --g20-coast --g22-boating --g23-town --g12-space --quality medium \
  --upsampling fsr2-77 --g10-qa-slot "$QA/slot.json"
~~~

回退 G22 移除 --g23-town，再移除 --g22-boating 回退 G21，再移除 --g20-coast 回到 G18。各次另建 QA 目录。复演原生输入在 -- 前增加 --script "$PWD/tools/godot/g23/development_route.gd"，在 -- 后增加 --qa-mode development --out-dir "$QA"。分段可用 cafe 或 room。save_compat.gd 是 headless 合约，先在 G22 以 --g23-fixture-write 写隔离样本，复制至另一临时档后以 G23 --g23-fixture-read 读取。

[G23 开发过滤快照](https://github.com/lancelee2026/tidehaven-coastal-study/commit/16bdcc579c90319530c22a94b17ecd14f3e1b521)已推送。匿名核查了固定源码、交接、证据、截图和 G22 基线。35 个公开增量文件逐字节一致。等待 ChatGPT 开发交付预审。

## v3 接管

负责人批准扩大 G23 生产范围，旧独立 QA 取消。接管自 `a3a379d1424e371242415ece7c3b8fed720cf8df`，生产源码 `0119b3feea7d5fa9bb905c1eba8311976d4e76a9`，分支 `te-g23/town-production`，接管时工作树干净。上文及第一次快照保留为 v1 历史证据。现行工程依据为 [v3 执行令](../docs/engine/TE-G23-TOWN-PRODUCTION.md)、[新版点火](../docs/engine/TE-G23-IGNITION.md) 和[长期蓝图原件](../docs/WORLD_SCENE_BLUEPRINT.md)。

### v3 S1–S2 检查点

登记 [米制总平面](../docs/engine/TE-G23-TOWN-LAYOUT.md)。沿住宅支路向北从既有地面接入候选北岬，保留近家港区和既有八栋。新增 15 栋盐风街建筑，包括潮讯站、潮声鱼铺外观、修理铺和阿禾工作角。灯塔不计数。第一轮在旧住宅路与新路台阶止步，原始失败保留。定向调整接坡和道路高程后，原生输入已通过旧路接续、北岬和潮讯站门槛。随后补旧资产橄榄树、路牌、潮讯站固定灯与远隔内装预算。完整往返及兼容实跑补在下个检查点。

v3 首次完整路线在潮讯站、滨坡步道通过，实际行走 230.77 m，约 80.75 秒，门至站内直线 190.07 m；返回时在旧住宅坡路反向接缝停住。该次为新增橄榄树及室内预算前的中间版本，原始失败保留。当前把回家动线接近家港街，保留旧路与岬角入口。补树首次启动发现 AssetLibrary 实参类型声明错误，定向改为正确的类，复跑进入世界。未更改 G22 泊位、公共海床、公共着色器和旧资产。

潮讯站的 F5 隔离档副本在新 Godot 进程中经 F9 恢复到同一室内，恢复三居民、渔人已见状态、猫和原泊位船状态。候选在家和途中未提交远端家具网格，进镇时挂载潮讯站家具。首次经滨坡返程在东西横巷与滨坡路交会处停住，保留原始失败、到镇观测和 F9 记录。定向用共享路口高程向两边缓接，进行正常输入复测。

## v3 开发交接

**PARTIAL · PRODUCTION_GATE: HOLD**。开发已落地独立盐风街中心、北岬陆地承载、三类街区、通勤与滨坡道路、潮讯站和蓝图预留。保存的候选生产源码为 `5e73adbe8656f98f9e516b62f38258e2af6f9509`。开发未进行独立 QA。旧 G23 v1 正式性能观察和旧开发结论只作历史证据。

| 门禁 | 本轮证据 |
| --- | --- |
| TOWN-01 | **PASS（开发规模）**。实际装配 26 栋，新增 23 栋，盐风街镇中心 15 栋，六种新增形态，五栋设有真实室内。A/B/C 为 5/10/11。中心潮讯站可与既有渔人对话。原生门槛至潮讯站实走 230.72 m、约 80.73 s，水平直线 190.16 m。独立新增主段长 204.62 m，名义宽 3.6 m，最大坡度约 15%。灯塔、船和栈桥不计数。 |
| TOWN-02 | **PARTIAL**。多个开发版本实际通勤进镇，保留旧住宅路反向接缝、滨坡路口及后续潮讯站返出阻挡的原始失败；将入口坡面接到主街实测高程后，最终源码用原生按键从 F9 存档验证离站、东西横巷和滨坡支路均通过。未获得两次完整的同版本家镇往返。晴天与雨夜固定机位对比未见小屋、旧植被、天空、海水和照明的明显回退。旧近家咖啡馆和阅览室的独立进出沿用 v1 证据，v3 只复核小屋、杂货铺和潮讯站。 |
| TOWN-03 | **PASS（开发定向）**。原生按键在潮讯站触发既有渔人对话。F5 临时档副本另起进程 F9 恢复同一室内、三居民、猫、已见关系及原艇位。镇中心 B 级鱼铺、修理铺、手作只交付外观。 |
| TOWN-04 | **PASS（受影响范围）**。原生走入原杂货铺后经栈桥登船、短程驱动、倒车返泊并离艇。保留 v1 港区悬浮物修正。G22 全程出海、潜游、货仓完整 QA 证据继承。 |
| TOWN-05 | **PARTIAL**。运行中观察到潮讯站家具近区挂载、从家和途中不提交远端家具。静态外壳与物理保持可访问，家具网格保留缓存。两次完整往返未完成。最终源码滨坡短测 1008 帧 / 17.082 s，59.01 FPS，P95 19.888 ms，P99 22.972 ms，最长 56.787 ms。正式街区、雨夜、受同屏及陆地变更影响的航行窗口均为 **NOT_RUN**。雨夜、晴天同机位是实机图比较。历史退出 Texture RID 告警继续可见，`ENG-12` 与 `RENDER-JITTER-01` 保留。 |
| TOWN-06 | **PARTIAL**。真实动作写入候选隔离档，再在新进程恢复。v3 档加布局标记，其它入口拒收带该标记的载荷；本轮未重跑完整 G22 旧档和 G21/G18 回退矩阵。G18 默认及 G22/G21 候选开关原样保留，旧矩阵见 v1。人工音画、Windows、原生比例 **NOT_RUN**。 |

范围：使用现有 G08/G11 材质、项目模块化几何与既有橄榄树。新增承载的边界位于候选北岬，保留原 G20/G19 海床、坐标和公共着色器。蓝图按原文件字节归档。建筑、路网、A/B/C 与待建地点见[总平面](../docs/engine/TE-G23-TOWN-LAYOUT.md)。当前工作树内的全部旧 G23 证据及前次 GitHub 固定快照继续保留。

- [v3 证据](evidence/te-g23-v3/)包含[运行建筑清单](evidence/te-g23-v3/runtime-buildings.json)、[道路剖面](evidence/te-g23-v3/road-profile.json)、[到镇实测及家具驻留](evidence/te-g23-v3/shared-junction-observations.json)、[潮讯站新进程 F9](evidence/te-g23-v3/same-build-f9.json)和[近家港区短程回归](evidence/te-g23-v3/harbor-route.json)。
- [实机图](screenshots/te-g23-v3/)包含[通勤过渡](screenshots/te-g23-v3/01-coastal-commute.jpg)、[室内](screenshots/te-g23-v3/04-tide-station.jpg)、[渔人服务](screenshots/te-g23-v3/05-dialogue.jpg)和[晴雨机位](screenshots/te-g23-v3/06-g22-g23-fixed-views.jpg)。固定机位拼图左为 G22，右为 G23，上晴天下雨夜，各用隔离档。
- 复测命令沿用上文 G23 启动和逐级回退。开发通勤入口在 `--` 前添加 `--script "$PWD/tools/godot/g23/town_v3_route.gd"`，在 `--` 后添加 `--qa-mode v3-main --out-dir "$QA"`。港区独立冒烟用 `tools/godot/g23/development_route.gd` 和 `--qa-mode v3-harbor`。定向进程先复制原生潮讯站试验档到新临时槽，使用 `town_v3_route.gd --qa-mode v3-street-view` 复走室内至东横巷。

最终定向验证：[潮讯站出口、东西路口及滨坡支路](evidence/te-g23-v3/tide-station-exit-and-east-route.json) · [滨坡短测逐帧](evidence/te-g23-v3/walk-dev-frames.json.gz) · [盐风街招牌实机图](screenshots/te-g23-v3/03-market-signs.jpg)。长路线与 F9 来源、失败发生于各自的开发检查点，最终接坡及招牌变更只做了定向复验。客户端自动审查拒绝了打包的多版本回归命令，理由是该组合超出开发自检、近似独立 QA。已完成独立的开发范围验证，未运行被拒的组合。
