# TE02 跨 Agent 接力

## 检查点 0　冻结与历史审计

- 分支 `te02/directional-light-transport`，从 TE01 本地交接 `69074b3` 分出。本页随审计提交，精确 HEAD 以 `git rev-parse HEAD` 为准。
- 执行者 Codex，模型标签未知。TE02 尚无公开提交。TE01 公开 `a7da07e`，A8.7 公开 `a450565`。两个冻结工作树原样保留。
- 最后检查的运行入口为 TE01 4208 和 A8.7 4207，HTTP 均为 200。分别从 `HS09-TE01`、`HS09-T01.6-A8.7` 执行 `TIDEHAVEN_PORT=4208/4207 node tools/serve.mjs`，每次用对应单个端口。
- 已读取 TE01 和历史光照源码、Cycles 生成脚本及实际探针数据，登记在 `docs/engine/CAPABILITY_REGISTER.md`。实现、实机和 Cycles 对照待完成，负责人未验收。
- 下一步在 `tools/blender/bake_te02.py` 复用白 Lambert 取样，建立天空、太阳反弹、固定灯反弹通道；在 `web/engine/region.js`、`materials.js` 还原六向场到标准 BRDF。先 Lab，再咖啡馆、旋转及开口变体。
- 禁止回退 TE01 的资产 ID、共享环境、PBR 植被和后台暂停。避免复用小屋坐标补丁和旧增益。现阶段无失败实验。工时和 GPU 资源暂无可靠记录。

## 检查点 1　Lab 六向场与灯组联动

- 本检查点随 `Restore six-axis transport in the shared runtime` 提交。Lab 的代码和烘焙数据已通过真实 Chrome，咖啡馆、旋转和封窗产物在本检查点之后单独验证。公开映射暂缺。
- 最后成功命令在 `HS09-TE02` 执行 `TIDEHAVEN_PORT=4209 node tools/serve.mjs`，入口 `/te01.html?world=lab`。生成命令为 `/Applications/Blender.app/Contents/MacOS/Blender -b -t 8 --python-exit-code 1 -P tools/blender/bake_te02.py -- --samples 88 --only lab`。
- 1280×720、DPR 1 下，Lab 局部点 (0.3, 0.95, 0.55) 的晴天 +X RGB 为 (0.15345, 0.14719, 0.12485)，−X 为 (0.08621, 0.06378, 0.04591)。雨夜 +Y 红通道从开灯 0.08228 降至关灯 0.00233，实时强度 27→0。Lab RGBA16F 58,800 字节。临时日志 `/tmp/te02-lab-smoke.log`、照片 `/tmp/te02-checkpoint-lab.jpg` 尚未上传。
- 已修正 Blender 材质槽切换后原材质丢失的首轮错误。单位标定实测太阳 3 得白 Lambert 0.95493，点轴方向 2 m、25 强度的灯得 1.98915，吻合 3/π 与 25/(4π)。需避免恢复旧亮度增益。
- 下一步核对 `bake_te02.py:reference` 与浏览器固定机位、相同开口，落盘完整矩阵和性能。用新方向/开口数据替换当前仅测试坐标的 TE01 验证，不降低为八点。未运行负责人验收。

## 检查点 2　跨建筑、重烘与接地阴影

- 上一个提交为 `2126a90`。本检查点的运行时、四套 RGBA16F、生成和浏览器脚本随本节提交。提交后 `git status --short` 应为空。公开映射见末节。
- Lab、封窗 Lab、原朝向咖啡馆、旋转并等比放大的咖啡馆分别使用同格式的真实 Cycles 烘焙。两套建筑共用 `web/engine/region.js`、`materials.js`、`contact.js`、`environment.js`。强制识别数据与结构不一致的情况。
- A4 地板向上的高度采集已接回探针间接漫反射。移动道具才更新深度，拥有 glTF AO 的接收面跳过这一层。报告中的实际 WebGL 读回可检验移动前后足迹变化。
- Chrome 初次矩阵已完成。Lab 开窗与封窗同点晴天 RGB 由 (0.16027, 0.17454, 0.17232) 变为 (0.13843, 0.13016, 0.10927)。咖啡馆原朝向与旋转的太阳分量分别为 (0.00683, 0.00608, 0.00514) 与 (0.00661, 0.00448, 0.00319)。门洞通行、材质共享、天气、LOD 往返、暂停和 A8.7 独立入口均运行通过初检。
- 重新对照时发现 GLB 灯罩会在 Cycles 中挡住内部灯点，实机灯罩本就不投影。参考图统一修正外壳射线职责后重新渲染。旧的黑色夜景是诊断失败产物，禁止采用。
- 继续执行实机资源哈希复测、同机位色值对照及公开快照。探针当前限单一连续室内体积，尚未实现跨房间可见性。A8.7 原屋仍通过冻结入口做回归对照。

- 检查点 2 的运行契约复核补充了场景采样边界、门洞高度和天空图 SHA-256。参数与原烘焙一致，四块 RGBA16F 不需重新生成。复核代码与同机位读数随此次提交。

## 交付检查点　浏览器、Cycles 和公开映射

- 分支 `te02/directional-light-transport`。画面对应实质源码 HEAD `5506671`，本页之后仅提交验收与交接记录。使用 `git rev-parse HEAD` 和 `git status --short` 获取所在工作树的当前交接提交和干净状态。审核期间不存在负责人修改覆盖。
- 公开分支 [te02/directional-light-transport](https://github.com/lancelee2026/tidehaven-coastal-study/tree/te02/directional-light-transport)。精确公开 SHA 用 `git ls-remote https://github.com/lancelee2026/tidehaven-coastal-study.git refs/heads/te02/directional-light-transport` 查证。公开快照的 `.snapshot/files.json` 映射本地交接提交，`handoff/review.json` 映射截图对应的 `5506671`。冻结 TE01 为本地 `69074b3` / 公开 `a7da07e25a9c38356ef19eb7a15f18d1350903fc`；A8.7 为本地 `a68f754` / 公开 `a450565a0c39e6c2e99e14a1d66f107cbfd2afd3`。
- 分别在 `HS09-TE02`、`HS09-TE01`、`HS09-T01.6-A8.7` 运行下列三个服务。新引擎同一入口根据场景参数装配。
  - `TIDEHAVEN_PORT=4209 node tools/serve.mjs`。Lab `/te01.html?world=lab`，咖啡馆 `/te01.html?world=cafe`。加 `&layout=sealed-window` 或 `&layout=rotated` 进入各自变体。WASD 移动，点击锁定鼠标，R 切天气，L 切局部灯。
  - `TIDEHAVEN_PORT=4208 node tools/serve.mjs`。早期 TE01 走相同 `/te01.html?world=lab` 或 `/te01.html?world=cafe`。
  - `TIDEHAVEN_PORT=4207 node tools/serve.mjs`，路径 `/` 为独立冻结 A8.7。
- 最后成功的全矩阵命令为 `node tools/visual/verify-te02.cjs http://127.0.0.1:4209 /tmp/hs09-te02-evidence`，需系统 Chrome 和已有 Playwright，参考 `tools/visual/browser.cjs`。四个布局/探针可从 `tools/blender/bake_te02.py` 单独用 `--only <布局文件名>` 复算。完整 Blender 命令、三种天气的单位约定和 ROI 坐标见 [审计](../docs/engine/TE02-AUDIT.md)。
- [实机和 Cycles](https://github.com/lancelee2026/tidehaven-coastal-study/blob/7e1bb2a202eb8a87aa62a7c912c5441558767d90/handoff/screenshots/te02/INDEX.md)、[Chrome 测点与性能](../docs/engine/TE02-BROWSER.json)、[同机位 ROI](../docs/engine/TE02-ROI.json) 随交接提交。验证机是 Apple M4、Chrome 158 的 headless WebGL2，1280×720，DPR 1。样本不足以判断移动性能。未单独计工时和 GPU 时长。
- 自评 PARTIAL，负责人未验收。L02、L05、L09 保持部分通过。下一位从 `tools/blender/bake_te02.py:set_sky/lighting` 对比天空及灯锥，再检查 `web/engine/region.js:teRegionWeight` 的可见性边界和 `contact.js` 对吧台附近地板的影响。使用 `te01.html` 分量选择及固定 ROI 定出残差来源。跨房间分区/可见性与中低端 GPU 开销需验证后再迁移原屋。
- 已排除的失败实验包括原图中灯罩错误遮光、Cycles 组件渲染默认 GPU 合成不可用、浏览器脚本同时用真实帧和手动步进导致重复移动。当前版本修正罩壳的射线职责、使用 CPU 合成并在手动步骤暂挂帧循环。浏览器脚本第一个参数是 URL，输出目录为第二个参数。
- 禁止恢复八点各向同性、经验增益、对象级亮度补偿或将实时直接光再写入太阳/灯组探针。继续保留正式资产生产链、A8.7.1/A8.8 待办和冻结入口。后续玻璃、局部反射与水雨能力的归属见能力台账。
