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
