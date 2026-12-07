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

## v3 独立 QA 增量检查点

从开发交接 HEAD `b529c75542ab0aec262e017118b27a00b94cf4c3`、生产源码 `5e73adbe8656f98f9e516b62f38258e2af6f9509` 接管。匿名读取第一次固定快照的路线、入口数据、关键源码及晴雨机位，核对本地文件一致。实测使用 M4 Metal Forward+，独立临时存档。

住宅支路反向在原目标 (1.0, -8.55) 前于 (-2.426, 2.901, -9.152) 受阻。重新对准后持续 W 位移为 0 m，前向角色胶囊查询命中临港咖啡馆凸窗基脚，法线 (-1, 0, 0)。一次有界绕行试验 `fff6a24e3eccf08ab8ccfdfbdb1f58858ba04238` 在新路线前向另有停点，已由 `8965c8b6ea177c7837ed96c53a333715f14a0b9e` 撤回。生产目录逐字节恢复到 `5e73adbe`。保留 P1 与原证据，完整路线由近家港街回家。第一趟往返尝试原生走到潮讯站 230.84 m / 80.784 s、完成渔人对话与 F5，出口朝 (-30, -187) 在坡口停住，先继承开发分段成功记录并以其精确路点再试一次。

[反向失败](evidence/te-g23-v3-qa/seam-original.json) · [碰撞与测高](evidence/te-g23-v3-qa/seam-survey.txt) · [绕行试验](evidence/te-g23-v3-qa/seam-p1-attempt.json) · [首次完整路线尝试](evidence/te-g23-v3-qa/roundtrip-attempt-1.json)

正式性能三段 30 秒均通过。盐风街步行 59.501 FPS / P95 19.406 ms（85.86 m）。雨夜 48.163 FPS / P95 22.614 ms（自购灯亮且投影，猫移动 4.077 m）。晴天驾船 59.833 FPS / P95 19.207 ms（94.58 m，68 挂载 / 51 释放）。独占窗口前设定并核查 G12-A、Medium、FSR2 0.77、1920×1080 输出、1478×831 内部、Metal Forward+、SDFGI 与阴影。逐帧 gzip 校验，按最近秩和实绘帧复算一致。[雨夜](evidence/te-g23-v3-qa/rain-cottage.json) · [街区](evidence/te-g23-v3-qa/street-walk.json) · [驾船](evidence/te-g23-v3-qa/sunny-sailing.json)

首趟隔离 F5 档的副本在新原生进程中用 F9 恢复潮讯站（位置误差低于 1 mm）、三居民、渔人已见状态、猫和原泊位。另起隔离进程迁入 G22 原生海上 QA 档与含旧住宅重叠位置、自购放置灯、活动任务和货物的 G22 入口夹具。G22/G21/G18 各自拒载 G23 标记档，副本字节未改。[F9](evidence/te-g23-v3-qa/cross-process-f9.json) · [隔离合约](evidence/te-g23-v3-qa/save-isolation.json)

### 同版本连续路线与生命周期

第二次全线尝试采用通过定向复测的潮讯站出口路点。由小屋进镇 230.80 m / 80.767 s，进入潮讯站、对话、走完朝东横巷和滨坡支路，再从近家港街返回小屋室内。第 2 趟出门时自动路线在门旁墙体停下，角色碰撞查询命中 `CottageWallColliders`，停点 X=-7.263，出门目标 X=-6.52。连续尝试两次都没有拿到同进程双趟，停止全线路线方法。近家各建筑另做分段。已有小屋门同进程双向实走证实门可通行，第二趟停点保留为路线驱动疑点，人工复现未测。旧住宅支路反向的独立物理阻断仍是 HOLD 依据。

首趟潮讯站远端家具在室内挂载，离镇后卸载。阅览室短距离挂载离开后卸载，所有新增外壳在树上保留，地面射线和实走证实已抽查碰撞就绪。首趟家内稳定化前后节点 3038 → 3421，资源对象 1952 → 1952，显存监控值约增加 13.47 MiB。地块活动数 63 → 285，待处理 226 → 37，累计挂载/释放 425/140，港区出发时挂载、途中卸载、回家重新挂载。家具缓存与场景挂载分开，视锥字段仅表示节点原点是否入镜。缺少第二趟配对点，长期增长仍未验证。

[第二次往返原始动作](evidence/te-g23-v3-qa/roundtrip-attempt-2.json) · [生命周期原始状态](evidence/te-g23-v3-qa/residency-attempt-2.json) · [QA 清单](evidence/te-g23-v3-qa/building-audit.json)

### 独立模式复演

沿用上方原生隔离启动命令，另建临时目录作为每次的槽和输出。测试脚本加在引擎分隔符 `--` 前，`--qa-mode` 与 `--out-dir` 加在分隔符后。

| 测试 | 脚本和模式 |
| --- | --- |
| 旧住宅支路 | `tools/godot/g23/qa_seam.gd` · `reverse-seam`。一次局部修复试验的源码 SHA 在本节首段，现已撤回。 |
| 家镇连续路线 | `tools/godot/g23/town_v3_route.gd` · `v3-independent`。保留两次尝试，停止该方法。 |
| 近家室内与港口 | `tools/godot/g23/development_route.gd` · `qa-near-home` 或 `qa-doors`。 |
| 正式性能 | `/bin/zsh tools/godot/g23/qa_native.zsh sunny-sailing`。另两模式 `rain-cottage`、`street-walk` 分别附自购灯的历史隔离雨夜档、在潮讯站以 F5 保存的当轮隔离档。 |
| 旧档与隔离 | `tools/godot/g23/save_compat.gd` · 使用 `--headless`。旧入口 `--g23-fixture-write` 后将夹具复制到新槽，G23 `--g23-fixture-read`。G22 原生海上隔离档副本用 `--g23-archive-read`。G22/G21/G18 逐级移除候选开关，在各自新槽放入 G23 档副本，再加 `--g23-reject-save <G23 QA 样本>`。公开证据只提供校验值与测试结果。 |

候选室内及街区均为自动注入原生键鼠；人工驾驶、音画、Windows 与原生分辨率签收仍 **NOT_RUN**。G22 既有完整潜游、返艇与货仓事务测试，及 G21 历史生态专项沿用已验证证据。保留 G18 默认入口，待 ChatGPT 最终外审。

### 独立 QA 最终门禁

**QA PARTIAL · PRODUCTION_GATE: HOLD**。实际生产目录与 `5e73adbe8656f98f9e516b62f38258e2af6f9509` 一致。本地最终 HEAD 记在第二次公开快照提交说明中。正式三个性能窗口均通过，完整主线方法达到两次失败止损条件，交外审。

| 门禁 | 结论 |
| --- | --- |
| TOWN-01 | **PASS**。运行装配 26 栋、新增 23、镇中心 15、六种实质形态。A/B/C 为 5/10/11，三功能区、蓝图语义和后续预留见米制总平面。新增 23 栋都有碰撞体，基础底低于采样最低地面。五条候选道路走廊射线实测零漏点。通勤尺度达标，骑行只是空间预留。 |
| TOWN-02 | **FAIL**。五栋室内均真实进出。小屋及潮讯站见完整第一趟，阅览室见近家分段，两家旧店首轮斜切停住，正对门槛的独立分段复测均通过。第二次全线尝试走通潮讯站出口、东横巷和滨坡，双趟未达。旧住宅支路反向 P1 阻断确证，一次局部修复尝试撤回。已查看 G22/G23 同机位晴雨对照和当轮港区的回程取景，旧屋照明、海水、天空、植被在核查视域无显著退化。 |
| TOWN-03 | **PASS（受影响范围）**。原三居民加载，实际 E 打开渔人对话。G22 活动任务、关系与精确交易通过隔离合约，交易测试属于业务调用。新潮讯站可通行、可交谈，室内偏暗记录到品质台账。 |
| TOWN-04 | **PASS（受影响范围）**。独立原生靠近、登艇、短驾、倒回原泊位并离艇。航行性能样本使用原船 ID 和连续驱动。G22 完整潜游返艇与货仓事务沿用已验收证据。 |
| TOWN-05 | **PARTIAL**。街区 59.501 FPS / P95 19.406 ms，雨夜 48.163 / 22.614，晴船 59.833 / 19.207，均达到正式门禁。有限双趟生命周期缺第二趟配对，保留首趟。雨夜仍见 7 Texture RID / 23 ObjectDB 退出告警，ENG-12 历史 FAIL/OPEN。 |
| TOWN-06 | **PASS**。当轮原生 F5 与独立新进程 F9，G22 实际档与合约夹具迁入，G22/G21/G18 使用各自隔离槽拒载 G23 数据。默认 G18 入口保留。 |

[独立实机图](screenshots/te-g23-v3-qa/) · [近家分段](evidence/te-g23-v3-qa/near-home-route.json) · [两家旧店定向进出](evidence/te-g23-v3-qa/old-doors.json) · [退出日志](evidence/te-g23-v3-qa/exit-warnings.json) · [机器可读门禁](review.json)

## G23-R01 S1 · 等待负责人确认

**S1 已交付 · AWAITING_OWNER_APPROVAL · 产品 HOLD · 技术 QA PARTIAL / HOLD**。旧版道路单修令停止。接管时 te-g23/town-production 干净，本地冻结点 2ee641be747f8bf7348fd1fdc3c34cd70076cb48，现行生产源码 5e73adbe8656f98f9e516b62f38258e2af6f9509。[G23 独立 QA 固定公开快照](https://github.com/lancelee2026/tidehaven-coastal-study/commit/696ec9c492645570619616480877254f7c6da800)

S1 原生测绘 43,365 个高程点、26 栋装配和既有道路，取得门口、海窗、露台、返港四张 JPEG。提案保留小屋、原泊位及原远端十五栋，十栋迁入盐风街。家至潮讯站规划平面线 231.7 m。现有工程照常试玩，S1 体块对照为规划验证。旧道路反向 P1、独立 QA 一趟完整往返及产品布局 P1 维持原门禁。负责人确认边界、港务清单、镇区布置后方可开始 S2，首次 R01 GitHub 开发快照在 S2 最小开发验证后生成。[总平面与复现](../docs/engine/TE-G23-R01-S1.md) · [迁移清单](../docs/engine/g23-r01/RELOCATION.md) · [四组关键视域](../docs/engine/g23-r01/view-comparison.jpg)

跨窗口必读 [产品纲领](../docs/PRODUCT_NORTH_STAR.md) · [世界场景总蓝图](../docs/WORLD_SCENE_BLUEPRINT.md) · [产品路线](../docs/PRODUCT_ROADMAP.md) · [能力台账](../docs/engine/CAPABILITY_REGISTER.md) · [唯一质量待办](../art/QUALITY_BACKLOG.md) · [当前执行令](../docs/engine/TE-G23-R01-HOME-TOWN-CORRECTION.md)。

## G23-R01 S2 · 施工检查点 1

负责人已批准 S1 核心关系及自然聚落要求。增设 `--g23-r01` 作为 G23 候选的施工布局入口。原生 headless 已装配 26 栋、十栋迁入、私宅与港口原地。原近家基础及过时通勤支路在 R01 入口退役，北坊沿坡形成折线路网，成熟建筑模板保留。当前节点只证明装配，室内输入、居民/旧档迁移及原生动线下一切片验证。生产保持 HOLD。[S2 执行令](../docs/engine/TE-G23-R01-HOME-TOWN-CORRECTION.md)

### S2 施工检查点 2

候选独立存档标记 `g23-r01-v1`。v3 正常写档后，经新进程读取并迁移室内玩家位置、朝向、两种摆放锚点、居民、关系/活动任务和原船货仓。原文件未改，R01 独立写档后第三进程恢复及旧版拒收均通过。兑换为业务契约调用，独立于原生键鼠。首次原生走过旧反向卡点的正向位置并到达潮讯站，完成渔人对话。回程在潮讯站新广场东侧边坡与入口接驳处受阻，已将留白移向主街西侧，待定向复跑。[存档契约](evidence/te-g23-r01-s2/save-contracts.json) · [首次潮讯站接驳失败](evidence/te-g23-r01-s2/first-tide-court-join.json)

### S2 施工检查点 3

复测已通过潮讯站西移广场的入口及出口、滨坡至阅览室、北坊两家旧店及住宅环巷。阅览室原生坐立、杂货铺打开兑换界面及咖啡馆入座均已观察。收尾保回原家窗视域的两棵已用橄榄与小岩石，仍用原模型和地表定位，不增碰撞体。咖啡馆坐姿朝向改为东面的现有临海玻璃，门槛和步行几何保持不变。下一步复核最终原生机位、旧卡点双向与原泊位短驾。

### S2 正式开发交接 · READY_FOR_QA / HOLD

工作树 HS09-TE-G20，分支 te-g23/town-production。生产完整 SHA 0f92768114a33e947d4e80316cc68742901e4297。开发同进程一次家镇家、潮讯站对话、咖啡馆海窗入座、杂货铺兑换 UI、阅览室和北坊环巷均已实机输入验证。旧档和正式兑换另用夹具。最终源码完成原卡点双向和原艇短航，并记录九个家与镇的机位。街巷短观察 59.94 FPS / P95 19.37 ms。保留 R01 首次广场接驳失败及 v3 历史失败。

[实际米制总平面、试玩、回退及原始证据](../docs/engine/TE-G23-R01-S2.md) · [S1 固定规划审查](https://github.com/lancelee2026/tidehaven-coastal-study/commit/194aa6871ed920cd6344298e87c3b1df62a1deb7) · [版本记录](review.json)

开发过滤交接后停止，等待 ChatGPT 技术与产品预审。生产放行 HOLD。正式三段性能、双趟资源生命周期、独立 QA 和负责人产品实机签收仍待处理。

## R01 独立 QA 接管

实际接管工作树 HS09-TE-G20，分支 `te-g23/town-production`，干净开发 HEAD `fd5dfeaae2579e34162a7a80ed14f964fd019b89`，生产源码 `0f92768114a33e947d4e80316cc68742901e4297`，第一次开发公开快照 `e92fb50a740ff4a92f48e0942dcb58956d58eeca`。ChatGPT 已正式点火独立 QA。开发 969 帧原始样本复算 16.166911 秒、P95 19.368 ms，继承为开发短测。

首轮原生输入已独立确认旧 P1 精确点双向可过，原船与泊位完成登艇、短航、返泊与离艇。隔离夹具确认 v3 迁移、锚点两类、关系任务、交易、原址户外着地、非 town 读档后保留状态进入 town、v3/G22/G21/G18 拒载且不写回。非 town 初始夹具省略正常旅行的保留状态参数，货仓无恢复，保全该记录。按生产旅行入口参数复测，原艇和货仓也恢复。真实 F5/F9 与双趟待下个检查点。

[原卡点与泊位](evidence/te-g23-r01-qa/seam-and-berth.json) · [存档夹具](evidence/te-g23-r01-qa/save-contracts.json)

### R01 独立 QA 通行修复检查点

在开发源码 `0f927681` 首趟走到潮讯站后，退出在 (-28.016, 8.210, -186.993) 卡住，胶囊检查命中主街 GradedVerge。按一次有界修复授权，`d57ad9466321662e5af53de5cab52d8b682b6801` 只让 R01 潮讯站既有接驳带在近街端越过路肩，再降至门槛。沿用同一渲染与碰撞几何，未改总平面、角色及公共海床。复测潮讯站正常离开，门口 51 条地面射线全部命中。往返并遍访室内的组合方法在另一处北坊路肩停下，杂货铺能进门、开兑换界面、出门，到主巷接驳点时受阻。保留两次组合方法原始数据并停止该方法。存档、性能、固定机位与不串访商店的双趟通勤分别执行。

[潮讯站原失败](evidence/te-g23-r01-qa/first-hall-exit-failure.json) · [门口地面样本](evidence/te-g23-r01-qa/tide-entry-ground-rays.json) · [杂货铺接驳原始记录](evidence/te-g23-r01-qa/second-integrated-route.json)

### R01 正式性能检查点

三段均使用含潮讯站局部修复的生产源码 `d57ad9466321662e5af53de5cab52d8b682b6801`。M4 接电且 lowpowermode=0，Godot 4.7.2 Forward+ Metal，G12-A、Medium、FSR2 0.77、1920×1080 输出，窗口外读取 1478×831 内部缓冲。采样期间同一时刻一个 Godot 进程，无额外探针、截图或录制。以绘制帧计 FPS，最近秩计算 P95/P99，原始 gzip 独立复算一致。

| 30 秒窗口 | FPS | P95 / P99 / Max（ms） | 实际负载 |
| --- | ---: | --- | --- |
| 盐风街步行 | 59.665 | 20.028 / 21.966 / 44.037 | 走 85.80 m，1790 实绘帧 |
| 雨夜小屋 | 49.694 | 21.664 / 22.279 / 23.833 | 猫走 4.077 m，自购台灯实亮并投影，1491 实绘帧 |
| 晴天航行 | 59.766 | 19.310 / 21.835 / 63.856 | 连续驱动 94.53 m，分块挂载 68 / 释放 51，1794 实绘帧 |

[街区逐帧](evidence/te-g23-r01-qa/street-walk-frames.json.gz) · [雨夜逐帧](evidence/te-g23-r01-qa/rain-cottage-frames.json.gz) · [航行逐帧](evidence/te-g23-r01-qa/sunny-sailing-frames.json.gz)

### R01 原生空间与迁移按键

最终源码的测绘重核了 26 栋位置与碰撞包络计数、25 栋位于镇区、十栋迁移和六种形态。近家唯一生活建筑为小屋，灯塔、原栈桥与艇位的装配数据及权威地表格网与开发样本一致。已查看当轮门口、海窗、露台、返港、盐风街俯瞰、主街、北坊支巷和阅览室滨坡的实机固定机位。北坊高位绿边仍可见，正常街巷镜头无明显缺块。统一按 ART-TOWN-SKY-ROAD 记录视觉观察。

原生 F9 按键从独立 v3 源档导入迁移咖啡馆，恢复局部位置和朝向，实际 F5 写独立 R01 槽，源文件校验值一致。沿屋内直线追加走向座位时碰到店员，因此将最终座位存档验证放到门口接驳分段，不接受该直线为坐立证据。

[运行测绘](evidence/te-g23-r01-qa/native-survey.json) · [近家和返港](screenshots/te-g23-r01-qa/01-home-and-berth.jpg) · [镇区机位](screenshots/te-g23-r01-qa/02-saltwind-views.jpg) · [原生 F9 与 F5](evidence/te-g23-r01-qa/native-v3-import-f9-f5.json)

### R01 双趟通勤及资源生命周期

最终源码同一原生进程、正常步行完成两次小屋→潮讯站→小屋。出门前以相同的门内路点对齐 X/Z，再用阻尼鼠标对正门和角色朝向，第二趟顺利通过门洞。两次从门外到潮讯站广场实际步行 223.09 m / 87.15 s 和 222.99 m / 87.02 s。每趟在镇内停 10 s、回家停 12 s 再采样，镇内取点相差 0.003 m，家内取点相差 0.050 m。该路线独立验证连续通勤和驻留，不串访北坊商店。

| 稳定化取点 | 节点 | 资源对象 | 显存 MiB | 活动/就绪/待处理地块 | 阅览室/潮讯站家具 |
| --- | ---: | ---: | ---: | --- | --- |
| 第一次到镇 | 3354 | 1954 | 2333.06 | 306 / 31 / 0 | 均挂载 |
| 第二次到镇 | 3354 | 1954 | 2334.58 | 306 / 31 / 0 | 均挂载 |
| 第一次回家 | 3433 | 1954 | 2333.39 | 272 / 35 / 49 | 均卸载，保留缓存 |
| 第二次回家 | 3433 | 1954 | 2333.27 | 272 / 35 / 49 | 均卸载，保留缓存 |

两次回家之间累计地块挂载/释放各 136，家具挂载/释放各 2。回家后的节点、资源、活动地块一致，显存差 -0.12 MiB。镇内显存差 +1.52 MiB。初始小屋地块从 63 活动升至首趟回家 272，属首次加载稳定化的配对之外差异。本轮两趟样本未见明显重复增长，长期泄漏未测；ENG-12 历史关闭窗口告警仍开放。

[原生完整动作](evidence/te-g23-r01-qa/lifecycle-route.json) · [原始资源与居民状态](evidence/te-g23-r01-qa/lifecycle-cycles.json) · [同位置差值](evidence/te-g23-r01-qa/lifecycle-comparison.json)

### R01 分段室内、交易与原生重新读取

小屋、潮讯站和阅览室按原生连续路线进出，渔人在潮讯站实际对话且配对样本中沿六点路线活动。杂货铺迁移后进出门、按 E 打开兑换界面均有实跑，但走回北坊主巷在路肩停住。北坊环巷从单独隔离起点实走八路点至主街通过。按独立夹具在杂货铺和店员交谈，使用真实鼠标点击兑换。陶杯 0→1、贝壳值 8→6，艇上两件货物保留。保留首次仅对柜台按 E 未打开商店的观察。

咖啡馆海窗座椅以 C 实际落座，按 F5 时仍在坐态，按 C 能起身。复制该按键生成的隔离档到新进程，F9 恢复到设计规定的座旁站立点，位置误差 0.050 m、地面支撑正常、朝向一致。受测的最终自然落座视图朝海，窄沿坡地有纹理，右侧旧店建筑可见。旧开发交互图中占窗的大块均匀浅色地形在本轮真实坐姿与固定对照均未复现，北坊俯瞰的绿色远边仍可见。两项在 ART-TOWN-SKY-ROAD 分开保留状态。首个咖啡馆落座分段在店员活动时出门到廊沿的直行被挡，保留其角色碰撞证据。

[北坊环巷](evidence/te-g23-r01-qa/north-loop.json) · [原生 UI 交易](evidence/te-g23-r01-qa/native-trade.json) · [落座与 F5](evidence/te-g23-r01-qa/native-cafe.json) · [新进程 F9](evidence/te-g23-r01-qa/native-reload.json) · [正常落座实拍](screenshots/te-g23-r01-qa/03-cafe-seat.jpg)

### R01 独立 QA 最终裁决

**工程 PARTIAL，工程通行 FAIL。产品空间客观核查 PASS，负责人实机签收 PENDING。PRODUCTION_GATE: HOLD。**

| 门禁 | 独立 QA 结果 |
| --- | --- |
| 空间与原设施 | **PASS（实测）**。全图 26 栋、近家唯一小屋、盐风街 25 栋，灯塔和原泊位原地。米制装配与获批总平面一致，正式产品观感等待负责人。 |
| 通勤与公共设施 | **FAIL（局部阻断）**。历史近家卡点双向、潮讯站修复后、北坊环巷与阅览室通过。北坊杂货铺门外回巷路肩阻挡。咖啡馆独立门廊实跑分别从内外被店员碰撞阻挡，保留开发早版通过与本轮失败。 |
| 室内体验与居民 | **PARTIAL**。小屋、潮讯站、杂货铺、阅览室真实进出。咖啡馆隔离分段在室内证明坐立、视向、采光与保存恢复，独立门廊未通过。三居民装配、渔人对话及活动、店员对话和真实 UI 兑换通过。旧对话任务和关系迁入通过。 |
| 同进程两趟及性能 | **PASS（有限样本）**。2/2 往返且同地点资源配对稳定，三个独占 30 秒正式窗口均达标。历史退出告警留档。 |
| 存档、回退与港区 | **PASS（本轮影响范围）**。旧档源不改、两类摆放锚点、户外着地、延迟迁移、真实按键 F5/F9 及新进程咖啡馆座旁站姿恢复通过。四个回退入口拒载。原艇 ID、艇位、登离与货仓通过独立输入及夹具，历史潜游按 G22 证据继承。 |
| 产品主观与目标平台 | 负责人实际产品签收、人工音画、Windows 与原生比例 **NOT_RUN**。 |

北坊杂货铺和咖啡馆门廊的原始失败供外审。保留 `ART-TOWN-SKY-ROAD`、`RENDER-JITTER-01`、`ENG-12` 历史状态及适用例外。实际生产源码 `d57ad9466321662e5af53de5cab52d8b682b6801` 的两处文件改动限于 R01 潮讯站接驳，无新增资产。最终本地 HEAD 在第二次公开快照提交说明中。试玩与回退见 [R01 S2](../docs/engine/TE-G23-R01-S2.md)，各入口均使用全新隔离槽。

[咖啡馆外向内碰撞](evidence/te-g23-r01-qa/cafe-door-blocked.json) · [全部原始数据](evidence/te-g23-r01-qa/) · [五份实机 JPEG](screenshots/te-g23-r01-qa/)

## R01 S3 · 接管与测绘检查点

从干净的 R01 独立 QA 本地 HEAD 37c80f3630f808a921a6c2a72b0a246f18e1cf07 接管，生产 d57ad9466321662e5af53de5cab52d8b682b6801，公开基线 86564b2483fb0a4f93a4c5d246504be1ed9ba4f0。[S3 执行令](../docs/engine/TE-G23-R01-S3-ACCESS-CLOSURE.md)

杂货铺接驳过早降至主巷路肩下方，测得原中心线接驳带 Y 7.165 m 时主巷路面 Y 7.284 m，邻近平行采样命中原路肩。咖啡馆旧停点与门同轴。玩家和店员胶囊半径分别为 0.24 m 与 0.21 m，门廊候选站位已检查真实支撑及静态净空。[修前测绘](evidence/te-g23-r01-s3/access-survey-before.json.gz)

晴航条件日志的 39ba5a0b 与报告 d57ad946 的生产树、资产树及实际采样链一致。归档正式汇总及解压帧与本机原件逐字节一致，条件归档仅去掉两行尾空格。保留原条件与历史样本。[溯源命令与输出](evidence/te-g23-r01-s3/sunny-sailing-provenance.txt)

### S3 局部施工

北坊杂货铺原接驳线的半程设控制点，局部高程比起接标高高 0.032 m，到门廊回落，沿用原渲染、物理及导航同源带。咖啡馆仅在 R01 将门廊过渡和休息移至 local [2.65,0,3.16] 与 [3.18,0,3.85]，保留五点索引、门 ID、停留时长、活动和服务。重新加载处在原轴线的旧休息位姿时，保留状态索引、方向和剩余时间，把站位恢复到新休息点。

## R01 S3 · 局部施工与原生交接

**READY_FOR_QA · PRODUCTION_GATE HOLD · 等待 ChatGPT 开发预审。** 本地工作树 `HS09-TE-G20`，分支 `te-g23/town-production`，实际受测生产源码 `b929db8b619287442f7e6bb0f175aa89d54b4e18`。最终本地 HEAD 随第一次许可过滤快照的提交说明交接。

原生验证采用 Apple M4 Metal，1920×1080、G12A、Medium、FSR 0.77。每个进程使用独立临时档。门前和旧停留状态用夹具单独定位，实际过门、互动和读写档走键鼠输入。并未覆盖整镇、各天气、长程性能或独立 QA 矩阵。

| 项目 | 开发验证 | 原始记录 |
| --- | --- | --- |
| 杂货铺至北坊主巷 | 原停点双向，出店返回时水平误差约 0.004 m；偏轴 0.29 m 双向通过。半程控制点抬起本地接驳带，修后原卡点邻段接驳和主巷顶面为 7.313 和 7.284 m。与店员对话并打开兑换界面。 | [原生定向结果](evidence/te-g23-r01-s3/grocery-access.json) · [修后测绘](evidence/te-g23-r01-s3/access-survey-after.json.gz) · [实机 JPEG](evidence/te-g23-r01-s3/01-grocery-north-court.jpg) |
| 咖啡馆门廊与存档 | 原 [2.4,0,3.85] 和 24 秒夹具在 R01 恢复至新休息点，保留 target 4、direction -1 与剩余停留。店员实际在廊上休息时，从门内到门外再从门外入内。对话、关系和真实 F5 通过。新进程 F9 恢复约 18.05 秒剩余停留，随后自行走回柜台，回到 target 0 的 34 秒停留。 | [原生双向与 F5](evidence/te-g23-r01-s3/first-native-access.json) · [新进程 F9 与巡回](evidence/te-g23-r01-s3/cafe-reload-and-patrol.json) · [门廊实机 JPEG](evidence/te-g23-r01-s3/02-cafe-porch.jpg) |
| 潮讯站原接驳 | 同版本原生双向通过。 | [原生输入](evidence/te-g23-r01-s3/first-native-access.json) · [实机 JPEG](evidence/te-g23-r01-s3/03-tide-hall-unchanged-apron.jpg) |
| 晴天航行 SHA 溯源 | 日志 `39ba5a0b` 和报告 `d57ad946` 的完整 `godot/` 树、资产树和采样链逐项相同。原 1794 帧、59.766063 FPS、P95 19.310 ms 作为既有证据继承。 | [原始命令和输出](evidence/te-g23-r01-s3/sunny-sailing-provenance.txt) · [原始条件](evidence/te-g23-r01-qa/sunny-sailing-conditions.txt) · [原始帧](evidence/te-g23-r01-qa/sunny-sailing-frames.json.gz) |

保留首轮汇总 `ok: false`。该轮杂货铺退出通过，沿用的柜台瞄点触发招牌，未打开兑换界面。后来在同一生产源码单独以店员为目标，定向原生检查全过。真实成交沿用原独立 QA 记录。[首轮原始汇总](evidence/te-g23-r01-s3/first-native-access.json) · [独立 QA 原成交](evidence/te-g23-r01-qa/native-trade.json)

沿用 R01 既有空间、性能、生命周期、存档、航行和历史能力证据及其覆盖边界。生产仅涉及 R01 旧店接驳、咖啡馆路点与旧活动位姿兼容，资产许可沿用现有记录。产品实机签收待负责人。[本地试玩与逐级回退](../docs/engine/TE-G23-R01-S2.md#本机试玩) · [质量台账](../art/QUALITY_BACKLOG.md)

## R01 S3 · 最终定向独立 QA 交接

**定向独立 QA PASS（整体 PARTIAL）· 工程门禁建议 READY_TO_ADVANCE · 产品门禁 HOLD（待负责人实机签收）· 等待 ChatGPT 最终外审。**

分支 `te-g23/town-production`，工作树 `HS09-TE-G20`。实际被测生产源码 `b929db8b619287442f7e6bb0f175aa89d54b4e18`（本轮 QA 零生产源码修改），开发接管本地 HEAD `01da4d18ad0f31dbdc3287a470d77bdbddaab71d`，已匿名核对[第一次开发公开快照](https://github.com/lancelee2026/tidehaven-coastal-study/commit/ec4bbdd0faac0b837f3d77c6342533ddf817e139)生产文件及交接数据。最终 QA 本地 HEAD 记于第二次公开快照提交说明。

原生环境为 Apple M4 Metal Forward+、1920×1080、G12-A、Medium、FSR2 0.77，各用例使用独立 `/tmp` 隔离槽，F9 仅用于初始夹具定位，全部通行、对话、UI 兑换、坐立、天气切换与 F5/F9 均走原生键鼠输入注入。

| 验证项 | 独立 QA 结果 | 原始证据 |
| --- | --- | --- |
| 杂货铺北坊接驳（原 P1） | **PASS（建议关闭 P1）**。由北坊主巷进店、与店员原生对话并点选 UI 兑换（陶杯 0→1、贝壳值 8→6、船货仓不变）、正常出门回主巷。原阻断水平点 `(-26.64688, -213.8344)` 双向最近距离 0.0032 m / 0.0039 m，偏轴约 0.29 m 双向通过。原点附近四段 361 个玩家胶囊物理帧全程着地（0 失地），209 帧滑动接触命中 `grocery_harbor_entry_collision`。 | [原生动作](evidence/te-g23-r01-s3-qa/grocery-native.json) · [胶囊物理帧](evidence/te-g23-r01-s3-qa/grocery-physics.json.gz) · [实机 JPEG](screenshots/te-g23-r01-s3-qa/01-grocery-north-court.jpg) |
| 咖啡馆门廊与店员（原 P1） | **PASS（建议关闭 P1）**。保留原身份、碰撞、对话及 24 秒门廊活动。柜台时相双向进出、对话、海窗长凳落座/起身及离店通过；新门廊休息点 `[3.18, 0, 3.85]` 停留期间双向进出、对话、关系与原生 F5 通过；新进程原生 F9 恢复 `18.28→17.95 s / target 4 / direction -1`，往返门口两次相遇让行无卡死（撤退 1.30 / 1.35 m），自然完成回柜台（34 s）及再回门廊（24 s）巡回；雨夜避雨（`shelter`）与切回晴天恢复正常活动（`activity`）冒烟通过。 | [柜台与坐立](evidence/te-g23-r01-s3-qa/cafe-counter.json) · [门廊停留](evidence/te-g23-r01-s3-qa/cafe-porch-dwell.json) · [跨进程 F9/巡回/避雨](evidence/te-g23-r01-s3-qa/cafe-reload-patrol-weather.json) · [门廊 JPEG](screenshots/te-g23-r01-s3-qa/02-cafe-porch.jpg) · [落座 JPEG](screenshots/te-g23-r01-s3-qa/04-cafe-seated.jpg) |
| 旧 R01 存档兼容与入口隔离 | **PASS**。以既有 R01 S2 实际落座 F5 档独立副本测试：R01 将原门廊停位 `[2.398, -0.022, 3.675]` 恢复至 `[3.18, 0, 3.85]`，保留 `20.20 s / target 4 / direction -1`；v3/G22/G21/G18 各自新槽均拒载（`INCOMPATIBLE_TOWN_LAYOUT`）、源文件校验值未改且运行末点保留原 `[2.4, 0, 3.85]`。 | [旧档与隔离合约](evidence/te-g23-r01-s3-qa/save-isolation.json) |
| 局部回归与短观察 | **PASS**。潮讯站已修复接驳原生双向冒烟通过；北坊受影响 9 路点连续通行通过，20.453 s 短观察 1223 实绘帧 / 59.80 FPS / P95 19.378 ms（仅作局部短观察，不替代正式 30 s 窗口）。 | [潮讯站冒烟](evidence/te-g23-r01-s3-qa/tide-hall-regression.json) · [北坊冒烟](evidence/te-g23-r01-s3-qa/north-court-regression.json) · [潮讯站 JPEG](screenshots/te-g23-r01-s3-qa/03-tide-hall-unchanged-apron.jpg) |
| 继承证据与未测边界 | 生产变更限于原 3 个文件，沿用 R01 既有三段 30 s 正式性能（含已由 ChatGPT 关闭疑点的晴航溯源）、同进程双趟生命周期、完整历史存档及 G22 航行矩阵。负责人产品签收、人工音画、Windows 及原生分辨率仍 **NOT_RUN**；保留全部历史失败记录及非阻断质量待办。 | [本地试玩与回退](../docs/engine/TE-G23-R01-S2.md#本机试玩) · [唯一质量台账](../art/QUALITY_BACKLOG.md) |
