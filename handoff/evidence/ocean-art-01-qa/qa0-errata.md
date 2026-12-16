# QA-0 · 原件复算与裁决勘误

修订的是本轮判读。第一次公开版 [开发摘要](../ocean-art-01/gates.json)、[原件](../ocean-art-01/raw)、原始脚本与历史裁决全部保留。[复算](development-recomputed.json)按原始逐帧时长求和计算 FPS，索引从 0 起，严格大于 33.333、50、100 ms 三组分别列出。floor 用排序后 floor(nq)，NR 用 ceil(nq)−1，不混用旧 floor((n−1)q)。绝对门禁要求 FPS ≥45 且 P95 ≤23.012 ms，两种 P95 都核对。相对差值与驱动退出另判。

| 开发原窗 | 帧 / 秒 | FPS | P95 floor / NR | P99 NR / max ms | 超时三档 | 数值裁决 |
|---|---|---:|---|---|---|---|
| 海面 ON | 2363 / 45.605168 | 51.8143 | 25.028 / 25.028 | 29.548 / 148.889 | 12 / 4 / 2 | FAIL |
| 海面 OFF | 2343 / 45.630367 | 51.3474 | 25.050 / 25.050 | 27.963 / 131.671 | 9 / 6 / 3 | FAIL |
| 浅礁 ON | 1846 / 30.784631 | 59.9650 | 21.159 / 21.159 | 22.839 / 32.237 | 0 / 0 / 0 | PASS_SCOPED |
| 浅礁 OFF | 1847 / 30.804915 | 59.9580 | 21.161 / 21.161 | 23.161 / 35.991 | 1 / 0 / 0 | PASS_SCOPED |
| V09 ON | 612 / 15.433689 | 39.6535 | 27.548 / 27.548 | 29.071 / 29.751 | 0 / 0 / 0 | 风险筛查 FAIL，无 OFF |

1. [native.gd](../../../tools/godot/ocean_art_01/native.gd#L113) 的 27.5 ms 与 [307 行](../../../tools/godot/ocean_art_01/native.gd#L307) 的 35 FPS 不符合原令。[build_evidence.py](../../../tools/godot/ocean_art_01/build_evidence.py#L541-L550) 海面只核 ON FPS 和相对 P95 ≤+1 ms。原海面 ON−OFF 为 +0.46692 FPS、−0.022 ms，P99 却增加 1.585 ms。浅礁 +0.00703 FPS、−0.002 ms。全部 gameExit=0 与绝对结论并存。开发 gates 自订编号与原令不同，独立 A01–A08 采用原生产令第 6 节。
2. [原汇总](../../../tools/godot/ocean_art_01/build_evidence.py#L220-L228) 取进程首样描述入窗，窗边扩 ±1 s。海面 ON 多含 −0.457 s 左右一条，浅礁 ON 多含 −0.065 s 左右一条。原均值 32.45/26.49、20.03/13.38 W，严格窗内为 32.482/26.489、21.065/13.379 W。整机 SystemLoad 会长时保持后阶跃。海面 OFF 最后一条在 +41.508 s，缺窗后包围样本。按上一观测保持至下次观测估算，首次 fair 海面 +44.595/+36.501 s，窗内 fair 约 1.023/9.144 s，浅礁 +29.987/+28.271 s、约 0.809/2.545 s。V09 入窗已 fair。采样间隔约 5 s，真实转态时点未知，热态集合相同不足以宣告等价。
3. 开发正式海面 ON/OFF 实际 checks 8/3，浅礁 17/8。视觉及开关诊断字典为 0，只能读绑定，不能计为断言通过。旧 currentWorld 字符串来自 world_loader 上的无效字段，worldIdentity.appCurrentWorld 与实节点另证 town。独立驱动保留旧字段，直接读取 app.current_world 并逐项拒收空根。旧 V01/V02 underwaterEnv 可能比较两个 null，干岸初始也出现 blend=0、mode=LAND、under=true。结合高度、水位、环境与模式判读。
4. [Git 及证据校核](inheritance.json) 复核公开父子 85 文件，生产 3 文件。基线到生产与公开父到开发版均为 main +4、world_loader +2、shader +393/−76。默认、minimal、patience、histogram 未复现 +345/−28，净增同为 317，不能用净增证明差异口径一致。固定父子、生产源码、元数据许可补正及 vertex 字节可核。两库是独立 Git 目录，当前均无本地 main，远端无 main，默认 HEAD 仍为 c63a9a8。未从固定对象或 HEAD reflog 证明所谓 stray main 历史清理只发生在哪里，未见固定历史受影响，未操作分支。
5. 13 组原始三件套对照首快照 Git blob、压缩及解压 SHA256。21 个中间或失败目录均可读，仅记录存在性和可得文件指纹，未追认失败为通过。开发存档原始 before/after 19 项相等。旧 V09 与新独立冷启条件、旧 Native 1.0 消融局限见[诊断](diagnosis.md)。历史脚本断言中的“完全消除”“零退化”不予采用。
