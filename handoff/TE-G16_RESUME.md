# TE-G16 · READY_FOR_QA

生产源码 `3b8d4bf1555349b700c052cbd24068f374d8e49a`，构建 te-g16-coast-01，治理 041aa4b。G15 仍是最近独立 QA。当前工作树 HS09-TE-G11-B，分支 te-g16/coast-continuity。回退 git switch te-g15/reef-life（145850f），保留同一授权资产与缓存。新海域档回旧版可能安全返岸，使用独立槽。

```zsh
G=/Applications/Godot.app/Contents/MacOS/Godot
"$G" --path godot --resolution 1920x1080 -- --world town --weather day --quality medium --g12-space --upsampling fsr2-77
# 开发短路线，独立槽
D=$(mktemp -d /tmp/g16.XXXXXX)
"$G" --path godot --resolution 1920x1080 --script "$PWD/tools/godot/verify_g16_coast.gd" -- --world town --weather day --quality medium --g12-space --upsampling fsr2-77 --g13-dir "$D" --g07-evidence "$D" --g10-qa-slot "$D/slot.json"
```

## 可玩范围与继承

从浅礁面向外海右转，沿 +Z 游。入口 X35–165，新水域接到 Z126，旧界 Z33，海床接缝 Z38、70、102。原峡谷不动。四处历史礁群中心 X/Z 约 95/60、159/88、125/124、159/118，深约 20–27 m。Ctrl 潜、空格浮、E 采集。新增区域只有地貌和植物，无持久生成物。六个旧 ID、鱼群、活扇贝、再生、交易原样保留。

- 72c124f 与冻结包校验见 [G07 矩阵](../docs/engine/TE-G07-HISTORICAL-INHERITANCE.md)。T01 95d766b 的 SHALLOWS 与 G07 刚体映射一致。旧 Chrome 复玩 Q+W 到 2 m。原 OceanTiles 32 m、7×7、首批 49 后每次 2、64 m 内可见，超出三圈释放。Godot 离线复跑原 hash/bedHeight/sectorPlants/makeOasisReef，固定全局种子。为接齐 G07 的 32 列顶点，横向宽约 23.58 m，纵向 32 m。含外围保护带共 36 个可独立卸载资源、254 丛植被。有限切片，不是无限生成。
- coast_sectors 单个原生线程加载请求，主线程挂载，46 m 预载、56 m 卸载。12 m 内要求相邻块碰撞已同步且射线命中正确归属，未就绪停步。失败块本次不重试。旧 Far meadow 海下薄边下沉至新床底部。共用旧焦散、水体和植物受光，未加雾。原始法线、授权、转换入口及声音来源见 [资产记录](../godot/assets/reef/LICENSES.md)。
- 原 snorkel.capture 未见独立声音调用。水下成功反馈采用同项目历史拍照短音，660→440 Hz，岸上不变。原版捕捞声音等效 PARTIAL。猫未改，真睡 BLOCKED，奶声与近障碍漂移待后续资产和公共导航。蟹、海星、海胆、鲍鱼、花园鳗、章鱼、水母留生态，沉船、章鱼洞、水肺与渔获日志留探索，驾驶、货仓、灯塔内部留交通。

## 最小验证与下一步

[运行记录](evidence/te-g16/development.json) · [旧 Web、修前、修后、扩展区](screenshots/te-g16)

M4 Metal Forward+。受控浅礁水面起步，注入 Godot 键鼠，Ctrl、E 两次仅一只冠螺，选中水下声源。持续潜游跨两道边界至 Z96 返回 Z18.7，背包仍一只。累计挂载 18，释放 11，末端 7，测点均命中地面，无加载失败。浅礁相同视角右方薄边消失。动作、音色、所有边缘和礁体接触未签收。退出 7 Texture RID、12 ObjectDB（旧 11），原因未知，不据此推断运行期增长。

Sol 独立 QA 尚未执行。正常出屋入水、跨区返岸，验证卸载重入、存档原水柱恢复及代次。重点检查 X35 西缘坡面、远处接缝、岩体碰撞、快速转身、首次加载与新档恢复。3–5 分钟至少三次卸载重载，记录块/节点/资源/内存首尾峰值。菜单关闭，晴天跨界 30 秒 ≥45 FPS、P95 ≤33.3 ms，保留最大帧。旧地形导入精度和常驻材质有变，建议追加亮灯带猫雨夜 30 秒 P95 ≤23.012 ms。原生、Windows、性能、人工音画 NOT_RUN。原生咖啡馆历史 FAIL。未启动 G17。

[治理及逐项恢复索引](HISTORY.md)。G15 全保留。公开快照 .snapshot 元数据冻结于 G15，G16 以本接力与 Git diff 为准。

公开树估算 1,672,424,171 字节。handoff 删除 73,651,559 字节，新增及正文净增 1,249,835，现 12,594,882。新增媒体 web、before、shallow、crossing.jpg。发布前本地公开仓库 pack 2.18 GiB。
