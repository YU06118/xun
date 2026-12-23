# 2.5D 高度分层（B 方案）接入记录

分支：`feat/height-layer-b`（工作树 `D:\文档\游戏文件\_worktrees_xun\height-b`，基于 `local/main-final@4773486`）
范围：只做 B 方案高度分层，不含方案 A 体力系统（体力由哲另行实现）。

## 改动清单

- 新增 `scripts/systems/height_rules.gd`：`HeightRules` 纯函数核心（层高 56、0/1/2 层、单向平台落地、支撑面、高度带重叠、影子缩放、视觉投影、`load_area_platforms`、`move_profile`、`body_height_for_kind`）。
- 新增 `data/world/platforms.csv`：area_01 world 3 个平台（p_a1_w1 / p_a1_w2 一层，p_a1_w3 二层）+ area_01 battle 2 个平台（p_a1_b1 一层，p_a1_b2 二层）。只填 `area_01` 与 1 个战斗场地，按里程碑 M3。
- 新增 `data/numbers/height_moves.csv`：只留 `owner_id=b7h` 占位行（`height_tag` 留空 → `legacy_all`）。按 §3.6 放在 `data/numbers/`。
- 新增 `scripts/world/platform_canvas.gd`：白盒平台绘制节点（顶面、侧面厚度、护栏；按地面 y 排序；z_index=-1，位于静态层 -2 与实体层 2 之间）。
- 修改 `scripts/player/player.gd`：`support_height / _current_platform_id / body_height / _platforms / height_system_enabled`、`set_platforms()`、`_integrate_vertical` 走 `HeightRules.resolve_vertical`、`_land(ground_h=0)` / `notify_grounded(ground_h=0)`、`is_in_air()`、离台下落、绘制投影（人物/影子/残影/尘土）、`_face_nearest_enemy` 高度过滤、`take_damage` 支持 `source.height_ok=false` 直接返回。
- 修改 `scripts/battle/battle_manager.gd`：`_platforms / height_system_enabled`、`start_battle` 加载场地平台并注入、普攻 `ground_melee`/`air_attack` 过滤、技能 `air_cast=0` 离地拦截（不扣蓝不挂冷却，提示“需落地施放”）与 `height_tag` 命中过滤、敌人攻击按 `current_move_id`/`attack_height_tag` 查标签过滤（不通过不进入 YamiSystem）、统一入口 `apply_enemy_hit_to_player(enemy, move_id, source)`、表现锚点 `-z_height`。
- 修改 `scripts/battle/battle_enemy.gd`：垂直字段与 `configure` 读取 `height_mode/body_height/hover_height/move_id/spawn_h`、ground/boss_jumper 走 `resolve_vertical`、flyer 靠近 `hover_height`、ground 不跨高于 `z_height+8` 的平台、起手写入 `current_move_id/attack_height_tag`、人物与血条名牌随 `-z_height` 上移、影子留在支撑面并缩放。
- 修改 `scripts/world/world_area.gd`：按区域加载平台、`get_platforms()`、`get_support_height()`、`_spawn_player` 注入平台表、`switch_area` / `reset_world` 重载并重新注入、`_build_layers` 创建 `PlatformCanvas`。
- 修改 `scripts/autoload/data_tables.gd`：`_SUBDIRS` 追加 `world`。
- 修改 `data/index.json`：注册 `platforms` 与 `height_moves`。
- 修改 `data/numbers/skills.csv`：末尾追加 `height_tag`（空）、`air_cast`（默认 1），原内容未改。
- 修改 `data/numbers/monsters.csv`：末尾追加 `height_mode`（默认 `ground`）、`body_height`（空 → 按 kind 默认 64/76/110），原内容未改。
- 修改 `tests/validate_data.gd`：新增 platforms 表头/列/场景/layer 范围/area_01 覆盖、height_moves 表头与 b7h 占位行、skills 15 列与 air_cast 取值、monsters 15 列与 height_mode 取值、index.json 注册检查。
- 新增测试：`tests/test_height_rules.gd`（46）、`tests/test_player_height.gd`（34）、`tests/test_battle_height.gd`（33）、`tests/test_world_platforms.gd`（20）。

## 回归结果（Godot 4.8 stable headless）

新测试与数据校验：

| 脚本 | RESULT |
| --- | --- |
| test_height_rules | pass=46 fail=0 |
| test_player_height | pass=34 fail=0 |
| test_battle_height | pass=33 fail=0 |
| test_world_platforms | pass=20 fail=0 skip=0 |
| validate_data | pass=94 fail=0 |

旧脚本全部通过（35 个 `test_*.gd`，均 fail=0）：test_b7_boss_mechanics 115、test_b8_battle_flow 34、test_b8_boss_mechanics 104、test_battle_exp 28、test_e1_e2_faces_fire 133、test_e3_e6_trial 84、test_ya_mimi 56、test_m3b_world 25、test_m3b_revive_frenzy 50、test_quest_flow 39、test_save_load 32、test_state_core 23、test_rule_book 34、test_ext_minigames_dice 38、test_ext_minigames_farming 28、test_ext_minigames_fishing 19、test_intox_stats 36、test_m3c_brewing_panel 15、test_m3c_brewing 87、test_m3c_drink_quality 7、test_m4_1_realm 146、test_m4_2_stats 148、test_m4_3_talent 137、test_m4_4_breakthrough 115、test_m4_5_skills 84、test_m4_6_equipment 156、test_m4_7_combat_formula 43、test_m5_content 601、test_m5_minigames_ui 114、test_m6_story 112、test_m7_audio 90、test_m7_l10n 33、test_wine_effects 42、test_v113_actions 70、test_v114_combat_rules 68。

运行方式：

```
& "D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe" --headless --path "D:\文档\游戏文件\_worktrees_xun\height-b\xun" --script res://tests/test_height_rules.gd
```

## 未做 / 遗留

- M4（给 B7/B8 具体招式填 `ground_melee/slam/low_sweep`）未启用，`height_moves.csv` 只有 b7h 占位行；当前所有旧招式走 `legacy_all`，与旧版行为一致。
- 平台为白盒色块，未并入 `world_scene_painter.gd` / `world_props_painter.gd`（按文档留到打磨阶段）；未跑 60fps 基准与全场景截图检查。
- `battle_enemy_painter.gd` 内部自带的敌人影子未改，程序化模式离地时已在支撑面补画一层影子；B7 眼核/封坛飘字等个别敌人侧特效锚点仍在地面落点（当前敌人都在地面，画面不变）。
- 技能 `height_tag` 命中过滤已接入，但新测试只专门覆盖 `air_cast=0` 离地拦截；现有技能全部空标签 `legacy_all`。
- 关闭开关：`height_system_enabled=false` 时不加载平台、高度过滤放行、玩家视觉偏移归零，等价 v1.14 行为。