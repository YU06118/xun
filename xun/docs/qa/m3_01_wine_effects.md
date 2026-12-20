# M3-1 十种酒数据与效果引擎 — 验收记录

分支：`feat/m3-wine`　工程：`xun/`　Godot 4.8-stable　日期：2026-12-20

## 1. 改动文件

| 文件 | 改动 |
| --- | --- |
| `scripts/systems/wine_effects.gd` | 新增。`class_name WineEffects`（RefCounted，纯静态/函数式），十种酒效果引擎：apply_wine / tick / 查询接口，数值常量集中在文件顶部 |
| `scripts/autoload/game_state.gd` | 新增 `wine_buffs: Array`、`burn_next_stacks: int`、`statuses: Dictionary`；`_process` 调 `WineEffects.tick(delta)`；`reset()` 清空；`to_dict/from_dict` 持久化并对旧档缺字段做类型容错；新增信号 `wine_buffs_changed` |
| `scripts/player/player.gd` | `get_attack_damage()` 叠加酒攻% + 醉意攻%（只乘一次）；新增 `get_crit_chance()`（基础 crit + 醉意 crit + 酒 crit）；`_physics_process` 移速叠加酒移速% + 醉意移速%；`try_dodge()` 按闪避 buff 口径调整冷却/翻滚窗口 |
| `scripts/main.gd` | `_on_drink_wine_requested` 改为调用 `WineEffects.apply_wine(wine_id, player, 1.0)`；保留醉意、`battle_active_wine`、`wines_drunk`、`QuestManager.report_event`、toast、R1-03 报应逻辑；`_apply_pct_restore` 保留作兜底，未再被主路径调用 |
| `scripts/battle/battle_manager.gd` | 普攻结算叠加酒攻%、酒暴击%、雷音/黄泉特攻、烧刀子灼烧；灼烧 DoT 在 `_process` 每 0.5s 结算；敌人死亡取消灼烧；灼烧状态头顶火光闪烁；透传 `description` 给敌人 |
| `scripts/battle/battle_enemy.gd` | 新增 `description`、`burn_stacks`、`burn_time` 字段；`configure` 读取并在重置战斗时清零 |
| `tests/test_wine_effects.gd` | 新增。headless SceneTree，30s 看门狗，60 项断言 |
| `tests/capture_m3_01_wine.gd` | 新增。1080p 只读截图脚本（世界饮酒 + 战斗灼烧） |
| `tests/run_m3_01_regression.ps1` | 新增。全量回归驱动脚本，日志落 `docs/qa/logs/m3_01_*.txt` |
| `tests/bench_60fps.gd` | 60FPS 锁帧采样脚本（本轮随模块纳入版本管理） |

数据表 `data/numbers/wines.csv` 未改列；`tools/build_data.py` / `validate_data` 未改动。

## 2. 口径与常量（出处：计划书 §8.2 / §8.4）

| 常量 | 值 | 说明 |
| --- | --- | --- |
| `QUALITY_TOP_MULTIPLIER` | 1.1 | 上品品质倍率；回复百分比、buff 数值、灼烧层数均乘它，层数向下取整；醉意增量不受品质影响 |
| `BURN_STACKS_MAX` | 9 | 灼烧叠加上限 |
| `BURN_DPS_PER_STACK` | 2.0 | 每层灼烧每秒伤害 |
| `BURN_DURATION` | 4.0 | 灼烧持续秒数，再次命中刷新时长 |
| `BURN_TICK` | 0.5 | 战斗 DoT 结算间隔（秒） |
| `THUNDER_VS_YINXIE` | 0.30 | 雷音酒对阴邪类 +30%，持续 30s |
| `GHOST_SLAYER_BONUS` | 0.50 | 黄泉酿对鬼类 +50%，持续 30s |
| `COOLDOWN_MULT` | 0.75 | 醉仙酿技能冷却 ×0.75，持续 20s；技能系统未实装，当前只暴露查询接口供 M4 接入 |
| `DODGE_BONUS` | 0.20 | 竹叶青闪避 +20%，持续 15s |
| `DODGE_COOLDOWN_MULT` | 0.8 | 闪避 buff 落地口径：翻滚冷却 ×0.8 |
| `DODGE_DURATION_MULT` | 1.2 | 闪避 buff 落地口径：无敌/翻滚窗口 ×1.2 |

### 十种酒逐条口径

| wine_id | 名称 | effect_type | 数值 | 持续 |
| --- | --- | --- | --- | --- |
| wine_crude | 浊酒 | heal | 回复 25% 生命 | 消耗型 |
| wine_greenplum | 青梅酿 | mp | 回复 30% 灵力 | 消耗型 |
| wine_nverhong | 女儿红 | heal_cleanse | 回复 40% 生命并清空负面状态 | 消耗型 |
| wine_wangchuan | 忘川醪 | cleanse_full | 回满生命/灵力、醉意清零、清空酒 buff/灼烧/负面状态 | 消耗型 |
| wine_sorghum | 高粱烧 | attack_pct | 攻击 +15% | 20s |
| wine_bamboo | 竹叶青 | dodge | 闪避 +20% | 15s |
| wine_zhuixian | 醉仙酿 | cooldown | 技能冷却 −25% | 20s |
| wine_leiyin | 雷音酒 | thunder | 攻击带雷，对阴邪 +30% | 30s |
| wine_huangquan | 黄泉酿 | ghost_slayer | 对鬼类 +50% | 30s |
| wine_shaodaozi | 烧刀子 | burn_next | 下一次普攻附带 3 层灼烧 | 消耗型 |

### 阵营判定口径

`monsters.csv` 目前没有独立分类列。判定字段为 `monster_id / name / description`（BattleEnemy 上对应 `enemy_id / display_name / description`），按关键字匹配：

- 阴邪类关键字：鬼、魂、傀、尸、魅、魄、祟、妖、邪、蛊、灵、符
- 鬼类关键字：鬼、魂、傀、尸、魅、魄、祟、亡灵

后续若给怪物表加 `tags` 列，替换 `_is_yinxie / _is_ghost` 即可，调用方不动。

### 结算路径口径（避免重复乘）

- 世界路径：`player.get_attack_damage()` 一次性算出「基础攻击 ×（1 + 酒攻% + 醉意攻%）」；`get_crit_chance()` 汇总暴击。
- 战斗路径：BattleManager 收到的 `damage` 已是含酒/醉意的基础值；manager 只做防御减伤、等级压制、暴击、酒类特攻、雷音/黄泉特攻与灼烧，不再二次乘酒攻%/醉意攻%。暴击判定与现有代码一致，不重复叠加。
- 持续 buff 由 `GameState._process` 每帧扣减 `remaining`，到期移除；同源重复饮用刷新数值与剩余时长，不重复登记。

## 3. 测试结果

全量 headless 回归（`tests/run_m3_01_regression.ps1`），全部 exit=0：

| 测试 | 通过/检查 | 失败 | exit | 日志 |
| --- | --- | --- | --- | --- |
| qa_smoke | 179 | 0 | 0 | `docs/qa/logs/m3_01_qa_smoke.out.txt` |
| run_smoke | 36 | 0 | 0 | `docs/qa/logs/m3_01_run_smoke.out.txt` |
| test_player | 52 | 0 | 0 | `docs/qa/logs/m3_01_test_player.out.txt` |
| test_world | 86 | 0 | 0 | `docs/qa/logs/m3_01_test_world.out.txt` |
| test_battle | 39 | 0 | 0 | `docs/qa/logs/m3_01_test_battle.out.txt` |
| test_ui | 48 | 0 | 0 | `docs/qa/logs/m3_01_test_ui.out.txt` |
| test_fx | 46 | 0 | 0 | `docs/qa/logs/m3_01_test_fx.out.txt` |
| test_world_visual | 36 | 0 | 0 | `docs/qa/logs/m3_01_test_world_visual.out.txt` |
| test_actor_visual | PASS | 0 | 0 | `docs/qa/logs/m3_01_test_actor_visual.out.txt` |
| test_screen_labels | 41 | 0 | 0 | `docs/qa/logs/m3_01_test_screen_labels.out.txt` |
| test_pool_shader | 28 | 0 | 0 | `docs/qa/logs/m3_01_test_pool_shader.out.txt` |
| test_soul_loss | 75 | 0 | 0 | `docs/qa/logs/m3_01_test_soul_loss.out.txt` |
| test_wine_effects（新增） | 60 | 0 | 0 | `docs/qa/logs/m3_01_test_wine_effects.out.txt` |

新增测试覆盖：十种酒逐一生效、上品 ×1.1 且醉意增量不变、重复饮用刷新时长、buff 到期失效、女儿红解毒、忘川醪清空、`to_dict/from_dict` JSON 往返与旧档容错、`reset()` 干净、战斗内攻击加成差值符合 +15% 口径、灼烧 DoT 持续伤害、雷音/黄泉特攻字段判定。

stderr 复核：除既有 `hud.gd:278` 多边形告警（基线已知问题，不计入）外，无 SCRIPT ERROR / Parse Error / Compile Error。

## 4. 性能

`bench_60fps.gd`（1280×720，opengl3，`--disable-vsync`）：

- 结果：120 frames / 2.00s → **60.0 fps**（Engine.max_fps=60，vsync=0），exit=0，达标线 ≥57。
- 日志：`docs/qa/logs/m3_01_bench60.out.txt`

## 5. 截图（1920×1080）

- 世界饮酒：`D:\文档\游戏文件\游戏骨架\xun\docs\qa\screenshots_v3\m3_01_wine_effects.png`
  玩家站酒糟池旁，toast 显示高粱烧「20 秒内攻击 +15%」与烧刀子「下一次普攻附带 3 层灼烧」，醉意 38/100（微醺），报应暗记倒计时可见。
- 战斗灼烧：`D:\文档\游戏文件\游戏骨架\xun\docs\qa\screenshots_v3\m3_01_battle_burn.png`
  三名田埂假人，目标敌人头顶橙红火光（灼烧状态），普攻伤害飘字与 toast 可见；测试断言 `burn_stacks=3`。

## 6. 遗留与口径说明

1. **中毒状态预留**：当前工程没有中毒攻击来源，`statuses` 只预留字典与解毒/清空入口；后续接中毒伤害时往 `statuses["poison"] = true` 写入即可。
2. **醉仙酿冷却**：技能（Q/E/R）未实装，`cooldown_mult()` 已暴露，M4 技能系统直接读取；本轮不做冷却逻辑。
3. **阵营关键字判定**：怪物表无分类列，现按名称/描述关键字匹配；关键字表集中在 `wine_effects.gd` 顶部，调词不改调用方。
4. **闪避 buff 口径**：`+20%` 落地为翻滚冷却 ×0.8、无敌/翻滚窗口 ×1.2（常量 `DODGE_COOLDOWN_MULT / DODGE_DURATION_MULT`），测试断言接口与时长，未断言无敌帧时长数值。
5. **未做 M3-2 ~ M3-5**：喝酒动作、快捷栏 UI、醉意滤镜/五档表现、GhostManager/复苏度/祟醒、酿酒小游戏均未触碰。
6. `docs/qa/_crop/`、`docs/qa/logs/final/` 未纳入本次提交。
