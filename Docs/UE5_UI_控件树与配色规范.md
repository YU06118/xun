# 《醺》UE5 UI 控件树与配色规范（M0/M1 第 1 轮）

- 工程：`D:\XunProject`（本机 UE 5.9，UMG + CommonUI，仅用跨 UE5 小版本通用标准控件与 API）。
- 权威来源：`D:\文档\游戏文件\游戏计划书\Markdown文档\00_主文档\游戏计划书_v2.0_UE5版.md` §4.1（Demo 全量口径与收尾边界）、§4.2（绑定前后状态切换表 / 六色板与宣纸 UI 色板）、§4.3（绑系统与选角规格）、§4.5（验收清单）、§6.1（五页签面板）、§6.2（属性与流派）、§6.3（键位）、§7.4（目录结构 `Content/UI/`）、§7.5（字体）、§7.6（禁止蓝图写死数值）。
- 与 DS 对齐的 C++ 类名：`WBP_HUD`、`WBP_SystemPanel`、`WBP_CharCreate`、`WBP_DemoEnd`，另含本轮新增 `WBP_MainMenu`。均位于 `/Game/UI/`。
- 本轮只输出控件树说明与配色/样式配置表；**未创建、未修改任何 `.uasset` 二进制资产**。

## 0. 视觉红线与配色令牌

| 令牌 | 色值 | 用途 | 禁用 |
| --- | --- | --- | --- |
| `UI_PaperBase` | `#E8DEC8` | 所有面板与提示条底色（宣纸底） | 不得换成纯黑恐怖底 |
| `UI_PaperDim` | `#D5C9B0` | 次级分区、禁用态底、进度条槽 | 不得作白字底 |
| `UI_InkText` | `#1F1C18` | 正文、数值、标题墨色 | — |
| `UI_InkMuted` | `#5A5248` | 说明文字、次要信息 | 不得用于 < 14 px 小字 |
| `UI_CinnabarAccent` | `#A8322D` | 朱砂强调：焦点框、确认按钮、血条、复苏格 | 不得作浅米底上的大段正文 |
| `UI_WineRed` | `#8C2F32` | 危险提示、纸条、敌人血条延迟红尾槽 | — |
| `UI_WarmAmber` | `#C48A3A` | 酒葫芦图标与微光点缀（仅图形） | **禁止作文字色** |
| `UI_SkyCold` | `#5C7A80` | 灵力条填充、冷色分隔线 | — |
| `UI_FogGrey` | `#9AA3A3` | 体力条填充、表格线 | — |
| `UI_OnAccentText` | `#FFFFFF` | **仅**朱砂 `#A8322D` / 酒红 `#8C2F32` 实底按钮上的白字 | **严禁白字贴 `#E8DEC8` / `#D5C9B0` 浅米底** |
| `UI_ColdBlack` | `#141414` | 环境暗部，仅用于场景/分隔阴影，不铺满 UI 背景 | 不得做纯黑恐怖 UI |

### 0.1 对比度校验（WCAG 相对亮度比）

| 前景 | 背景 | 对比度 | 判定 |
| --- | --- | --- | --- |
| `#1F1C18` 墨色正文 | `#E8DEC8` 宣纸底 | **12.70 : 1** | 通过 AAA |
| `#1F1C18` 墨色正文 | `#D5C9B0` 宣纸暗阶 | **10.35 : 1** | 通过 AAA |
| `#5A5248` 次要文字 | `#E8DEC8` 宣纸底 | **5.74 : 1** | 通过 AA |
| `#8C2F32` 酒红 | `#E8DEC8` 宣纸底 | **6.12 : 1** | 通过 AA |
| `#A8322D` 朱砂强调 | `#E8DEC8` 宣纸底 | **4.97 : 1** | 通过 AA（仅标题/强调，不作大段正文） |
| `#FFFFFF` 白字 | `#A8322D` 朱砂实底 | **6.65 : 1** | 通过 AA |
| `#FFFFFF` 白字 | `#8C2F32` 酒红实底 | **8.18 : 1** | 通过 AAA |
| `#C48A3A` 暖黄 | `#E8DEC8` 宣纸底 | **2.23 : 1** | **不通过 → 仅作图形/图标，禁止作文字** |

### 0.2 字体与字号（§7.5 OFL 可商用字体）

| 用途 | 字体 | 字号（1920×1080 基准，DPI Scale Curve 适配） |
| --- | --- | --- |
| 主标题 / 章节标题 | 思源宋体 Bold | 72–96 px |
| 二级标题 / 页签 | 思源宋体 SemiBold | 32–40 px |
| 正文 / 数值 / 选项 | 霞鹜文楷（或思源宋体 Regular） | 22–28 px |
| 辅助说明 / 提示 | 霞鹜文楷 Regular | 18–20 px（下限 18 px） |
| 西文 / 数字 | Inter | 与中文同视觉高度 |

- 统一字体资源目录 `/Game/UI/Fonts/`；字体族、字号、描边宽、圆角、内边距等全部录入 `Docs/CSV/ui_style_tokens.csv`，由 `UXunDataSubsystem` 或 UI 样式 DataTable 读取，**不在蓝图节点里写死数值**。

### 0.3 通用视觉规范

| 项 | 规范 |
| --- | --- |
| 背景 | 宣纸底 `#E8DEC8` + 2 px 墨色 `#1F1C18` 细边框；面板可半透明 `Opacity 0.92` 透出实时场景，**禁止纯黑遮罩** |
| 焦点 | 3 px 朱砂 `#A8322D` 外描边 + 底色微提亮，禁用发光白边；灰态按钮不获焦 |
| 按钮态 | Normal `#E8DEC8` / Hovered `#D5C9B0` / Pressed `#C9BCA2` / Disabled `#D5C9B0` + `#5A5248` 文字 |
| 主按钮 | `#A8322D` 实底 + `#FFFFFF` 文字（对比度 6.65:1） |
| 圆角与留白 | 面板圆角 8 px、按钮 6 px、内边距 16 px、控件间距 12 px |
| 通用输入 | `IA_Panel`(Tab/Back)、`IA_Pause`(Esc/Menu)、`IA_Interact`(F/LT)；**Esc 对话中只关闭不推进**；手柄 `LT` 同时绑 `IA_Interact` 与无面戏修饰键，**M4 待解决冲突**（本轮不改键） |

## 1. `WBP_MainMenu`（1920×1080，无黑屏启动）

- 父类：`UCommonActivatableWidget`；资产路径 `/Game/UI/WBP_MainMenu`。
- 启动口径：地图加载完成即显示主菜单，**背景为实时渲染的序章荒坡远景（冷青灰雾 + 断坡）+ 宣纸半透明遮罩 `Opacity 0.86`**，无黑屏、无加载遮黑、无报错（§4.5）。

```text
WBP_MainMenu (CommonActivatableWidget, 1920x1080)
└─ CanvasPanel_Root (Anchor 0,0 - 1,1)
   ├─ Border_PaperVeil (#E8DEC8, Opacity 0.86)
   ├─ VerticalBox_LeftColumn (Anchor 0.08,0.18, Alignment 0,0)
   │  ├─ Image_InkSeal (朱砂印章图形)
   │  ├─ TextBlock_Title "醺" (思源宋体 Bold 96, #1F1C18)
   │  ├─ TextBlock_Subtitle "一壶浊酒，半村假人" (28, #5A5248)
   │  ├─ Spacer (32)
   │  └─ VerticalBox_MenuActions (FocusZone)
   │     ├─ CommonButton_StartNewGame "新开一局" (默认焦点)
   │     ├─ CommonButton_Continue "继续" (无档 Disabled 灰态)
   │     ├─ CommonButton_Load "读取存档" (5 手动槽)
   │     ├─ CommonButton_Settings "设置"
   │     └─ CommonButton_Quit "退出"
   └─ HorizontalBox_Footer (Anchor 0.08,0.92)
      ├─ TextBlock_Version (18, #5A5248)
      └─ TextBlock_ControlsHint "键鼠 / 手柄均可操作 · Tab 切换 · Enter/A 确认" (18, #5A5248)
```

### 1.1 键鼠 + 手柄焦点规则

| 项 | 规则 |
| --- | --- |
| 激活 | `bAutoSetFocusOnActivation = true`，`SetInputModeGameAndUI`，隐藏鼠标光标 false（允许鼠标悬停点选） |
| 默认焦点 | `CommonButton_StartNewGame`，由 `UCommonUIExtensions::PushActivationToWidget` 或 `SetFocus` 指定 |
| 键盘 | `Tab` / `Shift+Tab` 与 `W/S`、`↑/↓` 在可用按钮间循环；`Enter` / `Space` 确认；`Esc` 返回上一级（主菜单根层无动作） |
| 鼠标 | `Hover` 同步焦点到按钮；`LeftClick` 确认；移动鼠标不打断手柄已选焦点 |
| 手柄 | 左摇杆 / 十字键上下切换；`A` 确认；`B` 返回；`Start` 暂停；焦点走 CommonUI `UCommonButtonBase` 原生导航链 |
| 灰态 | Disabled 按钮跳过导航，不获焦、不响应点击，文案显示「正式版／后续章节开放」或「暂无存档」 |
| 焦点反馈 | 3 px `#A8322D` 描边 + 左侧朱砂竖条 6 px，键鼠与手柄共用同一套视觉 |

## 2. `WBP_HUD`（绑系统前后双态）

- 父类：`UUserWidget`（CanvasPanel 根）；资产路径 `/Game/UI/WBP_HUD`。
- 数据源：`EPrologueState`（`Unbound` / `SelectingCharacter` / `Bound`）、`UXunStaminaComponent`、`UXunGhostSubsystem`、`UXunRuleSubsystem`、`UXunGameInstanceSubsystem`。
- **硬门禁**：绑定前 `CanvasPanel_PreBind` 可见、`CanvasPanel_PostBind` 折叠；绑定后相反。不存在“序章提前显示血条/任务栏”的状态。

```text
WBP_HUD (UserWidget, 1920x1080)
├─ CanvasPanel_PreBind  [EPrologueState::Unbound | SelectingCharacter]
│  └─ Border_InteractPrompt (Anchor 0.5,0.82, 宣纸底 #E8DEC8 + 2px 墨边)
│     ├─ Border_KeyCap (朱砂 #A8322D 实底)
│     │  └─ TextBlock_KeyF "F" (#FFFFFF, 24)
│     └─ TextBlock_InteractText (绑定 FInteractPromptText, #1F1C18, 22)
│  [无血条 / 无灵力体力 / 无任务追踪 / 无 Tab 提示]
│
├─ CanvasPanel_PostBind  [EPrologueState::Bound]
│  ├─ HorizontalBox_TopLeft_Vitals (Anchor 0.03,0.04)
│  │  └─ VerticalBox_Bars (宽 360, 高 18/条, 槽 #D5C9B0)
│  │     ├─ Overlay_HP: ProgressBar_HP (#8C2F32) + TextBlock_HPValue
│  │     ├─ Overlay_Spirit: ProgressBar_Spirit (#5C7A80) + TextBlock_SpiritValue
│  │     └─ Overlay_Stamina: ProgressBar_Stamina (#9AA3A3) + TextBlock_StaminaValue
│  ├─ HorizontalBox_BottomLeft_Gourd (Anchor 0.03,0.88)
│  │  ├─ Image_WineGourd (酒葫芦图标, #C48A3A 仅图形)
│  │  ├─ HorizontalBox_RecoverySlots (3 x Border_RecoverySlot: 空 #D5C9B0 描边 / 满 #8C2F32)
│  │  └─ TextBlock_Drunkenness (醉意五档文字, #1F1C18)
│  ├─ Border_RightQuestTracker (Anchor 0.78,0.05, 宽 380, 宣纸底)
│  │  ├─ TextBlock_QuestTitle (思源宋体 SemiBold 28, #1F1C18)
│  │  ├─ VerticalBox_QuestObjectives (每项 22, #1F1C18)
│  │  └─ TextBlock_ExplorePercent (20, #5A5248)
│  ├─ HorizontalBox_BottomCenter_QuickSlots (Anchor 0.5,0.94)
│  │  └─ 4 x Border_QuickSlot (1-4, 宣纸底 + 墨边 + 图标)
│  └─ TextBlock_PanelHint "Tab 面板 / M 地图" (Anchor 0.78,0.94, 18, #5A5248)
│
└─ CanvasPanel_EnemyHealthLayer (2D 屏幕空间横条层, 始终按敌人可见性增删)
   └─ Overlay_EnemyBar_#N  [由 ProjectWorldLocationToScreen 投影定位，非 3D WidgetComponent]
      ├─ Border_Backing (#E8DEC8, 宽 240 x 高 22, 2px #1F1C18 边)
      ├─ ProgressBar_DelayTail (酒红 #A8322D, 延迟 0.45s 后线性收缩至当前百分比)
      ├─ ProgressBar_CurrentHP (墨色 #1F1C18, 位于上层, 即时跟随当前百分比)
      └─ TextBlock_EnemyName (18, #1F1C18, 位于条上方)
```

### 2.1 HUD 显示规则

| 元素 | 规则 |
| --- | --- |
| 极简 F 提示 | 仅当玩家进入交互点半径且 `EPrologueState != Bound` 时显示；文案由交互点 DataTable 提供（见 §7 接口表）；离开半径即隐藏，不弹教学框 |
| 血 / 灵 / 体力 | 体力条百分比直连 `UXunStaminaComponent::GetStaminaRatio()`；血/灵由 DS 的 `PlayerStats` 接口提供，禁止蓝图写死上限 |
| 酒葫芦与复苏三格 | 复苏格数直连 `UXunGhostSubsystem::GetRecoveryLevel()` / `GetMaxRecovery()`（3 格）；醉意五档由酒系统提供 |
| 敌人血条 | 2D 屏幕空间横条；`ProgressBar_CurrentHP` 即时 = 当前 HP / MaxHP；`ProgressBar_DelayTail` 保持原值 `0.45 s` 后按 `0.35 s` 线性收缩到当前值；敌人死亡或离开视口即销毁对应 `Overlay_EnemyBar_#N` |
| 可见性切换 | 绑定信号触发时只切换 `PreBind` / `PostBind` 两个 CanvasPanel 的 Visibility，不重建 Widget |

## 3. `WBP_CharCreate`（选角，10 预设名严格 10 选 1）

- 父类：`UCommonActivatableWidget`；资产路径 `/Game/UI/WBP_CharCreate`；由酒糟池按 F 触发菸劇首次开口后打开。
- 确认前可全部反复重选、不丢进度；确认后调用 `UXunGameInstanceSubsystem::BindPrologue(...)` 校验预设名并写自动存档。
- **硬门禁**：无 `EditableTextBox` 自命名入口、无骰子/随机按钮、无第 11 个名字。

```text
WBP_CharCreate (CommonActivatableWidget, 1920x1080)
└─ Border_PaperBackdrop (#E8DEC8)
   └─ HorizontalBox_Main
      ├─ Border_Preview (左 42%: 角色白盒预览占位, 宣纸暗阶底)
      └─ ScrollBox_Form (右 58%)
         ├─ TextBlock_Header "选角 · 确认前可反复重选" (36, #1F1C18)
         ├─ HorizontalBox_Gender [2 选 1]
         │  ├─ CommonButton_Male "男" (EXunGender::Male)
         │  └─ CommonButton_Female "女" (EXunGender::Female)
         ├─ TextBlock_PresetNames "预设名（10 选 1，不可自命名）"
         ├─ UniformGridPanel_PresetNames (2 行 × 5 列 = 10 个 CommonButton，随性别切换)
         │  ├─ 男: 晏清(默认) / 朗润 / 昭晖 / 景行 / 温叙
         │  └─ 女: 栖梧(默认) / 归朴 / 安澜 / 灵均 / 望舒
         ├─ UniformGridPanel_Origin [4 选 1]
         │  └─ 村里人家 / 没落世家 / 孤儿 / 书香门第
         │     [二周目额外解锁: 醒者的后手 (默认 Disabled 灰态)]
         ├─ UniformGridPanel_School [4 选 1]
         │  └─ 剑修 / 酒修 / 体修 / 旁门
         │     [客座两职业灰态: "正式版／后续章节开放"]
         ├─ WrapBox_Talents [10 选 3]
         │  └─ 力大无穷 / 手快 / 铁骨头 / 血厚 / 眼尖 / 灵巧 /
         │     大酒量 / 千杯不醉 / 一醉方休 / 醉打金枝
         │     [选中满 3 后其余自动 Disabled]
         ├─ HorizontalBox_Appearance [外貌预设]
         │  ├─ 发式 3 选 1
         │  ├─ 旧袍配色 3 选 1: 墨灰 / 青灰 / 暗褐
         │  └─ 酒葫芦挂饰 2 选 1
         ├─ VerticalBox_Attributes [10 点自由属性]
         │  └─ 7 项基础属性: 生命 / 灵力 / 攻击 / 防御 / 速度 / 暴击 / 闪避
         │     每项: TextBlock 名称 + CommonButton_Minus + TextBlock 点数 + CommonButton_Plus
         │     [总点数 10，余量实时显示，减到 0 禁止再减，用完禁止再加]
         └─ HorizontalBox_Actions
            ├─ CommonButton_Confirm "确认绑定" (朱砂实底 + #FFFFFF 字)
            └─ CommonButton_Back "返回" (Esc 关闭面板，不推进对话)
```

- 10 预设名与 `UXunGameInstanceSubsystem::GetPresetNamesForGender` / `IsValidPresetName` 逐字一致；性别与预设名必须匹配，否则确认按钮禁用。
- 出身/流派/天赋/属性选项文案与基础属性名来自本地化字符串表与 `DT_Realms`，不在蓝图节点写死数值。

## 4. `WBP_SystemPanel`（Tab 五页签，行当嵌入规矩底部）

- 父类：`UCommonActivatableWidget`；资产路径 `/Game/UI/WBP_SystemPanel`；输入 `IA_Panel`（Tab / 手柄 Back）打开或关闭。
- **硬门禁**：仅 5 个页签；行当区块嵌在「规矩」页底部，**不新增第六页签**；第 2–8 章内容保留入口并以灰态提示「正式版／后续章节开放」，不删除入口、不报错（§4.1）。

```text
WBP_SystemPanel (CommonActivatableWidget, 1920x1080)
└─ Border_PaperBackdrop (#E8DEC8)
   ├─ CommonTabListWidgetBase_Tabs (顶部 5 页签，CommonUI 焦点导航)
   │  ├─ Tab_Realm "属性境界"
   │  ├─ Tab_Quest "任务"
   │  ├─ Tab_Achievement "成就"
   │  ├─ Tab_Codex "图鉴"
   │  └─ Tab_Rules "规矩"
   ├─ CommonActivatableWidgetSwitcher_Pages (5 页)
   │  ├─ WBP_Tab_Realm
   │  │  ├─ 境界七阶与等级区间 (一酌/两盏/三巡/五斗/七醉/九问/开天门, DT_Realms)
   │  │  ├─ 14 项属性: 基础 7 + 进阶 3 + 特色 4 ("霸体"仅状态效果，不列入属性)
   │  │  ├─ 流派与上阵 3 主动 (剑修/酒修/体修/旁门; 客座灰态提示)
   │  │  └─ 系统好感 0-100 四档: 生分/凑合/熟络/交心
   │  ├─ WBP_Tab_Quest
   │  │  ├─ SubTab: 主线 / 支线 / 悬赏 (每章 3 条无时限悬赏)
   │  │  └─ 任务条目列表 + 当前追踪开关
   │  ├─ WBP_Tab_Achievement
   │  │  └─ 45 个成就清单索引 (已达成 / 未达成 / 后续章节开放灰态)
   │  ├─ WBP_Tab_Codex
   │  │  └─ SubTab: 怪物 / 酒意 / 地名宝物
   │  └─ WBP_Tab_Rules
   │     ├─ VerticalBox_ZoneRules (当前区规则 R1-01..R1-04 + 隐藏条文 G1-H)
   │     │  └─ 每条: TextBlock 规则原文 (≤22字) + TextBlock 真伪/破法 (未解锁灰态)
   │     └─ Border_RoleEmbed [行当区块·嵌入规矩页底部，非第六页签]
   │        ├─ 主祟名 / 行当名 / 忌讳原文 (DT_Ghosts)
   │        ├─ HorizontalBox_AffairProgress "戏份 0/3" (三件事完成位)
   │        ├─ HorizontalBox_RecoverySlots "复苏度" (3 格)
   │        ├─ TextBlock_RoleState "入戏 / 出戏 / 祟醒倒计时"
   │        └─ TextBlock_PressLine "压祟句 · 本场限 1 次" (DT_Ghosts)
   └─ HorizontalBox_Footer
      ├─ TextBlock_Hint "Tab / Esc 关闭" (18, #5A5248)
      └─ CommonButton_Close "关闭"
```

- 数据源：`/Game/Data/` 下 `DT_Rules`（`RuleRow`）、`DT_Ghosts`（`GhostRow`）、`DT_HeightBands`（`HeightBandRow`，新增保留）、`DT_Realms`、`DT_Skills`，以及 `UXunRuleSubsystem::GetCollectedRuleRowNames`、`UXunGhostSubsystem::GetAffairProgress/GetRecoveryLevel/IsInRole`。绑定前规则簿未解锁，R1-01 残句只作线索不入规则簿（§4.2）。
- G1-H「别下池底」载体统一为「祠堂供桌下」，`bEnforceable = False`、`bHiddenRule = True`；规则真伪走 `ERuleTruthType` 的 `Genuine / HalfTrue / Rewritten / Fake`（不使用 `True / False`）；性别走 `EXunGender`（不再使用旧枚举名）。

## 5. `WBP_DemoEnd`（Demo 结束结算卡）

- 父类：`UCommonActivatableWidget`；资产路径 `/Game/UI/WBP_DemoEnd`。
- 触发：击败/封坛千面假人并拾取第一块真相碎片后，播放章末水墨分镜再显示本卡；同时写入 `bDemoCompleted = true`（预留正式版读档兼容版本号）。

```text
WBP_DemoEnd (CommonActivatableWidget, 1920x1080)
└─ Border_PaperBackdrop (#E8DEC8)
   └─ VerticalBox_Content (居中)
      ├─ Image_InkSeal (朱砂印章)
      ├─ TextBlock_Title "第一章 · 荒村假人 完" (思源宋体 Bold 64, #1F1C18)
      ├─ TextBlock_Epilogue "水面浮起第二个月亮，祠堂的灯还亮着。" (26, #5A5248)
      ├─ Border_StatsPanel (#D5C9B0)
      │  ├─ TextBlock_ExploreRate "探索度 XX%"
      │  ├─ TextBlock_RuleCount "已录规则 X / 5"
      │  └─ TextBlock_TruthFragment "真相碎片 1"
      ├─ Spacer (32)
      └─ HorizontalBox_Actions
         ├─ CommonButton_StayInVillage "留村继续探索" (朱砂实底 + #FFFFFF 字)
         └─ CommonButton_ReturnMainMenu "返回主菜单" (宣纸底 + #1F1C18 字)
```

- 「留村继续探索」：不重置进度，可补齐支线、无脸新郎与 100% 探索。
- 「返回主菜单」：回到 `WBP_MainMenu`，存档保留 `bDemoCompleted = true`。
- 手柄默认焦点落在 `CommonButton_StayInVillage`；键鼠与手柄共用 §1.1 焦点规则。

## 6. 通用 DataBinding 与焦点规范

| 项 | 规范 |
| --- | --- |
| DataTable 绑定 | 所有规则原文、天赋名、属性名、成就描述、交互提示文案、醉意档位、血条延迟时长等由 DataTable / 字符串表提供；蓝图只做 `FindRow` 与 Visibility/Alpha 驱动，**禁止在蓝图节点里写死数值**（§7.6） |
| 输入上下文 | 绑系统前 `IMC_Prologue`（完整 5 个：`IA_Move / IA_Look / IA_Zoom / IA_Interact / IA_Pause`）；绑定后 `IMC_Default`（24 个 IA），与 `Docs/UE5_EnhancedInput_配置表.md` 一致 |
| 焦点管理 | 全部界面继承 `UCommonActivatableWidget` / `UCommonButtonBase`，启用 CommonUI 输入路由；同一时刻仅一个激活 Widget 获焦 |
| 分辨率适配 | 1920×1080 基准，DPI Scale Curve 按短边缩放；最小字号 18 px，禁止缩放后低于 16 px |
| 禁用图案 | 白字浅米底、纯黑恐怖底、刺眼亮黄、全屏水墨描边、自命名输入框、第 6 个系统页签 |

## 7. 与 DS 对齐的接口确认表（UI 侧）

| 接口 / 信号 | 提供方 | 消费 Widget | 类型与取值 |
| --- | --- | --- | --- |
| `EPrologueState`（`Unbound` / `SelectingCharacter` / `Bound`） | DS · `AXunPlayerCharacter::SetPrologueState` / `UXunGameInstanceSubsystem` | `WBP_HUD` | 切换 `CanvasPanel_PreBind` ↔ `CanvasPanel_PostBind`；`Bound` 时且仅此时显示血/灵/体力、酒葫芦、复苏三格、任务追踪 |
| `FInteractPromptText` + `bShowInteractPrompt` | DS · 交互点组件（按 F 半径判定） | `WBP_HUD` | `TextBlock_InteractText` 文本，F 键帽固定；半径外隐藏，不弹教学框；手柄 `LT` 同键双用为 **M4 待解决冲突**，本轮不改键 |
| `GetHealthRatio()` / `GetSpiritRatio()` / `UXunStaminaComponent::GetStaminaRatio()` | DS · 玩家属性 / 体力组件 | `WBP_HUD` | `float 0.0–1.0`，直连三条 ProgressBar Percent |
| `UXunGhostSubsystem::GetRecoveryLevel()` / `GetMaxRecovery()` | DS · 行当子系统 | `WBP_HUD`、`WBP_SystemPanel` | `int32 0–3`，驱动 3 个 `Border_RecoverySlot` 填充态 |
| `EnemyHealthPercent` + `EnemyHealthDelayTailPercent` | DS · 敌人战斗组件 | `WBP_HUD` | `float 0.0–1.0` 双值 + 敌人世界坐标与名称；`CurrentHP` 即时，`DelayTail` 延迟 0.45 s 后 0.35 s 线性收缩；由 HUD 做 `ProjectWorldLocationToScreen` 2D 投影 |
| `UXunGameInstanceSubsystem::GetPresetNamesForGender` / `SetCharacterSelection` / `BindPrologue` | DS · 游戏实例子系统 | `WBP_CharCreate` | 性别 2 选 1、固定名 10 选 1（校验匹配）、出身 4、流派 4、天赋 10 选 3、属性 10 点；确认后写自动存档并广播 `Bound` |
| `UXunRuleSubsystem::GetCollectedRuleRowNames` / `UXunGhostSubsystem::GetAffairProgress` / `IsInRole` | DS · 规则 / 行当子系统 | `WBP_SystemPanel` | 规矩页 5 页签内嵌行当区块，不新增页签；绑定前规则簿不计入 R1-01 残句 |
| `bDemoCompleted` | DS · `UXunGameInstanceSubsystem::SetDemoCompleted` | `WBP_DemoEnd`、`WBP_MainMenu` | `bool`；结算卡显示「留村继续探索 / 返回主菜单」 |

### 7.1 与 DS C++ Subsystem 字段名逐字对齐

| 字段名（逐字一致） | C++ 类型 | 所在类 | 读 / 写接口 | 消费 Widget |
| --- | --- | --- | --- | --- |
| `SelectedPresetName` | `FString` | `UXunGameInstanceSubsystem`、`UXunSaveGame` | `GetSelectedPresetName()` / `SetCharacterSelection`、`BindPrologue` | `WBP_CharCreate`、`WBP_MainMenu`（继续/读取存档显示） |
| `bPrologueBound` | `bool` | `UXunGameInstanceSubsystem`、`UXunSaveGame` | `IsPrologueBound()` / `BindPrologue` | `WBP_HUD`（`EPrologueState::Bound` 切换）、`WBP_MainMenu` |
| `bShrineVisitedPreBind` | `bool` | `UXunGameInstanceSubsystem`、`UXunSaveGame` | `IsShrineVisitedPreBind()` / `SetShrineVisitedPreBind` | `WBP_HUD`（祠堂交互提示）、`WBP_SystemPanel` |
| `bDemoCompleted` | `bool` | `UXunGameInstanceSubsystem`、`UXunSaveGame` | `IsDemoCompleted()` / `SetDemoCompleted` | `WBP_DemoEnd`、`WBP_MainMenu` |

## 8. 自检表

| 检查项 | 结果 |
| --- | --- |
| 5 个 Widget 控件树齐全且用 UE5 UMG / CommonUI 术语 | 通过 |
| 绑系统前仅极简 F 提示，绑系统后四区齐全 | 通过 |
| 敌人血条为 2D 屏幕空间横条 + 延迟红尾槽 | 通过 |
| 选角 10 预设名固定、无输入框无骰子、天赋 10 选 3、10 点自由属性 | 通过 |
| 系统面板 5 页签、行当嵌规矩底部、无第 6 页签 | 通过 |
| 宣纸水墨色板、对比度 ≥ 4.5:1、无白字浅米底、无纯黑恐怖 UI | 通过 |
| 数值与文案走 DataTable，禁止蓝图写死 | 通过 |
