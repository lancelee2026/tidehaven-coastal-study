# TE-ENV-ART-01-R01 · 私湾陆侧路肩几何补正

**负责人最终裁决（2026-12-15）。** 总控已完成外审，Lance 批准 ENV-ART-01/R01 技术 APPROVED_PARTIAL，独立 L2 PASS_SCOPED。A 美术、常驻内存 PARTIAL，OP-17 OPEN；不启动 R02，不扩大原路肩范围。产品与生产 HOLD。固定独立证据为 `01ba3245bc521a73d8afcf17676322fc9553a87f`。以下保留原开发和原独立复验。 [接续 LIFE-ART-01](TE-LIFE-ART-01_RESUME.md)


## 第二次许可过滤交接 · 独立 L2

锁定 `c7078db8744f9509024f49be09d2f29c2f5686ec`，开发本地 `031525b177a75f31cc02ed829df5ead97eb6bab2`，公开父 `0839ffd0c7cb9b0dc4ba7bcb7b5bc905af5bc168`。独立 QA 本地 HEAD 见第二次公开快照提交说明。受测几何、碰撞、晴雨斜切、骑行停车下车、登原艇、两处旧脚点 C 档、双级回退和同版 ON/OFF 30 秒通过。OFF P95 22.934 ms，ON 22.314 ms，原画质。组合 +11,872 三角/+4 DC，常驻内存证据仍 PARTIAL。A 美术 PARTIAL，OP-17 OPEN，产品生产 HOLD。技术建议 APPROVE_PARTIAL 待外审及 Lance。 [独立复验](evidence/env-art-01/r01/qa/REVIEW.md) · [原始证据索引](evidence/env-art-01/r01/qa/index.json) · [门禁](evidence/env-art-01/r01/qa/gates.json)

每次均经严格热监督，唯一正式树内使用新临时槽。用 `tools/godot/env_art_01_r01/run_independent.sh "$D"`。默认采几何与九机位，分别追加 `--no-env-art-01-r01`、`--no-env-art-01` 复演回退。存档用 `--env-art-01-r01-case seed` 叠加 R01-off，再以原字节置入新目录 `slot.json` 后运行 `exercise`，随后 `rollback` 叠加 R01-off。第二脚点用 `junction-seed` 和 `junction-exit`。配对性能以同一隔离 seed 文件冷 F9 并运行 `paired`，两进程分别 ON 与 R01-off。骑行用 `bicycle`。每次通过 `mktemp -d /tmp/te-env-r01-iqa.XXXXXXXX` 创建独立目录。生产、资产、冻结剧本和 19 真实路径已校验，工作树新增 0。

---

2026-12-15。Lance 批准一次局部 L2 施工。批准包络内完成了肩面接续和重复支撑裁切。**A 整体仍为 PARTIAL**，正视前景原折痕有明显残段，两条道路本体仍互叠。B 门廊、C 岸岩继承 ENV-ART-01。产品、生产 HOLD，等待总控外审及 Lance 实际美术判断。

| 固定节点 | SHA |
|---|---|
| 原生产 611、实际 R0 | `611cbb38bb7bfb71a2e2b22bf135d42ab2636d2b` |
| 本地交接父 | `a1fabf6390e2cfa327abec65faa7520edf02a28b` |
| 许可过滤公开父 | `31fa64f2622567207e7063bbc0fcdfaa0e41fe58` |
| 首轮局部几何、原始超预算证据 | `1c5983caa8a6eea27477747c7809387287bf4776` |
| 最终受测生产 | `c7078db8744f9509024f49be09d2f29c2f5686ec` |

[上轮 L1](TE-ENV-ART-01_RESUME.md) · [原始证据索引](evidence/env-art-01/r01/index.json) · [完整门禁](evidence/env-art-01/r01/gates.json)

## R0 · 剖面与所有权

现有构建器从同一组道路截面分别生成道路顶面和地表肩面。NavigationRegion3D 使用道路顶面三角。各 GradedVerge 各自拥有 StaticBody3D。实机分别记录四个 Mesh 的可见三角索引、法线、UV、材质、物理射线各层和原碰撞哈希。同一碰撞体内的三角归属由原 Mesh 投影核对。保留原 9×7 共 63 点与额外的 21×16 共 336 点，四边及端点最大采样间距 0.125 m。

| 实测位置 | 原可见面与支撑 |
|---|---|
| X4.20 / Z−6.50 | 盐风通勤路肩三角 3，Y3.089；海岸道路顶面三角 27，Y2.984。位于原边界及本次陆侧开口以东。 |
| X4.20 / Z−7.05 | 盐风通勤道路本体三角 0，Y3.168；海岸道路本体三角 26，Y3.046。两条道路顶面高差约 0.122 m。 |
| 正视像素约 (625, 900)，X3.576 / Z−8.681 | 旧前景深线的代表点。首先命中海岸陆侧肩三角 482（Y3.129），斜向视线随后命中盐风道路三角 3。此处越出批准 Z−8.35 线。 |

[实机旧、新剖面与碰撞归属](evidence/env-art-01/r01/geometry.json.gz) · [R0 可见面、法线及原始射线](evidence/env-art-01/r01/r0-original-run.json.gz)

## R1 · 在原肩面内施工

批准矩形 X2.40～4.90 / Z−8.35～−6.50 m。海岸陆侧肩只局部改 X2.44～3.74 / Z−8.33～−6.80 m，边缘沿旧道路顶面的真实空间交线收顺并裁掉其下重复肩面。盐风肩只裁 X2.41～2.57 / Z−6.67～−6.51 m 内经可见三角证明由海岸肩完整承托的下层。两处都写回原 MeshInstance3D 和原 CollisionShape3D，同一 ArrayMesh 直接生成碰撞。源面 UV 沿用，局部法线随几何接续；任一源肩指纹不符时两处都回到原有肩面。

海岸肩原 47 个三角替换为 127 个，盐风肩 2 个替换为 10 个，源网格净增 88 三角。裁去的冗余肩投影约 0.764 和 0.026 m²。新节点、新材质、新贴图、投影灯、常驻更新器均为 0，两条道路本体、底层地形和导航维持原状。336 点无掉失上层支撑，46 点少了一层旧命中，最大上层降低 47.71 mm；四边及矩阵外点最大浮点高程偏差 0.048 mm，低于 5 mm。可见面和碰撞三角指纹逐网格一致。最高局部坡度仍约 42.8°，对应受测范围内保留的原几何。

正视和低反向影像中，局部支撑的高差收顺，原近景黑线仍明显，雨夜看出差异的范围很小。若要继续消除前景深线，先申请 X3.30～4.12 / Z−9.65～−8.35 小段陆侧肩，沿现有盐风顶面收顺并配对碰撞。若要消除道路本体交叠，另提交交口原道路三角的真实投影交集及拟做新剖面，只在获得道路、碰撞及导航授权后实施。两项均锁定原中心线、尺寸、端点和导航锚点，各可独立增量回退。本轮维持 OP-17 OPEN 和既有非阻断通行裁决。

[装配源](../godot/scripts/private_bay_shoulder_r01.gd) · [派生几何生成器](../tools/godot/env_art_01_r01/bake_shoulder.py) · [继承资产许可](../godot/assets/town/LICENSES.md)

## R2 · 实机与保护

完整 G12/G20–G34-C、A01–03、CORE、S2-B 128² 双级联 30 Hz。Godot 4.7.2 / M4 Metal Forward+ / 1080p Medium / FSR2 0.77 / 60 cap 和 VSync。每次运行保留 PID、出生时间、真热态及供电、退出状态和唯一隔离槽。工具只在固定诊断机位忽略宿主指针，实际游戏 player.camera 生效。九机位的眼位、朝向、FOV、天气、曝光一致。波浪、风和雨粒子子相位实时推进。

| 取景 | 前（R01 OFF，保留 L1 三包） | 后 |
|---|---|---|
| A 正视 | [原图](evidence/env-art-01/r01/a-shoulder-before.jpg) | [原图](evidence/env-art-01/r01/a-shoulder-after.jpg) |
| A 低反向 | [原图](evidence/env-art-01/r01/a-low-reverse-before.jpg) | [原图](evidence/env-art-01/r01/a-low-reverse-after.jpg) |
| A 雨夜 | [原图](evidence/env-art-01/r01/a-rain-before.jpg) | [原图](evidence/env-art-01/r01/a-rain-after.jpg) |

[全幅定位标注](evidence/env-art-01/r01/a-annotated.jpg) · [原生动态通过](evidence/env-art-01/r01/native-crossing.mp4) · [B/C 保护对照](evidence/env-art-01/r01/preserved-b-c.jpg)

- 晴雨中心线及陆侧接缝斜切原生去返。原路线至泊位及 E 登原艇通过。自行车从正常小屋起点步行至原车位，E 上车，沿成熟 G29 院道以 W/A/D 转入盐风路，原生空格停车和 E 安全下车。自行车走的是正常车路。
- 用 R01-off 测得的旧合法支持点 X3.30 / Z−8.10 建立明确标记的脚点夹具，以实际 F5 写入测试 C 档。候选新进程 F9 旧档，原生 F5 写入候选槽，实际走离后 F9 恢复。第三新进程加载原样复制的候选主槽回到 R01-off，落脚并原生离开。此处空背包／观察，字段、主备及事务原契约保留，跨进程故障覆盖继承独立 G34-C R01。
- R01-off 精确恢复 611cbb38 原肩面和碰撞且保留 A 材质与 B/C。全关恢复历史 A0 的肩面材质、碰撞、摆位与受测通行。原道路顶面、导航顶点与多边形、原艇和泊位、B 植被、C 岩体的运行指纹同时比对。猫 51 动作实载，猫通道周边未新增碰撞，具体猫行为与人工美术仍待签。
- 记录首次 R0 和旧档取证各一次类型推断失败、首次照片取证视角偏移、首个局部方案 12,568 渲染三角的预算超线。后续换成忽略指针的匹配照片，在同一包络和相同支撑方案内减少无贡献切分并重验，原始记录均保留。

[原生路线、保存、回退与生产保护](evidence/env-art-01/r01/protection.json) · [19 个真实路径指纹](evidence/env-art-01/r01/real-save-fingerprints.json)

### 原画质 30 秒及合计预算

| 现场步行 | 秒 | 实际路程 | FPS | P95 / P99 / Max ms | nearest-rank P95 / P99 | 冷进入 |
|---|---:|---:|---:|---:|---:|---:|
| R01 OFF 配对控制 | 30.481 | 61.98 m | 58.200 | 22.227 / 24.578 / 51.680 | 22.243 / 24.619 | 6.256 s |
| 最终候选 | 30.453 | 62.10 m | 57.992 | 22.317 / 24.233 / 69.670 | 22.328 / 24.284 | 6.053 s |

两段连续步行均达到 45 FPS 和 P95 ≤23.012 ms。两段均 nominal、AC_FULL，各一帧 >50 ms、0 帧 >100 ms，GPU 计时缺测。最终九机位相对全关 A0 峰值最大 +528 渲染三角、+4 draw calls，R01 单独最大 +440 渲染三角、+0 draw calls，均在组合上限内。相对 A0 的估算 VRAM 最大 +32.00 MiB，R01 成对比较最大 +0.50 MiB，逐机位资源计数和节点数无净增加。RSS 含启动峰值，旧 783.7 MiB／候选 981.2 MiB，采样相位不同，常驻内存零增长目标尚无证据，RESOURCE_RESIDENCE_GATE=PARTIAL。此前两个候选回退控制仍使用首个检查点，开关及两个冻结源网格哈希核对一致。短局部正式窗保留原画质，长期 OP-25 及历史海上裁决继承。

[原始逐帧、热监督和九个机位实际计数](evidence/env-art-01/r01/performance.json)

## 本地试玩、回放及回退

唯一正式生产树中串行运行。保留现有签发候选资产及严格热监督。每个 Godot 进程使用新建隔离目录。

```bash
mkdir -p /tmp/tidehaven-thermal-01
xcrun swiftc tools/godot/perf_thermal_01/check_thermal.swift -o /tmp/tidehaven-thermal-01/check_thermal
SRC=c7078db8744f9509024f49be09d2f29c2f5686ec
PLAY="$(mktemp -d /tmp/te-env-r01-play.XXXXXXXX)"
bash tools/godot/env_art_01_r01/run.sh "$PLAY" "$SRC" --env-art-01-manual
BASE="$(mktemp -d /tmp/te-env-r01-seed.XXXXXXXX)"
bash tools/godot/env_art_01_r01/run.sh "$BASE" "$SRC" --no-env-art-01-r01 --env-art-01-r01-case seed
ART="$(mktemp -d /tmp/te-env-r01-candidate.XXXXXXXX)"
cp "$BASE/slot.json" "$ART/slot.json"
bash tools/godot/env_art_01_r01/run.sh "$ART" "$SRC" --env-art-01-r01-case exercise
BACK="$(mktemp -d /tmp/te-env-r01-rollback.XXXXXXXX)"
cp "$ART/slot.json" "$BACK/slot.json"
bash tools/godot/env_art_01_r01/run.sh "$BACK" "$SRC" --no-env-art-01-r01 --env-art-01-r01-case rollback
BIKE="$(mktemp -d /tmp/te-env-r01-bike.XXXXXXXX)"
bash tools/godot/env_art_01_r01/run.sh "$BIKE" "$SRC" --env-art-01-r01-case bicycle
A0="$(mktemp -d /tmp/te-env-r01-a0.XXXXXXXX)"
bash tools/godot/env_art_01_r01/run.sh "$A0" "$SRC" --no-env-art-01
```

R01 与全关两个降级入口已实测。整项撤回时用增量 revert，按顺序撤回 c7078db、1c5983c，现有存档和历史提交照常保留。第一次 R01 开发交接，QA_LEVEL=L2，独立 QA=NOT_RUN，工程 READY_FOR_REVIEW。冻结剧本零差异，两个许可隔离入口沿用，3 个登记工作树，新增 0，根目录约 13.75 GiB，宿主可用约 42.34 GiB。产品及生产 HOLD。

原 G34-C 独立 FAIL、R01 独立 PASS_SCOPED 和当前存档 P1 解除分别保留。原外海、近礁正式 30 秒、223 m 通勤、六居民、26 栋全图／25 栋镇区、采集契约及完整生活链继承。OP-01～25、历史 P0/P1、新海域、成熟沉船、居民美术、OP-25 长热、抖动和商业猫许可发行阻断保留。交接后等总控外审及 Lance 美术裁决。 [唯一质量待办](../art/QUALITY_BACKLOG.md) · [能力台账](../docs/engine/CAPABILITY_REGISTER.md) · [产品路线](../docs/PRODUCT_ROADMAP.md)
