# TE-G05 W0 · Godot 4.7.2 WebGL2 早期可行性与自主发行评估报告

- **结论裁决**：**`WEB_LIMITED`**（可作为未来瘦身版轻量体验/试玩渠道，**暂不适合直接承载当前完整海边小屋主力发行**；原生桌面 Forward+ 继续作为主力发行包，不阻塞 G05 生产，不启动 Web GI 自研）
- **实测工程消耗**：~18 分钟（严格控制在 W0 90 分钟主动预算内；未触发 45 分钟追加）
- **实测环境**：`Godot Engine v4.7.2.stable.official.ed1daf0bf` · 单线程 Web 模板（`web_nothreads_release.zip`，无需 COOP/COEP）· 渲染后端 `gl_compatibility`（WebGL2）· 浏览器 `Google Chrome 158.0.8127.89`（macOS Apple M4 16 GB）· 本地真实 HTTP 托管（`http://127.0.0.1:4215/`，启用真实 `gzip` 压缩，未触碰冻结端口 `4207–4214`）
- **未测平台声明**：Safari、Windows 浏览器、移动端浏览器均标为 **`NOT_RUN`**；多线程 Web 模板因单线程已暴露包体/冷启/无 GI 日照瓶颈且需 COOP/COEP 限制，本轮标为 **`NOT_RUN`**。
- **原始数据文件**：[TE-G05-W0-WEB-DATA.json](TE-G05-W0-WEB-DATA.json)

---

## 1. 三态对照：原生 Forward+ (A) vs Web 无烘焙 Compatibility (B) vs LightmapGI 离线烘焙 (C)

| 维度 | A · 原生 Forward+（Metal 4.0，G04 基线） | B · 真实 Chrome WebGL2（无烘焙 Compatibility） | C · 离线 `LightmapGI` + WebGL2 |
|---|---|---|---|
| **晴天室内采光（客厅/卧室）** | SDFGI 实时天空+太阳间接反弹，卧室全关灯 `0.373`、客厅 `0.428` 层次自然 | **明显失效**：无 SDFGI/自动曝光，直射光斑之外的墙壁、屋顶、橱柜与卧室落入深暗蓝黑阴影（见拼图） | **本轮未完成烘焙（`PARTIAL / NOT_BAKED`）**：经实测 Godot 4.7.2 `LightmapGI.bake()` 仅限 Editor UI 触发（非 `SceneTree` GDScript API），且历史 `cottage_a87_phase1.glb` 415 网格尚无预整理 UV2；为严守 W0 预算与不阻塞 G05，记录为未来 Web 瘦身阶段必做前置 |
| **雨夜室内+壁炉+雨窗** | 完整动态灯+壁炉+雨窗+SDFGI 暖反弹 | **表现可接受**：真实 Chrome 实拍显示雨窗、壁炉、吊灯/台灯、透明纱帘、木梁投影与狸花猫均正常渲染，零着色器报错 | 需独立 `cottage_night.lmbake`（且移动灯具/家具/猫不入静态烘焙，光源设 `BAKE_DYNAMIC` 防双算） |
| **海洋 / 3D 地形 / 雨窗 / 壁炉 / 猫骨架** | 全部正常 | 全部 5 份自定义 `.gdshader` 均为纯 GLES3/WebGL2 兼容，在 Chrome 158 正常渲染；猫咪 32 骨动画与落地正常；WebAudio 经首次点击解锁正常 | 同 B |
| **IndexedDB 存档与失焦恢复** | 本地 `user://` JSON | **实测通过**：`save_session` 后执行真实 `Page.reload()`，`loadedAfterPageReload=true`、`weatherRestoredOvercast=true`、`catPos=[-5.4, 2.68, -2.1]` 精确恢复；`blur/focus` 恢复存活 | 同 B |
| **动态台灯移动测试说明** | 9/9 摆放与移动全通 | 本次 Web 桥接脚本按旧 ID 查找 `lum_table_ceramic`（实际样例台灯为 `lum_table_lamp` 变体），返回 `ok=false`（桥接匹配缺陷，已如实保留于原始 JSON；实机场景内台灯/落地灯直射与开关已在雨夜图验证） | 同 B |

---

## 2. 真实包体、压缩网络传输、冷/热启动与 60 秒性能实测

| 指标 | 实测值（Chrome 158 · Apple M4） | W0 预登记参考目标 | 判定 |
|---|---|---|---|
| `index.pck` 磁盘 / gzip 实传 | `118.86 MiB` / **`116.80 MiB`** | 单文件需适配 Cloudflare Pages `25 MiB` 限制 | **超标 `4.75×`**（必须走 Cloudflare R2） |
| `index.wasm` 磁盘 / gzip 实传 | `37.68 MiB` / **`9.65 MiB`** | — | 可走 R2/Pages |
| 总磁盘 / 总 gzip 网络传输 | `156.87 MiB` / **`126.55 MiB`** | `<= 80 MiB` | **未达标**（主因：`cottage_a87_phase1` 历史未去重贴图 + `26.74 MiB` `.scn`） |
| 本地无缓冲冷启至可交互 | **`59.91 s`**（Godot 内部初始化 `3.89 s`） | — | 单线程 WASM + 119 MiB PCK 解析/GPU 上传耗时偏高 |
| **20 Mbps 限速冷启**至可交互 | **`59.97 s`**（实传 `126.53 MiB`） | `<= 45 s` | **未达标**（`meets45sRef=false`） |
| 浏览器热刷新（缓存命中） | **`9.62 s`** | — | 可接受 |
| **720p Medium 60 s**（30 s 晴 + 30 s 雨夜） | **`38.78 fps`** · Wall `p50=16.80 ms` / **`p95=57.60 ms`** / `p99=76.10 ms` / `max=1,525.5 ms` · `drawCalls=1,851.7` · `VRAM=746.5 MB` · `JS Heap=189 MB` | Avg `>= 30 fps` 且 `p95 <= 40 ms` | **均帧达标，P95 与切换尖峰未达标** |
| **1080p Medium 60 s**（30 s 晴 + 30 s 雨夜） | **`33.43 fps`** · Wall `p50=21.90 ms` / **`p95=59.80 ms`** / `p99=68.00 ms` / `max=236.9 ms` · `drawCalls=1,869.3` · `VRAM=755.2 MB` · `JS Heap=182 MB` | 参考对照 | 明显低于原生 1080p Medium（`48.8–57.2 fps`） |
| 控制台告警 | `0` 页面异常；`3` 条 `Screen-space AA is only available on Forward+/Mobile` 警告（已在 Compatibility 中避免启用 FXAA 即可消除） | — | 轻微可修 |

---

## 3. BlenderKit Royalty-Free 原生与 Web 发行许可取证（`W0-05`）

对实际导出的 `dist/web-te-g05/index.pck`（GDPC v4，共 `564` 个打包项）逐条核验：
1. **实际打包格式**：PCK 中 **`0` 个原始开放格式文件**（不含 `.glb` / `.gltf` / `.blend`）；猫咪资产以 Godot 编译二进制形式存放：
   - `.godot/imported/cat_domestic_tabby.glb-01ad5133f5c543ff72b0297da3f88e83.scn`（`681.8 KiB`）
   - `.godot/imported/cat_domestic_tabby_cat_tabby_coat_1024.jpg-...ctex`（`963.3 KiB`）与 `cat_eye_512.png-...ctex`（`24.1 KiB`）
2. **官方条款与真实提取风险**：依据 BlenderKit Licensing FAQ / Terms（https://www.blendkit.com/docs/licenses/licensing-faq/ 、https://www.blendkit.com/terms-and-conditions-2026/ ），商业游戏允许使用并打包发行，但**明确要求不得让终端用户轻易直接提取资产**。
   - **不可自我欺骗**：未加密的 Godot `.pck`（`encrypt_pck=false`）属于公开文档格式，社区工具（如 `gdre_tools`）可较容易解包 `.scn`/`.ctex`；尤其在 Web 渠道，整个 `index.pck` 通过 HTTP 明文下发至浏览器缓存，**不能宣称“打成 PCK 或改后缀/轻加密就天然防提取或必然合规”**。
3. **本轮合规边界与正式发行前行动**：
   - W0 仅限于本地受控 `127.0.0.1:4215` 内部技术验证，**严禁对外公开部署含该受限模型的 Web 包**，公开 GitHub 仓库已严格隔离 `.blend`/`.glb`（HTTP 404）。
   - **正式商业发行（无论原生或 Web）前**：须完成独立法律/许可复核；若推进公开 Web 试玩，强烈建议将角色替换为 **CC0 / 自制自有版权 / 明确书面允许 Web 端分发的商用资产**。

---

## 4. Cloudflare 自营发行架构设计（仅设计，不部署、不付费、不接真实支付）

结合实测包体特征与“优先自主发行（Cloudflare + 发卡平台），不绑定 Steam”的战略，推荐双形态统一架构：

1. **主渠道（当前主力：原生 macOS / Windows 独立安装包）**：
   - **官网与购买落地页**：`Cloudflare Pages`（免费/低成本静态托管，单文件 `< 25 MiB`），展示实机视频、配置说明与发卡平台购买入口。
   - **大文件发行存储**：`Cloudflare R2`（零出站流量费，支持任意大文件，完美承接 `220–285 MiB` 原生 `.dmg`/`.zip` 安装包），按版本号分目录（如 `/releases/v0.5.0/Tidehaven-macOS.dmg`）并配置长期不可变缓存 `Cache-Control: public, max-age=31536000, immutable`。
   - **授权与下载交付**：发卡平台回调 / 兑换码 → `Cloudflare Worker` 校验激活码状态 → 签发短时效（如 15 分钟）R2 Pre-Signed URL 供玩家下载；客户端完全不依赖 Steamworks，本地存档与玩法 100% 独立离线运行。
2. **次渠道（未来可选：`WEB_LIMITED` 瘦身 Web 试玩版）**：
   - 仅在完成三项前置后上线：(a) 小屋贴图去重 + 降分辨率 + 仅打包小屋单场景，将 `.pck` gzip 压至 `<= 45 MiB`（仍走 **Cloudflare R2 + CORS + 版本哈希文件名**，因超出 Pages 25 MiB 单文件上限）；(b) 在桌面 Editor 补齐 UV2 并烘焙日/夜两套 `LightmapGI`；(c) 替换或书面清关受限第三方角色模型。
   - 注意：浏览器下发资源天然可被抓取，Web 端只适合作为**免费轻量试玩引流入口**（引导转化购买原生完整版），不应指望前端混淆实现绝对防盗。
