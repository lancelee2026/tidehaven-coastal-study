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
