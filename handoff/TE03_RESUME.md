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

## TE-G07 水下继承检查点

- 独立工作树 `HS09-TE-G07`，分支 `te-g07/underwater-world-recovery`。G06 源码 `2585535` 对应公开 `746ee9d` 的生产 main.gd；G06 原 PCK 指纹已核。G06 的旧快照索引仍记 G02，不能用它映射 G06。W1、旧工作树和档案保留。
- [预登记](../docs/engine/TE-G07-PREREGISTRATION.md) · [实物审计](../docs/engine/TE-G07-HISTORICAL-INHERITANCE.md) · [机器矩阵](../docs/engine/TE-G07-HISTORICAL-INHERITANCE.json) · [产品路线](../docs/PRODUCT_ROADMAP.md)
- 恢复所需原始归档位于相邻 `HS09-Tidehaven/baselines/`。先核对 SHA 与路径，安全解包至独立目录。按 `tools/godot/recover_g07_reef.mjs` 的 Usage 传入归档目录、历史原工程 app、试玩资源目录、新 Godot 工程。音频用 `python3 tools/godot/recover_g07_audio.py <source-root> godot`。仅将 G06 符合本机许可的猫 GLB 复制到 G07 对应忽略路径。
- Godot 4.7.2 Forward+ 动作和经营沿用 G06。Ctrl 下潜，空格上浮，E 捕捞，并使用原东西取物、店面和布置入口。G07 用户数据目录隔离。保存水中位置时，下次在合法水柱安全上浮，异常回岸。QA 档另用 `g07_validation_save.json`。
- 实机从屋内出发跑通捕捞两种、等价兑换、回家摆放及开关灯，正在用脱离仓库的本地 QA 与发布 .app 重跑最终证据。暂定 PARTIAL。摄像机验证与比对以 G07 审计结果为准。实质源码提交和公开映射随下一检查点补录。

### TE-G07 最终构建检查点

- `te-g07-reef-recovery-03` 对应 G07 运行源码 `2b53a28`。`dist/g07-v3/` 中的 release 与 debug 独立包来自该源码。已在 release 包目录之外使用系统前台单实例启动验证。运行测试时用 `open -n -W -a <绝对 app 路径> --stdout <日志> --stderr <错误日志> --args --resolution 1280x720 -- <参数>`，避免再通过 `open -a` 给已经从 CLI 启动的进程另开无参数实例。
- 查明旧检查点的单槽 PackedScene 缓存在读小屋、读室外两次调用之间互相驱逐。本构建缓存最多 2 个地上场景资源，场景、碰撞和导航节点仍释放。还修复从岸上切换天气后下潜时水下雾可能继续沿用旧天气的情况。暂停菜单暂停公共环境音，退出菜单从原采样位置继续。
- 回归使用 G06 与 G07 各自存档路径。迁入测试读取复制到临时目录的历史 2.1.0 验证存档。G06 冻结工作树、生产存档及 W1 源资产保留。核对 `TE-G07-AUDIT.md`、`g07-evidence/` 和 `handoff/review.json` 获取最终性能、机器审计和视频指纹。
- 最终运行版无录制键鼠闭环 18/18，67.22 秒，P95 20.58 ms，最大帧间隔 214.20 ms，回屋挂载 195.49 ms。1080p 晴、720p 雨夜各约 61 秒，P95 分别 19.36 与 20.20 ms。首次重启在暂停菜单打开后未送达模拟点击，原失败留在证据目录。F9 专用验证更新至 `a97fd3b`，它只改变 QA 入口和恢复断言。
- 本机验证目录 `/tmp/tidehaven-g07-acceptance-v3`。连续原捕获位于子目录 `route/`，有未剪辑帧和立体声 PCM。后续从相同目录汇总孤立发布包验证、十分钟水域和存档回归。旧小屋 1080p 首轮存在白天零帧，需以受控重跑复核，首次数据保留。

### 水面遮雨检查点

- 实机的 v3 雨夜画面显示雨线延伸到海面下。排查到 G06 旧的 GPU 雨量随镜头移动，雨线没有水位裁切。`bd61270` 将当前水域同一海平面传给已有雨系统，逐片元遮去水位下雨线。晴雨材质、原屋顶遮雨和海洋仍各用已有路径。水下亮度与能见度不做补偿。
- 最终运行构建改为 `te-g07-reef-recovery-04`，独立 release 和 QA 放在 `dist/g07-v4/`，本机测量路径 `/tmp/tidehaven-g07-acceptance-v4`。v3 为内部对照，公开最终原始数据和五张实机图使用 v4。v3 的只读历史证据与首轮异常仍可从前一个检查点恢复。

### 浅海侧向边界检查点

- 岸侧本应只允许水流退出 X 轴，以便登陆。旧条件会把该区的 Z 轴回流也跳过。`ecfc421` 新构建 `te-g07-reef-recovery-05` 保留登陆坡和侧向回流，用连续向外划水再自然返岸验证。
- 采用 `dist/g07-v5/` 单一最终构建，实机原始目录 `/tmp/tidehaven-g07-acceptance-v5`。`bd61270` 的 v4 独立进程已验证 F9 恢复台灯、猫和门炉。该中间版本保留本地对照。

### TE-G07 交付检查点

- 最新运行版本 `te-g07-reef-recovery-05` 对应 `ecfc421`。本地交付在 `dist/g07-v5/`，五图、包与连续视频的 SHA-256 见 [交接索引](review.json)。原生进程退出和重启、G06 三进程截断备份恢复、G04/G05、海岸捕捞和两个水域 60 秒均已在最终版复跑。
- 停止条件：G07 PARTIAL。长测 602.00 秒，19/19 项安全断言通过。未通过：无。小屋雨夜两档触发历史性能门槛。同会话冻结 G06 同样变慢，保持性能项开放。G08 与商业发行未开启。
- 复现与证据入口：[G07 审计](../docs/engine/TE-G07-AUDIT.md)、[运行数据](../docs/engine/g07-evidence/README.md)、[继承矩阵](../docs/engine/TE-G07-HISTORICAL-INHERITANCE.md)。
