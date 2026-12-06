# TE-G23-TOWN-PRODUCTION · 开发与独立 QA 点火

先只发送 A 及 `TE-G23-TOWN-PRODUCTION.md`。B 保留至第一次 GitHub 开发交接被 ChatGPT 实际预审放行之后。负责人发送 A 即批准 G22 PARTIAL 收口并采纳 G23 范围。禁止两个 Agent 并行操作同一工作树。

## A. 开发点火（Antigravity Neon High；Codex Sol High 可替代）

正式批准《海下拾光》G22 PARTIAL 收口，进入 G23 海边小镇主体建设一期。以附件 `TE-G23-TOWN-PRODUCTION.md` 和本地最新 AGENTS.md 为本轮授权及验收依据，保存执行令到 `docs/engine/TE-G23-TOWN-PRODUCTION.md`，本点火文件保存为 `docs/engine/TE-G23-IGNITION.md`。保留已有 Production First、Reuse First、Lean Repository 和双阶段 GitHub 交接永久规则。

唯一日常工程 `/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20`，Godot 工程 `godot/`。先核实实际 HEAD、分支、dirty、并行 Agent；G22 被测源码 ef0f8b9936d0f010aec8f00c69ba28cd2cfcbfd2、QA 本地 HEAD 09d68fe718538f4ded01ea23b7f212d75f5dc22e、最终公开快照 05a7ca24ebca1812dab540ec26341452102a4697。保留 G22 冻结基线，从核实后实际检查点建立/核实 `te-g23/town-production`。禁止 reset/stash/覆盖新成果。不要重新集成 G21 泥蟹或重做 G22。同步 G22 技术外审及本次负责人批准，保留未测与历史 FAIL。

直接完成 S1–S3：数据化小镇总平面、连续路网与地面承载、≥10栋有效建筑（≥7新增）、≥4实质形态、≥4真实可进入空间（含新增一栋）、三功能区、原三居民与新增区至少一处真实活动/交互，保留既有小屋、商店、港区、G22 驾船/货仓与海洋能力。目标约12栋。禁止三栋加占位盒子凑数。先定位并解决 G22-DOCK-HORIZON 中扩建/主要港区视域内的悬空建筑及实质承载错误；局部装饰、猫步态、蟹姿、船细水线等非阻断 P2/P3 登记唯一台账后继续。不重做海床/GI/阴影，不采购，不降质，不开启 G24。

同一阶段 S1–S3 可连续推进，每个可运行检查点立即本地提交并更新 RESUME。使用唯一隔离测试档，保留 G18 默认与 G21/G22 回退。完成开发最小原生验证和受影响必要回归，不提前包办独立 QA。

按第6节常设授权推送第一次许可过滤 GitHub 技术外审快照，匿名核查固定提交下源码、接力、真实 JPEG、原始证据。提交完整本地源码 SHA、最终本地 HEAD、分支、公开完整 SHA、固定链接和实际试玩/回退命令。记录 TOWN-01～06、验证性质、性能观察、遗留、PRODUCTION_GATE。核心及公开交接均满足才 READY_FOR_QA，否则诚实 PARTIAL/BLOCKED。不得直接推完整本地工程、受限资产或用户档。交付立即停止，等待 ChatGPT 开发预审；不要自动启动 QA 或 G24。不要只给方案。

## B. 独立 QA 点火（Codex Sol Medium，全新独立会话）

你是 G23 独立 QA，不是开发 Agent。只有 ChatGPT 已读取第一次公开快照并批准独立 QA 后，本指令才生效。打开原 `HS09-TE-G20` 工作树，继承实际 G23 分支，不新建工程或无必要分支。完整读取实际 AGENTS.md、阶段文件、开发 `handoff/TE-G23_RESUME.md`、REVIEW、review.json、能力及质量台账、Git diff、第一次公开快照、原始证据及 ChatGPT 预审意见。核实实际 HEAD、源码、工作树，不能回退/覆盖新成果。

执行阶段第4–5节 TOWN-01～06：实际运行建筑计数与四种形态、三功能区、至少四栋真实进出；主路及有意义的替代步行路线、地面承载、至少一个新室内与一名居民新增区活动/交互；既有商店、剧情/任务、存档、G22 港区与短程船只路径、受影响持久化和 G18/G21/G22 回退隔离。保留有效历史证据，仅重测受影响范围，不重新进行 G21 泥蟹或 G22 全量专项。夹具、业务 API 与真实 Godot 注入输入严格区分，人工签收由负责人完成。

正式性能：M4 AC、lowpowermode=0、Forward+ Metal、G12-A、Medium、FSR2 0.77、1080p输出；新增街区连续步行30秒≥45FPS/P95≤23.012ms；雨夜带猫、自购灯实亮并投影30秒≥45FPS/P95≤23.012ms。公共流式/船只/港区碰撞/海面或同屏预算受影响时，增加晴天真实驾船30秒≥45FPS/P95≤33.3ms，否则注明继承 G22 证据依据。正式窗口无抓帧、录像、菜单、额外探针，独占进程，保存 gzip 逐帧数据、实绘帧数、位移、P99/max、必要资源/加载数据。禁止降低画质或关闭生态/GI/阴影。有限生命周期与退出告警按受影响范围验证。

P0/本阶段阻断 P1 只允许一次有界定向修复及必要复测，重大架构问题交外审。G22-DOCK-HORIZON 在 G23 主体承载范围若仍有悬空正式建筑/实质通行破坏，按 TOWN-02 判阻断；远景小装饰等 P2/P3 只登记，不扩大专项。RENDER-JITTER-01 保持 OPEN，复发才 F8 取证；ENG-12 不虚假关闭。所有测试用唯一隔离槽。两次方法失败即保全证据并交外审。

按第6节完成第二次公开交接，即使生产源码未修改也必须单独推送许可过滤快照，常设授权无需另请示。更新 RESUME/REVIEW/review.json/能力台账/质量台账及必要路线；提供实际被测生产源码 SHA、最终本地 HEAD、分支/dirty、公开完整 SHA、固定链接、试玩/回退、各门禁、原始数据、真实 JPEG、遗留与人工未测。遵守 Lean Repository，匿名核查关键源码及证据，保留唯一失败记录。明确 PASS/PARTIAL/FAIL/BLOCKED/NOT_RUN/NOT_REPRODUCED、PRODUCTION_GATE: READY_TO_ADVANCE/HOLD。不能安全过滤则保全本地报告风险，不虚构链接。第二次交接完成立即停止，等待 ChatGPT 最终外审和 Lance 裁决，不启动 G24、不切换默认世界、不发行。
