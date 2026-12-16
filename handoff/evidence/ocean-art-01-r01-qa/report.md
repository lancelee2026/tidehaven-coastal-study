# TE-OCEAN-ART-01-R01｜HOLD 状态独立定向 QA 报告（L2）

- **日期**：2026-12-17
- **裁决总览**：`ROLLBACK_EQUIVALENCE=PASS_SCOPED` · `G34C_OFF_PROBE_EXIT=PARTIAL` · `SURFACE_PERFORMANCE_GATE=FAIL` · `ABA_SHORT_ATTRIBUTION=PASS_SCOPED_DIAGNOSTIC_ONLY` · `V06_V08_PROTECTION=PASS_SCOPED` · `SHORE_LOOP=FAIL` · `RESOURCE_RESIDENCE_GATE=PARTIAL` · `WORKSPACE_GATE=PASS` · **`QA_LEVEL=L2` · `QA_STATUS=FAIL`**（保留原 OA01 `QA_STATUS=FAIL`，不以局部通过掩盖整体 FAIL）· **`ENGINEERING_GATE=HOLD` · `PRODUCT_GATE=HOLD` · `PRODUCTION_GATE=HOLD` · `LANCE_ART_SIGNOFF=NOT_RUN`**
- **锁定锚点**：锁定生产源码 `26b08b63a9db1f0c3e27241d77d334912c94aa9d` · 第一次公开开发快照 `e511ba49f6cc4c8d7ce8ab1e62de42f486aa7fbc`（父快照 `2280303277ab9939915e20ce63b50418ee947ebd`）· 本地开发 HEAD `71edf1caf6203631daafca365a1f0e81bf6418e1` · 原 OA01 `11f9ac060c4beb33ad23804d4b56cabf2d2fdda9` · 历史基准公开 `0296d6c20f1ddc6149a0e090f701776409ab3262` / 本地 `8848c1f22a7bd1fa1d2f4b584a629fd587a4a5cf`
- **工作树与零修改**：唯一生产工作树 `HS09-TE-G20`（分支 `te-g31/home-life`，注册工作树 `3` 棵，零新增完整 worktree，生产库零 remote）。`godot/` 全部 `472` 个 Blob 相对 `26b08b63` 零改动；历史证据与开发/公共工具目录（`ocean-art-01*`、`ocean_energy_s1`）相对 `71edf1ca` 零改动。根目录磁盘占用 `14 GiB`（基线 `13.19 GiB`，预警线 `18.19 GiB`），Mac 可用空间 `36 GiB`。
- **独立性与预算披露**：本次 QA 在干净独立的 Antigravity 会话（Gemini 4 Neon High，零原开发上下文）内完成，未调用 Astra High 或额外高推理子 Agent；未启用 Codex Medium，按第 1 节如实披露同厂商模型家族独立性边界。总实机重试 `0` 次（另记 1 次进入世界前的 QA 私有脚本 GDScript 语法解析中止 `shore-on.kAYjGAvS`，见 [index.json](index.json)）。

---

## 1. QA-A：回退契约、保护与干净 G34-C OFF 短探针

- **直接 GLSL 源码端点核查（[glsl-equivalence.json](glsl-equivalence.json)）**：通过独立脚本 [verify_glsl_endpoints.py](../../../tools/godot/ocean_art_01_r01_qa/verify_glsl_endpoints.py) 直接从 `git show` 读取 `8848c1f2`、`11f9ac06`、`26b08b63` 的原始 `.gdshader` 源码并转译执行（不手抄常量、不抄开发预期结果）：
  - 核实 `8848c1f2 == 0296d6c2`（SHA-256 `13e3d80cc226f8df37a460fa23968620fe9533bb2b5fd4df9c59d347360b7e5f`）、`26b08b63` SHA-256 `4f4a35b4630d2b5df46cc2fc76a5f59b8bf958de62c0a75deec84f7a848beb35`，三版 `vertex()` 字节块完全一致（`18e1d5b3...`）。
  - 覆盖 12 组开发输入 + 10 组 QA 独立边界/对抗输入（共 22 组，含原 QA 反例、正负浪高、近/远水 `clamp` 端点、35.99/36.00 m 切分、`sunlight=0.05/0.051`、晴/雨/暮光、`s2b=0 & oa01=1`）：修前 `11f9ac06 OFF` 相对 `8848c1f2` 最大误差 `0.02812183`；修后 `26b08b63 OFF` 对 `8848c1f2` 与 `26b08b63 ON` 对 `11f9ac06` 全部 22 组最大绝对误差 **`0.0`**，未发现新反例。
  - 全片元其余未改动 OA01 分支（`fft_slope` 级联 1 旋转、`slope` 细纹/宽波、`reflection`、`refract_strength`/`ref_valid`/`final_uv`、`refl_mix`、GGX 高光、`far_fog`/`haze`、水下仰视、`uw_exposure`、`tir_alpha`）在 `oa01_w=0/1` 端点核查均无越权差异。
  - **数学等价 ≠ GPU 编译/性能等价**：`26b08b63` 在 `oa01_w=0` 时仍将全部 OA01 分支编译进同一 Metal 片元着色器，并在无条件作用域执行 8 行足迹导数与粗糙度计算（L391–397 `dFdx/dFdy/fp_minor/fp_major/oa01_c1_aa/oa01_cap_aa/oa01_graz_rough` 及 L448 `oa01_rough`）以及内联 `mix(..., oa01_w)`。
- **Uniform、绑定与视觉三联图**：历史 `8848c1f2` 含 36 个 `uniform` 声明，减去 Godot 内置 viewport hint 采样器 `depth_tex`/`screen_tex` 后恰为 `34` 项用户 uniform，与 `hist_bind.gd` 实绑 `34/34` 一致；`26b08b63` 仅新增 1 项 `oa01_optics_weight`。人工核验全部 7 张三联图（V01 日/夜、V02、V05 日/夜、V07、V09 夜）：无试用猫、海钟未锁相（不要求像素恒等），B（R01 OFF）视觉结构相对 A（历史 `8848c1f2`）恢复一致，C 保留 OA01 候选光学效果。S2-B OFF 现有实测证据（`s2bWeight=0, oaWeight=0, la02=false, la03=false, gameExit=0`）继承。
- **一次干净 G34-C OFF 短探针（[shore-triage.json](shore-triage.json)）**：使用独立驱动 [g34c_off_probe.gd](../../../tools/godot/ocean_art_01_r01_qa/g34c_off_probe.gd) 排除冲突 flag（`hasConflictingG34cFlags=false, g34cFlagOn=false, g34cFlagOff=true`），实测锁定生产 `26b08b63`、`loggerExit=0`，准确捕获级联绑定 `g34cEnabled=false, g34cGear=false, g34cCatalog=false, oceanS2bEnabled=true, s2bWeight=1.0, waveWeight=1.0, oceanArt01Enabled=false, oaWeight=0.0, lifeArt02Enabled=false, lifeArt03Enabled=false`。探针 `gameExit=2`（`manifestErrors=["G34C_CANDIDATE_MISMATCH"]`）精确定位为继承链 `tools/godot/g34c/independent_performance.gd:5` 仅认 `--g34c-case outer-off`（而探针传 `--g34c-case off` 且 `o0_audit.gd:28` 未剥离该错误码），属测试守卫参数口径而非生产级联缺陷；严格遵守单次上限，**零补跑**，原样保留为 `G34C_OFF_PROBE_EXIT=PARTIAL`。

---

## 2. QA-B：继承正式性能 FAIL 与单进程 V01 A/B/A 短时归因

- **继承正式三窗 FAIL（不重跑 3×45 s）**：继承总控已复算的 45 s 正式窗数据（M4 Metal 1080p Medium FSR2 `0.77`，100% `nominal + AC_FULL`）：A（历史 `8848c1f2` 诊断）`56.092 FPS / P95 23.300 ms / 161 帧 >23.012 ms / max 103.933 ms`；B（R01 OFF）`52.199 FPS / P95 25.061 ms / 230 帧 >23.012 ms / max 101.937 ms`；C（R01 ON）`52.213 FPS / P95 25.258 ms / 225 帧 >23.012 ms / max 118.351 ms`；三窗均复现第 5 腿 4→1 转向 `>100 ms` 尖峰。`SURFACE_PERFORMANCE_GATE=FAIL` 与 `ENGINEERING_GATE=HOLD` 原样维持。
- **`loggerExit=-15` 收尾时序确认**：核实共享监督器 `thermal_supervisor.py:77` 在 Godot 退出后仅等待 `logger.wait(timeout=2)`，而 `host_telemetry.py` 采样睡眠为 `5 s`，导致非对齐退出频繁触发 `SIGTERM (-15)`。本次 QA 在未修改任何共享工具的前提下，于 QA 私有驱动中对齐收尾时机，全部 4 组 QA 运行实现 `loggerExit=0`。
- **单进程固定 V01 同机位 A/B/A 短时归因（[aba-attribution.json](aba-attribution.json)）**：同一进程（`gamePid=78533, gameExit=0, loggerExit=0, stop=null`）、固定 V01 晴海玩家相机 `(24.0, 0.55, 4.0) → (58.0, 0.2, -6.0)`、100% `nominal + AC_FULL`、相同 289 活动/可见分块（零加载/释放）、相同 4,045 节点、相同 2,955.9 MiB VRAM、34 项 uniform 与纹理全验、每段先隔离 3.0 s 预热（不含入稳态窗）再采集 12.2 s：

| 稳态窗（12.2 s，同进程 V01） | 着色器 | 帧 / 秒 | FPS | 均值 (ms) | P50 / P95(floor/NR) / P99 / max (ms) | `>23.012` | 切换 / 预热峰值 | FFT 增量 / DC / CPU P95 |
|---|---|---:|---:|---:|---|---:|---|---|
| **A1 (`aba_A1_hist`)** | 历史 `8848c1f2` | 692 / 12.261 | **56.441** | **17.718** | 17.663 / **18.618 / 18.618** / 19.587 / 21.428 | 0 | `23.7 ms` / `18.889 ms` | `692` / `487→462` / `1.206 ms` |
| **B (`aba_B_r01_off`)** | R01 OFF (`oa01_w=0`) | 624 / 12.309 | **50.695** | **19.726** | 19.634 / **20.946 / 20.946** / 22.074 / 23.119 | 2 | `49 µs` / `26.063 ms` | `625` / `462→456` / `1.507 ms` |
| **A2 (`aba_A2_hist`)** | 历史 `8848c1f2` 回切 | 698 / 12.374 | **56.407** | **17.728** | 17.692 / **18.585 / 18.585** / 20.000 / 20.593 | 0 | `68 µs` / `20.457 ms` | `699` / `451→502` / `1.383 ms` |

- **可复现差值与严格边界**：
  - `B − A1` = **`-5.746 FPS / +2.008 ms 均值 / +2.328 ms P95`**；回切 `A2 − B` = **`+5.712 FPS / -1.998 ms 均值 / -2.361 ms P95`**；首尾漂移 `A2 − A1` 仅 **`-0.034 FPS / +0.010 ms 均值 / -0.033 ms P95`**。在完全相同的可见集、相机、分块、热态下，合并着色器 OFF 相对独立历史着色器的 **`~2.0 ms` 均值 / `~2.3 ms` P95 稳态开销完全可复现且干净可逆**。
  - **诚实限制**：三段 `deviceGpuBusy` 均 `99%`，但 Godot 4.7.2 Metal `viewport_get_measured_render_time_gpu` 全为 `0.0`（GPU 分通道计时 `UNKNOWN`），且未安装 Metal ISA/occupancy 工具，故**不能断言具体 GPU 微架构瓶颈**（寄存器压力 vs 无条件导数/混合指令 vs 分支谓词化）；SMC 整机功率在 A1/B 滞留 `5.671 W`、A2 预热刷新至 `23.641 W`，不作功耗差归因。**本短窗诊断绝不替代 45 s 正式窗，也不解除 HOLD。**

---

## 3. QA-C：返岸失败 ON/OFF 配对分诊与存档保护

在完全保留原 `shoreLoop` 初始眼位、5.0 s W 入水、下潜目标 `-1.35 m`、上浮与返岸目标 `(4.5, 2.2) ≤ 0.65 m` 判据下，执行一次 ON/OFF 配对子路线分诊（[shore_triage.gd](../../../tools/godot/ocean_art_01_r01_qa/shore_triage.gd)，结果见 [shore-triage.json](shore-triage.json)）：

| 阶段 / 指标 | `shore-on` (`oaWeight=1.0`) | `shore-off` (`oaWeight=0.0`) |
|---|---|---|
| 监督退出 | `gameExit=1, loggerExit=0` | `gameExit=1, loggerExit=0` |
| 初始放置 `(4.5, 0.677, 2.2)` → `0.65 s` 静置推离 | `(4.839, 0.543, 2.956)`（已离目标 **`0.8287 m`**） | `(4.839, 0.543, 2.956)`（已离目标 **`0.8287 m`**） |
| 5.0 s W 入海后位置与水深 | `(21.117, -0.367, 2.957)`，`bedY=-0.890 m`，水深 **`0.924 m`** | `(21.058, -0.379, 2.957)`，`bedY=-0.887 m`，水深 **`0.921 m`** |
| 下潜 `_descend(-1.35)` | `downReached=false`，触底 `y=-0.914 m`（`CoastalTerrainCollider` `-0.915 m`，差 `0.436 m`） | `downReached=false`，触底 `y=-0.910 m`（`CoastalTerrainCollider` `-0.911 m`，差 `0.440 m`） |
| 上浮 `_rise()` | `mode=1 SURFACE_SWIM, nativeSurface=true` | `mode=1 SURFACE_SWIM, nativeSurface=true` |
| 返岸 `_walk_player(4.5, 2.2, 0.65, 14.0)` | `backReached=false, finalMode=0 LAND`，停于 `(5.415, 0.388, 2.003)`，距目标 **`0.9362 m`**，撞墙 `A02RockCollider_berm_anchor_n1`（`538` 次，法线 `[0.913, 0, -0.408]`） | `backReached=false, finalMode=0 LAND`，停于 `(5.415, 0.389, 2.002)`，距目标 **`0.9359 m`**，撞墙 `A02RockCollider_berm_anchor_n1`（`538` 次，法线 `[0.913, 0, -0.408]`） |

- **根因定位（ON/OFF 完全一致）**：
  1. **`downReached=false`**：5.0 s 入水落点水深仅 `~0.92 m`（海床 `CoastalTerrainCollider` 位于 `-0.915/-0.911 m`），硬编码 `-1.35 m` 位于实心海床下方 `~0.44 m`；玩家正常进入 `SUBMERGED (mode=2)` 并被海床正确承托，无穿地。
  2. **`backReached=false`**：硬编码目标 `(4.5, 2.2)` 正上方实测被 `SeaArtA02` 静态礁岩 `/root/Main/WorldLoader/SeaArtA02/A02PrivateCoastEntities/A02RockCollider_berm_anchor_n1` 占据（垂向射线命中 `y=1.956 m`），导致静置即被推出 `0.8287 m`、返岸后在 `LAND` 态被该礁岩东面挡停在 `0.936 m > 0.65 m`。
  3. **结论**：两项失败均为**既有诊断路线坐标/深度与 SEA-ART-A02 实体礁岩及浅滩水深不匹配**，非 OA01/R01 着色器、水态切换或碰撞回归；按原判据 `SHORE_LOOP` 维持 **`FAIL`**，未改动任何生产碰撞或目标参数。
- **继承保护与存档**：V06 3/3、V08 同艇 `13.86 m` 复登及 FFT `0/+62` 继承自 R01 `protect-on`；本次 QA 运行前后 19 条真实存档路径（1 在盘、18 不存在）聚合 SHA-256 均为 `1cef82838bff2677de5e894a179a5a27f19f8b21b20f84f4541b0871e4a45412`，100% 未变更（不公开存档正文与单文件哈希）。

---

## 4. 门禁汇总与最小后续建议

1. **是否值得授权编译期着色器变体 / 独立材质路径诊断**：**值得（有实测依据）**。单进程 A/B/A 证明在相同场景与可见集下，合并着色器 OFF 相对独立历史着色器确实稳定多花 **`+2.0 ms` 均值 / `+2.3 ms` P95**，拆分历史 S2-B 与 OA01 着色器路径（或消除无条件分支与编译期合并）具有清晰、可复现的收益空间。
2. **必须同步治理已证公共瓶颈**：即使独立历史着色器 A 在 45 s 移动海面正式路线上仍微幅超线（P95 `23.300 ms > 23.012 ms`，`+0.288 ms`）且三方同复现第 5 腿 `>100 ms` 转向尖峰；因此仅拆分着色器尚不足以单独保证正式放行，需在审批后的专项中并行治理第 2/4 段常规超线与 4→1 转向尖峰。
3. **测试口径治理（仅待审批，不改生产）**：`shoreLoop` 目标点 `(4.5, 2.2)` 落入 A02 岩体及 5 s 入水深度不足 `-1.35 m`、`g34c/independent_performance.gd:5` 仅认 `outer-off` 均为既有诊断夹具口径问题，若后续立项更新夹具应与生产代码解耦审批。

**停机声明**：保留所有历史 FAIL 与既有债务（`RENDER-JITTER-01` P0、`ENG-12`、`OP-25`、`SEA-01-LIFECYCLE-EQUIV`、猫商用许可 P0 等）；发布第二次许可过滤 GitHub 快照并完成匿名校验后立即停止，等待研发总控实际外审与 Lance 审批，不自行启动 R02、公共性能治理、OA02、CAT-ART 或其他阶段。
