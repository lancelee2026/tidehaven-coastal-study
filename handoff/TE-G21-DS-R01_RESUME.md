# TE-G21-DS-R01 · 泥蟹生态避障定向修复

- **状态** `READY_FOR_QA`（本地分支，未合并正式主分支、未推送远端，等待独立外审）。
- **工作树 / 分支**：`/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G21-DS-R01` · `te-g21/ds-r01-crab-avoidance`
- **基线**：`b627c77439978cc770239355aa506a5d667d84c2`（正式主工作树 `HS09-TE-G20` / `te-g21/reef-life-recovery` 保持原状，未改动、未重置）
- **范围**：仅泥蟹（`reef_crab`）自主漫步与受惊侧逃的静态障碍占位；未动水母、海草、捕捞距离、库存/再生/手记/存档契约、分块生命周期、G18 默认入口、渲染与画质。

## 一、根因（已核实）

- **文件/函数**：`godot/scripts/reef_g21_life.gd` → `CrabActor._choose_target()`（基线版本）。
- **事实**：候选移动点只用 `height_fn` 校验海床高程（`waterline-0.55`/`-14.0`）与分段坡度（`|Δy|>0.38` 拒绝），**完全不查询道具/礁石占位**；`update_crab()` 每帧把 `position.y` 直接设为海床高度，因此身体与 8 足会直接穿过扇贝等道具。
- **同位置证据（上一轮外审 `/tmp/te-g21-r01`）**：`res_0017.json` 中 `g21_crab:0:1:0` 位于 `(42.518,-2.964,11.721)`，其正下方射线命中 `reef_canyon_scallop_01`（y=-2.773），水平距扇贝中心仅 `0.231 m`，小于其 0.24 m 碰撞球半径；`crop_closeup_crab_scallop.jpg` 可见蟹足与壳体交叠。扇贝 `at=[42.3,-2.9652,11.65]`（`assets/reef/reef-canyon-waters.json`），与蟹床仅 1.7 m。
- **独立复现（本轮，同一探针脚本 A/B）**：基线泥蟹中心最近道具 **0.003 m**、**103 帧**落入道具碰撞球、**1412/2498 帧**足迹违规（wander 714 / startle 310 / retreat 388）。
- **未证实/已排除**：GLM 提出的「只查高程坡度」方向正确，但其外审只到"疑似"。本轮以真机 A/B 数值与截图确认，并确认遮挡/透视不是主因（违规出现在全部相位，不只近景帧）。
- 另发现并绕过一处无关既有结构：`world_loader` 生成的 `Support_tabletop`（`BoxShape3D` 104×11.7×109，layer 2）横跨整个海床，属家具承托面而非障碍，必须排除出探测层。

## 二、实际修改

`godot/scripts/reef_g21_life.gd`（+166/-6 行）：
- 新增 `_spot_clear()`：抬升小球 `intersect_shape`（r=0.06，球底距海床 0.16 m）+ 自海床上方 2.6 m 的向下射线。前者抓「足迹跨在障碍表面」的情形，后者补凹面碰撞体「内部无实体」的盲区。
- 掩码 `CRAB_OBSTACLE_MASK = 1 | 16`：海床块/礁石为 layer 3（经 bit 0 命中），可捕捞道具为 layer 16；刻意不含 bit 1，避开跨世界家具承托板。
- `_scan_routes()`：保留原高程/坡度判定，另沿候选直线按 **0.35 m** 步距扫 **8 点足迹环**（半径 0.24 m ≈ 模型腿尖实测半径），首个可行方向即返回；不可行则依次偏转 ±0.46/±0.91/±1.44/±2.15 rad。
- 两遍选路：全部方向被拒时，进入「脱困」第二遍——搜索距离 ×2.2、忽略路线起点 0.45 m，使被新流入礁石压住的泥蟹能走出而不是永久卡死；不瞬移、不抬升身体（`position.y` 仍严格等于海床）。
- 惊吓重试节流：`trigger_startle` 失败时 0.35 s 内不重复查询（此前会在贴身时逐帧重算）。
- `blocked_routes` / `escape_routes` 计数，经 `coast_world_stream.get_g21_life_stats()` 输出（`crabBlockedRoutes` / `crabEscapeRoutes`）。
- 未改任何物种 ID、捕捞、库存、再生、手记、存档、分块、水母、海草与 G18 入口。

`docs/engine/CAPABILITY_REGISTER.md`：追加 DS-R01 能力条目（继承状态、实现方式、A/B 数据）。

## 三、验证结果

| 项 | 结果 | 证据 |
|---|---|---|
| A 无障碍海床正常移动 | **PASS** 24/24 候选被接受且足迹全清 | `evidence/te-g21-ds-r01/avoidance_headless.json` |
| B 道具附近（正面阻挡） | **PASS** 60/60 改选其它方向，最近道具 0.523 m，道具点被判不可行 | 同上 |
| C 礁石附近 | **PASS** 60/60 绕行且落在扩展包围盒外，礁石面点被判不可行 | 同上 |
| D 无可行方向安全停止 | **PASS** 24 个方向全拒；2 s 内位移 0.0 m；`blockedRoutes=6`（节流生效，非逐帧） | 同上 |
| E 受惊侧逃遇障 | **PASS** 起步成功，逐帧最大步长 0.037 m、贴地偏差 0.0 m，全程最近道具 0.924 m | 同上 |
| F 被新流入礁石压住 | **PASS** 第二遍选路给出清晰目标（-0.50, 0.77） | 同上 |
| 原生实机：基线与修复同脚本 A/B | **PASS** 基线 0.003 m / 103 帧 / 1412 违规；修复 0.537 m / 0 / 0（均 2498 帧） | `native_baseline_probe.json`、`native_fixed_probe.json` |
| 实机截图对照 | **PASS** 修复后蟹与扇贝间有明显砂底间隙 | `01_fixed_idle_crab_scallop.jpg`、`02_fixed_flee_near_scallop.jpg`、`03_baseline_flee_overlap.jpg` |
| 回归：捕捞/受惊/贴地/重挂载不刷物 | **PASS** `catchOk`、`defensePeak 1.0`、`fleeDisplacementM 2.02`、`bedDeltaM 0.0`、`staysCollectedAfterTileRemount`、`usedUnderwaterPing` | `dev_regression_report.json` |
| 回归：水母/海草/水肺/室内预算 | **PASS**（同上报告内各 `ok:true`，人工听感仍 `NOT_RUN`） | 同上 |
| 人工键鼠完整试玩签收 | **NOT_RUN**（本轮为定向生态测试，非完整玩家路线） | — |

- 原生探针为 QA 定向设置：把玩家移到浅礁 `(41,-1.5,10)` 附近流式加载 `tile (0,1)`，再以「玩家位于蟹与扇贝连线的反侧 1.3 m」注入真实位置触发侧逃 5 次；**不是**从小屋步行入水，也不替代人工键鼠试玩。
- 探针 01/02 截图用临时 `Camera3D`（不驱赶蟹），非玩家视角。

## 四、回归与性能

- 采样窗口：修复 2498 帧 / 59.38 FPS（窗口内最低 49）；基线 2498 帧 / 59.36 FPS（最低 48）。同机同参数（M4 / Godot 4.7.2 Forward+ Metal / 1920×1080 / FSR2 0.77 / `--quality medium`），插电未开低电量。
- 贴地误差两种版本均 `0.0 m`；蟹 0 侧逃各 5 次；水母挂载 49、蟹挂载 15、活动块 35 一致。
- 新增查询成本：**仅在新选路时**按 0.35 m×8 点扫描（一次典型选路 ≈ 20–60 次小球查询 + 同数量射线，约 0.1–0.3 ms），非每帧；帧率无可测量下降。稳态闲置蟹无查询。
- 未验证：爆满道具/礁石区的通行密度、长时间（>10 min）连续漫游的抉择分布、`RENDER-JITTER-01`（继续 OPEN）、退出 RID/ObjectDB 告警（沿用既有 FAIL）。

## 五、复测命令

```bash
cd /Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G21-DS-R01
G=/Applications/Godot.app/Contents/MacOS/Godot

# 1. 定向技术验证（headless，真实物理，A–F 六项）
"$G" --headless --path godot --script "$PWD/tools/godot/g21/ds_r01_avoidance_test.gd"

# 2. 原生生态探针（修复分支）
"$G" --path godot --resolution 1920x1080 --script "$PWD/tools/godot/g21/ds_r01_native_probe.gd" -- \
  --world town --g20-coast --g12-space --quality medium --upsampling fsr2-77 \
  --out-dir /tmp/ds_r01/fixed --tag fixed --g10-qa-slot /tmp/ds_r01/fixed/slot.json

# 3. 同一脚本跑基线（对照）
git worktree add --detach /tmp/ds_r01_base b627c774
"$G" --path /tmp/ds_r01_base/godot --import
"$G" --path /tmp/ds_r01_base/godot --resolution 1920x1080 --script "$PWD/tools/godot/g21/ds_r01_native_probe.gd" -- \
  --world town --g20-coast --g12-space --quality medium --upsampling fsr2-77 \
  --out-dir /tmp/ds_r01/baseline --tag baseline --g10-qa-slot /tmp/ds_r01/baseline/slot.json

# 4. 常规快速体验（本轮改动生效的世界）
"$G" --path godot --resolution 1920x1080 -- --world town --g20-coast --g12-space --quality medium --upsampling fsr2-77
```

所有原生测试均使用 `/tmp/ds_r01/*/slot.json` 隔离存档，正式用户存档未被写入。

## 六、遗留事项

1. QA 定向场景设置已如实标注；`READY_FOR_QA` 仍需独立执行者做一次真实键鼠靠近/捕捞/兑换路线复核。
2. 新流入礁石的「压住」窗口仍存在：蟹在本次选路结束前可能短暂与礁石交叠（本轮遥测出现在传送式 QA 路线，稳态 wander 为 0）。第二遍选路可确保其走出，但可见瞬间未做逐帧拦截（避免每帧全量查询）。
3. 未测密集生态区的通行密度与长期漫游分布；未做无插桩长帧归因。
4. `RENDER-JITTER-01`、退出 `7 Texture RID` 告警、人工音画签收保持原状态，未在本轮处理。
