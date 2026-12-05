# G07 历史继承矩阵

盘点使用 HS09-Tidehaven `95d766ba8e51bf6cc111c126832e98349aebce28`、冻结基线和《海下拾光》`72c124f`。原工程均只读。T01 地理接口、旧版整条航线证据与 Reef Canyon 独立归档属于不同层，保留各自版本来源。

| 原能力 | 实物、版本和证据 | 许可与迁移方向 | G07 状态 |
|---|---|---|---|
| 原水下世界、浅礁及峡谷走廊 | `HS09-Tidehaven/baselines/reef-source.tar.gz` 内 `open-water.ts`、`landscape.ts`、`reef-profiles.ts`，另有 `reef-preview.zip` 及真实 `qa/t01/comparison/dive-underwater-original.png` | 自有地形规则，Poly Haven CC0 扫描轮廓和材质。转换真实网格，保留米制相对位置 | MIGRATED |
| 生态与实捕物种 | `audited-models.ts`、`wildlife-assets.ts`、`ecology.ts`、`shallow-life.ts`、`sea-life.ts`、`reef-discoveries.ts` | 具体授权见归档 `ART_ASSETS.md` 与 `AUDITED_ASSET_SOURCES.json`。至少转入冠螺、刺参及代表性生态。动态专有行为独立验收 | PARTIAL |
| 游泳、浮潜、自由潜 | `dive-controls.ts`、`dive-entry.ts`、`snorkel.ts`，T01 `world-driver.js` 与运行记录 | 以同一 Godot CharacterBody 接入陆地/水面/水下状态。原水肺录音及装备表现与自由潜状态分别登记 | PARTIAL |
| 捕捞、日志与历史积分 | `catch-log.ts`、`verify-catch-log.mjs`、T01 `qa/t01/inventory.json` | 冠螺、刺参与其他已找到种类逐一登记。复用 G06 交易，历史 Web 积分不导入 | PARTIAL |
| 灯塔、栈桥、小船、船舱 | `95d766b:t01/coast-art.js`、`world-driver.js`、`qa/t01/02-lighthouse.jpg` 至船舱返回图、T01 完整路线录像 | 旧 Web 实例和交互存在。尚无可直接导入、独立许可及碰撞齐备的 Godot 套件，另做转换属 G08 | DEFERRED |
| 遮挡、海面、焦散、水下音频 | `engine.ts`、`surface-view.ts`、`reef-weather.ts`、`dive-sound.ts`、`SCUBA_AUDIO.json` | Godot 原生雾与连续音频，原水纹/录音只复用有授权的部分 | PARTIAL |

代表水下实跑：[原 Chrome 与 Godot 对比](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te-g07/01-reef-history-to-godot.jpg)、[迁移验证和证据](TE-G07-AUDIT.md)。资产归属、逐项文件哈希、保留缺陷及后续归属列于 [机器矩阵](TE-G07-HISTORICAL-INHERITANCE.json)。原水下光学观感、部分生态、沉船、老捕捞日志与水肺装备仍保留在原工作树。

原始归档 SHA-256：源码 `054fa58f539950438b3f665f26d3190b356f75f788a64641538b0c1678a54648`，试玩 `e872510c35848f92294bc5483f37dcc3fd2e52505ecef1c08764fc5c60cb7270`。两者分别核对 266、35 条，拒绝绝对路径、越界路径、符号链接和特殊项后解包至隔离临时目录。

[G19 隔离世界核心](../../handoff/TE-G19_RESUME.md) READY_FOR_QA。bluetime 72c124f 的海床、确定性生态与分块回收已在独立 Godot 入口恢复；tidehaven 95d766b 的有限海岸与建筑锚点 PARTIAL。正式试玩沿用 G18 回退版 520a162，整合待评审。
