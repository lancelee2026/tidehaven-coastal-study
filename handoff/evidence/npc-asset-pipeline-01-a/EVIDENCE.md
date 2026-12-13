# NPC-ASSET-PIPELINE-01-A · 外审证据索引

2026-12-13 · 许可过滤开发快照 · 沿用原实验量测

[完整技术选型报告](REPORT.md) · [工具及许可清单](TOOL-AND-LICENSE.md) · [机器可读索引](index.json) · [阶段 RESUME](../../NPC-ASSET-PIPELINE-01-A_RESUME.md)

## 四张诊断正交原始画面

[正面](diagnostic-ortho/DEBUG_SURVEY_CAMERA_front.png) · [背面](diagnostic-ortho/DEBUG_SURVEY_CAMERA_back.png) · [左侧](diagnostic-ortho/DEBUG_SURVEY_CAMERA_left.png) · [右侧](diagnostic-ortho/DEBUG_SURVEY_CAMERA_right.png)

Blender Cycles 离线技术测试，角色为 MPFB 和 MakeHuman 系统 CC0 数据组装的同一具测试体。四张画面源于同一场景的四台正交相机。公开 PNG 只移除包含本地路径的 `File` 文本字段，原始 IDAT、尺寸、色彩配置、解码 RGB 像素完全一致。原图 SHA256、公开字节 SHA256、IDAT 与解码像素 SHA256 见 [四视图清单](views.json)。人物美术和逐像素纯背景仍未通过成品验收。

## 原始量测和过程记录

| 证据 | 所支持判断 |
|---|---|
| [MPFB 预置原始骨点](data/mpfb-preset-observations.json) · [人体、比例、相机量测](data/mpfb-direct-measurements.json) | 原始休止位和预置 T-Pose 的偏差，校准后 1.730 m、臂展 1.745 m、骨点与四相机真实尺度 |
| [首轮直接导出日志](logs/direct-export-first.log) · [最终直接导出日志](logs/direct-export.log) | 首次 mask 与 shape key 冲突，最终 GLB 导出及权重和纹理警告 |
| [回读一](data/mpfb-glb-roundtrip-first.json) · [回读二](data/mpfb-glb-roundtrip.json) · [两次回读日志一](logs/mpfb-glb-roundtrip-first.log) · [日志二](logs/mpfb-glb-roundtrip.log) | Blender 创建五个蒙皮网格和 Icosphere 显示辅助体，整场景断言两次失败并止损 |
| [GLB 结构与 PNG 独立核验](data/raw-glb-and-png-verification.json) · [Blender glTF 导入器源码](https://github.com/blender/blender/blob/02f0899d78e3/scripts/addons_core/io_scene_gltf2/blender/imp/node.py) | GLB 内五个实际网格、53 个关节、28,912 三角面，Icosphere 不在交付二进制。PNG 数值为原图量测 |
| [扩展安装](logs/mpfb-extension-install.log) · [首次注册失败](logs/mpfb-probe.log) · [正式扩展注册](logs/mpfb-probe-native.log) | 确认只在隔离配置使用正常 Blender 扩展安装入口，保留首次加载失败 |
| [输入与工具量测](data/inputs-and-tools.json) · [补充概念图指纹](data/reference-sheet-input.txt) | 原概念图的读点、三个固定 Rocketbox GLB、无可用姿态约束模型链的本机检查 |
| [成本依据](REPORT.md#单人生产成本) | 按工序拆分 24–44 人时、费率假设以及衣物不可复用时的额外预留 |

## 文件清单与校验

- [原始证据 SHA256](original-evidence-SHA256.txt) 是实验结束时记录的清单，覆盖本地原始证据。
- [公开证据 SHA256](public-SHA256.txt) 按本目录的相对路径校验。校验命令为 `shasum -a 256 -c public-SHA256.txt`。
- [原始到公开的映射](publication-mapping.json) 逐条记录原值、公开值、公开位置和字节是否一致。文本投影只涉及私人路径、宿主资产探测细节、可移植路径参数、发布导航和行尾空格。
- [本地保留清单](LOCAL-ONLY.json) 登记未公开对象、原因、SHA256 和可依赖的验证范围。受控档案还保存概念输入、实验 ZIP、三份 3D 工件、首批失败输出及上游数据子集。
- [官方扩展包校验](data/mpfb-package-verification.txt) · [MakeHuman 系统素材包](data/makehuman-system-archive-sha.txt) · [实际使用素材 SHA256](data/makehuman-used-assets-sha.txt)。公开快照附来源、许可与指纹，上游工具包、模型和贴图仍由其发行方分发。

## 隔离复现说明

以下为原流程复现入口。本次补正只做静态完整性、许可和公开可读性复核。

先在新建空目录中复制本目录 `scripts/` 下的 Python 文件到目录根。按 [扩展包校验](data/mpfb-package-verification.txt) 下载并校验 MPFB 2.0.18，同时解压该官方 zip 到本次复现目录的 `mpfb/`，供探针读取官方姿势模板。按 [系统包指纹](data/makehuman-system-archive-sha.txt) 下载 MakeHuman 系统包并严格按 [文件清单](data/makehuman-used-assets-sha.txt) 解出相关子集到 `system-subset/`。用 Blender 5.3.0 与包含 Pillow 的 Python 运行。

```sh
export TMPDIR="$PWD" BLENDER_USER_RESOURCES="$PWD/blender-user" XDG_CACHE_HOME="$PWD/cache"
B=/Applications/Blender.app/Contents/MacOS/Blender
export BLENDER_GLTF_IMPORTER_SOURCE=/Applications/Blender.app/Contents/Resources/5.3/scripts/addons_core/io_scene_gltf2/blender/imp/node.py
"$B" --background --command extension install-file -r user_default -e ./mpfb-v2.0.18.zip
"$B" --background --factory-startup -t 3 --python-exit-code 17 --python probe-native.py
"$B" --background --factory-startup mpfb-probe.blend -t 3 --python-exit-code 17 --python direct-export.py
"$B" --background --factory-startup -t 2 --python-exit-code 17 --python roundtrip.py
python3 verify-artifacts.py
```

默认回读场景断言会报告辅助体，原失败退出码为 17。保留所得日志与 JSON 后，再独立运行末行核验。外审可直接阅读本次保存的两次失败和独立核验，不必重复触发。

可选 `audit-inputs.py` 的环境变量为 `TIDEHAVEN_PRODUCTION_TREE`、`NPC_INPUTS_DIR`、`NPC_LOCAL_LORA_FILE`，以及可选的本机路径 JSON 数组 `NPC_OPTIONAL_LOCAL_PROBES_JSON`。它依赖原实验机器及受控输入，公开目录附已经清理个人路径的结果。复现时处于不同环境可能带来不同的可用性探测结果。
