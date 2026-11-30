# T01.6.4-A2.1 可回滚光照校准

启动候选：`TIDEHAVEN_PORT=4198 node tools/serve.mjs`，打开 `http://127.0.0.1:4198/?lighting=a21`。A 与 A2 分别使用 4196 和 `4197/?lighting=a2`，本工作树也支持去掉参数或用 `?lighting=a2`。两套历史方案与保护标签均保留。

`Cycles sunny benchmark.blend` 是原完整房屋场景的独立副本。相机取 A 批 01 的原始坐标与四元数，垂直 FOV 59°。HDR 和既有天空图均已打包，太阳方向与实机一致。仅标杆场景使用窗外大面积漫射源、AgX 和 Blender 原生海面材质近似实时海面；浏览器使用 ACES Filmic，海面和室外资产未改。

从原源场景重新生成标杆或直接从独立副本重渲染：

```sh
/Applications/Blender.app/Contents/MacOS/Blender -b 'art/Tidehaven Cove.blend' -t 8 --python-exit-code 1 -P tools/blender/render_a21.py -- /path/to/01_cycles_day.jpg
TIDEHAVEN_PORT=4198 node tools/visual/capture-a2.cjs /path/to/acceptance a21
```

晴天继续使用 A2 的线性间接漫反射图集；保留 PBR 色彩管线、可移动家具和动态接触层。真实窗洞驱动的漫射近似用于补足室内方向性天光，原太阳在室内略增强并沿用同一实际遮挡。夜间无晴天图集和窗光，通过现有落地灯及其局部反弹补回座位暗部。没有重新烘焙图集。

A2.1 使用 GLTFLoader 保留的原导出节点名匹配室内接收面；显示名会被规范化，之前的匹配漏掉了部分表面和家具。Chrome 确认沙发六个子网格、三面墙及地板均接入对应的材质实例。恢复接线后，放大的 A2 低采样图集在晴天墙面仍可见颗粒；本轮不继续烘焙或调参，候选未合入正式基线。
