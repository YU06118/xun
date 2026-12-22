# 《醺》游戏骨架 · v1.14 霸体减伤·格挡破防·受击硬直版

> 引擎：Godot 4.8 标准版（GDScript，GL Compatibility）｜日期：2026-12-20｜基线：`v0.2.0-visual`（前一版 `v0.1.0-skeleton`）
> 依据：《醺·游戏计划书》v1.1 第 12.6 节 M1「能走能打」+ `docs/architecture/contracts.md` + 画质升级 `docs/architecture/contracts_visual.md`。
> 面向读者：策划 / 验收（哲）。10 分钟试玩与排障见 [docs/user/上手说明.md](docs/user/上手说明.md)。

> **v0.2 画质升级**：用户反馈 v0.1 画面过于粗糙。本轮把画面从程序化色块升级为「像素 + 水墨 HD-2D」风格：62 张程序化生成的像素/水墨素材（地砖、主角 4 向行走/待机/攻击精灵表、5 类敌人与 Boss、NPC、场景物件、UI 九宫格与按钮、主菜单水墨关键图）；大世界改为 4 层画布（静态场景离屏烘焙成一张 2600×1800 贴图 + 动态层 + 实体层 + 前景氛围）；战斗场景改为夜景古村祠堂（静态背景烘焙、灯笼暖光、萤火落叶、攻击预警、书法伤害数字、Boss 横幅、震屏与粒子）；UI 换成运行时加载的系统行楷/楷体（不打包字体）+ 漆器/水墨面板、金属边血条、卷轴任务追踪、卷轴对话框；新增 `XunAtmosphere` 后处理（暗角/颗粒/宣纸纹/醉意重影模糊/报应红边/低血量红晕 + 浮尘萤光落叶薄雾粒子）。详见 `docs/art/visual_style.md`、`docs/fx_notes.md`、`docs/qa/visual_review.md`。

## 1. 这是什么

一个**能启动、能走完核心闭环**的 Godot 工程骨架：第一区「荒废古村」可探索，读纸条收录规则、与 NPC 交谈、酒糟池饮酒涨醉意并触发 R1-03 报应暗记、土地庙消账存档、靠近田埂假人进入独立战斗、结算回世界领奖、Tab 五页签系统面板（含规矩簿）、Esc 暂停存读档。

它不是 v0.1 完整试玩 Demo，而是「骨架版」：**核心循环可玩；其余系统多数只落数据表与接口**，留待 M2 起逐项接线。八区数据、40 种小怪、8 个 Boss、56 个技能、10 种酒、41 条规则均已入库，但当前只有第一区可玩。

| 项 | 值 |
| --- | --- |
| 逻辑分辨率 | 1920×1080；默认窗口 1280×720；`canvas_items` + `expand` |
| 渲染 | gl_compatibility（保证能开） |
| 美术/音频 | 素材全部由 `tools/art/*.py` 程序化生成并入库 `assets/art/`（62 张 PNG）；字体运行时加载系统楷体/行楷（不打包）；无 BGM/音效文件 |
| 玩家 | 固定角色「江余」，Lv.1（无选角） |
| 存档位置 | `user://saves/`（5 个手动槽 + `auto`），JSON 单文件 |

## 2. 已实现 / 未实现清单

### 2.1 已实现（可试玩）

| 模块 | 已落地内容 |
| --- | --- |
| 总控 `scripts/main.gd` | 状态机 `menu / world / battle / dialogue / panel / pause`，信号接线；Tab / Esc / M 分发 |
| 主菜单 | 行楷大标题《醺》+ 水墨月夜酒壶关键图（`assets/art/keyart/menu_ink.png`）与动态烟云/萤光；「新的微醺 / 继续 / 退出」漆器按钮；无存档时「继续」置灰 |
| 大世界（第一区，2600×1800） | 4 层画布：静态层离屏烘焙为 2600×1800 贴图（地面/土路/田埂/酒糟池/土地庙/枯井/老槐树/祠堂/旧屋/草簇青苔/灯笼/纸钱/柴垛等）+ 动态层（池水涟漪、香火、光斑）+ 实体层（NPC/纸条/假人/高亮环 y 排序）+ 前景层（浮尘/光柱/薄雾/树影/暗角）；5 位差异化 NPC、4 张纸条、土地庙、酒糟池饮酒点、3 处田埂假人遭遇点（每处 3 只）；实测 57–60fps |
| 玩家 | WASD 移动、鼠标左键普攻（0.35 s 冷却、扇形 reach 90）、空格翻滚（0.22 s 位移 + 无敌帧，0.7 s 冷却）；4 向行走/待机/攻击精灵表（`assets/art/chars/hero_*.png`，缺失自动回退程序化精细绘制）、剑气扇面与飞白、翻滚残影尘土、受击闪白、脚底多层影；HP/MP 同步 `GameState` |
| 战斗 | 独立战斗场景 1600×900；夜景古村祠堂静态背景（离屏烘焙一次，实测 58–61fps）+ 动态层（灯笼呼吸光、萤火/浮尘/落叶、攻击范围预警与收缩圈、命中月牙/火星/纸屑、击杀水墨烟雾）；6 类敌人造型（贴图优先/程序化回退），多敌人名牌错层；Boss 横幅墨带金线朱印与三阶段阈值线；伤害书法数字（暴击金色大字）；轻微震屏；玩家普攻扇形结算（醉意加成、防御减伤、暴击、等级压制、酒类特攻 +50%）；胜利结算经验/浮生钱/击杀计数，失败回世界并保留 30% 生命 |
| 任务 | `q1_01 古村醒`（与陈老栓交谈 → 读纸条 → 击败 3 只假人）完成时自动接 `q1_02 酒糟池底`（喝酒 → 赢一场战斗）；奖励自动发放（经验/浮生钱）；HUD 右侧任务追踪。已知缺陷 QA-05：`q1_01` 在战斗结算瞬间完成并接取 `q1_02`，同一场战斗的 `battle_won` 把新任务的「赢一场战斗」直接记为 1/1，因此喝一次酒 `q1_02` 就完成，无需第二场战斗 |
| 规则 | 4 张纸条收录 R1-01～R1-04 进规则簿；酒糟池饮酒触发 R1-03 违规，写入延迟报应暗记（180 s，可叠报压缩到 30 s 并升档）；土地庙清除暗记；规则簿展示原文、出处（按「；」拆分）、旁证线索、Boss 规则锁高亮、玩家标注 |
| 酒 | 酒糟池只能喝「浊酒」（`wine_crude`）：回血 25%、醉意 +12、记入 `battle_active_wine`，后续战斗对 `weak_wine` 匹配的敌人 +50%（第一区田埂假人等小怪的 `weak_wine` 为空，所以当前实际看不到加成）；醉意五档（清醒/微醺/半醉/大醉/醉生），每 4 秒 −1（战斗中由战斗模块接管，每 8 秒 −1）；HUD 醉意条 + 高醉意晕影 |
| 系统面板 | 五页签「属性境界 / 任务 / 成就 / 图鉴 / 规矩」，可滚动；规矩页可点选切换标注（未验证 / 存疑 / 照做 / 已划掉） |
| HUD | 漆器金框：左上金属边生命/灵力条（含滞后残影、刻度、高光）与等级；左下酒葫芦图标 + 醉意条（五档刻度与游标）；右上卷轴式任务追踪；底部键帽交互提示；墨底金线 Toast；菸劇字幕条；对话时自动隐藏左下醉意条；暂停/面板时 HUD 压暗；暗角 / 报应红边脉动 / 醉意晕影 |
| 对话 | 逐字显示；左键 / 空格 / F / 回车推进；Esc 直接关闭 |
| 暂停与存档 | 5 个手动槽 + 自动槽（土地庙上香、战斗结束自动存档）；左键槽位保存，右键或 Shift+左键读取，或用「存 / 读」按钮；回标题、退出游戏 |
| 数据 | `data/` 14 张表 259 行（UTF-8 无 BOM），由 `tools/build_data.py` 生成，`validate_data.py` / `validate_data.gd` 校验通过；`.csv.import` 为 `importer="keep"`（避免被当翻译表导入） |
| 氛围后处理 | `XunAtmosphere`（CanvasLayer 4）：暗角、颗粒、宣纸纹、醉意强度驱动边缘模糊/酒红重影/通道错位、报应红边脉冲、低血量红晕；屏幕空间浮尘/萤光/落叶/薄雾/斜射光粒子；按状态调档（menu/world/battle/dialogue/panel/pause） |
| 测试 | 集成冒烟 + 玩家/世界/战斗/UI 单测 + 截图脚本（见 §11） |

### 2.2 未实现 / 仅占位（M2 起）

| 项 | 现状 |
| --- | --- |
| 技能 Q / E / R、大招 X、快捷栏 1–4 | 键位已映射进 InputMap，**无任何效果**（M1 范围外） |
| 大地图 M | 仅弹 Toast「大地图将在 M2 开放」 |
| 选角、天赋、加点、境界突破、装备/法宝 | 无；角色固定为「江余」Lv.1 |
| 跳跃 / 二段跳、残酿与能力解锁 | 契约 4.1 明确骨架不绑跳跃键；能力只留数据与 flag，无解锁玩法 |
| 十种酒的完整效果、酿酒小游戏、可选的酒单 | 只有浊酒可用；`attack_pct / dodge / burn_next / cooldown / thunder / ghost_slayer / heal_cleanse` 等效果未接入；`wine_available` 信号已预留但骨架直接喝浊酒 |
| 其余 7 区、Boss 战、残酿、支线、探索度 | 只有数据；世界只加载 `area_01`；世界内无法触发 Boss 战（战斗模块支持 Boss 生成与三阶段提示） |
| 规则判定 | 只有 R1-03（饮酒）真正判定；R1-01 / R1-02 / R1-04 只能收录，不判定（跟村民走、夜里出门、被叫名字、第二个月亮等皆为 M5）。R1-03 暗记到期爆发「失魂」：醉意 +15（上限 100，不经酒量折算）、受伤 +20%（1.2 倍，世界与战斗路径各只乘一次）、画面去饱和偏冷灰，持续到土地庙上香消账；P2–P8 其余报应效果仍是占位 |
| 成就解锁、图鉴解锁状态 | 成就页按 GameState 已解锁集合展示；图鉴直接列出怪物 40 + 酒 10 |
| 卡关提示、已完成任务列表 | 无卡关提示；任务页只显示追踪中与进行中任务 |
| 天气 / 昼夜、BGM、音效、配音、手柄、改键、点击移动 | 无（界面点击音调用的 `res://assets/audio/sfx/ui_click.wav` 不存在，静默跳过） |
| 战斗结算掉落文案 | 掉落物品已累加到背包，但胜利 Toast 不列出 `drop_item` |
| Windows 导出包 / 安装程序 | 未做；当前用 Godot 打开工程运行或命令行启动 |
| 战斗中暂停 / 存档 | 不支持：战斗中 Esc、Tab 不响应，只能打到胜负或关闭窗口 |

## 3. 目录结构

```
游戏骨架/                       ← 本地 Git 仓库根（tag v0.1.0-skeleton）
└─ xun/                         ← Godot 工程根（以下路径均相对这里）
   ├─ project.godot             ← 主场景 res://scenes/main.tscn；6 个 autoload
   ├─ icon.svg                  ← 自绘工程图标
   ├─ scenes/
   │  ├─ main.tscn              ← 根节点 Main（挂 scripts/main.gd）
   │  ├─ player.tscn            ← 玩家场景（PlayerCharacter + Camera）
   │  ├─ world/area_01.tscn     ← 第一区大世界
   │  └─ battle/battle.tscn     ← 独立战斗场景
   ├─ scripts/
   │  ├─ main.gd                ← 总控状态机与信号接线（契约 4.5）
   │  ├─ autoload/              ← DataTables、GameState、RuleManager、QuestManager、SaveManager、AudioManager、InputSetup
   │  ├─ player/player.gd       ← 玩家移动/翻滚/普攻/受击（契约 4.1）
   │  ├─ world/world_area.gd    ← 大世界绘制、交互、遭遇点（契约 4.2）
   │  ├─ battle/                ← battle_manager.gd + battle_enemy.gd（契约 4.3）
   │  └─ ui/                    ← hud / system_panel / dialogue_box / pause_menu / main_menu / ui_theme
   ├─ data/
   │  ├─ index.json             ← 14 张表登记（表名 → res:// 路径）
   │  ├─ numbers/               ← monsters 40、bosses 8、wines 10、skills 56、realms 7、areas 8、talents 10、achievements 44
   │  ├─ rules/                 ← rules.csv（32 基础 + 8 隐藏 + 1 伪造 R5-F）、penalties.csv（8）
   │  └─ story/                 ← quests 9、dialogues 11、npcs 5、notes 4
   ├─ tools/                    ← build_data.py（唯一数据源）、validate_data.py、validate_data.gd
   ├─ tests/                    ← run_smoke.gd（36 项）、test_player / world / battle / ui、capture_shots.gd、qa_smoke.gd（QA 全链路真实输入走查，179 项）
   ├─ docs/
   │  ├─ architecture/contracts.md    ← 协作契约（接口、字段、验收）
   │  ├─ research/                    ← GitHub 调研 ×2、许可审计、数据表说明
   │  ├─ qa/                          ← integration_report.md、qa_report.md（QA 问题单，QA-01～07）、logs/、screenshots/（6 张）
   │  └─ user/上手说明.md             ← 给策划的上手与试玩说明
   ├─ assets/                   ← 空目录占位（art / audio / fonts / shaders），**没有任何素材文件**
   └─ .godot/                   ← Godot 缓存（已被 .gitignore 忽略）
```

## 4. 如何运行

前置：本机已装 Godot 4.8（`D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe`；带窗口的同目录版本为 `Godot_v4.8-stable_win64.exe`，可开编辑器）。工程无需安装依赖、不联网、不装插件。

```powershell
$godot = 'D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe'
$proj  = 'D:\文档\游戏文件\游戏骨架\xun'

# 若 APPDATA 为空，先设置，避免 user:// 回退到工程根下的 Godot\ 目录
$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'

# 方式 A：打开编辑器，按 F5 运行（推荐给策划）
& $godot --editor --path $proj

# 方式 B：命令行直接运行（窗口 1280×720）
& $godot --path $proj --rendering-driver opengl3 --resolution 1280x720
```

- 打开编辑器也可双击 `Godot_v4.8-stable_win64.exe` → 导入 → 选择 `xun\project.godot`。
- 主场景 `res://scenes/main.tscn` 已设好，按 F5 即进主菜单。
- 存档目录：`%APPDATA%\Godot\app_userdata\Xun\saves\`（`auto.json`、`slot_1.json`…`slot_5.json`）。`APPDATA` 为空时会落到 `xun\Godot\`（已在 `.gitignore` 中忽略）。

### 自动化校验命令

```powershell
$godot = 'D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe'
$proj  = 'D:\文档\游戏文件\游戏骨架\xun'
$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'

& $godot --headless --path $proj --script res://tests/run_smoke.gd    # 集成冒烟，期望 pass=36 fail=0
& $godot --headless --path $proj --script res://tests/test_player.gd
& $godot --headless --path $proj --script res://tests/test_world.gd
& $godot --headless --path $proj --script res://tests/test_battle.gd  # 有一条「缺 Boss 表回退默认值」的预期 warning
& $godot --headless --path $proj --script res://tests/test_ui.gd
& $godot --headless --path $proj --quit-after 180                       # 主场景启动检查
python tools\validate_data.py                                           # 数据校验（14 表 259 行，0 错 0 警）
```

## 5. 按键表

| 按键 | 动作名 | 世界 | 战斗 | 说明 |
| --- | --- | --- | --- | --- |
| W A S D | move_up/down/left/right | ✅ | ✅ | 移动；战斗中朝鼠标瞄准 |
| 鼠标左键 | attack | ⚠️ 仅挥砍表现 | ✅ | 战斗中朝鼠标方向扇形普攻，0.35 s 冷却；对话中为推进 |
| 空格 | dodge | ✅ | ✅ | 翻滚：0.22 s 位移 + 无敌帧，0.7 s 冷却；对话中为推进 |
| Q / E / R | skill_1/2/3 | ❌ 未接线 | ❌ 未接线 | 已映射键位，无效果（M2+） |
| X | ultimate | ❌ 未接线 | ❌ 未接线 | 同上 |
| 1 / 2 / 3 / 4 | item_1..4 | ❌ 未接线 | ❌ 未接线 | 同上 |
| F | interact | ✅ | — | 靠近可交互物（90 px 内）触发最近一个：读纸条 / 交谈 / 上香 / 饮酒；靠近遭遇圈自动开战，也可 F 迎战；对话中为推进 |
| Tab | system_panel | ✅ | — | 世界中开/关系统面板（面板内再按 Tab 或 Esc 关闭）；对话、暂停、战斗时不响应 |
| M | map | 占位 | — | 仅 Toast「大地图将在 M2 开放」 |
| Esc | pause | ✅ | — | 世界中暂停；面板中关闭面板；对话中直接关闭对话；暂停中继续。**战斗中不响应** |
| 回车 | — | — | — | 对话推进 |

- 对话推进：左键 / 空格 / F / 回车。
- 暂停菜单存档：左键槽位=保存；右键槽位（或 Shift+左键）=读取；每个槽也有「存」「读」小按钮。
- 系统面板：鼠标点击顶部页签；规矩页卡片内点选标注切换。
- 主菜单/暂停菜单按钮均用鼠标点击。

## 6. 10 分钟试玩路线（详见 `docs/user/上手说明.md`）

目标：10 分钟内走完 `q1_01` 与 `q1_02`，看到规则簿、报应暗记、土地庙消账、存读档与五页签。

| 时间 | 去哪 / 做什么 | 应看到什么 |
| --- | --- | --- |
| 0:00 | 主菜单点「新的微醺」 | 进入荒废古村，出生点，菸劇开场字幕，右上任务「古村醒」 |
| 0:30 | 向右上走到**陈老栓**（约 780,960），按 F 对话，左键/F 推完 | 任务「与陈老栓交谈 1/1」 |
| 1:30 | 向右下走到**村口告示**（约 940,1150），按 F 读完 | 规则 R1-01 收录进规则簿；「读取一张村中纸条 1/1」 |
| 2:30 | 向左下走到**田埂假人**光圈（约 420,1460），靠近自动开战 | 独立战斗场景：3 只田埂假人；左键打、空格翻滚 |
| 4:00 | 打完 3 只 → 自动结算回世界 | 胜利 Toast「经验 +90，浮生钱 +30」；`q1_01` 完成（+200 经验、+100 浮生钱）；自动接 `q1_02 酒糟池底`（受 QA-05 影响，本场战斗已把新任务的「赢一场战斗」记 1/1，见 §7） |
| 4:30 | 向右上走到**酒糟池**边饮酒点（约 1800,760），按 F | 饮下浊酒：回血 25%、醉意 +12；R1-03 收录；HUD 红边 + 报应倒计时；受 QA-05 影响，`q1_02` 此时即完成（+500 经验、+200 浮生钱） |
| 6:00 | 向左走到**土地庙**（约 880,880），按 F 上香 | 生命/灵力回满；暗记消除；自动存档；屏幕中上方出现「已自动存档」提示 |
| 7:00 | （可选）去右下**田埂假人**光圈（约 2260,1330），再赢一场 | 额外 +90 经验、+30 浮生钱；该光圈变「假人残骸」 |
| 9:00 | 按 Tab → 切「规矩」页 → 点标注切换；再按 Tab 关闭 | R1-01～R1-03 卡片：原文/出处/旁证；标注变为 未验证/存疑/照做/已划掉 |
| 9:30 | 按 Esc → 点 slot_1 的「存」→「继续游戏」；或「回到标题」→「继续」 | 存档成功；读档后回出生点（读档后生命/灵力回满，见 §7 QA-02） |

可选：祠堂门板（1280,1340）与后山红布条（1640,430）还能读 R1-02、R1-04；地图共 3 处遭遇光圈，每处一场、一场 3 只，胜利后变「假人残骸」。想感受报应：喝完酒不去土地庙，等 180 秒倒计时归零即进入「失魂」：醉意 +15、受伤 1.2 倍、画面发灰；回土地庙上香消账后倍率与灰屏恢复。

## 7. 已知问题

> 整合验证与各轮修复记录见 [docs/qa/integration_report.md](docs/qa/integration_report.md)；QA 问题单 [docs/qa/qa_report.md](docs/qa/qa_report.md)（QA-01～05 已在 v0.2 修复，见整合报告第 0 节）；视觉质检 [docs/qa/visual_review.md](docs/qa/visual_review.md)（VQ-01 P0 与 VQ-02/03/04/05/11 P1 已修复，VQ-06～10/12/13 登记为后续 P2）。

**QA-01～05（中优先级）——已在 v0.2 修复**（修法见整合报告 §0.1；以下为原现象，保留作记录）

| 编号 | 现象 | 对试玩的影响 / 绕过 |
| --- | --- | --- |
| QA-01 | 战斗中受击后 HUD 左上血量条/数字不刷新（仍显示 1000/1000），实际 `GameState.hero.hp` 已扣。原因：玩家 `take_damage()` 只写 `GameState.hero["hp"]`，未发 `stat_changed` / `hero_profile_changed`；醉意 > 0 时会因醉意信号附带刷新，清醒进战必现 | 看血条会误判，以角色闪红和受击飘字为准；土地庙/酒糟池可回血 |
| QA-02 | 主菜单「继续」与暂停读档后，玩家 HP/MP 被回满，存档里的残血状态丢失。原因：Main 读档/进世界调 `world.reset_world()`，其中把 `hero.hp/mp` 重置为上限并 `refill()`；等级/经验/货币/任务/规则/标注正常恢复，仅 HP/MP 不保真 | 验收「残血读档」会失败；试玩无影响 |
| QA-03 | 用空格推进最后一句对话时，同一次按键被玩家当翻滚消费，对话关闭后角色立刻滚走（实测约 130 px，离开交互范围） | 用 F 或左键推进最后一句，或推进后走回交互范围；左键推进还会残留一次攻击冷却 |
| QA-04 | 醉意 > 0 时系统面板每 0.25 s 整页重建规矩页，点击「存疑」等标注按钮可能丢点击（清空醉意后正常）；根因含 QA-07 | 已修：`set_intoxication(silent)` 生效，HUD 每帧自行同步醉意条，不再因自然消退触发面板重建 |
| QA-05 | `q1_02 酒糟池底` 接取瞬间「赢得一场战斗」已被接取它的同一场战斗打满 1/1，喝口酒任务直接完成、跳过第二场战斗 | 已修：第二任务 `call_deferred` 接取，接取时 `battle_won` 进度为 0 |

**低优先级 / 设计取舍 / 观察项（QA 问题单 §5.2、§5.3）**

| 编号 | 现象 | 说明 |
| --- | --- | --- |
| QA-06 | 读档/回标题重进后世界状态不恢复：已击败遭遇点复活、已读纸条重置，可重复刷经验/钱（规则簿、任务进度、标注保留） | 契约未覆盖世界状态入档，属 M1 已知取舍；每处假人 90 经验/30 钱 |
| QA-07 | `GameState.set_intoxication(value, silent)` 的 `silent` 参数无效，两分支都发信号 | 已修（v0.2）：`silent=true` 不再发信号，新增 `refresh_intoxication_ui()` 供外部强制刷新 |
| — | 失魂（P1_haunt）已落地为真实数值：醉意 +15、受伤 1.2 倍、灰屏后处理、土地庙消账；P2–P8 报应与 R1-01/02/04 判定仍未实现 | 其余报应效果留待 M2+ |
| — | 战斗中 Esc / Tab 不响应，无法暂停或存档，只能打完（胜/负）或关窗口 | 长战斗无法中途退出 |
| O-1 | `test_battle.gd` 打印一条预期 warning「bosses 表缺少 Boss：m1_php，使用默认数值」 | 属回退用例，非故障；主场景/QA 走查 stderr 为空 |
| O-2 | headless 下 `--script` 不注册 autoload 全局名；`APPDATA` 为空时打印 `user://` / shader cache 警告 | 测试脚本须用 `root.get_node_or_null("GameState")`；运行前设 `APPDATA` |
| O-3 | 02 截图中右上初始提示 Toast 会临时压住世界内交互物名标签（如「村口告示」「老周」） | 瞬时观感，不阻塞；已不再与任务追踪重叠 |
| O-5 | Q/E/R、X、1–4 无反应；M 只有提示；其余 7 区、Boss、选角、酿酒、钓鱼、种田、骰子、BGM/音效未做 | 属 M2+ 范围，见 §2.2 |
| — | 重建数据表后若丢失 `.csv.import`（`importer="keep"`），Godot 会把 CSV 当翻译表重新导入 | 改数据请只改 `tools/build_data.py` 后重跑并检查 `.import`（整合报告 §2 #8、§5） |

## 8. 下一步 M2 建议

1. **先修 QA-01 / 02 / 03 / 04 / 05（QA 报告 §5.1 已给定位与修法）**：① 玩家写回 HP/MP 后补发 `GameState.stat_changed` 让 HUD 刷新；② `reset_world()` 不再覆写 HP/MP 与 `refill()`，改由新游戏分支显式满血，玩家按 `GameState` 同步；③ 对话结束后延迟一帧恢复玩家输入（或给恢复输入加一帧保护）；④ `set_intoxication(v, silent)` 遵守 `silent`、脱战消退按档/节流发信号，系统面板收到醉意信号只更新文本不整页重建；⑤ `main.gd:_on_quest_completed` 延后到本帧末再 `accept("q1_02")`，让 `battle_won` 先上报。同时登记/修复 QA-06（`read_notes` 与 `encounters_defeated` 入档）。
2. **把「报应」做成真规则**：P1 失魂（醉意 +15、受伤 +20%，持续到土地庙消账）已在本轮落地；剩余给第一区补齐 R1-01（跟村民/夜间假人）、R1-02（夜里出门/被叫名字）、R1-04（第二个月亮）的判定，以及 P2–P8 报应的实际效果。
3. **补完计划书 M2 剩余项**：卡关提示（菸劇按任务进度/所在阶段给一句提示）；任务页增加已完成列表；成就判定骨架（先接击杀、读规则、饮酒三个事件）；图鉴按「已见/未见解锁」显示。
4. **去掉世界常量硬编码**：遭遇点坐标与敌人阵容目前写在 `world_area.gd` 的 `ENCOUNTER_SPOTS / ENCOUNTER_ENEMIES`，建议迁入 `data/story/` 新表；为跳跃/二段跳与残酿确定呈现方案（俯视角继续不做跳跃，还是改为能力解锁）。
5. **为 M3 打底**：接入十种酒剩余效果与 1–4 快捷栏（补血量/酒量与 `intox_add` 已能跑）；酒糟池用现成的 `wine_available` 信号弹出可选酒单；醉意 85 档加可见变化；做酿酒小游戏原型。
6. **交付工程化**：加 Windows 导出预设与一键校验脚本；保持 `.csv.import` 为 `importer="keep"`；保留 `tests/qa_smoke.gd` 作为回归走查（修完 QA 后 `[ISSUE]` 行应消失）。

## 9. 参考资料与许可摘要

**设计依据**
- 《醺·游戏计划书》v1.1（`D:\文档\游戏文件\游戏计划书\《醺·游戏计划书》.md`）：§1 定位、§2 核心循环、§3.5 规则怪谈、§4.1 第一区、§6.7 数值、§7.1 键位、§8.2 十种酒、§10.1 色板、§12.6 里程碑（M1：5 分钟不崩、能打死木桩、能存档）。
- 工程契约：[docs/architecture/contracts.md](docs/architecture/contracts.md)（模块接口、字段、写范围、验收）。
- 数据说明：[docs/research/data_notes.md](docs/research/data_notes.md)（数据来源、偏差与取舍）。

**GitHub 只读调研（只借鉴思路，未复制代码）**
- [docs/research/github_reference_code.md](docs/research/github_reference_code.md)：动作玩法/存档/相机。参考了翻滚无敌帧、扇形近战判定、敌人追击-计时攻击、相机与存档组织的思路。
- [docs/research/github_reference_systems.md](docs/research/github_reference_systems.md)：规则/叙事/数据/UI。参考了条件→动作规则结构、任务状态与事件名解耦、表头→字典、语义色主题、规则簿条目结构的思路。
- 许可汇总：[docs/research/license_audit.md](docs/research/license_audit.md)。要点：MIT 仓库（如 abyssal-walker、godot_dialogue_manager、quest-system、rule-based-godot 等）仅借鉴思路、按契约用 GDScript 重写，未复制片段；无 LICENSE 仓库只作观察；GPL-3.0 / AGPL-3.0 及 C# 项目排除；**`xun/` 工程内无任何第三方代码、素材或插件，MIT 复制登记表为空**。若未来复制 MIT 代码，须保留版权行、附 LICENSE 全文并在登记表中登记；项目自身的发行许可尚未确定，正式发布前再补。

## 10. 素材来源说明

- **全部画面为程序化绘制**：玩家/敌人/场景物件/地面/UI 均由 `_draw()` 或代码创建控件绘制；主菜单背景、酒壶、月亮、规则卡片、图标等均为代码生成。
- **无外部素材**：无第三方图片、音频、字体、Shader 文件；`assets/` 下仅有空目录占位；`icon.svg` 为工程自绘。字体使用 Godot 默认字体。
- **无音频文件**：BGM/音效均未提供；`AudioManager.make_click_stream()` 可运行时合成点击音，但当前界面按钮调用的 `res://assets/audio/sfx/ui_click.wav` 不存在，静默跳过。
- **无网络依赖**：运行与测试均不联网。

## 11. 验证记录（2026-12-20）

| 项 | 命令 / 产物 | 结果 |
| --- | --- | --- |
| 集成冒烟 | `tests/run_smoke.gd`（主菜单→世界→纸条→对话→饮酒/报应→土地庙→遭遇战→结算→任务→面板→暂停存读档） | 36/36 通过 |
| 玩家单测 | `tests/test_player.gd` | 52/52 |
| 世界单测 | `tests/test_world.gd` | 86/86（新增 QA-02 preserve_vitals 两项） |
| UI 单测 | `tests/test_ui.gd` | 48/48 |
| 战斗单测 | `tests/test_battle.gd` | 39/39（含 1 条预期 warning） |
| 失魂报应单测 | `tests/test_soul_loss.gd`（暗记爆发/醉意+15/受伤 1.2 倍/灰屏/消账/存取档/旧档容错 + 交叉验证补的 JSON 往返、脏档、空消账不发信号、失魂态再违规、非失魂报应倍率、领域切换） | 75/75 |
| 失魂真实渲染验收 | `tests/verify_acceptance.gd`（opengl3 窗口，1080p 截图 + 720p 帧率） | 17/17，exit=0；`docs/qa/screenshots_v3/soul_01_active.png`、`soul_02_cleared.png` |
| 酒糟池水体 Shader | `assets/shaders/pool_water.gdshader` + `tests/test_pool_shader.gd` | 28/28；报告 `docs/qa/pool_shader_report.md`，截图 `docs/qa/screenshots_v3/pool_*.png` |
| 高清屏幕空间文字层 | `tests/test_screen_labels.gd` + `tests/capture_label_shots.gd` | 41/41；1080p 截图 `docs/qa/screenshots_v3/labels_01..06_*.png` |
| 主场景启动 | `--headless --path xun --quit-after 180` | 无脚本报错 |
| 数据校验 | `tools/validate_data.py` | 14 表 259 行，0 错误 0 警告 |
| 渲染截图 | `docs/qa/screenshots/` | 6 张：主菜单、世界开场、纸条对话、酒糟池饮酒、系统面板规矩页、战斗场景 |
| 画质升级验证（v0.2） | `tests/test_fx.gd` / `tests/test_world_visual.gd` / `tests/test_actor_visual.gd` | 46/46、36/36（真实渲染 37/37）、77/77，全部 exit=0 |
| 视觉质检截图 | `docs/qa/screenshots_v2/`（720p、1080p 各 21 张） | 覆盖菜单/世界各景/对话/醉意/面板五页签/暂停/上香/战斗开场·命中·击杀/Boss；评审结论见 `docs/qa/visual_review.md` |
| 性能 | 1280×720 opengl3 `--disable-vsync` | 世界 idle 常态 / 失魂灰屏 / 消账后各 60.0fps（120 帧 / 2.00s，`run/max_fps=60` 锁帧成立）、战斗 idle 58–61fps（RTX 3050 Laptop） |
| QA 全链路走查（真实输入） | `tests/qa_smoke.gd`（headless + 带窗口 opengl3） | 179/179，exit=0；7 条已知问题复现（不计入 pass/fail） |
| QA 复测问题单 | [docs/qa/qa_report.md](docs/qa/qa_report.md) | QA-01～05 中优先级、QA-06/07 低优先级；验收结论：**有条件通过**（建议先修 QA-01/02/03/04/05）；无阻断/高危 |
| 原始日志 | `docs/qa/logs/` | 既有 5 个测试、主场景启动（headless/窗口）、QA 走查两种模式日志 |

![主菜单](docs/qa/screenshots/01_menu.png)
![世界开场](docs/qa/screenshots/02_world_start.png)
![战斗场景](docs/qa/screenshots/06_battle.png)
