# TE-ENV-ART-00 · 集中品质建设基线与环境生产规划

**2026-12-15 后续批准记录。** 研发总控基于固定 GitHub 快照 `6b8a60473c0c195320dced9be043c63fcc49a9f9` 完成外审，并查看门廊、近家海岸和盐风街三个新增玩家相机。Lance 批准本阶段技术审计收口及私湾三包施工。以下保留原规划交接时的状态及证据。 [后续 ENV-ART-01](TE-ENV-ART-01_RESUME.md)


2026-12-15 · 规划送审。建议首批只做 **H01 门廊外缘、近家步道的一处路肩和一处私湾岸岩过渡**。猫咪陪伴与海洋沉浸始终享有最高品质优先级，小屋光影和自然声音支撑这两项体验。保持温暖、自然的沿海风格化写实，休息、潜捕和进镇都是自愿活动。

## 批准与基线

Lance 已批准 G34-C 技术 `APPROVED_PARTIAL`。原 P1 `G34C-SAVE-ROLLBACK-01` 当前阻断标为 `CLOSED / VERIFIED_SCOPED`。原 G34-C 在 `1e0019e7` 的独立 `SAVE_GATE=FAIL / QA_STATUS=PARTIAL` 永久保留。R01 在 `4bb8b582` 的独立 L3 定向复验为 `PASS_SCOPED`。J 模态独立通过。生活循环沿用开发四段 F5/F9 因果链和独立陆路、交易与字段复核。回家后走到有效座位范围，原生落座和起身通过。G34-C 工程 `READY_TO_ADVANCE`，产品和生产仍 `HOLD`。 [原失败](evidence/g34c/independent/REVIEW.md) · [R01 独立报告](evidence/g34c/r01/independent/REVIEW.md) · [继承证明](evidence/g34c/r01/independent/inheritance-proof.json)

唯一生产树 `HS09-TE-G20`，分支 `te-g31/home-life`，共享 `HS09-T01.6/.git`。生产锁 `4bb8b58264cc9100f7009f48ba095d116e8b3198`，最终本地 QA HEAD `1ffa89f6545187374fabf25cde210c5bc1b8ce75`，R01 开发公开锚 `c112fadd124feefc71d17e0238bb3f97df9487d4`，本次公开父提交 `7c3f9df360c0a82abd014e237b1d236b60f519f9`。沿用既有 `.hs09-github-snapshot`。 [本轮门禁](evidence/env-art-00/gates.json) · [核验与工作区](evidence/env-art-00/protection.json) · [相机与原始证据索引](evidence/env-art-00/index.json)

## A0 · 历史需求对账

下文是一次性审计映射，状态以既有台账对应作用域为准。历史 P0/P1 保持等级，当前规划无新增工程阻断。间歇抖动沿历史例外待复现，猫许可仍阻断发行。 [唯一质量待办](../art/QUALITY_BACKLOG.md) · [能力台账](../docs/engine/CAPABILITY_REGISTER.md) · [负责人历史反馈](../docs/engine/Tidehaven-OWNER-PLAYTEST-2026-12-11.md)

| 编号与归属 | 现行状态与最近证据 | 剩余条件及接手批次 |
|---|---|---|
| OP-01 · LGT-02 | P2 OPEN。原试玩窗帘塑料感，现役窗景可见半透明帘，静帧只证明在役。 | LIFE-ART 复用现帘，核织物粗糙度、透光、褶皱，晴天逆光及雨夜守住配色。 |
| OP-02 · UIUX-READABILITY-01 | P2 PARTIAL。独立 L2 双分辨率正文/选项有证据，静音控件、末项激活、G33-off 与真实观看距离留项。R01 手记模态已过。 [交接](TE-UIUX-READABILITY-01_RESUME.md) | UIUX 验字号、对比、滚动末项、焦点、提示时长和实鼠。 |
| OP-03 · LGT-01/LGT-03 | P1 候选 OPEN。`18f06735` 三态均有白昼墙底亮线，雨夜消失，根因未定。 | LIGHT-ART＋ENV 封查墙地缝、遮挡、直射 bias、GI，同位做分量对照。 |
| OP-04 · LGT-03 | P1 候选 OPEN。次卧双窗外亮内暗，实机分量待测。 | LIGHT-ART 验窗洞、天光、曝光、暗处通行。 |
| OP-05 · LGT-03/PROP-07 | P1 候选 OPEN，旧 PROP-07 P0 保留。已有炉膛分层，晴天投光感和近景余烬待复审。 | LIGHT-ART 查遮挡、范围、衰减。LIFE-ART 查火焰和炭化动态。 |
| OP-06 · TE-G04-CAT | P2 OPEN。CORE-01 猫窝中心、到访与起卧有证据，接触未签。 | LIFE-ART 观察真实窝位的卧躺、起身、存读和交错通行，保护步态/转向。 |
| OP-07 · CORE-CAT-FEEDING | 原 P1 产品需求，`20a53fc` 添粮/水、可见量、自主用碗、不重复扣除已受测。 | LIFE-ART/AUDIO 验可感知反馈、家具变更和自然使用体验。 |
| OP-08 · CORE-CAT-LAP-PET | 原 P1，PARTIAL。相邻沙发陪伴有正例和未进入回应窗。跳膝、伸手仍缺。 | LIFE-ART 先核成熟合法动作、落点和手部，优先签现有相邻陪伴。 |
| OP-09 · CAT-AUDIO-01/CORE-CAT-AFFECTION | 原 P1，PARTIAL。主动邀请、回应/自行退出有 CORE/G30 证据，奶声、呼噜与时机待签。 | LIFE-ART/AUDIO 共同验音色、空间与自然响应，保持自主冷却。 |
| OP-10 · CORE-CAT-SLICE-DESIGN | PARTIAL。50 骨/51 动作与 G31 用品锚点在役，抓挠玩具等自然到访有限。 | LIFE-ART 优先熟素材、少量自主动作。迎门、观鸟、纸箱、梳理等保留候选。 |
| OP-11 · OUT-05/REEF-OPTICS | 核心 P1 技术 PARTIAL。S2-B-R01 FFT Snell/TIR 和水线补正已独立验证，负责人海洋 8/10 待签。 | LIFE-ART 海洋视觉同位动态对照，查仰视、入出水和泡沫，沿用统一 FFT。 |
| OP-12 · G28-WRECK-INTERIOR-AV | P2 OPEN。`03920011` 三段可实际游历，原胶囊通过，旧尾舱两处扩胶囊余量受限。木肋/沉积视觉待修。 | ENV-ART-04 比较合法成熟整船与原船改良，守住探索动线、手电、线索、采集和挂卸。 |
| OP-13 · G26-REEF-HABITAT-AV / G28-WRECK-INTERIOR-AV | P1 候选与 P2 OPEN。G34-B 受测六鲱鱼有 UV/底色，A03 道具覆盖未采原底色。 | LIFE-ART 不外推至全物种，实测正确底色、主动巡游/尾鳍、礁内避障。 |
| OP-14 · G26-REEF-HABITAT-AV | P1 候选 OPEN。S2 回退图标本同样发白，G34-B 局部材质原因见 OP-13。 | LIFE-ART 对历史 21 项矩阵逐一查 UV、色彩空间、底色/法线/粗糙度、透明和水下吸收，再裁公共共因。 |
| OP-15 · G25-SEA-LIFE-AV | P2 OPEN。海龟已有，跷跷板感仍是动态欠账。 | LIFE-ART 对照 BlueTime 鳍根、身体方向导数与推进滑行节律。 |
| OP-16 · G26-REEF-HABITAT-AV/WORLD-REEF | P2 OPEN。G34-B 第三条蝶鱼一次包络接触，邻帧为空。穿礁观感未证。 | LIFE-ART 近礁视频配运动轨迹、包络与实际碰撞，抓持续穿透。 |
| OP-17 · ART-TOWN-SKY-ROAD / SEA-ART-A01-BERM-MESH | P1 候选 OPEN。A02 只闭合受测路段及岸岩，现役 V01/T01 有局部硬切，正常中心线通过。 | ENV-ART-01/02 两方向低角度查重面、法线、LOD、支撑。正常路阻断时单独重分级。 |
| OP-18 · LGT-02/03 | P2 OPEN。负责人檐下模糊光斑留证，未定因。 | ENV 复核檐网格、法线和材质，LIGHT 做同位阴影与 GI 分量。 |
| OP-19 · G23-HOME-PRIVATE-SPACE/ART-TOWN-SKY-ROAD | P2 OPEN。私人空间布局已批准，独立候选路连通。局部基础、坡地压窗待验。 | ENV-01/03 保原址、海窗视域、泊位与门道，站/坐、沿墙及侧看接地。 |
| OP-20 · ART-TOWN-SKY-ROAD | P2 OPEN。历史路牌字悬浮，T01 本次只看一处牌，其他留项。 | ENV-02/03 文字贴实体面，UIUX 从正斜视与正常距离复核可读性。 |
| OP-21 · PLAY-TRANSPORT | 原 P1 疑似回归已由 `18f06735` 核实，侧院 E 骑乘/下车和 B 车铃可用，可发现性 P2 OPEN。 | UIUX 实人找车及骑乘，雨夜/动态 NPC 与操作舒适度仍待签。 |
| OP-22 · G27-DIVE-EXPERIENCE-AV/PLAY-DIVE | S2 N/Y 有效、G34-C 实体上线。局部椅背遮挡、猫交错、音画与实鼠待签。 | LIFE/UIUX/AUDIO 保护原 E/N/Y 和座椅，核装备轮廓、净空、呼吸气泡与音画对位。 |
| OP-23 · OUT-02/ART-TOWN-SKY-ROAD | P2 OPEN。G11/A02 有贴地样本，根部/树干与旧 P0 叶卡/LOD 各自保留。 | ENV-01/02 三侧绕根、跨 LOD 查可见枝干、贴地、叶边与道路动态净空。 |
| OP-24 · OUT-01/02/ART-TOWN-SKY-ROAD | P2 OPEN。原北坊绿边仍留证，现役地表分层与植被连续性见 A1。 | ENV-02 管群落/远眺，LIGHT 管天空与海面联动。保留私人海湾和 223 m 通勤。 |
| OP-25 · PERF-THERMAL-01 | P1 OPEN / DIAGNOSED_PARTIAL。专项技术已收口。保留 fair、电池辅助放电、G31 26.174 ms、G32 24.659 ms 失败。 | PERF 以后以等价 Release/Debug、供电/起温、持续路径、整机功耗及 GPU 可用指标核验，不降画质。 |

[CORE-01](CORE-01_RESUME.md) · [G31](TE-G31_RESUME.md) · [统一海洋](TE-OCEAN-ENERGY-01_RESUME.md) · [G34-A](TE-G34A_RESUME.md) · [G34-B](TE-G34B_RESUME.md) · [热专项](PERF-THERMAL-01_RESUME.md)

### 其他缺陷、历史未迁移能力与发行关口

| 台账条目 | 现行与证据边界、归属和余项 |
|---|---|
| OUT-01、OUT-02、OUT-03 | 旧 P0 OPEN。A8/A8.7 花/叶卡/树皮/扫岩局部修过，G11/A02 有逐段复用。ENV-01/02 复验晴雨近花、树冠跨 LOD、扫岩开放底、透水与碰撞。 |
| OUT-04、OUT-05 | 历史 P1，A8/A03/S2 实证局部水面、窗灯、气泡与水线。灯塔/帆船远景、风雨光罩、动态泡沫仍需 ENV/LIGHT/LIFE 人工签收。 |
| PROP-01、PROP-02、PROP-03、PROP-04、PROP-06、PROP-08、PROP-09、PROP-10、PROP-11、PROP-13、ARCH-01、ARCH-02、ARCH-03 | 各原 P0/P1 REVIEW。照原 A8.x 字节和验收方向复用，逐项验窗台陶罐、书碟/杯底、液面、炉台、旧织物/盆栽、灯帘净空、柜顶、果盘、百叶、烟囱、卧室门。LIFE 室内/ENV/LIGHT 沿各原条做真实支撑及晴雨签收。 |
| PROP-05、PROP-07、PROP-12、PROP-14、PROP-15 | 分别为书脊/排列、壁炉余烬、窗座电线旧覆盖、床头床品、挂画与道具，旧 OPEN 原级保留。LIFE/LIGHT 实机复验材质和接触。 |
| LGT-01、LGT-02、LGT-03、LGT-04、WET-01 | 旧 P0/P1 OPEN。LIGHT 诊断床头底色、枕影、窗帘百叶、全屋间接与灯具亮斑；雨窗已有近似雨珠/湿痕，真实合并、增长、衰减和再聚滴待动态验。 |
| ENG-01、ENG-02、ENG-03、ENG-04、ENG-06、ENG-07、ENG-08a | 旧 Web N03/N04、R13/RC2 REVIEW。调度、时序、诊断解耦、复用、世界与包清单、离线入口按旧版存证。应用至当前共享路径时按较高风险另批验证。 |
| ENG-05、ENG-08b、ENG-09、ENG-10、ENG-11、ENG-12、ENG-13 | 原 OPEN。提交合批、夜植被间接、三建筑灯具、旧玻璃/贴图 UV、SDFGI 遮挡与平台、贴图及退出 RID、雨夜灯预算分别留项。S2-A 有局部收益，ENG-12 仍查退出与等价驻留，ENG-13 接热专项。 |
| TE-G03-ART、TE-G04-CAT、TE-G05-LOOP、TE-G06-PROD | 历史主观待审。G30 真睡和认可行为、G31/R01 循环已作用域接续，精确卧姿恢复、旧版场景体验、人工输入和正式包保留。 |
| GTM-OPT、W0-WEB | 首发三种范围未决。W1 历史小屋 Web 有限候选，完整游戏 Web、发卡和 Steam 决策待批。 |
| WORLD-REEF、PLAY-DIVE、PLAY-CATCH、REEF-OPTICS | PARTIAL。G34 手记、装备、盘鲍和代数已接续。G16 原位置斜壁已修，G17/G20 远墙、北岬、缺块/驻留、256 资源上限、雨夜全视距与历史渔获待后续。 |
| WORLD-COAST-TRANSIT、WORLD-TOWN、NPC-STORY、PLAY-TRANSPORT、PLAY-MANAGEMENT、PLAY-COOP | 原开放/部分。G22 船及 32 容量、G29 自行车、G23-R01 独立盐风街、G33-A/B 六人故事已实作。更多交通、管理、技艺、可选双人及产品签收待批。 |
| G07-PERF-NIGHT、G08-LOAD-01、G08-ASSET-01、ENG-TOWN-BOUNDS | 原 P1/P2。小屋雨夜旧 FAIL、Metal 冷启、旧港区约 16 MiB 对 12 MiB、街区雨遮挡预算及离返分别保留，按同栈及等价路径复验。 |
| ART-CAFE-FRAGMENTS、ART-TOWN-LANDMARK、ART-TOWN-SKY-ROAD、ART-TOWN-INTERIORS | G11 树冠入墙／双塔有定向修补。留屋顶接头、远岸绿边、派生街巷陈设、雨夜与室内自然观感。ENV-02/03＋LIGHT。 |
| NPC-ANIM-PROD、G32-POSE-CONTINUITY-01、G32 五个原遗留 | G32 技术 PARTIAL；同布局 0.951 m 原偏移受测修正，G33-B 陈汐旧位保留但朝向约 142°差异待核。中景滑行、避雨防抖、v3 字段冲突、候选切槽无提示、远区节流、临时碰撞及降级提示都待 LIFE/ENG。 |
| G10-DOCK-01、G23-ROAD-JOINS、G23-HOME-PRIVATE-SPACE | G11-A 原码头斜坡回归通过，G23-R01 近家反向、潮讯站、杂货铺、咖啡馆定向闭合，私人空间获批。保持原失败及人工体验，涉及相关路段才复验。 |
| G23-CANOPY-RAIN、G23-TIDE-HALL-LIGHT | P2。杂货铺一段外檐雨遮挡与潮讯站室角偏暗仍待 ENV-03/LIGHT，验实景降雨和固定灯成本。 |
| G21-CRAB-CLEARANCE、G21-CRAB-CLEARANCE-EDGE、G21-CRAB-QUERY、G21-RAIN-HEADROOM | P2 作用域通过/风险。扇贝侧逃改善，脚钳边缘、密障 10–15 ms/蟹是历史合成样本，隔离再生已有证据。泥蟹隐匿卸载、暖档条件、密集真实生态与雨夜余量待查。 |
| G22-DOCK-HORIZON、G22-HULL-WATER-EDGE、G22-BOAT-AUDIO | P2/P3 各原 OPEN/待签，远岸悬岩、水细边、操舵声。ENV-02/04 查同潮位、远望和支持体，AUDIO 查实际速度反馈。 |
| G24-COAST-LIFE-AV、G25-SEA-LIFE-AV、G26-REEF-HABITAT-AV、G27-DIVE-EXPERIENCE-AV、G28-WRECK-INTERIOR-AV | 既有 PARTIAL/待审。海鸟与海岸空间音、海龟/章鱼/花园鳗/水母、海藻脑珊瑚、气泡面镜与水下听感、残舱光学和陈设沿相应批次。 |
| SEA-01-INTEGRATION、SEA-01-PERF-SPIKE、SEA-01-LIFECYCLE-EQUIV、SEA-01-OCTO-RETURN | 历史技术 PARTIAL。114.385 ms 和继承近礁 115.683 ms 仍未归因，原冷暖 63/255 块不等价，须等价 2×离返。章鱼 returning→resting 完整自然周期待验，独立可探索章鱼洞待路线决定。 |
| SEA-ART-A01-SAMPLES、SEA-ART-A02-ENTITIES | 局部 PARTIAL。保留 A01 近礁色和 A02 13 处实体/代表道路、草丛和海带。余下脑珊瑚沟纹、叶片软度、自然岸线、人工审美留项。 |
| AUD-ROOM-01、CAT-AUDIO-01、CAT-SLEEP-RESTORE-01 | 听感待签，G14/G30 室内滴声调整和猫声已有实测。伏卧 F9 恢复侧卧是 P2 缺口。保护真睡与既有保存。 |
| CAT-GAIT-01、CAT-TURN-01、CAT-AVOID-01、CAT-LIGHT-01、G14-TRUE-SLEEP | `5fbcb220` 负责人认可并冻结步态、转向、避障、暗处呈现，真睡已有试用内测实证。ENV 只保护净空和接触。 |
| LIFE-ART-NPC-COHERENCE-01 | P2 OPEN。暂用 Rocketbox。老陈年龄面相和工装、小满亮饰边、阿禾与旧三人整体待签。保持沿海东亚成年比例与克制半写实，合法成熟/原创路线限一次有效样段。MPFB 0/4 和老陈组合领口失败保留。 |
| LIGHT-ART-G33B-SHOPS-01、ENV-ART-G33B-SHOPS-01 | P2 OPEN。`04234fb5` 鱼铺、修理铺偏暗，工作角偏橙，显示出固定灯白昼能量 0。三店职业轮廓可辨但陈设简单。先陈设净空，后在同机位复验光线。 |
| G33B-SAVE-BACKUP-NOTICE-01、G34-C 维护与恢复提示 | 原 P2/发行前待验。仅坏备仍保留但报暂无进度；C 只读、冲突和残留须退出归档人工处置。UIUX/ENG 后续验证玩家能分辨各状态并安全恢复。 |
| RENDER-JITTER-01、OCEAN-ENERGY-UW-IDLE | 历史 P0 INTERMITTENT 根因未知，暂不阻断例外继承。已关闭 QA-AIM-OSCILLATION-01 是脚本现象。实人复现保留 F8 与帧邻记录。空转受测有收益，等价长热与 GPU 归因待查。 |
| G30-GTM-COMMERCIAL-CAT-LICENSE、人工和正式包 | P0 发行阻断。`AUTHORIZED_TRIAL` 只限本地。发行前授权、正式重下重导及动作/材质/存档回归，且需其他资产全量权利、Windows/macOS 包、人工实鼠音画和等价长热。 |
| 已闭合项目 | G08-UI-01、G24-SHADER-ISOLATION、SEA-ART-A01-DEEP-OPTICS-LEAK、SEA-ART-A01-ROCK-COLLIDER、SEA-ART-A02-ROAD-SCOPE、G29-L2-UNSAFE-RIDING-SAVE、G29-L2-BIKE-WALL-CLIP-AND-WATER、G30-PRE-COTTAGE-OLIVE-INTRUSION、S2-B-R01-WIRING-AND-SYNC 各沿原作用域。SEA-ART-A03 与 G29-L2-PROCESS-NOTE 的驱动止损条目是过程记录。CORE-01-A 相邻沙发样板保留 PARTIAL，G32-R01 与 G32-R01-D 各保留对应静态和运行欠验。SEA-01-A 与 SEA-01-C 的通过沿原夹具及性能口径继承。S2-L3-QA-INTEGRATION 技术 PARTIAL 与原失败保留。 |

| 历史能力线 | 现役及未迁移边界 |
|---|---|
| HS/T01、TE02/03、RC2、G01–06 | 冻结旧入口。保留 A4/A4.1 局部光场有效位/室内外连续照明、旧动态间接接触、A6 房间反射、旧连续雨珠、A7/A8 材质与植被管线作为参照，当前共享 Godot 路径按能力表保护。旧专用层、全 Web、低配分档和完整跨平台未全迁移。 |
| G07–G23-R01、G29 | 地基和道路现役已贯通；更远海床/北岬、灯塔旧楼梯与旋转束、B02 潮沟边界和 V01 风铃坡命名、更多地形节点保留。摩托等陆上交通和更多海运仍待决策。 |
| BlueTime 冻结生态矩阵 | 鲱鱼、冠螺、刺参、扇贝、泥蟹、水母、海龟、章鱼、泡尖海葵、花园鳗、蓝吊、小丑鱼、砂海星、铅笔海胆、鹿角/脑珊瑚、海草/海带均有既有静态或运行范围。G34-B 恢复海豚、鲸、蝶鱼、盘鲍。G34-C 增加盘鲍采集与白名单观察。全物种视觉同条件、完整回栖/鲸鸣/长时密度及其余矩阵缺口仍待。 |
| 原 11 类渔获、12 任务、进度 | G34-C 手记从真实代数累计，保存已观察白名单。原 mixed/trail/single/quiet/split/cucumber/urchin/abalone/anemone/coral/jelly/conch 任务及旧奖励、积分、成就、四技能、动态容量、等级、自动换题、旧耗竭及旧平台格式按原逐项映射保留。 [G34-C 逐项映射](TE-G34C_RESUME.md#5-历史-11-类物种逐项映射) |
| 后续路线 | 保留新海域、章鱼洞、完整成熟沉船、膝上/手部及宠物设施、鱼铺专门交易、维修、摄影手作、更多居民工作与故事、可选双人、异地章节/雪景和首发平台决策。均未随本轮授权施工。 |

## A1 · 现役画面与历史黄金参考

实际启动两次。首启在取景驱动继承签名处解析退出。第二次完成 37 路点、3 个现役机位及严格热监督，锁定 `4bb8b582`。M4 Metal / Forward+，1920×1080 Medium，FSR2 0.77、60 FPS 上限、VSync，完整 G12/G20–G30、CORE、G31–G34-C 候选及 S2-B、A01–A03；晴天，未走真实存档，未取人工玩法/听感。固定在位的静帧来自真实 `player.camera` 及所处 Environment。以下共十个主表机位。不同版本、天气、镜头和绘制路径可用于排序与提出待检假设，视觉退化需同条件对照。

| 机位 | 实见与版本 | 集中制作问题 |
|---|---|---|
| H01 门廊向海 | 现役。窗漆、灰白墙、暖木及海窗形成清楚层次。桌、椅、气瓶同处视野，椅背切过气瓶轮廓，外缘草丛起伏偏零散。 | 保住光色和海景。景观处理限近缘接地。遮挡与实操净空分别核验，气瓶/座位留给有依据的定向批次。 [实机](evidence/env-art-00/h01-porch-to-sea.jpg) |
| V01 近家坡缘朝泊位 | 现役 W(3.549,2.999,−6.464)。步道纹理可辨，左侧下陷支面、交会坡唇和远侧岸缘有规则硬边。脚点实走通过。 | 首批定位一处可见过渡，先从正侧角区分纵剖、重叠面或材质边界。该取景是通勤过渡视点，风铃坡的设计命名仍待核。 [实机](evidence/env-art-00/v01-coast-and-road-shoulder.jpg) |
| P01 原泊位 | R01 `4bb8b582`。近艇木色、横座、蓝色内舷与水面清楚，固定图以登艇为主；V01 同时提供岸线对照。 | 保持栈桥和安全登陆，历史细水线、泡沫/压岸及远岩用既有动态与同潮位留证。 [泊位实机](evidence/g34c/r01/independent/home-to-original-berth.jpg) |
| T01 盐风街 | 现役 W(−29.955,8.295,−186.662)。前景标牌正视清晰。道路右缘平整区域有硬折，几处相邻建筑呈重复轮廓，右侧近墙灰部与空地较单薄。 | ENV-02/03 核斜看路牌、建筑落地、坡面材料与低密度职业细节。海岸留白和中心线保全。 [实机](evidence/env-art-00/t01-saltwind-street.jpg) |
| T02 潮声鱼铺 | G33-B `04234fb5` 晴。脸与柜下陷进暗部，职业信息主要靠柜体。 | 先做箱筐及秤等少量可辨陈设，LIGHT 单独核白昼／雨天固定灯、面部和近柜照度。 [固定实机](evidence/g33b/independent/fish-shop.jpg) |
| T03 石阶修理铺 | 同 G33-B。工作台看得到，人物及周边落入暗部，工具很少入镜。 | 一处实用工作面、工具与收纳，保日程、E 交互及门口。 [固定实机](evidence/g33b/independent/repair-shop.jpg) |
| T04 阿禾工作角 | 同 G33-B。侧光偏橙，工作面轮廓简单，门边有明亮光斑。 | 先以原台面补摄影/手作语义，光色与材质分量由 LIGHT/人物共同签收。 [固定实机](evidence/g33b/independent/craft-studio.jpg) |
| W01 浅礁 | G34-B 晴天盘鲍固定画面。岩面法向、附岩盘鲍、珊瑚与蝶鱼同时可辨；布景存在局部硬分带。 | ENV-04 看浅礁接续与采集可达，LIFE 对照底色/UV/水柱。鱼群和海草运动不以静帧裁决。 [固定实机](evidence/g34b/independent/qa_reef_abalone.jpg) |
| W01 沉船 | G34-A `03920011` 晴。货舱横向空间增加，肋骨近处重复，裸露海床与蓝沉积呈同质；原尾舱受测路径可走。 | 区分船体轮廓、空间叙事和可执行玩法，本轮只规划。 [货舱实机](evidence/g34a/independent/qa02-cargo.jpg) |
| W02 外海 | G34-B 晴。鲸鱼比例与水柱层次清楚，水底远坡在画面内。现有画幅无法裁决 G22 远岸悬岩。 | 保留外海观察尺度、水色和远岸层次。远缘异常需另约等条件机位。 [外海实机](evidence/g34b/independent/qa_whale_pass.jpg) |

黄金参考的保真目标及证据：

- **海**。负责人历史评分为旧候选 4/10、BlueTime 6.5–7/10，认可立体水感、焦散与光影，白沫仍嫌假。对照 BlueTime 固定脚点可见沙纹相对自然、远蓝底稳定。S2 固定仰视可见天空窗与水面高光，保住摄影天空、折射、吸收、48 帧焦散、水线弯月面、FFT 128×128 双级联 30 Hz 与能效调度。后续现场同时看表层、浅俯与仰视动态。 [BlueTime 固定图](screenshots/te-ocean-energy-01/04_ref_bluetime_72c124f_web.jpg) · [BlueTime 固定源码](https://github.com/lancelee2026/bluetime/tree/72c124f6d396ff4caee53944c37db42bcc63d807) · [S2 独立仰视](screenshots/te-ocean-energy-01/s2-l3-qa/qa_v05_upward_day.jpg)
- **小屋**。原 `northlight-watch-house@05ac67bb` 是空间和暖色参照，T01.6 A4/A4.1 用于采光对照。以当前小屋获认可配色、暖木、蓝绿窗件、可见海窗和雨暖关系为控制样本。晴图有明确窗外明暗分层，雨夜有深色水面及冷暖关系。古版引擎、曝光和视角各按原档。 [历史与现行参考登记](../docs/engine/CAPABILITY_REGISTER.md) · [晴窗](screenshots/te-ocean-energy-01/s2a/e04_cottage_window_day_post.jpg) · [雨夜窗](screenshots/te-ocean-energy-01/s2b/final_s2b_V09_cottage_window_rain_night.jpg)
- **猫**。G30 `5fbcb220` 的负责人认可状态和既有试用本地真睡/动作证据是保护基线，保留步态、转向、避障、暗处呈现与自然休憩。公开交接使用文字索引。现役 ENV 取证可检门和摆位造成的可见风险，猫的接触动画与实鼠交错另验。 [G30 接力](TE-G30_RESUME.md)
- **岸镇**。旧 `tidehaven@95d766b` 用于岸、路、港与建筑空间关系，当前以 G23-R01 米制平面、原生 223 m 通勤、原泊位及 26 栋统计的观察范围为准。A02 站姿门廊、地面碎石/根部和 G23-R01 私密视野证据用于逐段比对。 [世界蓝图](../docs/WORLD_SCENE_BLUEPRINT.md) · [A02](SEA-ART-A02_RESUME.md) · [G23-R01](TE-G23_RESUME.md)

## A2 · 环境施工候选与首批范围

以下为审议方案，执行须经总控外审和 Lance 授权。数字均是**未来首版增量审查上限**，实际开销待测。同机位先读取参与渲染的实例、三角面、draw calls、纹理内存、帧时和挂载，避免将 GLB 文件体积误作显存。上限以测得的组合开销与原性能硬门槛共同约束。对照不成立或越额时缩小范围或回退候选。每批用独立提交、沿现有候选入口进行前后对照，回退按对应独立提交，禁止用旧程序打开 C 辅助工件或以关核心内容代作性能改善。

| 候选、机位及具体目标 | 复用和成本边界 | 保护、验收与风险 |
|---|---|---|
| **ENV-ART-01 私湾样板**。H01 门廊、H01 海窗、V01 近家路肩、P01 近岸。修一段可定位的硬边、有限植被接地与一处岸岩开放底/湿线过渡，维护私人视野。 | A02 草与漂木、G11 扫描岸岩、Poly Haven 现有碎石/法线与现行层。建议 +≤12k 峰值可见 tris、≤4 draw calls、0 张新贴图、0 新投影灯或常驻更新，目标即替换或重用保持常驻内存不增。 | L1 若纯可见层。任何碰撞/道路实际改动升 L2，公共高度或流送升 L3。检查原栈桥起落点、院侧自行车、地板/座椅/装备/猫通路、原生 F5/F9。开发定向测试，若 L2 再独立。 |
| **ENV-ART-02 通勤与风铃坡**。V01 路肩、半程远眺、镇口远景。以群落疏密和路线方向组织层次，修目击根部、路牌和非通行边缘。 | 复用 G23-R01 纵剖、A02 米制路材与既有植被 LOD，远树实例共享。建议 +≤25k tris、≤8 calls、≤4 MiB GPU 增量、0 新常驻状态。 | 默认 L1 可见层。碰撞/入口、路网/L2 起；公共流送/L3。自然步行双向、骑车上下车/转弯、路点与存档位、正斜路牌、背光跨 LOD；实际受影响后独立。 |
| **ENV-ART-03 镇区与港口**。T01 建筑基脚与 T02/T03/T04 三店。优先一处基脚与每店一个职业工作面，港口小细节先验可用。 | 复用 G33-B 现有家具骨架和 T01/G08/G23 公共材质，选择秤/箱、工具/收纳、照片/工作台。建议任何同一实景 +≤18k tris、≤8 calls、≤8 MiB GPU 增量，0 新影灯。 | 按视觉层 L1，影响灯/门道或 NPC 路由升 L2，通用空间/保存契约 L3。原门道、E、日程、交易、文字与离返挂卸按受影响范围复查。 |
| **ENV-ART-04 海床与沉船**。W01 浅礁接续、尾部入口、货舱至西侧退出、W02 远缘。先确认源网格/贴图/米制/许可与现有支撑，再做一个船体或材质变体供对照。 | 优先已授权 Point Reyes＋A03 木肋/G34-A 成果，不形成同时驻留的双套生产船。试算替换的可见 tris/calls/纹理及挂载目标为现有船体预算内。新完整候选几何/LOD/峰值显存均待测。 | 纯同拓扑代表材质 L1，局部船体净空/碰撞 L2，改变原址、地形拼接、流送、世界坐标才提交 L3 审批。原船舱双向、退出/上浮、采集点、线索、手电、碰撞、F9、原位回退与 2×等价离返。 |

**建议首批执行点与五项验收**：

1. 从 V01 机位所见硬折处先定位渲染网格、对应碰撞、重面、法线和材质边线。只挑门廊到泊位分岔前一个连续局部样段。晴、雨双向走过，低视角看不到新增翘片、透底或跳变，正常路脚点及返回无停住。
2. 同一可见私湾范围选一簇已有草和一处岸岩，复用现成材质和支撑。站立三角度、近地看根、绕岩跨 LOD 时过渡自然。保持现有原泊位、岸线浪水与原派生岩体碰撞。
3. H01 门廊和室内海窗各留固定机位，晴与雨用相同画质、姿态和光照时相对照。暖木、蓝绿漆、海天和可见水线保全。檐光斑若属渲染分量留给 LIGHT。
4. 原门与台阶、椅/装备、院侧车和猫通路做短程原生复查。只对实际受影响路径补走及隔离保存，猫步态/转向、G23-R01 223 m、稳定 ID、采集点、六人和冻结剧本保全。若候选需要动碰撞/道路，先按 L2 送审。
5. 两个代表视角分别记录实际 tris/calls/VRAM 与加载。受影响取 10–20 秒原画质普通活动窗口和冷进入，保证原帧时门槛，不新增明显长帧。长窗只在共享负载实际改变或退化时按风险复验。

候选资产的使用判断：

| 项 | 来源、许可与接入 | 适配与缺口 |
|---|---|---|
| A02 近家草/漂木 | 已在役 `coast_assets_a02_cc0.glb`，原项目 CC0，可商用和分发，149.2 KiB 文件。 [镇区许可](../godot/assets/town/LICENSES.md) | 保持现有物种草形、米制和实例。局部对照近远 LOD/透明边与实际可见三角面，文件大小只用于存储。 |
| G11 岸岩／碎石 | Poly Haven CC0 扫描、`g11a-coast-scans.glb` 与现有底色/法线，可商用及分发。 [镇区许可](../godot/assets/town/LICENSES.md) | 优先在位修岩底、尺度/碰撞对齐和局部贴图。可见开放底、湿润分量、阴影成本需实测。 |
| 海床与既有船 | `reef_assets_a02_cc0.glb`、`wreck_assets_a03_cc0.glb` 为项目 CC0，Point Reyes 为 David Antalek CC BY 4.0，须署名、注明衍生。原舱路径及碰撞实测。 [礁区许可](../godot/assets/reef/LICENSES.md) | 已有裁切扫描并非完整船体。测原大小、可见面、拓扑、LOD、图集、支撑净空和资源驻留。无已批准完整替代；若原船继续使用，以轮廓和空间可分辨为首选。 |
| 六位居民与猫 | 六人原装 Rocketbox 有已有 MIT 声明与骨架/动作复用。猫仅试用，官方商用待批。 [居民许可](../godot/assets/residents/LICENSES.md) | 角色美术另批。采用真实成年比例、东亚沿海气质与可信工装，别丢骨骼和日程。未批准来源等明确授权再比较尺寸、LOD、动画和成本。 |

### 并行关系与边界

- ENV-01 先冻结近家几何、遮挡、座椅以及保留的主机位。LIGHT 可经批准在同一参考镜头先做墙底/次卧/檐下分量诊断。三店正式调光等 ENV-03 陈设与通道稳定。天空环境能改变整体色温、海面反射和水柱，应在独立 LIGHT 切片联测 H01/V01/W01，公共渲染变化须 L3。
- **猫与海的 LIFE-ART 可独立提早授权**。猫窝接触、相邻陪伴和轻柔音色可在未动室内结构的机位并行。海洋材质共因、鲱鱼覆盖、海龟动作和水下仰视动态可用既有浅礁先核。依赖换船或新礁碰撞的行为，等 ENV-04 冻结代理与锚点再签。
- UIUX 的水肺/自行车可发现性、读档与人工恢复提示以现有入口先试；路标最终位置由 ENV 固定、实际阅读距离由 UIUX 验。文案、剧情与发行恢复措辞按现有审批。
- AUDIO 先评猫近场、门窗晴雨与水肺现有混音。泊位、道路、三店位置稳定后再复验听点遮挡和风雨距离。保留 A03 室内/岸边/水下分层，同场实听猫声、海浪、雨和风，不根据截图改音轨。

### 性能、工作区与交接

原 G34-C 正式外海 30.695406 秒，54.373 FPS / P95 22.265 ms。近礁 30.784035 秒，59.804 FPS / P95 20.577 ms。继承 M4 Metal 1080p Medium FSR2 0.77、60 cap/VSync、FPS≥45/P95≤23.012 ms。短窗看 P95/P99/Max 及可感知长帧，正式验收同时保留 nearest-rank。当前仅取景，未跑新的正式性能。OP-25、历史抖动、近礁 115.683 ms、GPU 缺测、SEA-01 等价长热及发行仍开放。现役视觉门禁只覆盖列出的画面与源范围，动态/阴影根因、人工音画、Windows 与正式发行均未验。 [继承性能](evidence/g34c/independent/performance.json)

取景回放从唯一生产树使用规范脚本、真实热监督、唯一临时隔离槽；本轮源码见 [只读取景驱动](../tools/godot/g34c/env_art_00_baseline.gd)。锁定文件与运行环境字段见 [原始索引](evidence/env-art-00/index.json)。十二个真实主备与七个辅助路径前后指纹相同。生产资产、源码、经济、候选开关和冻结剧本零差异。0 新完整工作树。磁盘取样与公开许可审计见 [保护证明](evidence/env-art-00/protection.json)。

复拍入口。使用合法本地运行资产和现有宿主热辅助工具。该流程只走代表性陆路取景。

```sh
D="$(mktemp -d /tmp/te-env-art-00.XXXXXXXX)"
export TIDEHAVEN_THERM_HELPER=/tmp/tidehaven-thermal-01/check_thermal
bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$D" --resolution 1920x1080 \
  --runner "$PWD/tools/godot/g34c/env_art_00_baseline.gd" -- \
  --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
  --g34a-wreck-exploration --g34b-marine-ecology --g34c-dive-journal \
  --g32-check env_art_00_baseline --g32-source 4bb8b58264cc9100f7009f48ba095d116e8b3198 \
  --g34c-case env_art_baseline
```

规划交接完成即停止。等待研发总控对问题先后、首批支撑范围与验收口径外审，以及 Lance 对具体 ENV-ART-01 施工授权。
