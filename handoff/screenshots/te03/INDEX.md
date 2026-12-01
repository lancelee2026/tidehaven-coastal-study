# TE03 原始测量与图像

WebGL 图来自实际 Chrome 浮点缓冲。Cycles 图来自离线 EXR。两列使用固定 0 EV、D65、Reinhard/sRGB。咖啡馆沿用 TE02 生产预设，测量时关闭雾和雨粒子。旋转及封窗回归图使用实时默认显示。

| 固定机位 | WebGL | Cycles |
|---|---|---|
| 线性色卡 | [图](webgl-color-display.jpg) | [图](cycles-color-display-shared.png) |
| HDR 白 Lambert | [图](webgl-analytic-white-hdr.png) | [图](cycles-analytic-white-hdr-shared.png) |
| 晴空、阴雨、无月雨夜 | [晴](webgl-sky-axes-day-toward.png) · [阴](webgl-sky-axes-overcast.png) · [夜](webgl-sky-axes-night.png) | [晴](cycles-sky-axes-day-toward-shared.png) · [阴](cycles-sky-axes-overcast-shared.png) · [夜](cycles-sky-axes-night-shared.png) |
| Cornell 色反弹 | [图](webgl-cornell-on.jpg) | [图](cycles-cornell-on-shared.png) |
| 双房间天光 | [开门](webgl-aperture-sky-open.png) · [封门](webgl-aperture-sky-sealed.png) | [开门](cycles-aperture-sky-open-shared.png) · [封门](cycles-aperture-sky-sealed-shared.png) |
| 双房间单灯 | [开门](webgl-aperture-lamp.png) · [封门](webgl-aperture-lamp-sealed.jpg) · [关灯](webgl-aperture-lamp-off.png) | [开门](cycles-aperture-lamp-shared.png) · [封门](cycles-aperture-lamp-sealed-shared.png) · [关灯](cycles-aperture-lamp-off-shared.png) |
| 白炉镜面与大光源阴影 | [白炉](webgl-matrix-furnace.png) · [阴影](webgl-shadows-large.png) | [白炉](cycles-matrix-furnace-shared.png) · [阴影](cycles-shadows-large-shared.png) |
| 透明、磨砂、金属、湿面 | [正视](webgl-transmission-normal.png) · [斜视](webgl-transmission-oblique.png) | [正视](cycles-transmission-normal-shared.png) · [斜视](cycles-transmission-oblique-shared.png) |
| 咖啡馆三天气 | [晴](webgl-cafe-day.jpg) · [阴](webgl-cafe-overcast.png) · [夜](webgl-cafe-night.jpg) | [晴](cycles-cafe-day-shared.png) · [阴](cycles-cafe-overcast-shared.png) · [夜](cycles-cafe-night-shared.png) |
| TE02 布局回归 | [咖啡馆旋转](webgl-cafe-rotated.jpg) · [Lab 封窗](webgl-lab-sealed.jpg) | [冻结 TE02 对照](https://github.com/lancelee2026/tidehaven-coastal-study/tree/7e1bb2a202eb8a87aa62a7c912c5441558767d90/handoff/screenshots/te02) |

- [标准场景](../../../web/lab/calibration/scenes.json) · [咖啡馆相机](../../../web/assets/te02/views.json)
- [原始样例清单](linear/index.json) · [Chrome RGBA32F.gz](linear/webgl-color-display.rgba32f.gz) · [Cycles EXR](linear/cycles-color-display.exr) · [Cycles 分量 EXR](linear/cycles-analytic-normal-passes.exr)
- [36 组线性值及原始数据哈希](../../../docs/engine/TE03-LINEAR.json) · [咖啡馆三天气 ROI](../../../docs/engine/TE03-CAFE-LINEAR.json)
- [TE02 回归](../../../docs/engine/TE03-TE02-REGRESSION.json)含移动、旋转、封窗及天气。多空间金属/陶瓷移动和室内反射仍待采集。
- [性能](../../../docs/engine/TE03-PERF.json) · [压力](../../../docs/engine/TE03-STRESS.json) · [R01–R15](../../../docs/engine/TE03-AUDIT.md)
