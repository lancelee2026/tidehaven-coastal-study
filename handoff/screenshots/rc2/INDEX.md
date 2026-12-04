# TE-RC2 正常曝光实机截图索引

所有截图均为 `http://127.0.0.1:4213/te01.html`（Three.js r185 WebGL2，`ACESFilmicToneMapping` 正常曝光 `1.0`，`1280×720 DPR 1`，默认 `medium` 双线性 PCSS）真实 Chrome 实机渲染，隐藏 HUD：

| 文件 | 场景与状态 | 验证要点 |
|---|---|---|
| [rc2-cafe-day-clear-glass.jpg](rc2-cafe-day-clear-glass.jpg) | `world=cafe&weather=day` | 晴天室内：清晰海景玻璃（`roughness=0.035` 消除浴室磨砂雾感）与窗格地面平滑双线性 PCSS 阴影 |
| [rc2-cafe-day-smooth-shadows.jpg](rc2-cafe-day-smooth-shadows.jpg) | `world=cafe&weather=day` | 门廊近景：外墙雨棚平滑抗锯齿影缘、石板椅子/盆栽柔和阴影（纯影区静态零蠕动 `0.000000`） |
| [rc2-cafe-night-luminaires-before.jpg](rc2-cafe-night-luminaires-before.jpg) | `world=cafe&weather=night`（移动前） | 夜间 5 类正式灯具同屏：固定吊灯 + 右桌陶釉亚麻台灯 + 右后橡木落地灯 + 左桌陶碟烛台 + 吧台手电 |
| [rc2-cafe-night-luminaires-after.jpg](rc2-cafe-night-luminaires-after.jpg) | `world=cafe&weather=night`（移动后） | 实时移动/旋转台灯、落地灯、烛台与手电（零离线重烘）：左右暖光间接反弹、桌椅阴影与右窗手电定向光斑即时跟随 |
| [rc2-grocery-night-luminaires.jpg](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/rc2/rc2-grocery-night-luminaires.jpg) | `world=grocery&weather=night&luminaires=sample` | 同一套灯具契约与 `luminaires.glb` 跨建筑无缝复用至 R13 杂货铺（原生 `/te01.html?world=grocery`） |
