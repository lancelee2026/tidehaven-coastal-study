# Tidehaven · Workspace Lifecycle 1.0（已合入 AGENTS.md 归档执行令）

- **日期**：2026-12-09
- **状态**：WSL-01 至 WSL-06 已增量合入 `AGENTS.md`；方案 A+ 历史工作树安全清理已完成并验证通过；本轮未修改生产功能源码，未启动独立 QA、G30 资产集成或 G31。
- **关联审计报告**：`/Users/lancelee/Desktop/编程/海边小屋/交接/Tidehaven-HISTORICAL-DIRECTORY-AUDIT.md`

## 方案 A+ 实测清理台账（2026-12-09）

| 指标 | 清理前（实测） | 清理后（实测） | 变化 / 状态 |
|---|---|---|---|
| 根目录一级目录数 | 48 | 13（含新建 `_ARCHIVE/`） | `-35`（30 干净历史 WT + 4 空目录 + 根 `dist`/`node_modules`） |
| 根目录总占用（含隐藏目录） | `46,667.3 MiB` (`45.57 GiB`) | `13,509.9 MiB` (`13.19 GiB`) | **净释放 `33,157.4 MiB`（`32.38 GiB`，-71.1%）** |
| Mac 系统可用空间（`df -h`） | `20 GiB`（96% 满） | `49 GiB`（89% 满，已扣 3.4 GiB 独立备份） | **净恢复 `+29 GiB` OS 可用空间** |
| 关联 Git 工作树数 | 33 | 3（`HS09-T01.6`、`HS09-TE-G20`、`HS09-TE-RC2-FINAL`） | 30 个干净历史 WT 均以标准 `git worktree remove`（无 `--force`）卸载 |
| 共享 Git refs（`HS09-T01.6/.git`） | 67（66 branches + 1 tag） | 67（66 branches + 1 tag） | **0 丢失** |
| 生产源码状态（`HS09-TE-G20`） | 锁定源码 `122cf4a1` / 原 HEAD `459d0c85` | `SRC_DIFF_LINES = 0`，Godot `--check-only` PASS | 仅增独立文档提交（`AGENTS.md` + 交接索引） |

## 独立本地恢复备份与独有资产归档

1. **完整本地 Git 恢复备份（不公开上传）**：`/Users/lancelee/Backups/Tidehaven-Git-Backup-20261209/`（`3.4 GiB`）
   - `HS09-T01.6.git-full-backup`（`--mirror --no-hardlinks`，67/67 refs 匹配，`git fsck --full --no-dangling` PASS）
   - `HS09-T01.6-all.bundle`（`1,774,588,609 bytes`，SHA-256 `e9739aeb2d6988f3aa417243b6b9af36764bc0f97d2463426de8593507a5fea8`，`git bundle verify` PASS）
   - `HS09-Tidehaven-all.bundle`（`109,466,484 bytes`，SHA-256 `2147da13c7628b127adc12f0ac947bce6ce3060f68847aef929171443b8845a9`，`git bundle verify` PASS）
   - 独立临时克隆读取 5 处关键提交（`459d0c8538`、`122cf4a100`、`a6f311f5b3`、`a80d661d2f`、`c0f1174bb5`）全部 PASS。
   - **风险提示**：当前无外置硬盘挂载（`/Volumes` 仅内置盘），建议负责人将 `/Users/lancelee/Backups/Tidehaven-Git-Backup-20261209/` 复制一份至外置存储实现异盘容灾。
2. **历史独有资产集中归档**：`/Users/lancelee/Desktop/编程/海边小屋/_ARCHIVE/historical-unique-20261209/`（`480` 文件 / `343.40 MiB` / 10 组，逐文件 `SHA-256` 源/目标一致校验通过，索引见 `ARCHIVE_MANIFEST.md` 与 `ARCHIVE_MANIFEST.json`）。
3. **保留未卸载的 dirty 异常工作树**：`HS09-TE-RC2-FINAL`（`te-rc2/final-lighting@a5c996e961`，`4 modified rc2-cafe-*.jpg` + untracked `node_modules`，`940.3 MiB`）—— 严格遵守 WSL-03 / 方案 A+ 禁止强制卸载与禁止擅自 reset，4 张修改截图已同步归档至 `_ARCHIVE/historical-unique-20261209/rc2-final-dirty-snapshot/`，原目录原样保留等待负责人确认处置。
4. **原地保护未动项**：`HS09-T01.6`（共享 Git 主库）、`HS09-TE-G20`（正式生产树）、`.hs09-github-snapshot`、`HS09-Tidehaven`（含 `baselines/reef-source.tar.gz`）、`3d-resources/Cats pack v2.0.unitypackage`（未解包未集成）、`交接/`、根目录《北岬守望屋》源与成品（`delivery/`、`public/`、`src/`、`tools/`）及 `.workbuddy`（内含 `memory/2026-12-06.md`）。
