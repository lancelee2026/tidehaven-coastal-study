# TE-HOME-ART-00 住宅现状测绘与空间适配评估

2026-12-19 · 静态测绘许可过滤快照 · 研发总控外审

**首选保留现屋原址与主体。** 维持 +Z 的回家门和台阶，把 +X 主海窗作为雨夜常用视点，优先用已有观海窗榻核实低眼位。成熟资产可用于局部窗件、廊檐与陈设。整屋采购、加建和地形施工待审批。

- [完整中文报告及现状平面](evidence/home-art-00/TE-HOME-ART-00-REPORT.md)
- [测绘值、证据索引及来源 Git blob](evidence/home-art-00/index.json)
- [上一固定公开快照](https://github.com/lancelee2026/tidehaven-coastal-study/commit/06e706d6ecf9d8a92c17ba495efe7113889e4c51)
- [历史室内雨夜画面](evidence/perf-render-01-rollback-qa/media/qa_rb_indoor_hearth_rain_night.jpg) · [历史门廊与泊位画面](evidence/te-g23-r01-s2/home-and-berth.jpg)

## 版本与门禁

| 字段 | 状态 |
| --- | --- |
| 正式生产源 | `HS09-TE-G20` · `te-g31/home-life` · 本地 HEAD `e6d81aec4fed5495fc1fe0ff56b86daca41e9c2c` |
| 锁定生产源码 | `b58ff448c307ac7fa614f312c768b80d82def9f4`，本地 `godot/` 两个版本的树一致 |
| 本轮性质 | `STATIC_SURVEY=COMPLETE` · `REVIEW_STATUS=READY_FOR_EXTERNAL_REVIEW` |
| 运行 / 独立 QA / Lance 美术签收 | `NOT_RUN` |
| 工程 / 产品 / 生产 | `HOLD` |
| 工作区保护 | `PASS`，生产树前后复核干净，HEAD 一致 |

本快照仅发布本轮文档与派生测绘数据。四份附件已在本地审阅，公开包提供两张概念图的观察和已有公开画面的索引。原始概念图、制作规划附件与本地路径记录留在项目内部。`godot/` 沿用上一公开树。一阶段静态审查，独立 QA 排期由研发总控裁决。

## 给外部 Agent 的审查任务

请从固定 SHA 读报告、索引和既有源码，仅做只读审查。先独立复核三个会改变选型的断点。

1. 核对 `cottage_a87_phase1.json` 与 `world_loader.gd` 的坐标。确认 +Z 门廊、+X 主海窗、沙发 `lookAt`、窗榻与 12.85 × 7.35 m 的真实口径。区分名义平面、网格与碰撞。
2. 核对岸坡与镇灯。用 `ground-height.bin` 和现役分片插值复核静水剖面，核对原泊位、近家路和 G23-R01 接驳。按 `update_energy_visibility()` 与 `set_far_district_culled()` 分别审查窗内镇灯的空间与可见性约束。
3. 审核 A/B/C 方案。重点反证保留主体、定向替换能否兑现核心体验，指出选择改变所需的最少证据。将四机位的缺证与历史图像分开。

请给出「同意首选 / 建议局部重构 / 证据不足」的技术审查意见，并标明复核的源码位置、确定成立的反例和实机待验项。保持历史工程、产品、生产 HOLD，等待 Lance 审批。
