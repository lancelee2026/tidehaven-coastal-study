# TE-G18 · READY_FOR_QA · 美术 PARTIAL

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
