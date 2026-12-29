# 《醺》M4 第 2 轮 · DS 操控收口与全量数据表交接单

- 工程：`D:\XunProject`（本机 UE 5.9，不锁引擎版本号；本轮未改 `XunProject.uproject` / `.Build.cs`）。
- 角色：DS（批量小活、C++ 数据 / 输入逻辑、CSV/DataTable 与自动化探针核对）。
- 开工核对：已读 `Docs\M4_第1轮_DS_键位迁移交接单.md`、`Docs\Scripts\脚本说明.txt`、`Docs\CSV\` 全部 12 张旧 CSV，以及 `Docs\计划书\游戏计划书_v2.4_UE5版.md` §9.2 / §9.3 与第四、六章相关条目（工作区无 v2.3 PDF 文件，v2.4 为当前最新定稿，§9.2 成就与 §9.3 清单与 v2.3 口径一致，DT_Skills 字段以本轮任务书列出的规范表头为准）。
- 边界声明：本轮**未触碰** `AXunCombatHUD`（`.h/.cpp` SHA-256 与开工前一致）、任何 UI 表现层代码/布局/蓝图、`IMC_Prologue`、`Content\*.umap`（`L_Ch01_Prologue` / `L_Test_M2_Movement` / `L_Test_M3_Enemies` 哈希与 mtime 未变）、`DT_CombatMoves` 及其中已验收数值、`Docs\CSV\combat_moves_config.csv`。所有新增/修改的 `.h/.cpp/.py` 均为 0 注释、0 docstring。

## 1. 已拍板硬口径执行情况

| 口径 | 执行结果 |
| --- | --- |
| 左键长按重击：`IA_LightAttack` 短按/点按轻击三连，长按达阈值重击；`Heavy` 招式逻辑/伤害/精力不变 | 已实现。阈值来自 `DT_MovementCombat` 新增列 `HeavyAttackHoldSeconds = 0.28`（不在 C++ 硬编码业务数值）；`Started` 进入按住计时，`Completed` 未达阈值触发 `Light1`/连招缓冲，`Tick` 达阈值立即 `StartAttack("Heavy")` 并清除按住态，使本次 `Completed` 不再出轻击；`Canceled` 仅取消。`DT_CombatMoves` 未改（`Heavy` 仍 65 伤害 / 22 精力 / 0.45s 前摇 / 0.16s 生效 / 0.55s 后摇）。 |
| 攻击/硬直/死亡/格挡期间不误触错乱 | `HandleLightAttackInput` 对 `!IsAttackAllowed / bGuardBroken / IsDead / bBlocking` 直接忽略；攻击进行中仅在连招窗口内缓冲下一段（沿用原逻辑），不进入按住计时；`HandleBlockStart`、`TriggerGuardBreak`、`HandlePlayerDeath`、`StartAttack` 均清理按住态；`TickLightAttackHold` 每帧复查状态，失效即取消。 |
| 停用独立疾跑触发（保留 `IA_Sprint` 资产与旧函数接口），第一章常速 520 cm/s | 已停用。`SetupPlayerInputComponent` 保留 `SprintAction` 绑定及 `HandleSprintStart/Stop` 函数（现为空操作，仅保持 `bSprinting=false` 并重算速度）；`ApplyMovementState` 删除 `SprintMultiplier` 乘算，`TickMovementAbilities` 删除疾跑体力消耗；`DT_MovementCombat.SprintMultiplier=1.35` 原值保留但不再生效；第一章 `MaxWalkSpeed` 恒为 `ChapterMoveSpeed=520`，序章仍 220。 |
| 保留其余键位与手感：右键格挡、Q/E/LeftCtrl 技能、C 压祟句、X 大招、Shift 翻滚、Space 跳、F 交互、R 复位、F1/F2 调试等 | `IMC_Combat`、`IMC_Prologue`、`IA_*`、`BP_PlayerCharacter` 资产本轮**未改**；`HeavyAttackAction / HandleHeavyAttackInput` 仍保留为独立空入口（当前 IMC 未映射）；`F2` 仍为 `#if !UE_BUILD_SHIPPING` 调试键。 |
| 不改已验收体力/格挡/战斗结算数值 | `DT_CombatMoves.uasset`、`combat_moves_config.csv` 完全未变；`DT_MovementCombat.uasset` 仅按任务要求新增 `HeavyAttackHoldSeconds` 列并重导，原 25 列数值逐项核对未变（1 行 `Default`）。格挡、破防 `1.2s`、空翻 `15` 等 C++ 逻辑未动。 |
| 成就 47、第 46/47 项仅标 `待补名`、第 47 项备注「鑫」专属 | `DT_Achievements` 47 行，1–45 使用 §9.2 已知成就名；`Ach_046`/`Ach_047` 的 `DisplayName=待补名`、`bHidden=True`；`Ach_047.Notes` 含「第 5 章隐藏真 Boss「鑫」专属隐藏成就」；全部 `UnlockCondition=待补`，未编造条件。 |
| 语言仅简/繁/英三语（禁日语/四语字段）；专有名词 `菸劇`、`浮生钱`、`祟`、`淮`；未定内容不编造 | `dialogues.csv` 表头严格为 `---,Key,Text_ZH_Hans,Text_ZH_Hant,Text_EN,Speaker,Notes`，无日语列；繁/英未定译文写 `待补`；`explores.csv` E11 使用 `菸劇`；`浮生钱`、`鑫` 等专有名词使用正确；未写入 `月` 原案说明、`G5-F` 原文、私人主角名来源等未定内容。 |
| 所有新增/修改 `.h/.cpp/.cs/.py` 0 注释、0 docstring；业务数值走 CSV → DataTable | 已扫描通过；`HeavyAttackHoldSeconds` 从 `DT_MovementCombat` 读取，新表行结构体默认值为 0/空占位，不硬编码业务数值。 |

## 2. 改动文件清单（逐条真实路径）

### 2.1 修改

| 路径 | 改动 |
| --- | --- |
| `D:\XunProject\Source\XunGame\Character\XunPlayerCharacter.h` | 新增 `HandleLightAttackCompleted / HandleLightAttackCanceled / TickLightAttackHold / ClearLightAttackHold` 声明与 `bLightAttackHeld / LightAttackHoldElapsed` 字段；保留原 `SprintAction`、`HeavyAttackAction`、`HandleSprintStart/Stop`、`HandleHeavyAttackInput`。 |
| `D:\XunProject\Source\XunGame\Character\XunPlayerCharacter.cpp` | 左键 `Started/Completed/Canceled` 三事件绑定与 tap/hold 判定；长按达阈值触发 `Heavy` 并清除按住态；格挡/破防/死亡/开招清理按住态；疾跑绑定保留但改为空操作、移除 `SprintMultiplier` 乘算与疾跑耗体力。 |
| `D:\XunProject\Source\XunGame\Core\XunTypes.h` | `FMovementCombatRow` 末尾新增 `float HeavyAttackHoldSeconds`；`FSkillRow` 末尾新增 `int32 UnlockChapter`；新增 `FClassRow / FExploreRow / FQuestRow / FAchievementRow / FFaceRow / FFireAspectRow / FSanityRow / FDialogueRow`（均继承 `FTableRowBase`，`UPROPERTY(EditAnywhere, BlueprintReadOnly)`）。 |
| `D:\XunProject\Source\XunGame\Core\XunDataSubsystem.h` | 新增 8 个表 Key 常量（`TableKeyClasses / Explores / Quests / Achievements / Faces / FireAspects / Sanity / Dialogues`）与 8 个 `Find*Row` 查询接口声明。 |
| `D:\XunProject\Source\XunGame\Core\XunDataSubsystem.cpp` | 实现 8 个新 Key 常量、8 个 `Find*Row`；`GetDefaultTableKeys()` 补齐 8 张新表（总计 22 张默认加载表）。 |
| `D:\XunProject\Docs\CSV\movement_combat_config.csv` | 末尾追加列 `HeavyAttackHoldSeconds`，`Default` 行填 `0.28`；原 25 列与数值逐字保留。 |
| `D:\XunProject\Content\Data\DT_MovementCombat.uasset` | 由 `setup_m4_batch_datatables.py` 重导：RowStruct `MovementCombatRow`，1 行 `Default`，含新列 `HeavyAttackHoldSeconds=0.28`。 |
| `D:\XunProject\Docs\Scripts\脚本说明.txt` | 更新为 M4 第 2 轮：登记根目录主脚本 `setup_m4_batch_datatables.py` 与归档清单、验证探针位置。 |
| `D:\XunProject\Docs\M4_第1轮_DS_键位迁移交接单.md` | 末尾追加一行指针指向本交接单。 |

### 2.2 新建

| 路径 | 说明 |
| --- | --- |
| `D:\XunProject\Docs\CSV\wines.csv` | 10 种酒表（`DT_Wines` 源表）。 |
| `D:\XunProject\Docs\CSV\classes.csv` | 4 基础派 + 2 客座职业 + 2 克制职业表（`DT_Classes` 源表）。 |
| `D:\XunProject\Docs\CSV\skills.csv` | 技能规范表头 + 2 条首版测试占位行（`DT_Skills` 源表）。 |
| `D:\XunProject\Docs\CSV\explores.csv` | 24 探索点 + 8 宝箱表（`DT_Explores` 源表）。 |
| `D:\XunProject\Docs\CSV\quests.csv` | 5 条 NPC 支线表（`DT_Quests` 源表）。 |
| `D:\XunProject\Docs\CSV\achievements.csv` | 47 行成就索引表（`DT_Achievements` 源表）。 |
| `D:\XunProject\Docs\CSV\faces.csv` | 百戏客可演脸谱规范表头 + 1 条禁用模板行（`DT_Faces` 源表）。 |
| `D:\XunProject\Docs\CSV\fire_aspects.csv` | 司烬客吞火戏火相规范表头 + 1 条模板占位行（`DT_FireAspects` 源表）。 |
| `D:\XunProject\Docs\CSV\sanity.csv` | 清明/失魂/换脸消耗表（`DT_Sanity` 源表）。 |
| `D:\XunProject\Docs\CSV\dialogues.csv` | 简/繁/英三语对话索引表 + 3 条已有验证文案占位行（`DT_Dialogues` 源表）。 |
| `D:\XunProject\Content\Data\DT_Wines.uasset` | 新建 DataTable，RowStruct `WineRow`，10 行。 |
| `D:\XunProject\Content\Data\DT_Classes.uasset` | 新建 DataTable，RowStruct `ClassRow`，8 行。 |
| `D:\XunProject\Content\Data\DT_Skills.uasset` | 新建 DataTable，RowStruct `SkillRow`，2 行占位。 |
| `D:\XunProject\Content\Data\DT_Explores.uasset` | 新建 DataTable，RowStruct `ExploreRow`，32 行。 |
| `D:\XunProject\Content\Data\DT_Quests.uasset` | 新建 DataTable，RowStruct `QuestRow`，5 行。 |
| `D:\XunProject\Content\Data\DT_Achievements.uasset` | 新建 DataTable，RowStruct `AchievementRow`，47 行。 |
| `D:\XunProject\Content\Data\DT_Faces.uasset` | 新建 DataTable，RowStruct `FaceRow`，1 行模板占位。 |
| `D:\XunProject\Content\Data\DT_FireAspects.uasset` | 新建 DataTable，RowStruct `FireAspectRow`，1 行模板占位。 |
| `D:\XunProject\Content\Data\DT_Sanity.uasset` | 新建 DataTable，RowStruct `SanityRow`，1 行。 |
| `D:\XunProject\Content\Data\DT_Dialogues.uasset` | 新建 DataTable，RowStruct `DialogueRow`，3 行占位。 |
| `D:\XunProject\Docs\Scripts\setup_m4_batch_datatables.py` | M4 第 2 轮一键导表主脚本（0 注释、0 docstring、`py_compile` 通过），导入/覆盖 11 张表并逐表输出 CSV/资产/结构体/行数/保存状态。 |
| `D:\XunProject\Docs\M4_第2轮_DS_操控收口与全量数据表交接单.md` | 本交接单。 |
| `D:\XunProject\Saved\Temp\m4_r2\probe_static.py` | 独立静态 DataTable 探针（`Saved\Temp\`，可清理）。 |
| `D:\XunProject\Saved\Temp\m4_r2\probe_runtime.py` | 独立运行期输入/数据表探针（`Saved\Temp\`，可清理）。 |
| `D:\XunProject\Saved\Temp\m4_r2\probe_fs.py` | 独立文件哈希/时间戳/0 注释/CSV 表头探针（`Saved\Temp\`，可清理）。 |

### 2.3 未改动（哈希与开工前一致）

`Content\Input\IMC_Prologue.uasset`、`IMC_Default.uasset`、`IMC_Combat.uasset`、`IA_Sprint.uasset`、`IA_HeavyAttack.uasset`、`IA_LightAttack.uasset` 等全部既有 `IA_*`；`Content\L_Ch01_Prologue.umap`、`L_Test_M2_Movement.umap`、`L_Test_M3_Enemies.umap`；`DT_CombatMoves.uasset`；其余 10 张旧 DataTable（`DT_Bosses / DT_Ghosts / DT_HeightBands / DT_InteractPoints / DT_Monsters / DT_PrologueConfig / DT_Realms / DT_Rules / DT_UIStyleTokens / DT_VisualPalette`）；`Docs\CSV` 下 11 张旧 CSV（除 `movement_combat_config.csv` 新增列外）；`Source\XunGame\UI\XunCombatHUD.h/.cpp`；`XunPlayerController.h/.cpp`、`XunEnemyBase.h/.cpp` 等本轮未触碰。

## 3. 全量 DataTable 清单（本轮新增 10 张 + 更新 1 张；全工程共 22 张）

| 资产路径 | CSV | RowStruct（UHT 反射名） | 行数 | 占位项 / 说明 |
| --- | --- | --- | --- | --- |
| `/Game/Data/DT_MovementCombat`（更新） | `movement_combat_config.csv` | `/Script/XunGame.MovementCombatRow` | 1 | 新增 `HeavyAttackHoldSeconds=0.28`；原 25 列/数值未改；`SprintMultiplier=1.35` 保留但 C++ 不再应用。 |
| `/Game/Data/DT_Wines` | `wines.csv` | `/Script/XunGame.WineRow` | 10 | 浊酒/青梅酿/高粱烧（SelfBrewed）、烧刀子/竹叶青/女儿红/醉仙酿（Shop）、雷音酒/黄泉酿（DropOrRecipe）、忘川醪（StoryLimited）；`EffectValue=0`、`DrunkennessDelta=0`、`Price=0`、`EffectDesc=首版占位：基础效果与数值待作者细化`；`RecipeSource` 按计划书来源摘要填写，烧刀子酒方未细化标「酒方待细化」。 |
| `/Game/Data/DT_Classes` | `classes.csv` | `/Script/XunGame.ClassRow` | 8 | 4 基础派（剑修/酒修/体修/旁门，`UnlockChapter=1`）+ 2 客座（司烬客/百戏客，`UnlockChapter=2`，第 2 章后酒肆任务/20 级转派）+ 2 克制（拆戏人/熄炉人，`UnlockChapter=0`，`UnlockCondition` 标 M5 试炼关一周目通关解锁）；`PassiveSummary=待补（首版占位）`；资源名：灵力（基础四派）/ 火粮（司烬客）/ 戏谱/清明（百戏客）/ 饱胀（拆戏人）/ 炉垢（熄炉人）。 |
| `/Game/Data/DT_Skills` | `skills.csv` | `/Script/XunGame.SkillRow` | 2 | 规范列：`DisplayName / OwnerId / Kind / DamageMultiplier / SpiritCost / CooldownSeconds / HeightBandTag / bAirCast / UnlockChapter`；首版测试占位行 `Skill_Placeholder_Active`（Active / SwordCultivator）与 `Skill_Placeholder_Ultimate`（Ultimate / WineCultivator）；倍率/灵力/冷却/解锁章节均 `0`，高度标签 `legacy_all`，未编造正式技能名与数值。 |
| `/Game/Data/DT_Explores` | `explores.csv` | `/Script/XunGame.ExploreRow` | 32 | `E01–E24`（EntryKind=`ExplorationPoint`）+ `B01–B08`（EntryKind=`Chest`）；字段 `EntryKind / DisplayName / SubArea / InteractType / RelatedDesc`；E11 使用专有名词 `菸劇`；宝箱名采用「普通/上锁/隐藏宝箱 B0x」通用占位，不编造正式名。 |
| `/Game/Data/DT_Quests` | `quests.csv` | `/Script/XunGame.QuestRow` | 5 | `Quest_ChenLaoshu / Quest_AShou / Quest_BaiWu / Quest_Qingyangzi / Quest_LaoZhou`；字段 `DisplayName / TriggerNpc / NpcRole / StepSummary / RewardSummary / StateFlow / BranchFlags / bStateMachineImplemented`；状态机仅占位字符串（如 `NotStarted>InProgress>Completed`），`bStateMachineImplemented=False`；陈老栓 `BranchFlags=如实告知;瞒着`。 |
| `/Game/Data/DT_Achievements` | `achievements.csv` | `/Script/XunGame.AchievementRow` | 47 | `Ach_001–Ach_047`，`Index=1..47`；1–29 分类「主线与章节」，30–47 分类「收集、系统、彩蛋与隐藏」；1–45 为 §9.2 已知名；`Ach_046/047` `DisplayName=待补名`、`bHidden=True`；`Ach_047.Notes=第 5 章隐藏真 Boss「鑫」专属隐藏成就；名称与解锁条件待补`；全部 `UnlockCondition=待补`。 |
| `/Game/Data/DT_Faces` | `faces.csv` | `/Script/XunGame.FaceRow` | 1 | 表头 `EnemyId / BaseSkillId / TrickPool / performable / Notes`；1 条禁用模板行 `Face_Template_Disabled`（`performable=False`，Notes 标 `performable=0 占位；正式条目待 M5 补齐`）；未编造可演敌人数据。 |
| `/Game/Data/DT_FireAspects` | `fire_aspects.csv` | `/Script/XunGame.FireAspectRow` | 1 | 表头 `DisplayName / BaseSkillId / KillMovePool / burnable / Notes`；1 条模板占位行 `FireAspect_Template_Disabled`（`burnable=False`，Notes 标 `burnable=0；正式火相与杀式池待 M5 补齐`）；未编造火相/杀式数据。 |
| `/Game/Data/DT_Sanity` | `sanity.csv` | `/Script/XunGame.SanityRow` | 1 | `Sanity_Default`：`BaseQingmingMax=100`、`BaixikeQingmingMax=125`、`SoulLossDurationSeconds=8.0`、`FaceChangeCost=10`；`RecoverySources=待补`。 |
| `/Game/Data/DT_Dialogues` | `dialogues.csv` | `/Script/XunGame.DialogueRow` | 3 | 表头严格 `---,Key,Text_ZH_Hans,Text_ZH_Hant,Text_EN,Speaker,Notes`（无日语/四语列）；3 条占位：`Rule_R1_01`（已验收规则原文）、`PressLine_SwapFace`（已验收压祟句「脸不对，别看」）、`Interact_IP_NoticeBoard`（已验收提示「[F] 查看告示板」）；繁/英均 `待补`。 |

**旧 12 张表（均成功加载，除 `DT_MovementCombat` 按任务更新外其余哈希未变）**：`DT_Realms=1`、`DT_Monsters=6`、`DT_Bosses=2`、`DT_Rules=5`、`DT_Ghosts=1`、`DT_HeightBands=6`、`DT_InteractPoints=5`、`DT_PrologueConfig=1`、`DT_VisualPalette=20`、`DT_UIStyleTokens=54`、`DT_CombatMoves=10`、`DT_MovementCombat=1`。

**`UXunDataSubsystem` 注册与查询**：
- 默认表 Key 共 22 个：原 14 个（`DT_Realms / Monsters / Bosses / Wines / Skills / Rules / Ghosts / HeightBands / InteractPoints / PrologueConfig / VisualPalette / UIStyleTokens / MovementCombat / CombatMoves`）+ 新增 8 个（`DT_Classes / Explores / Quests / Achievements / Faces / FireAspects / Sanity / Dialogues`）。
- 新增查询辅助：`FindClassRow / FindExploreRow / FindQuestRow / FindAchievementRow / FindFaceRow / FindFireAspectRow / FindSanityRow / FindDialogueRow`；`FindWineRow / FindSkillRow` 原已存在。
- 运行期探针实测 `UXunDataSubsystem` 已自动加载全部 22 张表且行数正确（见 §5.3）。

## 4. 任务 A 实现说明（长按重击 + 停用独立疾跑）

### 4.1 左键点按轻击 / 长按重击

- 输入资产未改：`IMC_Combat` 仍为 `IA_LightAttack → LeftMouseButton`；`BP_PlayerCharacter` 仍绑定 `light_attack_action=IA_LightAttack`、`heavy_attack_action=IA_HeavyAttack`、`sprint_action=IA_Sprint` 等原绑定。
- `XunPlayerCharacter.cpp::SetupPlayerInputComponent` 对 `LightAttackAction` 绑定三个事件：
  - `ETriggerEvent::Started → HandleLightAttackInput`
  - `ETriggerEvent::Completed → HandleLightAttackCompleted`
  - `ETriggerEvent::Canceled → HandleLightAttackCanceled`
- 状态流：
  1. **点按/短按（<阈值）**：`Started` 记录 `bLightAttackHeld=true, LightAttackHoldElapsed=0`；未达阈值即 `Completed` 时调用 `StartAttack(FirstLightAttackRow)`（轻击一段）；攻击进行中再按（在 `ComboWindowStart..ComboWindowEnd` 内）仍按原逻辑把 `NextComboRow` 写入 `BufferedComboRow`，实现 `Light1 → Light2 → Light3`。
  2. **长按（≥阈值）**：`TickLightAttackHold` 每帧累加；达到 `MovementConfig.HeavyAttackHoldSeconds`（CSV `0.28s`）后立即 `ClearLightAttackHold()` 并 `StartAttack(HeavyAttackRow)`；随后松键时 `bLightAttackHeld` 已为 false，`Completed` 直接返回，不会补出轻击。
  3. **取消与异常状态**：`Canceled` 仅清理按住态不攻击；`bBlocking / bGuardBroken / IsDead / !IsAttackAllowed / AttackPhase != None` 时 `Started` 直接忽略；`HandleBlockStart / TriggerGuardBreak / HandlePlayerDeath / StartAttack` 清理按住态；`TickLightAttackHold` 每帧校验状态，失效即取消。
  4. 旧独立重击入口 `HandleHeavyAttackInput` 保留（当前 IMC_Combat 无 `IA_HeavyAttack` 映射），并补 `bBlocking` 防护；`Heavy` 行仍走原 `StartAttack(HeavyAttackRow)`，只消耗原 `DT_CombatMoves` 的伤害/精力/前摇/生效/后摇。
- 业务数值全部来自 `DT_MovementCombat / DT_CombatMoves`：C++ 仅在结构体默认值写 `0.0f`；若 `DT_MovementCombat` 未加载则 `HandleLightAttackInput` 直接忽略并保留既有配置错误日志。

### 4.2 停用独立疾跑

- `XunPlayerCharacter.h` 保留 `SprintAction` 属性与 `HandleSprintStart/Stop` 私有函数；`SetupPlayerInputComponent` 保留两事件绑定，但函数体现在只执行 `bSprinting=false; ApplyMovementState();`（不再检查体力、不再置真）。
- `ApplyMovementState`：删除 `TargetSpeed *= MovementConfig.SprintMultiplier`，并强制 `bSprinting=false`；`TargetSpeed = bChapterMovementMode ? ChapterSpeed : PrologueSpeed`。
- `TickMovementAbilities`：删除 `TryConsumeSprint` 体力消耗段，末尾强制 `bSprinting=false`。
- `DT_MovementCombat` 的 `SprintMultiplier=1.35` 数值保留（未改已验收列），仅不再参与速度计算。

## 5. 编译、导表与探针验证

### 5.1 编译

- 命令：`D:\UE5\UE_5.9\Engine\Build\BatchFiles\Build.bat XunProjectEditor Win64 Development -Project="D:\XunProject\XunProject.uproject" -WaitMutex -NoHotReloadFromIDE`
- 日志：`D:\XunProject\Saved\Logs\build_m4_round2_ds.log`
- 关键行：`[1/8] Compile [x64] XunDataSubsystem.cpp`、`[4/8] Compile [x64] XunPlayerCharacter.cpp`、`[6/8] Link [x64] UnrealEditor-XunGame.lib`、`[7/8] Link [x64] UnrealEditor-XunGame.dll`、**`Result: Succeeded`**（exit 0）。

### 5.2 一键导表

- 脚本：`D:\XunProject\Docs\Scripts\setup_m4_batch_datatables.py`（0 `#`、0 docstring、`py_compile` 通过）。
- 执行：`UnrealEditor-Cmd.exe "D:\XunProject\XunProject.uproject" -unattended -nosplash -ExecutePythonScript="D:\XunProject\Docs\Scripts\setup_m4_batch_datatables.py" -Abslog="D:\XunProject\Saved\Logs\setup_m4_batch_datatables.log"`（exit 0，约 40s）。
- 结果：`SETUP SUMMARY: success=11 failed=0`；逐表输出（日志原文节选）：

```text
IMPORT DT_MovementCombat csv=D:/XunProject/Docs/CSV/movement_combat_config.csv asset=/Game/Data/DT_MovementCombat struct=/Script/XunGame.MovementCombatRow rows=1 saved=True names=Default
IMPORT DT_Wines csv=D:/XunProject/Docs/CSV/wines.csv asset=/Game/Data/DT_Wines struct=/Script/XunGame.WineRow rows=10 saved=True ...
IMPORT DT_Classes csv=D:/XunProject/Docs/CSV/classes.csv asset=/Game/Data/DT_Classes struct=/Script/XunGame.ClassRow rows=8 saved=True ...
IMPORT DT_Skills csv=D:/XunProject/Docs/CSV/skills.csv asset=/Game/Data/DT_Skills struct=/Script/XunGame.SkillRow rows=2 saved=True names=Skill_Placeholder_Active,Skill_Placeholder_Ultimate
IMPORT DT_Explores csv=D:/XunProject/Docs/CSV/explores.csv asset=/Game/Data/DT_Explores struct=/Script/XunGame.ExploreRow rows=32 saved=True ...
IMPORT DT_Quests csv=D:/XunProject/Docs/CSV/quests.csv asset=/Game/Data/DT_Quests struct=/Script/XunGame.QuestRow rows=5 saved=True ...
IMPORT DT_Achievements csv=D:/XunProject/Docs/CSV/achievements.csv asset=/Game/Data/DT_Achievements struct=/Script/XunGame.AchievementRow rows=47 saved=True ...
IMPORT DT_Faces csv=D:/XunProject/Docs/CSV/faces.csv asset=/Game/Data/DT_Faces struct=/Script/XunGame.FaceRow rows=1 saved=True names=Face_Template_Disabled
IMPORT DT_FireAspects csv=D:/XunProject/Docs/CSV/fire_aspects.csv asset=/Game/Data/DT_FireAspects struct=/Script/XunGame.FireAspectRow rows=1 saved=True names=FireAspect_Template_Disabled
IMPORT DT_Sanity csv=D:/XunProject/Docs/CSV/sanity.csv asset=/Game/Data/DT_Sanity struct=/Script/XunGame.SanityRow rows=1 saved=True names=Sanity_Default
IMPORT DT_Dialogues csv=D:/XunProject/Docs/CSV/dialogues.csv asset=/Game/Data/DT_Dialogues struct=/Script/XunGame.DialogueRow rows=3 saved=True names=Interact_IP_NoticeBoard,PressLine_SwapFace,Rule_R1_01
SETUP SUMMARY: success=11 failed=0
```

- 完整日志：`D:\XunProject\Saved\Logs\setup_m4_batch_datatables.log`。

### 5.3 独立静态探针（新进程重新加载 DataTable）

- 脚本：`D:\XunProject\Saved\Temp\m4_r2\probe_static.py`
- 命令：`UnrealEditor-Cmd.exe "D:\XunProject\XunProject.uproject" -unattended -nosplash -ExecutePythonScript="D:\XunProject\Saved\Temp\m4_r2\probe_static.py" -Abslog="D:\XunProject\Saved\Logs\probe_m4_r2_static.log"`（exit 0）
- 结果：**`STATIC_TOTAL pass=110 fail=0`**
  - 22 张 DataTable 全部加载成功，RowStruct 全部匹配，行数全部正确；
  - `DT_Wines=10` 名称/分类/占位值/配方来源；`DT_Classes=8` 分类 4/2/2、章节 `[0,0,1,1,1,1,2,2]`；`DT_Skills=2` 列齐全；`DT_Explores=32`（24+8）；`DT_Quests=5`（5 位 NPC）；`DT_Achievements=47`（1–45 名称逐项一致、46/47 `待补名` 且仅二者 `bHidden=True`、47 Notes 含「鑫」）；`DT_Faces` 含 `performable` 且模板行为 False；`DT_FireAspects` 含 `burnable` 且模板行为 False；`DT_Sanity` 100/125/8.0/10；`DT_Dialogues` 仅 6 个三语字段、无日语列、3 行 Key 与行名一致；
  - `DT_MovementCombat` 原 25 列数值逐项不变 + `HeavyAttackHoldSeconds=0.28`；`DT_CombatMoves` 已验收行（Light1/2/3、Heavy、Block、Boss_Slam）数值不变。
- 日志：`D:\XunProject\Saved\Logs\probe_m4_r2_static.log`。

### 5.4 独立运行期探针（`-game` 输入注入 + 数据表加载）

- 脚本：`D:\XunProject\Saved\Temp\m4_r2\probe_runtime.py`
- 命令（注意避免 MSYS 路径转换）：`UnrealEditor-Cmd.exe "D:\XunProject\XunProject.uproject" /Game/L_Test_M2_Movement -game -nullrhi -nosound -unattended -ExecCmds="py D:/XunProject/Saved/Temp/m4_r2/probe_runtime.py" -Abslog="D:\XunProject\Saved\Logs\rt_m4_r2_probe.log"`（exit 0，无遗留进程）
- 结果：**`RT_TOTAL pass=7 fail=0`**
  - `DataSubsystem loaded 22 default tables missing=[] counts={...}`（22/22，含全部新旧表及正确行数）；
  - `sprint disabled and chapter speed cap 520 {'mode': 'Ch1', 'speed': 520.0, 'max_speed': 520.0, 'sprint': 'N'}`（同时按住 `IA_Sprint + IA_Move` 约 0.6s 采样：`Speed=520/520`、`Sprint=N`、体力仍 100/100，未乘 1.35）；
  - `blocking blocks light attack misfire`（格挡期间左键点按不触发攻击，`Block=Y`、`Atk=Idle`）；
  - `combo Light1 then Light2 then Light3 light1=True light2=True light3=True`；
  - `long hold triggers Heavy only without light followup heavy_seen=True row=Heavy ...`；
  - 日志中实际攻击序列（原文）：
```text
[XunCombat] light press hold_threshold=0.280
[XunCombat] light tap held=0.070s
[XunCombat] attack start Light1 dmg=22 cost=8 windup=0.12 active=0.10 recovery=0.22
[XunCombat] combo buffered next=Light2 at 0.14s
[XunCombat] attack start Light2 dmg=26 cost=8 windup=0.12 active=0.10 recovery=0.24
[XunCombat] combo buffered next=Light3 at 0.14s
[XunCombat] attack start Light3 dmg=38 cost=12 windup=0.18 active=0.12 recovery=0.38
[XunCombat] light press hold_threshold=0.280
[XunCombat] heavy hold triggered held=0.280s
[XunCombat] attack start Heavy dmg=65 cost=22 windup=0.45 active=0.16 recovery=0.55
```
  - 长按期间 `held=0.280s` 触发 `Heavy` 后无任何 `light tap` / 轻击后续；`Heavy` 后摇结束后状态回 `Idle`；格挡测试段无 `attack start`。
- 日志：`D:\XunProject\Saved\Logs\rt_m4_r2_probe.log`。运行期探针使用 Enhanced Input 注入（非物理鼠标），操作手感仍需作者 PIE 实机复核。

### 5.5 文件哈希 / 时间戳 / 0 注释独立探针

- 脚本：`D:\XunProject\Saved\Temp\m4_r2\probe_fs.py`；日志：`D:\XunProject\Saved\Logs\probe_m4_r2_fs.log`；结果：**`FS_TOTAL pass=69 fail=0`**。
- 受保护文件与开工前基线逐字节一致：
  - `Content\Input\IMC_Prologue.uasset`：SHA-256 `b0bb2d251de0c15bdcdc1432cc33088186de000e608d1804d75f3d2ae923b9fd`（未变）；
  - `Content\L_Ch01_Prologue.umap`：SHA-256 `8f5941b4a8b67b4786cbd129ce8a76e34a598739b86f1909753918f28b5cb97f`，mtime `2026-12-28 23:53:33`（未变）；
  - `Content\L_Test_M2_Movement.umap`：SHA-256 `582f327b6c149335abbdec14ab36dc9d7aa670da18b284b863579f805d97cdcc`，mtime `2026-12-29 00:12:35`（未变）；
  - `Content\L_Test_M3_Enemies.umap`：SHA-256 `b8ae7e2262551ba28eeaecba2f6d751133f754712d91ad8f1643bf4e04c3ad23`，mtime `2026-12-29 00:40:07`（未变）；
  - `Content\Data\DT_CombatMoves.uasset`：SHA-256 `dfda28aca93e976beaab36b94bab903775b3c616edffef96ba440a8c8ed7985c`（未变）；
  - `Source\XunGame\UI\XunCombatHUD.h`：`2208a6b38b47f470...5941`（未变）；`XunCombatHUD.cpp`：`e0ec793bcc6cc711...7e75`（未变）；
  - `IMC_Default / IMC_Combat / IA_Sprint / IA_HeavyAttack / IA_LightAttack` 与其余 10 张旧 DataTable 哈希全部未变；11 张旧 CSV 的 SHA-1 全部未变。
  - 预期变化：`DT_MovementCombat` 已更新（`9a53c4670d4eabe...`）；新增 10 张 DataTable；`Content\Data` 共 22 个 `.uasset`。
- 0 注释 0 docstring 扫描：
  - `XunTypes.h / XunDataSubsystem.h / XunDataSubsystem.cpp / XunPlayerCharacter.h / XunPlayerCharacter.cpp`：`//`、`/*`、`*/` 命中 0；
  - `setup_m4_batch_datatables.py`、`probe_static.py`、`probe_runtime.py`、`probe_fs.py`：`#` 字符 0，AST docstring 0；
  - 其余未改动文件保持原状。

## 6. 明确验收声明

> **机器绿灯 ≠ 验收通过，需作者实机复核左键点按轻击 / 长按重击 / 520 常速手感。**

自动化验证覆盖了数据、代码编译、输入注入行为、关键日志序列、落盘与受保护文件校验，但无法替代真实鼠标/键盘在 PIE 中的操作手感；请在 UE 编辑器中重启加载最新 DLL 后实机复核。

## 7. 未覆盖项与风险

1. **未做人工 GUI PIE 验收**：左键短按连招、长按重击的节奏与松手时点（0.28s 阈值）需实机确认；输入注入探针的 `held=0.280s / 0.070s` 只代表逻辑正确。
2. **硬直/死亡状态下的按住取消**：已由代码路径清理（`TriggerGuardBreak / HandlePlayerDeath / TickLightAttackHold` 状态校验）覆盖，但本轮运行期探针只实测了格挡中误触与攻击中连招缓冲；未单独构造破防/死亡场景注入验证。
3. **新表大量占位**：`DT_Wines` 数值/醉意/价格全 0；`DT_Skills` 仅 2 条测试占位；`DT_Faces`/`DT_FireAspects` 各 1 条模板行；`DT_Dialogues` 繁/英为 `待补`；`DT_Achievements` 解锁条件全 `待补`、46/47 名称待补；`DT_Quests` 状态机未实现（`bStateMachineImplemented=False`）；`DT_Classes` 被动摘要待补。均为有意占位，未编造未定内容。
4. **`IA_Sprint` 与 `IA_HeavyAttack`**：`IA_Sprint` 资产、CDO 绑定与旧函数保留但触发无效；`IA_HeavyAttack` 仍为未映射的保留入口。若未来要彻底删除或改键，需作者拍板。
5. **数据表版本口径**：工作区无 `v2.3 PDF`，本轮以 `游戏计划书_v2.4_UE5版.md` §9.2/§9.3 及任务书明确列出的表头为准；v2.4 新增的 `DT_Skills` 拓印/洗拓字段（`bCopyable / CopyCooldown / CopyPowerScale / WashExpPct / WashMoneyCost / WashItemID`）未纳入本轮（任务书列出的规范表头未包含）。
6. **脚本目录**：根目录保留 `setup_m4_batch_datatables.py` 与更新后的 `脚本说明.txt`，历史脚本全部在 `archive\`；本轮 `__pycache__` 等临时产物已清理。

## 8. 后续待办清单

### 8.1 交给 Hy（表现层）的待办（本轮未触碰 HUD/UI）

- 长按重击的蓄势/松手反馈表现（按需由 Hy 读取或监听 `[XunCombat] light press / heavy hold triggered` 或角色状态；本轮未改 `AXunCombatHUD`）。
- 技能 1–3 / 压祟句 / 大招后续正式效果接入时的 HUD 表现（当前仍为 C++ stub 日志）。
- 酒类/醉意五档、职业/客座/克制职业、百戏客脸谱、司烬客火相、清明/失魂、成就 47、探索点/宝箱、支线追踪、三语对话等系统面板与本地化表现（数据表已就绪，UI 可先按占位字段接框架）。
- 若界面需要展示「醉意」「清明」「任务追踪」「成就 46/47 隐藏位」，请等作者补全正式名称与数值后再启用对应展示。

### 8.2 留给 Pro / 核心逻辑的待办

1. 技能系统：补全 `DT_Skills` 正式 40 技能 + 客座/克制/大招数据与释放/冷却/灵力结算（当前仅 2 条占位行与 C++ stub）。
2. 酒与醉意：补全 `DT_Wines` 正式效果值、醉意增量、价格与五档醉意 buff 逻辑。
3. 职业/转派：`DT_Classes` 解锁条件、20 级转派、客座/克制资源（火粮/戏谱/饱胀/炉垢）与被动逻辑。
4. 百戏客「无面戏」与 `DT_Faces.performable` 判定、拆戏人克制；司烬客吞火戏与 `DT_FireAspects.burnable` 判定、熄炉人克制。
5. 清明系统：读取 `DT_Sanity`（100/125、失魂 8.0s、换脸消耗 10）与归零失魂流程。
6. 支线/探索/成就/对话：实现 `DT_Quests` 状态机（当前占位）、`DT_Explores` 24+8 探索度与宝箱、`DT_Achievements` 47 项触发（含 46/47 隐藏成就待补名）、`DT_Dialogues` 简/繁/英本地化读取与回退。
7. 清理/续接：`IA_Sprint` 独立疾跑已停用，后续按作者决定彻底移除或重映射；`IA_HeavyAttack` 独立入口保留；`F2` 发布前复核移除。
8. 建议作者拍板 `HeavyAttackHoldSeconds` 阈值（当前 0.28s）与是否需要在按住期间加入 UI 进度反馈。

## 9. 作者实机复核清单（建议）

1. 重启 UE 编辑器（加载 `build_m4_round2_ds.log` 新编 `UnrealEditor-XunGame.dll`），打开 `L_Test_M2_Movement` 或 `L_Test_M3_Enemies` 进 PIE。
2. 快速点按鼠标左键三次：应依次出现 `attack start Light1 → Light2 → Light3`（允许在连招窗口内点按缓冲）。
3. 按住鼠标左键约 0.3s 再松开：应只出现 `light press hold_threshold=0.280`、`heavy hold triggered ...`、`attack start Heavy ...`，松开后无轻击补出。
4. 按住鼠标右键格挡时点按左键：不应出攻击；在奔跑中确认 `MaxWalkSpeed=520`、HUD/调试无 `Sprint=Y`、体力不因疾跑下降。
5. 如有异常，保留 `Saved\Logs\XunProject.log` 中 `[XunCombat]` 片段反馈给 DS。
