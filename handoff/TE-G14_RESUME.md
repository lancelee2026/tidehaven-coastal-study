# TE-G14 · 独立 QA 完成，真实睡眠 BLOCKED

从 G13 本地交接 `7a6b18f` 接续，G13 实际运行 `5451efb`，公开交接 `29937aa`。G14 分支 `te-g14/cat-life`，开发源码 `44e52cba9ff31d566f9c1ea47fb371db1cccf2e3`，构建 `te-g14-cat-life-01`。开发与 QA 沿用同一工作树的授权猫、原短音频与现有导航。G13 的 0.77 性能门禁、原生咖啡馆历史 FAIL 及退出债见 [G13 接力](TE-G13_RESUME.md)。

## 本地入口与资产复现

```zsh
g14_blender=/Applications/Blender.app/Contents/MacOS/Blender
g14_godot=/Applications/Godot.app/Contents/MacOS/Godot
"$g14_blender" -b -t 2 --python-exit-code 1 -P tools/godot/build_g14_cat_sleep.py -- "$PWD/godot/assets/glb/cat_domestic_tabby.glb" "$PWD/godot/assets/glb/cat_g14_local.glb"
"$g14_godot" --path godot --resolution 1920x1080 -- --world town --quality medium --weather night --g12-space --upsampling fsr2-77
```

输入依据 `cat_license_manifest.json` 中 Paweł Wałasiewicz 的 BlenderKit Royalty-Free 模型。输入 SHA-256 `3f96f0c88c818c9378bd50da96153d1e759f6b68b4a28d0cf0c1b4ccf2fa259a`。生成脚本以米制骨架追加 1.65 秒躺下、3.8 秒侧卧呼吸与 1.55 秒起身。保留原蒙皮、材质和 9 套历史动作；用四个独立爪端根保持相应肢链附合，逐关键帧量取皮肤最低点并落地。模型无眼睑骨或闭眼形变，眼睛表现继续待验。原始 GLB 与派生 GLB 均仅本地。正式试玩使用原模型和自然坐姿。派生资产仅由调试构建显式追加 `--g14-sleep-preview` 载入。

原生回退可从暂停菜单关闭 FSR 2 或启动时省略 `--upsampling fsr2-77`。整版通过 `git switch te-g13/product-quality` 回退。派生资产保留在本机，G13 不加载它。

## 行为与存档

延用 CatCompanion 的 NavigationAgent3D、门链接、危险区、语义锚点和层 1 视线物理。阴雨及雨夜偏向屋内。坐下陪伴考虑玩家距离和锚点语义，被拒或无合适锚点时冷却后再尝试。入卧前检验肩尾空间和双端地面，预览的卧姿使用同尺寸低位碰撞盒。换姿完成由实际动画结束推进。躺卧时轻抚可被忽略或短呼噜，身体不朝玩家旋转。原 purr 和 chirp 复用，呼噜包络随互动淡入出，叫声通过概率和既有冷却节制。

存档只增加猫快照的可选字段 `sideLying`。过渡中保存为安稳站姿，旧档中缺字段的旧休息/睡眠保守恢复成坐姿。恢复真实侧卧前复核空间，并恢复历史抚摸计数。玩家档和交易字段仍使用原入口。

## 独立运行

本轮开发对照仅做原生少量操作。脚本先观察自主走动，再用可重复的诊断机位/空间检查起卧和读档，后半段属于诊断，不等同于自然巡视。

```zsh
g14_out=$(mktemp -d /tmp/tidehaven-g14.XXXXXX)
"$g14_godot" --path godot --resolution 1920x1080 --script "$PWD/tools/godot/verify_g14_cat.gd" -- --world town --quality medium --weather night --g12-space --upsampling fsr2-77 --g13-dir "$g14_out" --g10-qa-slot "$g14_out/slot.json"
```

独立 QA 应用真实键鼠短路线检查主动靠近和忽略、门及家具、两位置移动投影、临时档重启和雨夜亮自购灯的 30 秒原门禁。体感、性能、人工听感、跨平台须分别记录。原已知退出告警沿历史台账。


## 开发取舍与睡眠阻断

预览实机确认 32 骨动作实际播放，侧卧呼吸期间不跟随玩家转向。E 被猫忽略一次，随后诊断调用确认可接受分支仍保持姿势。F5/F9 恢复卧姿、朝向及已接受抚摸计数 1，起身按 1.55 秒动画完成。晴天近看，起卧中段的四爪支撑不自然，仍可见悬浮感，侧卧爪子也偏僵。真实睡眠为 BLOCKED，预览从默认入口撤出。当前派生文件 SHA-256 `76cf3824f715f53eea000691cd9e3e04aa797506f48478d87c26ef32e01e66c5`。动作实测取自最终资产版本，调试入口隔离提交随后落地。[预览原始记录](evidence/te-g14-dev/preview-day.json) · [躺下中段](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te-g14-dev/preview-descent.jpg) · [侧卧预览](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te-g14-dev/preview-side.jpg)

已复核历史两项候选。公开页面均需选择许可档，价格本次无法确认。两项如选择 Fab Standard，允许随项目商业分发，独立原始资产受限制，购买前仍须核对具体商品档。

| 候选 | 动作与格式 | 接入代价 |
|---|---|---|
| [Cats Pack](https://www.fab.com/listings/43c831f0-fc9f-499d-8d53-9596047dbb5e) | 同套四体型共享 50 骨，含侧卧、伏卧、睡眠和分段进入/结束，FBX/Blender | 需映射到 32 骨，验证根运动、落地与短淡入。 |
| [8 Cats Pack + Animations](https://www.fab.com/listings/194ab6ac-dfcd-47da-a200-e0911ba7ed34) | FBX/Blender，含侧睡、伏睡、从伏卧起身及闭眼表情。公开骨骼结构未确认 | 需先核对骨表和闭眼实现，再评估同模型重定向。 |

[Fab Standard 许可](https://www.fab.com/eula)

## 正式入口最小验证

`44e52cb` 在 M4 Forward+ Metal 雨夜、G12-A + FSR 2 0.77 原生窗口验证。猫自动进入 roam，以 walk 移动约 1.52 米。诊断近景用 E 成功轻抚，进度快照记录一次抚摸和稳定坐姿。键鼠 F5/F9 后整个猫快照相同，包括米制位置、朝向、锚点及抚摸计数。初次复核曾发现读档后残余抚摸转向会覆盖保存朝向，清除临时转向、速度和呼噜后定向复测通过。历史退出仍 7 Texture RID / 11 ObjectDB。真实旧档跨进程验证、自主接近实际落座玩家、猫走动细部与投影、性能和人工听感均留独立 QA。[正式入口实机记录](evidence/te-g14-dev/production-smoke.json)


## 独立 QA

生产仍为 `44e52cb`，正式路线、性能与新进程工具 `10df79a`，定向转向 `bfa70d0`、完整预览 `35cc41b`、稳定步行 `2c1636e`。此前近景回读一度挂起，终止的是该独立诊断进程，正式性能数据维持原样。只修改 QA 夹具。M4 接交流电，Godot 4.7.2 Forward+ Metal，Medium、VSync 1、G12-A 加 FSR 2 0.77，内部 1478×831，显示 1920×1080。GPU 分段计时 NOT_AVAILABLE。

- **陪伴 PASS**。复用已兑换亮台灯的隔离档，通过 Godot 键鼠事件出门、沿原门槛返回、E 关门、C 落座、E 抚摸、F5 保存。一次斜切可走区时被家具挡住，仍从可达点落座。猫自主闲逛、步行、转向和坐下。第一次落座期间继续坐，定向复测中自主发出一次接近请求并进入 approach。没有观察到猫穿过已关前门的链接。关门时从屋内到门廊的导航请求返回不可达。家具全角度穿透未全验。
- **新进程读档 PASS**。过程 PID 98386 与恢复 PID 98500 不同。F9 恢复猫完整快照，包含位置、朝向、姿势与抚摸计数，自购台灯仍亮且投影开启。
- **雨夜性能 PASS**。30 秒 50.658 FPS，P50 19.554、P95 21.165、P99 21.886、最大 54.660 ms。实绘与原始序列均 1520，猫走动累计约 7.24 米，经历转向、走、坐、起身。门槛 45 FPS / P95 ≤23.012 ms。
- **G13 动态猫咪专项 PARTIAL**。使用实际骨架近景连续采帧，分别拍两种天气的转向和稳定步行。诊断路径只指定现有导航目标，脚步由角色原系统运行。步行窗口夜 0.30 米、昼 0.28 米。短帧序列中细腿与尾轮廓可追踪，窗光或室内灯下接触暗部和投影随猫移动。雨夜暗部颗粒仍可见，贴图毛发细丝与长时间时域稳定性尚无法签收。
- **真实睡眠 BLOCKED**。显式预览从站姿起，经 1.65 秒躺下、至少一轮呼吸、E 打扰和 1.55 秒起身后回到站姿。E 接受一次，身体朝向不变且未叫。动态画面见可观察的微小胸背运动，但起卧段支撑丢失、侧卧爪子僵硬。静坐仍是正式入口的安静休息姿势，真睡继续交骨架开发或资产决策。
- **人工听感 NOT_RUN**。真实退出仍 7 Texture RID / 11 ObjectDB，历史 FAIL 保留。交易、浅礁、咖啡馆和生命周期沿用原证据。无新增流派或画质默认调整。

[原始性能、轮次与进程记录](https://github.com/lancelee2026/tidehaven-coastal-study/tree/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/evidence/te-g14) · [短动态预览](https://github.com/lancelee2026/tidehaven-coastal-study/blob/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/evidence/te-g14/sleep-preview.mp4) · [实机截图](https://github.com/lancelee2026/tidehaven-coastal-study/tree/f7dc8132685c1d26b36032336f45d115e2ceedf4/handoff/screenshots/te-g14)

独立复现使用上述临时路径和原生参数，脚本替换为 `tools/godot/verify_g14_acceptance.gd`，并增加 `--g07-evidence "$g14_out"`。临时槽应先复制有已购自购灯且雨夜亮灯的个人 QA 档。完成首次路线后保留槽，分别在新进程追加 `--g14-restart`、`--g14-motion` 或 `--g14-sleep-preview --weather day`。睡眠预览需要本地合法派生 GLB，不属于正式启动路径。
