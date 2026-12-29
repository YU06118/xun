# 《醺》UE5 M2 战斗 HUD 与状态反馈规范（第 2 轮 · 纯文档）

- 工程：`D:\XunProject`（本机 UE 5.9；不锁定 UE 小版本，只用跨 UE5 小版本通用标准 UMG / CommonUI 组件与 API）。
- 权威来源：`D:\文档\游戏文件\游戏计划书\Markdown文档\00_主文档\游戏计划书_v2.0_UE5版.md` §4.2（绑定前后状态切换表、色板）、§6.3（键位）、§6.4（体力方案 A / 霸体 / 高度分层）、§7.5（字体与渲染）；格挡与破防口径以 DS 已落盘的 `Docs/CSV/combat_moves_config.csv` → `/Game/Data/DT_CombatMoves` 的 `Block` 行为单一数据源，并沿用 `Docs/UE5_UI_控件树与配色规范.md`、`Docs/M1_序章逻辑第1轮_接口与验收.md`、`Docs/CSV/movement_combat_config.csv`、`Docs/CSV/bosses_ch1.csv`。
- 适用范围：M2 战斗测试关卡与第一章正式玩法**共用同一套 `WBP_HUD` 战斗分支**，不另建第二套战斗 HUD。
- 本轮只输出纯文档规范；**未打开编辑器，未修改任何 `.umap` / `.uasset` / `.py` / `.csv` 文件**。

## 0. 视觉红线与色板

| 令牌 | 色值 | 本规范用途 |
| --- | --- | --- |
| `UI_PaperBase` | `#E8DEC8` | 血条背板、状态签、飘字描边 |
| `UI_PaperDim` | `#D5C9B0` | 进度条槽、格挡区底、遮罩底 |
| `UI_InkText` | `#1F1C18` | 正文、数值、轻击飘字、刻度线 |
| `UI_InkMuted` | `#5A5248` | 刻度标签、次要说明、延迟斜纹遮罩 |
| `UI_CinnabarAccent` | `#A8322D` | 重击飘字、低血强调边框、转阶段高亮 |
| `UI_WineRed` | `#8C2F32` | 玩家 HP 填充、破防警示、破防飘字、敌人延迟红尾槽 |
| `UI_WarmAmber` | `#C48A3A` | 低精力填充、无敌闪避飘字描边（**仅图形与描边，不作文字色**） |
| `UI_SkyCold` | `#5C7A80` | 灵力条、格挡状态图形、霸体角标图形 |
| `UI_FogGrey` | `#9AA3A3` | 精力条常态填充 |
| `UI_OnAccentText` | `#FFFFFF` | **仅** `#A8322D` / `#8C2F32` 实底状态签上的白字 |

硬约束：禁止纯黑恐怖 UI、禁止白字贴 `#E8DEC8` / `#D5C9B0` 浅米底、禁止全屏红闪或刺眼亮黄光柱、禁止全屏水墨描边；所有飘字主体色一律配 2 px `#E8DEC8` 描边保证在雾灰与墨黑场景均可读。

## 1. `WBP_HUD` 战斗组件层级（扩展现有控件树）

在 `UE5_UI_控件树与配色规范.md` §2 的 `CanvasPanel_PostBind` 内扩展，不改动 `CanvasPanel_PreBind` 的极简 F 提示门禁（`EPrologueState != Bound` 时全部战斗组件折叠）。

```text
WBP_HUD / CanvasPanel_PostBind
├─ CanvasPanel_CombatVitals (Anchor 0.03,0.04, 宽 360 px)
│  ├─ VerticalBox_Bars
│  │  ├─ Overlay_HP
│  │  │  ├─ ProgressBar_HP (#8C2F32, 左端固定、右端随血量缩减)
│  │  │  ├─ TextBlock_HPValue (18 px, #1F1C18, 位于条右端外)
│  │  │  └─ Border_LowHPFrame (3 px #A8322D 呼吸边框, HP/MaxHP <= 0.25 可见)
│  │  ├─ Overlay_Spirit
│  │  │  ├─ ProgressBar_Spirit (#5C7A80)
│  │  │  └─ TextBlock_SpiritValue (18 px, #1F1C18)
│  │  └─ Overlay_Stamina
│  │     ├─ ProgressBar_Stamina (常态 #9AA3A3 / 低精力 #C48A3A / 破防 #8C2F32)
│  │     ├─ Border_RecoveryDelayMask (#5A5248 斜纹, Opacity 0.35, 恢复延迟 0.8 s 内可见)
│  │     └─ TextBlock_StaminaWarning (#1F1C18 on #E8DEC8 小签: "精力不足" / "回气中" / "破防")
│  └─ [M4 实装：灵力条接 HP/Stamina 下方；左下复苏三格+酒葫芦+醉意读数+饮酒读条+1–4 酒名/库存角标；右侧任务追踪简栏]
│
├─ CanvasPanel_GuardStatus (Anchor 0.03,0.19, 宽 360 px)
│  ├─ Border_GuardStateTag (#E8DEC8 + 2px #1F1C18 边, 22 px #1F1C18)
│  │  ├─ 常态: "格挡"（#5C7A80 图形角标）/ "霸体"（加 #C48A3A 图形角标）
│  │  ├─ 弹反窗: #C48A3A 细闪边 0.18 s（由 DS 弹反窗事件驱动，值时读 DT_CombatMoves.Block）
│  │  └─ 破防: #8C2F32 实底 + #FFFFFF 字 "破防硬直 1.2 s"（时长读 DT_CombatMoves.Block.GuardBreakSeconds）
│  └─ ProgressBar_GuardBreakTimer (#8C2F32, 仅破防硬直期间可见)
│
├─ CanvasPanel_EnemyHealthLayer (2D 屏幕空间横条层, 沿用现有)
│  ├─ Overlay_EnemyBar_#N (普通/精英敌人, 240 x 22 px)
│  │  ├─ Border_Backing (#E8DEC8 + 2px #1F1C18 边)
│  │  ├─ ProgressBar_DelayTail (#A8322D, 延迟 0.45 s 后 0.35 s 线性收缩)
│  │  ├─ ProgressBar_CurrentHP (#1F1C18, 即时跟随, 左端固定右端缩减)
│  │  └─ TextBlock_EnemyName (18 px, #1F1C18, 条上方)
│  └─ Border_BossBar (Anchor 0.5,0.92, 底部居中, 宽 min(860, 视口宽 60%), 高 30 px, 仅 Boss 可见)
│     ├─ TextBlock_BossName (思源宋体 SemiBold 28 px, #1F1C18)
│     ├─ TextBlock_BossPhase (20 px, #A8322D, "二阶段" / "三阶段")
│     ├─ Border_Backing (#E8DEC8 + 2px #1F1C18 边)
│     ├─ ProgressBar_DelayTail (#A8322D, 同延迟规则)
│     ├─ ProgressBar_CurrentHP (#1F1C18, 即时跟随)
│     ├─ Image_PhaseTick_66 (2 x 30 px 竖线 #1F1C18, 距左 66% = 567.6 px)
│     ├─ Image_PhaseTick_33 (2 x 30 px 竖线 #1F1C18, 距左 33% = 283.8 px)
│     └─ TextBlock_PhaseLabel_66 / _33 (18 px, #5A5248, 宣纸底签)
│
└─ CanvasPanel_DamageFloatLayer (Anchor 0,0 - 1,1, HitTestInvisible, ZOrder 最高)
   └─ TextBlock_DamageFloat_#N (轻击 / 重击 / 破防 / 无敌闪避 四变体)
```

## 2. 位置锚点、尺寸比例与 ZOrder（1920×1080 基准）

| 组件 | 锚点 Anchor | 偏移 / 尺寸 (px) | ZOrder | 可见性 |
| --- | --- | --- | --- | --- |
| `CanvasPanel_CombatVitals` | `(0.03, 0.04)` | `(58, 43)`；宽 360；HP/灵/体力各高 18，行距 6 | 10 | `Bound` 且非死亡 |
| `CanvasPanel_GuardStatus` | `(0.03, 0.19)` | `(58, 205)`；宽 360，高 56 | 20 | `Bound` 且非死亡 |
| `HorizontalBox_BottomLeft_Gourd` | `(0.03, 0.64)` | 左下 `X = min(58*D, 视口宽 3%)`，宽 `min(320*D, 视口宽 15%)`；复苏三格 → 酒葫芦+醉意档位/数值+霸体签 → 饮酒读条 → 1–4 酒名/库存角标 | 10 | `Bound` 且非死亡 |
| `Border_RightQuestTracker` | 右上靠右 | `X = 视口宽 - 宽 - min(58*D, 视口宽 3%)`、`Y = min(43*D, 视口高 4%)`；宽 `min(380*D, 视口宽 18%)`；纸底 + 墨边 + 朱砂顶线 | 10 | `Bound` 且非死亡 |
| `Overlay_EnemyBar_#N` | 动态屏幕投影 | 相对敌人头顶投影点偏移 `(0, -40)`；240×22 | 30 | 敌人在视口内且距离 ≤ 4000 cm |
| `Border_BossBar` | `(0.5, 0.92)` | Alignment `(0.5, 1.0)`；底边距视口 8% 高；宽 `min(860, 视口宽 60%)`×30；中文名在条正上方，阶段标签在条右侧 | 30 | Boss 激活且未死亡 |
| `CanvasPanel_DamageFloatLayer` | `(0, 0) - (1, 1)` | 全屏；HitTestInvisible | 40 | 有存活飘字时 |
| `Border_InteractPrompt`（绑系统前） | `(0.5, 0.82)` | 沿用现有 UI 规范 | 15 | `Unbound` / `SelectingCharacter` 且进入交互半径 |

- 屏幕投影统一走 `ProjectWorldLocationToScreen`，**不挂 3D WidgetComponent**，横条保持绝对水平、不随相机俯仰或翻滚倾斜；敌人位于相机背后或投影出屏时立即隐藏。
- 所有尺寸按短边 DPI Scale Curve 等比缩放；1920×1080 下最小字号 18 px。

## 3. 玩家状态切换规则

### 3.1 HP 与低血警示

| 状态 | 条件 | 视觉 |
| --- | --- | --- |
| 常态 | `HP / MaxHP > 0.25` | `#8C2F32` 填充，墨色数值 |
| 低血 | `HP / MaxHP <= 0.25` | 追加 `Border_LowHPFrame`（3 px `#A8322D`），1.2 s 周期 Alpha `0.45–1.0` 呼吸；**不做全屏红闪、不压黑屏** |
| 死亡 | `HP <= 0` | 战斗 HUD 保留暗态，交由失败/重试流程处理 |

数值来自 `AXunPlayerCharacter::PlayerStatsComponent::GetHealthRatio()`，上限来自 `DT_Realms::BaseHP`，禁止蓝图写死。

### 3.2 Stamina 四态（对齐 `UXunStaminaComponent` / `DT_MovementCombat`）

| 状态 | 条件（数据源） | 填充色 | 附加反馈 |
| --- | --- | --- | --- |
| 常态 | `GetStaminaRatio() >= 0.20` 且未处于恢复延迟 | `#9AA3A3` | 无 |
| 低精力 | `GetStaminaRatio() < 0.20` | `#C48A3A`（暖灯仅图形） | 条尾 6 px `#A8322D` 标记 + 小签「精力不足」（`#1F1C18` on `#E8DEC8`） |
| 恢复延迟 | 消耗后 `StaminaRecoveryDelay = 0.8 s` 内 | 保留当前色 | `Border_RecoveryDelayMask`（`#5A5248` 斜纹，Opacity 0.35）+ 小签「回气中」；条不隐藏 |
| 破防警示 | 格挡时精力不足触发 `DT_CombatMoves.Block.GuardBreakSeconds = 1.2 s` 破防硬直（重击 `Heavy.GuardBreakSeconds = 1.5 s`） | `#8C2F32` | 小签「破防」+ `CanvasPanel_GuardStatus` 显示 `1.2 s` 倒计时；动作限制以 DS 战斗组件为准 |

体力上限 100、地面闪避 20、空中翻滚 15（以 `movement_combat_config.csv` / `DT_MovementCombat` 为准，计划书 §6.4 的 25 与 CSV 的差异由 DS 表裁定）、一段跳 10、二段跳 15、恢复战中 18/s、脱战 30/s；UI 只读 `GetStaminaRatio()` 与组件状态，不自行计时扣减。

### 3.3 格挡 / 破防 / 霸体 / 无敌帧

| 状态 | 触发（计划书 §6.4） | UI 位置与表现 |
| --- | --- | --- |
| 格挡持续 | 按住 `IA_Block` 且 `AXunPlayerCharacter::IsBlocking()` 为真；每次受击消耗 `DT_CombatMoves.Block.BlockStaminaPerHit = 10`，伤害按 `BlockDamageScale = 0.25` 结算 | `Border_GuardStateTag` 显示「格挡」+ `#5C7A80` 图形角标；仅以状态签表示，不绘制格数条 |
| 弹反窗 | 起手 `ParryWindowSeconds = 0.18 s` 内受击为弹反（由 DS 战斗组件判定，UI 不自行计时） | 状态签加 `#C48A3A` 细闪边 0.18 s，由 DS 弹反事件驱动，时长读 `DT_CombatMoves.Block` |
| 精力不足破防 | 格挡受击时 `UXunStaminaComponent::TryConsumeCost(BlockStaminaPerHit)` 失败 → `IsGuardBroken()` 为真，硬直 `GuardBreakSeconds = 1.2 s`（`Heavy` 行 1.5 s） | `Border_GuardStateTag` 切 `#8C2F32` 实底 + `#FFFFFF` 字「破防硬直 1.2 s」；`ProgressBar_GuardBreakTimer` 同步倒计时；精力条切破防警示色；后续数值全部以 `DT_CombatMoves` CSV 为单一数据源 |
| 霸体 | 免疫硬直 / 眩晕 / 定身 / 击退并减伤 30%（状态效果，不列入属性面板） | 状态签「霸体」+ `#C48A3A` 图形角标，格挡状态签保持可见 |
| 无敌帧 | `AXunPlayerCharacter::IsInvulnerable()` 为真（闪避无敌窗见 `DT_MovementCombat` 的 `DodgeIFrameStart / End`） | 不改动血条；角色边缘轻暖灯 `#C48A3A` 轮廓提示 + 飘字「闪」（见 §5） |

## 4. 敌人头顶血条与 Boss 血条

| 项 | 普通 / 精英敌人 | Boss |
| --- | --- | --- |
| 位置 | 头顶投影点上方 `(0, -40)` | 屏幕底部中央 `(0.5, 0.92)`，距底边约 8% 高度，固定不跟随移动，与左上玩家 HP/Stamina 零重叠 |
| 尺寸 | 240×22 px；名字 18 px | 宽 `min(860, 视口宽 60%)`×30 px；名字 28 px 正上方、阶段名 20 px 右侧 |
| 填充与延迟槽 | `ProgressBar_CurrentHP` `#1F1C18` 即时；`ProgressBar_DelayTail` `#A8322D` 保持 0.45 s 后在 0.35 s 内线性收缩；左端固定、右端缩减 | 同左同规则 |
| 阶段刻度 | 无 | `66%`（距左 567.6 px）与 `33%`（距左 283.8 px）两条 2 px `#1F1C18` 竖线，附 `#5A5248` 宣纸底签 |
| 转阶段反馈 | 无 | 血量跨过 `Phase2HPPercent=0.66` / `Phase3HPPercent=0.33` 时刻度闪 `#A8322D` 0.6 s，右侧显示「二阶段」/「三阶段」；**不弹全屏大字**，不遮挡战斗判读 |
| 数据源 | 敌人战斗组件输出 `EnemyHealthPercent` + `EnemyHealthDelayTailPercent` + 名称 + 世界坐标 | `DT_Bosses` 的 `Phase2HPPercent` / `Phase3HPPercent`；禁止蓝图写死 0.66 / 0.33 |

## 5. 命中伤害飘字层级与字体色值

- 层级：`CanvasPanel_DamageFloatLayer`，ZOrder 40，HitTestInvisible；数字用 Inter Bold，中文用霞鹜文楷。
- 所有飘字一律加 2 px `#E8DEC8` 宣纸描边，确保在 `#9AA3A3` 雾景与 `#141414` 暗部上均可读；`#C48A3A` 仅作描边/图形，不作文字色。

| 类型 | 文案 | 字号 | 主体色 | 描边 | 动画 |
| --- | --- | --- | --- | --- | --- |
| 轻击 | 伤害数字 | 26 px | `#1F1C18` | 2 px `#E8DEC8` | 上浮 40 px，0.8 s，末 0.25 s 淡出 |
| 重击 / 大招 | 伤害数字 | 32 px | `#A8322D` | 2 px `#E8DEC8` | 上浮 48 px，1.0 s，初始缩放 1.15→1.0 |
| 破防（打出或被破防） | 「破防」 | 34 px | `#8C2F32` | 2 px `#E8DEC8` | 上浮 32 px，1.0 s，前 0.15 s 微震 |
| 无敌闪避 | 「闪」 | 20 px | `#1F1C18` | 2 px `#C48A3A` | 上浮 20 px，0.6 s，不显示数字 |

并发上限 12 个，超出时复用最早实例；水平随机偏移 ±18 px，避免同帧数字完全重叠。

## 6. 与 DS 的接口对齐

| 显示项 | DS 侧来源 | 读取口径 |
| --- | --- | --- |
| HP / 灵力 | `AXunPlayerCharacter::PlayerStatsComponent::GetHealthRatio()` / `GetSpiritRatio()`；上限 `DT_Realms::BaseHP` / `BaseSpirit` | `float 0.0–1.0` |
| 体力与恢复延迟 | `UXunStaminaComponent::GetStaminaRatio()`、`DT_MovementCombat`（`StaminaRecoveryDelay`、`StaminaRegenInCombat/OutOfCombat`） | `float 0.0–1.0` + 组件状态 |
| 格挡 / 弹反窗 / 破防硬直 / 霸体 | `AXunPlayerCharacter::IsBlocking()` / `IsGuardBroken()`；`DT_CombatMoves` 的 `Block`（`BlockDamageScale=0.25`、`BlockStaminaPerHit=10`、`ParryWindowSeconds=0.18`、`GuardBreakSeconds=1.2`）与 `Heavy`（`GuardBreakSeconds=1.5`） | 状态布尔与剩余破防秒数；数值全部来自 CSV |
| 无敌帧 | `AXunPlayerCharacter::IsInvulnerable()` | `bool` |
| 敌人 / Boss 血条 | 敌人战斗组件 `EnemyHealthPercent` + `EnemyHealthDelayTailPercent`；`DT_Bosses::Phase2HPPercent` / `Phase3HPPercent` | `float 0.0–1.0` + 阈值 |
| 绑定门禁 | `UXunPrologueSubsystem::OnPrologueStateChanged` / `EPrologueState::Bound` | 只切 `CanvasPanel_PreBind` ↔ `PostBind` |

禁止在蓝图节点里写死伤害、格挡消耗、弹反窗、破防时长、阶段阈值或延迟秒数；全部走 DataTable 与组件接口（§7.6）。

## 7. 建议新增到 `ui_style_tokens.csv` 的行清单（本轮只列不改）

现有 `ui_style_tokens.csv`（33 行）列结构为 `---,Category,Value,Unit,AppliesTo`。以下为**纯 UI 展示常量**建议新增行，可直接追加：

```csv
---,Category,Value,Unit,AppliesTo
HUD_LowHPFrameWidth,Geometry,3,px,WBP_HUD 低血朱砂呼吸边框宽度
HUD_LowHPPulsePeriod,Time,1.2,s,WBP_HUD 低血边框呼吸周期
HUD_LowHPPulseAlphaMin,Alpha,0.45,float,WBP_HUD 低血边框呼吸最低透明度
HUD_LowStaminaTailWidth,Geometry,6,px,WBP_HUD 低精力条尾警示段宽度
HUD_StaminaDelayMaskOpacity,Alpha,0.35,float,WBP_HUD 恢复延迟斜纹遮罩透明度
HUD_GuardStatusOffsetY,Geometry,205,px,WBP_HUD 格挡状态区距屏幕顶偏移
HUD_EnemyBarOffsetY,Geometry,-40,px,WBP_HUD 敌人头顶血条相对投影点垂直偏移
HUD_BossBarWidth,Geometry,860,px,WBP_HUD Boss 顶部血条宽
HUD_BossBarHeight,Geometry,30,px,WBP_HUD Boss 顶部血条高
HUD_BossPhaseFlashDuration,Time,0.6,s,WBP_HUD Boss 转阶段刻度高亮时长
Float_LightFontSize,FontSize,26,px,命中飘字 轻击数字
Float_HeavyFontSize,FontSize,32,px,命中飘字 重击与大招数字
Float_GuardBreakFontSize,FontSize,34,px,命中飘字 破防字样
Float_DodgeFontSize,FontSize,20,px,命中飘字 无敌闪避字样
Float_OutlineWidth,Geometry,2,px,命中飘字宣纸色描边宽度
Float_RiseDistance,Geometry,40,px,命中飘字基础上浮距离
Float_LightLifetime,Time,0.8,s,命中飘字 轻击存活时长
Float_HeavyLifetime,Time,1.0,s,命中飘字 重击与破防存活时长
Float_MaxConcurrent,Count,12,int,命中飘字最大并发数
```

以下阈值在 DS 侧已有权威数据表，**不建议在 `DT_UIStyleTokens` 复制为第二数据源**；UI 运行时直接读组件或对应 DataTable，如需 UI 本地兜底才按同值登记：

| 阈值 | 权威来源 | 值 |
| --- | --- | --- |
| 低血阈值 | DS 战斗组件 / `DT_Realms` | `0.25` |
| 低精力阈值 | `UXunStaminaComponent` / `DT_MovementCombat` | `0.20` |
| 恢复延迟 | `DT_MovementCombat::StaminaRecoveryDelay` | `0.8 s` |
| 格挡消耗 / 弹反窗 / 破防硬直 | `DT_CombatMoves` 的 `Block`（`Heavy` 破防时长另取 `Heavy` 行） | `BlockStaminaPerHit = 10` / `ParryWindowSeconds = 0.18 s` / `GuardBreakSeconds = 1.2 s`（`Heavy` 为 `1.5 s`） |
| Boss 阶段阈值 | `DT_Bosses::Phase2HPPercent` / `Phase3HPPercent` | `0.66` / `0.33` |
| 敌人血条延迟槽 | DS 敌人战斗组件 | `0.45 s` 保持 + `0.35 s` 收缩 |

## 8. 自检表

| 检查项 | 结果 |
| --- | --- |
| 沿用宣纸水墨色板，无纯黑恐怖 UI、无白字浅米底 | 通过 |
| `#C48A3A` 仅作图形/描边，不作文字色 | 通过 |
| 与 `UE5_UI_控件树与配色规范.md` 的 `WBP_HUD` 层级、锚点、颜色一致 | 通过 |
| 覆盖玩家 HP / Stamina 四态、格挡破防、敌人与 Boss 血条（66%/33% 刻度）、4 类飘字 | 通过 |
| 数值与文案走 DataTable / 组件接口，未写死伤害与阶段阈值 | 通过 |
| 本轮未打开编辑器、未改 `.umap` / `.uasset` / `.py` / `.csv` | 通过 |
