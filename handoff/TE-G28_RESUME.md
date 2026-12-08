# TE-G28-WRECK-INTERIOR-PRODUCTION · 沉船内部探索一期交接（PF2.0 / L1）

> **PF2.0 状态总览（2026-12-08 负责人批准 G28 技术 PARTIAL 收口并放行 SEA-01 里程碑集成验收）**
> - `DEV_GATE`: **PASS**（基于实测 Point Reyes 扫描真实东尾破口构筑半敞开可游残舱、零改动原船壳/碰撞/三处采集点/海床/胶囊/存档、恢复 `bluetime@72c124f6` 137 枚橡实藤壶与合法 CC0 航海生活痕迹及非持久 `J` 手记线索、真实 `player.camera` 东尾游入→舱内观察→水肺气泡→右舷破口可逆游出→既有扇贝实采→安全上浮全通、15.22 s 短观察 `60.0 FPS / P95 18.42 ms`、三项回退隔离与 9/9 胶囊净空合约全通）
> - `QA_LEVEL`: **L1**（已收口；独立 QA 合并进入 `SEA-01` 里程碑 L3 集成验收）
> - `QA_STATUS`: **MERGED_INTO_SEA_01**（由 `SEA-01` 统一执行 G25–G28 组合集成验收）
> - `ENGINEERING_GATE`: **PARTIAL_CLOSED**（负责人已批准 G28 技术 PARTIAL 收口，开发快照 `5b1ba5bbf4c0e9c979479505f848a0a7f50d9999`）
> - `PRODUCT_GATE`: **HOLD**（负责人实机主观音画与沉船探索观感签收 `NOT_RUN`）
> - `PRODUCTION_GATE`: **HOLD**
> - `READY_FOR_REVIEW`: **true**

---

## 1. 基线、G27 治理补正与版本锚点

- **工作树**：`/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20`
- **分支**：`te-g28/wreck-interior`（基于负责人批准技术 PARTIAL 收口的 G27 最终本地 HEAD `fc28885854a1c72c43a56b6edd7e0a77b923b855` / 生产源码 `5e2171c93ccd04126398f04df9ed1e702c28edfb` / 公开快照 `7fd9086c5f958d70a3a8e82136edf55beded9e73`）
- **G28 文档与 G27 顺带治理补正检查点**：`fd9e1cf968892e10654809ec11296c5a15e67644`（归档 `docs/engine/TE-G28-WRECK-INTERIOR-PRODUCTION.md`，不重开 G27 生产，仅补正 G27 `16.79 s / 953` 实绘帧口径、自由潜气泡自然消散/出水清理描述、试玩命令 `mktemp` 独立槽与真实解析参数，并在 `QUALITY_BACKLOG.md` 登记 G27 音画欠账）
- **最终被测生产源码 SHA**：`a2363b72a8983e95b9ca6d763bfda80725325e67`（相对最终本地 HEAD `godot/` 差异 `0` 行）
- **最终本地 HEAD / 唯一公开快照 SHA**：见本次提交说明与交付摘要
- **历史海洋事实源**：`lancelee2026/bluetime@72c124f6d396ff4caee53944c37db42bcc63d807`

---

## 2. 现行 G20 实测测绘与 Reuse First 盘点

### 2.1 实测 Point Reyes 沉船几何与 G20 海床/胶囊净空
在现行 G20 连续世界（`--g20-coast`）实时流式海床下完成网格切片、射线及真实 `CapsuleShape3D(radius=0.24, height=1.66)` 扫掠测绘：
- **船壳实测世界 AABB**：`X = [57.527, 70.339]`（长 `12.812 m`）、`Y = [-27.996, -23.596]`、`Z = [58.291, 61.878]`（宽 `3.587 m`），纵轴偏航 `-1.93°`；与 `CoastWorldStream` 海床及三处既有采集点（`reef_coast_s2_0_wreck_conch`、`reef_coast_s2_0_wreck_scallop`、`reef_coast_s2_1_sand_scallop`）高程误差 **`0.00 m`**。
- **扫描真实开口分析**：前中段完整船壳（`X = 57.53..65.35`）内部存在塌木与低顶盖，垂向净空仅约 `1.25–1.60 m`，在不缩胶囊、不改外壳碰撞契约的前提下不可强行穿行；而扫描**东段船尾（`X = 65.35..70.34`，长约 `5.0 m` × 宽 `3.5 m`）天然呈大破口敞开状态**，仅余底龙骨残木卧于 `-27.2..-27.7 m` 砂床。
- **施工决策**：遵循执行令「优先开放式残舱或半敞开破口，禁止整体放大/搬迁沉船或重做海床」，100% 保留原有 `HistoricalPointReyesWreck` 网格、三角碰撞、发现触发器（`coast_wreck_point_reyes`）与三处采集点，在真实船尾破口 `X = 65.4..70.2` 内构筑半敞开木构残舱（垂向净高 `>= 2.50 m`，具备**东尾主破口** + **北/右舷 `2.4 m` 宽破口** + **东段露天顶口**多向可逆进出通道）。

### 2.2 Reuse First 资产状态表

| 资产 / 能力 | 本地原状态 (`HS09-TE-G20`) | 历史源状态 (`bluetime@72c124f6`) | 授权与来源 | 本轮落地方式 |
|---|---|---|---|---|
| **Point Reyes 沉船外壳与木纹** | **`EXISTING`**（`coast/s2_0.glb`、`wreck-color.webp`、`wreck-timber-color.webp`、`wreck-timber-relief.jpg`） | `EXISTING` (`wreck.ts`) | **CC BY 4.0**（David Antalek）+ **CC0**（Dimitrios Savva / Poly Haven） | 100% 原样保留外壳、变换、碰撞、发现 ID 与三处资源；新残舱木构着色器 `wreck_interior_timber_g28.gdshader` 复用同一套 Poly Haven CC0 木纹与 `reef_optics.gdshaderinc` |
| **橡实藤壶群落 (`hullBarnacles`)** | `MISSING`（G17 明确记录未迁移） | **`EXISTING`** (`wreck.ts::acornShell / hullBarnacles`) | **CC0-1.0**（项目原创程序几何） | 精确移植 6 板石灰质橡实藤壶并按 26 m 深水衰减调色，单 `MultiMeshInstance3D`（1 次绘制调用，`137` 枚）紧贴残舱内板、顶梁底面与破口门槛，零悬空 |
| **完整可游沉船舱内结构** | `MISSING` | `MISSING`（原版仅外部摄影测量与藤壶） | **CC0-1.0**（项目原创程序残舱与 6 个光滑原语 `BoxShape3D` 碰撞） | 独立非持久模块 `wreck_interior_g28.gd`：1 次合批木构残舱、3 根实落顶梁、带横木栏的深影前隔舱门洞、航海箱/石板/罗盘/铜锈风灯/断舵轮/盘绳、4 束水下光柱与 1 盏无阴影弱环境补光 |
| **船舱生活道具与栖息海洋生物** | **`EXISTING`**（`coastal_forage_props.glb`、`pencil_urchin_cc0.glb`、`sand_star_cc0.glb`、`pacific-herring.glb`） | `EXISTING`（CC0-1.0） | **CC0-1.0**（项目原创与既核验 CC0 扫描） | 0 字节复用木箱、陶罐、水壶、玻璃瓶（深水浸渍压暗）及 4 只岩缝铅笔海胆、2 只沙床海星、6 条 25–30 cm 栖息鲱鱼（遇潜水员轻柔让开） |

---

## 3. 工程边界、生命周期与零存档污染

- **显式候选开关**：`--g28-wreck-interior`（依赖 G27 完整候选链；移除 `--g28-wreck-interior` 干净回退 G27，默认 G18 完全不变）。
- **最小接线**：新增 `godot/scripts/wreck_interior_g28.gd`、`godot/shaders/wreck_interior_timber_g28.gdshader`、`godot/shaders/wreck_light_shaft_g28.gdshader`；`world_loader.gd`（+11 行）与 `main.gd`（+19 行）仅做开关挂载、更新、暂停、`E` 键近观与 `J` 手记非持久线索拼接。
- **零压力 / 零存档契约变更**：无氧气倒计时、无恐怖惊吓、无强制任务/经济字段；残舱观察线索仅存于当次会话（接入既有 `J` 潜海手记显示），写盘零新增键。
- **远距/岸上自动挂起**：距残舱 `> 54 m`、位于室内或岸上远离海域时自动隐藏视觉节点并暂停鱼群/光柱更新，零无上限节点创建。

---

## 4. L1 最小原生自测结果（真实 Apple M4 Metal · 真实 `player.camera`）

- **测试条件**：macOS Apple M4 (Apple9) Metal Forward+，`1920x1080`，`medium`，`fsr2-77`，`--g12-space ... --g28-wreck-interior`，独立 `mktemp` 槽位，**100% 真实运行第一人称 `player.camera`**（挂接 `underwater_env`，零调试相机）。
- **起点夹具如实披露**：原生验证使用位于沉船湾正上方海面的起点夹具 `(74.8, -0.45, 58.2)`（明确不宣称全程小屋驾船通勤）；自该水面起点起的全部下潜、接近、由东尾破口游入、舱内观察、水肺气泡观察、由右舷宽破口可逆游出、既有扇贝实采及安全上浮均使用**未修改的玩家胶囊（`r=0.24, h=1.66`）真实 `move_and_slide()` 物理与原生按键输入**。

1. **三项隔离、回退、9/9 胶囊净空与零存档污染合约**（[`fallback_isolation.gd`](../tools/godot/g28/fallback_isolation.gd)）：
   - `g28-save`：**PASS**（小屋出生自动挂起 `cottageSuspended=true`，近船激活 `wreckActivated=true`，`barnacleCount=137`、`propCount=10`、`marineCount=12`，东尾→中心→观察点→右舷破口 **9/9 路点胶囊零碰撞阻挡**，线索与手记联动通过，存档 `townLayout="g23-r01-v1"` 且 `noG28SavePollution=true`）。
   - `g27-fallback`（移除 `--g28-wreck-interior`）：**PASS**（`g28Enabled=false`, `wreckInteriorNull=true`, `diveExperiencePresent=true`, 无损读取 G28 存档）。
   - `g18-default`：**PASS**（默认 G18 完全隔离）。
2. **真实 Apple M4 Metal 原生键鼠沉船探索闭环**（[`dev_verify.gd`](../tools/godot/g28/dev_verify.gd)、[`dev-verify-summary.json`](evidence/te-g28/dev-verify-summary.json)）：
   - **接近与原有发现**：下潜至四分之三右舷外侧 `(71.15, -24.39, 54.13)`，原有发现 `coast_wreck_point_reyes` 正常记录（[`01-wreck-approach-exterior.jpg`](screenshots/te-g28/01-wreck-approach-exterior.jpg)）。
   - **真实破口游入与观察点线索**：经东尾破口游入残舱 `(70.08, -26.62, 59.58) → (69.25, -26.60, 59.99) → (67.59, -26.65, 60.14)`，触发非持久残舱线索并同步至 `J` 潜海手记（[`02-breach-entry-ribs.jpg`](screenshots/te-g28/02-breach-entry-ribs.jpg)、[`03-interior-observation-clue.jpg`](screenshots/te-g28/03-interior-observation-clue.jpg)）。
   - **舱内可选水肺体验冒烟**：舱内按原生 `N` 键开启水肺，实测呼吸同步气泡在残舱木梁间上升（峰值 **`152`** 枚），随后按 `N` 切回安静自由潜（[`04-interior-scuba-bubbles.jpg`](screenshots/te-g28/04-interior-scuba-bubbles.jpg)）。
   - **右舷宽破口可逆游出、既有扇贝实采与安全上浮**：由右舷破口顺利游出至开阔水域 `(68.53, -26.40, 56.31)`（[`05-exit-breach-open-water.jpg`](screenshots/te-g28/05-exit-breach-open-water.jpg)），游向既有 `reef_coast_s2_0_wreck_scallop` 并按原生 `E` 键完成实采（`0 → 1`），随后按住原生空格键 `9.72 s` 平顺上浮至水面（`Y = -0.72`）。
3. **开发期 15 s 沉船满载水下短性能观察（非正式 30 s QA 门禁）**：
   - 全栈（G24+G25+G26+G27+G28）沉船舱内游览 **`15.22 s / 913 实绘帧`**（`912` 帧间隔样本，采样期零文件 I/O）：**`60.0 FPS` / `avg 16.66 ms` / `P95 18.42 ms` / `P99 19.02 ms` / `max 20.56 ms`**。
   - 原始帧时已压缩归档：[`dev-wreck-short-frames.json.gz`](evidence/te-g28/dev-wreck-short-frames.json.gz)。

---

## 5. 继承证据、未测项与 SEA-01 衔接

- **继承有效证据**：G17 Point Reyes 扫描外壳/发现/三处可再生采集、G27 可选水肺气泡与面镜、G26 浅礁栖息地、G25 四物种行为、G24 正式 3×30 s 性能与双趟生命周期、G23-R01 通行与 G22 航行货仓均在其原检查点保持有效。
- **如实标记 `NOT_RUN`**：
  - 独立 QA（PF2.0 `L1` `DEFERRED_TO_MILESTONE`，与 G25/G26/G27 一并延至 `SEA-01` 集成验收）
  - 从小屋完整驾船/长程潜游至沉船的全程原生路线、正式 3×30 s QA 性能矩阵与双趟离返内存压测
  - 负责人实机主观音画、沉船空间观感与水肺听感签收
  - Windows 运行态与原生 100% 分辨率

---

## 6. 本地试玩与回退命令（按 `main.gd` 真实解析器验证）

### 启用 G28 沉船内部探索一期（完整候选链 + 独立 `mktemp` 槽）
```bash
D=$(mktemp -d /tmp/g28.XXXXXX)
/Applications/Godot.app/Contents/MacOS/Godot \
  --path "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/godot" \
  --resolution 1920x1080 -- \
  --world town --quality medium --upsampling fsr2-77 --weather day \
  --g12-space --g20-coast --g22-boating --g23-town --g23-r01 \
  --g24-coast-life --g25-sea-life --g26-reef-habitat --g27-dive-experience \
  --g28-wreck-interior --g10-qa-slot "$D/slot.json"
```
*(从原泊位驾船或下海向东南潜游至沉木湾 `X≈64..70, Z≈60` 即可发现旧船并从东尾/右舷破口游入残舱；按 `E` 近观航海箱、按 `J` 查看潜海手记、按 `N`/`Y` 随时切换可选水肺体验与面镜边。)*

### 干净回退至 G27（移除 `--g28-wreck-interior`）
```bash
D=$(mktemp -d /tmp/g27.XXXXXX)
/Applications/Godot.app/Contents/MacOS/Godot \
  --path "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/godot" \
  --resolution 1920x1080 -- \
  --world town --quality medium --upsampling fsr2-77 --weather day \
  --g12-space --g20-coast --g22-boating --g23-town --g23-r01 \
  --g24-coast-life --g25-sea-life --g26-reef-habitat --g27-dive-experience \
  --g10-qa-slot "$D/slot.json"
```

### 干净回退至默认 G18（不传候选开关）
```bash
D=$(mktemp -d /tmp/g18.XXXXXX)
/Applications/Godot.app/Contents/MacOS/Godot \
  --path "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/godot" \
  --resolution 1920x1080 -- \
  --world town --quality medium --upsampling fsr2-77 --weather day \
  --g10-qa-slot "$D/slot.json"
```
