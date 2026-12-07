# G23-R01 S3 · 开发交接

**READY_FOR_QA · 等待 ChatGPT 开发预审 · PRODUCTION_GATE HOLD**

分支 `te-g23/town-production`，本地工作树 `HS09-TE-G20`。实际受测生产源码 `b929db8b619287442f7e6bb0f175aa89d54b4e18`。最终本地 HEAD 见本次公开快照提交说明。

- 北坊杂货铺原路肩卡点、偏轴接驳均原生双向通过，实际对话和兑换界面通过。[原始输入](evidence/te-g23-r01-s3/grocery-access.json) · [实机 JPEG](evidence/te-g23-r01-s3/01-grocery-north-court.jpg)
- 咖啡馆保留 24 秒门廊停留。店员停留期间原生双向通过，旧停留位姿与剩余时间跨进程恢复，店员随后正常返回柜台。潮讯站原接驳双向复查通过。[原始输入](evidence/te-g23-r01-s3/first-native-access.json) · [原生 F9](evidence/te-g23-r01-s3/cafe-reload-and-patrol.json) · [咖啡馆](evidence/te-g23-r01-s3/02-cafe-porch.jpg) · [潮讯站](evidence/te-g23-r01-s3/03-tide-hall-unchanged-apron.jpg)
- 原航行日志的 `39ba5a0b` 与报告 `d57ad946` 同一生产树、同一采样链。继承原 30 秒晴航窗口及历史有效证据。[Git 溯源](evidence/te-g23-r01-s3/sunny-sailing-provenance.txt)

[完整接力](TE-G23_RESUME.md#r01-s3--局部施工与原生交接) · [S3 执行令](../docs/engine/TE-G23-R01-S3-ACCESS-CLOSURE.md) · [本地试玩与回退](../docs/engine/TE-G23-R01-S2.md#本机试玩) · [原始证据目录](evidence/te-g23-r01-s3/)

---

# G23-R01 · 独立 QA

**工程 PARTIAL · 产品实机签收待负责人 · PRODUCTION_GATE: HOLD**

26 栋实装，近家唯一生活建筑为小屋，盐风街 25 栋。原灯塔与泊位保留。近家旧 P1 双向通过，潮讯站出口复现后完成一次局部修复。北坊杂货铺出门回主巷受路肩阻挡，咖啡馆门廊从两侧被店员挡住，工程通行仍 HOLD。两次同进程家镇往返完成，配对节点、资源对象和分块稳定。三段正式 30 秒性能均通过。v3 旧档迁入、真实 F9/F5、延迟迁移和早期入口隔离有原始记录。正常落座未复见旧图的整片浅色窗景，北坊高位绿色远缘保留美术待办。人工音画与 Windows 未签收。

[QA 接力与复演](TE-G23_RESUME.md) · [实际总平面](../docs/engine/TE-G23-R01-S2.md) · [原始数据](evidence/te-g23-r01-qa/)
