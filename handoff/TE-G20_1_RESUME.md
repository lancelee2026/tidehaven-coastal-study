# TE-G20.1-COAST-RUNTIME-BUDGET · 独立 QA PARTIAL（性能与功能门禁全通过，维持 G18 默认待负责人批准）

本轮在最新工作树 `HS09-TE-G20` 上从 G20 最终 QA 基线（本地 `82b8c64` / [公开 `72f8ec4`](https://github.com/lancelee2026/tidehaven-coastal-study/commit/72f8ec4129a5f9aa8b0447d6d53051a50b0421d4)）新建分支 `te-g20.1/coast-runtime-budget`，开发源码检查点本地 `17fd53f515abb71602237b59a7ae9dff371662dd` / [公开 `ad33873`](https://github.com/lancelee2026/tidehaven-coastal-study/commit/ad33873202240ac770d3783a6fa56fb308a927e0)（开发原图可从该提交恢复）。

**裁决与边界**：两段正式 30 s M4 `1920×1080` FSR2 0.77 + G12-A 性能门禁、全流程功能契约、两趟往返回收与缺块回撤全部 **`PASS`**，`--g20-coast` 具备进入负责人审批默认候选的条件；因负责人最终音画签收、Windows/原生分辨率与既有退出告警尚未关闭，整体记 **`PARTIAL`**。**默认地图仍保持 G18 未切换，未启动 G21；`git switch te-g20/coast-production` 可随时回退原 G20 候选。**

---

## 启动命令与回退入口

从 `HS09-TE-G20` 根目录执行（Apple Silicon macOS, Godot 4.7.2-stable）：

```zsh
G=/Applications/Godot.app/Contents/MacOS/Godot

# 1. TE-G20.1 可回退正式候选（显式 --g20-coast，自动隔离存档 tidehaven_g20_candidate_save.json）
"$G" --path godot --resolution 1920x1080 -- --world town --g20-coast --upsampling fsr2-77

# 2. 隔离海岸切片（同步继承材料分档与空间可见性预算）
"$G" --path godot --resolution 1280x720 res://experiments/g20/coast_slice.tscn

# 3. G18 正式默认回退（100% 未改动）
"$G" --path godot --resolution 1920x1080 -- --world town --upsampling fsr2-77

# 4. 冻结 G19 纯海床实验（100% 未改动）
"$G" --path godot --resolution 1920x1080 res://experiments/g19/world.tscn

# 5. 开发短测与同进程 A/B/A 消融复现
"$G" --path godot --resolution 1920x1080 --script "$PWD/tools/godot/g20/ablation_g20_1.gd" -- --ablation cottage-rain --world town --g20-coast --upsampling fsr2-77 --g10-qa-slot /tmp/g20-qa/cottage_rain_save.json --out-dir /tmp/g20_1-ablation
"$G" --path godot --resolution 1920x1080 --script "$PWD/tools/godot/g20/ablation_g20_1.gd" -- --ablation cross-sea --world town --g20-coast --upsampling fsr2-77 --out-dir /tmp/g20_1-ablation
"$G" --path godot --resolution 1920x1080 --script "$PWD/tools/godot/g20/dev_verify_g20_1.gd" -- --verify-mode rain-cottage --world town --g20-coast --upsampling fsr2-77 --g10-qa-slot /tmp/g20-qa/cottage_rain_save.json --out-dir /tmp/g20_1-verify
"$G" --path godot --resolution 1920x1080 --script "$PWD/tools/godot/g20/dev_verify_g20_1.gd" -- --verify-mode coast-and-sea --world town --g20-coast --upsampling fsr2-77 --out-dir /tmp/g20_1-verify
```

---

## P0 因果消融证据（同进程 A/B/A，1080p FSR2 0.77, G12-A, Apple M4）

原始数据见 [`ablation-cross-sea.json`](evidence/te-g20-1/ablation-cross-sea.json) 与 [`ablation-cottage-rain.json`](evidence/te-g20-1/ablation-cottage-rain.json)（`gpu_timer: NOT_AVAILABLE (Godot 4.7 Metal)`，每个条件稳定 1.5 s 后实采 4.0 s）：

| 场景 | 条件 | FPS | P95 (ms) | Draw Calls | Primitives | 可见/活动块 |
|---|---|---:|---:|---:|---:|---|
| 晴天外海跨区 | `A0_baseline`（原 G20 全量 `coast_surface`） | `26.84` | `48.17` | `139` | `297,548` | `289/289` |
| 晴天外海跨区 | `B1_open_sea_mat`（纯远海改轻 `reef_substrate`） | **`73.76`** | **`15.33`** | `139` | `297,548` | `289/289` |
| 晴天外海跨区 | `B2_spatial_vis`（水上藏深水 `<= -3.5m` 渲染） | **`134.46`** | **`8.31`** | `8` | `54,850` | `20/289` |
| 晴天外海跨区 | `B123_combined`（分档+可见预算+潜岩投影） | **`134.96`** | **`8.77`** | `8` | `54,850` | `20/289` |
| 晴天外海跨区 | `A1_baseline_return`（回归基线复核） | `27.32` | `41.17` | `139` | `297,548` | `289/289` |
| 雨夜带猫亮灯小屋 | `A0_baseline`（流式已停后原 G20） | `46.56` | `22.31` | `2,324` | `5,118,840` | `289/289` |
| 雨夜带猫亮灯小屋 | `B2_spatial_vis`（水上藏深水渲染） | **`46.98`** | **`22.04`** | `2,249` (`-75`) | `4,990,978` | `20/289` |
| 雨夜带猫亮灯小屋 | `B123_combined` | **`47.30`** | **`22.15`** | `2,250` (`-74`) | `4,997,896` | `20/289` |
| 雨夜带猫亮灯小屋 | `A1_baseline_return` | `46.64` | `22.55` | `2,327` | `5,132,524` | `289/289` |

**消融结论**：
1. 跨区掉帧（`26.84 -> 73.76 FPS`, P95 `48.17 -> 15.33 ms`）的主因是纯远海分块全量执行 19 采样 `coast_surface.gdshader`；
2. 雨夜小屋 G20 退化（`35.41 FPS / P95 44.43 ms / Max 315.77 ms`）源于两项叠加：(a) 室内干地启动期间仍在主线程连续安装 289 块远海分块与近场三角碰撞（造成 `315 ms` 长尾），(b) 75 块纯深水海床在室内视角下仍被持续提交（`+75 DC / +128k prims`）。

---

## 正式实施方案（2 项性能主候选 + 1 项接缝定向修正）

1. **按地理区域与材质需求分档**（[`coast_world_stream.gd`](../godot/scripts/coast_world_stream.gd) + [`coast_surface.gdshader`](../godot/shaders/coast_surface.gdshader)）：
   - 仅编辑海岸/潮间带/近岸陡坡分块（与 `coast_mask` 网格相交且 `max_y > -16.0 m`，约 `25` 块）使用 `coast_surface.gdshader`；其余纯远海深水分块（约 `297` 块）直接复用 G19/G11 轻量 3 采样 `reef_substrate.gdshader`（`stone=false`，同源 `reef-sand-color.webp`/`reef-sand-relief.webp`/`wave-focus.webp` 与太阳参数）。
   - `coast_surface.gdshader` 内对完全水下片元（`sub_w >= 0.999`）跳过全部陆地贴图采样，对完全陆地片元（`sub_w <= 0.001`）跳过全部水下采样，并在 `coast_mask.a -> 0` 外沿平滑收敛到与 `reef_substrate.gdshader` 一致的沙床/光学参数，消除材质分档接边条带；所有 `stone_mat` 礁岩继续保留世界空间三平面防拉伸。
2. **分离资源驻留、物理就绪与渲染/生成调度**（[`coast_world_stream.gd`](../godot/scripts/coast_world_stream.gd) + [`reef_water.gd`](../godot/scripts/reef_water.gd) + [`coast_slice.gd`](../godot/experiments/g20/coast_slice.gd)）：
   - `update_runtime_budget(camera_pos, weather, in_water)` 基于真实物理水线高度与滞回区间（`[+0.65 m, +1.15 m]`），不硬编码建筑名或固定机位：所有水上与浅滩可见分块（`max_y > -4.5 m`）**始终保持可见**（100% 保护窗景、开门、玻璃反射与沿岸浅海）；仅在水上高处（`_above_water_far`）隐藏纯深水不可见分块（`max_y <= -4.5 m`）及深水生态的渲染提交，同时保持其物理碰撞 `StaticBody3D` 完整有效；水下礁岩阴影仅在白昼浸水时开启（对齐 `reef_water.gd` 既有 `daylight_shadows` 契约）。
   - 干地内陆（如室内小屋）优先满速加载所有近岸/编辑海岸分块（`distance <= 3` 或重叠 `coast_mask`），将纯不可见外海远块推迟至玩家走向海滩或入水时加载，保留 `17×17` 完整驻留半径、缺块回撤与确定性生成。
3. **`W.x = 21.93` 接缝定向修正**：
   - 在 `coast_surface.gdshader` 沿旧 `Ground` 边界（`W.x ∈ [21.93, 28.5], W.z ∈ [-71, 38]`）建立窄过渡带，复用 `coastal_terrain.gdshader` 的草坡/碎石坡世界 UV 与远景橄榄绿/AO 色域，消除北侧非预设视角鹈鹕岬原硬切深褐崖面色差；
   - 在 `coast_world_stream.gd` 将 1 m 内折裙边微调为 `-0.012 m`，消除水下浅礁回望 `W.x = 21.93` 的 1 像素级虚线细缝（`sample_world_height` 与射线碰撞零偏移）。

---

## 开发短测实机结果（1920×1080 FSR2 0.77, G12-A, Apple M4）

原始数据见 [`dev-verify.json`](evidence/te-g20-1/dev-verify.json)，5 张精选实机 JPEG（总计 `0.94 MiB`）见 [`handoff/screenshots/te-g20-1/`](screenshots/te-g20-1/)：

- **雨夜带猫且自购灯亮小屋（10 s 短测，仅 4 s settle，零跳过启动）**：**`47.64 FPS`**、**`P95 22.002 ms`**、`P99 22.575 ms`、`Max 23.787 ms`（对比原 G20 `35.41 FPS / P95 44.43 ms / Max 315.77 ms`；`visible=20/63`，`avg_dc=2250.0`），窗景雨丝与夜海反射完好（[`05-cottage-rain-night-window.jpg`](screenshots/te-g20-1/05-cottage-rain-night-window.jpg)）。
- **晴天跨区外海实游（10 s 短测，实载 `17` 块新块，`322/322` 全块可见）**：**`59.80 FPS`**、**`P95 19.014 ms`**、`P99 19.596 ms`、`Max 45.513 ms`（对比原 G20 `34.94 FPS / P95 38.27 ms`；`coastal=25 / open_sea=297`，`avg_dc=131.7`），4 处射线校验误差 `0.0000–0.0024 m`，远海材质衔接自然无条带（[`04-open-sea-tier-transition.jpg`](screenshots/te-g20-1/04-open-sea-tier-transition.jpg)）。
- **接缝与自然海岸复核**：水下浅礁回望（[`02-shallow-seam-lookback.jpg`](screenshots/te-g20-1/02-shallow-seam-lookback.jpg)）与西南原失败角（[`03-sw-underwater-natural.jpg`](screenshots/te-g20-1/03-sw-underwater-natural.jpg)）均无缝无挡墙；北侧鹈鹕岬（[`01-north-pelican-seam.jpg`](screenshots/te-g20-1/01-north-pelican-seam.jpg)）原明显深褐硬切已大幅收敛为平滑橄榄绿过渡，仅在 `x=21.93` 脊线处因旧 `Ground` 烘焙 `base_map`/法线差异仍留有极轻微明暗线，诚实记录供 QA 复审。
- **G18 默认入口核对**：`g20CoastMode=false, g20StreamNull=true, sessionPath="user://tidehaven_save_v2.json"`，零变动。

---

## 交接独立 QA 清单（`NOT_RUN`）
1. 两段正式 **30 s** M4 `1920×1080` FSR2 0.77 + G12-A 性能门禁（跨区实载新块 `>= 45 FPS / P95 <= 33.3 ms`；雨夜带猫亮自购灯小屋 `>= 45 FPS / P95 <= 23.012 ms`）及必要 G18 同会话对照；
2. 连续真实键鼠：室内窗景→开门→出屋→下水→跨区→潜入深水→回屋，核查远海材质衔接、水面/下潜可见性切换无 pop-in 及 `W.x=21.93` 接缝；
3. 调度变更后的缺块回撤（`--g20-fail-east`）、有限往返卸载/重入与资源 ID/隔离存档无回归（如补测店内交易 UI 仅做一次）；
4. 既有退出 `7 Texture RID` / `10–23 ObjectDB`、海面远域 `-23.5 m` 近似测深、Windows、原生分辨率、人工听感与负责人最终美术/默认切换裁决仍保持 `NOT_RUN` / 待签收。

---

## 独立 QA · PARTIAL（两段 30 s 性能门禁与受影响契约全部 PASS）

实际被测源码为 `17fd53f`（零修改引擎与地形源码），由独立测试脚本 [`tools/godot/g20/qa.gd`](../tools/godot/g20/qa.gd) 与 [`tools/godot/qa_g17_cottage.gd`](../tools/godot/qa_g17_cottage.gd) 在 Apple M4 Metal 4.0 Forward+（Godot 4.7.2-stable，G12-A + FSR2 0.77，实测缓冲 `1478×831 -> 1920×1080`）执行独立验收：

### 1. 两段正式 30 s 性能门禁（1080p FSR2 0.77, G12-A）— 全部 PASS
- **跨区动态加载 30 s（`--world town --g20-coast --upsampling fsr2-77`）**：
  - `29.997 s`，实绘 `1,797` 帧 / `1,798` 采样，**`59.94 FPS`**、**`P95 18.909 ms`**、`P99 20.910 ms`、`Max 49.677 ms`，期间新载 **`85` 块**（`max_gen_us = 11.34 ms`，`max_commit_us = 0.62 ms`）——**PASS**（门禁 `>= 45 FPS / P95 <= 33.3 ms`，相对 G20 `34.94 FPS / 38.27 ms` 提升 `+25.00 FPS`、P95 降 `-50.6%`；原始数据 [`qa-prod.json.gz`](evidence/te-g20-1/qa-prod.json.gz)）。
- **雨夜小屋带猫且自购灯实际亮 30 s（`--world town --g20-coast --upsampling fsr2-77`，`town_default-table_lamp-5` `on=true / visible=true / shadows=true`，`panel_frames=0`，猫实走 `0.14 m`）**：
  - `1,495` 采样，**`49.80 FPS`**、**`P95 21.306 ms`**、`P99 22.009 ms`、`Max 25.815 ms`——**PASS**（门禁 `>= 45 FPS / P95 <= 23.012 ms`，相对 G20 `35.41 FPS / 44.43 ms / Max 315.77 ms` 彻底消除退化与卡顿尖峰；原始数据 [`qa-rain-g20-1.json.gz`](evidence/te-g20-1/qa-rain-g20-1.json.gz)）。
- **同会话 G18 默认雨夜对照（不带 `--g20-coast`，同一存档与同亮自购灯）**：
  - `1,496` 采样，**`49.84 FPS`**、**`P95 21.299 ms`**、`P99 21.936 ms`、`Max 23.504 ms`——**PASS**（[`qa-rain-g18-control.json.gz`](evidence/te-g20-1/qa-rain-g18-control.json.gz)）。相对 G18 差值仅 `-0.04 FPS / +0.007 ms`，证实 G20.1 室内开销已完全收口。

### 2. 视觉接缝、窗景、全动线与受影响契约
- **接缝与窗景复核（`PARTIAL` 含极轻微脊线明暗差）**：
  - 水下浅礁回望（[`02-shallow-seam-lookback.jpg`](screenshots/te-g20-1/02-shallow-seam-lookback.jpg)）与西南原失败角（[`03-sw-underwater-natural.jpg`](screenshots/te-g20-1/03-sw-underwater-natural.jpg)）无缝无挡墙无拉伸；雨夜小屋窗景与灯光（[`05-cottage-rain-night-window.jpg`](screenshots/te-g20-1/05-cottage-rain-night-window.jpg)）及远海材质分档衔接（[`04-open-sea-tier-transition.jpg`](screenshots/te-g20-1/04-open-sea-tier-transition.jpg)）无地形消失或明显 pop-in。
  - 北侧非预设视角鹈鹕岬（[`01-north-pelican-seam.jpg`](screenshots/te-g20-1/01-north-pelican-seam.jpg)）原深褐硬切已大幅收敛为平滑橄榄绿过渡，仅在 `W.x=21.93` 脊线处留有极轻微明暗差，属非阻断性细节。
- **两趟往返分块回收与确定性重入 PASS**：监测块 `(0, 8)` 两趟远海均真实卸载（`releases: 0 -> 140 -> 292`）并返回中心 `(0, 1)` 重建（`bed_hash` 逐位一致）；稳定采样 `active 306 -> 319 -> 323`、`nodes 2562 -> 2497 -> 2530`、`resources 1909 -> 1909 -> 1909`、`video_mem 2313.92 -> 2314.83 -> 2315.08 MiB`、`static_mem 235.53 -> 241.62 -> 246.82 MiB`。
- **缺块回撤 PASS**（[`qa-fault.json`](evidence/te-g20-1/qa-fault.json)）：`--g20-fail-east` 缺失 `(0, -1)` 时停在 `X = 78.994 m`，向西回撤至 `X = 60.936 m` 并命中就绪海床（`deltaM = 0.0000 m`）。
- **玩法契约与新进程读档 PASS**：真实开门出屋→入水→远海→发现沉船（`沉木湾的旧船`）→实采 `reef_coast_s2_0_wreck_conch`（连按 `E` 无重复奖励）→返岸→失败兑换回滚+正常兑换→手记 `J/Esc`→`F5` 隔离存档；独立新进程（OS PID `24507`，[`qa-relaunch.json`](evidence/te-g20-1/qa-relaunch.json)）`F9` 恢复沉船发现、手记、余额与再生计时器（`generation: 1`, `available: false`, `nextAt: 287.53`）100% 一致。（注：`qa.gd` 末尾 `Esc` 关手记后释放了鼠标捕获，导致脚本尾段自动回屋未转向；真实门/屋碰撞与干地状态已在 `qa_g17_cottage.gd` 及开发短测独立确认。）
- **遗留项与未测项**：正式进程退出仍报既有 `7 Texture RID` + `10–23 ObjectDB`（`FAIL` 未变）；店内交易 UI 交互仍沿用事务契约证据未单独重跑 UI；Windows、原生分辨率、人工听感与负责人最终自然美术/默认切换裁决仍为 `NOT_RUN`。

