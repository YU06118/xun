# 醺 · UE5 工程配置说明（M0）

- 依据：`游戏计划书_v2.0_UE5版.md` §7（UE5 技术架构与工程规范）、§9.3（DataTable 清单）、§4.2（序章灯光雾效最小配置）。
- 工程位置：`D:\XunProject`；本机引擎：Unreal Engine 5.9（安装路径 `D:\UE5\UE_5.9`，注册名 `5.9`）。
- 本文所有 ini 段落均为配置说明，**本轮没有改动 `Config/` 下的任何文件**；需要时由你在编辑器 Project Settings 或手动编辑 ini 落地。

## 1. 工程现状与模块结构

| 项 | 状态 | 说明 |
| --- | --- | --- |
| 工程创建方式 | 已有（你创建） | UE 5.9 第三人称模板工程，`EngineAssociation = 5.9` |
| `XunProject` 模块 | 保留（模板原有） | 主游戏模块，含模板角色 / GameMode / PlayerController 与 Combat、Platforming、SideScrolling 三个模板变体；`IMPLEMENT_PRIMARY_GAME_MODULE` |
| `XunGame` 模块 | 本轮新增 | 核心逻辑模块（`Source/XunGame/`），`IMPLEMENT_MODULE(FDefaultModuleImpl, XunGame)`；一个目标只能有一个 `IMPLEMENT_PRIMARY_GAME_MODULE`，所以 XunGame 作为非主模块接入 |
| 模板内容 | 本轮未删除 | `Content/ThirdPerson`、`Content/Variant_*`、`Content/Input` 等模板资产仍保留；是否清理由作者决定。M1 启用自有 GameMode / 角色 / 关卡后可移除模板变体以减少编译项 |
| 本地编译验证 | Game 与 Editor 目标均已通过 | Editor 目标 `XunProjectEditor Win64 Development` 已由作者在本机编通（`Result: Succeeded`，`Binaries/Win64/` 已有 `UnrealEditor-XunGame.dll`、`UnrealEditor-XunProject.dll`）；Game 目标 `XunProject Win64 Development` 在等源副本上 UBT 编译 + 链接成功 |

## 2. 本轮对已有工程文件的修改

| 文件 | 修改内容 |
| --- | --- |
| `XunProject.uproject` | `Description` 改为“醺 · UE5 工程”；`Modules` 追加 `XunGame`（Type=Runtime，LoadingPhase=Default）；`Plugins` 追加 `EnhancedInput`、`CommonUI`（Enabled=true）；其余模板模块与插件保持原样 |
| `Source/XunProject.Target.cs` | `ExtraModuleNames` 追加 `"XunGame"` |
| `Source/XunProjectEditor.Target.cs` | `ExtraModuleNames` 追加 `"XunGame"` |

注意：`.uproject` 与 `Target.cs` 的修改已随 M0 第 1 轮生效并完成 Editor 编译。后续若再次修改 `.uproject`、`Target.cs` 或 C++，请先关闭已打开的 Unreal Editor（退出 Live Coding）再重新生成 / 编译；若关闭时弹窗询问是否保存工程设置或 `.uproject`，选择**不保存 / 不覆盖**，并在重开后按第 8 节清单确认修改仍在。

## 3. 新增文件与目录

```text
D:\XunProject\
├─ Source\
│  └─ XunGame\
│     ├─ XunGame.Build.cs
│     ├─ XunGame.h / XunGame.cpp
│     ├─ Core\
│     │  ├─ XunTypes.h
│     │  ├─ XunSaveGame.h / XunSaveGame.cpp
│     │  ├─ XunSaveSubsystem.h / XunSaveSubsystem.cpp
│     │  ├─ XunGameInstanceSubsystem.h / XunGameInstanceSubsystem.cpp
│     │  └─ XunDataSubsystem.h / XunDataSubsystem.cpp
│     ├─ Character\
│     │  ├─ XunPlayerCharacter.h / XunPlayerCharacter.cpp
│     │  └─ XunStaminaComponent.h / XunStaminaComponent.cpp
│     ├─ Combat\
│     │  └─ XunHeightBandLibrary.h / XunHeightBandLibrary.cpp
│     └─ Systems\
│        ├─ XunRuleSubsystem.h / XunRuleSubsystem.cpp
│        └─ XunGhostSubsystem.h / XunGhostSubsystem.cpp
└─ Docs\
   ├─ UE5_EnhancedInput_配置表.md
   ├─ UE5_工程配置说明.md
   ├─ M0_基线第1轮_接口与验收.md
   └─ CSV\
      ├─ monsters_ch1.csv
      ├─ bosses_ch1.csv
      ├─ rules_ch1.csv
      ├─ ghosts_ch1.csv
      └─ height_bands.csv
```

### 3.1 XunGame.Build.cs 依赖

- `PublicDependencyModuleNames`：`Core`、`CoreUObject`、`Engine`、`InputCore`、`EnhancedInput`、`CommonUI`、`UMG`、`Slate`、`SlateCore`。
- `PublicIncludePaths`：`XunGame`，因此模块内统一用 `#include "Core/XunTypes.h"` 这类以模块根为起点的路径。
- 全部源文件 0 注释（注释类说明都在 `Docs/`）。

### 3.2 计划书 §7.4 目录对照

| 计划书目录（位于 XunProject 下） | 当前状态 | 后续里程碑 |
| --- | --- | --- |
| `Source/XunGame/Core` | 本轮已建 | 后续可加 `XunGameMode`、`XunPlayerController` 等 |
| `Source/XunGame/Character` | 本轮已建 | M2 加 `XunAnimInstance`、格挡 / 战斗组件 |
| `Source/XunGame/Combat` | 本轮已建高度带纯函数库 | M2 加 `CombatComponent`、`BossBase`、`EnemyBase` |
| `Source/XunGame/Systems` | 本轮已建规则 / 行当子系统 | 后续加 `WineSubsystem`、`QuestSubsystem`、`AudioSubsystem` |
| `Source/XunGame/UI` | 未建 | M1 起建 CommonUI 基类、HUD、五页签面板 |
| `Content/Data` | 目录未建 | 导入 CSV 生成 `DT_*`（见第 6 节） |
| `Content/Input` | 模板已有少量 `IA_*` / `IMC_*` | 按《UE5_EnhancedInput_配置表》重建 / 补全 |
| `Content/Maps` | 模板有 `Lvl_ThirdPerson` 等 | 待建 `L_MainMenu`、`L_Ch01_Village`、`L_Ch01_Cellar` 等 `.umap` |
| `Content/Blueprints` | 模板有少量模板蓝图 | 待建 `BP_PlayerCharacter`、`BP_Enemies`、`BP_GameMode` 等 |
| `Docs/CSV` | 本轮已建 5 张首版源表 | 后续补 `realms.csv`、`wines.csv`、`skills.csv`、`classes.csv`、`faces.csv`、`shadows.csv`、`sanity.csv`、`loot.csv`、`shop.csv` 等（§9.3） |

## 4. C++ 与蓝图分工（沿用 §7.2）

- 本轮 C++ 只做数据、状态机、纯函数与接口骨架；不绑定输入、不写 UI、不写关卡逻辑。
- 蓝图 / 编辑器负责：AnimBlueprint、CommonUI / UMG、Niagara、MetaSound、Sequencer、关卡摆件，以及 `IA_*` / `IMC_*` / `DT_*` / `BP_*` / `L_*` 资产。
- 所有数值与规则通过 `UDataTable` 读取，禁止在蓝图节点或 C++ 里写死伤害、规则延时等业务数值（§7.6）。

## 5. Config ini 建议

### 5.1 DefaultInput.ini

当前模板工程已包含（保持即可）：

```ini
[/Script/Engine.InputSettings]
DefaultPlayerInputClass=/Script/EnhancedInput.EnhancedPlayerInput
DefaultInputComponentClass=/Script/EnhancedInput.EnhancedInputComponent
```

- 键位不写入 ini，只放在 `IA_*` 与 `IMC_*` 资产中，详见 `Docs/UE5_EnhancedInput_配置表.md`。
- `bEnableMouseSmoothing=True` 为模板默认；手感是否关闭在实机验收时再定，M0 不改。

### 5.2 DefaultGame.ini

当前 `ProjectName` 仍是模板值 `Third Person Game Template`。建议在 Project Settings → Project → Description 或手动编辑：

```ini
[/Script/EngineSettings.GeneralProjectSettings]
ProjectName=醺
ProjectVersion=0.1.0
```

打包前（M8 或首次出包测试）在 Project Settings → Packaging 勾选 Advanced 里的“额外总是烘焙的目录”，或手动加：

```ini
[/Script/UnrealEd.ProjectPackagingSettings]
+DirectoriesToAlwaysCook=(Path="/Game/Data")
```

原因：`UXunDataSubsystem` 用字符串路径 `/Game/Data/DT_*` 在运行时 `LoadObject`，没有蓝图或 UPROPERTY 直接引用这些表；不加入 AlwaysCook 时 Shipping 包不会带上 DataTable。编辑器 PIE 不受影响。

当前 `DefaultGame.ini` 末尾已有 CommonUI 的 ConsoleVariables，保持不动。

### 5.3 DefaultEngine.ini

当前仍指向模板地图与模板 GameMode：

```ini
[/Script/EngineSettings.GameMapsSettings]
GameDefaultMap=/Game/ThirdPerson/Lvl_ThirdPerson.Lvl_ThirdPerson
EditorStartupMap=/Game/ThirdPerson/Lvl_ThirdPerson.Lvl_ThirdPerson
GlobalDefaultGameMode=/Game/ThirdPerson/Blueprints/BP_ThirdPersonGameMode.BP_ThirdPersonGameMode_C
```

- **M0 阶段保持不动**，不要改成尚不存在的资产路径，否则启动报错。
- M1 建好 `L_MainMenu` 与 XunGame 的 GameMode 蓝图后再切换（路径以实际创建资产为准）：

```ini
[/Script/EngineSettings.GameMapsSettings]
GameDefaultMap=/Game/Maps/L_MainMenu.L_MainMenu
EditorStartupMap=/Game/Maps/L_MainMenu.L_MainMenu
GlobalDefaultGameMode=/Game/Blueprints/BP_XunGameMode.BP_XunGameMode_C
```

- 渲染：当前模板为 DX12 / SM6、Lumen 默认开启、`r.RayTracing=True`、`r.Substrate=True`。计划书 §7.5 口径是 Deferred + TSR，Demo 默认 SkyAtmosphere + ExponentialHeightFog，Lumen 只作高画质可选、中低画质走轻量动态主光 + 烘焙 / 天光兜底；这些在 M2 / M7 按实机帧率再调，M0 不改。
- 灯光与雾效最小配置（§4.2，M1 建序章关卡时用）：1 盏冷色低角度 DirectionalLight + SkyAtmosphere + ExponentialHeightFog（Volumetric Fog，视距 3,000–8,000 cm）；牌坊灯笼 / 酒糟池局部 PointLight 半径 ≤ 900 cm；PostProcessVolume 轻暗角 Intensity 0.35 + 极轻远景景深 + 统一 LUT，Demo 阶段禁用重度全屏水墨描边。
- 碰撞：`AXunPlayerCharacter` 构造里把 SpringArm 的 `ProbeChannel` 设为 `ECC_WorldStatic`、`ProbeSize = 18`、`bDoCollisionTest = true`，因此相机防穿墙只检测静态墙体。关卡里墙体 / 地面网格保持默认 Static 网格与 WorldStatic 阻挡；小怪、纸人等动态物体不要放进 WorldStatic。无需修改 ini 碰撞通道。

## 6. CSV → DataTable 导入对照

| CSV 源表（`Docs/CSV/`） | DataTable 资产（`Content/Data/`） | Row Structure（C++ 结构体） | `UXunDataSubsystem` 默认 Key / 路径 |
| --- | --- | --- | --- |
| `monsters_ch1.csv` | `DT_Monsters` | `MonsterRow`（`FMonsterRow`） | `DT_Monsters` → `/Game/Data/DT_Monsters.DT_Monsters` |
| `bosses_ch1.csv` | `DT_Bosses` | `BossRow`（`FBossRow`） | `DT_Bosses` → `/Game/Data/DT_Bosses.DT_Bosses` |
| `rules_ch1.csv` | `DT_Rules` | `RuleRow`（`FRuleRow`） | `DT_Rules` → `/Game/Data/DT_Rules.DT_Rules` |
| `ghosts_ch1.csv` | `DT_Ghosts` | `GhostRow`（`FGhostRow`） | `DT_Ghosts` → `/Game/Data/DT_Ghosts.DT_Ghosts` |
| `height_bands.csv` | `DT_HeightBands` | `HeightBandRow`（`FHeightBandRow`） | `DT_HeightBands` → `/Game/Data/DT_HeightBands.DT_HeightBands` |
| `realms_ch1.csv` | `DT_Realms` | `RealmRow`（`FRealmRow`） | `DT_Realms` → `/Game/Data/DT_Realms.DT_Realms` |
| `interact_points_prologue.csv` | `DT_InteractPoints` | `XunInteractPointRow`（`FXunInteractPointRow`） | `DT_InteractPoints` → `/Game/Data/DT_InteractPoints.DT_InteractPoints` |
| `prologue_config.csv` | `DT_PrologueConfig` | `XunPrologueConfigRow`（`FXunPrologueConfigRow`） | `DT_PrologueConfig` → `/Game/Data/DT_PrologueConfig.DT_PrologueConfig` |
| `visual_palette.csv`（Hy 产出，未改动） | `DT_VisualPalette` | `VisualPaletteRow`（`FVisualPaletteRow`） | `DT_VisualPalette` → `/Game/Data/DT_VisualPalette.DT_VisualPalette` |
| `ui_style_tokens.csv`（Hy 产出，未改动） | `DT_UIStyleTokens` | `UIStyleTokenRow`（`FUIStyleTokenRow`） | `DT_UIStyleTokens` → `/Game/Data/DT_UIStyleTokens.DT_UIStyleTokens` |
| （后续规划，本轮无 CSV） | `DT_Wines` | `WineRow`（`FWineRow`） | `DT_Wines` |
| （后续规划，本轮无 CSV） | `DT_Skills` | `SkillRow`（`FSkillRow`） | `DT_Skills` |

导入步骤（编辑器内完成）：

1. 在 Content 下新建文件夹 `Data`（对象路径 `/Game/Data`）。
2. 右键 `Content/Data` → Import，选择 `Docs/CSV/` 下对应 CSV；若编辑器要求先建表：右键 → Miscellaneous → Data Table，Row Structure 选上表对应结构体，生成资产后改名 `DT_Monsters` 等，再对源文件做 Reimport。
3. 资产名与目录必须严格等于上表（`UXunDataSubsystem` 在 `Initialize` 时按 Key 拼 `/Game/Data/<Key>.<Key>` 自动加载，缺失时静默跳过，不报错；之后也可用 `LoadDefaultTables()` 重新加载）。
4. 导入后检查：DataTable 中能看到全部行与中文文本；Output Log 无 `Problem assigning string ...`、`Cannot find Property for column ...` 等 DataTable 导入问题。
5. CSV 约定：UTF-8 无 BOM；首列 `---` 为行名；后续列名与 C++ `UPROPERTY` 字段名逐字一致；布尔写 `True` / `False`；枚举写枚举值内部名（如 `ground_melee`、`Tutorial`、`Genuine`、`AttackerHeight`）；空引用写 `None`；小数写 `0.8`、`0.5` 形式。修改字段或列名时必须同步改 `XunTypes.h` 与 CSV（§7.6）。
6. 一键导入：编辑器菜单 Tools → Execute Python Script 运行 `Docs/Scripts/import_all_datatables.py`，自动创建 `/Game/Data`、按实际反射名导入并保存上方 10 张 DataTable，可重复执行（覆盖更新）。

## 7. 编译与 VS 工程生成步骤（后续改 C++ 时复验用）

> 说明：M0 与 M1 第 1 轮的 `XunProjectEditor Win64 Development`、`XunProject Win64 Development` 均已在本机编通（`Result: Succeeded`）。以下步骤供后续修改 C++ 重新生成工程 / 编译时使用。

1. 关闭当前打开 `D:\XunProject` 的 Unreal Editor（编辑器打开时 Live Coding 会话激活，命令行 UBT 会拒绝编译并提示 “Unable to build while Live Coding is active”）。
2. 重新生成 VS 工程：右键 `XunProject.uproject` → Generate Visual Studio project files；或命令行执行：
   `D:\UE5\UE_5.9\Engine\Build\BatchFiles\Build.bat -projectfiles -project="D:\XunProject\XunProject.uproject" -game -rocket -progress`
3. 打开 `XunProject.sln`，配置选 `Development Editor`、平台 `Win64`，生成；或直接双击 `XunProject.uproject`，让编辑器提示编译 `XunGame` 模块。
4. 成功标准：编译无错误；`Binaries/Win64/` 下出现 `UnrealEditor-XunGame.dll`（以及 `UnrealEditor-XunProject.dll`）；编辑器 Output Log 无模块加载失败。
5. 若 VS 编译时仍提示 Live Coding 占用，确认 `UnrealEditor.exe` 与 `LiveCodingConsole.exe` 已退出（任务管理器检查）。

## 8. 打开工程后的检查清单

- [ ] `XunProject.uproject` 的 `Modules` 同时含 `XunProject` 与 `XunGame`；`Plugins` 含 `EnhancedInput`、`CommonUI`（`Enabled = true`）。
- [ ] `Source/XunProject.Target.cs` 与 `Source/XunProjectEditor.Target.cs` 的 `ExtraModuleNames` 都含 `"XunGame"`。
- [ ] 编辑器 Plugins 面板里 Enhanced Input、Common UI 已启用（CommonUI 依赖 CommonInput 会自动启用）。
- [ ] 蓝图里能搜到 `EXunGender`、`EHeightBandTag`、`EPrologueState` 等枚举和 `FMonsterRow`、`FBossRow`、`FRuleRow`、`FGhostRow`、`FHeightBandRow` 等结构体。
- [ ] 5 张 CSV 导入为 `/Game/Data/DT_*` 后行数正确：Monsters 5 行、Bosses 2 行、Rules 5 行、Ghosts 1 行、HeightBands 6 行。
- [ ] 在任意蓝图中能调用到 `UXunDataSubsystem`、`UXunSaveSubsystem`、`UXunGameInstanceSubsystem`、`UXunRuleSubsystem`、`UXunGhostSubsystem` 的接口，`AXunPlayerCharacter` / `UXunStaminaComponent` 可作为蓝图父类。
