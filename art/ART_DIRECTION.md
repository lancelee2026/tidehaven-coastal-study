# Cycles-first 美术流程

专业成品优先。新增模型要同时满足商业使用与源文件公开再分发；记录资源页、作者、版本和许可。保留原下载件、解码文件、标记为 Blender Asset 的可编辑集合与独立 GLB。现用与验收状态分开，见 `asset-selection.json` 和 `asset-manifest.json`。

A3 先在实际住宅内完成比例、台面开孔、暖蓝柜色和陈设布置。打开 `art/Tidehaven Cove A3.blend` 编辑 A3 层。其余几何相对链接到 A 批的 `art/Tidehaven Cove.blend`。Cycles 标杆沿用 01 实机相机（16:9、垂直 59°），使用 A2 同源 Kloofendal HDR、原太阳方向、窗洞漫射补光和 AgX。标杆曝光约 +0.44 EV，海面由离线专用材质近似。实机保留 A 批光照、ACES Filmic、海洋与天气逻辑。

已标记的场景对象经 Blender 导出 GLB 后由 Three.js 加载。A3 只发布替换层并按原始 glTF 节点名停用旧陈设。其余建筑、海岸及已验收家具继续从原 `cove.glb` 读取。旧场景可用 `?interior=a` 即时切回 A 批。被覆盖的厨房、书架书籍与盆栽另有独立归档。A2/A2.1 保留在各自分支。

未来烘焙按固定建筑、可移动家具和动态灯具分别处理。晴雨分开，用线性间接光数据，避免重复计入底色、AO、直射光和显示变换。日常仅做小样预览，里程碑再制作固定机位 Cycles 标杆与实机对照。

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
