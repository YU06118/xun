# 第三轮验收报告：高清文字层 · 失魂报应 · 酒糟池水体 Shader

日期：2026-12-20
工程：`D:\文档\游戏文件\游戏骨架\xun`（Godot 4.8 stable，gl_compatibility / opengl3）
状态：工作区改动，**未 git commit / push**。

## 1. 结论

三项工作全部落地并通过独立交叉验证与全量回归，可以交付：

1. **高清屏幕空间文字层**：自测 41/41；1080p 截图验收通过，并修掉了两处观感问题（受击瞬间未隐名导致伤害飘字压住名牌、飘字描边过粗糊字）。
2. **R1-03 失魂报应（P1_haunt）**：暗记到期爆发后真实生效——醉意 +15（上限 100）、受伤 ×1.2（世界与战斗路径各只乘一次）、画面去饱和偏冷灰、HUD 持续态角标；土地庙上香消账后全部恢复；未爆暗记与已爆失魂都写进存档。自测 75/75，真实渲染验收 17/17。
3. **酒糟池水体 Shader**：新增 `assets/shaders/pool_water.gdshader`（程序化细波 + 斜向碎金反光 + 浑浊酒汤 + 椭圆柔边），挂在静态层之上、动态层之下的 `PoolWater` 节点；自测 28/28。
4. **60FPS 锁帧**：`project.godot` `run/max_fps=60`；1280×720 opengl3 `--disable-vsync` 实测常态世界 / 失魂灰屏 / 消账后三段各 **60.0 fps**（120 帧 / 2.00s）。

## 2. 改动文件

| 类别 | 文件 |
| --- | --- |
| 高清文字层（首轮产物，本轮核验并修补） | `scripts/ui/world_label_overlay.gd`、`scripts/ui/battle_label_overlay.gd`、`tests/test_screen_labels.gd`、`tests/capture_label_shots.gd`（本轮新增） |
| 失魂报应 | `scripts/autoload/rule_manager.gd`、`scripts/player/player.gd`、`scripts/fx/atmosphere.gd`、`assets/shaders/atmosphere.gdshader`、`scripts/ui/hud.gd`、`scripts/main.gd`、`tests/test_soul_loss.gd` |
| 酒糟池水体 | `assets/shaders/pool_water.gdshader`（+.uid）、`scripts/world/world_area.gd`（`PoolWaterCanvas`/`_pool_water`/`_sync_pool_water`/`get_pool_water`）、`scripts/world/world_scene_painter.gd`（`_pool_ground`/`_pool_dynamic`）、`tests/test_pool_shader.gd`、`tests/capture_pool_shot.gd` |
| 战斗名牌/飘字 | `scripts/battle/battle_enemy.gd`、`scripts/battle/battle_manager.gd`（名牌拆出 `get_plate_layout`；本轮新增 `_float_spawn_pos` 让伤害/击杀/阶段飘字落在名牌正上方） |
| 验收与文档 | `tests/verify_acceptance.gd`（本轮新增）、`README.md`、`docs/qa/soul_loss_report.md`、`docs/qa/pool_shader_report.md`、`docs/qa/acceptance_round3_report.md`（本文件） |

## 3. 本轮修补（来自验收与交叉验证）

**高清文字层（Organizer 截图验收发现）**
- `battle_label_overlay.gd`：补回「受击瞬间隐名（`_hit_flash > 0` 不画名字，血条与 Boss 血量数字保留）」，与旧世界空间版本一致，飘字不再压住「田埂假人」/「千面假人」名字；飘字字号按相机 2.2 倍换算（旧版 14×2.2≈31px），描边 4→3（暴击 6→4），数字不再糊成一团。
- `battle_manager.gd`：`_float_spawn_pos()` 以 `get_plate_layout().name_anchor` 为基准，把伤害/暴击/击杀/阶段文字放到名牌正上方（原来 Boss 的伤害数字会直接落在血条中间）。

**失魂报应（交叉验证 P2 处置）**
- `rule_manager.gd` `get_damage_taken_multiplier()` 改为只在 `penalty_id == "P1_haunt"` 时返回 1.2，非失魂报应记持续态但不吃受伤倍率（防 M2 接入 P2–P8 后误增伤）。
- `rule_manager.gd` `from_dict()` 对 `collected_rules` 补「非字典 / null」容错。
- `test_soul_loss.gd` 增补 17 项：JSON 往返（走 `JSON.stringify/parse_string`，验 int→float）、脏字段容错、非 P1_haunt 不吃倍率、空状态消账返回 false 且不发信号、失魂态再违规叠暗记并到期刷新、`leave_domain` 后保留失魂态。

**酒糟池水体（交叉验证 P2 处置）**
- `test_pool_shader.gd`：把恒真断言 `_check(true, ...)` 换成真实断言（重绘后节点/四层引用有效、世界时钟推进且 `time` uniform 跟着走）；新增独立几何校验：`PoolWaterCanvas.get_bounds_rect()`（`_draw` 实际使用的矩形）尺寸 = 2×`_pool_radii`、中心与 `_pool_center` 重合；uniform 回读标注为「同步校验」。
- `world_area.gd`：`_sync_pool_water()` 补池心/半径变化时的位置同步与 `queue_redraw()`（原来只在建层时画一次矩形），并加 2 项回归测试。

## 4. 全量回归（headless，日志 `docs/qa/logs/final/`）

| 测试 | 结果 | exit | stderr |
| --- | --- | --- | --- |
| `tests/qa_smoke.gd` | 179 / 0 | 0 | 干净 |
| `tests/run_smoke.gd` | 36 / 0 | 0 | 干净 |
| `tests/test_player.gd` | 52 / 0 | 0 | 干净 |
| `tests/test_world.gd` | 86 / 0 | 0 | 干净 |
| `tests/test_battle.gd` | PASS（含 1 条预期 WARNING） | 0 | 无 ERROR |
| `tests/test_ui.gd` | 48 / 0 | 0 | 干净 |
| `tests/test_fx.gd` | 46 / 0 | 0 | 干净 |
| `tests/test_world_visual.gd` | 36 / 0 | 0 | 干净 |
| `tests/test_actor_visual.gd` | PASS（77 项） | 0 | 干净 |
| `tests/test_screen_labels.gd` | 41 / 0 | 0 | 干净 |
| `tests/test_pool_shader.gd` | 28 / 0 | 0 | 干净 |
| `tests/test_soul_loss.gd` | 75 / 0 | 0 | 仅既有 `hud.gd:278` 多边形告警 7 条（非本轮引入） |

带窗口验收（opengl3）：
- `tests/verify_acceptance.gd -- --bench`（1280×720，`--disable-vsync`）：**17/17**，exit=0；日志 `docs/qa/logs/accept_720.out.txt`。
- `tests/verify_acceptance.gd`（1920×1080）：**17/17**，exit=0；日志 `docs/qa/logs/accept_1080.out.txt`。
- `tests/capture_label_shots.gd`（1920×1080）：6 张，warnings=[]；日志 `docs/qa/logs/labels_capture.out.txt`。

## 5. 性能（1280×720 opengl3 `--disable-vsync`，`Engine.max_fps=60`）

| 场景 | 采样 | 结果 |
| --- | --- | --- |
| 常态世界 idle | 120 帧 / 2.00s | 60.0 fps |
| 失魂灰屏世界 idle | 121 帧 / 2.02s | 60.0 fps |
| 土地庙消账后 world idle | 120 帧 / 2.00s | 60.0 fps |
| 酒糟池水面窗口（水池 shader 单独 bench） | 120 帧 / 2.00s | 60.0 fps（`docs/qa/logs/pool_shot_720.out.txt`） |

锁帧成立：去掉 vsync 仍稳定 60.0 fps，高于目标帧率的工作被 `run/max_fps=60` 截住，没有掉帧。

## 6. 验收截图（`docs/qa/screenshots_v3/`）

| 文件 | 内容 |
| --- | --- |
| `labels_01_world_npc.png` | 1080p 大世界 NPC 名牌「陈老栓」+ 鎏金边框 |
| `labels_02_world_note.png` | 1080p 纸条名牌「村口告示」 |
| `labels_03_world_pool_sign.png` | 1080p 酒糟池边木牌 + 池面 Shader + 「阿寿」名牌 |
| `labels_04_world_encounter.png` | 1080p 遭遇点名牌（开战前） |
| `labels_05_battle_enemy_plate.png` | 1080p 战斗小怪名牌 + 血条 + 暴击飘字「暴击 276」（受击目标隐名） |
| `labels_06_battle_boss_plate.png` | 1080p Boss「千面假人 · 一阶段」名牌 + 血条 + 血量数字 + 伤害飘字「96」 |
| `pool_1080_1.png` / `pool_1080_2.png` | 酒糟池水面 Shader 两个时间点（波纹/反光移动） |
| `pool_720.png` | 酒糟池水面 720p |
| `soul_01_active.png` | 1080p 失魂态：画面去饱和偏冷灰、顶部「失魂：报应缠身，去土地庙上香消账」持续态角标、toast「报应爆发：失魂」、醉意 14/100 |
| `soul_02_cleared.png` | 1080p 土地庙上香消账后：颜色恢复、角标消失、醉意 13/100 未回退 |

## 7. 交叉验证结论与遗留

- 水体 Shader 交叉验证：**有条件通过**（无 P0/P1；4 条 P2 中 3 条已修，剩 1 条为旧代码残留）。
- 失魂报应交叉验证：**有条件通过**（无 P0/P1；3 条 P2 全部处置：倍率归属、报告措辞、边界测试）。
- 遗留（不阻断交付）：
  1. `world_area.gd:40` 的 `tile_water` 贴图键已无引用（旧代码遗留，未删）。
  2. `hud.gd:278` 酒葫芦液面多边形在个别醉意档位打既有 `Invalid polygon data` 警告（前几轮已记录）。
  3. P2–P8 报应与 R1-01/02/04 判定仍占位；非 `P1_haunt` 报应只记持续态、无数值效果。
  4. 失魂态下再饮酒会叠新暗记，到期刷新失魂态，无叠加/延长规则。
  5. 水体高光为程序化光带，不是真实反射；若后续要更立体需另评估法线贴图开销。
- 未做 git commit / push。