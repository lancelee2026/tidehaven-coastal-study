# TE-G06 W1 独立报告 · Godot 原生 `LightmapGI` 真实 Chrome WebGL2 验证

- **裁决**：**`WEB_ROOM_CANDIDATE`**（裁剪单房全部性能、包体、冷启、IndexedDB 与生产隔离参考标准达标，证实 Godot `LightmapGI` 离线烘焙对 Web 路线真实有效；**不自动批准全游戏 Web 发行**，须明示下方单房范围、UV2/曝光视觉缺陷、日夜切换卡顿及资产许可边界；**不做“Web 只能免费试玩”的未经验证商业结论**）。
- **实验环境**：独立配置 `experiments/w1-web-lightmap/`，Godot `4.7.2-stable`（桌面 Editor Forward+ Metal 烘焙，Web 单线程 `gl_compatibility` / WebGL2 运行），真实 `Google Chrome 158.0.8127.89`（macOS arm64 Apple M4），本地预压缩 gzip HTTP `127.0.0.1:4216`（零修改 `4207–4215`）。
- **原始数据**：[TE-G06-W1-WEB-DATA.json](./TE-G06-W1-WEB-DATA.json) · 对照原图位于 `/tmp/te-g06-w1-shots/` 并收录至 `handoff/screenshots/te-g06/`。

---

## 1. W0 `118.86 MiB` `.pck` 体积拆分与 W1 单房可追踪裁剪

W0 整包 `.pck`（`118.86 MiB` 磁盘 / `126.55 MiB` 总 gzip）经目录审计确认：`cottage` 占 `93.84 MiB`（`398` 文件，主因是 Godot 默认对 GLB 提取的 JPEG 贴图启用了 `compress/mode=0` 无损 `.ctex`，使单张 80 KB JPEG 膨胀至 `1.22 MiB`，且 `cottage_a87_phase1.glb` 含 `22` 张像素完全一致的重复贴图），`props/luminaires` 占 `9.55 MiB`，`outdoors_a8` 占 `7.27 MiB`。

W1 单房档执行 **零画质降采样、零删除房间/窗/相邻遮挡** 的可追踪裁剪：
1. 排除 `lab / cafe / grocery / kit.glb / props.glb / outdoors_a8.glb` 及远景户外地形 `Land | distant bluffs`、`Land | cove and intertidal shelf`（保留完整小屋建筑壳体、内外墙、卧室隔断、天花、地板、窗框、窗帘与室内静态家具）。
2. 无损合并 `22` 张 SHA-256 完全一致的重复贴图（`197 → 175` 张）并启用 Godot 官方 `compress/mode=1`（Lossy WebP `0.85`）。
3. 通过 `w1_post_import.gd`（Godot 官方 `EditorScenePostImport`）对全部 `425` 个架构与静态家具网格调用官方 `ArrayMesh.lightmap_unwrap(transform, 0.25)` 生成 UV2（`<= 15,000` tris，避免 xatlas 卡死在 10 万面藤编篮上；高面装饰与玻璃保持可见并由探针受光），再在桌面 Godot 4.7.2 Editor Forward+ Metal 下点击官方 `烘焙光照贴图`（`LightmapperRD`）：
   - 晴天 `w1_day.lmbake` + `w1_day.exr`：烘焙耗时 **`43.39 s`**，`.lmbake` `64.1 KiB`
   - 夜间 `w1_night.lmbake` + `w1_night.exr`：烘焙耗时 **`19.75 s`**，`.lmbake` `64.1 KiB`
   - 动态对象（`shared_coastal_table_lamp` 真实 `assetId` 与 32 骨动态猫）设为 `GI_MODE_DYNAMIC`，不烘入静态贴图；太阳与室内固定灯设为 `BAKE_DYNAMIC` 保留实时阴影，避免静态直射与实时直射双算。

| 资源项（W1 单房含昼+夜 LightmapGI） | 磁盘体积 | Gzip 传输体积 | 说明 |
|---|---:|---:|---|
| `index.pck`（`380` 条目：小屋 `87.85` + 烘焙 `20.13` + 猫 `1.49` + 灯 `0.19`） | `109.76 MiB` | `65.15 MiB` | 超 Cloudflare Pages `25 MiB` 上限，需经 **Cloudflare R2** 分发 |
| `index.wasm` | `37.68 MiB` | `9.65 MiB` | Godot 4.7.2 单线程 WebGL2 运行时 |
| HTML / JS / PNG | `0.30 MiB` | `0.08 MiB` | 适合由 Cloudflare Pages 承载 |
| **总计（首次可交互网络传输）** | **`147.74 MiB`** | **`74.88 MiB`** | **较 W0 `126.55 MiB` 下降 `-40.8%`，通过 `<= 80 MiB` 单房参考门槛** |

---

## 2. 真实 Chrome `158.0.8127.89` 实测结果（`1280×720`, `DPR 1`, `127.0.0.1:4216`）

| 验收维度 | 参考标准 | W1 实测结果 | 判定与口径说明 |
|---|---|---|---|
| 生产导出 QA 桥隔离（`/prod/`） | 生产包无测试桥 | `ready=true, qaEnabledFlag=false, qaCmdExposed=false` | **PASS**（QA 桥严格绑定 `w1_qa` 特性，生产导出彻底不存在） |
| 本地无丢包冷启耗时 | 诊断 W0 59.9s 根因 | **`4.89 s`**（HTTP `3.60 s` + WASM/场景初始化 `1.29 s`） | **PASS**（证实 W0 59.9 s 主因是动态未缓存压缩 + 无损 `.ctex`） |
| 20 Mbps 限速冷启（`2,500,000 B/s`, 30ms RTT） | `<= 45 s` | **`33.31 s`**（传输 `32.04 s` + 初始化 `1.27 s`，实传 `74.88 MiB`） | **PASS**（仅对裁剪单房有效，不外推全游戏） |
| 热重载 + `IndexedDB` 持久化 + 失焦恢复 | 刷新恢复、失焦不崩 | 热重载 **`1.82 s`**，`lampSpotIdx=2 / lampOn=true / weather=night` 精确还原，失焦恢复 `true` | **PASS** |
| **60 s 真实键鼠输入**（Condition C 晴天） | `>= 30 fps`, `p95 <= 40 ms` | **`60.01 fps`**（`3,603` 帧，**`wallMs avg=16.66 / p50=16.7 / p95=18.3 / p99=18.6 / max=20.7 ms`**，`DC avg=2,220`） | **PASS**（真实 CDP `WASD/Q/E/L/G` + 鼠标拖拽环视，全程稳 60 fps） |
| **60 s 脚本镜头**（Condition C 晴天） | `>= 30 fps`, `p95 <= 40 ms` | **`60.00 fps`**（`3,602` 帧，`wallMs p50=16.7 / p95=18.3 / p99=18.6 ms`，`max=252.8 ms` 切态首帧，`DC avg=1,765`） | **PASS** |
| **30 s 脚本镜头**（Condition C 夜间 + 动态台灯） | `>= 30 fps`, `p95 <= 40 ms` | **`60.01 fps`**（`1,802` 帧，`wallMs p50=16.7 / p95=18.3 / p99=18.6 ms`，`DC avg=1,205`） | **PASS**（`VRAM=152.3 MB`，`JS Heap=131 MB`，`consoleErrors=[]`） |
| 动态台灯移动与开关（`shared_coastal_table_lamp`） | 真实 `assetId` | 从 `coffee_table` 移至 `sea_window_sill` 并开灯，动态光照与猫实时投影正常迁移（`ok=true`） | **PASS**（动态灯无实时间接反弹，属静态 Lightmap 物理局限） |

---

## 3. A / B / C 三态实拍视觉对照与诚实局限

- **A（原生 Forward+ Metal）vs B（WebGL2 无 GI）vs C（WebGL2 真实 `LightmapGI`）**：
  - 晴天对比明确显示：B 组天花与木梁呈死板冷灰且缺乏暖反弹；C 组在真实 Chrome WebGL2 中呈现出真实的木地板暖反弹（照亮屋顶木椽与灰泥墙面）以及餐椅/橱柜周围的柔和接触漫反射；夜间对比中 B 组右侧厨房墙面与橱柜近乎纯黑，C 组则由烘焙夜间间接反弹自然勾勒出橱柜与屋顶层次。
- **如实记录的 4 项局限（为何暂不批准全游戏 Web）**：
  1. **可见烘焙与色调瑕疵**：白色卧室隔墙存在轻微 UV2 纹素斜纹，左上方屋顶与隔墙交界处因单面网格出现局部黑缝；WebGL2 Compatibility 与 Forward+ Metal 的 ACES 曝光响应存在差异，需独立调校而非共用一套曝光参数。
  2. **昼夜烘焙切换卡顿**：运行期热切换 `w1_day.lmbake ↔ w1_night.lmbake` 在 WebGL2 中造成 `3.59 s`（`3,592 ms`）主线程/显存上传卡顿（单帧峰值 `194.5–252.8 ms`）；若做全游戏 Web，需采用显式过场淡出或固定光照房间设计，动态灯与新摆家具亦不参与实时间接反弹。
  3. **范围未覆盖全游戏与跨端**：本数据仅代表裁剪单房，不包含户外赶海海岸、杂货铺、咖啡馆及完整 G05/G06 生活闭环；Safari、Windows 浏览器、低配核显与移动端均为 **`NOT_RUN`**。
  4. **资产许可未清关**：Web `.pck` 未加密，第三方 BlenderKit Royalty-Free 动物模型在未完成正式许可清关或替换为 CC0/自研资产前，**严禁公网部署**。
