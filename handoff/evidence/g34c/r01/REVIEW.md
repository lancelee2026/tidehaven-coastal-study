# TE-G34C-R01 开发证据

**DEV_GATE=READY_FOR_REVIEW · QA_LEVEL=L3 · QA_STATUS=NOT_RUN · ENGINEERING_GATE=READY_FOR_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD**

## 存档与模态

原双故障保住旧主档与旧备份。实际改名后校验失败、回滚失败、中断跨进程和反复 F5/F9 均通过开发矩阵。 [隔离故障矩阵](transaction-final-run.json.gz) · [中断边界及 PID](interruption-host-interruption.json.gz) · [中断退出](interruption-host-supervisor.json.gz) · [跨进程反复 F5/F9 与隔离人工恢复](final-intact-run.json.gz)

- [缺主档](final-missing-primary-run.json.gz) · [损坏主档](final-corrupt-primary-run.json.gz) · [仅剩工件](final-pending-only-run.json.gz) · [损坏待恢复副本](final-corrupt-pending-run.json.gz) · [有冲突的合法主档](final-conflict-run.json.gz) · [提交后双故障重启](final-post-double-run.json.gz) · [旧版孤立工件](final-legacy-pending-run.json.gz) · [C-off 及混入 C 工件的合法 B](off-final-run.json.gz)
- 售罄主读和备读的 XZ 都回到 (48.934, 11.700)。脚点 Y 由 −1.646 到近水面，盘鲍实有量为 0 时仍保留采集历史、代数及观察 ID；任务、关系、剧情、库存、家居、猫和天气受测字段通过。 [主读](sold-primary-host-run.json.gz) · [备读](sold-backup-host-run.json.gz)
- 原 QA 的双故障原始证据和原裁决保留。R01 先前跨进程记录已恢复正确内容，也发现上浮提示遮住只读提示，保留失败并在最终源码重验。 [原始 P1](../independent/save-3-run.json.gz) · [R01 首次复验](restart-intact-run.json.gz)
- 1080p 和 720p 均通过暂停、手记三页滚动、键鼠切页、焦点返回、背包手记按钮及其他排他模态。暂停/继续、盘点与冲突键均为原生输入。商店、对话测试只种现有面板入口状态。两种尺寸均有玩家相机存证。 [1080p](modal1080-key-run.json.gz) · [720p](modal720-key-run.json.gz)

## 路线与继承

小屋至原泊位通过。出海、潜捕、货仓和原泊位上岸通过。港至杂货铺通过。实兑并生成回家接力档通过。成交后回家通过。同一因果链通过。原泊位及成交回家已有独立分段证据。初次海程在货仓驱动的空滚动容器报错，保留该次失败。路线以最终实际脚点、状态与原生 F5/F9 哈希链判定。回家后按 C 未触发坐下。 [解析与签名](route-preflight-run.json.gz) · [小屋和原泊位](route-home-run.json.gz) · [初次海程](route-sea-run.json.gz) · [逐次运行](index.json) · [门禁与哈希链](gates.json)

原全栈外海 30.695406 秒、54.373 FPS、P95 22.265 ms，近礁 30.784035 秒、59.804 FPS、P95 20.577 ms。本次仅变更保存和 J 入口，新增工件文件操作在存取事件执行；常规全栈运行核验渲染参数、宿主与候选状态，未重开性能专项。OP-25、115.683 ms 近礁长帧、GPU 缺测、SEA-01、新海域、六居民/三店美术及商业猫许可继续留在原台账。 [继承原始性能](../independent/performance.json)

开发自测使用 M4 Metal 严格监督及唯一隔离槽。保留沙盒退出、清晰区分的解析/驱动失败、实际中断退出和前一生产 SHA 的证据。生产增量先补正只读提示、SHA 校验和已提交后的清理反馈，最后将模态守卫移到 J 键入口，复验背包原有手记按钮。存档、售罄、原生生活链继承上一源码的运行证据。该生活链通过键盘开手记。 [生产边界](production-proof.json) · [真实文件指纹](real-save-fingerprints.json) · [工作区](workspace.json)

开发快照从 `35e3ac70246c844b8f85d9c7a98fc7dec2973c43` 快进。独立 QA、人工音画、人工实鼠、Windows、长期热态及发行签收未执行。
