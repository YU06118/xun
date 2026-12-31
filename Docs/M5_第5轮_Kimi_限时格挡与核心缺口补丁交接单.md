# M5 第 5 轮 Kimi 限时格挡与核心缺口补丁交接单

- 执行角色：Kimi（核心 C++ 与数据表）
- 状态：待作者 PIE 实机复核
- 当前分支：`feat/kimi-block-limit-and-gaps`
- 切分支基线 commit：`009c28e32a9bcf2ef80262ce66456e72d7122625`
- 提交方式：仅按 11 个白名单文件做 1 次本地 commit；不 push、不合并 `main`、不使用 `git add .` / `stash` / `checkout` / `reset` / `clean`。
- 共享工作区说明：本机 Hy 未提交的 10 个已跟踪修改文件（`Source/XunGame/UI/XunCombatHUD.cpp`、`Content/Animations/IK/IKRT_MixamoToManny.uasset`、`Content/Animations/MixamoAssets/Retargeted/` 下 8 条 `AM_*.uasset`）与 2 个未跟踪项（`Docs/M5_第4轮_Hy_回退ABP_Unarmed与回气中排版交接单.md`、`游戏素材/`）原样保留在工作区，未还原、未 stash、未纳入本次提交。`BP_PlayerCharacter.uasset` 与 HEAD 一致，未做任何改动。

## 1. 本次提交白名单（11 个文件）

1. `Source/XunGame/Core/XunTypes.h`
2. `Source/XunGame/Character/XunPlayerCharacter.h`
3. `Source/XunGame/Character/XunPlayerCharacter.cpp`
4. `Source/XunGame/Systems/XunRuleSubsystem.h`
5. `Source/XunGame/Systems/XunRuleSubsystem.cpp`
6. `Source/XunGame/Systems/XunWineSubsystem.h`（Q3=A 授权新增公开接口）
7. `Source/XunGame/Systems/XunWineSubsystem.cpp`（Q3=A 授权新增公开接口）
8. `Source/XunGame/Combat/XunTrainingDummy.cpp`
9. `Docs/CSV/movement_combat_config.csv`
10. `Content/Data/DT_MovementCombat.uasset`（仅重导这一张表）
11. `Docs/M5_第5轮_Kimi_限时格挡与核心缺口补丁交接单.md`（本文件）

未触碰：`combat_moves_config.csv`、`DT_CombatMoves`、`interact_points_prologue.csv`、所有 `IMC_*`、所有 `.umap`、所有 `BP_*` / `ABP_*` / `AM_*`、HUD 绘制与排版、其它数据表。`TickCombat` 签名 `void TickCombat(float DeltaSeconds)` 加 `UFUNCTION` 后 UHT 与编译均通过，未强改不兼容签名。

## 2. 改动明细与代码位置（当前文件真实行号）

### 2.1 限时格挡、伤害衰减与冷却（含 Canceled 绑定）

- 绑定：`Source/XunGame/Character/XunPlayerCharacter.cpp` L165–167，`Started -> HandleBlockStart`（L165）、`Completed -> HandleBlockStop`（L166），补齐 `Canceled -> HandleBlockStop`（L167）。
- `HandleBlockStart`：`XunPlayerCharacter.cpp` L957–972。拒绝条件增加 `BlockCooldownLeft > 0.0f`（L959），冷却期间禁止重新格挡；格挡开启时 `bBlocking = true; BlockElapsed = 0.0f;`（L965–966）。
- `HandleBlockStop`：`XunPlayerCharacter.cpp` L974–978。仅执行 `bBlocking = false;`（L976），不清零也不新设冷却。因此玩家在 2.0s 内主动松开或触发 `Canceled` 时只结束格挡、不进 1.0s 冷却。
- `TickCombat`：`XunPlayerCharacter.cpp` L1049 起。L1059–1062 每帧递减 `BlockCooldownLeft` 至 0；L1063–1073 在 `bBlocking` 期间累加 `BlockElapsed`，当 `BlockElapsed >= MovementConfig.MaxBlockHoldSeconds`（L1067）时强制 `bBlocking = false` 并令 `BlockCooldownLeft = FMath::Max(0.0f, MovementConfig.BlockCooldownSeconds)`（L1069–1070）。先减冷却再加按住时长的顺序保证超时当帧结束后读到的冷却恰为满值 1.0s。
- 冷却只禁格挡：冷却逻辑只改 `BlockCooldownLeft` 并在 `HandleBlockStart` 拦截格挡，不写移动、跳跃、闪避开关；实测冷却中 `IsDodgeAllowed()=True`、`IsJumpAllowed()=True`、`MaxWalkSpeed` 不变（220.0）。
- `GetBlockCooldownRemaining`：`XunPlayerCharacter.cpp` L1239–1242，返回 `BlockCooldownLeft`。
- `GetCurrentBlockDamageScale`：`XunPlayerCharacter.cpp` L1244–1249，`Alpha = Clamp(BlockElapsed / MaxBlockHoldSeconds, 0, 1)`，`FMath::Lerp(BlockConfig.BlockDamageScale, MovementConfig.BlockDamageScaleMax, Alpha)`。
- `ReceiveEnemyAttack`：`XunPlayerCharacter.cpp` L1256–1304。非格挡、破防、格挡吃伤统一经 `ApplyPlayerDamage`；格挡分支 L1300 先算 `ReducedDamage = IncomingDamage * GetCurrentBlockDamageScale()`，L1301 调 `ApplyPlayerDamage(ReducedDamage)`，浮字显示最终实扣伤害 `AppliedBlockDamage`（L1303）。既有 0.18s 弹刀窗口 `IsInParryWindow()` 在 L1287 优先触发弹刀免伤。
- 重开输入 `HandleRetryInput`：`XunPlayerCharacter.cpp` L672–696。L680–681 `BlockCooldownLeft = 0.0f; bBlocking = false;`，L685 `RuleSubsystem->ClearR1Penalty()`，L689 `WineSubsystem->ResetWineState()`，L694 `OpenLevel` 重载当前关卡。不含 `ResetAll()`，不清已收录规则，不清 Shrine 以外未规定的暗记集合。因 `UXunRuleSubsystem` 是 GameInstance 级子系统，重开本关后已收录规则仍能跨关卡保留。

### 2.2 数据表接入（严格按 Q2=B，跨表出处）

- 新增字段：`Source/XunGame/Core/XunTypes.h` 的 `FMovementCombatRow` 中，在 `HeavyAttackHoldSeconds` 后新增 3 个 `UPROPERTY(EditAnywhere, BlueprintReadOnly)` 字段：`MaxBlockHoldSeconds = 2.0f`（L559）、`BlockDamageScaleMax = 0.75f`（L562）、`BlockCooldownSeconds = 1.0f`（L565）。
- `Docs/CSV/movement_combat_config.csv`：仅表头 L1 末尾追加 `MaxBlockHoldSeconds,BlockDamageScaleMax,BlockCooldownSeconds`，`Default` 行 L2 末尾追加 `2.0,0.75,1.0`（`git diff --stat` 为 `1 file changed, 2 insertions(+), 2 deletions(-)`）。
- Q2=B 跨表参数出处（避免双表同名 `BlockDamageScale` 冲突）：
  - 插值起点 0.25：读既有 `BlockConfig.BlockDamageScale`，数据源为 `Docs/CSV/combat_moves_config.csv` 的 `Block` 行（L6）字段 `BlockDamageScale=0.25`（对应 `DT_CombatMoves`，本轮未改动该 CSV 与表资产）。`combat_moves_config.csv` 的 `Block` 行还含 `ParryWindowSeconds=0.18`、`GuardBreakSeconds=1.2`（锁定手感均未改）。
  - 最大按住时长 2.0s、插值终点 0.75、冷却时长 1.0s：读 `movement_combat_config.csv` 与重导后的 `Content/Data/DT_MovementCombat.uasset`（`MovementConfig.MaxBlockHoldSeconds / BlockDamageScaleMax / BlockCooldownSeconds`）。
- `DT_MovementCombat.uasset` 重导与旧列零变化核对（只重导这一张表）：
  - CSV 原始总列数为 26 列（首列 `Name` 行名列 + 25 个数值字段），旧 25 个数值字段逐值与 HEAD 完全一致（`csv_original_25_value_fields_unchanged=True`），行名列表仍为 `["Default"]`（`csv_original_rowname_unchanged=True`）。注：旧 `BlockDamageScale` 在 `combat_moves_config.csv` 而非本表。
  - 新增 3 列在 DataTable 中的值精确为 `2.0 / 0.75 / 1.0`。DT 导出字符串含首列行名共 29 列（28 个数值属性字段 + 行名）。
  - 核对结论记录：`Saved/Logs/dt_movement_combat_reimport.json`（`ok=True`、`old_26_unchanged=True`）及 `Saved/Logs/verify_dt_movement_combat.log`（`DT_MOVEMENT_COMBAT_VERIFY OK old_26_unchanged=True count=26/26 new3=2.0,0.75,1.0`，其中 `count=26/26` 指 CSV 原始 26 列口径含 `Name` 列，数值字段实为 25 个全对上）。

### 2.3 Shrine 与 Clue（G1-H）分支

- 位置：`XunPlayerCharacter.cpp` `TryInteract()`（L337 起）。
- Clue 分支（L351–360）：保留 `PrologueSubsystem->ReadRuleClue(Interactable->GetClueRuleRow())`（L353）；仅当 `Interactable->GetClueRuleRow() == FName(TEXT("G1-H"))` 时追加 `RuleSubsystem->NotifyG1HFound()`（L356–357）。非 G1-H 线索不触发 `NotifyG1HFound`。
- Shrine 分支（L364–370）：保留 `PrologueSubsystem->NotifyShrineEntered()`，并调用 `RuleSubsystem->ClearAllMarksAtShrine()`（L368）。`ClearAllMarksAtShrine`（`XunRuleSubsystem.cpp` L147）只清除未爆暗记和对应 Timer，不动已收录规则 `CollectedRuleRowNames` 和已激活的 `bR1PenaltyActive`。
- G1-H 运行期收录：`UXunRuleSubsystem::NotifyG1HFound()`（`XunRuleSubsystem.cpp` L492，`bool` 返回，内部调用 `CollectRule("G1-H")`），G1-H 在 `rules_ch1.csv` 中 `bHiddenRule=True, bEnforceable=False`，只收录记录、不参与判罚、不产生暗记。

### 2.4 R1-03 到期结算与清理（Q3=A）

- `UXunWineSubsystem` 新增公开接口（Q3=A 授权变更）：
  - 声明：`Source/XunGame/Systems/XunWineSubsystem.h` L81，`UFUNCTION(BlueprintCallable, Category = "Xun|Wine")` `void AddDrunkenness(float Delta);`（L80–81，声明位于非编辑器专用公开区，运行时可用）。
  - 实现：`Source/XunGame/Systems/XunWineSubsystem.cpp` L377，内部 `EnsureDefaults()`，将当前醉意加上 `Delta` 后 `FMath::Clamp` 在 `[0, GetMaxDrunkenness()]`，调用 `RefreshTier()` 刷新档位并输出 `[XunWine] add drunkenness` 日志。
- `UXunRuleSubsystem` 新增状态与接口（`XunRuleSubsystem.h` / `.cpp`）：
  - `bR1PenaltyActive` 布尔状态，`ClearR1Penalty()`（`.cpp` L254）：仅置 `bR1PenaltyActive = false`，不动已收录规则和暗记数组。
  - 公开 Getter（`.cpp` L260–278）：`IsR1PenaltyActive()`（L260）、`GetDamageTakenMultiplier()`（L265，激活时 1.2 否则 1.0）、`IsR1ScreenGreyActive()`（L270，激活时 true）、`GetScreenGreyFactor()`（L275，激活时 1.0 否则 0.0）。
  - 到期结算 `ApplyRetributionEffect(FName RuleRowName)`（私有，`.cpp` L299）：接入 `HandleRetributionTimer` 到期路径，当规则行为 `R1-03` 时调用 `WineSubsystem->AddDrunkenness(15.0f)` 实际增加醉意 +15，并置 `bR1PenaltyActive = true` 使受伤倍率与变灰 Getter 生效。原有判罚暗记触发逻辑保持不变。
  - 玩家受伤乘算：`XunPlayerCharacter.cpp` `ApplyPlayerDamage` L1356–1372，L1361–1362 `DamageMultiplier = RuleSubsystem->GetDamageTakenMultiplier()`、`FinalDamage = Amount * DamageMultiplier`。因为格挡分支在 L1300 先把伤害乘过格挡系数再传入本函数，所以 R1 受伤 ×1.2 严格叠在格挡减伤之后（Q3=A）。非格挡/破防路径同样在本函数乘算，保持一致。
  - 画面变灰口径：本轮仅交付 `IsR1ScreenGreyActive()` / `GetScreenGreyFactor()` 两个 Getter 供表现层消费，未修改任何 HUD 或后处理材质，未做实机画面变灰视觉验证。
  - 全量清理：`ResetAll()`（`.cpp` L244–252）调用 `ClearR1Penalty()` 清空 R1 惩罚，并清理暗记、Timer 与已收录规则 `CollectedRuleRowNames.Reset()` 等；`Deinitialize()`（`.cpp` L26 起）同步清理运行期计时器与 R1 惩罚态，避免子系统生命周期结束时残留状态。

### 2.5 `XunTrainingDummy.cpp` 单文件编译缺口修复

- `Source/XunGame/Combat/XunTrainingDummy.cpp` L10 补充 `#include "Engine/StaticMesh.h"`（其余业务逻辑零改动，仅另加第 1 行模块注释）。
- 通过 `Build.bat` 加 `-SingleFile=<绝对路径>\Source\XunGame\Combat\XunTrainingDummy.cpp` 做单文件独立编译验证，并做了临时移除 include 的反向对照（用 `try/finally` 恢复原始字节，核对 `restored_hash_match=True`）：
  - 反向对照（临时移除 include）：UBT 仅执行 `[1/1] Compile [x64] XunTrainingDummy.cpp`（无全模块 Link），报 `error C2664`（`ConstructorHelpers.h(88,4)`，`TObjectPtr<UStaticMesh>` 无法转 `UObject*`），结果 `Result: Failed (OtherCompilationError)`，exit code = 6。证明 C2664 根因确为缺少该头文件。
  - 正式修复后单文件编译：`[1/1] Compile [x64] XunTrainingDummy.cpp` 通过，`Result: Succeeded`，exit code = 0，耗时 6.81s。

## 3. 编译、导表与运行期探针验证证据

### 3.1 单文件独立编译日志原文

实际存在的完整控制台输出日志路径：
- `D:\XunProject\Saved\Logs\build_m5_kimi_r5_single_stdout.log`（存在，`Result: Succeeded`，exit=0）

该文件尾部原文（纯英文与结果行原样摘录；MSVC 中文诊断经控制台编码转换在日志文件中出现乱码，仅如实摘录无乱码行）：

```text
[Adaptive Build] Excluded from XunGame unity file: XunPlayerCharacter.cpp, XunTrainingDummy.cpp, XunRuleSubsystem.cpp, XunWineSubsystem.cpp, XunCombatHUD.cpp
[1/1] Compile [x64] XunTrainingDummy.cpp
Total time in Unreal Build Accelerator local executor: 6.81 seconds
Result: Succeeded
```

缺头文件反向对照原始控制台日志（真实存在于 `Saved/Logs/`）：
- `D:\XunProject\Saved\Logs\build_m5_kimi_r5_single_missing_include_stdout.log`（exit code = 6）

其中英文与位置行原文：

```text
[1/1] Compile [x64] XunTrainingDummy.cpp
...ConstructorHelpers.h(88,4): error C2664: ...TObjectPtr<UStaticMesh>...UObject *...
...XunTrainingDummy.cpp(22,56): note: ...ConstructorHelpers::FObjectFinder<UStaticMesh>...
Total time in Unreal Build Accelerator local executor: 5.19 seconds
Result: Failed (OtherCompilationError)
```

注：MSVC 输出的中文部分在日志文件内为多重编码产生的乱码字符，上文中文括号内说明为根据乱码处 `TObjectPtr<UStaticMesh>`、`UObject *` 和 `C2664` 错误号做的含义标注，`...` 处表示日志中乱码诊断字符略去；`[1/1]`、`C2664`、括号位置、`Result: Failed (OtherCompilationError)` 均为日志原始 ASCII 字段。

### 3.2 整包编译 `Result: Succeeded` 原文与日志路径

执行命令（引擎目录用 `<UE>` 代指，未在本文锁定具体小版本号路径）：

```text
<UE>\Engine\Build\BatchFiles\Build.bat XunProjectEditor Win64 Development -Project=D:\XunProject\XunProject.uproject -WaitMutex -NoHotReloadFromIDE -Abslog=D:\XunProject\Saved\Logs\build_m5_kimi_r5_full.log
```

说明：UBT 不识别 `-Abslog`（该参数属于编辑器进程日志参数），因此 `Saved\Logs\build_m5_kimi_r5_full.log` 未生成文件；UBT 自身日志写入其默认路径，同时完整控制台输出已被重定向保存在项目 `Saved\Logs` 下。以下两个路径均为本次整包编译的真实日志文件，均含 `Result: Succeeded`：

1. `D:\XunProject\Saved\Logs\build_m5_kimi_r5_full_stdout.log`（项目内完整 stdout 日志，exit code = 0）
2. `C:\Users\A1366\AppData\Local\UnrealBuildTool\Log.txt`（UBT 默认日志，首行 Command line 即上述整包编译命令，L99 为 `Result: Succeeded`）

`D:\XunProject\Saved\Logs\build_m5_kimi_r5_full_stdout.log` 原文：

```text
[Adaptive Build] Excluded from XunGame unity file: XunPlayerCharacter.cpp, XunTrainingDummy.cpp, XunRuleSubsystem.cpp, XunWineSubsystem.cpp, XunCombatHUD.cpp
[1/9] Compile [x64] Module.XunGame.cpp
[2/9] Compile [x64] XunCombatHUD.cpp
[3/9] Compile [x64] XunPlayerCharacter.cpp
[4/9] Compile [x64] XunRuleSubsystem.cpp
[5/9] Compile [x64] XunTrainingDummy.cpp
[6/9] Compile [x64] XunWineSubsystem.cpp
[7/9] Link [x64] UnrealEditor-XunGame.lib
[8/9] Link [x64] UnrealEditor-XunGame.dll
[9/9] WriteMetadata XunProjectEditor.target [NoUba]
Total time in Unreal Build Accelerator local executor: 30.18 seconds
Result: Succeeded
```

注：第 2 行 `XunCombatHUD.cpp` 是 Hy 留在工作区的未提交改动（原样保留），整包编译包含它一并链接通过。编译后未再修改任何 C++ 代码。

### 3.3 运行期探针结果（真实游戏循环，`L_Ch01_Prologue`）

- 运行方式：`UnrealEditor-Cmd.exe <项目>.uproject /Game/L_Ch01_Prologue -game -nullrhi -nosound -unattended -nosplash -ExecCmds="py <探针脚本>" -Abslog=...`。
- 探针脚本：`Saved/Temp/kimi_m5_r5/kimi_runtime_probe.py`（gitignored，不进版本库；0 行 `#` 注释、0 docstring）。
- 结果文件（均真实存在，同一批次）：
  - JSON 明细：`D:\XunProject\Saved\Logs\kimi_runtime_probe.json`
  - UE 原生日志（含 30 行 `KIMI_CASE` 与总计行）：`D:\XunProject\Saved\Logs\kimi_runtime_probe.log`（文件内 UE 时间戳为 UTC，`06.22.10` 对应本地 UTC+8 `14:22:10`，与 JSON 写入时间一致）
- 进程退出：通过 `unreal.SystemLibrary.quit_editor()` 自然退出，进程 exit code = 0，无残留进程。探针只在内存中临时修改交互组件测试属性与瞬移玩家，未调用任何资产/关卡保存，磁盘 `.umap`、CSV 零改动（SHA-256 验证一致）。
- 最终 `KIMI_PROBE_TOTAL` 原文（`kimi_runtime_probe.log` 末行）：

```text
LogPython: KIMI_PROBE_TOTAL pass=30 fail=0
```

30 项断言全部 PASS（数值均为探针实测输出）：

| # | 断言名 | 实测关键数据 | 结果 |
|---|---|---|---|
| 1 | prologue_bound_block_allowed | 角色状态设为 Bound 后 `IsBlockAllowed` 通过 | PASS |
| 2 | block_start_works | `HandleBlockStart` 后 `bBlocking=True` | PASS |
| 3 | scale_at_0s_is_0.25 | 按住 0s `GetCurrentBlockDamageScale()=0.25000`（0s 处于既有 0.18s 弹刀窗内，口径见 4.1） | PASS |
| 4 | scale_and_damage_at_0.2s | `scale=0.30000`，100 伤害实扣血 `30.000` | PASS |
| 5 | scale_and_damage_at_1.0s | `scale=0.50000`，100 伤害实扣血 `50.000` | PASS |
| 6 | scale_and_damage_before_2.0s | 按住 1.99s 仍 `blocking=True`，`scale=0.74750`，实扣血 `74.750` | PASS |
| 7 | timeout_forces_block_stop | 步进到 2.01s 触发超时后 `blocking=False` | PASS |
| 8 | timeout_sets_1.0s_cooldown | 超时后 `cooldown=1.00000` | PASS |
| 9 | cooldown_blocks_reblock | 冷却 1.0s 时按格挡 `blocking=False` | PASS |
| 10 | cooldown_receives_full_damage | 冷却中受击 100 掉血 `100.000`（格挡未生效） | PASS |
| 11 | cooldown_does_not_lock_move_or_dodge | 冷却中 `dodge_allowed=True`、`jump_allowed=True`、`max_walk_speed=220.00`（当前关卡基础移速值，未被冷却削减） | PASS |
| 12 | cooldown_halfway_still_blocks_start | 冷却剩 0.5s 时按格挡仍被拒（`blocking=False`） | PASS |
| 13 | cooldown_expires_restores_block | 冷却消耗共 1.1s 后 `cd=0` 且可重新格挡（`blocking=True`） | PASS |
| 14 | manual_release_no_cooldown | 2.0s 内主动松手 `cd_after_release=0`，立即重按格挡成功 | PASS |
| 15 | canceled_binding_to_handle_block_stop | 源码 L167 `ETriggerEvent::Canceled` 绑定 `HandleBlockStop` 存在 | PASS |
| 16 | canceled_entry_no_cooldown | 触发 `HandleBlockStop`（Canceled 入口函数）后 `cd=0`、立即重按成功 | PASS |
| 17 | clue_non_g1h_keeps_read_clue_no_hidden | `TryInteract` Clue=`R1-01` 返回 true，`ReadRuleClue` 生效证据为 True（`PendingClueRows` 含 `R1-01`），`G1-H` 未被收录 | PASS |
| 18 | clue_g1h_triggers_notify_g1h_found | `TryInteract` Clue=`G1-H` 返回 true，`HasRule("G1-H")=True`（`NotifyG1HFound` 生效），暗记增量 `marks_delta=0`；UE 日志同步有 `[XunRule] hidden rule found row=G1-H enforceable=false` | PASS |
| 19 | r1_own_wine_ignored | 喝自己的酒 `OwnWine` 返回 false，无暗记 | PASS |
| 20 | r1_village_food_registers_mark | 村中食物/饮水类 `LeesPoolWater` 登记暗记成功，`has_mark=True` | PASS |
| 21 | r1_timer_due_applies_drunk_15 | `RegisterViolation("R1-03", 0.25)` 真实 Timer 到期后惩罚激活，`drunk` 从 `0.0000` 到 `15.0000`，增量精确 `15.0000` | PASS |
| 22 | r1_getters_damage_and_grey | `damage_mult=1.200`、`grey_active=True`、`grey_factor=1.00` | PASS |
| 23 | r1_damage_multiplier_applies_on_unblocked_hit | 非格挡受击 100 实际掉血 `120.000` | PASS |
| 24 | r1_damage_multiplier_stacks_after_block_scale | 格挡按住 1.0s（系数 0.5）受击 100 掉血 `60.000`（100 × 0.5 × 1.2） | PASS |
| 25 | shrine_clears_unexploded_marks | 有 1 条未爆暗记时 `TryInteract` Shrine 返回 true，暗记 `1 -> 0` | PASS |
| 26 | shrine_keeps_collected_rules | Shrine 后已收录规则 `G1-H` 仍保留（`HasRule=True`） | PASS |
| 27 | shrine_keeps_applied_r1_penalty | Shrine 后已结算激活的 R1 惩罚仍 `r1_penalty_active=True`（不误清已生效惩罚） | PASS |
| 28 | reset_all_clears_r1_and_state | `ResetAll()` 后 `r1_active=False`、倍率 `1.00`、变灰 `False`、暗记数 `0`、收录数 `0` | PASS |
| 29 | handle_retry_callee_clear_r1_keeps_collected | 在 R1 激活、收录 `R1-01`+`G1-H`（共 2 条）下实调 `ClearR1Penalty()`：`r1_active` 变 False，`R1-01` 与 `G1-H` 保留，`count` 2→2 不变（口径见 4.2） | PASS |
| 30 | handle_retry_body_source_exact | 精确提取 `HandleRetryInput` L672–696 完整函数体（长度 701 字符），含清冷却、`bBlocking=false`、`ClearR1Penalty()`，无全量重置调用（口径见 4.2） | PASS |

## 4. 探针验证口径与边界（如实披露，未伪装为端到端已实机确认）

### 4.1 `0s` 减伤系数与弹刀窗口口径

代码保留了既有 `combat_moves_config.csv` Block 行的 `ParryWindowSeconds=0.18`：按住格挡后 0~0.18s 内受到攻击会优先走 `IsInParryWindow()` 弹刀分支（免伤），不会进入格挡减伤扣血分支。因此：
- `0s` 处验证的是 `GetCurrentBlockDamageScale()` 返回值精确为 `0.25`（插值起点，来自 `combat_moves_config.csv`）。
- 实际掉血验证从弹刀窗口外的 `0.2s` 开始（0.2s 系数 0.30、1s 系数 0.50、1.99s 系数 0.7475，全部实扣血核对通过），另加 `1.0s` 系数乘 R1 ×1.2 的叠乘验证（实扣血 60）。

### 4.2 `HandleRetryInput` 验证口径（`handle_retry_direct_via_input=False`）

`HandleRetryInput` 声明为非 UFUNCTION 成员函数（`void HandleRetryInput(const FInputActionValue&)`，`XunPlayerCharacter.cpp` L672），Python 无法直接按函数名调用其本体。
探针尝试了 `EnhancedInputLocalPlayerSubsystem.InjectInputForAction` 注入 `IA_Retry`（`InputActionValue(1.0)`，注入 API 调用本身成功返回，`retry_injected=True`），但在无窗口 `-game -nullrhi` 环境下注入值未分发到 Pawn 的 `Started` 回调（0.4s 等待窗口内冷却未变化，记 `handle_retry_direct_via_input=False`）。
因此采用两项真实证据核验其清理范围：
1. 运行期子接口实测（断言 #29）：在同时存在冷却 1.0s、激活 R1 惩罚、已收录规则 `R1-01` 与 `G1-H`（共 2 条）的状态下，直接调用 `HandleRetryInput` 内部唯一的规则清理调用 `ClearR1Penalty()`，确认它只清除 R1 惩罚而不清已收录规则（收录数 2→2）。冷却清零本身由函数体内无分支赋值 `BlockCooldownLeft = 0.0f;` 保证。
2. 精确函数体源码核验（断言 #30）：按函数签名 `void AXunPlayerCharacter::HandleRetryInput(const FInputActionValue&)` 定位并做花括号配对截取完整函数体（非空长度 701 字符，避免空串误通过），断言包含 `BlockCooldownLeft = 0.0f;`、`bBlocking = false;`、`ClearR1Penalty()` 且不包含 `ResetAll(`、`ClearAllMarksAtShrine(`、`ClearRule`。

待 PIE 实机复核补充项：在编辑器 PIE 中实际按 R 键，确认键位绑定触发 `HandleRetryInput` 时格挡冷却清零、R1 惩罚清除，且 GameInstance 级子系统里的已收录规则按预期保留（注：源码 L694 随后执行 `OpenLevel` 重开本关）。

### 4.3 E17 交互实体与 `interact_points_prologue.csv` 配置（待确认，未改动）

- `rules_ch1.csv` 中 `G1-H` 的触发描述为「刻在E17祠堂香炉底（香灰下），不参与判罚（bEnforceable = false）」。
- 当前 `interact_points_prologue.csv` 共 5 行（`IP_NoticeBoard`、`IP_OldTree`、`IP_FieldDummyA`、`IP_ZaojiPool`、`IP_ShrineApproach`），其中没有任何一行 `ClueRuleRow=G1-H`。序章现有 Clue 点（如 `IP_NoticeBoard`）配的是 `R1-01`。
- 按补充约束 2，本轮未修改 `interact_points_prologue.csv` 和任何 `.umap`。交接单将「E17 关卡交互实体配置（新增/绑定 `ClueRuleRow=G1-H` 的交互点并确认所属关卡地图）」列为**待确认项**，由作者确认后再配置。
- 运行期验证方式说明：在 `L_Ch01_Prologue` 已存在的 5 个交互组件（`XunInteractableComponent`）上临时改内存属性做隔离测试（其它 4 个临时设半径/允许后置标记隔离，测后恢复原值并恢复玩家坐标，进程退出未保存地图）。其中：
  - 非 G1-H Clue 测试：`ClueRuleRow` 临时设 `R1-01`，`TryInteract()` 真实走 C++ Clue 分支，读 `GetPendingClueRows()`（当时 `PrologueSubsystem` 状态为 `Unbound`）确认收到 `R1-01`，证明 `ReadRuleClue` 保留且未被误删；同时 `G1-H` 未收录。
  - G1-H 测试：同一交互组件 `ClueRuleRow` 临时设 `G1-H`，`TryInteract()` 真实走 C++ Clue 分支，`HasRule("G1-H")` 变为 True 且 `marks_delta=0`，完整走通了 `TryInteract` 内的 `ClueRuleRow == "G1-H"` 分支调用链与 `NotifyG1HFound()`。
  - Shrine 测试：交互组件 `InteractKind` 临时设为 Shrine，`TryInteract()` 真实走 C++ Shrine 分支验证了清暗记、保留已收录规则与已生效惩罚。E17 正式关卡的交互实体摆放与地图触发仍需作者实机确认。

### 4.4 画面变灰与表现层边界

`IsR1ScreenGreyActive()` / `GetScreenGreyFactor()` 已通过运行期 Getter 断言（激活时 `True` / `1.00`），但本轮角色锁定严禁修改 HUD 绘制排版，故未把灰屏画到屏幕上。画面变灰的实际视觉效果属于待表现层接入项，本文不做画面效果宣称。

## 5. 注释规范检查输出

对 8 个改动的 C++ 文件逐行扫描 `//` 与 `/*`（`//` 计数包含行内任意位置出现）：

```text
Source/XunGame/Core/XunTypes.h: lines=992 L1_module_ok=True //_count=1 /*_count=0 L1=[// 模块：核心数据表行结构定义]
Source/XunGame/Character/XunPlayerCharacter.h: lines=386 L1_module_ok=True //_count=1 /*_count=0 L1=[// 模块：玩家角色移动与战斗控制]
Source/XunGame/Character/XunPlayerCharacter.cpp: lines=1536 L1_module_ok=True //_count=1 /*_count=0 L1=[// 模块：玩家角色移动与战斗控制]
Source/XunGame/Systems/XunRuleSubsystem.h: lines=191 L1_module_ok=True //_count=1 /*_count=0 L1=[// 模块：规则暗记与判罚子系统]
Source/XunGame/Systems/XunRuleSubsystem.cpp: lines=509 L1_module_ok=True //_count=1 /*_count=0 L1=[// 模块：规则暗记与判罚子系统]
Source/XunGame/Systems/XunWineSubsystem.h: lines=127 L1_module_ok=True //_count=1 /*_count=0 L1=[// 模块：酒与醉意子系统]
Source/XunGame/Systems/XunWineSubsystem.cpp: lines=392 L1_module_ok=True //_count=1 /*_count=0 L1=[// 模块：酒与醉意子系统]
Source/XunGame/Combat/XunTrainingDummy.cpp: lines=246 L1_module_ok=True //_count=1 /*_count=0 L1=[// 模块：训练假人]
probe_py (kimi_runtime_probe.py): hash_comment_lines=0 triple_single=0 triple_double=0
```

结论：8 个 C++ 文件均恰有且仅有第 1 行 1 行 `// 模块：...` 职责注释，普通/行内/块注释计数均为 0（无 docstring 概念），符合 Kimi 注释规范。

## 6. 保护文件 SHA-256 核验

基线：开工时记录 `Saved/Temp/kimi_m5_r5/protected_sha_before.json`（105 个文件的工作区实际字节 SHA-256，包含 `BP_*`、`ABP_*`、`AM_*`、`IMC_*`、非 DT 的 IK 资产、所有 `.umap`、`Content/Data/` 下其它数据表，以及 Hy 未提交的工作区版本 `IKRT_MixamoToManny.uasset`、8 条重定向 `AM_*.uasset` 和 `Source/XunGame/UI/XunCombatHUD.h/.cpp`）。

核验结果：
- 105 个基线保护文件逐一重算 SHA-256 并比对：`protected_checked=105`，**`mismatches_count=0`**（零缺失、零变化，Hy 未提交资产的工作区哈希与开工时完全一致）。
- 本轮授权/任务要求的数据表与代码哈希变化（明确单列，不混入保护文件零变化结论）：

| 文件 | 变更性质 | 变更前 SHA-256 | 当前 SHA-256 |
|---|---|---|---|
| `Content/Data/DT_MovementCombat.uasset` | Q1=A 授权重导（仅此一张表） | `9A53C4670D4EABEFE690DCABC64A679D52A4719DA43C8F7DDC2F9DF291B111A2` | `CCE02B1E919FE4BD044350655099306CD8970F36CA2538CC32C989CA85CB972A` |
| `Source/XunGame/Systems/XunWineSubsystem.h` | Q3=A 授权新增 `AddDrunkenness`（另按注释规范清注释） | `ABD059DF5C1B185C72235939431E33F95308B4A67F6713B55045C02E0D3BA491`（HEAD 原始 blob 字节） | `67E885CE2DE9A9B6EDC2EDCB8CCF3E33E276B79D34AADE5D862A3BA64B6473C6` |
| `Source/XunGame/Systems/XunWineSubsystem.cpp` | Q3=A 授权新增 `AddDrunkenness`（另按注释规范清注释） | `4BC3AB309CD3DF31B218D7CD1BEB119FA994051880D1BF16A2D07CFC70111223`（HEAD 原始 blob 字节） | `D69E75F77A0B52B9B6A72D19A2E7F6DD322AB289556216F90798C42074B48041` |

- 跨角色保护说明：`XunWineSubsystem.h/.cpp` 虽在 Hy §9.6 保护清单中出现过，但本轮经作者 Q3=A 明确授权新增公开接口（上表已列出哈希变化来源），并非未经授权篡改；`XunRuleSubsystem.h/.cpp` 与 `XunPlayerCharacter.h/.cpp` 属于本轮 Kimi 任务直接指定修改的核心文件。`XunCombatHUD.cpp`、`IKRT_*`、`AM_*`、`BP_PlayerCharacter.uasset` 等表现层资产全部保持 Hy 当前工作区哈希不变，无任何 Kimi 侧写入。

## 7. 作者 PIE 实机复核建议清单（全部待实机确认）

以下项目当前状态均为「待作者 PIE 实机复核」：
1. 限时格挡手感：按住格挡观察减伤从 0.25（0.18s 弹刀窗后）线性升到 0.75，满 2.0s 强制退出并进入 1.0s 冷却，冷却期间可按方向键移动、跳跃、闪避但不能重新格挡；2.0s 内主动松开或手柄/键盘按键松开触发 `Canceled` 后无冷却可立即重按。
2. 键盘 R 重开链路：在触发格挡冷却和 R1-03 惩罚后按 R，确认格挡冷却清零、R1 受伤倍率/变灰标志清除，已收录规则在重开本关后仍保留（`OpenLevel` 前后 `UXunRuleSubsystem` 状态）。
3. E17 交互实体配置：确认是否在 E17 对应关卡放置 `ClueRuleRow=G1-H` 的交互点（及是否同步补充 `interact_points_prologue.csv` 或对应章节表），目前 CSV 和地图均未改，E17 实机找 G1-H 尚缺关卡实体入口。
4. R1-03 画面变灰表现：核心侧 Getter 已就绪，需后续表现层/HUD 读取 `IsR1ScreenGreyActive()` 或 `GetScreenGreyFactor()` 接入屏幕灰化后再做画面实机确认。
5. 与 Hy 改动的联调：本分支整包编译包含了 Hy 工作区的 `XunCombatHUD.cpp` 与重定向动画资产编译，建议在作者实机复核时一并确认 Hy 的动画/排版改动与本次核心补丁无相互干扰，合并顺序由作者统一安排。

