# TE-G34B · 海洋生态恢复

2026-12-14 · PF2.0 L2 · 第一次开发交接

G34-A 获 Lance 批准技术 APPROVED_PARTIAL 收口，工程 READY_TO_ADVANCE。原独立 QA PASS_SCOPED、产品/生产 HOLD、OP-12 OPEN。正式树 HS09-TE-G20，开工 HEAD `6e9154f3b54d7c37591879b4b3dee7c0c4854627`，锁定生产 `039200119b52cfa404c1d746258063d44434f246`，合法公开基线 `47aaf429a5d3993623ff093651f42a113b49a2a7`。开工双树干净，新增完整工作树 0，根目录 14,274,236 KiB，卷约 45 GiB 可用。G34-A 原 23/52 匿名核验口径留在其交接，本轮补验独立记录。

## Gate B0

固定 BlueTime `72c124f6d396ff4caee53944c37db42bcc63d807` 的源码 blob、历史纹理和模型指纹见[逐项清单](evidence/g34b/b0-provenance.json)。从当前全栈的实际海床函数采 3,640 个外侧/浅礁网格及 288 个近礁射线点。海豚与鲸采用纵向隔开的现有水柱，保留松弛的自然巡游。测绘不当人工试玩。[原始测绘](evidence/g34b/b0-run.json.gz)

| 对象 | 历史能力、继承与布局 |
| --- | --- |
| 宽吻海豚 | Grab3D CC0、AI 辅助。母版 71,906 面，历史 11,000 三角；底色、法线，2.80 m 和 0.80 比例同伴。原 `sea-life.ts` 二只异相、尾鳍滞后与推力脉冲，复用至外水 (78,22) 一带。Oasis 决定历史锚点，当前选择固定可达航线。 |
| 座头鲸 | Grab3D CC0、AI 辅助。原 GLB 109,991 面，历史 18,000 三角。历史 `render.ts` 有慢速椭圆平移、切线朝向和顶点尾鳍形变，未找到历史真实鲸鸣，92→46 Hz 反馈音由振荡器生成。沿海域现有水柱 (105,32) 的椭圆实现慢速巡游，采用历史几何 0.70 倍约 15.4 m，复用历史尾鳍顶点变形。 |
| 铜带蝶鱼 | Dsanchez13 CC BY 4.0，保留历史 3,688 三角、底色/法线，0.46 m。历史为四只与蓝吊交错近礁; 继承侧向鱼尾波形，沿约 (47,11) 的外礁顶与岩肩游动，保持原蓝吊及鲱鱼。 |
| 皱纹盘鲍 | ffish.asia / floraZia.com CC0。历史扫描 714,210 面，去标尺及重烘焙后的 8,188 三角和底色，约 0.23 m。使用真实岩面法向落位。旧 `catch-log.ts` 有捕获类别、任务与分值，现行没有批准的新物品/兑换映射，实采、任务、掉落和奖励归 G34-C 待批。 |
| 礁岸泥蟹 | 继续复用现行有许可的 5,382 三角甲壳、现行步态、砂底路线、捕捞 ID 与重生。历史 `longEscapeChance` 首次 0，第二次 0.10，其后每次 +0.04、最多 0.28；仅在有净空的砂底执行，扬沙、隐匿及离开触发带后再现。 |

OP-13/14 初核区分 A01 鲱鱼着色器与 G28 残舱鱼的 A03 通用道具覆盖。四种恢复动物分别核对底色、纹理方向、法线和深水吸收。全物种共因留 LIFE-ART。没有海域、经济、公共渲染/物理架构或存档契约的审批依赖。


**G34A_CLOSEOUT=APPROVED_PARTIAL · INHERITANCE_GATE=PASS_SCOPED · ASSET_GATE=PASS_SCOPED · HABITAT_GATE=PASS_SCOPED · ECOLOGY_GATE=PARTIAL（海豚／鲸巡游／蝶鱼／泥蟹 PASS_SCOPED；盘鲍观察 PASS_SCOPED、实采 DEFERRED）· DEV_GATE=READY_FOR_REVIEW · QA_LEVEL=L2 · QA_STATUS=NOT_RUN · ENGINEERING_GATE=READY_FOR_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · RUNTIME_GATE=ATTESTED**


## 开发候选与风险裁决

`--g34b-marine-ecology` 默认关闭，依赖 G28/A03 实际候选链。正常测试同时启用 G34-A 与 G33-B。沿用海床、海面契约和光学，不增世界坐标、经济、持久任务、存档键或新物品，深水大生物和盘鲍无采集注册。鲸、海豚、蝶鱼使用真实网格和连续轨迹，盘鲍是正常环境附岩观察模型。历史代码复核确认鲸有 `render.ts` 慢速更新与尾鳍顶点变形，已恢复，早期对缺失动作的保守判断由此补正。历史 92→46 Hz 合成提示音不当鲸鸣移植。

| 物种 | 开发证据 |
| --- | --- |
| 宽吻海豚 | 两只异相二次尾部形变，旧推进脉冲与一大一小 2.80 / 2.24 m 比例；从海上起点实际键鼠游入观察范围。 |
| 座头鲸 | 复用 18,000 三角网格，运行 15.40 m × 4.36 m × 9.31 m，开阔深水区缓慢转向并播放历史波形。海豚、鲸均无可采集或伤害接口。 |
| 铜带蝶鱼 | 四条在原礁肩与蓝吊并存游动，原有底色/法线按原纹理行和色域采样。局部鱼道以现有岩面碰撞探针保护净空。 |
| 皱纹盘鲍 | 三只用实际岩面碰撞命中与法向固定，保留 0.23 m 历史规格。观察通过，实采与经济字段待批准，归 G34-C。 |
| 现有泥蟹 | 同一个正式个体两次由真实游近触发，前置距分别 4.47 和 3.70 m，独立重新武装，计数 0→1→2。第二次随机数 0.664，未钻沙。第三次只注入 RNG seed 13，仍由游近触发，roll 0.062，发生扬沙、钻沙、隐藏，隐藏时现有采集 API 返回 NOT_FOUND，游离后同 ID 再现并以原生 E 从 0→1。已核对旧 55 秒/返陆 22 m 再生契约和已采标记，完整第二次自然再生沿用 G21 历史证据，未重跑。 |

固定全栈 Apple M4 / Godot 4.7.2 / 1920×1080 Forward+ Metal / Medium FSR2 .77 / 60cap + VSync，外海与近礁分别录制 13 秒开发窗口。外海 707 帧、13.115 s、**53.907 FPS / P95 23.006 ms / P99 25.780 ms / Max 117.864 ms**，接近门槛。近礁 776 帧、13.056 s、**59.435 FPS / P95 21.185 ms / P99 23.510 ms / Max 84.041 ms**。受测最小保守包络离床为鲸 7.538 m、海豚 18.226 / 19.283 m、蝶鱼 0.140 m。外海实际离返区域挂载 1→0→1、屋内 0，缓存两外海网格有界；外海冷首次挂载函数 169.863 ms、离返挂载约 11.903 ms，近礁首次函数约 27.584 ms。孤立长帧与挂载开销分别留档，OFF 版本无新增物种与钻沙。外海名义采样气候 nominal/fair，礁区 fair，均为 AC_FULL。首轮外海 P95 23.996 ms，保留。候选用历史 UV 行和鲸尾公式修复外观，减小组挂载半径、异步预载、按单个体距离节制离屏更新，未改公共画质。每帧三角面与 DC、实际路线/生物状态、PID/birth、热态、电源和原帧时在索引；GPU 计时 NA。正式 30 秒和等价长期热态留独立验证，OP-25 原状态保留。

**OP-13/14 定向核对**。实际运行的六个 G28 残舱鲱鱼仍有嵌入底色和 UV，但绑定了 A03 通用道具 shader，现有覆盖只有色常量及光学输入，没有鱼底色 sampler。此实证归既有 OP-13，不外推其为全物种共因。新鱼/鲸的真实覆盖已核对，盘鲍底色亦随固定岩面视觉证据提交。[实机材质记录](evidence/g34b/material_probe-1-run.json.gz)

**兼容和有界回归**。同一合法既有富 B 存档三进程 ON→OFF→ON，原生 F5/F9、R 偏离复原、非空背包及货仓、旧手记与任务、六居民关系、G34-A 及原存档 schema 均取得定向证据，十真实档不变。早期瞬时比较把整数和 JSON 数字混比，保留 false；最终按物品 ID 归一数值并双向实读。生产代码未改档。固定同一源码下，原沉船用一次海面起点夹具完成实际下潜、旧东尾和右舷、E/J、N/Y/F、原扇贝实采、空格上浮。原泊位仅夹具放置玩家，船保持泊位，实际键盘起航到外海，直线离泊位 87.32 m。E 下水、原生下潜遇见三只外海动物，上浮后 E 重登同一 hull 实例。鲸海豚还使用真实玩家相机的站位夹具补全身观感图，生物按正式轨迹活动。

**工作区与失败证据**。锁定生产源码 `934658a7b88eef051c148b4bb955d505d69dc79f`。正式树相对锁定源码仅新增交接、台账与测试驱动，生产范围零差异。CC0／CC BY 4.0 的运行衍生资产准予入过滤快照，试用猫、原扫描母版、隔离/真实存档字节和个人路径均留受控归档。原始编译失败、编辑器导入结束过早与 G30 动作回退、首个外海超线、泥蟹初次站位造成计数已开始、早期读回数值类型断言的原件均保留。

[证据索引](evidence/g34b/index.json) · [资产许可](../godot/assets/reef/LICENSES.md) · [逐物种来源及转换清单](../godot/assets/reef/g34b/provenance.json) · [开发性能复算](evidence/g34b/performance-recalculation.json) · [十真实档指纹](evidence/g34b/real-save-fingerprints.json) · [生态布局俯视图](evidence/g34b/DEBUG_SURVEY_CAMERA-habitats.png)

## 实际试玩与回退

在唯一生产树使用既有严格监督入口。由小屋前海岸向外潜游，近礁观察位约 W(47, 11)，外海观测水域约 W(78, 22) 与 W(105, 32)。N/Y 沿用水肺与面镜，F 手电、E 旧交互、J 旧手记。F10 结束；每次新临时槽。

```sh
D="$(mktemp -d /tmp/te-g34b-play.XXXXXXXX)"
TIDEHAVEN_THERM_HELPER=/tmp/tidehaven-thermal-01/check_thermal \
bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$D" \
  --runner "$PWD/tools/godot/g33/story_b_playtest.gd" -- \
  --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
  --g34a-wreck-exploration --g34b-marine-ecology --g32-check g33b_playtest \
  --g32-source 934658a7b88eef051c148b4bb955d505d69dc79f
```

回退另建槽，将 `--g34b-marine-ecology` 换为 `--no-g34b-marine-ecology`，保留 `--g34a-wreck-exploration`。自动开发验证改用 `tools/godot/g34b/develop.gd`，传 `--g32-check g34b_development --g34b-case outer`（也可用 `reef`、`crab` 或有兼容 B 档副本的 `save`、`rollback`、`replay`）。测试开发入口均使用正式候选逻辑；坐标起点和 RNG 夹具在记录中标明。人工实鼠、主观音画、Windows、长时资源等价未验，G34-C、ENV-ART、LIFE-ART 均未启动。
