# 《醺》M4 第 1 轮 · DS 键位迁移交接单（IMC_Combat → v2.3 基线）

- 工程：`D:\XunProject`（本机 UE 5.9，未锁版本号）。
- 角色：DS（批量小活、C++ 数据 / 输入绑定与第二核对）。
- 开工核对：已读取 `Docs\M3_第1轮_Hy_Boss血条修复交接单.md`（含 §6 DS F2 记录、§7 Hy 小怪血条修复）与 `Docs\Scripts\脚本说明.txt`，确认开工前 IMC_Combat 为 17 条映射、BP_PlayerCharacter 绑定 13 个动作、IMC_Prologue 为 8 条映射。
- 边界声明：本轮**未触碰** `AXunCombatHUD`（`.h/.cpp` 哈希与开工前一致）、任何 UI / 表现层代码与布局、`IMC_Prologue`、`L_Ch01_Prologue` 及任何 `.umap`、`DT_CombatMoves`、`DT_MovementCombat` 及体力 / 格挡 / 战斗结算数值。

## 1. 已拍板决策执行情况

| 决策 | 执行结果 |
| --- | --- |
| 键位采用 v2.3 基线：鼠标右键=格挡（`IA_Block`）、`Q/E/LeftCtrl`=技能 1–3、`C`=压祟句（`IA_PressLine`）、`X`=大招（`IA_Ultimate`） | 已落到 `/Game/Input/IMC_Combat`（20 条映射）与 `BP_PlayerCharacter` 新 5 项 Action 绑定；C++ 新增 5 个空入口 |
| 体力与格挡机制保留当前工程手感（攻击 / 格挡 / 疾跑耗体力、精力空破防 `1.2s`、空翻 `15`），禁止修改 `DT_CombatMoves`、`DT_MovementCombat` | `DT_CombatMoves.uasset`、`DT_MovementCombat.uasset` 哈希与开工前完全一致；`XunPlayerCharacter.cpp` 中体力、格挡、破防、攻击结算函数均未改动；仅把 `IA_Block` 的映射键由 `Q` 改为 `RightMouseButton`，`HandleBlockStart / HandleBlockStop` 绑定不变 |

## 2. 实际改动文件路径

### 修改

| 路径 | 改动 |
| --- | --- |
| `D:\XunProject\Source\XunGame\Character\XunPlayerCharacter.h` | 新增 5 个输入属性 `Skill1Action / Skill2Action / Skill3Action / PressLineAction / UltimateAction` 与 5 个私有回调声明 |
| `D:\XunProject\Source\XunGame\Character\XunPlayerCharacter.cpp` | `SetupPlayerInputComponent` 在 5 个 Action 非空时以 `ETriggerEvent::Started` 绑定到空入口；5 个回调仅打 `UE_LOG`（`[XunSkill] Skill1/2/3 pressed (stub)`、`[XunPressLine] PressLine pressed (stub)`、`[XunUltimate] Ultimate pressed (stub)`），不改技能效果、体力、格挡、战斗结算 |
| `D:\XunProject\Content\Input\IMC_Combat.uasset` | 迁移至 v2.3（见 §3）；删除 `IA_HeavyAttack`、`IA_Sprint` 两条映射；`IA_Block` 改 `RightMouseButton`；追加 5 条新映射 |
| `D:\XunProject\Content\Blueprints\BP_PlayerCharacter.uasset` | CDO 绑定 `skill1_action=IA_Skill1`、`skill2_action=IA_Skill2`、`skill3_action=IA_Skill3`、`press_line_action=IA_PressLine`、`ultimate_action=IA_Ultimate`；既有 13 项绑定保留 |
| `D:\XunProject\Docs\Scripts\脚本说明.txt` | 更新为 M4 第 1 轮，登记归档脚本 `setup_m4_imc_v23.py` |

### 新建

| 路径 | 说明 |
| --- | --- |
| `D:\XunProject\Content\Input\IA_Skill1.uasset` | 技能 1 输入动作（BOOLEAN） |
| `D:\XunProject\Content\Input\IA_Skill2.uasset` | 技能 2 输入动作（BOOLEAN） |
| `D:\XunProject\Content\Input\IA_Skill3.uasset` | 技能 3 输入动作（BOOLEAN） |
| `D:\XunProject\Content\Input\IA_PressLine.uasset` | 压祟句输入动作（BOOLEAN） |
| `D:\XunProject\Content\Input\IA_Ultimate.uasset` | 大招输入动作（BOOLEAN） |
| `D:\XunProject\Docs\Scripts\archive\setup_m4_imc_v23.py` | 本轮资产脚本（根目录执行验证后移入 archive，0 注释 / 0 docstring） |
| `D:\XunProject\Docs\M4_第1轮_DS_键位迁移交接单.md` | 本交接单 |

### 未改动（哈希与开工前一致）

`Content/Input/IMC_Prologue.uasset`、`Content/Input/IMC_Default.uasset`、`Content/Input/IA_Block.uasset`、`IA_HeavyAttack.uasset`、`IA_Sprint.uasset` 等全部既有 `IA_*`、`Content/Data/DT_CombatMoves.uasset`、`Content/Data/DT_MovementCombat.uasset`、`Content/L_Ch01_Prologue.umap`、`Content/L_Test_M2_Movement.umap`、`Content/L_Test_M3_Enemies.umap`、`Source/XunGame/UI/XunCombatHUD.h`、`Source/XunGame/UI/XunCombatHUD.cpp`。

## 3. IMC_Combat 迁移前后对照与全量映射

- 迁移前 17 条：`IA_Sprint → LeftControl`、`IA_HeavyAttack → RightMouseButton`、`IA_Block → Q`，无 `IA_Skill1/2/3`、`IA_PressLine`、`IA_Ultimate`。
- 迁移动作：
  1. `IA_Block`：键名 `Q` → `RightMouseButton`（其余 modifiers / triggers 保持原值）。
  2. `IA_HeavyAttack`：移除 `RightMouseButton` 映射（资产 `IA_HeavyAttack.uasset` 与 C++ `HeavyAttackAction / HandleHeavyAttackInput / StartAttack` 保留不删，等待作者定新键）。
  3. `IA_Sprint`：移除 `LeftControl` 映射（资产 `IA_Sprint.uasset` 与 C++ `SprintAction / HandleSprintStart / HandleSprintStop` 保留不删，等待作者拍板新键或取消独立疾跑）。
  4. 新增 5 条：`IA_Skill1 → Q`、`IA_Skill2 → E`、`IA_Skill3 → LeftControl`、`IA_PressLine → C`、`IA_Ultimate → X`。
  5. 其余 11 个动作的 14 条映射对象原样保留（W/A/S/D 移动含 Swizzle/Negate、`IA_Look` 含 Negate、`IA_Zoom` MouseWheelAxis、`IA_Interact` F、`IA_Pause` Escape、`IA_Jump` SpaceBar、`IA_Dodge` LeftShift、`IA_Retry` R、`IA_LightAttack` LeftMouseButton、`IA_DebugToggle` F1、`IA_DebugDamageBoss` F2），方向与修饰器均未改。

### 迁移后全量映射（独立新进程探针 `probe_m4_final.log` 原文）

```text
FINAL_PROBE IMC_COMBAT [0] action=IA_Move key=W modifiers=InputModifierSwizzleAxis_0 triggers=-
FINAL_PROBE IMC_COMBAT [1] action=IA_Move key=S modifiers=InputModifierSwizzleAxis_1,InputModifierNegate_0 triggers=-
FINAL_PROBE IMC_COMBAT [2] action=IA_Move key=A modifiers=InputModifierNegate_1 triggers=-
FINAL_PROBE IMC_COMBAT [3] action=IA_Move key=D modifiers=- triggers=-
FINAL_PROBE IMC_COMBAT [4] action=IA_Look key=Mouse2D modifiers=InputModifierNegate_2 triggers=-
FINAL_PROBE IMC_COMBAT [5] action=IA_Zoom key=MouseWheelAxis modifiers=- triggers=-
FINAL_PROBE IMC_COMBAT [6] action=IA_Interact key=F modifiers=- triggers=InputTriggerDown_0
FINAL_PROBE IMC_COMBAT [7] action=IA_Pause key=Escape modifiers=- triggers=InputTriggerDown_1
FINAL_PROBE IMC_COMBAT [8] action=IA_Jump key=SpaceBar modifiers=- triggers=-
FINAL_PROBE IMC_COMBAT [9] action=IA_Dodge key=LeftShift modifiers=- triggers=-
FINAL_PROBE IMC_COMBAT [10] action=IA_Retry key=R modifiers=- triggers=InputTriggerDown_2
FINAL_PROBE IMC_COMBAT [11] action=IA_LightAttack key=LeftMouseButton modifiers=- triggers=-
FINAL_PROBE IMC_COMBAT [12] action=IA_Block key=RightMouseButton modifiers=- triggers=-
FINAL_PROBE IMC_COMBAT [13] action=IA_DebugToggle key=F1 modifiers=- triggers=InputTriggerDown_6
FINAL_PROBE IMC_COMBAT [14] action=IA_DebugDamageBoss key=F2 modifiers=- triggers=InputTriggerDown_3
FINAL_PROBE IMC_COMBAT [15] action=IA_Skill1 key=Q modifiers=- triggers=-
FINAL_PROBE IMC_COMBAT [16] action=IA_Skill2 key=E modifiers=- triggers=-
FINAL_PROBE IMC_COMBAT [17] action=IA_Skill3 key=LeftControl modifiers=- triggers=-
FINAL_PROBE IMC_COMBAT [18] action=IA_PressLine key=C modifiers=- triggers=-
FINAL_PROBE IMC_COMBAT [19] action=IA_Ultimate key=X modifiers=- triggers=-
FINAL_PROBE IMC_COMBAT_COUNT 20
FINAL_PROBE_OK IMC_Combat v2.3 mappings=20 reversed_look_zoom=untouched removed=IA_HeavyAttack,IA_Sprint
```

### IMC_Prologue 只读核对（8 条，未改动）

```text
FINAL_PROBE IMC_PROLOGUE [0] action=IA_Move key=W modifiers=InputModifierSwizzleAxis_0 triggers=-
FINAL_PROBE IMC_PROLOGUE [1] action=IA_Move key=S modifiers=InputModifierSwizzleAxis_1,InputModifierNegate_0 triggers=-
FINAL_PROBE IMC_PROLOGUE [2] action=IA_Move key=A modifiers=InputModifierNegate_1 triggers=-
FINAL_PROBE IMC_PROLOGUE [3] action=IA_Move key=D modifiers=- triggers=-
FINAL_PROBE IMC_PROLOGUE [4] action=IA_Look key=Mouse2D modifiers=InputModifierNegate_2 triggers=-
FINAL_PROBE IMC_PROLOGUE [5] action=IA_Zoom key=MouseWheelAxis modifiers=- triggers=-
FINAL_PROBE IMC_PROLOGUE [6] action=IA_Interact key=F modifiers=- triggers=InputTriggerDown_0
FINAL_PROBE IMC_PROLOGUE [7] action=IA_Pause key=Escape modifiers=- triggers=InputTriggerDown_1
FINAL_PROBE IMC_PROLOGUE_COUNT 8
FINAL_PROBE_OK IMC_Prologue mappings=8 unchanged=1
```

### BP_PlayerCharacter CDO 绑定（18 项）

```text
FINAL_PROBE BP_PLAYERCHARACTER move_action=IA_Move
FINAL_PROBE BP_PLAYERCHARACTER look_action=IA_Look
FINAL_PROBE BP_PLAYERCHARACTER zoom_action=IA_Zoom
FINAL_PROBE BP_PLAYERCHARACTER interact_action=IA_Interact
FINAL_PROBE BP_PLAYERCHARACTER jump_action=IA_Jump
FINAL_PROBE BP_PLAYERCHARACTER dodge_action=IA_Dodge
FINAL_PROBE BP_PLAYERCHARACTER sprint_action=IA_Sprint
FINAL_PROBE BP_PLAYERCHARACTER retry_action=IA_Retry
FINAL_PROBE BP_PLAYERCHARACTER light_attack_action=IA_LightAttack
FINAL_PROBE BP_PLAYERCHARACTER heavy_attack_action=IA_HeavyAttack
FINAL_PROBE BP_PLAYERCHARACTER block_action=IA_Block
FINAL_PROBE BP_PLAYERCHARACTER debug_toggle_action=IA_DebugToggle
FINAL_PROBE BP_PLAYERCHARACTER debug_damage_boss_action=IA_DebugDamageBoss
FINAL_PROBE BP_PLAYERCHARACTER skill1_action=IA_Skill1
FINAL_PROBE BP_PLAYERCHARACTER skill2_action=IA_Skill2
FINAL_PROBE BP_PLAYERCHARACTER skill3_action=IA_Skill3
FINAL_PROBE BP_PLAYERCHARACTER press_line_action=IA_PressLine
FINAL_PROBE BP_PLAYERCHARACTER ultimate_action=IA_Ultimate
FINAL_PROBE_OK BP_PlayerCharacter new_actions=5 existing_bindings_kept=1
```

新动作资产值类型：`IA_Skill1 / IA_Skill2 / IA_Skill3 / IA_PressLine / IA_Ultimate` 均为 `InputActionValueType.BOOLEAN`。

## 4. 验证证据

- **编译**：`D:\UE5\UE_5.9\Engine\Build\BatchFiles\Build.bat XunProjectEditor Win64 Development -Project="D:\XunProject\XunProject.uproject" -WaitMutex -NoHotReloadFromIDE` → `[6/11] Compile [x64] XunPlayerCharacter.cpp`、`[9/11] Link [x64] UnrealEditor-XunGame.dll`、`Result: Succeeded`（完整日志 `D:\XunProject\Saved\Logs\build_m4_imc_v23.log`）。
- **迁移脚本执行**（`UnrealEditor-Cmd.exe ... -run=pythonscript -script=Docs/Scripts/setup_m4_imc_v23.py -unattended -nop4 -nosplash -nullrhi`）：`SETUP SUMMARY: success=6 failed=0`；`IMC_Combat updated removed=IA_Sprint:LeftControl,IA_HeavyAttack:RightMouseButton count=20`；`probe IMC_Combat mappings=20 v2.3 bindings ok`；`probe IMC_Prologue mappings=8 untouched=1`；`probe BP_PlayerCharacter 5 new actions bound and existing bindings kept`（日志 `D:\XunProject\Saved\Logs\setup_m4_imc_v23.log`）。
- **独立探针**（新进程重新加载落盘资产）：`FINAL_PROBE_OK IMC_Combat v2.3 mappings=20 reversed_look_zoom=untouched removed=IA_HeavyAttack,IA_Sprint`、`FINAL_PROBE_OK IMC_Prologue mappings=8 unchanged=1`、`FINAL_PROBE_OK BP_PlayerCharacter new_actions=5 existing_bindings_kept=1`、`FINAL_PROBE_OK InputActions new=5 kept_assets_present=3`（日志 `D:\XunProject\Saved\Logs\probe_m4_final.log`；迁移前基线日志 `D:\XunProject\Saved\Logs\probe_imc_before.log`）。
- **受保护文件 SHA-256 前后比对**：`IMC_Prologue.uasset`、`IMC_Default.uasset`、全部既有 `IA_*`（含 `IA_Block`、`IA_HeavyAttack`、`IA_Sprint`）、`DT_CombatMoves.uasset`、`DT_MovementCombat.uasset`、`L_Ch01_Prologue.umap`、`L_Test_M2_Movement.umap`、`L_Test_M3_Enemies.umap`、`XunCombatHUD.h`、`XunCombatHUD.cpp` 全部 `OK`（未变）；仅下列 4 个文件按预期变化：`IMC_Combat.uasset`、`BP_PlayerCharacter.uasset`、`XunPlayerCharacter.h`、`XunPlayerCharacter.cpp`。
- **0 注释确认**：`XunPlayerCharacter.h`、`XunPlayerCharacter.cpp` 扫描 `//`、`/*`、`*/` 命中 0；归档脚本 `archive\setup_m4_imc_v23.py` 0 个 `#`、0 个 docstring、UTF-8 无 BOM；本轮临时探针脚本同样 0 注释。

## 5. 已拍板保留口径（体力 / 格挡手感）

- `DT_CombatMoves`、`DT_MovementCombat` 两个 DataTable 文件未改动（SHA-256 前后一致）：攻击 / 格挡 / 疾跑耗体力、精力空破防 `1.2s`、空翻 `15` 等已通过数值保持原样。
- `HandleBlockStart / HandleBlockStop`、格挡减伤 / 破防 / 体力扣除 / 攻击结算代码均未改动；`IA_Block` 仅改映射键为 `RightMouseButton`，资产 `IA_Block.uasset` 本身未改。
- `IA_HeavyAttack` 与 `IA_Sprint` 的资产、C++ 属性与处理逻辑保留（`BP_PlayerCharacter` 上对应绑定仍在），仅从 `IMC_Combat` 解绑，方便作者定键后直接加回映射而无需改 C++。

## 6. 待作者拍板提醒（重击 / 疾跑新键）

- **`IA_HeavyAttack`（重击）**：原 `RightMouseButton` 已让给格挡，当前在 `IMC_Combat` 中无默认键位，等待作者拍板新键。
- **`IA_Sprint`（疾跑）**：原 `LeftControl` 已让给技能 3，当前在 `IMC_Combat` 中无默认键位，等待作者拍板新键或取消独立疾跑。
- 在作者拍板前，PIE 中不会触发重击与疾跑；C++ 侧绑定与资产完整保留，拍板后只需补 `IMC_Combat` 映射即可生效。

## 7. 需作者实机验收

请在 `L_Test_M2_Movement`、`L_Test_M3_Enemies` 的 PIE 中确认：

1. 按住鼠标右键触发格挡、松开结束（日志 `[XunCombat] block start ...`），左键普攻仍为 `LeftMouseButton`；
2. `Q` / `E` / `LeftCtrl` 分别输出 `[XunSkill] Skill1 pressed (stub)`、`[XunSkill] Skill2 pressed (stub)`、`[XunSkill] Skill3 pressed (stub)`，且无技能效果、无体力变化；
3. `C` 输出 `[XunPressLine] PressLine pressed (stub)`，`X` 输出 `[XunUltimate] Ultimate pressed (stub)`，均无额外效果；
4. `W/A/S/D` 移动、鼠标视角（含原有 Negate 方向）、滚轮缩放、`Space` 跳 / 二段跳、`LeftShift` 地面 / 空中翻滚、`F` 交互、`R` 复位、`F1` 调试字开关、`F2`（仅非 Shipping）调试扣血键全部与迁移前一致；
5. 原 `Q` 不再触发格挡、原 `RightMouseButton` 不再触发重击、原 `LeftControl` 不再触发疾跑；
6. `L_Ch01_Prologue` 序章输入（`IMC_Prologue`）与迁移前一致，不受本轮影响；
7. 发布风险备注（沿用 M3）：`F2` 为 `#if !UE_BUILD_SHIPPING` 调试键，正式发布前复核移除。

## 8. M4 第 2 轮：实机问题修复（Q/E/C/X 无日志 + Boss 停滞）

- 开工核对：已读取 `Saved/Logs/probe_diagnose.log`、`probe_boss_detail.log`、`probe_game_boss.log` 与 `Saved/Logs/XunProject.log` 中的既有 DIAG / BOSSDIAG 结论，未从零重查。
- 边界：只改输入绑定（`XunPlayerController.h/.cpp`、`XunPlayerCharacter.cpp`）与 Boss AI（`XunEnemyBase.h/.cpp`）；**未改** `AXunCombatHUD`、UI 表现层、`IMC_Prologue.uasset`、`DT_CombatMoves`、`DT_MovementCombat`、任何 `.umap`、任何 `.uasset`（`find Content -newermt "2026-12-29 15:02:00"` 为空）。

### 8.1 根因

1. **Q/E/Ctrl/C/X 无日志（输入映射上下文 + 编辑器状态）**
   - `Source/XunGame/Character/XunPlayerController.cpp` 原第 62 行 `if (bUseCombatMapping && CombatMappingContext)`：`bUseCombatMapping` 默认 `false`（`probe_diagnose.log` 实测 `DIAG CTRL use_combat_mapping=False`），此前只有 `XunMovementTestGameMode::ApplyMovementTestSetup()` 调 `ApplyCombatMapping()` 才把它置真。凡是不经该测试 GameMode 进入 `Bound` 状态的流程，控制器 `ApplyMappingContextForState` 会落回 `IMC_Default`——它只有 8 条映射（Move / Look / Zoom / Interact / Pause），没有 `IA_Skill1/2/3`、`IA_PressLine`、`IA_Ultimate`、`IA_Block`，按 Q/E/Ctrl/C/X 不会有任何动作回调，自然没有日志。
   - 次要原因 ①：`Output Log` 的 `Filters` / 搜索框若未包含 `LogTemp`（Warning），日志会被过滤隐藏。次要原因 ②：若编辑器在旧 DLL 编译前已打开，PIE 仍加载旧 `UnrealEditor-XunGame.dll`（旧代码无 5 个新绑定），需重启编辑器加载新 DLL。
2. **Boss 停在原地不动、能被打（移动模式 + 阻挡无绕行）**
   - `probe_boss_detail.log` 实测编辑器中敌人/Boss `movement_mode=<MovementMode.MOVE_NONE: 0>`。运行时依赖 `ACharacter::PostInitializeComponents / Restart` 把移动模式置为 Walking；一旦该路径未执行，`XunEnemyBase::MoveTowardPlayer` 的 `AddMovementInput` 不会推动角色，Boss 原地不动但仍可被 `PerformAttackHit` 的 2D 距离判定命中。
   - `Source/XunGame/Combat/XunEnemyBase.cpp` 原 `MoveTowardPlayer`（原第 264–279 行）只有直线 `AddMovementInput`，没有阻挡检测与侧移绕障；被台阶、墙角或碰撞体挡住时只会持续顶墙原地，攻击也因超出 `HitRange` 打不到玩家，表现同样为“停在原地、能被打”。

### 8.2 改动

| 路径 | 改动 |
| --- | --- |
| `Source/XunGame/Character/XunPlayerController.h`（`:40-41`） | `GetXunInputSubsystem()` 提升为 public `UFUNCTION(BlueprintPure)`，供探针 / 蓝图查询当前输入子系统 |
| `Source/XunGame/Character/XunPlayerController.cpp`（`:41-78`） | `ApplyMappingContextForState`：`bPreferCombat = CombatMappingContext != nullptr && (bUseCombatMapping \|\| NewState == EPrologueState::Bound)`（`:62`），`Bound` 状态且存在 `IMC_Combat` 时必定挂 `IMC_Combat`，不再依赖测试 GameMode 的 `bUseCombatMapping`；`Unbound` 仍挂 `IMC_Prologue`。新增日志 `[XunInput] mapping state=%d context=%s combat_flag=%d prefer_combat=%d`（`:77`） |
| `Source/XunGame/Character/XunPlayerCharacter.cpp`（`:149-184`） | 新增 `#include "InputAction.h"`；`SetupPlayerInputComponent` 末尾输出 `[XunInput] bind ready skill1=... ultimate=... block=1 move=1 ...`（`:184`），确认 5 个新 Action 回调在运行时已绑定 |
| `Source/XunGame/Combat/XunEnemyBase.h`（`:118-121`） | 新增 AI 绕障字段 `BlockedTimeSeconds`、`UnstuckTimeLeft`、`UnstuckDirection`、`UnstuckSideSign` |
| `Source/XunGame/Combat/XunEnemyBase.cpp`（`:98-108`、`:224-236`、`:276-337`） | BeginPlay / MoveTowardPlayer 中若 `MovementMode == MOVE_None` 强制 `SetMovementMode(MOVE_Walking)`，并输出 `[XunEnemy] move ready row=%s mode=%d max_walk=%.0f max_step=%.0f run_no_ctrl=%d`；Idle→Chase 输出 `[XunEnemy] chase start row=%s dist=%.0f`；在攻击止步距离外且 2D 速度 < 5 cm/s 持续 0.35 s 判定受阻，左右交替 90° 侧移 0.45 s 并输出 `[XunEnemy] unstuck row=%s side=%.0f pos=%s`；`StartAttack` 重置阻挡 / 绕障计时 |

未改动内容：`IA_*` / `IMC_*` / `BP_*` 资产、`AXunCombatHUD`、体力与格挡数值及结算、Boss 血量 / 攻击 / 前摇 / 高度带数据。

### 8.3 编译结果

- 命令：`D:\UE5\UE_5.9\Engine\Build\BatchFiles\Build.bat XunProjectEditor Win64 Development -Project="D:\XunProject\XunProject.uproject" -WaitMutex -NoHotReloadFromIDE`
- 关键行：`Compile [x64] XunPlayerCharacter.cpp`、`Compile [x64] XunPlayerController.cpp`、`Compile [x64] XunEnemyBase.cpp`、`Link [x64] UnrealEditor-XunGame.dll`、**`Result: Succeeded`**（日志 `D:\XunProject\Saved\Logs\build_m4_fix2.log`）。

### 8.4 运行期探针复测（无头 `UnrealEditor.exe -game` + Python 运行时注入）

1. **输入映射修复（序章关卡 `L_Ch01_Prologue`，`use_combat_mapping=False`，日志 `Saved/Logs/rt_prologue_probe.log`）**
   - 初始 `Unbound`：`active_keys` 仅序章键——Move=W,S,A,D、Look=Mouse2D、Zoom=MouseWheelAxis、Interact=F、Pause=Escape；`IA_Skill1/2/3`、`IA_PressLine`、`IA_Ultimate`、`IA_Block` 全部为空。
   - 调用 `ApplyMappingContextForState(BOUND)`（`combat_flag=0`）后：`[XunInput] mapping state=2 context=IMC_Combat combat_flag=0 prefer_combat=1`；`active_keys IA_Skill1=Q`、`IA_Skill2=E`、`IA_Skill3=LeftControl`、`IA_PressLine=C`、`IA_Ultimate=X`、`IA_Block=RightMouseButton`、`IA_Jump=SpaceBar`、`IA_Dodge=LeftShift`、`IA_Retry=R`、`IA_DebugToggle=F1`、`IA_Move=W,S,A,D`、`IA_Look=Mouse2D`、`IA_Zoom=MouseWheelAxis`、`IA_Interact=F`、`IA_Pause=Escape`、`IA_Sprint=`（空）。
   - 再调用 `UNBOUND` 后回到 `IMC_Prologue`，技能键重新为空。`IMC_Prologue.uasset` SHA-256 未变（`b0bb2d25...`）。
2. **Q/E/C/X 日志（`L_Test_M3_Enemies`，日志 `Saved/Logs/rt_input_probe.log`）**
   - `[RTI] setup pc=True subsystem=True assets=17/17`；`active_keys` 与上表一致（Combat 上下文：Skill1=Q、Skill2=E、Skill3=LeftControl、PressLine=C、Ultimate=X、Block=RightMouseButton、Sprint 为空）。
   - 通过 `UEnhancedInputLocalPlayerSubsystem::InjectInputVectorForAction` 逐个注入 5 个 Action 后，日志出现：
     - `[XunSkill] Skill1 pressed (stub)`
     - `[XunSkill] Skill2 pressed (stub)`
     - `[XunSkill] Skill3 pressed (stub)`
     - `[XunPressLine] PressLine pressed (stub)`
     - `[XunUltimate] Ultimate pressed (stub)`
   - 同轮日志 `[XunInput] bind ready skill1=IA_Skill1 skill2=IA_Skill2 skill3=IA_Skill3 pressline=IA_PressLine ultimate=IA_Ultimate block=1 move=1 look=1 zoom=1 interact=1`，证明回调绑定存在。
3. **Boss 移动与攻击（`L_Test_M3_Enemies`，日志 `Saved/Logs/rt_fix_verify.log`）**
   - `[XunEnemy] move ready row=Monster_Default mode=1 max_walk=180 max_step=45 run_no_ctrl=1`（Walking）。
   - `[XunEnemy] chase start row=Monster_Default dist=1389`。
   - 位置采样：t=1.0 `(-58.7, 1099.4, 153.2)` CHASE → t=5.0 `(-300.6, 684.6, 153.2)` CHASE → t=9.0 `(-521.3, 306.4, 152.4)` WINDUP → t=10.0 RECOVER → t=13.0 `(-652.6, 81.2, 152.4)` CHASE（距玩家 94.0 cm），持续向玩家逼近。
   - `[XunEnemy] attack windup row=Boss_Slam windup=1.20 band=slam`、`[XunEnemy] attack resolve dist=355 band=slam support=0 playerFoot=2 bandHit=1`、`[XunCombat] incoming attack 45 from 千面假人`、`[XunCombat] player damaged 45 hp=207/300`。
4. **平台阻挡绕行（日志 `Saved/Logs/rt_platform_after.log`）**
   - 玩家传送到 112 cm 平台后，Boss 从 `(-51.1, 1049.6, 153.2)` 追到 `(978.8, 97.7, 264.0)`（登上平台），进入 WINDUP / RECOVER 并发动 `Boss_Slam`；`田埂假人A` 与 `糟池藕鬼` 在平台边缘触发 `[XunEnemy] unstuck row=... side=...` 交替侧移绕障（平台 `support_h+0~36` 与玩家 `playerFoot=114` 高度带不重叠，Boss 砸地按高度带规则 `bandHit=0` 落空属于既定高度机制，不是停滞）。

### 8.5 受保护文件校验与 0 注释

- 受保护文件 SHA-256 与本轮开始前一致：`IMC_Prologue.uasset`（`b0bb2d25...`）、`IMC_Combat.uasset`（`c7be2324...`）、`BP_PlayerCharacter.uasset`（`2f1f4ed4...`）、`DT_CombatMoves.uasset`（`dfda28ac...`）、`DT_MovementCombat.uasset`（`027f4590...`）、`L_Ch01_Prologue.umap`（`8f5941b4...`）、`L_Test_M2_Movement.umap`（`582f327b...`）、`L_Test_M3_Enemies.umap`（`b8ae7e22...`）、`XunCombatHUD.h`（`2208a6b3...`）、`XunCombatHUD.cpp`（`e0ec793b...`）。
- 0 注释：`XunPlayerController.h`、`XunPlayerController.cpp`、`XunPlayerCharacter.cpp`、`XunEnemyBase.h`、`XunEnemyBase.cpp` 扫描 `//`、`/*`、`*/` 命中 0；本轮探针脚本放在系统临时目录、未入工程，跑完已清理。

### 8.6 请作者配合

1. **重启 UE 编辑器**（确保加载 `build_m4_fix2.log` 新编的 `UnrealEditor-XunGame.dll`），再进 `L_Test_M3_Enemies` PIE。
2. **Output Log 过滤**：清空搜索框，点 `Filters` 确认 `LogTemp` 已勾选（或选 `All`），Verbosity 至少 `Warning`；可直接搜索 `[XunInput]`、`[XunSkill]`、`[XunPressLine]`、`[XunUltimate]`、`[XunEnemy]`。
3. 进 PIE 先看 `[XunInput] bind ready ...` 与 `[XunInput] mapping state=... context=IMC_Combat ...` 两行；按 Q/E/Ctrl/C/X 应分别出现 5 条 stub 日志；Boss 应在数秒内出现 `chase start` 并向玩家移动后出现 `attack windup row=Boss_Slam`。
4. 保留口径与待拍板提醒不变：体力 / 格挡数值表未改；`IA_HeavyAttack` 与 `IA_Sprint` 仍待作者拍板新键；`F2` 仅非 Shipping 调试键。

---

> 后续轮次指针：本单后续左键长按重击、停用独立疾跑与 M4 全量核心 CSV/DataTable 落地见 `D:\XunProject\Docs\M4_第2轮_DS_操控收口与全量数据表交接单.md`。
