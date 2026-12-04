# TE-G13 · 独立 QA 完成

开发源码 `5451efb61d7fb176185c3bd1e253cd4ca6f74d6d`，构建 `te-g13-product-quality-01`，分支 `te-g13/product-quality`。从本地 G12 最终 `9f4766f` 接续，使用同一工作树、导入缓存、本地授权猫和隔离存档。历史 G12-A 对照、正式门禁以及 G12-B 阻塞记录见 [G12 接力](TE-G12_SPACE_RESUME.md)。

## 画质入口

在原工作树根目录运行。生产入口不需要诊断脚本。本机 Godot 使用 `/Applications/Godot.app/Contents/MacOS/Godot`。

```zsh
godot --path godot --resolution 1920x1080 -- --world town --quality medium --weather night
godot --path godot --resolution 1920x1080 -- --world town --quality medium --weather night --g12-space
godot --path godot --resolution 1920x1080 -- --world town --quality medium --weather night --g12-space --upsampling fsr2-77
```

暂停菜单中的「FSR 2 上采样（实验）」即时切换，仅在平衡档生效，回到平衡档时恢复本进程的选中状态。原生回退为取消勾选、重启省略上采样参数，或使用 `--upsampling native`。0.67 备用比例显式使用 `--upsampling fsr2-67`。菜单选择作用于当前进程，存档继续只保存既有画质档位。原生平衡档开机默认保留 FXAA。上采样时使用 FSR 2 自带时域抗锯齿，关闭额外的 FXAA 与独立 TAA。退出上采样恢复原渲染模式与 TAA 设置。锐化与用户 Mip bias 属性由原设置提供，Godot 根据比例自动计算内部 Mip bias。3D 缓冲重配会重建 FSR 2 历史，切换长尾和动态稳定性待 QA。[Godot 分辨率文档](https://docs.godotengine.org/en/4.7/tutorials/3d/resolution_scaling.html) · [4.7.2 后端处理](https://github.com/godotengine/godot/blob/4.7.2-stable/servers/rendering/renderer_rd/forward_clustered/render_forward_clustered.cpp#L2462)

Compatibility、Mobile 或没有实际渲染设备时，保持原画质档并隐藏菜单选项。A 继续由 `--g12-space` 独立控制。整版回退用 `git switch te-g12/hybrid-indirect`，该版保留 G12 的两个历史入口。G13 修改限于启动切换、现有画质设置、菜单和诊断工具。

## 最小实机验证

M4 接入 Godot 4.7.2 Forward+ Metal，VSync 1。诊断脚本通过活动相机的 CompositorEffect 读取实际 `RenderSceneBuffersRD` 模式、内部尺寸及输出尺寸，随后移除诊断回调。原生缓冲模式为 OFF（255），FSR 2 为 2。窗口输出纹理始终为 1920×1080。

| 路径 | 实际算法 | 3D 内部尺寸 | 输出 |
|---|---|---:|---:|
| 原生平衡档 | 无缩放，FXAA | 1920×1080 | 1920×1080 |
| 平衡档 0.77 | FSR 2 | 1478×831 | 1920×1080 |
| 平衡档 0.67 | FSR 2 | 1286×723 | 1920×1080 |
| 回退原生平衡档 | 无缩放，FXAA | 1920×1080 | 1920×1080 |

0.77 在 A 开启时用键鼠切换。高画质恢复原生 2× MSAA，再选平衡档恢复 FSR 2。0.67 在第二个进程由启动参数启用，A 关闭。通过键鼠 F5 保存、R 改成晴天、F9 读回雨夜，渲染仍为 0.67。两进程均加载猫与三名居民，记录的定向阴影、SDFGI 和 SSAO 保持开启。退出均复现 7 Texture RID 与 11 ObjectDB 告警，既有 FAIL。[原生到 0.77](evidence/te-g13-dev/native-to-fsr2-77.json) · [0.67 启动与读档](evidence/te-g13-dev/cli-fsr2-67.json)

## Sol 独立验证入口

先在独立临时槽跑咖啡馆雨夜 A 原生 → 0.77 → A 原生，各 12 秒。夹具使用既有咖啡馆相机位置，记录真实后端配置、原始帧时间、实绘帧和提交计数，截图在采样后生成。显式加 `--upsampling fsr2-67` 可复用同一夹具做唯一备选。省略 `--g13-compare` 运行菜单冒烟。

```zsh
g13_out=$(mktemp -d /tmp/tidehaven-g13.XXXXXX)
godot --path godot --resolution 1920x1080 --script "$PWD/tools/godot/verify_g13_quality.gd" -- --world town --quality medium --weather night --g12-space --g13-dir "$g13_out" --g10-qa-slot "$g13_out/slot.json" --g13-compare
```

短对照通过才用 `tools/godot/verify_g11c01_shadows.gd` 的 `--c01-mode final --c01-dir "$g13_out"` 跑选定比例的两室及浅礁样本，显式附加 `--g12-space --upsampling fsr2-77` 或已选择的备用比例。正式门禁、真实自购灯开启后的小屋负载、动态影子、猫毛与窗框等细节的时域表现、雨窗和水下、真实动线均为 NOT_RUN。历史 G12 原生咖啡馆仍为 FAIL。记录实际实绘帧数与可比帧时间，分开标记原生和选定档。QA 完成交付后由外审决定是否采用。


## 独立 QA 结果

运行源码仍为 `5451efb`，正式工具提交 `ea72fd7`，动态复测工具 `558fa90`。M4 接交流电、Godot 4.7.2 Forward+ Metal、VSync 1，原 3D 内部 1920×1080，FSR 2 内部 1478×831，输出均 1920×1080。开测负载 2.85/2.26/2.26，系统未报告热警告，实际温度与 GPU 分段计时 NOT_AVAILABLE。固定机位数据和截图分开记录。[数据](evidence/te-g13)

咖啡馆短测原生 → 0.77 → 原生为 48.46 → 50.22 → 48.84 FPS，P95 22.153 → 20.205 → 22.293 ms。0.77 过短测，0.67 性能为 NOT_RUN。历史正式原生咖啡馆 FAIL 保留。

| 0.77 正式样本 | FPS | P95 ms | 实绘帧 | 门禁 |
|---|---:|---:|---:|---|
| 咖啡馆雨夜 1 | 52.94 | 20.910 | 1589 | PASS |
| 咖啡馆雨夜 2 | 54.17 | 20.110 | 1626 | PASS |
| 小屋带猫雨夜 1 | 55.46 | 19.503 | 1664 | PASS |
| 小屋带猫雨夜 2 | 55.22 | 19.731 | 1657 | PASS |
| 小屋带猫与自购灯雨夜 | 50.87 | 21.157 | 1527 | PASS |
| 晴天全浸浅礁 | 60.00 | 18.217 | 1801 | PASS |

性能门禁 6/6 PASS，菜单、恢复原生和隔离档兼容 PASS。动态视觉 PARTIAL。键鼠进出咖啡馆、回头看窗、潜入浅礁和雨夜手电均实跑。连帧中雨窗、居民边缘、椅腿、海草和焦散可辨，未见明显长拖影。

- 同位原生与 0.77 图比较，木纹细节仍可辨，局部边缘锐化偏硬。平移的四帧内，窗框、雨珠和居民上身可辨。拨动视角与潜游时，小物件与近侧海草连帧未出现大块重影。取样长度和逐帧读回限制了瞬时闪烁的判断。
- 已购陶釉灯从 G12 隔离档读回为开启且投影有效。键鼠 E 实际关开各一次，台灯旁有猫和接触暗部。动态路线两处观察期间猫均静坐，跑动时细腿、猫毛及移动投影为 NOT_RUN。
- Esc 鼠标切换实测后端为 FSR2、原生 FXAA，再选高画质实测 2× MSAA。F5 后将天气切为晴天，F9 读回雨夜，仍保有 FSR2 及有效台灯存档。CPU/GPU 归因未测到可用 GPU 时间。
- 0.77 短测原始序列含一次 361.382 ms 单帧，保留原样。正式样本未复现此量级。单次长尾的原因及菜单切换后的稳定时间尚未定位。


正式测量复用已有玩家合法兑换并摆放的 G12 临时档。通过 F9 读档检查台灯开启和投影状态，然后采样。生成的用户存档不进 Git。动态动线首次被暂停菜单阻断，仅复测动态部分。原生启动默认保持原档，FSR2 与 G12-A 继续由菜单或参数控制。历史退出 7 Texture RID、11 ObjectDB，长测与退出归因本轮 NOT_RUN。

正式复现用上面的命令，将脚本切换为 `tools/godot/verify_g13_acceptance.gd`，删去 `--g13-compare`，追加 `--upsampling fsr2-77 --g07-evidence "$g13_out"`。单独复测动态时追加 `--g13-visual-only`。将有已亮自购灯的雨夜 QA 档复制为临时槽 `"$g13_out/slot.json"`。没有符合条件的档时自购灯和其后的带档动线不出结果。

实机图对应同一源码。01 为原生，02–05 为 0.77，03 与 05 来自键鼠复测进程，04 来自正式采样进程。动态观察的临时连帧留在运行目录。[实机图](https://github.com/lancelee2026/tidehaven-coastal-study/tree/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te-g13)
