# TE-LIFE-ART-01 · 独立 L2 定向 QA

2026-12-15 · 独立 **PARTIAL**，工程 **READY_TO_ADVANCE_RECOMMENDED**，产品和生产 **HOLD**。Lance 美术签收 **NOT_RUN**。

锁定生产 c62fffdeea0519a3cfb441d9c8f7b5912c022b60，第一次开发公开快照 432f60affdf730e183ca6b42fcaa11dcb5558395，开发本地交接 9d356108694d160c16242f71cda74adb9d2895ad。独立 QA 从唯一正式生产树运行。生产源码、冻结剧本与资产零差异，12 个主备及 7 个辅助路径前后指纹一致，新增完整工作树为零。 [生产与工作树](production-proof.json) · [19 路径指纹](real-save-fingerprints.json)

## 材质、回退与资源

复核历史 21 项（含一项配套体系）和 ON/OFF 各 123 种现役表面变体。统计按实际 surface 和绑定，区分挂载、树内可见和画面证据。G28 六条鲱鱼、两只砂海星、四只铅笔海胆在原网格上接回 G28 原底色，原运动参数及 77 个非目标节点逐一实查；OFF 恢复历史覆盖。冠螺与刺参复用原扫描、UV、颜色和 PBR，冠螺保留线性法线。G34-C OFF 的旧入口候选绑定为零。正常控制的网格、实例数及材质描述全部匹配。蓝吊和小丑鱼的原生 sim_time、蝶鱼尾摆等逐帧参数保留在原表中。 [逐表面与回退](material-rollback.json) · [G34-C OFF](legacy-run.json.gz) · [历史统计矩阵](../species-matrix.json.gz) · [许可与署名](../../../../godot/assets/reef/LICENSES.md)

真实玩家相机在诊断位置显示鲱鱼纹理随鱼体运动，鱼身亮部仍偏强。砂海星的纹理与色层可辨。冠螺仍泛白，刺参仍偏淡。铅笔海胆已核对绑定与数量，独立近景未取证。正常砂海星、蓝吊、蝶鱼、盘鲍、海草、珊瑚及原海面与水下视角在相应水域核对。 [同机位动态，左 OFF 右 ON](herring-native-compare.mp4)

| 玩家相机 | OFF | ON |
|---|---|---|
| herring-near | [原图](bindings-final-off-herring-near.jpg) | [原图](bindings-matched-on-herring-near.jpg) |
| herring-mid | [原图](bindings-final-off-herring-mid.jpg) | [原图](bindings-matched-on-herring-mid.jpg) |
| wreck-star | [原图](bindings-final-off-wreck-star.jpg) | [原图](bindings-matched-on-wreck-star.jpg) |
| conch | [原图](bindings-final-off-conch.jpg) | [原图](bindings-matched-on-conch.jpg) |
| cucumber | [原图](bindings-final-off-cucumber.jpg) | [原图](bindings-matched-on-cucumber.jpg) |

开发报告的峰值 +5 draw calls、+12 渲染三角和 +31.75 MiB 为整场计数及估算。独立配对的诊断顺序一致。五机位最大 draw call 峰值差 +1（cucumber），三角峰值差 +0 至 +0，VRAM 峰值估算差 -32.28 至 -32.19 MiB。节点与资源峰值差范围分别为 (-1, 2) 与 (0, 0)。五个局部 ShaderMaterial 复用原底色、冠螺法线和焦散图。未涉及共享水柱或新几何。独立配对未复现开发报告的正 VRAM 阶跃。两个材质诊断在原画质下均含 fair，供电分别为 AC_FULL 和 AC_CHARGING。动态演员、阴影及整机采样限制归因精度，无法把计数差分派到各纹理或证明常驻内存稳定。ON/OFF 均保留退出 RID/ObjectDB 告警。 [归因与边界](resource-attribution.json) · [开发原始估算](../performance.json)

## 存档、原生输入与流送

首轮独立 F5 取得冠螺与盘鲍各一件，共 4 贝壳值，主档字节不同且备档等于上一主档；当次蝶鱼入画后未触发持久观察。第二次有界跟焦记录了蝶鱼观察并生成新的非空 C 主档。新档跨进程裁决 **PASS_SCOPED**。第一次跨进程使用保留的开发原生 C 档作控制，记录同一 XZ、Y −2.637 上浮到约 −0.379、恢复提示、非空盘鲍及冠螺、蝶鱼与海龟观察及 F9 前后同一字节。ON/OFF 均通过原生 W 横游约 3.46 m、再次 F9、J 与 Esc、鼠标捕获。残舱通过原路和 E 取得原扇贝。 [存档分项与字节摘要](save-contracts.json) · [新鲜观察原始记录](catch-observation-run.json.gz) · [ON 恢复与离返](restore-on-run.json.gz) · [OFF 恢复](restore-off-run.json.gz)

实际 Ctrl 重潜和原生离返通过。离近礁至 X8.547，释放 0→1，挂载 1→2，缓存网格维持 2，刺参重挂后保持原 ID 和候选绑定。开发两次复合失败原样保留。首个恢复要求沿用原同水柱安全上浮契约。 [原开发失败一](../reef-on-run.json.gz) · [原开发失败二](../recovery-run.json.gz)

## 原画质正式性能

Apple M4，Godot 4.7.2，1080p Medium Forward+ Metal，FSR2 0.77，60 cap 和 VSync。每个窗口以 N/Y、Ctrl、W 和相对鼠标实际进入和游动。水面夹具只用来起步。两处按原门槛 ≥45 FPS、P95≤23.012 ms、持续 ≥30 秒实际移动。近礁覆盖冠螺与刺参及正常物种的真实位置、视锥及视线，约 2.7 m 的近照另作材质证据。残舱延续原路线与手电，外海继承既有正式证据。

| 窗口 | 时长 / 移动 | FPS | P95 / P99 / Max ms | 相机深度 m | 窗内热态 |
|---|---:|---:|---:|---:|---|
| reef-off | 30.600 s / 45.13 m | 59.803 | 19.158 / 21.556 / 62.561 | 1.75–2.25 | fair/nominal |
| reef-on | 未获入口热态放行 | — | — | — | — |
| reef-controlled-off | 30.600 s / 45.13 m | 59.771 | 19.199 / 21.154 / 62.282 | 1.75–2.25 | nominal |
| reef-controlled-on | 30.802 s / 46.10 m | 59.965 | 19.079 / 20.819 / 32.778 | 1.75–2.25 | nominal |
| wreck-matched-off | 30.673 s / 46.72 m | 58.945 | 19.555 / 23.052 / 29.639 | 25.46–25.84 | nominal |
| wreck-on | 30.646 s / 46.93 m | 59.061 | 19.097 / 22.887 / 49.352 | 25.46–25.84 | nominal |

首组近礁 OFF 从 nominal 转 fair，随后 ON 被入口热态挡下。仅补一次受控 ON/OFF 配对。残舱首个标成 OFF 的运行未传开关，manifest 记录为 ON，原始样本保留并排除出配对。原始逐帧附带两种分位算法、长帧、冷入场、进程出生及宿主热／供电记录。独立 GPU timer 缺测，整机功耗及 RSS 的证据边界保留。早期候选档双文件预置被监督器拒绝；正式新档回放仅预置主档。备份保全在前一进程的 F5 字节轮转独立核对。材质 ON 的包装脚本回执补记于监督器原始 gameExit，监督器记录 stop=null。 [逐帧复算](performance.json) · [原始运行索引](index.json)

## 留项

OP-13 行为、OP-14 整体美术、OP-15 海龟完整周期、OP-16 鱼体包络、海草形态、章鱼离返、OP-17、OP-25、SEA-01、ENG-12、RENDER-JITTER-01 及发行阻断维持历史裁决。原 G34-C 独立 SAVE FAIL、R01 PASS_SCOPED 和 R01 已关闭的作用域存档阻断保留。等待研发总控外审及 Lance 审批。 [完整门禁](gates.json)
