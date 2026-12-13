# TE-G33B · 盐风街三位居民开发交接

2026-12-14 · 仅第一次 PF2.0 L2 许可过滤开发快照 · 待研发总控外审

**SCRIPT_GATE=PASS_SCOPED · ASSET_GATE=PASS_SCOPED · ART_SIGNOFF=DEFERRED_LIFE_ART · DEV_GATE=READY_FOR_REVIEW · QA_LEVEL=L2 · QA_STATUS=NOT_RUN · ENGINEERING_GATE=PARTIAL · PRODUCT_GATE=HOLD · PRODUCTION_GATE=HOLD · WORKSPACE_GATE=PASS · RUNTIME_GATE=ATTESTED**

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
