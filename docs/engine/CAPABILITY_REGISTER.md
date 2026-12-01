# Tidehaven 公共技术能力台账

历史入口是证据，不代表负责人已验收。状态用于当前公共运行时。VERIFIED 为已实测，PARTIAL 为部分验证，REGRESSED 为新版丢失，DEFERRED 为有明确归属，BLOCKED 为有当前阻碍。

| 能力 | 历史源码、数据与提交 | TE01 | TE02 处理 | 验证与状态 |
|---|---|---|---|---|
| 六方向漫反射 | A4 `8891da0`，`bake_a4.py:65–150` 白 Lambert 六面，`lighting-a4.js:138–186,239–252` 采样并送入 BRDF，`lighting-a4/daylight.rgba16f` 26 KiB | REGRESSED，六方向取均值 | 恢复线性白 Lambert 六向取样与法线权重 | L01/L08，VERIFIED，Chrome 对向法线及移动实例 |
| 三维局部光场 | A4.1 `ccaa48f`，`bake_a41.py:104–191` 跳过固体并写有效位，`lighting-house.js:32–139` 主屋/卧室连续网格，两个半浮点体积各 179 KiB | PARTIAL，单房间八点，无有效位 | 可配置网格、合法探针及内墙局部遮挡 | L02/L06/L07，PARTIAL，跨建筑和开口已验证，跨房间可见性待实现 |
| 天空与太阳反弹 | A4 `bake_a4.py:190–207` 两次取样分离直射太阳；A4.1 `bake_a41.py:240–250` 延续该方式 | REGRESSED，天空有取样，太阳反弹缺失 | 天空含透过开口的天光与反弹，另烘仅间接的太阳分量 | L02/L04/L06，VERIFIED，晴天门洞与独立旋转重烘 |
| 夜间固定灯反弹 | A5 `4c61acd`，`bake_a5.py:69–86`，A8.5 `0b2763f` 的 `stage_a85.py:152–227`，`details-a85/night.rgba16f` 和 `calibration.json`。旧日夜天空系数含经验补偿 | REGRESSED，实时 SpotLight 无固定灯反弹 | 继承分烘，统一灯位、方向、能量以及运行时组开关 | L03/L05，PARTIAL，开关同步已验证，咖啡馆个别位置能量有残差 |
| 室内外及门洞 | A4.1 `lighting-house.js:42–77,115–139` 和实际门洞、两组室内点阵 | PARTIAL，单房间门洞近似 | 保留连续过渡；把门洞及遮挡定义写为建筑局部数据 | L02/L07，PARTIAL，单开间门洞通过，外部碎石偏亮 |
| 接触阴影与 AO | A4 `lighting-a4.js:73–136,188–205` 从地底采动态家具投影，`floor-ao.png` 为静态层；A8/A8.7 `groundlight_a8.py`、`ground-material.js:50`、`vegetation-a87/ground-light.png` 为室外遮蔽 | PARTIAL，标准实时投影和 glTF AO，动态间接接触层未接入 | 恢复通用地板深度采集，仅衰减探针漫反射。glTF AO 接收面跳过此层 | L08/L09，PARTIAL，移动足迹读回已验证，室外历史地面 AO 尚未迁移 |
| 局部反射与玻璃 | A4 `lighting-a4.js:53–63` PMREM；A6 `318e18e`，`stage_a6.py` 及 `windows-a6.js:119–207,261–309` 房间全景与近场灯；A8.5 有实际雨夜反射数据 | PARTIAL，标准玻璃与天空镜面 IBL，无局部反射 | 核查烘焙玻璃与窗口透光；反射采样路径单独迁移 | L09，当前薄玻璃透光已检查，局部反射 DEFERRED 到 TE03，待负责人验收；A8.7 入口照常对照 |
| 海水、雨、植被 | A7 `9fb68fc` `coast-weather-a7.js`、`water-a7.js`；A6 `rain-a6.js`；A8/A8.7 `21607ec/f18b9cc` 的 `botany.js`、`outdoors-a8.js`、`vegetation-a87.js` 与对应 GLB/遮罩 | PARTIAL，天气状态和 PBR 植物保留，水、雨、LOD 使用公共简化；旧专用效果在独立入口 | 保持标准植被夜间零自发光、遮挡、LOD 与暂停；海水/雨窗继承安排在 TE04 | L09/L10，PARTIAL，标准植被零发光及 LOD 往返已验证；专用效果 DEFERRED 到 TE04，老缺陷由质量待办追踪 |

冻结运行参照为 A8.7 本地 `a68f754` / 公开 `a450565` 和 TE01 本地 `69074b3` / 公开 `a7da07e`。旧场景的材质名修正、固定坐标补光和经验系数只视为历史对照。TE02 冻结两套建筑资产，保留 A8.7.1 与 A8.8 的开放项。

本轮逐项实机、Cycles 和数值见 [TE02 审计](TE02-AUDIT.md)。负责人验收仍待确认。

## TE03 扩展

| 能力 | 沿用来源 | TE03 状态与证据 |
|---|---|---|
| 线性 HDR、输入量纲及共同显示 | TE02 的线性白 Lambert、标定与独立显示 | VERIFIED（标准件），R01/R02，float WebGL、EXR、IEC sRGB 与独立解析量。绝对自然光量纲待实测 |
| 统一天空及太阳能量 | A7 天候分类、TE02 天空与太阳分烘 | PARTIAL（N01 进阶），R03/R10，无太阳盘线性 HDR 天空与独立线性太阳已统一进入标准件和生产 Lab/Cafe，移除 `HemisphereLight` 双重叠加并补齐 `occluder/canopy` 解析天空可见度；绝对 lux 标定待实测 |
| 固定灯配光与烘焙组 | A8.5 立体灯照、TE02 固定灯组 | PARTIAL，R02/R04，标准灯轴和锥肩、Cornell 色反弹、双室开封门与生产 5 分量场已测。实际生产范围与有限体积光未校准 |
| 局部镜面环境 | A4 的 `bake_a4.py:bake_reflections`、A4 `lighting-a4.js` 的 PMREM，A6 `windows-a6.js` 的室内视差与天空混合 | PARTIAL（N03 推进），R05/R06/R07/R11。已移除 N01 六向场镜面临时近似，新增 `web/engine/reflections.js` 实现建筑局部 5 分量线性 HDR 烘焙、天气/灯组 `L` 实时线性合成 + `PMREMGenerator` CubeUV、盒投影与坡屋顶视差修正，以及 `materials.js` 公共漫/镜分离与玻璃内外双面反射。已实测金属/陶瓷/漆木/玻璃、移动穿门洞、旋转与封窗，Cafe 雨夜窗反与 Cycles 达 `1.04–1.06×`；局限：静态探针不含动态道具、多室生产探针待 N04、待负责人验收 |
| 相邻房间可见性 | A4.1 单屋体门户、TE02 单开间连续区域 | PARTIAL，R09，双区独立烘焙、位置寻址、指定门户插值与关灯回归；生产 GLB 多室待接 |
| 有限光源半影 | TE02 PCF、接触遮蔽、材质 AO | PARTIAL（N02 保持），R08。`web/engine/shadows.js` 公共 WebGL2 PCSS（Directional/Spot/Point，默认 `medium`），11 组阴影回归在 N03 下 SHA-256 位级一致；不支持 `RectAreaLight` 阴影，4 槽上限与时间稳定性已记入 `ENG-01`/`ENG-02`，待负责人验收 |
| 生产预检和失效 | TE01 资产 ID 与再现源，TE02 布局和 SHA | PARTIAL（N03 扩展），R12，4 套布局同时校验漫反射场与局部反射包 SHA-256；批量独立建筑与多探针调度待 N04 |
| 质量等级与性能 | TE02 Chrome 测量 | PARTIAL（N03 复测），R14。单进程隔离复测显示局部反射净 GPU 增量仅 `+0.15–0.33 ms`、`+1.16 MiB` VRAM、切换 `0.4–2.1 ms`，并已解耦 `no-probe`/`no-sky-occ`/`no-local-refl`（`ENG-03`）；但 `cafe` 偶发 `GPU P99 ~15 ms` 仍触发 Metal `submit P99` 尖刺，3×60 s 正式三轮长测与多建筑调度待 N04 |
