# 《醺》M1 数据表说明（data 代理）

> **历史/状态横幅（2026-12-22 加）**：本文源自 M1 数据表说明（2026-12-20，依据计划书 v1.1），后段又混入较新内容，头尾年代不一，**整体按历史文档对待**，不得作现行数据表规范。现行表结构以 `xun/data/` 实测与计划书 v1.15 为准；例如成就表实测在 `xun/data/legacy/achievements.csv`（45 条），`data/index.json` 登记的 `numbers/achievements.csv` 实际不存在。正文保留原文，不回改。
> 版本：2026-12-20。范围：`data/**`、`tools/**`、本文件。
> 依据：`docs/architecture/contracts.md` 第 3 节与《醺·游戏计划书》v1.1 第 4/6/8 章、附录 B/C/E/G。

## 1. 交付清单

| 文件 | 行数（不含表头） | 数据来源 |
| --- | ---: | --- |
| `data/index.json` | 14 张表登记 | 契约第 3 节 |
| `data/numbers/monsters.csv` | 40 | 4.10 四十种小怪速查（每区 4 普通 + 1 精英） |
| `data/numbers/bosses.csv` | 8 | 4.11 八个 Boss 速查 + 4.1–4.8 三阶段描述 |
| `data/numbers/wines.csv` | 10 | 8.2 十种酒 |
| `data/numbers/skills.csv` | 56 | 6.4 四流派各 10 主动（40）+ 6.5 十六大招（16） |
| `data/numbers/realms.csv` | 7 | 6.1 / 6.7 七大境 |
| `data/numbers/areas.csv` | 8 | 4.9 八区汇总 + 4.1–4.8 配色/BGM/描述 |
| `data/numbers/talents.csv` | 10 | 6.3 十个天赋 |
| `data/numbers/achievements.csv` | 42 | 附录 C 成就清单 |
| `data/rules/rules.csv` | 41 | 附录 G：32 基础 + 8 隐藏 + 1 伪造（R5-F） |
| `data/rules/penalties.csv` | 8 | 3.5.5 报应签名表 |
| `data/story/quests.csv` | 9 | 契约 3 节：q1_01、q1_02、q2_01…q8_01 |
| `data/story/dialogues.csv` | 11 | 第一区 5 位 NPC 各 1 条 + 菸劇系统台词 6 条 |
| `data/story/npcs.csv` | 5 | 4.1 / 附录 B 第一区 5 位 NPC |
| `data/story/notes.csv` | 4 | 第一区 4 张纸条，对应 R1-01..R1-04 |

合计 259 行数据；全部 UTF-8 无 BOM、LF 换行、首行表头、无注释行、字段内无半角逗号（无需引号转义）。

## 2. 生成与校验

- `tools/build_data.py`：唯一数据源（Python 常量定义，全部表一次性生成）。改数值/文案后重新运行即可；
  运行环境用 QuWork 自带 Python（`python tools/build_data.py`）。
- `tools/validate_data.py`：Python 结构校验（表头、行数、主键、枚举、引用完整性、规则构成、第一区与任务专项）。
  最近一次：**0 错误、0 警告**。
- `tools/validate_data.gd`：Godot headless 校验（`Godot_v4.8-stable_win64_console.exe --headless --path <工程根> --script res://tools/validate_data.gd`）。
  优先走 `DataTables` autoload → `get_table` 的真实链路；autoload 不可用时回退为内置解析 `data/index.json` 并打印提示。
  最近一次：**通过（0 错误）**，`--check-only` 亦为 0 退出码。

## 3. 关键约定与字段取值

- **monsters**：`kind ∈ {normal, elite, boss}`；`weak_wine` 对无相克的小怪留空；`speed` 像素/秒；
  数值以第一区为基准（普通 生命 340–440 / 攻击 22–26 / 防御 8–10，2 级；精英 1600/46/22，7 级），每章约 ×5，
  第 8 章普通 2700 万–3300 万生命。第一区 4 普通 + 1 精英 ID：`m1_scarecrow`、`m1_lotus`、`m1_skinchanger`、`m1_crier`、`m1_straw_king`。
- **bosses**：`boss_id` 为 `boss_01_qianmian`、`boss_02_gianthaze`、`boss_03_statue`、`boss_04_riverghost`、
  `boss_05_winezombie`、`boss_06_general`、`boss_07_outlander`、`boss_08_self`；`phase2_pct=66`、`phase3_pct=33`；
  `rule_lock` 为该 Boss 关联的规则编号（多条用 `；` 分隔），与 rules.csv 的 `is_boss_lock=true` 对应。
- **wines**：`wine_id` 为 `wine_crude`、`wine_greenplum`、`wine_sorghum`、`wine_shaodaozi`、`wine_bamboo`、
  `wine_nverhong`、`wine_zhuixian`、`wine_leiyin`、`wine_huangquan`、`wine_wangchuan`。
  `effect_type` 落在契约建议枚举内；`intox_add` 0–30；`price=0` 表示非卖品（掉落/剧情限定）。
- **skills**：`skill_id` = `sk_<sect>_<01..10>`（主动）/ `sk_<sect>_u<1..4>`（大招）；`multiplier` 为百分比整数
  （1500 即 1500%）；`ultimate_slot` 主动为 0、大招 1–4；`required_wine` 填 **酒名**（与 wines.csv 的 `name` 一致），
  主动技能留空；`level_req` 为占位等级要求（主动 5–15，大招 37/46/55/58，对应第 5–8 章推荐等级段起点）。
- **realms**：`realm_id` = `realm_01`..`realm_07`；数值取 6.7 区间端点；终境 `exp_to_clear=0`（满级）。
- **areas**：`color_*` 为 `#RRGGBB`；`area_01` 名称「荒废古村」、推荐 1–9、Boss `boss_01_qianmian`、
  残酿「糟魂酿」/二段跳、特攻酒「浊酒」、BGM「糟池月」、`map_width=2600`、`map_height=1800`、`spawn_x=700`、`spawn_y=1100`。
  其余 7 区为占位地图（2600×1800 或 2800×2000 / 3000×2000），出生点同为 (700,1100)。
- **talents**：`effect` 为效果键（`attack_pct`、`attack_speed_pct`、`defense_pct`、`hp_pct`、`crit`、`dodge`、
  `wine_capacity`、`intox_reduce_pct`、`drunk_attack_pct`、`control_damage_pct`），`value` 为对应数值。
- **achievements**：`achievement_id` = `ach_01`..`ach_42`，顺序与附录 C 编号一致。
- **rules**：
  - `rule_id`：`R1-01`..`R8-04`（32 基础）+ `R1-H`..`R8-H`（隐藏，`hidden_clause=true`，`delay_sec=0`）+
    `R5-F`（伪造，`truth_type=fake`，`delay_sec=90`）。
  - `text` 严格取附录 G 原文（均 ≤22 字，校验脚本强制）；`R3-02`、`R5-04`、`R8-03` 的「被改写」以及
    `R7-04` 的「假」在 `note` 列写明真实原句/破法。
  - `truth_type` 按附录 G 逐条标注：32 条基础规则 = 真 20、半真 8、被改写 3、假 1（R7-04）；
    8 条隐藏条文均为 `true`；另 1 条伪造规则 R5-F 为 `fake`。合计真 28、半真 8、被改写 3、假 2。
  - `rule_domain` 全部为 `area_01`..`area_08`；`source` 用 `；` 分隔 ≥2 处；`clues` 用 `；` 分隔 ≥2 条；
    `break_hint` 取附录 G「破法」；`trigger_event`/`trigger_cond` 为给后续判定器用的英文事件名与布尔表达式（骨架 M1 暂不执行）。
  - `is_boss_lock=true`：R1-04、R2-01、R2-03、R3-01、R3-04、R4-01、R4-02、R5-01、R5-02、R6-02、R6-04、
    R7-03、R7-04、R8-03、R8-04（与各节「Boss 规则锁」一致）。
  - `delay_sec`：基础规则按 180/150/120/120/90/90/60/45；隐藏条文 0。
  - `hidden_clause_text`：仅隐藏条文填写原文，其余留空。
- **penalties**：`P1_haunt` 失魂、`P2_mist` 迷向、`P3_substitute` 替身、`P4_sink` 沉河、`P5_drunkkill` 醉杀、
  `P6_siege` 围阵、`P7_nightmarch` 山魈夜行、`P8_collect_name` 收名；`duration_sec` 为持续秒数（浮生表未给具体值时按 45–60 秒取整）。
- **quests**：
  - `q1_01` 主线·古村醒：`talk_npc×1 → read_note×1 → enemy_killed×3`，`reward_exp=200`、`reward_money=100`。
  - `q1_02` 主线·酒糟池底：`wine_drunk×1 → battle_won×1`，`reward_exp=500`、`reward_money=200`。
  - `q2_01`..`q8_01` 各 1 条占位主线（`type=main`），目标只用通用事件名（`talk_npc`/`read_note`/`enemy_killed`）。
  - 列名严格按契约 `objective_1_*`..`objective_4_*` + `reward_exp,reward_money,reward_text`。
- **dialogues**：`lines` 用 `|` 分隔，无半角逗号；第一区 NPC 的 `dialogue_id` 与 npcs.csv 一一对应；
  `next_id` 全部留空（骨架 `world_area.gd` 支持单条跳转，当前不需要链式）。
- **npcs**：第一区 5 位（`npc_chen` 陈老栓/村长、`npc_ashou` 阿寿、`npc_baiwu` 白五、`npc_qingyang` 青阳子、
  `npc_laozhou` 老周/货郎），坐标均在 2600×1800 内且避开世界固定地标；陈老栓关联 `q1_01`。
- **notes**：第一区 4 张（`note_1_01`..`note_1_04`），`rule_id` 依次 R1-01..R1-04，坐标在 2600×1800 内，
  `text` 与 rules.csv 原文逐字一致。

## 4. 与契约/计划的偏差与取舍

1. **`source` 数量**：契约要求隐藏条文/伪造规则也至少两处来源，但附录 G 中隐藏条文多为单处实体留言。
   为同时满足「至少两种获取方式」红线，为每条隐藏条文补了一处口传/能力获取来源（如 R1-H 加「老周口传」，
   R3-H 加「阴阳眼」），不改变规则原文与判定。
2. **`R5-F` 延迟**：附录 G 未单列延迟，按第 5 章 90 秒填写；其违规按 R5-03 判定（见 `note` 列）。
3. **`R7-04` 的 `truth_type`**：附录 G 写「假」，按枚举填 `fake`；它属于 32 条基础规则之一，
   因此 `truth_type=fake` 的规则有 2 条（R7-04 与伪造 R5-F），校验脚本按「基础 32 含 R7-04、另加 R5-F」统计。
4. **Boss 规则锁**：契约要求每区 1–2 条，按附录 G 各节「Boss 规则锁」原文列出：R1 为 1 条（R1-04），其余七区各 2 条，共 15 条。
5. **NPC ID / 纸条 ID**：契约未规定，自定为 `npc_chen` 等；`world_area.gd` 内置默认表使用的就是 `npc_chen`/`npc_shou`/`npc_bai`/`npc_zhou`，
   本表用了 `npc_ashou`/`npc_baiwu`/`npc_laozhou`——但世界读取的是 CSV 行（按 `name` 匹配对话回退），
   对话以 `dialogue_id` 为准，已实测无冲突。
6. **`wines.csv` 价格与获取**：计划书未给酒价，按「自酿便宜、商店偏高、掉落/剧情为 0」自定（10/12/18/45/50/60/90）。
7. **小怪/Boss 数值**：基准按 6.7 与 8.4 的强度曲线估算生成，满足「每章约 ×5」；可用于试玩后按 6.8 调参。
8. **`data_tables.gd` 的 `INDEX_PATH`**：autoload 中使用了未定义常量 `INDEX_PATH`（由 lead 维护，不在本代理写范围），
   已向 lead 提醒补 `const INDEX_PATH := "res://data/index.json"`；`validate_data.gd` 已在 autoload 不可用时自动回退直读 index.json 完成校验。

## 5. 下游使用点（已核对现有脚本）

- `world_area.gd`：读 `areas`（按 `area_id`）、`wines`（按 `name` 匹配特攻酒 → `wine_crude`）、`npcs`/`notes`（按 `area_id`）、`dialogues`（按 `dialogue_id`，`lines` 按 `|` 拆）。
- `battle_manager.gd`：读 `areas`、`bosses`（按 `boss_id`）、`monsters`（按 `monster_id`）。
- `quest_manager.gd`：读 `quests`（按 `quest_id`，`objective_i_event/target`）。
- `rule_manager.gd`：读 `rules`（按 `rule_id`、`rule_domain`）、`penalties`（按 `penalty_id`）。
- `system_panel.gd` / `hud.gd`：读 `quests`、`rules`（`source`/`clues` 用 `；` 拆、`is_boss_lock`/`hidden_clause` 用 bool 字符串）。

## 6. 校验结果（最近一次）

```
monsters 40 | bosses 8 | wines 10 | skills 56 | realms 7 | areas 8 | talents 10 | achievements 42
rules 41（基础 32 + 隐藏 8 + 伪造 1） | penalties 8 | quests 9 | dialogues 11 | npcs 5 | notes 4
attrs 15 | stats_rules 12
合计 286 行，16 张表；Python 校验 0 错误 0 警告；Godot headless 校验 0 错误。
```

## 7. M4-2 属性体系表（2026-12-21 补）

### 7.1 `data/numbers/attrs.csv`（15 行）

列：`attr_id, cn_name, category, allocatable, per_point, cap, unit, base, desc`。
- `category`：`base`（七项基础，可加点）/ `adv`（四项进阶）/ `special`（四项特色）；`allocatable=1` 仅七项基础。
- `unit`：`point`（点数/数值）、`ratio`（百分比，界面按 % 显示）、`layer`（层数，界面按「层」显示）。
- `cap=999999` 为表内「不限」占位，界面显示「不限」，不把大数字抛出。
- `base` 为未加点时的初始值；最终值由 `StatsSystem.recalc()` 叠境界基准与加点。

七项基础（`allocatable=1`）：

| attr_id | 名称 | 每点效果 | 上限 | 基础值 |
| --- | --- | ---: | ---: | ---: |
| hp | 生命 | +50 | 不限 | 3000 |
| mp | 灵力 | +10 | 不限 | 100 |
| atk | 攻击 | +4 | 不限 | 120 |
| def | 防御 | +2 | 不限 | 40 |
| speed | 速度 | +5 | 300 | 220 |
| crit | 暴击 | +1% | 60% | 5% |
| dodge | 闪避 | +1% | 30% | 0% |

进阶 / 特色（只读，由派生口径换算，不可加点）：

| attr_id | 名称 | 类别 | 每点效果 | 上限 |
| --- | --- | --- | ---: | ---: |
| pierce | 破甲 | adv | +1% | 50% |
| tenacity | 韧性 | adv | +1% | 60% |
| lifesteal | 吸血 | adv | +0.5% | 20% |
| stance | 霸体 | adv | +1 层 | 3 层 |
| liquor | 酒量 | special | +0.5% | 50% |
| insight | 悟性 | special | +0.2% | 20% |
| luck | 气运 | special | +0.3% | 20% |
| charm | 魅力 | special | +0.5% | 10% |

### 7.2 `data/numbers/stats_rules.csv`（12 行）

列：`key, value, desc`。规则键由 `StatsSystem.rule(key, fallback)` 读取，脚本不写死规则数值。

| key | value | 口径 |
| --- | ---: | --- |
| initial_attr_points | 10 | 初始自由属性点（§6.3 行 779） |
| attr_points_per_level | 5 | 每升 1 级发放属性点（§6.3 行 779） |
| level_max | 60 | 全局等级上限（§6.1 行 749、表 73 行 1529） |
| total_attr_points_at_60 | 305 | 60 级累计 = 10 + 5×59（§6.3 行 779、表 73 行 1530） |
| wash_return_ratio | 1.0 | 洗尘丹洗点全额返还比例（§6.3 行 780） |
| defense_reduction_cap | 0.75 | 防御减伤率上限 75%（§6.7 行 866、表 73 行 1533） |
| defense_standard_mult | 3 | 减伤公式同级标准防御倍数（§6.7 行 866） |
| crit_base | 0.05 | 暴击基础概率（表 41 行 768） |
| dodge_base | 0.0 | 闪避基础概率（表 41 行 769） |
| base_speed | 220 | 未加点基础速度（计划书未写死，首版默认） |
| base_mp | 100 | 未加点基础灵力（计划书未写死，首版默认） |
| crit_dmg_cap | 4.0 | 暴伤封顶倍率（§6.7 行 868；基础 250%、封顶 400%） |

减伤率公式：`减伤率 = 防御 /（防御 + 同级标准防御 × 3）`，夹到 75% 上限；防御或标准防御为 0 时返回 0。
暴伤封顶取规则键 `crit_dmg_cap=4.0`（400%）；装备/天赋对暴伤上限的加成未接入，归 M4-7。
