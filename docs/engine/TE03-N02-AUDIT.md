# TE03 续接审计 · N02 公共尺寸感知阴影（PCSS）与长尾性能拆解

接力编号：`TE03-N02` ｜ 状态：**PARTIAL（负责人待验收，正式美术继续冻结，R13 未启动）**

## 1. 检查点元信息与保留基线

| 项 | 实际记录 |
|---|---|
| 起点提交 | 本地 `2e9c417` / 公开 `5b18ef6`（`te03/neon-continuation`，TE03-N01 检查点） |
| 原 TE03 冻结基线 | `fcb7dbddfbdb956f8845bbf2d20319b00cb7e861`（`te03/physical-rendering-calibration`，未修改） |
| 保留产物 | 原 36 组标准件、TE03 历史审计/图集、N01 审计/图集及 A8.7(`4207`)/TE01(`4208`)/TE02(`4209`)/TE03(`4210`) 冻结入口全部保留未改 |
| 运行环境 | Apple M4；Chrome 158 WebGL2 ANGLE/Metal；Node `v22.22.1`；Blender `5.3.0`；Python `3.14.7` |
| 模型/推理档/Token/热状态 | 由使用者确认 / 未知（不编造） |

---

## 2. 公共实现方案（无逐建筑/逐家具/逐植物调参）

在共享引擎层新增 [shadows.js](file:///Users/lancelee/Desktop/编程/海边小屋/HS09-TE03-NEON/web/engine/shadows.js) 并接入 [materials.js](file:///Users/lancelee/Desktop/编程/海边小屋/HS09-TE03-NEON/web/engine/materials.js)、[environment.js](file:///Users/lancelee/Desktop/编程/海边小屋/HS09-TE03-NEON/web/engine/environment.js)、[start.js](file:///Users/lancelee/Desktop/编程/海边小屋/HS09-TE03-NEON/web/engine/start.js) 与 [fixtures.js](file:///Users/lancelee/Desktop/编程/海边小屋/HS09-TE03-NEON/web/lab/calibration/fixtures.js)：

- **底层深度路径**：切换 `renderer.shadowMap.type = T.BasicShadowMap`，复用 Three.js r185 原生 24/32-bit 硬件 `DepthTexture` / `CubeDepthTexture`（`compareFunction = null`，零额外渲染 pass、零额外显存），在统一片元阴影模块中读取原始遮挡深度并执行 WebGL2 PCSS。
- **适用光源类型与几何公式（零经验倍率）**：
  1. **DirectionalLight（太阳）**：读取 `angularDiameter`（生产默认 `0.00918 rad` ≈ `0.526°`，与 `bake_te02.py` / `calibrate_te03.py` 同源），由正交深度差算得精确半影 UV 半径 `r_uv = (z_r - z_b) · (far - near) · tan(θ/2) / orthoWidth`。
  2. **SpotLight（室内吊灯等聚光）**：读取物理半径 `lightRadius`（生产默认 `0.015 · scale` m，与 `bake_te02.py` 同源），将透视深度线性化为 `d_eye = n·f / (f - d·(f - n))`，按相似三角形求得 `r_uv = (R / (2 tan α)) · (d_r - d_b) / (d_b · d_r)`。
  3. **PointLight（立方体深度图点光）**：读取物理半径 `lightRadius`（米），将立方体各面轴向深度还原为旋转不变的欧氏距离 `d_B = z_axis / max(|s_x|, |s_y|, |s_z|)`，并按 `θ_penumbra = (R / d_r) · (d_r - d_b) / d_b` 采样切平面 Vogel 旋转盘。
  4. **不支持范围（明确声明）**：Three.js WebGL2 不提供 `RectAreaLight` 原生阴影图，**面光源（Area Light）不在 N02 支持范围内**。
- **防斜平面自阴影与漏光**：
  - 点光使用解析接收平面距离 `d_plane(s) = (v · n) / (s · n)`，在任意斜角大半径下消除平地面自遮挡痤疮；
  - 太阳与聚光使用带轮廓跃变保护（`|ddx.z| > 0.004 || |ddy.z| > 0.004` 回退为 `0`）的屏幕空间深度斜率，避免墙脚 2×2 像素块跳变漏光；
  - 保留接触层（[contact.js](file:///Users/lancelee/Desktop/编程/海边小屋/HS09-TE03-NEON/web/engine/contact.js)）与材质 AO 职责：接触层仅衰减间接光场，不叠加到直接光实时阴影，无重复遮蔽。
- **画质档位与隔离诊断**：
  - 提供 4 档公共阴影画质（`?shadowQuality=high|medium|low|hard`）：`high`（12 blocker / 16 PCF）、**`medium`（默认，8 / 12）**、`low`（6 / 8）、`hard`（1-tap 对照基线），含无遮挡 early-out（0 PCF tap）与近接触细半影 5-tap 快路径；
  - 消除 [region.js](file:///Users/lancelee/Desktop/编程/海边小屋/HS09-TE03-NEON/web/engine/region.js) 中 `teQuadFormFactor` 的局部可变索引数组 `vec3[5]`（改为无数组单遍边积分）并增加 15 m 远场 early-out；
  - 在 [materials.js](file:///Users/lancelee/Desktop/编程/海边小屋/HS09-TE03-NEON/web/engine/materials.js) 与 [te01.html](file:///Users/lancelee/Desktop/编程/海边小屋/HS09-TE03-NEON/web/te01.html) 中新增 `no-sky-occ`、`no-spec-approx` 独立诊断开关，与 `no-probe`、`no-contact`、`no-shadow` 完全隔离。

---

## 3. 实测验证结果（区分数据采集、自动断言与物理验证）

> **声明**：`Failures: []` 仅表示既有解析/色卡/白炉自动脚本断言通过，**不代表全部物理门禁（R01–R15）通过**。下文分别列出原 R08 样例、未参与调参的新尺寸/光源矩阵、生产实景与已知余项。

### 3.1 原 R08 失败样例与未参与调参矩阵（Chrome RGBA32F vs 64-sample Cycles EXR）

测试集见 [n02-shadow-cases.json](file:///Users/lancelee/Desktop/编程/海边小屋/HS09-TE03-NEON/tools/visual/n02-shadow-cases.json)，完整原始剖面与 SHA-256 见 [TE03-N02-SHADOWS.json](file:///Users/lancelee/Desktop/编程/海边小屋/HS09-TE03-NEON/docs/engine/TE03-N02-SHADOWS.json)：

| 对照组 | 光源类型 | WebGL `> 0.01` 像素占比 | Cycles `> 0.01` 像素占比 | 说明 |
|---|---|---:|---:|---|
| 原 R08 (`0.025 -> 0.32 m`) | Point | **1.12%**（原 **0.00% FAIL**） | 1.27% | 根源修复，亮区地面值 `0.27317 / 0.23094 / 0.16970` 无漂移 |
| 未见半径 (`0.025 -> 0.12 m`) | Point | **0.42%** | 0.47% | 未参与调参的中间尺寸 |
| 未见半径 (`0.025 -> 0.45 m`) | Point | **1.55%** | 1.78% | 未参与调参的大尺寸 |
| 聚光 (`0.02 -> 0.24 m`) | Spot | **0.81%** | 0.96% | 透视线性深度相似三角形 |
| 太阳 (`0.00918 -> 0.10 rad`) | Sun | **0.40%** | 0.53% | 角直径正交深度半影 |

固定扫描线 10%→90% 线性半影宽度（像素，`raised` 中距遮挡 vs `high` 远距遮挡）：

| 用例 | `raised` WebGL / Cycles (px) | `high` WebGL / Cycles (px) | 单调趋势 |
|---|---:|---:|---|
| `point-r0025` | 2.87 / 2.77 | 1.83 / 2.11 | 锐利基线 |
| `point-r012`（未见） | 2.85 / 3.43 | **6.86 / 7.37** | 随距离/半径增宽 |
| `point-r032` | 4.70 / 7.61 | **17.26 / 20.78** | 随距离/半径增宽 |
| `point-r045`（未见） | 5.46 / 10.55 | **25.75 / 30.02** | 随距离/半径增宽 |
| `spot-r002` | 2.37 / 2.71 | 2.28 / 1.88 | 锐利基线 |
| `spot-r024` | 4.05 / 5.96 | **11.95 / 15.37** | 随距离/半径增宽 |
| `sun-r0009`（真实太阳） | 3.12 / 3.29 | 2.20 / 2.50 | 锐利基线 |
| `sun-r010`（宽角太阳） | 4.73 / 5.64 | **7.48 / 8.69** | 随距离/角直径增宽 |

### 3.2 画质档位量化取舍（`point-r032` 精度 + `cafe-day` 实时成本）

| 档位 | Blocker / PCF Taps | `high` 半影宽 (px) | 全图平均误差 vs Cycles | `cafe-day` GPU P50/P95/P99 (ms) | `cafe-day` Submit P50/P95/P99 (ms) |
|---|---|---:|---:|---|---|
| `high` | 12 / 16 | 17.77 | 0.000366 | 12.26 / 14.33 / 14.84 | 3.8 / **11.1 / 18.6**（触发背压） |
| **`medium`（默认）** | **8 / 12** | **17.26** | **0.000379** | **10.19 / 12.34 / 13.19** | **4.0 / 4.7 / 5.3** |
| `low` | 6 / 8 | 17.51 | 0.000394 | 11.24 / 12.73 / 13.12 | 3.8 / 4.5 / 4.8 |
| `hard` | 0 / 1 | 1.14 | 0.000706 | 8.59 / 10.79 / 11.46 | 3.9 / 4.7 / 5.1 |
| 冻结 `4210` (PCF) | 0 / 5 | — | — | 11.10 / 13.26 / 14.18 | 3.4 / 4.1 / 4.6 |

### 3.3 透明植被、移动道具与回归

- **透明植被投影**：[webgl-lab-foliage-shadow.jpg](file:///Users/lancelee/Desktop/编程/海边小屋/HS09-TE03-NEON/handoff/screenshots/te03-n02/webgl-lab-foliage-shadow.jpg) 确认 `alphaTest=0.53` 橄榄树叶片在 `BasicShadowMap + PCSS` 下正常投射细碎叶影，近柱脚锐利、高树冠微柔，无块状锯齿或穿帮。
- **移动资产与接触层分离**：[webgl-lab-moved-props-shadow.jpg](file:///Users/lancelee/Desktop/编程/海边小屋/HS09-TE03-NEON/handoff/screenshots/te03-n02/webgl-lab-moved-props-shadow.jpg) 确认移动椅/岩石/盆栽/中性球体随位移实时更新 PCSS 投影，与间接接触层职责分离。
- **既有回归**：36 组标准件（[TE03-N02-LINEAR.json](file:///Users/lancelee/Desktop/编程/海边小屋/HS09-TE03-NEON/docs/engine/TE03-N02-LINEAR.json)）自动断言 0 失败（白炉 `0.69971`、叠加 `8.07e-9` 无退化）；`verify-te02.cjs`（[TE03-N02-TE02-REGRESSION.json](file:///Users/lancelee/Desktop/编程/海边小屋/HS09-TE03-NEON/docs/engine/TE03-N02-TE02-REGRESSION.json)）全项通过；Cafe 三天气线性值与 N01 一致（`cafe-day indoor_floor 0.966x`，`cafe-night chair_back 1.001x`）。

---

## 4. N01/N02 长尾性能（P95/P99）拆解与归因

完整 13 组无并行 Blender 实测数据见 [TE03-N02-PERF.json](file:///Users/lancelee/Desktop/编程/海边小屋/HS09-TE03-NEON/docs/engine/TE03-N02-PERF.json)（Apple M4，1280×720 DPR 1，`disjoint = 0`，热状态未记录）：

| 测试项（`4211` `cafe`） | rAF P50/95/99 | Submit P50/95/99 (常规 / 重绘帧 P95) | GPU P50/95/99 (ms) |
|---|---:|---:|---:|
| `4210` 冻结 `day` (PCF) | 16.7 / 16.7 / 16.8 | 3.4 / 4.1 / 4.6 (`4.0 / 4.5`) | 11.10 / 13.26 / 14.18 |
| `4210` 冻结 `night` (PCF) | 16.7 / 16.7 / 16.8 | 3.5 / 9.1 / 10.0 (`9.1 / 9.9`) | 11.23 / 13.13 / 13.87 |
| `4211` `day` `high` (12/16) | 16.7 / 16.8 / 16.8 | 3.8 / **11.1 / 18.6** (`11.1 / 5.3`) | 12.26 / 14.33 / 14.84 |
| **`4211` `day` `medium`（默认 8/12）** | **16.7 / 16.8 / 16.8** | **4.0 / 4.7 / 5.3** (`4.6 / 5.3`) | **10.19 / 12.34 / 13.19** |
| **`4211` `night` `high`（双聚光 PCSS）** | **16.7 / 16.8 / 16.8** | **3.6 / 4.2 / 4.5** (`4.2 / 4.4`) | **11.66 / 13.07 / 13.57** |
| `4211` `day` `high` + `no-shadow` | 16.7 / 16.7 / 16.8 | 3.5 / 4.1 / 4.5 | 11.21 / 12.68 / 13.24 |
| `4211` `day` `high` + `no-sky-occ` | 16.7 / 16.7 / 16.8 | 4.0 / 4.7 / 5.0 | 10.62 / 12.40 / 12.74 |
| `4211` `day` `high` + `no-spec-approx` | 16.7 / 16.7 / 16.8 | 3.7 / 4.4 / 4.9 | 11.50 / 14.27 / 15.06 |
| `4211` `day` `high` + `no-probe` | 16.7 / 16.7 / 16.8 | 4.0 / 5.3 / 12.9 | 10.31 / 13.71 / 14.86 |
| `4211` `day` `high` + `no-contact` | 16.7 / 16.8 / 16.8 | 5.9 / 16.6 / 19.7 | 11.41 / 14.47 / 15.92 |

**归因结论**：
1. **长尾根因**：并非单帧阴影图重绘（`shRebuild = 5.3 ms` 反低于 `steady = 11.1 ms`），而是当单帧 GPU P95 逼近/超过 ~14.2 ms 时，ANGLE/Metal 命令队列触发同步背压，使 CPU `renderSubmit` 阻塞等待一帧（P99 跳至 `16.8–18.6 ms`）。
2. **关键成本热点**：`high` 档 PCSS（`+1.65 ms` GPU）与室外 `teSkyVisibility`（`+1.93 ms` GPU）叠加将 `cafe-day` GPU 推至 `14.33/14.84 ms` 触发背压；将默认档位设为 `medium`（8/12）并去除 `region.js` 局部数组后，`cafe-day` GPU P95/P99 降至 **`12.34 / 13.19 ms`**（低于冻结 4210 的 `13.26 / 14.18 ms`），`submit P95/P99` 同步回落至 **`4.7 / 5.3 ms`**。
3. **未关闭性能余项**：本轮为 12–18 s 隔离短测且未记录热状态，`no-contact` 在 `high` 档下仍出现随机背压波动（GPU P99 `15.92 ms`）；3×60 s 正式三轮长测、移动端真机与多建筑预算留待 N04。

---

## 5. R01–R15 门禁状态与已知局限

- **R08 阴影**：从 `FAIL` 推进至 **`PARTIAL`**（核心半影零响应缺陷已修复，三类光源及未见半径/距离验证通过；但 **不支持 `RectAreaLight` 阴影**、极端宽角太阳 `0.10 rad` 下无倒角直角根部存在约 1px 细点、且负责人独立验收未完成，不虚报 PASS）。
- **R01/R02/R04/R15**：`PASS`（工程自检，无退化）。
- **R06 局部反射**：仍为 **`NOT_RUN`**（当前六向漫反射场用于室内镜面仅为 N01 过渡近似，下一里程碑 **N03** 继承并通用化 A4 局部 EXR/PMREM 与 A6 盒投影）。
- **R13 独立复用**：仍为 **`NOT_RUN`**（冻结，未启动杂货铺盲测）；A8.7.1、A8.8 全部遗留问题继续保留。
- **其余 R03/R05/R07/R09/R10/R11/R12/R14**：保持 **`PARTIAL`**。
