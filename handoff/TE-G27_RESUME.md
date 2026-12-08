# TE-G27-DIVE-EXPERIENCE-PRODUCTION · 可选潜水体验、呼吸同步气泡与第一人称沉浸反馈交接（PF2.0 / L1）

> **PF2.0 状态总览（2026-12-08 负责人批准 G27 技术 PARTIAL 收口）**
> - `DEV_GATE`: **PASS**（可选水肺体验 `N` 与低遮挡可关闭面镜边 `Y`、共享 G21 真实呼吸音频信号触发 `bluetime@72c124f6` 物理气泡池、2 轮完整呼吸脉冲同步 + 呼气间歇回零 + 暂停冻结 + 返岸清理全通、短性能观察 `16.79 s / 953 实绘帧 / 56.8 FPS / P95 21.76 ms`、三项回退与零存档污染合约全通）
> - `QA_LEVEL`: **L1**（内容生产默认档：不默认启动独立 QA，仅推一次许可过滤开发快照）
> - `QA_STATUS`: **DEFERRED_TO_MILESTONE**（未运行独立 QA，与 G25/G26 一并延期至 `SEA-01` 里程碑 L3 集成验收）
> - `ENGINEERING_GATE`: **PARTIAL_CLOSED**（精简外审建议推进，负责人已批准 G27 技术 PARTIAL 收口并放行 G28）
> - `PRODUCT_GATE`: **HOLD**（负责人实机主观音画与水肺听感签收 `NOT_RUN`）
> - `PRODUCTION_GATE`: **HOLD**
> - `READY_FOR_REVIEW`: **true**

---

## 1. 基线与版本锚点

- **工作树**：`/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20`
- **分支**：`te-g27/dive-experience`（基于负责人批准 PARTIAL 收口的 G26 最终本地 HEAD `c490a1040e1158cf6480a575f646bec6f1e4a70e` / 公开快照 `2658237da54a43dd3196710286edcd1b20377131`）
- **文档与永久规范检查点**：`e74abfdac1c6298ada32bbf4a5746db7f6885096`（将**真实玩家相机视觉证据规则**增量写入 `AGENTS.md` PF2.0 节、归档 G27 执行令、记录 G26 PARTIAL 收口及外审 4 项 ART/ECO 观察项）
- **最终被测生产源码 SHA**：`5e2171c93ccd04126398f04df9ed1e702c28edfb`
- **最终本地 HEAD / 唯一公开快照 SHA**：本地 HEAD `fc28885854a1c72c43a56b6edd7e0a77b923b855` / 公开快照 `7fd9086c5f958d70a3a8e82136edf55beded9e73`（https://github.com/lancelee2026/tidehaven-coastal-study/commit/7fd9086c5f958d70a3a8e82136edf55beded9e73）
- **历史海洋事实源**：`lancelee2026/bluetime@72c124f6d396ff4caee53944c37db42bcc63d807`

---

## 2. Reuse First 资产与能力盘点

| 能力/资产 | 本地原状态 (`HS09-TE-G20`) | 历史源状态 (`bluetime@72c124f6`) | 授权与来源 | 本轮落地方式 |
|---|---|---|---|---|
| **水肺调节器真实呼吸录音 (`scuba_breath_01..04.mp3`) 与 `N` / `--scuba-audio` 节奏** | **`EXISTING`（G21 已落地）** | `EXISTING` (`dive-sound.ts` + `SCUBA_AUDIO.json`) | **CC0-1.0**（`timsc / Freesound 274491`） | **100% 复用本地 G21 音频与节奏**，不重复下载；仅在 `audio_environment.gd` 增加只读 `scuba_breath_started` 信号（+3 行），关闭 G27 时原行为零变化 |
| **呼吸同步物理水下气泡 (`DiverBubbles`)** | `MISSING` | **`EXISTING`** (`apps/blue-hour/studies/reef-canyon/surface-bubbles.ts`) | **CC0-1.0**（项目原创程序着色器与气泡脉冲算法） | 完整移植为固定容量 `420` 实例 `MultiMeshInstance3D` 单绘制池 + `reef_bubble_g27.gdshader`（Snell 折射全反射 `eta=1.333`、大泡扁球形谐波摆动、上方银光反射与太阳高光、近镜头淡出 `0.20..0.42 m` 与水面淡出） |
| **3D 气瓶/面镜/调节器实体模型** | `MISSING` | `MISSING`（`dive-controls.ts` 为移动端摇杆，`dive-entry.ts` 为入水按钮，`snorkel.ts` 为捕捞 HUD） | — | 如实记录缺失，不伪造资产、不强改第三人称；实现轻量项目原创低遮挡可关闭第一人称面镜边反馈（`dive_mask_rim_g27.gdshader`，>92% 中心视野无遮挡，按无冲突 `Y` 键随时开关） |

---

## 3. 生产切片实现与工程边界

- **显式候选开关**：`--g27-dive-experience`（挂载于 `--g26-reef-habitat` 之上；移除 `--g27-dive-experience` 干净回退 G26 与旧版 `N` / `--scuba-audio` 表现，默认 G18 不变）。
- **无压力、无氧气、无存档污染**：
  - 默认自由潜安静无气泡、无遮挡、无任何限制；按现有 `N` 键随时切换可选水肺感官体验；按无冲突 `Y` 键随时开关低遮挡面镜边框。
  - 零氧气倒计时、零窒息/减压惩罚、零强制商店购买、零新存档字段（复用既有 `audio_environment.gd` 持久化结构，面镜边为纯非持久状态）。
  - 零修改公共海洋/水下光学/海床 Shader、零修改玩家移动/物理/浮力/采集控制器。
- **核心新增与最小接线**：
  - 新增 [`godot/scripts/dive_experience_g27.gd`](../godot/scripts/dive_experience_g27.gd)、[`godot/shaders/reef_bubble_g27.gdshader`](../godot/shaders/reef_bubble_g27.gdshader)、[`godot/shaders/dive_mask_rim_g27.gdshader`](../godot/shaders/dive_mask_rim_g27.gdshader)。
  - 最小接线：`audio_environment.gd`（+3 行只读信号）、`world_loader.gd`（+6 行成员与退出清理）、`main.gd`（+22 行开关挂载、更新、暂停与 `N`/`Y` 提示）。
- **固定池与全生命周期预算**：固定 `420` 实例池（1 次绘制调用，零无上限节点）；切回自由潜立即停止生成新气泡，存量气泡在水中自然上浮消散；出水/陆地、离区及退出时立即清理，暂停（`Esc`）冻结模拟时钟，零残留。

---

## 4. L1 最小原生自测结果（真实 Apple M4 Metal · 真实 `player.camera`）

测试环境：macOS Apple M4 (Apple9) Metal Forward+，`1920x1080`，`medium`，`fsr2-77`，`--g12-space`，独立 `/tmp` 槽位，**100% 使用真实运行第一人称 `player.camera`**（挂接 `underwater_env`，零调试相机）。

1. **三项回退、生命周期与零存档污染合约**（[`fallback_isolation.gd`](../tools/godot/g27/fallback_isolation.gd)）：
   - `g27-save`：**PASS**（陆地 0 气泡且面镜隐藏；水下呼吸信号触发 152 活跃气泡 `<= 420` 池上限；面镜开关正常；出水上浮清零；`townLayout = "g23-r01-v1"` 零 G27 存档字段）。
   - `g26-fallback`（移除 `--g27-dive-experience`）：**PASS**（`g27Enabled = false`, `diveExperienceNull = true`, `reefHabitatPresent = true`，旧版 `audio_env.toggle_scuba_mode()` 正常，无缝读取 G27 存档）。
   - `g18-default`：**PASS**（默认 G18 完全隔离）。
2. **代表性原生键鼠潜游全流程**（[`dev_verify.gd`](../tools/godot/g27/dev_verify.gd)，[`dev-verify-summary.json`](evidence/te-g27/dev-verify-summary.json)）：
   - **安静自由潜基线**：下潜至浅礁后确认 `scubaMode = false`、`activeBubbles = 0`、`maskVisible = false`（[`01-freedive-calm-reef.jpg`](screenshots/te-g27/01-freedive-calm-reef.jpg)）。
   - **原生 `N` 开启水肺 + 2 轮完整呼吸同步脉冲**：`audioBreathsPlayed = 2`, `breathsSynced = 2`，第 1 轮呼气峰值 **`152` 气泡** → 呼气间歇自然回落至 **`0` 气泡** → 第 2 轮呼气峰值 **`137` 气泡**（`pulsedNotContinuous = true`，确认为离散呼吸脉冲而非连续烟柱！）；第 1 轮带低遮挡面镜边实拍 [`02-scuba-exhale-bubbles-mask.jpg`](screenshots/te-g27/02-scuba-exhale-bubbles-mask.jpg)。
   - **原生 `Y` 关闭面镜边**：第 2 轮呼吸期间面镜边完全关闭（`maskVisible = false`）而同步气泡照常上升（[`03-scuba-bubbles-mask-off.jpg`](screenshots/te-g27/03-scuba-bubbles-mask-off.jpg)）。
   - **暂停（`Esc`）与恢复冻结冒烟**：暂停期间 `paused = true` 且 `simTimeS` 纹丝不动（`delta < 0.001 s`），恢复后平滑继续。
   - **原生 `N` 切回自由潜并上浮返岸**：`scubaOffAfterToggle = true`、`nativeReturnToShore = true`、`shoreZeroBubbles = true`、`shoreMaskHidden = true`（[`04-surfaced-return-shore.jpg`](screenshots/te-g27/04-surfaced-return-shore.jpg)）。
3. **12 s 真实 `player.camera` 720p H.264 动态实录**：
   - [`dive-scuba-bubbles-dynamic.mp4`](evidence/te-g27/dive-scuba-bubbles-dynamic.mp4)（1280×720, 15 fps, 180 frames, 12.00 s, `1.08 MiB`）——纯画面实录（未录制/后期伪混音轨；人工听感保持 `NOT_RUN`）。
4. **开发期水下全生态+水肺气泡短性能观察（非正式 30 s QA 门禁）**：
   - 含 G24+G25+G26+G27 活跃气泡游览，按原始 [`dev-verify-summary.json`](evidence/te-g27/dev-verify-summary.json) 统计为 **`16.79 s / 953 实绘帧`（952 帧间隔样本；纯 `process_frame` 回调，采样期零截屏读回）**：**`56.8 FPS` / `P95 21.76 ms`**（位于 `>= 45 FPS` 与 `<= 23.012 ms` 警戒参考内；注：此处直接据 `dev-verify-summary.json` 纠正原摘要 `15.49 s` 笔误，未重新解包复算 gzip）。
   - 原始帧时已压缩归档：[`dev-dive-short-frames.json.gz`](evidence/te-g27/dev-dive-short-frames.json.gz)。

---

## 5. 继承证据、未测项与 SEA-01 衔接

- **继承有效证据**：G21 `scuba_breath_01..04.mp3` 音频管线与 14 s 混音证据、G26 浅礁栖息地与实采冠螺、G25 四物种行为、G24 正式 3×30 s 性能与双趟生命周期、G23-R01 通行、G22 航行与货仓均在其原检查点保持有效。
- **如实标记 `NOT_RUN`**：
  - 独立 QA（PF2.0 `L1` `DEFERRED_TO_MILESTONE`，与 G25/G26 一并延至 `SEA-01` 里程碑 L3 集成验收）
  - 正式 3×30 s QA 性能矩阵与双趟离返内存压测
  - 负责人实机主观音画与水肺听感签收（动态 MP4 仅含实机画面，未含原生录音轨）
  - Windows 运行态与原生 100% 分辨率

---

## 6. 本地试玩与回退命令

### 启用 G27 可选水肺体验与呼吸同步气泡（含 G26 浅礁 + G25 海洋生命 + G24 海岸 + G23-R01 + G22）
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
*(下海潜入浅礁后默认安静自由潜；按 `N` 开启/关闭水肺呼吸音与同步气泡——切回自由潜停止新气泡并令存量自然消散，出水立即清理；按 `Y` 开关低遮挡潜水镜边框，按 `Esc` 暂停同步冻结。)*

### 干净回退至 G26（移除 `--g27-dive-experience`）
```bash
D=$(mktemp -d /tmp/g26.XXXXXX)
/Applications/Godot.app/Contents/MacOS/Godot \
  --path "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/godot" \
  --resolution 1920x1080 -- \
  --world town --quality medium --upsampling fsr2-77 --weather day \
  --g12-space --g20-coast --g22-boating --g23-town --g23-r01 \
  --g24-coast-life --g25-sea-life --g26-reef-habitat \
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
