# TE-LIFE-ART-03 · 海底植物与珊瑚独立 L2 定向 QA 报告

- **日期 / 角色**：2026-12-16 · 独立 L2 定向 QA（零生产源码、场景、资产、生成器、着色器、`LICENSES.md`、共享海洋/地形/碰撞/存档/冻结剧本修改）
- **锁定生产源码 SHA**：`473df3822a494d2b8b3e25f64319b7d0c3b7fdf2`（相对 `473df382` 的 `godot/` 差异 = `0` 行）
- **基线锚点**：开发本地交接 HEAD `138021a510a48e00c7cdbe65910be0743f2eba55` · 第一次公开开发快照 `e3b15ecc077a677201f3468a72c9097ed81d8a4f` · 父公开 QA `89f61c96396f7a2d465279b16cde277e511ecd5f` · 前序 LA02 锁定 `3215def3b1618ddf51c46ace694d0d3e1b63c24a`
- **独立门禁裁决**：`DEV_GATE=PASS_SCOPED`（开发历史原样保留）· `QA_LEVEL=L2` · **`QA_STATUS=PARTIAL`** · **`ART_SAMPLE_GATE=PARTIAL`** · **`RESOURCE_RESIDENCE_GATE=PARTIAL`** · **`ENGINEERING_GATE=READY_TO_ADVANCE_RECOMMENDED`** · `PRODUCT_GATE=HOLD` · `PRODUCTION_GATE=HOLD` · `WORKSPACE_GATE=PASS` · `LANCE_ART_SIGNOFF=NOT_RUN`

---

## 1. QA-0｜原始证据、许可指纹勘误与口径核查（`PARTIAL`）

详见 [qa0-errata.json](qa0-errata.json)，QA 未修改锁定 `LICENSES.md` 或任何生产资产：

1. **`godot/assets/reef/LICENSES.md` 旧哈希勘误（须开发方后续受控元数据补正，非未经授权资产）**：
   - 实际锁定 `godot/assets/reef/reef_flora_coral_la03_cc0.glb`：`266,408 B (260.16 KiB)`，SHA-256 `36978ab73db4039d18cfa7f76dd8f9e01431eca500abf5016565c730a6d5a5d3`；`LICENSES.md` 仍记旧版 `235.87 KiB` / `8b677d6b6fc399510d35dc88c221c0fa7b5ef0cd31727d2eec46abd45960c6c1`。
   - 实际锁定 `tools/blender/build_life_art_03_flora_coral.py`：`29,980 B`，SHA-256 `e1ed6d864c34a8b89c5286017084aadd2e665f1a295f9c218fbea06bd0c2ead6`；`LICENSES.md` 仍记旧版 `b195d060f4a5da875c995e29f4eb8a36ca00b0ca4d4f2b698cff23889bf55a14`。
   - 独立核验生成器脚本无外部文件/图像导入、含固定随机种子，确属 100% 原创程序化 CC0-1.0 资产，历史 TheRLab CC-BY-4.0 署名完整保留。
2. **其他口径勘误**：
   - 开发审计 JSON 部分项显示 `shader=null` 系取值路径遗漏；独立 QA 已核实真实绑定的 `res://shaders/reef_foliage.gdshader`、`res://shaders/reef_brain_coral_a02.gdshader` 及激活 uniform。
   - 开发正文「锁死水线净空 `>=1.50 m`」不准确：独立全 8 角变换 AABB 实测最小距水线为脑珊瑚 `0.978 m`、盘珊瑚 `0.993 m`、海草中层 `1.308 m`、断崖巨藻 `1.371 m`（均安全淹没零出水，非统一 1.50 m 下限）。
   - 开发 `gates.json` 使用 7 项（`LA03-A01..A07`），独立 `gates.json` 已补齐 `A01..A08` 映射；11 项开发中间/失败样本经核验本地 `11/11` 全部存在。

---

## 2. QA-A｜实际挂载、全包络几何、珊瑚重叠与动态观感（`PARTIAL`）

独立 `tools/godot/life_art_03/qa_suite.gd` 使用真实第一人称 `player.camera`（诊断机位显式标注 `REAL_PLAYER_CAMERA_FIXED_DIAGNOSTIC`，详见 [flora-coral-geometry.json](flora-coral-geometry.json)）：

1. **实际绑定与保护**：
   - `A02SeagrassCore/Mid/Edge`（`72+78+56=206` 丛）绑定 `LA03_Seagrass_*`（`560/408/248 tris`，`hasVertexColors=true`，`reef_foliage.gdshader`，`la03_flora_mode=1.0`）；`G26 DropoffKelp`（9 株）绑定 `LA03_Kelp_GiantDropoff`（`2,088 tris`）；浅中水与流式海带绑定 `LA03_Kelp_Laminaria`（`580 tris`）；`A02BrainCoralBoulders`（8）与 `A02PlateCoralShelves`（10）绑定 `LA03_BrainCoral_DomeB` / `LA03_PlateCoral_Shelf`（`1,280 / 1,152 tris`，`reef_brain_coral_a02.gdshader`，`la03_coral_mode=1.0`，`cast_shadow=1`）。
   - TheRLab CC-BY-4.0 `G26 BranchingCorals`（12 株，`10,499 tris`，`reef_coral_g26.gdshader`）与 legacy 珊瑚 100% 保护未改动。
2. **全 8 角变换包络、5 点根部支撑与 4 采摘留白**：
   - 全部 206 海草、8 脑珊瑚、10 盘珊瑚、9 巨藻中心掩埋（`<-0.25 m`）与中心悬空（`>0.12 m`）均为 **`0`**；全 8 角包络水线净空均为正（最小 `0.978 m`），零出水。
   - **5 点边缘支撑局限（诚实记录）**：在陡崖与陡岩面，`r=0.28–0.45 m` 底座 4 向外缘存在高差 `>0.35 m`（脑珊瑚 `4/8`、盘珊瑚 `7/10`、海草 `28/206`、断崖巨藻 `9/9`），表明单中心射线贴地无法彻底消除陡坡边缘悬挑。
   - **4 处中央采摘留白**：`rootCentersInside = 0`（全部根中心严格位于留白外，`minTuftDist = 1.836–2.205 m`）；外摆半径 `+0.35 m` 处有 `1–6` 丛位于留白边沿轻触边界。
3. **珊瑚 3D AABB 重叠（独立证伪“完全解除穿刺”，登记非阻断 P2）**：
   - 全对 3D AABB 交叉检测显示 ON 仍有 **`20` 对珊瑚 AABB 重叠**（OFF 为 `22` 对），其中 **`brain_0_vs_plate_1` 仍重叠 `[1.030, 0.905, 1.438] m`**（虽较 OFF `[1.400, 0.375, 1.576] m` 有所分离，但未完全解除 3D 包络交叠）。
4. **实机观感与动态**：
   - 独立 15 s 动态与实拍确认海草根锁柔和摆动、巨藻主茎与气囊可见、脑珊瑚 2 m 格界横切消失；但近景仍可见脑珊瑚暗沟偏粗/对比偏硬、巨藻叶片折角偏陆生感及群落叠合，故 `ART_SAMPLE_GATE=PARTIAL`，人工美术签收保持 `NOT_RUN`。
   - 独立实拍与 15 s 动态：[qa-meadow-on.jpg](media/qa-meadow-on.jpg) · [qa-meadow-off.jpg](media/qa-meadow-off.jpg) · [qa-laminaria-on.jpg](media/qa-laminaria-on.jpg) · [qa-dropoff-on.jpg](media/qa-dropoff-on.jpg) · [qa-meadow-on-15s.mp4](media/qa-meadow-on-15s.mp4) · [qa-dropoff-kelp-on-15s.mp4](media/qa-dropoff-kelp-on-15s.mp4)。

---

## 3. QA-B｜可逆性、真实流式分块重挂与原生保护（`PASS_SCOPED`）

详见 [protection-rollback.json](protection-rollback.json)：
- **6 组回退矩阵（实际网格 + shader uniform 实查，全部 `exit=0 / errors=[]`）**：
  - `--no-life-art-03`：网格与 `la03_flora_mode/la03_coral_mode` 精确回退 `3215def3`（`0.0`），LA01/LA02 无损。
  - `--no-life-art-01`：`la01=0`，LA02/LA03 保持激活（`mode=1.0`）。
  - `--no-life-art-02`：`la02=false`，LA01(5)/LA03 保持激活（`mode=1.0`）。
  - `--no-sea-art-a02`：按历史入口链级联关闭 `g34c=false / a02=false / la01=0 / la02=false / la03=false`（零报错）。
  - `--no-la03-flora` / `--no-la03-coral`：诊断子开关独立切换对应网格与 uniform（另一侧保持 `1.0`）。
  - `--no-g34c-dive-journal`（旧入口）：LA01/02/03 全部关闭（`0.0`）。
- **原生玩法、隔离 `F5/F9` 与两类离返**：`qa_perf_meadow_on` 中 16/16 原生 checks、7/7 隔离 `F5/F9` 与水面/干岸显隐 + 离岸返区全通。
- **真实流式分块卸载重挂**：从浅礁移至镇区 `(-25, 8, -210)` 卸载浅礁分块后返回，`streamedTilesUpgraded` 由 `25 → 30`（`+5` 块新挂载流式分块经 `_on_stream_tile_mounted` 自动升级至 LA03）。
- **保护与工作区**：19 个真实存档路径前后逐字节一致；相对 `473df382` 的 `godot/`、资产与冻结剧本零差异；登记工作树 3 个，新增完整 worktree = `0`。

---

## 4. QA-C｜四窗正式 30 秒性能、460 帧周期长帧与资源归因（`PARTIAL`）

硬件/渲染：Apple M4 16GB · Godot 4.7.2 Metal Forward+ · `1920×1080` Medium FSR2 `0.77` · `60 cap / VSync` · `run_fullstack.sh --thermal-run`。四窗全部 **`gameExit=0 / stop=null / nominal / AC_FULL / groundingQueryDelta=0`**（窗内零诊断探针，详见 [performance-spikes.json](performance-spikes.json)）：

| 窗口（独立非对称路线） | 时长 / 帧数 | FPS (`N*1000/sum`) | P95 floor / NR (ms) | P99 (ms) | Max / `>33.3` / `>50` / `>100` ms | 移动 / 深度 | DC 峰/终 · Tris 峰/终 · VRAM · RSS峰 |
|---|---|---:|---:|---:|---:|---|---|
| **浅礁 ON** | `30.767 s / 1842` | **59.869** | `19.758 / 19.778` | `21.375` | `90.806` / 2 / 1 / 0 | `60.59 m` / `1.02–1.12 m` | `470/303` · `1.13M/877k` · `2958.0 MiB` · `1008.5 MiB` |
| **浅礁 OFF** | `30.783 s / 1846` | **59.968** | `19.711 / 19.735` | `21.428` | `35.167` / 1 / 0 / 0 | `60.73 m` / `1.02–1.12 m` | `463/293` · `1.16M/868k` · `2957.8 MiB` · `1029.3 MiB` |
| **断崖 ON** | `30.625 s / 1832` | **59.821** | `20.686 / 20.786` | `22.993` | `38.063` / 1 / 0 / 0 | `62.88 m` / `2.52–2.91 m` | `571/312` · `1.17M/571k` · `2959.5 MiB` · `989.1 MiB` |
| **断崖 OFF** | `30.769 s / 1846` | **59.996** | `20.907 / 20.917` | `23.062` | `35.273` / 1 / 0 / 0 | `62.98 m` / `2.52–2.93 m` | `525/198` · `1.18M/571k` · `2927.3 MiB` · `1300.9 MiB` |

1. **460 帧周期长帧定向归因**：
   - 开发 `native_meadow_on` 的 4 次 460 帧等间隔长帧（`429/889/1349/1809`：`111.6–130.9 ms`）与 OFF（`429/1809`：`43.5–48.4 ms`）经逐帧轨迹复算，**全部精准落在同一世界折返点 `feet ≈ [38.9–39.1, -1.48, 9.65–9.71]`**（每 3 航腿 ~7.7 s 循环一次）。
   - 独立 QA 采用 4 路点非对称路线后，**460 帧周期性完全消失**（ON `0` 帧 `>100 ms`，仅帧 394 单次 `90.806 ms` 与帧 1201 `34.088 ms`；OFF 同期帧 1201 `35.167 ms`；断崖 ON/OFF 均 `0` 帧 `>50 ms`）。
   - 诚实边界：虽排除了“LA03 固定周期定时器”，但受限于 Metal 4.7.2 GPU timer `NA`，尚未彻底隔离偶发 ON 尾帧（`90.8–130.9 ms`）高于 OFF（`35.2–48.4 ms`）的微观原因，故尾帧归因维持 `PARTIAL`，既有 `RENDER-JITTER-01 P0` 保持 `OPEN`。
2. **固定机位 ON vs OFF 资源归因（3 组严格同机位对照）**：
   - `meadow_coral`：**DC `240 → 240 (+0)`** · `Tris +5,288` · `VRAM +0.18 MiB` · `Res +2`
   - `laminaria_shallow`：**DC `372 → 370 (-2)`** · `Tris +5,664` · `VRAM +0.08 MiB` · `Res +2`
   - `dropoff_kelp`：**DC `479 → 477 (-2)`** · `Tris +4,232` · `VRAM +0.20 MiB` · `Res +2`
   - 证实开发报告的 `+38 DC / +32.20 MiB VRAM` 非 LA03 MultiMesh 或 `custom_aabb` 导致的常驻开销，而是路线终值相位与动态演员波动；长时热能效与资源常驻维持 `PARTIAL`（保留退出 `7 Texture RID / 5 ObjectDB` 告警及 2 份 QA 解析失败记录）。
   - 独立原生实拍：[qa-native-meadow.jpg](media/qa-native-meadow.jpg)。

---

## 5. 裁决与停止

- **无新增 P0 或当前阻断 P1**。`QA_STATUS=PARTIAL`、`ART_SAMPLE_GATE=PARTIAL`、`RESOURCE_RESIDENCE_GATE=PARTIAL`，建议 **`ENGINEERING_GATE=READY_TO_ADVANCE_RECOMMENDED`**（附 `LICENSES.md` 受控元数据补正待总控授权），**`PRODUCT_GATE=HOLD` / `PRODUCTION_GATE=HOLD`**，`LANCE_ART_SIGNOFF=NOT_RUN`。
- 保留全部历史债务与发行阻断（LA02 `OP-16` 陡崖垂向突跳 P2、`OP-12/13/14/15/16/17/25`、章鱼回栖、`RENDER-JITTER-01` P0、`ENG-12`、`SEA-01-LIFECYCLE-EQUIV`、`G30-GTM-COMMERCIAL-CAT-LICENSE` P0 等）。未启动 LA03-R01、OCEAN-ART、CAT-ART 或任何后续阶段。

---

## 6. 总控最终外审勘误与受控元数据补正（`TE-LIFE-ART-03-METADATA-CLOSURE` · 2026-12-16）

研发总控完成 `d4c5a182` 最终外审，裁决 `APPROVE_PARTIAL_CONDITIONAL`，授权仅执行元数据补正与口径勘误（零游戏运行、零重导、零生产逻辑改动；所有实机验证结论仍锚定受测生产源码 SHA `473df3822a494d2b8b3e25f64319b7d0c3b7fdf2`，不将本元数据提交冒充重测源码版本），详见 [metadata-closure-errata.json](metadata-closure-errata.json)：

1. **`godot/assets/reef/LICENSES.md` 已受控补正**：LA03 条目已更新为实际锁定 GLB `266,408 B / 260.16 KiB`（SHA-256 `36978ab73db4039d18cfa7f76dd8f9e01431eca500abf5016565c730a6d5a5d3`）与生成器 `29,980 B`（SHA-256 `e1ed6d864c34a8b89c5286017084aadd2e665f1a295f9c218fbea06bd0c2ead6`）；除 `LICENSES.md` 外，全部 Godot 运行时脚本、资产、场景、着色器及 Blender 生成器 Blob SHA 与 `473df382` 逐字节完全一致。
2. **总控终审四项口径勘误（保留全部开发与独立 QA 历史原件不篡改）**：
   - 独立草甸 ON 原始 `checks` 字典为 **`15/15`**（原报告误写 16/16），运行期植物物理查询零增量由 `la03WindowCounters.groundingQueryDelta = 0` 独立证明。
   - 流式分块升级累计计数 `streamedTilesUpgraded` 由 `25 → 30`，但逐分块检测计数（`tilesBeforeCount / tilesUnloadedWhenInTown / tilesRemountedWithLa03`）均为 `0`，故**完整逐分块重挂证据降级为 `PARTIAL`**。
   - 珊瑚 3D AABB 重叠（20 对）与 5 点外围地形高差（`>0.35 m`）属于**几何风险指标**，不等同于已证实的实际网格穿刺或悬空。
   - 固定机位资源成本结论（`DC -2..+0 / Tris +4,232..+5,664 / VRAM +0.08..+0.20 MiB`）**仅限受测 3 个固定机位与受测范围**。
