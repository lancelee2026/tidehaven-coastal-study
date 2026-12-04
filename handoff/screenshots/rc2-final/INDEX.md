# TE-RC2-FINAL 实机对照图集（共 5 张正常曝光 JPEG）

每张均直接来自真实运行的 Chrome WebGL2（端口 `4213` / `4214`）与 Godot 4.7.2 Forward+ Metal 原生实机渲染，保持相同资产、机位与 `1280×720` 分辨率：

1. [rc2-final-day-comparison.jpg](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/rc2-final/rc2-final-day-comparison.jpg) — **晴天咖啡馆三方同机位对照**：左 RC2 (`4213` 雾玻璃 + 0 EV)、中 Plan A F1 (`4214` 清晰玻璃 + 物理眼适应)、右 Plan B Godot 4.7 Forward+ SDFGI（0 离线烘焙，真实木地板暖反弹与接触 AO）。
2. [rc2-final-night-comparison.jpg](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/rc2-final/rc2-final-night-comparison.jpg) — **雨夜 4 动态灯具三方同机位对照**：左 RC2 (`4213`)、中 Plan A F1 (`4214` 双开口灯罩 + 射线反照率反弹，6 项 ROI 误差 `4%–30%`)、右 Plan B Godot 4.7 Forward+ SDFGI + SSIL（0 离线烘焙）。
3. [rc2-final-solo-luminaires.jpg](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/rc2-final/rc2-final-solo-luminaires.jpg) — **Plan A F1 单灯逐一实机验收（2×2）**：台灯（真实桌面遮挡 + 向上洗墙）、落地灯、烛台（柔和点光 PCSS 消除波点噪环，`intensity=1.55`）、手电筒（定向射线表面反照率反弹）。
4. [rc2-final-planb-godot-dynamic-move.jpg](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/rc2-final/rc2-final-planb-godot-dynamic-move.jpg) — **Plan B Godot 4.7 Forward+ 动态灯具移动/旋转前后实时对照**（零离线重烘，墙面与地板多跳间接光实时跟随）。
5. [rc2-final-planb-godot-3bld-coexist.jpg](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/rc2-final/rc2-final-planb-godot-3bld-coexist.jpg) — **Plan B Godot 4.7 Forward+ 三建筑共存压测（`59.9 fps` 晴 / `60.0 fps` 夜）**，并如实展示旧 GLB 中 2 张 WebP/JPEG 贴图在 Godot 导入报错导致的碎石/树干白模摩擦点。
