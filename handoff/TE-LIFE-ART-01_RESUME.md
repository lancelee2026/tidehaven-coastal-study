# TE-LIFE-ART-01 · 独立 L2 定向复验

2026-12-15 · QA **PARTIAL**，工程 **READY_TO_ADVANCE_RECOMMENDED**，产品与生产 **HOLD**，Lance 美术签收 **NOT_RUN**。锁定生产 c62fffdeea0519a3cfb441d9c8f7b5912c022b60，第一次许可过滤开发快照 432f60affdf730e183ca6b42fcaa11dcb5558395。

已复核实际材质绑定及回退、原生离返、存档安全上浮、数据保全和原生游离。新鲜 C 档跨进程 **PASS_SCOPED**。近礁 30 秒 **PASS_SCOPED**，残舱 30 秒 **PASS_SCOPED**，热态等价 **PASS_SCOPED**。美术样本和资源常驻 **PARTIAL**。19 个真实路径前后相同，生产源码、资产和冻结剧本零差异。

[独立报告](evidence/life-art-01/qa/REVIEW.md) · [原始证据索引](evidence/life-art-01/qa/index.json) · [独立门禁](evidence/life-art-01/qa/gates.json)

---

# TE-LIFE-ART-01 · 海洋生物材质与水下光学接入

2026-12-15 · L2 开发快照。Lance 已批准 ENV-ART-01/R01 技术 APPROVED_PARTIAL。独立 L2 PASS_SCOPED，A 美术与常驻内存 PARTIAL，OP-17 OPEN。保留原路肩范围，无 R02。猫与海仍列最高品质优先。LIFE-ART-01 开发裁决 **PARTIAL**，残舱鲱鱼和砂海星有肉眼可辨的纹理、色层改善，浅礁冠螺与刺参仍偏淡，交总控与 Lance 实看。产品、生产 HOLD。

| 固定事实源 | SHA／版本 |
|---|---|
| 变更前生产 | `c7078db8744f9509024f49be09d2f29c2f5686ec` |
| 生产树实际 QA 后 HEAD | `803369cd142d790d18efcebdc33eeeed4b1e9cc7` |
| 许可过滤公开父快照 | `01ba3245bc521a73d8afcf17676322fc9553a87f` |
| 本次受测生产 | `c62fffdeea0519a3cfb441d9c8f7b5912c022b60` |
| 海洋历史源 | `bluetime@72c124f6d396ff4caee53944c37db42bcc63d807`，原只读史料见仓库 |

[上阶段独立证据](evidence/env-art-01/r01/qa/REVIEW.md) · [本轮原始索引](evidence/life-art-01/index.json) · [完整门禁](evidence/life-art-01/gates.json)

## M0 · 现役绑定与根因

在锁定版本先采集运行绑定。复用 ReefLife、G20/G21 分块、G25、G26、G28、A01–A03、G34A/B/C 的现役世界入口。七个采样阶段包含开局、浅礁、近看采集点、残舱、外海、深礁标本及远侧峡谷。逐真实 `MeshInstance3D`／`MultiMeshInstance3D` 和 surface 记录原材质、实例 override、逐面 override、实际 active material、UV／顶点色／法线／切线、颜色空间、纹理及路径、参数、LOD 可见范围、批次实例数、采集或观察身份。统计是每阶段可见标志和挂载实例，画面遮挡和动态姿态另记。现行证据含 123 个实际表面变体，历史清单 21 项逐条对账，其中 20 个种群／生态组合已在运行中挂载、1 项为原配套体系，另列藤壶与岸上采集道具。旧 G07 静态鱼团隐藏、替代关系与当场不可见表面各自标出。未开启的旧模式、未经过的远处分块及完整历史行为以未覆盖或继承状态记入原条目。

| 对象 | 实际根因 | 本轮决策 |
|---|---|---|
| 残舱六条太平洋鲱鱼 | 原模型有 UV、`herring-color.jpg`，A03 扫到旧 StandardMaterial 实例后分配的道具 shader 没有生物底色 sampler。 | 恢复同一 CC0 原底色，通过独立局部薄材质调用现有水柱下行传输和焦散。 |
| 残舱 2 砂海星、4 铅笔海胆 | 同一 A03 覆盖丢下 `star_albedo_cc0.webp`／`urchin_albedo_cc0.webp`；相同物种的 G26 浅礁变体本来正常。 | 原贴图和原壳体颜色因子接回，限定 G28 的直接生物节点。浅礁同物种保留原材质。 |
| 冠螺、刺参 | 原 StandardMaterial 底色实际有绑定，冠螺的 G16 复原 UV、线性切线法线也在。浅礁日照下两件明显泛浅，老 shader 缺既有 reef_optics 下行通道。 | 原扫描颜色与 PBR 数值接入既有光学。螺体纹路仍浅，刺参有效减弱陆生粉白感，细节与光泽仍有原资产债。 |
| 蓝吊、小丑鱼、浅礁砂海星、蝶鱼、盘鲍、鲸豚 | 原有材质和真实底色 sampler 工作。G34-B/C 稳定身份、锚面和渔获不动。 | 正向控制。扇贝有色图，原双瓣及采集继续使用；本轮未证实需改其材质。 |
| 海草、珊瑚、藤壶 | 原 A02 岩台与草簇仍使用原植物、珊瑚 shader；藤壶保留原 A03 光学阶段。 | 不拆批、不替换网格、不改变水流或摆位。海草陆生感为后续形态诊断。 |

[可读物种清单](evidence/life-art-01/species-summary.csv) · [逐物种材质矩阵](evidence/life-art-01/species-matrix.json.gz) · [锁定版本原始实机](evidence/life-art-01/m0-run.json.gz) · [合法资产及署名](../godot/assets/reef/LICENSES.md)

## M1 · 施工与同机位前后

生产只有 `main.gd` 的 A03 调用接入、`sea_art_a03.gd` 的有界绑定和 `reef_life_surface.gdshader` 三文件。完整 G34-C/A01–A03/S2-B 才启用。G28 以真实鱼根、作者资源路径和舱内直接父系排除误覆盖。六鱼的数量、锚点、缩放、轨迹参数和模型保持。冠螺和刺参复用旧生成功能的原扫描原型，原型派生到现有采集点。保留冠螺原法线强度、独立 UV、原粗糙度和原金属度。局部 shader 以已验证 G34-B 的纹理接入写法为模板，使用正常受光 PBR，已有 ReefWater 负责相机至表面的雾，物种材质只接下行日照；公共 include、FFT、海洋、灯、雾和曝光源未修改。深舱继续使用原手电路径。复用现有 A03 按需太阳参数更新和同种缓存，0 新网格、贴图、灯、节点或常驻更新器。

| 真玩家相机 | BEFORE | AFTER |
|---|---|---|
| 残舱鲱鱼近 | [原始帧](evidence/life-art-01/herring-near-before.jpg) | [原始帧](evidence/life-art-01/herring-near-after.jpg) |
| 残舱鲱鱼中 | [全幅](evidence/life-art-01/herring-mid-before.jpg) | [全幅](evidence/life-art-01/herring-mid-after.jpg) |
| 残舱砂海星 | [全幅](evidence/life-art-01/wreck-star-before.jpg) | [全幅](evidence/life-art-01/wreck-star-after.jpg) |
| 浅礁冠螺 | [全幅](evidence/life-art-01/conch-before.jpg) | [全幅](evidence/life-art-01/conch-after.jpg) |
| 浅礁刺参 | [全幅](evidence/life-art-01/cucumber-before.jpg) | [全幅](evidence/life-art-01/cucumber-after.jpg) |

12 个机位通过眼位、朝向、FOV、深度、曝光与晴天天气配对。固定机位是同一真实 player.camera 的诊断摆位，忽略宿主指针，海浪、草和鱼保持运行。鲱鱼近景原样保留，其余单张全幅 1920×1080 压缩后发布，原文件 SHA 在索引。前后鲱鱼分别有 33/34 帧，公开并排动态使用两边各 33 帧。原生潜入的手电照片和帧窗另取，两个版本手电状态相同，原生机位及鱼相位随输入变化。 [原生下潜与手电画面](evidence/life-art-01/native-held-flashlight.jpg)沿岸观察保护图保留实际海面俯视、水下平／俯／仰视、G34-B 盘鲍和正常砂海星。 [标注位置](evidence/life-art-01/where-to-look.jpg) · [动态对照](evidence/life-art-01/herring-dynamic-before-after.mp4) · [正常物种与光学定位对照](evidence/life-art-01/protected-water-views.jpg)

## M2 · 原生验收与限制

- 近礁和残舱从各自明示的水面起始夹具进入，位置就绪后使用真实 N/Y、Ctrl、相对鼠标、W；残舱按原 G34A 三角可逆路线游入，F 启用既有手电。近礁实际观测蝶鱼入手记，J 打开面板，原生 E 得到一只盘鲍与一只冠螺。残舱通行后原生 E 取得旧扇贝。资源 ID、采集碰撞、再生和经济源文件零差，故障注入及长期再生继承历史证据。
- F5/F9 为 **PARTIAL**。首轮原生 F9 实际保留 XZ 并从约 Y−2.637 上浮，符合既有 `PlayerController.apply_pose_dict` 的安全上浮规则，而原脚本要求原深度。第二新进程加载首轮原字节，现场确认两件非空背包和蝶鱼观察、同水柱复位。原生 F5 轮转后，旧主档与新备份字节一致，新主档哈希与 F9 前后指纹一致。玩家实际游离约 0.74 m，再 F9 回到原 XZ，但未抵达诊断指定的水下转向点，复合断言仍 false。保留两次失败与证据，止于两次；未改存档源码或把失败重标成整项 PASS。
- 原生上浮、离开近礁流送圈到 X8.293、返回及重潜通过。记录 ReefShoulder 的实际释放一次、重挂一次，缓存网格数保持 4，刺参原绑定完好。展示 ON/OFF 恢复原 G28 道具覆盖与冠螺、刺参原 StandardMaterial。G34-C 关闭旧入口实机仍沿原材质，ENV-ART-01 R01 完整保持。每次真实隔离启动留 PID、出生、热监督与退出记录；12 主备＋7 辅助真实路径存在性、类型、尺寸及哈希完全一致。
- OP-13 动态纹理随鱼运动，被动悬游行为保留。OP-15 海龟实际取 14 个时间样本，浅礁龟在视锥内，俯仰跨度约 0.084 rad、滚转约 0.64 rad。完整龟步态周期和逐鳍人工诊断未验。OP-16 中心射线曾测到部分鲱鱼中心低于射线底层，仍需用实际鱼体包络、礁石体表和水下可见帧复核；不据此认定可见穿模。原蝶鱼历史包络接触保留。章鱼实际观察东侧个体在 returning，未获得同一过程回到 resting 的完整证据。海草真实近景仍见较直叶片和齐根剪影，保留 OP-23/24 与原海草形态债，无网格或行为修改。
- R0 在强制门禁完整通过后才采样。首次 ON 启动在 Bash 3 展开空参数处退出，未启动 Godot，修正调用后才进入严格监督。试用猫模型、猫媒体、真实和隔离档正文留本地；本轮公开配对和动态均为许可已核实的水下画面。

[保护及原材质回退](evidence/life-art-01/protection.json) · [原生隔离回放](evidence/life-art-01/isolated-replay.json) · [19 真实路径](evidence/life-art-01/real-save-fingerprints.json)

### 原画质正式开发性能

Apple M4／Metal Forward+／Godot 4.7.2，1920×1080 Medium，FSR2 0.77，60 cap＋VSync。完整 G12/G20–G34-C、CORE、A01–A03、S2 双级联、ENV R01 与原生态，AC_FULL。原门槛 ≥45 FPS、P95≤23.012 ms。

| 原生窗口 | s／m | FPS | P95／P99／Max ms | nearest rank P95／P99 | >33.333／>50／>100 ms | 热态 |
|---|---:|---:|---|---|---|---|
| 近礁 OFF | 30.820／66.97 | 59.669 | 20.935／22.805／108.699 | 20.951／22.931 | 3／1／1 | nominal |
| 近礁 ON | 30.800／67.11 | 59.805 | 20.785／22.806／105.610 | 20.789／22.961 | 2／1／1 | nominal |
| 残舱 OFF | 30.606／46.73 | 59.499 | 19.462／22.098／35.083 | 19.462／22.106 | 1／0／0 | nominal |
| 残舱 ON | 30.636／46.87 | 59.407 | 19.403／22.190／30.214 | 19.403／22.202 | 0／0／0 | nominal → fair |

四窗均达帧时底线，残舱配对热态不等价，PERFORMANCE_GATE=PARTIAL，不把差值归因为优化。GPU 独立计时缺测。镜头静样峰值最高 +5 draw calls、+12 报告三角、+31.75 MiB 估算 VRAM，动态相位会改变多遍计数，暂未归因。受影响残舱的 89 个网格及各自表面数量相同，77 个道具／同类网格材质不变，12 个生态可见面只换 override。冷进入、挂载、RSS、每窗视锥数与原始逐帧都在证据包，常驻零增长未证明。外海无生产材质或共有资源接入改动，鲸豚纹理对照保留，正式性能继承 G34-C。OP-25、历史发热、近礁长帧与 RENDER-JITTER-01 按原状态保留。 [窗口、原始帧链接与实际计数](evidence/life-art-01/performance.json)

## 复现和回退

使用唯一正式树已有合法资产和真实热辅助，逐个运行。若热辅助缺失，可从现有源编译。各次均需新建隔离目录。

```bash
mkdir -p /tmp/tidehaven-thermal-01
xcrun swiftc tools/godot/perf_thermal_01/check_thermal.swift -o /tmp/tidehaven-thermal-01/check_thermal
SRC=c62fffdeea0519a3cfb441d9c8f7b5912c022b60
PLAY="$(mktemp -d /tmp/te-life11-play.XXXXXXXX)"
bash tools/godot/life_art_01/run.sh "$PLAY" "$SRC" --life-art-manual
REF="$(mktemp -d /tmp/te-life11-ref.XXXXXXXX)"
bash tools/godot/life_art_01/run.sh "$REF" "$SRC" --no-life-art-01
ART="$(mktemp -d /tmp/te-life11-art.XXXXXXXX)"
bash tools/godot/life_art_01/run.sh "$ART" "$SRC"
REEF="$(mktemp -d /tmp/te-life11-reef.XXXXXXXX)"
bash tools/godot/life_art_01/run.sh "$REEF" "$SRC" --native --life-art-case reef
WRECK="$(mktemp -d /tmp/te-life11-wreck.XXXXXXXX)"
bash tools/godot/life_art_01/run.sh "$WRECK" "$SRC" --native --life-art-case wreck
```

配对正式窗各自用新目录并加 `--no-life-art-01`。手动入口从原小屋开始最多 120 秒，脚本启动选项不代表人工美术验收。G34-C OFF 旧入口使用 `--legacy`。源码可按独立增量 revert `c62fffd`，原存档 schema 和字段沿用。保留冷启动日志、录像帧及隔离档原件；唯一或失败证据须经留档完整性核验才可清理，外审用索引与压缩件可独立追溯。WSL1.0 启动及交接记录三个登记工作树与零新增完整树，根目录约 13.81 GiB、可用约 39.67 GiB。

ENV R01 技术 APPROVED_PARTIAL、G34-C 原 FAIL、R01 独立 PASS_SCOPED 和当前存档 P1 CLOSED_VERIFIED_SCOPED 继续保留。QA_LEVEL=L2 / QA_STATUS=NOT_RUN，PRODUCT_GATE / PRODUCTION_GATE=HOLD。开发交接后停止。在总控和 Lance 另行批准前，原 R02、LIFE-ART-02、公共光学和其余批次保持待批。OP-01～25、新海域、章鱼洞、成熟沉船、六居民、猫商业许可 P0 等继续使用唯一质量待办。 [能力台账](../docs/engine/CAPABILITY_REGISTER.md) · [产品路线](../docs/PRODUCT_ROADMAP.md) · [唯一质量待办](../art/QUALITY_BACKLOG.md)

## 2026-12-15 · Lance 批准 LIFE-ART-01 技术 APPROVED_PARTIAL 收口

- Lance 已批准 **LIFE-ART-01 技术 `APPROVED_PARTIAL` 收口**（锁定生产源码 `c62fffdeea0519a3cfb441d9c8f7b5912c022b60`，本地 QA HEAD `1d7037092a624a94056329fbfb0cad63ff07565a`，公开快照 `25b0e65318e5f4c66845b4de1fa95da62a7bef71`），授权进入 `TE-LIFE-ART-02`。
- 完整保留既有独立 L2 `PARTIAL`（存档与近礁/残舱正式性能 `PASS_SCOPED`、美术样本与资源常驻 `PARTIAL`、Lance 人工美术签收 `NOT_RUN`）、开发复合断言失败与无效样本、G34-C 原 `FAIL` / R01 独立 `PASS_SCOPED` / `G34C_SAVE_ROLLBACK_01` `CLOSED_VERIFIED_SCOPED`；不启材质 R01，不重开 ENV/G34；`PRODUCT_GATE/PRODUCTION_GATE=HOLD`。 [独立 QA 裁决](evidence/life-art-01/qa/REVIEW.md) · [接续 LIFE-ART-02](TE-LIFE-ART-02_RESUME.md)
