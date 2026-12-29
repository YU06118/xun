# 《醺》M4 第 4 轮 · Hy 纸墨朱砂 HUD 外壳扩展交接单

- 工程：`D:\XunProject`（本机 UE 5.9，未锁引擎版本号）。
- 角色：Hy（UI / 表现层 / 特效 / 动画 / 镜头）。
- 开工核对：已读取 `Docs\M4_第3轮_Kimi_酒与醉意系统交接单.md`（§5 确认 `UXunWineSubsystem` 已完成且只读签名齐全）与 `Docs\UE5_M2_战斗HUD与状态反馈规范.md`。Kimi 完成记录存在，未触发停工条件。
- 本轮范围：仅扩展 `AXunCombatHUD` 纸墨朱砂表现层；未碰 `UXunWineSubsystem`、`AXunPlayerCharacter`、战斗结算 / 输入绑定 / CSV 数值及任何 `.umap` 关卡。

## 1. 改动文件与行号

| 路径 | 行号 | 改动 |
| --- | --- | --- |
| `D:\XunProject\Source\XunGame\UI\XunCombatHUD.h` | 89–90 | 新增 `DrawRecoveryAndWine(float DpiScale)`、`DrawQuestTracker(float DpiScale)` 两个私有绘制声明 |
| `D:\XunProject\Source\XunGame\UI\XunCombatHUD.cpp` | 9–10 | 新增 `#include "Systems/XunWineSubsystem.h"`、`#include "Systems/XunGhostSubsystem.h"` |
| 同上 | 102–103 | `DrawHUD()` 在 `Bound` 门禁内调用 `DrawRecoveryAndWine` / `DrawQuestTracker`；`Unbound` 直接返回，序章保持干净无血条/无任务栏 |
| 同上 | 188 | 左上纸底高度由 2 行扩到 3 行 |
| 同上 | 250–258 | 灵力条接在 HP / Stamina 下方，读 `UXunPlayerStatsComponent::GetSpiritRatio()`，冷青灰 `#5C7A80` + 墨色数值 |
| 同上 | 308–405 | 新增 `DrawRecoveryAndWine`：左下复苏三格、酒葫芦、醉意五档中文名与数值、大醉霸体签、饮酒读条、1–4 酒名/库存角标 |
| 同上 | 407–440 | 新增 `DrawQuestTracker`：右侧偏上简栏，宽 `min(380*D, 视口宽 18%)` |
| `D:\XunProject\Docs\UE5_M2_战斗HUD与状态反馈规范.md` | §1 控件树、§2 锚点表 | 同步 M4 实装位置与左下/右上尺寸上限 |

## 2. 接口对接与占位回退项

| 元素 | 数据源 | 是否回退 |
| --- | --- | --- |
| 灵力条 | `UXunPlayerStatsComponent::GetSpiritRatio()` / `GetCurrentSpirit()` / `GetMaxSpirit()` | **无回退**，真实只读接口已存在 |
| 复苏三格 | `UXunGhostSubsystem::GetRecoveryLevel()` / `GetMaxRecovery()`；未绑定行当或上限为 0 时画 3 个灰槽 `#D5C9B0` | 按规范灰槽回退 |
| 酒葫芦与醉意读数 | `UXunWineSubsystem::GetDrunkenness()`、`GetDrunkennessTierName()`（空串回退「清醒」）、`IsSuperArmorActive()`、`GetSuperArmorTimeRemaining()` | 无回退，全部只读 |
| 饮酒读条 | `UXunWineSubsystem::IsDrinking()` + **`GetDrinkProgress()` 的 0–1 比例直接绘制** | 无回退，**表现层未写死 `0.6s`** |
| 1–4 快捷栏角标 | `GetQuickSlotWineId(i)`、`GetQuickSlotCount(i)` + `UXunDataSubsystem::FindWineRow()` 取 `DisplayName` | 仅显示酒名/库存，不写饮酒逻辑 |
| 右侧任务追踪简栏 | **默认第一章主线只读占位**（「当前追踪 / 第一章 · 荒村假人 / 进村寻陈老栓 / 留意告示板 R1-01」） | **占位回退**：`DT_Quests` 现有 5 行均为支线且 `bStateMachineImplemented = False`，无主线行与任务追踪状态机；未改核心任务系统 |

## 3. 字体复用、配色与 0 注释确认

- 字体复用：全部新增文本沿用已实机验证汉字正常的同一路径 `GEngine->GetMediumFont()` + `DrawText` / `GetTextSize`，缩放 `(FontSize * DpiScale) / 14.0f`，与 `DrawPlayerVitals` / `DrawOutlinedText` 完全一致；未引入新字体或渲染路径。
- 配色：纸底 `#E8DEC8`（`PaperBase`）、墨边与墨字 `#1F1C18`（`InkText`）、朱砂 `#A8322D`（`CinnabarAccent` 饮酒读条与顶线）、警示酒红 `#8C2F32`（`WineRed` 复苏格与霸体签）、暖灯 `#C48A3A`（`WarmAmber` 酒葫芦图形）；霸体签白字 `#FFFFFF` 仅贴在 `#8C2F32` 实底上，无白字浅米底、无纯黑恐怖 UI。
- 布局防重叠：左下块宽 `min(320*D, 视口宽 15%)` 且纵向止于约 `0.76*视口高`，右侧块宽 ≤ `视口宽 18%` 且位于右上，底部居中 Boss 血条左缘 ≥ `视口宽 20%`、顶部约 `0.90*视口高`；已验收 Boss 底部血条（含 66%/33% 刻度）、木桩/小怪头顶血条函数均未改动。
- 0 注释：`XunCombatHUD.h` 与 `XunCombatHUD.cpp` 的 `//`、`/*`、`*/` 扫描命中 **0**。

## 4. 编译日志证据

命令：`"D:/UE5/UE_5.9/Engine/Build/BatchFiles/Build.bat" XunProjectEditor Win64 Development -Project="D:\XunProject\XunProject.uproject" -WaitMutex -NoHotReloadFromIDE`

```text
[1/5] Compile [x64] Module.XunGame.cpp
[2/5] Compile [x64] XunCombatHUD.cpp
[3/5] Link [x64] UnrealEditor-XunGame.dll
[4/5] Link [x64] UnrealEditor-XunGame.lib
[5/5] WriteMetadata XunProjectEditor.target [NoUba]
Total time in Unreal Build Accelerator local executor: 70.99 seconds
Result: Succeeded
```

## 5. 需作者在 `L_Test_M3_Enemies` 默认 PIE 小视口实机确认

1. 各元素零重叠：左上 HP/Stamina/灵力三行、左下复苏三格+酒葫芦+醉意+读条+1–4 角标、右上任务追踪简栏、底部居中 Boss 血条、木桩/小怪头顶血条互不遮挡。
2. 汉字清晰无方块乱码；纸底墨字对比清晰，无纯黑块、无白字浅米底。
3. 按 `1` 喝浊酒时饮酒读条按 `GetDrinkProgress()` 实时推进，完成后酒葫芦旁醉意读数与五档中文名实时变化（0→25「微醺」）；进入大醉时「霸体」签出现并随倒计时结束消失。
4. Boss 底部血条 66%/33% 刻度与木桩/小怪头顶血条与上一轮验收一致，无回退。

## 6. 边界与风险记录

- 未修改 `UXunWineSubsystem`、`AXunPlayerCharacter`、战斗结算 / 输入绑定、CSV / DataTable、任何 `.umap` 关卡。
- 右侧任务追踪简栏目前为只读占位；待后续任务追踪状态机落地后，可仅替换 `DrawQuestTracker` 的数据源，不需改布局。

## 7. 精修记录（M4 第 4 轮精修｜酒葫芦槽位间距与饮酒读条反馈抛光）

- 改动文件：`D:\XunProject\Source\XunGame\UI\XunCombatHUD.cpp`（仅 `DrawRecoveryAndWine`，行 319、350、355、373–422）；`XunCombatHUD.h` 未改动；本交接单末尾追加本节。未新建另一份第 4 轮交接单。

### 7.1 尺寸参数前后对照（D = DpiScale）

| 参数 | 调整前 | 调整后 | 1920×1080 (D=1) | 800×500 小视口 (D=0.5) |
| --- | --- | --- | --- | --- |
| `PanelWidth` | `min(320*D, ClipX*0.15)` | `min(420*D, ClipX*0.19)` | 288 → 364.8 px | 120 → 152 px |
| `GourdSize` | `max(14, min(30*D, PanelWidth*0.22))` | `max(18, min(40*D, PanelWidth*0.28))` | 30 → 40 px | 15 → 20 px |
| `InfoX` 酒葫芦与文字间距 | `PanelX + GourdSize + 10*D` | `PanelX + GourdSize + 12*D` | +10 → +12 px | +5 → +6 px |
| 快捷槽间隙 `QuickSlotGap` | `max(4, 6*D)`（复用 `SlotGap`） | `max(5, 8*D)` | 6 → 8 px | 4 → 5 px |
| 快捷槽宽度 `CellWidth` | `(PanelWidth - 3*SlotGap) * 0.25` | `(PanelWidth - 3*QuickSlotGap) * 0.25` | 67.5 → 85.2 px | 27 → 34.25 px |
| 快捷槽高度 `CellHeight` | `32*D` | `max(20, 40*D)` | 32 → 40 px | 16 → 20 px |
| 槽内文字内边距 `CellPadX` | `3*D`（且 `x%d` 固定距右 `22*D`） | `max(4, 6*D)`，`x%d` 按 `GetTextSize` 右对齐 | 3 → 6 px | 1.5 → 4 px |
| 酒名行字号 | `LabelScale` (18*D/14) | `WineNameScale` (16*D/14) 置于下行 | 18 → 16 px | 9 → 8 px |
| 饮酒读条高度 `CastHeight` | `max(6, 8*D)` | `max(12, 16*D)` | 8 → 16 px | 6 → 12 px |

槽位排版由「序号/酒名/`x%d` 挤在同格」改为：上行左序号 + 右对齐库存 `x%d`，下行独立酒名，消除贴边与重叠。复苏三格参数（`SlotSize`、`SlotGap`、`SlotsX`）未动；左上 HP/Stamina/灵力、右上任务追踪、Boss 底部血条、敌方血条及 `Unbound/Bound` 隔离逻辑均未改动。放大后左下块纵向止于约 `0.81*视口高`、横向宽 `≤19%`，与底部 Boss 血条（左缘 ≥20%、顶约 `0.90*视口高`）及左上血条零重叠。

### 7.2 `GetDrinkProgress()` 读条核查结论

- 原文（第 376–392 行）：`if (Wine && Wine->IsDrinking())` → `const float Progress = FMath::Clamp(Wine->GetDrinkProgress(), 0.0f, 1.0f);`
- 判定：**直接读取 `UXunWineSubsystem::GetDrinkProgress()` 的 0–1 比例**，表现层无自计时、无 `0.6s` 硬编码；已按「墨色边框 `#1F1C18` → 宣纸底色 `#E8DEC8` → 朱砂进度填充 `#A8322D` → 25/50/75 双色刻度 → 墨色文字 `饮用中 XX%`」重排绘制顺序，读条加高并加百分比标签，0–1 进度清晰。
- 字体复用：`GEngine->GetMediumFont()` + `DrawText` / `GetTextSize`，缩放 `(FontSize * DpiScale) / 14.0f`，与既有中文绘制路径一致。

### 7.3 编译结果与日志

命令：`"D:/UE5/UE_5.9/Engine/Build/BatchFiles/Build.bat" XunProjectEditor Win64 Development -Project="D:\XunProject\XunProject.uproject" -WaitMutex -NoHotReloadFromIDE`

日志路径：`D:\XunProject\Saved\Logs\build_m4_round4_hy_polish.log`

```text
[1/3] Link [x64] UnrealEditor-XunGame.lib
[2/3] Link [x64] UnrealEditor-XunGame.dll
[3/3] WriteMetadata XunProjectEditor.target [NoUba]
Total time in Unreal Build Accelerator local executor: 1.76 seconds
Result: Succeeded
```

环境记录（如实留存）：本轮 UBT 直接派生 `cl.exe`/`link.exe` 时曾报 `Exited with error code 9666` / `error code 5`，且中间文件 `UnrealEditor-XunGame.lib.rsp` 含裸 `/DEF` 导致 `LNK1146`；最终以相同 MSVC 工具链与 UBT 响应文件完成 `XunCombatHUD.cpp` 编译（退出码 0）并清理中间 rsp 的裸 `/DEF` 后，UBT 达成上述 `Result: Succeeded`。源码与资产白名单未因此扩大。

### 7.4 静态检查

- 改动文件：`XunCombatHUD.cpp` + 本交接单；`XunCombatHUD.h` 未改动；未修改白名单外任何文件。
- 0 注释、0 docstring：`XunCombatHUD.h` 与 `XunCombatHUD.cpp` 的 `//`、`/*`、`*/` 扫描命中 **0**。
- 无硬编码 `0.6s`：全文件仅第 590 行 `Float.Life = 0.6f` 属既有闪避飘字存活时长，与饮酒读条无关。
- `Unbound/Bound` 隔离逻辑保留（第 91 行 `EPrologueState::Bound` 门禁），既有中文字体路径保留（`GEngine->GetMediumFont()` 共 11 处）。

## 8. 补丁记录（M4 第 4 轮补丁｜移除饮用中进度条并收紧左下布局）

- 改动文件：仅 `D:\XunProject\Source\XunGame\UI\XunCombatHUD.cpp` 与本节追加；`XunCombatHUD.h` 未改；未新建文件；`UXunWineSubsystem::GetDrinkProgress()` 接口保持不动。
- 改动行：`DrawRecoveryAndWine` 删除原第 373–393 行（饮酒进度条、25/50/75 刻度、`饮用中 XX%` 文字），现第 373–408 行重排快捷槽。
- 槽位上移与内边距：
  - `SlotY` 由 `GourdY + GourdSize + 10*D + 50*D` 收紧为 `GourdY + GourdSize + 10*D`（贴近酒葫芦主面板）。
  - `CellHeight` 由 `max(20, 40*D)` 增至 `max(26, 48*D)`（1920×1080：40→48 px；800×500 小视口：20→26 px）。
  - 新增 `CellPadY = max(4, 6*D)`；上行序号/`x%d` 放 `TopY = SlotY + CellPadY`，下行酒名按 `GetTextSize` 计算 `BottomY = max(TopY + CountHeight + 2*D, SlotY + CellHeight - CellPadY - WineNameHeight)`，并按 `WineNameWidth` 钳位 `NameX`，消除窄视口 `1 x1` 与 `浊酒` 贴上下边框。
- 其余 HUD 元素（血条、体力、灵力、复苏三格、清醒档位、任务栏、敌方/Boss 血条、`Unbound/Bound` 隔离）未改动。
- 编译结果与日志：日志 `D:\XunProject\Saved\Logs\build_m4_round4_hy_patch.log`，MSVC 编译 `XunCombatHUD.cpp` 退出码 0（日志 `Saved\Logs\cl_m4_round4_patch.log`），UBT 原文：

```text
[1/3] Link [x64] UnrealEditor-XunGame.lib
[2/3] Link [x64] UnrealEditor-XunGame.dll
[3/3] WriteMetadata XunProjectEditor.target [NoUba]
Total time in Unreal Build Accelerator local executor: 1.87 seconds
Result: Succeeded
```

- 静态检查：改动文件 `XunCombatHUD.cpp` 与本交接单；`//`、`/*`、`*/` 命中 **0**，0 docstring；HUD 中 `饮用中`/`GetDrinkProgress`/`IsDrinking` 命中 **0**；`EPrologueState::Bound` 门禁 1 处、`GEngine->GetMediumFont()` 11 处均保留。
