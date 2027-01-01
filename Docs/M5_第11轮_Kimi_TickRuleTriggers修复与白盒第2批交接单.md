# M5 第 11 轮 Kimi 交接单：TickRuleTriggers 切关修复与白盒第 2 批

- 角色：Kimi（核心 C++ 与规则/白盒逻辑）
- 状态：待作者 PIE 实机复核
- 引擎目录记法：`<UE>`（不锁 UE 小版本号）
- 分支：`feat/kimi-rule-timer-and-ch1-b2`
- 基线：`main @ 783fed00525b6fad172a11b4732f4c3b048e8ce5`（短哈希 `783fed0`）
- 提交边界：仅本地 1 次白名单提交；不合并 main、不 push、不动 `.workbuddy/`
- 提交前说明：摸底计划白名单含 7 个代码路径，其中 `Source/XunGame/Systems/XunCh1RuleTestDirector.h` 实测零改动（0 diff，标签段与声明均无需变更），故本次提交实际为 **6 个有改动的代码文件 + 本交接单 = 7 个文件**，未超出白名单。

## 1. 根因与最小修复方案

### 1.1 OpenLevel 后 TickRuleTriggers 失效根因（基线 `783fed0` 实测行号）
- `Source/XunGame/Systems/XunRuleSubsystem.cpp` 基线 `Initialize`（L15–24）只在 `UGameInstanceSubsystem` 初始化时取一次 `GetGameWorld()` 的 `FTimerManager`，挂 0.1s 循环定时器 `RuleTriggerTickHandle`（L21–22），回调 `TickRuleTriggers`（L476–490，驱动第二月 `SecondMoonElapsed` 累计并在宽限期结束后 `TryRegisterRuleTrigger("R1-04")`）。
- 基线 `RegisterViolation`（L83–84）把一次性暗记定时器也挂在当时 `GetGameWorld()` 的 `FTimerManager` 上。
- `UXunRuleSubsystem` 是 `UGameInstanceSubsystem`，`OpenLevel` 切关卡时**子系统本体不销毁、不重新 Initialize**，但旧 `UWorld` 被销毁，其 `FTimerManager` 连同所有定时器一并销毁；新 `UWorld` 拥有全新的 `FTimerManager`。
- 结果：切到新地图后没有任何代码在新世界 `FTimerManager` 上重挂 0.1s 循环，也没有重挂未到期暗记；旧 `RuleTriggerTickHandle` / `ActiveMarkTimers` 在新世界 `TimerManager` 中不存在（`GetTimerRemaining` 返回 -1），导致 `TickRuleTriggers` 停摆、R1-04 宽限倒计时不走、未爆暗记不触发。

### 1.2 同源重绑与精确配对实现（Q2 = A）
- 在 `Initialize`（现 L16）通过 `FCoreUObjectDelegates::PreLoadMap.AddUObject` 与 `FCoreUObjectDelegates::PostLoadMapWithWorld.AddUObject` 注册并保存 `PreLoadMapHandle` / `PostLoadMapHandle`；`Deinitialize`（现 L28）先 `Remove` 两个委托并重置句柄，再 `ClearBoundWorldTimers()`，最后 `Super::Deinitialize()`。
- `HandlePreLoadMap`（现 L55）：仅当 `TimerBindingWorld` 有效、等于 `GetGameWorld()` 且 `IsGameWorld()` 时，按 `ActiveMarks` 顺序用 `GetTimerWorld()->GetTimerManager().GetTimerRemaining` 快照剩余秒数到 `PreLoadMarkRemainingSeconds`，置 `bPreLoadInProgress = true`，并在旧世界 `TimerManager` 上清理 `RuleTriggerTickHandle` 与 `ActiveMarkTimers`（**不清 `ActiveMarks` 数据本体**）。
- `HandlePostLoadMapWithWorld`（现 L78）：过滤非空 `LoadedWorld`、`LoadedWorld->IsGameWorld()`，且 `LoadedWorld->GetGameInstance() == GetGameInstance()`（或等于 `GetGameWorld()`）后调用 `RebindWorldTimers(LoadedWorld)`；若回调收到 `LoadedWorld == nullptr`（加载失败路径），对 `GetGameWorld()` 调 `RebindWorldTimers` 兜底。
- `RebindWorldTimers(UWorld* NewWorld)`（现 L97）幂等：
  - 重算每项暗记剩余时间：优先用 preload 快照 `PreLoadMarkRemainingSeconds`，否则尝试旧 `TimerBindingWorld` 的 `GetTimerRemaining`，负值回退 `Mark.DelaySeconds`；保持 `bHalved` 状态不被二次减半。
  - 先 `ClearBoundWorldTimers()`（在 `TimerBindingWorld` 记录的原绑定世界清理旧句柄），再在新世界 `NewWorld->GetTimerManager()` 上按剩余时间重建全部一次性暗记定时器，并重挂 0.1s 循环 `RuleTriggerTickHandle`。
  - 每次重建为每个暗记分配新序号 `Serial = ++NextMarkSerial` 作为 `FTimerDelegate::CreateUObject` 值参数传入 `HandleRetributionTimer(int32 MarkSerial)`，同步重建等长平行的 `ActiveMarkTimers` 与 `ActiveMarkSerials`，更新 `TimerBindingWorld = NewWorld`，清空 preload 缓存并复位 `bPreLoadInProgress`。
  - `bSecondMoonActive` / `SecondMoonElapsed` 随子系统跨关保留，重绑后第二月倒计时在新世界继续按原进度走。
- 句柄归属统一：`GetTimerWorld()`（现 L171）返回 `TimerBindingWorld.Get()`（为空回退 `GetGameWorld()`）；`GetRemainingDelaySeconds`、`ClearAllMarksAtShrine`、`SetRecoveryTwoDelayHalving`、`RegisterViolation`、`ClearBoundWorldTimers` 均改用 `GetTimerWorld()` 操作句柄，杜绝拿新世界 `TimerManager` 清旧句柄。
- 消除同名暗记删错：`HandleRetributionTimer(int32 MarkSerial)`（现 L433）用 `ActiveMarkSerials.IndexOfByKey(MarkSerial)` 精确定位本次定时器对应的平行下标 `MarkIndex`，对 `ActiveMarks` / `ActiveMarkTimers` / `ActiveMarkSerials` 同步 `RemoveAt(MarkIndex)`（回调内不再额外调用 `TimerManager.ClearTimer` 误伤顺移项），再执行 `ApplyRetributionEffect` 与 `OnRetributionDue.Broadcast`。同名两条 `R1-03` 各自配对触发一次；`SetRecoveryTwoDelayHalving` 重绑时同样分配新 `Serial` 并同步平行数组。

## 2. 第一章白盒第 2 批最小正式逻辑接口（Q3 = A + A1）

### 2.1 昼夜与判夜收口进 UXunRuleSubsystem
- 新增公开 UFUNCTION（`XunRuleSubsystem.h`）：
  - `void SetNighttime(bool bNight)` / `bool IsNighttime() const`（内部字段 `bRuleNighttime`，默认 `false`；切白天时调用 `NotifyVillagerFollowStopped()` 清跟走累计并调 `NotifyPlayerEnteredShelter()` 置檐内状态）。
  - `void SetPlayerInShelter(bool bInShelter)` / `bool IsPlayerInShelter() const`（无日志 setter，供每帧状态同步不刷屏）。
  - `void ResetRuleTriggerStates()`（公开包装既有私有 `ResetTriggerStates()`）。
- `NotifyNameCalledAndAnsweredAtNight()`（现 L610）与 `NotifyPlayerLeftShelterAtNight(int32)`（现 L560）内部增加 `!bRuleNighttime` 直接返回 `false` 的判夜门控，白天直接调用子系统接口也不会误触 R1-02。
- 未强加 `IsInGhostDomain()` 门控：全工程当前无业务设置 `GhostDomainRowName`，强加会把正式触发全部拦死（记入已知边界）。
- `XunPlayerCharacter.cpp`：
  - `TryInteract` 的 `FieldDummyGate` 分支改为 `RuleSubsystem->NotifyPuppetDialogueCompleted(RuleSubsystem->IsNighttime())`，不再读导演的 `Director->IsNight()`（现 L401）；删除 `TryInteract` 内不再使用的局部变量 `DataSubsystem`（文件其余位置仍正常使用 `DataSubsystem` 与 `#include "Core/XunDataSubsystem.h"`）。
  - `TryInteract` 的 `AffairAnchor` 分支简化为 `if (GhostSubsystem) { GhostSubsystem->InteractGhostRolePoint(Interactable->GetInteractPointId()); }`（现 L417–422），移除写死 `Ghost_Ch1_SwapFace` 的本地查表与 `Director->MarkTrueAnchor` 调用。
- `XunCh1RuleTestDirector.cpp` 薄对接（标签代码段 `CollectPointLabelTargets` 起完全未动）：
  - `SetNight` 改为调用 `RuleSubsystem->SetNighttime(bNight)` 统一规则昼夜状态。
  - `TickNightShelterSteps` 在檐内分支调 `SetPlayerInShelter(true)`，首次记录出檐坐标分支调 `SetPlayerInShelter(false)`。
  - `TEST_CallName` 开关改为判 `RuleSubsystem->IsNighttime()`。

### 2.2 E14 真锚点 / 三事 / 忌讳独立入口收口进 UXunGhostSubsystem
- 新增公开 UFUNCTION（`XunGhostSubsystem.h`）：
  - `bool InteractGhostRolePoint(FName PointId)`
  - `bool RecordTrueAnchorPoint(FName PointId)`（纯记录 setter，供导演 `MarkTrueAnchor` 转发，不推进 Affair）
  - `FName GetRecordedTrueAnchorPointId() const`
  - `void ResetRecordedTrueAnchor()`
  - `bool NotifyTabooPointTriggered(FName PointId)`
- 新增私有 `FindGhostRowForPoint(FName PointId, FName& OutRowName, FGhostRow& OutRow) const`：匹配 `TrueAnchorPointId` 或 `Affair1/2/3PointId`（不匹配 `TabooPointId`）；优先当前激活行 `ActiveGhostRowName`（若该行含该点），否则遍历 `UXunDataSubsystem::GetRowNames(UXunDataSubsystem::TableKeyGhosts)` 查表，不写死 `Ghost_Ch1_SwapFace`。
- `InteractGhostRolePoint` 行为：
  - 点位等于该行 `TrueAnchorPointId` 时即使未领行当也记录真锚点（写 `RecordedTrueAnchorPointId`，返回 `true`）。
  - 仅当行已激活且 `RowName == ActiveGhostRowName` 时，按 `Affair1/2/3PointId` 调 `CompleteAffair(0/1/2)`。
  - 普通交互**绝不调用忌讳入口**：E15 同时为 `Affair2PointId` 与 `TabooPointId`，普通 `InteractGhostRolePoint("E15")` 只完成 Affair2、复苏不变、真锚点保留，不触发忌讳。
- `NotifyTabooPointTriggered` 行为：仅在 `bHasActiveGhostRow && !bWakenActive && !PointId.IsNone() && PointId == ActiveGhostRow.TabooPointId` 时调用 `ApplyTabooViolation()` 并返回 `true`，其余情况返回 `false` 不改状态。
- `RecordedTrueAnchorPointId` 标 `UPROPERTY(Transient)`，在 `ResetAll()` 中清为 `NAME_None`。
- 导演 `.cpp` 桥接：`MarkTrueAnchor` 同步调 `GhostSubsystem->RecordTrueAnchorPoint`；`GetTrueAnchorPointId` 优先返回 `GhostSubsystem->GetRecordedTrueAnchorPointId()`（非 None 时），否则回退本地 `TrueAnchorPointId`；`ResetDirectorState` 同步 `ResetRecordedTrueAnchor()`，因此普通 F 走 E14 后导演读到的真锚点与子系统保持一致（探针 B 已验证 `dir_anc=E14`）。

### 2.3 E04 bPersistSaveOnShrine 口径（Q3 = A1）
- `XunPlayerCharacter.h` 未改，`bPersistSaveOnShrine` 默认值保持 `false`；Shrine 分支逻辑与 `UXunSaveGame` 结构均未改动。
- 探针 B 实测：实例默认 `false` 时交互祠堂 `DoesAutoSlotExist` 前后均为 `false`；在测试实例上临时置 `true` 后交互生成 `XunAuto` 存档，`LoadFromAutoSlot` 非空、`LoadStateFromAutoSlot` 返回 `true`；测试末尾实例 flag 恢复为 `false`，外层 `.sav` 保护脚本清理测试新增存档并复核哈希。

## 3. 改动文件清单（本次提交 7 个文件）

| 文件 | 状态 | 说明 |
| --- | --- | --- |
| `Source/XunGame/Systems/XunRuleSubsystem.h` | M | 昼夜/檐内/触发复位接口、重绑委托句柄、`TimerBindingWorld`、`ActiveMarkTimers`、`ActiveMarkSerials`、`bRuleNighttime` 等 |
| `Source/XunGame/Systems/XunRuleSubsystem.cpp` | M | PreLoadMap/PostLoadMapWithWorld 同源重绑、序号配对、判夜门控 |
| `Source/XunGame/Systems/XunGhostSubsystem.h` | M | 5 个 Ghost 公开接口、`FindGhostRowForPoint`、`RecordedTrueAnchorPointId`、补首行模块注释 |
| `Source/XunGame/Systems/XunGhostSubsystem.cpp` | M | 上述接口实现与 `ResetAll` 清空真锚点、补首行模块注释 |
| `Source/XunGame/Character/XunPlayerCharacter.cpp` | M | `TryInteract` 中 `FieldDummyGate` 与 `AffairAnchor` 改走子系统正式入口 |
| `Source/XunGame/Systems/XunCh1RuleTestDirector.cpp` | M | `SetNight` / 檐内步数 / `TEST_CallName` / 真锚点桥接改为转发子系统；标签代码零改动 |
| `Docs/M5_第11轮_Kimi_TickRuleTriggers修复与白盒第2批交接单.md` | A | 本交接单 |

白名单内未改动文件：`Source/XunGame/Systems/XunCh1RuleTestDirector.h`（0 diff）。

## 4. 整包编译结果（Target = XunProjectEditor）

- 执行前确认无 `UnrealEditor` / `UnrealEditor-Cmd` / `MSBuild` / `devenv` 残留进程；非 HotReload，整包构建。
- 编译命令（`<UE>` 表示引擎根目录）：
  ```
  & "<UE>\Engine\Build\BatchFiles\Build.bat" XunProjectEditor Win64 Development -Project=D:\XunProject\XunProject.uproject -WaitMutex -NoHotReloadFromIDE
  ```
- 退出码：`0`；后台墙钟耗时 `12.15s`。
- 构建标准输出原文（摘自 `D:\XunProject\Saved\Logs\build_m5_r11_kimi_stdout.log`）：
  ```
  Building XunProjectEditor...
  Total time in Unreal Build Accelerator local executor: 9.62 seconds
  Result: Succeeded
  ```
- 真实日志路径：
  - 构建标准输出：`D:\XunProject\Saved\Logs\build_m5_r11_kimi_stdout.log`
  - 构建标准错误：`D:\XunProject\Saved\Logs\build_m5_r11_kimi_stderr.log`
  - UBT 自身日志：`C:\Users\A1366\AppData\Local\UnrealBuildTool\Log.txt`（LastWriteTime `2027-01-01 17:37:51.764`，与本轮 stdout 日志 `17:37:51.839` 同轮，末尾同为 `Result: Succeeded`）
- 构建过程插曲（如实记录）：首版新增私有成员名 `bNighttime` 与既有公开方法参数 `NotifyPuppetDialogueCompleted(bool bNighttime)` 同名，触发 MSVC C4458（UE 将警告视为错误，退出码 6）。处理：保留公开签名 `NotifyPuppetDialogueCompleted(bool bNighttime)` 不变，将私有成员改名 `bRuleNighttime` 后重编通过（上方即为重编后成功结果）。

## 5. 三组探针结果汇总（UnrealEditor-Cmd `-game -nullrhi`，全部串行运行）

运行方式（`$psi.Arguments` 整串赋值，`Process.Start` + `WaitForExit` + 超时 Kill，外层 `try/finally` 执行 `.sav` 字节备份恢复）：
```
<UE>/Engine/Binaries/Win64/UnrealEditor-Cmd.exe D:\XunProject\XunProject.uproject /Game/L_Test_Ch01_Rules -game -nullrhi -nosound -unattended -nosplash -ExecCmds="py <脚本>" -Abslog=<日志>
```
四个探针进程退出码均为 `0`，对应 `-Abslog` 日志中 `Fatal error` / `Assertion failed` / `Critical error` 匹配计数均为 `0`。

### 5.1 探针 A：OpenLevel 切关定时器存活与暗记跨关迁移
- 汇总原文：`KIMI_R11_A_TOTAL pass=14 fail=0`（墙钟 55.19s）
- 反作弊证明：脚本 `probe_a_timer.py` 全文 `manual_tick_refs=0`，**没有任何一处手动调用 `TickRuleTriggers` / `tick_rule_triggers`**，全部推进来自引擎世界定时器自动回调；计时比率以同一世界窗口内 `GameplayStatics.get_time_seconds` 差值计算，能区分「不走（比率 0）」与「重复绑定（比率约 2）」。
- 逐项结果（结果 JSON：`D:\XunProject\Saved\Temp\kimi_m5_r11\probe_a_timer_result.json`；Unreal 日志：`D:\XunProject\Saved\Logs\probe_m5_r11_a_unreal.log`；脚本：`D:\XunProject\Saved\Temp\kimi_m5_r11\probe_a_timer.py`）：
  - `[PASS] initial_second_moon_raised | ok=True rem0=15.000`
  - `[PASS] loop_alive_before_openlevel | rem_init=15.000 rem_now=13.900`
  - `[PASS] switched_into_L_Test_M2_Movement | world=L_Test_M2_Movement pawns_disabled=1`
  - `[PASS] second_moon_progress_kept_across_switch1 | before=13.800 after=10.100`
  - `[PASS] tick_timer_alive_and_single_bound_on_new_world_b | world_dt=2.770 drop=2.800 ratio=1.011`
  - `[PASS] switched_back_to_L_Test_Ch01_Rules | world=L_Test_Ch01_Rules rem=4.700`
  - `[PASS] tick_timer_still_single_after_two_openlevels | world_dt=1.800 drop=1.800 ratio=1.000`
  - `[PASS] r104_not_marked_before_grace_expiry | rem=2.800`
  - `[PASS] r104_auto_registered_by_timer_without_manual_tick | elapsed_since_wait=3.006 rem=-1.000`
  - `[PASS] r103_short_mark_registered_before_switch | ok=True`
  - `[PASS] mark_timer_remaining_preserved_on_new_world | rem_before_sw=2.499 rem_after_load=1.484`
  - `[PASS] mark_timer_fired_once_in_new_world_r103_effect_exact | elapsed=1.535 marks=0 penal=True grey=1.00 mult=1.20 wine_delta=15.000`
  - `[PASS] clear_all_marks_does_not_kill_rebound_tick_timer | ok=True rem0=15.000`
  - `[PASS] rebound_loop_still_alive_after_clear_all_marks | world_dt=2.150 drop=2.200 ratio=1.023`
- 脚本调参说明（如实记录）：首跑探针 A 前 6 项通过后报 `watchdog_ticks_not_exceeded ticks=20001`——仅因 `-nullrhi` 下引擎每秒约跑 1250 帧，原按帧数 20000 帧的看门狗约 16 秒即触发；当时切关定时器比率已达 `1.007`。将看门狗改为按累计 ticker 时间预算（A 为 180s，B 为 120s）后完整重跑通过。

### 5.2 探针 B：正式规则接口、同名配对、E14/E15 忌讳与 E04 写盘开关
- 汇总原文：`KIMI_R11_B_TOTAL pass=21 fail=0`（墙钟 13.32s）
- 运行环境：禁用 `Director` Actor Tick 与 Pawn Actor Tick，直接检验子系统正式接口与普通 F 交互链路。
- 逐项结果（结果 JSON：`D:\XunProject\Saved\Temp\kimi_m5_r11\probe_b_rules_result.json`；Unreal 日志：`D:\XunProject\Saved\Logs\probe_m5_r11_b_unreal.log`；脚本：`D:\XunProject\Saved\Temp\kimi_m5_r11\probe_b_rules.py`）：
  - `[PASS] daytime_name_and_shelter_rejected_by_subsystem | name=False steps=False mark=False`
  - `[PASS] nighttime_name_and_threshold_steps_trigger_r102 | night_name=True s2=False s3=True dup=False count=1`
  - `[PASS] daytime_villager_follow_threshold_and_latch | d1=300.0 over=True dup=False`
  - `[PASS] set_nighttime_false_resets_follow_and_sets_shelter | d_after=0.00 in_shelter=True`
  - `[PASS] e09_uses_rule_nighttime_not_director_is_night | day_mark=False div_dir_night_F_sub_night_T_mark=True dir_night_T_sub_night_F_mark=False`
  - `[PASS] g1h_collected_once_never_registered_as_mark | rej=False f1=True f2=False mark=False marks=0`
  - `[PASS] two_same_name_marks_registered_together | count=2`
  - `[PASS] first_same_name_timer_leaves_second_intact | count=1 rem_second=0.363`
  - `[PASS] both_same_name_marks_fire_exactly_once_total_30_drunk | wine_delta=30.000`
  - `[PASS] halving_rebinds_two_active_timers_with_new_serials | halved=True first_rem=0.600`
  - `[PASS] both_halved_timers_expire_exactly_once | wine_delta=30.000`
  - `[PASS] unbound_role_e14_anchor_records_without_affair_or_taboo | init=None anc=E14 prog=0`
  - `[PASS] normal_interact_on_dual_point_e15_completes_affair2_without_taboo | prog=1 aff2=True aff1=False rec=0 anc=E14`
  - `[PASS] three_affairs_via_ghost_interface_reach_in_role | p14=2 p16=3 in_role=True`
  - `[PASS] in_role_recovery_cap_applies_for_relic_or_pressline_source | cap_after=2`
  - `[PASS] explicit_taboo_entry_only_on_taboo_point_and_clears_progress | wrong=False right=True prog_after=0 rec_after=1`
  - `[PASS] ghost_reset_all_clears_role_and_true_anchor | anc=None`
  - `[PASS] normal_f_on_e14_affair_anchor_uses_ghost_role_point_and_bridge | e14_pre=(ok=True anc=E14 prog=0 dir_anc=E14) bind=True e14_f=(ok=True aff1=True prog=1 rec=0) e15_missing=True e16_missing=True`
  - `[PASS] shrine_default_flag_false_never_writes_disk_save | default=False before=False after=False`
  - `[PASS] shrine_flag_true_on_instance_writes_loadable_auto_save | ok=True exists=True load_obj=True load_state=True`
  - `[PASS] shrine_flag_restored_to_false_on_pawn_instance | flag=False`
- `.sav` 保护恢复原文（E04 写盘测试结束后执行）：`SAVE_GUARD_RESTORE_OK removed_new=1 restored_files=0 final_sav_count=0`。收尾全量复核：`D:\XunProject\Saved\SaveGames` 与 `%LOCALAPPDATA%\XunGame\Saved\SaveGames` 下 `.sav` 均为 `0`。
- 探针脚本适配记录（不改被测代码）：`XunInteractableComponent` 坐标改调 `comp.call_method("K2_GetComponentLocation")`（与 R7 一致）；原拟通过普通 F 直接测 E15/E16 点位的断言发现测试地图不存在 `E15` / `E16` 点位组件（`find_comp` 返回 None），改为对地图真实存在的 `AffairAnchor` 点 `E14` 做普通 F 端到端断言，并显式断言 `e15_missing=True`、`e16_missing=True` 记录该已知资产缺口。

### 5.3 探针 C：R7 + R8 历史回归
- C1（R7 第一章白盒第 1 批回归）：
  - 脚本：`D:\XunProject\Saved\Temp\kimi_m5_r11\r7_regression_probe.py`（由 `Saved\Temp\kimi_m5_r7\kimi_ch1_b1_probe.py` 逐字节复制，仅替换 `RESULT_JSON` 输出路径）
  - 结果 JSON：`D:\XunProject\Saved\Temp\kimi_m5_r11\r7_regression_result.json`
  - Unreal 日志：`D:\XunProject\Saved\Logs\probe_m5_r11_c_r7_unreal.log`
  - 汇总原文：`KIMI_CH1_B1_TOTAL pass=34 fail=0`（退出码 0，墙钟 13.05s，Fatal/Critical/Assertion 计数 0）
  - 覆盖：E05/E09/E11/E14/E17/TEST 点位结构与类型、E03 告示板双位置副本、G1-H 收录、喝池水触发 R1-03 及惩罚/灰屏/1.2 倍受伤/+15 醉意、绑定行当、祠堂回满血/复苏 -1/清未爆暗记/保留已结算惩罚/保留规则簿/默认不写盘、E14 完成 Affair1 并记真锚点 `E14`、第二月升起与 E05 高地反制、E09 白天对话无 R1-01、切夜灯光减弱与叫名触发 R1-02、离檐步数触发 R1-02、切白天恢复灯光、村民跟随位移 500.2cm 触发 R1-01 等 34 项全部通过。
- C2（R8 白盒点位标签回归）：
  - 脚本：`D:\XunProject\Saved\Temp\kimi_m5_r11\r8_regression_probe.py`（由 `Saved\Temp\kimi_m5_r8\kimi_r8_label_probe.py` 逐字节复制，仅替换 `RESULT_JSON` 输出路径）
  - 结果 JSON：`D:\XunProject\Saved\Temp\kimi_m5_r11\r8_regression_result.json`
  - Unreal 日志：`D:\XunProject\Saved\Logs\probe_m5_r11_c_r8_unreal.log`
  - 汇总原文：`KIMI_LABEL_TOTAL pass=18 fail=0`（共 18 项断言全过，其中点位标签数为 17；退出码 0，墙钟 9.27s，Fatal/Critical/Assertion 计数 0）
  - 17 标签 / 中文字体 / 开关核验要点：
    - 标签数精确为 17（`label_count_is_17`、`hud_debug_text_list_has_17_point_entries`），文本与期望集合完全一致（`label_text_set_exact_match`），17 条文本均含中文且无乱码（`label_texts_no_garble_chars_and_have_cjk`）。
    - 中文字体核验：运行时字体为 `Roboto`（`/Engine/EngineFonts/Roboto.Roboto`）且 `cjk_fallback_verified_in_cpp=true`、`droid_fallback_loaded=true`，非小字号 `SmallFont`；HUD 调试列表 17 项字体与中文文本精确匹配（`hud_entries_font_runtime_and_chinese_texts_match_exactly`）。
    - 颜色分组与光柱：青 7 / 绿 4 / 黄 5 / 橙 1（无 other），500cm 竖线光柱（`color_grouping_cyan7_green4_yellow5_orange1_and_500cm_beam`）；16 个静态点位置与活体位姿 +220cm 高度偏移全部精确（`label_positions_cover_16_static_points_exact_z_offset`、`label_locations_track_live_actor_positions_with_220cm_lift`、村民位移 130cm 后标签零误差跟随 `villager_label_tracks_live_move`）。
    - 开关验证：默认 `bShowPointLabels=true`；`SetShowPointLabels(false)` 立即清空且跨 Tick 保持 0；`TogglePointLabels()` 翻回 `true` 后恢复 17 个标签且 HUD 字体正常；最后一项 `no_disk_savefiles_created` 通过（`savegames_files=[]`）。

## 6. 保护文件 SHA-256 与注释检查

### 6.1 保护文件 SHA-256 零变化
- 基线记录时机：切到 `feat/kimi-rule-timer-and-ch1-b2`（`783fed0`）后、改代码前，写入 `D:\XunProject\Saved\Temp\kimi_m5_r11\protected_hashes_before.json`。
- 保护范围：除 7 个白名单代码路径外的全部 `Source` 下 `.h/.cpp/.cs`、全部 `Content` 下 `.uasset/.umap`、`Docs/CSV/*.csv`（`Content/ComfyUI_00042_` 在该 main 基线上不存在，0 条）。
- 文件总数与复算结果（C++ 编译后、全部探针跑完后再算一次）：
  ```
  Protected files checked: 998 | changed: 0
  ```
- 额外确认：`.umap`（含 `L_Test_Ch01_Rules.umap`、`L_Ch01_Prologue.umap`）、`Content` 下 `BP_*` / `ABP_*` / `AM_*` / `IKRT_*`、CSV、`XunCombatHUD.h/.cpp` 与 `IMC_*` 均在上述保护范围内，SHA-256 全部零变化。

### 6.2 C++ 注释检查（仅首行 1 行 `// 模块：...`）
```
Source/XunGame/Systems/XunRuleSubsystem.h | L1=// 模块：规则暗记与判罚子系统 | //=1 /*=0 */=0 | PASS=True
Source/XunGame/Systems/XunRuleSubsystem.cpp | L1=// 模块：规则暗记与判罚子系统 | //=1 /*=0 */=0 | PASS=True
Source/XunGame/Systems/XunGhostSubsystem.h | L1=// 模块：主祟行当与复苏子系统 | //=1 /*=0 */=0 | PASS=True
Source/XunGame/Systems/XunGhostSubsystem.cpp | L1=// 模块：主祟行当与复苏子系统 | //=1 /*=0 */=0 | PASS=True
Source/XunGame/Character/XunPlayerCharacter.cpp | L1=// 模块：玩家角色移动与战斗控制 | //=1 /*=0 */=0 | PASS=True
Source/XunGame/Systems/XunCh1RuleTestDirector.cpp | L1=// 模块：第一章规则白盒测试导演 | //=1 /*=0 */=0 | PASS=True
```
（`XunGhostSubsystem.h/.cpp` 原先无首行模块注释，本次各补首行 1 行 `// 模块：主祟行当与复苏子系统`；其余 4 个文件保留原首行模块注释，6 个文件除首行外均无其他注释。）

### 6.3 Python 探针脚本注释检查
```
probe_a_timer.py: hash_chars=0 docstrings=0 manual_tick_refs=0
probe_b_rules.py: hash_chars=0 docstrings=0 manual_tick_refs=0
r7_regression_probe.py: hash_chars=0 docstrings=0 manual_tick_refs=0
r8_regression_probe.py: hash_chars=0 docstrings=0 manual_tick_refs=0
```

## 7. 已知边界与未覆盖范围（需作者知悉）

1. `HandleRetryInput`（按 R 重试）本轮按约定**未改**：重开当前关不清 `bSecondMoonActive` / `SecondMoonElapsed` 等规则触发状态，重开后第二月倒计时继续走；而 `RequestResetToPrologue` 走 `ResetAll` 会清触发状态。两套重置口径差异保留待后续统一。
2. `XunGhostSubsystem` 的 `WakenTimerHandle`（12s 祟醒倒计时）**跨 `OpenLevel` 同样会失效**，用户明确拍板本轮不扩修（仅修了 `UXunRuleSubsystem` 的规则定时器）。
3. 资产点位缺口（CSV/DT/`.umap` 本轮禁改，未动）：
   - 正式图 `L_Ch01_Prologue.umap` 当前无 E05 / E09 / E11 / E14 / E17 点位 Actor。
   - `L_Test_Ch01_Rules` 与 `L_Ch01_Prologue` 两图及 `DT_InteractPoints` 均缺 `E15` / `E16` 点位 Actor/行（探针 B 已实测 `L_Test_Ch01_Rules` 中 `E15`、`E16` 组件不存在）。因此 E14/E15/E16 的三事与忌讳链路本轮在子系统接口层做了完整验证，E14 做了地图普通 F 端到端验证，E15/E16 的地图普通 F 触发待后续补点位资产后实机验证。
4. E15 同为添灯油点位（`Affair2PointId`）与忌讳点位（`TabooPointId`）：普通 F 只做 Affair2 不触发忌讳；忌讳必须走显式入口 `NotifyTabooPointTriggered(PointId)`，后续正式玩法需在触发忌讳的业务处显式调用该入口。
5. E04 `bPersistSaveOnShrine` 默认仍为 `false`：默认交互祠堂只回血、复苏 -1（不耗酒）、清未爆暗记，无传送也不写磁盘存档。`UXunSaveGame` 快照结构未扩，存档不含暗记 / 规则簿 / 行当复苏 / 二段跳字段；且 `ResetPrologueFlow` 会删自动存档。
6. R1-01 / R1-02 / R1-04 到期后的具体业务惩罚效果（围困、借皮客追猎变外貌、月照伤害）尚未实现：`ApplyRetributionEffect` 当前仅结算 R1-03（醉意 +15、屏幕灰、受伤 1.2 倍）；R1-01/R1-02/R1-04 到期会触发 `OnRetributionDue` 广播并消耗暗记，但 `ApplyRetributionEffect` 对其无额外数值结算。
7. `GhostDomainRowName` 当前无业务设置方，`IsInGhostDomain()` 不作为本轮正式触发接口的门控条件（否则正式接口在无鬼蜮行上下文时会被全部拦截）。
8. `HandlePressLineInput` 仍为日志 stub（未实现按线/压线交互逻辑），本轮未扩。
9. 本轮全部探针为无界面 `-game -nullrhi` 自动化验证，未替代作者 PIE 实机试玩；HUD 画面表现、正式地图流程衔接仍需作者 PIE 实机复核。

## 8. 提交与边界确认

- 未执行 `git merge main`、未执行 `git push`、未触碰 `.workbuddy/`（提交后仍为未跟踪 `?? .workbuddy/`）。
- 未使用 `git add .` / `git add -A`，仅按精确路径逐个 `git add` 上述 7 个文件（6 个 C++ + 本交接单）。
- 未删除或改动任何分支指针（除当前工作分支正常推进 1 个本地 commit）。
- Git 提交哈希与 `git show --stat HEAD` / `git status --short` 结果在提交完成后于会话交付回复中同步贴出。