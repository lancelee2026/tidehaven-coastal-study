# 工具可用性及许可清单

核对日期 2026-12-13。运行、文件指纹、上游许可、平台账号权益各有独立证据。

| 工具或资源 | 可用性和本轮使用 | 许可与后续条件 |
|---|---|---|
| Blender 5.3.0（02f0899d78e3） | **PASS_SCOPED**。本机 Apple Silicon，应用内 CLI 实际启动、后台 CPU 渲染及 glTF IO 实测。有 USD cache-line 平台告警，正常运行 | Blender 应用按 GPL 分发，所制美术资产的使用权限取决于输入来源。本轮工具仅在本地运行。 [Blender 许可](https://www.blender.org/about/license/) · [glTF 导入导出手册](https://docs.blender.org/manual/en/latest/addons/import_export/scene_gltf2.html) |
| MPFB 2.0.18 | **PASS_SCOPED**。原用户 Blender 的 5.3 扩展目录为空。官方扩展包按登记 SHA256 核对后安装到本轮隔离用户资源目录，扩展注册、资产拟合和骨架实测 | 扩展代码 GPL-3.0-or-later。扩展自带 hm08 网格、targets、骨架、姿势属于上游列明的 CC0 1.0 数据。第三方或自制内容沿各自许可。 [官方扩展](https://extensions.blender.org/add-ons/mpfb/) · [固定版本许可](https://github.com/makehumancommunity/mpfb2/blob/v2.0.18/LICENSE.md) |
| MakeHuman 独立应用和系统资产 | 常规安装位置未发现独立应用。本轮通过 MPFB 验证合法人体和衣物，不依赖独立客户端。下载官方系统素材包并抽取工作背带裤、鞋、短发、皮肤和眼睛；文件名、SHA 及包哈希见证据 | 此次只用目录逐件列明 CC0 的 `male_worksuit01`、`shoes05`、`short03`、`middleage_asian_male`、`low-poly` 眼网格与 `brown` 眼材质。未认证的社区服装包按单件重新审许。 [MakeHuman 系统资产目录](https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html) |
| 本地 Rocketbox / avatar-studio | **PASS_SCOPED**。固定来源的三个居民 GLB 二进制和素材清单 SHA 核对均匹配，解析出 skin、三角面及 Idle/Walk/Talk。既有生成入口已读，未重跑历史有效证据 | Microsoft Rocketbox 与本项目引用的转换版本为 MIT。再分发时保留相应版权和许可文本。项目源素材未复制进实验包。 [Rocketbox MIT](https://github.com/microsoft/Microsoft-Rocketbox/blob/master/LICENSE.md) · [转换版本](https://github.com/memoriesrohit/avatar-studio/tree/2fd9ec82fbe1613d40ae38aadcca3f410725f740) |
| Blender 骨架与正交相机 | **PASS_SCOPED**。骨点、高度和左右相机矩阵有实测。用同一具 3D 人体作为可控姿态和深度源 | 已用模型许可见 MPFB 与系统资产项。 [Blender 相机手册](https://docs.blender.org/manual/en/latest/render/cameras.html) |
| Codex 内置 imagegen | 会话暴露调用接口。公开工具说明和当前接口支持参考图、文本、透明背景，缺少可输入已标定相机、骨架关键点或逐视角深度条件的结构化参数。没有发生成请求，故账号生成额度、延迟和效果均未测。付费生成额度无法核实 | 按账号适用 OpenAI 条款处理输入和产物权利。现行 Codex 可能涉及个人共享用量、付费 credits 或企业计费。未调用任何生成或付费 API。 [Codex 图像生成接口](https://github.com/openai/codex/blob/main/codex-rs/ext/image-generation/imagegen_description.md) · [Codex 额度说明](https://help.openai.com/en/articles/11369540-using-codex-with-your-chatgpt-plan) · [OpenAI 条款](https://openai.com/policies/terms-of-use/) |
| ComfyUI / ControlNet / OpenPose | **BLOCKED**。应用与常见配置位置未找到可用链路，8188/8000 的本机探测未连通；历史 Neko 工作流记录的临时目录已不在，其模型是历史视频用途。当前下载目录发现的 38 MiB safetensors 头部是 LoRA 权重，缺少与之匹配且查明许可的基模、姿态/深度模型和已验工作流。宿主拒绝进程列表读取，因此结论基于上述路径、权重头和端口范围 | ComfyUI GPLv3。具体 checkpoint、LoRA、ControlNet、预处理器及各自生成使用约束按固定版本逐项核查。目前没有可背书的本机组合。 [ComfyUI 许可](https://github.com/Comfy-Org/ComfyUI/blob/master/LICENSE) · [ControlNet 条件能力](https://docs.comfy.org/tutorials/controlnet/controlnet) |
| Tripo Smart Mesh P2.0 | **NOT_RUN**。官网确认多图与 Quad 能力，文档展示试用并列出 P2.0 的平台积分成本，免费导出限制另列。未验证当前账号能否导出 P2.0、免费池可用性或私有性。未上传图、未生成模型、未花积分 | 2026-11-13 正式条款及 Legal Center 说明免费生成物默认公开并允许公众广泛再用；较旧产品定价页/帮助页的归属、署名和商用表述与之不一致。以适用的正式条款和账号界面核对为准。老陈未上传。 [正式条款 §5.2](https://www.tripo3d.ai/terms) · [Legal Center](https://studio.tripo3d.ai/sitehost-legal/legal-center/) · [定价与积分](https://www.tripo3d.ai/product-doc/studio/getting-started/pricing-credits) |
| Mixamo / Auto-Rig Pro | **NOT_RUN**。预置骨架仅用于 MPFB 实验。既有 MIT 动作优先。未注册、购买、上传或下载动作 | Adobe FAQ 允许游戏等项目中免版税使用 Mixamo 角色与动画；独立源文件分发需另核。ARP 是案例工具，未购买，未依赖。 [Adobe Mixamo FAQ](https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html) · [Auto-Rig Pro 文档](https://lucky3d.fr/auto-rig-pro/doc/remap_doc.html) |

本轮新增概念附件的对外许可未审定，原图未复制进外审快照，证据包仅记录本地来源指纹和观察。
