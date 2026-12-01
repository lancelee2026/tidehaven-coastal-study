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
