# UIUX-READABILITY-01 · OP-02 界面可读性

**DEV_GATE=PASS_SCOPED · QA_LEVEL=L2 · QA_STATUS=PARTIAL · ENGINEERING_GATE=READY_TO_ADVANCE · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · RUNTIME_GATE=ATTESTED**

负责人授权提前修复 OP-02「文字太小看不清」。G33-A 技术 PARTIAL 已批准收口。此前独立 L3 的鼠标、真实兑换、续聊及存档保护按原证据引用；实际采集冠螺或刺参的正例仍未覆盖。旧人工对白观感留待签收。[G33-A 交接](TE-G33_RESUME.md)

生产基线 `c6bb1c9908336355a0c2c63fb66bb70ae1a227e2`，本地 QA 基线 `480141fbffc4ee43c54d7008e9de8a4abe98f8eb`，公开 QA 基线 `00da82420620062584d962eaccbfe74780f7b946`。固定生产源码 `05ec513ba4017bc22575fd17a347e5cbdecfa703`。唯一生产变更为 `godot/scripts/life_loop_ui.gd`（+171/−79）。定稿 SHA256 `742aca87e3a8257b2cb2ef3e16d062b8ea4b3e1c3d3504575dad4e87f93d7da3`，旧三份剧情数据、G33 覆盖数据、引擎与存档交易脚本字节一致，132 个字段的只读核对通过。使用现有 NotoSansSC、深色面板和原生控件，采用统一语义字号和按窗口尺寸更新的布局。[开发快照对比](https://github.com/lancelee2026/tidehaven-coastal-study/compare/00da82420620062584d962eaccbfe74780f7b946...te-g31%2Fhome-life)

## 实测字号

| 用途 | 旧逻辑字号 | 1920×1080 | 1280×720 |
| --- | ---: | ---: | ---: |
| 人物姓名、序章与面板标题 | 19–23 | 30 | 24 |
| 对话与序章正文 | 17 | 25 | 20 |
| 对话选项、关键操作按钮、货仓下拉 | 14–15 | 23 | 18 |
| HUD 交互提示、存档反馈 | 15–16 | 23 | 18 |
| 背包、货仓、价格、手记与操作帮助 | 13–18 | 21 | 18 |
| 次要语境、说明与状态 | 13–14 | 19 | 16 |

两组数值都由实际 Control 获取。Mac 上的窗口、可见 viewport 和 viewport 纹理尺寸分别为 1920×1080 与 1280×720，UI 单位到纹理像素、Godot 屏幕坐标的比例实测均为 1:1。系统另报 HiDPI scale 2.0 与 266 DPI。上述字号是渲染坐标下的主题字号。普通 Button 的最小观测高度分别为 43 和 35 px。对话宽从 600 扩到 900 / 720，最长正文换行，选项留在阅读滚动区外。使用 viewport 与屏幕坐标变换核算映射。[实际字号、坐标和渲染参数](evidence/uiux/readability-01/measured-fonts.json) · [Godot 坐标变换说明](https://docs.godotengine.org/en/stable/tutorials/2d/2d_transforms.html)

## 本地开发验证

- 两个真实窗口都验证首次序章双段和两个按钮、87 字最长居民对白、周砚问候的 4 个同时可见选项。用于实机选项判定的输入只走鼠标按下／抬起，并确认林岚首选节点与标签变化。720p 回访用指针续同一节点。另测方向键焦点切换与回车、Esc 退出和世界左键重捕获。
- 背包和兑换列表真实滚动，兑换可到下部。使用目录 API 提供三件可支付资源，再经周砚原 E 入口及实际鼠标成交，余额 3→2，柠檬海盐茶 0→1。货仓以 32/32 的显示夹具检查下拉、长标签与存取按钮，航海与货物转移未复跑。手记使用空档和既有采集 API 填入的合法冠螺记录。菜单帮助、F1 隐藏与恢复、F5/F9 隔离槽和反馈通过。8 项真实槽的存在性与 SHA256 一致。
- 日间及雨夜取实机 HUD，原生 Ctrl 下潜后在 720p 读取水下交互提示。所有选取的截图使用实际玩家相机，公开前逐张检查，画面未出现试用猫模型或私档。原始文件与私有隔离槽保存在本机忽略区域。[晴天对话修改前](evidence/g33/a/01-lan-entry.jpg) · [晴天对话修改后](evidence/uiux/readability-01/1080-lan-after.jpg) · [商店下部](evidence/uiux/readability-01/1080-shop-after.jpg) · [720p 最长对白](evidence/uiux/readability-01/720-longest.jpg) · [720p 展开帮助](evidence/uiux/readability-01/720-menu.jpg) · [雨夜](evidence/uiux/readability-01/1080-rain-night.jpg) · [水下](evidence/uiux/readability-01/720-underwater.jpg)
- 1080p 的 M4／Metal Forward+ 全栈 Medium、FSR2 .77、VSync 和 60 帧上限。18.650 秒实走 9.32 m，60.00 FPS，P95 18.593 ms，P99 19.924 ms，最大 26.750 ms，0 帧超过 33.333 ms。GPU 计时不可用。历史 G33 31 秒窗与 OP-25、G31 fair FAIL、ENG-12、RENDER-JITTER-01 仍按原证据处理。

非 Godot 先验完成 PID/birth、电源、进程和 5 秒热采样核对。严格监督共 3 次 Godot 启动，各自唯一目录，均无热止损。第一轮 5 项未通过，保留原件。焦点判据取值时点与小窗帮助已有展开态在驱动中补正，兑换首次未成交。第二轮在同一源码上 73 项通过，追加短走距离 9.32 m。第三轮从启动即为 720p，序章与下潜提示 7 项通过。运行 HEAD、runner SHA、宿主样本和退出信号见索引。三棵原工作树沿用，记录时磁盘可用约 45 GiB。[监督运行索引](evidence/uiux/readability-01/index.json)

## 人工试玩与复跑

从本地生产树根执行。新槽展示序章。如需从已有剧情开始，执行注释中的复制命令并在游戏内按 F9。退出面板后按 F5 只写这次使用的隔离槽。

```sh
play_dir="$(mktemp -d /tmp/tidehaven-uiux-play.XXXXXX)"
# cp "/绝对路径/已有剧情档.json" "$play_dir/slot.json"
bash tools/godot/ocean_energy_s1/run_fullstack.sh --slot "$play_dir/slot.json" \
  --resolution 1920x1080 -- --g31-home-life --g32-resident-life --g33-town-story
```

将 `--resolution` 改为 `1280x720` 可直接对照小窗。开发复跑使用 `tools/godot/uiux/run_readability.sh 05ec513ba4017bc22575fd17a347e5cbdecfa703`，默认两种尺寸，追加 `--720` 可定向跑启动和水下提示。两个模式均沿用严格监督、唯一输出目录和隔离槽。

待负责人在实际观看距离下签收可读性及实鼠操作。更小窗口、Windows 与其他显示器尚未实测。全量 UIUX、G33-A R01、G33-B 和 G34 等待各自授权。

## 独立 L2 QA · 2026-12-13

开发公开快照 `4d51591c44ce97942867482b2bbf6bef8b01123e`，两次 QA 运行 HEAD `2113763ea5910c36ea78bbd7df21f89f82654630`。生产源码与定稿零差异，原始三次开发运行、gzip、驱动、PID/birth、隔离档与热监督数据核对通过。开发首次五项失败留证。独立复算第二次开发镇区短窗为 1,119 帧、18.649781 秒、9.317 m、60.000705 FPS、P95 18.593 ms、P99 19.924 ms、最大 26.750 ms，四个同窗热样本均 nominal。GPU 计时缺测。历史性能和画面留项按原判定。

独立 QA 启动 2/2。M4 Metal Forward+、Medium、FSR2 .77、VSync、60 FPS 上限，严格监督间隔 5 秒、硬限 210 秒。PID 27295（8 个热样本）与 27545（5 个）正常退出，采样均为 AC_FULL / nominal。两次 77/77、30/30 项驱动断言通过，8 个真实档及备份路径的存在性和已有文件哈希一致。运行原件、启动参数、私有槽及完整截图保存在 Git 忽略证据目录。

- 1080→720→1080 实际窗口、可见 viewport 与纹理映射均核实。720p 冷启动独立显示两段序章和两个按钮。87 字林岚对白通过原生指针进入实际节点，周砚 4 项同时完整可见；末项原生点击和方向键／回车分别有状态证据。保持同一已创建对话的 720→1080→720 正文 20→25→20、选项 18→23→18、宽 720→900→720。关闭后重建控件布局、Esc 与世界点击重捕获通过。
- 实际滚轮令双尺寸背包和兑换列表到达末项，末项文字及按钮均在可视区。用三件合法目录资源，经原 E 和原生鼠标交易，贝壳值 3→2、茶 0→1、成交计数 0→1。末项本身未点。帮助展开后全文与菜单底部按钮可见，手记冠螺夹具和末条说明可见，两者在实测尺寸下没有溢出可滚范围。货仓显示夹具下拉打开，720p 两项、18 px、32/32；跨船转移沿用原验收范围。
- 静音复选框双尺寸都实测为默认 16 px，仍未接入统一文本角色。鼠标切换和恢复通过；单独的音量听感未验。作为 OP-02 P2 留项。F5 得到带 G33 标记和背包的真实隔离文件，F9 走读取入口并回报恢复，未另外制造偏离状态以独立验证回滚。跨进程存档兼容沿用 G33/G32 已验范围。
- 独立抽看 720p 序章、最长对白和 1080p 兑换末项，字号与边界相符。公开两张已有许可场景的实拍。含住宅内景的序章原图留本地。水下提示继承开发 720p 原件。G33 关闭时新版 UI 仍为共享实现，关闭态运行、特殊 DPI、Windows、720p 以下及人工观看距离与实鼠留待验证。

有界技术结论 PARTIAL，建议 ENGINEERING_GATE=READY_TO_ADVANCE，本轮无新增 P0 或当前阻断 P1。OP-02 继续 OPEN 待负责人签收，产品与生产均 HOLD。G33-A 技术 PARTIAL 和 OP-25、G31 fair 动态 P95 26.174 ms FAIL、家内动态、ENG-12、RENDER-JITTER-01 保留。WORKSPACE_GATE=PASS，沿用既有三棵工作树，未新增工作树，磁盘约 45 GiB 可用。

[独立 QA 索引与公开证据](evidence/uiux/readability-01/independent/index.json) · [相对开发公开快照](https://github.com/lancelee2026/tidehaven-coastal-study/compare/4d51591c44ce97942867482b2bbf6bef8b01123e...te-g31%2Fhome-life)

独立监督复验命令，模式 `both` 对应 1920×1080 和 `independent_readability.gd`，模式 `720` 对应 1280×720 和 `independent_compact.gd`。复验时使用已验证的宿主热采样助手。

```sh
qa_dir="$(mktemp -d /tmp/tidehaven-uiux-independent.XXXXXX)"
export TIDEHAVEN_THERM_HELPER=/tmp/tidehaven-thermal-01/check_thermal
TIDEHAVEN_THERM_TIMEOUT=210 bash tools/godot/ocean_energy_s1/run_fullstack.sh \
  --thermal-run "$qa_dir" --runner "$PWD/tools/godot/uiux/independent_readability.gd" \
  --slot "$qa_dir/slot.json" --resolution 1920x1080 -- \
  --g31-home-life --g32-resident-life --g33-town-story --g32-check uiux_readability \
  --g32-source 05ec513ba4017bc22575fd17a347e5cbdecfa703 --ui-layout-only both
```
