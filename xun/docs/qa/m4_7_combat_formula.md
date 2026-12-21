# M4-7 战斗公式与 CSV 调参 QA 报告

- 模块：M4-7 战斗公式与 CSV 调参（普攻/技能伤害、防御减伤、等级压制、暴击倍率、异常叠层、酒类特攻、伤害浮动/取整口径，全部规则值入 CSV）
- 工作目录：`D:\文档\游戏文件\游戏骨架\_wt\m4-7-combat-formula`（worktree `feat/m4-7-combat-formula`，起点 bfe28a4，已合入 M4-1~M4-4 与 v1.11 雅咪彩蛋）
- 探针存档：仅用槽 4，跑完清理；未触碰主工作树 `xun`，未 push，未合并 main，未改计划书与 `xun_v13`。
- 本轮结论：**有条件通过**，无 P0；回归全绿、0 SCRIPT ERROR；遗留 P2 见 §7。

## 1. 口径与依据（对照计划书 v1.11 原文）

| 项 | 计划书原文 | 落地位置 |
| --- | --- | --- |
| 普攻伤害 | §6.7 行876：攻击 × 100% × (1 − 减伤率) × 暴击倍率 × 等级压制 × 克制倍率 | `CombatFormula.calc_hit` / `calc_player_hit` |
| 技能伤害 | §6.7 行877：攻击 × 技能倍率 × (1 − 减伤率) × 暴击倍率 × 等级压制 × 克制倍率 | 同上，`skill_mult` 入参（M4-5 技能未实现，接口预留） |
| 防御减伤 | §6.7 行878：防御 / (防御 + 同级标准防御 × 3)，上限 75%；表73 行1533 减伤封顶 75% | `CombatFormula.defense_reduction`；`defense_standard_mult=3`、`defense_reduction_cap=0.75` 入 CSV |
| 等级压制 | §6.7 行879：每差 1 级 ±1.5%，上限 ±30% | `CombatFormula.level_penalty_mult`；`level_penalty_per_level=0.015`、`level_penalty_cap=0.30` 入 CSV |
| 暴击倍率 | §6.7 行880：基础 250%，装备/天赋可提至 400%；表73 行1531 暴伤封顶 400% | `CombatFormula.crit_multiplier`；`crit_base_mult=2.5`、`crit_dmg_cap=4.0` 入 CSV |
| 酒类特攻 | §7.5 行913、§7.6 行925：对应酒 +50%；标签命中同类目标加成 | `CombatFormula.weak_wine_multiplier`；`weak_wine_bonus=0.50` 入 CSV |
| 灼烧叠层 | §7.6 行921：上限 5 层，持续 5 秒，每层每秒攻击力 1.5% | CSV `burn_max_stacks` / `burn_duration` / `burn_dps_per_stack`；`apply_stacks` / `dot_damage` |
| 中毒叠层 | §7.6 行922：上限 10 层，持续 8 秒，每层每秒攻击力 0.8% | CSV `poison_max_stacks` / `poison_duration` / `poison_dps_per_stack` |
| 同级标准防御 | §6.7 表47：一酌 1 级基准防御 40，9 级约 100 | `CombatFormula.standard_defense`；`standard_def_base=40`、`standard_def_per_level=7.5` 入 CSV |

### 1.1 计划书未写、按默认值落地的口径【待定】

| 项 | 现状 | 默认值来源 |
| --- | --- | --- |
| 伤害浮动 | `variance_pct=0.0`，即无浮动；接口 `variance_factor(roll)` 已预留，改 CSV 即可开浮动 | 计划书未写浮动区间；保守取 0，不改变既有伤害分布 |
| 取整 | 四舍五入，伤害下限 1 点 | 沿用战斗管理器既有结算口径（`maxi(1, int(round(...)))`） |
| 标准防御线性增量 7.5/级 | 表47 只给 1 级 40、9 级约 100；线性插值由既有实现沿用 | 既有 `battle_manager` 常量口径，CSV 可调 |

## 2. 改动文件清单

### 新增文件

- `data/numbers/combat_rules.csv`：战斗规则调参表，16 行（表头 `key,value,desc`）；缺表/缺键时 `CombatFormula` 回落脚本默认值并 `push_warning`，不崩溃。
- `scripts/systems/combat_formula.gd`（`class_name CombatFormula`）：统一公式实现。公开接口：
  - `standard_defense(level)`、`defense_reduction(defense, standard_def)`、`level_penalty_mult(att_lv, def_lv)`、`crit_multiplier(crit_dmg)`、`weak_wine_multiplier(weak_wine, active_wine, target_tags, attacker_tags)`、`variance_factor(roll)`、`round_damage(value)`、`apply_stacks(cur, add, max)`、`dot_damage(attack, stacks, ratio, tick)`
  - `calc_hit(p)`、`calc_player_hit(...)`、`calc_enemy_hit(...)`、`apply_damage(target, damage, from_pos, flash)`
  - 测试注入：`set_rules_override(d)` / `clear_rules_override()`；规则读取链：注入 > CSV 缓存 > 脚本默认值
- `tests/test_m4_7_combat_formula.gd`：headless 单测，43 条断言（覆盖见 §5.1）。
- `tests/capture_m4_7_combat_formula.gd`：真实窗口探针（opengl3，1920×1080）。
- `docs/qa/screenshots_m4_7/`：3 张实拍截图（见 §6）。

### 共享文件改动点（小而集中）

| 文件 | 改动 |
| --- | --- |
| `scripts/battle/battle_manager.gd` | 玩家普攻、敌人攻击结算改走 `CombatFormula`；删除内联常量 `BASE_DEFENSE/DEF_PER_LEVEL/CRIT_MULT`；同级标准防御委托 `CombatFormula.standard_defense`；灼烧 DoT 比例改读 CSV；醉意/酒 buff/天赋动态加成仍汇总进 `extra_mult` 乘区，叠加顺序与既有口径等价；敌人不 roll 暴击（沿用既有） |
| `scripts/systems/wine_effects.gd` | 新增 `active_wine_id()`（最近一次成功饮用的酒 id，内存态）、`active_tags()`（当前 buff 标签并集）；`clear()` 一并清空；`apply_wine` 成功后记录酒 id |
| `tools/validate_data.py` | 新增 `combat_rules.csv` 契约（3 列、16 行）与 16 个规则键集合齐全校验 |
| `tests/validate_data.gd` | `combat_rules.csv` 行数 16 同步校验 |

### 自动生成产物（非手写）

`combat_rules.csv.import`、三个新脚本 `.gd.uid`、三张截图 `.png.import`；`.translation` 旁车与既有惯例一致，不入库。

## 3. 公式与样例复算

### 3.1 减伤与等级压制（手算对齐单测）

| 场景 | 计算式 | 结果 |
| --- | --- | --- |
| 零防御、同等级、不暴击，攻击 120 | 120 × (1 − 0) × 1.0 × 1.0 | 120 |
| 防御 70 = 标准防御 70（5 级） | 70 / (70 + 70×3) = 0.25；120 × 0.75 | 90 |
| 防御 100000，标准防御 70 | 减伤夹到 0.75；120 × 0.25 | 30 |
| 攻击方 10 级 vs 防御方 1 级 | 1 + 9 × 0.015 | 1.135 |
| 攻击方 1 级 vs 防御方 21 级 | 1 − 20 × 0.015，夹到 −0.30 | 0.70 |
| 攻击方 21 级 vs 防御方 1 级 | 1 + 20 × 0.015，夹到 +0.30 | 1.30 |

### 3.2 暴击与特攻

| 场景 | 计算式 | 结果 |
| --- | --- | --- |
| 暴伤 2.5，命中 | 2.5 × 基础 | 250% |
| 暴伤 5.0，命中 | 夹到 4.0 | 400% 封顶 |
| 未暴击 | — | 倍率 1.0 |
| 弱点酒 = 当前饮用酒 | 1 + 0.50 | 1.50 |
| 标签命中（鬼 / 阴邪） | 1 + 0.50 | 1.50 |
| 不匹配 | — | 1.00 |

### 3.3 改 CSV 不改代码能改伤害（单测注入覆盖）

- 把 `level_penalty_per_level` 改为 0.02：10 级 vs 1 级压制 = 1 + 9 × 0.02 = 1.18；攻击 100 命中伤害 = 118。
- 把 `weak_wine_bonus` 改为 0.25：特攻倍率 = 1.25。
- 把 `variance_pct` 改为 0.10：浮动系数在 0.90 ~ 1.10 之间；默认 0 时恒为 1.0。

### 3.4 DoT 样例

- 灼烧 3 层、拍长 0.5s、每层 1.5%：100 × 3 × 0.015 × 0.5 = 2.25 → 取整 2；0 层 DoT 为 0。

## 4. 接入核对

- 玩家普攻：`battle_manager._on_player_attack_requested` 汇总醉意/酒 buff 乘区（`WineEffects.get_damage_multiplier`）与天赋动态加成（`talent_system.dynamic_attack_mult`）作为 `extra_mult`；暴击率优先读玩家 `get_crit_chance()`（0~100 折算 0~1），桩玩家回退 `GameState.current_crit_rate()`；暴伤读 `GameState.crit_dmg`。
- 敌人攻击：`calc_enemy_hit`，敌方不 roll 暴击；减伤用玩家 `GameState.defense`，等级压制用双方等级。
- 既有回归未改弱：`test_battle_exp`、`test_intox_stats`、`test_wine_effects` 等 18 个既有测试脚本全部通过；未发现既有测试断言旧公式具体数值需要改写。

## 5. 门禁结果

| 门禁 | 结果 | 说明 |
| --- | --- | --- |
| `pwsh -File tests/run_regression.ps1` | **1101 pass / 0 fail / 0 script_error** | 18 个 `test_*.gd` + `validate_data.gd`；新增 `test_m4_7_combat_formula.gd` 43 条断言 |
| `python tools/validate_data.py` | **94 pass / 0 fail** | 新增 `combat_rules.csv` 契约与键集合校验 |
| `tests/validate_data.gd` | **38 pass / 0 fail** | `combat_rules.csv` 行数 16 同步 |
| 新增 headless 单测 | **43 pass / 0 fail** | 见 §5.1 |
| 实机探针 | **3 pass / 0 fail**，0 SCRIPT ERROR | 见 §6 |

### 5.1 新测试覆盖（test_m4_7_combat_formula.gd）

1. 普攻公式手算对齐：零防御同等级 120；防御 = 标准防御减伤 25% → 90。
2. 减伤 75% 封顶：超高防御减伤 0.75，伤害 30。
3. 等级压制：+13.5%、−30% 封顶、+30% 封顶。
4. 暴击：250% 基础、400% 封顶、未暴击 1.0。
5. 异常叠层：5 层灼烧封顶、10 层中毒封顶、负数回落 0。
6. 酒类特攻：酒 id 匹配 +50%、无当前酒不加成、标签命中 +50%、标签不命中不加成。
7. 改 CSV 生效：注入 2%/级与 25% 特攻后结果随表变化；命中伤害 118。
8. 空表/缺键兜底：缺键回落传入兜底值；标准防御 1 级回落 40；真实 CSV 载入 0.50 / 4.0 / 5 层 / 10 层。
9. 取整与下限：2.4→2、2.6→3、0.4→1。
10. 浮动：默认 1.0；注入 10% 后 0.90 / 1.10。
11. DoT：3 层 0.5s 拍伤害 2；0 层为 0。
12. 敌方结算：伤害为正、不暴击、暴伤倍率 1.0。

## 6. 实机探针与截图

- 运行参数：`--rendering-driver opengl3 --resolution 1920x1080`，RTX 3050 Laptop / OpenGL 3.3 / max_fps=60 / vsync 开；真实键鼠 `push_input`。
- 探针流程：主菜单 → 大世界 → 第一处遭遇点开战 → 冻结敌方 AI → 普攻目标多次 → 采样空闲/战斗 FPS。
- 实测：目标 lv1、atk120、def40、hp3000；第一击 hp 3000 → 2820；后续暴击飘字 225（= 非暴 90 × 2.5，与 250% 口径一致）。
- FPS：空闲 **60.0 fps**（73 帧 / 1.22s）；战斗 **51.3 fps**（67 帧 / 1.31s）。战斗段未达 60 目标，采样窗口短且含飘字/震屏/连续结算，公式计算本身无重负载；列 P2-1 后续观察。
- 探针说明：`_attack_enemy` 内 `try_attack` 与显式 `_on_player_attack_requested` 各结算一次，血量差值按两次计；属探针驱动方式，非游戏内重复伤害。

| 截图（绝对路径） | 内容 | 核对结论 |
| --- | --- | --- |
| `D:\文档\游戏文件\游戏骨架\_wt\m4-7-combat-formula\xun\docs\qa\screenshots_m4_7\battle_field.png` | 战场开场：3 个田埂假人就位，玩家与血条/醉意栏正常 | 场景/控件无贴图缺失、无默认灰黑控件；0 SCRIPT ERROR |
| `D:\文档\游戏文件\游戏骨架\_wt\m4-7-combat-formula\xun\docs\qa\screenshots_m4_7\battle_hit_first.png` | 第一击后：目标血条下降，伤害飘字 90 | 伤害生效；减伤/同级口径下数值与公式一致 |
| `D:\文档\游戏文件\游戏骨架\_wt\m4-7-combat-formula\xun\docs\qa\screenshots_m4_7\battle_hit_after_combo.png` | 连击后：暴击飘字「暴击 225」 | 暴击链路经 `CombatFormula` 结算；225 = 90 × 2.5，250% 口径一致 |

## 7. 遗留与边界（P2）

- **P2-1 战斗 FPS**：探针战斗段 51.3 FPS，低于 60 目标；空闲段 60.0。本切片未做性能剖析，后续结合真实连打与场景负载复查是否为飘字/震屏/敌人 AI 所致。
- **P2-2 中毒 DoT 未接入战斗循环**：中毒叠层参数已入 CSV，`dot_damage` 口径就位；现有战斗循环只 tick 灼烧，中毒 DoT 结算待异常状态系统切片接入。
- **P2-3 灼烧 DoT 未乘触发时攻击力**：既有实现按 `层数 × 每层比例 × 拍长` 结算，未乘 `pending_burn_atk`；与计划书「每层每秒攻击力 1.5%」字面口径有偏差，沿用既有行为未改，待异常系统重做时对齐。
- **P2-4 酒类特攻 wine_tag 直匹配占位**：`active_wine_id` 记录最近饮用酒；技能/饮酒状态正式接入前，`wine_tag` 直匹配链路为占位，标签特攻沿用 `WineEffects` 既有乘区（雷音/阴邪、黄泉/鬼）。
- **P2-5 技能倍率接口预留**：`calc_hit` 支持 `skill_mult`，M4-5 技能系统未实现；当前普攻 `skill_mult=1.0`。
- **P2-6 伤害浮动默认关闭**：`variance_pct=0.0`；计划书未写浮动区间，开启前需先定口径（区间、取值方式）。

## 8. 待哲确认项

1. 伤害浮动区间与取值方式（当前默认关闭，无浮动）。
2. 同级标准防御是否沿用线性插值 40 + 7.5×(等级−1)，还是改按各境界表逐档取值。
3. 灼烧 DoT 是否按计划书乘「触发时攻击力」（当前沿用既有不乘口径，见 P2-3）。
4. 中毒 DoT 接入战斗循环的排期（当前参数就位、结算未接，见 P2-2）。
