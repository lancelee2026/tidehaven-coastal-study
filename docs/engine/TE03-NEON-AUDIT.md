# TE03 续接审计 · N00 基线复现与 N01 自然采光统一进入生产

接力编号：`TE03-N01` ｜ 状态：**PARTIAL（负责人待验收，正式美术继续冻结）**

## 1. 接力元信息与运行环境

| 项 | 实际记录 |
|---|---|
| 执行 Agent / 模型 / 推理档 | Antigravity；具体模型与推理档由使用者确认 / 未知（不编造） |
| 起点本地提交 | `064624a3ee87757dd334962b0c7881a39dd86492`（原实质源码提交 `b615a90`） |
| 公开交付基线 | `fcb7dbddfbdb956f8845bbf2d20319b00cb7e861`（分支 `te03/physical-rendering-calibration`，未覆盖） |
| 新独立工作树与分支 | `HS09-TE03-NEON` / `te03/neon-continuation`（端口 `4211`；冻结入口 `4207/4208/4209/4210` 保持独立运行且未修改） |
| 硬件与软件环境 | Apple M4；macOS；HeadlessChrome 158 / WebGL2 ANGLE Metal；Node `v22.22.1`；Blender `5.3.0`；Python `3.14.7`（NumPy `2.5.2` / OpenCV `5.0.0` / Pillow `12.3.0`） |
| 开始 / 完成时间 | 2026-12-02 01:37 – 02:12 (+08:00) |
| 额度 / Token / 热状态 | 不可直接观测 / 未知 |

---

## 2. N00 复现基线（未改任何源码与断言）

按 `handoff/TE03_RESUME.md` 在 `http://127.0.0.1:4211` 完整复现既有测试：

- **36 组标准件 WebGL RGBA32F**：与 `docs/engine/TE03-LINEAR.json` 原始字节 SHA-256 **36/36 完全一致**；`compare_te03.py` 零失败（`Failures: []`）。
  - 解析照明：`analytic-normal = 0.286479`、`analytic-cosine = 0.143239`、`point-near/far = 0.286092/0.071596`、`white-hdr = 9.549296`、光源叠加误差 WebGL `8.07e-9` / Cycles `0.104%`。
  - 白炉镜面球中心：WebGL `0.69971` / Cycles `0.70000`。
  - 阴影半径变化（R08）：点光半径 `0.025m -> 0.32m`，WebGL 像素差为 `0.0`，Cycles `1.266%` 像素变化 > `0.01`，**复现 R08 FAIL**。
  - `aperture-sky-open`：`room-left` `0.06611/0.05954`（`1.110x`），`room-right` `0.06725/0.05766`（`1.166x`），`outside-floor` `0.22742/0.16492`（`1.379x`）。
  - `aperture-cal-overcast`：`room-left` `0.08100/0.02900`（`2.793x`），`outside-floor` `0.16776/0.09528`（`1.761x`）。
- **咖啡馆三天气线性对照（旧 TE02 预设）**：与 `docs/engine/TE03-CAFE-LINEAR.json` 数值一致到小数点后 5 位（`cafe-day` `chair_back 0.03272/0.01653`、`out_of_cone_wall 0.03461/0.01995`、`counter_front 0.01619/0.01207`、`indoor_floor 0.12572/0.11842`）。
- **TE02 回归矩阵（`verify-te02.cjs`）**：L01/L03/L06/L07/L08/L09/L10 全部按原断言通过，冻结 A8.7（4207）与 TE01（4208）均正常响应。

---

## 3. N01 根因审计与可证伪消融实验

不预设单一公式错误，逐项隔离量测并证伪/证实四项根因：

### 消融 A1：无遮挡水平灰板 / 白板（证伪“PMREM 漫射积分偏亮”假设）
在无遮挡 `physical-{day,overcast,night}.rgba16f` 下实测水平面（`ρ = 0.68` 与 `0.18`）与理论值 `ρ * E_sky / π` 对比：

| 天气 | 理论 `ρ=0.68` Y | `phys_r10_spec0` Y (比值) | `phys_r08_spec1` Y (比值) |
|---|---:|---:|---:|
| day | 0.27070 | 0.25828 (`0.954x`) | 0.26174 (`0.967x`) |
| overcast | 0.17553 | 0.16460 (`0.938x`) | 0.16719 (`0.953x`) |
| night | 0.00085 | 0.00080 (`0.937x`) | 0.00081 (`0.949x`) |

结论：Three.js PMREM 漫射积分并未偏高（略偏保守 3%–6%），**室外和室内偏亮不是 PMREM 缩放错误**。

### 消融 A2：室内未遮挡全局镜面 IBL 漏光（证实）
分解 `beauty` 与 `diffuse-only` 通道发现，`web/engine/materials.js` 在 `teWeight > 0` 时仅衰减了 `iblIrradiance`、替换了 `irradiance`，**从未对 `radiance` 和 `clearcoatRadiance` 做室内遮挡/替换**，导致户外天空镜面直接穿透实心屋顶与墙体：
- `aperture-sky-sealed`：`room-left` `beauty 0.06157` 去掉镜面漏光后 `diffuseOnly = 0.05588`（Cycles `0.05561`，误差从 `+10.7%` 降至 `+0.5%`）；`room-right` 从 `0.06239` 降至 `0.05678`（Cycles `0.05203`）。
- `cafe-day`：`counter_front` `indDiff = 0.01208` vs Cycles `0.01207`（误差 `0.08%`），原先 `+34%` 的全部残差（`+0.00411`）均来自漏入室内的户外天空镜面；`chair_back` 漏入 `+0.00634`、`indoor_floor` 漏入 `+0.00546`。

### 消融 A3：建筑近场室外天空遮挡缺失 + `aperture` 多天气/太阳反弹缺口 + `lambert` 材质不对齐（证实）
1. 光线求交显示 `aperture` 的 `outside-floor` 测点 `uv=[0.52,0.79]` 位于世界坐标 `[0.155, 0, 1.497]`，处于屋顶挑檐下（`roof z_max = 1.675`）且仅获 `teRegionWeight = 0.3866`，其余 `61.3%` 使用 **100% 无遮挡全天空 PMREM**；精确立体角积分表明建筑遮挡了该点 **52.85%** 的余弦加权天光（屋顶单面即遮挡 `36.74%`）。
2. `aperture` 仅烘了 `sky-open` 的第 0 通道（day），`cal-overcast`、`moonless`、`sun-only`、`clear-both` 未接入 5 分量场，导致阴天室内偏亮 `2.79x`、纯太阳室内反弹为 `0`。
3. `web/lab/calibration/fixtures.js` 忽略了 `spec.lambert`，给纯 Lambert 标准件施加了 `MeshPhysicalMaterial(roughness=0.8, F0=0.04)`，与 Cycles `ShaderNodeBsdfDiffuse` 不一致。

### 消融 A4：生产 TE02 天空能量审计（证实）
实测旧 `web/engine/environment-presets.json` 水平辐照度：
- `day`：`day.jpg * 0.36`（`Y=0.384`）+ `HemisphereLight(1.20)`（`Y=1.018`）双重叠加，太阳/天空水平比仅 `1.16`；
- `overcast`：`storm.jpg` 叠加 `HemisphereLight(0.87)` 及虚假方向太阳 `sun=0.50`；
- `night`：复乘同一 `storm.jpg` + `HemisphereLight(0.20)`，夜空水平照度 `Y=0.1144`（比无月夜高 ~30 倍）；
- `web/worlds/transport.json` 的 `sampleMin/Max.x` 距山墙内表面达 `58 cm`（前后墙仅 `7.5 cm`），导致 `cafe-day` `out_of_cone_wall` 夹紧采样偏亮。

---

## 4. N01 公共层改动（无逐建筑/逐资产特调）

1. **统一无太阳盘物理天空数据契约**：扩展 `tools/blender/generate_te03_sky.py` 支持 `--config/--out`，以 `web/engine/environment-presets.json`（v2）生成 `web/assets/te03/physical-{day,overcast,night}.{rgba16f,exr}` 与 `sky-index.json`（水平积分误差 `< 0.1%`，无太阳盘重复贡献；相对光能标定，不虚构绝对 lux）。`day` 沿用 TE03 校准水平天光 `[1.05, 1.27, 1.65]` 与匹配 `36.5°` 高度角的 `sunNormal=[3.94, 3.53, 3.05]`（水平日照 `[2.341, 2.098, 1.812]` 与 `sky.json` 一致）；`overcast` 取消虚假太阳；`night` 采用无月夜能级。
2. **生产运行时与烘焙同源**：`web/engine/environment.js` 直接通过 `web/engine/physical-sky.js` 载入并校验 `.rgba16f` SHA-256，移除 `HemisphereLight` 与 `skyDisplay/environment` 经验倍率；`tools/blender/bake_te02.py` 改用 `tools/blender/physical_sky.py` 读取同源 `.exr`（校验 SHA-256）并保留严格哈希失效机制。
3. **公共室内镜面遮挡（`web/engine/materials.js`）**：在 `teWeight > 0` 区域将 `radiance` / `clearcoatRadiance` 从户外全局 IBL 切换为局部方向场 `teRadiance(reflect(-V, N))`（同量纲 `L=E/π`，受接触层调制），消除穿顶户外天空镜面漏光，同时避免室内金属在 N03 局部探针前全黑。
4. **公共室外解析天空可见度（`web/engine/region.js` + `materials.js`）**：在 GLSL 公共层实现解析多边形余弦形式因子（Arvo/Nusselt 封闭解），读取建筑通用数据 `region.occluder` 与 `region.canopy`，对 `teWeight < 1` 的室外/廊下/门洞过渡表面平滑衰减 `iblIrradiance` 与 `radiance`，室内 `teWeight == 1` 时零开销跳过，无遮挡场景恒为 `1.0`。
5. **标准件 5 分量统一与重烘**：`tools/blender/calibrate_te03.py`、`web/lab/calibration/{scenes.json,fixtures.js,main.js}` 与生产 5 分量场对齐并对齐 `spec.lambert`；`web/worlds/transport.json` 将 X 采样边界对齐墙内 `16 cm` 并以 `samples=64` 重新烘焙全部 4 套生产包（`lab`、`lab-sealed`、`cafe`、`cafe-rotated`）。

---

## 5. N01 实测结果（真实 Chrome RGBA32F vs Cycles EXR）

### 5.1 标准件（36 组全部 0 失败，解析/白炉/叠加零退化）

| 场景 / 测点 | N00 WebGL Y (比值) | N01 WebGL Y (比值) | Cycles Y |
|---|---:|---:|---:|
| `aperture-sky-open` / `room-left` | 0.06611 (`1.110x`) | **0.06042 (`1.015x`)** | 0.05954 |
| `aperture-sky-open` / `room-right` | 0.06725 (`1.166x`) | **0.06164 (`1.069x`)** | 0.05766 |
| `aperture-sky-open` / `outside-floor` | 0.22742 (`1.379x`) | **0.16047 (`0.973x`)** | 0.16492 |
| `aperture-sky-sealed` / `room-left` | 0.06157 (`1.107x`) | **0.05588 (`1.005x`)** | 0.05561 |
| `aperture-sky-sealed` / `room-right` | 0.06239 (`1.199x`) | **0.05678 (`1.091x`)** | 0.05203 |
| `aperture-sky-sealed` / `outside-floor` | 0.22668 (`1.383x`) | **0.15973 (`0.974x`)** | 0.16391 |
| `aperture-sun-only` / `room-left` | 0.00000 (`0.000x`) | **0.03305 (`0.930x`)** | 0.03554 |
| `aperture-clear-both` / `room-left` | 0.18016 (`1.952x`) | **0.09347 (`1.013x`)** | 0.09230 |
| `aperture-cal-overcast` / `room-left` | 0.08100 (`2.793x`) | **0.02913 (`1.004x`)** | 0.02900 |
| `aperture-cal-overcast` / `outside-floor` | 0.16776 (`1.761x`) | **0.09833 (`1.032x`)** | 0.09528 |
| `aperture-moonless` / `room-left` | 0.00048 (`2.364x`) | **0.00020 (`0.998x`)** | 0.00020 |
| `aperture-moonless` / `outside-floor` | 0.00082 (`1.688x`) | **0.00048 (`1.002x`)** | 0.00048 |
| `cornell-on` / `back-right` | 0.65152 (`1.069x`) | **0.64152 (`1.053x`)** | 0.60924 |

### 5.2 生产 Lab 门洞（室内 + 门洞 + 室外碎石同屏）与 Cafe 三天气

| 机位 / 区域 | N00 WebGL / Cycles (比值) | N01 WebGL / Cycles (比值) | 说明 |
|---|---:|---:|---|
| `lab-day` / `interior_shadow_wall` | 未单测 | **0.06242 / 0.06338 (`0.985x`)** | 室内背光墙 |
| `lab-day` / `portal_outer_gravel` | 未单测 | **0.23966 / 0.23230 (`1.032x`)** | 室外碎石（室内外比 `3.84x` 对 Cycles `3.67x`） |
| `lab-day` / `portal_inner_sun_floor` | 未单测 | **0.25090 / 0.23139 (`1.084x`)** | 门洞受光地板 |
| `lab-day` / `interior_shadow_floor` | 未单测 | **0.05576 / 0.04727 (`1.179x`)** | 室内阴影地板 |
| `cafe-day` / `counter_front` | 0.01619 / 0.01207 (`1.342x`) | **0.01705 / 0.01381 (`1.235x`)** | 消除穿顶天空镜面漏光 |
| `cafe-day` / `chair_back` | 0.03272 / 0.01653 (`1.980x`) | **0.02750 / 0.01586 (`1.734x`)** | 仍受可移动桌椅未进静态探针自遮挡影响 |
| `cafe-day` / `indoor_floor` | 0.12572 / 0.11842 (`1.062x`) | **0.14550 / 0.15115 (`0.963x`)** | 日照能量提升后贴合参考 |
| `cafe-day` / `out_of_cone_wall` | 0.03461 / 0.01995 (`1.735x`) | **0.02741 / 0.02022 (`1.355x`)** | 改善端墙采样与镜面漏光 |
| `cafe-overcast` / `chair_back` | 0.06633 / 0.07072 (`0.938x`) | **0.07352 / 0.06945 (`1.059x`)** | 去除阴雨虚假太阳 |
| `cafe-overcast` / `out_of_cone_wall` | 0.05897 / 0.04744 (`1.243x`) | **0.05221 / 0.04587 (`1.138x`)** | 误差减半 |
| `cafe-night` / `chair_back` | 0.12368 / 0.14284 (`0.866x`) | **0.14145 / 0.14177 (`0.998x`)** | 贴合参考 |
| `cafe-night` / `indoor_floor` | 0.02089 / 0.02254 (`0.927x`) | **0.02120 / 0.02228 (`0.952x`)** | 贴合参考 |
| `cafe-night` / `out_of_cone_wall` | 0.10778 / 0.09141 (`1.179x`) | **0.10174 / 0.09060 (`1.123x`)** | 改善 |

### 5.3 同机短程性能对比（无并行 Blender，Apple M4，1280×720 DPR 1，`cafe-day`，`disjoint=0`）

| 版本 / 模式 | 时长 | rAF P95 ms | Submit P95 ms | GPU P95 ms | 传输字节 |
|---|---:|---:|---:|---:|---:|
| 冻结 `TE03` (`4210`) beauty | 20 s | 16.70 | 4.10 | 14.25 | 10,652,476 |
| 新版 `TE03-N01` (`4211`) beauty | 20 s | 16.80 | 9.60 | **14.19** | **10,587,195** |
| 新版 `TE03-N01` (`4211`) no-probe | 15 s | 16.70 | 5.60 | 14.29 | 10,587,195 |

注：GPU P95 未出现退化（`14.19 ms` 对 `14.25 ms`），网络传输略降 `65 KiB`；单轮 20 s `submit P95` 升高至 `9.60 ms`（`rAF P95` 维持 `16.80 ms`），热状态未记录，完整 3×60 s 正式复测安排在 N04。

---

## 6. R01–R15 门禁状态（保留原编号与失败样例，不夸大 PASS）

| ID | 原状态 | N01 后状态 | 客观依据与未覆盖余项 |
|---|---|---|---|
| R01 线性与显示 | PASS | **PASS** | 36 组 RGBA32F/EXR 全部通过，共享映射差 <= 1 码 |
| R02 解析 | PASS | **PASS** | 白/灰 Lambert、60° 余弦、反平方、叠加、Spot 肩部零退化 |
| R03 自然天空 | PARTIAL | **PARTIAL** | 校准天空、室外解析遮挡与 5 分量场已进入标准件及生产 Lab/Cafe，`aperture` 外场误差从 +38%/+76% 降至 ±3%；绝对自然照度（实测 lux）仍为相对能级 |
| R04 Cornell | PASS | **PASS** | 色串染与关灯归零通过，误差进一步收窄 |
| R05 材质矩阵 | PARTIAL | **PARTIAL** | 白炉镜面 `0.69971/0.70000` 保持；背面植被与多法线矩阵待补充 |
| R06 局部反射 | NOT_RUN | **NOT_RUN** | 已阻断室内户外天空镜面漏光，A4/A6 局部 HDR 探针与盒投影留待 N03 |
| R07 玻璃 | PARTIAL | **PARTIAL** | `cafe-night` 实机对照已显现夜窗缺室内反射，待 N03 局部反射接入 |
| R08 阴影 | FAIL | **FAIL** | 已复现点光半径 `0.025 -> 0.32m` WebGL 零变化，待 N02 尺寸感知软影 |
| R09 多空间 | PARTIAL | **PARTIAL** | 标准双室 5 分量与门洞通过；生产多室与动态门留待 N04 |
| R10 咖啡馆 | PARTIAL | **PARTIAL** | 三天气与 Lab 门洞已切统一物理天空且室内外比贴合参考；可移动桌椅自遮挡、夜窗反射（R06）与软影（R08）仍开放 |
| R11 资产移动 | PARTIAL | **PARTIAL** | TE02 动线回归通过；金属/陶瓷跨空间移动待 N03 |
| R12 自动生产 | PARTIAL | **PARTIAL** | 4 布局预检、同源物理天空生成、SHA-256 失效与重烘已跑通；多建筑批量与反射生产待 N04 |
| R13 独立复用 | NOT_RUN | **NOT_RUN** | 核心门禁未齐备，继续冻结，未启动杂货铺盲测 |
| R14 预算 | PARTIAL | **PARTIAL** | 已补无并行 Blender 的 20 s 同机短测；3×60 s 三轮、真机移动与多建筑调度待 N04 |
| R15 回归 | PASS | **PASS** | `verify-te02.cjs` 全部断言通过，冻结 A8.7/TE01/TE02/TE03 均保持可用 |

---

## 7. Sol High vs Neon High 工程结果对照（仅列事实）

| 维度 | Sol High（基线 `fcb7dbd` / `064624a`） | Neon High（本轮 `TE03-N01`） |
|---|---|---|
| 首次复现旧测试 | 建立并交付 36 组标准件、TE02 回归、Cafe 线性对照与性能基线 | 首次在独立工作树 `4211` 上 36/36 SHA-256 精确复现标准件，完整复现 R08 FAIL、Cafe 3 天气与 TE02 回归 |
| 历史能力继承与退化 | 继承 A4/TE02 六向漫射、接触层、固定灯分烘与 SHA 失效；保留冻结基线 | 零退化继承全部基线；补齐 `region.occluder/canopy` 的解析天光可见度并消除生产 `HemisphereLight` 双重叠加 |
| 假设 → 证据 → 公共改动 | 定位全局 IBL 穿墙与白炉 PMREM 尺寸，先验证标准双室，尚未接入生产天空 | 证伪“PMREM 偏亮”；证实室内镜面漏光、室外缺遮挡、TE02 双重叠加与端墙 X 夹紧 4 项根因；以纯数据契约与共享 GLSL 一次性统一标准件与生产 Lab/Cafe |
| 实机画质与同条件误差 | `aperture-sky-open` 外场 `1.379x`、`cal-overcast` `2.793x`/`1.761x`；`cafe-day` `out_of_cone_wall` `1.735x`、`chair_back` `1.980x` | `aperture-sky-open` 外场 `0.973x`、`cal-overcast` `1.004x`/`1.032x`；`lab-day` 室内墙 `0.985x`/室外碎石 `1.032x`；`cafe-day` `out_of_cone_wall` `1.355x`、`indoor_floor` `0.963x`；`cafe-night` `chair_back` `0.998x` |
| 性能变化（M4 1280×720） | 60 s GPU P95 `14.78 ms`（部分与 Blender 并行）；本次干净复测 `4210` 20 s GPU P95 `14.25 ms`，submit `4.10 ms` | 无并行 Blender 20 s GPU P95 `14.19 ms`（无退化），rAF P95 `16.80 ms`，传输 `-65 KiB`，submit `9.60 ms`（待 N04 三轮长测） |
| 返工 / 人工干预 / 耗时用量 | 耗时与额度未知；不同阶段任务范围不同 | 零架构返工、零人工干预；本地时钟耗时约 35 min；模型档位与 Token 用量未知 |

注：两阶段目标、已知信息与基线条件不等价，以上仅作工程结果对照，不作模型优劣自评。

---

## 8. 复现命令与下一步

```sh
# 1. 生成生产物理天空（校准天空不变）
python3 tools/blender/generate_te03_sky.py --config web/engine/environment-presets.json --out web/assets/te03

# 2. 重烘标准件 5 分量场与 4 套生产光场包
BLENDER=/Applications/Blender.app/Contents/MacOS/Blender
"$BLENDER" -b -t 8 --python-exit-code 1 -P tools/blender/calibrate_te03.py -- --out /tmp/te03-n01-cycles --transport-only
"$BLENDER" -b -t 8 --python-exit-code 1 -P tools/blender/bake_te02.py -- --samples 64

# 3. Chrome 线性采样 + 回归 + Cycles EXR 对照
node tools/visual/capture-te03.cjs http://127.0.0.1:4211 /tmp/te03-n01-webgl
node tools/visual/capture-te03-cafe.cjs http://127.0.0.1:4211 /tmp/te03-n01-cafe
node tools/visual/verify-te02.cjs http://127.0.0.1:4211 /tmp/te03-n01-regression
"$BLENDER" -b -t 8 --python-exit-code 1 -P tools/blender/bake_te02.py -- --skip-bake --linear-references --references /tmp/te03-n01-cafe --views cafe-day cafe-overcast cafe-night lab-day
python3 tools/visual/compare_te03.py /tmp/te03-n01-webgl /tmp/te03-n00-cycles /tmp/te03-n01-report
python3 tools/visual/compare_te03.py --cafe /tmp/te03-n01-cafe /tmp/te03-n01-cafe /tmp/te03-n01-cafe-report
```

**下一步（N02 · R08 尺寸感知阴影）**：在共享渲染层引入 WebGL2 尺寸感知半影（如 PCSS / 有限光源角直径与半径感知采样），修复点光 `0.025m -> 0.32m` 零变化失败，并验证太阳角直径、点/聚光半影、偏移漏光、透明植被投影及 GPU 成本。
