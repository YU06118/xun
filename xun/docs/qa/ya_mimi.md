# v1.11 雅咪彩蛋模块 QA 报告

- 模块：《醺》v1.11「一只传说中的雅咪」彩蛋系统（配置 / 系统 / 交互 UI / 护盾 / 记仇一击 / 道具 / 成就 / 三语 / CREDITS / 版本元数据 / 美术）
- 工作目录：`D:\文档\游戏文件\_worktrees_xun\ya-mimi\xun`（worktree `feat/v1.11-ya-mimi`，基线 main `8fde131`）
- 探针存档：仅用 `auto` 与槽 3，跑完清理；未触碰全局旧存档、未 kill 其他 Godot 进程、未执行 git 写操作。
- 依据：《醺·v1.11 雅咪彩蛋增量同步说明》§3–§6（6.2 验收清单 197–209 行、6.3 明确不做 211–216 行）。

## 1. 口径与依据

| 项 | 依据 / 落点 |
| --- | --- |
| 刷新概率 / 周期 / 冷却 / 无保底 | 同步说明 §4.2；`data/events/ya_mimi_config.json`（`spawn_rate` 0.03、`explore_check_interval_sec` 90、`check_cooldown_sec` 60、`shield_cap` 2、`coat_pool` 6 种）；配置内无 pity/保底字段，校验已断言 |
| 存档字段 | §4.1；挂 `GameState.easter_egg.ya_mimi`：`ya_mimi_hellos` / `ya_mimi_ignores` / `ya_mimi_shields` / `ya_mimi_claimed_rewards`(Array) / `ya_mimi_start_met`(bool)，缺省 0/0/0/[]/false，坏类型容错；运行态 `ya_mimi_revenge_armed` 不往返 |
| 成就稳定 ID | §4.3；`ACH_YA_MIMI_HELLO`「哈喽，雅咪」、`ACH_YA_MIMI_IGNORE`「死也不哈喽」；旧 ID 不重排不复用 |
| 记仇公式 | §6.1；`P = min(1, floor(N/100) * 0.01)`（100→1%、200→2%、300→3%、10000→100%）；Boss 房本场最多一次；斩杀无视护盾/减伤/无敌帧/归魂符 |
| 三语键 | §5；10 个键名与简中/繁中/英文逐字对齐（见 §5 截图与校验结果） |

## 2. 改动文件清单

### 新增文件

- `data/events/ya_mimi_config.json`：雅咪彩蛋配置（无保底字段）。
- `scripts/systems/ya_mimi_system.gd`：核心系统，配置读取、状态读写、刷新/冷却/事件锁、对话结算、护盾、记仇概率公式、`forced_roll` 掷点注入；信号 `cat_spawned/cat_despawned/dialogue_opened/dialogue_closed/shield_consumed/achievement_unlocked/revenge_kill_triggered/ignore_resolved`。
- `scripts/systems/ya_mimi_cat.gd`：程序化像素 + 水墨猫，6 花色 3 表情（idle/happy/angry），`_filled_ellipse` 多边形填充。
- `scripts/systems/ya_mimi_dialogue.gd`：底部黑金面板 + 猫头像 + 显示名；仅「哈喽」「无视它」两项，不可关闭/逃跑；键鼠与手柄导航。
- `data/localization/zh_TW.csv`：新建，10 个雅咪键（表头 + 10 行）。
- `tests/test_ya_mimi.gd`：headless 协程测试，56 条断言。
- `tests/capture_ya_mimi.gd`：真实窗口探针（opengl3，1920×1080，真实 push_input 键鼠）。
- `docs/qa/screenshots_ya_mimi/`：10 张实拍截图。
- `docs/release/CREDITS.txt`：客座/设定贡献署名「鸣、兰、淮、雅」，雅 = 彩蛋 NPC 原案雅咪。
- `docs/release/release_checklist.txt`：内容落地 / 成就口径 / 工程性能 / 未改动范围四段。

### 共享文件改动点

| 文件 | 改动 |
| --- | --- |
| `scripts/autoload/game_state.gd` | 新增 `easter_egg` / `unlocked_achievements` / `misc` 字段；`to_dict`/`from_dict` 容错往返；`ya_mimi_node()` 补默认字段；成就与 misc 访问器（`unlock_achievement/has_achievement/misc_count/add_misc/consume_misc`）；`reset()` 清理 |
| `scripts/autoload/data_tables.gd` | 新增 `locale` 字段与 `t()` 回落链（当前 locale → zh_CN → fallback）；`_SUBDIRS` 补入 `legacy`（详见 §6 遗留 1） |
| `scripts/main.gd` | 信号连接；世界/读档/休整/切区/战斗入口钩子；`tick` 与靠近检测转发；记仇/无视黑屏演出层 `_black_overlay/_black_label`，1.2s / 1.5s 后回出生点 |
| `scripts/battle/battle_manager.gd` | 新增公开 `abort_battle()`（清场不计奖励/次数/门票，不发 battle_finished）；受击链路先 `notify_enemy_hit`，revenge → 中止战斗，blocked → 护盾闪光文字并跳过 `take_damage` |
| `scripts/ui/hud.gd` | `_shield_label` 护盾 0–2 指示，`refresh` 同步 `YamiSystem.shields` |
| `scripts/ui/system_panel.gd` | 成就按 `unlocked_achievements` 标记已达成；图鉴尾「其他道具」区展示大便 + 丢弃按钮 `_on_drop_misc`；修正成就勾选框 `draw` 信号 `bind` 参数顺序（详见 §6 遗留 1） |
| `scripts/ui/main_menu.gd` | 版本标签 `v1.11 雅咪彩蛋版` +「彩蛋 NPC 原案：雅」署名行 |
| `scripts/world/world_area.gd` | `get_ya_mimi_safe_points()`：出生点/土地庙/井/树/酿酒台/屋檐/道路中段取点，去重夹回边界；Boss 祠堂 `_hall_pos` 不在候选内 |
| `data/legacy/achievements.csv` | 追加 `ACH_YA_MIMI_HELLO`、`ACH_YA_MIMI_IGNORE` 两行（44 数据行） |
| `data/numbers/loot.csv` | 追加 `item_ya_mimi_poop`「一坨大便」（type=other，堆叠 99，无战斗效果） |
| `data/localization/zh_CN.csv` | 追加 10 个雅咪键 |
| `data/localization/en_US.csv` | 从主线只读复制 85 基线键，再追加 10 个雅咪键（95 数据行）；原有键未动 |
| `project.godot` | autoload 注册 `YamiSystem`（排在 WineEffects 后） |
| `README.md` | 标题版本行同步 v1.11；成就口径按 `unlocked_achievements` 集合展示 |
| `tests/validate_data.gd` | 期望与实际表对齐：zh_CN 117、成就 44、大便条目、雅咪配置键值/无保底、三语雅咪键齐全 |
| `tools/validate_data.py` | 同口径校验：成就/道具/配置/花色池/无保底/三语雅咪键 |

## 3. 6.2 验收清单逐条对照

| # | 验收条目 | 落地位置 | 证据 | 状态 |
| --- | --- | --- | --- | --- |
| 1 | 新档第一次到初始复活点必遇雅咪一次；之后不重复必遇，读档不重复播放 | `on_world_entered(fresh_game)`：fresh 且未置位才 `_spawn_cat(true)`，写 `ya_mimi_start_met=true` | headless「新档到达出生点必遇雅咪」「初遇标记已置位」「读档后同区域最多 1 只」「初遇标记不被重复置位」PASS；探针 `02`/`03` | 通过 |
| 2 | 后续刷新不绑土地庙；读档/复活/切区/休整/探索每 90s 按 3% 判定，不设保底，两次检查至少间隔 60s；同一次事件不连续弹两次 | `run_check()`：事件锁 `_check_lock` + 冷却 `_cooldown_timer` + `forced_roll` 注入；`tick` 周期 90s；`on_reload/on_rest/on_area_changed` 各触发一次检查 | headless「3% 失败路径不刷新」「事件锁防同帧连判」「3% 成功路径刷新」PASS；配置无保底字段校验 PASS | 通过 |
| 3 | 刷新从当前区域合法安全点随机抽点；不在 Boss 房与剧情强制战 | `get_ya_mimi_safe_points()` 排除 Boss 祠堂；候选含道路/林间/屋檐/土地庙等 | headless「安全点候选 ≥5 处」「安全点不含 Boss 房（祠堂）」PASS | 通过 |
| 4 | 初遇猫固定玳瑁；后续花色随机不连续重复；不在 Boss 房/强制战 | `_spawn_cat(forced_first)`：首只 `tortoiseshell`；后续从花色池剔除上一只再随机 | headless「首只固定玳瑁」「相邻两次花色不连续重复」PASS | 通过 |
| 5 | 对话框只有「哈喽」「无视它」两项，不能关闭/逃跑 | `ya_mimi_dialogue.gd`：`_buttons` 固定两项；无关闭/逃跑入口；对话中暂停玩家输入与场景交互 | headless「对话仅两项」「对话框处于打开态」PASS；探针 `03`/`08` | 通过 |
| 6 | 哈喽计数 +1；首次成就「哈喽，雅咪」；26/51 各 1 枚护盾，最多 2，读档不重复发 | `_on_choice(true)`：计数、`unlock_achievement`、里程碑发盾、`_is_claimed` 防重、上限 `shield_cap=2` | headless「哈喽计数 +1」「首次哈喽解锁成就」「26 次发 1 盾」「51 次再发 1 盾」「hello_26/51 已记录」「护盾上限 2 不回溢」PASS；探针 `04`/`05` | 通过 |
| 7 | 护盾在敌方直接命中时消耗 1 枚并完全抵消该次伤害；不挡 DOT/环境/规则杀/记仇一击 | `battle_manager._on_enemy_attack_landed`：revenge 优先 → blocked 跳过 `take_damage`；护盾只挂直接命中链路 | headless「护盾抵消一次直接命中」「抵消后护盾归零」「无护盾时不抵消」PASS；记仇斩杀无视护盾由 #12 覆盖 | 通过 |
| 8 | 选「无视它」翻脸特写 + 黑屏 + 指定配文，传送回初始复活点；背包/钱/经验/任务进度不变，无负面状态 | `_on_choice(false)` → `ignore_resolved`；Main `_on_ignore_resolved` 黑屏 1.5s 后 `_respawn_at_spawn`；不扣任何库存/经验/任务 | headless「无视计数 +1」「无视不扣经验」「无视不降等级」PASS；探针 `09` 黑屏配文、`10` 回出生点 | 通过（Demo 骨架无货币字段，见 §6 遗留 3） |
| 9 | 无视 10/30/60 各 1 个大便；100 再 1 个并解锁「死也不哈喽」；读档不重复发奖 | `_on_choice(false)` 里程碑 `ignore_10/30/60/100` 防重；100 次解锁 `ACH_YA_MIMI_IGNORE` | headless「无视 10/30/60/100 次得 1/2/3/4 个大便」「ignore_10/30/60/100 已记录」「100 次解锁成就」PASS；探针 `07` | 通过 |
| 10 | 大便在背包「其他」栏，可叠 99，无使用效果，可丢弃 | `misc` 字典堆叠上限 99；图鉴尾「其他道具」区 + 丢弃按钮；无使用/出售/交任务入口 | headless「大便堆叠上限 99」「大便可丢弃」PASS；探针 `07`（落点见 §6 遗留 2） | 通过 |
| 11 | 100 次 Boss 斩杀概率 1%，200 次 2%，300 次 3%；进 Boss 房只判一次，普通小怪不触发 | `revenge_probability(n)` 公式；`on_battle_entered` 按 Boss 配置武装；小怪房不武装 | headless「概率 100/200/300/10000 = 1%/2%/3%/100%」「无视 ≥100 进 Boss 房可被武装记仇」「普通小怪房不触发记仇」PASS | 通过 |
| 12 | 记仇触发后 Boss 第一次成功命中直接斩杀；无视护盾/减伤/无敌帧/归魂符；黑屏配文正确；回出生点不掉东西、不扣次数 | `notify_enemy_hit(true)` → `revenge`；`abort_battle()` 清场不计奖励/次数/门票；Main `_on_revenge_kill` 黑屏 1.2s 后回出生点 | headless「记仇斩杀直接触发」「斩杀后本场武装解除」PASS；黑屏配文键 `npc.ya_mimi.revenge_text` | 通过 |
| 13 | 成就总数 45；旧成就 ID/条件不变；Steamworks 数量同步 45；CREDITS 含「雅」 | 成就表追加两 ID 未重排；CREDITS 署名「雅」 | 部分达成，见 §6 遗留 4（骨架物化 44 行；Steamworks 无接入） | 部分通过 |

## 4. 测试与校验结果

| 项目 | 命令 / 入口 | 结果 |
| --- | --- | --- |
| 雅咪 headless 测试 | `& $G --headless --path . --script res://tests/test_ya_mimi.gd` | `RESULT pass=56 fail=0`，无 SCRIPT ERROR |
| 全量 headless 回归 | `pwsh -File tests/run_regression.ps1` | `RESULT pass=941 fail=0 script_error=0`（含既有全部测试与 `validate_data.gd`），基线不削弱 |
| GDScript 数据校验 | `tests/validate_data.gd` | `pass=36 fail=0` |
| Python 数据校验 | `python tools/validate_data.py` | `RESULT pass=87 fail=0`（配置键值、花色池、无保底、三语雅咪键齐全、成就/道具条目） |
| 实机探针 | `& $G --rendering-driver opengl3 --resolution 1920x1080 --path . --script res://tests/capture_ya_mimi.gd` | `PROBE RESULT pass=12 fail=0`；10 张截图；空闲 1.5s 采样 92 帧，平均 **61.3 FPS**（窗口垂直同步下未掉帧） |

### 探针自检断言（12 条）

版本号标签存在、彩蛋署名存在、新档必遇雅咪、靠近自动打开对话、对话仅两项、哈喽计数 +1、首次哈喽解锁成就、HUD 护盾指示可见、大便入其他道具、重开对话可点无视、无视触发黑屏配文、黑屏结束回出生点。

## 5. 截图清单（`docs/qa/screenshots_ya_mimi/`，1920×1080）

| 文件 | 内容 | 核对结论 |
| --- | --- | --- |
| `01_menu_version_credit.png` | 主菜单：版本标签 v1.11 雅咪彩蛋版、署名「彩蛋 NPC 原案：雅」 | 两项标签可见 |
| `02_world_cat_chase.png` | v1.15 追拍：雅咪在主角斜后方约 200 px 主动跑近（24 px 四足宠，2 帧跑动） | 实机渲染主体高 71.8–73.8 px（66–78 内）；猫与主角比例正常 |
| `03_dialogue_open.png` | 靠近触发对话：黑金底部面板、猫头像、显示名、两项按钮 | 「哈喽」「无视它」两项，不可关闭 |
| `04_after_hello_happy.png` | 选哈喽后：猫开心表情、成就解锁提示 | 表情与 toast 正常 |
| `05_hud_shield.png` | HUD 护盾指示「雅咪的护盾 1」 | 护盾 0–2 指示正常 |
| `06_panel_achievement.png` | 成就页：「哈喽，雅咪 · 已达成」勾选、「死也不哈喽 · 未达成」 | 两个新成就入镜；既有成就列表保留 |
| `07_panel_misc_poop.png` | 图鉴「其他道具（1）」：一坨大便 ×3、描述、丢弃按钮 | 堆叠/描述/丢弃入口正常 |
| `08_dialogue_ignore.png` | 重开对话准备选「无视它」 | 两项按钮正常 |
| `09_ignore_black_overlay.png` | 无视黑屏配文：「你惹到了某处神秘黑暗势力并被狠狠记仇了」 | 黑屏居中配文正常 |
| `10_world_after_ignore.png` | 黑屏结束回出生点，世界恢复正常 | 玩家已回出生点，护盾保留 |

## 6. 遗留与待确认

1. **两处骨架缺口接线（本轮顺手补，基线本就存在）**
   - `DataTables._SUBDIRS` 原未含 `legacy`，成就表整表读不到，成就页为空。已把 `legacy` 补进加载目录；回归 941/0/0 未破坏既有测试。
   - 成就页勾选框 `box.draw.connect(_draw_check.bind(is_unlocked))` 参数错位（信号无参，回调要 2 参），空表时不触发所以基线没暴露。已改为 `bind(box, is_unlocked)`。
2. **大便落点**：Demo 骨架无独立背包页签，大便落在图鉴尾「其他道具」区展示 + 丢弃。是否符合预期，待策划确认；若后续做背包页签需同步迁移入口。
3. **货币字段**：Demo 骨架 `GameState` 无 money/coin 字段，headless「无视不扣钱」断言改为核对经验/等级不变；无视不扣背包由 misc 字典不变覆盖。
4. **成就总数口径**：计划书目标 45（主线/系统 44 + 夜渡留影隐藏 1）。骨架 `achievements.csv` 实际物化 44 行（旧 42 + 新增 2），「四人同归」「夜渡留影」等隐藏成就未在骨架物化，本轮未臆造补齐。「醉梦一场」（解锁全部成就）条件已覆盖新增两个成就。
5. **Steamworks 数量同步**：Demo 骨架无 Steamworks 接入，本轮未配 45 个 Steam 成就；待接入平台 SDK 时同步。
6. **本地化处置**
   - `en_US.csv`：主线只读复制 85 基线键，追加 10 雅咪键；原有键未覆盖、未另起炉灶。
   - `zh_TW.csv`：新建，仅含 10 雅咪键；其余简中键未翻译。
   - `ja_JP.csv`：本轮未复制、未改动（雅咪日文不在本次要求），本 worktree 不存在该文件。
   - 现有 107 条中文键本轮未翻译，运行时 `t()` 回落 zh_CN。
   - 主线 `tools/check_localization.py` 与 `docs/localization/*` 属 EXT-02，本 worktree 未复制；其期望三语全量键对齐与本 worktree 实际表不符。本 worktree 校验口径：只校验 10 个雅咪键在简中/繁中/英文三表齐全，不要求全量键对齐。
7. **探针存档清理**：跑完已清 `auto` 与槽 3；未写其他槽位、未动全局旧存档。

## 7. v1.15 雅咪彩蛋猫体型与主动跟随调整（方案 A）

- 分支 / 基线：`feat/ya-mimi-pet` @ `34bd0b3`（`feat/v115-integration`）
- 依据：`《醺·雅咪彩蛋猫体型与主动跟随调整方案》`（v0.1，采用推荐方案 A）

### 7.1 改动

| 文件 | 改动 |
| --- | --- |
| `scripts/systems/ya_mimi_cat.gd` | 新增 `portrait_mode`；世界模式重画约 24 px 高四足宠（含尾 32 px 宽、14×4 贴地阴影、2 帧 9 fps 跑动、按 `velocity.x` 翻转 `scale.x`、顶撞 1.08→0.94→1.0、瞬移墨雾）；`portrait_mode=true` 保留原坐姿大头三表情 |
| `scripts/systems/ya_mimi_system.gd` | 撤掉 `TRIGGER_RADIUS=110` / `update_proximity()`，改 `update_chase(player, delta)` 状态机 SPAWN(0.35s)→CHASE→BUMP(0.15s)→DIALOGUE→LINGER/DESPAWN；`CONTACT_RADIUS=24`、远/中/近 260/180/90 px/s、超 420 px 或卡住 1.2s（位移 <8 px）瞬移主角身后 36 px、冷却 3s；`_spawn_cat` 重置朝向与计时；对话/世界非激活/无视流程停止移动 |
| `scripts/main.gd` | 只把 `YamiSystem.update_proximity(_current_player())` 改为 `YamiSystem.update_chase(_current_player(), delta)` |
| `scripts/systems/ya_mimi_dialogue.gd` | 创建 `_portrait` 时设 `portrait_mode=true`，`scale` 保持 1.5，120×120 头像区不变 |
| `tests/test_ya_mimi.gd` | 原 56 条全部保留；新增追逐/体型/头像/100 px 不触发/24 px 顶撞 0.15s 开对话/停步/三段速度/瞬移/冷却/卡住/非激活停止/切区收起/无碰撞层断言，共 84 条 |
| `tests/capture_ya_mimi.gd` | 版本号核对接 v1.14；探针改为 100 px 不触发 → 200 px 放猫等其跑来拍 `02_world_cat_chase` → 60 px 等猫撞上开对话拍 `03_dialogue_open`；新增双帧差异像素主体高度实测；沿用 `docs/qa/screenshots_ya_mimi/` |
| `docs/qa/screenshots_ya_mimi/` | 删除旧 `02_world_cat_idle.png`；新增 `02_world_cat_chase.png`；其余 9 张按 1920×1080 重拍 |
| `tools/validate_data.py` | 同步集成基线：`monsters.csv` 末尾 `height_mode/body_height`、`skills.csv` 末尾 `height_tag/air_cast`、`boss_b7h_mech.csv` 契约、b7h 定稿口径（淮/第 7 章 sub/100-66-33/zuixianniang/R7-04/loot 与三围待填） |

未改：`data/events/ya_mimi_config.json`、刷新概率 3% / 90s 检查 / 60s 冷却 / 无保底、护盾 26/51、无视奖励与黑屏演出、记仇一击、成就、对话两项及头像美术与 1.5 倍缩放。

### 7.2 验证结果

| 项目 | 结果 |
| --- | --- |
| `tests/test_ya_mimi.gd`（headless） | `RESULT pass=84 fail=0` |
| `tests/capture_ya_mimi.gd`（opengl3，1920×1080 实机） | `PROBE RESULT pass=16 fail=0`；10 张截图；空闲 1.5s 采样 92 帧，平均 61.3 FPS |
| 实机体型实测 | 双帧差异像素法：脚底基线到耳尖 **71.8–73.8 px**（相机 zoom=3.00；含跑动 1 px 起伏相位），在 66–78 px 验收范围内；截图核对猫明显低于主角（约主角高度 38%） |
| 100 px 不触发 | 探针与 headless 均断言：相距 100 px 调用 `update_chase` 保持 CHASE、不开对话 |
| 24 px 顶撞开对话 | 探针：猫从 60 px 外追近至 24 px 接触圈，0.15 秒 BUMP 后自动 `open_dialogue()`；headless 断言 BUMP 期间停步且对话未开，前摇跑完才打开 |
| 全量回归 | `pwsh -File tests/run_regression.ps1`：`RESULT pass=3362 fail=0 script_error=0`（40 个脚本全绿，含 `test_b7/test_b8` 连续 4 次复跑稳定） |
| Python 数据校验 | `python tools/validate_data.py`：`RESULT pass=177 fail=0` |

### 7.3 说明与待确认

- 方案 A 按「远 >160 / 中 48–160 / 近 <48」分段速度；边界处 48 归中速、160 归中速。
- 猫不加入物理碰撞层、无子碰撞节点，不推人/不挡路/不造成伤害；卡住判定保留 1.2s 兜底（当前无物理阻挡，正常追逐不会触发，靠超 420 px 瞬移兜底）。
- 切区兜底：`main.gd` 按方案只改 `update_chase` 调用点，未新增其他 YamiSystem 钩子；`update_chase` 内部对比刷新区域 `_spawn_area_id` 与当前 `world.get_area_id()`，切区后按原口径自动收起猫并关闭对话，避免在 `switch_area` 后跨区追逐/误弹对话（修复了测试里 `test_b7`/`test_b8` 偶发被猫抢打断的问题）。
- `tools/validate_data.py` 原基线未同步高度分层列与 b7h 定稿口径（3 条失败），本次一并同步；`boss_b7h_mech.csv` 加入契约与重复首列豁免。
- 刷新点逻辑完全沿用 `get_ya_mimi_safe_points()` 与原 3% 抽点，未改配置与概率；如果安全点恰好抽到玩家出生点，猫会经过 0.35s 显形缓冲后走近顶撞开对话（属主动跟随预期）。
- 战后/对话后流程保持原口径：哈喽后开心停留 2 秒再消失；无视后翻脸并交回原黑屏流程；头像仍为原大头坐姿三表情。
