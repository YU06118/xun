# 《醺》M3 第 1 轮 · Hy Boss 血条表现层修复交接单

- 工程：`D:\XunProject`（本机 UE 5.9，未锁定 UE 小版本）。
- 角色：Hy（UI / 表现层 / 特效 / 动画 / 镜头）。
- 开工前已核对 `Docs\M1_表现与界面第1轮_交接清单.md`、`Docs\UE5_M2_战斗HUD与状态反馈规范.md`、`Docs\UE5_M3_第一章敌人与Boss白盒视觉规范.md` 与 `Source\XunGame\UI\XunCombatHUD.h/.cpp`。`Docs\` 下无更新的进度交接单，本文件作为本轮进度交接单。
- 本轮范围：仅修复 `AXunCombatHUD` 中 Boss 血条布局与绘制，纯表现层。

## 1. 纯黑矩形真实根因

`Source/XunGame/UI/XunCombatHUD.cpp` 的 `DrawBossBar` 原绘制顺序为：

1. `DrawRect(InkText, ...)` 墨边；
2. `DrawRect(PaperDim, ...)` 纸底；
3. `DrawRect(WineRed, ..., State.DisplayedRatio, ...)` 延迟红尾；
4. **`DrawRect(InkText, ..., Ratio, ...)`（原第 608 行）——用近墨黑 `#1F1C18` 在延迟红尾之上覆盖了当前血量的整段宽度**。

第 4 步把已画好的纸底、酒红延迟红尾全部盖死，视觉上就是一条纯黑矩形；颜色/Alpha 本身无问题（`PaperBase` `#E8DEC8`、`WineRed` `#8C2F32`、`CinnabarAccent` `#A8322D` 均通过 `FLinearColor::FromSRGBColor` 正确转换）。根因仅在 `DrawRect` 的填充色与绘制先后，且完全位于 `AXunCombatHUD`，不涉及 `AXunBossBase` / 生命组件 / 数据表 / 输入绑定。

叠压根因：原 Boss 条 `BarY = Canvas->ClipY * 0.06f`（顶部居中），`BarWidth = 860 * DpiScale` 且 `DpiScale = Clamp(ClipY / 1080, 0.5, 2.5)`；在编辑器默认 PIE 小视口下，左侧玩家 `HP/Stamina` 区（`OffsetX=58*DpiScale`、`BarWidth=360*DpiScale`）与顶部居中的 Boss 条横向相交。

## 2. 本轮改动文件

| 路径 | 改动 |
| --- | --- |
| `D:\XunProject\Source\XunGame\UI\XunCombatHUD.cpp` | 仅 `DrawBossBar`：Boss 条改底部居中 `BarY = ClipY * 0.92f - BarHeight`（距底边约 8% 高），`BarWidth = min(HUD_BossBarWidth * DpiScale, ClipX * 0.60f)`；重排绘制顺序为墨边 → 纸底 `#E8DEC8` → 朱砂延迟尾 `#A8322D`（`DisplayedRatio`）→ 酒红当前血量 `#8C2F32`（`Ratio`）；`66% / 33%` 刻度加宣纸底衬 + 墨色竖线（跨阈值闪朱砂 0.6 s）；中文名在血条正上方、「二阶段 / 三阶段」在血条右侧，均加宣纸底与墨边并按视口钳位 |
| `D:\XunProject\Docs\UE5_M2_战斗HUD与状态反馈规范.md` | §1 控件树、§2 锚点表、§4 敌人/Boss 血条表：Boss 血条位置同步为底部居中 `(0.5, 0.92)`、宽 `min(860, 视口宽 60%)` |
| `D:\XunProject\Docs\M3_第1轮_Hy_Boss血条修复交接单.md` | 本交接单 |

`XunCombatHUD.h` 未改动；`//`、`/*`、`*/` 扫描命中 0。

## 3. 编译证据

命令：`"D:/UE5/UE_5.9/Engine/Build/BatchFiles/Build.bat" XunProjectEditor Win64 Development -Project="D:\XunProject\XunProject.uproject" -WaitMutex -NoHotReloadFromIDE`

关键日志：

```text
[1/4] Compile [x64] XunCombatHUD.cpp
[2/4] Link [x64] UnrealEditor-XunGame.lib
[3/4] Link [x64] UnrealEditor-XunGame.dll
[4/4] WriteMetadata XunProjectEditor.target [NoUba]
Total time in Unreal Build Accelerator local executor: 49.28 seconds
Result: Succeeded
```

## 4. 需作者在 PIE 默认小视口实机确认

1. 无叠压：Boss 血条与左上角玩家 `HP/Stamina` 条零重叠；中文名在血条正上方不被裁切，「二阶段 / 三阶段」标签在血条右侧不出屏。
2. 无黑条：纸底 `#E8DEC8` + 墨色细边 `#1F1C18` + 酒红当前血量 `#8C2F32` + 朱砂延迟红尾 `#A8322D` + 两条清晰 `66% / 33%` 竖刻度同时可见；跨阈值 0.6 s 朱砂闪与阶段提示同步跟到底部血条旁。
3. 下一步待发 DS：增加 `F2` 调试扣血键，便于在 PIE 中快速验证 `66% / 33%` 转阶段刻度与延迟红尾。

## 5. 边界与风险记录

- 未改动 `AXunBossBase`、扣血 / 转阶段 / 死亡核心逻辑、`IMC_Combat` 输入绑定、CSV / DataTable、`/Game/L_Ch01_Prologue`、`/Game/L_Test_M2_Movement`。
- 风险提示：`DrawEnemyBars`（第 365 行）与 `DrawEnemyBarsForEnemies`（第 529 行）仍使用 `DrawRect(InkText, ...)` 覆盖当前血量的同类写法，本轮按自动停工边界未修改；如后续小怪血条也出现黑条，需另开一轮仅针对这两个函数修复。

## 6. DS 第 2 轮追加：F2 调试扣血键（M3 第 3 轮）

- 角色：DS（批量小活、C++ 数据/修复、第二核对）。
- 开工核对：已读取本交接单与 `Docs\Scripts\脚本说明.txt`，确认 Hy 已完成 `AXunCombatHUD` 修复并记录第 50 行「下一步待发 DS：增加 `F2` 调试扣血键」。
- 范围：只新增 `F2` 调试扣血绑定与资产映射，未改 `AXunCombatHUD`、HUD 渲染/布局、`DT_Bosses`、`DT_CombatMoves`、`/Game/L_Ch01_Prologue`、`/Game/L_Test_M2_Movement` 及 `IMC_Prologue`；未改未拍板键位与体力/格挡机制。

### 6.1 实现

- `XunPlayerCharacter.h`：新增 `DebugDamageBossAction`（`EditDefaultsOnly`）与 `HandleDebugDamageBossInput` 声明。
- `XunPlayerCharacter.cpp`：在 `SetupPlayerInputComponent` 中绑定 `DebugDamageBossAction` 的 `ETriggerEvent::Started`；绑定与处理函数均包在 `#if !UE_BUILD_SHIPPING` 内。每次按下遍历场上存活的 `AXunBossBase`，调用 `Boss->ApplyHitDamage(Health->GetMaxHealth() * 0.35f, 0.0f, NAME_None)`，走真实 `UXunEnemyHealthComponent::ApplyDamage`、`OnHealthChanged`、`OnDeath` 与 Boss `Tick` 中的阶段检查，不直接改 HUD 变量。
- 数值推演（`DT_Bosses` 原值未动，16000 HP）：第 1 次 `F2` → 10400 HP（65% → 触发二阶段）；第 2 次 → 4800 HP（30% → 触发三阶段）；第 3 次 → 0 HP（死亡委托，Boss 血条因 `Health->IsDead()` 消失）。
- `Docs/Scripts/archive/setup_m3_debug_f2.py`（已执行后归档）：创建 `/Game/Input/IA_DebugDamageBoss`（BOOLEAN）；向 `/Game/Input/IMC_Combat` 追加 `F2` 映射（原有 16 条保留，共 17 条）；在 `/Game/Blueprints/BP_PlayerCharacter` CDO 绑定 `debug_damage_boss_action`；未触碰 `IMC_Prologue`。
- 注释检查：本轮修改的 `XunPlayerCharacter.h`、`XunPlayerCharacter.cpp` 与脚本 `setup_m3_debug_f2.py` 均为 0 注释、0 docstring。

### 6.2 改动文件

| 路径 | 改动 |
| --- | --- |
| `D:\XunProject\Source\XunGame\Character\XunPlayerCharacter.h` | 新增 `DebugDamageBossAction` 与处理函数声明 |
| `D:\XunProject\Source\XunGame\Character\XunPlayerCharacter.cpp` | 在 `#if !UE_BUILD_SHIPPING` 内绑定 `F2` 并实现真实扣血逻辑 |
| `D:\XunProject\Content\Input\IA_DebugDamageBoss.uasset` | 新建调试输入动作（BOOLEAN） |
| `D:\XunProject\Content\Input\IMC_Combat.uasset` | 追加 `IA_DebugDamageBoss` → `F2` 映射 |
| `D:\XunProject\Content\Blueprints\BP_PlayerCharacter.uasset` | CDO 绑定 `debug_damage_boss_action` |
| `D:\XunProject\Docs\Scripts\archive\setup_m3_enemies.py` | 上一轮脚本移入归档 |
| `D:\XunProject\Docs\Scripts\archive\setup_m3_debug_f2.py` | 本轮资产脚本执行后归档 |
| `D:\XunProject\Docs\Scripts\脚本说明.txt` | 更新为 M3 第 3 轮并记录归档脚本 |
| `D:\XunProject\Docs\M3_第1轮_Hy_Boss血条修复交接单.md` | 追加 DS 本轮记录 |

### 6.3 验证证据

- 编译：`D:\UE5\UE_5.9\Engine\Build\BatchFiles\Build.bat XunProjectEditor Win64 Development -Project="D:\XunProject\XunProject.uproject" -WaitMutex -NoHotReloadFromIDE` → `Compile [x64] XunPlayerCharacter.cpp`、`Link [x64] UnrealEditor-XunGame.dll`、`Result: Succeeded`（日志 `D:\XunProject\Saved\Logs\build_m3_debug_f2.log`）。
- 资产脚本：`SETUP SUMMARY: success=6 failed=0`，`PROBE IMC_COMBAT IA_DebugDamageBoss key=F2`，`SETUP SUCCESS: probe IMC_Combat mappings=17 IA_DebugDamageBoss=F2`，`PROBE IMC_PROLOGUE IA_DebugDamageBoss absent=1`，`PROBE BP_PLAYER_CHARACTER debug_damage_boss_action=IA_DebugDamageBoss`（日志 `D:\XunProject\Saved\Logs\setup_m3_debug_f2.log`）。
- 独立探针（新进程重新加载落盘资产）：`FINAL_PROBE IMC_COMBAT mappings=17 debug_keys=['F2']`、`FINAL_PROBE BP_PLAYER_CHARACTER debug_damage_boss_action=IA_DebugDamageBoss`、`FINAL_PROBE_OK IMC_Combat=IA_DebugDamageBoss:F2 BP_PlayerCharacter=bound IMC_Prologue=untouched`（日志 `D:\XunProject\Saved\Logs\probe_f2_binding.log`）。
- 接线探针：`PAWN_PROBE BP_TestGameMode default_pawn_class=/Game/Blueprints/BP_PlayerCharacter.BP_PlayerCharacter_C`、`PAWN_PROBE_OK`（日志 `D:\XunProject\Saved\Logs\probe_f2_pawn.log`）；`CTRL_PROBE BP_TestGameMode parent=/Script/XunGame.XunMovementTestGameMode`、`BP_PlayerController combat_mapping_context=/Game/Input/IMC_Combat.IMC_Combat`、`CTRL_PROBE_OK`（日志 `D:\XunProject\Saved\Logs\probe_f2_controller.log`）。
- 受保护文件时间戳未变：`XunCombatHUD.cpp/.h`、`DT_Bosses.uasset`、`DT_CombatMoves.uasset`、`L_Ch01_Prologue.umap`、`L_Test_M2_Movement.umap`、`L_Test_M3_Enemies.umap`、`IMC_Prologue.uasset` 均保持本轮前时间。

### 6.4 必须保留的发布风险标注

`F2` 为 `#if !UE_BUILD_SHIPPING` 调试扣血键，正式发布前复核移除。当前仅编译验证 `XunProjectEditor Win64 Development`，未编译 Shipping；Shipping 中绑定与处理函数均被 `#if !UE_BUILD_SHIPPING` 隔离。

### 6.5 需作者实机验收

请在 `L_Test_M3_Enemies` 默认 PIE 小视口实机按 `F2` 验收：

1. Boss 血条无叠压、无黑条；
2. 第 1 次按 `F2` 后 Boss 血量降至 65% 左右并进入二阶段；
3. 第 2 次按 `F2` 后降至 30% 左右并进入三阶段；
4. 第 3 次按 `F2` 后 Boss 击杀，血条消失；
5. 若出现异常，保留 PIE 日志中 `[XunDebug] F2 damage`、`[XunBoss] phase` 与 `[XunEnemyHealth] damaged` 行反馈作者。

## 7. Hy 追加：普通小怪与木桩头顶血条黑条修复（M3 第 4 轮）

- 开工核对：已读取本交接单 §5 风险提示（原 `DrawEnemyBars` 第 365 行、`DrawEnemyBarsForEnemies` 第 529 行）与 `Docs\UE5_M2_战斗HUD与状态反馈规范.md`。根因与 Boss 血条完全相同：`DrawBar(..., State.DisplayedRatio, WineRed, true)` 之后又 `DrawRect(InkText, ..., CurrentWidth, BarHeight)`，近墨黑 `#1F1C18` 盖死了纸底与延迟红尾；问题仅在 `AXunCombatHUD` 绘制层，不涉及 `AXunEnemyBase`、生命组件或数据表。
- 改动文件：仅 `D:\XunProject\Source\XunGame\UI\XunCombatHUD.cpp`（`XunCombatHUD.h` 未动，`DrawBossBar` 未动）。
  - `DrawEnemyBars`（木桩头顶血条）：原第 359–366 行 → 现第 359–372 行；
  - `DrawEnemyBarsForEnemies`（普通小怪头顶血条）：原第 523–530 行 → 现第 530–543 行。
  - 两处均改为与已通过的 `DrawBossBar` 一致的四层顺序：墨边 `#1F1C18` → 纸底 `#E8DEC8` → 朱砂延迟尾 `#A8322D`（`State.DisplayedRatio`）→ 酒红当前血量 `#8C2F32`（`Ratio`）；`//`、`/*`、`*/` 扫描命中 0。
- 编译证据：`"D:\UE5\UE_5.9\Engine\Build\BatchFiles\Build.bat" XunProjectEditor Win64 Development -Project="D:\XunProject\XunProject.uproject" -WaitMutex -NoHotReloadFromIDE` → `[1/4] Compile [x64] XunCombatHUD.cpp`、`[2/4] Link [x64] UnrealEditor-XunGame.lib`、`[3/4] Link [x64] UnrealEditor-XunGame.dll`、`[4/4] WriteMetadata XunProjectEditor.target [NoUba]`、`Total time in Unreal Build Accelerator local executor: 35.71 seconds`、`Result: Succeeded`。
- 边界：未改 `DrawBossBar`、核心逻辑 / 输入绑定 / CSV / DataTable / 任何 `.umap` 关卡；§5 所列两处风险点已在本轮关闭。
- 需作者在 `L_Test_M3_Enemies` 与 `L_Test_M2_Movement` 实机复核：木桩、`糟池藕鬼`、`田埂假人A` 等小怪头顶血条清晰显示纸底 `#E8DEC8` + 墨边 `#1F1C18` + 酒红当前血量 `#8C2F32` + 朱砂延迟红尾 `#A8322D`，无纯黑矩形。
