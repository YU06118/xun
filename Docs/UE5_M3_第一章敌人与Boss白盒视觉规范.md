# 《醺》UE5 M3 第一章敌人与 Boss 白盒视觉规范（第 1 轮 · 纯文档）

- 工程：`D:\XunProject`（本机 UE 5.9；不锁定 UE 小版本，仅用跨 UE5 小版本通用标准组件：StaticMesh 白盒 Cube / Cylinder / Plane、UMG、DataTable）。
- 权威来源：`D:\文档\游戏文件\游戏计划书\Markdown文档\00_主文档\游戏计划书_v2.0_UE5版.md` §4.2（色板）、§4.4（第一章战斗数值表 / 主线 6 幕）、§6.4（高度分层与高度标签）、§7.5（渲染与美术统一规范）；数据表来源 `Docs/CSV/monsters_ch1.csv`（`DT_Monsters`）、`Docs/CSV/bosses_ch1.csv`（`DT_Bosses`）、`Docs/CSV/height_bands.csv`（`DT_HeightBands`）、`Docs/CSV/combat_moves_config.csv`（`DT_CombatMoves`）。
- 用途：为下一轮把 M2 木桩替换为第一章正式小怪 / Boss 提供白盒占位与视觉口径。
- 本轮只输出纯文档规范；**未打开编辑器，未修改任何 `.umap` / `.uasset` / `.py` / `.csv` 文件**。

## 0. 视觉红线与配色

| 令牌 | 色值 | 敌人 / Boss 用途 |
| --- | --- | --- |
| `ENV_SkyColdCyanGrey` / `UI_SkyCold` | `#5C7A80` | 远程预警线、残影薄片、冷色装饰 |
| `ENV_FogGrey` / `UI_FogGrey` | `#9AA3A3` | 小怪主体灰、伪装态、香灰/纸人色调 |
| `ENV_InkBlack` | `#141414` | 暗部墨黑、无脸新郎墨袍、暗影轮廓（**不铺满画面**） |
| `ENV_LanternWarmAmber` / `UI_WarmAmber` | `#C48A3A` | 预警外圈细边、阶段变化图形点缀、硬直菱形（**仅图形，严禁亮黄光柱**） |
| `ENV_WineRedDanger` / `UI_WineRed` | `#8C2F32` | 攻击预警主色、红绸、破防/危险提示 |
| `UI_PaperBase` | `#E8DEC8` | 面具贴片、纸人部件、第二个月亮、飘字描边 |
| `UI_CinnabarAccent` | `#A8322D` | 精英/Boss 阶段强调边、飘字重击色 |
| 派生暗阶 | `#3C4A4C` / `#6B6A63` / `#2A2724` | 躯干木石底色（仅调整明度/微暖，不引入新色相） |

硬约束：禁止纯黑恐怖风、禁止刺眼亮黄光柱与 `SpotLight` 体积光束、禁止全屏红闪、禁止全屏水墨描边、禁止弹窗式转阶段提示；所有预警均为贴地薄片或贴片换色，保持宣纸水墨可读性。

## 1. 高度带规范（0 / 56 / 112 cm）

| 层 | 世界 Z | 白盒对齐要求 |
| --- | --- | --- |
| 0 层 | `0 cm` | 所有小怪 / Boss 脚底对齐地面顶面 `Z=0`；预警薄片贴地 `Z=+1 cm` |
| 1 层 | `56 cm` | 单跳可达；可规避 `ground_melee`（`h+0~52 cm`），但会被 `anti_air`（`support_h+80~180 cm`）覆盖 |
| 2 层 | `112 cm` | 二段跳或 1 层单跳可达；`low_sweep`（`h+0~88 cm`）无法扫到 2 层 |

高度标签区间全部来自 `DT_HeightBands`（`legacy_all` 全高度、`ground_melee` `AttackerHeight+0~52`、`slam` `SupportHeight+0~36`、`low_sweep` `AttackerHeight+0~88`、`anti_air` `SupportHeight+80~180`、`air_attack` `AttackerHeight-36~+24`），**禁止在蓝图或白盒摆件里硬编码区间**。`slam` 以 `support_h` 为基准：玩家站 0 层时砸地覆盖 `0~36 cm`，跳离地面或翻滚无敌帧规避。

## 2. `DT_Monsters` 5 种第一章小怪白盒规范

`monsters_ch1.csv` 另含 `Monster_Default`（默认测试靶 500/30/20），仅作 M2 木桩测试行，不计入第一章 5 种正式小怪。下表尺寸为 UE5 cm，轴心在脚底中心，基础几何体限 Cube / Cylinder / Plane。

| 行名 / 显示名 | 数值（HP/ATK/DEF） | 高度带与机制字段 | 白盒占位尺寸（脚底 Z=0） | 剪影区分特征 |
| --- | --- | --- | --- | --- |
| `Monster_Ch1_FieldDummyA` / 田埂假人A | 650 / 45 / 25 | `ground_melee`；Tutorial；`AttackWindupSeconds=0.8`；`bFInteractInvincibleGate=True` | 躯干 Cylinder Ø50×170；双臂 Cube 160×20×20（Z=155）；稻草头 Cube 36×36×36（Z=188）；总高约 206 | 十字稻草人形，横臂明显，头戴草帽薄片 Cylinder Ø70×8；与田埂 `(8400,-1500,28)` 已摆白盒对齐，仅补头部与帽檐 |
| `Monster_Ch1_LotusRootGhost` / 糟池藕鬼 | 780 / 55 / 30 | `ground_melee`；Normal；`bInflictsPoison=True` | 半蹲躯干 Cylinder Ø60×150；藕节臂 2× Cylinder Ø20×110；头 Cube 40×40×40；底部 30 cm 半陷泥面；总高约 175 | 矮宽半蹲、长藕臂下垂，整体压低；站酒糟池沿或泥洼处，不站高台 |
| `Monster_Ch1_SkinBorrower` / 借皮客 | 820 / 60 / 32 | `ground_melee`；Normal；`bDisguisesAsVillager=True` | 躯干 Cylinder Ø55×170；头 Cube 36×36×40；肩 Cube 100×24×20；总高约 210 | 与失忆村民（Ø60×170）同量级，未起手时同色 `#9AA3A3` 便于伪装；起手瞬间换轮廓边 |
| `Monster_Ch1_MourningPuppet` / 哭丧傀 | 560 / 40 / 20 | `ground_melee`；Normal；`bRanged=True` | 躯干 Cylinder Ø45×160；长袖 2× Cube 18×18×120；头 Cube 30×30×36；哭丧棒 Cylinder Ø10×180；总高约 196 | 细长直筒 + 双臂垂袖 + 一根长棒，远景即可与近战怪区分 |
| `Monster_Ch1_StrawKing` / 稻草大王 | 3800 / 110 / 55 | `ground_melee`；Elite；`SpecialtyWineRow=Wine_Zhuojiu`（+50% 特攻）；`DropItemIds=Key_B05` | 躯干 Cylinder Ø110×240；草垛肩 Cube 220×70×60；头 Cube 70×70×70；草冠 Cylinder Ø90×30；总高约 340 | 普通小怪 1.6–1.8 倍体量，宽肩草冠；酒糟特攻受击时草冠闪 `#C48A3A` 细边（仅图形） |

### 2.1 小怪攻击预警颜色与特效提示口径

| 场景 | 预警几何与颜色 | 时长 / 驱动 |
| --- | --- | --- |
| 通用近战地面预警 | 贴地扇形或矩形 Plane，`Z=+1 cm`，`#8C2F32`，Opacity `0.55`，外缘 2 px `#1F1C18` 墨线 | 田埂假人A 取 `DT_Monsters::AttackWindupSeconds = 0.8 s`；其余以招式表为准，未给前不写死 |
| 远程攻击（哭丧傀 `bRanged=True`） | 冷青灰 `#5C7A80` 细瞄准线 + 落点 `#8C2F32` 圆片 | 起手至投射物发射；投射物本体 `#9AA3A3` + `#8C2F32` 尾迹 |
| 中毒（糟池藕鬼 `bInflictsPoison=True`） | 命中后地面 `#9AA3A3` 点状波纹 + `#8C2F32` 细圈 | **不使用荧光绿**；中毒状态在角色侧以墨色小签提示 |
| 伪装（借皮客 `bDisguisesAsVillager=True`） | 未起手 `#9AA3A3`；起手 0.25 s 轮廓闪 `#8C2F32` | 由 DS 伪装解除事件驱动，不自动弹框 |
| 硬直 / 失衡 | 头顶 12×12 cm `#C48A3A` 菱形 + 宣纸底「硬直」字样（18 px `#1F1C18`） | 读 `UXunEnemyHealthComponent::IsStaggered()` / `GetStaggerTimeLeft()`；木桩测试档 `PoiseMax=45`、`StaggerSeconds=0.35` 仅作占位，正式值以 CSV 为准 |
| 格挡弹反 / 破防 | 弹反 `#E8DEC8` 细闪 + 飘字「弹反」；敌人破防飘字「破防」34 px `#8C2F32` | 沿用 `UE5_M2_战斗HUD与状态反馈规范.md` §5 飘字色值 |

## 3. `DT_Bosses` 2 个 Boss 白盒规范

| 行名 / 显示名 | 数值（HP/ATK/DEF） | 高度带与机制字段 | 白盒占位尺寸（脚底 Z=0） | 剪影区分特征 |
| --- | --- | --- | --- | --- |
| `Boss_Ch1_ThousandFaceDummy` / 千面假人 | 16000 / 135 / 65 | `PrimaryHeightBandTag=slam`；`Phase2HPPercent=0.66`；`Phase3HPPercent=0.33`；`RuleLockGhostRow=Ghost_Ch1_SwapFace`；显形换脸、定则献脸、封坛第二个月亮砸地 slam | 躯干 Cylinder Ø90×280；双肩 Cube 260×60×50（Z=245）；头 Cube 55×55×65（Z=310）；面具贴片 Plane 60×60；披帛 Plane 120×240；总高约 345 | 宽肩高柱 + 正面可换面具贴片 + 长披帛，与小人形形成强体量差 |
| `Boss_Ch1_FacelessGroom` / 无脸新郎（隐藏 Boss） | 12500 / 145 / 60 | `bHiddenBoss=True`；`PrimaryHeightBandTag=low_sweep`；`0.66 / 0.33`；高机动斩击 + 低扫 low_sweep | 躯干 Cylinder Ø70×260；肩 Cube 180×45×40（Z=225）；头 Cube 44×44×52（Z=285，正面空白无五官）；红绸 Plane 70×90 `#8C2F32`；细刃 Cylinder Ø8×190；总高约 315 | 窄长身形 + 空白脸 + 红绸 + 长细刃，区别于千面假人的宽肩面具 |

### 3.1 Boss 攻击预警口径

| 招式 / 高度带 | 预警几何与颜色 | 判读要点 |
| --- | --- | --- |
| 千面假人砸地 `slam`（`support_h+0~36 cm`） | `#8C2F32` 扩散圆环贴地薄片 + `#C48A3A` 2 px 细边；三阶段叠加第二个月亮落点圆 | 跳离地面或翻滚无敌帧；不铺亮光柱 |
| 千面假人换脸 / 献脸 | 面具贴片 `#E8DEC8` ↔ `#8C2F32` 换色 0.3 s，不弹特写 | 与压祟句「脸不对，别看」（`DT_Ghosts`）联动，由 DS 事件驱动 |
| 无脸新郎斩击 | `#8C2F32` 细长地面条（宽 60 cm，长 320 cm） | 高机动，预警时长短且清晰，不靠暗色遮挡 |
| 无脸新郎低扫 `low_sweep`（`h+0~88 cm`） | 贴地 `0~88 cm` 酒红横带 Plane + `#C48A3A` 抬刀轨迹细边 | 低跳也会被扫，需地面翻滚或上高台 |

## 4. Boss `66% / 33%` 转阶段视觉变化规范

阈值来源：`DT_Bosses::Phase2HPPercent = 0.66`、`Phase3HPPercent = 0.33`（与 `UE5_M2_战斗HUD与状态反馈规范.md` §4 的顶部血条刻度一致）。**所有转阶段均为场景内颜色 / 贴片变化，0.5 s 内完成，不弹窗、不播全屏分镜、不锁玩家镜头、不压黑屏、不新增光源。**

| Boss | 一阶段（> 66%） | 二阶段（≤ 66%） | 三阶段（≤ 33%） |
| --- | --- | --- | --- |
| 千面假人 | `#9AA3A3` 宣纸灰躯干 + `#8C2F32` 面具贴片；砸地预警 `#8C2F32` 单圆环 | 面具贴片换层（显形换脸），双肩加 `#8C2F32` 布条 Plane；砸地预警外圈加 `#C48A3A` 细边 | 头顶悬浮「第二个月亮」白盒 Cylinder Ø120×12 `#E8DEC8`（`#C48A3A` 极弱自发光图形边，无光柱）；砸地预警改 `#8C2F32` 双圈扩散；封坛归零时月亮消失 |
| 无脸新郎 | `#141414` 墨灰袍 + 单条 `#8C2F32` 红绸；斩击预警细长条 | 红绸增至 2 条并加 `#A8322D` 边缘；低扫预警改贴地 `0~88 cm` 横带 + `#C48A3A` 抬刀细边 | 空白脸贴片闪 `#E8DEC8` 0.3 s（换脸意象）；斩击预警叠加 `#5C7A80` 残影薄片；保持宣纸底可读，不加深背景 |

同步反馈：Boss 血条对应 `66%` / `33%` 刻度闪 `#A8322D` 0.6 s，右侧显示「二阶段」/「三阶段」字样（见 M2 规范 §4）；玩家侧不弹教学框、不出现纯黑遮罩。

## 5. 与 M2 木桩替换的衔接与接口对齐

| 项 | 当前 M2 木桩口径 | M3 替换口径 |
| --- | --- | --- |
| 测试招式行 | `DT_CombatMoves` 的 `DummyTelegraph`（`TelegraphIntervalSeconds=3.0`、`TelegraphWindupSeconds=1.2`、`TelegraphDamage=30`、`TelegraphRadiusCm=260`）与 `DummyProfile`（`PoiseMax=45`、`StaggerSeconds=0.35`） | 仅作测试占位；正式小怪 / Boss 的预警时长、伤害、半径与硬直由各自招式行及 `DT_Monsters` / `DT_Bosses` 提供，不继承木桩数值 |
| 交互门禁 | 木桩 / 田埂假人A `bFInteractInvincibleGate=True` | 田埂假人A 继续保留 F 交互无敌门，禁止 `BeginOverlap` 自动开战；其余 4 种小怪按章节流程激活 |
| 敌人状态 | `UXunEnemyHealthComponent`：`IsStaggered()`、`GetStaggerTimeLeft()`、`SetPoiseConfig()`、`OnStaggered` | 硬直头顶菱形与飘字读该组件；血条百分比与延迟红尾槽沿用 M2 规范 §4 |
| 高度判定 | `DT_HeightBands` + `UXunHeightBandLibrary` | 小怪 `ground_melee`、千面假人 `slam`、无脸新郎 `low_sweep` 全部读表，不写死高度区间 |

## 6. 自检表

| 检查项 | 结果 |
| --- | --- |
| 覆盖 `DT_Monsters` 5 种第一章小怪与 `DT_Bosses` 2 个 Boss（`Monster_Default` 测试靶已注明不计入） | 通过 |
| 高度带 0 / 56 / 112 cm 与 `DT_HeightBands` 标签一致，无硬编码区间 | 通过 |
| 白盒占位仅用 Cube / Cylinder / Plane，尺寸单位 cm | 通过 |
| 预警与阶段变化严格取项目色板，无亮黄光柱、无纯黑恐怖风、无弹窗 | 通过 |
| 数值与机制全部来自 CSV / 组件接口，禁止蓝图写死 | 通过 |
| 本轮未打开编辑器、未改 `.umap` / `.uasset` / `.py` / `.csv` | 通过 |
