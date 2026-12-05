# TE-G20.1 · 独立 QA PARTIAL（性能与契约门禁全通过，偶发抖动 OPEN/NOT_REPRODUCED）

两段正式 30 s M4 1080p FSR2 0.77 + G12-A 门禁全部 PASS：跨区动态加载（新载 85 块）实测 59.94 FPS / P95 18.91 ms（原 G20 34.94 / 38.27）；雨夜带猫亮自购灯小屋 49.80 FPS / P95 21.31 ms / Max 25.82 ms（原 35.41 / 44.43 / 315.77；同会话 G18 对照 49.84 / 21.30）。两趟往返卸载重建、缺块回撤、沉船/稳定 ID/原子交易/新进程读档与 G18 非污染全通；水下细缝消除、北侧鹈鹕岬大幅收敛（留极轻微脊线明暗差）。

**已知开放项**：偶发高频视角交替抖动 `RENDER-JITTER-01` 经 70+ 场景自动化诊断及负责人 F8 人工大范围试玩均未复现，按外审决议记 **`OPEN / INTERMITTENT`**（根因 `UNKNOWN`、复现 `NOT_REPRODUCED`，不标 `FIXED`/`PASS`）；F8 抓帧脚本已持久化至 `tools/godot/g20/diag_live_capture.gd`。既有退出 7 Texture RID / 23 ObjectDB 告警及 Windows/原生分辨率/人工音画签收保持开放。维持 G18 默认不切换，不启动 G21。

[独立 QA 接力](TE-G20_1_RESUME.md) · [原始数据](evidence/te-g20-1) · [实机](screenshots/te-g20-1) · [F8 诊断脚本](../tools/godot/g20/diag_live_capture.gd)
