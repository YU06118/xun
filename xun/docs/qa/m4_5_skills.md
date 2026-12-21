# M4-5 四流派技能与 16 大招 QA 报告

- 模块：M4-5 四流派技能与大招（技能数据 / 学习升级 / 上阵 / 冷却与酒引 / 战斗 Q/E/R/X 施放 / HUD 技能栏 / 面板技能页签 / 三语本地化）
- 工作目录：`D:\文档\游戏文件\游戏骨架\_wt\m4-5-skills\xun`（worktree `feat/m4-5-skills`，起点 `bfe28a4`，已合入 M4-1~M4-4 与 v1.11 雅咪彩蛋）
- 范围：只在本 worktree 改动；未动主工作树 `xun`，未 push，未合并 main，未改计划书与 `xun_v13`。

## 1. 口径与依据

| 项 | 依据（计划书 v1.11） | 落地位置 |
| --- | --- | --- |
| 每派 10 主动、只有 3 个能上阵、不能跨派混用 | §6.4 行 1209、1213–1216 | `SkillSystem.learn/equip/loadout`；`MAX_ACTIVE=3` |
| 每派 4 大招，第 5/6/7/8 章残酿依次解锁 | §6.5 行 1299、1303–1318 | `skills.csv` 大招行 `unlock_chapter`；`SkillSystem.is_ultimate_unlocked/current_ultimate` |
| 大招倍率 1500/1600/1800/2200%、灵力 60/75/90/120、冷却 45/60/75/90 秒、所需酒 | §6.5 行 1303–1318 | `skills.csv` 大招列 `mult/mp_cost/cooldown/req_wine` |
| 大招须先喝对应酒获得 8 秒「酒引」才能放；冷却 + 灵力双消耗 | §6.5 行 1299 | `SkillSystem.can_cast`（locked / no_guide / cooldown / no_mp 闸门）；`WineEffects.grant_wine_guide`（`GUIDE_TIME=8.0`） |
| 技能 1–5 级倍率系数 100/120/140/165/200% | §6.4.4 行 1294 | `data/numbers/skill_levels.csv`；`SkillSystem.level_ratio/effective_mult` |
| 键位 Q/E/R 主动、X 大招 | §7.1 | `battle_manager._handle_skill_inputs`（动作 `skill_1/2/3`、`ultimate`，InputSetup 已注册） |
| 醉仙酿冷却系数 0.75 | §8.4 / `wine_effects.cooldown_mult` | `SkillSystem.effective_cooldown` 接入 `WineEffects.cooldown_mult()` |

## 2. 改动文件清单

### 新增文件（M4-5 自有）

- `data/numbers/skill_levels.csv`：五级倍率系数表（1.0 / 1.2 / 1.4 / 1.65 / 2.0），5 行。
- `scripts/systems/skill_system.gd`（`class_name SkillSystem`，RefCounted）：流派 / 已学 / 上阵 / 等级 / 倍率 / 闸门 / 冷却 / 酒引查询 / 清洗。
- `scripts/systems/skill_system.gd.uid`：`uid://k8sk3llzq1m`。
- `tests/test_m4_5_skills.gd` + `.uid`：headless 单测，84 条断言。
- `tests/capture_m4_5_skills.gd` + `.uid`：真实窗口探针（opengl3，1920×1080，真实 push_input 键鼠）。
- `docs/qa/screenshots_m4_5/`：4 张实拍截图（见 §6）。

### 共享文件改动点（小而集中，注释标 M4-5）

| 文件 | 改动 |
| --- | --- |
| `data/numbers/skills.csv` | 补全基础四派 40 个主动数值；16 个基础大招口径校验在位；客座四派 32 行原样保留；共 88 行 13 列 |
| `scripts/autoload/game_state.gd` | 新增 `sect / skill_learned / skill_loadout` 字段与 `skill_system` 实例化；`to_dict/from_dict/reset` 往返与旧档容错；新增 `spend_mp`；`sanitize` 清洗表外与越界数据 |
| `scripts/battle/battle_manager.gd` | 新增 Q/E/R 主动位与 X 大招轮询、`cast_active_slot/cast_ultimate/_cast_skill`、集中可替换的 `_skill_damage`（M4-7 将统一到 CombatFormula）；战斗内 `tick` 冷却倒计时；脱战 `reset_battle` 清冷却与酒引；拒绝原因飘字 `_show_skill_reason` |
| `scripts/ui/hud.gd` | 新增底部技能栏 `_build_skill_bar/_refresh_skill_bar` 与内部类 `SkillChip`（3 主动 + 1 大招，键帽 / 名称 / 等级灵力 / 冷却压暗 / 大招酒引倒计时），每帧刷新 |
| `scripts/ui/system_panel.gd` | 新增第 7 个页签「技能」（`TAB_SKILL=6`），独立 `_build_skill_tab/_row_skill_card/_on_skill_pressed/_set_skill_status/_skill_name`；未改动 M4-4 突破与 M4-3 天赋现有逻辑 |
| `scripts/systems/wine_effects.gd` | 新增 `clear_guides()`（只清酒引，保留 buff 与灼烧待触发）；`grant_wine_guide` 同步镜像到 `GameState.wine_buffs` |
| `data/localization/zh_CN.csv` | +12 技能键，数据行 136 → 148 |
| `data/localization/en_US.csv` | +12 技能键，数据行 95 → 107 |
| `data/localization/zh_TW.csv` | +12 技能键，数据行 10 → 22 |
| `tools/validate_data.py` | 技能表契约：四派各 10 主动 + 16 大招、大招倍率/灵力/冷却/酒引/章节口径、`skill_levels` 5 行、zh_CN 行数同步 |
| `tests/validate_data.gd` | 同步上述 GDScript 侧断言 |

## 3. 逐条落地对照

### 3.1 数据齐全性

- 基础四派：剑修 `jianxiu`、酒修 `jiuxiu`、体修 `tixiu`、旁门 `pangmen`，各派 10 主动 + 4 大招，名称对照 §6.4 / §6.5 表。
- 大招 id：`jx_u1..u4` / `jiu_u1..u4` / `tx_u1..u4` / `pm_u1..u4`；主动 id 形如 `jianxiu_a1`。
- 大招口径：倍率 15.0/16.0/18.0/22.0（=1500/1600/1800/2200%），灵力 60/75/90/120，冷却 45/60/75/90 秒，章节 5/6/7/8，`req_wine` 命中 `wines.csv`（烧刀子 / 竹叶青 / 醉仙酿 / 女儿红 / 高粱烧 / 青梅酿 / 雷音酒 / 黄泉酿）。
- 客座四派（司烬客 / 百戏客 / 拆戏人 / 熄炉客）32 行原样保留，其机制结算不在本切片。

### 3.2 学习 / 升级 / 上阵

- 学习：本派主动、未学、章节达标才成功；跨派、重复、未知技能拒绝。
- 上阵：已学主动、同派、未重复、未满 3 位；跨派上阵、第 4 位、重复上阵拒绝；可卸下。
- 升级：已学、未满 5 级、章节达标；5 级再升拒绝。
- 转派：`set_sect` 校验表内存在，清掉上阵位；已学记录保留，按流派过滤展示。

### 3.3 施放闸门（`can_cast`）

- 主动：未学 → `not_learned`；冷却中 → `cooldown`；灵力不足 → `no_mp`。
- 大招：章节未解锁 → `locked`；酒引缺失 → `no_guide`；冷却中 → `cooldown`；灵力不足 → `no_mp`。
- 施放成功：`spend_mp` 扣灵力，挂有效冷却（基础冷却 × `cooldown_mult`），回执带 `mult` 供战斗结算。
- 脱战 / 战斗结束：`reset_battle` 清冷却与酒引；战斗内冷却不随存档往返。

### 3.4 存档往返

- `sect / skill_learned / skill_loadout` 进 `to_dict/from_dict/reset`；旧档缺字段回落默认（剑修、空已学、空上阵）；坏类型（字符串 / 数字）回落空；读档 `sanitize` 丢弃表外技能、等级夹到 1–5、上阵去重夹到 3。

### 3.5 战斗与 UI

- 战斗轮询 `skill_1/2/3`、`ultimate`；主动命中身前扇形 / 近身范围，大招命中全场（首版简化，见 §7）。
- 伤害：攻击 × 技能有效倍率 × 减伤 × 等级压制 × 暴击 × 酒类特攻 × 天赋加成，口径同普攻；集中在 `_skill_damage`，M4-7 统一到 CombatFormula 时只换这一处。
- HUD：3 主动筹码 + 1 大招筹码；大招筹码在无酒引时显示「需先饮酒」，有酒引时显示剩余秒数；冷却中筹码压暗并显示剩余秒。
- 面板技能页签：当前流派、上阵 x/3、主动池 / 流派大招分组；已学 / 上阵 / 未学 / 已解锁 / 未解锁状态徽标；倍率 / 灵力 / 冷却 / 所需酒数值行；学习 / 上阵 / 卸下 / 升级按钮与成功 / 拒绝反馈。

## 4. 测试数字

| 套件 | 结果 |
| --- | --- |
| `tests/test_m4_5_skills.gd`（headless 单测） | pass=84 fail=0 script_err=0 |
| 全量回归 `tests/run_regression.ps1`（19 脚本 + 校验） | pass=1153 fail=0 script_error=0 |
| `tools/validate_data.py` | pass=95 fail=0 |
| `tests/validate_data.gd` | pass=49 fail=0 |
| 真实窗口探针 `capture_m4_5_skills.gd` | pass=6 fail=0；FPS 60.0（max_fps=60）；0 SCRIPT ERROR |

单测覆盖：四派数据齐全与名称、跨派学习 / 上阵拒绝、上阵 3 位、五级倍率、升级逐级与封顶、大招章节解锁、酒引 + 灵力 + 冷却三条件、`cooldown_mult` 0.75 折减、8 秒酒引过期、存档往返、旧档容错与坏类型清洗、空蓝 / 冷却中 / 未学 / 未解锁 / 酒引缺失边界。

## 5. 调参说明

- 主动 / 大招倍率、灵力消耗、冷却、所需酒、解锁章节：改 `data/numbers/skills.csv` 对应列即可，不用动代码。
- 等级倍率系数：改 `data/numbers/skill_levels.csv` 的 `mult_ratio`；表缺失或行号越界回落内置兜底 1.0/1.2/1.4/1.65/2.0。
- 醉仙酿冷却折减：`wine_effects.cooldown_mult()`（有 `cd_reduce` buff 时 1 − 25% = 0.75）。
- 上阵位上限 / 等级上限：`SkillSystem.MAX_ACTIVE=3`、`MAX_LEVEL=5`。

## 6. 截图清单（1920×1080，opengl3）

目录：`D:\文档\游戏文件\游戏骨架\_wt\m4-5-skills\xun\docs\qa\screenshots_m4_5\`

| 文件 | 内容 |
| --- | --- |
| `skill_panel.png` | 系统面板「技能」页签：剑修 · 上阵 3/3，主动池挑灯 / 点星 / 横秋，数值行与卸下 / 升级按钮 |
| `battle_skill_bar.png` | 战斗 HUD 技能栏：Q 挑灯 / E 点星 / R 横秋，X 大招「一剑霜…」无酒引显示「需先饮酒」 |
| `battle_after_q.png` | 按 Q 后：灵力 200→186，Q 筹码冷却 4.9s 压暗，E/R 就绪，X 仍需先饮酒 |
| `battle_after_ult.png` | 战斗内饮酒引后按 X：大招 1350 飘字命中三名敌人，灵力 186→126，X 筹码冷却 44.9s、酒引 5.0s |

## 7. 已知问题 / 遗留（P2）

1. **升级四项闸门未全接**：§6.4.4 要求熟练度、材料、境界、系统强化四项同时满足；首版只做等级 + 章节闸门，熟练度 / 材料 / 境界校验留占位，待材料与熟练度系统接入后补。
2. **主动技能数值为首版默认【待定】**：计划书未逐条给主动倍率 / 灵力 / 冷却，当前按各派定位给差异化默认值（剑修偏高爆发、酒修偏醉拳循环、体修偏霸体近战、旁门偏符咒召唤），desc 标注「首版默认倍率，待调参」，需哲后续按手感定稿。
3. **大招特效未实装**：大招当前按倍率结算范围 / 全场伤害，§6.5 描述里的召唤物（飞剑 / 豆兵 / 鬼影）、环绕自动攻击、眩晕 / 减速 / 中毒叠层、处决斩杀、减伤霸体等特殊效果未做独立机制，只在 `effect/desc` 列留文案。
4. **酒引施放后不消耗**：放大招不扣除酒引，8 秒窗口内可继续按大招（受大招冷却与灵力限制）；是否改为施放即消耗酒引待确认。
5. **客座职业机制未接入战斗结算**：司烬客火粮 / 清明、百戏客纸人 / 无面戏、拆戏人饱胀、熄炉人炉垢等机制只保留数据行，不在本切片结算。
6. **技能伤害公式待 M4-7 统一**：`_skill_damage` 为集中可替换点，后续 CombatFormula 落地后统一替换。

## 8. 待哲确认项

1. 基础四派 40 个主动的首版倍率 / 灵力 / 冷却是否采用当前默认值，还是按计划书手感另行定稿。
2. 大招施放后是否消耗酒引（当前为不消耗，窗口保留到过期）。
3. 客座职业机制（火粮 / 纸人 / 饱胀 / 炉垢 / 清明）与大招特殊特效的落地排期。
