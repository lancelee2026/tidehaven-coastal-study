# G33-A 小镇故事交接

现行独立裁决见文末，开发记录保留。

**DEV_GATE=PASS_SCOPED · QA_LEVEL=L3 · QA_STATUS=NOT_RUN_PENDING_EXTERNAL_REVIEW · ENGINEERING_GATE=READY_FOR_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · RUNTIME_GATE=ATTESTED**

G32 技术 PARTIAL 已批准收口。G33-A 生产基线为 `bda9662e323b0d08b3d926436147e8f6b273bdf4`，固定生产源码为 `c6bb1c9908336355a0c2c63fb66bb70ae1a227e2`。最终四次实机的运行 HEAD 为 `8dc41b6468c0e458b51e96c2b5c8efc581c22d01`，仅后续证据和交接文件另行提交。生产增量为 4 文件，+717/−12。公开开发快照沿 `te-g31/home-life` 的 G32 独立 QA 快照 `c21119aef31aef56b78fbe0b2bd7638d617db072` 延续。[GitHub 开发交接](https://github.com/lancelee2026/tidehaven-coastal-study/compare/c21119aef31aef56b78fbe0b2bd7638d617db072...te-g31%2Fhome-life)

## 实际玩家路径与覆盖

复用 (E) 触发的原生对话面板。开发驱动把玩家放到居民当前位置附近，随后通过原交互射线、E、实际鼠标事件或方向键与回车操作。截图取自 `player.camera`。逐次输入及文字见 [实机事件](evidence/g33/a/03-dialogue-reward.json.gz)。

| 人物 | 经过的真实界面 | 其余覆盖 |
| --- | --- | --- |
| 林岚《开店第一周》 | E → 问开店多久 → 问杯子送哪 → Esc → F5 → E 回来续送错货 → 明确完成 → E 回声；未认识周砚时隐藏跨居民选项 | 下一进程 F9 恢复同一分支。另一首选及熟人回声按定稿和图验证 |
| 周砚《送错的纸箱》 | E → 原兑换列表并退出 → 问做生意有什么不方便 → 问何时认识林岚 → 明确完成 → E 回声 → 问是否常去林岚那里 | 另一首选按定稿和图验证。本轮开了兑换面板，未实做交易 |
| 陈汐《没出海的那天》 | E → 明确拒绝旧浅礁任务 → 问潮讯站记什么 → 问没出海是否也记 → 明确完成 → E 回声；无采集记录时隐藏浅礁回声 | 由既有库存 API 放入合法冠螺采集记录，再以实机 UI 打开浅礁回声、接受并领取旧任务奖励。邻里入口显示，邻里正文与另一首选按定稿和图验证 |

旧浅礁赠杯实机仅入背包一次，UID 为 `quest_reward_first_reef_visit`，冠螺保留；再次调用领取 API 被拒。新三条故事均不发奖励。候选存档继续使用 `residentLife` v3 与 `coastal_story` v1。九个有限关系标签由两种互斥首选和明确结束组成。Esc 或普通退出保留已选分支；只听问候不新增首选或完成标签。

剧本 v2.0 固定 SHA256 `742aca87e3a8257b2cb2ef3e16d062b8ea4b3e1c3d3504575dad4e87f93d7da3`。已核对 132 个字段，覆盖旧 9 节点、旧奖励提示、13 条语境、序章与章标题、结尾和新增 19 节点。台词使用定稿，赠杯提示使用定稿允许的正式物品名「手工海盐釉陶杯碟」。(E) 打开问候时显示语境，后续节点收起。实机核对序章，结尾用三种已完成度夹具验证正常正文、旧档缺少三人事实时的备选正文和已看过时不重播。[定稿](../docs/story/CHAPTER01-NARRATIVE-SCRIPT.md) · [逐字段核对](evidence/g33/a/text-fields.json)

![林岚的新对话入口](evidence/g33/a/01-lan-entry.jpg)
![周砚的林岚回声](evidence/g33/a/02-zhou-cross-echo.jpg)
![陈汐的记录回声](evidence/g33/a/03-chen-resident-echo.jpg)

## 存档与兼容

- 首选后的真实 F5 → 独立进程 F9 → 真实 E 并进入正确续聊页，F9 前后夹具哈希一致。三位居民读回后 0.9 秒测得 XZ 误差均为 0 m。此处是近时采样，G32 的同步 P0 按原证据引用。
- G32 此前生成的隔离档经候选导入分支只读加载，真实 F5 写入新的隔离 G33 槽。导入前后对比了两个存档。库存与 UID、家具布局及其位置、猫与猫碗、故事、既有任务和关系，以及镇内船、32 格货仓和自行车状态相同。时间和日程推进字段随实机自然变化。工作槽主档与备份共 8 项的存在性与 SHA256 前后一致，实际存在 1 项。G33 默认仍需显式开关，正常候选槽为 `user://tidehaven_g33_candidate_save.json`，本轮所有写入均使用隔离路径。
- G33-off / G32-on 的实际 F9、F5 代表性测试覆盖由 G33 生成的主档和仅备份，均有对应拒绝提示。故障夹具覆盖损坏主档配 G33 备份、含新标签的无标记主档、有效旧主档配 G33 备份。有效旧主档可读，F5 保护 G33 备份。所有拒绝前后哈希一致，未产生 `.corrupt`。G33-on 对无标记的 G33 标签、互斥首选冲突、完成缺首选和标签错归均拒绝。
- 定义负控覆盖重复节点、非法 speaker/next/condition、无无条件出口、未注册事实/标签和重复旧任务奖励定义。实机及直接 API 结果分别记录。[旧档字段差异](evidence/g33/a/import-field-invariants.json) · [F9、导入与结尾](evidence/g33/a/04-f9-import-endings.json.gz) · [关闭候选](evidence/g33/a/05-off-guard.json.gz)

## 运行与边界

| 镇区短窗 | 步行 | 平均 FPS | P95 / P99 / 最大帧时 | 长帧 |
| --- | ---: | ---: | --- | --- |
| 31.017 s | 13.70 m | 60.00 | 18.971 / 19.941 / 24.385 ms | 大于 23.012 ms 4 帧，大于 33.333 ms 0 帧 |

M4 / Metal Forward+ / 1920×1080 / Medium FSR2 .77 / 60 cap 与 VSync。进出居民对话后恢复镇区实走。严格监督 5 秒采样、210 秒上限，PID/birth 与宿主数据一致。短窗内 7 个宿主样本均 nominal，CPU 43.5–53.5%，RSS 836.8–886.8 MiB，宿主系统负载电源 API 30.223 W。GPU 帧时不可用。非 Godot 预检验证自然退出与模拟停止信号。原始日志与隔离槽保存在本机忽略区，公开仅含脱敏派生品。第 1 次启动发现 Godot 类型推断错误，已补显式类型。第 2 次自动指针未跑通周砚，第 3 次复跑以真实注入指针完成 25 次对话点击，另 5 次由原生键盘导航完成。双输入路径留痕，人工连续鼠标操作仍待验收。[监督与 SHA256 索引](evidence/g33/a/index.json)

家内渲染、模型与场景源码未进入本轮生产差异。G32-R01-D 固定 `2766cd86` 的家内雨夜静态证据及 9.58 m 动态部分覆盖继续按原范围引用，独立 G32 `bda9662` 的 house 动态补窗仍未执行。G31 fair FAIL、OP-25、ENG-12（7 个 Texture RID 退出告警本轮仍见）、RENDER-JITTER-01、G32-POSE-CONTINUITY-01 降级提示、远区冻结、中景滑行、防抖和猫商业许可 P0 均留现有台账。产品人工音画和语气、Windows、长时热稳态均待验。三幅图中的现有居民使用 Rocketbox MIT 资产；画面经逐张查验，未出现试用猫和存档界面。[居民许可](../godot/assets/residents/LICENSES.md) · [G32 原范围](TE-G32_RESUME.md)

## 复跑与试玩

正常人工试玩使用全栈启动器，为本次试玩分配独立槽。在镇内找咖啡馆、杂货铺、潮讯站的居民，靠近按 E。Esc 可退出对话；退出后 F5 保存，重开相同隔离槽用 F9 恢复。

```sh
slot_dir="$(mktemp -d /tmp/tidehaven-g33-playtest.XXXXXX)"
bash tools/godot/ocean_energy_s1/run_fullstack.sh --slot "$slot_dir/slot.json" -- \
  --g31-home-life --g32-resident-life --g33-town-story
```

受监督复跑从生产树根执行。每次输出的运行目录独立。较新的文件名由启动器打印。将当次 `g33_play` 产生的 `pending.json`、`slot.json` 和已验的 G32 隔离档路径分别填入变量。公开过滤快照供审阅，实机复跑用本机完整生产树。

```sh
source_sha=c6bb1c9908336355a0c2c63fb66bb70ae1a227e2
tools/godot/g32/r01_run.sh g33_play --g33-story-check --source "$source_sha" -- --g33-town-story
tools/godot/g32/r01_run.sh g33_replay --g33-story-check --source "$source_sha" \
  --fixture "$pending_g33_slot" -- --g33-town-story --g33-legacy-fixture "$old_g32_slot"
tools/godot/g32/r01_run.sh g33_off --g33-story-check --source "$source_sha" \
  --fixture "$completed_g33_slot" -- --no-g33-town-story --g33-legacy-fixture "$old_g32_slot"
tools/godot/g32/r01_run.sh g33_perf --g33-story-check --source "$source_sha" -- --g33-town-story
python3 tools/godot/g33/story_data.py
```

## 待研发与产品签收

G33-B 尚未授权。老陈／潮声鱼铺 `saltwind_fish_shop`、小岚／石阶修理铺 `stone_steps_repair`、阿禾／海玻璃手作工坊 `sea_glass_studio` 保留独立身份和位置。后续需确认可进入路径、碰撞、驻点与演员资源许可，鱼铺收购、修理和摄影手作需有经批准的真实功能才接玩家文案。第 6 节及 E00–E07 扩展仍处剧本规划。G34 未启动。独立 L3 与产品人工验收待外审授权。

## G33-A · 独立 L3 QA 裁决

**DEV_GATE=PASS_SCOPED · QA_LEVEL=L3 · QA_STATUS=PARTIAL · ENGINEERING_GATE=READY_TO_ADVANCE · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · RUNTIME_GATE=ATTESTED**

固定生产源码 `c6bb1c9908336355a0c2c63fb66bb70ae1a227e2`。实际开发交接及独立运行 checkout `ff193993c78b677dee33210d6a99038b3ab93bcc`，开发最终运行 `8dc41b6468c0e458b51e96c2b5c8efc581c22d01`。开发公开 [044a939](https://github.com/lancelee2026/tidehaven-coastal-study/commit/044a93933e14101fc5297e24d3e9c72d06cc70b0)，相对 G32 公共基线 31 文件，4 个生产文件与锁定源码一致。本次 `godot/` 与批准剧本差异均为零，132 决策及文本字段只读比较逐项匹配。

| 独立切片 | 裁决 | 证据与边界 |
|---|---|---|
| QA-0 谱系 | PASS_SCOPED | 6 份开发 gzip 逐份验证公开/原件/PID/runner SHA。保留 01 类型启动失败与 02 指针未通过。开发 pending `5c46fd3c…` 与 completed `e699e4de…` 分别核对原件。非 Godot 进程独立核验 CPU/RSS、PID/birth、nominal、供电与退出；模拟止损沿用相同严格监督的已验开发记录。 |
| QA-A 交互与剧情 | PARTIAL | 周砚 E→兑换→Esc→E→故事点击走通。真实旧 CORE 收获的余额 3 换 1 杯 G31 柠檬茶，余额 2；玩家放置在合法对话起点以缩短路程。Esc 释放 UI 阻挡，仍显示指针，普通左键点击世界恢复捕获。周砚反侧 `g33_zhou_box` 原生注入指针完成，含无首选问候、首选后退出再聊、明确结束、分支回声、认识林岚后的交叉回声。另有林岚、陈汐反侧入口与选择；陈汐反侧完成。指针断言要求实际 UI/节点/tag 或账目变化，输入轨迹保留，无键盘补救。单独 KEYBOARD_ONLY 入口通过。两张 1080p 玩家镜头样本可读，最长文本、最多选项全覆盖和人工鼠标/观感待签收。 |
| QA-B 存档 | PASS_SCOPED | 周砚首选未完结的真实新 F5 SHA256 `c6448c29bc38e76e06b28727e7c8a3317a924f1556932f04b64d235b8dad3b71`，另起进程按 F9 使用同一字节，真实 E 续同一分支并完成。旧库存、元数据、任务与事实逐项核对。G32 只读导入副本与 F5 新槽通过，保持旧库存/关系/任务/布置；正常/备选结尾与已看不重播用标记夹具独立复验。G33-off 原生主档、仅备份 F9/F5 拒读拒写，哈希一致；坏主档、无标记新标签、有效旧档加新备份经 API 矩阵受保护。 |
| QA-C 性能 | PASS_SCOPED（继承） | 复算最终源码 1861 帧、31.0165 s、实走 13.70 m，60.000 FPS / P95 18.971 / P99 19.941 / Max 24.385 ms（`floor((n−1)×p)`），无 >50 ms。首末有焦点；7 个对齐宿主样本 nominal / AC_CHARGING，GPU 帧时缺测。未追加正式短窗。 |

陈汐的独立样本中，浅礁回声未向不具备指定证据的档案开放。该档来自真正浅礁扇贝采集，扇贝已用于换茶；扇贝并不满足旧任务限定的冠螺或海参采集事实。独立未取得满足条件的真实正例，旧任务唯一赠杯、保留采集物及重复领取拒绝沿用开发的「采集 API 夹具 + 实际 UI」证据。未新跑潜捕。

### 保留的失败与未测

- 5/6 次受监督启动。首轮夹具读取了未创建的序章控件，并误将 Esc 后立即捕获作为必需行为。后续驱动先检查控件，明确验证普通世界左键重新捕获，故事选项仍全部走指针。第一次跨进程库存聚合断言把行内 JSON 浮点数与整数直接比较；定向复测保留两侧原始数值，实际数量、元数据、旧任务和事实相同。最后一次针对浅礁缺证的辅助断言仍要求扇贝留在背包，因此该断言失败，真实回声选项列表保留。以上原件不覆盖。
- 本轮继承固定开发序章与文本证据，人工鼠标、语言观感和完整交互覆盖为 NOT_RUN。新增短窗未见必要，保留 G31 fair P95 26.174 ms FAIL、家内动态不足、OP-25 P1 OPEN、ENG-12、RENDER-JITTER-01、G32 留项及猫许可 P0。
- 槽指纹核对八个名称，实际存在一份，与先前本地开发基准 SHA 一致，运行只使用副本。正式树 HS09-TE-G20、共享主库 HS09-T01.6/.git 及既有三树，约 45 GiB 可用，无新增树或残留 Godot/监控。原报告与档保留私有许可目录，公开仅保留脱敏工具、事件、哈希及核过的两张居民画面。

复跑沿用上方人工试玩入口和受监督启动器。独立驱动为 `tools/godot/g33/independent.gd`，在 `run_fullstack.sh --thermal-run <fresh-dir> --runner <独立驱动绝对路径>` 后使用 `-- --g31-home-life --g32-resident-life --g33-town-story --g32-check g33_play --g32-source c6bb1c9908336355a0c2c63fb66bb70ae1a227e2`。只预置已核验的 `slot.json` 副本。

[独立证据索引](evidence/g33/independent/index.json) · [开发谱系与短窗复算](evidence/g33/independent/development-audit.json)

受测范围未确认新增当前 P0/P1，建议技术 PARTIAL 收口，等待研发总控外审和负责人裁决。G33-B、G34、能效及美术阶段仍待单独授权。

总控已批准 G33-A 技术 PARTIAL 收口，独立 QA PARTIAL、工程 READY_TO_ADVANCE、产品与发行 HOLD。人工鼠标与对白观感仍待签收。批准提前调度 OP-02。[可读性开发交接](TE-UIUX-READABILITY-01_RESUME.md)
