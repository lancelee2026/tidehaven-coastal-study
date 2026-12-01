# Cycles-first 美术流程

专业成品优先。新增模型要同时满足商业使用与源文件公开再分发；记录资源页、作者、版本和许可。保留原下载件、解码文件、标记为 Blender Asset 的可编辑集合与独立 GLB。现用与验收状态分开，见 `asset-selection.json` 和 `asset-manifest.json`。

A3 先在实际住宅内完成比例、台面开孔、暖蓝柜色和陈设布置。打开 `art/Tidehaven Cove A3.blend` 编辑 A3 层。其余几何相对链接到 A 批的 `art/Tidehaven Cove.blend`。Cycles 标杆沿用 01 实机相机（16:9、垂直 59°），使用 A2 同源 Kloofendal HDR、原太阳方向、窗洞漫射补光和 AgX。标杆曝光约 +0.44 EV，海面由离线专用材质近似。实机保留 A 批光照、ACES Filmic、海洋与天气逻辑。

已标记的场景对象经 Blender 导出 GLB 后由 Three.js 加载。A3 只发布替换层并按原始 glTF 节点名停用旧陈设。其余建筑、海岸及已验收家具继续从原 `cove.glb` 读取。旧场景可用 `?interior=a` 即时切回 A 批。被覆盖的厨房、书架书籍与盆栽另有独立归档。A2/A2.1 保留在各自分支。

未来烘焙按固定建筑、可移动家具和动态灯具分别处理。晴雨分开，用线性间接光数据，避免重复计入底色、AO、直射光和显示变换。日常仅做小样预览，里程碑再制作固定机位 Cycles 标杆与实机对照。

## A4 客厅实机光照

沿用 A3 的 AgX 标杆、太阳方向、HDR 天光与窗洞补光。晴天实机沿用 ACES Filmic 和原曝光。客厅以 10 × 8 × 7 个探针替换原半球光与环境漫反射，淡出旧窗边补光和墙面自发光。每个探针按六个方向采集白色 Lambert 接收面的线性漫反射。两次 Cycles 烘焙分别记录间接光和关掉太阳后的窗洞及天空直射光，太阳直射和投影留在实机。可移动家具不参与建筑烘焙。

烘焙脚本为测量面排布独立、留边的 UV，在每个测点平均 16 个纹素。生成的半浮点点阵约 26 KiB，运行时在世界空间三线性插值，再按表面法线混合六个方向，按 π 换算为 Three.js 的入射照度。GLB 的 UV 和 PBR 底色沿用 A3。动态地面接触阴影随家具几何更新，在晴天测试区替代旧地面 AO，建筑顶点 AO 略减弱。原太阳阴影在客厅内略微柔化。另有一张厨房线性全景经 PMREM 用于选定金属和陶瓷，约 256 KiB。单点反射和低频探针对细小遮挡及近物反射有局限。

雨夜关掉晴天点阵和厨房反射，沿用实时夜景，仅调整茶几灯强度与高度、阅读灯罩透光。本地 A4 试玩使用 4200 端口，可用 `?lighting=a3` 还原 A3，或用 `?interior=a` 回看 A 批。

```sh
BLENDER=/Applications/Blender.app/Contents/MacOS/Blender
"$BLENDER" -b 'art/Tidehaven Cove A3.blend' -t 8 --python-exit-code 1 -P tools/blender/bake_a4.py
TIDEHAVEN_PORT=4200 node tools/serve.mjs
node tools/visual/capture-a3.cjs /path/to/acceptance http://127.0.0.1:4200/
```

## A4.1 全屋光照

A4 在 X = −9.12 m 附近把共享地板、前门内墙和屋顶从探针切回旧填充。A4.1 按实际外墙和坡屋顶界定室内，客餐厅、厨房、玄关和前部阅读角共用一组连续探针。卧室使用独立的平顶探针。插值跳过隔墙和屋顶外的采样点，两组光场只在卧室门洞周围混合。前门门槛使用实际开口附近的采样，庭院和外墙平面留给室外光照。

沿用 A4 的六方向线性烘焙、校准曝光和太阳方向。移开落在固定橱柜、木梁附近的探针，从同侧空气中测量；半浮点纹理的 alpha 记录采样有效性。晴天场由 Cycles 间接光和关掉太阳后的天光组成。西侧三扇小窗跟随实际开口，玻璃及软帘以开口衰减近似。动态接触阴影覆盖卧室和餐区，旧地面家具 AO 在新光场内淡出。

雨夜使用单独的线性探针，记录固定灯具的反弹与雨夜天光；桌灯火焰、炉火闪烁及灯具直射仍由实机处理。点光可见性依据墙体和门窗近似计算。厨房金属晴天沿用 A4 环境图，雨夜使用本房间的低分辨率全景，其他材质用雨夜天空反射。两张漫反射点阵及雨夜厨房全景合计约 421 KiB。探针保留低频光照，细部遮挡和近距离镜面反射仍有空间误差。

本地 4201 默认 A4.1，`?lighting=a4`、`?lighting=a3` 依次回看 A4、A3，`?interior=a` 返回 A 批。固定机位新增 `09_room_transition` 和 `10_bedroom`。复现时使用同一份 A3 Blender 工程。

```sh
BLENDER=/Applications/Blender.app/Contents/MacOS/Blender
"$BLENDER" -b 'art/Tidehaven Cove A3.blend' -t 8 --python-exit-code 1 -P tools/blender/bake_a41.py -- --weather day
"$BLENDER" -b 'art/Tidehaven Cove A3.blend' -t 8 --python-exit-code 1 -P tools/blender/bake_a41.py -- --weather night --samples 72
TIDEHAVEN_PORT=4201 node tools/serve.mjs
node tools/visual/capture-a3.cjs /path/to/acceptance http://127.0.0.1:4201/ 09_room_transition 01_livingroom_ocean 10_bedroom 08_storm_livingroom
```

## A5 室内美术

在 A3 Blender 实际房间里布景，新增可编辑的 `art/Tidehaven Cove A5 Interior.blend` 和单一实机替换层。床组按原双人床占地适配，保留床品的褶皱、垂坠和各自的 PBR 贴图；床边采用实扫床头柜与复用的褶皱亚麻灯，书桌布置打开的书与搪瓷杯。餐椅保留原模型并调整漆面。原水槽、龙头和炉灶继续使用，水槽供件的木边被连续橡木台面替代。

餐厨共享一盏哑光吊灯，门外廊架使用搪瓷吊灯。两盏灯各对应一个原有动态点光位置，安装长度随实际梁高适配。卧室灯罩和灯泡分别响应夜间灯光。新家具仍用 A4.1 的动态接触阴影；晴天客餐厅的数据沿用 A4.1，卧室围绕实际窗洞更新其探针片段。雨夜按新灯泡位置重烘焙固定灯具、窗洞冷光和厨房反射，桌灯与炉火保持实时。新增实机 GLB 约 7.4 MiB，复用原 A3 房屋与资产层。

本地 4202 默认载入 A5。`?interior=a41` 加载 A4.1 资产及光照，`?lighting=a4`、`?lighting=a3`、`?interior=a` 复现旧版。新增机位 `11_dining_transition` 拍到吊灯和旧接缝区域，卧室雨夜与 `10_bedroom` 使用同一视角。

```sh
TIDEHAVEN_PORT=4202 node tools/serve.mjs
```

服务运行后，在工程根目录执行下列命令。下载来源、版本、作者和许可随原始文件记录，解码中间件可重建。

```sh
BLENDER=/Applications/Blender.app/Contents/MacOS/Blender
python3 tools/blender/fetch_a5.py
mkdir -p web/conversion/a5-decoded
TIDEHAVEN_PORT=4202 TIDEHAVEN_DECODE_DIR="$PWD/web/conversion/a5-decoded" \
  TIDEHAVEN_DECODE_TEXTURE_SIZE=1024 sh tools/decode-interiors.sh \
  rumpled-single-bed cupboard scholars-writing-desk wooden-chair open-book blue-enamel-mug \
  dome-pendant-lamp green-enamel-pendant-lamp cream-two-slice-toaster
"$BLENDER" -b 'art/Tidehaven Cove A3.blend' -t 8 --python-exit-code 1 -P tools/blender/stage_a5.py
"$BLENDER" -b 'art/Tidehaven Cove A3.blend' -t 8 --python-exit-code 1 -P tools/blender/bake_a5.py -- day
"$BLENDER" -b 'art/Tidehaven Cove A3.blend' -t 8 --python-exit-code 1 -P tools/blender/bake_a5.py -- night
node tools/visual/capture-a3.cjs /path/to/acceptance http://127.0.0.1:4202/ \
  10_bedroom 10_bedroom_storm 06_kitchen_details 11_dining_transition 08_storm_livingroom
```

给布景命令追加 `-- --preview /tmp/a5-cycles` 可输出 Cycles 检查小样。

## A6 玻璃、窗帘与雨水

按建筑窗框导出六扇窗的 24 块实际玻璃。客餐厅和卧室各用一组晴天、雨夜 Cycles 全景。实机按视角混合玻璃反射，用房间边界近似反射视差，并以 A5 的灯位补充近处灯具高光。雨夜水珠按窗格分布，附着水珠与滑落水痕共用玻璃材质，通过法线和粗糙度表现水滴。透射保留真实窗外画面，目前采用近似透射。

重新塑造厨房和卧室短帘的褶皱与下缘，保留客厅原纱帘造型。调整玻璃、纱帘和世界雨的深度与内外遮挡。世界雨使用一组共享雨线，按斜屋顶、出檐和廊架实木位置挡雨，雨仍穿过开放的格栅。调整左枕接触面，在台面下增加固定挂布的短杆。复用现有织物和金属材质，新增运行时资产约 0.73 MiB。

```sh
BLENDER=/Applications/Blender.app/Contents/MacOS/Blender
"$BLENDER" -b 'art/Tidehaven Cove A3.blend' -t 8 --python-exit-code 1 -P tools/blender/stage_a6.py
TIDEHAVEN_PORT=4203 node tools/serve.mjs
node tools/visual/capture-a3.cjs /path/to/acceptance http://127.0.0.1:4203/ \
  01_livingroom_ocean 08_storm_livingroom 12_sea_glass_oblique 10_bedroom_storm 13_porch_storm
```

`?interior=a5` 可原样回看 A5。相同端口也保留 A4.1、A4、A3 和 A 的入口。布景命令可追加 `-- --preview /tmp/a6-cycles`，生成卧室雨夜 Cycles 小样。

## A7 海洋、天空与天气

晴天沿用 Kloofendal 多云摄影原片，将摄影太阳对准室内烘焙和实机直射光使用的方向。雨夜采用同地点的独立阴天原片，在线性色彩空间校准。每种天气共用一张全景供天空、环境反射、海水和玻璃取样。海平线按视线方向延续，远水和岸上景观向同一天空低空色散射。保留 A5 室内探针、局部环境反射与灯光能量基线。门廊搪瓷灯局部限制自身灯泡的近场受光，门廊和室内受到的照明能量沿用原值。

近岸复用实机地形高程，按水深估算吸收、沙底可见度、破浪前缘和回流泡沫。海面使用多方向世界坐标波组。细浪、粗糙度和原有降雨由同一风场控制。远处衰减高频法线与天空高光，以背景中的海面延续有限网格。留下的近似包括水下透射、泡沫流动和远海空气透视。两张全景与天气配置共约 266 KiB，只有 A7 默认入口请求，新旧实机共用波纹和高程资源。

```sh
python3 tools/blender/sky_a7.py /tmp/kloofendal_overcast_puresky.jpg
BLENDER=/Applications/Blender.app/Contents/MacOS/Blender
"$BLENDER" -b 'art/Tidehaven Cove.blend' -t 8 --python-exit-code 1 -P tools/blender/preview_a7.py -- /tmp/a7-cycles day
"$BLENDER" -b 'art/Tidehaven Cove.blend' -t 8 --python-exit-code 1 -P tools/blender/preview_a7.py -- /tmp/a7-cycles storm
TIDEHAVEN_PORT=4204 node tools/serve.mjs
node tools/visual/capture-a3.cjs /path/to/acceptance http://127.0.0.1:4204/ \
  01_livingroom_ocean 08_storm_livingroom 14_coast_day 14_coast_storm 13_porch_storm
```

Cycles 小样使用同一海岸相机与天空，实机采纳其材质和天气关系。`?interior=a6` 可回看 A6 的海天、窗雨和灯罩，原有回退参数继续有效。

## A8 庭院与海岸近景

以温带至暖温带的海边乡居作为本轮布景假设。砾石上方以低草、耐盐雾的 *Searsia lucida* 和较低的风剪树形成防护层。*Searsia lucida* 有耐盐雾、干旱和风的野外依据。以 tevy 的 *Olea europaea* 作为避风向阳处的主树，放在屋后及草坡内侧。海岸两种 Island Tree 保留原名和造型，未指定实际物种。矮花和薰衣草放在排水较好的路径边，蓝绣球留在避风区及花盆附近。室内和门廊切花从同组网格裁剪，茎部合拢到原花瓶内。廊架常春藤贴合柱面、横梁和两根格栅。 [SANBI *Searsia lucida*](https://pza.sanbi.org/searsia-lucida) · [RHS 橄榄树](https://www.rhs.org.uk/plants/olives) · [RHS 海岸植物](https://www.rhs.org.uk/garden-design/sustainable-planting-combinations/problem-solving/coastal-foliage-flower)

两棵橄榄树各采用 0 m 和 32 m 两级同源 LOD，根部落在原碰撞实测位置。恢复旧树叶原始遮罩并剪除部分离枝碎片。重烘庭院、岸岩与树冠的日照可见度。近地表使用草、沙、步道三种米制贴图与沙粒法线，依据原地形高程做湿沙过渡。两类已有扫描覆盖旧礁石群，调整埋入、湿色与近岸碰撞范围。踏石沿原布置修圆边缘。晴天缩减浅水回流白网和外海白沫，保留岸边破浪和 A7 天气。窗台陶罐和茶几小碟只作有支撑和净空的局部摆放调整。

Blender 导出共用网格及放置矩阵。Three.js 按空间格网合批草丛、花卉和岩石，共用原有石材贴图。A8 运行时资源约 7.9 MiB，只在 A8 入口加载。`?interior=a7` 完整回看 A7。室内道具、构造、照明与雨窗余项见 [质量待办](QUALITY_BACKLOG.md)。

```sh
TIDEHAVEN_PORT=4205 node tools/serve.mjs
```

```sh
python3 tools/blender/fetch_a8.py
python3 tools/blender/surfaces_a8.py
mkdir -p web/conversion/a8-decoded
TIDEHAVEN_PORT=4205 TIDEHAVEN_DECODE_DIR="$PWD/web/conversion/a8-decoded" \
  TIDEHAVEN_DECODE_TEXTURE_SIZE=768 sh tools/decode-interiors.sh \
  wildflower-patch lavender-clump blue-hydrangea creeping-ivy olive-tree olive-tree-lod1
BLENDER=/Applications/Blender.app/Contents/MacOS/Blender
"$BLENDER" -b 'art/Tidehaven Cove.blend' -t 8 --python-exit-code 1 -P tools/blender/stage_a8.py
python3 tools/blender/surfaces_a8.py --compact
node tools/visual/capture-a3.cjs /path/to/acceptance http://127.0.0.1:4205/ \
  15_garden_close 16_tree_up 17_coast_close 13_porch_storm 18_bouquet_close
```

给布景命令追加 `-- --preview /tmp/a8-cycles` 可生成花境和切花 Cycles 检查图。交接图取自 Three.js 实机。

## A8.5 室内细节与雨夜照明

从餐桌后沿向海窗的同机位先复核暗部。右窗座的壁灯照向书页和坐垫，也补给书架与通行区。厨房设置两段带扩散罩的工作灯，贴合窗框上沿和原备餐架。复用 A4.1 探针网格与混合权重。按实际灯位重烘 Cycles 雨夜间接光，并更新厨房、客餐厅玻璃和卧室玻璃三个局部反射。实时光源用语义 ID，炉火闪烁只调壁炉灯。晴天沿用原数据；海天、遮雨、玻璃水滴和 A8 植被继续使用原路径。

壁炉在原石构和壁板范围内开出火膛。铸铁炉箅、分层火砖、柴薪和灰烬共同遮挡不同朝向的火焰。床头分量实机诊断确认底色图带烘入暗斑，修复两张底色图，复用原木纹细节、法线、A6 枕头及投影。卧室保留一本带原创文字的书，搪瓷杯有实体杯底；三处拿铁统一为杯内液面和一张奶泡纹理。窗台陶罐沿用 A8 净空位置。护窗按建筑测量的六扇窗重建开缝百叶。烟囱新增交错石砌、压顶、有开口的陶管和泛水，卧室门在原开口追加凹槽和嵌入拉手。

```sh
TIDEHAVEN_PORT=4206 node tools/serve.mjs
```

```sh
python3 tools/blender/fetch_a85.py
python3 tools/blender/finishes_a85.py
mkdir -p web/conversion/a85-decoded
TIDEHAVEN_PORT=4206 TIDEHAVEN_DECODE_DIR="$PWD/web/conversion/a85-decoded" \
  TIDEHAVEN_DECODE_TEXTURE_SIZE=768 sh tools/decode-interiors.sh \
  split-firewood-stack book-row-with-leaning-book upright-book-row
BLENDER=/Applications/Blender.app/Contents/MacOS/Blender
"$BLENDER" -b 'art/Tidehaven Cove A3.blend' -t 8 --python-exit-code 1 -P tools/blender/stage_a85.py
PYTHONPATH=tools/blender python3 -c 'from pathlib import Path; from surfaces_a8 import compact_glb; compact_glb(Path("web/assets/details-a85/details.glb"))'
node tools/visual/capture-a3.cjs /path/to/acceptance http://127.0.0.1:4206/ \
  19_whole_house_storm 20_hearth_side_storm 21_desk_detail_day 22_shutters_day
```

`?interior=a8` 还原 A8 资产与探针。基线与改版均以 `19_whole_house_storm` 在普通实机路线截图。Blender 命令可追加 `-- --preview /tmp/a85-cycles` 生成离线雨夜宽景用于生产对照。新增运行资源共 5.50 MiB，其中细节 GLB 约 4.8 MiB，其余为两张床品底色图、探针与布局。A8 回退不请求这批资源。各项遗留范围见 [质量待办](QUALITY_BACKLOG.md)。

## A8.7 植被与近景道具

用同部位对照橄榄树源 GLB、A8 Blender 导出和 A8.5 Chrome。树皮黑裂网在源底色里已出现。源叶片卡在导出时缩小并丢失部分细节，旧植物着色未使用地表可见度，缩小贴图的边缘采样会混入浅色。沿用橄榄树原树形，用归档的 CC0 树枝照片按世界尺度投影树皮。保持透明遮罩形状，在生成 mipmap 前用邻近叶色扩展低透明区域。旧海岸树保留原树干和远层，近层的叶枝按实际木质支撑点重新布置。

用 A7、A8 和 A8.5 同视角确认草地覆盖和接地问题已有历史。按原地形三角网落地，在屋前、坡肩和步道两侧分簇放置三种草丛。保留潮线、湿沙、踏石和岸岩。在原阳光可见度旁增加常驻接地遮蔽通道，晴雨共用。藤蔓以木质茎攀附廊柱，绣球近景拆散球形轮廓。替换外窗、卧室书桌及主书架的黑盆栽，删除外窗断条织物、窗座上的旧灯和线，以及柜顶悬空毯。床头局部校正残余底色强反差，床单头侧收边，保留枕头、光场及投影。

```sh
TIDEHAVEN_PORT=4207 node tools/serve.mjs
```

```sh
mkdir -p web/conversion/a87-decoded
TIDEHAVEN_PORT=4207 TIDEHAVEN_DECODE_DIR="$PWD/web/conversion/a87-decoded" \
  TIDEHAVEN_DECODE_TEXTURE_SIZE=768 sh tools/decode-interiors.sh olive-tree olive-tree-lod1
python3 tools/blender/finishes_a87.py
BLENDER=/Applications/Blender.app/Contents/MacOS/Blender
"$BLENDER" -b 'art/Tidehaven Cove A3.blend' -t 8 --python-exit-code 1 -P tools/blender/stage_a87.py
node tools/visual/capture-a3.cjs /path/to/acceptance http://127.0.0.1:4207/ \
  24_slope_house_day 25_olive_bark_day 26_path_olive_crown_day 27_sill_planting_day 28_headboard_storm
```

若缺少归档的源 GLB，沿用 A8 的 `tools/blender/fetch_a8.py`。Blender 命令可追加 `-- --preview /tmp/a87-cycles` 检查植被及橄榄树皮。A8.7 新增约 4.29 MiB 运行资源，主要为树叶贴图和空间批次布局。既有入口不加载该层。加 `?interior=a85` 还原 A8.5。

## 本地复现

原料均已归档。若需从压缩原件重新解码，在本地服务开启后用 `TIDEHAVEN_PORT=4199 sh tools/decode-interiors.sh kitchen-base-unit-sink cream-dome-kettle pine-bread-board potted-aspidistra lying-book-stack`。在工程根目录执行：

```sh
BLENDER=/Applications/Blender.app/Contents/MacOS/Blender
"$BLENDER" -b --python-exit-code 1 -P tools/blender/prepare_a3.py
"$BLENDER" -b -t 8 --python-exit-code 1 -P tools/blender/stage_a3.py
"$BLENDER" -b 'art/Tidehaven Cove A3.blend' -t 8 --python-exit-code 1 -P tools/blender/render_a3.py -- /path/to/01_cycles_day.jpg
"$BLENDER" -b 'art/Tidehaven Cove A3.blend' --python-exit-code 1 -P tools/blender/export_a3.py
TIDEHAVEN_PORT=4199 node tools/serve.mjs
```

同机位实机：`node tools/visual/capture-a3.cjs /path/to/acceptance`。

## TE01 正式建筑复用

A8.7 保留为独立技术预研基线。正式咖啡馆组件通过 `tools/blender/te01_kit.py` 与 `stage_te01.py` 复现，Blender 与实机使用同一组建筑局部尺寸和环境约定。场景编排及海边小镇复用见 [TE01 审计与运行契约](../docs/engine/TE01-AUDIT.md)。
