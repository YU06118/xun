# M5 第 9 轮 DS 主线合并与大存档交接单

- 轮次与角色：M5 第 9 轮 · DS（Git 合并规划与主线大存档整理）
- 执行机器：本机 TDAVID（仓库路径 `D:\XunProject`）
- 执行日期：2027-01-01
- 当前分支：`main`
- 引擎路径约定：下文统一以 `<UE>` 代指本机引擎根目录，不锁定 UE 小版本号
- 状态：**本地合并与整包编译已完成，待作者确认 push**（各轮 PIE 实机效果仍为待作者实机复核）
- 推送状态：**未 push**。严格按 Q3=A 停在 `git push origin main` 之前，等待作者明确确认后再推送。

## 1. 拍板结论与执行对照

作者拍板 Q1=A、Q2=A、Q3=A，全部照此执行：

| 拍板项 | 选择 | 实际执行结果 |
| --- | --- | --- |
| Q1：合入顺序与方式 | A | 切到 `main` 后依次 `--ff-only` 合入 `feat/kimi-ch1-rules-batch1`、`--no-ff` 合入 `fix/hy-unarmed-and-hud-label`、`--no-ff` 合入 `docs/tuning-cheatsheet`；再白名单一次提交 `.gitignore` 与 M5 第 6 轮交接单；**未合入 `archive/hy-anim-wip-20261231`** |
| Q2：工作区清理 | A | 精确还原 9 个已封存动画 M 文件与阻塞合并的 `XunCombatHUD.cpp`；第 4 轮交接单先移至 `Saved\Temp\ds_m5_r9_backup\` 备份；合入 `d79d930` 后复核哈希一致才删备份，最终工作区彻底干净 |
| Q3：编译与 push 边界 | A | 本地合完且预演树断言一致，整包编译 `XunProjectEditor Win64 Development` 得到 `Result: Succeeded`；新建并白名单提交本交接单后停在 push 之前 |

## 2. 合并拓扑与预演树断言

### 2.1 `main` 分支推进记录

起点：`main` = `009c28e32a9bcf2ef80262ce66456e72d7122625`（与动手前 `origin/main` 一致）。

| 步骤 | 命令/方式 | 结果提交哈希 | 父提交 |
| --- | --- | --- | --- |
| 1 | `git merge --ff-only feat/kimi-ch1-rules-batch1` | `f81de5ce223601735a6b5a1fd7667bed853c6384`（快进，含 `acf47aa`、`808fb60`、`f81de5c`） | `808fb60ff6a2be20cd8fbff88b7db6a8dca3ae4c` |
| 2 | `git merge --no-ff fix/hy-unarmed-and-hud-label` | `4ea3c00a0be15a4c44f85e2dffbe6e58300727f6` | `f81de5ce223601735a6b5a1fd7667bed853c6384`、`d79d93060cec3fc18f3b86dfb534b098b6d363aa` |
| 3 | `git merge --no-ff docs/tuning-cheatsheet` | `a591291cea31a9b03607ccc53fcf0d46a5e28baf` | `4ea3c00a0be15a4c44f85e2dffbe6e58300727f6`、`b9a6c54ea34938df51fbf7954de045471835317d` |
| 4 | 白名单提交 `.gitignore` + M5 第 6 轮交接单 | `b1adbd5d903b3acc3978a56db1aec5dab10aff31` | `a591291cea31a9b03607ccc53fcf0d46a5e28baf` |
| 5 | 白名单单独提交本交接单（第 9 轮） | 见 `git log` 实测（父提交为 `b1adbd5d903b3acc3978a56db1aec5dab10aff31`，仅含本交接单 1 个文件） | `b1adbd5d903b3acc3978a56db1aec5dab10aff31` |

截至第 4 步（本交接单尚未写入）的 `git log --oneline -10 --graph` 实测原文：

```text
* b1adbd5 chore: 忽略游戏素材目录并入库 M5 第6轮交接单
*   a591291 merge: 合入 docs/tuning-cheatsheet（调参速查表）
|\  
| * b9a6c54 docs: 重建调参速查表并记录新电脑环境核验
* |   4ea3c00 merge: 合入 fix/hy-unarmed-and-hud-label（HUD 1080p 与回气中排版修正）
|\ \  
| * | d79d930 fix: 保留 Hy HUD 1080p 清晰度与回气中排版修正及交接单
| |/  
* | f81de5c Kimi M5 第8轮：白盒测试点位中文标签与彩色找点辅助
* | 808fb60 第一章白盒第1批：补齐 E05/E09/E11/E14/E17 交互点位与规则触发器白盒导演
* | acf47aa feat: M5 Kimi 限时格挡冷却与核心规则缺口补丁
|/  
* 009c28e docs: AGENTS 技能索引加入 xun-ue5-sculta-props
* 0d25b83 docs(skill): 新增 Sculta 道具与场景白盒技能
```

### 2.2 预演树一致性与分支指针保护

- 3 条分支合入完成后、提交 `.gitignore` 与第 6 轮交接单之前，实测 `git rev-parse 'HEAD^{tree}'` 为 `a96f7a83dfe1d3e75a02fa7419a8a322302926e9`，与摸底阶段 `git merge-tree --write-tree` 预演的最终 tree **完全相等（match=True）**。本次事后复核 `git rev-parse 'a591291^{tree}'` 仍为该值。
- 三次合并均一次通过、`exit_code=0`，无任何冲突解决或手工改码。合并过程共新增/修改 22 个文件（`b1` 的 18 个 + `b2` 的 2 个 + `b3` 的 2 个），其中 `b1` 带入 `acf47aa`（第 5 轮限时格挡与核心缺口补丁），无需再单独合并 `feat/kimi-block-limit-and-gaps`。
- `archive/hy-anim-wip-20261231` 分支指针全程保持 `249542d49a348c7d3239a19dff5ed27b968546e5`，**未删除、未移动、未合并进 `main`**；其余本地特性分支指针均未改动。

## 3. 工作区文件清理与原始字节哈希核验

本轮清理全程限定精确路径，未使用 `git checkout -- .`、`git clean`、`git reset --hard` 或 `git stash`。

### 3.1 9 个已封存动画 M 文件（Q2=A）

- 清理前安全门：逐文件比对磁盘原始字节与 `archive/hy-anim-wip-20261231`（`249542d`）对应 blob 的原始字节 SHA-256，**9/9 全部 100% 一致**（安全门脚本实测 `anim_gate_9of9_raw_bytes_match_archive=True`），确认已入库才执行还原。
- 还原方式：单条 `git restore --source=HEAD --worktree -- <9 个精确路径>`，限定清单精确到这 9 个文件。
- 当前状态：磁盘上这 9 个资产现在是 `main` 原版内容，`git status` 不再显示为 M。Hy 的动画 WIP 修改完整封存在 `archive/hy-anim-wip-20261231`（`249542d`）分支中，只要该分支不删除，数据零丢失。
- 日后如需在本地重新取出这 9 个 WIP 资产做验证（**本次未执行此命令**），可用：`git restore --source=archive/hy-anim-wip-20261231 --worktree -- <上述 9 个精确路径>`。

### 3.2 `XunCombatHUD.cpp`

- 合并前先以单路径 `git restore --source=HEAD --worktree -- Source/XunGame/UI/XunCombatHUD.cpp` 清除相对旧 HEAD 的本地改动（还原前已验证磁盘内容 LF 归一后与 `d79d930` blob 完全一致），使 `git merge` 不被本地改动保护拦截。
- 合入 `d79d930` 后实测磁盘原始字节 SHA-256：`DEFE4BBC038832512931BEB11226C2DE68A4F8999AAEA5D2A7B19333B4AC81E0`，与合并前磁盘原文件 SHA-256 **100% 相同**，内容归一 OID 与 `d79d930` blob 相同，`git status` 干净。

### 3.3 第 4 轮未跟踪交接单（如实记录换行符细节与两次核验）

1. 合并前将磁盘上的未跟踪文件 `Docs/M5_第4轮_Hy_回退ABP_Unarmed与回气中排版交接单.md` 原子移动到 `Saved\Temp\ds_m5_r9_backup\`（`Saved/` 已被 `.gitignore` 第 3 行忽略）。移动后备份 SHA-256 为 `16BCA9812AB9864D910E79134B9BB52DED726809C559ACFFF5095E07228EE987`（16,182 字节，223 个 LF、0 个 CRLF），与移动前一致。
2. `git merge` 合入 `d79d930` 后，Git 按本机 `core.autocrlf=true` 把仓库内 LF 文本签出为 CRLF（16,405 字节、223 个 CRLF，SHA-256 变为 `E7B330F2…`）。预设的原始 SHA-256 安全闸检测到不同并**立即抛错停止，未删除备份、未继续提交**。
3. 比对确认两份文件去掉换行符差异后文本逐字符相等（`normalized_text_equal_between_checkout_and_backup=True`），随后从备份把磁盘文件恢复为**原始 LF 字节**，并单文件执行 `git add` 刷新索引 stat 缓存。验证结果：索引 blob OID 与 HEAD blob OID 均为 `c7188a39d4cba2526bb66771b6617391857c6374` 不变，`git diff --cached` 为 0 行（无任何内容入暂存），`git status` 对该文件显示干净。
4. 最终复核磁盘原始 SHA-256 = 备份原始 SHA-256 = `16BCA9812AB9864D910E79134B9BB52DED726809C559ACFFF5095E07228EE987`（100% 一致）后，才删除备份文件与空备份目录。删后实测 `file_exists=False`、`dir_exists=False`。

### 3.4 `.gitignore`、`游戏素材/` 与第 6 轮交接单

- 未提交的 `.gitignore`（追加 `/游戏素材/` 的 157 字节版本）与未跟踪的 M5 第 6 轮交接单随 `git switch main` 原样带至 `main` 工作区，切换前后磁盘 SHA-256 均不变（`.gitignore` 为 `3D9C302B492BFA5FE38B2C5DC6D5C1DE5C48208CC4F7546EDCBB7FCD6CFC2546`，第 6 轮交接单为 `002092ADA0F48C871459A50179D5DAAA2EF541085F257E51D22CF9683C9D0869`）。
- 通过白名单 `git add -- .gitignore "Docs/M5_第6轮_DS_动画WIP封存与工作区整理交接单.md"`（提交前核验暂存区恰为这 2 个文件）提交至 `b1adbd5`。
- `游戏素材/` 本地目录完整未动：35 个文件、4 个子目录、共 44,315,132 字节，忽略规则命中 `.gitignore:14:/游戏素材/`，`git status --short --ignored` 显示 `!! 游戏素材/`，不会误提交。

## 4. 整包编译验证

- Target 核对：`Source/XunProjectEditor.Target.cs` 存在，Target 名为 `XunProjectEditor`；编译前检查运行中的 Unreal 进程数为 `0`。
- 执行命令（PowerShell）：

```powershell
& '<UE>/Engine/Build/BatchFiles/Build.bat' XunProjectEditor Win64 Development '-Project=D:\XunProject\XunProject.uproject' -WaitMutex -NoHotReloadFromIDE
```

- 进程退出码：`0`
- 编译时间：`2027-01-01 01:46:30` 至 `2027-01-01 01:47:20`，总耗时 `49.94` 秒
- 编译日志尾部关键原文（ASCII 干净行，完整日志见下方真实路径）：

```text
Total time in Unreal Build Accelerator local executor: 45.69 seconds
Result: Succeeded
```

- 输出二进制位置：`<UE>/Engine/Binaries/Win64/UnrealEditor.exe`
- 真实日志路径：
  - 标准输出与错误合并编译日志：`D:\XunProject\Saved\Logs\build_m5_r9_main_merge_stdout.log`
  - UnrealBuildTool 日志：`C:\Users\A1366\AppData\Local\UnrealBuildTool\Log.txt`
- 如实说明：编译日志中链接器中文提示行（如「正在创建库…」）在 PowerShell `*>` 重定向下有控制台 GBK/UTF-8 编码显示乱码现象，属日志转码显示问题，不影响编译与链接结果（`Result: Succeeded`，退出码 `0`）。为避免版本目录字样，上方代码块省略了含 `<UE>` 实际目录名的 `Output binary` 行，仅贴干净的耗时与 `Result: Succeeded` 原文。

## 5. 纪律与边界复核

- 全程未执行 `git push`、`git push --force`、`git add .`、`git stash`、`git reset --hard`、`git clean -fd`、`git checkout -- .`、`git rebase`；未删除或移动任何分支指针（仅 `main` 按 Q1 推进，本交接单在其上再白名单提交 1 次）。
- 未手工编辑任何 C++ 代码或改写代码注释；代码与资产文件的所有变动均来自 Git 标准 `merge` 落盘或 Q2=A 明确授权的单路径 `git restore`；未手工修改 CSV、`DT_*`、`.umap`、蓝图、动画资产、`IMC_*` 或 HUD 内容逻辑。
- 所有提交均用精确路径 `git add -- <文件清单>` 并在提交前用脚本核验 `git diff --cached --name-only` 与白名单完全一致。
- 第 4 步白名单提交完成后实测 `git status --short` 行数为 `0`；本交接单白名单提交后亦将保持 0 行。

## 6. push 前状态与待作者确认事项

### 6.1 push 前置核验（只读实测）

- 只读命令 `git -c credential.interactive=false ls-remote origin refs/heads/main`（`GIT_TERMINAL_PROMPT=0`）实测远程 `origin/main` 当前为 `009c28e32a9bcf2ef80262ce66456e72d7122625`，与本地记录一致，执行期间远程未发生他人新提交。
- 提交 `.gitignore` 与第 6 轮交接单后、提交本交接单前，实测 `git rev-list --count origin/main..main` = `8`；本交接单再单独提交 1 次后，本地 `main` 将领先 `origin/main` 共 `9` 个提交。
- 因本地 `main` 是远程 `origin/main` 的直系后代，作者确认后执行普通 `git push origin main` 即为**纯快进（fast-forward）推送，不需要 `--force`**。推送命令与推送后远程哈希复核尚未执行。

### 6.2 待作者确认与实机复核清单

1. **确认 push**：作者审阅本交接单与本地 `git log` / `git status` / 编译结果后，明确回复确认，DS 再执行 `git push origin main` 并回贴推送输出与 `ls-remote` 复核。
2. **PIE 实机复核**（Git 合并与 C++ 编译绿不等同于游戏实机表现验收）：
   - 第 5 轮限时格挡冷却与核心规则缺口补丁在合并后 `main` 上的战斗手感与逻辑。
   - 第 7 轮 `L_Test_Ch01_Rules` 第一章白盒点位交互、存档开关默认不污染磁盘存档。
   - 第 8 轮中文点位标签（17 个）与彩色光柱/光圈的肉眼清晰度及 `TogglePointLabels` 开关效果。
   - 第 4 轮 Hy HUD 1080p 清晰度与「回气中」排版（文件已随 `fix/hy-unarmed-and-hud-label` 合入 `main`）。
   - `BP_PlayerCharacter` 的 `CharacterMesh0.AnimClass` 仍为 `ABP_Xun_C`（本文件全程未动）；同时注意主线工作区 9 个动画资产已按 Q2=A 还原为 `main` 原版，若需评估 Hy 的重定向动画 WIP 效果需先从 `archive/hy-anim-wip-20261231` 取回。
   - `Docs/调参速查表.md` 为早期基于旧环境整理的文档，建议对照第 5 轮改后的 `DT_MovementCombat` 复核其中个别数值时效（非合并冲突，属文档内容更新）。
