# TE-G30 · ASSET-INTEGRATION — 成熟猫咪资产适配与本地试用集成（Track A + Track B 完成）

- **日期**：2026-12-10 · **分支**：`te-g30/cat-companion` · **工作树**：`/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20`
- **锁定生产源码 SHA**：`0c4d2f005d22b3288d5590597b3dc5b2a1e789bc`（继承 Track A `ac3fbd81` / `802b94f8`；仅增自主舔毛/挠痒、PBR 粗糙度校准、确定性 Blender 转换脚本 `tools/blender/build_g30_cat_simple_glb.py` 及 `.gitignore` 试用资产隔离）
- **资产许可状态与不可跳过 GTM 门禁**：
  - **`LICENSE_STATUS`**：**`AUTHORIZED_TRIAL`**（负责人已取得原作者本地开发试用许可，**严禁标为正式商业授权**）。
  - **不可跳过 GTM 发行门禁（`G30-GTM-COMMERCIAL-CAT-LICENSE`）**：**在任何公开分发或 GTM 之前，必须购买官方正式商业许可、从官方渠道重新下载原始资产、核对版本与动画兼容性、通过 `build_g30_cat_simple_glb.py` 重新导入并完成必要回归验证**。
  - **公开隔离**：`godot/assets/glb/cat_g30_sleep_local.glb`（`7.55 MiB`，50 骨、6,231 顶 / 5,783 面、43 条精选 `_IP` 动作、自然棕灰狸花 `Albedo_6`）与本地试用实拍/录像 `handoff/g30_trial_evidence/` 均已加入 `.gitignore`，严禁推送至公开 GitHub 或上传至 AI 服务。

## Track B 实机验证汇总（锁定源码 `0c4d2f00`，`SRC_DIFF_LINES = 0`）

1. **真实 `player.camera` 动作链与闭眼实测（`tb-showcase`，12/12 PASS）**：
   - 完整实测动画链：`CatSimple_Idle_3` → `Walk_F_IP` → `Sit_start` → `Sit_loop_2` → `Caress_sit`（坐姿原地抚摸）→ `Scratching`（自主梳理动作）→ `Trans_Sit_LieBelly` → `Lie_belly_loop_1` → `Caress_lie`（卧姿抚摸）→ `Lie_belly_sleep_start` → **`Lie_belly_sleep`（`eyelid.L/R` 相对静息实测旋转 `-52.1°` 闭合）** → `Lie_belly_sleep_end` → `Lie_belly_end` → `Idle_5`（眼睑回 `0.0°` 睁开）；过渡中途打断（`Lie_side_start → Lie_side_sleep_start → Lie_side_end → Idle_5`）安全收尾无卡死；睡眠中轻抚触发 `OK_SLEEP_PURR` 不强行惊醒；真实睡眠稳定态原生 `KEY_F5` 落盘（`state="sleep"`, `sideLying=true`, `petAcceptedCount=3`）。
   - 本地试用媒资（`handoff/g30_trial_evidence/`，未推送公开仓）：5 张真实 `player.camera` 静帧 + `12.55 s` 真实 Master 音轨短片 `g30_track_b_cat_simple_demo.mp4`（`952 KiB`，`mean_volume = -30.1 dB`, `max_volume = -12.5 dB`）。
2. **跨进程真实睡眠 `F9` 恢复（`tb-sleep-restore`，PASS）**：新 OS 进程 `--g30-cat-companion` 原生 `KEY_F9` 精确恢复至 `state="sleep"`、`currentAnim="CatSimple_Lie_side_sleep"`、`eyelidRestored.deltaFromRestL_deg = [-56.4°, 0, 0]`、`pos=[-4.18, 2.68, -2.77]`、`petAccepted=3`、`onFloor=true`。
3. **G29 OFF 安全回退（`tb-g29-fallback`，PASS）**：新 OS 进程移除 `--g30-cat-companion` 原生 `KEY_F9` 加载同一份真实睡眠存档，安全降级至 `state="sit"`、`g30Enabled=false`、`matureBodyActive=false`、`g30SleepAssetStatus="DISABLED"`、`chirpStreamPath="res://assets/audio/cat_chirp.wav"`、`petAccepted=3`，零崩溃。
4. **雨夜小屋短性能观察（`g30-rain-night-perf` `--weather night`，PASS）**：M4 AC `lowpowermode=0`、`1920x1080` Medium FSR2 0.77 + `--g12-space`、`benchmarkOverride=false`，壁炉开启 + 自购阴影灯（`luminaireCount=5`）+ 50 骨 `Cat_Simple` 实走 `3.88 m`（`["idle","roam","lie_down","sit"]`）：**`15.30 s / 786 帧 / 51.36 FPS / P50 19.365 ms / P95 21.001 ms / P99 21.822 ms / Max 22.772 ms`**（短观察，非正式 30 s QA）。
