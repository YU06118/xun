# M3-1 十种酒数据与效果引擎 — 验收记录

分支：`feat/m3-wine`　工程：`xun/`　Godot 4.8-stable　日期：2026-12-20

## 1. 改动文件

| 文件 | 改动 |
| --- | --- |
| `scripts/systems/wine_effects.gd` | 新增。`class_name WineEffects`（RefCounted，纯静态/函数式），十种酒效果引擎：apply_wine / tick / 查询接口，数值常量集中在文件顶部 |
| `scripts/autoload/game_state.gd` | 新增 `wine_buffs: Array`、`burn_next_stacks: int`、`statuses: Dictionary`；`_process` 调 `WineEffects.tick(delta)`；`reset()` 清空；`to_dict/from_dict` 持久化并对旧档缺字段做类型容错；新增信号 `wine_buffs_changed` |
| `scripts/player/player.gd` | `get_attack_damage()` 叠加酒攻% + 醉意攻%（只乘一次）；新增 `get_crit_chance()`（基础 crit + 醉意 crit + 酒 crit）；`_physics_process` 移速叠加酒移速% + 醉意移速%；`try_dodge()` 按闪避 buff 口径调整冷却/翻滚窗口 |
| `scripts/main.gd` | `_on_drink_wine_requested` 改为调用 `WineEffects.apply_wine(wine_id, player, 1.0)`；保留醉意、`battle_active_wine`、`wines_drunk`、`QuestManager.report_event`、toast、R1-03 报应逻辑；第二轮删除已无引用的 `_apply_pct_restore` |
| `scripts/battle/battle_manager.gd` | 普攻结算叠加酒攻%、酒暴击%、雷音/黄泉特攻、烧刀子灼烧；灼烧 DoT 在 `_process` 每 0.5s 结算；敌人死亡取消灼烧；灼烧状态头顶火光闪烁；透传 `description` / `faction` 给敌人 |
| `scripts/battle/battle_enemy.gd` | 新增 `description`、`faction`、`burn_stacks`、`burn_time` 字段；`configure` 读取并在重置战斗时清零；`take_damage` 加 `flash` 参数，DoT 传 false 不闪白/不击退 |
| `tests/test_wine_effects.gd` | 新增。headless SceneTree，30s 看门狗；第二轮补挥空返还/命中消耗、faction 特攻用例，共 68 项断言 |
| `tests/capture_m3_01_wine.gd` | 新增。1080p 只读截图脚本（世界饮酒 + 战斗灼烧） |
| `tests/run_m3_01_regression.ps1` | 新增。全量回归驱动脚本，日志落 `docs/qa/logs/m3_01_*.txt` |
| `tests/bench_60fps.gd` | 60FPS 锁帧采样脚本；第二轮加战斗 + 灼烧 2s 采样段 |
| `tools/build_data.py` | 第二轮给 `monsters.csv` / `bosses.csv` 加 `faction` 列（ghost / yinxie / demon / beast / human / none），40 怪 + 8 Boss 逐条映射写死并注入 |
| `tools/validate_data.py` | 第二轮两张表表头同步加 `faction`，并加枚举值校验 |

数据表 `data/numbers/wines.csv` 未改列；两张表 CSV 的 `.import` 保持 `importer="keep"`。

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

`monsters.csv` / `bosses.csv` 新增 `faction` 列，取值 `ghost` 鬼类 / `yinxie` 阴邪 / `demon` 妖类 / `beast` 兽类 / `human` 人 / `none`。雷音酒对 `yinxie` +30%，黄泉酿对 `ghost` +50%；`demon/beast/human/none` 不接受酒特攻。

判定顺序：先读 `BattleEnemy.faction`；faction 为空或 `none` 时才回退到 `enemy_id / display_name / description` 关键字兜底：

- 阴邪类关键字：鬼、魂、傀、尸、魅、魄、祟、妖、邪、蛊、灵、符
- 鬼类关键字：鬼、魂、傀、尸、魅、魄、祟、亡灵

写死映射见 `tools/build_data.py` 的 `MONSTER_FACTION` / `BOSS_FACTION`。交叉验证要点：兵符守卫（`m6_guard`，human）不吃阴邪特攻；水猴子（`m4_watermonkey`，yinxie）、旧梦残影（`m8_olddream`，ghost）能吃到对应特攻。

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
| test_wine_effects（新增） | 68 | 0 | 0 | `docs/qa/logs/m3_01_test_wine_effects.out.txt` |

新增测试覆盖：十种酒逐一生效、上品 ×1.1 且醉意增量不变、重复饮用刷新时长、buff 到期失效、女儿红解毒、忘川醪清空、`to_dict/from_dict` JSON 往返与旧档容错、`reset()` 干净、战斗内攻击加成差值符合 +15% 口径、灼烧 DoT 持续伤害、雷音/黄泉特攻字段判定；第二轮补「普攻挥空返还层数 / 下一击命中才消耗」「兵符守卫不吃阴邪特攻 / 水猴子吃雷音 / 旧梦残影吃黄泉酿」用例。

stderr 复核：除既有 `hud.gd:278` 多边形告警（基线已知问题，不计入）外，无 SCRIPT ERROR / Parse Error / Compile Error。

## 4. 性能

`bench_60fps.gd`（1280×720，opengl3，`--disable-vsync`）两段采样，各预热 15 帧后采样 2s，两段都 ≥57 才退 0：

| 采样段 | 帧/时长 | 帧率 | exit |
| --- | --- | --- | --- |
| world_idle（世界 idle） | 120 frames / 2.00s | **60.0 fps**（Engine.max_fps=60，vsync=0） | 0 |
| battle_burn（3 敌人 + burn_stacks=3、burn_time=4.0） | 121 frames / 2.02s | **60.0 fps** | 0 |

- 日志：`docs/qa/logs/m3_01_bench_60fps.out.txt`

## 5. 截图（1920×1080）

- 世界饮酒：`D:\文档\游戏文件\游戏骨架\xun\docs\qa\screenshots_v3\m3_01_wine_effects.png`
  玩家站酒糟池旁，toast 显示高粱烧「20 秒内攻击 +15%」与烧刀子「下一次普攻附带 3 层灼烧」，醉意 38/100（微醺），报应暗记倒计时可见。
- 战斗灼烧：`D:\文档\游戏文件\游戏骨架\xun\docs\qa\screenshots_v3\m3_01_battle_burn.png`
  三名田埂假人，目标敌人头顶橙红火光（灼烧状态），普攻伤害飘字与 toast 可见；测试断言 `burn_stacks=3`。

## 6. 遗留与口径说明

1. **战败后保留酒 buff / burn_next（有意口径）**：角色死亡不清酒 buff、不清待普攻灼烧层数，与醉意口径一致；战后回到世界仍按剩余时长生效。需要战败清空时再单独改 `GameState.reset` / 战败结算路径。
2. **中毒状态预留**：当前工程没有中毒攻击来源，`statuses` 只预留字典与解毒/清空入口；后续接中毒伤害时往 `statuses["poison"] = true` 写入即可。
3. **醉仙酿冷却**：技能（Q/E/R）未实装，`cooldown_mult()` 已暴露，M4 技能系统直接读取；本轮不做冷却逻辑。
4. **阵营判定**：优先读数据表 `faction` 列，关键字仅作空值兜底；关键字表集中在 `wine_effects.gd` 顶部，调词不改调用方。
5. **闪避 buff 口径**：`+20%` 落地为翻滚冷却 ×0.8、无敌/翻滚窗口 ×1.2（常量 `DODGE_COOLDOWN_MULT / DODGE_DURATION_MULT`），测试断言接口与时长，未断言无敌帧时长数值。
6. **未做 M3-2 ~ M3-5**：喝酒动作、快捷栏 UI、醉意滤镜/五档表现、GhostManager/复苏度/祟醒、酿酒小游戏均未触碰。
7. `docs/qa/_crop/`、`docs/qa/logs/final/` 未纳入本次提交。

## 7. 第二轮交叉验证处置记录（commit 消息：`fix(m3-1): 处置交叉验证 P1/P2…`）

| 编号 | 级别 | 处置 |
| --- | --- | --- |
| P1-1 | 必修 | 普攻改为命中至少一个敌人才消耗预留灼烧并挂 DoT；挥空把层数留在 `GameState.burn_next_stacks`，下一击继续可用。测试补「挥空返还 / 命中消耗」用例 |
| P2-1 | 优化 | 两张表加 `faction` 列，40 怪 + 8 Boss 逐条写死；`WineEffects` 特攻接口优先读 faction，关键字兜底；`battle_enemy` 从配置带入 faction；补兵符守卫/水猴子/旧梦残影用例 |
| P2-2 | 口径 | 战败保留酒 buff / burn_next 记为有意口径，见本节第 1 条 |
| P2-3 | 优化 | `WineEffects.tick` 仅在有 buff 到期移除（实际变化）时 emit `wine_buffs_changed`，不再每帧发 |
| P2-4 | 清理 | grep 确认无引用后删除 `main.gd` 的 `_apply_pct_restore` |
| P2-5 | 表现 | `take_damage` 加 `flash` 参数，DoT 传 false 不闪白/不击退；DoT 结算出小额灼烧伤害飘字（普通字号，非暴击大字） |
| P2-6 | 性能 | bench 加战斗 + 灼烧 2s 采样段，两段都 ≥57 才退 0；实测两段均 60.0 fps |

数据校验：`python tools/build_data.py` → `python tools/validate_data.py`（0 错误 0 警告）→ headless `tools/validate_data.gd`（0 错误）。
