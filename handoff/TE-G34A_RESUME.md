# TE-G34A · 沉木湾沉船探索深化

2026-12-14 · PF2.0 L2 · Gate A0 定向继承与测绘

## 批准收口与开工事实

G33-B 已获 Lance 批准技术 PARTIAL 收口，工程 READY_TO_ADVANCE。独立 QA 为 PARTIAL，产品及生产 HOLD。现役生产基线 `04234fb5953398f9cb9930455310acd90738c4e4`，开工本地 HEAD `a72b95ed2b7abbb7671fb2ed0916478bd28a120f`，远端与公开树均为 `c4f078b78240d523fdbffe983712307516bf19bd`。正式工作树 `HS09-TE-G20`，共享 Git `HS09-T01.6/.git`，现有公开树 `.hs09-github-snapshot`，公开分支 `te-g31/home-life`。两树开工干净、生产目录与锁定基线零差异；既有三个工作树，新增零棵。开工根目录 13.58 GiB，卷显示约 47 GiB 可用。[G33-B 固定独立交接](https://github.com/lancelee2026/tidehaven-coastal-study/blob/c4f078b78240d523fdbffe983712307516bf19bd/handoff/TE-G33B_RESUME.md)

## Gate A0 · 实测与复用

在锁定源码上运行严格监督的 G12/G20–30、SEA-ART、S2-B、CORE-01、G31/G32/G33/G33B 全栈，4.7.2 Metal Forward+ / 1920×1080 / Medium FSR2 .77 / VSync 60。受监督一次启动完成，无热止损。测绘为场景空间查询和已注明的摄像机站位夹具。1,722 个 1 m 海床采样点均已载入，另有 150 个船壳剖面剖切位置。实际生产扫描 AABB 为 X 57.527–70.339、Y −27.996–−23.596、Z 58.291–61.878 m。原中前壳封顶和碰撞遮断在 1.66 m 胶囊探测中仍出现，开放尾部约 5×3.5 m。右舷外侧 X 52–68、Z 54–58 形成由约 −27.4 m 向 −24.7 m 上升的连续床面。既有三采集 ID、坐标和测得海床高程保留，含 R1 (57.5, −25.675, 53.5)、R2 (68, −26.197, 51.5)、R3 (58, −22.727, 83)。水面均线 +0.034 m；既有小艇泊位 (17.26, −0.012, −23.80)，距残舱平面约 98 m，岸向横切见原始剖断。[原始空间测量](evidence/g34a/a0-run.json.gz) · [俯视与剖面](evidence/g34a/DEBUG_SURVEY_CAMERA-a0.png)

| 既有与历史 | 结论 |
| --- | --- |
| 存在 · 扫描船、光学、海床与锚点 | `bluetime@72c124f6` 的 `wreck.ts` 是外部扫描、定向海床落位与藤壶，不含更大的可游船体。G17 已迁移 David Antalek 的 Point Reyes（CC BY 4.0，已改造）与 Dimitrios Savva / Poly Haven 木纹（CC0）。现行 `reef_water.gd` 从 `coast/s2_0.glb` 只挂 ReefTimber 扫描和三角碰撞，避免旧海床叠加；继承原发现、海床通道、采集、S2 光学与小艇。 |
| 部分 · 旧 G28 舱室 | 原东尾、右舷出口、E/J 线索、鱼及藤壶保留。A03 有 CC0 曲面肋骨、断板、横梁、泥沙和深水材质，原船尾为单一可游空间。局部扩展复用这些网格、旧木纹、光学与材质实例，新增二进制预算 0 B。 |
| 存在 · 玩家照明与 N/Y | 已有 F 手持灯及 N/Y 可选水肺/面镜，需实机验证受影响路线。未提出新装备或灯光系统。 |
| 缺失 · 多空间残骸 | 设计原尾舱 A 区 → 右舷破口 → 贴邻连续货舱残段（约 6.3×3.8 m）→ 开放、收窄的前部骨架（约 5.9×3.15 m）→ 西侧开阔水域。设计中心线约 24.77 m，边界与路线见图，实测胶囊在开发验收给出。 |
| 后续 · 完整渔获日志/海生物 | 历史 `catch-log.ts` 固定源码及哈希已核对，完整能力仍属 G34-C。OP-13/14、22 与后续生态按既有计划。 |

推荐走北向右舷外侧海床的相邻残骸，旧船保留并通过原破口直连；保留端口、原采集点与其周边空域。备选是只在旧破口外做狭窄的开放肋排、通向一个前部观察区，零新资产但不能交付三个独立区域，因此只作风险退路。生产开关默认关闭，回退时保留全栈 G28/A03 与现有槽，原船壳、海床、交通、采集点、胶囊、发现、存档 schema 和旧场景公共契约继续复用。此方案不要求整体换壳、缩放、移位或改海床。[来源、指纹与拟建路线](evidence/g34a/a0-inheritance-layout.json)

## 候选构建与门禁

**G33B_CLOSEOUT=PARTIAL_CLOSURE_APPROVED · INHERITANCE_GATE=PASS_SCOPED · LAYOUT_GATE=PASS_SCOPED · ASSET_GATE=PASS_SCOPED · DEV_GATE=READY_FOR_REVIEW · QA_LEVEL=L2 · QA_STATUS=NOT_RUN · ENGINEERING_GATE=READY_FOR_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · RUNTIME_GATE=ATTESTED**

本轮锁定被测生产源码 `039200119b52cfa404c1d746258063d44434f246`，相对 G33-B 生产基线只改 `main.gd`、`world_loader.gd`、`sea_art_a03.gd` 和新增 `wreck_exploration_g34a.gd`。`--g34a-wreck-exploration` 默认 off、依赖 G28/A03 全栈。沿用 G28 尺寸、船壳、碰撞、深水手记语义以及 CC BY 4.0 / CC0 现有署名，候选复用 A03 和 G28 的肋骨、断板、梁、沉积、藤壶网格和水下光学。新模型二进制 0 B。渲染合 3 批、物理为 1 个局部静态三角碰撞体；无新灯源、鱼群、存档标记、槽或对白。原默认世界与公共海洋、海床、交通代码保持原行为。

| 开发验收 | 已取得的证据 |
| --- | --- |
| G34A-01 · 体量与净空 | 原船体未动。新增木结构 AABB X 54.108–66.324 / Y −27.376–−23.440 / Z 53.962–58.624 m，木结构与原扫描合并平面包围盒约 **16.23×7.92 m**，其间保留海水通道。路线 24.77 m，原船尾 → 中部半敞货舱 → 前部开放骨架 → 西侧出水域。同一原 r=.24 / h=1.66 m 胶囊附 .025 m 碰撞查询余量，10/10 双向扫掠通过。加宽加高的 r=.31/h=1.80 m 粗测 8/10，余两段在原 G28 舱内及转向处，完整扩大余量留待独立 QA。首轮新梁底扫掠失败，抬高 **0.30 m** 后修订重测。 |
| G34A-02 · 原生互动和可逆路线 | 一次水面起点后，真实键鼠下潜、原东尾进入、E/J、原右舷破口、穿两段新增残骸、从西侧游出，再反向游回原东尾。实际腿段位移合计顺向 27.98 m（含水下接近）/ 反向 25.01 m。原船发现及非持久线索保留，N 录得现有 152 泡、Y 原面镜标记开关、F 手电通过；原扇贝 E 实采 0→1、原手记增量及空格上浮通过。另一次 W01 海上起点夹具下真实 E 登艇、离艇、下潜至货舱、上浮回同一 hull 实例再登艇，艇位漂移 0.00 m。 |
| G34A-03 · 存档与关闭候选 | G34-A 货舱真实 F5 用原 schema 2.1.0 / B 标记及六居民状态，真实游动和 R 天气偏移后 F9；同一水柱安全上浮（水平误差 0.00 m），旧发现、背包、关系、天气、艇位与货仓恢复。跨进程关候选复读该档，再用关候选生成的旧尾舱 B 档，在开候选新进程复读，二者水平误差均 0.00 m。读回沿用原水下安全上浮，不产生新几何套住读档角色的问题。十真实档主备前后哈希一致。首次驱动把安全上浮误判为 Y 偏移，失败原件仍在证据。 |
| G34A-04 · 连续游动及局部生命周期 | 严格全栈 M4 Air 16 GB / Godot 4.7.2 / Forward+ Metal / 1080p Medium FSR2 .77 / 60cap VSync。13.003 s 帧时合计，781 样本 **60.064 FPS / P95 19.729 ms / max 22.756 ms**，窗口内实际移动约 25.35 m，GPU 分项计时 NA。位置夹具验证远离释放实例和物理、返回重挂同一份合批资源（build=1）、屋内再次释放。保留 54/60 m 滞回，3 批缓存有界。正式 30 s、从原泊位全程航行及远端长周期未测。 |

同机位用真实第一人称 `player.camera` 与现有水下环境；同机位对照为指定站位夹具，沿路线图来自真实输入。首次测试脚本推断类型错误、首轮净空与驱动判定失败及生产修订前日志均保留。所有成功运行有进程和每 5 s 热遥测，原始运行／失败、存档原件及控制台日志在受控 `_ARCHIVE/TE-G34A-private`，公开数据保留量测和原件指纹。人工音画、实鼠主观体验、Windows、独立 L2 正式门禁长窗、全程家—泊位—沉船原生航行仍 NOT_RUN。OP-12 进入总控预审，OP-13/14、OP-22、OP-25、ENG-12、RENDER-JITTER-01、SEA-01-LIFECYCLE-EQUIV、G30-GTM-COMMERCIAL-CAT-LICENSE 及原 OP-01..25 状态继续按台账。

[同机位开关对照](evidence/g34a/05_fixed_camera_on_off.jpg) · [原东尾](evidence/g34a/01_stern_entrance.jpg) · [中部货舱](evidence/g34a/02_central_cargo.jpg) · [前部骨架](evidence/g34a/03_forward_bones.jpg) · [西侧回望](evidence/g34a/04_exit_looking_back.jpg)

[开发证据索引](evidence/g34a/index.json) · [逐帧原始采样](evidence/g34a/active-run.json.gz) · [性能复算](evidence/g34a/performance-recalculation.json) · [真实档指纹](evidence/g34a/real-save-fingerprints.json)

## 监督试玩与回退

在正式生产树运行。请沿现有海湾航线前往沉木湾 X≈64–74、Z≈54–62。Ctrl 下潜、空格上浮，E 交互、J 手记，N/Y 水肺与面镜，F 沿用手持手电。下列复用既有严格监督入口和交互 runner；F10 主动结束，监督有 210 秒上限。每次命令创建独立槽，可使用 F5/F9。

```sh
D="$(mktemp -d /tmp/te-g34a-play.XXXXXXXX)"
TIDEHAVEN_THERM_HELPER=/tmp/tidehaven-thermal-01/check_thermal \
bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$D" \
  --runner "$PWD/tools/godot/g33/story_b_playtest.gd" -- \
  --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
  --g34a-wreck-exploration --g32-check g33b_playtest \
  --g32-source 039200119b52cfa404c1d746258063d44434f246
```

回退同命令，重建隔离目录，并将 `--g34a-wreck-exploration` 换为 `--no-g34a-wreck-exploration`。该路径保留 G28/A03 与 G33-B。自动复现将 runner 换为 `tools/godot/g34a/develop.gd`、模式换为 `--g32-check g34a_development`；候选关闭时另加 `--g34a-case off` 与独立 B 档副本。完成开发交接后停在总控外审。
