# TE03 跨 Agent 接力

## 检查点 0　冻结基线、测量契约

- 分支 `te03/physical-rendering-calibration`，从本地 TE02 `e0dea10` / 公开 `7e1bb2a202eb8a87aa62a7c912c5441558767d90` 分出。TE01 `a7da07e`、A8.7 `a450565` 独立保留。4209、4208、4207 已响应。
- 执行者 Codex，具体模型/推理档未知。工程计时和额度未知。精确 HEAD 用 `git rev-parse HEAD`，工作树状态用 `git status --short`。TE03 公开映射待首次交付。
- 已核对 TE02 审计、能力台账、共享材质、日夜预设、烘焙及实机工具。TE02 的相对光能、显示不同和单房间近似均有证据。继续保留六向光场、固定灯分量、接触、天气、历史和正式美术冻结。
- 先执行 [渲染契约](../docs/engine/RENDERING_CONTRACT.md) 的 A1。不得以 Cycles 整体观感作为自然光真值。R01/R02 未验证前不改任何生产光照参数。

## 检查点 A　共同线性读回与标准件

- 4210 运行 `TIDEHAVEN_PORT=4210 node tools/serve.mjs`，`/te03.html` 打开物理校准入口。可用 `?scene=analytic&case=white-hdr` 等固定入口。生产入口继续使用 `/te01.html?world=cafe` 或 `?world=lab`。
- `node tools/visual/capture-te03.cjs http://127.0.0.1:4210 /tmp/hs09-te03-browser` 从实际 Chrome / Apple M4 拿到 22 组 RGBA32F 和 sRGB PNG。
- `/Applications/Blender.app/Contents/MacOS/Blender -b -t 8 --python-exit-code 1 -P tools/blender/calibrate_te03.py -- --out /tmp/hs09-te03-cycles --samples 32` 生成匹配的 RGB EXR。关键组另存 Diffuse/Glossy/Transmission 多层 EXR。Blender 5.3 要先选 `OPEN_EXR` 再设 32 位，多层需要 `media_type=MULTI_LAYER_IMAGE`。初版尝试直接设置枚举失败，现已修正。
- `python3 tools/visual/compare_te03.py /tmp/hs09-te03-browser /tmp/hs09-te03-cycles /tmp/hs09-te03-compared` 全部解析基线通过。HDR 白 Lambert WebGL 9.549296、Cycles 9.549296，预期 9.549297。光源叠加最大相对误差 WebGL 小于 1e−7，Cycles 0.105%。色卡 sRGB 128 与线性 128 分别约 0.21587、0.50196。按共同 0 EV D65 Reinhard/sRGB 转换，JS 与 Python 误差至多 1 个 8-bit 码值。
- R01/R02 对解析标准件通过。Cornell、白炉、阴影、透射和相邻空间先建立标准件；多空间和局部反射未通过。阶段门禁见 TE03 审计。A 仅增共享读回和诊断分量，未改正式光照参数。
- 下一步 B 在同一标准件引入可积分的无太阳盘线性 HDR 天空，比较同源天空/太阳分量。此检查点临时目录未推送，发布时仅收录可复测样例、报告和截图。

## 检查点 B　可积分天空、灯锥和 Cornell

- A 实质提交 `1cf1555`。B 添加共源相对 HDR 场、点灯锥边校准和 A4 六向固定灯反弹。生产 Lab/Cafe 仍使用 TE02 正式预设。
- `python3 tools/blender/generate_te03_sky.py` 生成半浮点与 EXR。晴、阴雨和无月雨夜的半球积分在输入的 0.1% 内。相反方位的 Chrome/Cycles 样点分别约 0.3837/0.3838 与 0.2886/0.2886（红）。独立太阳无重复太阳盘。
- `calibrate_te03.py -- --out /tmp/hs09-te03-cycles --scenes cornell --transport-only` 复用 A4 的测量面和 TE02 六向纹理格式。Cornell 开灯后左右墙出现预期色串染，关闭时运行和参考各测点为 0。锥边按 Three 内外锥 cosine 匹配 Blender `spot_blend`，肩部约 0.0453。生产逐灯数据及重烘尚待验证。
- B 门禁 PARTIAL。标准采光盒的运行时全局 IBL 仍穿屋顶/隔墙。室内阴影红约 0.156，Cycles 约 0.051，封门不改变运行全局漫射。下一步优先用有可见性约束的空间光场验证封门，保留数据作为反证。晴天相对能量采用假设输入，暂无实测自然采光绝对标定。
- 白炉实验首版的 32×16 浮点恒定环境低于当前 PMREM 支持的有效尺寸，Chrome 金属/介质均读零。改用已在 HDR 天空路径验证的 128×64 半浮点输入后复测。不得用调高材质或曝光抵消这个错误。

## 检查点 C　分区光场与材质根因

- B 源码 `ceb1cf6`。C 将标准双房间的场分开烘焙和寻址，使用统一 BRDF 和 WebGL2 方向纹理。配置允许开放门洞局部混合，实墙和封闭门不混合。单开间生产着色分支仍使用 TE02 数据格式和所有分量。
- `calibrate_te03.py -- --out /tmp/hs09-te03-cycles --transport-only` 生成 Cornell、开封门天空及开封门灯组共五份场。天窗下半浮点采样改为经过几何可见性的漫反射。标准右室线性 Y 从全局天空约 0.180 降至 0.0673（参考 0.0577），封门为 0.0624（参考 0.0520）。右室单侧灯在开、封、关条件为 0.00233、0.00009、0。
- 白炉 PMREM 修复后 0.70 中性环境内理想粗糙镜面球中心 WebGL 0.69971、参考 0.70000。玻璃正面与斜视已记录，完整房间局部反射仍待做。有限半径点光输出对 WebGL 阴影的变化为零，参考 1.27% 像素变化超过 0.01，R08 明确未过。
- 核心限制是当前 AABB 分区只验证静态门预烘，独立状态的实时门和屋外过渡仍待。后续优先在 `web/engine/region.js:teZone/teInJoin` 量测边界并接生产资产，再接 A6 的盒投影、A4 PMREM 与空间选择。不得用全局加亮替代可见性、曝控或材质责任。

## 检查点 D/E　生产预检、对照与真实 GPU 采样

- `bake_te02.py -- --validate-only` 实际检查四个已有生产布局，`--only lab-sealed --samples 32 --output /tmp/hs09-te03-bake-recheck` 已重新产出一个 58,800 B 包。现有 88 sample 冻结资产继续使用，未改正式材质、曝光或天空，未开始新杂货铺盲测。
- `capture-te03-cafe.cjs` 冻结镜头、天气动画，离线 EXR 使用 `bake_te02.py -- --skip-bake --linear-references --references /tmp/hs09-te03-cafe --views cafe-day cafe-overcast cafe-night`。首次抓取设置雾为空后影响下一种天气，现已在离屏读回后恢复原场景的雾引用。实际三天气都已完成。
- `TE03_SECONDS=60 TE03_REPEATS=1 node tools/visual/benchmark-te03.cjs /tmp/hs09-te03-perf.json` 每版 60 s 一次。另有 15 s 关探针、关接触与关阴影对照，GPU timer 检查 disjoint。试验可用默认三次复测。部分基准期间并行了 Blender，热状态未知。
- `node tools/visual/stress-te03.cjs http://127.0.0.1:4210 /tmp/hs09-te03-stress.json` 测 1/5/10/20 份同资产几何的可见/离屏压力。无逐建筑探针预算或调度。采样与数值见审计。
- 仅工程自检。R03/R06–R10/R14 等仍留有门禁缺口，保持正式美术冻结；不要启动正式盲测或美术。完整检查矩阵和下一步见 TE03 审计。

## 交付映射与重启

- 实质源码 `b615a90`。当前交接 HEAD 通过 `git rev-parse HEAD` 核对。运行 `git status --short` 核对工作树。公开分支预计为 [te03/physical-rendering-calibration](https://github.com/lancelee2026/tidehaven-coastal-study/tree/te03/physical-rendering-calibration)，精确 SHA 由 `git ls-remote https://github.com/lancelee2026/tidehaven-coastal-study.git refs/heads/te03/physical-rendering-calibration` 获取。远端快照的 `.snapshot/files.json` 记录本地交接提交。
- 分别进 `HS09-TE03`、`HS09-TE02`、`HS09-TE01`、`HS09-T01.6-A8.7` 启动 `TIDEHAVEN_PORT=<端口> node tools/serve.mjs`，依次使用 4210、4209、4208、4207。TE03 `/te03.html` 是校准入口，生产场景使用 `/te01.html?world=lab` 或 `?world=cafe`。A8.7 用根路径。
- 依赖 Node、Chrome 与 Playwright（见 `tools/visual/browser.cjs`），Python 的 NumPy、OpenCV EXR 与 Pillow，Blender 5.3。大型 EXR 和原始缓冲在临时目录生成。报告保存哈希，小样随交接提交。
- [截图、线性文件和验证入口](screenshots/te03/INDEX.md) · [审计](../docs/engine/TE03-AUDIT.md) · [36 组量测](../docs/engine/TE03-LINEAR.json) · [性能](../docs/engine/TE03-PERF.json)。
- 优先顺序为修复标准盒的室外量纲残差、有限尺寸阴影、A4/A6 局部镜面与门户，再接生产天空/分区。R03、R06–R10、R14 仍有缺口。核心门禁通过后才冻结引擎用于新建筑复用。负责人尚未验收。

```sh
BLENDER=/Applications/Blender.app/Contents/MacOS/Blender
python3 tools/blender/generate_te03_sky.py
"$BLENDER" -b -t 8 --python-exit-code 1 -P tools/blender/calibrate_te03.py -- --out /tmp/te03-cycles --transport-only
"$BLENDER" -b -t 8 --python-exit-code 1 -P tools/blender/calibrate_te03.py -- --out /tmp/te03-cycles --samples 32
node tools/visual/capture-te03.cjs http://127.0.0.1:4210 /tmp/te03-runtime
python3 tools/visual/compare_te03.py /tmp/te03-runtime /tmp/te03-cycles /tmp/te03-compared
node tools/visual/verify-te02.cjs http://127.0.0.1:4210 /tmp/te03-regression
node tools/visual/benchmark-te03.cjs /tmp/te03-perf.json
node tools/visual/stress-te03.cjs http://127.0.0.1:4210 /tmp/te03-stress.json
```

## 检查点 N00/N01 · 复现基线、室外/室内残差归因与统一物理天空接入生产（Antigravity）

- 执行者：Antigravity（具体模型/推理档/Token 消耗由使用者确认，未知不编造）。时间：2026-12-02 01:37 – 02:12 (+08:00)。环境：Apple M4、Chrome 158 WebGL2 ANGLE/Metal、Node v22.22.1、Blender 5.3.0、Python 3.14.7。
- 起点基线：本地 `064624a`（原实质源码 `b615a90`）/ 公开 `fcb7dbddfbdb956f8845bbf2d20319b00cb7e861`。新建独立工作树 `HS09-TE03-NEON`、分支 `te03/neon-continuation`、端口 `4211`；冻结入口 `4207`（A8.7）、`4208`（TE01）、`4209`（TE02）、`4210`（TE03）均保持未改且独立运行。
- **N00 复现**：36 组标准件 WebGL RGBA32F 与 `docs/engine/TE03-LINEAR.json` SHA-256 **36/36 一致**；Cafe 三天气线性 ROI 与 `TE03-CAFE-LINEAR.json` 复现一致；`verify-te02.cjs` 全项通过；R08（点光半径 `0.025 -> 0.32m` WebGL 零差）确切复现。
- **N01 根因定位与消融**：
  1. 无遮挡水平板实测 PMREM 为解析值的 `0.937x–0.967x`，证伪“PMREM 缩放偏亮”。
  2. 证实室内未遮挡全局镜面 IBL（`radiance`/`clearcoatRadiance`）穿透屋顶漏光（`aperture-sky-sealed` `+0.0056`，`cafe-day` `counter_front` `+0.0041` 占全部残差）。
  3. 证实 `outside-floor` 位于屋顶挑檐下 `z=1.497` 且室外缺乏建筑/挑檐天空可见度遮挡，同时 `aperture` 缺少多天气与太阳反弹通道、且 `fixtures.js` 忽略了 `spec.lambert`。
  4. 证实旧生产 `environment-presets.json` 存在 `JPEG + HemisphereLight` 双重叠加、阴雨虚假太阳、夜间过亮（~30x 无月夜）及端墙 X 采样夹紧 `58 cm`。
- **N01 公共改动与验证**：
  - 以 `generate_te03_sky.py --config web/engine/environment-presets.json --out web/assets/te03` 生成生产物理天空（`.rgba16f` + `.exr` + SHA-256 索引），`environment.js` 与 `bake_te02.py` 共享同源天空与线性 `sunNormal`，移除 `HemisphereLight`；
  - `materials.js` 在 `teWeight > 0` 内以局部方向场 `teRadiance(reflect(-V,N))` 替代户外 `radiance`/`clearcoatRadiance`；
  - `region.js` 新增基于建筑通用 `occluder/canopy` 的解析多边形余弦天空可见度 `teSkyVisibility` 并在室外/过渡区衰减全局 IBL；
  - `calibrate_te03.py` 补全 5 分量场、`bake_te02.py -- --samples 64` 重烘全部 4 套生产包，SHA-256 失效校验保持严格通过。
- **关键实测结果**：
  - `aperture-sky-open`：`outside-floor` `1.379x -> 0.973x`，`room-left` `1.110x -> 1.015x`；`aperture-cal-overcast` `room-left` `2.793x -> 1.004x`，`outside-floor` `1.761x -> 1.032x`；`aperture-sun-only` `room-left` `0 -> 0.930x`；36 组标准件 0 失败，白炉 `0.69971` 无退化。
  - `lab-day` 门洞同屏：室内背光墙 `0.985x`，室外碎石 `1.032x`，室内外亮度比 `3.84x` 对 Cycles `3.67x`。
  - `cafe` 三天气：`day` `indoor_floor 0.963x`、`out_of_cone_wall 1.735x -> 1.355x`；`overcast` 去除假太阳、`chair_back 1.059x`；`night` `chair_back 0.998x`、`indoor_floor 0.952x`。
  - 无并行 Blender 短测（20 s 1280×720 DPR 1）：`4211` GPU P95 `14.19 ms`（对比 `4210` `14.25 ms`，无 GPU 退化），rAF P95 `16.80 ms`，传输 `-65 KiB`。
- **门禁与下一步**：状态仍为 **PARTIAL**，正式美术继续冻结，R13 未启动；R08 仍为 **FAIL**、R06 仍为 **NOT_RUN**。详细数据见 [TE03-NEON-AUDIT.md](../docs/engine/TE03-NEON-AUDIT.md) 与 [te03-n01 图集](screenshots/te03-n01/INDEX.md)。下一步进入 **N02（R08 尺寸感知阴影）**。

## 检查点 N02 · 公共尺寸感知阴影（PCSS）与长尾性能拆解

- 起点：`TE03-N01`（本地 `2e9c417` / 公开 `5b18ef6`），分支 `te03/neon-continuation`，端口 `4211`。保留全部 N01 与冻结基线产物（`4207–4210` 未改）。
- **公共阴影实现**：新增 `web/engine/shadows.js` 并切至 `BasicShadowMap` 原生深度纹理路径，在共享片元层为 **Directional（角直径）**、**Spot（线性深度半径）**、**Point（立方体欧氏距离半径）** 实现统一 WebGL2 PCSS 与接收平面防自阴影偏移；明确声明不支持 `RectAreaLight` 阴影；新增 `high/medium/low/hard` 四档质量与 `no-sky-occ`/`no-spec-approx` 独立诊断开关；移除 `region.js` 中 `teQuadFormFactor` 的局部可变索引数组。
- **关键实测**：
  - 原 R08（`0.025 -> 0.32 m`）：WebGL 像素变化 `> 0.01` 从 `0.00%` 升至 **`1.12%`**（Cycles `1.27%`），`high` 遮挡 10%→90% 半影宽度 `17.26 / 20.78 px`，亮区地面值零漂移。
  - 未见泛化矩阵：`point-r012`（`0.42% / 0.47%`）、`point-r045`（`1.55% / 1.78%`）、`spot 0.02 -> 0.24 m`（`0.81% / 0.96%`）、`sun 0.00918 -> 0.10 rad`（`0.40% / 0.53%`），全部随光源尺寸和遮挡距离单调增长。
  - 生产验证：透明橄榄叶投影、移动道具投影、接触层分离、36 组标准件（`Failures: []`）、Cafe 三天气及 `verify-te02.cjs` 全项通过。
  - 13 组无并行 Blender 隔离性能实测定位了 N01/N02 `submit P99` 阻塞背压阈值（~14.2 ms GPU）；默认切至 `medium`（8 blocker / 12 PCF）后 `cafe-day` GPU P50/P95/P99 为 **`10.19 / 12.34 / 13.19 ms`**、Submit P50/P95/P99 为 **`4.0 / 4.7 / 5.3 ms`**（优于冻结 4210 `11.10 / 13.26 / 14.18 ms`）。
- **门禁与下一步**：整体仍为 **PARTIAL**，正式美术与 R13 继续冻结，A8.7.1/A8.8 保留；R08 推进至 `PARTIAL`（核心缺陷修复，面积光不支持及宽角太阳 1px 根部细节已如实记录，待负责人验收）；R06 仍为 `NOT_RUN`（当前六向场镜面仅为过渡近似）。详细见 [TE03-N02-AUDIT.md](../docs/engine/TE03-N02-AUDIT.md) 与 [te03-n02 图集](screenshots/te03-n02/INDEX.md)。下一步进入 **N03（R05/R06/R07/R11 继承 A4/A6 公共局部反射与盒投影）**。

## 检查点 N03 · 公共局部反射、盒投影视差与玻璃材质响应

- 起点：`TE03-N02`（本地 `7c8d55d` / 公开 `00ef531`），分支 `te03/neon-continuation`，端口 `4211`。保留全部 N01/N02 与冻结基线产物（`4207–4210` 未改）。
- **公共反射与材质改动**：
  - 继承并通用化 A4 局部 HDR/PMREM 与 A6 盒投影/玻璃内外反射：新增 `web/engine/reflections.js`、扩展 `tools/blender/bake_te02.py:bake_reflection`，在建筑局部空间烘焙 5 分量线性 HDR 全景（`256×128`，`[day, overcast, night, sun, fixtures]`，排除玻璃与可移动道具，带 SHA-256 校验），天气 `R` 与灯组 `L` 切换时线性合成并复用 `PMREMGenerator` CubeUV（`0.4–2.1 ms` 一次性开销）；
  - `web/engine/materials.js` 移除 N01 六向漫反射场镜面临时近似，明确分离漫反射/多散射/织物 sheen（六向光场 -> `iblIrradiance`）与镜面/清漆反射（局部盒投影 + 坡屋顶视差 PMREM -> `radiance`/`clearcoatRadiance`，加 Lagarde `computeSpecularOcclusion`）；公共 `glass` 类通过 `teRegionWeightAt(teRoomPoint + teLocalFaceNormal * 0.15)` 自动区分内侧室内倒影与外侧天空反射；同步完成 `ENG-03` 诊断解耦（`no-probe` 不再关闭 `teSkyVisibility`，新增 `no-local-refl`）。
- **关键实测**：
  - Cafe 夜间北窗反射由 N02 `0.00314`（`0.28×` Cycles）提升至 **`0.01196`（`1.06×` Cycles `0.01132`）**，斜视左窗 `1.04×`；`L` 关灯下降 `14.7×`；晴天釉面吧台 `1.03×` Cycles；同一扇窗外侧正确反映室外天空。
  - Lab 6 材质探针（金属 0.08/0.35/0.70、釉面陶瓷、清漆木、玻璃）证实屋顶零蓝天穿漏（`mirror-top` 相对 `no-local-refl` 降低 `18.2×`）、粗糙度对比单调平滑且多散射守恒；门洞 `indirect` 穿行单调连续（`0.0635 -> 0.1522`，最大步差 `0.0195`）；平板旋转 4.3× 方向响应；`cafe-rotated` 反射跟随建筑与日光正确转向；`lab-sealed` 封窗去除蓝天窗口倒影（`B/R` `1.581 -> 0.629`）。
  - 回归与性能：原 36 组标准件 `Failures: []`（白炉 `0.69971`）、N02 11 组阴影 SHA-256 位级一致、`verify-te02.cjs` 全通过；单进程 M4 性能测得局部反射净 GPU 增量 `+0.15–0.33 ms`、`+0 calls`、`+1.16 MiB` VRAM、`+1.22 MiB` 传输；偶发 `GPU P99 ~15 ms` 仍触发 `submit P99` 尖刺如实保留待 N04。
- **技术待办与下一步**：N02 外审 4 项发现已登记至 `art/QUALITY_BACKLOG.md`（`ENG-01`–`ENG-04`，其中 `ENG-03` 已修复待复核）；整体维持 **PARTIAL**、正式美术与 R13 继续冻结、A8.7.1/A8.8 保留。详细见 [TE03-N03-AUDIT.md](../docs/engine/TE03-N03-AUDIT.md) 与 [te03-n03 图集](screenshots/te03-n03/INDEX.md)。下一步进入 **N04**（生产多室探针/光场接线、阴影/反射预算调度与 3×60 s 正式性能门禁）。

## 检查点 N04 · 公共多空间、多建筑共存、动态调度与正式性能（公共引擎候选版）

- 起点：`TE03-N03`（本地 `376cca3` / 公开 `6ca64b2`），分支 `te03/neon-continuation`，端口 `4211`。保留全部冻结入口（`4207–4210`）及 N01/N02/N03 产物。
- **公共能力与生产模块**：
  - 多室光场与多室局部反射：`region.js`、`reflections.js`（`version: 2` 多室 PMREM）、`materials.js` 与 `bake_te02.py` 扩展支持生产多室与门户混合；基于既有 `kit.glb` 模块搭建可复用双室咖啡馆 `cafe-partitioned`（开门）与 `cafe-partitioned-closed`（封门）并完成 Cycles 烘焙；
  - 多建筑共存与资源预算：新增 `web/engine/building-manager.js`、`web/engine/probe-cache.js` 与 `web/worlds/coastal_town_01.json`（`world=town`），4 栋异构建筑共享 GLB 几何/基础贴图与 Shader Programs，独立管理光场、反射、灯组及 LRU `hydrate()`/`evict()`/`dispose()` 预算；
  - 动态阴影调度与显存释放：`shadows.js` 按视锥/距离/光强/滞回动态分配阴影槽位并在降级/零强度时释放 `shadow.map`，彻底解决 4 槽上限参数错位与远景阴影显存泄漏；
  - 修正 N03 断言漏洞：`verify-n03-reflections.cjs` 方向断言移除恒真 `|| westY > 0`，改为严格合取并完成事后阈值审计。
- **实测与正式性能**：
  - 双室门洞 `indirect` 穿行最大单步 `0.01045`，封门太阳反弹降 `256×`；`town` 独立灯组开关降 `>40×` 且邻栋偏差 `<2%`；7 候选聚光灯动态调度稳定锁 4 槽且西/东平滑交接（`slotMismatch=false`）；LRU 淘汰与 `disposeAll()` 纹理 `59 -> 54 -> 57 -> 29` 零泄漏；20 帧运动相机阴影时间稳定性通过（日/夜均值步差 `0.00177` / `0.01157`）。
  - 3×60 s 正式 `cafe-day`（Apple M4 `1280×720 DPR 1`，全程 Nominal 热态）：GPU P95 `12.39–13.39 ms` / P99 `13.43–13.89 ms`，Submit P99 `4.60–5.50 ms`，rAF P95 `16.70–16.80 ms`（彻底消除 N03 `submit P99` 尖刺）；1/5/10/20 栋真实多建筑压测探针+反射 VRAM 封顶 `7.74 MiB`，1–5 栋同屏 60 fps、10 栋 30 fps、20 栋同屏受未合批 `4,940` Draw Calls 限制降至 15 fps（记入 `ENG-05`）。
  - 回归零退化：36 组标准件 `Failures: []`、N02 11 组阴影 SHA-256 位级一致、修复后 N03 反射套件通过、`verify-te02.cjs` 全通过。
- **门禁与等待决策**：整体维持 **`PARTIAL`**，正式美术、N05 与 **R13 独立复用盲测**严格冻结，由负责人与外审根据 [TE03-N04-AUDIT.md](../docs/engine/TE03-N04-AUDIT.md)、[PRODUCTION_PIPELINE.md](../docs/engine/PRODUCTION_PIPELINE.md) 与 [te03-n04 图集](screenshots/te03-n04/INDEX.md) 决定是否批准引擎冻结并放行 R13。

## 检查点 R13 · RC1 冻结引擎独立建筑生产验证（`coastal_grocery_01`）

- **起点与隔离**：以 N04 RC1（本地 `cc645d8` / 公开 `2bebb01`）为硬冻结基线，在独立工作树 `HS09-R13-GROCERY`、分支 `te03/r13-grocery`、端口 `4212` 执行；`4207–4211` 保持原样未动。先记录 70 个冻结文件 SHA-256 并提交预登记（`d969c33`），再进行首次烘焙与渲染。
- **冻结证明（F01）**：交付前复核 70/70 冻结文件 SHA-256 零偏差、`git diff cc645d8 -- <all frozen paths>` = `0 B`；未修改任何 `web/engine/*`、`bake_te02.py`、Three.js 依赖、环境预设或历史世界/测试阈值。
- **生产与烘焙（F02/F07）**：搭建西 2 开间营业区 + 东 1 开间储藏间、3 吊灯 `coastal_grocery_01`（`70` 实例、`21/21` 现有目录资产 `100%` 复用）；冻结 `bake_te02.py --validate-only` `2.6 s` 一次通过，双态烘焙 `grocery` / `grocery-closed` 耗时 `64.93 s`，重烘 SHA-256 逐字节一致，陈旧包明确拒绝，零运行报错。
- **核心验证结果（F03–F09）**：
  - F03：12 视图 × 46 预登记 3D 锚点 ROI（Chrome RGBA32F vs Cycles 32-bit EXR 64 spp），41 个 `Y >= 0.01` 有意义测区中位相对误差 `12.86%`、均值 `18.38%`，`35/41` 落在 `30%` 观察线内（6 项超线及 5 项极暗测区全数保留，含雨夜盆栽叶片 `146.7%` 偏亮发现）；
  - F04/F05/F06：双室开态门洞平滑过渡（最大步差 `11.1%`）、封门隔离有效；`test-chair`/`test-plant` 四站迁移 `zeroMaterialEdits=true`；三栋共存（`grocery-main + cafe-duplex + lab-studio`）独立灯组零串扰（`0.000000`），`maxActive 3->2->3` 淘汰/恢复窗面与曝光差值 `0.0` 且多轮零纹理累积泄漏；
  - F08/F09：M4 `1280×720 DPR 1` 默认 `medium` 独立跑满 `3×60 s` 晴天 + `1×60 s` 雨夜均 **`60.00 fps`**（`rAF P95 = 16.70 ms <= 16.9 ms`，热态全程 `Nominal`），三栋共存 30 s 晴/夜亦 `60.00 fps`；原 36 组标准件（36/36 位级一致、`Failures: []`）、N02 11 组阴影（11/11 位级一致）、修复后 N03、TE02 与 N04 全量零回归。
- **真实暴露的 RC1 边界**：已登记 `ENG-06`（`start.js:WORLD_FILES` 硬编码）、`ENG-07`（`bake_te02.py:PACKS` + 全局 `assetsSHA256` 阻断独立新 GLB）与 `ENG-08`（`WORLD_IDS` 硬编码与夜间盆栽双面叶片偏亮）。
- **状态与下一步**：R13 自评 **`READY_FOR_OWNER_REVIEW`**，引擎整体维持 **`PARTIAL`**，禁止自动进入 TE04/N05；待负责人与外审根据 [R13-AUDIT.md](../docs/engine/R13-AUDIT.md) 决定是否授权小规模 RC2 工具补丁或放行下一阶段。

## 检查点 TE-RC2 · 产品级照明、可摆放发光物品与 Plan A 路线验证

- **隔离环境**：独立工作树 `HS09-TE-RC2`、分支 `te-rc2/product-lighting`、端口 `4213`（保留 `4207–4212` 及 R13 `7cabfa5` / N04 `2bebb01` 原样未改）。先完成 4212 A0 根因复现与验收预登记提交 `5d6768f`。
- **A0→A1 关键成果**：
  - 根治天气切换主线程冻结（`383–866 ms → 16.8 ms`，`programsDelta = 0`，PMREM 缓存 `0.0 ms`）；
  - 根治墙面阴影锯齿与静止阴影蠕动（2×2 双线性深度比较 PCSS + 零光强片元提前返回 + 太阳纹素对齐 + 移除 4 Hz 盲目重绘，纯影区静帧跳变 `0.000000`）；
  - 修正建筑透明玻璃雾感（`roughness 0.14 → 0.035`）；
  - 建成可移植声明式灯具契约 `web/assets/rc2/luminaires.json`、公共运行层 `web/engine/luminaires.js`（房间级墙体隔离动态局部间接光 + 手电射线 VPL 反弹 + 0/1/3/6/8 预算降级 + 最小保存/恢复）与 4 款 Blender 可复现正式灯具 `web/assets/rc2/luminaires.glb`（台灯、落地灯、手电、烛台）+ 升级吊灯共 5 类；
  - 修复 `ENG-06`（`worlds.json`）、`ENG-07`（按包哈希不破坏旧包）、`ENG-08a`（`bake_te02.py` 泛化）；`ENG-08b`（夜间盆栽材质分类）如实留 `OPEN`。
- **关键实测**：动态台灯邻墙间接 `+0.01768 Y`、手电定向偏移 `+0.14606 Y`、烛台移除残光 `0.000000`、杂货铺封墙穿透 `0.000000`、Cycles 4 动态灯全画幅 `0.1821` 对 WebGL `0.1458`；M4 咖啡馆 6 灯 `60.00 fps`（3×60s 夜 + 60s 晴，Nominal）、杂货铺 7 灯 `55.35 fps`、三栋共存含动态灯 `38.05–41.31 fps`（登记 `ENG-09`）；36 组标准件 `Failures: []`、N02 11 组尺寸阴影单调通过、N03/TE02/N04 全量通过。
- **决策建议与状态**：G1 `PARTIAL`、G2（灯具）`READY_FOR_OWNER_REVIEW`、G3 `PARTIAL`；建议保留 **Plan A（Three.js）**，不自动进入 TE04 或 Plan B，待负责人实机交互走动最终签收（详见 [RC2-AUDIT.md](../docs/engine/RC2-AUDIT.md)）。

## 检查点 TE-RC2-FINAL · 照明根因诊断、唯一收口（Plan A 冻结）与 Plan B Godot 实机对照

- **隔离环境与基线**：独立工作树 `HS09-TE-RC2-FINAL`、分支 `te-rc2/final-lighting`、Plan A 端口 `4214`、Plan B 最小工程 `experiments/planb-godot/`（Godot 4.7.2 Forward+ Metal）；完整保留 `4207–4213`、RC2（`47fd5e9`）、R13（`7cabfa5`）与 N04（`2bebb01`）零改动。先提交预登记 `065358e`。
- **F0 核心根因证据（[RC2-FINAL-F0-DIAGNOSIS.json](../docs/engine/RC2-FINAL-F0-DIAGNOSIS.json)）**：
  1. 玻璃三态双端实测（含重烘临时探针）：原玻璃半分辨率透射致窗景暗化 `-45%` 且每帧翻倍全场景 Draw Pass，离线未绕过 `Is Diffuse Ray` 阻挡 `71%` 直接天光；但**纯 Cycles 无玻璃（`C_no_glass`）**室内墙面在锁定 `0 EV` 仍仅 `0.0197 Y` 对室外日照灰泥 `0.8315 Y`（`3.8–5.4 EV` 动态范围落差），证明白天偏暗主因是缺物理眼适应而非 6 向探针漏算。
  2. 逐灯实测定位：台灯无阴影点光穿桌（地板 `3.00×` Cycles）、烛台过亮及点光 4-tap 波点噪环、吊灯 `penumbra` 烘焙/运行不一致，及原动态反弹缺表面反照率与家具遮挡响应。
- **Plan A F1 唯一有限收口实测（`4214`，已冻结）**：
  - 清晰薄玻璃 + 重烘 `cafe` + 物理眼适应 + 上下双开口灯罩 + 缓存射线反照率反弹 + 平滑点光 PCSS：6 项夜间 ROI 误差收敛至 `4.0%–30.2%`（`left_wall_indirect` `4.0%`、`upper_wall_bounce` `9.3%`、`table_lamp_floor_pool` `9.1%`），白/黑/红墙响应 `-83.3%` / `15.98×`，单栋咖啡馆/杂货铺均达 **`60.00 fps`**，慢走/移灯 `60.06/60.08 fps`，天气切换稳锁 `16.8 ms / 0` 重编译；
  - **未达标项（触发 Plan B 停止条件）**：三栋共存晴天 **`44.54 fps < 45 fps`**（`ENG-09`）、风动植物影仍 `worstMax=0.38–0.45`、复杂家具间接遮挡受限，且透明玻璃引起 `N03` 夜窗镜面反射回归（`ENG-10`）；36 标准件、N02 11 阴影、TE02、N04 通过，`ENG-08b` 留 `OPEN`。
- **Plan B Godot 4.7.2 Forward+ Metal 最小同场景对照（[RC2-FINAL-PLANB-GODOT.json](../docs/engine/RC2-FINAL-PLANB-GODOT.json)）**：
  - 复用既有 GLB、世界 JSON 与 `luminaires.json`（仅 `260` 行 GDScript，0 离线烘焙、0 自定义渲染 Shader），实测晴天真实木地板暖反弹与接触 AO、夜间移动/旋转灯具多跳 SDFGI+SSIL 实时跟随、家具间接遮挡 **`-90.7%`**（对 Cycles `-92.2%`）、天气切换 **`16.66 ms`**、单栋 **`60.00 fps`**、三栋共存 **`59.90 / 60.00 fps`**（`822 ms` 加载，`663.3 MB` VRAM）。限制：Web Compatibility 不支持 Forward+ SDFGI/SSIL；旧 GLB 中 2 张贴图需改为标准 PNG/JPEG 导出（`ENG-10`）。
- **状态与等待负责人决策**：整体仍 `PARTIAL`；详见 [RC2-FINAL-AUDIT.md](../docs/engine/RC2-FINAL-AUDIT.md) 与 [rc2-final 图集](screenshots/rc2-final/INDEX.md)。未获批准不启动全量迁移、TE04、RC3 或正式美术。

## 检查点 TE-G01 · Godot 4.7.2 Forward+ 原生生产候选验证（未批准全量迁移）

- **隔离环境与基线**：独立工作树 `HS09-TE-G01`、分支 `te-g01/godot-pilot`，从冻结 `TE-RC2-FINAL`（本地 `a5c996e` / 公开 `80398d9`）分出；冻结入口 `4207–4214` 与 `web/assets/` 零修改。先提交预登记 `da4234f`（[TE-G01-PREREGISTRATION.md](../docs/engine/TE-G01-PREREGISTRATION.md)）。
- **干净检出工程与标准化资产**：`godot/` 模块化 7 脚本共 `2,124` 行（`wc -l` 实测；同期纠正上轮 `experiments/planb-godot/main.gd` 实为 `718` 行），零绝对路径、显式 `preload()` 零 `.godot/` 缓存依赖，冷加载 `122–248 ms`；`tools/godot/prepare_godot_assets.py`（`225` 行）输出 glTF 2.0 Core-Spec `godot/assets/glb/{kit,props,luminaires}.glb`，彻底修复 2 张损坏贴图（25/25 资产、64/64 咖啡馆、70/70 杂货铺 0 缺失、0 白盒、0 贴图报错；保留上游 1 条 `props.glb` 双 UV 告警与退出 7 纹理 RID 警告）。
- **实机功能与视觉校准**：完整第一人称 `CharacterBody3D` 环视/走动/碰撞、可开关铰链门（`E`）、手持手电（`F`）、5 类灯具单灯/摆放/移位/旋转/开关/移除/`user://` 存取（`4/4 exactMatch`，全移除残光 `0.0000`）；天气切换刷新 SDFGI 级联并降低夜海雾能彻底消除夜间灰蓝亮带；物理清漆窗玻璃兼顾白天清透与夜间烛火/灯斑反射；杂货铺零特供代码复用且封墙储藏间 `4.6×` 隔离；静止阴影零闪烁（`pixelsOver004 = 0`）。
- **诚实边界与无竞争 M4 压测（`Time.get_ticks_usec()`）**：如实验证 SDFGI 动态家具（`-0.0013`）与实时门扇不阻断静态体素间接反弹（记 `ENG-11`）并附局部 `VoxelGI`（`571.3 ms`）对照；720p 单栋 `3×60 s` 与三建筑昼/夜各 `60 s` 均 **`60.00 fps`**、互动+6 次切天气 **`59.94 fps`**（单帧峰值 `21.26 ms`）、Low 档省 `-306 MB` VRAM；1080p 三建筑晴 **`60.06 fps`**，单栋 6 灯夜 **`57.16 fps`**（`1.15 GB` VRAM）；Godot Metal `gpuMs=0.0` API 局限与 Windows/低配/移动 `NOT_RUN` 均如实登记。
- **状态与决策等待**：自评 **`READY_FOR_OWNER_REVIEW`**，整体仍 **`PARTIAL`**；所有历史 `OUT/PROP/ARCH/LGT/WET/ENG` 与 `A8.7.1/A8.8/R01–R15` 原样保留不自动关闭。详见 [TE-G01-AUDIT.md](../docs/engine/TE-G01-AUDIT.md) 与 [te-g01 图集](screenshots/te-g01/INDEX.md)。未获负责人批准不启动全量迁移、TE04 或正式美术。

## 检查点 TE-G02 · Godot 4.7.2 Forward+ 正式生产转轨与海边小屋一期迁移

- **隔离环境与基线**：从 TE-G01（本地 `8d7d23b` / 公开 `ad7ea80`）新建工作树 `HS09-TE-G02`、分支 `te-g02/production-transition`；冻结 Three.js `4207–4214` 与 `web/` 零修改。锁定 Godot `4.7.2.stable.official.ed1daf0bf` Forward+ Metal。
- **P0 自包含发行与双端导出**：`tools/godot/sync_godot_resources.py` 单一源确定性同步全部数据/天空/GLB/清单（SHA-256 + `art/credits.json` 许可）至 `godot/assets/`，7 个 GDScript（`2,831` 行 `wc -l`）100% 脱离 `repo_root`；实际导出 macOS Universal `.app`（`332 MB`）与 Windows x86_64 `.exe`（`273 MB`，Windows 实机 `NOT_RUN`）。macOS `.app` 复制至 `/tmp/te-g02-detached-app/` 脱离源码仓库启动冒烟全通过（首次冷启 `13.49 s`，二次启动 `2.23–2.65 s`，存档 5/5 精确一致，0 资源报错）；10× 三场景循环（30 次）`nodeCount=490 / objectCount=2436 / vram=1101.0 MB` 零泄漏，退出时 Metal 底层恒定 `7` 纹理 RID 告警留档 `ENG-12`。
- **P0 公共物品摆放契约与手持手电共享**：`items_contract.json` v1.0.0 统一定义支撑面/尺寸/配光，手持手电 100% 共享契约；原生射线 + 支撑面类型 + `BoxShape3D` 重叠 + 高台面防悬空 9/9 通过（彻底废除无命中固定高度 fallback，失败移动保原位，跨世界存档不串档）。
- **P1 海边小屋一期迁移与性能**：从只读 `A3/A5/A8.5/A8.7` 资产确定性构建 `cottage_a87_phase1.glb`（415 有效网格，零白盒、零小屋专属 GI/曝光/补光），接入 `HeightMapShape3D` 坡地碰撞与前门/卧室移门（修复 `AnimatableBody3D` 开门残留碰撞 Bug，真实物理走动自庭院穿前门入室通过）；独立 macOS `.app` 实测 720p 小屋 60 s 真实行走 **`112.52 fps`**、夜间 14 灯 **`79.16 fps`**、三建筑共存 60 s **`118.34 fps`**，1080p 小屋晴天行走 **`59.34 fps`**、夜间 14 灯 High **`43.22 fps`**（小屋 215 未合图贴图 `1.93–2.09 GB` VRAM 与 1080p 夜间多灯预算登记 `ENG-12`）；全部历史待办与后续顺序（海洋/雨窗/壁炉 → 正式美术与猫咪 → 生活闭环 → 小镇扩展）完整保留。详见 [TE-G02-AUDIT.md](../docs/engine/TE-G02-AUDIT.md) 与 [te-g02 图集](screenshots/te-g02/INDEX.md)。
