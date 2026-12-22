# 《醺》M1 游戏骨架 · 协作契约（Contracts）

> **历史/状态横幅（2026-12-22 加）**：本文是 2026-12-20 的 M1 骨架协作契约（依据计划书 v1.1），**不是现行规范**。现行权威为《醺·游戏计划书》v1.15。文中口径多已过时，例如成就 42 个（现行实测 45，见 `../release/achievements_copy.md`）、Boss 8 个的旧表述、成就「未实现解锁判定」（雅咪 2 条已接线）、失效引用 `github_reference.md` 等，均不得照做。正文保留原文作历史记录，不回改。
> 版本：2026-12-20。全体子代理与主对话共同遵守。任何跨模块接口改动，必须先改本文件并在汇报中说明。

## 0. 总目标

把《醺·游戏计划书》v1.1 的 M1「能走能打」做成 **可运行的 Godot 4.8 工程骨架**（v0.1 试玩 Demo 的骨架版）：
标题画面 → 第一区「荒废古村」自由探索（走、二段跳、翻滚、普攻）→ 触发战斗场景（3 只田埂假人）→ 结算回大世界 →
规则纸条收录进规则簿 → 酒糟池喝酒涨醉意 → 土地庙存档/消账 → 暂停菜单存档读档 → Tab 五页签系统面板（含规矩页）。

- 引擎：Godot 4.8 标准版，GDScript，**GL Compatibility** 渲染器（已选，保证能开）。分辨率 1920×1080，窗口 1280×720，canvas_items + expand。
- 没有美术/音频素材：一切画面用 `_draw()` 程序化绘制或代码生成的贴图；不引入外部素材、不联网、不安装任何东西。
- 中文注释；变量/函数/文件名英文；数值与规则文本读 `data/` 下的 CSV（没有的数据给合理默认值并 `push_warning`，不得崩溃）。
- 工程根：`D:\文档\游戏文件\游戏骨架\xun\`。Godot 可执行文件：`D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe`（命令行请用带 `_console` 的版本跑 headless 校验）。

## 1. 目录与写入范围（严格不越界）

| 归属 | 允许写入 |
| --- | --- |
| lead（主对话） | `project.godot`、`icon.svg`、`.gitignore`、`scripts/autoload/*`、`scenes/main.tscn`、`scripts/main.gd`、`docs/architecture/contracts.md`、`README.md`、`docs/devlog.md` |
| 子代理 `data` | `data/**`、`tools/**`（仅校验/导表脚本）、`docs/research/data_notes.md` |
| 子代理 `player` | `scripts/player/**`、`scenes/player.tscn`、`tests/test_player.gd` |
| 子代理 `world` | `scripts/world/**`、`scenes/world/**`、`tests/test_world.gd` |
| 子代理 `combat` | `scripts/battle/**`、`scenes/battle/**`、`tests/test_battle.gd` |
| 子代理 `ui` | `scripts/ui/**`、`scenes/ui/**`（可空）、`tests/test_ui.gd` |
| 子代理 `research` | `docs/research/github_reference.md`、`docs/research/license_audit.md` |
| 子代理 `qa` | `tests/run_smoke.gd`、`docs/qa/**` |
| 子代理 `docs` | `README.md`、`docs/user/**`、`docs/devlog.md` |

在自己范围之外只读。发现别人文件有问题，不要改，写进汇报由 lead 整合。

## 2. 已就绪的 Autoload（`scripts/autoload/`，由 lead 维护）

Godot autoload 顺序：`DataTables, GameState, RuleManager, QuestManager, SaveManager, AudioManager`。全局名可直接用。

### DataTables（`data_tables.gd`）
- `get_table(table_name: String) -> Array`：返回行字典数组。表名 = `data/numbers`、`data/rules`、`data/story` 下 CSV 文件名（`data/index.json` 若存在则按索引；否则扫描这三个目录）。搜索时会扫描同目录 CSV，所以新表放在这三个目录即可。**重要：当前扫描范围是 numbers、rules 两个目录；story 目录由 data 代理在 `data/index.json` 里登记后生效。**
- `get_row(table_name, id_value, id_column := "id") -> Dictionary`
- 静态：`DataTables.to_number(v, default := 0.0) -> float`、`DataTables.to_int(v, default := 0) -> int`
- `last_error: String`

### GameState（`game_state.gd`）
- 字段：`chapter:int`、`hero:Dictionary`（键：`name, gender, origin, sect, level, exp, exp_to_next, hp, max_hp, mp, max_mp, attack, defense, crit, dodge, speed, points`）、`flags:Dictionary`、`unlocked_abilities:Array`、`system_affinity:int`、`intoxication:float(0..100)`、`currency:int`、`inventory:Array[{id,count}]`、`stats:Dictionary`、`world_time:float`
- 信号：`stat_changed(stat_name, value)`、`intoxication_changed(value: float)`、`ability_unlocked(ability_id)`、`system_affinity_changed(value)`、`hero_profile_changed`
- 方法：`set_intoxication(v, silent := false)`、`add_intoxication(amount)`、`intoxication_tier() -> Dictionary{id,name,min,max}`、`intoxication_tier_id() -> String`（`sober/tipsy/half/drunk/dead_drunk`）、`intoxication_bonuses() -> {attack_pct, crit}`、`change_affinity(delta:int)`、`affinity_tier() -> String`、`unlock_ability(id)`、`has_ability(id)`、`set_flag(name, value)`、`get_flag(name, default := null)`、`gain_exp(amount:int)`、`add_currency(amount:int)`、`add_item(id, count := 1)`、`count_item(id) -> int`、`to_dict()`、`from_dict(d)`、`reset()`
- 说明：`GameState._process` 里自带醉意自然消退（每 4 秒 −1）与游戏内时间推进。**玩家脚本改动 HP/MP 时要同步写回 `GameState.hero["hp"]` / `GameState.hero["mp"]`**。

### RuleManager（`rule_manager.gd`）
- 信号：`rule_collected(rule_id)`、`rule_violated(rule_id, penalty_id)`、`retribution_started(rule_id, penalty_id, duration)`、`retribution_tick(remaining)`、`retribution_triggered(penalty_id, text)`、`retribution_cleared(reason)`、`rule_annotation_changed(rule_id, mark)`
- 方法：`enter_domain(domain_id)`（区域 id 形如 `area_01`，进入时按 CSV 中该区规则过滤）、`leave_domain()`、`collect_rule(rule_id, source := "")`、`set_mark(rule_id, mark)`（`unverified/doubt/followed/crossed`）、`is_collected(rule_id)`、`get_rule_row(rule_id)`、`report_violation(rule_id) -> bool`（叠报应暗记，延迟读 `delay_sec`；已有暗记时压到 30 秒并升档）、`has_retribution()`、`get_retribution_remaining()`、`clear_retribution_at_shrine() -> bool`、`get_journal_entries(domain_id := "") -> Array`（已收录规则的合并条目）、`rules_for_domain(domain_id) -> Array`、`to_dict()`、`from_dict(d)`、`reset()`。
- 报应爆发由 RuleManager 自己的 `_process` 倒计时触发，发出 `retribution_triggered`。CSV 表：`rules`（键 `rule_id`）、`penalties`（键 `penalty_id`）。

### QuestManager（`quest_manager.gd`）
- 信号：`quest_accepted(quest_id)`、`quest_progress(quest_id, objective_id, current, target)`、`quest_completed(quest_id)`、`tracked_changed(quest_id)`
- 方法：`accept(quest_id) -> bool`、`track(quest_id)`、`report_event(event_name, amount := 1)`、`get_tracked_quest() -> Dictionary`、`reset()`、`to_dict()`、`from_dict(d)`。
- CSV 表 `quests`（在 `data/story/`）：列 `quest_id,chapter,type,title,description,objective_1_text,objective_1_event,objective_1_target,objective_2_*,...,reward_exp,reward_money`。事件名示例：`enemy_killed`、`rule_collected`、`wine_drunk`、`battle_won`、`talk_npc`、`reach_point`、`read_note`。任务目标进度由调用方 `QuestManager.report_event(事件名)` 驱动。

### SaveManager（`save_manager.gd`）
- `save_game(slot := "auto") -> bool`、`load_game(slot := "auto") -> bool`、`has_save(slot) -> bool`、`slot_summary(slot) -> Dictionary{saved_at,chapter,level,name}`、`latest_slot() -> String`；常量 `MANUAL_SLOTS = ["slot_1".."slot_5"]`、`AUTO_SLOT = "auto"`。会自动保存 GameState + QuestManager + RuleManager。

### AudioManager（`audio_manager.gd`）
- `play_bgm(path, fade := 0.6)`、`stop_bgm(fade := 0.6)`、`play_sfx(path, volume_db := 0.0) -> bool`；静态 `AudioManager.make_click_stream(freq := 660.0, duration := 0.06) -> AudioStreamWAV`（给按钮程序合成点击音用）。

## 3. 数据表约定（`data/`，由 `data` 代理产出，其他代理只读）

**编码 UTF-8 无 BOM**；第一行表头；`#` 开头为注释行；空单元格用合理默认值处理。`data/index.json` 形如：
```json
{ "tables": { "monsters": "res://data/numbers/monsters.csv", "rules": "res://data/rules/rules.csv", "quests": "res://data/story/quests.csv" } }
```
（`DataTables` 的索引模式一旦存在 `index.json`，就**只**加载其中登记的表——请登记全部表。）

### `numbers/monsters.csv`
`monster_id,name,area_id,kind,level,hp,attack,defense,speed,attack_range,attack_cooldown,exp,drop_money,weak_wine,description`
- `kind`: `normal`/`elite`/`boss`。第一区 4 普通 + 1 精英：`m1_scarecrow`(田埂假人)、`m1_lotus`(糟池藕鬼)、`m1_skinchanger`(借皮客)、`m1_crier`(哭丧傀)、`m1_straw_king`(稻草大王, elite)。其余 6 区按计划书 4.10 全部填入。
- 骨架战斗直接用的列：hp/attack/defense/speed/attack_range/attack_cooldown/exp/drop_money。速度单位 像素/秒。

### `numbers/bosses.csv`
`boss_id,name,area_id,level,max_hp,attack,defense,speed,phase2_pct,phase3_pct,exp,drop_money,drop_item,weak_wine,grants_residue,rule_lock,description`（8 个 Boss 全填，数值按附录 E 基准；`phase2_pct/phase3_pct` 如 `66`/`33`）。

### `numbers/wines.csv`
`wine_id,name,category,price,heal_pct,mp_pct,intox_add,effect_type,effect_value,duration,description,quote`
- 10 种酒按计划书 8.2。`effect_type` 建议枚举：`heal`、`mp`、`attack_pct`、`burn_next`、`dodge`、`heal_cleanse`、`cooldown`、`thunder`、`ghost_slayer`、`cleanse_full`。`intox_add` 为醉意增加值（0..30）。

### `numbers/skills.csv`
`skill_id,name,sect,type,multiplier,mp_cost,cooldown,level_req,ultimate_slot,required_wine,description`；`type`: `active`/`ultimate`；`sect`: `sword/wine/body/occult`；4 流派各 10 主动 + 4 大招按计划书 6.4 / 6.5。骨架战斗暂时只用普攻，此表供面板/后续使用。

### `numbers/realms.csv`
`realm_id,name,level_min,level_max,base_hp_min,base_hp_max,base_attack_min,base_attack_max,base_defense_min,base_defense_max,exp_to_clear`（按 6.7 七行）。

### `numbers/areas.csv`
`area_id,chapter,name,recommended_level_min,recommended_level_max,boss_id,residue_name,residue_effect,signature_wine,bgm_name,color_bg,color_ground,color_accent,spawn_x,spawn_y,map_width,map_height,description`
- 8 区全填。配色建议用十六进制字符串（如 `#141414`）。`area_01`：荒废古村，推荐 1–9，Boss 千面假人，残酿 糟魂酿（二段跳），特攻酒 浊酒，BGM《糟池月》。**第一区 map_width×map_height 建议 2600×1800，spawn 建议 (700, 1100)**。

### `numbers/talents.csv`
`talent_id,name,effect,value,description`（10 个天赋，按 6.3）。

### `numbers/achievements.csv`
`achievement_id,name,category,condition,description`（42 个成就按附录 C；category: `chapter/combat/explore/wine/system`）。

### `rules/rules.csv`（关键表，32 条基础 + 8 条隐藏 + 伪造规则，见附录 G）
`rule_id,chapter,rule_domain,text,truth_type,source,trigger_event,trigger_cond,delay_sec,penalty_id,break_hint,clues,hidden_clause,hidden_clause_text,is_boss_lock,note`
- `rule_id` 形如 `R1-01`…`R8-04`，隐藏条文 `R1-H`…`R8-H`（`hidden_clause` 列置 `true`），伪造规则 `R5-F`（`truth_type=fake`）。**`rule_domain` 必须填 `area_01`…`area_08`**（每月 `enter_domain("area_01")` 靠它过滤）。
- `source` 用 `；` 分隔多个来源（如 `村口告示；菸劇提醒`）。`text` 严格按附录 G 原文（不超过 22 字）。`truth_type`: `true/half/rewritten/fake`。`delay_sec`: 按附录 G 每区延迟（180/150/120/120/90/90/60/45，隐藏条文可用同区延迟或 0）。`penalty_id` 用 `P1_haunt`…`P8_collect_name`。`clues` 用 `；` 分隔至少 2 条旁证线索。`is_boss_lock`: `true/false`（对应 Boss 规则锁的规则置 true：R1-04、R2-01、R3-01、R4-01、R5-01、R6-02、R7-03、R8-03 等，按附录 G 各节 Boss 规则锁选 1–2 条）。
- 第一区 R1-01..R1-04 必须供游戏实际判定：游戏会 `collect_rule("R1-01")` 等；规则簿显示 `text/source/clues/truth_type/mark/hidden_clause_text`。

### `rules/penalties.csv`
`penalty_id,area_id,name,effect_text,duration_sec`（8 行，按 3.5.5 报应签名表）。

### `story/quests.csv`
`quest_id,chapter,type,title,description,objective_1_text,objective_1_event,objective_1_target,...,objective_4_*,reward_exp,reward_money,reward_text`
- 骨架实际使用：`q1_01`（主线·古村醒）：`talk_npc`×1 → `read_note`×1 → `enemy_killed`×3；奖励 exp 200、money 100。
- 另给 `q1_02`（主线·酒糟池底）：`wine_drunk`×1 → `battle_won`×1；奖励 exp 500、money 200。以及每个区域 1 条主线占位任务（`q2_01`…`q8_01`）。`type`: `main`/`side`/`bounty`。

### `story/dialogues.csv`（供 UI 对话箱/世界 NPC 读取）
`dialogue_id,speaker,lines,next_id`；`lines` 用 `|` 分隔多句；`speaker` 如 `菸劇`、`陈老栓`、`主角`。

### `story/npcs.csv`
`npc_id,name,role,x,y,area_id,dialogue_id,quest_id,description`（第一区 5 位 NPC 的位置放好，x/y 在 2600×1800 内）。

### `story/notes.csv`（规则纸条/告示，世界可交互）
`note_id,area_id,x,y,rule_id,title,text,description`（第一区 4 张纸条，分布在地图上，`rule_id` 对应 R1-01..R1-04）。

### `numbers/wines_demo.csv` 不需要，统一用 `wines.csv`。

## 4. 各模块接口契约

### 4.1 玩家 `scripts/player/player.gd`（`class_name PlayerCharacter extends CharacterBody2D`）
- 场景 `scenes/player.tscn`：根 `PlayerCharacter`；子节点至少 `CollisionShape2D`（圆形/胶囊半径约 14）、`Camera2D`（name 必须为 `Camera`，zoom 建议 (3,3)，`position_smoothing_enabled=true`，`limit_*` 运行时由世界设置）、可视节点自绘（`_draw`）或 `Sprite2D` 程序贴图。
- 输入：`input_enabled: bool = true`；为 false 时不响应移动/攻击/闪避（但不影响物理与受击）。世界/UI 通过 `set_input_enabled(b)`。
- 控制：WASD 移动（`move_up/down/left/right`）；空格 `dodge`：0.22 秒位移+无敌帧（冷却 0.7 秒）；鼠标左键 `attack`：0.35 秒冷却，朝鼠标方向，发信号 `attack_requested(origin: Vector2, direction: Vector2, damage: int, reach: float)`，reach=90；W 跳跃不做重力系统（俯视角），但 `double_jump` 能力演示：可在世界中使用，按 `move` 无跳跃键位——**骨架不绑定跳跃键，能力解锁留数据与 flag**。
- 属性从 `GameState.hero` 读取：max_hp/hp、max_mp/mp、attack、speed（默认 220）。`take_damage(amount:int, from_position: Vector2 = Vector2.ZERO)`：无敌/闪避中免疫，扣血、同步 `GameState.hero.hp`、击退、闪红，死亡发 `died` 并 `GameState.stats.deaths += 1`。`heal(amount)`、`restore_mp(amount)`、`use_mp(amount) -> bool`、`refill()`（回满并同步）。
- 信号：`health_changed(hp:int, max_hp:int)`、`mana_changed(mp:int, max_mp:int)`、`died`、`attack_requested(origin: Vector2, direction: Vector2, damage: int, reach: float)`。
- `set_input_enabled(enabled: bool)`、`is_dead() -> bool`、`reset_state(pos: Vector2)`。
- 视觉：程序化像素风旧袍人物（暗色旧袍、酒葫芦），4 向即可，有简单行走摆动/攻击扇形/闪避拖影更佳；带一个淡色阴影椭圆。禁止外部图片依赖。
- 每次攻击/闪避/受击调用 `AudioManager.play_sfx` 前先确认文件存在可跳过（骨架无音频，允许不调用）。

### 4.2 大世界 `scripts/world/world_area.gd`（`class_name WorldArea extends Node2D`）+ `scenes/world/area_01.tscn`
- `_ready`：读 `DataTables.get_row("areas", area_id)`（默认 `area_01`，导出变量 `area_id: String = "area_01"`）取配色、尺寸、出生点；用 `_draw()` 画地面（色板 `color_bg/color_ground/color_accent`，加地砖网格/纹理细节、酒糟池、道路等，不依赖素材）；建边界（`StaticBody2D` 四面墙或 `clamp` 玩家位置）；实例化 `res://scenes/player.tscn` 放在出生点；建 NPC（`DataTables.get_table("npcs")` 过滤 `area_id`）、纸条（`notes` 表）、土地庙、酒糟池、田埂假人巡逻点（可触发战斗的遭遇点）。
- 进入时 `RuleManager.enter_domain(area_id)`，`Camera` 限位设到世界尺寸，`Camera.limit_*`。
- 交互：玩家靠近可交互物 90 像素内，发 `interact_hint_changed(text: String)`（空串=无提示）；按 `interact` 键触发：
  - 纸条：`RuleManager.collect_rule(rule_id, source)`、`QuestManager.report_event("read_note")`、发 `dialogue_requested(speaker, lines)` 或 `rule_note_read(rule_id, title, text)`（两者都接，Main 决定表现；至少发 `dialogue_requested`）。
  - NPC：发 `dialogue_requested(speaker, lines)`，`QuestManager.report_event("talk_npc")`，若 NPC 关联任务则 `QuestManager.accept(quest_id)`。
  - 土地庙：`GameState.set_flag("shrine_pos", Vector2)`、`RuleManager.clear_retribution_at_shrine()`、`GameState.hero.hp/mp` 回满并 `GameState` 同步，发 `shrine_used`。
  - 酒糟池：发 `wine_available(wine_id: String)` 给 Main/UI 选择喝哪种酒（骨架直接支持喝 `wine_crude` 浊酒：发 `drink_wine_requested("wine_crude")`），Main 用 `GameState.add_intoxication` 等处理。
  - 遭遇点（田埂假人，靠近一定半径或按 interact）：发 `battle_requested({"enemies": ["m1_scarecrow","m1_scarecrow","m1_scarecrow"], "boss": "", "area_id": area_id})`；同一遭遇点 60 秒内不重复触发。
- 其它方法：`get_player() -> PlayerCharacter`、`set_world_active(active: bool)`（Main 切战斗时禁用玩家输入并暂停世界逻辑）、`on_battle_finished(result: Dictionary)`（胜利后移除该遭遇点/标记、`QuestManager.report_event("battle_won")`）。`on_battle_finished` 由 Main 调用。
- 信号：`dialogue_requested(speaker: String, lines: Array)`、`battle_requested(config: Dictionary)`、`interact_hint_changed(text: String)`、`shrine_used`、`wine_available(wine_id: String)`、`drink_wine_requested(wine_id: String)`、`rule_note_read(rule_id: String, title: String, text: String)`、`enemy_killed_in_world`（可无）。
- 世界本身**不直接实例化战斗场景或 UI**，只发信号。
- 需要与玩家节点协作：`player.attack_requested` 世界可不处理（世界内不结算伤害，战斗在战斗场景）。世界内玩家只走位、翻滚。

### 4.3 战斗 `scripts/battle/battle_manager.gd`（`class_name BattleManager extends Node2D`）+ `scenes/battle/battle.tscn`
- 根 `BattleManager`，`_ready` 隐藏自身，等 `start_battle(config)`。`start_battle(config: Dictionary)`：`config = {"enemies": Array[String](monster_id), "boss": String, "area_id": String}`。
- 流程：实例化独立战斗玩家（`res://scenes/player.tscn`，位置场地左侧；`set_input_enabled(true)`；从 `GameState.hero` 读取 hp/mp/attack），按 config 生成敌人（`monsters.csv`；若 `boss` 非空则用 `bosses.csv` 的单体 Boss，含三阶段阈值切阶段提示文字）。场地大小约 1600×900 逻辑像素，摄像机 zoom/跟随玩家（用玩家自带 Camera 或独立 Camera2D 均可）。程序化画场地背景（用 area 配色或深色场地 + 网格）。
- 玩家 `attack_requested(origin, direction, damage, reach)`：由 BattleManager/敌人节点结算扇形/矩形范围内敌人伤害，伤害公式按设计书 6.7（攻击×100%×(1−减伤)×暴击×等级压制）；伤害数字在屏幕飘字。
- 敌人：追玩家、进入 `attack_range` 且冷却好则攻击（玩家 `take_damage`），受击扣血、血条（受击后显示）、死亡发经验/钱、从列表移除。全部敌人死亡 → 胜利；玩家 `died` → 失败（`victory=false`）。
- 结束：发 `battle_finished(result: Dictionary)`，`result = {"victory": bool, "exp": int, "money": int, "enemies_killed": int, "boss": String, "area_id": String}`；同时 `GameState.gain_exp(exp)`、`GameState.add_currency(money)`、`QuestManager.report_event("enemy_killed", enemies_killed)`（仅胜利时）。之后隐藏/停用自身，等下一次 `start_battle`。
- 骨架敌人 AI 可以简单（直线追 + 间隔攻击），但必须能打死/被打死，不能卡死；失败后玩家 HP 恢复到 `max(1, max_hp*0.3)` 写回 `GameState.hero.hp`。
- 信号：`battle_finished(result: Dictionary)`；方法：`start_battle(config: Dictionary)`、`is_active() -> bool`、`get_player() -> PlayerCharacter`。
- 战斗内要处理 `GameState.intoxication` 加成（`GameState.intoxication_bonuses()["attack_pct"]` 乘进伤害）与每 8 秒战斗中醉意 −1（直接 `GameState.set_intoxication(GameState.intoxication - 0.125*delta)` 或省略，允许简化但需注释）。
- 战斗的视觉：至少不同色块/形状区分玩家与敌人、敌人名称与血条、伤害数字、阶段横幅（Boss 可选）。

### 4.4 UI（`scripts/ui/`，全部 `extends CanvasLayer` 或 Control，自建子节点，不依赖 .tscn；可在 `_ready` 里构建）
通用：中文用 Godot 默认字体（或尝试加载 `res://assets/fonts/` 下的 ttf 若存在；不存在用系统默认字体），字号 18–28。配色沿用 10.1：墨黑 #141414、冷青灰 #5C7A80、月白 #E8E4D8、酒红 #8C2F32、鎏金 #B08D57、雾灰 #9AA3A3。全部 `mouse_filter` 注意不要挡住游戏输入（HUD 不用 Control 拦截鼠标；设 `mouse_filter = MOUSE_FILTER_IGNORE`）。
1. `hud.gd` `class_name GameHud extends CanvasLayer`：左上 HP/MP 条 + 等级；左下酒葫芦醉意条（5 档刻度 20/40/60/85/100）+ 档位名；右侧任务追踪（读 `QuestManager.get_tracked_quest()`，显示标题与各目标进度）；底部交互提示；右上 Toast 队列；菸劇对话字幕条；屏幕边缘暗角/泛红（有报应暗记时红边+倒计时，醉意高时酒色晕影）。方法：`show_toast(text: String, duration := 2.5)`、`set_interact_hint(text: String)`、`show_system_line(text: String, duration := 3.0)`（菸劇一句）、`refresh()`。连接 GameState/QuestManager/RuleManager 信号自动刷新。
2. `system_panel.gd` `class_name SystemPanel extends CanvasLayer`：五页签「属性境界 / 任务 / 成就 / 图鉴 / 规矩」，Tab 键由 Main 调用 `toggle()`；`open()`、`close()`、`is_open()`。半透明墨黑底，鎏金边框；内容用可滚动列表：
   - 属性境界：名字/性别/出身/流派/境界/等级/经验/HP/MP/醉意/攻击/防御/暴击/闪避/悟性/气运/魅力/可用属性点（缺省字段显示 `—`）；醉意档位；已解锁能力列表。
   - 任务：当前追踪任务详情 + 目标进度。
   - 成就：读 `achievements` 表列出（未实现解锁判定，可显示全部为未达成）。
   - 图鉴：读 `monsters`、`wines` 表列出名称/描述（简化：两个子列表纵向）。
   - 规矩：`RuleManager.get_journal_entries()` 当前区域已收录规则卡片：原文、出处、玩家标注（可点击切换 未验证/存疑/照做/已划掉，调用 `RuleManager.set_mark`）、旁证线索、违反次数；Boss 规则锁标黄；隐藏条文显示 `hidden_clause_text`（若有）；顶部显示本区报应倒计时（有暗记时）。
3. `dialogue_box.gd` `class_name DialogueBox extends CanvasLayer`：`show_dialogue(speaker: String, lines: Array, on_finished: Callable = Callable())`，逐字显示，左键/空格/F 推进，发 `dialogue_finished`；`is_active()`；`hide_box()`。支持 `show_choices(prompt: String, options: Array, on_choice: Callable)`（简单纵向按钮列表）。
4. `pause_menu.gd` `class_name PauseMenu extends CanvasLayer`：`open()`、`close()`、`is_open()`；按钮：继续、存档（5 槽列表：点槽位保存/读取）、回标题、退出游戏；保存调 `SaveManager.save_game(slot)`、读取 `SaveManager.load_game(slot)`；发信号 `resume_requested`、`saved(slot)`、`loaded(slot)`、`quit_to_title_requested`、`quit_game_requested`。
5. `main_menu.gd` `class_name MainMenu extends CanvasLayer`：标题《醺》、副标题、按钮「新的微醺（开始）/ 继续 / 退出」；信号 `start_requested`、`continue_requested`、`quit_requested`；`is_open()`、`open()`、`close()`。背景程序绘制（墨色 + 酒壶/月影晕）。
6. 可选：`loading_tip.gd`、`result_toast` 不需要。

所有 UI 脚本必须能在**没有连接任何信号**的情况下实例化不报错（用 `has_node("/root/GameState")` 或直接依赖 autoload 存在即可，autoload 一定存在）。

### 4.5 Main（lead 负责，`scenes/main.tscn` + `scripts/main.gd`）
- 根节点 `Main`（Node），`_ready` 创建：`MainMenu`、`WorldArea`（`scenes/world/area_01.tscn`）、`BattleManager`（`scenes/battle/battle.tscn`）、`GameHud`、`SystemPanel`、`DialogueBox`、`PauseMenu`。
- 状态机：`menu`、`world`、`battle`、`dialogue`、`panel`、`pause`。`Tab` 开关系统面板（对话/暂停时不响应）；`Esc` 暂停或关闭面板/对话；`M` 占位提示（可弹 toast「大地图 M2 开放」）。
- 世界 → 战斗：接 `battle_requested(config)`，记 `_battle_config`，世界 `set_world_active(false)`、隐藏/暂停世界，`battle.start_battle(config)`，显示战斗；接 `battle_finished(result)` 回世界、`world.on_battle_finished(result)`、HUD toast 结算、`SaveManager.save_game("auto")`。失败：回世界并把玩家 `reset_state` 回出生点附近。
- 对话：`dialogue_requested(speaker, lines)` → 对话状态，禁用玩家输入、世界活动，`dialogue_box.show_dialogue(...)`，结束后恢复。`rule_note_read` 可在 HUD 显示 toast。
- 酒：`drink_wine_requested(wine_id)` → 读 `wines.csv` 行，执行效果（至少 heal_pct 回血、mp_pct 回蓝、intox_add 加醉意），`GameState.stats.wines_drunk += 1`，`QuestManager.report_event("wine_drunk")`，HUD 显示菸劇台词或 toast。
- 启动时 `QuestManager.reset()`；新的游戏：`GameState.reset()`、`SaveManager.load_game` 不调、`QuestManager.accept("q1_01")`、世界重置到初始（重载场景或 `world.reset_world()` 若提供——世界代理请提供 `reset_world()` 方法：清除已读纸条/已击败遭遇点、玩家回出生点、恢复生命）。
- 世界进入时加载已有存档（“继续”按钮）：`SaveManager.load_game(slot)` 成功后进入世界；否则按钮禁用或 toast。

## 5. 验收与自检要求（每个代理交活前）

1. 用 `D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe --headless --path D:\文档\游戏文件\游戏骨架\xun --check-only --script res://scripts/<你的文件>.gd` 校验自己每个 `.gd` 脚本语法（能跑单脚本检查即可；若因依赖未就绪报其他错误，写入汇报）。
2. 写一个最小测试脚本到自己的 `tests/test_<模块>.gd`（继承 SceneTree 或 Node，用 `_init/_initialize` 里 `load/resource` 或实例化你的节点并 `quit()`），可选；至少保证脚本加载无解析错误。
3. 不要改 `project.godot` 的 autoload、渲染器、分辨率；不要装插件/包。
4. 汇报格式（简洁）：完成内容 → 文件清单 → 接口/与契约的偏差 → 已知问题/未验证项 → 需要 lead 注意的整合点。

## 6. 已知风险与降级原则

- 只要核心循环（菜单→世界→战斗→结算→回世界）可跑即达标；时间不够时优先保证不崩溃、不卡死。
- 缺数据时用默认值 + `push_warning`，禁止空引用崩溃。
- 不实现：选角、酿酒、钓鱼、种田、骰子、八区全地图、BGM、配音（骨架不要求）。八区数据齐全即可。
- 视觉不追求完成度，但要能分辨角色/敌人/交互物/UI，整体暗色水墨酒红调。
