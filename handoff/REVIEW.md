# TE03 复核（含 TE03-N01 / N02 / N03 续接检查点）

**PARTIAL，负责人待验收，正式美术继续冻结，R13 独立盲测未启动。**

- **TE03-N03 进展（端口 `4211`，分支 `te03/neon-continuation`）**：继承并公共化 A4 局部 HDR/PMREM 与 A6 盒投影/玻璃内外反射，新增 [reflections.js](../web/engine/reflections.js) 与建筑局部 5 分量线性 HDR 烘焙，彻底替代 N01 六向漫反射场镜面临时近似，明确分离漫反射/多散射与局部镜面/清漆反射，并在公共 [materials.js](../web/engine/materials.js) 实现玻璃内外双面反射（零咖啡馆/单窗特供 Shader）。实测 Cafe 雨夜北窗倒影达 Cycles `1.04–1.06×`（`L` 关灯降 `14.7×`）、晴天釉面吧台 `1.03×`；Lab 6 材质探针、门洞平滑过渡、旋转与封窗、以及 `ENG-03` 诊断解耦均通过实测；36 组标准件（`Failures: []`）、N02 11 组阴影（SHA-256 位级一致）与 `verify-te02.cjs` 零退化；局部反射净 GPU 增量仅 `+0.15–0.33 ms`、`+1.16 MiB` VRAM、`+0 calls`。
- **保留与未关闭缺口**：保留 N01（`5b18ef6`）、N02（`00ef531`）与冻结基线（`4207–4210`）；N02 外审 4 项发现已记入 [质量待办](../art/QUALITY_BACKLOG.md)（`ENG-01`–`ENG-04`）；静态探针不反射动态移动道具、生产多室探针/光场、多阴影光源调度、`GPU P99 ~15 ms` 长尾压降及 3×60 s 正式性能门禁留待 N04；A8.7.1/A8.8 保留，正式美术与 R13 继续冻结。

[N03 审计与资源预算](../docs/engine/TE03-N03-AUDIT.md) · [N03 图集](screenshots/te03-n03/INDEX.md) · [N02 审计](../docs/engine/TE03-N02-AUDIT.md) · [N01 审计](../docs/engine/TE03-NEON-AUDIT.md) · [原 TE03 审计](../docs/engine/TE03-AUDIT.md) · [接力](TE03_RESUME.md)
