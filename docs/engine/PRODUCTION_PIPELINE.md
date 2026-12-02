# Tidehaven Engine · 建筑与多空间光照生产流程（TE03-N04）

本文档定义新增正式建筑或布局变体接入共享物理渲染底座的标准可重复命令与数据契约。**禁止**修改 `web/engine/*` 为单个建筑、房间或家具编写特供着色器或硬编码调光参数。

---

## 1. 输入契约（数据驱动，零特供代码）

1. **规范资产包（`web/assets/te01/*.glb` + `catalog.json`）**：
   - 单位 `m`、`+Y` 朝上、标准 glTF Metallic-Roughness PBR；
   - 每个网格或材质须声明公共 `materialClass` 之一：`opaque` / `fabric` / `foliage` / `glass` / `water` / `emissive`；
   - 资产变更后自动改变 `assetsSHA256`，运行时严格拒绝过期光照/反射包。
2. **建筑定义（`web/worlds/<building_id>.json`）**：
   - `root` / `variants`（平移 `at`、绕 Y 旋转 `yaw`、正均匀缩放 `scale`）；
   - `region`（外包络 `min`/`max`、外门 `portal`、建筑 `occluder` 与挑檐 `canopy`）；
   - `instances`（以 `purpose: "architecture" | "canopy" | "terrain"` 标注固定遮挡，可移动家具不参与静态烘焙）；
   - `fixtures`（固定灯位、朝向、光强、色温、半角、光源半径 `radius`、`shadow: true/false`）。
3. **传输与空间分区配置（`web/worlds/transport.json`）**：
   - 单室建筑：配置 `grid`、`sampleMin`/`sampleMax`、`roof`、`portalHeight`、`fixed` 与 `layouts`；
   - 多室建筑（1–2 个独立反射区，1–4 个漫反射区）：在对应 `layout` 下声明 `zones`（每室 `min`/`max`/`sampleMin`/`sampleMax`/`probe`）及门户 `join`（`zones: [0, 1]`、`min`/`max`、`axis`、`open: true | false`）。
   - 动态门约束：开/关门作为两个预烘布局变体管理（如 `partitioned` 与 `partitioned-closed`），不做虚假实时任意 GI。
4. **多建筑城镇配置（如 `web/worlds/coastal_town_01.json`）**：
   - 在 `buildings[]` 中组合任意已烘焙建筑与布局变体，并配置 `budget`（`maxActiveBuildings`、`maxGpuVramBytes`、`maxRawCacheBytes`）与 `shadowBudget`（`dir`/`spot`/`point` 槽位上限）。

---

## 2. 标准可重复生产命令

```sh
BLENDER=/Applications/Blender.app/Contents/MacOS/Blender

# 1) 可选：仅当 web/engine/environment-presets.json 修改时重新生成无太阳盘物理天空（SHA-256 索引同步更新）
python3 tools/blender/generate_te03_sky.py \
  --config web/engine/environment-presets.json \
  --out web/assets/te03

# 2) 离线布局与资产预检（零渲染，快速拦截缺失资产、非法灯位、非法缩放或网格配置）
"$BLENDER" -b --python-exit-code 1 -P tools/blender/bake_te02.py -- --validate-only

# 3) 增量烘焙指定布局（自动同时产出 5 分量漫反射体积 + 5 分量局部 HDR 反射探针包及 SHA-256 索引）
"$BLENDER" -b -t 8 --python-exit-code 1 -P tools/blender/bake_te02.py -- \
  --only <layout-file-name> --samples 64 --reflection-samples 64

# 若仅需重烘反射探针（保留已有漫反射体积）：
"$BLENDER" -b -t 8 --python-exit-code 1 -P tools/blender/bake_te02.py -- \
  --only <layout-file-name> --reflections-only --reflection-samples 64
```

### 产物与缓存/增量失效策略
- **漫反射包**：`web/assets/te02/<file>.rgba16f` + `<file>.json`（单室 ~59–76 KiB，双室 ~108 KiB）；
- **局部反射包**：`web/assets/te02/<file>-refl.rgba16f` + `<file>-refl.json`（单室 `1.25 MiB`，双室 `2.50 MiB`）；
- **运行时严格校验**：`loadRegion` 与 `loadReflections` 均比对规范化 JSON 签名（`fixed`、`region`、`zones`、`join`、`fixtures`、`transform`、`environment`、`skiesSHA256`、`assetsSHA256` 及二进制 `sha256`），任一输入改动即抛出显式失效错误，防止静默错配；
- **增量复用**：修改单栋建筑或新增布局变体时仅用 `--only <name>` 重烘该布局；同布局多栋实例在运行时通过 `probe-cache.js` 共享同一份原始网络缓存，并由活跃预算自动执行 `hydrate()` / `evict()` / `dispose()`。

---

## 3. 自动化回归与验收命令

```sh
# 1) 启动本地预览服务
TIDEHAVEN_PORT=4211 node tools/serve.mjs

# 2) 标准件（36 组）、N02 阴影、N03 反射（修复断言后）、N04 多室/多建筑/调度/缓存/时间稳定性
node tools/visual/capture-te03.cjs http://127.0.0.1:4211 /tmp/n04-cal
python3 tools/visual/compare_te03.py /tmp/n04-cal /tmp/te03-n00-cycles /tmp/n04-cal/compare
node tools/visual/verify-n02-shadows.cjs http://127.0.0.1:4211 /tmp/n04-shadows
node tools/visual/verify-n03-reflections.cjs http://127.0.0.1:4211 /tmp/n04-reflections
node tools/visual/verify-n04-engine.cjs http://127.0.0.1:4211 /tmp/n04-engine
node tools/visual/verify-te02.cjs http://127.0.0.1:4211 /tmp/n04-te02

# 3) 正式 3×60 s 性能 + macOS 热状态 + 1/5/10/20 建筑扩展压测（须关闭一切并行 Blender/WebGL）
TE03_SECONDS=60 TE03_REPEATS=3 node tools/visual/benchmark-n04.cjs http://127.0.0.1:4211 /tmp/n04-perf.json
```
