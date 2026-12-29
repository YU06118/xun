# 《醺》M4 第 5 轮 · Kimi 空中禁喝、移速核验日志与规则系统只读盘点

- 工程：`D:\XunProject`；使用本机现有 UE 安装编译，不锁定具体小版本号。
- 角色：Kimi，仅负责核心玩法逻辑与只读盘点。
- 开工已读：`M4_第3轮_Kimi_酒与醉意系统交接单.md`、`M4_第4轮_Hy_HUD扩展交接单.md`、当前 `XunPlayerCharacter.h/.cpp` 与 `XunWineSubsystem.h/.cpp`。
- 边界：未修改 `XunCombatHUD.*`、CSV/DataTable、输入资产、蓝图、`IMC_Prologue`、`IMC_Combat`、任何 `.umap` 或既有交接单。
- 本轮未修改 `Source\XunGame\Systems\XunWineSubsystem.h/.cpp`；酒五档、读条时长、衰减和覆盖规则均保持原样。

## 1. 业务改动文件清单

| 文件 | 改动 |
| --- | --- |
| `Source\XunGame\Character\XunPlayerCharacter.cpp` | `Tick` 在读条期间检测滞空并非地面行走态，输出 `jump_airborne` 后调用原 `InterruptDrinking`；快捷输入在死亡检查后增加翻滚与空中拒绝；`ApplyMovementState` 在档位行变化时输出旧档位、新档位、醉意与前后 `MaxWalkSpeed`。 |
| `Source\XunGame\Character\XunPlayerCharacter.h` | 私有缓存 `LastWineTierRowName` 与 `LastWineTierName`，用于换档日志去重，避免逐帧刷屏。 |
| `Docs\M4_第5轮_Kimi_空中禁喝与规则盘点交接单.md` | 本交接单。 |

关键位置：

- `XunPlayerCharacter.cpp:87-101`：读条中滞空打断，原因 `jump_airborne`。
- `XunPlayerCharacter.cpp:458-474`：档位变化日志，`old/new/drunkenness/max_speed=旧值->新值`。
- `XunPlayerCharacter.cpp:1005-1020`：`bDodging` 拒绝原因 `dodging`，滞空拒绝原因 `airborne`。
- `XunPlayerCharacter.h:335-336`：两项换档日志缓存。

验证产物（不属于业务资产或业务脚本）：`Saved\Temp\m4_r3_kimi\probe_m4_round5.py`、`round5_results.json`，以及 `Saved\Logs` 下本轮日志。它们仅用于独立验证，不接入游戏。

## 2. 原始编译结果行

命令：`Build.bat XunProjectEditor Win64 Development -Project="D:\XunProject\XunProject.uproject" -WaitMutex -NoHotReloadFromIDE`

日志：`D:\XunProject\Saved\Logs\build_m4_round5_kimi.out.log`

```text
[4/8] Compile [x64] XunPlayerCharacter.cpp
[7/8] Link [x64] UnrealEditor-XunGame.dll
[8/8] WriteMetadata XunProjectEditor.target [NoUba]
Total time in Unreal Build Accelerator local executor: 23.40 seconds
Result: Succeeded
```

最终构建进程退出码：`0`。

## 3. L_Test_M3_Enemies 运行期探针原始关键日志

命令：`UnrealEditor-Cmd.exe D:\XunProject\XunProject.uproject /Game/L_Test_M3_Enemies -game -nullrhi -nosound -unattended -ExecCmds="py D:\XunProject\Saved\Temp\m4_r3_kimi\probe_m4_round5.py" -Abslog="D:\XunProject\Saved\Logs\probe_m4_round5_kimi.log"`

### 3.1 地面正常饮酒与微醺速度

```text
[2026.12.29-12.56.03:122][  2]LogTemp: Warning: [XunWine] key slot=1 pressed
[2026.12.29-12.56.03:122][  2]LogTemp: Warning: [XunWine] drink start slot=0 wine=Wine_Zhuojiu cast=0.600
[2026.12.29-12.56.03:687][ 97]LogTemp: Warning: [XunWine] tier=微醺 row=Tier_Tipsy drunkenness=25.000
[2026.12.29-12.56.03:687][ 97]LogTemp: Warning: [XunWine] drink complete slot=0 wine=Wine_Zhuojiu count=0 drunkenness=25.000
[2026.12.29-12.56.03:687][ 97]LogTemp: Warning: [XunWine] tier change old=清醒 new=微醺 drunkenness=25.000 max_speed=520.0->546.0
```

探针同时断言：库存 `1→0`、血量 `250→270`、醉意进入微醺、`MaxWalkSpeed=546.0`。

### 3.2 自然衰减换档并恢复 520

```text
[2026.12.29-12.56.04:122][999]LogTemp: Warning: [XunWine] tier=清醒 row=Tier_Sober drunkenness=14.530
[2026.12.29-12.56.04:122][  0]LogTemp: Warning: [XunWine] tier change old=微醺 new=清醒 drunkenness=14.529 max_speed=546.0->520.0
```

探针同时断言当前档位为清醒且 `MaxWalkSpeed=520.0`。

### 3.3 滞空期间按 1/2/3/4 均拒绝

```text
[2026.12.29-12.56.04:376][481]LogTemp: Warning: [XunWine] key slot=4 pressed
[2026.12.29-12.56.04:376][481]LogTemp: Warning: [XunWine] drink rejected slot=4 reason=airborne
[2026.12.29-12.56.04:376][481]LogTemp: Warning: [XunWine] key slot=3 pressed
[2026.12.29-12.56.04:376][481]LogTemp: Warning: [XunWine] drink rejected slot=3 reason=airborne
[2026.12.29-12.56.04:376][481]LogTemp: Warning: [XunWine] key slot=2 pressed
[2026.12.29-12.56.04:376][481]LogTemp: Warning: [XunWine] drink rejected slot=2 reason=airborne
[2026.12.29-12.56.04:376][481]LogTemp: Warning: [XunWine] key slot=1 pressed
[2026.12.29-12.56.04:376][481]LogTemp: Warning: [XunWine] drink rejected slot=1 reason=airborne
```

探针同时断言：四格库存均保持 1、不开始读条、不回血、不增加醉意。

### 3.4 地面读条后起跳打断

```text
[2026.12.29-12.56.05:169][919]LogTemp: Warning: [XunWine] key slot=1 pressed
[2026.12.29-12.56.05:169][919]LogTemp: Warning: [XunWine] drink start slot=0 wine=Wine_Zhuojiu cast=0.600
[2026.12.29-12.56.05:321][224]LogTemp: Warning: [XunWine] drink interrupted reason=jump_airborne
[2026.12.29-12.56.05:321][224]LogTemp: Warning: [XunWine] drink interrupted slot=0 wine=Wine_Zhuojiu
```

探针同时断言：不扣库存、不回血、不增加醉意。

### 3.5 翻滚打断与翻滚中拒绝

```text
[2026.12.29-12.56.06:516][457]LogTemp: Warning: [XunWine] drink interrupted slot=0 wine=Wine_Zhuojiu
[2026.12.29-12.56.06:636][675]LogTemp: Warning: [XunWine] key slot=1 pressed
[2026.12.29-12.56.06:636][675]LogTemp: Warning: [XunWine] drink rejected slot=1 reason=dodging
```

### 3.6 受击打断不回归

```text
[2026.12.29-12.56.07:236][886]LogTemp: Warning: [XunWine] key slot=1 pressed
[2026.12.29-12.56.07:236][886]LogTemp: Warning: [XunWine] drink start slot=0 wine=Wine_Zhuojiu cast=0.600
[2026.12.29-12.56.07:387][216]LogTemp: Warning: [XunWine] drink interrupted slot=0 wine=Wine_Zhuojiu
```

探针同时断言：受击打断不扣库存、不加醉意，只有实际攻击伤害单独结算。

### 3.7 探针汇总

```text
[2026.12.29-12.56.07:389][216]LogPython: R5_TOTAL pass=13 fail=0
```

结果：`Saved\Temp\m4_r3_kimi\round5_results.json`。全部 13 项通过，无遗留 UE 探针进程。

## 4. 0 注释与保护文件核验

- `XunPlayerCharacter.cpp`：`//`、`/*`、`*/` 命中均为 `0`。
- `XunPlayerCharacter.h`：`//`、`/*`、`*/` 命中均为 `0`。
- `probe_m4_round5.py`：`HASH 0 DOCSTRINGS 0`。
- 本轮未改 `XunWineSubsystem.*`，五档配置、CSV、DataTable、输入资产与蓝图未改。
- `IMC_Prologue` SHA-256：`B0BB2D251DE0C15BDCDC1432CC33088186DE000E608D1804D75F3D2AE923B9FD`，与开工基线一致。
- `L_Ch01_Prologue.umap` SHA-256：`8F5941B4A8B67B4786CBD129CE8A76E34A598739B86F1909753918F28B5CB97F`，与开工基线一致。
- `L_Test_M2_Movement.umap` SHA-256：`582F327B6C149335ABBDEC14AB36DC9D7AA670DA18B284B863579F805D97CDCC`，与开工基线一致。
- `L_Test_M3_Enemies.umap` SHA-256：`B8AE7E2262551BA28EEAECBA2F6D751133F754712D91AD8F1643BF4E04C3AD23`，与开工基线一致。
- `XunCombatHUD.h` SHA-256：`406791B5534ACE0B917AD50DA6EDCC67A813ED7EE2FE9FFBAEFF5F098A7C3B8C`，与开工基线一致。
- `XunCombatHUD.cpp` SHA-256：`8890921A4A01E2C5FDAD6C9EF2625DB94E57AC383F9ABB096F90272869F4C06E`，与开工基线一致。

## 5. 规则系统只读盘点

### 5.1 R1-01～04 与 G1-H

已有资产与结构体：

- `Content\Data\DT_Rules.uasset` 存在；源表 `Docs\CSV\rules_ch1.csv` 共 5 行（R1-01～04、G1-H）。
- `FRuleRow` 位于 `Source\XunGame\Core\XunTypes.h:367-394`，字段：`RuleText / TruthType / bHiddenRule / bEnforceable / TriggerDesc / RetributionDelaySeconds / RetributionDesc / CounterplayDesc`。
- R1-01～04 当前均为 `TruthType=Genuine`、`bHiddenRule=False`、`bEnforceable=True`、`RetributionDelaySeconds=180.0`。
- G1-H 当前为「别下池底。」，`TruthType=Genuine`、`bHiddenRule=True`、`bEnforceable=False`、`RetributionDelaySeconds=0.0`，`CounterplayDesc=None`。
- `UXunRuleSubsystem` 已存在，不是缺失待新建类：`XunRuleSubsystem.h/.cpp` 已有规则收集、暗记登记、按行读取延迟、暗记清理、剩余时间、复苏二延迟减半及 `OnRetributionDue` 广播。
- `UXunPrologueSubsystem::ReadRuleClue` 已接绑定前 `PendingClueRows`，确认选角后补录到规则簿；`XunPlayerCharacter::TryInteract` 已调用该入口。
- `UXunGhostSubsystem` 也已有行当绑定、三件事进度、复苏、忌讳、苏醒与复苏二延迟减半联动，本轮未改。

缺失项：

- C++ 调用点扫描未发现 R1-01～04 的具体违规触发器调用 `RegisterViolationByRuleRow`，也未发现 `OnRetributionDue` 在子系统外的业务绑定；现有暗记基础能力不等于 R1 违规/报应闭环。
- 未见 R1-01 跟走/夜间假人对话判定、R1-02 屋檐体积与唤名应答判定、R1-03 食物/池水交互判定、R1-04 第二月与高处/15 秒判定的具体落地。
- `CollectRule` 只负责行名收集与去重，不替代各规则原文对应的触发与效果执行。
- 任务书所谓“下一轮实现 UXunRuleSubsystem”应理解为补全与接入现有类，不能再重复创建同名系统。

### 5.2 DT_Quests

已有资产与结构体：

- `Content\Data\DT_Quests.uasset` 存在；源表 `Docs\CSV\quests.csv` 共 5 行：陈老栓、阿寿、白五、青阳子、老周支线。
- `FQuestRow` 位于 `XunTypes.h:841-868`，字段：`DisplayName / TriggerNpc / NpcRole / StepSummary / RewardSummary / StateFlow / BranchFlags / bStateMachineImplemented`。
- `UXunDataSubsystem::FindQuestRow` 已存在。

缺失项：

- 5 行 `bStateMachineImplemented` 全为 `False`，没有运行时任务状态存储、阶段推进、分支条件、奖励执行与存档结构。
- 现有 5 行都是支线，没有 Hy 任务栏所需的第一章主线任务行；HUD 当前仍是只读占位，本轮未改。
- `StateFlow` 只是字符串描述，尚非可执行状态机；`BranchFlags` 中 `None` 与 `如实告知;瞒着` 混用，尚无统一规范。

### 5.3 DT_Explores

已有资产与结构体：

- `Content\Data\DT_Explores.uasset` 存在；源表 `Docs\CSV\explores.csv` 共 32 行，E01–E24 为探索点，B01–B08 为宝箱。
- `FExploreRow` 位于 `XunTypes.h:820-838`，字段：`EntryKind / DisplayName / SubArea / InteractType / RelatedDesc`。
- `UXunDataSubsystem::FindExploreRow` 已存在。
- R1 关联文案已存在：E03 收录 R1-01、E08 关联 R1-02、E11 关联 R1-03、E02/E05/E22 关联 R1-04、E17 查得 G1-H。

缺失项：

- 没有世界坐标、唯一 Actor 引用、发现状态、前置条件与结构化奖励字段；当前主要是地点/交互/奖励说明文本，不是可执行探索状态机。
- 未扫描到 `FindExploreRow` 在 `XunDataSubsystem.cpp` 之外的实际业务消费点，无法证明 24+8 已接运行期探索结算。
- E17 写的是「祠堂香炉底」，而 `rules_ch1.csv` 的 G1-H 写的是「祠堂供桌下」，载体名称需要作者确认，不能在代码或文档中擅自统一。

### 5.4 DT_Dialogues

已有资产与结构体：

- `Content\Data\DT_Dialogues.uasset` 存在；源表 `Docs\CSV\dialogues.csv` 仅 3 行：`Rule_R1_01`、`PressLine_SwapFace`、`Interact_IP_NoticeBoard`。
- `FDialogueRow` 位于 `XunTypes.h:961-982`，字段：`Key / Text_ZH_Hans / Text_ZH_Hant / Text_EN / Speaker / Notes`。
- `UXunDataSubsystem::FindDialogueRow` 已存在。

缺失项：

- 只有占位引用，缺主线、5 条支线、探索点、G1-H 与 Demo 结算所需的大多数对话 Key。
- `Text_ZH_Hant` 与 `Text_EN` 均为 `待补`，尚无翻译回退验证；`Speaker=None` 的语义需明确是空说话人还是字面值。
- 未发现任务/探索/对话表在子系统外的实际调度、分支选择或状态持久化实现。

## 6. 下一轮前必须请作者确认的歧义点

1. `UXunRuleSubsystem` 与 `UXunGhostSubsystem` 已存在，下一轮应做增量补全；请确认不重建、不替换既有基础实现。
2. R1-01 跟走 5 m 的起算点、夜间假人对话完成条件与解除方式。
3. R1-02 “屋檐/祠堂/土地庙 3 步”的体积与距离口径、唤名监听及 F 应答判定。
4. R1-03 与当前饮酒系统的边界：主线“仅装瓶取样”与快捷饮酒如何区分；醉意 `+15` 是否独立结算，避免与酒系统重复加减或误改五档。
5. R1-04 第二月事件源、15 秒计时起点、谷垛/槐树枝/屋顶/后山坡高处体积及二段跳认定。
6. G1-H 的 `TruthType=Genuine` 是否确认（旧文档注明由剧情推断、待确认）；实际载体究竟为「香炉底」还是「供桌下」。
7. `OnRetributionDue` 到期后各规则具体效果由谁执行，既有 180 秒与复苏二减半是否原样保留。
8. 第一章主线 Quest 的行 ID、阶段定义、与 Hy 占位栏对应关系、分支与奖励存档结构；5 条支线 `StateFlow/BranchFlags` 的统一格式。
9. 探索点/宝箱的结构化前置、发现与奖励字段，E17/G1-H 载体统一后再落地。
10. 对话 Key 全量来源、简繁英译文、`Speaker=None` 语义、缺 key/缺语言回退策略。

本轮未实现 `UXunRuleSubsystem`、`UXunGhostSubsystem`、Quest/Explore/Dialogue 状态机，也未编造或修改任何剧情、触发器或规则数值。

## 7. R1-01～04 触发器增量（2026-12-29）

### 7.1 边界与实现方式

- 仅增量修改现有 `UXunRuleSubsystem`，保留规则收集、暗记、180 秒延迟、复苏二减半和土地庙消账逻辑。
- 未修改 `UXunWineSubsystem`、`AXunPlayerCharacter`、`AXunCombatHUD`、战斗/体力/格挡数值、`IMC_Prologue`、`IMC_Combat`、蓝图输入资产或任何 `.umap`。
- 由于本轮禁止增加关卡触发体积，场景感知以正式 UFUNCTION 接口接入：跟走距离、夜间假人对话、离檐步数、唤名应答、村落消费、第二月与高处。探针调用的是同一组业务入口，不是另写演示函数。
- 触发阈值从 `DT_Rules.TriggerDesc` 读取数字（5m、3步、15秒），延迟从 `RetributionDelaySeconds` 读取 180 秒，未在 C++ 硬编码这些业务值。
- `EXunVillageConsumableType::OwnWine` 明确忽略 R1-03；池水、供果、村民食物分别登记 R1-03。
- `OnRetributionDue` 在 `Initialize` 绑定接收日志，在 `Deinitialize` 解绑；接收后按规则行读取 `RetributionDesc` 与 `CounterplayDesc` 原文。
- 本轮未跨白名单实现 HUD 变灰、敌潮生成或伤害结算改动；到期事件与原文效果/破法已接通，后续执行端仍由相应系统消费。

### 7.2 改动文件

| 文件 | 改动 |
| --- | --- |
| `Source\XunGame\Systems\XunRuleSubsystem.h` | 新增消费类型枚举和 12 个场景触发/计时/状态接口。 |
| `Source\XunGame\Systems\XunRuleSubsystem.cpp` | 实现跟走累计、夜间对话、离檐/应答、村落食物、第二月计时与高处破法、G1-H 收录、重复暗记拦截和到期接收日志。 |
| `Docs\CSV\rules_ch1.csv` | G1-H `TriggerDesc` 改为「刻在E17祠堂香炉底（香灰下），不参与判罚（bEnforceable = false）」。 |
| `Content\Data\DT_Rules.uasset` | 仅重导该表，E17 文本与 `bEnforceable=false` 已核验。 |
| `Docs\Scripts\setup_m4_rule_triggers.py` | 新增单表导入与 G1-H 校验脚本，未触碰其他数据表。 |
| `Saved\Temp\m4_r3_kimi\probe_rule_triggers.py` | 新增独立运行期探针。 |
| `Saved\Temp\m4_r3_kimi\probe_rule_enum.py` | 新增枚举名诊断探针。 |
| `Docs\M4_第5轮_Kimi_空中禁喝与规则盘点交接单.md` | 追加本节。 |

新增主要接口（`XunRuleSubsystem.h:96-132`）：

```cpp
bool NotifyVillagerFollowMovement(float DistanceDeltaCm, bool bDaytime);
void NotifyVillagerFollowStopped();
bool NotifyPuppetDialogueCompleted(bool bNighttime);
bool NotifyPlayerLeftShelterAtNight(int32 StepCount);
void NotifyPlayerEnteredShelter();
bool NotifyNameCalledAndAnsweredAtNight();
bool NotifyVillageConsumableUsed(EXunVillageConsumableType ConsumableType);
bool NotifySecondMoonRaised();
bool NotifyPlayerReachedHighGround();
bool NotifyG1HFound();
void TickRuleTriggers(float DeltaSeconds);
float GetSecondMoonRemainingSeconds() const;
float GetVillagerFollowDistanceCm() const;
```

消费类型：`LeesPoolWater / Offering / VillagerFood / OwnWine`。

### 7.3 原始编译与导表结果

构建日志：`Saved\Logs\build_m4_rule_triggers.out.log`

```text
[2/5] Compile [x64] XunRuleSubsystem.cpp
[4/5] Link [x64] UnrealEditor-XunGame.dll
[5/5] WriteMetadata XunProjectEditor.target [NoUba]
Total time in Unreal Build Accelerator local executor: 76.03 seconds
Result: Succeeded
```

导表日志：`Saved\Logs\setup_m4_rule_triggers.log`

```text
[2026.12.29-13.26.16:984][  2]LogPython: RULE_SETUP SUCCESS rows=5 G1-H enforceable=False carrier=E17祠堂香炉底
```

### 7.4 运行期探针原始关键日志

日志：`Saved\Logs\probe_m4_rule_triggers.log`

R1-01 跟走超过 5m 与夜间假人对话：

```text
[2026.12.29-13.35.26:252][  2]LogTemp: Warning: [XunRule] trigger row=R1-01 follow_distance=550.000 threshold=500.000
[2026.12.29-13.35.26:252][  2]LogTemp: Warning: [XunRule] violation registered row=R1-01 remaining=180.000
[2026.12.29-13.35.26:254][  2]LogTemp: Warning: [XunRule] trigger row=R1-01 puppet_dialogue
[2026.12.29-13.35.26:254][  2]LogTemp: Warning: [XunRule] violation registered row=R1-01 remaining=180.000
```

R1-02 离檐 3 步与唤名应答：

```text
[2026.12.29-13.35.26:256][  2]LogTemp: Warning: [XunRule] trigger row=R1-02 shelter_steps=3 threshold=3
[2026.12.29-13.35.26:256][  2]LogTemp: Warning: [XunRule] violation registered row=R1-02 remaining=180.000
[2026.12.29-13.35.26:258][  2]LogTemp: Warning: [XunRule] trigger row=R1-02 name_answered
[2026.12.29-13.35.26:258][  2]LogTemp: Warning: [XunRule] violation registered row=R1-02 remaining=180.000
```

R1-03 三种村落消费、快捷栏自有酒不违规：

```text
[2026.12.29-13.35.26:260][  2]LogTemp: Warning: [XunRule] trigger row=R1-03 consumable=0
[2026.12.29-13.35.26:260][  2]LogTemp: Warning: [XunRule] violation registered row=R1-03 remaining=180.000
[2026.12.29-13.35.26:260][  2]LogTemp: Warning: [XunRule] trigger row=R1-03 consumable=1
[2026.12.29-13.35.26:260][  2]LogTemp: Warning: [XunRule] violation registered row=R1-03 remaining=180.000
[2026.12.29-13.35.26:262][  2]LogTemp: Warning: [XunRule] trigger row=R1-03 consumable=2
[2026.12.29-13.35.26:262][  2]LogTemp: Warning: [XunRule] violation registered row=R1-03 remaining=180.000
[2026.12.29-13.35.27:071][627]LogTemp: [XunRule] own wine ignored row=R1-03
[2026.12.29-13.35.27:071][627]LogPython: RULE PASS quickslot drink heals and increases drunkenness without R1-03 drunk=24.731252670288086
```

G1-H 不判罚：

```text
[2026.12.29-13.35.26:262][  2]LogTemp: Warning: [XunRule] hidden rule found row=G1-H enforceable=false
[2026.12.29-13.35.26:262][  2]LogPython: RULE PASS G1-H collected without mark 
[2026.12.29-13.35.26:264][  2]LogTemp: Warning: [XunRule] violation rejected row=G1-H reason=not_enforceable_or_delay value=0.000
[2026.12.29-13.35.26:264][  2]LogPython: RULE PASS G1-H registration rejected 
```

R1-04 第二月、提前高处破法与超时触发：

```text
[2026.12.29-13.35.26:264][  2]LogTemp: Warning: [XunRule] second moon raised grace=15.000
[2026.12.29-13.35.26:265][  2]LogTemp: Warning: [XunRule] second moon countered by high ground
[2026.12.29-13.35.26:269][  2]LogTemp: Warning: [XunRule] second moon raised grace=15.000
[2026.12.29-13.35.26:269][  2]LogTemp: Warning: [XunRule] trigger row=R1-04 no_high_ground elapsed=15.100
[2026.12.29-13.35.26:269][  2]LogTemp: Warning: [XunRule] violation registered row=R1-04 remaining=180.000
```

`OnRetributionDue` 四类原文效果与破法接收：

```text
[2026.12.29-13.35.27:212][917]LogTemp: Warning: [XunRule] retribution received row=R1-01 effect=被引至假人堆或围困 60 s counterplay=不跟走、不接陌生东西
[2026.12.29-13.35.27:565][628]LogTemp: Warning: [XunRule] retribution received row=R1-02 effect=刷出借皮客追猎；应答后假人变主角外貌 60 s counterplay=躲屋檐、不应答
[2026.12.29-13.35.27:910][325]LogTemp: Warning: [XunRule] retribution received row=R1-03 effect=画面变灰、醉意 +15、受伤 +20% counterplay=主线仅装瓶取样
[2026.12.29-13.35.28:266][ 41]LogTemp: Warning: [XunRule] retribution received row=R1-04 effect=全屏“月照”伤害 + 假人围猎 counterplay=提前记高处或二段跳上祠堂顶
[2026.12.29-13.35.28:473][443]LogPython: RULE_TOTAL pass=23 fail=0
```

结果文件：`Saved\Temp\m4_r3_kimi\rule_trigger_results.json`。

### 7.5 0 注释与保护边界

- `XunRuleSubsystem.h/.cpp` 的 `//`、`/*`、`*/` 命中均为 `0`。
- `setup_m4_rule_triggers.py`：`HASH 0 DOCSTRINGS 0`。
- `probe_rule_triggers.py`、`probe_rule_enum.py`：均 `HASH 0 DOCSTRINGS 0`。
- `IMC_Prologue`、`IMC_Combat`、`DT_CombatMoves`、三张保护关卡、HUD 与酒子系统文件未修改。
- 探针只验证触发、暗记、计时与到期事件，不替代作者对实际场景跟走、离檐、第二月和食物交互的实机复核。

---

## 8. M5 第 1 轮 DS：动画导入与状态机（阻塞交接，2026-12-29 晚）

### 8.1 本轮已落地（已验证）

- 新增 `Source\XunGame\Character\XunAnimInstance.h`、`XunAnimInstance.cpp`：`UXunAnimInstance : UAnimInstance`，`NativeUpdateAnimation` 从 Owner `AXunPlayerCharacter` 读 `GetVelocity().Size2D()` 与 `IsBlocking()`，暴露只读属性 `Speed`、`bBlocking` 给 AnimBP。0 注释。
- 新增资产 `Content\Animations\ABP_Xun.uasset`：AnimBlueprint，target skeleton = `/Game/Characters/Mannequins/Meshes/SK_Mannequin`，父类 = `/Script/XunGame.XunAnimInstance`（已核验 uasset 内同时含 `XunAnimInstance` 与 `SK_Mannequin` 引用）。尚未写 AnimGraph / 状态机 / 变量读取节点。
- 编译：`D:\UE5\UE_5.9\Engine\Build\BatchFiles\Build.bat XunProjectEditor Win64 Development -Project=D:\XunProject\XunProject.uproject -WaitMutex -FromMsBuild` → `Result: Succeeded`（`[2/5] Compile XunAnimInstance.cpp`、`[3/5] Link UnrealEditor-XunGame.dll`）。
- 未改：`XunPlayerCharacter.h/.cpp`、规则子系统、HUD 数值、IMC_Prologue、体力/格挡数值表、BP_PlayerCharacter（AnimClass 仍是 ABP_Unarmed，未切到 ABP_Xun）。

### 8.2 阻塞：8 个 Mixamo FBX 无法以纯脚本方式导入成 Skeleton + AnimSequence

8 个文件在 `Content\Animations\mixamo\`（Idle / Walking / Running / Stand_To_Roll / Sword_And_Shield_Attack / Blocking / Hit_Reaction / Dying），Binary FBX、无 Geometry/Deformer（无皮肤、无 mesh）、130 个 LimbNode、371 条 AnimCurve。两条导入路径都验证失败：

- Interchange（UE5.9 默认）：`AssetImportTask` 空 options 走默认栈，`Saved\Logs\probe_m5_ic.log` 报 `Error: [...Idle.fbx...] 使用所选的管线选项，提供的源数据中没有要导入的内容`。原因（引擎源码）：
  - `InterchangeGenericAnimationPipeline.cpp` `AdjustSettingsForContext` 对“纯关节动画（无蒙皮 mesh 节点）”强制 `bImportOnlyAnimations = true`；
  - 同文件 `ExecutePipeline` L559 起：`bImportOnlyAnimations && !IsSkeletonValid()` 直接 return；`bImportOnlyAnimations` 为 true 时若没有 SkeletonFactoryNode，也不会走到 L723 的“按指定骨架建 SkeletonFactoryNode”分支；没有 SkeletonFactoryNode 就不会生成 AnimSequence factory node（L609/L738）。
  - 结论：Interchange 的纯动画导入必须显式指定一个已存在的 Skeleton，而工程里只有 SK_Mannequin，骨骼名（pelvis/spine_01…）与 mixamorig:* 零匹配，过不了 `DoesSkeletalAnimationTargetSkeleton`。
- 旧 FbxFactory（`Interchange.FeatureFlags.Import.FBX 0`）：
  - `FBXIT_SKELETAL_MESH`：`FbxFactory.cpp` L449 `InterestingNodeCount = SkelMeshArray.Num()`，无 mesh 节点为 0 → 报“未能找到任何骨骼层级”，不会建骨架。
  - `FBXIT_Animation`：`FbxFactory.cpp` L875-880 必须已有 `ImportOptions->SkeletonForAnimation` 才调用 `ImportFbxAnimation`，不能从无骨架 FBX 新建 Skeleton。
- 已探过 API（`Saved\Temp\m5_ds\probe_*.py|json`）：IKRig/IKRetargeter/IKRetargetBatchOperation、AnimBlueprintToolset Graph DSL 可用；`USkeletonModifier` 需要带 MeshDescription 的 SkeletalMesh，不能凭空造骨架。

### 8.3 未完成（全部依赖 8.2 先解阻）

- 8 个 `AM_Idle / AM_Walking / AM_Running / AM_Roll / AM_LightAttack / AM_Block / AM_HitReaction / AM_Dying` 序列与重定向到 SK_Mannequin（IK Rig + IK Retargeter / 批量重定向）。
- `BS_XunLocomotion`（0/220/520 速度轴）、4 个蒙太奇（Roll/LightAttack/HitReaction/Dying）、`ABP_Xun` 状态机（Idle/Walk/Run 混合、Block 状态、蒙太奇触发、过渡时间）、BP_PlayerCharacter 指派蒙太奇槽位与 AnimClass、探针验证、编译后实机验手感。

### 8.4 解阻选项（需作者定）

1. 作者补 1 个**带皮肤的 Mixamo 角色 / T-pose FBX**（或任意一个 Mixamo 角色下载包里的 `*.fbx` 皮肤版）放进 `Content\Animations\mixamo\`：Interchange 可一次生成 Mixamo Skeleton + SkeletalMesh，再把 8 个动画导入该 Skeleton，之后 DS 用 IK Retargeter 重定向到 SK_Mannequin。
2. 作者在 UE 编辑器手动导入 8 个 FBX：若导入对话框允许 Skeleton 留空自动新建 Mixamo 骨架，就直接得到 8 个序列（命名对齐 AM_*），DS 接着做重定向 + AnimBP 状态机 + 蒙太奇 + 探针。
3. 接受降级：先用工程自带 Manny 的模板动画（`/Game/Characters/Mannequins/Anims/...`）做状态机 + 蒙太奇 + C++ 绑定与探针，Mixamo 动画到位后再替换资产。

### 8.5 本轮产物索引

- 代码：`Source\XunGame\Character\XunAnimInstance.h/.cpp`
- 资产：`Content\Animations\ABP_Xun.uasset`
- 探针：`Saved\Temp\m5_ds\probe_abp.py`、`probe_abp_save.py`、`probe_abp_make.py` 及对应 json；日志 `Saved\Logs\probe_m5_abp*.log`、`probe_m5_ic.log`
- 探针结果（已实测）：`unreal.XunAnimInstance` 可加载；`AnimBlueprintFactory` 设 `target_skeleton` + `parent_class` 后 `AssetTools.create_asset` 可生成并保存 AnimBlueprint。
