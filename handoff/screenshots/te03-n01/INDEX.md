# TE03-N01 实机与 Cycles 对照索引

WebGL 线性图来自 Apple M4 实机 Chrome RGBA32F 读回，Cycles 图来自 Blender 5.3 32-bit OpenEXR，两者使用同一固定 0 EV、D65、Reinhard/sRGB 显示映射。生产场景均已切换至统一无太阳盘物理天空（`web/assets/te03/`）并移除 `HemisphereLight` 双重叠加；布局回归图使用默认实时显示。

| 固定机位 | WebGL（4211 · N01） | Cycles（同源物理天空） | 关键线性对比 |
|---|---|---|---|
| 双房间天光（晴） | [图](webgl-aperture-sky-open.png) | [图](cycles-aperture-sky-open-shared.png) | `outside-floor` `0.16047 / 0.16492` (`0.973x`)，`room-left` `1.015x` |
| 双房间天光（阴） | [图](webgl-aperture-cal-overcast.png) | [图](cycles-aperture-cal-overcast-shared.png) | `room-left` `0.02913 / 0.02900` (`1.004x`)，`outside-floor` `1.032x` |
| Lab 门洞（室内+室外） | [图](webgl-lab-day.png) | [图](cycles-lab-day-shared.png) | 室内背光墙 `0.985x`，室外碎石 `1.032x`，室内外比 `3.84x` 对 `3.67x` |
| 咖啡馆晴天 | [图](webgl-cafe-day.png) | [图](cycles-cafe-day-shared.png) | `indoor_floor` `0.963x`，`out_of_cone_wall` `1.355x`（原 `1.735x`） |
| 咖啡馆阴雨 | [图](webgl-cafe-overcast.png) | [图](cycles-cafe-overcast-shared.png) | 去除虚假太阳，`chair_back` `1.059x`，`out_of_cone_wall` `1.138x` |
| 咖啡馆雨夜 | [图](webgl-cafe-night.png) | [图](cycles-cafe-night-shared.png) | `chair_back` `0.998x`，`indoor_floor` `0.952x`（夜窗缺室内反射待 N03） |
| 生产布局回归 | [咖啡馆旋转](webgl-cafe-rotated.jpg) · [Lab 封窗](webgl-lab-sealed.jpg) | — | 旋转与封窗均通过 `verify-te02.cjs` |

- 历史冻结 TE03 基线图集：[te03/INDEX.md](../te03/INDEX.md)
- 完整审计与消融：[TE03-NEON-AUDIT.md](../../../docs/engine/TE03-NEON-AUDIT.md)
- 原始数据与哈希：[36 组标准件](../../../docs/engine/TE03-NEON-LINEAR.json) · [Cafe 与 Lab 门洞 ROI](../../../docs/engine/TE03-NEON-CAFE-LINEAR.json) · [短程性能](../../../docs/engine/TE03-NEON-PERF.json) · [TE02 回归](../../../docs/engine/TE03-NEON-TE02-REGRESSION.json)
