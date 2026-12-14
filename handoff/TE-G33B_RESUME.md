# TE-G33B · 盐风街三位居民开发交接

2026-12-14 · 第二次 PF2.0 L2 许可过滤快照 · 负责人批准技术 PARTIAL 收口


## 负责人裁决 · 2026-12-14

Lance 批准技术 PARTIAL 收口。现行 ENGINEERING_GATE=READY_TO_ADVANCE、QA_STATUS=PARTIAL、PRODUCT_GATE=HOLD、PRODUCTION_GATE=HOLD。下方保留独立 QA 提交时的裁决。陈汐朝向 +2.481413 rad（约 142°）转入既有 G32-POSE-CONTINUITY-01；旧位置及语义日程保留。Esc 后一次左键捕获、正文滚动末端、人工实鼠/音画、自然六人同屏、正常真实槽未运行、异版备份轮转未覆盖与原始失败全部继续保留。G34-A 另按批准启动。

## 独立 L2 定向 QA · 2026-12-14

**SCRIPT_GATE=PASS_SCOPED · ASSET_GATE=PASS_SCOPED · ART_SIGNOFF=DEFERRED_LIFE_ART · DEV_GATE=READY_FOR_REVIEW · QA_LEVEL=L2（存档 L3 严格度）· QA_STATUS=PARTIAL · ENGINEERING_GATE=PARTIAL · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · RUNTIME_GATE=ATTESTED**

锁定生产 `04234fb5953398f9cb9930455310acd90738c4e4`。研发本地交接 `26a20e5a5b3f53a4a06f4e52973b09164e4aa429`。本次公开增量以开发快照 `f0868c35c558544b89b99561006adbe62aa66781` 为父。现有生产树 `HS09-TE-G20` 与共享对象库 `HS09-T01.6/.git`，公开树 `.hs09-github-snapshot`，分支 `te-g31/home-life`。开工双树干净，既有工作树三棵，本轮新增零棵，源范围字节差异零。开工根目录 13.56 GiB、主机可用约 45 GiB。QA 原件在本机受控归档 `_ARCHIVE/TE-G33B-independent-private`，公开增量不含原始存档、私有二进制或试用猫。

| 验证 | 裁决与原始证据 |
| --- | --- |
| QA-01 A→B | 两份真实历史玩法生成的 A 隔离副本。含旧未完成故事的样本与另一个含 3 关系、6 事实、1 已完成任务及 2 种物品的样本，原生 F9 只读、F5 写 B。独立逐字段比较保留旧故事、标签、任务、背包余额、世界与布置、旧居民 XYZ。丰富样本玩家 Y −0.001 m、库存时钟 +0.325214 s、旧居民停留 −0.316667 s；陈汐朝向 +2.481413 rad，另两人 <2×10⁻⁸ rad。朝向确有变化，旧数据保留裁决限于故事、位置及语义日程。三名新居民有独立姿势与日程且未自动认识。旧样本库存时钟 +0.325085 s；旧故事落盘无差异。保留开发瞬时两项 false，库存时钟随运行推进，旧剧情落盘差异为零，瞬时观测本身仍是失败记录。常规无隔离旗标选槽及 A 只读入口经源码检查，真实 `user://` 启动和读写未执行。 |
| QA-01 B 自恢复 | 跨进程原生 F9，正常 R 改天气、真实 E 认识林岚、场景站位夹具改变位置，恢复 B 剧情、天气和玩家位置。另一运行用原生步行与 R 制造位置/天气偏离后 F9 恢复，受测 F9 不改盘。仅合法 B 备份成功恢复，两份损坏时 F9/F5 拒绝并保留。仅损坏备份时 F9 报暂无进度、F5 写新主档并保留坏备份。这是主档缺失的既有保存分支在 B 槽上的表现，形成提示质量债；受测可恢复进度没有遭覆盖或回退 A。备注：原子 rename 失败注入使用相同内容的有效主备份，原件指纹和临时文件状态一致，异版备份轮转未覆盖。 |
| QA-01 A/off 拒绝与校验 | A 主档＋B 备份时 F9 只读 A，F5 保全两份。A 和关闭剧情时分别用真实 B 主档、B 备份触发 F9/F5，核对现场关系和无覆盖、无归档。真实文件缺 marker 拒绝；错 marker、A marker 携 B 状态、未知居民、非法/重复/跨人标签、无分支 DONE、双分支、非法 phase/index/point 经独立 API 负例拒绝，合法未认识状态接受。十个正式路径前后逐项一致。 |
| QA-02 剧情及旧交易 | 冻结字节、108 新字段、132 旧字段、24 节点、9 标签、12 语境与首选/DONE/续聊/回访/邻里条件核对。第一章条件及旧对白数据对 G33-A 锁定基线零变更。开发小满实际覆盖诊断侧，独立补修理侧。1080p 原生指针跑通老陈价格、小满修理、阿禾光线的中断、同位续聊、结束与回访。720p 原生键盘在标明站位夹具后跑通小满修理线和邻里门控，使用 E 认识周砚前后对照。较长对白和选项实机可读可达，本次未单独测正文滚动到末行或字体量测。周砚原生 E，准确付 2 贝壳值换 1 件斜面剑麻抓板，余额 2→0、数量 0→1。保留开发不精确支付失败。 |
| QA-03 三店通行及环境 | 晴天道路夹具起步，三处以原生移动越门槛、原生 E 触发、Esc 后输入解除阻塞、一次常规左键恢复视角，再从原门走回道路，终点误差 0.243–0.283 m。第一轮把 Esc 后立即捕获作为判定，三项 false 留存；实测与旧面板同样需要左键恢复视角。三处固定吊灯白天均注册可查，实际 visible=false、能量 0，全局 fixtures=true。鱼铺和修理铺人脸及陈设细节弱，阿禾侧光偏橙，三处职业道具轮廓简化。独立路线未遇通行或 E 阻断。LIGHT-ART 与 ENV-ART 各登记一项 P2。 |
| QA-03 六人、天气及层级 | 六人在标明的室外日程起点夹具后，由原生 R 触发降雨并实际各移动 6.13–9.63 m，均落地进入各自避雨半径，晴天退出避雨。原生道路离返采到 near/mid/far、三店陈设 3→0→3；32/40 m 滞回的生产源码零差异。三套批准资源的原件和运行 GLB 各自哈希一致，旧三套运行文件保持原指纹，六份 GLB 独立。三套新 GLB 各有非空 Idle/Walk/Talk；运行位移、地面接触及 E 交互有证据。六人自然同屏、逐人动作美术与脚底精度人工签收待做。 |
| QA-04 正式雨夜 30 秒 | M4 Air 16 GB、Godot 4.7.2、Forward+ Metal、1080p Medium FSR2 .77、60cap/VSync。三店陈设及六具演员持续挂载，实际 near/mid。首人称真实键鼠步行 68.654 m。1,804 帧原始时间合计 30.118133 s/59.897 FPS，历史口径 P95 19.593 ms、最大 37.259 ms，门槛 ≥45 与 ≤23.012 通过。每 5 s 遥测始终 nominal/AC_FULL，GPU 计时 NA，原始轨迹、DC/tris、资源、内存及监督 PID/birth 在证据。OP-25 持续热态 P1 继续开放。 |

最终产品签收、真实鼠标、负责人观看距离和音画、Windows/其他硬件、新增长时热态均 NOT_RUN。冷启动沙箱失败、启动脚本数组错误、首次 Esc 捕获判定失败及所有开发失败均保留。OP-01..25、ENG-12、RENDER-JITTER-01、SEA-01-LIFECYCLE-EQUIV、LIFE-ART-NPC-COHERENCE-01 和 G30-GTM-COMMERCIAL-CAT-LICENSE 继续按原门禁。无当前数据串档或覆盖的实证；工程与生产等待总控最终外审。

[独立证据索引](evidence/g33b/independent/index.json) · [十个真实档指纹](evidence/g33b/independent/real-save-fingerprints.json) · [逐字段复算](evidence/g33b/independent/save-field-deltas.json) · [正式帧时复算](evidence/g33b/independent/performance-recalculation.json) · [零差异](evidence/g33b/independent/production-zero-diff.json)

[鱼铺](evidence/g33b/independent/fish-shop.jpg) · [修理铺](evidence/g33b/independent/repair-shop.jpg) · [阿禾工作角](evidence/g33b/independent/craft-studio.jpg) · [720p 键盘](evidence/g33b/independent/repair-keyboard-720.jpg)

复用下文受监督候选试玩与 A 回退。复测性能以同一严格启动入口，使用 `tools/godot/g33/independent_b_town.gd`，候选保持 B，额外传入 `--g32-check g33b_independent --independent-case performance`，并保留同一生产 SHA。存档用例从独立临时槽和已备案 A 副本启动。

## 第一次许可过滤快照的开发记录

以下为开发阶段记录。独立 QA 裁决见上方。

## 成果与原始证据

- 原址开放潮声鱼铺、石阶修理铺、阿禾工作角，继承 R01 道路、共同墙体和室内装配。每处布置职业陈设与固定灯，沿用 32/40 m 装卸。三店实际道路上开始注入键鼠，三处均进店、自然 E、退出回道路。留有每次明示的道路起点。沿现有通勤路走离再返回，三店陈设释放并重新加载，捕获中景与远景层期。六人同时挂载，旧三套模型指纹一致，新三套为批准的原装 Rocketbox。成品角色外观归 LIFE-ART-NPC-COHERENCE-01。
- 冻结 v0.3 与 v2.0 分别匹配经批准 SHA256。24 节点、9 标签、12 语境和 108 个文案/按钮字段逐字提取，旧 132 字段照原审核脚本通过。1080p 三人各实测一个分支及退出、续聊、明确结束。720p 独立输入切片验证阿禾第二首选、键盘回访、实际 E 认识林岚前后邻里选项变化及文字。旧杂货铺实际 E、原生鼠标成交并退出：恰好 2 贝壳值兑换 1 件斜面剑麻抓板，余额 2→0，数量 0→1。首轮持有一枚 2 值冠螺时试投 1 值商品未成交，留作失败证据。首次开发外审尚无独立 QA 或人工音画签收。
- 六人经已标明的室外路线起点状态夹具，从自然输入 R 启动降雨后实际移动，六具身体落地进入各自避雨范围，晴天退出避雨状态。短窗雨夜三店陈设同时加载，原生步行 8.896 m，约 12 s 的帧采样为 **59.735 FPS / P95 18.724 ms**。Metal、1080p Medium FSR2 .77、60 FPS 上限及 VSync，严格监督、固定全栈清单通过。GPU 逐帧耗时按证据标注。短窗不能替代独立 30 s 或 OP-25 长时热态验证。
- 研发总控二次授权独立槽 `tidehaven_g33b_candidate_save.json` 和 `townStory:g33b`，沿用 schema 2.1.0 / residentLife v3。A→B 首次仅只读，旧关系、任务、故事、物品和位置以保存后字段复算，库存时钟按实机自然推进约 0.51 秒。首次导入驱动中瞬时字典比较的两个失败保留，原始 A/B 文件独立复算只允许库存时钟推进。六人状态在 B F5 后保存，真实输入改变位置或天气后 F9 恢复，另一进程 F9 再读成功。A 和 off 的主档及备份各用原生 F9/F5 拒绝，指纹不变。缺标记、错标记、未知居民和非法标签经 API 负例拒绝。八个既有真实存档路径加 B 主备份，共十个路径前后指纹相同。
- 开发过程保留最初导入缓存造成的 G30 备用模型清单拒绝、商店道具脚本类型错误、两次早期 F5 失败及备份夹具启动错误。猫测试使用既有私有 GLB 的项目直读路径，正式猫源码与数据未改；试用猫内容留本地。

## 代码、状态和剩余验证

生产源码锁定 `04234fb5953398f9cb9930455310acd90738c4e4`，后续提交只补 G33-B 验证脚本与交接。正式树 `HS09-TE-G20`，共享库 `HS09-T01.6/.git`，发布树 `.hs09-github-snapshot`，分支 `te-g31/home-life`。公开父提交 `f6e5078f84aef1d538eaa8f67d6014e1bd474f19`。没有新增完整 worktree。正式真实档与发布前 HEAD 的核对见证据索引。工作区约 13.6 GiB，主机约 44.6 GiB 可用。未包含新 GLB/导入缓存与任何试用资产的公开快照供技术审阅，完整试玩在本地正式树，指定新 GLB 的源和 SHA 见许可清单。受控原始证据归档于 `_ARCHIVE/TE-G33B-development-private`。

剩余外审留项包括老陈与小满对侧分支的完整原生回环、六人同屏画面与距离层更宽的交叉覆盖、三店双向人工实鼠及观看距离、正式 30 秒性能和持续热态。正文、选项、存档公开状态按原证据范围报告。未改冻结剧本、G32/G33-A 原剧情或商店业务。没有自动进入独立 QA、LIFE-ART 或 G34。

[原始证据索引](evidence/g33b/index.json) · [静态逐字段](evidence/g33b/text-fields.json) · [资产及许可](../godot/assets/residents/LICENSES.md) · [冻结剧本](../docs/story/Tidehaven-G33B-NARRATIVE-SCRIPT-v0.3.md)

[鱼铺](screenshots/te-g33b/fish-shop.jpg) · [修理铺](screenshots/te-g33b/repair-shop.jpg) · [阿禾工作角](screenshots/te-g33b/craft-studio.jpg) · [720p 邻里选项](screenshots/te-g33b/720-craft-story.jpg)

## 严格监督试玩与回退

在本机正式生产树运行。每条命令创建唯一隔离槽，从独立应用进程启动。可按 F10 或等待 175 秒结束监督试玩。用 E 与邻居对话，Esc 关界面，F5/F9 只作用于本次隔离槽。手动试玩进入镇区后前往潮声鱼铺、石阶修理铺和阿禾工作角。

```sh
run="$(mktemp -d /tmp/te-g33b-playtest.XXXXXXXX)"
bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$run" \
  --runner "$PWD/tools/godot/g33/story_b_playtest.gd" -- \
  --g31-home-life --g32-resident-life --g33-town-story --g33b-town-residents \
  --g32-check g33b_playtest --g32-source 04234fb5953398f9cb9930455310acd90738c4e4
```

回退到 G33-A 保留该全栈，另起一条隔离槽，关闭 B 候选。不要拿 B 档覆盖 A 槽。

```sh
run="$(mktemp -d /tmp/te-g33a-fallback.XXXXXXXX)"
bash tools/godot/ocean_energy_s1/run_fullstack.sh --thermal-run "$run" \
  --runner "$PWD/tools/godot/g33/story_b_playtest.gd" -- \
  --g31-home-life --g32-resident-life --g33-town-story --no-g33b-town-residents \
  --g32-check g33b_off --g32-source 04234fb5953398f9cb9930455310acd90738c4e4
```
