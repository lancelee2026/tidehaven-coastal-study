# TE03-N03 实机截图与对照索引

本目录收录 `TE03-N03` 在 Apple M4 + Chrome 158 WebGL2（端口 `4211`）上采集的真实运行截图，全部由共享公共引擎渲染（零场景/单窗/单物件特供 Shader）。对应原始线性数据见 [TE03-N03-REFLECTIONS.json](../../../docs/engine/TE03-N03-REFLECTIONS.json)、[TE03-N03-CAFE-LINEAR.json](../../../docs/engine/TE03-N03-CAFE-LINEAR.json) 与 [TE03-N03-AUDIT.md](../../../docs/engine/TE03-N03-AUDIT.md)。

| 截图 | 场景 / 条件 | 验证重点 |
|---|---|---|
| [n03-lab-rack-indoor-day.jpg](n03-lab-rack-indoor-day.jpg) | Lab 室内晴天 · `beauty` | 6 种公共 PBR 材质（镜面金属 0.08、缎面铜 0.35、粗糙金属 0.70、釉面陶瓷 0.12、清漆木 0.10、透射玻璃 0.08）同步响应局部盒投影 PMREM，屋顶不漏蓝天 |
| [n03-lab-rack-indoor-day-no-local-refl.jpg](n03-lab-rack-indoor-day-no-local-refl.jpg) | Lab 室内晴天 · `no-local-refl` | 仅关闭局部反射的对照：室外蓝天直接穿透屋顶映入所有金属/清漆/玻璃表面（`mirror-top` 偏高 18.2×） |
| [n03-lab-rack-indoor-night-on.jpg](n03-lab-rack-indoor-night-on.jpg) | Lab 室内雨夜 · 灯组开 | 夜间室内暖色反射与背景北窗玻璃暖色室内倒影 |
| [n03-lab-rack-doorway-day.jpg](n03-lab-rack-doorway-day.jpg) | Lab 门洞边界 · 晴天 | 金属/陶瓷/玻璃探针横穿门洞，室内外反射平滑过渡无分割线 |
| [n03-lab-open-mirror.jpg](n03-lab-open-mirror.jpg) / [n03-lab-sealed-mirror.jpg](n03-lab-sealed-mirror.jpg) | Lab 开窗 vs `sealed-window` | 封掉北窗后，镜面球内原蓝天窗口反射消失并替换为受光石灰墙（`B/R` 由 `1.581` 降至 `0.629`） |
| [n03-cafe-night-beauty.jpg](n03-cafe-night-beauty.jpg) | Cafe 雨夜 · `beauty` | 三扇北窗呈现真实暖色室内倒影，与 Cycles 线性吻合（`1.04–1.06×`） |
| [n03-cafe-night-no-local-refl.jpg](n03-cafe-night-no-local-refl.jpg) | Cafe 雨夜 · `no-local-refl` | 仅关闭局部镜面反射对照：窗面反射显著回落 |
| [n03-cafe-night-fixtures-off.jpg](n03-cafe-night-fixtures-off.jpg) | Cafe 雨夜 · `L` 关灯 | 固定灯组关闭后局部反射实时合成归零（仅剩无月夜空透射，窗面下降 `14.7×`） |
| [n03-cafe-window-exterior-day.jpg](n03-cafe-window-exterior-day.jpg) | Cafe 北窗外侧 · 晴天 | 同一扇玻璃从室外观察反映室外物理天空，无室内反穿 |
| [n03-cafe-default-mirror.jpg](n03-cafe-default-mirror.jpg) / [n03-cafe-rotated-mirror.jpg](n03-cafe-rotated-mirror.jpg) | Cafe 默认 vs `rotated` | 同一局部镜面球在旋转建筑内保持室内空间结构正确旋转，且地面日光斑随日照方位同步转向 |
| [webgl-cafe-day.jpg](webgl-cafe-day.jpg) / [webgl-cafe-overcast.jpg](webgl-cafe-overcast.jpg) | Cafe 晴天 / 阴雨 | 生产场景三天气完整展示（釉面吧台、橡木、陶瓷杯、窗玻璃与 PCSS 阴影协同） |
