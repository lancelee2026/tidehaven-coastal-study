# TE-G26-REEF-HABITAT-PRODUCTION · 浅礁生态栖息地与海底景观一期交接（PF2.0 / L1）

> **PF2.0 状态总览**
> - `DEV_GATE`: **PASS**（5 分带连续浅礁栖息地、本地 CC0 珊瑚/海草/海带/鲱鱼复用 + 4 类 `bluetime@72c124f6` CC0 热带鱼与底栖生物落地、原生键鼠潜游与实采 `reef_canyon_conch_01` `0→1`、15 s 短观察 `56.7 FPS / P95 21.43 ms`、三项回退与零存档污染合约全通）
> - `QA_LEVEL`: **L1**（内容生产默认档：不默认启动独立 QA，仅推一次许可过滤开发快照，待 ChatGPT 精简外审与负责人裁决）
> - `QA_STATUS`: **DEFERRED_TO_MILESTONE**（未执行独立 QA，并入 `SEA-01` 里程碑 L3 集成验收或待外审显式升级）
> - `ENGINEERING_GATE`: **READY_FOR_REVIEW**（等待 ChatGPT 精简外审）
> - `PRODUCT_GATE`: **HOLD**（负责人实机主观音画与海底景观签收 `NOT_RUN`）
> - `PRODUCTION_GATE`: **HOLD**（等待精简外审与负责人最终裁决；禁止自动启动独立 QA 或 G27）
> - `READY_FOR_REVIEW`: **true**
>
> **收口归档（2026-12-08）**：ChatGPT 精简外审通过并记录 4 项后续 ART/ECO 观察项（脑珊瑚近景图集拼贴、海草片感、鱼群偏白与水下仰视水面帆船可见效果），负责人正式批准 **G26 技术 PARTIAL 收口**并授权从 `c490a1040e1158cf6480a575f646bec6f1e4a70e`（公开快照 `2658237da54a43dd3196710286edcd1b20377131`）进入 `TE-G27-DIVE-EXPERIENCE-PRODUCTION`。G25/G26 独立 QA 继续延期至 `SEA-01` 里程碑，负责人主观音画签收保持 `NOT_RUN`。

---

## 1. 基线与版本锚点

- **工作树**：`/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20`
- **分支**：`te-g26/reef-habitat`（基于负责人批准收口的 G25 最终本地 HEAD `24372820c8d5ab52db785f756386d06987ed7da4` / 公开快照 `543190c34e1b3897954732232c91d9681dcbe557`）
- **阶段文档与 CC0 资产提取检查点**：`cec5fcf`（归档 `docs/engine/TE-G26-REEF-HABITAT-PRODUCTION.md`、记录 G25 收口并提取 4 类 CC0-1.0 资产）
- **最终被测生产源码 SHA**：`85fc7d4cc9e116c650955c571fb98c7047443303`（含首轮第一人称视觉审查后的定点修复：蓝吊 RGBA 鳍透明通道保留与潜水员近身避让、小丑鱼构图与礁缘观景机位校准、脑珊瑚埋深校准）
- **最终本地 HEAD / 唯一公开快照 SHA**：见本次提交说明与交付摘要
- **历史事实源**：`lancelee2026/bluetime@72c124f6d396ff4caee53944c37db42bcc63d807`

---

## 2. Reuse First 资产盘点（本地复用优先 + 许可核实）

| 资产类别 | 本地原状态 (`HS09-TE-G20`) | 历史源状态 (`bluetime@72c124f6`) | 授权与出处 | 本轮复用/落地方式 |
|---|---|---|---|---|
| **鹿角珊瑚 & 脑珊瑚 (`branching` / `massive`)** | **`EXISTING`（本地未在 G20 启用）** | `EXISTING` | **CC0-1.0**（Smithsonian Open Access NMNH `Acropora secale` / `Goniastrea favulus`） | 直接复用本地 `reef-canyon-ecology.glb` + `branching-color.webp` / `massive-color.webp`（0 新增字节），22 株 `MultiMesh` 批量射线贴岩 |
| **海草带 & 礁缘海带 (`seagrass` / `kelp`)** | **`EXISTING`** | `EXISTING` | **CC0-1.0**（项目原创程序几何 + `living-tissue-atlas.jpg`） | 直接复用本地 `reef-canyon-ecology.glb` + `reef_foliage.gdshader`（0 新增字节），14 处边界过渡海草 + 9 株礁缘断崖海带 |
| **太平洋鲱鱼群 (`pacific-herring.glb`)** | **`EXISTING`（G15 仅 1 处）** | `EXISTING` | **CC0-1.0**（`ffish.asia` *Clupea pallasii*） | 保留既有 `reef_life.gd` 沙道鱼群，复用于礁缘断崖新增 12 条银光诱饵鱼群（0 新增字节，保留双形态键摆尾） |
| **礁岩轮廓 (`reef-profiles.bin`)** | **`EXISTING`** | `EXISTING` | **CC0-1.0**（Poly Haven Coast Land Rocks 02） | 直接复用 `CoastWorldStream.rock_profiles` + `stone_mat` 构筑 6 组共 12 块阶梯礁台与断崖礁缘 |
| **蓝吊热带鱼 (*Paracanthurus hepatus*)** | `MISSING` | `EXISTING` (`audited-models.ts` + `tang-color.png`) | **CC0-1.0**（World Fish by CodePawl / `@nachat_dayo`） | 提取 `blue_tang_cc0.glb`（126 KiB）+ RGBA `tang_albedo_cc0.webp`（保留透明鳍），2 群共 21 条 GPU 摆尾巡游 + 轻柔避让潜水员 |
| **小丑鱼 (Clownfish)** | `MISSING` | `EXISTING` (`assets.ts` `fishArt` + `fish.jpg`) | **CC0-1.0**（Grab3D Clownfish） | 提取 `clownfish_cc0.glb`（441 KiB）+ `clownfish_albedo_cc0.webp`，2 处共 6 条共生盘旋于 G25 泡尖海葵冠部上方 |
| **砂海星 (*Astropecten scoparius*)** | `MISSING` | `EXISTING` (`audited-models.ts` + `star-color.jpg`) | **CC0-1.0**（`ffish.asia / floraZia.com`） | 提取 `sand_star_cc0.glb`（325 KiB）+ `star_albedo_cc0.webp`，4 只贴床法线散落于开阔沙床过渡带 |
| **铅笔海胆 (*Heterocentrotus mamillatus*)** | `MISSING` | `EXISTING` (`audited-models.ts` + `urchin-color.jpg`) | **CC0-1.0**（Emily Hauf / Paleontological Research Institution） | 提取 `pencil_urchin_cc0.glb`（394 KiB）+ `urchin_albedo_cc0.webp`，8 只物理射线贴合礁岩缝隙 |

完整 SHA-256 指纹与出处清单见 [`godot/assets/reef/g26_reef_habitat_licenses.json`](../godot/assets/reef/g26_reef_habitat_licenses.json)；离线提取脚本 [`tools/godot/g26/extract_bluetime_habitat_assets.py`](../tools/godot/g26/extract_bluetime_habitat_assets.py) 可完整复现。

---

## 3. 五分带浅礁栖息地组织与景观品质改善

- **显式候选开关**：`--g26-reef-habitat`（挂载于 `--g25-sea-life` 之上；移除 `--g26-reef-habitat` 干净恢复 G25，逐级移除可干净回退至默认 G18）。
- **改动面极小且无引擎重写**：仅在 `world_loader.gd`（+11 行）与 `main.gd`（+7 行）接入非持久模块 [`reef_g26_habitat.gd`](../godot/scripts/reef_g26_habitat.gd) 及配置 [`reef_habitat_g26.json`](../godot/assets/data/reef_habitat_g26.json)，新增 2 个水下着色器（[`reef_coral_g26.gdshader`](../godot/shaders/reef_coral_g26.gdshader)、[`reef_fish_g26.gdshader`](../godot/shaders/reef_fish_g26.gdshader)，复用 `reef_optics.gdshaderinc`），并在 `reef_anemone.gdshader` 增加默认 `0.0` 的 `organic_polish` 局部开关（关闭 G26 时零影响）。
- **5 分带连续水下探索层次（小屋东侧浅滩 `W.x ≈ 26..55, W.z ≈ 2..20`）**：
  1. **入口沙床与海草边界带（`x=26..34`）**：保留大面积开阔波纹白沙负空间，西侧与南侧礁肩配过渡海草与砂海星，为 G25 花园鳗沙窝留白。
  2. **北侧珊瑚与海葵阶梯台（`x=32..39, z=2..7`）**：强化礁岩层次，附着 Smithsonian 鹿角/脑珊瑚、铅笔海胆、哑光质感泡尖海葵及上方共生盘旋的橙白小丑鱼。
  3. **中央浅礁采摘留白区（`x=37..43, z=7.5..12.5`）**：严格避让 4 处既有浅礁采摘物（冠螺、扇贝、刺参）与 G21 泥蟹活动面；中层水柱有 10 条蓝吊热带鱼群与 G25 绿海龟穿行。
  4. **东侧章鱼掩体与南侧珊瑚园（`x=42..49, z=5..19`）**：围绕 G25 两处章鱼掩体布置珊瑚与海胆，保留 `>= 3 m` 避让/逃逸通道。
  5. **礁缘断崖观景带（`x=49..55, z=3..21`）**：3 组珊瑚冠顶石灰岩礁缘俯瞰深蓝断崖（`-3.5 m → -16 m`），断崖壁面生长 9 株摇曳海带，11 条蓝吊与 12 条银光太平洋鲱鱼在深蓝水幕前巡游。
- **代表性景观品质核查结论（Section 3C）**：
  - **浅礁色调发白根因澄清**：G25 开发抓图曾使用临时 `Camera3D`，未挂接 `reef_water.gd` 仅施加于 `player.camera` 的 `underwater_env` 蓝绿深水雾，导致远景显得发白。本轮全部改用**真实第一人称 `player.camera`** 实拍，在零改写全局水下光学的前提下，已呈现清晰的深青绿纵深水体、水底焦散与前景/中景/断崖深渊层次。
  - **海葵塑料感改善**：通过 G26 局部 `organic_polish = 1.0` 增加触手微斑纹、提高丝绒哑光粗糙度（`0.86 → 0.64`）并降低高光（`0.30 → 0.16`），实机近景已明显去塑料感。
  - **诚实保留的 P2 视觉余项**：脑珊瑚 `massive-color.webp` 在近距离断崖视角可见原图集接缝，归入 `art/QUALITY_BACKLOG.md` `G26-REEF-HABITAT-AV`，留待集中 ART 批次处理，未私自修改公共海床或全局色板。

---

## 4. L1 最小原生自测结果（真实 Apple M4 Metal）

测试环境：macOS Apple M4 (Apple9) Metal Forward+，`1920x1080`，`medium`，`fsr2-77`，`--g12-space`，独立 `/tmp` 槽位，真实 Godot 键鼠注入与第一人称 `player.camera` 实拍。

1. **三项回退、预算与零存档污染合约**（[`fallback_isolation.gd`](../tools/godot/g26/fallback_isolation.gd)）：
   - `g26-save`：**PASS**（12 礁台岩 / 22/22 射线贴岩珊瑚 / 14 过渡海草 / 9 断崖海带 / 4 砂海星 / 8/8 射线贴岩海胆 / 39 鱼；室内与盐风街远距自动挂起隐藏；返回水下恢复；`townLayout = "g23-r01-v1"`，零 G26 持久化字段）。
   - `g25-fallback`（移除 `--g26-reef-habitat`）：**PASS**（`g26Enabled = false`, `reefHabitatNull = true`, `seaLifePresent = true`, `anemoneOrganicPolish = null`，正常读取 G26 会话档）。
   - `g18-default`：**PASS**（默认 G18 完全隔离）。
2. **代表性原生潜游、既有采摘实操与 5 张真实第一人称实拍**（[`dev_verify.gd`](../tools/godot/g26/dev_verify.gd)，[`dev-verify-summary.json`](evidence/te-g26/dev-verify-summary.json)）：
   - 室内启动挂起（`indoorStartupSuspended = true`）→ 原生走出前门→浅滩下潜（`underwaterEnvActive = true`）→ 连续游历 5 个浅礁分带 → 瞄准既有 `reef_canyon_conch_01` 按原生 `E` 实采成功（`conch: 0 → 1`）→ 原生游回上岸挂起（`shoreDrySuspended = true`）。
   - 5 张真实第一人称 1920×1080 JPEG：
     - 入口浅礁全景与沙床留白：[`01-reef-entry-overview.jpg`](screenshots/te-g26/01-reef-entry-overview.jpg)
     - 北侧珊瑚、哑光海葵与铅笔海胆近景：[`02-north-coral-anemone-clownfish.jpg`](screenshots/te-g26/02-north-coral-anemone-clownfish.jpg)
     - 中央采摘留白区（实采冠螺 + 蓝吊 + 鲱鱼 + 海龟 + 泥蟹）：[`03-central-lagoon-foraging-tangs.jpg`](screenshots/te-g26/03-central-lagoon-foraging-tangs.jpg)
     - 礁缘断崖深蓝深渊观景：[`04-reef-dropoff-overlook.jpg`](screenshots/te-g26/04-reef-dropoff-overlook.jpg)
     - 南北浅礁前中远层次与海带框架：[`05-reef-sanctuary-layers.jpg`](screenshots/te-g26/05-reef-sanctuary-layers.jpg)
3. **开发期 15 s 水下短性能观察（非正式 30 s QA 门禁）**：
   - 多分带满载潜游 `15.72 s`（纯 `process_frame` 回调，零截屏读回）：**`56.7 FPS` / `avg 17.64 ms` / `P95 21.43 ms` / `P99 24.19 ms`**（位于 `>= 45 FPS` 与 `<= 23.012 ms` 警戒线内）。
   - 原始帧时已压缩归档：[`dev-reef-habitat-short-frames.json.gz`](evidence/te-g26/dev-reef-habitat-short-frames.json.gz)。

---

## 5. 继承证据、未测项与 SEA-01 里程碑衔接

- **继承有效证据**：G25 4 物种行为自测、G24 正式 3×30 s 性能与双趟生命周期、G23-R01 S3 镇区通行、G22 航行与货仓、G21 泥蟹捕捞与手记保持其原检查点有效（G26 不改动室内、镇区、船只、存档与交易契约）。
- **如实标记 `NOT_RUN`**：
  - 独立 QA（PF2.0 `L1` `DEFERRED_TO_MILESTONE`，含 G25 章鱼返回 `resting` 完整循环复核，统一并入 `SEA-01` 里程碑 L3 集成验收）
  - 正式 3×30 s QA 性能矩阵与双趟离返内存压测
  - 负责人实机主观音画与海底景观签收
  - Windows 运行态与原生 100% 分辨率

---

## 6. 本地试玩与回退命令

### 启用 G26 浅礁生态栖息地一期（含 G25 海洋生命 + G24 自然海岸 + G23-R01 + G22）
```bash
/Applications/Godot.app/Contents/MacOS/Godot \
  --path "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/godot" \
  --resolution 1920x1080 -- \
  --world town --quality medium --upsampling fsr2-77 --weather day \
  --g12-space --g20-coast --g22-boating --g23-town --g23-r01 \
  --g24-coast-life --g25-sea-life --g26-reef-habitat \
  --g10-qa-slot /tmp/playtest_g26.json
```

### 干净回退至 G25（移除 `--g26-reef-habitat`）
```bash
/Applications/Godot.app/Contents/MacOS/Godot \
  --path "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/godot" \
  --resolution 1920x1080 -- \
  --world town --quality medium --upsampling fsr2-77 --weather day \
  --g12-space --g20-coast --g22-boating --g23-town --g23-r01 \
  --g24-coast-life --g25-sea-life \
  --g10-qa-slot /tmp/playtest_g25.json
```

### 干净回退至默认 G18（不传候选开关）
```bash
/Applications/Godot.app/Contents/MacOS/Godot \
  --path "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/godot" \
  --resolution 1920x1080 -- \
  --world town --quality medium --upsampling fsr2-77 --weather day \
  --g10-qa-slot /tmp/playtest_g18.json
```
