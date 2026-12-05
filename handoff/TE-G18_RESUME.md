# TE-G18 · 独立 QA PARTIAL，地形已回退

分支 te-g18/coast-journal，生产 00f8e1ab6d775feafe2f8d487a2fbcc5668531bd，构建 te-g18-coast-journal-01。[公开源码](https://github.com/lancelee2026/tidehaven-coastal-study/commit/550302de6f057f9fdc28115560c9e6ad04c92d52)。本地 G17 QA 5afca87 的 Godot 树与 913423c 相同，[公开 QA 与失败机位](https://github.com/lancelee2026/tidehaven-coastal-study/tree/37b01957c613760ea1bb4a54ac2e8834f7e3fa0a/handoff/screenshots/te-g17)。回退 git switch te-g17/reef-discovery，再导入变更 GLB。无需改档，测试使用独立槽。公开快照不含受限本地资产。

## 启动
在 HS09-TE-G11-B 根目录执行。J 或背包按钮打开潜海手记，J/Esc 合上。
```zsh
G=/Applications/Godot.app/Contents/MacOS/Godot
"$G" --path godot --resolution 1920x1080 -- --world town --weather day --quality medium --g12-space --upsampling fsr2-77
```
沿用 G17 的 qa_g17_discovery / qa_g17_cottage 和槽参数。当前机器短测可用 zsh /tmp/g18dev/run.sh journal verify_g18_journal day，或 apron qa_g17_discovery day --g17-restart --g17-apron。目录下 slot.json 分别复制自 /tmp/g17qa/day 和 /tmp/g17qa/apron。正式路线用新槽，勿覆盖原件。

## 唯一地形候选
G17 自然接续 FAIL。Z102 原 X6/18/35 高程约 +2.5/−8.4/−21.0 m，混合轴固定。X56/Z102.555 时相邻西侧端块距玩家约 47 m，超过 46 m 首载半径，裁掉原地面后岸线会缺段。改用 HS tools/blender/coast.py 岸形与 garden.py 原边界，参考 T01 geo.js 的潮滩、坡脚分区，复用 Web open-water.ts 原深床。西接 X−34，北接 Z38 原折点，岸线内退，起伏坡脚在 X43 前归入深床。s0 西侧保护带延至原 Z265，扩的是岸侧网格覆盖，可游边界、远海网格和资源 ID 不变。8 个 s0/s1 床面常驻引用，挂载时仅保留同源 -col 碰撞及细节，避免双绘。砂地随高程过渡草坡，未动光学、雾、视距、GI。原料与许可见 godot/assets/reef/LICENSES.md，无新增外部资产。
```zsh
node tools/godot/recover_g07_reef.mjs /tmp/hs09-g07-history/source ../../XHS游戏工厂/海下拾光/apps/blue-hour /tmp/hs09-g07-history/preview godot --discovery
"$G" --headless --editor --path godot --import
```
未做第二候选。失败块禁止深入，允许上浮、沿缓冲区退开或从块内水面向浅礁方向退回。无自动重试，故障注入 NOT_RUN。

## 日志与继承
catch-log.ts / verify-catch-log.mjs 的按种累计、成功才记录移植为只读投影。遍历完整调查表，按已采 ID 读取 renewable.generation，旧档无代次仅计 1，未记录不补。兑换不消除历史。只记水下采获，不计岸拾，不读背包，不写第二份状态，不升级 schema。发现沿用 G17 arrive 事实；reef-discoveries.ts 的鳗床等仍延期。T01 inventory.json 的积分、船货不导入。snorkel.capture 未见专用音，保留 G16 替代。dive-controls/dive-entry 与 dive-sound → scuba-recording 在冻结档，SCUBA_AUDIO.json 载 timsc Freesound 274491 CC0，装备及录音未迁移。

## 最小实机与接力
- 88b9b03 岸架检查点仍带 G17 构建标签。M4 Metal 原生窗口，G12-A + FSR2 0.77。G16 档 F9 后固定深度与朝向，Ctrl 触底、空格上浮。原向无黄绿墙，西向有连续沟坡，水面褐色断头消失。脚底 −21.9464，射线 −21.9529，1 接触。远岸光秃，远端折线与侧向遮挡仍需实游。船体未移动，按实际 GLB 与床面三角插值，沿 X 每米共 13 段最低点差 −0.70 至 −0.345 m，未见整体悬空，不代表所有边缘贴地。
- 最终源码新进程通过 Godot 输入事件 F9/J/Esc，G17 旧船发现和二代冠螺 2 件显示、合上 PASS。8 个岸面挂载。日志画面上沿可见折线，需判断是否水面或远端块边。退出 7 Texture RID / 13 ObjectDB FAIL。
- Sol 独立 QA NOT_RUN。实走出屋、入水、跨块、非预设方向、旧船、采获/拒重、日志、兑换、再生及 F5/新进程 F9，检查旧岸、码头、共边法线、失败回撤和 2–3 次释放。晴天跨区与雨夜猫+自购灯各 30 s，均 ≥45 FPS，P95 分别 ≤33.3 / 23.012 ms，保留实绘帧与实际尺寸。原生档、Windows、听感及负责人验收 NOT_RUN。若结构性失败暂停扩张，保留日志，交回开发。未启动 G19。

## 独立 QA

生产源码仍是 00f8e1a。M4 Metal Forward+，平衡档，G12-A，FSR2 0.77，实测输出 1920×1080、内部 1478×831。使用真实 Godot 原生窗口和注入的 InputEventKey / InputEventMouseMotion，经正常玩家控制，无主路线位置或时钟写入。小屋雨夜采样沿用 G17 同机位夹具和自购灯档。

- **玩法与手记 PASS**。出屋、入水、跨 Z38、发现旧船、捕捞、离区重入、返岸与自然再生已跑通。首次与二代各连续两次 E，累计分别 1、2。返岸前重入仍耗尽，拾取无增量。定向调用正式兑换事务，注入发奖失败回滚，随后实际付 2 贝壳值换陶杯。库存冠螺 2→1，手记仍 2。J 打开、Esc 合上，之后能够继续正常上浮及返岸。沉船碰撞射线命中 Wreck。
- **有限生命周期 PASS**。35 次挂载、35 次卸载。三次回到无流式区状态时，采集节点 18、节点总数 2011、资源 1926，各轮一致。静态内存从第一次释放至第三次增 1.04 MiB，短测未见节点和资源逐趟累积。8 个常驻岸面按设计保留。退出资源告警单独记 FAIL。
- **原机位与斜向对照**。G16 黄绿斜壁、G17 西向陡坡硬截和水面褐色断头使用同一旧档水柱复拍。斜视图来自主路线途中由鼠标转向，非固定夹具。共边抽查 2091 对重合点，最大配对法线角约 0.0000012°，原 X−34 接边 80/80 点吻合，Z38 与 G07 原床 34 点最大高差约 0.00000012 m。
- **性能 PASS**。晴天跨区 30.000 s，1797 帧，59.90 FPS，P95 19.222 ms，最大 69.431 ms（24.72 s），全段在水下且沉船块已挂载。雨夜小屋 30.003 s，1470 帧，48.99 FPS，P95 22.087 ms，最大 23.870 ms。自购灯亮且投影，猫移动 4.077 m，两段菜单打开帧为 0。保留原始帧序列；门槛分别是 ≥45 FPS 且 P95 ≤33.3 / 23.012 ms。
- **地形自然接续 FAIL**。西向沟坡与水面岸线比 G17 连贯，黄绿色大斜壁消失。晴天原 +Z 视角右侧仍可见深水坡体的折角和露边，详见 apron.jpg。可疑范围是常驻西岸与有限床面末端的覆盖交界，具体边界归属待开发核准。未以数值接边或其他方向的改善签收整段。水面岸线植被层次仍薄。Ctrl 触底脚底 −21.9464 m，碰撞射线 −21.9529 m，1 接触。故障注入卸载 s2_2 后，水面继续南进 0 m，朝浅礁方向北退 7.425 m。
- **旧档与跨进程 PASS**。G16 旧档显示冠螺 1 件、无沉船记录。主路线 F5 保存，进程 15065 退出后用进程 15986 按 F9，恢复旧船、累计冠螺 2、库存冠螺 1 和陶杯 1，采点仍耗尽且无交互碰撞。原生档、Windows、人工听感和正式美术签收 NOT_RUN。
- **止损与当前试玩**。公开的 G18 开发检查点与上述 5 张实机图、原始数据均对应候选 00f8e1a。当前实际源码 9a4a1ef70cabedfc30ef4e10aa03d52d4a7a85e7，构建 te-g18-journal-g17-coast-02。G17 地形 GLB、配置、材质、生成脚本精确回退，保留手记和失败块回撤逻辑。G17 西向旧硬边随回退恢复。保持暂停扩张，等外审裁决。上方启动命令适用于当前试玩。候选复现需切至 00f8e1a 并重导入。两段正式性能和往返数据是候选测量，回退构建性能 NOT_RUN。退出 7 Texture RID / 13 ObjectDB FAIL 保留。
- [G16 原黄绿斜壁](https://github.com/lancelee2026/tidehaven-coastal-study/blob/492a155c377d5f804f151ca528b54bb9db555576/handoff/screenshots/te-g16/offshore.jpg)
- [G17 西向陡壁](https://github.com/lancelee2026/tidehaven-coastal-study/blob/37b01957c613760ea1bb4a54ac2e8834f7e3fa0a/handoff/screenshots/te-g17/west-slope.jpg)
- 回退版重新导入后在独立原生进程通过 F9、J、Esc 冒烟。旧船和冠螺 2 件可查看，采集分块挂载，日志关闭后恢复控制。早先开发夹具仍引用候选专有岸面字段，已去除该断言并定向重跑通过。
