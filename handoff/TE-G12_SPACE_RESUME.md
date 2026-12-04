# TE-G12-SPACE · READY_FOR_QA

交给 Sol Medium/High 独立测试。候选 A 实际运行源码 `8d55c940a96ccd3905b72d450e41dbc12c84e398`，构建 `te-g12-space-a`，本地分支 `te-g12/space-budget`。复用原工作树、导入缓存和本地授权猫。G11-C.0.1 基线运行源码 `e7e9f2c`、键鼠验证 `d141cdf`、本地交接 `90c59ac`、公开 [434106d](https://github.com/lancelee2026/tidehaven-coastal-study/commit/434106d17e3c0e0a0e3128043b43a11a7622d348)。两个历史运行提交的差异只涉及测试脚本。历史路线证据仍可查阅，本候选的跨区回归待测。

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

## 独立 QA 入口与判定

先用同一目录、变量和进程内 A/B/A 检查收益。此命令启动固定机位诊断，默认咖啡馆在前，附加 `--home-first` 可换序。每阶段 12 秒，记录原始帧时间、实际绘制、可见/阴影提交和逐灯状态至 `space.json`。若计时器不可得，沿用 NOT_AVAILABLE。

```zsh
"$g12_bin" --path godot --resolution 1920x1080 --script "$PWD/tools/godot/verify_g12_space.gd" -- "${g12_common[@]}" --g12-space --g12-aba --g12-dir "$g12_out"
```

1. **NOT_RUN** 正式门禁。接电、同机位、同灯表和原生比例对照。用 `tools/godot/verify_g11c01_shadows.gd` 加 `--c01-mode final --c01-dir "$g12_out"` 替换上条命令的脚本及 G12 诊断参数，保留 `--g12-space`。两室雨夜各两段 30 秒，均 ≥45 FPS 且 P95 ≤23.012 ms，晴天全浸浅礁 ≥45 FPS 且 P95 ≤33.3 ms。核对真实帧数、角色位置、实际用灯、宿主负载；同进程关闭仅恢复绘制，代理内存仍驻留。冷启和资源基线请用无参数的独立进程。
2. **NOT_RUN** 窗边、门口快速回头、街区/杂货铺、开门和天气切换，猫、NPC、自购灯的近景阴影及雨窗/人物/木顶。实走与同位帧时间分别判定。两室通过后再补已购台灯开启样本。正式光照与美术仍待验收。
3. **NOT_RUN** 捕捞、精确兑换、回家摆灯、存档、咖啡馆互动及进程重启。复用 `tools/godot/verify_g11c0_play.gd`，参数 `--g07-evidence "$g12_out" --c0-transaction --c01-cafe-after-save`，保留候选开关与临时存档；新进程同一存档换 `--c0-reload`。代表性跨区/开门/变天/入水往返累计至少 5 分钟，在同类稳定位置记录节点、对象、有效内存和显存，剔除无效纹理计数。
4. 本次开发没有采集新 JPEG。QA 在采样外按执行令选 3–5 张。基线图仅供对照，见[历史实机图](screenshots/te-g11c01)。若同机位收益落在重复波动内或观察到明显画质退化，保留证据、关闭候选。原生门槛不变，尚未作出切换产品画质或发行决定。
