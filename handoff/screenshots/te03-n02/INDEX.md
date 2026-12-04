# TE03-N02 尺寸感知阴影（PCSS）实机与 Cycles 对照索引

标准件图采用固定 0 EV、D65、Reinhard/sRGB 共同显示映射（WebGL RGBA32F vs Cycles 64-sample 32-bit EXR）；生产实景图采用默认实时显示。

| 对照用例 | WebGL（4211 · N02 PCSS） | Cycles（64-sample EXR） | 关键实测 |
|---|---|---|---|
| 原 R08 小光源（Point `0.025 m`） | [图](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te03-n02/webgl-point-r0025.png) | [图](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te03-n02/cycles-point-r0025-shared.png) | 锐利基线，`high` 半影宽 `1.83 / 2.11 px` |
| 原 R08 大光源（Point `0.32 m`） | [图](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te03-n02/webgl-point-r032.png) | [图](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te03-n02/cycles-point-r032-shared.png) | `>0.01` 变化 **`1.12%`**（Cycles `1.27%`，原 `0%`）；`high` 半影 `17.26 / 20.78 px` |
| 未见大半径（Point `0.45 m`） | [图](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te03-n02/webgl-point-r045.png) | [图](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te03-n02/cycles-point-r045-shared.png) | `>0.01` 变化 `1.55%`（Cycles `1.78%`）；`high` 半影 `25.75 / 30.02 px` |
| 聚光大半径（Spot `0.24 m`） | [图](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te03-n02/webgl-spot-r024.png) | [图](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te03-n02/cycles-spot-r024-shared.png) | `>0.01` 变化 `0.81%`（Cycles `0.96%`）；`high` 半影 `11.95 / 15.37 px` |
| 太阳宽角直径（Sun `0.10 rad`） | [图](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te03-n02/webgl-sun-r010.png) | [图](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te03-n02/cycles-sun-r010-shared.png) | `>0.01` 变化 `0.40%`（Cycles `0.53%`）；`high` 半影 `7.48 / 8.69 px` |
| Cornell 盒（Point `0.15 m`） | [图](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te03-n02/webgl-cornell-on.png) | [原对照](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te03/cycles-cornell-on-shared.png) | 近接触锐利、远端自然柔化 |
| 生产透明植被投影（Lab 橄榄树） | [图](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te03-n02/webgl-lab-foliage-shadow.jpg) | — | `alphaTest=0.53` 细碎叶影、柱脚锐利无漏光 |
| 生产移动资产投影（Lab 移动道具） | [图](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te03-n02/webgl-lab-moved-props-shadow.jpg) | — | 移动椅/岩/球实时投影正常，与接触层职责分离 |

- N02 完整审计：[TE03-N02-AUDIT.md](../../../docs/engine/TE03-N02-AUDIT.md)
- N02 原始数据：[半影与剖面](../../../docs/engine/TE03-N02-SHADOWS.json) · [36 组标准件](../../../docs/engine/TE03-N02-LINEAR.json) · [13 组隔离性能](../../../docs/engine/TE03-N02-PERF.json) · [TE02 回归](../../../docs/engine/TE03-N02-TE02-REGRESSION.json)
- 保留历史图集：[TE03 原基线](../te03/INDEX.md) · [TE03-N01](../te03-n01/INDEX.md)
