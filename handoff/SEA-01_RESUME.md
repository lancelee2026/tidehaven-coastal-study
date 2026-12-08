# SEA-01 · 海洋体验阶段集成验收交接（G25–G28 里程碑 L3 独立 QA）

> **PF2.0 / L3 里程碑裁决总览**
> - `QA_LEVEL`: **L3**（G25–G28 四个连续 L1 内容切片的首次海洋里程碑组合集成验收）
> - `QA_STATUS`: **PARTIAL_PASS**（A 真实海洋大闭环 + 杂货铺兑换 **PASS**；B 生态/水肺/沉船共存 **PARTIAL**——章鱼 14 s 自然窗观察到全部 5 态至 `returning` 未完成落回 `resting`、不阻断；C 三段 30 s 独占正式性能 **3/3 PASS** + 有限离返资源稳定；D 跨进程 `F5/F9` 与 `G28→G24`/`G18` 隔离 **PASS**）
> - `ENGINEERING_GATE`: **READY_TO_ADVANCE（建议）**（零生产源码修改、无 P0/阻断 P1，建议技术收口并由外审与负责人决定进入 `SEA-ART`）
> - `PRODUCT_GATE`: **HOLD**（负责人实机主观音画、自由潜/水肺听感、沉船氛围与海上归家体验 `NOT_RUN`）
> - `PRODUCTION_GATE`: **HOLD**（待 ChatGPT 最终外审与负责人裁决；禁止自动启动 `SEA-ART`、G29、切默认世界或发行）

---

## 1. 接管基线、分支与测试条件

- **工作树**：`/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20`
- **分支**：`qa/sea-01`（从 G28 最终本地 HEAD `1a89202499cd548977a703e7f5546cd7b7402366` 创建；纯文档归档检查点 `c6200c0fcb63d931d2d21e0abeecc40c74040d8e`）
- **实际受测生产源码 SHA**：`a2363b72a8983e95b9ca6d763bfda80725325e67`（本次独立 QA **零生产源码修改**，`godot/` 差异 `0` 行）
- **承接 G28 开发公开快照**：`5b1ba5bbf4c0e9c979479505f848a0a7f50d9999`（https://github.com/lancelee2026/tidehaven-coastal-study/commit/5b1ba5bbf4c0e9c979479505f848a0a7f50d9999）
- **硬件与引擎实测条件**：Apple M4 (`Apple9`), macOS `27.2.1` (`26B131`), AC Power (`100% charged`), `lowpowermode = 0`, Godot `4.7.2.stable.official.ed1daf0bf`, Forward+ Metal, `G12-A`, `medium`, `FSR2 0.77`（内部 `1478×831` → 输出 `1920×1080`），完整候选链 `--g12-space --g20-coast --g22-boating --g23-town --g23-r01 --g24-coast-life --g25-sea-life --g26-reef-habitat --g27-dive-experience --g28-wreck-interior`，每次独立 `mktemp` 槽。

---

## 2. 四类必检门禁逐项裁决与实测证据

### 2.1 SEA-01-A · 真实组合玩法闭环 — **PASS**
- **单进程连续海洋闭环**（[`qa_ocean_loop.gd`](../tools/godot/sea01/qa_ocean_loop.gd)，[`sea01-ocean-loop.json`](evidence/sea-01/sea01-ocean-loop.json)）：**无起点夹具、零瞬移、零缩胶囊**，自小屋室内原出生点 `(-5.03, 2.68, -0.92)` 起步：
  1. 原生 `E` 开门离屋 → 步行入海下潜 → 浅礁原生 `E` 实采 `reef_canyon_conch_01`（`0 → 1`，[`01-sea01-shallow-reef-coexistence.jpg`](screenshots/sea-01/01-sea01-shallow-reef-coexistence.jpg)）。
  2. 上浮返岸沿无障碍岸径走上私用栈桥 → 原生 `E` 登艇 `east_wharf_dinghy`（`hullInstanceId = 337071051255`，泊位 `[17.26, -23.80]`）。
  3. 原生 `WASD` 驾船动态跨区航行 **`95.9 m`**（流式分块 `+68` 载入 / `+52` 释放）抵沉木湾 `[73.81, 53.67]`，停艇实拍 [`02-sea01-boat-wreck-bay.jpg`](screenshots/sea-01/02-sea01-boat-wreck-bay.jpg)，按 `E` 入水。
  4. 下潜触发原有发现 `coast_wreck_point_reyes` → 经东尾破口游入残舱 → 抵达航海箱触发非持久线索 → 原生 `J` 打开潜海手记确认同时显示 `沉木湾的旧船` 与非持久残舱观察条 → 舱内按 `N` 开启水肺完成有效呼吸气泡脉冲（`breathsDelta = 1`、[`03-sea01-wreck-interior-scuba.jpg`](screenshots/sea-01/03-sea01-wreck-interior-scuba.jpg)）后按 `N` 切回自由潜 → 经右舷宽破口可逆游出 → 原生 `E` 实采既有 `reef_coast_s2_0_wreck_scallop`（`0 → 1`）。
  5. 空格上浮（水面气泡清零 `0`）→ 游回**同一艘艇** `east_wharf_dinghy`（`sameHullInstance = true`、`hullInstanceId = 337071051255`，艇位漂移 `0.08 m`）→ 原生 `E` 重新登艇（[`04-sea01-return-same-boat.jpg`](screenshots/sea-01/04-sea01-return-same-boat.jpg)）→ 原生驾船返抵原泊位 `[17.92, -23.81]` 对正倒车入位 → 按 `E` 登岸（`waterMode = LAND`、沉船模块已挂起）→ 原生 `F5` 保存真实航行档。
- **杂货铺原生 UI 兑换独立短切片**（按 §2A 明确披露为独立短切片，[`qa_grocery_trade.gd`](../tools/godot/sea01/qa_grocery_trade.gd)，[`sea01-grocery-trade.json`](evidence/sea-01/sea01-grocery-trade.json)）：
  - 以真实海洋闭环 `F5` 存档（含 1 冠螺 + 1 活扇贝，总贝壳值 `3`）经 `F9` 置入北坊杂货铺外巷道 → 原生步行进店与 `grocery_keeper` 对话 → 打开原生兑换面板（[`05-sea01-grocery-trade-ui.jpg`](screenshots/sea-01/05-sea01-grocery-trade-ui.jpg)）→ 点选 `"兑换 (2值)"` → 贝壳值 `3 → 1`、冠螺 `1 → 0`、扇贝保留 `1`、获得 `decor_stoneware_cup: 1`、`tradesCompleted: 0 → 1`。

### 2.2 SEA-01-B · 累计生态与感官状态（融入 A）— **PARTIAL（非阻断）**
- **浅礁全生态同场共存 PASS**：单进程浅礁实测 G25（2 海龟、2 章鱼、14 海葵、28 花园鳗 `23 探出 / 5 缩洞`）与 G26（22 珊瑚、39 热带/诱饵鱼、8 铅笔海胆、4 砂海星、14 海草、9 断崖海带）全部在位并同场可见。
- **章鱼自然回栖有界观察 PARTIAL（不阻断）**：零强写状态/时钟下，`octopus_east_alcove` 自然经历全部 5 态 `resting → alert → retreating → sheltered → returning`（潜水员退至 `11.8 m > returnDist 7.0 m`），但在 14 s 有界观察窗结束时仍处于 `returning` 途中（`returns: 0`，尚未落回 `resting`）。如实记为 `PARTIAL / NOT_REPRODUCED_COMPLETION` 并留待 `SEA-ART` / 后续行为调优。
- **水肺与残舱双通道 PASS**：自由潜/水肺切换、呼吸信号与气泡脉冲、水面清理、残舱东尾+右舷双可逆通道与碰撞、舱外不误触线索干扰采集（`outsideNoClueInterference = true`）均实测通过。全部 5 张代表性 JPEG 均使用真实 `player.camera`。

### 2.3 SEA-01-C · 三段 30 秒独占正式性能与有限资源稳定性 — **PASS（正式性能 3/3 PASS；有限资源稳定、附冷基线说明）**

全部三段均由 [`qa_perf_runner.zsh`](../tools/godot/sea01/qa_perf_runner.zsh) 在单 Godot 进程独占、采样期零截屏/录像/文件 I/O 条件下运行（完整条件日志与原始 `frames.json.gz` 已归档）：

| 正式 30 s 窗口 | 时长 / 实绘帧 | 实测 FPS（门槛 `>=45`） | 实测 P95（门槛） | P99 / Max | 业务覆盖与校验 | 结论 |
|---|---|---|---|---|---|---|
| **1. 浅礁全生态 + 水肺气泡连续潜游** ([`perf-reef-dive`](evidence/sea-01/perf-reef-dive/)) | `30.000 s` / `1,757` | **`58.57 FPS`** | **`20.333 ms`** (`<=23.012 ms`) | `22.738 / 114.385 ms` | 游距 `96.4 m`、G25+G26 激活、`4` 轮呼气同步（峰 `154` 泡）、`0` 失焦帧 | **PASS** |
| **2. 晴天连续驾船动态跨区** ([`perf-sunny-sailing`](evidence/sea-01/perf-sunny-sailing/)) | `30.004 s` / `1,792` | **`59.72 FPS`** | **`19.124 ms`** (`<=33.3 ms`) | `21.001 / 58.715 ms` | 位移 `94.47 m`、流式分块 `306→374` 载入 / `0→51` 释放、`0` 失焦帧 | **PASS** |
| **3. 雨夜带猫自购投影灯小屋** ([`perf-rain-cottage`](evidence/sea-01/perf-rain-cottage/)) | `30.005 s` / `1,554` | **`51.79 FPS`** | **`20.743 ms`** (`<=23.012 ms`) | `21.399 / 24.313 ms` | 猫自主活动 + 自购陶瓷灯亮且投动态阴影、未关任何生态、`0` 失焦帧 | **PASS** |

- **有限资源离返稳定性**（[`qa_lifecycle.gd`](../tools/godot/sea01/qa_lifecycle.gd)，[`sea01-lifecycle.json`](evidence/sea-01/sea01-lifecycle.json)）：
  - **挂起与释放清晰区分**：流式海床分块（`dynamic_mount_and_free_release`）在近岸→浅礁（`262` 块）→沉木湾（峰值 `310` 块）→离岸→返家后实际释放 **`119` 块**回落至稳态 `255` 块；G25/G26（`hide_suspend_far_distance_and_above_water`）与 G28（`hide_suspend_far_distance`）及 G27 气泡池在返家后全部恢复挂起/清零（`g25Suspended=true`, `g26Suspended=true`, `g28ActiveVisuals=false`, `g27ActiveBubbles=0`）。
  - **指标对比**：`resourceCount` 全程恒定 **`2020 → 2020`**（差 `0`）；相对浅礁/沉木湾峰值，返家后节点从 `3774 → 3737` 回落，VRAM 从 `2309.6 → 2307.9 MB` 回落；注：初始 `homeBaseline` 采于出生未完全铺满流式环的 `63` 块冷态，故冷态相对稳态 `255` 块呈 `+192` 块 / `+289` 节点 / `+16.92 MB` 静态内存 / `+11.3 MB` VRAM（脚本自带严格冷态阈值标 `pass:false` 已如实保留原 JSON）；历史 `ENG-12` 退出告警仍为原样 `7 Texture RID / 23 ObjectDB` 无新增恶化。**声明**：单次短离返样本不证明不存在长期内存泄漏。

### 2.4 SEA-01-D · 跨进程真实存档恢复与回退边界 — **PASS**
由四个独立 Godot OS 进程依次核验（[`qa_save_and_fallback.gd`](../tools/godot/sea01/qa_save_and_fallback.gd)，[`sea01-save-fallback.json`](evidence/sea-01/sea01-save-fallback.json)）：
1. **Proc 1 (`f5-save-g28`)**：沉船发现 + 残舱线索观察 + 冠螺/扇贝采集后按原生 `F5` 保存成功（`saved=true`）。
2. **Proc 2 (`f9-reload-g28`)**：全新进程按原生 `F9` 恢复，冠螺 `1`、扇贝 `1`、`arrive:coast_wreck_point_reyes=true`、`east_wharf_dinghy` 位姿 `[17.26, -23.80]` 与货仓准确恢复；G28 线索按设计非持久（`g28ClueNonPersistentByDesign=true`），存档 JSON 零 G25–G28 污染。
3. **Proc 3 (`g24-compat`)**：隔离副本在关闭 G25–G28（仅保留 `--g24-coast-life`）下无损读取（`loaded=true`、`conch=1, scallop=1, discovery=true`、G25–G28 模块全为 `null`）。
4. **Proc 4 (`g18-isolation`)**：默认 G18 入口零候选模块激活，对不兼容的 `g23-r01-v1` 候选档如实拒载（`INCOMPATIBLE_TOWN_LAYOUT`，未覆盖原文件）。

---

## 3. 历史延期项映射与明确 `NOT_RUN` 项

- **G25–G28 原延期至 SEA-01 的独立 QA 项本次落位**：
  - G25 浅礁共存、G26 栖息地与采摘、G27 水肺呼吸气泡与水面清理、G28 沉船双破口进出与扇贝采集、全栈 3×30 s 正式性能、跨进程 `F5/F9` 与 `G28→G24`/`G18` 回退边界：本次均已获独立 QA 实测覆盖。
  - G25 章鱼 `returning → resting` 完整闭环：14 s 自然窗观察至 `returning` 未完成落回，保留 `PARTIAL` 归 `QUALITY_BACKLOG`。
- **如实保留 `NOT_RUN`**：
  - 负责人实机主观试玩签收（自由潜、水肺听感、沉船氛围、海上归家；本轮未录含音轨短片，音频通道实跑不等于主观听感签收）
  - Windows 运行态、Native 100% 渲染比例、长期多趟内存压测、全物种状态遍历及未迁移历史能力（海豚、鲸鱼、泥蟹钻沙、原渔获日志、完整 3D 水肺装备、猫真睡、自行车、居民故事与 `SEA-ART` 美术全面升级）。

---

## 4. 实际试玩命令（与执行令 §5 完全一致）

```bash
D=$(mktemp -d /tmp/sea01.XXXXXX)
/Applications/Godot.app/Contents/MacOS/Godot \
  --path "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/godot" \
  --resolution 1920x1080 -- \
  --world town --quality medium --upsampling fsr2-77 --weather day \
  --g12-space --g20-coast --g22-boating --g23-town --g23-r01 \
  --g24-coast-life --g25-sea-life --g26-reef-habitat --g27-dive-experience \
  --g28-wreck-interior --g10-qa-slot "$D/slot.json"
```
