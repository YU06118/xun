# M5 第8轮 Kimi 白盒测试点位中文标注交接单

- 状态：**待作者 PIE 实机复核**
- 角色：Kimi（白盒测试辅助可视化）
- 分支：`feat/kimi-ch1-rules-batch1`
- 基线：`808fb60`（第 7 轮提交 `feat/kimi-ch1-rules-batch1`）
- 本次提交：本地白名单提交，包含且仅包含 `XunCh1RuleTestDirector.h`、`XunCh1RuleTestDirector.cpp` 与本交接单共 3 个文件；未合并 `main`，未 `push`。
- 引擎路径约定：下文统一用 `<UE>` 代指本机引擎根目录，不锁定 UE 小版本号。

## 1. 本轮目标与结论

为 `Content/L_Test_Ch01_Rules.umap` 白盒测试图的规则点位、`IP_*` 点位、`TEST_*` 开关与村民跟随者加 3D 投影到屏幕的中文调试标签，并配彩色竖线光柱与贴地光圈方便远看找点。

- 标签总数：17 个（16 个带 `UXunInteractableComponent` 的 Actor + 1 个带 Tag `VillagerFollower` 的村民跟随 Actor）。
- 默认开启：`bShowPointLabels = true`（构造函数成员初值，已摆好的导演实例无需改 `.umap` 即生效）。
- 开关接口：`SetShowPointLabels(bool)`、`TogglePointLabels()`、`IsShowPointLabels()`。
- 竖线与光圈：500cm 彩色竖线（`DrawDebugLine`）+ 交互半径地面光圈（`DrawDebugCircle`），随 `bShowPointLabels` 一起开关。
- 未改任何 `.umap`：`L_Test_Ch01_Rules.umap` 与 `L_Ch01_Prologue.umap` 字节零变化；未改 HUD、动画资产、`IMC_*`、CSV、DataTable、规则子系统。

## 2. 改动文件（仅 2 个代码文件，纯增量追加）

- `Source/XunGame/Systems/XunCh1RuleTestDirector.h`
- `Source/XunGame/Systems/XunCh1RuleTestDirector.cpp`

注释规范核验：两文件均只保留第 1 行 `// 模块：第一章规则白盒测试导演`，其余普通/行内/块注释与 docstring 均为 0；扫描结果 `extra_comments=[]`。

新增可调属性（`Category = "Xun|Test"`）：

| 属性 | 默认值 | 说明 |
| --- | --- | --- |
| `bShowPointLabels` | `true` | 总开关：同时控制文字标签、彩色竖线与地面光圈 |
| `PointLabelHeightCm` | `220.0` | 文字标签相对目标 Actor 位置向上抬升高度（cm） |
| `PointBeaconHeightCm` | `500.0` | 彩色竖线光柱高度（cm） |
| `PointLabelFontScale` | `1.3` | 标签字体缩放 |

新增接口：

- 开关：`SetShowPointLabels(bool)`、`TogglePointLabels()`、`IsShowPointLabels()`。
- 探针/调试只读接口：`GetPointLabelCount()`、`GetPointLabelTexts()`、`GetPointLabelLocations()`、`GetPointLabelColors()`、`GetPointLabelActors()`、`GetPointLabelFont()`、`GetHudPointLabelEntryCount()`、`VerifyHudPointLabelFontsAndTexts()`、`VerifyPointLabelFontHasCjkFallback()`。

实现要点：

1. 目标收集：惰性收集世界内所有带 `UXunInteractableComponent` 的 Actor（16 个）以及 Tag=`VillagerFollower` 的 Actor（1 个），按解析后的短中文名排序缓存到 `PointLabelTargets`，不依赖仅在编辑器宏下存在的 `GetActorLabel()`。
2. 短名映射：按 `GetInteractPointId()` 映射；`IP_NoticeBoard` 因 E03 副本与原告示板共用 ID，按 X 坐标区分（`X < 6000` 判为 E03 副本）。
3. 文字绘制：在 `Tick` 末尾调用 `UpdatePointLabels()`，通过 `UGameplayStatics::GetPlayerController(World, 0)->GetHUD()` 调用 `AHUD::AddDebugText`，参数为 `Duration=0.25`、`Offset == DesiredOffset == LabelLocation`（任意 Alpha 插值都得到同一世界坐标）、`bSkipOverwriteCheck=false`、`bAbsoluteLocation=true`、`bKeepAttachedToActor=false`、`Font=LabelFont`、`FontScale=PointLabelFontScale`、`bDrawShadow=true`。
   - 每个目标对应各自独立的 `SrcActor` 且每目标只挂一条，引擎按 `SrcActor` 原地更新，不会逐帧累积；关闭标签时同时调 `RemoveDebugText` 立即清理 HUD 队列。
4. 绘制链安全：`AddDebugText` 由引擎在 `AHUD::PostRender()` 中调 `DrawDebugTextList()` 绘制，不依赖 `AHUD::DrawHUD()`；本工程 `AXunCombatHUD` 重写了 `DrawHUD` 但未重写 `PostRender`，所以本方案不受 HUD 重写影响，也完全不需要改 HUD 代码。

## 3. 17 个标签与颜色分组对照（世界坐标，单位 cm）

文字位置统一为点位 `ActorLocation + (0, 0, 220)`；竖线从点位位置画到 +500cm；光圈画在点位上方 3cm 贴地平面，半径取运行时已加载 DT 的 `GetInteractRadiusCm()`（若 ≤0 回退 120cm），村民跟随者半径 120cm。

| 标签文字 | 目标 | InteractPointId | 点位坐标 (x, y, z) | 颜色 | 参考光圈半径（来自 DT/实例） |
| --- | --- | --- | --- | --- | --- |
| E03 告示板副本 | `StaticMeshActor_145`（Outliner 名 `E03_NoticeBoardCopy`） | `IP_NoticeBoard`（X=5300 < 6000） | (5300, 250, 0) | 青 `FColor::Cyan` | 180 |
| E04 祠堂 | `Actor_4`（Outliner 名 `IP_ShrineApproach`，底本自带的祠堂 Shrine 点，图中无单独 E04 命名 Actor） | `IP_ShrineApproach` | (10950, 0, 112) | 青 `FColor::Cyan` | 250 |
| E05 谷垛刻痕 | `StaticMeshActor_146`（`E05_HighGround`） | `E05` | (7700, 700, 4) | 青 `FColor::Cyan` | 220 |
| E09 田埂假人 | `StaticMeshActor_147`（`E09_FieldDummy`） | `E09` | (8700, -1400, 28) | 青 `FColor::Cyan` | 220 |
| E11 喝池水 | `StaticMeshActor_148`（`E11_PoolWater`） | `E11` | (9900, -560, 0) | 青 `FColor::Cyan` | 220 |
| E14 扫供桌 | `StaticMeshActor_149`（`E14_AffairAnchor`） | `E14` | (10950, 380, 112) | 青 `FColor::Cyan` | 220 |
| E17 香炉底 | `StaticMeshActor_150`（`E17_IncenseBase`） | `E17` | (10950, -380, 112) | 青 `FColor::Cyan` | 220 |
| 原告示板 | `Actor_0`（`IP_NoticeBoard`） | `IP_NoticeBoard`（X=6250 ≥ 6000） | (6250, 520, 0) | 绿 `FColor::Green` | 180 |
| IP 老槐树 | `Actor_1`（`IP_OldTree`） | `IP_OldTree` | (5500, -320, 0) | 绿 `FColor::Green` | 220 |
| IP 假人门A | `Actor_2`（`IP_FieldDummyA`） | `IP_FieldDummyA` | (8400, -1500, 28) | 绿 `FColor::Green` | 220 |
| IP 酒糟池 | `Actor_3`（`IP_ZaojiPool`） | `IP_ZaojiPool` | (9600, -540, 0) | 绿 `FColor::Green` | 220 |
| 测 切昼夜 | `StaticMeshActor_151`（`TEST_ToggleNight`） | `TEST_ToggleNight` | (450, -400, 0) | 黄 `FColor::Yellow` | 120 |
| 测 叫名 | `StaticMeshActor_152`（`TEST_CallName`） | `TEST_CallName` | (450, -200, 0) | 黄 `FColor::Yellow` | 120 |
| 测 跟随开关 | `StaticMeshActor_153`（`TEST_ToggleFollow`） | `TEST_ToggleFollow` | (450, 0, 0) | 黄 `FColor::Yellow` | 120 |
| 测 第二月 | `StaticMeshActor_154`（`TEST_RaiseSecondMoon`） | `TEST_RaiseSecondMoon` | (450, 200, 0) | 黄 `FColor::Yellow` | 120 |
| 测 绑定行当 | `StaticMeshActor_155`（`TEST_BindGhostRole`） | `TEST_BindGhostRole` | (450, 400, 0) | 黄 `FColor::Yellow` | 120 |
| 村民跟随者 | `StaticMeshActor_144`（`GEO_VillagerFollower`，Tag=`VillagerFollower`） | 无交互组件 | 初始 (700, 200, 45)，标签随实时位置移动 | 橙 `FColor(255,140,0)` | 120 |

颜色计数：青 7、绿 4、黄 5、橙 1，合计 17（探针实测通过）。

## 4. 中文字体方案与一处事实更正（重要）

### 4.1 为什么不用 `DrawDebugString` 或 3D `TextRender`

- `DrawDebugString` 内部调用 `AHUD::AddDebugText` 时把字体传为 `nullptr`，引擎随后用 `GEngine->GetSmallFont()`。实测 `SmallFont` 为 `Offline`（`FontCacheType` 值 0）且 `Characters` 数组长度为 **256**（纯拉丁字符），不含中文字形，画中文必缺字/方框。
- `AHUD::DrawDebugTextList` 只跳过相机背后的字（点积检查），没有超远距离裁切；且屏幕字号固定不随距离缩小，站远时标签会挤在一起重叠，因此配彩色光柱与光圈辅助远看定位。
- 3D `UTextRenderComponent`：默认字体 `RobotoDistanceField` 是 `Offline` 拉丁字体；且引擎源码 `TextRenderComponent.cpp` 明确不支持 Runtime `UFont`（`CreateRenderThreadResources` 遇到 `Runtime` 字体直接返回不建网格）。工程 `Content` 下没有任何 `UFont` 资产，引擎内也无中文 `Offline` `UFont`，因此放弃 3D TextRender，避免乱码与新增字体资产。

### 4.2 对摸底摘要中字体描述的事实更正

- 摸底阶段曾写「`GEngine->GetMediumFont()` 即 `/Engine/EngineFonts/Roboto`」。实机探针发现该描述在当前引擎配置下不成立：`BaseEngine.ini` 中 `MediumFontName` 行处于注释状态，`GEngine->GetMediumFont()` 实际返回引擎在运行期临时创建的 `/Engine/Transient.DefaultRegularFont`（`FontCacheType=Runtime`，`RuntimeFontSource=CoreStyleDefault`，名字为 `DefaultRegularFont`），并非 `Roboto` 资产。
- 为消除任何回退字体不确定性，最终实现改为**显式加载**：`LabelFont = LoadObject<UFont>(nullptr, TEXT("/Engine/EngineFonts/Roboto.Roboto"))`，仅当加载失败才回退 `GEngine->GetMediumFont()`。
- 探针实测确认：
  - `GetPointLabelFont()` 返回字体名 `Roboto`、路径 `/Engine/EngineFonts/Roboto.Roboto`，不是 `SmallFont`。
  - C++ `VerifyPointLabelFontHasCjkFallback()` 返回 `true`：核验 `LabelFont` 为 `Runtime` 缓存类型，其合成字体 `SubTypefaces` 中存在覆盖汉字码位 `0x544A`（「告」）的子字体且挂有 `DroidSansFallback` FontFace 资产。
  - `/Engine/EngineFonts/Faces/DroidSansFallback` 资产可正常加载。

## 5. 编译验证（整包）

命令（PowerShell）：

```powershell
& '<UE>/Engine/Build/BatchFiles/Build.bat' XunProjectEditor Win64 Development '-Project=D:\XunProject\XunProject.uproject' -WaitMutex -NoHotReloadFromIDE
```

结果（进程退出码 `0`，编译日志尾部原文）：

```text
Result: Succeeded
```

编译日志同时记录输出二进制位于 `<UE>/Engine/Binaries/Win64/UnrealEditor.exe`（引擎根路径用 `<UE>` 代指，不锁定版本目录名）。

- 标准输出编译日志：`D:\XunProject\Saved\Logs\build_m5_r8_labels_stdout.log`
- UnrealBuildTool 日志：`C:\Users\A1366\AppData\Local\UnrealBuildTool\Log.txt`

## 6. 运行时只读探针验证

- 关卡：`/Game/L_Test_Ch01_Rules`
- 方式：`UnrealEditor-Cmd.exe` 以 `-game -nullrhi -nosound -unattended -nosplash` 启动，使用 `-ExecCmds="py <脚本路径>"` 原始参数串启动（注意整个 `py 路径` 外层仅一对紧贴 `=` 和末尾的引号，不能再多套一层外层引号）。
- 探针脚本：`D:\XunProject\Saved\Temp\kimi_m5_r8\kimi_r8_label_probe.py`（位于 `Saved` 下，未入库，未跟踪到 Git；脚本 0 行 `#` 注释、0 docstring）
- 结果 JSON：`D:\XunProject\Saved\Logs\kimi_r8_label_probe.json`
- 引擎日志：`D:\XunProject\Saved\Logs\kimi_r8_label_probe_unreal.log`
- 汇总原文：

```text
KIMI_LABEL_TOTAL pass=18 fail=0
```

- 进程退出码 `0`，引擎日志中 `Fatal error` / `Assertion failed` / `Unhandled Exception` 行数为 `0`。

18 条通过用例摘要：

1. `director_found`：找到导演 Actor。
2. `default_bShowPointLabels_true`：方法与属性读取默认均为 `True`（未改 `.umap`）。
3. `label_count_is_17`：标签数与文本、坐标、颜色、目标数组长度均为 17。
4. `label_text_set_exact_match`：17 条短中文标签集合与期望完全一致。
5. `label_texts_no_garble_chars_and_have_cjk`：17 条文本均不含 `?` 替代符和 U+FFFD，全部含汉字。
6. `label_positions_cover_16_static_points_exact_z_offset`：16 个静态点标签位置与期望坐标误差 ≤1cm，Z 偏移严格为点位 Z + 220cm。
7. `label_locations_track_live_actor_positions_with_220cm_lift`：全部 17 条标签 XY 与目标实时 Actor 位置一致、Z = 目标 Z + 220（误差 <1cm）。
8. `color_grouping_cyan7_green4_yellow5_orange1_and_500cm_beam`：颜色分组青 7 / 绿 4 / 黄 5 / 橙 1，光柱高度 500cm。
9. `point_label_font_is_runtime_robot_not_smallfont`：字体为 `/Engine/EngineFonts/Roboto.Roboto`，C++ CJK 回退核验为 true，`SmallFont` 字符数核验为 256，`DroidSansFallback` 资产可加载。
10. `hud_debug_text_list_has_17_point_entries`：真实 `AHUD` 内部 `DebugTextList`（通过 C++ 反射读取）中属于本轮标签目标的条目数为 17。
11. `hud_entries_font_runtime_and_chinese_texts_match_exactly`：C++ 逐条核验上述 17 个 HUD 调试文本条目的 `Font` 指针等于 `LabelFont`、`FontCacheType == Runtime`（非 SmallFont），且 `DebugText` 字串与 17 条中文标签完全一致，证明送入 HUD 队列的中文未发生乱码或替换。
12. `set_show_point_labels_false_immediate_state`：调用 `SetShowPointLabels(false)` 后开关变 false，标签数立即为 0。
13. `labels_stay_cleared_after_ticks_while_off`：关闭后跨多帧 Tick，导演标签数与 HUD 队列中本组标签条目数均保持 0。
14. `toggle_point_labels_flips_back_to_true`：`TogglePointLabels()` 将开关切回 true。
15. `after_toggle_on_17_labels_and_hud_font_ok`：重新开启后恢复 17 条，HUD 队列 17 条且字体与中文文本核验再次通过。
16. `villager_test_displacement_applied`：村民 Actor 测试位移生效（纯内存移动）。
17. `villager_label_tracks_live_move`：村民移动后标签位置 XY 误差 0.00cm、Z 误差 0.00cm，随后已把村民移回原位。
18. `no_disk_savefiles_created`：探针前后 `Saved/SaveGames` 目录文件均为 0，零磁盘存档写入。

### 探针验证边界（如实说明）

- `-game -nullrhi` 模式无真实渲染像素，探针验证的是「送入 HUD 调试文本队列的数据、字体类型与中文回退字体资产」层面的正确性与坐标覆盖，不等于肉眼在屏幕上看过字形。
- 屏幕上肉眼效果（字形清晰度、遮挡、远距离重叠观感、光柱/光圈颜色是否醒目）须由作者在 PIE 中实机复核，故状态标为 **待作者 PIE 实机复核**。
- 首次采样（第 0 步）记录的 `hud_class` 字符串为 `HUD`；后续检查均由导演在运行时实时取 `PlayerController->GetHUD()` 并通过 C++ 反射读取实际 `DebugTextList`，核验结果为 17 条且 `verify=True`。

## 7. 保护文件 SHA-256 零变化核验

- 共核验 **87 个保护文件**（含全部 `BP_*`、`ABP_*`、`AM_*`、`IKRT_*`、`IMC_*` 资产、`DT_InteractPoints.uasset`、两张 `.umap`、`XunCombatHUD.cpp/.h`、`XunTypes.h`、`XunPlayerCharacter.*`、`XunRuleSubsystem.*`、`XunInteractableComponent.*`、CSV 与 `.gitignore`），与本轮动手前基线相比：**差异 0 个（protected_diffs=[]）**。
- 原有工作区 **13 个非本轮文件**（11 个既有 `M` + 2 个既有未跟踪交接单）SHA-256 与动手前基线逐一比对：**差异 0 个（worktree_diffs=[]）**，字节完全未动，也均未纳入提交。

关键文件基线哈希摘录（动手前后完全一致）：

| 文件 | SHA-256 |
| --- | --- |
| `Content/L_Test_Ch01_Rules.umap` | `3F7C7BD8E19354FC6E478CA5D4AF72F583D672D64485413B67C4EA610DBDAA6C` |
| `Content/L_Ch01_Prologue.umap` | `8F5941B4A8B67B4786CBD129CE8A76E34A598739B86F1909753918F28B5CB97F` |
| `Content/Blueprints/BP_PlayerCharacter.uasset` | `6605F066695E5FFFC2E0BF76E2744957EFAC72F4D4C4EE29CA806DD4AFCC2130` |
| `Content/Animations/ABP_Xun.uasset` | `13DE1BB68F495D880F2983AA24E97C030A1CFF7DDF84F0314504DC5085419937` |
| `Content/Data/DT_InteractPoints.uasset` | `6C113378E1658CE3FAF566ADE9A6DC1E5FA9B700495B3A4F9FE464F60F4A28CB` |
| `Source/XunGame/UI/XunCombatHUD.cpp` | `DEFE4BBC038832512931BEB11226C2DE68A4F8999AAEA5D2A7B19333B4AC81E0` |
| `Content/Input/IMC_Combat.uasset` | `38CE41D0B52F58470BD28D9B23328BF4F8232A6D9F025890979903EE7FD8CCE7` |
| `Content/Input/IMC_Default.uasset` | `99B2C2A80D3251141BE6CBD434A3073D76A0B745A53412F2FB0EB0905E84EAD9` |
| `Content/Input/IMC_MouseLook.uasset` | `6A00157CD520EDCF0B037D7091BFE188FA6EB7C48465F695981F7CBE5FB4CC80` |
| `Content/Input/IMC_Prologue.uasset` | `B0BB2D251DE0C15BDCDC1432CC33088186DE000E608D1804D75F3D2AE923B9FD` |

## 8. 作者 PIE 复核建议步骤与已知边界

建议复核步骤：

1. 在编辑器中打开 `Content/L_Test_Ch01_Rules`，直接进 PIE（不需要改地图里任何属性，`bShowPointLabels` 已默认 true）。
2. 站在出生点（(200, 0, 92) 附近）向 +X 方向看：东侧一排 5 个黄色标签与光柱为测试开关；远处青色系为 E03 副本、E04 祠堂、E05/E09/E11/E14/E17；绿色为其余 4 个旧 `IP_*`；橙色为村民跟随者。
3. 在控制台或蓝图中调用导演 `TogglePointLabels` / `SetShowPointLabels` 可切换标签与光柱光圈显示，肉眼对比纯场景效果。

已知边界与风险：

- 本导演类如果以后被放进其他关卡，会自动收集该关卡内所有交互组件 Actor 与 `VillagerFollower` Actor；未命中已知映射表的额外交互点会回退显示其 `InteractPointId`（不崩溃）。正式关卡 `L_Ch01_Prologue` 内没有放置本导演，不受影响。
- E03 副本与原告示板共用 `IP_NoticeBoard` 的区分阈值 `X < 6000` 针对当前地图坐标（5300 与 6250）设定；若以后大幅移动其中一个跨过该阈值，需同步调整该阈值。
- 远距离时文字屏幕字号固定，多个标签投影靠近时仍可能文字重叠，竖线与光圈用于此时定位。
- 原有工作区 11 个 `M` 与 2 个 `??` 交接单仍按原样保留，未纳入本轮提交；本轮未合并 `main`、未 `push`。
