# CORE-01 · 自由生活核心玩法闭环

现行裁决见本文末尾的独立 L3 QA。前段保留接管与开发原始记录。

## C0 接管与施工依据

2026-12-11，Lance 发送点火令并要求执行。S2 联合专项按负责人批准以技术 PARTIAL 收口（ENGINEERING_GATE=READY_TO_ADVANCE）。独立 L3 在生产源码 `18f0673549c76159bc0996bb7adc2266c89b1c71` 上验证，零生产代码差异。本轮从其干净的本地 QA HEAD `7b149de5743ce279783025b32532118f95a626c5` 原地创建 `te-core/core-01`。原开发与 QA 公开快照固定在 `1dc3ab64` 和 `6c6fe648`，匿名 raw 交接均返回 HTTP 200。

生产树 `HS09-TE-G20`，共享库 `HS09-T01.6/.git`，共 3 个现存 worktree，接管时项目约 13 GiB、可用 49 GiB。唯一全栈启动器在 Apple M4 / Godot 4.7.2 Forward+ Metal 通过基线 manifest 校验。接管已核对本地已授权试用猫与道具皆受 gitignore 隔离。猫商业许可 P0 保留。

| 切片 | C0 实况与复用 |
|---|---|
| C1 | PARTIAL。现有 `main.gd` / `world_loader.gd` 通过 C 坐、B/E 抚摸。猫 `tidehaven_cat_01` 的位置/姿态按 `cat` 存档。G30 本地派生包已核对 51 段、50 骨，包含站/坐/卧抚摸、梳理、吃喝、起卧与真睡，已装配猫碗、抓板、猫窝。待补可由玩家操作的独立碗、消耗反馈与可退出的相邻陪伴。派生包没有跳跃动作，未找到合法配套的第一人称手/可靠跳膝落点。膝上与手部依原计划留 G31/LIFE-ART。 |
| C2 | PARTIAL。E 触发 `shore_foraging.gd` 实体采集（如 `cove_conch_01`、`reef_canyon_conch_01`），资源与再生纳入 `inventory`，事实进入 `residents.story`；G22 同艇与 32 件货仓、G27 N/Y、G29 骑行与各自存档字段沿用。前序包含起点夹具、7.14 m 骑行和货仓 API；本轮补自然线路。 |
| C3 | EXISTING_VERIFIED（历史受测能力），待本轮连续账目。杂货铺 `grocery_keeper` 的 `offer_stoneware_cup` 用 2 贝壳值换 `decor_stoneware_cup`（资产 `shared_cove_stoneware`），I/E/Z 背包、摆放和回收沿用 `placedByWorld` / `inventory`。 |
| C4 | EXISTING_VERIFIED（历史受测能力），待本轮可选对话实跑。G10 序章跳过，G09 三居民和 `first_reef_visit` 等稳定 ID 保留。首选现有林岚与杂货店主人的邻里对话 `cafe_greeting → grocery_neighbors`，有可拒绝出口，交易仍可直接进入。 |
| C5 | PARTIAL。沿用 S2 L3 有效工程证据与回退范围。新字段旧档默认、真实输入纵切跨进程恢复与短性能以本轮实测为准。 |

C1 行为取舍参考了 [Cats Protection 的猫肢体语言指南](https://www.cats.org.uk/help-and-advice/cat-behaviour/cat-body-language)、[iCatCare 的主动与停止接触指导](https://icatcare.org/resources/cat_friendly_homing_information_pack.pdf) 和 [Finka 等人的接触行为观察](https://pmc.ncbi.nlm.nih.gov/articles/PMC8381768/)。采用近距离自发接近、短暂停留和可退出回应，保留现有自主洗脸与睡眠。参考只用于观察，没有导入素材。

S2 的雨夜与水下 10 分钟、E03/E04 短性能和限制详见 [原始 L3 记录](TE-OCEAN-ENERGY-01_RESUME.md)。既有 `RENDER-JITTER-01`、`ENG-12`、`SEA-01-LIFECYCLE-EQUIV`、`PERF-THERMAL-01` 原状态保留；OP-01..25 见 [原反馈](../docs/engine/Tidehaven-OWNER-PLAYTEST-2026-12-11.md) 与唯一质量台账。

## 试玩与回退

在 `HS09-TE-G20` 执行以下命令。新建隔离目录后，后续重启沿用第一次显示的档案路径。

```bash
slot_dir="$(mktemp -d /tmp/tidehaven-core-play.XXXXXX)"
printf '%s\n' "$slot_dir/slot.json"
bash tools/godot/ocean_energy_s1/run_fullstack.sh --slot "$slot_dir/slot.json"
```

- 在小屋瞄准食碗或水碗按 E。储物没有扣费，碗空时猫自由转做其他活动。沙发旁按 C 坐下，等猫走近并坐定，可面向猫按 B 或 E 回应。猫自主退出，玩家可起身或走开。
- 在海岸拾到的一只潮汐海螺值 2，足够在杂货铺换一套陶杯碟。E 拾取、登船、离船与对话。W/S 驶航，Ctrl 下潜，空格上浮。自行车先刹车再按 E 下车。想聊时先拜访咖啡馆，再去杂货铺聊避风的话题。
- 回屋后按 I 选择陶杯碟，瞄准合法桌面按 E 摆放，Z 收回，F5 保存。再次用同一隔离档启动后按 F9。
- `-- --no-core-01` 通过同一启动器回退猫生活改动，恢复 G30 旧行为和原道具。回退使用独立副本，旧版本重存会丢掉 `cat.bowlPortions`；原档留给 CORE-01。默认 G18 入口保持原样。

## 开发证据索引

[机器可读证据](evidence/core-01/) · [第一人称原生实拍](screenshots/core-01/)。实际 1920×1080 输出、内部 1478×832 FSR2 0.77、Medium、60 FPS 帽、VSync、Apple M4 Forward+ Metal。全栈验证命令都从统一启动器加载，隔离档、源提交和进程号随报告。测试驱动是 Godot 输入事件，没有修改玩家位置、库存、猫状态或剧情事实。海岸、航行、镇区各用前序实际 F5 档继续。早期失败记录保留，雨夜与骑行的原始帧序列独立 gzip。原始日志、完整隔离档和私有画面留在本地忽略目录。

### 已实测的输入、资源与性能

- 从小屋步行下到潮间带，E 拾取 `cove_conch_01`。F5 跨进程续航后步行到原泊位，经 E 登艇和原生驾驶驶到浅礁。E 入水、Ctrl 自由潜、E 捕捞 `reef_canyon_scallop_01`、空格上浮、游回同一艇并返原泊位，最后 E 上岸并 F5。原生驾驶舱实例前后一致。两件物产保留在后续镇区切片。
- 镇区第一次外出至盐风街实骑 219.93 m。林岚对话与杂货铺主人的避风段落由玩家主动打开。先取消沿用 3 贝壳值，随后 UI 扣 2 得陶杯碟 ×1，尚有活扇贝 ×1。首次回程自动驾驶在小屋岔口偏入路肩。复测沿同一道路在岔口先刹车再低速转向，通过原生键鼠完成同车往返 438.23 m（去程 220.98 m）并安全下车。无生产地形或骑行控制修改。
- F9 分别恢复了实际添水档、既有 G29 档和航行结束档。水量与可见状态恢复，旧档两碗安全默认为空，库存、剧情事实与车辆位置检查通过。首轮核验把运行后继续前进的资源时钟按字节相等比较，分别保留两次失败原件；复测比较其余库存字段精确一致，并对单独的时钟验证持续推进。
- 雨夜小屋 30.06 s，59.14 FPS / P95 18.470 ms，最长帧 23.634 ms，零帧超过 50 ms。猫在采样期间自主到过猫窝锚点，统计中有睡眠与伸展，画面接触细节留人工确认。此窗口的独立坐姿抚摸未完成。
- 骑行动态段 30.02 s，59.50 FPS / P95 21.114 ms，期间实际骑行 128.22 m，加载计数增 235，最长帧 54.929 ms。两段为 AC_FULL，热态 nominal／fair，未记录 serious／critical 或热告警。GPU 帧时采样返回全零，按 NOT_AVAILABLE 处理。退出仍记录既有 ENG-12 的 7 个 Texture RID。正式阈值与原画质档保持，长期发热机制不在本轮结论内。
- 候选回退已在单独进程通过，仍加载 G30 的 51 段动画，可正常出门，CORE 碗交互与新字段退出。隔离档原图与其他受限试用画面不参与公开快照。


## CORE-01-A 至 F

锁定正式生产源码 `20a53fcce00e10d151827db01f6b3890a81d4198`。后续本地提交包含开发驱动、记录和交接，`godot/` 源码无漂移。

| 门禁 | 状态 | 自测证据与边界 |
|---|---|---|
| CORE-01-A | PARTIAL | 玩家可分别添粮添水，猫各自主使用一次。猫窝中心高度做定向校准，雨夜记录有访问猫窝、睡眠、起身伸展，睡姿接触观感待人工。已验证猫主动求陪伴及轻叫。沙发路径曾看到猫到达邻位，现有证据还未覆盖就坐后稳定接受抚摸及退出。 |
| CORE-01-B | PASS | 小屋步行赶海、登艇、自由潜实采活扇贝、回同一艇返泊。同一自行车家镇往返 438.23 m，安全停回院侧。 |
| CORE-01-C | PASS | 取消不扣费。实际潮汐海螺 ×1（2 贝壳值）兑换陶杯碟 ×1，活扇贝 ×1 保留。已在餐桌通过 I/E 摆放陶杯碟。Z 回收后可再次摆放，杯的所有权保持一份。同一实际生活档另起进程 F9 恢复摆放、资源和居民事实。 |
| CORE-01-D | PASS_SCOPED | 序章可跳过，林岚对话与杂货铺避风段落经正常操作进入和结束。可退出后重开对话，样板无物资奖励；原可选任务完整矩阵继承 G09/G10。 |
| CORE-01-E | PASS_SCOPED | 新碗状态、既有 G29 档、航行结束档及实际返家档分别跨进程 F9 通过。已验证带摆放及碗状态的实际生活档。 |
| CORE-01-F | PASS_SCOPED | 雨夜 59.14 FPS / P95 18.470 ms，骑行 59.50 FPS / P95 21.114 ms，两段约 30 秒。AC_FULL，最高 fair，无热告警。 |

- 本轮是 L3 里程碑开发自测。独立 QA 和负责人音画签收待外审，Windows、原生比例和完整长热稳态仍未测试。
- 生产树 `HS09-TE-G20`，阶段分支 `te-core/core-01`。共享 Git 主库为兄弟目录 `HS09-T01.6/.git`，共 3 个现有 worktree。公开过滤树为 `.hs09-github-snapshot`，历史独有归档保存在 `_ARCHIVE/historical-unique-20261209`。本轮工作区占用与正式清洁状态见 review.json。
- 含猫许可原件、长日志和完整测试档只留本地忽略目录 `handoff/g30_trial_evidence/core-01/`。公开 JSON 只保留安全状态子集、测试事件和计数，隔离目录路径已经匿名化。
- G31 保留膝上陪伴、真实手部、完整家装和更多用品；G32/G33/G34 及集中美术按既有路线排期。PERF-THERMAL-01 与猫商业许可原门禁继续有效。

## 2026-12-11 · 有界独立 L3 QA

**DEV_GATE=PARTIAL · QA_LEVEL=L3 · QA_STATUS=PARTIAL · ENGINEERING_GATE=READY_TO_ADVANCE · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS**

### QA-0 · 固定生产源码与试验环境

- 生产源码 `20a53fcce00e10d151827db01f6b3890a81d4198`。接管与独立运行 HEAD `1fc3e27193c14e14d4b0146a858b6cf9392e8a41`，分支 `te-core/core-01`。开发公开快照 [f98b7993](https://github.com/lancelee2026/tidehaven-coastal-study/commit/f98b79935dfb5b1df8b871b645cee0a742e4758c)。相对上轮 S2 只变更 `cat_companion.gd`、`world_loader.gd`、`main.gd`，共 +270/−13，三份源码的公开开发版与生产 SHA 字节一致。独立 QA 的 `godot/` 差异为零。
- 逐份对开发运行 HEAD 执行 `git diff <evidence-HEAD> 20a53fc -- godot/`，核对本地原始结果和公开原件的检查值与总结果。`home-01`、`home-02` 的猫脚本有差异。尤其 `home-02` 之后改为坐定才提供回应，旧的单次拒绝缺原因记录，不能用新结果反推；该段由新测覆盖。`company-01`、`placement-side`、`restore-cup-side` 等中间 HEAD 的生产差异为零。原 `company-01` 离开检查未通过，不能判断是否曾跨过退出距离。原 `town-01` 回程失败、`town-02` 整体失败和早期摆放/读档失败均保留。[逐份谱系和原始哈希](evidence/core-01/independent/lineage.json)
- 统一全栈启动器逐进程做 manifest 先验校验。实际为 Apple M4 / Godot 4.7.2 / Forward+ Metal，town 根节点、G12、G20–G30、SEA-ART A01–A03、S2-A/B 均实际开启。1920×1080 Medium、FSR2 0.77（1478×832）、60 cap、VSync，加载 51 段猫动作及两碗。回退同入口使用独立副本，CORE 关闭，两碗退出。原始日志含历史 UID 文本路径回退警告与既有退出 7 Texture RID 警告。逐进程 5 秒 PID 热遥测，critical 或热告警即停、连续两次 serious 即停。[原生输入与热态索引](evidence/core-01/independent/runs.json)

### A–F 独立裁决

| 门禁 | 状态 | 证据及范围 |
|---|---|---|
| CORE-01-A 猫咪 | PARTIAL | 新档真实 E 补两碗，重复添满不扣库存；离开厨房后自主吃、喝各一次，消耗与可见度同步。站立邀请有轻叫，等待不回应可自行结束，E 可接受；冷却后普通 B 抚摸通过。两次有界沙发观察中，一次未等到可回应窗口，一次 C 落座、猫自主坐定、B 接受、C 起身退出。成功时座位 `living_sofa`，距离 1.68 m、无遮挡；保留相邻样板稳定性及猫窝接触观感待签收。 [两碗与走位复测](evidence/core-01/independent/home-clear.json) · [不回应退出](evidence/core-01/independent/company-ignore.json) · [主动 E 与普通 B](evidence/core-01/independent/company-respond-02.json)。 |
| CORE-01-B 采集与交通 | PASS（继承） | E 赶海海螺 0→1，F5 接续出海，Ctrl 自由潜、E 实获活扇贝 0→1，游回同艇返泊；同车往返 438.23 m（去程 220.98 m），保留首次回程失败。只继承 [赶海](evidence/core-01/shore-01.json)、[航行](evidence/core-01/voyage-01.json)、[最终往返](evidence/core-01/town-02.json) 的实测通过部分。 |
| CORE-01-C 交易与所有权 | PASS | 独立核对实际杂货铺 UI 取消不扣费与成交账本（海螺×1，2 值，换陶杯碟×1；活扇贝×1 保留）。在原交易返家 F5 的未修改副本上，I/E 朝无支撑处实际提交，拒绝 `NO_SURFACE_HIT_OUT_OF_RANGE`。真实餐桌摆放、Z 回收、重新摆放，库存 / 世界实例依次 1/0 → 1/0 → 0/1 → 1/0 → 0/1，`total_owned=1`。[实际交易](evidence/core-01/town-02.json) · [独立摆放复核](evidence/core-01/independent/placement.json) |
| CORE-01-D 可选故事 | PASS_SCOPED（继承及新档复核） | 从实际跳过序章、可选林岚对话与杂货铺避风段落进入并退出，无样板物品奖励。独立 F9 核对原居民 facts；历史 G09/G10 全矩阵沿用。[实际对话](evidence/core-01/town-02.json) · [事实恢复](evidence/core-01/independent/restore-cup.json) |
| CORE-01-E 存档与回退 | PASS_SCOPED | 文件副本经真实 F5 后退出，新进程 F9 恢复餐桌陶杯碟实例 `town_default-stoneware-9`、位置、库存、居民 facts、猫 ID 和碗可见状态、自行车 ID/位置/朝向；旧 G29 副本两碗默认空。独立 `--no-core-01` 读候选副本后仍可出门，G30 51 动作保留，CORE 字段和交互退出。旧版重存会丢新字段；未覆盖用碗动作中途 F5/F9。[候选重启](evidence/core-01/independent/restore-cup.json) · [G29](evidence/core-01/independent/restore-old.json) · [回退](evidence/core-01/independent/rollback.json) |
| CORE-01-F 短性能 | PASS_SCOPED（继承） | 雨夜 30.06 s / 59.14 FPS / P95 18.470 ms / 0 帧 >50 ms；实骑 30.02 s / 59.50 FPS / P95 21.114 ms / 1 帧 >50 ms（峰值 54.929 ms，实骑 128.22 m、区块加载 +235）。两段 AC_FULL，nominal/fair，未触发热止损。GPU 帧时全零，标 NOT_AVAILABLE。[雨夜](evidence/core-01/rain-01.json) · [雨夜热态](evidence/core-01/rain-01-host.json) · [实骑](evidence/core-01/town-01.json) · [实骑热态](evidence/core-01/town-01-host.json) |

- 雨夜以 C 落座，猫有自主活动及猫窝到访，整段无稳定坐姿陪伴。`manifest.cameraPos` 是启动机位，采样机位为沙发；初载壁炉配置 `startOn=true`，驱动未切换壁炉或灯具。采样时实际灯具开关和活动阴影数未记录，DC 不与 S2 雨夜横比。保留原始帧序列；短性能未补跑。
- 独立输入为 Godot 键鼠事件，交易档副本源于真实 F5。非法摆位用真实 E，无库存、猫状态、位置、剧情或随机状态注入。第一次站姿回应驱动读取了空 HUD，属于测试驱动报错；保留原始失败，第二次用实际接受计数、姿态及动作观测通过。第一次家庭观察停在厨房，猫到达食碗锚点但两碗仍满；普通 B 恰遇起坐过渡，拒绝前后无视线阻挡。后续复测见 A 门禁。猫窝视觉接触、负责人音画、Windows、原生比例及长期热稳定性仍待验证。
- 未发现新的 P0 或当前阶段阻断 P1，建议 CORE-01 技术 PARTIAL 收口。`OP-06/08/09/10` 的品质和后续玩法按唯一质量台账保留。历史 `RENDER-JITTER-01`、`ENG-12`、`SEA-01-LIFECYCLE-EQUIV`、`OP-01..25`、GTM 猫商业许可 P0 保持现有状态。PERF-THERMAL-01 仍 P1 OPEN / PLANNED_NOT_STARTED，排在 CORE-01 后、G31 前。

### 工作区与许可

生产树 `HS09-TE-G20`，共享主库在兄弟目录 `HS09-T01.6/.git`，公开树为 `.hs09-github-snapshot`。原有 3 个 Git worktree，临时完整工作树 0 个，RC2-FINAL 历史脏项原样保留。归档 `_ARCHIVE/historical-unique-20261209` 存在。交接磁盘约 13.30 GiB（WSL 基准 13.19 GiB），Mac 可用约 49 GiB。已核对本轮进程退出与正式树清洁；精确交接锚点随 Git 提交和外审链接提供。

原始运行 JSON、日志及 QA 的 F5 副本保存在本地忽略的 `handoff/g30_trial_evidence/core-01/independent/`。公开增量白名单仅放行交接、台账、匿名运行事件、遥测和 QA 驱动。猫资产仍为 AUTHORIZED_TRIAL，本轮公开增量无媒体。第二次过滤公开交接后停等研发总控外审和负责人裁决。

## 2026-12-12 · 负责人裁决

CORE-01 以技术 PARTIAL 收口，ENGINEERING_GATE=READY_TO_ADVANCE。锁定生产源码 20a53fc，独立 QA 本地 31a28d3，公开 c7451b10。沙发旁样板一次通过、一次未复现，猫窝接触和主观音画未签收。产品与发行继续 HOLD。负责人已授权承接 [PERF-THERMAL-01](PERF-THERMAL-01_RESUME.md)。
