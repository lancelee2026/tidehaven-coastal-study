# TE-G25-SEA-LIFE-PRODUCTION · 海洋生命与水下自然观察一期交接（PF2.0 / L1）

> **PF2.0 状态总览**
> - `DEV_GATE`: **PASS**（4 类历史海洋生命全部实装、原生 M4 潜游观察与互动行为全通、15.72 s 短性能观察 `58.9 FPS / P95 20.47 ms`、三项回退与零存档污染合约全通）
> - `QA_LEVEL`: **L1**（内容生产默认档：不默认启动独立 QA，仅推一次许可过滤开发快照，待 ChatGPT 精简外审与负责人决定是否放行）
> - `QA_STATUS`: **DEFERRED_TO_MILESTONE**（未执行独立 QA，待里程碑集成或外审显式升级触发）
> - `ENGINEERING_GATE`: **READY_FOR_REVIEW**（等待 ChatGPT 精简外审；建议工程侧具备推进条件）
> - `PRODUCT_GATE`: **HOLD**（负责人主观音画与水下观感签收 `NOT_RUN`）
> - `PRODUCTION_GATE`: **HOLD**（等待 ChatGPT 精简外审与负责人最终裁决，禁止自动启动 G26 或切换默认世界）
> - `READY_FOR_REVIEW`: **true**
>
> **收口归档（2026-12-08）**：ChatGPT 精简外审建议推进，负责人已正式批准 G25 技术收口并授权从 `24372820c8d5ab52db785f756386d06987ed7da4`（公开快照 `543190c34e1b3897954732232c91d9681dcbe557`）进入 `TE-G26-REEF-HABITAT-PRODUCTION`。G25 独立 QA（含章鱼回栖完整循环复核）按 PF2.0 延期至 `SEA-01` 里程碑统一验收；负责人主观音画签收保持 `NOT_RUN`。

---

## 1. 基线与版本锚点

- **工作树**：`/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20`
- **分支**：`te-g25/sea-life-production`（基于冻结 G24 最终本地检查点 `8443e8c87bdccc2d0b501f49b915422c2e9e477b` / 公开快照 `d6bbbb3c623d2f6dce95182b695fd1dbf8794952`）
- **PF2.0 纯文档检查点**：`3547ace7917582c4f11de439a0f12a0cbdc43572`（`AGENTS.md` 正式合并 Production First 2.0，归档 G24 PARTIAL 收口与 G25 阶段令，零 `godot/` 代码改动）
- **CC0 资产提取检查点**：`8db7af1`（`tools/godot/g25/extract_bluetime_sea_life.py` + `godot/assets/reef/{sea_turtle_cc0.glb,turtle_albedo_cc0.webp,common_octopus_cc0.glb,eel_color_cc0.webp,eel_normal_cc0.webp,g25_sea_life_licenses.json}`）
- **最终被测生产源码 SHA**：`cf67c96282bbc1a12e3ed7907d1a928015a133d4`（含首轮自检视觉审查后的 4 项精修：海葵顶点色 sRGB→Linear 校准、章鱼静止腕端自然卷曲、花园鳗沙洞口轮廓强化、断崖海龟巡游深度上限收束）
- **最终本地 HEAD / 唯一公开快照 SHA**：见本次提交说明与交付摘要
- **历史事实源**：`lancelee2026/bluetime@72c124f6d396ff4caee53944c37db42bcc63d807`

---

## 2. 历史与本地资产盘点（复用优先 & 合规透明）

| 物种 | 本地原状态 (`HS09-TE-G20`) | 历史源状态 (`bluetime@72c124f6`) | 授权与来源 | 本轮落地资产 |
|---|---|---|---|---|
| **海龟 (Sea Turtle)** | `MISSING` | `EXISTING` (`assets.ts` `turtleArt` + `turtle.jpg` + `turtle-swim.ts`) | **CC0-1.0**（Grab3D Sea Turtle） | `sea_turtle_cc0.glb`（12,413 顶 / 11,839 面，提取时预完成 `restLift` 展平与 4 鳍权重烘焙入 `COLOR_0`，668 KiB）+ `turtle_albedo_cc0.webp`（1024×1024，313 KiB）+ `reef_turtle.gdshader` |
| **普通章鱼 (Common Octopus)** | `MISSING` | `EXISTING` (`octopus-asset.ts` + `OCTOPUS_ASSET.json` + `octopus.ts`) | **CC0-1.0**（Innerscene Common octopus，原件 SHA-256 `0a47e43b...`） | `common_octopus_cc0.glb`（`OctopusSkin` 3,852 顶 / 7,700 面 + `OctopusFeatures` 320 顶，8 腕权重与朝向烘焙入 `COLOR_0.a / UV / UV2`，280 KiB）+ `reef_octopus.gdshader`（原版 `chromatophores` 皮肤与伪装变色） |
| **泡尖海葵 (Bubble-tip Sea Anemone)** | `MISSING` | `EXISTING` (`anemones.ts`，项目原创程序几何) | **CC0-1.0**（项目原创程序几何） | 运行时在 `reef_g25_life.gd` 按原参数生成足盘、褶皱口盘与 5 环 89 根膨大泡尖触手（珊瑚粉 + 橄榄绿淡紫双配色 + Near/Far LOD）+ `reef_anemone.gdshader` |
| **斑点花园鳗 (Spotted Garden Eel)** | `MISSING` | `EXISTING` (`reef-discoveries.ts` + `make-eel-texture.py` + `eel-color/normal.jpg`) | **CC0-1.0**（项目原创程序几何与纹理） | 运行时生成弯曲鳗体与双层金虹膜/黑瞳孔独立眼睛（单 `MultiMeshInstance3D` 合批）+ `eel_color_cc0.webp`（13.4 KiB）+ `eel_normal_cc0.webp`（4.4 KiB）+ `reef_eel.gdshader` + `reef_burrow.gdshader` |

完整文件指纹与出处见 [`godot/assets/reef/g25_sea_life_licenses.json`](../godot/assets/reef/g25_sea_life_licenses.json)；离线提取脚本 [`tools/godot/g25/extract_bluetime_sea_life.py`](../tools/godot/g25/extract_bluetime_sea_life.py) 可完整复现。

---

## 3. 架构实现与开关边界

- **显式候选开关**：`--g25-sea-life`（挂载于 `--g24-coast-life` 链之上；移除 `--g25-sea-life` 干净回退 G24，逐级移除可干净回退 G23-R01 / G22 / G21 / G18；默认 G18 世界保持不变）。
- **改动面极小且模块解耦**：
  - 既有脚本仅增补极简开关与生命周期挂载：`godot/scripts/main.gd`（+7 行）、`godot/scripts/world_loader.gd`（+11 行），**未改写全局海床、公共渲染管线、存档 Schema 或既有动物/居民系统**。
  - 新增独立非持久模块 `godot/scripts/reef_g25_life.gd` + 声明式生态配置 `godot/assets/data/sea_life_g25.json` + 5 个轻量水下着色器（全部复用 `#include "res://shaders/reef_optics.gdshaderinc"` 继承水体透射与动态焦散 `wave-focus.webp`）。
- **四类纯观察、非持久物种落地（小屋近岸浅礁至礁缘可达带，`W.x ≈ 33..56, W.z ≈ 3..20`）**：
  1. **3 组本地礁岩簇**：复用 `CoastWorldStream.rock_profiles`（Poly Haven CC0 扫描轮廓）与 `stone_mat` 及层 3 碰撞，均避开既有浅礁采摘物（`37.6..42.3, 8.3..11.65`）`> 4 m`。
  2. **2 只巡游海龟**：`turtle_shallow_cruiser`（浅礁中层平滑 8 字滑翔）与 `turtle_dropoff_glider`（礁缘上壁巡游），GPU 驱动 4 鳍完整划水/滑行周期（`turtleCycle / turtleRouteTime`），严格保持床底与水面净空，近身时轻柔侧避潜水员。
  3. **2 只普通章鱼**：栖息于东侧与南侧礁岩掩体旁，完整实现 `resting → alert → retreating → sheltered → returning` 五态状态机、物理球探针无碰撞绕岩寻庇、实时视线遮蔽判定、呼吸/喷射压扁、8 腕流动尾流及变色伪装。
  4. **14 株泡尖海葵**：双配色分布于 3 组礁岩，运行时物理射线精确贴合岩面法线并微埋足盘（14/14 `rayGrounded`），支持 Near/Far 距离 LOD 与 GPU 水流摆动。
  5. **3 处斑点花园鳗群落（28 只）**：分布于浅礁开阔沙窝，配地形贴合沙洞口贴花与 GPU 水流摆动；潜水员接近时逐个缩回沙洞（`exposed: 1 → 0`，海床平面裁切无穿底），远离后渐进探出。
- **空间与离水运行预算**：室内、陆上高于水面 `1.15 m` 或离礁区 `> 102 m`（如盐风街镇区）自动挂起隐藏（`budgetActive = false`, `visibleInTree = false`），小屋与镇区零绘制增量；重返水下无重复生成。暂停菜单同步冻结模拟时间。

---

## 4. L1 最小原生自测结果（真实 Apple M4 Metal）

测试环境：macOS Apple M4 (Apple9) Metal Forward+，`1920x1080`，`medium`，`fsr2-77`，`--g12-space`，独立 `/tmp` 临时槽位，真实 Godot 键鼠事件注入（继承 `tools/godot/g20/qa.gd` 阻尼环视）。

1. **三项回退、预算与零存档污染合约**（`tools/godot/g25/fallback_isolation.gd`）：
   - `g25-save`：**PASS**（2 海龟 / 2 章鱼 / 14/14 射线接地海葵 / 28 花园鳗；室内与盐风街远距均挂起隐藏；返回水下恢复且零重复计数；保存 `townLayout = "g23-r01-v1"`，零 G25 持久化字段）。
   - `g24-fallback`（移除 `--g25-sea-life`）：**PASS**（`g25Enabled = false`, `seaLifeNull = true`, `coastLifePresent = true`，正常读取 G25 会话档）。
   - `g18-default`：**PASS**（`g25Enabled = false`, `g24Enabled = false`, `g20Coast = false`, `seaLifeNull = true`）。
2. **代表性原生潜游实操与 4 物种行为验证**（`tools/godot/g25/dev_verify.gd`，[`dev-verify-summary.json`](evidence/te-g25/dev-verify-summary.json)）：
   - 室内启动：`indoorStartupSuspended = true`（`visibleInTree = false`）。
   - 原生行走与下潜：小屋前门 → 露台 → 赶海滩 → 涉水下潜至浅礁，全程通过（`nativeWalkAndDiveEntry = true`, `underwaterActive = true`）。
   - **斑点花园鳗**：观察沙洞伸展摆动 → 近身触发缩洞（`everRetracted = 18`）→ 退开后渐进探出（`everReemerged = 18`）。
   - **泡尖海葵**：14/14 射线贴岩（`allRayGrounded = true`），近景切换高精度网格（`nearLod = 6..11`），双配色肉眼清晰可辨。
   - **普通章鱼**：两只章鱼均完整经历 `resting → alert → retreating → sheltered → returning` 五态循环（`visitedAlert/Retreating/Sheltered/Returning` 全部 `true`）。
   - **海龟**：划水周期推进（`cycle: 0.53 → 39.68`），床底净空 `1.52 m`、水面净空 `1.62 m`（均达标）。
   - **返岸与挂起**：原生游回浅滩并走上岸坡，`nativeReturnToShore = true`, `shoreDrySuspended = true`。
3. **开发期短性能观察（非正式 30 s QA 门禁）**：
   - 浅礁多物种同屏游动 `15.72 s`（纯 `process_frame` 采样，采样期间零截屏读回）：**`58.9 FPS` / `avg 16.97 ms` / `P95 20.47 ms` / `P99 23.13 ms` / `max 32.67 ms` / `926 drawn frames`**。
   - 原始帧时已压缩归档：[`dev-reef-short-frames.json.gz`](evidence/te-g25/dev-reef-short-frames.json.gz)。
4. **首轮视觉自查与定点修复记录（诚实保留）**：
   - 首次全流程自检后人工检查 4 张 1920×1080 原图，发现泡尖海葵顶点色因未做 sRGB→Linear 转换偏白、章鱼静止腕偏直、花园鳗沙洞口对比偏弱、断崖海龟随深床下潜至 `-19.58 m`。随后在 `cf67c962` 定点修复并完整重跑全部 L1 自测与视觉复查。

---

## 5. 代表性实机画面与动态短片

- 斑点花园鳗沙洞群落：[`01-garden-eels-exposed.jpg`](screenshots/te-g25/01-garden-eels-exposed.jpg)
- 泡尖海葵双配色贴岩近景：[`02-sea-anemones-reef.jpg`](screenshots/te-g25/02-sea-anemones-reef.jpg)
- 普通章鱼岩礁掩体（同框海龟与珊瑚粉海葵）：[`03-common-octopus-reef.jpg`](screenshots/te-g25/03-common-octopus-reef.jpg)
- 海龟浅礁滑翔与沙床投影（同框海月水母、海葵与泥蟹）：[`04-sea-turtle-glide.jpg`](screenshots/te-g25/04-sea-turtle-glide.jpg)
- 12 s 720p H.264 动态实录（海龟划水、海葵水流摆动、花园鳗摆动与接近缩洞，1.29 MiB）：[`sea-life-dynamic.mp4`](evidence/te-g25/sea-life-dynamic.mp4)

---

## 6. 继承证据、未测项与质量待办边界

- **继承有效证据**：G24 正式 3×30 s 性能（近岸步行 `59.70 FPS`、雨夜带猫自购投影灯 `51.95 FPS`、晴天驾船 `59.24 FPS`）、G24 双趟生命周期、G23-R01 S3 镇区通行、G22 航行与货仓、G21 泥蟹捕捞与手记均保持原检查点有效（G25 仅增开关态水下模块，室内与镇区零绘制增量）。
- **如实标记 `NOT_RUN`**：
  - 独立 QA（PF2.0 `L1` 默认 `DEFERRED_TO_MILESTONE`）
  - 正式 3×30 s QA 性能矩阵与两次完整离返内存压测（本轮仅含 15.72 s 浅礁短观察与合约级挂起/恢复）
  - 负责人实机主观音画与水下生态观感签收
  - Windows 运行态与原生 100% 渲染分辨率
- **保留历史待办**：`ENG-12`（退出残留告警）、`RENDER-JITTER-01`、`OUT-05`、`G24-COAST-LIFE-AV` 及未迁移历史海洋能力（海豚、鲸鱼、鱼群、水肺装备、沉船舱内、原渔获日志等）均原样保留于 `art/QUALITY_BACKLOG.md` 与 `docs/PRODUCT_ROADMAP.md`。

---

## 7. 本地试玩与回退命令

### 启用 G25 海洋生命一期（含 G24 自然海岸 + G23-R01 盐风街 + G22 小艇）
```bash
/Applications/Godot.app/Contents/MacOS/Godot \
  --path "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/godot" \
  --resolution 1920x1080 -- \
  --world town --quality medium --upsampling fsr2-77 --weather day \
  --g12-space --g20-coast --g22-boating --g23-town --g23-r01 \
  --g24-coast-life --g25-sea-life \
  --g10-qa-slot /tmp/playtest_g25.json
```
*(从海边小屋正门出门下坡至东侧赶海浅滩，涉水按 `Ctrl` 下潜并向东游约 25–40 m 即可依次观察斑点花园鳗沙窝、泡尖海葵礁岩、普通章鱼掩体及头顶滑翔的绿海龟。)*

### 干净回退至 G24 自然海岸（移除 `--g25-sea-life`）
```bash
/Applications/Godot.app/Contents/MacOS/Godot \
  --path "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/godot" \
  --resolution 1920x1080 -- \
  --world town --quality medium --upsampling fsr2-77 --weather day \
  --g12-space --g20-coast --g22-boating --g23-town --g23-r01 \
  --g24-coast-life \
  --g10-qa-slot /tmp/playtest_g24.json
```

### 干净回退至默认 G18 世界（不传候选开关）
```bash
/Applications/Godot.app/Contents/MacOS/Godot \
  --path "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/godot" \
  --resolution 1920x1080 -- \
  --world town --quality medium --upsampling fsr2-77 --weather day \
  --g10-qa-slot /tmp/playtest_g18.json
```
