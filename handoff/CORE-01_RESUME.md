# CORE-01 · 自由生活核心玩法闭环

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
