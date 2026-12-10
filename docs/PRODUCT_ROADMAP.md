# 《海下拾光》产品路线

[产品纲领](PRODUCT_NORTH_STAR.md)确立第一人称海边独居慢生活。玩家在私人小屋陪猫、看海，按自己的节奏赶海、浮潜、捕捞、航行和体验剧情。经过自然海岸与坡地，玩家可主动到独立小镇交易和拜访居民。场景与资产通过公共生产接口继承能力。

| 阶段 | 产品目标 | 状态与恢复门槛 |
|---|---|---|
| G01–G06 | Godot 基座，小屋、可布置灯具、天气、狸花猫、赶海与可靠交易存档 | 已有阶段性工程结果。G1/G2/G3 部分完成，最终美术、猫真睡、跨平台及发行未签收 |
| G07 | 恢复 Reef Canyon、水陆通行、浮潜、自由潜、捕捞与公共兑换 | 核心原生路线已实跑，人工审美和剩余历史能力保持 PARTIAL。来源及剩余范围随历史继承矩阵 |
| G08 | 继承灯塔、栈桥、船、船舱和海岸交通，将小屋、咖啡馆及杂货铺接入小型街区 | 一期 PARTIAL。三栋建筑与 T01 灯塔、栈桥、开放艇已组成连续街区，水陆兑换闭环已实跑。原航行与货仓继续保留，见 [G08 审计](engine/TE-G08-AUDIT.md) |
| G09 | 公共居民模型、动画、日常导航、人物关系、对话与数据驱动任务触发 | 一期 PARTIAL。沿用 G08 街区与公共保存契约，建设三居民、分支对话与可选任务。参见 [G09 交接](../handoff/TE-G09_RESUME.md) |
| G10 | 主线故事，AI 裁员潮与离城动机、认识居民、海边生活成长，串联捕捞交易及剧情奖励 | 一期 PARTIAL。新增可跳过三幕序章、通用事件与资源再生，保留自由生活。详见 [G10 交接](../handoff/TE-G10_RESUME.md) |
| G11-A | 光照、陆上环境、码头通行与操作界面 | 阶段性工程已外审，整体美术 PARTIAL。见 [接力](../handoff/TE-G11_RESUME.md) |
| G11-B | 海洋与水下、雨窗、猫咪真睡、居民动画、环境音与生活陈设 | PARTIAL。原 Reef Canyon 光学与陆上近景升级。猫真睡、完整工作动作和人工画质待验 |
| G11-C.0 / C.0.1 | 商品候选前置稳定性与公共动态阴影预算 | 连续小镇的室内雨夜性能仍是门禁。实机证据见 [接力](../handoff/TE-G11_RESUME.md)。C.1 候选与独立包等待另行批准 |
| G12-SPACE | 连续小镇公共空间渲染预算 | 小屋和浅礁门禁 PASS，咖啡馆 FAIL。候选 A 保留实验入口，B 单区域实验 BLOCKED，产品画质待决。[开发接力](../handoff/TE-G12_SPACE_RESUME.md) |
| G13 | 产品画质档 | G12-A + FSR2 0.77 原生输出性能门禁通过。动态视觉 PARTIAL，默认画质待外审。[QA 交接](../handoff/TE-G13_RESUME.md) |
| G14 | 猫咪自主生活与陪伴 | 陪伴、跨进程读档和雨夜自购灯性能通过独立 QA，真实睡眠 BLOCKED。[开发接力](../handoff/TE-G14_RESUME.md) |
| G14.1 | 猫直行同步与室内听感 | PARTIAL，阶段收口。直行与呼噜获负责人认可，急转与异常底声留待复核。[交接](../handoff/TE-G14_1_RESUME.md) |
| G15 | 现有浅礁生态、观察和自然捕捞 | PARTIAL，独立验收完成。近岸生态进入可玩，捕捞兑换、存档再生和限定性能通过，生态与猫咪观感待签收。[接力](../handoff/TE-G15_RESUME.md) |
| G20 / G20.1 | 连续大陆海岸与程序化海域，分块、海床材质分档和原生空间预算 | 独立 QA PARTIAL。性能及受影响核心契约通过，候选海岸与预算冻结；G18 仍为默认。[G20](../handoff/TE-G20_RESUME.md) · [G20.1](../handoff/TE-G20_1_RESUME.md) |
| G21 | 恢复泥蟹、水母、海草、水肺反馈及捕捞手记 | PARTIAL 收口。已审 DS-R01 集成候选，历史品质、退出告警及签收状态保留。[G21](../handoff/TE-G21_RESUME.md) |
| G22 | 海上交通一期与历史小艇 | 独立 QA PARTIAL。出海、潜捕返同艇、替代返港路线、32 件货仓、存档及两段正式性能门禁通过。技术外审建议收口，负责人已批准推进 G23。人工音画仍待签收。[G22](../handoff/TE-G22_RESUME.md) |
| G23 | 海边小镇主体建设一期 | v3 扩为独立盐风街镇中心、风铃坡通勤路和滨坡支路。现行 v3 仍有 11 栋近家建筑，负责人确认近家聚落偏离独居愿景。独立 QA 确认近家住宅支路反向阻断，生产 HOLD。[米制平面](engine/TE-G23-TOWN-LAYOUT.md) · [QA 接力](../handoff/TE-G23_RESUME.md) |
| G23-R01 | 恢复私人小屋、近家泊位、自然过渡及独立盐风街 | 负责人已批准 S3 技术收口及现行家镇空间布局（整体 PARTIAL 收口；近家独立小屋、原泊位、223 m 自然通勤、25 栋独立镇区与北坊两处 P1 通行均已由独立 QA 证实通过，人工音画与 Windows 未签收如实保留）。[实际总平面](engine/TE-G23-R01-S2.md) · [S3 QA 交接](../handoff/TE-G23_RESUME.md#r01-s3--最终定向独立-qa-交接) |
| G24-COAST-LIFE | 自然海岸生活一期：局部自然岸线、海鸟与近岸浪花听感 | 最终技术外审通过（`READY_TO_ADVANCE`），整体 **PARTIAL 收口**（不再重测）。最终被测生产源码 `a97fb1de`，COAST-01～05、Shader 隔离修复、3×30 s 正式性能、双趟离返生命周期、赶海实采、栖岩海鸥完整回落、登艇返泊及 5 级回退全通；负责人已批准推进 G25，产品音画/Windows/原生分辨率保持 `NOT_RUN`。[独立 QA 与收口](../handoff/TE-G24_RESUME.md) |
| G25-SEA-LIFE | 海洋生命与水下自然观察一期：海龟、章鱼、泡尖海葵、斑点花园鳗 | 精简外审建议推进，负责人已批准 **G25 技术收口（PARTIAL）**，独立 QA（含章鱼完整回栖复核）延期至 `SEA-01` 里程碑，人工音画保持 `NOT_RUN`。[G25 接力与收口](../handoff/TE-G25_RESUME.md) |
| G26-REEF-HABITAT | 浅礁生态栖息地与海底景观一期：5 分带珊瑚礁、热带鱼群与断崖观景 | 精简外审建议推进，负责人已批准 **G26 技术 PARTIAL 收口**（独立 QA 与 G25 一并延期至 `SEA-01` 里程碑，人工音画保持 `NOT_RUN`，外审 4 项水下 ART/ECO 视觉观察项已登记质量待办）。[G26 接力与收口](../handoff/TE-G26_RESUME.md) |
| G27-DIVE-EXPERIENCE | 可选潜水体验一期：水肺呼吸同步气泡、低遮挡可关闭面镜边与自由潜切换 | 精简外审建议推进，负责人已批准 **G27 技术 PARTIAL 收口**（独立 QA 与 G25/G26 一并延期至 `SEA-01` 里程碑，人工音画与水肺主观听感保持 `NOT_RUN`）。显式候选开关 `--g27-dive-experience`，复用 G21 CC0 呼吸录音信号触发 `bluetime@72c124f6` 原创 `DiverBubbles` 固定 420 池物理气泡 + 可关闭低遮挡面镜边（`Y` 键）；切回自由潜停止新气泡令存量自然消散、出水清理；真实 `player.camera` 2 轮呼吸脉冲（`152→0→137`）及短观察（`16.79 s / 953 实绘帧 / 56.8 FPS / P95 21.76 ms`，未复算 gzip）全通；实体装备缺失与气泡高光/面镜黑边偏重归 `QUALITY_BACKLOG`。[G27 接力与收口](../handoff/TE-G27_RESUME.md) |
| G28-WRECK-INTERIOR | 沉船内部探索一期：Point Reyes 真实船尾破口半敞开残舱、橡实藤壶与生活痕迹 | 负责人已批准 **G28 技术 PARTIAL 收口**并合并进入 `SEA-01` 里程碑集成验收（实际生产源码 `a2363b72`，开发公开快照 `5b1ba5bb`；残舱与扫描衔接融合归 `SEA-ART`）。[G28 开发接力](../handoff/TE-G28_RESUME.md) |
| SEA-01（里程碑 L3） | 海洋体验阶段集成验收（G25–G28 组合闭环、生态/水肺/沉船共存、3×30 s 正式性能、跨进程恢复与回退） | 负责人已批准 **SEA-01 技术 PARTIAL 收口**（公开快照 `18400ae0`，产品/生产门禁保持 `HOLD`，人工音画 `NOT_RUN`）。A 真实海洋大闭环 PASS（杂货铺为航行档派生位置夹具独立短切片）；B PARTIAL（章鱼自然窗达 `returning` 未落回 `resting`，花园鳗有 `reemerged` 证据）；C 三段 30 s 正式性能 3/3 PASS（浅礁 `58.57/20.333`、晴航 `59.72/19.124`、雨夜 `51.79/20.743`，单次 `114.385 ms` 长帧已登记），资源离返按冷/热非等价记 PARTIAL（原 JSON `pass=false`）；D 代表夹具 `F5/F9` 与 `G24`/`G18` 隔离 PASS、实际航行 `F5` 档精确跨进程恢复 `NOT_RUN`。[SEA-01 交接](../handoff/SEA-01_RESUME.md) |
| SEA-ART-A01 | 海岸与浅礁视觉品质样板生产（私人小屋阳光海岸/宝石海水/清晰浅滩/浪花岸岩草木 + 浅礁海草/焦散/水下纵深/银蓝鱼群/珊瑚微浮雕） | 负责人已批准 **SEA-ART-A01 最终技术 PARTIAL 收口**（公开 L2 QA 快照 `6397f304`，实际生产源码 `355206f4`，产品/生产门禁 `HOLD`，人工音画 `NOT_RUN`）。26 m 沉船深水/夜阴天光学门控修复、旧版隔离、雨夜小屋保护、近岸→泊位 16 路点原生短通行及修复后 1080p 浅礁短游（`57.68 FPS / P95 21.282 ms`）全通。[A01 L2 交接](../handoff/SEA-ART-A01_RESUME.md) |
| SEA-ART-A02 | 场景实体、自然岸线与生态资产品质生产（平滑 `coast_walk` 路基坡面、海滨植物群落、层理岸岩与碰撞、浅礁海草草甸、无缝 3D 脑珊瑚与盘珊瑚微群落） | 负责人已批准 **SEA-ART-A02 最终技术 PARTIAL 收口**（公开 L2 QA 快照 `4a997cac`，实际生产源码 `940cf9af`，产品/生产门禁 `HOLD`，人工音画 `NOT_RUN`）。道路作用域收敛至 `coast_walk`（14/15 镇区道路与冻结 A01 100% 一致）、北坊杂货铺/咖啡馆/潮讯站 22/22 原生步与近岸/浅礁性能证据全通。[A02 L2 交接](../handoff/SEA-ART-A02_RESUME.md) |
| SEA-ART-A03 | 海洋动态品质、空间海岸音频与沉船/船只视觉生产（近岸蜂窝浪花/礁石白沫与喷雾、Snell 水下全反射修正、晴/雨夜/室内外空间混音、沉船曲面橡木残舱与 26 m 光学藤壶、小艇湿润水线与船首饰条、水肺面镜/气泡轻润色） | 负责人已批准 **SEA-ART-A03 有效成果技术 PARTIAL 收口**（公开快照 `528c0173`，原生产源码 `55fcbc4a`，产品/生产门禁保持 `HOLD`，主观音画 `NOT_RUN`；不启动 A04 或追加 QA）。G29 前置独立检查点 `c4a85277` 已补正 `coastal_ocean.gdshader` 晴日泡沫色/上限 OFF 门控及证据口径：水下 TIR 与基础音频混音属候选内跨区域改动（非仅私湾），两段 13 s/12 s 性能为位置夹具后直接设 `CharacterBody3D.velocity` + `move_and_slide()` 的脚本物理路线短观察（`780/720` 帧 `P95 19.56/19.06 ms`，非原生键鼠/非正式 30 s），小艇为挂载/`dry_hull`/容量合约检查，并已记录测试驱动反复重启违反止损教训。[A03 交接](../handoff/SEA-ART-A03_RESUME.md) |
| TE-G29-BICYCLE | 自行车与家镇自然通勤一期：可信 26 英寸海岸巡航车、防晕舒适第一人称骑行、任意安全停车、骑行入镇步行并骑同车回家、安全边界与向后兼容可选存档 | 负责人已批准 **TE-G29 最终技术 PARTIAL 收口**（公开快照 `3739672b`，最终生产源码 `0c9dd537`，产品/生产门禁 `HOLD`，人工骑行手感/音画/雨夜/户外动态 NPC/Windows 保持 `NOT_RUN`；并补记 L2 过程纪律）。[G29 L2 交接](../handoff/TE-G29_RESUME.md) |
| TE-G30-CAT-COMPANION | 猫咪与私人陪伴一期：Pre-G30 客厅树冠穿模修复、成熟 50 骨 `Cat_Simple` 棕灰狸花替换（`AUTHORIZED_TRIAL`）、RM 锁步步态与弧线行走、连续转向生命周期与零瞬旋对齐、前向防横滑避障、不透明暗室 PBR 修正、场景化生活动作（猫碗/猫抓板/猫窝/睡醒伸懒腰/梳理洗脸）、公域轻柔猫叫、真睡 `F5/F9` 与 G29 安全回退 | **2026-12-10 负责人试玩收口：`OWNER_PLAYTEST_ACCEPTED_FROZEN`（锁定源码 `5fbcb220`，冻结当前猫咪成果不再重打磨；不等于全量交互/音频/性能正式 PASS；`PRODUCT_GATE/PRODUCTION_GATE: HOLD`）**。51 段 `_IP` 动作 + 3 道具、`MANUAL` 同帧锁步步态、RM 曲线转向与零瞬旋对齐、前向防横滑避障、暗室不透明哑光 PBR 修正与跨进程真睡 `F9` 保留；`CAT-SLEEP-RESTORE-01` 登记 P2。**不可跳过 GTM 门禁 `G30-GTM-COMMERCIAL-CAT-LICENSE`（P0）：商业发行前必须购买官方正式许可、官方重下并重导回归**。[G30 交接](../handoff/TE-G30_RESUME.md) · [Track B 台账](engine/TE-G30-ASSET-INTEGRATION.md) |
| TE-OCEAN-ENERGY-01 · S1 | 海洋参考恢复、成熟方案选型与 M4 Air 持续能效基线（现行海洋 4/10 → 目标 >= `bluetime@72c124f` 6.5–7/10 并冲击 8/10，不降质换性能） | **S1 诊断与选型完成（`DEV_GATE: PASS（仅 S1）`、`QA_LEVEL: L1`、零生产渲染/物理改码、`ENGINEERING_GATE: READY_FOR_SELECTION_REVIEW`、`PRODUCT_GATE/PRODUCTION_GATE: HOLD`）**。完成 10 分钟雨夜基线、`bluetime@72c124f` 实跑复现与 21 物种全量本地源码审计、`GodotOceanWaves@a171446f`（MIT）M4/Metal 实测及 2026-12-10 试玩补充合并（公开快照 `9b245e78`）。[S1 选型交接](../handoff/TE-OCEAN-ENERGY-01_RESUME.md) · [S2 试玩补充](engine/TE-OCEAN-ENERGY-01-S2-SUPPLEMENT.md) |
| TE-OCEAN-ENERGY-01 · S2-A | **公共引擎持续能效优化（S2-A 优先于 S2-B）**：补齐热止损与海底静止 10 min / 海面漂浮基线、水下独立归因、零降质阴影与不可见陆地/远镇调度及同条件前后实测 | **S2-A 开发自测交接与定向证据补正（锁定生产源码 `ef70b8f9` 零改码，分支 `te-ocean-energy/s2a-energy`，`DEV_GATE: PASS（有界生产优化，持续热压诚实 PARTIAL）`、`QA_LEVEL: L2`、`QA_STATUS: NOT_RUN / DEFERRED_TO_EXTERNAL_REVIEW`、`ENGINEERING_GATE: READY_FOR_REVIEW`、`PRODUCT_GATE/PRODUCTION_GATE: HOLD`）**。定向复核证实首轮 POST 的 `nodeCount 3879→2051` 为测试命令漏传串联开关 `--g20-coast..--g29` 与误写 `--fsr2 0.77` 误启 G18 原生所致（生产代码零误剔除）。现已在真全栈（`nodeCount=3,879/3,583`、`upsampling=0.77`、完整 G12+G20–G30）补齐控同 `max_fps=60` ON/OFF 对照、真实地面夜间远镇灯影恢复、水线显隐过渡及全栈 10 min 复测：E02 水下 68/68 生态 MultiMesh 100% 保留，纯调度净降 **`-21.2%` DC（`486→383`）与 `-23.0%` 三角面（`1.43M→1.10M`）**；E01 雨夜 **`+3.90 FPS`（`55.94→59.84`）、投影灯 `11→5`、`-22.7%` DC（`1,407→1,087`）与 `-30.8%` 三角面（`3.11M→2.15M`）**；全栈 10 min `>=1s` 长帧均降为 `0`（诚实记录 `AC_CHARGING` 充热下 E01 M10 `P95 24.13 ms`、E02 M05/M09/M10 `23.36–24.66 ms`，功耗对比仅观察值/`NOT_COMPARABLE`，剩余热负载根因未完全证实）。已合并 `Tidehaven-PRODUCT-ROADMAP-2026-12-10.md`。严禁自动启动 S2-B/独立 QA/CORE-01/G31。[S2-A 交接与补正](../handoff/TE-OCEAN-ENERGY-01_RESUME.md) |
| TE-OCEAN-ENERGY-01 · S2-B（开发交付，待外审与独立 L3 QA） | **S2-B 新一代统一海洋生产（方案 A：恢复 `bluetime@72c124f` 水体光学 + 授权合规 MIT `GodotOceanWaves@a171446f` `128×128 / 2 级联 / 30 Hz` GPU FFT + 单一权威 `OceanWaveContract` + 远海 Jacobian 白浪/斜坡蕾丝岸线碎浪/弹道礁石水滴飞溅 + 唯一全栈启动器与 Runtime Manifest 校验）** | **S2-B 开发自测完成（锁定源码 `02e0da4b`，分支 `te-ocean-energy/s2b-ocean`，`DEV_GATE: PASS`、`QA_LEVEL: L3`、`QA_STATUS: NOT_RUN / WAITING_INDEPENDENT_QA`、`ENGINEERING_GATE: READY_FOR_REVIEW`、`PRODUCT_GATE: HOLD`、`PRODUCTION_GATE: HOLD`、`WORKSPACE_GATE: PASS`）**。真全栈（`1080p Medium FSR2 0.77`、G12–G30 完整栈）持续实测全部过线：E01 雨夜 10 min **`58.92→51.42 FPS`（全 10 分钟 `P95 17.56–21.65 ms <= 23.012 ms`，`M02–M10 0 帧 >50 ms`，VRAM 零漂移）**；E02 水下 10 min **`59.70→57.26 FPS`（`P95 17.92–19.85 ms`，`AC_FULL` 末段整机 `19.63 W`，VRAM 零漂移）**；E03 海面漂浮 45 s **`57.20 FPS / P95 18.59 ms / 0 帧 >50 ms`**；E04 30 s 真实输入岸→水线→游→潜→上浮 **`59.57 FPS / P95 20.59 ms`**；CPU/GPU 基波与时钟误差 `0.000 m / 0.000 s`；`--no-ocean-s2b` 一键回退清洁。负责人主观 8/10 评分、独立 L3 QA、Windows 与原生分辨率均保持 `NOT_RUN`；不自行启动独立 QA、CORE-01 或 G31。[S2-B 交接](../handoff/TE-OCEAN-ENERGY-01_RESUME.md#11-te-ocean-energy-01--s2-b新一代统一海洋生产开发交接锁定源码-02e0da4b) |
| 后续长期生产顺序（合并 `Tidehaven-PRODUCT-ROADMAP-2026-12-10.md`，编号可改，需求不消失，仅审批后启动） | **猫与海为长期核心体验**：**`3. CORE-01`**（家中陪猫看海/听雨→岸线→乘船→潜水→回船/回家联合体验验收，复用 S2 L3 证据，不只是猫动作修复）→ **`4. G31`** 私人生活深化（家居摆放/所有权/回收、阅读/休息/饮食、庭院与猫细节）→ **`5. G32`** 居民生活（复用三居民/稳定 ID/导航/对话，工作/坐姿/室内外日常）→ **`6. G33`** 小镇可选故事（老陈鱼铺专门交易、小岚石阶修理铺、阿禾摄影手作、咖啡馆与邻里故事）→ **`7. G34`** 海洋探索深化（可选 3D 水肺、原 `catch-log.ts`、海豚/鲸鱼/铜带蝶鱼/皱纹盘鲍与更多海域，分 2–3 切片）→ **`8. ENV-ART`** 环境品质批次（近家/海岸优先，镇/通勤/远景依次）→ **`9. LIFE-ART`** 动画/生态/音频/UI 批次（NPC、海生物/海龟/海草、自然音频与猫残余 P2）→ **`10. BETA-01`** 单人整合（端到端、等价热稳态离返、独立包）→ **`11. GTM`** 首发准备（关闭 `G30-GTM-COMMERCIAL-CAT-LICENSE` P0、全量许可、Windows/macOS 实包、首发范围批准）→ **远期 DLC**（更多海湾、林中小屋/雪景、可选双人/轻社交、更多交通与轻经营） | **全部计划态（仅审批后启动）**。按系统防遗漏调度索引见 [Tidehaven-PRODUCT-ROADMAP-2026-12-10.md](engine/Tidehaven-PRODUCT-ROADMAP-2026-12-10.md) 第 5 节（状态与严重度以唯一 `QUALITY_BACKLOG.md` 及 `CAPABILITY_REGISTER.md` 最新实证为准，不批量重开/关闭历史条目）。禁止自动启动 S2-B、独立 QA、CORE-01、G31、G34、A04、资产采购或切换默认 G18 世界。 |
| 首发与商业 | 房间陪伴、微型海边生活、完整小镇三个范围待负责人选择 | 自主发行优先，Cloudflare 与发卡平台是候选，Steam 可选。以上覆盖早期 Steam 偏好，旧审计保留。W1 保留 WEB_ROOM_CANDIDATE，无全游戏 Web 或商业放行 |

[历史继承矩阵](engine/TE-G07-HISTORICAL-INHERITANCE.md) · [能力台账](engine/CAPABILITY_REGISTER.md) · [质量待办](../art/QUALITY_BACKLOG.md) · [阶段交接](../handoff/REVIEW.md)

G22 候选恢复原开放艇的驾驶、摇荡和货仓。灯塔旋转光束与塔内楼梯继续保留。G10 已有五个浅礁点按模拟时间与离区条件自然恢复。G15 补一处活扇贝砂窝。完整海下生态、分区更新、物种规模、潜水装备、远海、沉船、章鱼洞和原渔获日志留待相应阶段。

## 产品线与现有能力

| 产品线 | 已有能力与证据 | 未完成内容及候选范围 |
|---|---|---|
| HOME | 小屋、天气、家具、猫、读写档；G23-R01 已恢复独立私人小屋与原泊位空间布局并获负责人批准；**TE-G30（`--g30-cat-companion`，锁定源码 `5fbcb220`，`AUTHORIZED_TRIAL`）已修复客厅橄榄树穿模，完成成熟 50 骨 `Cat_Simple` 狸花猫集成（51 动作 + 3 道具）、RM 同帧锁步步态、连续 RM 曲线转向/弧线行走/零瞬旋对齐、前向防横滑避障、暗室不透明哑光 PBR 修正、真实闭眼睡眠、三态抚摸、公域轻柔猫叫与跨进程真睡恢复（PF2.0 L1 待试玩与外审）**。[G14 猫与存档](../handoff/TE-G14_RESUME.md) · [G14.1 动作和听感](../handoff/TE-G14_1_RESUME.md) · [G23-R01](../handoff/TE-G23_RESUME.md) · [G30 猫咪陪伴](../handoff/TE-G30_RESUME.md) | **发行阻断门禁 `G30-GTM-COMMERCIAL-CAT-LICENSE`（P0）：商业发行前须购买官方正式许可并官方重下重导回归**；`CAT-GAIT-01`/`CAT-TURN-01`/`CAT-AVOID-01`/`CAT-LIGHT-01` 待负责人实机试玩裁决；`CAT-SLEEP-RESTORE-01`（P2 伏卧读档恢复为侧卧）；主观音画与跨平台待签收。 |
| COAST/HARBOR 与 SEA | 赶海、浮潜/自由潜、可选水肺反馈、两代采集与手记、沉船外部与残舱、程序化海床、G22 小艇及 32 件货仓均已贯通；**SEA-01、SEA-ART-A01..A03 已技术 PARTIAL 收口；TE-OCEAN-ENERGY-01 S2-B（锁定源码 `02e0da4b`）已交付方案 A 统一海洋（`bluetime` 真深度折射/水柱光学/Snell 窗 + MIT `128×128 2c 30Hz` GPU FFT + `OceanWaveContract` + Jacobian 白浪/蕾丝岸浪/弹道礁石飞溅，待外审、负责人主观评分及独立 L3 QA）**。[G17](../handoff/TE-G17_RESUME.md) · [G21](../handoff/TE-G21_RESUME.md) · [G22](../handoff/TE-G22_RESUME.md) · [G24 QA](../handoff/TE-G24_RESUME.md) · [SEA-01](../handoff/SEA-01_RESUME.md) · [SEA-ART-A03](../handoff/SEA-ART-A03_RESUME.md) · [S2-B 统一海洋](../handoff/TE-OCEAN-ENERGY-01_RESUME.md) | 独立 L3 海洋验收与负责人主观 8/10 签收、新珊瑚程序沟纹/海草软质感细化、海龟跷跷板、实体 3D 潜水装备与其余缺失/未完历史能力（海豚、鲸鱼、铜带蝶鱼 CC BY 4.0、皱纹盘鲍、泥蟹钻沙、原渔获日志、章鱼回栖节奏调优及更广海域）继续保留。 |
| TRANSIT | G22 小艇 PARTIAL；G23-R01 已实现约 223 m 自然沿海通勤且独立 QA 证实历史近家卡点与北坊通行关闭；**TE-G29 海岸自行车自然通勤一期（`--g29-bicycle-transit`，源码 `0c9dd537`）已获负责人批准最终技术 PARTIAL 收口**。[G22](../handoff/TE-G22_RESUME.md) · [G23-R01 QA](../handoff/TE-G23_RESUME.md) · [G29 L2 QA](../handoff/TE-G29_RESUME.md) | 自行车人工骑行舒适度/音画签收、雨夜/户外动态 NPC 骑行及后续更多陆海交通扩展仍保留。 |
| TOWN | G23-R01 现已集中 25 栋独立盐风街镇区（全图 26 栋、5 栋可进入）并完成 S3 通行闭环，继承三居民、对话、任务、序章及原生 UI 交易。[G10](../handoff/TE-G10_RESUME.md) · [G23-R01 S3 QA](../handoff/TE-G23_RESUME.md) | 后续居民故事、日常、关系、鱼铺专门交易、修理、手作及可选生活活动待负责人批准（旧 G24 居民 / G25 陆上交通需求保留，不锁定编号）。 |
| 集中打磨 | [能力台账](engine/CAPABILITY_REGISTER.md) · [唯一质量待办](../art/QUALITY_BACKLOG.md) | 场景美术、生态与动作、音频、UI、工程性能、跨平台和人工签收继续分阶段处理。G24 居民与 G25 陆上交通保留为候选。 |

### 首发范围评审

| 范围 | 已有的可玩内容 | 批准正式候选前的缺口 |
|---|---|---|
| 房间陪伴 | 小屋、天气、狸花猫、灯具和物品放置、存档 | 猫真睡、雨夜小屋性能、近景听感和授权复核。W1 仍为 Web 房间候选 |
| 微型海边生活 | 小屋、岸边赶海、浅礁捕捞、返岸兑换、带回小屋摆放，支持自由活动 | 受影响的室内性能达标、短路线启动和恢复、人工画质与听感、商业授权和实际目标平台验证 |
| 完整小镇 | 连续街区、咖啡馆和杂货铺、三居民与序章、原码头和水域 | 多角色及雨夜性能、正式内容覆盖、环境与角色质量和兼容性，仍需完整产品范围评审 |

优先评审「微型海边生活」。它把已有的赶海与潜游交还给玩家，也有可重复的兑换和布置闭环。负责人决定首发范围及包含哪些建筑、平台和长线内容。C.0 不形成发行候选。

[G16 有限连续水域与历史体验继承](../handoff/TE-G16_RESUME.md) 独立 QA 已完成，整体 PARTIAL。跨区、往返和两段性能已过本轮门槛，旧远景斜壁保留待办。旧浅礁扩展至相邻深水，历史种子与资产复用，新增区域暂无持久采集点。历史延期项目保持原状态。

[TE-G17 沉船探索一期](../handoff/TE-G17_RESUME.md) 独立 QA 完成，整体 PARTIAL，正式美术待评审。恢复历史沉船外部、岸架接续、一次发现及三处可再生资源。沉船舱内、旧日志、水肺、章鱼洞及剩余历史物种仍属后续。

[TE-G18](../handoff/TE-G18_RESUME.md) 独立 QA PARTIAL。WORLD-REEF P0 自然接续 FAIL，候选原朝向右侧仍见床面硬截，已回退 G17 地形并暂停扩张。PLAY-CATCH 手记通过两代实采、重复拒绝、兑换保留、旧档与重启。退出资源告警及原有延期项继续开放。

[G19 隔离世界核心](../handoff/TE-G19_RESUME.md) 独立 QA PARTIAL。bluetime 72c124f 海床算法、两向扩展、分块及生态重建通过。tidehaven 95d766b 的岸线锚点通过，侧向陡壁导致自然岸线 FAIL。正式试玩继续沿用 G18 回退版 520a162，暂停正式整合。
