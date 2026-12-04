# TE-G12-SPACE-B · BLOCKED，整体 PARTIAL

A 生产源码 `8d55c940a96ccd3905b72d450e41dbc12c84e398`。Sol 交接 `0f7aa5b`、最终工具 `af3788b`，生产目录与 A 一致。本轮实验提交 `1d3441a05af75a5d095302128ae89efb2dce7f57`，分支 `te-g12/hybrid-indirect`。B 只在独立脚本内绑定。默认启动 `godot --path godot -- --world town`，加 `--g12-space` 单跑 A。整版回退 `git switch te-g12/space-budget`。

Godot 4.7.2 的 [Forward+ 受光选择](https://github.com/godotengine/godot/blob/4.7.2-stable/servers/rendering/renderer_rd/forward_clustered/render_forward_clustered.cpp#L996) 区分网格贴图、探针与实时 GI。[级联更新](https://github.com/godotengine/godot/blob/4.7.2-stable/servers/rendering/renderer_rd/forward_clustered/render_forward_clustered.cpp#L4026) 按视图环境运行，关闭释放、恢复重建。相机覆盖环境同样作用于门窗内外。局部贴图不会暂停级联。

M4 Metal、原生 1920×1080 Medium、VSync 1、雨夜，各 5 秒。实绘与原始序列长度相符。此组 A 本身较 Sol 正式样本快，不覆盖历史门禁。

| 咖啡馆 | FPS | P95 ms | 实绘 |
|---|---:|---:|---:|
| A | 48.69 | 22.032 | 244 |
| A + LightmapGI，SDFGI 开 | 48.61 | 22.016 | 244 |
| A 全视图 SDFGI 关，仅诊断 | 56.96 | 19.117 | 285 |
| 恢复 A | 49.63 | 21.920 | 249 |

61/61 路径匹配，单贴图。两盏真实固定灯 BAKE_DYNAMIC，仅烘间接光，保留实时直射、阴影、反射及 A 的代理。自动探针参与动态受光。烘焙输入只有不透明静态建筑及固定灯，排除活动门、代理、玩家灯、角色与天空。咖啡馆木顶仍可辨，面部变暖。门外对照中两帧均绑定 B，移除 SDFGI 后相邻店铺入口与铺地变暗。恢复 SDFGI 后 45 帧峰值 69.001 ms。没有足够依据启用生产切换。

烘焙 3.96 秒，W1 编辑器工具总计 5.574 秒。EXR 863055、lmbake 115603 字节，本地生成目录约 3.5 MiB。A+B 样本末渲染显存比 A 高约 6.91 MiB，包含替换网格。编辑器退出有节点路径告警，原生对照无脚本错误，退出仍为 7 RID / 11 ObjectDB。早期准备脚本的自动节点名与质量字段错误已修正。实验按装配下标规范重复节点名，装配变更须重建。UV2 副本网格未保留自动 LOD。固定灯关闭后的残余反弹、动态物体间接遮挡及三天气过渡未解决。晴天、阴雨无烘焙，正式 QA、生命周期、上采样均 NOT_RUN。

## 实验复现

在原工作树运行，使用本地授权资产。已有烘焙时仅执行变量初始化与最后一行。编辑器可能重写工程配置，运行前核对差异。生成网格和贴图仅本地缓存，公开提交包含方法和证据。

```zsh
cd '/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G11-B'
bin=/Applications/Godot.app/Contents/MacOS/Godot
out=$(mktemp -d /tmp/g12b.XXXXXX)
args=(--path godot --resolution 1920x1080 --script "$PWD/tools/godot/verify_g12b_indirect.gd" -- --world town --quality medium --weather night --g12-space --g12b-dir "$out" --g10-qa-slot "$out/slot.json")
mkdir -p godot/g12b_local
cp experiments/w1-web-lightmap/addons/w1_baker/baker.gd godot/g12b_local/w1_baker.gd
cp tools/godot/g12b_editor.gd godot/g12b_local/editor.gd
"$bin" "${args[@]}" --g12b-prepare
"$bin" --editor --path godot res://g12b_local/room.tscn -- --g12b-bake
"$bin" "${args[@]}"
```

两候选预算已用完。建议保留 A 的可选入口，默认原生规格与独立上采样档由负责人另行决策。以下为 A 的历史记录。

# TE-G12-SPACE · PARTIAL，独立 QA 已完成

Astra 开发基线与 Sol 独立 QA 均已记录。候选 A 实际运行源码 `8d55c940a96ccd3905b72d450e41dbc12c84e398`，构建 `te-g12-space-a`，本地分支 `te-g12/space-budget`。复用原工作树、导入缓存和本地授权猫。G11-C.0.1 基线运行源码 `e7e9f2c`、键鼠验证 `d141cdf`、本地交接 `90c59ac`、公开 [434106d](https://github.com/lancelee2026/tidehaven-coastal-study/commit/434106d17e3c0e0a0e3128043b43a11a7622d348)。两个历史运行提交的差异只涉及测试脚本。历史路线证据仍可查阅，本候选的独立跨区回归见下文。

## 启动与回退

在本机同一工作树运行。以下 QA 命令使用临时存档。第一次启动前建立目录。

```zsh
cd '/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G11-B'
git status -sb
g12_bin=/Applications/Godot.app/Contents/MacOS/Godot
g12_out=$(mktemp -d /tmp/tidehaven-g12-qa.XXXXXX)
g12_common=(--world town --quality medium --weather night --g10-qa-slot "$g12_out/slot.json")
"$g12_bin" --path godot --resolution 1920x1080 -- "${g12_common[@]}" --g12-space
```

移除 `--g12-space` 后重启可得到原路径，包括跳过代理生成。需要切回整版时，确认工作树干净后执行 `git switch te-g11/c01-shadow-budget`。返回候选用 `git switch te-g12/space-budget`。

## 实现与收益假设

- 已测瓶颈取自 [C.0.1 消融](evidence/te-g11c01/baseline-ablation.json)。咖啡馆关闭本地 Omni 阴影时由 42.76 到 53.03 FPS。小屋关闭异区固定投影时由 39.60 到 47.61 FPS。两项只用来选择试验方向。
- `world_loader.gd` 从装配数据的建筑实例、区域原点和固定建筑构件收集输入。模块建筑排除活动门子树、带动画和 LOD 的构件。旧单体小屋在自己的 JSON 显式声明两个固定结构前缀。每栋建筑共用同一实现。
- `space_render_budget.gd` 用原结构的不透明三角面建立原生遮挡，门窗洞沿用原网格。全部建筑的遮挡和静态代理在进场时一次就绪，跨门不重新构建可见集。无按房间开关整座建筑或灯具的延迟定时器。可见集合由相机和实际遮挡决定。灯的影响范围、投影开关、原生距离淡出、反射与 GI 延用原契约。
- 投影面按建筑局部 4 米格、渲染层、材质面剔除方式合批。使用原顶点、法线与索引，保留位置与近处接触轮廓，合批对象仅参与阴影。原始几何继续承担可见材质与 GI。猫、居民、玩家摆设、动态门及水域保留各自原生路径。未改经济、碰撞、导航和存档。
- 预计减少墙后不可见提交，以及固定建筑在多面阴影中的重复提交。每区合批数只描述输入；实际绘制、P95、GPU 成本和净收益待测。主要风险是 CPU 遮挡开销、批次 AABB 变大、代理未继承导入网格的自动减面，以及开口视线和反射边界。各类成本需以同机位渲染计数和玩家画面对照。
- 候选 B 未启动。G05-W0、G06-W1 已有单房 UV2 后处理、官方烘焙及昼夜数据，TE02 已有分量烘焙。当前 `lighting_env.gd` 的绑定将非夜天气映射为白天，而且没有连续小镇的实例绑定验证。仅在 A 两室性能不足且 GI/静态投影消融显示收益空间时，才考虑单区域间接光烘焙。详见 [W1 记录](../docs/engine/TE-G06-W1-WEB-LIGHTMAP.md) 和 [TE02 能力](../docs/engine/CAPABILITY_REGISTER.md)。

## 开发实测

M4、Godot 4.7.2 Forward+ Metal、1920×1080、比例 1、Medium、VSync 1、雨夜。[原始 JSON](evidence/te-g12-space/dev-smoke.json) · [退出日志摘录](evidence/te-g12-space/exit.txt)

| 空间 | 合批前固定表面 | 投影批次 | 投影三角面 | 遮挡三角面 |
|---|---:|---:|---:|---:|
| 小屋 | 26 | 7 | 10,828 | 728 |
| 咖啡馆 | 55 | 7 | 24,748 | 568 |
| 杂货铺 | 60 | 7 | 24,288 | 608 |

**PASS** 原生启动、候选装配、同进程关/开恢复原投影状态。通过 Godot 输入队列按 W 行走 1.06 米，点击捕获鼠标并转向 −0.0528 rad，期间有 21 个实际绘制帧。猫和三位居民成功挂载，读取到 5 扇门的状态。首次运行暴露旧材质属性名和 primitive mesh 接口差异，已修复并定向复测。**FAIL** 正常退出仍有 7 个 Texture RID 和 11 个零引用 RefCounted。长期增长 **NOT_RUN**。

## 开发检查点预留的独立 QA 入口

先用同一目录、变量和进程内 A/B/A 检查收益。此命令启动固定机位诊断，默认咖啡馆在前，附加 `--home-first` 可换序。每阶段 12 秒，记录原始帧时间、实际绘制、可见/阴影提交和逐灯状态至 `space.json`。若计时器不可得，沿用 NOT_AVAILABLE。

```zsh
"$g12_bin" --path godot --resolution 1920x1080 --script "$PWD/tools/godot/verify_g12_space.gd" -- "${g12_common[@]}" --g12-space --g12-aba --g12-dir "$g12_out"
```

1. **NOT_RUN** 正式门禁。接电、同机位、同灯表和原生比例对照。用 `tools/godot/verify_g11c01_shadows.gd` 加 `--c01-mode final --c01-dir "$g12_out"` 替换上条命令的脚本及 G12 诊断参数，保留 `--g12-space`。两室雨夜各两段 30 秒，均 ≥45 FPS 且 P95 ≤23.012 ms，晴天全浸浅礁 ≥45 FPS 且 P95 ≤33.3 ms。核对真实帧数、角色位置、实际用灯、宿主负载；同进程关闭仅恢复绘制，代理内存仍驻留。冷启和资源基线请用无参数的独立进程。
2. **NOT_RUN** 窗边、门口快速回头、街区/杂货铺、开门和天气切换，猫、NPC、自购灯的近景阴影及雨窗/人物/木顶。实走与同位帧时间分别判定。两室通过后再补已购台灯开启样本。正式光照与美术仍待验收。
3. **NOT_RUN** 捕捞、精确兑换、回家摆灯、存档、咖啡馆互动及进程重启。复用 `tools/godot/verify_g11c0_play.gd`，参数 `--g07-evidence "$g12_out" --c0-transaction --c01-cafe-after-save`，保留候选开关与临时存档；新进程同一存档换 `--c0-reload`。代表性跨区/开门/变天/入水往返累计至少 5 分钟，在同类稳定位置记录节点、对象、有效内存和显存，剔除无效纹理计数。
4. 本次开发没有采集新 JPEG。QA 在采样外按执行令选 3–5 张。基线图仅供对照，见[历史实机图](https://github.com/lancelee2026/tidehaven-coastal-study/tree/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te-g11c01)。若同机位收益落在重复波动内或观察到明显画质退化，保留证据、关闭候选。原生门槛不变，尚未作出切换产品画质或发行决定。

## 原生性能检查点

候选 A 的咖啡馆正式样本 43.73 FPS / 24.719 ms、43.79 FPS / 24.940 ms，FAIL。小屋 50.91 FPS / 21.430 ms、50.19 FPS / 21.650 ms，PASS。晴天全浸浅礁 60.00 FPS / 18.421 ms，PASS。咖啡馆关闭 SDFGI 的短时诊断为 50.93 FPS / 21.632 ms。保留默认无候选的入口，待生命周期和玩法检查收口。[正式采样](evidence/te-g12-space/native-formal.json) · [短对照](evidence/te-g12-space/native-aba.json)

## 独立 QA 记录

渲染生产源码仍为 `8d55c94`，QA 工具提交 `66f7ea4`。原生 M4 接交流电，Godot 4.7.2 Forward+ Metal、1920×1080、比例 1.0、平衡档、VSync 1。A/B/A 与正式采样分进程顺序运行，GPU 与渲染 CPU 阶段计时 NOT_AVAILABLE。宿主启动前 load average 2.57/2.76/2.75。温度未实测。[原始数据](evidence/te-g12-space)

| 样本 | FPS | P95 ms | 实绘帧数 | 可见提交中位数 | 阴影提交中位数 |
|---|---:|---:|---:|---:|---:|
| cafe_on | 44.21 | 24.722 | 531 | 244 | 2101 |
| cafe_off | 42.71 | 25.567 | 513 | 517 | 2405 |
| cafe_restored | 44.27 | 24.707 | 532 | 244 | 2101 |
| cottage_on | 48.57 | 22.818 | 583 | 225 | 2275 |
| cottage_off | 47.47 | 23.047 | 570 | 413 | 2501 |
| cottage_restored | 48.78 | 22.555 | 586 | 225 | 2275 |
| cafe_1 | 43.73 | 24.719 | 1313 | 244 | 2105 |
| cafe_2 | 43.79 | 24.940 | 1314 | 244 | 2103 |
| cafe_sdfgi_off | 50.93 | 21.632 | 408 | 244 | 2099 |
| cottage_1 | 50.91 | 21.430 | 1528 | 225 | 2274 |
| cottage_2 | 50.19 | 21.650 | 1506 | 225 | 2274 |
| cottage_sdfgi_off | 57.12 | 19.846 | 458 | 225 | 2274 |
| shallow | 60.00 | 18.421 | 1801 | 32 | 20 |

原生门禁为小屋 **PASS**、咖啡馆 **FAIL**、浅礁 **PASS**。两地短对照显示提交与帧时间收益。咖啡馆正式样本仍超过 23.012 ms，候选 A 判 FAIL，仅保留实验开关和回退入口。单项移除 SDFGI 是定位试验。咖啡馆测得 50.93 FPS / 21.632 ms，这些数值仅表明 GI 有优化空间。

### 交回 Astra 的开发任务

以原生咖啡馆雨夜为最小切片，继承 G06-W1 的 UV2 和 LightmapGI 间接光流程，验证固定间接光代替该区域实时 GI 的净收益。保持灯具直射、当下阴影、猫与居民受光、玩家灯开关、门窗及各天气状态。首先确认 Forward+ 的绑定和邻区 GI 契约。用同机位比较 B.1 木顶与面部、近景阴影、天气切换长尾，并复测原生双样本门槛。候选 B 此次 QA 为 NOT_RUN，需在开发阶段复核安全绑定后执行。第二候选空间仅此一项。备选产品决策为原生规格与独立上采样档，后者本轮 NOT_RUN，默认画质继续使用原生比例。

### 键鼠、视觉与资源

- 一次真实 Godot 键鼠主路线走通下潜、两种资源各采一次、5 值精确兑换、回家摆灯、存档和咖啡馆进出、对话、开关门。杂货铺晴天交易面板短样本 242 个实绘帧，60.33 FPS / 18.906 ms。首个生命周期脚本从平台斜切撞到边缘，改为先沿横向接街道。定向复测复用同一临时存档，从正常位置出发。未重跑交易。
- 雨夜灯具定向复测从副本存档通过键鼠点亮，实机看到地板受光，底座周围高光仍偏强。第二个进程读档保留已捕捞证据、精确支出、摆位和亮灯状态。正式带自购灯负载的性能门禁 NOT_RUN。
- 咖啡馆同位的新旧帧均保留木顶、窗内灯光与居民面部可读性。门开后由室外仍能看到室内窗与陈设。晴天全浸浅礁可见沙地和海草，雨夜手电近景可辨。猫存在于正式小屋采样，但未完成猫近景影子专门拍摄。跨区视觉自检 PARTIAL，最终美术与听感未签收。
- **生命周期路线 PASS，增长判定 PARTIAL**。同一进程 308.9 秒，8 轮实际经过街区、开关门、切换三态天气、入水和返岸。在同一门口 0.36 米内的 8 组样本里，节点 1971、资源 1894、渲染显存 2233761792 字节、代理空间 3 均恒定。对象由 6361 到 6363，静态内存由 217948840 到 218704748 字节，净增约 0.72 MiB。样本不足以确认增量来源或长期趋势。正常退出仍 7 Texture RID / 11 ObjectDB，FAIL。[轨迹和资源样本](evidence/te-g12-space/settled-lifecycle.json) · [各进程退出记录](evidence/te-g12-space/qa-exits-and-host.txt)
