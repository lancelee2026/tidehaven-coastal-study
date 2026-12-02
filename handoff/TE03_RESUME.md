# TE03 / Godot 生产接力记录（TE-G05 已收口，等待负责人审阅与拍板）

- **当前最新分支**：`te-g05/life-loop-web`（工作树 `/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G05`）
- **上一基线**：TE-G04（本地 `6e95fed` / 公开 `d121f6f`，冻结工作树 `/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G04`）
- **当前状态**：`TE-G05 READY_FOR_OWNER_REVIEW`（整体 `G1 / G2 / G3` 维持 `PARTIAL`；W0 裁决 `WEB_LIMITED`；未启动 `G06`、完整小镇、NPC 对话/任务、联机、真实支付或对外 Cloudflare 部署）
- **本地试玩入口**：
  - 独立 macOS 原生应用：`open /Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G05/dist/Tidehaven-TE-G05-macOS.app`（`281 MB`，已脱离源码仓库独立完成全部验证、压测与视频录制）
  - 独立 Windows 包：`dist/Tidehaven-TE-G05-Windows.exe`（`223 MB`，Windows 实机运行态 `NOT_RUN`）
  - 开发者直启：`/Applications/Godot.app/Contents/MacOS/Godot --path /Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G05/godot --resolution 1280x720`（附加 `-- --dev-tools` 才开放调试刷物）
  - 试玩操作提示：`WASD` 行走、`Shift` 慢跑、`E` 智能交互（海滩拾贝 / 路牌切往杂货铺 / 柜台打开兑换 / 开关门窗 / 无遮挡轻抚猫咪）、`I` 打开背包并选物摆放、`Z` 回收自购摆放物、`Q` 旋转、`R` 切天气、`H` 开关壁炉、`C` 落座、`F` 手持手电、`F5/F9` 原子存档/读档、`Esc` 关闭界面或释放鼠标、`M` 静音、`F1` 隐藏 HUD、`F12` 截图
- **已验证成果**：
  1. **W0 Web 早期可行性（`WEB_LIMITED`）**：真实 Godot 4.7.2 单线程 WebGL2 导出 + Chrome 158 实测（5 Shader + 猫 + IndexedDB 刷新恢复 PASS），同时如实量化 `.pck = 118.86 MiB`、20 Mbps 冷启 `59.97 s`、`720p Med 38.78 fps (p95=57.6 ms)`、无 LightmapGI 白昼室内塌陷与 BlenderKit 未加密 PCK 许可风险，输出 Cloudflare Pages + R2 + 发卡平台自营发行设计方案；
  2. **G05-A 微型海边生活闭环（`3/3` PASS）**：12 处潮间带拾取（3 类）→ 显式路牌切场至杂货铺 → 原子兑换 → 返回小屋摆放自购灯具/盆栽/粗陶杯 → 夜间点亮/回收复放 → `schemaVersion: 2` 原子存档（含 G04 v1 迁移与损坏自愈）；
  3. **G05-B 猫咪 P0 修复与有限 `ENG-13` 优化**：消除 `sleep` 躯干滚转扭曲与悬浮（四爪接地，剩余轻度弓起与逆光暗度留待负责人签收）、隔墙抚摸拦截、平滑转向、语义座椅标签解耦、地板摆放物碰撞兼容，以及 `1080p Medium` 雨夜全灯壁炉 `48.80 → 57.14 fps`（Draw Calls `-24.2%`）；G04 全量回归 100% 通过。
- **下一步等待负责人决策**：
  1. 审阅 `Tidehaven-TE-G05-macOS.app`、5 张精选图集与 28 秒实机视频，对微型海边生活闭环及猫咪姿态修复进展做验收与审美意见；
  2. 拍板自主发行路线（确认以原生桌面 + Cloudflare Pages/R2/发卡为主线，或是否另批独立 Web 瘦身试玩档）；
  3. 明确下一阶段授权目标（如 `G06` 资产与 CJK 字体/猫最终动画精修、Windows 实机压测或小镇切片扩展）。
