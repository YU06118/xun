# M5 第 7 轮 Kimi 第一章白盒第 1 批交接单

状态：待作者 PIE 实机复核
分支：feat/kimi-ch1-rules-batch1（基线 feat/kimi-block-limit-and-gaps @ acf47aa）

## 1. 本轮范围与拍板口径

按作者确认的 Q1=A / Q2=A / Q3=A 执行：

- Q1=A：从 feat/kimi-block-limit-and-gaps @ acf47aa 切出 feat/kimi-ch1-rules-batch1，只按白名单提交，不改动工作区原有 11 个 M 与 2 个未跟踪交接单。
- Q2=A：EXunInteractKind 末尾追加 4 个值，顺序为 HighGround(4)、VillageConsumable(5)、AffairAnchor(6)、TestSwitch(7)。前三个为正式缺口点位枚举，TestSwitch 为白盒测试开关专用枚举，正式流程不使用。FXunInteractPointRow 保持 7 列结构不变。
- Q3=A：以 L_Ch01_Prologue.umap 为底本复制生成独立白盒图 Content/L_Test_Ch01_Rules.umap，L_Ch01_Prologue.umap 零改动。

## 2. 代码改动

### 2.1 XunTypes.h

- EXunInteractKind 末尾追加 HighGround、VillageConsumable、AffairAnchor、TestSwitch。
- 未改 FXunInteractPointRow 字段。

### 2.2 XunPlayerCharacter.h

- 新增 UPROPERTY bPersistSaveOnShrine，默认 false。仅当该开关为 true 时，Shrine 交互分支才会调用 SaveStateToAutoSlot；默认关闭，探针不会写脏 Saved/SaveGames。

### 2.3 XunPlayerCharacter.cpp（TryInteract）

- TryInteract 签名保持 bool TryInteract()，未新增 UFUNCTION；本轮未触碰 TickCombat。
- include 新增 Core/XunSaveSubsystem.h、Systems/XunCh1RuleTestDirector.h、Systems/XunGhostSubsystem.h。
- 分支现状：
  - Clue：保留 ReadRuleClue(ClueRuleRow)；仅当 ClueRuleRow == G1-H 时追加 RuleSubsystem->NotifyG1HFound()。
  - BindPrologue：保留 BeginBindSequence()。
  - Shrine（E04）：NotifyShrineEntered()；ClearAllMarksAtShrine()；PlayerStatsComponent->RestoreHealth(GetMaxHealth())；当 GhostSubsystem 处于行当中且 RecoveryLevel > 0 时 ReduceRecovery(1)；bPersistSaveOnShrine 为 true 时才 SaveStateToAutoSlot()。只清未爆暗记，不清已结算的 R1 惩罚，也不清已收录规则。
  - FieldDummyGate（E09）：解除原 [[fallthrough]] 语义歧义，改为显式分支；保留 TryOpenFieldDummyGate(LinkedMonsterRowName)；追加按导演夜晚状态调用 NotifyPuppetDialogueCompleted(bNight)，白天返回 false 不登记暗记，夜晚登记 R1-01。
  - HighGround（E05）：ReadRuleClue(ClueRuleRow) 读取 R1-04 线索；NotifyPlayerReachedHighGround() 解除第二个月亮倒计时。
  - VillageConsumable（E11）：NotifyVillageConsumableUsed(EXunVillageConsumableType::LeesPoolWater) 登记 R1-03。
  - AffairAnchor（E14）：读取 Ghost_Ch1_SwapFace 行；行当已激活时按 PointId 匹配 Affair1/2/3PointId 调 CompleteAffair(0/1/2)；PointId 等于 TrueAnchorPointId 时调用白盒导演 MarkTrueAnchor(PointId)，仅内存记录，不写磁盘存档。
  - TestSwitch：调用白盒导演 HandleTestSwitch(InteractPointId)。
  - 末尾保持对 Interactable->NotifyInteracted(this) 的统一通知。

### 2.4 新增 AXunCh1RuleTestDirector（XunCh1RuleTestDirector.h / .cpp）

白盒测试导演，放在 L_Test_Ch01_Rules.umap 中，默认位置 (200, 0, 0)，只服务白盒验收，不属于正式流程逻辑：

- 昼夜：SetNight / ToggleNight，切换 DirectionalLight 强度（夜晚 = 原始值 × 0.15），恢复到原始值；BeginPlay 记录原始强度并将灯光改为 Movable。
- 夜间离屋步数：以导演为中心 ShelterRadiusCm（默认 350）为屋檐范围；夜间在范围外每累计 StepLengthCm（默认 60）调用一次 NotifyPlayerLeftShelterAtNight(累计步数)；回到范围内调用 NotifyPlayerEnteredShelter() 并清零。
- 村民跟随：带 VillagerFollower 标签的 Actor 作为跟随者，开启后白天朝玩家水平移动并以实际移动量调用 NotifyVillagerFollowMovement(delta, true)，距玩家小于停止距离时调用 NotifyVillagerFollowStopped()；夜间调用 NotifyVillagerFollowMovement(0, false)。BeginPlay 将跟随者根组件与网格设为 Movable。
- 第二个月亮：RaiseSecondMoon() 调用 NotifySecondMoonRaised()，成功后在运行时生成一个球体作视觉标记；仅通知规则子系统，不实现正式演出。
- 测试开关 HandleTestSwitch：TEST_ToggleNight、TEST_CallName（仅夜间生效；白天提示应答无效）、TEST_ToggleFollow、TEST_RaiseSecondMoon、TEST_BindGhostRole（绑定 Ghost_Ch1_SwapFace）。
- 屏幕与日志前缀：[XunCh1Test]，屏幕 key 0x51A3。

## 3. CSV 与 DataTable

### 3.1 CSV 增量

Docs/CSV/interact_points_prologue.csv 在原有 5 行后追加 5 行，原 5 行未改动：

| 行 | PromptText | InteractRadiusCm | InteractKind | bAllowPreBind | bAllowPostBind | ClueRuleRow |
| --- | --- | --- | --- | --- | --- | --- |
| E05 | [F] 查看谷垛刻痕 | 220.0 | HighGround | True | True | R1-04 |
| E09 | [F] 与田埂假人搭话 | 220.0 | FieldDummyGate | True | True | None |
| E11 | [F] 喝一口池水 | 220.0 | VillageConsumable | True | True | None |
| E14 | [F] 清扫供桌 | 220.0 | AffairAnchor | True | True | None |
| E17 | [F] 查看香炉底 | 220.0 | Clue | True | True | G1-H |

### 3.2 DT_InteractPoints.uasset

- 使用 Saved/Temp/kimi_m5_r7/import_dt_interact_points.py 通过 CSVImportFactory 整表导入，目标仍为 /Game/Data/DT_InteractPoints，行结构 /Script/XunGame.XunInteractPointRow。
- 脚本中断言原 5 行（IP_NoticeBoard、IP_OldTree、IP_FieldDummyA、IP_ZaojiPool、IP_ShrineApproach）全部列值语义零变化，新增 5 行（E05、E09、E11、E14、E17）字段与 CSV 一致，导入后总行数 10。
- 只重导了 DT_InteractPoints，未改动其他 DataTable。
- 结果 JSON：D:/XunProject/Saved/Logs/dt_interact_points_r7.json；日志：D:/XunProject/Saved/Logs/dt_interact_points_r7_import.log。

## 4. 白盒测试图 L_Test_Ch01_Rules.umap

- 由脚本 Saved/Temp/kimi_m5_r7/build_ch1_rules_test_map.py 用编辑器无界面方式（-ExecutePythonScript）生成，生成后 Actor 总数 166（底本 149 + 17 个新增）。
- 新增内容全部放在文件夹 PrologueBlockout/05_RulesBatch1：
  - 交互点位：E03_NoticeBoardCopy（InteractPointId=IP_NoticeBoard，位置 (5300, 250, 0)）、E05_HighGround（E05，(7700, 700, 4)）、E09_FieldDummy（E09，(8700, -1400, 28)，LinkedMonsterRowName=Monster_Ch1_FieldDummyA）、E11_PoolWater（E11，(9900, -560, 0)）、E14_AffairAnchor（E14，(10950, 380, 112)）、E17_IncenseBase（E17，(10950, -380, 112)）。
  - 5 个测试开关：TEST_ToggleNight、TEST_CallName、TEST_ToggleFollow、TEST_RaiseSecondMoon、TEST_BindGhostRole，位于出生点旁 (450, -400/-200/0/200/400, 0)，半径 120，InteractKind=TestSwitch。
  - 导演 Ch1RuleTestDirector @ (200, 0, 0)；跟随标记 GEO_VillagerFollower（Tag=VillagerFollower）@ (700, 200, 45)。
  - 视觉几何：GEO_E03_NoticeBoard、GEO_E05_Haystack、GEO_E14_AltarTable、GEO_E17_IncenseBurner，仅作占位参考。
- 重要说明（原 IP_NoticeBoard 与 E03 双位置关系）：底本原有 IP_NoticeBoard 仍在原位 (6250, 520, 0)，测试图新增的 E03_NoticeBoardCopy 位于村院 (5300, 250, 0)，两者共用同一 DataTable 行 IP_NoticeBoard（Clue 行 R1-01）。这样既不改底本图，又能在白盒图内给 E03 提供独立测试位置；正式流程仍以 L_Ch01_Prologue 的原 IP_NoticeBoard 为准。
- 边界说明：AXunCh1RuleTestDirector 与 5 个 TEST_* 开关只是白盒测试导演与测试夹具，用于在没有正式昼夜、村民 AI、叫名演出的情况下验证规则子系统的触发入口；不属于正式流程，正式发布前不得依赖这些测试开关。本轮不扩大范围修改 XunRuleSubsystem，也不改 L_Ch01_Prologue.umap。

## 5. 编译与运行验证

### 5.1 整包编译

- Target 名已核对 Source/XunProjectEditor.Target.cs，实际 Target 为 XunProjectEditor。
- 命令：& '<UE>/Engine/Build/BatchFiles/Build.bat' XunProjectEditor Win64 Development -Project=D:\XunProject\XunProject.uproject -WaitMutex -NoHotReloadFromIDE
- 最终成功日志路径：D:/XunProject/Saved/Logs/build_m5_kimi_r7_full_stdout.log
- UBT 自身日志：C:/Users/A1366/AppData/Local/UnrealBuildTool/Log.txt
- 结果原文：Result: Succeeded
- 注：本轮首次编译已通过；探针发现村民跟随 Actor 为 Static 导致移动不生效，修复导演 BeginPlay 设为 Movable 后再次整包编译通过，最终日志为上述路径。

### 5.2 运行时探针

- 脚本：Saved/Temp/kimi_m5_r7/kimi_ch1_b1_probe.py
- 启动：UnrealEditor-Cmd.exe D:/XunProject/XunProject.uproject /Game/L_Test_Ch01_Rules -game -nullrhi -nosound -unattended -nosplash -ExecCmds="py D:/XunProject/Saved/Temp/kimi_m5_r7/kimi_ch1_b1_probe.py"
- 日志：D:/XunProject/Saved/Logs/kimi_ch1_batch1_probe.log
- 结果 JSON：D:/XunProject/Saved/Logs/kimi_ch1_b1_probe.json
- 输出原文：KIMI_CH1_B1_TOTAL pass=34 fail=0

覆盖用例（34 项全部通过）：

- 结构：导演存在；E05/E09/E11/E14/E17 组件 Kind、半径 220、ClueRuleRow、E09 关联怪物行、提示文案与 DT 一致；TEST_ToggleNight Kind=TestSwitch、半径 120、允许前后绑定；IP_NoticeBoard 双位置共 2 个组件；原 5 个 IP_* 点位仍存在。
- E03：村院副本交互后 R1-01 进入待收录线索。
- E17：交互后 PendingClueRows 含 G1-H，且规则子系统已收录 G1-H。
- E11：交互登记 R1-03 暗记；以短延迟 0.25s 走同一结算路径验证 R1-03 判罚生效：bR1PenaltyActive=true、灰屏因子 1.0、受伤倍率 1.2、醉意 +15.00。
- E04 祠堂：受伤 300→265 后交互回满 300；行当恢复层 2→1；未爆暗记 1→0；已结算 R1-03 惩罚保持生效；已收录 G1-H 保留；bPersistSaveOnShrine=false 时自动存档存在性与交互前一致（未写盘）。
- E14：已绑定 Ghost_Ch1_SwapFace 时完成第 1 件行当（进度 1），并记录真实锚点 E14（仅内存）。
- 第二个月亮与 E05：TEST_RaiseSecondMoon 剩余 15.00s；交互 E05 后剩余 -1.00s（解除），Pending 含 R1-04，且未产生 R1-04 暗记。
- E09：白天交互不登记 R1-01；夜间交互登记 R1-01。
- 昼夜与步数：TEST_ToggleNight 入夜后灯光 10.0→1.5，回白天恢复 10.0；夜间应答叫名登记 R1-02；夜间离屋累计 4 步后 R1-02 再次登记（先清暗记再验证）。
- 村民跟随：TEST_ToggleFollow 开启后白天村民实际移动并累计跟随距离触发 R1-01。

## 6. 注释检查

- 本轮涉及 C++ 文件仅保留首行 1 行 `// 模块：...`：
  - Source/XunGame/Core/XunTypes.h：L1 // 模块：核心数据表行结构定义，其余 0 注释。
  - Source/XunGame/Character/XunPlayerCharacter.h：L1 // 模块：玩家角色移动与战斗控制，其余 0 注释。
  - Source/XunGame/Character/XunPlayerCharacter.cpp：L1 // 模块：玩家角色移动与战斗控制，其余 0 注释。
  - Source/XunGame/Systems/XunCh1RuleTestDirector.h：L1 // 模块：第一章规则白盒测试导演，其余 0 注释。
  - Source/XunGame/Systems/XunCh1RuleTestDirector.cpp：L1 // 模块：第一章规则白盒测试导演，其余 0 注释。
- 本轮三个脚本（import_dt_interact_points.py、build_ch1_rules_test_map.py、kimi_ch1_b1_probe.py）0 行 # 注释、0 docstring。

## 7. 保护文件 SHA-256 核验（与摸底基线一致，零变化）

- Content/Blueprints/BP_PlayerCharacter.uasset：6605F066695E5FFFC2E0BF76E2744957EFAC72F4D4C4EE29CA806DD4AFCC2130
- Content/UI/BP_XunHUD.uasset：CC3E025A7AA44B853E170E7692CAE9563350936C3C8D32C16DE3EDDB95653C4C
- Source/XunGame/UI/XunCombatHUD.cpp：DEFE4BBC038832512931BEB11226C2DE68A4F8999AAEA5D2A7B19333B4AC81E0
- Source/XunGame/UI/XunCombatHUD.h：CDDBED62F56B6208DD5F13DE660DB367111F4028E1E5C4F0FE66A81B0DCB848F
- Content/L_Ch01_Prologue.umap：8F5941B4A8B67B4786CBD129CE8A76E34A598739B86F1909753918F28B5CB97F
- Content/L_Test_M2_Movement.umap：582F327B6C149335ABBDEC14AB36DC9D7AA670DA18B284B863579F805D97CDCC
- Content/L_Test_M3_Enemies.umap：B8AE7E2262551BA28EEAECBA2F6D751133F754712D91AD8F1643BF4E04C3AD23
- Content/Animations/IK/IKRT_MixamoToManny.uasset：E4D7C74D48B7312BDBA2A0285BB4AE5E0837846F79BDA3F42BA81A3902295BCF
- Content/Animations/ABP_Xun.uasset：13DE1BB68F495D880F2983AA24E97C030A1CFF7DDF84F0314504DC5085419937
- Content/Animations/MixamoAssets/Retargeted/AM_Blocking.uasset：5EB65F51221FC27CFA395B0DFDE8B61CB315828ECD5FE6F7804BC78A77A35469
- Content/Animations/MixamoAssets/Retargeted/AM_Dying.uasset：9077DECB4FBF789CF0279E024EA8EC6A06CDC47DF872D21ADA06BF2F85A8D544
- Content/Animations/MixamoAssets/Retargeted/AM_Hit_Reaction.uasset：3F59E9E97467DC4753E64D172B4D0711D7D718E48F2A1D4FD476381E0D0FF59A
- Content/Animations/MixamoAssets/Retargeted/AM_Idle.uasset：409205B7659DC6FACB24F2E1FDB0AB7EC5A0751DA6EEC83B3BBBC784DEA58EC3
- Content/Animations/MixamoAssets/Retargeted/AM_Running.uasset：8F01A734246047C5906CDED84CFCF23AD158DD3C82C9BBA914D7FDA4E3409524
- Content/Animations/MixamoAssets/Retargeted/AM_Stand_To_Roll.uasset：8BA82F201B6D03D6343F9EBF9B96AD7769AE3501C384F6586FB568E090E6E37A
- Content/Animations/MixamoAssets/Retargeted/AM_Sword_And_Shield_Attack.uasset：EDF8085D2A0D89C02DD725C98D703213EEE62D7F63733985E1DB7F8F94CF3758
- Content/Animations/MixamoAssets/Retargeted/AM_Walking.uasset：53F09E7F50239673E7E7EA473F692CA1DD242B68ABF2373BAB33C94A4F15C81A
- Content/Input/IMC_Combat.uasset：38CE41D0B52F58470BD28D9B23328BF4F8232A6D9F025890979903EE7FD8CCE7
- Content/Input/IMC_Default.uasset：99B2C2A80D3251141BE6CBD434A3073D76A0B745A53412F2FB0EB0905E84EAD9
- Content/Input/IMC_MouseLook.uasset：6A00157CD520EDCF0B037D7091BFE188FA6EB7C48465F695981F7CBE5FB4CC80
- Content/Input/IMC_Prologue.uasset：B0BB2D251DE0C15BDCDC1432CC33088186DE000E608D1804D75F3D2AE923B9FD
- 其余 Content 下 ABP_/BP_/AM_/IKRT_/IMC_ 文件及 Montages/AM_Xun_* 均与摸底基线一致。
- 本轮授权变更文件：Source/XunGame/Core/XunTypes.h、Source/XunGame/Character/XunPlayerCharacter.h、Source/XunGame/Character/XunPlayerCharacter.cpp、Source/XunGame/Systems/XunCh1RuleTestDirector.h、Source/XunGame/Systems/XunCh1RuleTestDirector.cpp、Docs/CSV/interact_points_prologue.csv、Content/Data/DT_InteractPoints.uasset、Content/L_Test_Ch01_Rules.umap，以及本交接单。XunWineSubsystem.* 本轮未改。

## 8. 已知风险与未覆盖项

- TickRuleTriggers 定时器在 OpenLevel 切关卡后会失效：UXunRuleSubsystem::Initialize 只在子系统初始化时向当时的 World 绑定一次 0.1s 循环定时器，OpenLevel 后 World 更换但定时器未重新绑定，第二个月亮 15 秒倒计时在切关卡后不会继续计时。本轮按边界不修改 XunRuleSubsystem，仅记录为已知风险，后续单独立项修复。
- 白盒测试导演只是测试夹具：正式昼夜循环、村民 AI 跟随、叫名演出、第二个月亮演出都未实现；本轮只验证规则子系统的 Notify* 触发链。
- E09 假人门开启分支本轮只验证了夜间对话登记 R1-01 与白天不登记；由于把序章推进到 Bound 会经由 BindPrologueWithSelection 写自动存档，探针未做该操作，门开启的 Bound 分支依赖既有人工 PIE 验证。
- 夜间离屋步数由白盒导演以位移累计模拟；正式屋檐触发范围仍待正式关卡设计。
- E11 白盒固定映射 LeesPoolWater，供果与村民食物类型只保留枚举，未在点位表里新增对应行。
- E14 行当分支当前指向 Ghost_Ch1_SwapFace 行，按行的 AffairPointId/TrueAnchorPointId 匹配；后续若新增其他行当当行仍按同一机制工作，但需另行验证。
- bPersistSaveOnShrine 默认 false，正式流程若需要祠堂存档需显式在角色实例上打开。
- 测试图 L_Test_Ch01_Rules 使用编辑器无界面脚本保存，几何体只设置基础形状网格未设置材质颜色，仅作位置参考。

## 9. 提交与工作区

- 本轮提交只包含白名单文件：XunTypes.h、XunPlayerCharacter.h、XunPlayerCharacter.cpp、XunCh1RuleTestDirector.h、XunCh1RuleTestDirector.cpp、Docs/CSV/interact_points_prologue.csv、Content/Data/DT_InteractPoints.uasset、Content/L_Test_Ch01_Rules.umap、Docs/M5_第7轮_Kimi_第一章白盒第1批交接单.md。
- 工作区原有 11 个已跟踪修改（.gitignore、IKRT_MixamoToManny、8 条 Retargeted AM_*、XunCombatHUD.cpp）与 2 个未跟踪交接单保持原样，未纳入提交。
- 未合并 main，未 push。
