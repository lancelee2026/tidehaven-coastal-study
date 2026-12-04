# TE-G14.1 · PARTIAL，独立 QA 完成

生产源码 `b6cf52092e7a29006708811a7eb52c043ed0fa55`，开发诊断 `2c060a2`，同工作树分支 `te-g14/cat-motion-audio`。基线 [G14 公开交接](https://github.com/lancelee2026/tidehaven-coastal-study/commit/447698ae9f4e1930e436135c89fde72f1e8c67df)，实际生产 `44e52cb`，本地 G14 完成交接 `b8f3d2f`。切回 `git switch te-g14/cat-life` 可复玩旧版。猫原授权 GLB 保留本地并沿用 G14 的资产路径。原生渲染可在暂停菜单恢复，也可启动时省略 FSR2 参数。

## 试玩和测试入口

```zsh
g141_godot=/Applications/Godot.app/Contents/MacOS/Godot
"$g141_godot" --path godot --resolution 1920x1080 -- --world town --quality medium --weather night --g12-space --upsampling fsr2-77

g141_capture=$(mktemp -d /tmp/tidehaven-g141.XXXXXX)
"$g141_godot" --path godot --resolution 1920x1080 --script "$PWD/tools/godot/verify_g141_cat.gd" -- --world town --quality medium --weather night --g12-space --upsampling fsr2-77 --g13-dir "$g141_capture" --g10-qa-slot "$g141_capture/slot.json"
```

追加 `--g141-pet-only` 可仅录晴天、雨夜近距 E 抚摸、固定随机种的正常导航接近到达、一近一远受控猫叫。夹具指定机位和目标，动作由生产角色执行，E 经 Godot 输入系统。Reef 对照用正式混音消费固定的 water blend，再恢复真实场景更新。步态、听感与历史回归各自验收。未入水使用新临时档，工作树沿用现有导入缓存。正式性能 QA 复用 G14 亮自购灯的隔离槽。

## 开发阶段记录

| 项目 | 开发结果 |
|---|---|
| 四足直走 | Blender 原 GLB 独立评估蒙皮，并在 Godot 单独采样 32 骨及原 walk/turn。Walk 周期 1.0 秒，原地循环，根的前后净位移为零。四爪落地段回扫中位 0.223 m/s，身体参考长 0.49 m。前爪支撑最低 ~0.01 cm、后爪 ~0.16 cm，摆动最高约 3.7 cm。四爪按离地 8 mm 阈值识别支撑，占周期约 69–71%，蒙皮首尾接合。在同小屋同航线的直行稳定片段，以四爪端骨作运行时代理，支撑段漂移中位 **9.69 → 1.15 cm**（体长 19.8% → 2.35%，11 段 / 14 段）。新同步使用物理求解后沿前向的实际位移，保留走 0.36 / 接近 0.44 m/s 目标和原避险、导航、碰撞。 |
| 起步、转弯和后腿 | **PARTIAL**。90° / 180°实机按原导航回转，尖转阶段移除旧版每秒 0.09 m 平移。挡住后实际水平速度归零并切回 idle。旧转弯动作只有约 0.83 秒的原地脚摆，骨架没有匹配运行转角的根 Yaw。起步和转步后的个别支撑段仍有约 8–13 cm 偏移。旧程序步态的四个爪端以相同回扫、定相差运动，后肢局部膝角变化可达约 89°，后腿与转换自然度未通过产品签收。保留现有动作和数据，停止继续手调骨架。真实睡眠仍 **BLOCKED**。 |
| 室内底声 | **READY_FOR_OWNER_REVIEW**。同小屋机位录制全混音和独立声轨。晴天玻璃轨低于 −100 dBFS，水下轨原来返屋持续播放但仅约 −126 dBFS。雨夜旧玻璃轨 900–2600 Hz 约占 97%，同带在 Master 约占 81%。旧源为 420 个固定正弦滴水脉冲，12 s 的 QOA 循环终点被错写成约 4.86 s。改为按解码帧设循环终点，窗轨采用真实海边窗雨，28 s 循环。窗轨同频带降至约 34%，Master 约 30%；此段整体 RMS 略升，人工需听是否太近。炉火、海浪、门窗和天气层保留，返岸水下轨淡至 −80 dB 后停止，夹具里 Master 和 Reef 轨均完成采集。若负责人在干燥晴天仍听到异常，当前数据只支持继续排查海浪和风轨。 |
| 猫叫与呼噜 | **READY_FOR_OWNER_REVIEW**。原 PD/CC0 实录保留。呼噜改为每次接受抚摸播放一段完整的约 5.42 秒单次录音，近处提高可辨度。猫本体发声，经 CatVoice 进 Master，独立于天气滤波。真实短喵在接近到达时偶尔触发，冷却仍 18 秒。晴、雨夜 E 各成功一次，呼噜轨约 −24.5 dBFS。正常接近到达录到一次喵叫。隔离近/远同一发声约 −27.5 / −42.8 dBFS。原包络按压缩字节写出的约 1.10 秒循环已移除。首轮诊断机位被墙体正确遮挡，定向换到可达位置后两次 E 均走正常入口。 |
| 待独立执行 | **NOT_RUN**。连续正常键鼠自由路线、睡眠替代资产、人工听感和步态观感、跨进程恢复、本轮 30 秒亮自购灯 45 FPS / P95 ≤23.012 ms 原验收，以及 Windows。性能预期保持 G14 同级，未作通过判断。无 G15、购买或发行。 |

设备 M4、Godot 4.7.2 Forward+ Metal、Medium、G12-A、FSR2 原生后台缓冲报告 1478×831 至 1920×1080。受控挡块属于测试布置，正式门缝保留 G14 历史 PASS，待独立 QA 复查。采集的 master 音频与频带值只证明录到信号和混音差异。人工实听 **NOT_RUN**。窗雨许可与可复制工序见 [资产记录](../godot/assets/audio/g141_window_rain_license.json)。

[原始轨迹与声源记录](https://github.com/lancelee2026/tidehaven-coastal-study/tree/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/evidence/te-g14-1-dev) · [窗雨同机位先旧后新](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/evidence/te-g14-1-dev/window-before-after.mp3) · [晴天抚摸、雨夜抚摸、接近叫声](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/evidence/te-g14-1-dev/cat-day-night-approach.mp3) · [实机图](https://github.com/lancelee2026/tidehaven-coastal-study/tree/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te-g14-1-dev)

原始 PCM 分轨目录 `/tmp/g141dev/{baseline,candidate,pet-candidate}/`。显著分轨和主混音为实际 AudioEffectCapture 输出，Outdoor 分轨在共用低通前，Master 已汇聚场景声。发布仅保留短混音和压缩数值。首轮日夜 E 的素材路径只用于保留遮挡失败，实际交互证据在 `pet-and-voice.json`。

```zsh
python3 tools/godot/summarize_g141_motion.py handoff/evidence/te-g14-1-dev/g14-baseline.json.gz turn-90
python3 tools/godot/summarize_g141_motion.py handoff/evidence/te-g14-1-dev/g141-motion-mix.json.gz walk-side
/Applications/Blender.app/Contents/MacOS/Blender -b -t 2 --python-exit-code 1 -P tools/godot/measure_g141_cat_soles.py -- "$PWD/godot/assets/glb/cat_domestic_tabby.glb" /tmp/g141-soles.json
```

基线工具的 `turn-90` 实际初始朝向已对齐，所以该段为纯直行对照。候选的两段转向已纠正夹具初始朝向，分别实测实际旋转约 90° 和 181°。

## 完整模型与动作采购 · WAITING_OWNER_ASSET_DECISION

价格为 2026-12-05 Fab 商品接口显示的美元未税价，最终以负责人结账档为准。均采用候选自己的模型、骨架和同骨架动作。只换 CatCompanion 的视觉资源及动作映射，保留行为、碰撞、存档 ID、动态投影和导航。

| 候选 | Personal / Professional | 公开动作与接入估算 |
|---|---|---|
| [Cats Pack · Radik Bilalov](https://www.fab.com/listings/43c831f0-fc9f-499d-8d53-9596047dbb5e) | USD 59.99 / 179.99 | [预览](https://youtu.be/2hG-rtDIKFY)。4 体型共用 50 骨，12k 三角面、4 LOD、2K PBR。原地与根运动走路、转身、侧卧/伏卧睡眠的进入、循环、退出；闭眼与抚摸响应待核。Blender/FBX，有平台转换 GLB，优先从源导出并核对完整片段。预计 0.5–1 个开发日及一次独立 QA。 |
| [8 Cats Pack + Animations · KasitStudio](https://www.fab.com/listings/194ab6ac-dfcd-47da-a200-e0911ba7ed34) | USD 16.99 / 40.99 | [预览](https://www.youtube.com/watch?v=GgzelsRGfbs)。公开列出 24 动作、步行、不同躺卧、伏卧起身和闭眼姿势。FBX/Blender。骨数、面数、LOD、原地转身、侧卧起身和 PBR 成本须验货，预计 1–2 个开发日，缺关键连续动作时不采用。 |

[Fab Standard](https://www.fab.com/eula) 允许商业项目内嵌分发和私有协作，不允许独立公开发布原始资产。公开仓只存接入源码、许可和运行证据。优先候选一，原因是它公开确认普通行走、90°/180°转身和分段睡眠，两个商品都未经实机验货。

## 独立 QA

生产源码仍为 `b6cf520`。正式性能、键鼠路线和首次动态/音频夹具为 `b7dbff8`。首段侧面机位起步时被家具部分遮住，仅换机位复拍，工具为 `e4f8743`。两段视频按原始帧时间编码，保留真实 Master 声音。夹具控制机位与短路线目标，猫的转向、移动、停步、坐下由正式导航和动画系统完成。玩家实际出屋、返屋、关门、落座、抚摸和保存由注入的键鼠事件进入正常处理器，不使用诊断传送。

- **动作 PARTIAL**。自然活动里观察到起身、短转、走路和停坐。固定近景约 183° 和 93° 动态对照显示，稳定步行后半段大多数爪端支撑代理漂移约 1–2 cm。跟随转向过渡时的部分前爪、后爪与身体仍不同步，后斜视后腿呈僵硬摆动。直行后的停坐可见，未持续滑行。转弯低位爪端代理相对初始点最大约 21.1 cm，走路首段过渡约 8–13 cm。运行时端骨代理会包含身体转动和动画混合，数值不可直接当作蒙皮接触点绝对误差。后腿和转向美术未签收，真睡仍 BLOCKED。
- **环境技术验证 PASS，人工听感 NOT_RUN**。全新临时档同机位分轨。晴天闭窗雨窗轨 −106.9 dBFS，点火与关火时壁炉轨分别约 −57.0 / −129.4 dBFS。阴雨与雨夜闭窗雨窗轨分别约 −38.8 / −28.7 dBFS。关门雨夜取样的 900–2600 Hz 比例，旧窗轨 96.7% 至本轮 33.9%，主混音 80.6% 至 29.5%。开门开窗及短水下 blend 夹具完成采集，返回干燥后水下轨为零。水下返回项是音频受控对照。人工试听能力不可用，异常声主观判断留负责人。
- **互动音频技术验证 PASS，人工听感 NOT_RUN**。晴天和雨夜在约 1.6 m 各按 E 一次，无业务接口兜底，呼噜轨 −24.38 / −24.46 dBFS，主输出均录得约 5.4 秒发声。固定随机种的正常导航接近到达录到一次猫叫。受控同素材近远对照 −27.50 / −42.78 dBFS。第一段是真实天气和交互混音，后两段距离对照保留猫叫分轨，方便试听。
- **雨夜性能 PASS**。M4 Forward+ Metal，Godot 4.7.2，Medium，G12-A + FSR2 0.77，内部 1478×831、输出 1920×1080。亮自购灯可见且开启投影。30.003 秒 **49.16 FPS / P95 21.98 ms**，P50 20.127 ms、P99 22.847 ms、最大 55.326 ms，实绘与原始序列均为 1475 帧。目标 45 FPS / P95 ≤23.012 ms。样本与预热段记录到自主行走、转身、坐下、起身。
- **导航及存档 PASS**。从旧隔离档正常走出、返屋并关门，前门导航链接关闭，猫无法规划到门廊。斜切家具被挡住，仍能在合理座位坐下并完成 E 抚摸。F5 后退出，独立进程 F9 恢复同一位置、朝向、姿势、锚点和抚摸次数；自购台灯仍亮且投影。完整历史玩法、退出资源告警、跨平台沿用既有记录。

[侧面动态](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/evidence/te-g14-1-qa/side-turn-walk-stop.mp4) · [后斜视动态](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/evidence/te-g14-1-qa/rear-turn-walk-stop.mp4) · [室内混音](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/evidence/te-g14-1-qa/room-mix-and-stems.mp3) · [声音近远及互动](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/evidence/te-g14-1-qa/cat-voice-mix-and-distance.mp3) · [原始数据](https://github.com/lancelee2026/tidehaven-coastal-study/tree/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/evidence/te-g14-1-qa) · [实机 JPEG](https://github.com/lancelee2026/tidehaven-coastal-study/tree/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te-g14-1-qa)

室内样段顺序为晴、阴、雨夜各自 Master，再接雨夜窗雨和晴天壁炉分轨。猫声样段为晴天抚摸、雨夜抚摸、接近到达的 Master，最后接近远猫叫分轨。原始 PCM 在本机 `/tmp/g141qa/mix/`。独立性能入口复用上述参数，将工具换成 `qa_g141_acceptance.gd`，添加 `--g07-evidence "$g141_capture"`，并使用已购台灯的隔离槽。新进程恢复追加 `--g14-restart`。动态及音频入口使用 `qa_g141_motion_mix.gd` 和干净临时槽。
