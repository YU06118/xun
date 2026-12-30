# M5 第 2 轮 · DS · 自研代码注释规范统一交接单

## 1. 结论

已按作者确认口径完成自研代码注释统一：63 个文件首行各保留 1 条模块/阶段职责注释，其余注释与 docstring 为 0；未改动任何可执行代码、字符串字面量、预处理指令或宏定义。

## 2. 改动清单

- 代码文件：63 个（`Source/XunGame/` 48 个 + `Docs/Scripts/` 15 个 `.py`）。
- 文档：`AGENTS.md`、`Docs/Scripts/脚本说明.txt`、`Docs/计划书/游戏计划书_v2.4_UE5版.md`、本交接单。
- 未触碰：`Source/XunProject/`（含 `Variant_*` 模板）、`Content/`、`Config/`、CSV、DataTable、`.uasset`、`.umap`、`IMC_*`。

### 代码文件与首行注释

- `Source/XunGame/Character/XunAnimInstance.h`：`// 模块：XunAnimInstance，向 AnimBP 暴露移动速度与格挡状态。`
- `Source/XunGame/Character/XunAnimInstance.cpp`：`// 模块：XunAnimInstance 实现，同步速度与格挡状态到动画实例。`
- `Source/XunGame/Character/XunPlayerCharacter.h`：`// 模块：XunPlayerCharacter，玩家角色移动、镜头、战斗输入与交互主控。`
- `Source/XunGame/Character/XunPlayerCharacter.cpp`：`// 模块：XunPlayerCharacter 实现，处理玩家移动、攻击、格挡、闪避与交互。`
- `Source/XunGame/Character/XunPlayerController.h`：`// 模块：XunPlayerController，切换输入映射与游戏/选角输入模式。`
- `Source/XunGame/Character/XunPlayerController.cpp`：`// 模块：XunPlayerController 实现，管理输入上下文、映射与输入模式。`
- `Source/XunGame/Character/XunStaminaComponent.h`：`// 模块：XunStaminaComponent，管理体力消耗、恢复与力竭状态。`
- `Source/XunGame/Character/XunStaminaComponent.cpp`：`// 模块：XunStaminaComponent 实现，处理体力配置、消耗与恢复。`
- `Source/XunGame/Combat/XunBossBase.h`：`// 模块：XunBossBase，章节 Boss 的阶段切换、血量阈值与战斗行为。`
- `Source/XunGame/Combat/XunBossBase.cpp`：`// 模块：XunBossBase 实现，处理 Boss 阶段、血量阈值与技能节奏。`
- `Source/XunGame/Combat/XunEnemyBase.h`：`// 模块：XunEnemyBase，普通敌人的状态机、索敌、攻击与受击行为。`
- `Source/XunGame/Combat/XunEnemyBase.cpp`：`// 模块：XunEnemyBase 实现，驱动敌人状态、攻击、受击与死亡。`
- `Source/XunGame/Combat/XunEnemyHealthComponent.h`：`// 模块：XunEnemyHealthComponent，管理敌人血量、伤害结算与死亡事件。`
- `Source/XunGame/Combat/XunEnemyHealthComponent.cpp`：`// 模块：XunEnemyHealthComponent 实现，处理敌人血量、伤害与死亡广播。`
- `Source/XunGame/Combat/XunHeightBandLibrary.h`：`// 模块：XunHeightBandLibrary，提供身高分级判定与查询的蓝图函数库。`
- `Source/XunGame/Combat/XunHeightBandLibrary.cpp`：`// 模块：XunHeightBandLibrary 实现，计算身高分级与参考范围。`
- `Source/XunGame/Combat/XunTrainingDummy.h`：`// 模块：XunTrainingDummy，训练木桩的血量、受击反馈与重置逻辑。`
- `Source/XunGame/Combat/XunTrainingDummy.cpp`：`// 模块：XunTrainingDummy 实现，处理木桩血量、受击反馈与重置。`
- `Source/XunGame/Core/XunDataSubsystem.h`：`// 模块：XunDataSubsystem，统一加载、注册与查询 DataTable 数据。`
- `Source/XunGame/Core/XunDataSubsystem.cpp`：`// 模块：XunDataSubsystem 实现，管理 DataTable 路径、注册与行查询。`
- `Source/XunGame/Core/XunGameInstanceSubsystem.h`：`// 模块：XunGameInstanceSubsystem，保存选角预设、出身与序章绑定状态。`
- `Source/XunGame/Core/XunGameInstanceSubsystem.cpp`：`// 模块：XunGameInstanceSubsystem 实现，校验选角并维护序章绑定状态。`
- `Source/XunGame/Core/XunGameMode.h`：`// 模块：XunGameMode，控制游戏流程与返回序章的重置请求。`
- `Source/XunGame/Core/XunGameMode.cpp`：`// 模块：XunGameMode 实现，处理游戏流程与序章重置。`
- `Source/XunGame/Core/XunMovementTestGameMode.h`：`// 模块：XunMovementTestGameMode，移动测试关卡的专属 GameMode 配置。`
- `Source/XunGame/Core/XunMovementTestGameMode.cpp`：`// 模块：XunMovementTestGameMode 实现，初始化移动测试场景与玩家设置。`
- `Source/XunGame/Core/XunPlayerStatsComponent.h`：`// 模块：XunPlayerStatsComponent，管理玩家生命、受伤、恢复与死亡状态。`
- `Source/XunGame/Core/XunPlayerStatsComponent.cpp`：`// 模块：XunPlayerStatsComponent 实现，处理玩家生命、伤害与恢复。`
- `Source/XunGame/Core/XunSaveGame.h`：`// 模块：XunSaveGame，定义存档对象中保存的角色与进度字段。`
- `Source/XunGame/Core/XunSaveGame.cpp`：`// 模块：XunSaveGame 实现，初始化存档对象默认值。`
- `Source/XunGame/Core/XunSaveSubsystem.h`：`// 模块：XunSaveSubsystem，管理手动/自动存档槽的保存与读取。`
- `Source/XunGame/Core/XunSaveSubsystem.cpp`：`// 模块：XunSaveSubsystem 实现，处理存档槽命名、保存、读取与校验。`
- `Source/XunGame/Core/XunTypes.h`：`// 模块：XunTypes，集中定义全局枚举、数据结构与数据表行类型。`
- `Source/XunGame/Systems/XunGhostSubsystem.h`：`// 模块：XunGhostSubsystem，管理诡祟身份、禁忌与差事进度。`
- `Source/XunGame/Systems/XunGhostSubsystem.cpp`：`// 模块：XunGhostSubsystem 实现，处理诡祟绑定、禁忌与差事完成。`
- `Source/XunGame/Systems/XunInteractableComponent.h`：`// 模块：XunInteractableComponent，提供交互半径、提示与交互点数据加载。`
- `Source/XunGame/Systems/XunInteractableComponent.cpp`：`// 模块：XunInteractableComponent 实现，处理交互点数据、可用性与提示显示。`
- `Source/XunGame/Systems/XunPrologueSubsystem.h`：`// 模块：XunPrologueSubsystem，驱动序章状态流转、规则线索与角色绑定。`
- `Source/XunGame/Systems/XunPrologueSubsystem.cpp`：`// 模块：XunPrologueSubsystem 实现，处理序章绑定、线索与状态推进。`
- `Source/XunGame/Systems/XunRuleSubsystem.h`：`// 模块：XunRuleSubsystem，处理规则领域、违规登记与报应流程。`
- `Source/XunGame/Systems/XunRuleSubsystem.cpp`：`// 模块：XunRuleSubsystem 实现，处理规则领域、违规计时与报应触发。`
- `Source/XunGame/Systems/XunWineSubsystem.h`：`// 模块：XunWineSubsystem，管理饮酒、醉意档位与醉意增益衰减。`
- `Source/XunGame/Systems/XunWineSubsystem.cpp`：`// 模块：XunWineSubsystem 实现，处理饮酒读条、醉意档位与增益衰减。`
- `Source/XunGame/UI/XunCombatHUD.h`：`// 模块：XunCombatHUD，绘制战斗 HUD、血条、醉意与提示信息。`
- `Source/XunGame/UI/XunCombatHUD.cpp`：`// 模块：XunCombatHUD 实现，绘制血量、体力、醉意与战斗提示。`
- `Source/XunGame/XunGame.Build.cs`：`// 模块：XunGame 模块构建配置，声明依赖模块与包含路径。`
- `Source/XunGame/XunGame.cpp`：`// 模块：XunGame 模块入口，注册默认模块实现。`
- `Source/XunGame/XunGame.h`：`// 模块：XunGame 模块头文件。`
- `Docs/Scripts/archive/build_prologue_blockout.py`：`# 阶段：M1 序章白盒搭建，生成地形、建筑与交互道具白盒。`
- `Docs/Scripts/archive/fix_noticeboard_blockout.py`：`# 阶段：M1 告示牌白盒修正，对齐告示牌与交互点位置和朝向。`
- `Docs/Scripts/archive/import_all_datatables.py`：`# 阶段：M1 数据资产导入，批量导入 CSV 并校验行数与 RowStruct。`
- `Docs/Scripts/archive/setup_m1_prologue_playable.py`：`# 阶段：M1 序章可玩化，创建输入、蓝图、交互点与关卡配置。`
- `Docs/Scripts/archive/setup_m2_movement.py`：`# 阶段：M2 第 1 轮基础移动，配置移动输入、动画与测试关卡。`
- `Docs/Scripts/archive/setup_m2_combat.py`：`# 阶段：M2 第 2 轮战斗闭环，配置战斗输入、数据表与木桩。`
- `Docs/Scripts/archive/setup_m3_hud.py`：`# 阶段：M3 第 1 轮 HUD 与调试输入，挂载 HUD 并导入界面样式表。`
- `Docs/Scripts/archive/setup_m3_enemies.py`：`# 阶段：M3 第 2 轮敌人与 Boss 白盒，导入招式并搭建测试关卡。`
- `Docs/Scripts/archive/setup_m3_debug_f2.py`：`# 阶段：M3 第 3 轮调试扣血键，追加 F2 输入动作与绑定。`
- `Docs/Scripts/archive/setup_m4_batch_datatables.py`：`# 阶段：M4 第 2 轮数据表批量导入，导入并校验 11 张核心 DataTable。`
- `Docs/Scripts/archive/setup_m4_imc_v23.py`：`# 阶段：M4 第 1 轮 IMC 键位迁移，更新 IMC_Combat 与技能输入入口。`
- `Docs/Scripts/import_mixamo_and_build_abp.py`：`# 阶段：M5 第 1 轮动画资产，导入 Mixamo FBX、重定向并构建 ABP_Xun。`
- `Docs/Scripts/setup_m4_rule_triggers.py`：`# 阶段：M4 规则触发配置，校验并更新 DT_Rules 规则触发数据。`
- `Docs/Scripts/setup_m4_wine_system.py`：`# 阶段：M4 第 3 轮酒与醉意系统，导入数据表并配置快捷栏输入。`
- `Docs/Scripts/verify_m5_animation_assets.py`：`# 阶段：M5 第 1 轮动画资产校验，检查动画序列、蒙太奇与 ABP 引用。`

## 3. 静态复检结果

- 零逻辑改动：63/63 个文件去掉首行职责注释后与 main 字节级一致。
- 注释口径：63/63 个文件通过（C++/C# 仅首行 1 条 `// 模块：`，Python 仅首行 1 条 `# 阶段：`，docstring 0）。
- Python 语法：15/15 个脚本 `py_compile` 通过。
- 未改动业务逻辑、数值、DataTable、CSV、.uasset、.umap、IMC_*。

## 4. UE5 编译

已在本机 Windows + UE 5.9 执行（2026-12-30，分支 `chore/comment-standard` @ `a29e32a`）：

```text
D:\UE5\UE_5.9\Engine\Build\BatchFiles\Build.bat XunProjectEditor Win64 Development -Project="D:\XunProject\XunProject.uproject" -WaitMutex -FromMsBuild
```

日志：`D:\XunProject\Saved\Logs\build_comment_standard_m5_r2.log`，原文节选：

```text
[1/4] Compile [x64] Module.XunGame.cpp
[2/4] Link [x64] UnrealEditor-XunGame.lib
[3/4] Link [x64] UnrealEditor-XunGame.dll
[4/4] WriteMetadata XunProjectEditor.target [NoUba]

Total time in Unreal Build Accelerator local executor: 50.23 seconds
Output binary: D:\UE5\UE_5.9\Engine\Binaries\Win64\UnrealEditor.exe

Result: Succeeded
```

2 个 UTF-8 BOM `.cpp` 核验：

- BOM 保留：`Source/XunGame/Combat/XunTrainingDummy.cpp`、`Source/XunGame/Core/XunGameInstanceSubsystem.cpp` 构建前后均为 `EF BB BF`。
- Unity 构建：`Intermediate/Build/Win64/x64/UnrealEditor/Development/XunGame/Module.XunGame.cpp` 同时 `#include` 上述两个文件；`Module.XunGame.cpp.obj` 于 2026-12-30 12:14:35 更新（11,310,638 字节）。
- 补充单文件独立编译核验（`-SingleFile=`，产物在 `SingleFile/`）：
  - `XunGameInstanceSubsystem.cpp`：`Result: Succeeded`，`SingleFile/XunGameInstanceSubsystem.cpp.obj` 于 12:16:01 更新（3,875,759 字节），日志 `Saved/Logs/build_comment_standard_bom_singlefile_subsystem.log`。
  - `XunTrainingDummy.cpp`：单文件非 unity 编译 `Result: Failed (OtherCompilationError)`，报 `ConstructorHelpers.h(88): error C2664`（`TObjectPtr<UStaticMesh>` 无法转 `UObject*`）；该文件 include 与父提交一致，非注释改动引入，单文件模式暴露既有 include 完整性问题（疑似缺少 `Engine/StaticMesh.h` 直接 include，待确认）。独立 `.cpp.obj` 未更新（仍为 2026-12-29 15:00:20）；按 DS 停工边界未改源码，日志 `Saved/Logs/build_comment_standard_bom_singlefile.log`，待作者/Gatekeeper 决定后续处理。

结论：默认 UE5 Editor 目标整包编译 `Result: Succeeded`；2 个 BOM 文件已随 unity 构建通过。单文件编译 `XunTrainingDummy.cpp` 暴露的既有 include 问题需单独拍板，未改任何源码；未实机验收。

## 5. 后续

- 请作者把新注释口径同步给审校（Gatekeeper）。
- 校验与作者确认后再合并 `chore/comment-standard` 到 `main`。
