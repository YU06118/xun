# 《醺》M4 第 3 轮 · Kimi 酒与醉意五档系统交接单

- 工程：`D:\XunProject`；本机现有 UE 安装执行编译，未锁引擎版本号。
- 角色：Kimi，本轮暂替 GPT Pro，仅负责核心 C++ 系统逻辑、CSV/DataTable、输入与自动化探针。
- 开工依据：已读 `Docs\M4_第2轮_DS_操控收口与全量数据表交接单.md`、`Docs\Scripts\脚本说明.txt`、`Docs\CSV\wines.csv`，保留 DS 第 2 轮未提交改动并增量实施。
- 边界：未修改 `AXunCombatHUD`、任何 UI 表现层代码/布局/特效、`IMC_Prologue`、`L_Ch01_Prologue`、`L_Test_M2_Movement`、`L_Test_M3_Enemies` 或任何 `.umap`；未修改 `XunPlayerStatsComponent`，已有 `RestoreHealth(float Amount)` 直接复用。
- 所有本轮新增/修改 `.h/.cpp/.py` 均 0 注释、0 docstring；未修改 `.cs` 文件。

## 1. 实现范围

- 新建 `UXunWineSubsystem : UGameInstanceSubsystem`，独立保存醉意、当前档位、饮酒读条、剩余读条时间、大醉霸体计时、4 格快捷栏与库存；醉意不与复苏度、清明混算。
- 五档配置全部来自 `Docs\CSV\drunkenness_tiers.csv` → `/Game/Data/DT_DrunkennessTiers`，包含区间、攻击/移速/暴击加成、霸体秒数、隐藏物可见、读条时长、自然衰减和快捷栏初始库存。
- `GetCurrentAttackMultiplier()` 与 `GetCurrentMoveSpeedMultiplier()` 返回 `1 + 当前行对应 Bonus`；`GetCurrentCritBonus()` 返回当前行暴击加成。切档只读取当前行，不向下叠加。
- 读条期间不执行自然衰减；完成后才扣 1 瓶、调用 `RestoreHealth`、增加醉意并刷新档位。受击和成功触发翻滚会打断读条，不扣库存、不加醉意、不回血。
- 大醉仅在跨档进入时触发当前行的 3 秒霸体；同档重复饮酒不刷新，离开大醉后再次进入才重新触发。霸体计时独立递减，不被当成无敌帧。
- 浮点醉意按档位阈值匹配，避免 `19.5` 等衰减值落入档位空档；醉意最终钳位在表内全局最小值 0 与最大值 100。
- 角色每帧驱动 `TickWineSystem` 并应用实时移速；`PerformAttackHit` 使用当前醉意攻击倍率乘 `DT_CombatMoves.Damage`，未改原招式、体力、格挡、破防、空翻、轻重击阈值或调试键逻辑。
- 死亡与 `R` 均调用 `ResetWineState()`；`R` 在重载关卡前复位 GameInstance 子系统。

## 2. 改动文件清单

### 2.1 C++ 与数据定义

| 路径 | 状态 | 内容 |
| --- | --- | --- |
| `Source\XunGame\Systems\XunWineSubsystem.h` | 新建 | 子系统状态、只读 BlueprintPure 接口、动作接口、快捷栏/库存接口与编辑器专用探针 setter。 |
| `Source\XunGame\Systems\XunWineSubsystem.cpp` | 新建 | 读条/打断/结算、自然衰减、五档覆盖、霸体、库存增减、复位与日志。 |
| `Source\XunGame\Core\XunTypes.h` | 修改 | `FWineRow` 末尾新增字符串 `Notes`；新增 `FDrunkennessTierRow`。 |
| `Source\XunGame\Core\XunDataSubsystem.h` | 修改 | 注册 `TableKeyDrunkennessTiers`，声明按行名和按醉意值查询接口。 |
| `Source\XunGame\Core\XunDataSubsystem.cpp` | 修改 | 默认加载第 23 张表，实现 `FindDrunkennessTierRow` 与阈值匹配辅助。 |
| `Source\XunGame\Character\XunPlayerCharacter.h` | 修改 | 新增 `QuickSlot1Action..QuickSlot4Action` 和快捷栏/子系统辅助声明。 |
| `Source\XunGame\Character\XunPlayerCharacter.cpp` | 修改 | 绑定 1–4、驱动酒 Tick、应用移速/攻击倍率、受击/翻滚打断、死亡/R 复位。 |
| `Source\XunGame\Core\XunPlayerStatsComponent.h/.cpp` | 未改 | 已有 `RestoreHealth` 满足需求。 |

### 2.2 CSV、脚本与文档

| 路径 | 状态 | 内容 |
| --- | --- | --- |
| `Docs\CSV\drunkenness_tiers.csv` | 新建 | 5 行五档配置，数值列全部纯数字。 |
| `Docs\CSV\wines.csv` | 修改 | 新增 `Notes` 列；仅浊酒填默认测试回血 20/醉意 25，其余 9 行数值保持 0。 |
| `Docs\Scripts\setup_m4_wine_system.py` | 新建 | 独立导表与输入配置脚本，校验数值、RowStruct、映射和 Prologue 哈希。 |
| `Docs\Scripts\archive\setup_m4_batch_datatables.py` | 归档 | 第 2 轮主脚本完成后归档，SHA-256 `6D2D92BA80166DCA73501424F1B7982C000C7AF116D0316C80B1A46E027D2106`。 |
| `Docs\Scripts\脚本说明.txt` | 修改 | 登记本轮主脚本、探针、日志和旧脚本归档位置。 |
| `Docs\M4_第3轮_Kimi_酒与醉意系统交接单.md` | 新建 | 本交接单。 |

### 2.3 资产生成/更新

| 路径 | 状态 | 内容 |
| --- | --- | --- |
| `Content\Data\DT_DrunkennessTiers.uasset` | 新建 | RowStruct `/Script/XunGame.DrunkennessTierRow`，5 行。 |
| `Content\Data\DT_Wines.uasset` | 更新 | RowStruct `WineRow`，10 行，含新增 Notes 与浊酒测试值。 |
| `Content\Input\IA_QuickSlot1.uasset` ～ `IA_QuickSlot4.uasset` | 新建 | 4 个 BOOLEAN InputAction。 |
| `Content\Input\IMC_Combat.uasset` | 更新 | 保留原 20 条已验收映射，追加 1–4，共 24 条。 |
| `Content\Blueprints\BP_PlayerCharacter.uasset` | 更新 | `quick_slot1_action..quick_slot4_action` 绑定新 IA；旧绑定保留。 |

## 3. 【默认测试值】清单

| 项目 | 当前纯数字值 | 说明 |
| --- | --- | --- |
| `Wine_Zhuojiu.EffectValue` | `20` | 读条完成回血 20，Notes 标 `【默认测试值】回血20；醉意增加25`。 |
| `Wine_Zhuojiu.DrunkennessDelta` | `25` | 四次完成饮酒依次到 25/50/75/100。 |
| 五档 `DrinkCastSeconds` | `0.6` | 每行均为 0.6 秒；标记仅写 Notes。 |
| 五档 `NaturalDecayPerSecond` | `1.0` | 非读条期间每秒衰减 1 点；标记仅写 Notes。 |
| 五档 `DefaultQuickSlotStock` | `1` | 每格默认 1 瓶 `Wine_Zhuojiu`，用于独立演示；标记仅写 Notes。 |

其余 9 种酒 `EffectValue / DrunkennessDelta / Price` 仍为 0，未编造正式效果。测试值可在作者定版后只改 CSV 并重跑 `setup_m4_wine_system.py`。

## 4. 编译、导表与探针证据

### 4.1 编译

- 命令：`Build.bat XunProjectEditor Win64 Development -Project="D:\XunProject\XunProject.uproject" -WaitMutex -NoHotReloadFromIDE`。
- 日志：`Saved\Logs\build_m4_round3_kimi.out.log`；错误流另存 `build_m4_round3_kimi.err.log`。
- 最终退出码：`0`；关键行：`[6/9] Compile [x64] XunWineSubsystem.cpp`、`[8/9] Link [x64] UnrealEditor-XunGame.dll`、`Result: Succeeded`。

### 4.2 导表与输入配置

- 命令：`UnrealEditor-Cmd.exe D:\XunProject\XunProject.uproject -unattended -nosplash -ExecutePythonScript="D:\XunProject\Docs\Scripts\setup_m4_wine_system.py" -Abslog="D:\XunProject\Saved\Logs\setup_m4_wine_system.log"`。
- 退出码：`0`；日志汇总 `WINE_SETUP SUMMARY success=6 failed=0`。
- 实测：`DT_DrunkennessTiers rows=5`、`DT_Wines rows=10`、4 个 IA、`IMC_Combat count=24`、蓝图四属性绑定、`IMC_Prologue hash unchanged`。

### 4.3 静态探针

- 脚本：`Saved\Temp\m4_r3_kimi\probe_static.py`；日志：`Saved\Logs\probe_m4_r3_static.log`；结果：`Saved\Temp\m4_r3_kimi\static_results.json`。
- 退出码：`0`；`STATIC_TOTAL pass=30 fail=0`。
- 覆盖：DT 加载/RowStruct/行数/字段、五档精确值、数值列纯数字、浊酒与其他 9 行边界、原键位 + 1–4 映射、4 个 IA 类型与蓝图绑定。

### 4.4 独立运行期探针

- 命令：`UnrealEditor-Cmd.exe D:\XunProject\XunProject.uproject /Game/L_Test_M2_Movement -game -nullrhi -nosound -unattended -ExecCmds="py D:\XunProject\Saved\Temp\m4_r3_kimi\probe_runtime.py" -Abslog="D:\XunProject\Saved\Logs\probe_m4_r3_runtime.log"`。
- 退出码：`0`；`RT_TOTAL pass=28 fail=0`；结果：`Saved\Temp\m4_r3_kimi\runtime_results.json`。
- 实测通过：
  1. 0.6 秒读条完成，库存 `1→0`、回血 `+20`、醉意 `0→25`。
  2. 受击打断与 Enhanced Input 翻滚打断均不扣库存、不加醉意、不回血。
  3. 微醺倍率攻 `1.08`/移速 `1.05`，章节 `MaxWalkSpeed=546`；回清醒后 `MaxWalkSpeed=520`。
  4. 四次真实完成读条到 `25/50/75/100`，五档名称、攻击/移速/暴击、隐藏物可见均按当前行覆盖；额外验证 `19.5` 无档位空档。
  5. 首次大醉触发 3 秒，同档重复饮酒不刷新，离开再进入重新触发。
  6. 死亡复位与 `R` 重载后的持久子系统复位均通过。

### 4.5 文件与保护探针

- 脚本：`Saved\Temp\m4_r3_kimi\probe_fs.py`；日志：`Saved\Logs\probe_m4_r3_fs.out.log`；结果：`Saved\Temp\m4_r3_kimi\fs_results.json`。
- 退出码：`0`；`FS_TOTAL pass=39 fail=0`。
- `IMC_Prologue`、三张保护关卡、HUD `.h/.cpp`、`DT_CombatMoves` 的 SHA-256 与开工基线一致，关卡与 IMC 的 mtime 一致。
- 本轮 7 个 C++ 文件均 0 注释；主脚本与 3 个探针均 0 `#`、0 docstring；CSV 数值列与 Notes 边界通过。

## 5. 供 Hy 下一轮 HUD 对接的只读接口

以下均为 `UXunWineSubsystem` 的 `BlueprintPure`；SlotIndex 范围为 `0..3`。

```cpp
float GetDrunkenness() const;
float GetDrunkennessRatio() const;
FString GetDrunkennessTierName() const;
FName GetCurrentTierRowName() const;
float GetCurrentAttackMultiplier() const;
float GetCurrentMoveSpeedMultiplier() const;
float GetCurrentCritBonus() const;
bool IsDrinking() const;
float GetDrinkProgress() const;
bool IsSuperArmorActive() const;
float GetSuperArmorTimeRemaining() const;
bool CanSeeHiddenByDrunk() const;
FName GetQuickSlotWineId(int32 SlotIndex) const;
int32 GetQuickSlotCount(int32 SlotIndex) const;
```

动作与库存接口（HUD 不应每帧调用写接口；输入仍由角色负责）：

```cpp
bool RequestUseQuickSlot(int32 SlotIndex);
void InterruptDrinking();
void TickWineSystem(float DeltaSeconds);
void ResetWineState();
bool SetQuickSlotWine(int32 SlotIndex, FName WineId, int32 Count);
bool AddWineStock(FName WineId, int32 Amount);
```

编辑器专用探针接口：`DebugSetDrunkenness(float NewValue)`，位于 `WITH_EDITORONLY_DATA`，不用于 HUD 或正式业务。

## 6. 保留项与实机复核

- 保留右键格挡、Q/E/LeftCtrl 技能 1–3、左键短按轻击/长按 0.28 秒重击、520 常速无独立疾跑、攻击/格挡耗体力、破防 1.2 秒、空翻 15、F1 调试开关和 `#if !UE_BUILD_SHIPPING` 的 F2 调试扣血。
- 本轮没有制作 HUD、读条 UI、图标、颜色、特效或布局；Hy 只读上述接口，不得自行复制醉意结算。
- 自动化探针使用函数调用与 Enhanced Input 注入，不代替作者 PIE 真实键盘/鼠标手感复核。请在加载最新 DLL 后实机检查 1–4 饮酒、受击/翻滚打断、微醺 546、清醒 520 与大醉 3 秒霸体。

## 7. 快捷键无法触发饮酒热修（2026-12-29）

### 7.1 根因与排查结论

- 作者实机线索：`UXunWineSubsystem` 已初始化，按 `1/2/3/4` 无任何饮酒日志；`bind ready` 原日志未包含快捷栏状态。
- 根因是 `setup_m4_wine_system.py` 将物理键名写成了 `1/2/3/4`，与 UE 数字排键定义不一致。引擎源码 `Runtime\InputCore\Private\InputCoreTypes.cpp:57-60` 明确为 `EKeys::One("One")`、`Two("Two")`、`Three("Three")`、`Four("Four")`；`1/2/3/4` 只是显示文本，不是应写入映射的物理键名。
- `BP_PlayerCharacter` CDO 的四个 IA 引用真实非空，不是空引用或资产路径丢失。
- 上一轮运行期探针直接调用 `RequestUseQuickSlot`，只验证了子系统逻辑，没有覆盖物理键名 → IMC → EnhancedInput → 角色绑定的完整链路，因此未能发现该问题。
- 本次不是 `RequestUseQuickSlot` 的拒绝分支导致。拆分拒绝日志只为诊断，拦截条件和业务规则未改。

### 7.2 本轮改动文件

| 路径 | 改动 |
| --- | --- |
| `Docs\Scripts\setup_m4_wine_system.py` | `QUICK_SLOTS` 键名由 `1/2/3/4` 改为 `One/Two/Three/Four`，保留后续重建不会回退。 |
| `Content\Input\IMC_Combat.uasset` | 四个快捷映射改为真实 UE 键名，原 20 条映射保留，总数 24。 |
| `Content\Blueprints\BP_PlayerCharacter.uasset` | 重新编译保存；四个 CDO IA 引用保持原资产，未改其他属性。 |
| `Source\XunGame\Character\XunPlayerCharacter.cpp` | `bind ready` 增加 `qs1..qs4` 非空状态；`HandleQuickSlotInput` 入口先打印 `[XunWine] key slot=X pressed`，再检查死亡与子系统。 |
| `Source\XunGame\Systems\XunWineSubsystem.cpp` | 仅拆分 `RequestUseQuickSlot` 的拒绝日志，覆盖默认/档位未就绪、非法槽位、正在读条、空库存、读条时长无效、数据子系统缺失和酒行缺失；拦截条件、公式与默认数值未改。 |
| `Saved\Temp\m4_r3_kimi\probe_quickslot_static.py` | 新增独立静态核验脚本。 |
| `Saved\Temp\m4_r3_kimi\probe_quickslot_runtime.py` | 新增 `L_Test_M3_Enemies` 四键 EnhancedInput 实测脚本。 |

未修改 `XunPlayerCharacter.h`、`AXunCombatHUD`、任何 UI 表现层、`IMC_Prologue` 或任何 `.umap`。

### 7.3 拒绝分支原位置与实测

- 原实现位置：`RequestUseQuickSlot` 开头的合并条件 `!EnsureDefaults() || !IsValidSlot(SlotIndex) || bDrinking || QuickSlotCounts[SlotIndex] <= 0 || CurrentTier.DrinkCastSeconds <= 0.0f`，以及后续 `FindWineRow` 失败分支。
- 热修后位置：`Source\XunGame\Systems\XunWineSubsystem.cpp:260-305`，条件逐项拆分但逻辑不变。
- 空库存实测原始行：

```text
[2026.12.29-12.00.35:659][912]LogTemp: Warning: [XunWine] key slot=1 pressed
[2026.12.29-12.00.35:659][912]LogTemp: Warning: [XunWine] drink rejected slot=1 reason=empty_stock wine=Wine_Zhuojiu count=0
```

### 7.4 修复前后静态证据

修复前：

```text
LogPython: QS_MAPPING IA_QuickSlot1 key=1 path=/Game/Input/IA_QuickSlot1.IA_QuickSlot1
LogPython: QS_MAPPING IA_QuickSlot2 key=2 path=/Game/Input/IA_QuickSlot2.IA_QuickSlot2
LogPython: QS_MAPPING IA_QuickSlot3 key=3 path=/Game/Input/IA_QuickSlot3.IA_QuickSlot3
LogPython: QS_MAPPING IA_QuickSlot4 key=4 path=/Game/Input/IA_QuickSlot4.IA_QuickSlot4
LogPython: QS_CDO slot=1 value=/Game/Input/IA_QuickSlot1.IA_QuickSlot1
LogPython: QS_CDO slot=2 value=/Game/Input/IA_QuickSlot2.IA_QuickSlot2
LogPython: QS_CDO slot=3 value=/Game/Input/IA_QuickSlot3.IA_QuickSlot3
LogPython: QS_CDO slot=4 value=/Game/Input/IA_QuickSlot4.IA_QuickSlot4
```

修复后：

```text
[2026.12.29-11.52.25:301][  2]LogPython: QS_MAPPING IA_QuickSlot1 key=One path=/Game/Input/IA_QuickSlot1.IA_QuickSlot1
[2026.12.29-11.52.25:301][  2]LogPython: QS_MAPPING IA_QuickSlot2 key=Two path=/Game/Input/IA_QuickSlot2.IA_QuickSlot2
[2026.12.29-11.52.25:305][  2]LogPython: QS_MAPPING IA_QuickSlot3 key=Three path=/Game/Input/IA_QuickSlot3.IA_QuickSlot3
[2026.12.29-11.52.25:305][  2]LogPython: QS_MAPPING IA_QuickSlot4 key=Four path=/Game/Input/IA_QuickSlot4.IA_QuickSlot4
[2026.12.29-11.52.25:308][  2]LogPython: QS_CDO slot=1 value=/Game/Input/IA_QuickSlot1.IA_QuickSlot1
[2026.12.29-11.52.25:308][  2]LogPython: QS_CDO slot=2 value=/Game/Input/IA_QuickSlot2.IA_QuickSlot2
[2026.12.29-11.52.25:311][  2]LogPython: QS_CDO slot=3 value=/Game/Input/IA_QuickSlot3.IA_QuickSlot3
[2026.12.29-11.52.25:311][  2]LogPython: QS_CDO slot=4 value=/Game/Input/IA_QuickSlot4.IA_QuickSlot4
```

### 7.5 编译与四键运行期原始关键日志

构建日志：`Saved\Logs\build_m4_quickslot_hotfix.out.log`

```text
[1/5] Compile [x64] XunWineSubsystem.cpp
[2/5] Compile [x64] XunPlayerCharacter.cpp
[4/5] Link [x64] UnrealEditor-XunGame.dll
Result: Succeeded
```

运行期日志：`Saved\Logs\probe_m4_quickslot_runtime.log`

```text
[2026.12.29-12.00.31:279][  0]LogTemp: Warning: [XunInput] bind ready skill1=IA_Skill1 skill2=IA_Skill2 skill3=IA_Skill3 pressline=IA_PressLine ultimate=IA_Ultimate block=1 move=1 look=1 zoom=1 interact=1 qs1=1 qs2=1 qs3=1 qs4=1
[2026.12.29-12.00.31:631][  3]LogTemp: Warning: [XunWine] key slot=1 pressed
[2026.12.29-12.00.31:631][  3]LogTemp: Warning: [XunWine] drink start slot=0 wine=Wine_Zhuojiu cast=0.600
[2026.12.29-12.00.32:200][ 37]LogTemp: Warning: [XunWine] tier=微醺 row=Tier_Tipsy drunkenness=25.000
[2026.12.29-12.00.32:200][ 37]LogTemp: Warning: [XunWine] drink complete slot=0 wine=Wine_Zhuojiu count=0 drunkenness=25.000
[2026.12.29-12.00.32:652][902]LogTemp: Warning: [XunWine] key slot=2 pressed
[2026.12.29-12.00.32:652][902]LogTemp: Warning: [XunWine] drink start slot=1 wine=Wine_Zhuojiu cast=0.600
[2026.12.29-12.00.33:215][987]LogTemp: Warning: [XunWine] tier=半醉 row=Tier_HalfDrunk drunkenness=49.527
[2026.12.29-12.00.33:215][987]LogTemp: Warning: [XunWine] drink complete slot=1 wine=Wine_Zhuojiu count=0 drunkenness=49.527
[2026.12.29-12.00.33:654][886]LogTemp: Warning: [XunWine] key slot=3 pressed
[2026.12.29-12.00.33:654][886]LogTemp: Warning: [XunWine] drink start slot=2 wine=Wine_Zhuojiu cast=0.600
[2026.12.29-12.00.34:223][957]LogTemp: Warning: [XunWine] tier=大醉 row=Tier_Drunk drunkenness=74.052
[2026.12.29-12.00.34:223][957]LogTemp: Warning: [XunWine] super armor trigger seconds=3.000 row=Tier_Drunk
[2026.12.29-12.00.34:223][957]LogTemp: Warning: [XunWine] drink complete slot=2 wine=Wine_Zhuojiu count=0 drunkenness=74.052
[2026.12.29-12.00.34:657][845]LogTemp: Warning: [XunWine] key slot=4 pressed
[2026.12.29-12.00.34:657][845]LogTemp: Warning: [XunWine] drink start slot=3 wine=Wine_Zhuojiu cast=0.600
[2026.12.29-12.00.35:211][993]LogTemp: Warning: [XunWine] tier=醉生 row=Tier_DrunkenDream drunkenness=98.585
[2026.12.29-12.00.35:211][993]LogTemp: Warning: [XunWine] drink complete slot=3 wine=Wine_Zhuojiu count=0 drunkenness=98.585
[2026.12.29-12.00.35:859][328]LogPython: QS_RT_TOTAL pass=10 fail=0
```

- 实测血量由 250 逐次恢复至 270/290/300（最大生命 300）；库存四格依次 `1→0`；醉意按自然帧时间衰减前的完成值为 `25.000/49.527/74.052/98.585`，对应微醺/半醉/大醉/醉生。
- 结果文件：`Saved\Temp\m4_r3_kimi\quickslot_runtime_results.json`。
- 本轮修改的 C++ 文件 `//`、`/*`、`*/` 命中均为 0；主脚本与两个新探针均 `HASH 0 DOCSTRINGS 0`。
- `IMC_Prologue`、三张保护关卡与 HUD 文件在本轮开工前后的 SHA-256 均未变化。
