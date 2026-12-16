# 2026-12-17 · HOLD 独立 L2 · 当前接力

受测生产 11f9ac060c4beb33ad23804d4b56cabf2d2fdda9，前序实机 473df3822a494d2b8b3e25f64319b7d0c3b7fdf2，许可补正 8848c1f22a7bd1fa1d2f4b584a629fd587a4a5cf，开发 HEAD 123010e4c8b9feb6a55659a1d5231e7d0eb74c7f，公开父快照 2fe860220ee97c1820c37d8f71b960329be0a370，独立证据提交 b3f9e24cce12477a62876da73d85ba2cc4730f4c。本地交接 HEAD 与公开 SHA 以交接回执为准，避免自引用。实机 manifest.sourceSha 对应各次 QA 提交，productionSourceSha 固定。正式进程均来自 c38371c，六窗及保护没有更新生产文件。QA_STATUS=FAIL，工程、产品、生产 HOLD，WORKSPACE_GATE=PASS，Lance NOT_RUN。

[独立报告](evidence/ocean-art-01-qa/REVIEW.md) · [绝对门禁](evidence/ocean-art-01-qa/gates.json) · [原件](evidence/ocean-art-01-qa/index.json) · [勘误](evidence/ocean-art-01-qa/qa0-errata.md) · [技术提案](evidence/ocean-art-01-qa/proposal.md)。仅等待研发总控实际 GitHub 外审与 Lance 决策。以下为已执行命令记录，不授权再启动。首次 views on/off，protect on，计时按 v09 off/on，surface on/off，reef off/on。series.py 遇非零收尾会停，检查后仅继续尚未执行项。每窗一个新的 /tmp/oa01-l2-* 目录。关闭候选追加 --no-ocean-art-01，仅为同版分支，绝非历史回退。

```sh
bash tools/godot/ocean_art_01_qa/run.sh views on
bash tools/godot/ocean_art_01_qa/run.sh views off
bash tools/godot/ocean_art_01_qa/run.sh protect on
python3 -B tools/godot/ocean_art_01_qa/series.py v09-off v09-on surface-on surface-off reef-off reef-on
python3 -B tools/godot/ocean_art_01_qa/score.py handoff/evidence/ocean-art-01-qa/raw/{surface,reef,v09}-{on,off}
python3 -B tools/godot/ocean_art_01_qa/turns.py handoff/evidence/ocean-art-01-qa/raw/surface-{on,off}
```

WSL1.0 沿用下方登记的唯一生产路径与分支，公用库 ../HS09-T01.6/.git，过滤树 ../.hs09-github-snapshot，归档 ../_ARCHIVE，原包 ../3d-resources。开工两树 clean，3 棵登记工作树，临时 0，未增删工作树。根目录 du 从 14,721,584 至证据提交后 14,731,700 KiB，Mac 可用约 38→36 GiB。过滤仓库父树文件合计 1,865,302,838 B，本地过滤库 objects 约 2,490,084 KiB，不推算服务端存储。新增 QA 工具与证据约 4.80 MiB，最大单文件不足 1 MiB。原始含私有内容的材料仅本地。匿名验证通过 curl -q 在公开树使用 verify_remote.py 固定 SHA 并对比完整 Git blob。发布后核对字节增量、实际 HEAD、dirty、磁盘与远端，外部回执独立保存。

下方原开发陈述与本轮接管过程按历史保留，当前结论以上方独立报告为准。

---

# 《海下拾光》TE-OCEAN-ART-01 · 海面与水下仰视光学品质生产（L2）开发交接

- **日期**：2026-12-16
- **执行工作树**：`/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20`（唯一正式生产工作树，分支 `te-g31/home-life`；总工作树数 `3`，零新增完整 worktree）
- **锁定生产源码（`PROD_SRC`）**：`11f9ac060c4beb33ad23804d4b56cabf2d2fdda9`
- **前序实机受测生产源码（LA03）**：`473df3822a494d2b8b3e25f64319b7d0c3b7fdf2`
- **前序本地元数据补正 HEAD**：`8848c1f22a7bd1fa1d2f4b584a629fd587a4a5cf`（相对 `473df382` 仅含 `godot/assets/reef/LICENSES.md` 许可指纹补正；完整保留未回退）
- **前序本地独立 QA HEAD（LA03）**：`7fecd86bb5134cbe73a44bad737a8fa8b38c4494`
- **前序公开父快照**：`0296d6c20f1ddc6149a0e090f701776409ab3262`
- **门禁裁决**：`DEV_GATE=PASS_SCOPED` · `QA_LEVEL=L2` · `QA_STATUS=NOT_RUN` · `ENGINEERING_GATE=READY_FOR_EXTERNAL_REVIEW` · `LANCE_ART_SIGNOFF=NOT_RUN` · `PRODUCT_GATE=HOLD` · `PRODUCTION_GATE=HOLD` · `WORKSPACE_GATE=PASS`

---

## 1. 前序收口同步（TE-LIFE-ART-03）

- **TE-LIFE-ART-03** 受控元数据补正（`TE-LIFE-ART-03-METADATA-CLOSURE`，本地 `8848c1f2` / 公开 `0296d6c2`）已获研发总控核验通过，正式技术 **`APPROVED_PARTIAL`** 收口，`LICENSE_METADATA_GATE=PASS`、`ENGINEERING_GATE=READY_TO_ADVANCE`，不启动 `LA03-R01`。
- 完整保留四项总控勘误、独立 QA 历史门禁（`QA_STATUS=PARTIAL / ART_SAMPLE_GATE=PARTIAL / RESOURCE_RESIDENCE_GATE=PARTIAL`）、珊瑚 20 对 3D AABB 重叠与陡坡 5 点边缘高差风险指标、`OP-16` 垂向突跳 P2、及全部历史质量债与商业发行阻断（`G30-GTM-COMMERCIAL-CAT-LICENSE` P0）。

---

## 2. O0 全栈诊断与 FSR2 `0.77` vs Native `1.0` 单变量消融

在锁定生产基线 `8848c1f2` 上，严格经 `run_fullstack.sh --thermal-run` 在真实全栈（`MIT_FFT_128x128_2C_30HZ`、`catClips=51`、LA01/LA02/LA03 全开）下完成：
- **O0 全栈 FSR2 `0.77` 基线**（`/tmp/te-ocean-art-01-o0-fsr2.PsYNiVVg`，输出 `1920×1080` / 内部 `1478×832`，12 项 SEA-V01..V09 日/夜静帧 + 5 段动态素材）；
- **O0 单变量 Native `1.0` 消融**（`/tmp/te-ocean-art-01-o0-native.aVlMPZEp`，输出 `1920×1080` / 内部 `1920×1080`，仅改变 `scaling_3d_scale`）。

### 2.1 关键结论（`CONFIRMED`）
- 对比 `o0-v01-native10-ablation.jpg` / `o0-v05-native10-ablation.jpg` 与 FSR2 `0.77` 基线：**所有核心视觉缺陷在 Native `1.0` 与 FSR2 `0.77` 下 100% 一致**。因此 **FSR2 `0.77` 不是根因**，根因全部位于 `godot/shaders/coastal_ocean.gdshader` 表面与水下仰视着色路径。

### 2.2 O1 授权范围内已证实根因与有界补正
1. **`RC-OA01-01`（V01/V02/V09 奶牛白斑云块、平板奶膜感与浅滩发雾）**：
   - 根因：`eval_s2b_sky_reflection()` 以 2 阶尖锐阈值噪声（`0.61→0.79`）将 `vec3(1.12,1.09,1.03)` 高亮白斑以 `0.74` 权重铺满掠射海面；`s2b_fresnel` 偏高且映射为 `mix(0.08, 0.86, ...)`，在 `V02` 斜俯视浅滩表面蒙上一层乳白塑料膜。
   - 补正：在 `oa01_optics_weight * s2b_optics_weight` 门控下切换为 2 阶旋转平滑大气天空反射（`eval_oa01_sky_reflection`，匹配 `coastal_sky.gdshader`，粗糙度滤波高空云纱、零 `>1.0` 白斑）+ 物理水介质 Schlick 菲涅尔（`F0=0.02`、粗糙度与浅水深度衰减）+ 能量守恒 GGX 微表面太阳高光（`_oa01_ggx_spec`）+ 更富立体感的浪谷自遮蔽与背光翠绿浪冠次表面散射。
2. **`RC-OA01-02`（V01 日夜 / V02 / V09 4:1 平行条纹、夜间 8-bit 等高线环与近礁折射鬼影）**：
   - 根因：未建 Mipmap 的 `128×128` FFT 级联 `c0=88 m` 与 `c1=22 m` 呈严格 `4:1` 轴对齐整数倍，斜视角产生平行条纹；`wind-waves.png`（8-bit 纹理）在雨夜 `storm=1.0` 放大后在前景形成刺眼蜂窝状等高线量化环；`ref_valid ? ref_uv : SCREEN_UV` 硬跳变在近水下岩石边缘留下尖锐折射鬼影。
   - 补正：复用既有已绑定 `s2b_fft_normals` 级联 1 做黄金比例旋转交叉采样（零新增纹理、零改 FFT 契约）打破 4:1 重复；改用各向异性屏幕足迹（`min(|dFdx|, |dFdy|)` 保前景掠射细波、`max(|dFdx|, |dFdy|)` 驱动 Toksvig 粗糙度抗锯齿）；以解析 2 阶旋转噪声梯度 + 色散毛细波（`_oa01_capillary_slope`）取代 8-bit 纹理量化环；按屏幕深度差平滑衰减折射权重（`ref_blend`）消除近岩鬼影。
3. **`RC-OA01-03`（V05 日/夜水下仰视油画白条、Snell 轮廓白边与 16% 未折射天空渗漏）**：
   - 根因：水下仰视直接采样硬斑云反射并在临界角附近因折射射线压平到明亮地平线而在暗色 TIR 块外缘画出一圈发白轮廓线，同时 `tir_alpha = mix(0.992, 0.84, s2b_snell_cap)` 放行 16% 未折射背景直漏；雨夜水下被 `0.29` 压成扁平黑青斑块。
   - 补正：引入水→空气精确内部介质菲涅尔（`n=1.333→1.0`、`cos_c=0.661`），令 `(1 - f_int)` 与折射出射余弦衰减（`exit_cos`）自然消融临界角地平线眩光（零发白轮廓线）；结合实时 FFT 与解析细密液态碎波雕刻立体翠绿-深靛 TIR 浪底；将潜态 `tir_alpha` 锁至 `0.985..0.996` 杜绝背景直漏；雨夜叠加克制的稀疏微雨滴凹痕（`_oa01_rain_ripples`）与月光风暴天窗。
4. **片段 ALU 快速路径优化（零性能退化核心）**：
   - 在 `oa01_w > 0.999` 路径下跳过旧 `eval_s2b_sky_reflection`、旧 `legacy_spec`、近中距（`dist <= 75 m`）地平线云 FBM 及旧 `s2b_under` 重复计算，消除初版 `+1.106 ms` 均值开销，使最终 `11f9ac06` 在海面 45 s 与浅礁 30 s 均实现零退化。

### 2.3 仅诊断未改码项（严格遵循范围冻结，留待后续独立审批）
- **V07（岸浪/礁石飞溅/外海白浪，建议作为独立 `OCEAN-ART-02` 候选）**：核实运行态 `rockSplashMode=S2B_BALLISTIC_DROPLETS`（`126` 粒子 / `7` 块岸岩）、`a03_surf_weight=1.0`、`g24_surf_enabled=true`。岸边偏柔糊与 `wind-waves.png` `p*2.15`（`0.46 m`）采样及软径向飞溅片有关；外海晴天白浪门限 `v_fft_height > 0.14` / `fft_jacobian_foam > 0.26` 偏高。本轮未修改任何岸浪、飞溅片或泡沫物理代码，仅做对照保护。
- **V03/V04（水柱纵深与水下生物泛白，建议作为独立水柱光学提案）**：证实三项共因——(1) 日间 `underwater_env` 环境光偏高（`ambientEnergy=0.96`、`ambientSkyContrib=0.42`、`ambientColor=[0.16, 0.44, 0.54]`）；(2) `reef_water.ecology` 中仍有 `20` 个可见 `StandardMaterial3D` 枝珊瑚绕过 `reef_optics.gdshaderinc`；(3) `reef_s2b_view_attenuation`/`reef_s2b_column_inscatter` 尚未统一接入全部历史物种着色器。本轮严格冻结 `reef_optics.gdshaderinc`、`reef_water.gd` 及 LA01/02/03 资产。

---

## 3. 生产改动清单（严格有界 · 仅 3 文件）

相对 `8848c1f22a7bd1fa1d2f4b584a629fd587a4a5cf` 至锁定源码 `11f9ac060c4beb33ad23804d4b56cabf2d2fdda9`：
- `godot/scripts/main.gd`（`+4/-0`）：新增 `ocean_art_01_enabled`，默认在完整候选栈（`g34c_enabled and ocean_s2b_enabled and sea_art_a03_enabled`）开启，支持独立回退开关 `--no-ocean-art-01`（不关闭 S2-B/LA01/LA02/LA03）。
- `godot/scripts/world_loader.gd`（`+2/-0`）：传递 `ocean_art_01_enabled` 并向 `CoastalOceanA7` 材质设置 `oa01_optics_weight`（关闭或 S2-B 关闭时为 `0.0`）。
- `godot/shaders/coastal_ocean.gdshader`（`+345/-28`）：新增默认 `0.0` 的 `uniform float oa01_optics_weight = 0.0;`，全部逻辑双门控于 `oa01_optics_weight * s2b_optics_weight`。**零修改** `vertex()`、`ocean_shape()`、`bed_height()`、`dry_hull`、FFT 契约、海面网格（`24,702` 顶点 / `48,772` 三角面）、浪花泡沫代码、水柱光学、地形、存档、猫咪与 LA01/02/03。

---

## 4. O2 原生 L2 验收结果（全部基于最终原始文件复算）

### 4.1 四段正式原画质实游性能（M4 Metal `1920×1080` 输出 / `1478×832` FSR2 `0.77`）

全部 4 窗均 `exit=0 / errors=[] / entry=nominal / AC_FULL / pmsetThermWarn=false`（无扇 M4 Air 持续负载下 4 窗热态分布均等价为 `nominal → fair`，无 `serious/critical`）：

| 正式窗口 | 源码 / 开关 | 帧数 `N` | 累计帧时 (s) | 有效 FPS | 均值 (ms) | Floor P50 / P95 / P99 (ms) | Nearest-Rank P50 / P95 / P99 (ms) | Max (ms) | `>33.333 / >50 / >100 ms` | GPU Busy / 整机功率 / RSS |
|---|---|---|---|---|---|---|---|---|---|---|
| **海面 45 s ON** | `11f9ac06` OA01 ON | `2,363` | `45.6052` | **`51.81`** | `19.300` | `18.788 / 25.028 / 29.548` | `18.788 / 25.028 / 29.548` | `148.889` | `12 / 4 / 2` | `98.7% / 32.45 W / 900.9 MiB` |
| **海面 45 s OFF** | `11f9ac06` `--no-ocean-art-01` | `2,343` | `45.6304` | **`51.35`** | `19.475` | `18.910 / 25.050 / 27.963` | `18.910 / 25.050 / 27.963` | `131.671` | `9 / 6 / 3` | `98.8% / 26.49 W / 947.2 MiB` |
| **海面差值 (ON−OFF)** | — | `+20` | `-0.0252` | **`+0.46 (+0.90%)`** | **`-0.175`** | **`-0.122 / -0.022 / +1.585`** | **`-0.122 / -0.022 / +1.585`** | `+17.218` | `+3 / -2 / -1` | 行程 `157.98 m` vs `157.47 m` |
| **浅礁 30 s ON** | `11f9ac06` OA01 ON | `1,846` | `30.7846` | **`59.96`** | `16.676` | `16.526 / 21.159 / 22.839` | `16.525 / 21.159 / 22.839` | `32.237` | **`0 / 0 / 0`** | `95.6% / 20.03 W / 980.5 MiB` |
| **浅礁 30 s OFF** | `11f9ac06` `--no-ocean-art-01` | `1,847` | `30.8049` | **`59.96`** | `16.678` | `16.436 / 21.161 / 23.161` | `16.436 / 21.161 / 23.161` | `35.991` | `1 / 0 / 0` | `96.3% / 13.38 W / 897.5 MiB` |
| **浅礁差值 (ON−OFF)** | — | `-1` | `-0.0203` | **`0.00 (0.00%)`** | **`-0.002`** | **`+0.090 / -0.002 / -0.322`** | **`+0.089 / -0.002 / -0.322`** | `-3.754` | **`-1 / 0 / 0`** | 行程 `68.06 m` vs `68.11 m` |

- **V09 雨夜海窗 15 s 保护窗**（接续海面 ON 后在 `fair` 热态实跑）：`N=612`、`15.4337 s`、`39.65 FPS`、`P95 27.548 ms`、`P99 29.071 ms`、`Max 29.751 ms`、`0` 帧 `>33.333 ms`、`0` 错误、窗景无猫。
- **固定机位资源增量（ON − OFF）**：`V05_seabed_up_day` 与 `V05_seabed_up_night` 均为 **`DC +0 / Nodes +0 / Resources +0 / Triangles +0 / VRAM -32.0..-31.5 MiB`**；`V01_surface_day` 为 `Resources +0 / VRAM -31.375 MiB`（`DC +3 / Nodes +12` 为动态海鸥/鱼群入镜波动）。
- **抖动诚实声明**：45 s 海面 ON/OFF 均保留 `2–3` 次 `>100 ms` 宿主/Metal 调度尾帧（ON `max 148.889 ms`、OFF `max 131.671 ms`），`RENDER-JITTER-01` 仍保持 `OPEN` 归后续能效专项，不声称关闭。

### 4.2 跨系统保护、开关矩阵、原生玩法与隔离存档
- **开关隔离矩阵（6/6 `exit=0`）**：
  - 全开（`o2_after`）：`oa01=true, oa01_optics_weight=1.0`；
  - `--no-ocean-art-01`（`o2_before`）：`oa01=false, oa01_optics_weight=0.0`，S2-B / LA02 / LA03 保持 `true`；
  - `--no-ocean-s2b`：`s2b=false, oa01=false, oa01_optics_weight=0.0, s2b_optics_weight=0.0`；
  - `--no-life-art-01` / `--no-life-art-02` / `--no-life-art-03`：`oa01` 均保持 `true`（`oa01_optics_weight=1.0`）；
  - `--legacy`（`--no-g34c-dive-journal`）：`g34c=false, oa01=false, oa01_optics_weight=0.0, la02=false, la03=false`。
- **V06 跨水线真实输入（3/3 周期 PASS）**：3 轮连续下潜/上浮均实现 `subBlend=1.0 / subUnderwaterEnv=true` 与 `surfBlend=0.0 / surfRestoredEnv=true`，无错雾、无卡死。
- **V08 泊位登艇/出海/下水/再登同艇（PASS）**：真实 `E` 登艇（`dryHullActive=true`、`dry_hull=[17.26,-23.8,1.57,1.0]`）、真实 `W` 驶出 **`13.90 m`**、`E` 下水、`W` 游回舷侧并 `E` 复登同一船体（`reboardedSameHull=true`、货仓守恒）。
- **FFT 暂停与恢复生命周期（PASS）**：移至远镇 `(-18.0, 5.2, -92.0)` 触发 `pausedByVisibility=true` 且 1.5 s 内 `dispatchDelta = 0`；返回海面 `(24.0, 0.55, 4.0)` 后 `pausedByVisibility=false` 且 1.2 s 内 `dispatchDelta = 50` 恢复 30 Hz 运行。
- **原生玩法、隔离 `F5/F9` 与 LA01/02/03 保护（17/17 checks PASS）**：浅礁 ON 实跑 `N/Y`、`F` 手电、`J` 手记、蝶鱼观察、盘鲍与冠螺 `E` 采集、隔离非空 C 槽 `F5/F9`（含 `.bak` 轮转、同柱安全上浮、水面移动、二次 `F9` 字节不变及 `boatSavePreserved=true`）、LA03 两类离返守恒及 `groundingQueryDeltaDuringWindow = 0`；**19/19 真实用户存档路径 SHA-256 100% 未变更**。

---

## 5. 诚实保留与原始证据索引

- **中间与失败记录（21 条全量保留于 `index.json`）**：含 O0 跑脚本 API/缩进修复、FSR2 守卫拒绝原样记录、脏树检查拦截、O1 三轮视觉打磨中间帧、65e900e5 初版 `+1.106 ms` 片段 ALU 开销诊断（直接催生 `11f9ac06` 快速路径优化）、`benchmark_override` 致 V08 零位移修复、以及紧接 ON 后在 `fair` 热态下启动的 `Tvhmqf7u` 废弃样本（降温至 `nominal` 后重测 `2orv6aws`）。
- **原始证据目录**：
  - [index.json](evidence/ocean-art-01/index.json) · [gates.json](evidence/ocean-art-01/gates.json) · [o0-root-causes.json](evidence/ocean-art-01/o0-root-causes.json) · [v01-v09-audit.json](evidence/ocean-art-01/v01-v09-audit.json)
  - [performance.json](evidence/ocean-art-01/performance.json) · [protection.json](evidence/ocean-art-01/protection.json) · [isolated-replay.json](evidence/ocean-art-01/isolated-replay.json) · [real-save-fingerprints.json](evidence/ocean-art-01/real-save-fingerprints.json)
  - 动态对照视频（5 段 1280×360 H.264 左右分屏，`LEFT=BEFORE --no-ocean-art-01 | RIGHT=AFTER OA01 ON`）：`media/v01-day-before-after.mp4`、`media/v02-day-before-after.mp4`、`media/v05-day-before-after.mp4`、`media/v05-night-before-after.mp4`、`media/v07-day-protection-before-after.mp4`。
  - 静帧对照（19 张 1280×720 无猫 JPEG，含 V01–V09 与 O0 Native `1.0` 消融）：`media/*.jpg`。

---

## 6. 门禁与停机声明

- 本轮全部 8 项开发门禁 `OA01-A01..A08 = PASS_SCOPED`；`QA_LEVEL=L2`、`QA_STATUS=NOT_RUN`、`LANCE_ART_SIGNOFF=NOT_RUN`、`ENGINEERING_GATE=READY_FOR_EXTERNAL_REVIEW`、`PRODUCT_GATE=HOLD`、`PRODUCTION_GATE=HOLD`。
- 原样保留 `OUT-05`、`REEF-OPTICS`、`OP-11/14/16/17/25`、`RENDER-JITTER-01`、`ENG-12`、`SEA-01-LIFECYCLE-EQUIV` 与 `G30-GTM-COMMERCIAL-CAT-LICENSE`（P0）及全部历史质量债。
- 发布第一次许可过滤开发快照并完成匿名 HTTP 200 / SHA-256 校验后**立即停止**，等待研发总控实际 GitHub 外审；未自行启动独立 QA、OCEAN-ART-02、CAT-ART 或其他后续阶段。

## 2026-12-17 · 独立 L2 接管记录
固定 11f9ac060c4beb33ad23804d4b56cabf2d2fdda9，开发 HEAD 123010e4c8b9feb6a55659a1d5231e7d0eb74c7f，公开基线 2fe860220ee97c1820c37d8f71b960329be0a370。总控 ACCEPTED_PARTIAL，PERFORMANCE_GATE=FAIL，工程、产品、生产 HOLD。开发自述保留供溯源。独立入口 bash tools/godot/ocean_art_01_qa/run.sh views on，严格监督、唯一槽，生产零修改。下一核查为六个独立窗及跨系统保护，禁止自动重测或推进。

独立驱动追加 paired.gd。用 run.sh 后接 surface、reef、v09 的 on/off 及 protect on，单窗单进程。固定视角 views on 完成，退出伴随 UID 回退、Texture RID 和 ObjectDB 警告，留作历史债核查。正式门禁从 rawFrameMs 离线独立计算，退出状态只表征驱动。

QA-0 独立复算入口 python3 tools/godot/ocean_art_01_qa/score.py handoff/evidence/ocean-art-01/raw/native_{surface,reef}_{on,off}。开发海面 ON/OFF NR P95 25.028/25.050 ms 均 FAIL，V09 15 s 39.6535 FPS 风险未解除。两侧视觉采集完成。后续独立正式窗按 series.py 串行、单进程、连续 nominal 冷却，不循环跑分。

独立实机归档于 [ocean-art-01-qa](evidence/ocean-art-01-qa/index.json)。9 个独立目录，含六个计时窗，零补跑。海面 P95 25.671/25.832 ms 均 FAIL，回退公式不等价 FAIL。QA_STATUS=FAIL，工程、产品、生产 HOLD。跨系统 shoreLoop=false 与退出日志非零分别保留。无生产差异。下一项仅为许可过滤第二次交接、匿名核查并停机。
