# TE01 技术底座审计与复用

## 基线

A8.7 的 [公开快照](https://github.com/lancelee2026/tidehaven-coastal-study/commit/a450565a0c39e6c2e99e14a1d66f107cbfd2afd3) 对应本地交接 `a68f754a31`，美术状态为 PARTIAL。保留 A8.7 独立工作树、历次版本切换参数、Blender 文件及导出物。原 A8.7.1 未执行，现场缺陷保留在 [质量待办](../../art/QUALITY_BACKLOG.md)。A8.7 从原工作树执行 `TIDEHAVEN_PORT=4207 node tools/serve.mjs`。TE01 另开 4208，入口为 `/te01.html?world=lab` 与 `/te01.html?world=cafe`。每页显示场景 ID、Three.js 修订、WebGL 和当前源码标识。

## 调用链与决策

下列行号对应 A8.7 冻结版本。美术项的来源判断依据既有文件和 TE01 的分量实验。

| 链路 | 源码与实际行为 | 处置 |
|---|---|---|
| 装配与历史版本 | `web/scene.js:11–18,28–79` 从 cove 场景顺序叠 A3、A5、A6、A8、A8.5、A8.7。旧节点靠标签被找到、移除或保留。丢名字会中止部分替换，其余规则有误留可能。 | 保留完整历史入口。正式新场景直接装配显式资产 ID，历史名称只用于 Blender 的单次摘取和 Lab 对照。 |
| 角色分类及合批 | `scene.js:84–110` 用材质名决定植被、玻璃、帘和灯罩的阴影与排序。合批在对象注册之后进行。 `outdoors-a8.js:30–46,112–177,199–241` 另有裁叶、遮罩、LOD 和合批。 `vegetation-a87.js:131–187` 又按标签裁果盘、删旧节点及替换近层树。 | 抽取已有共享几何、层级及 LOD 思路。新包用 GLB extras 指定类别，加载时按 ID 校验，实例可独立覆色。A8.7 特例留在旧入口。 |
| 室内光场 | `interior-daylight.js:16–35` 用绝对坐标补窗光。 `lighting-a4.js:73–135,207–305,307–365` 负责探针调制、接触阴影、环境替换。 `lighting-house.js:40–132,141–200` 使用房间区域、坡顶、开口和灯位。修过的门洞连续性依赖原布局。 | 保留 A4.1/A8.5 的现场成果。复用 `bake_a4.py:65–136` 的白 Lambert 六向取样，先抽建筑局部坐标、资源加载、遮蔽注册及统一漫反射。后续才迁移方向探针、室内接触阴影与局部反射。 |
| 植被、地面及夜色 | `botany.js:25–44,55–71` 单独算顶点着色。雨夜固定乘色，晴天的地面遮蔽只对部分植被采样。它绕开标准 BRDF、实时阴影接收与灯具。 `ground-material.js:31–54` 单独组合时间、湿地、烘焙遮蔽及雨夜色。 | 用同网格做旧叶 Shader/PBR A/B。正式材质共用太阳、天光、局部遮蔽、夜间能量和湿润值。A87 已确认源树皮有黑裂网，旧导出的调色、法线和 alpha 缩图另查。 |
| 专用水、玻璃、雨与火 | `coast-weather-a7.js:5–41` 已统一两张天空及海况。 `water-a7.js:70–177` 读取 A8 海岸高程并生成水深、波和泡沫。 `windows-a6.js:119–207,261–309` 用局部反射和分开的 `bead/flow`。 `rain-a6.js:37–72` 把小屋屋顶写进遮雨核。 `scene.js:214–229` 分发湿窗、雨、时钟及炉火。 | 冻结 A8.7 动态效果。TE01 复用经过校准的天空图片，提供公用 PBR 水面、玻璃及布局遮雨。后续把成熟的海岸水和雨窗接到共享环境参数。 |
| 原料至成品 | `stage_a8.py:47–95,153–161,365–370` 导入源树、减面、删除部分 PBR 通道，再发布原型。 `surfaces_a8.py:38–82` 对不透明 RGB 走 JPEG、保留带 alpha 图并去重。 `finishes_a87.py:35–64` 在生成 mipmap 前扩边 RGB。 `stage_a87.py:227–266` 从旧树木质支撑点重布叶簇。 | 继续使用米制 Blender、glTF + GLB。TE01 先对部件做边角、法线、类别、透光及支撑审查。发布前检查 mesh 索引、尺寸、来源、许可和室内外响应。完整几何质量门禁留 TE03。 |
| 床品、礁石及摆放 | `vegetation-a87.js:91–152` 局部校正床头底色和床单收边。A87 的分量实验支持木架底色判断，不能推广到枕头。扫描开放底和实机三角破面也需要分别检验。 | 枕头、挂画、遮挡、石材开放面、床品穿插保留原场景待办。公共渲染只能解决光、材质或状态职责问题。 |

## 选型

| 路线 | 可用能力、部署与成本 |
|---|---|
| Three.js r185 / WebGL2（MIT） | 已有 glTF 加载、线性工作色域、PBR、环境反射及实时阴影。现存素材、浏览器交付及烘焙工具能沿用，迁移成本最低。空间探针与游戏控制继续由薄层承担。 |
| PlayCanvas（MIT） | WebGL2/WebGPU、glTF、组件系统、编辑器与运行时 Lightmapper，有公开自托管和 tree shaking 文档。能减轻之后的编辑和烘焙操作，但当前要重适配探针、控制器、海面/雨窗 Shader 和发布流程。 |
| Babylon.js（Apache-2.0） | 支持 glTF、PBR、阴影及 npm 模块。可作为资产验证和渲染功能对照。需要复写 Shader 绑定和场景数据格式适配。 |

只在现有 Three.js 航线上实现 TE01。未比较三个引擎的真实最小包体、GPU 耗时及构建体积，暂无依据为此迁移。WebGPU 另测。 [Three.js 色彩管理](https://threejs.org/manual/#en/color-management) · [Three.js 渲染器](https://threejs.org/docs/pages/WebGLRenderer) · [Three.js 许可](https://github.com/mrdoob/three.js/blob/dev/LICENSE) · [PlayCanvas 引擎](https://developer.playcanvas.com/user-manual/engine/) · [PlayCanvas Lightmaps](https://developer.playcanvas.com/user-manual/graphics/lighting/runtime-lightmaps/) · [Babylon.js PBR](https://doc.babylonjs.com/features/featuresDeepDive/materials/using/introToPBR) · [Babylon.js 许可](https://github.com/BabylonJS/Babylon.js/blob/master/license.md)

## TE01 运行及生产契约

```text
归档素材 + Blender 公共部件 → GLB（资产 ID、材质类别）→ 共享 AssetStore
场景定义 → 局部变换、碰撞、灯具和探针引用 → 同一 start.js
天气预设 → 太阳、天光、曝光、湿润、风、雾和时钟 → 材质、海水、雨、灯具
实际建筑 × 三种天空 → Cycles 八点取样 → 局部坐标插值 → 室内漫反射
```

- `web/engine/start.js` 用同一启动器加载两份 `web/worlds/*.json`。场景声明米制变换、装配、出生点、可行走区域、挡雨空间和灯具。旋转版只从咖啡馆数据读取根变换。世界光方向不随建筑转动，局部灯和探针随建筑转动。八点场是各向同性低频天空响应，采样无太阳与局部灯；开口、墙体或布灯改变仍需要复查。完整带方向和可见度的区域 GI 不在这次实现内。
- `web/engine/materials.js` 明确 opaque、fabric、foliage、glass、water、emissive。底色和发光纹理用 sRGB，法线、AO、金属/粗糙度与遮罩走数据空间，渲染使用线性计算、ACES Filmic 及 sRGB 输出。室内探针替代室外漫反射，AO 只乘一次。太阳和灯具保留直接光，接触细节先用实时阴影，不叠加全局假 AO。玻璃使用 glTF 透射，水面使用统一环境下的 PBR。局部反射、低光玻璃雨滴和互相遮住的多扇玻璃要继续验收。
- `web/engine/assets.js` 共用包加载、资源缓存、几何和纹理，实例有独立变换、材质和 LOD。旧名称摘取留在 `tools/blender/te01_kit.py`。Lab 的可选旧叶着色由 `web/lab/diagnostics.js` 连接，咖啡馆无需加载它。旧树冠或扫描难看的部分不能因 PBR 通过而从小屋问题表关闭。
- `web/assets/te01/catalog.json` 是导出索引，由生产脚本生成，含尺寸、轴和文件引用。正式用途、来源、许可、审核状态仍以 `art/asset-manifest.json` 为准。咖啡馆模块、吧台和家具以可重复脚本作为可编辑源，正式场景可直接使用资产 ID。服从地形和开口要求的摆放可在 Blender 修改。测试诊断对象只存在于 Lab。

```sh
BLENDER=/Applications/Blender.app/Contents/MacOS/Blender
"$BLENDER" -b -t 8 --python-exit-code 1 -P tools/blender/stage_te01.py
python3 tools/blender/pack_te01.py
TIDEHAVEN_PORT=4208 node tools/serve.mjs
```

给 Blender 命令追加 `-- --preview /tmp/tidehaven-te01` 可生成四张离线参考。运行时验收图单独从 Chrome 捕获。晴、阴雨和雨夜用 R 切换，Lab 用样本位置按钮依次观察室内、门洞、廊下和室外。具体浏览器验证结果见下节。

## 实机验收矩阵

Chrome / WebGL2，1920 × 1080、设备像素比 1。执行 `node tools/visual/verify-te01.cjs http://127.0.0.1:4208 /tmp/te01-runtime`。机位只改朝向，移动经过正式碰撞控制器。数值采自实机，未做持续 FPS 或其他实际设备性能结论。

| 项 | 实测与限制 |
|---|---|
| 共享初始化与资产 | Lab 与咖啡馆请求同一 `/engine/start.js` 和两个相同 GLB，每页每包只取一次。按运行场景定义统计共享 19 个资产 ID，含远层树，咖啡馆专属受光 Shader 为 0。Lab 诊断模块在咖啡馆不请求。 |
| 样本与独立实例 | 同一椅、织物、盆栽和岩石在室内、门洞、廊下和室外四个数据位切换。移动/旋转和复制盆栽、橄榄。检查复制件共用几何且拥有独立材质，覆色不影响原盆栽。 |
| 阴雨与夜间植物 A/B | 同一树、机位、曝光与去浅边图集，旧叶着色雨夜仍更亮。截图中心同一 1,100 × 600 区域的 JPEG 8 位亮度均值约 11.30（旧 Shader）与 1.62（PBR），用于定位视觉差异。PBR 植物发光为零，接收常规灯和阴影。日间近看仍能辨认部分叶片卡，扫描礁石仍需开口与接地专项 QA。 |
| 门洞、照明与诊断 | 两场景均沿实际动线进出门洞，晴、阴雨、雨夜往返。底色、法线、AO 可视化，直射、间接、实时阴影与局部探针可切换。当前场景在阴影处偏暗，夜景主要靠局部灯。局部灯间接反弹及多窗透射仍有差距。 |
| 重定位与 LOD | 咖啡馆数据平移 (7.7, 0, 4.2) m，旋转 0.97 rad，缩放 1.06。照常穿过入口，灯位更新。对应局部点的基准/变体探针差为 1.39 × 10⁻¹⁷。橄榄近/远/近 LOD 往返通过，原叶卡近距质感仍待处理。 |
| 可见性及基线 | 页面隐藏期间帧号和环境时钟保持不变，恢复后继续。单独 A8.7 入口实际载入且 R 可换雨夜，不请求 TE01 启动器。 |
| 局部开销 | 上述选定机位，Lab 196–197 次 draw calls、约 21.5 万三角形，咖啡馆 204–205 次、约 30.1 万三角形。新增资产约 7.62 MiB。脚本检查两包位置和法线数据为有限值，三角索引在范围内。可见破面仍需用资产实机验收。 |

**自评 PARTIAL。** 运行时复用和正式资产成链，负责人验收待定。树叶卡极近景、局部灯反弹与玻璃表现有缺口，原小屋 A8.7.1 与 A8.8 的问题继续以质量待办为准。

## 渐进迁移

先在 TE02 校准不同尺寸和朝向下的方向探针、阴影、各材质夜间响应及接触阴影。TE03 对扫描破面、LOD、飞线、底色烘焙污染及遗留道具建立导出检查，再做 TE04 的布景与资源调度。小屋以 TE05 小范围迁移并逐条回归旧照片与动线。咖啡馆仍为正式制作候选，TE06 用实际设备确认扩展成本及美术质量后继续。
