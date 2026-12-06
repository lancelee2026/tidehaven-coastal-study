# TE-G22 · 海上交通一期

开发分支 te-g22/coastal-boating，工作树 HS09-TE-G20。G21 冻结 b627c774，G21 收口及已审 DS-R01 集成 9ca632c。G21 整体 PARTIAL。

## S1 · 原船、登船和驾驶

复用 G08 现有 4.74 m 开放艇、同一泊位、栈桥和材质。沿用 T01 的 W/S、A/D 和 3.15 m/s 前进参考。接入现有 E 交互，鼠标独立环顾，低频随动相机，暂停清除舵与油门。独立的船位、偏航及挂卸状态和原共享海面裁切已接通。无新资产或外部音源。

原生 Metal 实际按键与相对鼠标完成小屋、街路、栈桥及登船。首次停在泊位，第二次在 x=19.559 的旧浅水泊位向常规吃水约束过渡处停住，两个失败报告保留。根据同一港区真实地形剖面校准窄泊位与艇底碰撞查询的过渡。独立 headless 物理夹具沿原泊位朝外检查 70 点全通，不能替代原生返航。停止重复 S1 原生短路线，将泊位离靠纳入 S2 连续路线。

原启动命令附加 --g22-boating；所有验证使用单独的 --g10-qa-slot /tmp/…/slot.json。取消 --g22-boating 回退 G21，取消 --g20-coast 回退 G18，三个入口分别用不同槽位。

## S2 · 跨分块出海、潜捕、返船和靠岸

原生 M4 Metal Forward+，1080p / FSR2 0.77 / Medium / G12-A。共用 Godot 事件驱动实际出屋、走到栈桥并 E 登船，W/S 与 A/D 起步和转舵。船位约从 (17.26, -23.8) 到 (52.07, 10.52)，分块中心 (-2, 1) → (0, 0)，过程新增 75 块、释放 17 块。停船后 E 入水，Ctrl 潜游，E 实采原浅礁扇贝，空格上浮，用 E 返回同一运行实例，再逆向靠岸并站上栈桥。无角色或船位赋值。证据 [原生路线](evidence/te-g22/s2-native-route.json) 和 [实机截图](screenshots/te-g22/)。首次 S1 出港失败在此得到原生复核。

行驶确认整个带宽船体的水深、加载状态和碰撞终点，另扫实际前进路径。沿现有流式窗口优先已有前方任务。泊位浅水仅对原窄航道应用受控过渡。原环境音继续播放，历史船只专用合法音轨尚未找到。M4 本次退出仍见 7 Texture RID。

## S3 · 船位存档和 32 件货仓

源码交付 **ef0f8b9936d0f010aec8f00c69ba28cd2cfcbfd2**。货仓限定为现有无单件属性的捕捞和赶海资源，32 件按数量合计。船上按 I 或 Tab，选择资源，逐件存入或取回。背包与货仓用已有原子存档一同提交。写入或替换失败回滚两处库存。货仓内资源不计入兑换，取回后进入现有等价交易。继续使用 2.1 存档和现有版本校验；旧 2.0 档没有船状态时用合法泊位。候选和 QA 槽禁止回退到正式 G18 的 V1 迁移副本。

最终原生按键与鼠标事件完成 17 项，包含 S2 全路线以及货仓存入、取回、再次存入和记住海上驾驶状态。货仓打开时油门输入不会移动小艇。最终路线加载 77 块、释放 17 块，远海停泊约 (52.046, 10.484)，回泊后船位约 (17.834, −23.781)。海面裁切使用实际船体横纵摇变换和原 T01 船体截面。船体随波，摄像机仅低频升降并可环顾。

新进程读取原生隔离档的副本。核对同 ID、位置、朝向、货仓、驾驶零速、稳定乘员状态及海面裁切；夹具验证缺块安全拒绝、实体卸载与重挂、满货仓/满背包、模拟写入与替换失败、取回后实际等价兑换一次。旧档和 G18 默认模式另起独立进程验证，原生隔离源档 SHA-256 前后相同。首次重启夹具将 JSON 数量浮点与运行时整数直接比较而误报，按整数单位比较后通过。第二份重启报告中障碍夹具先于邻接碰撞就绪，单独等待并验证无障碍基线、以独立物理射线命中真实摆放碰撞体、再验证船首拒绝，全部通过。原始失败均在下方证据。

原生条件为 Apple M4、AC 接电、lowpowermode=0、Godot 4.7.2 Forward+ Metal、Medium、G12-A、FSR2 0.77、1920×1080 输出。无抓帧的出港后跨区观察为 15.166 秒 / 908 帧，59.87 FPS，P95 19.828 ms，P99 21.218 ms，最长 48.164 ms。此段是开发观察。两个独立正式 30 秒门禁保留 NOT_RUN。当前退出 7 Texture RID，历史 ObjectDB 失败不关闭。历史 RENDER-JITTER-01 原级别、未知归因及负责人例外沿用，本轮路线未见持续高频交替，F8 专项 NOT_RUN。

## 阶段门禁

| 门禁 | 开发状态与证据 |
| --- | --- |
| BOAT-01 出海闭环 | PASS（开发原生实跑）。小屋、栈桥、登船、前进/转舵、跨块、停船、潜游实采、返同艇、倒车靠岸与离船 |
| BOAT-02 安全与状态 | PASS（开发范围）。正常路线实跑，缺块与真实障碍定向夹具，旧档、全新进程、船只卸载重挂均有证据。独立长程挂卸仍待验 |
| BOAT-03 货仓 | PASS（开发范围）。原生界面双向转移，事务满仓/满袋拒绝、失败回滚、新进程恢复、现有精确兑换通过。无需范围例外 |
| BOAT-04 基础反馈 | PASS（开发范围）。实际艇位、随波横纵摇、速度反馈、低频相机及正常输入；负责人舒适度、音画主观签收 NOT_RUN |
| BOAT-05 性能与回退 | PARTIAL。G18 默认隔离通过；两段正式 30 秒性能门禁 NOT_RUN。开发观察见帧时间 |
| 阶段判定 | **READY_FOR_QA** · **PRODUCTION_GATE: HOLD**。等待 ChatGPT 开发交付预审及独立 QA 放行 |

## 原生启动与回退

每个运行使用新建临时目录。G22 中点击画面捕获鼠标，栈桥端面向小艇按 E，W/S 航行和倒车，A/D 转舵。停稳后按 E 上栈桥或沿船舷入水。游回舷边、上浮并面向船体按 E 返回。Ctrl 下潜，空格上浮；船上按 I 开货仓，F5/F9 保存和读档。

~~~bash
cd "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20"
G=/Applications/Godot.app/Contents/MacOS/Godot
QA=$(mktemp -d /tmp/tidehaven-g22.XXXXXX)
"$G" --path godot --log-file "$QA/engine.log" --resolution 1920x1080 -- \
  --world town --g20-coast --g22-boating --g12-space --quality medium \
  --upsampling fsr2-77 --g10-qa-slot "$QA/slot.json"
~~~

回退到 G21 时移除 --g22-boating，回退到 G18 时也移除 --g20-coast。每个回退入口另建 QA 目录。开发自动输入使用相同参数，在 -- 前增加 --script "$PWD/tools/godot/g22/route.gd"，在 -- 后加 --qa-mode boat-cargo --out-dir "$QA"。该路线结束时，临时槽保留海上乘员和 1 件扇贝，供独立重启探针复制。契约脚本使用 --headless，替换为 --script "$PWD/tools/godot/g22/contracts.gd"。复制原生槽到新的临时槽后运行 --boat-fixture restart 或 obstacle。legacy/default 模式使用空槽，加 --boat-source 指向原生测试槽，default 移除两个候选开关。所有夹具说明和结果均区分位姿设置与实际输入。

## 证据与发布边界

- [最终原生路线与开发性能](evidence/te-g22/s3-native-route.json)、[原始帧时间](evidence/te-g22/s3-frame-ms.json.gz)、[供电](evidence/te-g22/native-power.txt)。
- [新进程契约](evidence/te-g22/contract-restart.json)、[首次夹具记录](evidence/te-g22/contract-restart-first.json)、[定向障碍复核](evidence/te-g22/contract-obstacle-physics.json)、[旧档](evidence/te-g22/contract-legacy.json)、[G18](evidence/te-g22/contract-g18.json)。
- 实机 1920×1080 JPEG，[泊位](screenshots/te-g22/01-berth.jpg)、[外海驾驶](screenshots/te-g22/02-offshore.jpg)、[潜游](screenshots/te-g22/03-underwater.jpg)、[返港](screenshots/te-g22/04-return.jpg)、[货仓](screenshots/te-g22/05-cargo.jpg)。截图保留码头远处悬岩及艇缘细水线，归入质量待办。媒体约 1.24 MiB，G21 加 G22 新增证据合计约 2.97 MiB。临时槽、导入缓存及原生整日志不入 Git。
- T01 原始源码 95d766ba8e51bf6cc111c126832e98349aebce28，核对 world-driver.js、geo.js、world.js、coast-art.js、reef-world.patch 和 inventory-test.cjs。G08 [现有资产许可及指纹](../godot/assets/town/LICENSES.md)，G19/G20/G21 [海洋历史与公共源](../docs/engine/CAPABILITY_REGISTER.md)。无新增第三方资产。没有找到独立历史船只音轨，沿用公共海岸环境音。
- 冻结 [G21 公开检查点](https://github.com/lancelee2026/tidehaven-coastal-study/commit/ce9816238863349074c5cae7ea6e9bc6995845a2)。G22 开发与独立 QA 分别按常设授权在正式仓库推送许可过滤技术快照，匿名核查后分别等待 ChatGPT 开发预审和最终外审。默认切换、发行及 G23 须由负责人另行授权。独立验收使用本接力及仓内 F8 入口。Windows、原生比例、人工音画均 NOT_RUN。
- 实际本地检查点在北京时间 00:23–00:39 形成。原生验证通过客户端自动审查启动，工具调用累计约 21 秒（含进程启动及返回等待，审批净时长无独立遥测）。没有逐切片人工等待。

[G22 开发过滤快照](https://github.com/lancelee2026/tidehaven-coastal-study/commit/bec35d5cffbfa6051180519a4cbee79b1bbe0079)已推送并匿名核查。固定提交页、接力页、证据目录和 54 个增量文件可读取。等待 ChatGPT 开发交付预审。

## 独立 QA 接管检查点

本地接管分支 `te-g22/coastal-boating`，HEAD `45be9a219d8bb62575ebbc513dd6749494de8b78`，工作树干净。被测生产源码 `ef0f8b9936d0f010aec8f00c69ba28cd2cfcbfd2`，接管 HEAD 的 `godot/` 与之无差异。第一次固定快照的提交页与船只源码匿名可读。开发 908 帧数据已按最近秩复算，仍只作开发观察。

独立首轮使用 Godot 事件通过小屋、登船、跨区、潜捕、返回同艇、双向货仓和返港离船。[原生主路线](evidence/te-g22-qa/native-core-route.json)。独立进程夹具通过存档恢复、写入/替换失败回滚、满仓满袋、精确兑换、旧档和 G18 默认隔离。固定船首障碍探针在有、无障碍时均复核，原开发失败继续保留。[隔离契约](evidence/te-g22-qa/contracts.json)。本检查点后的测试为替代进出港、真实输入挂卸和两段正式性能。

独立替代路线通过。离泊后从 `(29.4, −22.95)` 出港，返港先经 `(32.3, −22.4)` 再倒进狭槽。刻意继续倒车时在浅水止住，向前脱离后正常站上栈桥。两次用正常游泳输入远离约 47 m，再回同一艘船。每次释放船体后重挂恰好一个新实例，稳定 ID、船位、朝向和扇贝货物一致。[替代路线及两趟驻留计数](evidence/te-g22-qa/native-harbor-and-residency.json) · [非性能窗口运动数据](evidence/te-g22-qa/native-motion.json.gz)。

## 独立 QA 最终结果（2026-12-07）

**PARTIAL** · **PRODUCTION_GATE: READY_TO_ADVANCE**（工程建议，等 ChatGPT 最终技术外审与负责人裁决）。

| 门禁 | 结果和实际范围 |
| --- | --- |
| BOAT-01 出海与返港 | **PASS**。独立主路线和替代路线均通过。小屋步行到栈桥，登船、转舵跨分块，停船下潜实采扇贝，返回同艇，再倒车靠岸离船。主路线记录 17 块释放，替代路线记录 78 块加载及 17 块释放。 |
| BOAT-02 安全、船状态及持久化 | **PASS**。狭槽逆行探到浅水边界时，艇中心停在栈桥端外 1.42 m，实际向前脱离并登岸。真实游泳往返两次触发释放、重挂、返船，分别远离 46.82 m 和 46.97 m。独立进程 F9 恢复在船状态和货物。无障碍基线可行；合成船首障碍经独立射线确认，持 W 位移 0 m。标记当前块缺失时持 W 位移 0 m，恢复后实际前进 1.40 m。旧 2.0 格式夹具回到合法泊位且保留背包与采集记录。 |
| BOAT-03 货仓 | **PASS**。原生界面实存、实取、再存一次，打开货仓后按 W 船位不变。独立夹具核实满 32 件货仓和满 99 件背包拒绝，模拟写入与替换失败时双库存和磁盘档均保全，货仓内资源不能兑换，取出后一次精确兑换。无需货仓范围例外。 |
| BOAT-04 基础反馈 | **PASS**（技术）。速度由静止到 3.15 m/s，鼠标环顾约 0.98 rad 时艇朝向不变；动态证据中可见起步、转视角、离船时舷侧近景和再次登船。检查的片段和路线未见持续严重穿模、艇内整体浸水或相机失控。艇内细水线、远景悬浮岩块/房屋继续登记。 |
| BOAT-05 性能与默认隔离 | **PASS**。两段正式窗口均达标。G18 单独空槽无候选艇，拒收候选船档，写出的隔离 G18 档没有 `coastalBoat` 或 `aboard` 字段。 |

正常路线使用自动注入 Godot 的实际键鼠事件。负边界报告独立标出 F9 档副本、合成障碍物、缺块标记和夹具库存。开发 `contract-restart.json` 的 `physical_bow_obstacle_rejected=false` 保留原样；本轮两次 headless 均核实碰撞就绪，原生负边界再验证实际油门与恢复。雨夜使用冻结 G21 的独立 QA 灯具槽副本，F9 恢复后设定原比较机位，人物物理、猫、灯、GI、阴影及 G21 生物保持正常执行。

| 正式独占窗口 | 时长 / 实绘帧 | FPS | P95 / P99 / Max（ms） | 门槛与结果 |
| --- | ---: | ---: | ---: | --- |
| 晴天持续驾船跨区 | 30.016724 s / 1795 | 59.800 | 19.295 / 21.428 / 57.234 | ≥45 FPS，P95 ≤33.3 · **PASS** |
| 雨夜小屋，带猫、自购灯开且投影 | 30.000406 s / 1487 | 49.566 | 21.801 / 22.459 / 36.081 | ≥45 FPS，P95 ≤23.012 · **PASS** |

M4 AC 接电，`lowpowermode=0`，Godot 4.7.2 Forward+ Metal，G12-A / Medium / FSR2 0.77，输出 1920×1080，内部 1478×831。各自单一 Godot 进程，菜单或失焦 0 帧。时间间隔来自 `process_frame` 单调时钟，段内实际绘制计数与间隔数一致，百分位按最近秩。窗口内无抓帧、录像、渲染探针或额外诊断；渲染尺寸探针在窗口前拆除。晴天连续持 W，位移 94.53 m、最低 3.078 m/s、中心块 `(−1, 1) → (1, −1)`、新增 68 块 / 释放 51 块。雨夜玩家静止，猫实际移动 4.077 m，玩家灯亮度 0.828、可见且投影，两端都保留 63 个活动块。

两趟真实挂卸同船位采样的节点数 2967 → 2981 → 2981，资源 1937 → 1937 → 1937，显存约 2323.86 → 2323.89 → 2323.89 MiB，音频节点 10 → 10 → 10。首次回挂有节点差值，第二趟未再增长；长期资源增长 **NOT_RUN**。雨夜退出仍报 7 Texture RID / 23 ObjectDB（历史 `ENG-12` **FAIL / OPEN**）；其余原生进程也记录 7 Texture RID。历史 `RENDER-JITTER-01` 在本轮代表路线 **NOT_REPRODUCED**，原 **OPEN / INTERMITTENT**、归因未知和暂不阻断例外继续沿用。F8 专项 **NOT_RUN**；低频运动记录和 12 FPS 短片无法排除高频交替。人工驾驶舒适度、音画、Windows、原生比例 **NOT_RUN**。

### 证据索引

- [晴天摘要](evidence/te-g22-qa/sunny-sailing.json) · [晴天逐帧](evidence/te-g22-qa/sunny-sailing-frame-ms.json.gz) · [供电及进程](evidence/te-g22-qa/sunny-sailing-conditions.txt)。
- [雨夜摘要](evidence/te-g22-qa/rain-cottage.json) · [雨夜逐帧](evidence/te-g22-qa/rain-cottage-frame-ms.json.gz) · [供电及进程](evidence/te-g22-qa/rain-cottage-conditions.txt)。
- [原生主路线](evidence/te-g22-qa/native-core-route.json) · [替代港线和两趟挂卸](evidence/te-g22-qa/native-harbor-and-residency.json) · [原生 F9、障碍与缺块夹具](evidence/te-g22-qa/native-navigation-fixture.json) · [事务和旧档夹具](evidence/te-g22-qa/contracts.json) · [退出告警](evidence/te-g22-qa/native-exit-warnings.json)。
- [出海](screenshots/te-g22-qa/02-offshore.jpg) · [潜水](screenshots/te-g22-qa/03-underwater.jpg) · [返港](screenshots/te-g22-qa/04-return.jpg) · [货仓](screenshots/te-g22-qa/05-cargo.jpg) · [雨夜](screenshots/te-g22-qa/07-rain-cottage.jpg)。[独立动态短片](evidence/te-g22-qa/native-motion.mp4)为 F9 起步的短程航行、环顾、下水、返船，1280×720、12 FPS、9.58 s、无音轨。检查了代表帧及操作结果，用于技术验证。开发原始证据与失败全部保留。

### 独立复测入口

上文原生启动及 G21/G18 回退命令适用于本轮生产源码。自动复测每次新建隔离目录。追加原生脚本参数时，`--script` 放在引擎分隔符 `--` 前，模式和路径放在分隔符后。

~~~bash
cd "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20"
G=/Applications/Godot.app/Contents/MacOS/Godot
qa_run() {
  "$G" --path godot --log-file "$3/engine.log" --resolution 1920x1080 \
    --script "$PWD/tools/godot/g22/$1.gd" -- --world town --g20-coast \
    --g22-boating --g12-space --quality medium --upsampling fsr2-77 \
    --g10-qa-slot "$3/slot.json" --qa-mode "$2" --out-dir "$3"
}
ROUTE=$(mktemp -d /tmp/tidehaven-g22-qa-route.XXXXXX)
qa_run route boat-cargo "$ROUTE"
qa_run independent_route boat-cargo "$(mktemp -d /tmp/tidehaven-g22-qa-boundary.XXXXXX)"
NAV=$(mktemp -d /tmp/tidehaven-g22-qa-nav.XXXXXX)
cp "$ROUTE/slot.json" "$NAV/slot.json"
qa_run navigation_boundary navigation-fixture "$NAV"
qa_run formal_performance sunny-sailing "$(mktemp -d /tmp/tidehaven-g22-qa-sun.XXXXXX)"
RAIN=$(mktemp -d /tmp/tidehaven-g22-qa-rain.XXXXXX)
cp /tmp/g21qa/rain-final/slot.json "$RAIN/slot.json"
qa_run formal_performance rain-cottage "$RAIN"
~~~

雨夜源槽为本机历史 QA 夹具。若该临时文件已清理，先用独立槽在杂货铺兑换陶瓷台灯，回小屋摆放并打开，切到雨夜，用 F5 保存后复制到新的雨夜复测目录。两个正式窗口须串行独占，复测勿开其他 Godot。短片可用 `navigation_boundary boat-motion`，起点为另复制的同一原生海上隔离档，产生的临时帧仅用于本地编码。

QA 未修改生产源码。运行时、资产、正式用户档和默认入口无提交增量。新增证据及 JPEG 共 2,972,145 字节（2.83 MiB），公开增量仅交接文档、QA 脚本和许可明确的验收证据。快照锚定第一次公开交接，公开提交元数据记录被测源码和 QA 最终本地 HEAD。

负责人于 G23 点火批准 G22 PARTIAL 收口。最终技术外审建议 READY_TO_ADVANCE，BOAT-01～05 工程通过，人工驾驶舒适度、音画、Windows、原生比例仍 NOT_RUN。独立 QA 冻结点保留在 G22 分支。
