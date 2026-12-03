# TE03 / Godot 生产接力记录（TE-G06 已收口，等待负责人审阅与拍板）

- **当前最新分支**：`te-g06/product-quality`（工作树 `/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G06`）
- **上一基线**：TE-G05（本地 `54d66cd` / 公开 `4a59024`，冻结工作树 `/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G05`）
- **当前状态**：`TE-G06 READY_FOR_OWNER_REVIEW`（整体 `G1 / G2 / G3` 维持 `PARTIAL`；W1 裁决 `WEB_ROOM_CANDIDATE`；未启动 `G07`、完整小镇、NPC 对话/任务、联机、真实支付或对外 Cloudflare 部署）
- **本地试玩入口**：
  - 独立 macOS 原生应用：`open /Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G06/dist/Tidehaven-TE-G06-macOS.app`（`289 MB`，已脱离源码仓库完成全部 P0 验证、3 进程存档恢复、真实键鼠实操录屏、无干扰压测与 G04/G05 回归）
  - 独立 Windows 包：`dist/Tidehaven-TE-G06-Windows.exe`（`231 MB`，Windows 实机运行态 `NOT_RUN`）
  - W1 Web 本地只读复核包：`dist/web-te-g06-w1-prod/`（总 gzip `74.88 MiB`，仅限本地验证，严禁直接公网部署含 BlenderKit 资产的未加密包）
  - 开发者直启：`/Applications/Godot.app/Contents/MacOS/Godot --path /Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G06/godot --resolution 1280x720`（正式默认零开发面板与 QA 桥，仅附加 `-- --dev-tools` 才启用调试工具）
  - 正式操作：`Esc` 打开正式产品菜单（画质/音量/轻引导开关/存档读档）、`WASD` 行走、`Shift` 慢跑、`E` 智能交互（岸边精雕拾贝 / 路牌切往杂货铺 / 柜台等价兑换 / 开关门窗 / 无遮挡轻抚猫咪）、`I` 背包选物摆放、`Q` 旋转、`Z` 回收自购摆放物、`R` 切天气、`H` 壁炉、`C` 落座、`F` 手电、`F5/F9` 原子存档/读档
- **本轮核心成果**：
  1. **W1 真机 Chrome WebGL2 原生 `LightmapGI` 烘焙收口（`WEB_ROOM_CANDIDATE`）**：官方 UV2 (`425` 网格) + 桌面 Editor Metal GPU 真烘焙昼/夜贴图，总 gzip `74.88 MiB <= 80 MiB`，Chrome 158 冷启 `4.89 s`（20 Mbps `33.31 s`）、60 s 真实键鼠 `60.01 fps` (`p95=18.3 ms`)，动态移灯与 `IndexedDB` 均通过，生产 QA 隔离通过；
  2. **P0 数据安全、隐形门洞修复与真实键鼠全流程 PASS**：精确子集求等价兑换 + 7/7 原子回滚、10/10 存档失败注入 + 3 独立 OS 进程断电截断恢复 PASS、跨场景 `world_states` 持久（猫位 `delta=0.0 m`）、3D 物理射线隔墙/背后拾取拦截；**真实键鼠实操捕获并修复了 `coastal_entry_bay` 误附 AABB 封死杂货铺门洞的历史缺陷**，`allCoreRealInputPass = true`（`58.12 fps`）；
  3. **正式美术、中文字体、真实猫声与产品 UI 收口**：嵌入 SIL OFL 1.1 `NotoSansSC` 彻底消除“杂”字缺字；升级云层天空/多尺度地貌/CC0 精雕贝壳与杂货铺货架陈列/三层雨窗/壁炉火星/客厅高光校准；下线扭曲猫 `sleep/rest` 改用自然贴地静坐（真实蜷缩真睡诚实留 `OPEN`）并换装 Wikimedia PD/CC0 真实猫录音；脱离仓库 `.app` 无干扰 1080p Med (`57.94 / 53.46 fps`)、720p High (`57.92 / 59.70 fps`) 与 G04/G05 100% 回归通过。
- **下一步等待负责人决策**：
  1. 试玩 `Tidehaven-TE-G06-macOS.app`，审阅 5 张对比图、无拼图原图、真实键鼠实操 MP4 与真实猫声 MP3，确认室内外美术品质与产品菜单体验；
  2. 结合 `W1` `WEB_ROOM_CANDIDATE` 实测数据，拍板商业发行主副渠道策略（原生桌面 Cloudflare R2 + 发卡自营，及是否另立项做独立 CC0 资产瘦身 Web 商业/试玩版）；
  3. 决定是否授权购买写实猫咪蜷缩真睡动画或安排 Windows 实机测试与 `G07` 下一阶段范围。
