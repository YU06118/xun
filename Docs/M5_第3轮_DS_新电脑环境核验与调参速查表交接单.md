# 《醺》M5 第 3 轮 · DS 新电脑环境核验与调参速查表交接单

日期：2026-12-31
角色：DS（只做环境体检、只读核验、文档整理与本地提交，不碰代码、资产、CSV 与关卡）
仓库：`D:\XunProject`
分支：`docs/tuning-cheatsheet`（从 `main@009c28e` 切出；本轮 1 个本地提交，未 push、未合并 main）

## 一、环境核验

- 引擎：本机 `D:\UE5` 下已安装 UE5 引擎，`Build.bat`、`UnrealEditor.exe`、`UnrealEditor-Cmd.exe`、`Build.version`、`Engine\Source\Runtime` 均存在；按约定不记录 UE 具体小版本号。
- 编译器：Visual Studio Community 2026（18.13.12514.329），安装路径 `D:\VisualStudio`；MSVC 14.52.37025（`cl.exe` 14.52.37032）、Windows SDK 10.0.26100.0；`isComplete=true`、`isLaunchable=true`。
- 磁盘：本次核验时 C 盘剩余 57.37 GB，D 盘剩余 318.06 GB。
- Git：`origin=https://github.com/YU06118/xun.git`；本机 `git-lfs/3.8.1`，仓库无 `.gitattributes`，`git lfs ls-files` 输出为空；扫描 844 个 `.uasset/.umap`，LFS 指针 0，关键资产文件头为 `C1 83 2A 9E` 的真实 UE 二进制。

## 二、Git、分支与资产现状

- 本地 `main` 与远程 `origin/main` 均为 `009c28e`；远程分支另有 `chore/comment-standard=a29e32a`，相对 main 领先 `d3f8f59`、`a29e32a` 两个提交。
- 远程不存在 `51e8e1e`；`fix/abp-xun-locomotion` 远程与本地均不存在。
- `Docs/M5_第2轮_DS_注释规范统一交接单.md` 在 `main` 缺失，在 `chore/comment-standard` 存在；本轮按 Q2=A 未合并、未切换该分支。
- `Content/Blueprints/BP_PlayerCharacter.uasset` 当前 `AnimClass` 实读为 `ABP_Xun_C`（不是 `ABP_Unarmed_C`），工作区 blob 与 `HEAD:Content/Blueprints/BP_PlayerCharacter.uasset` 一致；该资产来自提交 `675a0d9`。按 Q5=A 保持现状不动。
- 已存在文档：`README.md`、`AGENTS.md`、`Docs/UE5_工程配置说明.md`、`Docs/M4_第6轮_DS_FBX二进制核验与规则改动推送记录.md` 等；`Docs/调参速查表.md` 在 main 缺失，本轮新建。

## 三、Q1 整包编译验证

- 执行方式：调用本机 `D:\UE5` 下已安装 UE5 引擎的 `Engine\Build\BatchFiles\Build.bat`，参数 `XunProjectEditor Win64 Development -Project=D:\XunProject\XunProject.uproject -Rebuild -WaitMutex -FromMsBuild`。
- 日志路径：`C:\Users\A1366\AppData\Local\UnrealBuildTool\Log.txt`
- 关键输出原文：

```text
Using Unreal Build Accelerator local executor to run 10 action(s)
Total time in Unreal Build Accelerator local executor: 40.35 seconds
Result: Succeeded
exit=0
```

- 编译过程完成 10 个 action，无源码报错；仅有“编译器版本偏新于 preferred version”和 Fab 插件 `ToolsetRegistry` 依赖声明两条警告。未修改任何 `Source\XunGame\` 文件。

## 四、Q3 调参速查表

- 新增文件：`Docs/调参速查表.md`。
- 表格固定 5 列：`我想调什么｜文件路径｜字段/列名｜当前值｜改完怎么生效`。
- 数据来源：`main@009c28e` 的 `Docs/CSV/` 23 张 CSV 实读；当前值不编造，未逐行抄录的长文案与全部行以 CSV 原文为准。
- 覆盖校验：`Docs/CSV/` 全部 23/23 CSV 均在速查表中有对应条目，缺失 0：`achievements.csv`、`bosses_ch1.csv`、`classes.csv`、`combat_moves_config.csv`、`dialogues.csv`、`drunkenness_tiers.csv`、`explores.csv`、`faces.csv`、`fire_aspects.csv`、`ghosts_ch1.csv`、`height_bands.csv`、`interact_points_prologue.csv`、`monsters_ch1.csv`、`movement_combat_config.csv`、`prologue_config.csv`、`quests.csv`、`realms_ch1.csv`、`rules_ch1.csv`、`sanity.csv`、`skills.csv`、`ui_style_tokens.csv`、`visual_palette.csv`、`wines.csv`。
- 已写入作者锁定手感与 v2.4 差异：破防 `1.2s`（`Block.GuardBreakSeconds`；v2.4 写满 5 格破防 2.5s，以当前锁定 1.2s 为准；`Heavy` 行 1.5s 按 CSV）；空翻 `15`（`StaminaAirDodgeCost=15.0`；v2.4 写空中翻滚 25，以当前锁定 15 为准）；独立疾跑停用（`SprintMultiplier=1.35` 保留不生效，`IA_Sprint` 无 IMC 映射，第一章常速 `ChapterMoveSpeed=520.0`）。
- 速查表未写入 UE 具体小版本号。

## 五、Q4 本地提交与边界

- 本轮只新增 `Docs/调参速查表.md` 与本交接单，计划做 1 个本地提交；不 push、不合并 `main`。
- 停工边界已遵守：零改动 `Source\XunGame\`、`Content\`（含动画/角色/关卡/蓝图/DataTable）、`Docs\CSV\`、`IMC_*`、`*.umap`；未导入 FBX、未改 AnimBP、未建蒙太奇。
- 本轮未新增代码或检查脚本，不涉及脚本注释/docstring 检查项。
- 验证状态：本机命令行整包编译 `Result: Succeeded`；未启动编辑器 PIE、未做实机玩法确认，文档中的占位数据与未实机确认内容均未标“已验收”。
