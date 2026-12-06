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
