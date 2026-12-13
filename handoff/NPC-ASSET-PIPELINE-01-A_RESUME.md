# NPC-ASSET-PIPELINE-01-A · 研发总控外审接力

2026-12-13 · HANDOFF-CORRECTION · 原实验结果 PARTIAL

**DEV_GATE=READY_FOR_REVIEW · QA_LEVEL=L1 · QA_STATUS=NOT_RUN · ENGINEERING_GATE=PARTIAL · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS**

本轮补齐一次 PF2.0 L1 许可过滤开发交接。角色实验只覆盖老陈可行性，没有正式 NPC、Godot 入口或生产代码增量。原实验结果继承自 [原始证据指纹](evidence/npc-asset-pipeline-01-a/original-evidence-SHA256.txt)，本次仅核对保全证据与公开副本。L1 定级依据是资产工程验证及交接，无公共运行契约变化。人工美术签收、独立 QA、Idle/Walk/Talk、正式运行及性能均为 NOT_RUN。

## 已确认的范围

- Blender 5.3 + MPFB 2.0.18 正交及直接导出路线可用。成人测试体 1.730 m，臂展 1.745 m。四个相机同尺度和同骨架。
- GLB 独立解析为五个蒙皮网格、53 关节、28,912 三角面。两次 Blender 整场景回读断言的失败保全，原因是导入器的 Icosphere 骨形显示辅助体。
- 老陈美术四视图为 BLOCKED，0/4。可见四张是 Cycles 离线测试画面。直接制作首位角色估算 24–44 人时，按工序和假设见原报告。
- 公开 PNG 只去除嵌入的私人路径元数据。原始画面数据和像素逐张校验一致，原件和原技术成果在本地受控归档保留。

## 仓库事实与交接

- 正式树 `HS09-TE-G20`，分支 `te-g31/home-life`，本地 HEAD `baea19a8a36754c8fd8030ac32490e62f11c99d4`，工作树干净。继承的锁定生产源码为 `05ec513ba4017bc22575fd17a347e5cbdecfa703`。两者在 Godot 目录和居民准备脚本范围内无差异，Blender 证据源为隔离实验而非 Godot。
- 共享对象库 `HS09-T01.6/.git`，沿用 `.hs09-github-snapshot`。本次公开分支 `te-g31/home-life` 的直接父提交为 `b5d05e5281e7e631dc449260cd84a7fdc6764bab`。原默认分支指向 `c63a9a8ecc07c103634b311c94c36fe4d7bca4c0`。新增完整工程及 worktree 均为 0。
- 本地受控归档位于 `_ARCHIVE/NPC-ASSET-PIPELINE-01-A-private`，目录权限为 0700。根目录交接前约 13.34 GiB，归档后约 13.45 GiB，主机约 45.4 GiB 可用。公开增量体积与相对证据见 [机器可读索引](evidence/npc-asset-pipeline-01-a/index.json)。
- 下一步为研发总控基于本固定快照外审。PIPELINE-01-B 和 G33-B 等待单独授权。原生产分支无撤销操作，本次也无可试玩候选或生产回退命令。

[技术选型报告](evidence/npc-asset-pipeline-01-a/REPORT.md) · [工具及许可](evidence/npc-asset-pipeline-01-a/TOOL-AND-LICENSE.md) · [证据索引、四张原始画面与复现](evidence/npc-asset-pipeline-01-a/EVIDENCE.md)
