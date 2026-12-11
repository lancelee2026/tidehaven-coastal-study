# TE-G32 · 小镇居民自主生活

**DEV_GATE=PARTIAL · QA_LEVEL=L3 · QA_STATUS=NOT_RUN_PENDING_EXTERNAL_REVIEW · ENGINEERING_GATE=READY_FOR_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS**

固定生产源码 `f6aa192c9576aa5fbf1f635ed5fa12582ead7682`（`godot/` 相对 G31 `170cacda` 增量 6 文件 618 增 / 116 删），基础为 G31 生产源码 `170cacda7a5bbfb17d22ddb5b5e2e962fb57b631` 与 G31 QA HEAD `039c5d6706c04293f742d10f21fff69da25023b0`。唯一生产树 `HS09-TE-G20`，共享 Git 对象库 `HS09-T01.6/.git`。

## G32-0 · 基线审计

| 项 | 事实 |
| --- | --- |
| 三人 | 林岚 `cafe_keeper`、周砚 `grocery_keeper`、陈汐 `bay_fisher`；名字 / ID / 关系 / 旧任务 / 事实 / 奖励 / 模型 / 许可全部保留 |
| 现有 clip | 仅 `Idle / Walk / Talk / Wave / Drink`；**无 Sit / Work**，只有咖啡馆有 `Think`。日程的 work/rest/observe 只映射到实际存在的 clip |
| 路线不同源（实测为真） | `resident_actor._move_toward_route()` 用 `specification["route"][target]` 取门 ID，移动却用解析后的 `route[target]`；陈汐两者分别是 **44 点与 6 点**，索引语义完全不同。潮讯站门未注册为可交互门，故当时没关门卡死，但取门路径本身是错的 |
| 逻辑时钟 | `inventory.simulated_seconds`，起始 0.126 s |
| 天气 | 只有 `day / overcast / night`，无独立雨态 |
| 主档 | `user://tidehaven_save_v2.json`，SHA256 `2ee30d2dcfef6fd9bedca6d0e3f8fd20133771f1485a4c4bd385f69ca967e78a` |

审计器 `tools/godot/g32/audit.gd` 为只读，证据 `evidence/g32/01-baseline-audit.*`。

## G32-A/B · 统一解析 + 三点生活

每人一份「解析后 waypoint」事实源（stable point ID、world/local/building、door、activity、lookYaw、dwell、indoor、shelter），校验 / 运行 / 回档共用同一份，不再出现门与行走两张表。

| 人物 | 三点（活动） | 停留 s | 解析路线 | 门 |
| --- | --- | ---: | ---: | --- |
| 林岚 | `cafe.counter`(work,户内) → `cafe.porch`(rest) → `cafe.apron`(observe) | 34 / 24 / 18 | 6 点 | `cafe_wharf.door.2.40.2.40` |
| 周砚 | `grocery.counter`(work,户内) → `grocery.porch`(rest) → `grocery.apron`(observe) | 40 / 22 / 16 | 6 点 | `grocery_harbor.door.-2.40.2.40` |
| 陈汐 | `r01.street.0`(observe) → `r01.landing`(rest,户内) → `r01.marker`(work,户内) | 26 / 20 / 45（初始 260） | 6 点（原 44 点 spec 降为同一份） | 潮讯站未注册门，保留空 door |

- 落点实测接地：`groundGap` 最大 0.06 m（射线 +0.12 → -1.4），无悬空、无穿墙。
- 到达半径：普通 0.18 m，日程点 0.32 m（柜台前 0.25 m 净空不再反复 blocked）。
- 三人在缩短停留夹具下各自然到达并离开 3 点，`blockedShare` 全为 0.0，`residentsNotSynchronised=true`。
- 生产停留窗口内陈汐按 260 s 初始停留**不离站**，属正确行为；判定改为 `longDwellRespected`（生产停留超过窗口者必须仍在首点），三点到达由缩短停留切片证明，未放宽标准。

## G32-C · 天气响应

只用 `current_weather != "day"` 作坏天气，2 s 防抖（`WEATHER_HOLD`）。避雨沿解析走廊逐点步行回 `shelterAt`，不直线冲刺。

**本轮定稿复跑 PARTIAL**：R 键输入未送达，`wetRequested` 仍为 `day`，避雨链路未触发（`wetWeather / shelterUsesRoute / everyResidentSheltered=false`）。同一生产源码（`4f70437`，`godot/` 与 `f6aa192` 零差异）早前一次同模式运行为 8/8 通过：先离宅→切阴雨→沿走廊步行避雨（单步最大 0.65 m < 1.0，非瞬移）→转晴恢复（`everyResidentResumed=true`）。两次运行都保留在证据里，不以一次通过覆盖一次未触发。

## G32-D · 对话

对话仍是原 E 交互与原文案，只加一行日常状态语境（`contextLines`）。

- 周砚：语境「秤刚校过。你把拾到的东西放上来就行。」在交谈中显示，`driftWhileTalking = 0.0`，状态 `conversation`，看兑换清单照常打开商店。
- 关闭后回原活动与原语义点（`grocery.counter`，dwell 继续走）。
- 陈汐：室内合法站位接住原对话，「聊聊浅礁 / 今天只想看海」选项保留，语境行显示。
- 未重写故事、未加签到、未改奖励。

## G32-E · 存档 v3

`residentLife.version = 3`，新增 `schedules{point, phase, dwell, index}`；主档在候选开启时写 `residentSchedule: "g32"`。

- F5 → 新进程 F9：语义点与停留逐人还原（`259.87 / 33.87 / 39.87`），三人齐、无瞬移。
- 关闭候选：F9 拒读并保留原档，F5 前后 SHA256 不变（`922b088b…c99f`）。
- 两个候选同时关闭时，拒读信息命中家装门（「此存档需要开启小屋家装候选，原档保留」）。
- **仅关闭居民日程**（`--g31-home-life --no-g32-resident-life`）时，命中本轮新增门：`INCOMPATIBLE_RESIDENT_SCHEDULE`，原档 SHA 同样不变。
- 真实主档 `tidehaven_save_v2.json` 全程未被写入，SHA256 仍为 `2ee30d2d…e78a`；无 `.bak` 生成。
- JSON 读回为 float，版本与相位按整值接受（`int()` 比较 / 接受整值 float），不放松语义。

## G32-F · 分层调度（远镇与近景）

near（全物理 + 动画）/ mid（停骨骼 `speed_scale=0`，物理保留）/ far（停物理）三层，30 / 26 m 与 60 / 54 m 滞回，`Web=0`，无远处常驻全速、无无界轮询。

离返两次有限生命周期实测：near 3 人 → 步行 100 m 外出（相机到 `[-37.64, 11.64, -122.14]`）→ 全部 mid→far，物理关、动画冻结 → 步行返回 → 全部 near、物理恢复、动画 `1.0`。累计转换 6 → 12 → 18（每人每程 2 次，无抖动），远→近位置漂移 `0.0 m`。

家中（cottage 世界）时镇区 `districtAwake = 0`，无近层、无全速日程。

## 启动与复跑

```sh
bash tools/godot/ocean_energy_s1/run_fullstack.sh \
  --runner "$PWD/tools/godot/g32/life_runner.gd" --slot /tmp/g32/slot.json \
  -- --g31-home-life --g32-resident-life --g32-check life --g32-out /tmp/g32 \
  --g32-source "$(git rev-parse HEAD)"
```

- `--g32-check`：`life | life_fast | weather | talk | save | restore | rollback | tiers | perf_home | perf_town`。
- 隔离槽必须位于 `--g32-out` 目录内（`slot.json`），否则 manifest 报 `DISPLAY_OR_SLOT_MISMATCH`。
- 回退：把 `--g32-resident-life` 换成 `--no-g32-resident-life`（同时关闭家装用 `--no-g31-home-life`）。
- 本机宿主 `ps` 被策略阻断，严格 supervisor 只能走 `--g32-out` 无监督模式，报告如实写 `hostTelemetry: NOT_AVAILABLE_PS_BLOCKED_BY_HOST_POLICY`，**不冒充热态**。

## 门禁

| 门禁 | 结果 | 依据 |
| --- | --- | --- |
| G32-0 | PASS | 基线矩阵、clip 实况、双路线源缺陷实证、旧档 SHA |
| G32-A | PASS | 三人 ID / 角色 / 模型 / 许可 / 旧任务不变；三点解析、接地 ≤0.06 m、门与路线同源 |
| G32-B | PASS | 缩短停留切片三人各到达并离开 3 点，阻塞 0.0，不同步 |
| G32-C | **PARTIAL** | 定稿复跑 R 输入未送达（`wetRequested=day`）；早前一次 8/8 通过发生在 `a9dd2e1`（非定稿 SHA）。两次之间 `weather`/`shelter` 相关行零改动（`git diff a9dd2e1 f6aa192 -- godot/scripts/resident_life.gd` 无命中），其余 +34/−22 属校验与上报 |
| G32-D | PASS | 语境行、零位移、商店照常、关闭回原语义点；陈汐原任务选项保留 |
| G32-E | PASS | v3 写读、新进程恢复、双候选关闭与仅日程关闭各自拒读拒写、主档 SHA 不变 |
| G32-F | PASS | 三层有界、离返两次生命周期、转换 6+6、位移 0.0、家中 0 近层 |
| 性能 | PASS（有界短窗） | 家内两窗 54.8 / 56.5 FPS，P95 20.282 / 20.235 ms；镇中 59.3 FPS，P95 18.916 ms |
| WORKSPACE_GATE | PASS | 3 棵 Git 工作树（生产树 2.0 GiB，可用约 48 GiB），无残留 Godot / supervisor；公开过滤快照已推送至 `te-g31/home-life` @ `91cdd47`，匿名哈希 5 项 + 2 份证据全通过 |

### 性能两窗（定稿源码）

M4 16 GB、Godot 4.7.2 Debug、Forward+ Metal、1920×1080 Medium / FSR2 0.77（内部 1478×832）、60 cap + VSync。

| 窗口 | 秒 | FPS | P95 / P99 / Max (ms) | 场景 |
| --- | ---: | ---: | --- | --- |
| 家内雨夜远镇 | 31.10 | 54.8 | 20.282 / 20.785 / 21.560 | cottage 夜景，镇区无人近层 |
| 家内动态 | 31.12 | 56.5 | 20.235 / 22.412 / 91.936 | 实走 9.63 m / 4 航点，含一次 91.9 ms 长帧 |
| 镇中走动 | 31.08 | 59.3 | 18.916 / 25.550 / 47.300 | 实走 13.72 m / 2 航点，三人 near，含一次真实对话 |

阈值 FPS ≥45、P95 ≤23.012 ms。热态无法取证，不引用 G31 fair 结论。窗口标签沿 G22 惯例写作「雨夜」，引擎只有 `day/overcast/night`，实测 `weather=night`，无独立雨态。

**热机复跑记录（保留，不掩盖）**：家内动态窗曾为 47.0 FPS / P95 24.659 ms（p99 26.193 / max 28.549，`distanceM=0.0`，即该窗玩家实际未移动）。该次运行=源码 `4f70437`、04:06:44 启动的 `perf_home`，其 `run.json` 已被 04:18–04:19 定稿窗口同名覆盖；**逐帧序列与 PID 不可复算**，仅存当日 04:10:03 终端摘要文字。数值如实登记，说明本机型短窗对机温敏感，与 OP-25 一致。

## 未完成 / 待外审

- G32-C 天气响应需一次干净复跑（R 输入送达）才能判定，当前 PARTIAL。
- 人工观感（居民日常生活自然度、雨避行为观感、远景停留）未签收，归 LIFE-ART。
- 长时间热稳态、等价 Release、可靠 GPU 帧时继续归 PERF-THERMAL-01 / OP-25（P1 OPEN / DIAGNOSED_PARTIAL），本轮不重开。
- 产品门与发行门 HOLD；未启动独立 QA、G33/G34、能效专项、ENV-ART、发行入口切换。
- 早期运行证据仍有 26 份 `run.json` 留在 `/tmp/tidehaven-g32-*/`（含 weather 8/8 @ `a9dd2e1`、pid 75143、03:43:21；audit 两次含 `supervisor.json` 与 `host.json`），属临时目录，系统重启即失效。本轮 `evidence/g32/` 只归档定稿源码 `f6aa192` 的 12 条，早期通过记录**未进入索引**。

## 公开快照（第一次许可过滤交接）

- 公开仓 `github.com/lancelee2026/tidehaven-coastal-study`，既有分支 `te-g31/home-life`，基线 `6f23a2d`（G31 QA）。
- 本轮提交 `91cdd470e8a0ec35dcca4dd855d3a02c4bcedf44`，29 文件 +2593/−183；生产源码增量 6 文件与 `f6aa192` 逐字节一致（匿名比对通过）。
- 过滤：仅 `.gd` / `.json` / `.md` / 证据 `.gz`；无试用猫模型与媒体、无私有存档、无凭据、无缓存、无还原包。`.gitignore` 既有 `cat_domestic_tabby.glb` 规则未动。
- 匿名核验：`resident_life.gd`、`TE-G32_RESUME.md`、`evidence/g32/index.json`、`life_runner.gd`、`CAPABILITY_REGISTER.md`、两份证据 `.gz`、`review.json` 的 SHA256 全部与本地一致。
- 误推说明：首次推送误用 `HEAD:main`，在远端新建了一个同名分支；已确认远端默认分支为 `checkpoint/t01.6.2-pre-asset-library`，随即 `--delete main` 复原，未改写任何历史、未强推、未触碰既有分支标签。

私有存档、试用猫媒体与本机日志始终留在本地许可区。

[证据索引](evidence/g32/index.json)
