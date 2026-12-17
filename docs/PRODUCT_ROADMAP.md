# 《海下拾光》产品路线

**2026-12-17 TE-PERF-RENDER-01 HOLD 状态独立 L2 定向 QA（零生产改动复验 `cba49922`）。** 总控对开发阶段裁决 `ACCEPTED_PARTIAL` 后，独立 QA 在干净会话完成 `3/3` 进程复验（`0` 正式窗重跑，保留 `1/1` 启动解析负样本，19 真实档与隔离 `F5/F9` 全通）：(1) **`VISIBILITY_QA=FAIL`**（建议 **`REVERT_RECOMMENDED`**）：近相位第一人称实拍证实两项直接可见 P1 回归——离岸船高 `(55.0, 1.85, -14.0)` 与 `(28.0, 1.85, -15.5)` 整片误裁可见盐风镇屋顶天际线、`NorthHeadlandUpland` 山体与岬角橄榄树（留悬空道路细线）；海面浮游态 `_above_water_far` 阈值下调至 `wl+0.12` 误裁浅水折射下清晰可见的 `G21Life` 招潮蟹/海草与 Near 露头阴影；(2) **`GI_CONTRIBUTION_QA=FAIL` / `GI_INCREMENTAL_COST_QA=PASS_SCOPED_DIAGNOSTIC_ONLY`**（建议 **`REVERT_RECOMMENDED`**）：`cat_tok` 误筛 `5` 个 `A85 | retained Sash` 窗框、壁炉火膛/过梁/石饰、2 段厨房台面与 `153` 个 `OutdoorsA8` 岩块/石阶（实际 `251` 网格/`616,975` 面 + `12` MultiMesh/`1,587` 实例）；真实室内独立启动对照证实 SDFGI 遮挡丢失致雨夜壁炉 `+124%` 亮度（`MAD 31.36/255`）、日间 `+31%`、卧室 `+57%`；固定 `VIS=ON` 三进程启动级括号（漂移 `-0.134/-0.076 ms`）测得 GI 单项收益仅 `-0.083 ms` mean / `-0.403(fl) -0.413(nr) ms` P95；(3) 勘误 `drawWaitMs` 仅为残差、`RENDER-TURN-SPIKE-01` 根因仍 `UNKNOWN/SUSPECTED`，实核本机未装 Xcode（`xctrace` 不可用，`/usr/bin/sample` 可用），给出 L3 最小诊断前置审查但不实施。整体维持 `QA_STATUS=FAIL`、`SURFACE_PERFORMANCE_GATE_OA01_ON=FAIL`、`TURN_SPIKE_SUBGATE=FAIL`、`ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE=HOLD`、`LANCE_ART_SIGNOFF=NOT_RUN` 与全部既有质量债，等待总控实际 GitHub 外审与 Lance 审批。[独立 QA 报告](../handoff/evidence/perf-render-01-qa/report.md)

**2026-12-17 TE-PERF-RENDER-01 公共渲染预算与转向卡顿集中治理（L2 开发第一阶段 · 锁定 `cba49922`）。** 前序 R01 回退契约与 R02 着色器专门化子项均已获总控正式 `APPROVED_SCOPED` 收口（不启 OA01-R03，保留原 OA01 `QA_STATUS=FAIL`）。本轮完成 P0 轻量诊断与两类 A/B/A 消融，在不降画质、不关 SDFGI、不改冻结系统前提下新增独立可逆优化（`--no-perf-render-01`，分项 `-vis` / `-gi`）：裁除近海私湾被岬角完全遮挡的 230 m 外远镇与水上深海海床/露头阴影，并纠正小屋 251 个非结构饰品及 1,585 个 `OutdoorsA8` 草木散布的误标 `GI_MODE_STATIC`。独立进程正式 45 s 海面实测：`PERF ON + OA01 ON` 升至 **`55.187 FPS / P95 23.037(fl&nr) ms`**（较同批 OFF `24.406/24.423 ms` 降 `-1.369/-1.386 ms`，仍超 `23.012 ms` `+0.025 ms` 且含 3 帧 `>100 ms` 折返尖峰 → `SURFACE_PERFORMANCE_GATE=FAIL`）；`PERF ON + OA01 OFF` 持续达 **`57.827 FPS / P95 22.137(fl) 22.139(nr) ms`**（持续过线，2 帧 `>100 ms` 转向 FAIL）；浅礁 30 s（`59.832 / 19.786 ms`，17/17 保护）、雨夜 30 s（`52.411 / 20.473 ms / max 24.025 ms`，非 10 分钟热测）、`(3.0, 9.5)` 返岸、V08 小艇/`dry_hull`、FFT 暂停恢复与 19 真实档保护全通。新增登记 `RENDER-TURN-SPIKE-01`（P1，关联但不等同/不关闭历史 `RENDER-JITTER-01` P0），维持本轮 `QA_STATUS=NOT_RUN`、`ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE=HOLD`、`LANCE_ART_SIGNOFF=NOT_RUN`，猫与海仍为最高品质优先级，提交 L3 扩范围提案待研发总控实际 GitHub 外审。[PERF-RENDER-01 交接](../handoff/TE-PERF-RENDER-01_RESUME.md)

**2026-12-17 TE-OCEAN-ART-01-R02 HOLD 状态独立定向 QA（L2 · 零生产改动验证 `1f0ebac9`）。** 研发总控对 R02 开发阶段裁决 `ACCEPTED_PARTIAL` 后，独立 QA 在干净会话完成复验：编译期双变体（OFF 全 9 函数归一化与 `8848c1f2` 一致、单海面材质 `CoastalOceanA7`、`a01_art_weight` 三天气非二值保留、ON 光学近似边界与非一致导数风险清晰披露）、同进程 V01 `C1/N/C2` 短诊断复验 ON 收益 `-0.862 ms` 均值 / `-1.178 ms` P95（floor/NR 一致）、近相位 `0.059–0.092 s` 视觉对解决开发 V05 8.28 s 失同步疑点（`MAD 39.524→8.577/255`，2 张代表图零试用猫）、`(3.0, 9.5)` ON/OFF 返岸与 ON 存 → OFF 读非空隔离档（`schemaVersion=2.1.0, townStory=g33b`）及 19 真实档保护均通（`R02_VARIANT_SUBITEM_QA_STATUS=PASS_SCOPED`）。**海面 45 s 正式性能仍 FAIL**（ON `24.455 ms` / OFF `23.375 ms > 23.012 ms`、`RENDER-JITTER-01` P0 转向尖峰），整体 `QA_STATUS=FAIL`（原 OA01 FAIL 与历史 `(4.5, 2.2)` 返岸 FAIL 保留）、`ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE=HOLD`、`LANCE_ART_SIGNOFF=NOT_RUN`、猫商用许可 P0 与全部既有债不变；建议保留 `1f0ebac9` 待审批转入有界公共海面性能治理，不自行启动后续阶段。[独立 QA 报告](../handoff/evidence/ocean-art-01-r02-qa/report.md)

**2026-12-17 TE-OCEAN-ART-01-R02 开发第一阶段交接（L2）。** R01 回退子项 `APPROVED_SCOPED`、OA01 整体仍 `QA_STATUS=FAIL / HOLD`。本轮锁定生产源码 `1f0ebac9226e87ed2738f9582195a9c8bff5e37c` 完成单源编译期着色器专门化（OFF 追平历史 `8848c1f2`，V01 短窗 `O−H = -0.203/-0.471 ms`；ON 短窗 `N vs avg(C1,C2) = -0.716 mean / -0.843(fl)/-0.841(nr) ms P95`），视觉对照、V06/V08/FFT/LA/F5-F9/19 真实档及私有修正返岸/G34-C OFF 探针均通；但正式 45 s 海面 ON `53.058 FPS / P95 24.455 ms` 与 OFF `55.550 / 23.375 ms` 仍超 `23.012 ms` 绝对门槛并共现第 5 航腿 `>100 ms` 公共尖峰（浅礁 ON/OFF `19.913/19.864 ms` PASS；V09 15 s 筛查 `20.677 ms` 仅诊断）。维持 `ENGINEERING_GATE / PRODUCT_GATE / PRODUCTION_GATE=HOLD`、`R02 QA_STATUS=NOT_RUN`（原 OA01 `FAIL` 保留）、`LANCE_ART_SIGNOFF=NOT_RUN`、猫商用许可 P0 与全部历史债务不变；等待研发总控实际 GitHub 外审。[R02 交接](../handoff/TE-OCEAN-ART-01-R02_RESUME.md)

**2026-12-17 当前裁决。** TE-OCEAN-ART-01 开发外审 ACCEPTED_PARTIAL，独立 L2 的海面绝对性能与历史回退等价性均 FAIL，工程、产品、生产 HOLD。保留候选，建议先恢复可验证回退，再申请共同热点诊断。V09 雨夜短窗相对风险提交 E01 审批，不启动后续阶段。人工验收 NOT_RUN，试用猫 P0 发行阻断及历史债不变。[复验与建议](../handoff/evidence/ocean-art-01-qa/REVIEW.md)

**2026-12-16 开发自述，过线与归因已由独立复验勘误。** TE-LIFE-ART-03 受控元数据补正（`8848c1f2` / 公开 `0296d6c2`）已获研发总控核验通过并正式技术 `APPROVED_PARTIAL` 收口（`LICENSE_METADATA_GATE=PASS`、`ENGINEERING_GATE=READY_TO_ADVANCE`，不启 LA03-R01）。Lance 已批准推进 **TE-OCEAN-ART-01（海面与水下仰视光学品质生产，L2）**，现已完成开发自测与第一次许可过滤快照交接（锁定生产源码 `11f9ac060c4beb33ad23804d4b56cabf2d2fdda9`，仅改 `main.gd`、`world_loader.gd`、`coastal_ocean.gdshader`，支持独立 `--no-ocean-art-01` 回退）：`DEV_GATE=PASS_SCOPED`、`QA_LEVEL=L2`、`QA_STATUS=NOT_RUN`、`ENGINEERING_GATE=READY_FOR_EXTERNAL_REVIEW`、`LANCE_ART_SIGNOFF=NOT_RUN`、`PRODUCT_GATE/PRODUCTION_GATE=HOLD`。O0 单变量消融证实 FSR2 `0.77` 非根因；V01/V02/V05 海面与水下仰视光学品质显著改善且四段原画质正式实游零退化（海面 45 s ON `51.81 FPS / P95 25.028 ms` vs OFF `51.35 / 25.050`；浅礁 30 s ON `59.96 / P95 21.159 ms` vs OFF `59.96 / 21.161`），V06/V08（实航 `13.90 m` 复登同艇）/V09/FFT 暂停恢复/6 组开关隔离/17 项原生控制与隔离 `F5/F9`/19 真实档保护全通；V07 岸浪飞溅与 V03/V04 水柱泛白仅做共因诊断不擅改冻结范围。等待研发总控实际外审，未启动独立 QA/OCEAN-ART-02/CAT-ART。猫与海仍为最高品质优先，`G30-GTM-COMMERCIAL-CAT-LICENSE` P0 发行阻断与全部历史债务原样保留。 [OCEAN-ART-01 交接](../handoff/TE-OCEAN-ART-01_RESUME.md) · [LIFE-ART-03 独立 QA](../handoff/evidence/life-art-03/qa/REVIEW.md) · [LIFE-ART-03 交接](../handoff/TE-LIFE-ART-03_RESUME.md)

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
| G23 | 海边小镇主体建设一期 | v3 扩为独立盐风街镇中心、风铃坡通勤路和滨坡支路。历史 v3 有 11 栋近家建筑，现行采用下行 G23-R01，负责人确认近家聚落偏离独居愿景。独立 QA 确认近家住宅支路反向阻断，生产 HOLD。[米制平面](engine/TE-G23-TOWN-LAYOUT.md) · [QA 接力](../handoff/TE-G23_RESUME.md) |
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
| TE-OCEAN-ENERGY-01 · S2-B / S2-B-R01（独立 L3 QA 完成，建议技术 PARTIAL 收口） | **S2-B 新一代统一海洋生产 + S2-B-R01 负责人试玩反馈全量合并与最小核心补正 + S2 最终联合独立 L3 QA**：恢复 `bluetime@72c124f` 水体光学 + MIT `GodotOceanWaves@a171446f` `128×128 / 2 级联 / 30 Hz` GPU FFT + `OceanWaveContract` + Jacobian 白浪/斜坡蕾丝岸浪/弹道水滴飞溅；R01 合并 `OP-01..OP-25` 并完成水下仰视实时 FFT Snell/TIR、`reef_water` 接线、玩家浮游同步与 `N/Y/E/B` 入口提示；独立 L3 QA 零生产改码验证 QA-0/A/B/C 全过技术门禁 | **独立 L3 QA 完成（零生产改码验证锁定源码 `18f06735`，分支 `te-ocean-energy/s2b-ocean`，`DEV_GATE: PASS`、`QA_LEVEL: L3`、`QA_STATUS: PARTIAL_PASS`、`ENGINEERING_GATE: READY_TO_ADVANCE`、`PRODUCT_GATE: HOLD`、`PRODUCTION_GATE: HOLD`、`WORKSPACE_GATE: PASS`）**。QA-A 真实原生输入自行车骑行/岸线滞回/登艇驶出 `34.76 m`/干舱/下水/自由潜与 `N/Y` 水肺/游回同船再登艇/货仓/`F5` 与跨进程 `F9` 恢复（`err=0.00 m`）全通；QA-B 波面诚实口径、俯视生态、深室/远镇 FFT 暂停恢复、夜间镇区灯影、等价热稳态 2× 离返零资源增长与 `--no-ocean-s2b` 功能回退全通；QA-C 正式性能 4/4 过门禁（E01 10 min `59.88→51.26 FPS / P95 17.76–22.81 ms / 0 帧 >50 ms / firstFairSec 106.1 s`；E02 10 min `60.00→57.68 FPS / P95 17.90–19.40 ms / 5 帧 >50 ms / firstFairSec 121.2 s`；E03 45 s `56.36 FPS / P95 18.93 ms`；E04 30 s `59.57 FPS / P95 20.66 ms`）。已在 `PRODUCT_NORTH_STAR.md` 合并三大玩法支柱。2026-12-11 负责人批准技术 PARTIAL 收口并点火 CORE-01。独立 QA 与产品/发行门禁沿用上述边界。[独立 L3 QA 报告](../handoff/TE-OCEAN-ENERGY-01_RESUME.md#13-te-ocean-energy-01--s2-最终联合独立-l3-qa-报告零生产改码验证-18f06735) · [试玩反馈归档](engine/Tidehaven-OWNER-PLAYTEST-2026-12-11.md) |
| CORE-01 · L3 主线纵切 | 自愿陪猫、采集交换和可选居民故事接入一个生活闭环 | 独立 L3 QA 已完成，2026-12-12 负责人批准技术 PARTIAL 收口。两碗、普通抚摸、邀请安全退出、陶杯碟守恒和新旧档通过；相邻陪伴一次完整通过、一次未复现。继承赶海、潜捕返泊、家镇往返、实际交易、可选故事和短性能。产品与生产 HOLD。[独立 QA 接力](../handoff/CORE-01_RESUME.md) |
| PERF-THERMAL-01 | 无风扇 Mac 持续整机热负载与能效 | 独立 L2 QA 建议技术 PARTIAL 收口，待总控与负责人裁决。复算确认雨夜海窗与浅礁短窗性能，持续发热、等价 Release、可靠 GPU 帧时与根因保留 OPEN。受测历史生产源码 `20a53fc`，当轮零生产改码。后续见现行摘要。[专项接力](../handoff/PERF-THERMAL-01_RESUME.md) |
| 后续长期生产顺序（合并 `Tidehaven-OWNER-PLAYTEST-2026-12-11.md` 第 4 节与 `Tidehaven-PRODUCT-ROADMAP-2026-12-10.md`，编号可改，需求不消失，仅审批后启动） | **猫与海为长期核心体验**：**`1. S2-B-R01`**（本轮有界收口与全量反馈入账）→ **`2. S2 独立 L3 QA`**（独立窗口验证最终固定 SHA、船/水线/生态/交通/存档、S2-A 调度、完整持续 E01/E02 + PID 遥测与热状态、资源生命周期与回退；第二次公开 QA 快照）→ **`3. CORE-01`**（家中陪猫看海/听雨→岸→船→潜捕→返同船→回家联合体验；首批猫生活能力：`OP-06` 猫窝穿模接触、`OP-07` 玩家喂食喂水、`OP-09` 奶声求哄/蹭腿回应、`OP-08/OP-10` 一项高价值坐姿陪伴样板及跳膝/手部资产可行性评估；若贴图审计证实通用接入共因仅修共因）→ **`4. PERF-THERMAL-01`**（独立能效与无风扇发热深度诊断专项，建议 CORE-01 后、G31 前，若试玩出现热告警/严重降帧由负责人提前；先诊断后有界优化，严禁降质冒充）→ **`5. G31`** 私人生活深化（家居购买/所有权/摆放回收、阅读/休息/饮食、庭院与猫陪伴增量，无强制饥饿/签到）→ **`6. G32`** 居民生活（复用三居民/稳定 ID/导航/对话，工作/坐姿/室内外日常）→ **`7. G33`** 小镇可选故事（老陈鱼铺、小满（许满）修理铺、阿禾摄影手作、咖啡馆与邻里）→ **`8. G34`** 海洋探索深化（`OP-12` 沉船品质与空间、可选实体 3D 水肺、原 `catch-log.ts`、海豚/鲸鱼/铜带蝶鱼/皱纹盘鲍与新海域，分 2–3 切片）→ **`9. ENV-ART`（含 `LIGHT-ART` 子批次）** 环境与光照集中建设（近家/海岸→通勤→镇→远景；`LIGHT-ART` 解决 `OP-03/04/05/18` 墙底漏光/卧室暗度/壁炉光斑/檐下模糊光斑；解决 `OP-17/19/20/23/24` 地形折纸/建筑落地/路牌悬浮/树根裸露/天空植被；保留小屋原址、泊位、223 m 通勤与最新配色）→ **`10. LIFE-ART`** 生态、动画、材质、音频与 UIUX 批次（`OP-14` 海洋生物全物种贴图/光学共因审计、`OP-13` 沉船鱼、`OP-15` 海龟跷跷板、`OP-16` 鱼群穿礁、海草/章鱼/海洋剩余视觉、NPC/猫残余动作、自然音频、`OP-01` 窗帘塑料感、`OP-02` 1080p 文字字号与全局可发现性）→ **`11. BETA-01 → GTM`** 单人完整闭环、等价热稳态生命周期、真实发行包（Windows/macOS）、全量许可，关闭 P0 `G30-GTM-COMMERCIAL-CAT-LICENSE`（官方商业许可+重下重导回归），自主发行优先（Cloudflare/发卡候选、Steam 可选）→ **远期 `WEB-01 / DLC`**（原生主线成熟后评估 Godot Web Export vs 历史 Three.js 继承，不建平行生产树；保留更多海湾、雪景、可选双人轻社交） | **全部计划态（仅审批后启动）**。防遗漏索引见 [Tidehaven-PRODUCT-ROADMAP-2026-12-10.md](engine/Tidehaven-PRODUCT-ROADMAP-2026-12-10.md) 与 [Tidehaven-OWNER-PLAYTEST-2026-12-11.md](engine/Tidehaven-OWNER-PLAYTEST-2026-12-11.md)（状态与严重度以唯一 `QUALITY_BACKLOG.md` 及 `CAPABILITY_REGISTER.md` 最新实证为准）。禁止自动启动独立 QA、CORE-01、`PERF-THERMAL-01`、G31、G34、ENV-ART、LIFE-ART、资产采购或切换默认 G18 世界。 |
| 首发与商业 | 房间陪伴、微型海边生活、完整小镇三个范围待负责人选择 | 自主发行优先，Cloudflare 与发卡平台是候选，Steam 可选。以上覆盖早期 Steam 偏好，旧审计保留。W1 保留 WEB_ROOM_CANDIDATE，无全游戏 Web 或商业放行 |

[历史继承矩阵](engine/TE-G07-HISTORICAL-INHERITANCE.md) · [能力台账](engine/CAPABILITY_REGISTER.md) · [质量待办](../art/QUALITY_BACKLOG.md) · [阶段交接](../handoff/REVIEW.md)

G22 候选恢复原开放艇的驾驶、摇荡和货仓。灯塔旋转光束与塔内楼梯继续保留。G10 已有五个浅礁点按模拟时间与离区条件自然恢复。G15 补一处活扇贝砂窝。完整海下生态、分区更新、物种规模、潜水装备、远海、沉船、章鱼洞和原渔获日志留待相应阶段。

## 产品线与现有能力

| 产品线 | 已有能力与证据 | 未完成内容及候选范围 |
|---|---|---|
| HOME | 小屋、天气、家具、猫、读写档；G23-R01 已恢复独立私人小屋与原泊位空间布局并获负责人批准；**TE-G30（`--g30-cat-companion`，锁定源码 `5fbcb220`，`AUTHORIZED_TRIAL`）已获 2026-12-10 负责人试玩认可并冻结当前步态/转向/避障/暗处表现（`OWNER_PLAYTEST_ACCEPTED_FROZEN`）**。[G14 猫与存档](../handoff/TE-G14_RESUME.md) · [G14.1 动作和听感](../handoff/TE-G14_1_RESUME.md) · [G23-R01](../handoff/TE-G23_RESUME.md) · [G30 猫咪陪伴](../handoff/TE-G30_RESUME.md) | **发行阻断门禁 `G30-GTM-COMMERCIAL-CAT-LICENSE`（P0）：商业发行前须购买官方正式许可并官方重下重导回归**；`CORE-01/G31` 首批猫陪伴与生活优先级增量（`OP-06` 猫窝穿模、`OP-07` 玩家喂食喂水、`OP-08` 坐沙发跳膝/伸手摸猫资产可行性评估、`OP-09` 奶声求哄/蹭腿回应、`OP-10` 社区猫动作切片）；`LIGHT-ART/ENV-ART` 室内光照漏光与次卧/壁炉/檐下问题（`OP-03/04/05/18`）；`LIFE-ART` 窗帘塑料感（`OP-01`）；`CAT-SLEEP-RESTORE-01`（P2）；主观音画与跨平台待签收。 |
| COAST/HARBOR 与 SEA | 赶海、浮潜/自由潜、可选水肺反馈（`N` 水肺 / `Y` 面镜，R01 已补齐入水 HUD 与菜单提示）、两代采集与手记、沉船外部与残舱、程序化海床、G22 小艇及 32 件货仓均已贯通；**SEA-01、SEA-ART-A01..A03 已技术 PARTIAL 收口；TE-OCEAN-ENERGY-01 S2-B + S2-B-R01（锁定源码 `18f06735`）已交付方案 A 统一海洋并完成水下仰视实时 FFT Snell/TIR 补正与 `reef_water`/玩家浮游波面契约接线，历史 S2 L3 已技术 PARTIAL 收口；现行锁定生产 `4bb8b582`。G34-A/B/C 已接续三段残舱、海豚/鲸/蝶鱼/盘鲍、实体水肺与专属 C 槽，负责人主观音画待签收**。[G17](../handoff/TE-G17_RESUME.md) · [G21](../handoff/TE-G21_RESUME.md) · [G22](../handoff/TE-G22_RESUME.md) · [G24 QA](../handoff/TE-G24_RESUME.md) · [SEA-01](../handoff/SEA-01_RESUME.md) · [SEA-ART-A03](../handoff/SEA-ART-A03_RESUME.md) · [S2-B/R01 交接](../handoff/TE-OCEAN-ENERGY-01_RESUME.md) | 主观 8/10 与人工音画待签。完整成熟沉船 `OP-12`、`OP-22` 实体遮挡/音画、原渔获能力未迁移部分、生态全量品质与新海域待决；`LIFE-ART` 海洋生物全物种贴图/水下吸收共因审计（`OP-14`）、沉船鱼（`OP-13`）、海龟跷跷板（`OP-15`）、岸边鱼群穿礁（`OP-16`）、海草与珊瑚软质感；`PERF-THERMAL-01` 独立持续能效与无风扇发热诊断专项（`OP-25`）。 |
| TRANSIT | G22 小艇 PARTIAL；G23-R01 已实现约 223 m 自然沿海通勤且独立 QA 证实历史近家卡点与北坊通行关闭；**TE-G29 海岸自行车自然通勤一期（`--g29-bicycle-transit`，源码 `0c9dd537`）已获负责人批准最终技术 PARTIAL 收口，R01 实测确认小屋院侧 `(-3.20, 2.54, 4.26)` 实体、骑乘提示与铃声完好并补入操作指引**。[G22](../handoff/TE-G22_RESUME.md) · [G23-R01 QA](../handoff/TE-G23_RESUME.md) · [G29 L2 QA](../handoff/TE-G29_RESUME.md) | 自行车人工骑行舒适度/音画签收、雨夜/户外动态 NPC 骑行、`UIUX` 院侧自行车可发现性增强（`OP-21/OP-02`）及后续更多陆海交通扩展仍保留。 |
| TOWN | G23-R01 现已集中 25 栋独立盐风街镇区（G23-R01 阶段计 26 栋、5 栋可进入）。现行继承 S3 通行、六居民及 G33-A/B 冻结故事、可选对话、三店入口与杂货铺原生兑换。[G10](../handoff/TE-G10_RESUME.md) · [G23-R01 S3 QA](../handoff/TE-G23_RESUME.md) | 后续居民故事、日常、关系、鱼铺专门交易、修理、手作及可选生活活动待负责人批准（旧 G24 居民 / G25 陆上交通需求保留，不锁定编号）。 |
| 集中打磨 | [能力台账](engine/CAPABILITY_REGISTER.md) · [唯一质量待办](../art/QUALITY_BACKLOG.md) | 场景美术、生态与动作、音频、UI、工程性能、跨平台和人工签收继续分阶段处理。G24 居民与 G25 陆上交通保留为候选。 |

### 首发范围评审

| 范围 | 已有的可玩内容 | 批准正式候选前的缺口 |
|---|---|---|
| 房间陪伴 | 小屋、天气、狸花猫、灯具和物品放置、存档 | 猫真睡、雨夜小屋性能、近景听感和授权复核。W1 仍为 Web 房间候选 |
| 微型海边生活 | 小屋、岸边赶海、浅礁捕捞、返岸兑换、带回小屋摆放，支持自由活动 | 受影响的室内性能达标、短路线启动和恢复、人工画质与听感、商业授权和实际目标平台验证 |
| 完整小镇 | 连续街区、咖啡馆和杂货铺、六居民及可选故事、原码头和水域 | 多角色及雨夜性能、正式内容覆盖、环境与角色质量和兼容性，仍需完整产品范围评审 |

优先评审「微型海边生活」。它把已有的赶海与潜游交还给玩家，也有可重复的兑换和布置闭环。负责人决定首发范围及包含哪些建筑、平台和长线内容。C.0 不形成发行候选。

[G16 有限连续水域与历史体验继承](../handoff/TE-G16_RESUME.md) 独立 QA 已完成，整体 PARTIAL。跨区、往返和两段性能已过本轮门槛，旧远景斜壁保留待办。旧浅礁扩展至相邻深水，历史种子与资产复用，新增区域暂无持久采集点。历史延期项目保持原状态。

[TE-G17 沉船探索一期](../handoff/TE-G17_RESUME.md) 独立 QA 完成，整体 PARTIAL，正式美术待评审。恢复历史沉船外部、岸架接续、一次发现及三处可再生资源。沉船舱内、旧日志、水肺、章鱼洞及剩余历史物种仍属后续。

[TE-G18](../handoff/TE-G18_RESUME.md) 独立 QA PARTIAL。WORLD-REEF P0 自然接续 FAIL，候选原朝向右侧仍见床面硬截，已回退 G17 地形并暂停扩张。PLAY-CATCH 手记通过两代实采、重复拒绝、兑换保留、旧档与重启。退出资源告警及原有延期项继续开放。

[G19 隔离世界核心](../handoff/TE-G19_RESUME.md) 独立 QA PARTIAL。bluetime 72c124f 海床算法、两向扩展、分块及生态重建通过。tidehaven 95d766b 的岸线锚点通过，侧向陡壁导致自然岸线 FAIL。正式试玩继续沿用 G18 回退版 520a162，暂停正式整合。

### 2026-12-12 · G31 私人生活与自由家装获准

负责人批准 PERF-THERMAL-01 技术 PARTIAL 收口。OP-25 发热保持 P1 OPEN / DIAGNOSED_PARTIAL。G31 接续 CORE-01 与 S2 的已批准技术 PARTIAL，先做私人小屋家装与生活样板。默认 G18 和 PRODUCT/PRODUCTION HOLD 延续。[G31 接力](../handoff/TE-G31_RESUME.md)

G31 独立 L3 QA 建议技术 PARTIAL 收口。代表性交易、最终姿态、动态座椅、物品守恒、生活操作与存档回退通过受测范围。新猫用品自然到访未完成，fair 动态 P95 26.174 ms 仍超线。待总控外审，G32 待单独授权。[独立 QA](../handoff/TE-G31_RESUME.md)

### 2026-12-12 · G32 小镇居民自主生活

在 G31 之上让三名镇居民自己过日子：各 3 个真实活动点（工作 / 休息 / 观察 / 避雨），真实路径与碰撞，坏天气自己走回避雨点，玩家不在场时远镇降到零成本，回到近景再恢复。对话、交易、故事与奖励一律沿用原实现，只加一行日常状态语境。存档升到 v3，候选关闭时原档拒读拒写。

开发自测 PARTIAL：天气响应一次未触发输入（PARTIAL），其余切片通过；有界短窗达门槛。默认 G18 入口与 PRODUCT/PRODUCTION HOLD 不变，独立 QA 待外审，G33 及能效专项未启动。[G32 接力](../handoff/TE-G32_RESUME.md)

2026-12-12 R01 更正：外审确认 G32 存在公共存档契约回退（G31 座椅 guard 被跳过、不兼容主档被当损坏档）与无监督测试违规，G32-C / G32-E 改判静态确认 FAIL（已修待验）、G32-F 改判 PARTIAL。R01 已做静态补正（生产源码 `2766cd86`），但宿主 `ps` 被策略阻断、Godot 启动 0 次，`ENGINEERING_GATE=HOLD`、`RUNTIME_GATE=BLOCKED_HOST_POLICY`。居民生活三大支柱的既有内容（三名居民、各三个活动点、旧故事与交易）保留；独立 L3 QA 与 G33 均未授权。

G32-R01-D 完成受监督定向验证，原生档案保护及身体避雨证据已补。工程 HOLD，等待总控裁决，G33 待授权。[G32 接力](../handoff/TE-G32_RESUME.md)

G32-R01-E 定位跨进程居民位置偏移至旧地形迁移逻辑；同布局 v3 修订候选的原生复测未完成。工程 HOLD，G33 待授权。[接力](../handoff/TE-G32_RESUME.md)

G32-R01-E2 固定候选完成两次受监督实机，居民位置连续性阻断在开发受测范围解除。工程 READY_FOR_REVIEW，独立 L3 QA 待总控，G33 待授权。[本轮交接](../handoff/TE-G32_RESUME.md)

G32 独立 L3 QA 建议技术 PARTIAL 收口，待研发总控外审及负责人裁决。独立核实同布局坐标、跨挂载 F9、避雨与镇区步行短窗。主备份矩阵新夹具未进入验证，沿用未改保护范围的 R01-D；家内动态覆盖与人工观感留项。G33 待单独授权。[接力](../handoff/TE-G32_RESUME.md)

G32 技术 PARTIAL 已由总控批准收口。独立 L3 QA 为 PARTIAL，工程 READY_TO_ADVANCE，产品和发行 HOLD。固定生产 bda9662，独立公开 c21119a。历史失败与 OP-25 继续保留。

### G33-A 小镇可选故事

G33-A 候选已接入林岚、周砚、陈汐三个独立可选故事，修订序章、结尾、旧居民对白和语境，继续承接原兑换与浅礁赠杯。开发实机自检 PASS_SCOPED，工程 READY_FOR_REVIEW。独立 L3 与人工体验待验，产品和发行 HOLD。[交接](../handoff/TE-G33_RESUME.md)

G33-B 于 2026-12-14 获 Lance 批准技术 PARTIAL 收口。老陈在潮声鱼铺，小满（许满）在石阶修理铺，阿禾在阿禾工作角。ENGINEERING_GATE=READY_TO_ADVANCE；独立 QA 为 PARTIAL，产品与生产 HOLD。六居民统一美术及三店灯光和陈设继续归原条目。G34-A 已获批准，承接 OP-12，先做 Point Reyes 当前全栈测绘与历史复用。G34-B 现已启动生态恢复，G34-C（实体水肺、完整渔获日志）留待批准。[固定独立 QA](../handoff/TE-G33B_RESUME.md) · [G34-A](../handoff/TE-G34A_RESUME.md)

G34-A 候选开发已完成原尾舱、相邻货舱及前部骨架之间的可逆探索，实际保持原船壳和三采集点。OP-12 等待预审和独立 L2；产品与生产 HOLD。[开发证据](../handoff/evidence/g34a/index.json)

G33-A 独立 L3 建议技术 PARTIAL 收口，受测指针交易、反侧故事、跨进程续聊及回退通过，浅礁真实正例及人工体验留项。G33-B 按单独执行令进行。[独立 QA](../handoff/TE-G33_RESUME.md)

### UIUX-READABILITY-01 · OP-02 提前修复

G33-A 技术 PARTIAL 已批准。OP-02 提前交付默认字号和响应式布局，1080p 与 720p 定向开发验证已通过。独立 L2 技术 PARTIAL，工程建议 READY_TO_ADVANCE。OP-02 等待负责人观看距离与实鼠签收，产品与发行 HOLD。下一步仍按既有审批推进。[隔离试玩和实测](../handoff/TE-UIUX-READABILITY-01_RESUME.md)

G34-A 独立 L2 点验通过受测工程范围。原泊位到残骸、三段可逆游动、旧档开关互读、局部碰撞和 30 秒水下预算通过。OP-12 OPEN，货舱和前部辨识度不足，产品和生产 HOLD。Lance 批准技术 APPROVED_PARTIAL，工程 READY_TO_ADVANCE。OP-12 / ENV-ART 另留更成熟完整船体的合法选型、替换可行性与舱内品质，当前不施工。G34-B 已批准启动，G34-C 仍待批。 [独立证据](../handoff/evidence/g34a/independent/index.json)

G34-B 候选开发恢复宽吻海豚、深水座头鲸、铜带蝶鱼、观察型岩附盘鲍和泥蟹钻沙。外海/近礁短窗开发门槛通过，外海余量小，正式 30 秒定向 L2 待外审授权。盘鲍实采映射随 G34-C 审批，OP-12／ENV-ART、OP-13/14、OP-22 和 OP-25 原归属不变。[G34-B 交接](../handoff/TE-G34B_RESUME.md)

G34-B 独立 L2 为 PARTIAL（外海/近礁正式 30 秒通过，真实外海与旧档兼容通过，蝶鱼局部净空及泥蟹再生覆盖留项）。工程 READY_FOR_REVIEW，产品与生产 HOLD。盘鲍实采与鲸鸣维持后续审批边界，等待总控最终外审。[独立证据](../handoff/evidence/g34b/independent/index.json)

G34-B 已获 Lance 技术 APPROVED_PARTIAL 收口，工程 READY_TO_ADVANCE。既有独立 L2 QA／栖息地／生态仍 PARTIAL，两段正式水下性能 PASS_SCOPED；产品、生产保持 HOLD。G34-C 已启动 Gate C0，现役 N/Y、旧手记与采集链路继续使用，装备、三页手记、盘鲍与生活循环按获批契约推进。历史新海域和 OP-12 保持 OPEN。 [C0 审批单](../handoff/TE-G34C_RESUME.md)

G34-C 获批按 PF2.0 L3 接入实体水肺、三页手记、皱纹盘鲍与独立 C 存档。开发首交接为 PARTIAL，外海短窗超线，连续生活循环待补，独立 L3 待总控外审后授权。产品与生产 HOLD。OP-12、OP-25、新海域和发行阻断继续保留。 [G34-C 开发交接](../handoff/TE-G34C_RESUME.md)

G34-C 独立 L3 已取证，工程 BLOCKED，产品和生产 HOLD。C 存档双故障恢复失败为当前 P1，原画质两处 30 秒性能通过本次窗口。完整生活循环和原长期热态仍按独立证据裁决。等待研发总控最终外审。 [独立 QA](../handoff/evidence/g34c/independent/REVIEW.md)

G34-C R01 开发 `READY_FOR_REVIEW`，工程 `READY_FOR_REVIEW`，独立 L3 `NOT_RUN`，产品和生产 `HOLD`。原 G34-C QA 裁决、OP-25、新海域、美术债与发行阻断保留。等待研发总控外审。 [R01](../handoff/TE-G34C_RESUME.md)

G34-C R01 独立 L3 定向复验通过受测范围。存档安全、J 模态、两段陆路和交易均获实证，完整开发链与原正式性能窗按版本差继承。工程仅建议 READY_TO_ADVANCE，产品和生产 HOLD，等待总控外审。 [独立复验](../handoff/evidence/g34c/r01/independent/REVIEW.md)

ENV-ART-01-R01 独立 L2 通过受测工程范围。样板 A 美术与常驻内存保持 PARTIAL，OP-17 OPEN，产品和生产 HOLD，待总控与 Lance 裁决。 [独立交接](../handoff/TE-ENV-ART-01-R01_RESUME.md)

LIFE-ART-01 独立 L2 PARTIAL，工程 READY_TO_ADVANCE_RECOMMENDED，产品和生产 HOLD。存档、安全上浮、原生游离和双水域短窗及热态各自裁决。 [独立交接](../handoff/evidence/life-art-01/qa/REVIEW.md)

Lance 已批准 LIFE-ART-01 技术 APPROVED_PARTIAL 收口（不启材质 R01），授权进入 **TE-LIFE-ART-02**。Antigravity 接管完成锁定生产源码 `3215def3` 开发交接：`DEV_GATE=PASS_SCOPED`、`QA_LEVEL=L2`、`QA_STATUS=NOT_RUN`、`ENGINEERING_GATE=READY_FOR_REVIEW`、`PRODUCT_GATE/PRODUCTION_GATE=HOLD`。OP-13 六残舱鲱鱼主动游姿与内置尾摆、OP-15 海龟平滑划水与全鳍宽越岩、OP-16 近礁 43 鱼零穿岩、近礁/残舱配对 30 s 原画质性能、原生操作/隔离 F5/F9/离返及 `--no-life-art-02` 独立回退全部通过开发自测，等待研发总控外审与 Lance 审阅。 [LIFE-ART-02 交接](../handoff/TE-LIFE-ART-02_RESUME.md)
