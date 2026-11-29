# 恢复独立海岸切片

在私有仓库克隆目录中运行 `python3 tools/checkpoint.py restore`。脚本按顺序拼接 `.snapshot/parts/` 的大文件分卷，验证所有文件的长度及 SHA-256。之后运行 `node tools/serve.mjs`，打开 <http://127.0.0.1:4196/>。Blender 源文件为 `art/Tidehaven Cove.blend`。

重建需要 Blender 5.3、Python 3、NumPy、Pillow 和仓库附带的 `art/inputs`、`art/source`。用 `python3 -m pip install -r requirements.txt` 安装 Python 依赖，然后运行 `tools/rebuild.sh`。可选的原始压缩道具解码和 Playwright 检查使用 `npm ci` 安装锁定版本的工具。运行时 Three.js 已随项目保存。

本仓库使用新快照提交和普通 Git 分卷。原独立工程历史留在原目录。原始基线及每次镜像的本地提交见 `.snapshot/files.json`。本地参考图与验收截图留在原工作区。参考图只用于离线评审，与启动和重建无关。

试点分支以 `art/asset-selection.json` 引用候选资产。三项可分别改回 `legacy-spindlebacks`、`legacy-porch-pull`、`legacy-shore-rocks` 后重新构建，或者检出检查点。当前选择、历史款、许可及独立 Blender/GLB 文件路径见 `art/asset-manifest.json`。保持原始下载件、编辑资产和场景引用各自独立。现有编辑资产直接用于日常重建，`tools/blender/prepare_pilots.py` 可从原始下载件首次生成独立资产。

T01.6.4-A 的客厅与餐厨引用位于同一选择文件。茶几、书架、餐桌、海侧窗帘和地毯可在清单中选择历史款并重建。候选包的原始下载件位于 `art/library/sources/`，可编辑的材质、变体和模型位于各自的 `v1` 集合。日常重建直接使用这些集合。初次加工使用 `tools/blender/fetch_interior_assets.py`、`tools/decode-interiors.sh` 和 `tools/blender/prepare_interiors.py`。
