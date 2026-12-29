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
