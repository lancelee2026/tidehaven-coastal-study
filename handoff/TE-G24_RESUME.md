# TE-G24-COAST-LIFE · 自然海岸生活一期

**开发交付状态：READY_FOR_QA · PRODUCTION_GATE: HOLD · 等待 ChatGPT 开发预审。**

负责人已正式批准 G23-R01 S3 技术收口及现行家镇空间布局，并批准启动 `TE-G24-COAST-LIFE`（人工音画及 Windows 等未测项继续如实保留 `NOT_RUN`）。本轮严格沿用冻结基线，不扩建小镇、不改默认世界、不重做公共海床或全局渲染。

## 1. 基线与检查点

- **工作树**：`/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20`
- **当前分支**：`te-g24/coast-life`（自冻结的 `te-g23/town-production` 最终 QA 检查点 `fd8416a63152e620b67f4a2df575083903ff356c` 切出）
- **G23 冻结基线**：生产源码 `b929db8b619287442f7e6bb0f175aa89d54b4e18` · 本地 HEAD `fd8416a63152e620b67f4a2df575083903ff356c` · [G23 第二次公开快照](https://github.com/lancelee2026/tidehaven-coastal-study/commit/fa52b8549d4854ed6977207356b6b42cb44fa722)
- **G24 实际开发生产源码 SHA**：`377f4ffb7dd5d0f7277a7dc545f3485be2389a77`
- **最终本地 HEAD**：见第一次许可过滤公开快照提交说明
- **阶段执行令与点火词**：[TE-G24-COAST-LIFE.md](../docs/engine/TE-G24-COAST-LIFE.md) · [TE-G24-IGNITION.md](../docs/engine/TE-G24-IGNITION.md)

## 2. Reuse First 历史源与本地资产核查

| 资产 / 能力 | 状态 | 事实来源 / 提交 | 许可 | G24 复用与处理决策 |
| --- | --- | --- | --- | --- |
| 海岸五波海面与岸线泡沫 Shader (`coastal_ocean.gdshader`) | `EXISTING` | `HS09-TE-G20` (`b929db8b`, 继承 A7/A8/G03) | 项目原创 | 保留全局海面与色彩不变；新增默认关闭的 `g24_surf_enabled` 与 `g24_cove_bounds` 局部参数，仅在 `--g24-coast-life` 下为可达近岸增加多波组涨落/破碎/回流泡沫节奏 |
| 真实海浪涌动录音 (`recordedSwell`) | `EXISTING`（历史事实源） | `bluetime@72c124f6` `surface-recordings.ts`（Freesound #578524, `SamsterBirdies`） | `CC0-1.0` | 由 `tools/godot/g24/extract_bluetime_coast_audio.py` 提取为 `godot/assets/audio/coast_swell_cc0.mp3`（106.8 KiB / 26.6 s），接入 `AmbienceOutdoor` 沿近岸样条动态追踪玩家 |
| 真实海鸥鸣叫录音 (`recordedGulls`) | `EXISTING`（历史事实源） | `bluetime@72c124f6` `surface-recordings.ts`（Freesound #798340, `AlienXXX`） | `CC0-1.0` | 同脚本提取为 `godot/assets/audio/coast_gulls_cc0.mp3`（40.4 KiB / 10.0 s），由活动盘旋海鸥 3D 位置低频随机触发，走 `AmbienceOutdoor` 自动继承室内低通/水下/暂停衰减 |
| 小屋环境音控制器 (`audio_environment.gd` 与 `ocean_surf.wav` 等) | `EXISTING` | `HS09-TE-G20` (`b929db8b`) | `CC0-1.0` | 全部旧入口保持原样；G24 新增音源统一接入 `AmbienceOutdoor` 总线并在 `main.gd` 暂停与退出链同步启停 |
| 海岸扫描礁石与草簇 (`g11a-coast-scans.glb`、`shared_cove_grass`) | `EXISTING` | `HS09-TE-G20` (`b929db8b`, Poly Haven CC0 + A8/G11-A) | `CC0-1.0` / 项目 | S1 复用 7 处实测接地扫描岸岩（带地形碰撞）与 13 处上滩草簇，严控小屋海窗视域、赶海点与原泊位净空 |
| 海鸟 3D 模型与飞行动画 | `MISSING` | 核查 `bluetime@72c124f6`、`tidehaven@95d766b` 与本地工作树均无现成海鸟模型 | — | 用 `tools/godot/g24/build_seabird_gull_glb.py` 在 Blender 制作项目原创 CC0 关节海鸥 `godot/assets/glb/seabird_gull.glb`（1,056 三角面 / 46 KiB，6 关节含双段翼/头/尾），独立登记许可清单 |
| G20/G20.1 权威海岸高程与分块预算 (`coast_world_stream.gd`) | `EXISTING` | `HS09-TE-G20` (`b929db8b`) | 项目原创 | 全局海床算法与高程零改动；仅查询 `sample_bed_height` 用于岸岩接地与海鸥防穿地净空 |

许可清单：[g24_coast_audio_licenses.json](../godot/assets/audio/g24_coast_audio_licenses.json) · [seabird_gull_license.json](../godot/assets/glb/seabird_gull_license.json)

## 3. S1–S3 生产切片实现

- **显式候选入口与隔离（COAST-04）**：新增 `--g24-coast-life`（挂载于 `--g23-r01` 候选链之上），由独立模块 [coast_life.gd](../godot/scripts/coast_life.gd) 与数据配置 [coast_life_g24.json](../godot/assets/data/coast_life_g24.json) 驱动。全部海岸增量实体为非持久程序化装配，不向存档写入任何 G24 字段（保持 `g23-r01-v1`）；移除 `--g24-coast-life` 即干净回退 G23-R01，默认 G18 不切换。
- **S1 局部自然岸线**：基于 [S1 实测岸线高程](evidence/te-g24/s1-shore-survey.json) 在南湾礁肩与北侧滩背补充 7 处真实接地扫描岸岩（带静态地形碰撞，并在首轮实景审查中修正北侧台岩坡面悬挑，提高埋深贴平沙滩）与 13 处上滩草簇；保留小屋海窗开阔视野、12 处赶海拾取与原栈桥泊位。
- **S2 海鸟一期**：装配 4 只盘旋海鸥（南湾、近海湾、码头湾、外海，椭圆/8 字航线，节奏振翅+M 形滑翔+转弯倾侧，强制地面/屋顶/相机净空，关闭投影以零增量阴影开销）及 1 只南湾礁石栖息海鸥（收翼静息并自然转头张望，玩家走近 `<5.5 m` 自然惊飞盘旋并在远离后回落）。雨夜自动归巢隐藏并静音；离岸 `>106 m`（如进镇）自动挂起隐藏并停音，返回 `<92 m` 恢复。
- **S3 局部浪花与海岸声**：`coastal_ocean.gdshader` 新增默认关闭的近岸浪花节律，在近岸浅水区以双周期波组包络驱动真实随时间变化的破浪白沫与沙滩回流丝网，不改变远海配色、船体干舱裁切与水下光学；`CoastNearshoreSwell3D` 沿 9 点近岸样条追踪玩家位置播放 CC0 实录海浪，自动受距离衰减、晴/阴/雨夜天气增益、室内低通、水下与暂停控制。

## 4. 开发最小原生验证（DEV_GATE）

原生环境：Apple M4 / Metal Forward+ / G12-A / Medium / FSR2 0.77 / 1920×1080，独立 `/tmp` 隔离槽，原生键鼠输入注入沿用 `tools/godot/g20/qa.gd` 阻尼瞄准。

| 门禁 | 开发实测结果 | 原始证据 |
| --- | --- | --- |
| COAST-01（路径、窗景与岸线） | **PASS（开发）**。原生键鼠从小屋室内→前门→露台→石阶→赶海沙滩→礁石点→沿 `coast_walk`/`wharf_ramp` 至东栈桥原泊位（距船体 `2.88 m`）→返屋全路点通过（0 失败、0 引擎报错）；12/12 赶海点完整，窗景自然开阔。保留首轮脚本直爬陡坡失败记录。 | [开发原生往返](evidence/te-g24/dev-native-route.json) · [保留首轮越坡失败](evidence/te-g24/first-route-cliff-attempt.json) · [窗景](screenshots/te-g24/01-cottage-window-seabirds.jpg) · [露台](screenshots/te-g24/02-porch-to-cove.jpg) |
| COAST-02（海鸟活动与预算） | **PASS（开发工程态）**。5/5 海鸥装配并活动（盘旋实测位移 `25.7 m`，栖岩海鸥走近实测惊飞 `mode: fleeing`，实测触发 CC0 海鸥叫声 `gullCallsPlayed: 1`）；原生 `R` 切雨夜 `seabirdsVisible: 0` 且停音，切回晴天恢复 `5`；原生 `Esc` 暂停/恢复正常；无头远距预算进镇 `budgetActive: false / farBirdsVisible: 0 / farSwellPlaying: false`。主观自然度待负责人签收。 | [开发原生往返](evidence/te-g24/dev-native-route.json) · [回退与远距预算](evidence/te-g24/fallback-and-budget.json) · [沙滩与海鸥](screenshots/te-g24/03-cove-surf-and-gulls.jpg) |
| COAST-03（动态浪花与声音） | **PASS（开发工程态）**。同机位间隔 3.5 s 海岸实机像素均值变化 `0.0655`（非静态贴图），附 80 帧编码的 720p 实机动态短片；室内低通 `2718 Hz` → 室外 `18000 Hz`，近岸 CC0 涌浪 `swellAudioPlaying: true` 且随玩家沿岸线追踪；晴天与雨夜色彩及雨线对比正常。人工听感与美学待负责人签收。 | [720p 动态短片](evidence/te-g24/coast-dynamic.mp4) · [雨夜岸线](screenshots/te-g24/04-cove-rain-night.jpg) |
| COAST-04（回退与存档隔离） | **PASS（开发）**。G24 写档不含任何 G24 字段（保持 `g23-r01-v1`）；移除 `--g24-coast-life` 后在 G23-R01 干净读取该档且 `coast_life == null / g24_surf_enabled == false`；默认 G18 零污染。 | [回退与远距预算](evidence/te-g24/fallback-and-budget.json) |
| COAST-05（短性能观察） | **开发短观察 PASS；正式 3×30 s 与两次离返生命周期 NOT_RUN（留独立 QA）**。近岸原生步行短观察 `13.046 s / 777 实绘帧 / 59.56 FPS / P95 21.9 ms`。退出仍复见既有 Metal `7 Texture RID`（归 `ENG-12`）。 | [短观察原始帧](evidence/te-g24/dev-coast-short-frames.json.gz) |

## 5. 本地试玩、逐级回退与复现命令

```bash
cd "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20"
G=/Applications/Godot.app/Contents/MacOS/Godot
QA=$(mktemp -d /tmp/tidehaven-g24.XXXXXX)
"$G" --path godot --log-file "$QA/engine.log" --resolution 1920x1080 -- \
  --world town --g20-coast --g22-boating --g23-town --g23-r01 --g24-coast-life \
  --g12-space --quality medium --upsampling fsr2-77 --g10-qa-slot "$QA/slot.json"
```

- **逐级回退（每次使用新 `/tmp` 槽）**：移除 `--g24-coast-life` 回退 G23-R01 → 再移除 `--g23-r01` 回退 G23 v3 → 移除 `--g23-town` 回退 G22 → 移除 `--g22-boating` 回退 G21 → 移除 `--g20-coast` 回到默认 G18。
- **开发原生验证脚本**：`tools/godot/g24/development_route.gd`（实机键鼠往返）与 `tools/godot/g24/fallback_isolation.gd`（无头回退与远距预算合约）。

## 6. 交付边界与停止声明

- 正式三段 30 秒性能窗口、两次离开海岸再返回资源生命周期、受影响镇区短观察与跨入口完整复核留待独立 QA（需 ChatGPT 开发预审批准后由全新独立会话执行）。
- 负责人主观产品/音画/自然度签收、Windows 与原生分辨率保持 **NOT_RUN**。
- 停止开发，等待 ChatGPT 开发预审；不自动启动独立 QA、不切换默认世界、不启动下一阶段。
