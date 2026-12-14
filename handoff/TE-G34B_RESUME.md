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

## 独立 L2 QA · 第二次许可过滤交接

2026-12-14，研发总控批准定向独立 QA。唯一正式树 `HS09-TE-G20`，分支 `te-g31/home-life`，开工本地开发 HEAD `6afba315a8d2f8f4007b097adda942b86147ff47`，固定受测源码 `934658a7b88eef051c148b4bb955d505d69dc79f`，第一次公开开发快照 `f79ced15e8aa2c2f9a80838b1c15a5e81fdfac76`。前一阶段 G34-A 源码 `039200119b52cfa404c1d746258063d44434f246`，G34-A 固定独立快照 `47aaf429a5d3993623ff093651f42a113b49a2a7`，保留 APPROVED_PARTIAL 与 OP-12 OPEN。受测源码、资产和冻结剧本零变更。

### QA-B04 · 两段正式性能窗

Apple M4、Godot 4.7.2、Metal Forward+、1920×1080 Medium、FSR2 .77、60 cap/VSync。全栈实效 manifest，实际成熟猫 51 个动作，两个正式窗各 6 个同 PID 与出生时序的宿主样本，均 AC_FULL/nominal。每段仅一次有效测量。键鼠注入经实际下潜和持续游动，起始水柱夹具在原始记录中。计时期间每段的目标动物按正式逻辑持续挂载，代表性视野、海床就绪和无停表/菜单均记录。GPU 帧计时缺测。开发失败样本 outer-3（23.996 ms）原样保留。

| 窗口 | 秒 | 帧 | 实游 m | FPS | P95 ms | nearest-rank P95 ms | P99 ms | Max ms | >50 / >100 ms |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| [外海](evidence/g34b/independent/outer-attempt2-run.json.gz) | 30.693650 | 1662 | 82.34 | 54.148 | 22.457 | 22.748 | 26.579 | 64.202 | 3 / 0 |
| [近礁](evidence/g34b/independent/reef-attempt1-run.json.gz) | 30.818109 | 1843 | 67.18 | 59.803 | 20.987 | 20.992 | 22.962 | 99.978 | 1 / 0 |

既定 `floor((n-1)*p)` 和 ≥45 FPS、P95 ≤23.012 ms 口径均维持，两窗 PASS_SCOPED。nearest-rank 仅作敏感性观察。外海已过原门槛，无需因性能另跑 OFF 对照。报告中的 OFF 仅用于存档与功能回退。首个受限启动在生效前退出、无出生凭据，标 TEST_INVALID，保留 supervisor 原件和负样本。 [逐帧复算、DC/tris、内存、整机接口功耗](evidence/g34b/independent/performance.json)

从原泊位开始的独立自然航路获得外海初挂函数 0.947 与 1.375 ms，同帧间隔 16.642 与 15.525 ms。真实远离后外海组 1→0→1，离返挂载函数 0.853 ms，对应帧间隔 16.753 ms，缓存 4 个网格维持有界。连续窗的起点夹具首帧缺前一采样，原始 previousFrameMs 首值不用于首挂载单帧判定；有效独立冷挂取航行记录。保留开发阶段异步资源就绪时序下的 169.863 ms 首次函数样本，当前进程冷挂样本与长期或 OS 缓存冷启的等价性未验证。OP-25 / PERF-THERMAL-01 P1 OPEN，SEA-01-LIFECYCLE-EQUIV、ENG-12 维持原状态。 [离返与首次挂载](evidence/g34b/independent/voyage_compact-attempt2-run.json.gz)

### QA-B01 · 许可、航线与鲸豚

对固定 BlueTime 原始字节重算 29 项 Git blob/SHA-256，四种新模型的派生文件和实际 GLB 面计数与清单一致，核对彩色 sRGB、适用线性法线、UV 转换及共享水下光学。Grab3D 海豚/鲸保留 CC0 与 AI-assisted 披露，铜带蝶鱼为 Dsanchez13 CC BY 4.0，盘鲍为 ffish.asia / floraZia.com CC0。 [资产核查](evidence/g34b/independent/asset-audit.json)

只夹具放置玩家至原泊位，船留原锚位。真实驾驶 87.14 m 到外海，E 离艇、下潜观察三只生物，空格上浮并 E 返同一 hull ID。首轮跟拍远离艇后，重登动作未完成，保留原记录。一次正常入口有界复测确认返艇并完成外海组离返。原生观察的网格长度 2.799、2.239、15.399 m；实际相机 9.37、11.24、16.02 m。可见段相邻采样最大位置增量约 0.629、0.621、0.394 m；三只均记录完整尾拍、连续位移，保守体包络离床最小 17.307、18.041、6.092 m，距水面最小 4.358、3.055、7.794 m。可见鲸的最大相邻朝向变化约 1.56°。原捕捞接口对三 ID 返回 NOT_FOUND，运行网格无碰撞体。受测为固定巡游，未覆盖迁徙、跃水或负责人音画感受。鲸鸣延期至 AUDIO/LIFE-ART。 [实际行为](evidence/g34b/independent/voyage-attempt1-run.json.gz) · [鲸](evidence/g34b/independent/qa_whale_pass.jpg) · [海豚](evidence/g34b/independent/qa_dolphin_pass.jpg)

### QA-B02 · 近礁净空、附岩与屋内停更

在真实礁肩获取 21.467 秒轨迹，以运行网格真实 AABB 和实时朝向形成包络，检测物理已注册的岩体/地形。四条鱼均可见，各 185 个采样，行程 21.32 / 22.56 / 23.93 / 25.08 m。第三条在 (46.013, −1.352, 14.223) 处，鱼体包络命中一个静态体一次，前后两点均清空，相邻 118 ms 垂直变化约 0.184 m。判 **PARTIAL，OP-16 / LIFE-ART P2**，可见网格或鳍穿模未从该保守包络接触直接确认。其余三条在观测期间未命中。既有新物种 shader 接线与资产原件一致，OP-13 则继承锁定源码的材质实测：旧残舱鲱鱼含 UV 和嵌入底色，A03 通用覆盖缺鱼底色采样。独立原生 E/J 及旧采集回归通过，OP-13/14 原品质债保留。

三只盘鲍独立双向穿面射线核对同一实际岩体、法向点积约 1，接触误差低于 0.001 mm。两次进程真实由外侧向内靠近取得三只，实际离返后 3 个稳定 ID、挂载数量、锚点、法向一致。近礁实际组卸载与重挂，缓存四个网格有界。使用标注的小屋站位后实际室内谓词成立，新增组数为 0，两个生态更新计数 2 秒严格不变。盘鲍原采集接口返回 NOT_FOUND，实采映射留 G34-C 待批。 [轨迹、碰撞和附岩](evidence/g34b/independent/habitat-attempt2-run.json.gz) · [蝶鱼](evidence/g34b/independent/qa_reef_copperband.jpg) · [盘鲍](evidence/g34b/independent/qa_reef_abalone.jpg)

### QA-B03 · 泥蟹、防重复采集与再生边界

同一个正常生成的 `g21_crab:0:1:3` 实游进入和离开触发带，前置距离 4.471 / 3.696 m，计数 0→1→2。第一惊无 RNG，第二惊 roll .833571，保留自然侧逃。生产概率按 0、.10、每次 +.04、封顶 .28；第三惊只注入 RNG seed 13，真实接近触发 roll .062118。实测扬沙、钻入、隐藏拒捕、原 ID 再现及原生 E 0→1。采后真实水面跨块到 (146.611, −0.475, 13.420)，原实例移除，返回原 ID 的新实例，采集仍拒绝，背包保持 1。隐匿状态尚未结束时直接跨四个分块的卸载/重入未覆盖，水中瞬态不承诺持久化。返陆链路观察到原 renewable 从 false→true、generation 仍为 1、背包保持 1。独立驱动未抵预设陆上终点，未留下返陆阈值的独立位移/时间逐点证据，生产契约再生定为 PARTIAL，保留原实现 55 秒且 LAND 距资源 >22 m，以及 `existingRecovery=false` 的原始断言。 [事件、跨块及采集](evidence/g34b/independent/crab-attempt2-run.json.gz) · [玩家相机](evidence/g34b/independent/05_crab_returns.jpg)

### QA-B05 · 隔离存档与定向回归

从固定的合法旧隔离 B 档水下姿态启动，实际 F9 由 (62.472, −25.903, 55.949) 恢复至同一水柱 (62.472, −0.476, 55.949)。实际 R 偏离天气后 F9 恢复，实际 F5 后串行 ON→OFF→ON。核对 schema2.1.0 / townStory:g33b / residentLife v3、非空背包/货仓、采集和 renewable、任务进度、原手记与关系。六个居民姿态 ID 全在，三条已有显式关系及其余三位缺省关系语义保留。同源码原沉船发现/E/J/N/Y/F、旧扇贝 E 实采、原泊位交通与成熟猫 51 个动作取得定向证据。十个真实主备路径完全一致；锁定范围 `godot/`、`docs/story/` 零差异。 [跨进程字段记录](evidence/g34b/independent/isolation-chain.json) · [真实档指纹](evidence/g34b/independent/real-save-fingerprints.json) · [生产零差异](evidence/g34b/independent/zero-production-diff.json) · [原沉船](evidence/g34b/independent/wreck-attempt1-run.json.gz)

### 结论、复现与范围

**G34A_CLOSEOUT=APPROVED_PARTIAL · INHERITANCE_GATE=PASS_SCOPED · ASSET_GATE=PASS_SCOPED · HABITAT_GATE=PARTIAL · ECOLOGY_GATE=PARTIAL · DEV_GATE=READY_FOR_REVIEW · QA_LEVEL=L2 · QA_STATUS=PARTIAL · ENGINEERING_GATE=READY_FOR_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · RUNTIME_GATE=ATTESTED。** 本页对应第二次许可过滤 QA 交接，HANDOFF_GATE 以推送后匿名逐字节核验回执为准。正式性能两窗通过，当前局部净空与再生取证边界交总控最终判断。人工实鼠、音画、Windows 和长时等价热态 NOT_RUN。退出时既有 Texture RID 告警继续保留 ENG-12。OP-12/13/14/15/16/22/25、历史失败、SEA-01-LIFECYCLE-EQUIV、ENG-12、RENDER-JITTER-01、猫商用许可 P0 及居民美术债维持既有边界。G34-C / ENV-ART / LIFE-ART 待单独批准。

独立驱动复现示例。独立性能两窗已有正式有效样本，复现命令供外审使用。生产试玩使用上方现役监督命令。回退仅将 `--g34b-marine-ecology` 改为 `--no-g34b-marine-ecology`，每次新隔离槽；保留 G34-A。三个存档进程用合法私有 B 档副本串接，全程不接触真实档写入。

```sh
D="$(mktemp -d /tmp/te-g34b-iqa.XXXXXXXX)"
bash tools/godot/g34b/run_independent.sh "$D" outer
```

[独立索引：原始逐帧与行为、宿主/监督、失败及玩家相机](evidence/g34b/independent/index.json)

WSL1.0 开工根目录 14,308,356 KiB，交接前 14,316,564 KiB，可用 47,600,000 KiB。共享对象库 HS09-T01.6/.git，现有公开树 .hs09-github-snapshot。两树开工干净，新增完整工作树 0。

## Lance 裁决 · 2026-12-14

G34-B 技术 APPROVED_PARTIAL，ENGINEERING_GATE=READY_TO_ADVANCE。原独立 QA_STATUS / HABITAT_GATE / ECOLOGY_GATE 均为 PARTIAL，外海和近礁正式窗口 PASS_SCOPED，PRODUCT_GATE / PRODUCTION_GATE=HOLD。原蝶鱼 OP-16、泥蟹现有再生断言 false 与隐匿跨块留项、OP-25 长热和历史失败保留。G34-C 获准按新执行令从 C0 开始，盘鲍物品／经济、持久观察与存档契约待独立批准。 [G34-C C0 接力](TE-G34C_RESUME.md)
