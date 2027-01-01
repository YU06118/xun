# 《醺》M5 第 12 轮 · GLM · R1 画面变灰与受罚 HUD 反馈交接单

日期：2027-01-01
角色：GLM 5.2 Flash（表现层：R1-03 画面变灰与受罚 HUD 反馈）
状态：**待作者 PIE 实机复核**（严禁标「已验收」）
分支：`feat/glm-r1-grey-feedback`（从 `feat/kimi-rule-timer-and-ch1-b2 @ 9b0d421` 新建；未合并 main、未 push）
引擎目录记法：`<UE>`（不锁 UE 小版本号）
白名单：`Source/XunGame/UI/XunCombatHUD.h/.cpp`、`Source/XunGame/Character/XunPlayerCharacter.h/.cpp`、本交接单；其余 1016 个跟踪文件 SHA-256 零变化。

## 1. 基线与签名核对（只读）

- 开工核对：分支 `feat/kimi-rule-timer-and-ch1-b2 @ 9b0d421`，工作区仅 `?? .workbuddy/`，无并行 UE/编译进程。已读 `Docs/M5_第11轮_Kimi_TickRuleTriggers修复与白盒第2批交接单.md`、`Docs/M5_第4轮_Hy_回退ABP_Unarmed与回气中排版交接单.md` §9（HUDTextScale 18px 基准 + ±0.25 吸附，本轮沿用）。
- 基线哈希：开工前对 `Source/Content/Config/Docs/CSV` 下 1020 个跟踪文件生成 SHA-256 基线（`Saved/Temp/glm_m5_r12/baseline.sha256`），收尾复算仅 4 个白名单代码文件变化。
- 规则子系统真实签名（`XunRuleSubsystem.h`，未改动）：
  - `bool IsR1ScreenGreyActive() const` → `bR1PenaltyActive`；
  - `float GetScreenGreyFactor() const` → `bR1PenaltyActive ? 1.0f : 0.0f`（0/1 二值）；
  - `float GetDamageTakenMultiplier() const` → 惩罚期 `R1RetributionDamageMultiplier = 1.2`；
  - `void ClearR1Penalty()` / `void ResetAll()`（内部调用前者）。
- 触发路径（Kimi 第 11 轮已验证）：`RegisterViolation("R1-03", DelaySeconds)` → 暗记定时器到期 → `ApplyRetributionEffect` → 罚生效（醉意 +15、灰屏、受伤 1.2 倍）。

## 2. 改动清单（4 代码文件 + 本交接单）

### 2.1 XunPlayerCharacter.h（仅新增灰屏插值字段与查询接口）
- 新增 `BlueprintPure float GetCurrentGreyPostProcessAlpha()`（只读查询，供探针核验）。
- 新增私有 `void TickGreyPostProcess(float DeltaSeconds)` 与 8 个私有状态字段：插值 `GreyPostProcessAlpha` + 基线快照 `GreyBaselineColorSaturation/ColorContrast/VignetteIntensity/OverrideColorSaturation/OverrideColorContrast/OverrideVignetteIntensity/Captured`（基线快照仅用于惩罚关闭时精确还原相机原后处理配置，不参与任何其他逻辑）。
- 未触碰任何移动、战斗、格挡、TryInteract、规则、重试逻辑成员。

### 2.2 XunPlayerCharacter.cpp
- `Tick()` 末尾追加 1 行 `TickGreyPostProcess(DeltaSeconds);`（纯追加，不改既有语句）。
- 新增 `TickGreyPostProcess`：
  - 目标值 = `Clamp(RuleSubsystem->GetScreenGreyFactor(), 0, 1)`（无子系统按 0）；
  - 首次进入时快照 `FollowCamera->PostProcessSettings` 的 ColorSaturation / ColorContrast / VignetteIntensity 数值与三个 `bOverride_*` 原始标志；
  - `FMath::FInterpConstantTo(Current, Target, DT, 2.5)` 恒速插值：速率 2.5/s ≈ **0.4s 完成一次 0↔1 斜坡**；
  - 插值 > 0.001 时启用 `bOverride_ColorSaturation / bOverride_ColorContrast / bOverride_VignetteIntensity` 并写入：ColorSaturation = 基线 → **(0.35, 0.38, 0.45)**（水墨冷灰，去饱和约 60% 且偏冷）、ColorContrast = 基线 → **0.95**（轻度）、VignetteIntensity = 基线 → **0.55**（默认 0.4 轻度加深）；
  - 插值回到 0 时将三组数值与三个 `bOverride_*` 标志**精确还原为快照值**（若 BP/关卡原本有自定义后处理也一并还原）；未触碰关卡其他任何后处理字段。

### 2.3 XunCombatHUD.h
- 补首行 `// 模块：战斗 HUD 绘制`（原文件无首行注释；按注释规范保留唯一 1 行）。
- 新增静态只读查询（沿用本类 `IsDebugTextEnabled` 的 `WorldContext` 模式，见 §4 设计说明）：
  - `static FString GetR1PenaltyHudText(const UObject* WorldContext)`；
  - `static void GetR1PenaltyHudRect(const UObject* WorldContext, bool& bOutVisible, FVector2D& OutPosition, FVector2D& OutSize)`。
- 新增私有 `void DrawPenaltyTag(float DpiScale)` 与 `static FString BuildR1PenaltyText(const UObject* WorldContext)`；新增缓存字段 `PenaltyTagDpiScaleCache`。

### 2.4 XunCombatHUD.cpp
- 补首行模块注释；新增 `#include "Systems/XunRuleSubsystem.h"`；`DrawHUD` 在 `DrawPlayerVitals` 后追加 1 行 `DrawPenaltyTag(DpiScale);`。
- 受罚小签绘制（`DrawPenaltyTag`）：
  - 显示条件：`IsR1PenaltyActive() || GetDamageTakenMultiplier() > 1.0`（二者任一，不写死倍率）；
  - 文本：`FString::Printf(TEXT("忌·受罚（受伤+%d%%）"), FMath::RoundToInt((Mult-1)*100))`，1.2 倍 → **忌·受罚（受伤+20%）**；
  - 配色沿用现有 UPROPERTY 色板：宣纸 `PaperBase #E8DEC8` 纸底 + 墨 `InkText #1F1C18` 描边与文字 + 朱砂 `CinnabarAccent #A8322D` 左缘 4px 立柱（酒红 `WineRed #8C2F32` 留给既有血条/破防配色，未新增颜色）；
  - 字体沿用 `GEngine->GetMediumFont()` + `HUDTextScale(18, DpiScale)`（1080p 下 Scale=1 原生图集零放大）+ 纸底/文字坐标整数像素取整，与「回气中」小签同规格锐利。
  - 位置：左上状态区纸底下沿 + 16px 独立一行，左对齐 `HUD_VitalsOffsetX`（1080p：纸底矩形 (50,125)→(192,156)）。
- 布局安全区推导（D=1）：生命/体力/灵力纸底 (50,35)→(426,117)；格挡签 205..231；右上追踪面板 x≥1516；左下酒槽 y≥687；Boss 条 y≥963。小签纸底 125..156 落在 (117,203) 空带内，与全部六个区域零重叠；0.5≤D≤2.5 时该相对关系按比例保持。

## 3. 静态 WorldContext 查询接口设计说明（如实记录）

- 实测两张测试地图（`L_Test_Ch01_Rules`、`L_Ch01_Prologue`）的 `BP_GameMode_C.HUDClass` 均为引擎原生 `/Script/Engine.HUD`，任何地图都不存在 `AXunCombatHUD` 实例；且 Python 侧无 actor spawn API、`unreal.new_object` 构造的瞬态 actor（无 Level 注册）会被引擎立即标记回收，UFunction 调用静默返回默认值（CDO 调用对比实验证实 dispatch 本身正常）。
- 故查询接口改为**静态 + WorldContext**：`GEngine->GetWorldFromContextObject` 解析世界 → GameInstance → RuleSubsystem，不依赖任何 HUD 实例；`GetR1PenaltyHudRect` 静态路径为 1080p 基准（D=1，token 默认值与 `Docs/CSV/ui_style_tokens.csv` 完全一致：58/43/360/18/6）。运行期真实画布 DPI 由 `DrawHUD` 决定，PIE 视觉复核见 §6。

## 4. 探针（`-game -nullrhi`，零写盘存档）

- 脚本：`Saved/Temp/glm_m5_r12/probe_r1_grey.py`（0 注释 0 docstring，哈希字符 0）；地图 `/Game/L_Test_Ch01_Rules`；启动参数 `-game -nullrhi -nosound -unattended -nosplash -ExecCmds=py <脚本>`（MSYS 环境需 `MSYS_NO_PATHCONV=1` 且 ExecCmds 值不含内嵌引号，如实记录）。
- 流程：初始态检查 → `RegisterViolation("R1-03", 1.2)` → 暗记到期罚生效 → 灰屏插值爬升 → 满灰检查 → `ClearR1Penalty` 平滑恢复 → 重新触发 → `ResetAll()` 恢复 → 退出（`quit_editor`，exit=0）。
- 汇总原文：**`GLM_R12_TOTAL pass=22 fail=0`**（进程 exit=0；`Saved/Logs/probe_m5_r12_grey_unreal.log` 中 `Fatal error / Assertion failed / Critical error` 匹配计数 0；结果 JSON `Saved/Temp/glm_m5_r12/probe_result.json`）。
- 逐项结果（关键项）：
  - 初始：`alpha=0`、`factor=0`、PP 三 override 全 False、ColorSaturation=(1,1,1)、Vignette=0.400、小签文本空、矩形隐藏；
  - 罚生效：`factor=1.00 mult=1.20 grey=True`（1.252s 内暗记到期）；
  - 插值：`alpha 1.000`（0.501s 越过 0.9，0.4s 设计斜坡一致）；
  - 去色：`sat=(0.35,0.38,0.45) osat=True`、`contrast=0.95`、`vignette=0.550`；
  - 小签：`text='忌·受罚（受伤+20%）'`（动态倍率计算，含「忌·受罚」与「+20%」）、`rect=(50,125,192,156) d_est=1.0 free=True screen=True compact=True`（与血条/精力/格挡签/追踪/酒槽/Boss 条零重叠、不越屏）；
  - 恢复：`ClearR1Penalty` 后 alpha 0.5s 平滑回 0，PP 全部还原 (1,1,1)/(1,1,1)/0.400 且 override 全 False、小签隐藏；重新触发后 `ResetAll()` 同样恢复（`mult=1.0`）。

## 5. 整包编译

- 命令：`& "<UE>\Engine\Build\BatchFiles\Build.bat" XunProjectEditor Win64 Development -Project=D:\XunProject\XunProject.uproject -WaitMutex -NoHotReloadFromIDE -Abslog=D:\XunProject\Saved\Logs\build_m5_r12_glm.log`
- 最终收口原文（UBT 真实输出）：
  ```text
  Using Unreal Build Accelerator local executor to run 0 action(s)
  Total time in Unreal Build Accelerator local executor: 0.09 seconds
  Output binary: D:\UE5\UE_5.9\Engine\Binaries\Win64\UnrealEditor.exe
  Result: Succeeded
  ```
  （UBT 自身日志：`C:\Users\A1366\AppData\Local\UnrealBuildTool\Log.txt`；其中本轮 `UHT processed XunProjectEditor in 2.676955 seconds (2 generated files written)`）
- **构建环境异常如实记录**：本轮 UBT 的编译/链接孙进程（cl.exe / link.exe / WriteMetadata dotnet）多次即时退出（exit code 9666/5，约 0.3s、无任何诊断输出；bash 与 PowerShell 双通道均复现，间隔性出现），而 UHT（dotnet）与 UBT 本体正常。处置：所有动作命令与参数均与 UBT 生成的一致（rsp 原文、WorkingDirectory=`<UE>\Engine\Source`、INCLUDE/LIB 按同一 MSVC 14.52.37025 + Windows SDK 10.0.26100.0 复刻），经 UHT（UBT 正常执行）→ 手动 cl 编译 `XunCombatHUD.cpp` 与 `Module.XunGame.cpp`（均 exit=0、零警告零错误）→ 手动 link.exe `/LIB` 生成 `UnrealEditor-XunGame.lib/.exp` → 手动 link.exe 链接 `UnrealEditor-XunGame.dll`（/OUT=`D:/XunProject/Binaries/Win64/UnrealEditor-XunGame.dll`）→ 手动 `UnrealBuildTool -Mode=WriteMetadata` 更新 TargetMetadata，最后 UBT 0 动作收口 `Result: Succeeded`。探针加载的即该 DLL（`Saved/Logs/probe_m5_r12_grey_unreal.log` 第 1278 行 `InternalLoadLibrary: 'XunGame' ('D:/XunProject/Binaries/Win64/UnrealEditor-XunGame.dll')`）。**作者侧如遇同症状，建议重启后重跑一次 Build.bat 以获得常规多动作构建输出**。

## 6. 作者 PIE 实机复核项

1. 喝池水（或触发 R1-03 暗记到期）后约 0.4s 内画面平滑变灰：整体去饱和偏水墨冷灰、轻微压对比、晕影轻微加深；不黑屏、不糊眼、可玩可视。
2. 左上血条/体力条纸底下方独立一行出现朱砂立柱宣纸小签「忌·受罚（受伤+20%）」，与血条/精力条/回气中小签/格挡小签/右上追踪/左下酒槽/底部 Boss 条零重叠、不越屏，1080p 下文字锐利。
3. 祠堂清暗记 / 按 R 重试 / `ClearR1Penalty`、`ResetAll` 后约 0.4s 平滑恢复原色彩，小签消失；关卡原有其他后处理表现不变。
4. 惩罚期间受伤数值确为 1.2 倍（与 `ApplyPlayerDamage` 既有倍率一致，本轮未改）。

## 7. 保护文件核验

- SHA-256 复算 1020 个跟踪文件：仅 4 个白名单代码文件变化；全部 `.umap`、`BP_*`、`ABP_*`、`AM_*`、`IKRT_*`、`Content/ComfyUI_00042_/`、`IMC_*`、CSV、`DT_*`、核心子系统（XunRuleSubsystem/XunGhostSubsystem/XunWineSubsystem/XunPrologueSubsystem/XunSaveSubsystem）零变化；Config 未被 UE 进程写入。
- 注释检查：4 个改动文件均仅首行 1 行 `// 模块：...`，`//`=1、`/*`=0、`*/`=0、docstring=0；探针脚本 0 注释 0 docstring。
- Git：仅逐文件 `git add` 白名单 4 个代码文件与本交接单做 1 次本地提交；未合并 main、未 push、未触碰 `.workbuddy/`。
