# 《醺》v1.3 规则基线迁移 QA 报告

> 工程：`D:\文档\游戏文件\游戏骨架\xun`（Godot 4.8，像素 + 水墨 HD-2D）
> 基线分支：`feat/v1.3-rules-baseline`，基线提交 `71bd026`
> 权威依据：任务书《醺》全量开发任务书（v1.3 立项版）、`docs/reference/立项版v1.3_全文.txt`、盘点报告 `docs/plan/migration_v13_inventory.md`
> 参考库：`xun_v13`（冻结只读，未改动）
> 报告日期：2026-12-21（第四轮：交叉验证 P1/P2 整改后复跑）

## 0. 结论先行

本轮按独立交叉验证报告「有条件通过」结论，整改 4 条 P1 + 7 条 P2（5 条已清理/已修，P2-⑤⑦ 登记为遗留观察），复跑全部门禁。

**门禁状态：**

- headless 回归 **`RESULT pass=257 fail=0 script_error=0`**（7 个 `test_*.gd` 共 234 条断言 + 数据校验 23）；Python 数据校验 **72/0**、GDScript **23/0**，保持通过。
- 真实窗口（opengl3，1920×1080）全流程探针 **22/0、0 SCRIPT ERROR**：菜单→世界移动/交互→对话→快捷栏饮酒（报应入账 + HUD 红边刷新）→遭遇战→胜利结算→任务接取/追踪/完成/领奖/自动接支线→面板五页签→暂停槽 0 往返校验→旧 v1.10 档拒绝，全部走通。
- 10 张截图逐张 Read 核对：无缺贴图、无叠压、无报错浮层、无灰黑控件退化，文字清晰；成就页 0/0 为空数据遗留，非渲染缺陷。
- **遗留**：世界对话/NPC/纸条/任务目标/掉落/商店/酒槽玩法仍是旧骨架；E1–E6、GhostManager（M3b）、行当戏份、酿酒闭环未实装；客座/克制职业数值、Boss 绝对血量留后续模块核。详见第 9 节。

## 1. 环境与工具链

- Godot：`D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe`（v4.8 stable，已核对）。
- 每步执行前设置：`$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'`。
- 工程配置：`run/max_fps=60`，`viewport 1920×1080`，stretch `canvas_items` / `expand`。
- Python：`tools/validate_data.py` 直接运行。
- 真实窗口渲染：`--rendering-driver opengl3 --resolution 1920x1080`，设备 NVIDIA RTX 3050 Laptop，OpenGL 3.3 Compatibility。

## 2. 改动 / 新增 / 移动文件清单

### 2.1 数据层（前两轮，已保留）

`data/` 下 24 个 CSV（numbers/rules/story/localization/generated），每个写回 `importer="keep"` 的 `.csv.import`；旧 6 张素材表 areas/achievements/dialogues/notes/npcs/penalties 移入 `data/legacy/` 归档保留、不入运行期直读。

### 2.2 核心脚本（前两轮，已保留）

`data_tables.gd / game_state.gd / save_manager.gd / rule_manager.gd / quest_manager.gd / wine_effects.gd / realm_system.gd / stats_system.gd`；autoload 顺序 DataTables → GameState → RuleManager → QuestManager → SaveManager → AudioManager → WineEffects。

### 2.3 本轮改动

| 文件 | 本轮改动 |
|---|---|
| `scripts/world/world_area.gd` | 遭遇战敌人 id 由旧 `m1_scarecrow` 换成 v13 `m1_1` |
| `scripts/ui/pause_menu.gd` | 空槽判定旧调用 `has_save(字符串)` 改为兼容接口 `has_save_named(字符串)`，修复暂停菜单打开时的类型转换 SCRIPT ERROR |
| `scripts/player/player.gd` | `_on_state_changed` 签名补可选参数，匹配 `hp_changed(hp,max_hp)` 两参信号，消除受击/回血时的信号报错 |
| `scripts/autoload/game_state.gd` | 删除无调用点的旧垫片：hero 字典镜像、intoxication 镜像、stats 字典、burn_next_stacks、两个旧信号、`add_intoxication/set_intoxication/intoxication_bonuses/tier_allows_combo/intoxication_tier_id/intoxication_tier()/get_flag/gain_exp/add_currency/add_item`、`_sync_hero`；白喝统计改写 `flags.wasted_drinks`；保留槽位/标记/隐藏可见性仍在用的方法（见 5.2） |
| `scripts/systems/wine_effects.gd` | 删除无表现层调用的静态包装：`attack_pct/speed_pct/crit_pct/dodge_pct/cooldown_mult_compat/has_buff/thunder_bonus_vs/ghost_slayer_bonus_vs/take_burn_next_stacks/active_buffs/_enemy_has_tag`；保留 `apply_wine_compat`（主路径仍调） |
| `tests/test_rule_book.gd` | 新增：规则收录/重复收录/未知规则、标注合法值与拒绝、事件入账与条件匹配、不可执行规则跳过、未收录不记账、祟醒中不叠暗记、未知条件记 unresolved、暗记倒计时/到期结算/土地庙消账、快照往返，34 断言 |
| `tests/test_save_load.gd` | 新增：槽位往返字段一致、空槽/坏档/空文件/旧 v1.10 档拒绝、版本号识别、非法槽位、旧字符串接口、GameState 容错读取，32 断言 |
| `tests/test_wine_effects.gd` | 新增：十种酒效果分类、回复/临时 buff/灼烧待触发与消耗/解毒/冷却倍率/特攻标签/清醉、上品 ×1.10、酒引登记、buff 到期、快照往返、未知酒拒绝，42 断言 |
| `tests/test_intox_stats.gd` | 新增：五档阈值、档位攻击/暴击/移速/隐藏可见、酒量系数、属性 15 项与面板汇总、属性点发放、经验入池、暴击上限，36 断言 |
| `tests/test_battle_exp.gd` | 新增：怪物表数值/掉落映射、遭遇战经验合计、胜利回执字段、失败经验为 0、失败回落生命公式、经验入池、精英怪物、任务事件入账不崩，28 断言 |
| `tests/bench_60fps.gd` | 改为：空闲锁 60fps 采样 ≥120 帧（p95≈16.67ms）；禁 vsync、不限帧后世界/战斗各采样 2 秒；怪物 id 换 v13 `m1_1` |
| `tests/probe_real_window.gd` | 扩为全流程状态机：菜单→开始→WASD 移动→走近按 F 对话→背包酒饮酒→遭遇战（普攻/技能/闪避）→胜利结算→面板五页签→暂停槽 0 往返→旧档拒绝→酿酒入口确认；分步 dump 读数并截图 |

### 2.4 第四轮整改（交叉验证 P1/P2）

| 编号 | 改动 |
|---|---|
| P1-① | `main.gd` 任务常量 `q1_01/q1_02` → `q1_main/q2_side`；完成回调查表列 `quest_id` → `id`；任务面板/HUD 改读 v13 `get_active/get_all/get_tracker_text`，删除旧镜像 `active_quests/tracked_quest_id/track/get_tracked_quest`；新增 `tests/test_quest_flow.gd` 覆盖接取→追踪→逐步完成→领奖→自动接支线→存档往返 |
| P1-② | 快捷栏结算 `_settle_slot_drink` 补报应入账；酒池/快捷栏两条路径统一收口到 `_report_wine_violation()`，调 `RuleManager.report_violation(R1-03)` |
| P1-③ | 删除旧兼容信号 `retribution_triggered/retribution_cleared`；main/HUD/面板改连 v13 `mark_added/marks_cleared/penalty_burst`；处理器签名与信号参数对齐；探针断言暗记入账后角标可见（红边刷新） |
| P1-④ | 经验口径核对：toast `result.exp` 为本局原始获得经验，状态 `exp` 为本级剩余经验（升级消耗后结转），非 bug；属性页标签「经验」改「本级经验」，QA 写明口径 |
| P2-① | 旧 v1.10 schema 校验器 `tools/validate_data.gd` 迁入 `tests/legacy/validate_data_v110_schema.gd`；回归入口不变（`tests/validate_data.gd`） |
| P2-② | `classes.csv/skills.csv` 客座文案「清明」残留按 v1.3 口径改为火粮/炉火/纸命资源；E1/E2 数值 deferred，不新增玩法 |
| P2-③ | 清理旧注释/键名/死分支：`raw_intoxication`→`raw_intox`、player.gd「失魂 1.2」注释、面板旧信号名注释、HUD 已死失魂持续态分支与兜底文案、RuleManager 无调用的 `get_active_penalty_id/name` |
| P2-④ | 规矩页标题改走 `zh_CN.csv` 键 `rulebook.rules_summary`，区分「共 N 条 / 已收录 M 条」；`tests/validate_data.gd` 期望行数同步 84→85 |
| P2-⑥ | 含已删垫片写法的旧冒烟/截图脚本 `qa_smoke/run_smoke/verify_acceptance/capture_m3_02_interrupt/capture_m3_02_slots/capture_m3_03_filter` 迁入 `tests/legacy/`，不进回归 |

### 2.5 未改动

旧美术、Shader、UI 主题、场景 `.tscn`、painter 脚本、烘焙背景、暗角/颗粒/醉意滤镜、字体策略（运行时系统字体，未新增打包字体与音频）均未改动。

## 3. 口径决策与依据

| 项 | 决策 | 依据 |
|---|---|---|
| 旧 v1.10 存档 | 版本号 ≠2 读空字典，不崩、不静默覆盖；已实测拒绝不崩 | 盘点 §5；任务书存档口径 |
| 序列化结构 | 单层 GameState；信封 `{version:2, state:{...}}`；槽位 int 0–5 | 盘点 §5.2；v13 `save_manager.gd` |
| 属性项数 | 全 15 项（7 基础 + 4 进阶 + 4 特色，含霸体）；面板文案「14+1」沿用 | 已定口径；`attrs.csv` 15 行校验通过 |
| 客座/克制职业数值 | 本次不涉及，沿用旧 Demo 现值，E 模块再按设定稿核 | 已定口径 |
| 旧素材表 | 移 `data/legacy/`，不删、不入运行期 | 盘点 §2.2；已定口径 |
| 报应是否涨格 | 按 v13 现状口径保留（M5 遗留，本切片不拍板） | 盘点 §4.2；任务书 M5 遗留 |
| 音频/字体 | 保持现状，不新增 | 已定口径 |
| 酒 ID / effect_type | 换新 v13 枚举；未知酒/旧枚举在 `wine_effects.gd` 内拒绝 | 盘点 §3.2/3.3；v13 `wines.csv` |

## 4. 数据校验结果

### 4.1 Python（`tools/validate_data.py`）

```
RESULT pass=72 fail=0
```

覆盖：realms 7、monsters 40、bosses 10、wines 10、skills 88、classes 8、talents 10、fire_phases 4、fire_strikes 4、loot 29、shop 12、starting_inventory 11、attrs 15、stats_rules 11、brewing 3+10、rules 41、ghosts 8、quests 3、zh_CN 85；以及八区分布、自酿三酒/材料/天数、规则原文 ≤22 字、真伪分布、伪造规则 G.5-F、隐藏条文 8 条、enforceable 口径等专项。

### 4.2 GDScript（`tests/validate_data.gd`）

```
RESULT pass=23 fail=0
```

行数核对：realms 7、monsters 40、bosses 10、wines 10、classes 8、talents 10、skills ≥88、faces ≥9、fire_phases 4、fire_strikes 4、rules 41、ghosts 8、quests 3、zh_CN 85、brewing 3/10、starting_inventory 11、attrs 15、stats_rules 11；名称/原文/忌讳/压祟句/酒名效果非空。

双校验 **0 错 0 警**。

## 5. 核心逻辑迁移状态

### 5.1 已对齐 v13 口径

- GameState：扁平字段 `hp/mp/max_hp/max_mp/attack/defense/speed/crit_rate/intox/poison_stacks/in_battle/level/exp/realm/wines/wine_slots/wine_buffs/flags/attrs/...`；`to_dict/from_dict` 容错；信号 `hp_changed/mp_changed/intox_changed/state_changed/...`。
- SaveManager：`save/load/has_save/clear_slot/list_slots/auto_save/auto_load`；版本信封；旧档/坏档/空文件读空字典不抛异常；`load_version(slot)` 供探针识别拒绝。
- RuleManager：`collect_rule/set_note/get_rule/is_collected/on_event/get_marks/tick/trigger_due/clear_marks_at_shrine/get_unresolved/to_dict/from_dict`。
- QuestManager：`start_quest/is_active/get_step/is_completed/complete_step/get_active/get_all/get_tracker_text/claim_reward/quest_type/to_dict/from_dict`。
- WineEffects：新 `effect_type` 枚举、ctx（premium/attacker_atk）、酒引、上品、烧敌人池、冷却倍率、待触发灼烧与镜像存档。
- RealmSystem / StatsSystem：随 game_state 实例化，数值口径按 v13 `stats_rules/attrs/realms`。

### 5.2 临时兼容垫片（保留项逐条列调用点与删除条件）

下表为**仍被表现层调用、本轮保留**的垫片。删除前必须先把对应调用点迁到 v13 接口。

**GameState（`scripts/autoload/game_state.gd`）**

| 保留垫片 | 调用点 | 删除条件 |
|---|---|---|
| `set_flag(k,v)` | `world_area.gd:1442`（土地庙写 `shrine_pos`） | 场景交互标记改存专用 flags 键或 v13 场景状态层后移除 |
| `slot_wine_id/slot_count/slot_cooldown/set_slot_cooldown/consume_slot` | `main.gd:304/308/311/368/456`；`hud.gd:1198/1211`（快捷酒槽 + HUD 槽位状态） | 饮酒流程与酒槽 HUD 直接读写 `wine_slots/wines/flags`，不再经槽位垫片后移除 |
| `bump_wasted_drink()` | `main.gd:391`（白喝计数） | 白喝统计并入 v13 任务/统计层后移除 |
| `is_hidden_visible(obj,tier)` | `world_area.gd:578/585/1309`（隐藏物可见性） | 直接调 `can_see_hidden(level)` 后移除 |

**RuleManager（`scripts/autoload/rule_manager.gd`）**

| 保留垫片 | 调用点 | 删除条件 |
|---|---|---|
| `has_retribution()` | `atmosphere.gd:266`、`system_panel.gd:904`、`hud.gd:1330` | 报应红边展示改读 `get_marks()`/v13 惩罚状态后移除 |
| `has_active_penalty()` | `atmosphere.gd:268`（失魂态占位，恒 false） | GhostManager/M3b 惩罚状态落地后移除 |
| `get_damage_taken_multiplier()` | `player.gd:449`（恒 1.0） | 确认报应受伤倍率不再做倍率后移除 |
| `report_violation(rule_id)` | `main.gd:293`（酒池/快捷栏两条饮酒路径收口） | 违规入账改走 `on_event(event,ctx)` 后移除 |

已删：旧兼容信号 `retribution_triggered/retribution_cleared`；无表现层调用的 `get_active_penalty_id/get_active_penalty_name`；`enter_domain/leave_domain/get_rule_row/clear_retribution_at_shrine` 旧域垫片。

**QuestManager（`scripts/autoload/quest_manager.gd`）**

| 保留垫片 | 调用点 | 删除条件 |
|---|---|---|
| `accept(id)` | `main.gd:167/548`、`world_area.gd:1437` | 任务接取全部改走 `start_quest` 后移除 |
| `report_event(event,amount)` | `main.gd:282/457`、`battle_manager.gd:791`、`world_area.gd:306/1415/1434` | 任务事件按 v13 `steps/objectives` 推进后移除 |

已删：旧镜像 `active_quests/tracked_quest_id` 与方法 `track/get_tracked_quest`；面板/HUD 直接读 `get_active/get_all/get_tracker_text`。

**WineEffects（`scripts/systems/wine_effects.gd`）**

| 保留垫片 | 调用点 | 删除条件 |
|---|---|---|
| `apply_wine_compat(wine_id,player,quality)` 静态包装 | `main.gd:271/444` | 饮酒结算直接调 `apply_wine(wine_id,ctx)`、回执结构对齐后移除 |

### 5.3 本轮已删除的垫片（无表现层调用点）

- GameState：`hero` 字典镜像、`intoxication` 镜像变量、`stats` 字典、`burn_next_stacks`、信号 `hero_profile_changed/stat_changed`；方法 `add_intoxication/set_intoxication/intoxication_bonuses/tier_allows_combo/intoxication_tier_id/intoxication_tier()/get_flag/gain_exp/add_currency/add_item`、`_sync_hero`。
- WineEffects：静态包装 `attack_pct/speed_pct/crit_pct/dodge_pct/cooldown_mult_compat/has_buff/thunder_bonus_vs/ghost_slayer_bonus_vs/take_burn_next_stacks/active_buffs` 与私有 `_enemy_has_tag`。
- RuleManager：旧兼容信号 `retribution_triggered/retribution_cleared`；无调用的 `get_active_penalty_id/get_active_penalty_name`；旧域垫片 `enter_domain/leave_domain/get_rule_row/clear_retribution_at_shrine`。
- QuestManager：旧镜像 `active_quests/tracked_quest_id` 与方法 `track/get_tracked_quest`；面板旧卡片 `_add_quest_card/_on_track_pressed`。

## 6. 表现层接线状态

### 6.1 已完成

- 旧 `GameState.hero` 字典引用：表现层脚本内 **0 处**。
- HP/MP/醉意/等级/攻击/防御/速度/暴击/闪避读数与回写，已切到 GameState 扁平字段。
- 敌人池、怪物/酒/规则/任务/图鉴数据表查询，已切到 v13 列名与键 `id`。
- 表现层信号连接已对齐 v13 信号名；缺失信号调用均加 `has_method/has_signal` 守卫，不抛脚本错误。
- 遭遇战敌人 id、暂停空槽判定、玩家状态信号参数三处实测报错已修复。

### 6.2 仍存在的旧骨架 / 待迁调用点

- **世界内容数据源**：areas/npcs/notes/dialogues 旧表已归档 legacy，`world_area.gd` 查表为空走默认布局（启动 3 条 WARNING，非报错）；v13 `story/quests`、对话/NPC/纸条内容尚未接入世界。
- **战斗契约**：敌人掉落仅记 `materials/flags.kills`；浮生钱 `flags.money` 尚未接商店/结算展示；`loot_id/shop` 未接入战斗奖励；Boss 绝对血量 v13 表未给，按区域默认（遗留口径）。
- **任务面板**：追踪/进行中/已完成已切 v13 `get_active/get_all/get_tracker_text`；任务目标步数读 `steps_list`。任务事件→步骤自动推进仍走旧 `report_event` 记账，步骤达成判定归后续任务模块。
- **规则面板**：逐规则标注（未验证/存疑/照做/划掉）`set_mark` v13 未持久化，当前跳过；规则卡片按收录态展示。
- **酒槽/酒量**：快捷槽仍走 GameState 槽位垫片；逐酒冷却字段 v13 表未给，默认 0。
- **角色档案**：姓名/性别/出身/流派 v13 无字段，面板姓名固定「逐火者」，其余显示「—」；待角色创建模块（M4-2/E）补。

### 6.3 旧机制残留检索结果

全库脚本检索 `留影/酿灯/借影/影差/haunt/夜渡/wine_crude/dead_drunk/retribution_started/retribution_triggered/retribution_cleared/rule_violated/ability_unlocked/system_affinity/active_rule_domain/get_journal_entries/rule_annotation_changed/P1_haunt/active_quests/tracked_quest_id/get_active_penalty_id/raw_intoxication/清明`：旧枚举/信号/方法/键名/文案在表现层已清除；旧失魂灰屏/夜渡留影/留影巷酿灯/醺客影差借影无对应调用残留（属美术/剧情模块，未在本切片脚本内实现）。rules.csv 内 v13 惩罚 id 为 `P1_hunpo`（非旧 `P1_haunt`），属新数据，未误删。

## 7. 测试与回归

### 7.1 本轮实测（`pwsh -File tests/run_regression.ps1`）

```
[PASS] test_battle_exp.gd    pass=28 fail=0 script_err=0
[PASS] test_intox_stats.gd   pass=36 fail=0 script_err=0
[PASS] test_quest_flow.gd    pass=39 fail=0 script_err=0
[PASS] test_rule_book.gd     pass=34 fail=0 script_err=0
[PASS] test_save_load.gd     pass=32 fail=0 script_err=0
[PASS] test_state_core.gd    pass=23 fail=0 script_err=0
[PASS] test_wine_effects.gd  pass=42 fail=0 script_err=0
[PASS] validate_data.gd      pass=23 fail=0 script_err=0
RESULT pass=257 fail=0 script_error=0
```

7 个 `test_*.gd` 合计 **234 条断言**，0 SCRIPT ERROR。覆盖对照：

| 测试文件 | 断言 | 覆盖口径 |
|---|---|---|
| `test_state_core.gd` | 23 | 核心循环状态：数据表、扁平字段、受伤/回血/醉意档位、经验、存档往返容错、规则收录、酒效 |
| `test_rule_book.gd` | 34 | 规则簿登记/重复/未知、标注合法值与拒绝、违规叠暗记、条件匹配、不可执行跳过、祟醒中不判违规、到期结算、土地庙消账、快照往返 |
| `test_save_load.gd` | 32 | 存读档往返字段一致、坏档/空文件/旧 v1.10 档拒绝、版本号、非法槽位、旧字符串接口、类型错容错 |
| `test_wine_effects.gd` | 42 | 十种酒效果、回复/临时 buff/灼烧/解毒/冷却倍率/特攻标签/清醉、上品倍率、酒引、buff 到期、快照往返、未知酒拒绝 |
| `test_intox_stats.gd` | 36 | 醉意五档、攻击/暴击/移速/隐藏可见、酒量系数、属性 15 项与面板汇总、属性点、经验入池、暴击上限 |
| `test_battle_exp.gd` | 28 | 怪物表数值/掉落映射、遭遇战经验合计、胜利回执、失败经验为 0、失败回落公式、经验入池、精英怪、任务事件入账 |
| `test_quest_flow.gd` | 39 | 任务表 id 口径（旧 q1_01/q1_02 已移除）、接取→追踪→逐步完成→完成信号→领奖入账→自动接支线→重复接取/跳步拒绝→存档往返；R1-03 饮酒违规收录、叠暗记（P1_hunpo/due 180）、`mark_added` 信号、土地庙消账 |

### 7.2 归档与不扫描脚本

- 归档于 `tests/legacy/`：13 个旧耦合 `test_*.gd` + 旧 schema 校验器 `validate_data_v110_schema.gd` + 含已删垫片写法的旧冒烟/截图脚本 `qa_smoke/run_smoke/verify_acceptance/capture_m3_02_interrupt/capture_m3_02_slots/capture_m3_03_filter`，耦合旧 hero 字典/旧 WineEffects 枚举/旧报应接口，未随本轮迁移、不进回归。
- 顶层 `capture_label_shots/capture_m3_01_wine/capture_pool_shot/capture_shots/capture_visual_shots/bench_60fps/probe_real_window` 不被 `test_*.gd` 模式扫描；其中少量旧写法待视觉工具按新状态适配后再纳入。

## 8. 实机探针 / 截图 / fps

### 8.1 全流程探针输出摘录（`probe_real_window.gd`，真实 push_input 键鼠）

| 步骤 | 读数 / 结果 |
|---|---|
| 主菜单 | `state=0`，hp=3000/3000 mp=100/100 atk=120 def=40 spd=220 crit=0.050 intox=0 tier=0 level=1 realm=一酌；wines={zhuojiu:3, qingmeiniang:2, gaoliangshao:2, shaodaozi:1}；RULE collected=0 marks=0；QUEST active=0 all=0；FX buffs={} pending_burn=0 |
| 进入大世界 | `state=1`；新游戏接取 `q1_main`，追踪文本「初入荒村（0/4）」，active=1 all=1 |
| WASD 移动 | 位置 `(700.0,1100.0) → (806.3,1100.0)`，移动=true |
| 对话 | 走近 NPC 按 F，`state=3`；陈老栓对话 1/2；空格推进后回到世界 `state=1` |
| 快捷栏饮酒 | 浊酒 `3 → 2`，醉意 `0.0 → 12.0`；`RULE collected=1 marks=1`，暗记 R1-03 / P1_hunpo / due 180.0；HUD 报应角标可见（红边刷新）；flags 记 `wine_drunk/wines_drunk` |
| 遭遇战 | 进入 `state=2`，3×`m1_1`；真实按下普攻（左键）/技能 Q/闪避空格（标记 attack/skill/dodge=true） |
| 胜利结算 | 回到世界 `state=1`；`hp=4875/4875 atk=195 def=62 level=4 exp=50`；flags `kills=3 battle_won=1`；探针收尾经敌人真实 `take_damage` 死亡信号走结算 |
| 任务完成/领奖 | 走完 q1_main 四步→完成→领奖浮生钱 +50、线索「糟魂酿线索」入账；自动接取 `q2_side`，追踪文本刷新「阿寿捉迷藏（0/4）」，active=1 all=2 |
| 系统面板 | `state=4`，五页签逐个切换截图；任务页签追踪条目与进行中列表非空 |
| 暂停存读档 | `state=5`；槽 0 写入 hp=1800.0 mp=66.0 marker=777，读回 `hp=1800.0 mp=66.0 level=4 exp=50 marker=777`，字段一致 |
| 旧 v1.10 档 | 写入 `version=1` 信封，`load_version=1`，`load(2)` 返回空字典，未崩、未静默覆盖 |
| 酿酒入口 | 世界交互物 `note×4 / npc×5 / shrine / wine / encounter×3`，**无酿酒台交互节点**；仅数据层 `brewing_recipes/brewing_config` 就位，酿酒闭环归后续模块 |

探针汇总：`PROBE RESULT pass=22 fail=0`，0 SCRIPT ERROR（启动 3 条 WARNING 为 legacy 世界数据缺省，非报错）。

### 8.2 截图核对（`docs/qa/screenshots_v13_baseline/`，1920×1080）

| 文件 | 核对结论 |
|---|---|
| `main_menu.png` | 标题「醺」与酒醉印章、月夜葫芦、村落、水面涟漪、三按钮、底部操作提示、右侧竖排标语正常；无缺贴图/叠压/报错/退化，文字清晰 |
| `world_hud.png` | 含 HUD：左上 Lv.1 逐火者 气血 3000/3000、灵力 100/100；右上任务追踪「初入荒村（0/4）」；左下醉意清醒 0/100 + 四酒槽；NPC 陈老栓、灯笼、村口告示、操作提示齐全；无缺贴图/叠压/退化，文字清晰 |
| `battle.png` | 3 只田埂假人、玩家左侧、毒罐与场地木纹/水洼；酒提示「饮下【浊酒】回复 25% 生命」；报应红边条在；无缺贴图/叠压/退化，文字清晰 |
| `dialogue.png` | 陈老栓 1/2「外乡人？你来得正好」，自动/跳过按钮，提示「左键/空格/F 继续」；无叠压/退化，文字清晰 |
| `panel_tab_0.png` | 属性境界：五页签选中，逐火者 Lv.4 4875/4875、**本级经验 50**，15 项属性、可用属性点 25、浮生钱 50，醉意档位条；无叠压/退化 |
| `panel_tab_1.png` | 任务页签：当前追踪「阿寿捉迷藏（0/4）」；进行中支线四步 0/4；已完成「初入荒村」✓；任务链路已接，非空数据遗留 |
| `panel_tab_2.png` | 成就页签可打开；「成就 0/0，暂无成就数据」（成就表未接，旧骨架遗留） |
| `panel_tab_3.png` | 图鉴页签：怪物图鉴（40），6 条条目含名称/普通/等级/描述/精英弱点；无缺贴图/叠压，文字清晰 |
| `panel_tab_4.png` | 规矩页签：标题「共 41 条 · 已收录 1 条」；R1-01/02/03 卡片四标注按钮、违反记录 0；无叠压/退化 |
| `pause.png` | 暂停：继续游戏/回到标题/退出游戏，5 个手动槽空槽（存/读），醉意滤镜 100%，第 1 章 Lv.4·50 文；无灰黑退化控件 |

### 8.3 fps / bench（`bench_60fps.gd`，真实窗口）

| 段 | 配置 | 帧数 | 时长 | 平均 fps | p95 帧时 | 最大帧时 |
|---|---|---|---|---|---|---|
| 大世界空闲 | vsync 开，`max_fps=60` | 150 | 2.50s | 60.0 | 16.73 ms | 16.94 ms |
| 大世界 bench | vsync 关，不限帧 | 274 | 2.00s | 136.9 | 10.09 ms | 11.28 ms |
| 遭遇战 bench | vsync 关，不限帧，3×m1_1 + 3 层灼烧 | 240 | 2.00s | 119.8 | 9.26 ms | 11.55 ms |

空闲段样本 150 ≥120，p95 16.73ms ≈16.67ms；`RESULT idle_ok=true`。

## 9. 遗留与已知缺口

1. **世界/战斗/任务内容未对齐**：对话/NPC/纸条/任务目标/掉落/商店/酒槽玩法仍是旧骨架；v13 `enemy_tags/loot/shop/quests/story` 未全量接入。
2. **未实装模块**：E1–E6 机制、M4 之后内容、GhostManager（M3b）、行当戏份/入戏/复苏度、酿酒闭环（配方/材料/天数/加热）本切片仅就位脚本与数据，玩法未通。
3. **数据口径待核**：客座/克制职业技能数值沿用旧 Demo，E 模块再按设定稿核；报应是否涨格留 M5 拍板；Boss 血量按区域默认，待 v13 数值表补。
4. **未扫描脚本待适配**：已含已删垫片写法的旧冒烟/截图脚本迁入 `tests/legacy/`；顶层剩余 `capture_label_shots/capture_m3_01_wine/capture_pool_shot/capture_shots/capture_visual_shots` 仍待按新状态适配（其中 `capture_visual_shots.gd` 仍读旧 key `intoxication`），未纳入回归。
5. **规则标注持久化**：规矩页标注当前守卫跳过，未写回规则簿；待 v13 标注存储口径落地。

## 10. 交叉验证逐条处置表

对照独立交叉验证报告（`crosscheck_v13_baseline.md`）。结论分：已修 / 口径说明不改数值 / 已清理。

| 编号 | 结论 | 改哪里 | 新增断言 / 验证 |
|---|---|---|---|
| P1-① 任务接取 id 不匹配 | 已修 | `main.gd` 任务常量 `q1_01/q1_02`→`q1_main/q2_side`；完成回调查表列 `quest_id`→`id`；`world_area.gd` 默认 NPC 旧 id `q1_01`→`q1_main`；`quest_manager.gd` 删旧镜像 `active_quests/tracked_quest_id/track/get_tracked_quest`；面板/HUD 改读 v13 `get_active/get_all/get_tracker_text/quest_type`；删除面板旧卡片方法 | `test_quest_flow.gd`：接取→追踪→逐步完成→完成信号→领奖入账→自动接支线→重复接取/跳步拒绝→存档往返；探针 `_verify_quest_init/_verify_quest_finish` 断言追踪条目与完成状态；任务页签截图见 `panel_tab_1.png` |
| P1-② 快捷栏饮酒不落报应 | 已修 | `main.gd` 抽出共享 `_report_wine_violation()`，酒池路径与 `_settle_slot_drink` 快捷栏路径统一收口调 `RuleManager.report_violation("R1-03")` | `test_quest_flow.gd`：饮酒违规收录、暗记入账（`P1_hunpo`/due 180.0）、`mark_added` 信号、土地庙消账；探针 `_verify_slot_drink_retribution` 断言 `marks=1` 且 HUD 角标可见 |
| P1-③ 报应信号参数不匹配 | 已修 | 删旧兼容信号 `retribution_triggered(rule_id)`/`retribution_cleared()`；`main.gd`/`hud.gd`/`system_panel.gd` 改连 v13 `mark_added(rule_id,due_sec)`/`marks_cleared`/`penalty_burst`；处理器签名与信号参数对齐 | 探针断言暗记入账后报应角标可见（红边刷新）；回归 0 SCRIPT ERROR，复现的 `expected 2 argument(s), but called with 1` 不再出现 |
| P1-④ 结算经验口径 | 口径说明，不改数值 | 核对 `realm_system.add_exp`：原始获得经验并入池，每级消耗 `per_level`，残量写回 `gs.exp`；toast `result.exp` 是本局原始获得，状态 `exp` 是本级剩余。实测 3×150=450 原始，升 3 级耗约 400，剩 50，与截图 level=4/exp=50 吻合，非 bug | 属性页标签「经验」改「本级经验」；QA 本节写明口径；探针读回 `level=4 exp=50`，toast 与状态显示口径已对齐 |
| P2-① 旧 v1.10 schema 校验器 122 ERR | 已清理 | `tools/validate_data.gd`（旧 schema，未入回归）迁入 `tests/legacy/validate_data_v110_schema.gd`；回归入口仍是 `tests/validate_data.gd` | 回归 23/0，Python 72/0；旧校验器不再被入口扫描 |
| P2-② 客座文案「清明」残留 | 已清理 | `classes.csv/skills.csv` 按 v1.3 口径替换：司烬客资源改火粮/炉火，百戏客改纸命；E1/E2 数值 deferred，未新增玩法 | `validate_data.py` 72/0 校验文案非空与口径；无旧专名残留 |
| P2-③ 旧垫片/注释/死分支残留 | 已清理 | `raw_intoxication`→`raw_intox`；`player.gd`「失魂 1.2」注释改 v1.3 恒 1.0；面板旧信号名注释；HUD 已死失魂持续态分支与「失魂」兜底文案；RuleManager 无调用的 `get_active_penalty_id/name` 删除 | 回归 0 SCRIPT ERROR；探针无旧信号调用报错 |
| P2-④ 规矩页「已收录 41 条」文案误导 | 已修 | 规矩页标题走 `zh_CN.csv` 新键 `rulebook.rules_summary`（共 N 条 / 已收录 M 条）；`tests/validate_data.gd` 期望行数 84→85 | GDScript 校验 23/0；截图 `panel_tab_4.png` 标题「共 41 条 · 已收录 1 条」 |
| P2-⑥ 旧冒烟脚本含已删垫片写法 | 已清理 | `qa_smoke/run_smoke/verify_acceptance/capture_m3_02_interrupt/capture_m3_02_slots/capture_m3_03_filter` 各 `.gd` 迁入 `tests/legacy/`（对应 `.uid` 已删） | 回归脚本不再扫描；顶层剩余 `capture_*` 遗留登记在第 9 节 |
| P2-⑤ 视口/基线数值口径 | 遗留观察，待 M4/E 核 | 视口 1920×1080；任务书表述为 640×360 逻辑视口 / 1920×1080 窗口；可用属性点 25、浮生钱、初始攻 120/防 40/速 220 沿用旧 Demo，未在本轮改数值 | 列入第 9 节数据口径待核；不属本基线缺陷，待 M4/E 模块按设定稿核 |
| P2-⑦ 探针早期帧面板未合成 | 遗留观察 | 探针时序：`02/04/05/09/10` 早期帧 HUD/对话/暂停面板未合成，后期帧（`11_24`、`12_30/42`）渲染正常；非游戏缺陷 | 探针截图留足 30 帧再采集；本轮 10 张截图均在后期帧采集，核对正常 |

## 11. 怎么跑

```powershell
$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'
$G = 'D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe'
Set-Location 'D:\文档\游戏文件\游戏骨架\xun'

# Python 数据校验
python tools/validate_data.py

# GDScript 数据校验
& $G --headless --path . --script res://tests/validate_data.gd

# 一键回归（headless，汇总 pass/fail/script_error）
pwsh -File tests/run_regression.ps1

# 全流程真实窗口探针（1920×1080，分步 dump + 截图）
& $G --rendering-driver opengl3 --resolution 1920x1080 --path . --script res://tests/probe_real_window.gd

# fps / bench（空闲锁 60；世界/战斗禁 vsync 采样）
& $G --rendering-driver opengl3 --resolution 1920x1080 --path . --script res://tests/bench_60fps.gd
```

## 12. 依据文件索引

- 盘点报告：`docs/plan/migration_v13_inventory.md`（§2 删除/改写/保留、§3 14 表差异、§5 存档映射、§6.1 最小切片）
- 任务书：`D:\文档\游戏文件\游戏计划书\《醺》全量开发任务书（v1.3 立项版）.md`
- v13 全文：`docs/reference/立项版v1.3_全文.txt`
- 只读参考库：`xun_v13`（data/tools/scripts/systems/tests，未改动）
