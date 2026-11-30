# HS09 T01.6.4-A2 室内照明候选

- 启动 `TIDEHAVEN_PORT=4197 node tools/serve.mjs`。浏览器打开 `http://127.0.0.1:4197/?lighting=a2`。去掉查询参数回到 A 批光照，`?lighting=hdri` 单独验证 HDR 环境反射。保留端口 4196 的原 A 批工程。
- `Cycles indirect daylight.blend` 为独立场景，包含原 HDR、固定结构、简化的外部反射地面和 6 个间接光接收区。固定接收区是客餐厅地板、门廊内墙／海窗内墙／厨侧内墙及两坡天花。可移动家具、地毯、灯光和摆件均未烘入。梁与西侧隔墙仍使用实时着色。
- Blender 5.3 复现命令：
  ```sh
  /Applications/Blender.app/Contents/MacOS/Blender -b 'art/Tidehaven Cove.blend' -t 9 --python-exit-code 1 -P tools/blender/bake_a2.py
  ```
  将输入换成此处的独立 Blender 文件即可在原小样基础上继续烘焙。使用 Cycles DIFFUSE / INDIRECT，关闭 Direct 和 Color。原建筑参与颜色反弹，专用白色接收区输出仅光照。原房屋的 UV、材质与 GLB 完全沿用 A 批。
- RGBA16F 图集为线性 Rec.709、小端、从底行起，尺寸与分区由 `charts.json` 描述。浏览器按世界坐标重建同一套独立 UV，按表面法线选择接收方向。将白色 Lambert 接收输出换算为 Three.js 入射辐照度，并以 1.8 作为小样匹配系数；晴天的直射仍走原实时方向光和 PCF。接收面削弱原半球和 IBL 漫反射，关闭原窗边解析反弹与接收墙面自发光。
- 室内家具使用同源原始 RGBE 的线性 PMREM，保留 glTF PBR 通道。在天空照明预滤波前限制最高亮度以避免第二个太阳。雨夜关闭全部晴天烘焙采样，改用与雨夜背景同源的低亮 LDR PMREM 和原灯光组的小幅校正。
- A 批地板 AO 按原家具布置烘出，A2 不使用。A2 以当前家具真实网格的近地高度做局部漫反射遮挡，随对象变换及显隐更新。此层仅限客餐区地板和两块地毯；桌面、搁板上的触地效果沿用实时方向阴影和原材质。其余房间及外部天空、海面、地形使用 A 批内容。
- `node tools/visual/capture-a2.cjs <输出目录>` 从当前运行的候选按 A 批实机相机复拍。运行时隐藏提示与天气按钮用于取景。
