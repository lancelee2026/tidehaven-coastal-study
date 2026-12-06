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
