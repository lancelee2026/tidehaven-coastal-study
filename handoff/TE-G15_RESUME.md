# TE-G15-REEF-LIFE · READY_FOR_QA

实际生产源码 `a22997636ae14989aa2d0aa0dd94df801fcca314`，猫携带修正 `8236904`，雨夜受控录音工具 `6a0e1d1`。开发在同一工作树 `te-g15/reef-life`，G14.1 回退 `git switch te-g14/cat-motion-audio`。继承 G14.1 本地 `ee2e80a` 及公开交接 `82b7968`。

## 启动和 QA 入口

```zsh
g15_godot=/Applications/Godot.app/Contents/MacOS/Godot
"$g15_godot" --path godot --resolution 1920x1080 -- --world town --weather day --quality medium --g12-space --upsampling fsr2-77
```

晴天，从小屋沿沙滩入水，向外游入原浅礁，Ctrl 下潜、空格上浮、E 捕捞。开发复现路线在水面约 `(36, 10.1)` 下潜，再看向 `(40, -1.6, 9)` 的鱼群。新扇贝在 `(37.60, -3.006, 9.70)`。沿原坡返岸，可到街区杂货铺，两个 1 值资源即可兑换陶杯碟。需要恢复原生内部比例时省略 `--upsampling fsr2-77` 或通过暂停菜单恢复。工程沿用本地授权猫模型和现有 Godot 导入缓存。

用隔离存档复现开发键鼠路线：

```zsh
g15_qa=$(mktemp -d /tmp/tidehaven-g15.XXXXXX)
"$g15_godot" --path godot --resolution 1920x1080 --script "$PWD/tools/godot/verify_g15_reef.gd" -- --world town --weather day --quality medium --g12-space --upsampling fsr2-77 --g13-dir "$g15_qa" --g07-evidence "$g15_qa" --g10-qa-slot "$g15_qa/slot.json"
```

猫定向工具换为 `verify_g15_cat.gd` 并启动 `--weather night`。`--g15-voice-only` 仅受控播放正式声源。QA 正式建议使用保留亮自购灯的 G14.1 隔离槽核雨夜，使用干净隔离槽做水陆交易和新进程读档。开发未运行两段 30 秒正式门禁。

## 继承及开发最小验证

- **鱼群**。核对《海下拾光》工作树 `72c124f` 与 G07 归档转换。原生态 `ecology.ts` 的海草、岩岸与历史水域保留。继承 `sea-life.ts` 的路径切线、非同步鱼尾波和浅水深度控制，复用 `audited-models.ts` / `wildlife-assets.ts` 同源的 CC0 鲱鱼。两组可组合的 morph 控制尾部与法线，保留标准材质受光。一个浅礁带 12 条，远距停止更新，靠近以较快节奏游开。60 个测点用物理地面射线检查床面及鱼群宽度，保留海面净高。首版体积求交误将旧岸坡碰撞体判为水下障碍，改为查询实际海床与礁岩表面后实机进入。鱼群不参与经济。
- **底栖与采集**。恢复 `shallow-life.ts` 和 `shore-models.ts` 的行为思路，复用 Tyler Jackson CC BY 扇贝扫描；双壳响应靠近收拢，保持沙地接触。唯一新增 ID `reef_canyon_scallop_sand_pocket_01`，沿用已存在的 `reef_scallop` 商品、1 贝壳值及 55 模拟秒和离区再生契约。五个旧 ID 原样保留。旧 `reef-discoveries.ts` 的花园鳗、`catch-log.ts` 的日志保留至后续，Web 积分没有导入。
- **原生键鼠**。M4 Metal Forward+，G12-A + FSR2 0.77，输出 1920×1080，后端 1478×831。用正常输入出门、入水、下潜、看见 12 条鱼游动，头鱼在短观察窗移动约 0.84 m，尾部 morph 非恒定。目标扇贝在进入近距后闭至约 0.018 rad。按 E 增加一只活扇贝，第二次 E 没有重复奖励。随后正常上浮游回陆地，F5 保存。合约补测以该实机档的背包为输入，补入一只普通扇贝后按公共接口兑换杯碟，精确扣 2 值，模拟发奖失败原子回滚，近身不再生，离开后可采第二代。现场杂货铺完整输入、正式跨进程复原留独立 QA。
- **猫咪 PARTIAL**。抚摸取消强制全身对准，坐着按 E 仍接收抚摸并保留朝向。行走转向沿约 0.11–0.18 m 曲率半径迈步，横移由真实物理位移驱动，阻挡时停住再重选路线。约 90° 和 180° 起始设置均跑出带平移的连续步行转向，记录中的 47 / 85 个有效旋转帧均在 walk。实际累计旋转约 106° / 194°，包含回正；家具旁失败回退、动作自然度与后腿观感待独立复核。躺卧睡眠继续 **BLOCKED**。
- **猫声**。阴雨和雨夜叫声 +3 dB，仍使用原触发概率、冷却、空间衰减和 CatVoice 总线。坐姿 E 接受一次、朝向一致、Master 有混音。首个正常接近夹具没有触发叫声，定向用同一正式声源受控录到雨夜 Master 与独立轨，独立轨约 −23.8 dBFS，Master 峰值约 −5.9 dBFS。自然触发回归和人工混音辨识 **NOT_RUN**。窗雨、海浪和呼噜沿用 G14.1。

## 待独立签收

- **NOT_RUN**。晴天带鱼浅礁 30 秒 ≥45 FPS / P95 ≤33.3 ms；雨夜亮自购灯带猫 30 秒 ≥45 FPS / P95 ≤23.012 ms。两段均用 1080p 输出，保存原始帧序列。咖啡馆与跨平台沿用历史范围。
- **PARTIAL**。动作自然度、浅礁草簇与远侧浅色薄边、晴雨能见度和更深入湾生态仍需人工检查。开发从部分角度仍见历史较突兀的宽叶轮廓和远水侧边。海域、地形及既有材质渲染未改。没有有限预算内已合法接入的蟹动作，行为使用同样具历史依据的扇贝闭壳。
- **NOT_RUN**。完整输入兑换和读档、新旧资源混合精确付款实玩、窄处猫全角度、真实天气猫声听感。系统性调整按实际缺陷另行决定。历史退出日志仍有 7 Texture RID / 11 ObjectDB 告警，保留原分类。

[原始运行数据与录音](evidence/te-g15-dev) · [四张原生 JPEG](screenshots/te-g15-dev) · [新增模型复现和署名](../godot/assets/reef/LICENSES.md)
