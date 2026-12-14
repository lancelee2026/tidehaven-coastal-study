# TE-G34C · 实体潜水装备与渔获手记

## 负责人最终批准 · 技术 APPROVED_PARTIAL

2026-12-15。Lance 批准收口，G34C-SAVE-ROLLBACK-01 当前 P1 解除，CLOSED / VERIFIED_SCOPED。原 G34-C 独立 L3 FAIL/PARTIAL 及原始失败保留。R01 独立 L3 QA_STATUS=PASS_SCOPED。生产 `4bb8b58264cc9100f7009f48ba095d116e8b3198`，本地 QA `1ffa89f6545187374fabf25cde210c5bc1b8ce75`，独立公开 `7c3f9df360c0a82abd014e237b1d236b60f519f9`。J 定向通过。原生生活链继承开发四段因果链及独立陆路和字段复测，原门前超距离案例保留，按正常距离落座起身已由独立 QA 验证。工程 READY_TO_ADVANCE，产品和生产 HOLD。已批准转入 ENV-ART-00 规划审计。 [当前接力](TE-ENV-ART-00_RESUME.md) · [独立原裁决](evidence/g34c/r01/independent/REVIEW.md)

---

## R01 第二次许可过滤交接 · 独立 L3 QA

2026-12-15。唯一生产树 `HS09-TE-G20`，分支 `te-g31/home-life`，共享 `HS09-T01.6/.git`。最终受测源码 `4bb8b58264cc9100f7009f48ba095d116e8b3198`，接手开发 HEAD `68ce408f6f5e8189c0282b93fc4b328a8a9a0d00`，公开父提交 `c112fadd124feefc71d17e0238bb3f97df9487d4`。QA 本地 HEAD 见第二次公开快照提交说明。原 G34-C 的独立 FAIL 保留。

R01 存档核心安全矩阵和模态焦点通过，生活链通过独立陆路与接力抽查并继承已核验四段。原正式性能窗沿用。已完成事务的目录残留、首存异常和未知恢复版本仍须维护人员归档处理。建议技术 APPROVED_PARTIAL，工程 READY_TO_ADVANCE 仅为 QA 建议，产品和生产保持 HOLD，等待总控外审与 Lance 批准。 [独立报告](evidence/g34c/r01/independent/REVIEW.md) · [全部门禁](evidence/g34c/r01/independent/gates.json) · [原始证据索引](evidence/g34c/r01/independent/index.json)

### 独立入口

在正式树，经允许使用真实宿主热监督。每次独立分配目录。中断重启、人工恢复及回归仅允许使用隔离样本。

```sh
D="$(mktemp -d /tmp/te-g34c-iqa-r01.XXXXXXXX)"
bash tools/godot/g34c/run_r01_independent.sh "$D" preflight
```

- `matrix --r01-b-source <隔离 B 富档>` 以正常输入生成隔离的 `versions`，供 `interrupt-primary`、`interrupt-rotation` 及 `cleanup-obstruction --iqa-versions <矩阵 versions 目录>` 使用。意图注入与退出码见独立索引。
- `restart` 只允许预置来源的 `slot.json`，随后通过 `--r01-source-slot <同一中断的隔离 slot.json> --r01-b-source <隔离 B 富档>` 带入工件。清理残留预期阻断可加 `--iqa-blocked yes`。同一前置也可供 `variants` 和 `off`。仅孤立工件用 `pending-only` 且起始目录空。`operator` 仅用于关闭进程并归档后人工选择的隔离副本。售罄用独立预置档运行 `sold`，备份恢复另加 `--r01-sold-backup yes`。
- `gear` 和 `gear720` 运行两种分辨率。陆路用 `home`、`town`、`rest`。`town` 或 `rest` 在只有原字节 `slot.json` 的新目录运行，并用 `--iqa-expected <上一段 F5 SHA-256>` 校验。原生产 SHA 不切换。源码和冻结剧本零差异，真实档仅取 19 路径指纹。

---

## R01 第一次许可过滤开发交接

2026-12-15 · 研发总控授权定向补正。新生产源码 `4bb8b58264cc9100f7009f48ba095d116e8b3198`，原源码 `1e0019e7683d526d362ba7b2369095e458efe9b1`，原独立 QA HEAD `eb44decce6a48335dd38bb6b634ad1131ab110b6`。公开树沿 `35e3ac70246c844b8f85d9c7a98fc7dec2973c43` 快进。正式树 `HS09-TE-G20`，分支 `te-g31/home-life`，共享 `HS09-T01.6/.git`。原独立 SAVE_GATE=FAIL、QA_STATUS=PARTIAL 为历史裁决。 [R01 门禁](evidence/g34c/r01/gates.json) · [原始运行](evidence/g34c/r01/index.json) · [真实路径及辅助工件](evidence/g34c/r01/real-save-fingerprints.json) · [工作区](evidence/g34c/r01/workspace.json)

**DEV_GATE=READY_FOR_REVIEW · QA_LEVEL=L3 · QA_STATUS=NOT_RUN · ENGINEERING_GATE=READY_FOR_REVIEW · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD**

小屋至原泊位通过。出海、潜捕、货仓和原泊位上岸通过。港至杂货铺通过。实兑并生成回家接力档通过。成交后回家通过。同一因果链通过。 [R01 开发判定](evidence/g34c/r01/REVIEW.md)

### 存档重验与只读恢复

- C 主备继续沿用既有校验与原子写入。保存先保留上一份主档及已有备份，在 `.g34c-transaction/intent` 记录本次事务的三个摘要，`backup` 保有本次可能轮转的原备份。主档提交与备份轮转各自验证 SHA-256。双故障保留 `.g34c-previous`。仅在主备达到已核验的成功状态或原样回滚后清理已知工件。
- F9 在候选 C 打开时，按意图摘要、C 校验、主备关系核对恢复副本。能唯一确认时只读载入上一份主档。主备与事务工件有冲突、旧版遗留没有意图摘要或校验失败时阻断。存在遗留物时禁止 F5、禁止 B 回灌。C-off 继续走 B 自己的槽，拒绝读写 C 名称、C 内容和 C 恢复工件。
- 人工处理需先关闭所有游戏进程。归档整个槽和关联工件后，校验 `intent.previous` 与 `.g34c-previous`，校验 `intent.backup` 与历史备份及事务归档，对照受支持的 C 版本。在隔离副本确认后才回置成 C 主备，保留原始档案并移出已解决的事务工件，重启按 F9 后再 F5。来源、角色或摘要无法确认时维持阻断。旧冻结版本只走旧槽。
- 测试为开发自测。隔离子进程的明确提交边界中断模拟未覆盖断电、坏盘或 Windows。人工实鼠、人工音画、长期热态未验。外海及近礁正式 30 秒使用原独立证据，本次生产差异限保存和手记输入事件。

### 复演入口

每次使用现有严格热监督和全新的 `/tmp` 槽。先以 `preflight` 做解析、继承签名与生效栈核对，再运行 `home`。后续 `sea`、`town`、`return` 必须由上一段原生 F5 的原字节接力。两种分辨率用 `gear` 和 `gear720`。保存矩阵用 `faults --r01-b-source <隔离 B 富档>`，之后用 `interruption --r01-source-slot <矩阵隔离主档>`。`recovery` 只接收同一次实际中断的主档及隔离工件，变体和 PID、退出码见索引。售罄验证用 `sold` 与 `sold --r01-sold-backup yes`。真实档只取指纹。

```sh
D="$(mktemp -d /tmp/te-g34c-r01.XXXXXXXX)"
bash tools/godot/g34c/run_r01.sh "$D" preflight 4bb8b58264cc9100f7009f48ba095d116e8b3198
```

发布后等待研发总控外审。独立 L3 QA 尚未启动。

---

## 第二次许可过滤交接 · 独立 L3 QA

2026-12-15。唯一生产树 `HS09-TE-G20`，共享对象库 `HS09-T01.6/.git`，分支 `te-g31/home-life`。受测源码 `1e0019e7683d526d362ba7b2369095e458efe9b1`，接手开发 HEAD `441961d1e55ec01fd01bbb2c2087d071c012f971`。本轮独立本地 QA HEAD 记录在第二次许可过滤公开快照的提交说明。公开树沿 `ea18fedfc07a5bb798c0db5db4c99619acc71bb6` 快进。 [独立门禁](evidence/g34c/independent/REVIEW.md) · [原始证据](evidence/g34c/independent/index.json) · [工作区与生产证明](evidence/g34c/independent/production-proof.json)

C 主备双故障可导致上一已验证的唯一版本丢失，`G34C-SAVE-ROLLBACK-01` P1 当前阻断，工程 `BLOCKED`。外海、近礁两段正式 30 秒原画质门槛通过，长期 OP-25 与原开发失败继续待对照。人工签收和 Windows 未执行。保留产品、生产 `HOLD`，待研发总控最终外审。

### 复演命令

在唯一生产树运行。每次独立分配新目录，复用真实热状态 helper 和宿主监督。未经授权的私人或正式玩家档不得作为夹具。启动失败保留输出。

```sh
D="$(mktemp -d /tmp/te-g34c-iqa.XXXXXXXX)"
bash tools/godot/g34c/run_independent.sh "$D" outer
```

按病例分别替换为 `reef`、`home`、`berth`、`gear`、`gear720`、`shellview`、`crab`、`observe` 或 `wreck`。原生生活链使用每段 F5 的原始字节作为下一新目录中唯一的预置 `slot.json`，再用 `sea`、`town`。定向 C 合同用 `save --g34c-seed <合法隔离 B 富档>`，售罄主档用预置测试 `slot.json` 后运行 `replay`，备档另加 `--qa-sold-backup yes`。C-off 用 `off --g34c-backup-fixture <隔离 C 售罄测试档>`。脚本、按例实证和夹具边界见索引。

---

## 第一次许可过滤开发交接

2026-12-14 · `C0_APPROVAL=APPROVED_WITH_CONSTRAINTS` · `QA_LEVEL=L3`。L3 适用于盘鲍公共经济和 C 候选存档契约。审批范围、受测源码、开发裁决和逐次原始证据如下。 [C0 正式批准](evidence/g34c/C0-APPROVAL.md) · [开发裁决与玩法覆盖](evidence/g34c/development/REVIEW.md) · [原始证据索引](evidence/g34c/development/index.json)

- 正式生产分支 `te-g31/home-life`，受测源码 `1e0019e7683d526d362ba7b2369095e458efe9b1`。开工生产源码 `934658a7b88eef051c148b4bb955d505d69dc79f`。公开第一阶段接续 `03f52ab7a2ce908d58d948633367652f310de04c`。生产代码增量、审批、交接与过滤后的证据随同一个公开提交，固定 SHA 由公开提交本身确定。 [生产差异证明](evidence/g34c/development/production-proof.json)
- `N` 水肺、`Y` 面镜沿用现役 G27/A03。门廊套件 E 装卸反映同一水肺状态。J 使用既有容器和焦点规则，包含渔获记录、海洋图鉴、探索足迹。渔获累计读取成功采集代数，货仓和背包展示当前持有，图鉴仅写入真实镜头持续观察满足距离、居中和遮挡条件的获批 ID。 [实体装备许可与转换](../godot/assets/reef/g34c/LICENSES.md)
- 盘鲍三处既有实岩锚点与模型原样用于正常 E 采集。背包单类 99，货仓总计 32，兑换值 2。采后 90 模拟秒、已返陆且离实际锚点 >22 m 才重新可用。远陆冷读档沿用三处测定坐标，首次实挂载仍重新做岩面射线校验。泥蟹仍按 55 秒及 >22 m 实施。
- `diveJournal:g34c` 拥有新主备槽，延用顶层 `2.1.0`、`townStory:g33b` 和 `residentLife v3`。候选开启等 C 槽尚未建立时读取合法 B 档，之后仅从 C 主备恢复。关闭 C 使用原 B 槽并保护 C 主备。原冻结程序走其原有槽。十二个真实路径仅做前后指纹读取。 [真实档摘要](evidence/g34c/development/real-save-fingerprints.json)

### 实际试玩与回退

在唯一生产树中执行。启动时保留 Monitor 的实际热监督，每次生成新的隔离目录。游戏中用 E、N、Y、J、I、F5、F9。F10 正常结束本次手动运行，监督窗口约 175 秒。回退重新执行整段命令并置 `G34C_SWITCH=--no-g34c-dive-journal`，仍分配全新槽。该演练使用隔离槽，正式正常玩家入口由候选开关选择 B 或 C 槽。

```sh
D="$(mktemp -d /tmp/te-g34c-playtest.XXXXXXXX)"
G34C_SWITCH=--g34c-dive-journal
TIDEHAVEN_THERM_HELPER=/tmp/tidehaven-thermal-01/check_thermal \
bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$D" \
  --runner "$PWD/tools/godot/g33/story_b_playtest.gd" -- \
  --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
  --g34a-wreck-exploration --g34b-marine-ecology "$G34C_SWITCH" \
  --g32-check g34c_playtest --g32-source 1e0019e7683d526d362ba7b2369095e458efe9b1
```

开发自测用 `tools/godot/g34c/run_development.sh NEW_ISOLATED_DIR CASE SOURCE_SHA`。读入 B 的 `save` 病例另需经授权的合法隔离 B 样本参数。个别观察、冷读档、边界、写失败、跨块和交易夹具的范围见证据索引。开发短窗、人工验收和独立 L3 分别裁决。请研发总控外审本次首份快照。

## Gate C0 原审材料

以下保留送审当时的状态、最小方案及历史映射。Lance 已批准 G34-B 技术 APPROVED_PARTIAL 收口，工程 READY_TO_ADVANCE。G34-B 独立 QA、栖息地与生态均为 PARTIAL，两段正式水下性能为 PASS_SCOPED，产品与生产 HOLD。旧失败保留。G34-C 服务「小屋准备→出海→潜捕与观察→记手记→返港兑换→回家」的自愿生活循环。 [固定 G34-B 独立记录](https://github.com/lancelee2026/tidehaven-coastal-study/tree/03f52ab7a2ce908d58d948633367652f310de04c/handoff/evidence/g34b/independent)

- 唯一正式工作树 `HS09-TE-G20`，分支 `te-g31/home-life`，共享对象库 `HS09-T01.6/.git`。开工源码 `934658a7b88eef051c148b4bb955d505d69dc79f`，本地独立 QA HEAD `5c56f95f0b1b2fe6cc435da8f33c7f94c084f370`，既有公开树与远端均为 `03f52ab7a2ce908d58d948633367652f310de04c`。两树开工干净，生产源码、资产及冻结剧本零差异。开工根目录 14,324,028 KiB，卷可用 47,600,000 KiB，新增完整工作树 0。
- 历史海洋事实源 `bluetime@72c124f6d396ff4caee53944c37db42bcc63d807`。当前与历史逐文件 Git blob、SHA-256、原始字节数和授权见索引。两次 C0 Godot 启动使用同一套真实严格监督，PID、出生记录、日志及退出码齐全，名义全栈、AC_FULL、nominal，分别使用新的独立临时槽。十个真实存档主备指纹一致。 [C0 原始证据索引](evidence/g34c/index.json) · [真实档指纹](evidence/g34c/c0-real-save-fingerprints.json)

## 审批单

| 需批事项 | 建议采用的最小范围 |
|---|---|
| 装备和位置 | 从 Grab3D 原件提取一套单瓶、调节器和软管，配 3D Assets 分离镜片的面镜。放在小屋门廊 W(−4.44, 2.68, 2.25)。单次有界裁取、调色和无品牌导出，运行组合预算约 5,000 三角面以内。 |
| 盘鲍与经济 | `reef_abalone`，单只 2 贝壳值，单类叠加 99，原 32 件货仓。三枚固定资源复用 `abalone_01..03`；采后 **90 模拟秒且在陆地距该锚点 >22 m** 才恢复可用。交易沿旧杂货铺报价、精确支付与失败回滚。泥蟹仍为 55 秒、LAND 且 >22 m。 |
| 持久与隔离 | **请求 L3 立项**。新增专用 C 主备槽及 C 标记，继续使用既有 `2.1.0 / townStory:g33b / residentLife v3`。图鉴建议仅保存经真实观察的白名单物种 ID，不存虚构首次时间、坐标或奖励。若本轮选择图鉴仅会话记忆，则不新增观察字段，经济与 C 槽仍需批、仍按 L3。 |

以上为请求批准的值。开发快照在完成获批开发、自测及本地增量后，经现有公开树发布一次。当前是 C0 审批交接。

## 1. 装备和 N/Y 继承

正式树、已登记的本地原资／归档、G27 及固定 BlueTime 的定向查询均未找到四件齐备的现役 3D 装备。BlueTime 的 `dive-controls.ts`、`snorkel.ts` 和 `dive-entry.ts` 是移动、捕捞及入水交互。现役的 `audio_environment.gd` 原样使用 timsc 四段真实调节器呼吸录音，CC0；`scuba_breath_started` 触发 `dive_experience_g27.gd` 固定 420 实例池，A03 已给面镜边和气泡共享润色。N 的真值是 `audio.scubaGearMode`，随原 audio 状态存取；Y 使用原 `mask_rim_enabled` 会话偏好，低遮挡面镜边在合适水下状态可见。原生开发证据记录两轮同步脉冲 152→0→137、暂停与上浮清理；当前 C0 完整栈实读在陆地为 420 容量、0 活跃，历来人工听感保持未签。 [G27 原始开发证据](evidence/te-g27/dev-verify-summary.json) · [录音许可](../godot/assets/reef/LICENSES.md)

| 资产候选 | 实际字节核查与处理提案 |
|---|---|
| Grab3D Scuba Tank Rack | CC0，1,131,768 B，12,976 三角面，1 个网格节点、1 个 PBR 材质、3 张嵌入纹理。以位置焊接后有 78 个分离几何组，可在既有 Blender 做一次有界裁取。选绿色单瓶、瓶阀、一级和二级调节器及软管，弃掉展架其余三瓶和海草／珊瑚装饰；保留源 UV，哑光材质按现场复查。厂商声明 Blender 程序化制作、AI 辅助脚本，未用生成式 AI 直接生成几何／贴图。若无法干净取出软管或咬嘴，退回一处有界局部原创补件评审。 [厂商模型](https://grab3d.com/models/props/scuba-tank-rack/) · [许可与来源](https://grab3d.com/dl/scuba-tank-rack/LICENSE.txt) |
| 3D Assets Dive Mask | CC0，17,276 B，584 三角面。两独立网格 `dive-mask-dark`、`dive-mask-glass`；供应商说明为 AI-assisted。原镜片不透明，实体展示方案只调整独立镜片与边框的适配，运行玩家视野继续采用 G27/A03 面镜边。道具尺寸归一目标约 0.20–0.23 m 宽，挂在同一装备位。 [厂商模型、许可与 AI 披露](https://3dassets.dev/assets/diving-and-underwater-salvage-dive-mask-ef65b794) |

筛掉下载许可限制裸模型再分发的 1DesignTool 套件；Mint 的面镜含一体浮潜管，作者标明 19,624 三角面，优先级低于可分镜片的轻量候选。Blender 离线预览展示两份上游原件，装备就位和玩家相机预览留 C01。 [源资产离线预览](evidence/g34c/c0-gear-source-preview.jpg) · [1DesignTool 许可](https://1designtool.com/3d/license) · [Mint 面镜规格](https://mint.gg/free-3d-models/snorkel-mask)

锁定游戏的实际支撑和形状查询对门廊三个位置试探。W(−4.52, 2.68, 0.60) 和 W(−7.60, 2.68, 1.37) 与墙体相交。推荐 W(−4.44, 2.68, 2.25)，9/9 垂直射线命中 `CottagePorchDeck`，支撑高程 2.680 m，测试体积 0.56 m 宽 × 0.81 m 高 × 0.42 m 深无重叠。首批实体限于此包络，后续用实际模型核查门、椅、上下台阶及猫动线，入口、瞭望与原泊位不挪动。 [门廊与旧手记原始探针](evidence/g34c/c0-porch-and-j.json.gz)

```mermaid
stateDiagram-v2
    state 既有状态 <<choice>>
    [*] --> 既有状态
    既有状态 --> 自由潜: 初始默认或档案关闭
    既有状态 --> 水肺: 档案已开启
    自由潜 --> 水肺: N 或门廊对准装备按 E
    水肺 --> 自由潜: N 或回到门廊对准装备按 E
    state 水肺 {
        [*] --> 待入水
        待入水 --> 水下呼吸: 入水后满足原 G27 条件
        水下呼吸 --> 待入水: 出水，清理现有气泡
    }
```

同一交互转发现有切换入口，实体存放位与所选模式共用已有 scuba 状态。水肺选中时装备位保留可见的小支撑及近距放回反馈，自由潜时展示整套。水下只显示适量外周设备视觉，气瓶不进入玩家正前视野。Y 始终独立控制现有边框偏好。暂停冻结既有时序，切自由潜停止新气泡，出水清除，关闭 C 仅隐藏新增装备及交互。不引入第二份潜水状态、强制购买、氧气计时、缓解／惩罚、玩家人体或穿戴动画。

## 2. J 键三页字段和观察

现有 `main.gd::dive_journal()` 从 reef survey 与取物单元完整枚举，不依赖分块挂载。已有 `collected_forage` 给出至少一代，`renewable.generation` 给出实际代数，G21 泥蟹用 `g21_crab:<tx>:<tz>:<slot>`。正式 C0 的原生 J 打开且存在 ScrollContainer，Esc 后鼠标仍可见，原自动回视角断言 false、退出 1 保留；源码的窗体信号仅在窗口打开时释放鼠标，关闭不主动恢复。收口要求在三页手记自己的正常关闭路径恢复进入前视角状态，并验证不抢其他模态窗口。 [现役探针](evidence/g34c/c0-porch-and-j.json.gz)

| 现有 J 内页 | 展示字段与唯一来源 |
|---|---|
| 渔获记录 | 物品稳定 ID、目录名、累计件数、可选展示「背包」「货仓」两列作为当前信息。历史累计用正式资源 ID 的采集代数；旧记录只证明一次才计 1，缺证据的旧获不从库存反推。全局按节点去重，保持旧地点与名称。失败采集、交易及货仓转移不改累计。 |
| 海洋图鉴 | 物种稳定 ID、中性现有名、已观察／未观察、可采集／纯观察，筛选可键鼠操作。白名单只取正式挂载物种，底层使用模型／现有生态分组提供的只读标识。观察使用实际 `player.camera`、水下、实际挂载且可见、物种范围、画面中心 60% 及无遮挡射线；建议鲸 25 m、豚 16 m、礁鱼 6 m、附着生物 2.6 m，5 Hz 且连续 1.0 秒同一对象，隐藏、被礁遮挡、开面板或对象卸载立即清除候选。纯观察种无交互扣取、奖励或强制任务。 |
| 探索足迹 | 既有地点 `arrive:<稳定 ID>` 与旧标题，已有持久的记录原样读取。G28 `clue_observed` 属本次挂载／会话状态，继续显示旧线索原文并标明其范围。只显示有证据的数据；不补造旧观察日期或新叙事。 |

复用 `life_loop_ui.gd` 同一个面板、样式、ScrollContainer 与焦点体系。J 切换，Esc 和关闭按钮恢复原进入视角；页签可点击、方向键／键盘焦点可切换，720p／1080p 均验证短条目与末端条目。若持久观察获批，拟写 `diveObservationsV1` 为排序去重的稳定 ID 列表，最多 32 个且仅允许已声明物种（首批白名单随登记审查），在 C F5 中与原状态原子存写。缺字段只在合法 B 导入时初始化为空，C 标记下存在错误类型、重复、超限或未知 ID 则拒绝并保全，不写时间、坐标或奖励。若选择仅会话记忆，状态明确标注「本次游玩」，重启清除，可静态查资料，持久发现为延期范围。

## 3. 盘鲍、泥蟹及交易

G34-B 原始证据证明三只盘鲍固定 ID、承载岩体、射线命中与法向：`abalone_01` W(49, −2.445, 10)，`abalone_02` W(50, −1.814, 12)，`abalone_03` W(51, −1.824, 11)。当前 `_anchor_shells()` 仅在 shells 为空时求解，若首轮部分成功会留下非空缓存；两次实测均齐全，部分缺失属于静态风险。定向扫描正式数据和分组代码，三个展开 ID 只属于这组盘鲍，现无采集注册、无 `reef_abalone` 物品。 [附岩原始证据](evidence/g34b/independent/habitat-attempt2-run.json.gz)

获批后通过现有 `ShoreForaging` 的已注册稳定 ID、距离／面向／遮挡路径交接可采集目标，复用三组现有模型、底色、锚点和正常水下 E。每个锚点按其 ID 单独记录命中，分块未就绪时有界补测缺失锚点，已经命中的位置与正常再挂载稳定；无法命中不生成替代物。仅在真实摆位可见且离水有效距离内允许采集。成功交易式更新沿原 `InventorySystem.collect_renewable()`，可用性与模型、拾取目标同状态。背包满叠、遮挡、距离过远、隐藏、不可用及重复 E 时保留库存、状态、generation 和累计。新增 renewable 项预检旧 256 上限并拒绝超限，保留旧历史，不裁剪；重复采集用原有代数而不新增同 ID 记录。跨块重入、反复开关、重启和墙上时钟都不会产生第二份奖励。原模拟时间成功采集后定下一次阈值，打开 UI 时保持原有计时行为。陆地检测与例行 `refresh_forage_visibility()` 复用，实体接入与台账不用另一套资源时钟。

货仓沿用每件进出与总计 32、类型／容量校验和原事务失败回滚。原杂货铺继续按既有 `solve_exact_payment` 与可进背包的正式报价。代表交易用一只 2 值盘鲍与现有 2 值 `offer_stoneware_cup`。隔离交易样本只让该盘鲍满足 2 值精确支付，实读扣款清单中盘鲍恰好为一只。其他物品值、报价和库存配置维持现状。用隔离样本验证恰好支付、无法精确支付、满叠／满仓和模拟写入失败回滚。实际兑换后累计不减。

泥蟹原契约为 **55 模拟秒，LAND 且 resource distance >22 m**。`existingRecovery=false` 及 G34-B 退出 1 保留。C03 记录不足 55 秒但已在远陆、已满 55 秒但仍近陆／水中、两个条件均满足三个阶段及同 ID 第二次真实 E。跨块不额外记一次，已有采后跨块防刷通过证据保留。隐藏时天然大跨距是否可形成卸载，先尝试有界玩家路线；如需指定唯一初始站位，以实际生物与流式卸载为证。仅固定 RNG 可触发钻沙概率分支，隐匿瞬态不上档，跨块脚印须标明发生在隐藏前、隐藏中或采后，保留未覆盖项。

## 4. 旧二进制和 C 档保护

实测锁定 B 校验器读取合法富 B 档通过。仅在内存放入 proposed `reef_abalone`，背包报 `UNKNOWN_ITEM_ID:reef_abalone`，仅货仓报 `INVALID_COASTAL_BOAT`。盘鲍兑换或用尽以后，仅留现有格式的采集历史及 C 未知标记，旧校验器仍接受，说明 **2.1.0 下新增标记本身无法保护较早二进制**。原档没写入，两个变体只调用校验。 [旧校验器原始证据](evidence/g34c/c0-old-slot-validator.json.gz)

提请启用 `--g34c-dive-journal`，默认关闭，完整候选依赖现有 G27/A03+G33-B+G34-A/B。正常 C 使用独立 `user://tidehaven_g34c_candidate_save.json` 与 `.bak`，由 C 顶层 `diveJournal: "g34c"` 明确拥有；普通 B 和旧版正常路由都只使用旧槽。仅当 C 主备 **均不存在** 时，从合法 B 主档或合法 B 备档只读导入，备档恢复后首次保存只写 C。C 回退回到旧 B 原槽，保留 C 快照和进度；重新开启恢复 C。测试显式指向某档只允许本次严格监督目录内的 `slot.json`，较早二进制手工打开 C 文件不属于可支持的回退路径，正式命令不指向它。若要求旧二进制连手工指向 C 文件都硬拒，须另批版本迁移方案。

当前分支 C 校验在读取前同时识别槽与合法标记。带 C 标记、C 唯一 ID、C 专属字段却缺标或 off 时明确拒读、拒写；C 主备混合（B 标记、缺标、错误持久字段或超限）视为不兼容并保留原件。合法 C 主档＋损坏同槽备档可读，并只在下次成功完整保存时按现行原子轮换重建备份；主档缺失或损坏但存在合法 C 备档时，照既有机制只读恢复并保全损坏原件；损坏或非法主档且无合法备档时禁止静默回落到 B。C 主备任一为明确不兼容版本，先保护两份并返回精确原因，再决定人工恢复。沿用现有验证、临时写、原子替换和场景副作用事务，新增保护必须覆盖 B→C、预置合法的 OFF→ON 和失败中断，测试逐字节证明对用户真实主备零写入。审批后十个旧槽加新 C 主备共十二路径取证。现有 schema 数字、居民标记、B 旧档和冻结剧本不变。

## 5. 历史 11 类物种逐项映射

历史旧积分仅作溯源，不参与贝壳值。旧 Web/XHS 设备存档只作结构参考。

| 历史类 / 字母 | 历史每只积分 / 首等级 | 现行和本轮归属 |
|---|---:|---|
| crab / c | 20 / 1 | `reef_crab`，沿用 G21/G34-B 同 ID 与真实代数；只补 C03 验证。 |
| scallop / s | 10 / 1 | `reef_scallop` 活扇贝的既有潜捕；`shell_scallop` 为现有岸边不同资源，按各自正式 ID，避免合并计数。 |
| cucumber / h | 7 / 2 | `reef_cucumber` 刺参，沿用既有采集和代数。 |
| urchin / u | 7 / 3 | 既有近礁海胆自然生态候选，当前资源目录无采集 ID；可核验在役的作为观察资料。 |
| abalone / b | 9 / 3 | 皱纹盘鲍当前三只观察，`reef_abalone` 实采及经济待本审批。 |
| anemone / a | 8 / 4 | 现役海葵观察及素材历史继续保留，无采集 ID；旧采集延期。 |
| coral / r | 7 / 4 | 礁体珊瑚生态／环境保持，旧裁枝采集延期，无采集 ID。 |
| star / t | 8 / 2 | 历史渔获类别入账，现行无采集 ID；仅在核实实际生产挂载及物种身份后列真实观察页。 |
| fish / f | 12 / 5（部分动态实例 8/11） | 现行鱼按真实物种分别列观察。铜带蝶鱼、蓝吊、鲱鱼等没有本轮鱼类采集映射。鲸豚与海龟仍纯观察。 |
| jelly / j | 14 / 5 | 现行 G21 水母观察、近身拒捕；旧捕捞延期。 |
| conch / n | 9 / 3 | `reef_conch` 冠螺。旧岸边 `shell_conch` 潮汐海螺维持单独资源。 |

## 6. 历史 12 任务、成就和技能

| 旧任务 ID | 原目标与奖励积分 | C0 映射 |
|---|---|---|
| mixed | 3 蟹＋5 扇贝，100 | 两类有累计，可作后续可选收藏候选，原任务与奖励不迁。 |
| trail | 3 蟹，80 | 警示／侧逃已继承，原任务只计蟹数的实际语义留档，不新增追逐指标。 |
| single | 3 扇贝，70 | 现有扇贝计数可承接，原任务延期。 |
| quiet | 1 蟹＋2 扇贝，90，零惊逃另 +30 | 现行无需新增惊逃奖励，保留历史规则供后续审核。 |
| split | 1 蟹＋2 扇贝，75，原固定白名单或动态 ID | 原文的先后顺序并非 `finishDive` 的硬校验；本轮保留说明，不加区域限制。 |
| cucumber | 8 刺参，100 | 现役可计累计，任务及奖励延期。 |
| urchin | 8 海胆，100 | 现行仅保留观察，任务及采集延期。 |
| abalone | 6 鲍鱼，95 | 实采批准后可累计，旧任务、95 奖励和 9 积分均不迁。 |
| anemone | 6 海葵，95 | 观察范围与历史保留，原任务延期。 |
| coral | 8 珊瑚，100 | 保留礁体环境和黄金参考，原任务延期。 |
| jelly | 3 水母，85 | 现行水母只观察，原任务延期。 |
| conch | 5 海螺，85 | 冠螺已有累计，原任务与奖励延期。 |

历史成就逐项对应如下。首次带获 → 现有首个已证明采集事实可读，成就弹奖延期。3 蟹 → 历史降低惊吓玩法，不接入。5 扇贝 → 历史采距 +0.4 m，不接入。首次任务完成 → 保留各自历史条件，G33 已批准的任务状态继续独立。完成 quiet → 历史搭配 endurance 反馈，不接入。四种技能 `speed`（每阶 +4% 前游）、`endurance`（冲刺持续／冷却）、`precision`（每阶缩短捕捞时长 6%）、`familiarity`（副目标或辨识）均登记为已有历史玩法，当前保留自由潜与原移动、瞄准及采距，没有等级或技能卡门。原等级阈值、称号、技能点／重置、包容量 8→28、任务自动换题、旧积分和旧耗竭 300/720 秒全保留为历史事实。现行替代是正式稳定 ID、已采代数、背包和货仓、模拟时间恢复、精确兑换及独立 Godot 存档。旧去重按任务 ID、本潜和额外记录运作；C 以同一正式资源 ID 的成功代数累计。上浮不清空现有背包。旧 v1–v3 XHS／Web 存储及校验算法不作为导入格式。

## 7. 裁决和批准后的续做

| 门禁 | C0 状态 |
|---|---|
| G34B_CLOSEOUT | APPROVED_PARTIAL，QA/HABITAT/ECOLOGY 仍 PARTIAL，工程 READY_TO_ADVANCE |
| C0 / INHERITANCE_GATE | 已完成定向核查并提交审批 |
| ASSET_GATE / GEAR_GATE | 上游候选字节、条件和预览已核查，选型及落位待批；实机候选未施工 |
| JOURNAL_GATE | 三页和焦点方案待纳入 C2，现役退出指针断言 false 已保留 |
| ECONOMY_GATE / SAVE_GATE | 待明确批准，新物品、价格、再生、C 槽、安全标记和观察字段待批 |
| DEV_GATE / ENGINEERING_GATE | C0_APPROVAL_PENDING |
| QA_LEVEL / QA_STATUS | 基础 L2，持久与经济请求 L3；独立 QA NOT_RUN |
| PRODUCT_GATE / PRODUCTION_GATE | HOLD / HOLD |
| WORKSPACE_GATE / RUNTIME_GATE | PASS / ATTESTED_C0_ONLY |
| HANDOFF_GATE | C0 本地版本化送审，首次开发快照待获批开发、自测后发布 |

批准后按 C1、C2、C3、C4 推进。一次完整原生生活路径从小屋猫和装备准备开始，实际步行至原泊位，航行后自由潜和水肺可切、观察鲸豚、实采盘鲍、J 查记录、返同艇、货仓双向、返港到原杂货铺精确兑换、回家休息。以实际路线证据验收，分段验证和公开截图各自标注。受影响的 G34-A、G34-B、交通、居民、猫做定向回归。开发 M4 Metal 原画质 10–20 秒窗口，后续独立窗口每处不少于 30 秒并继承 ≥45 FPS、P95 ≤23.012 ms 与原统计口径。开关、性能与人类签收按各自证据裁决。

当前 C0 可复现入口在正式树。使用各自新隔离目录，旧校验器测试另需合法富 B 档副本预置为该目录内 `slot.json`。监督失败即停止。

```sh
D="$(mktemp -d /tmp/te-g34c-c0.XXXXXXXX)"
TIDEHAVEN_THERM_HELPER=/tmp/tidehaven-thermal-01/check_thermal \
bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$D" \
  --runner "$PWD/tools/godot/g34c/c0_readonly.gd" -- \
  --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
  --g34a-wreck-exploration --g34b-marine-ecology \
  --g32-check g34c_c0 --g32-source 934658a7b88eef051c148b4bb955d505d69dc79f
```

旧读档探针用 `c0_save_reader.gd` 与 `--g32-check g34c_c0_save_reader`。锁定开发前的实际交互试玩/回退复用 [G34-B 监督入口](TE-G34B_RESUME.md#实际试玩与回退)。G34-C 新候选开关只在获批施工后提供。

OP-12 成熟沉船、OP-13/14、OP-15、OP-16、OP-22、OP-25 P1 长热、SEA-01 生命周期与长帧、ENG-12、RENDER-JITTER-01 P0 间歇问题、商业猫许可 P0 发行阻断及六居民与三店美术债沿既有台账。历史新海域需求 **OPEN**，无地形扩容。无新剧情、默认世界切换或后续批次启动。原供体和试用素材原件在私有受控归档。
