# 失魂报应（P1_haunt / R1-03）实装报告

日期：2026-12-20
范围：《醺·游戏计划书》R1-03 · 真 —— 别喝别吃村里的东西。暗记到期爆发「失魂」：画面变灰，醉意 +15，受到伤害 +20%，持续到消账。

## 1. 改动文件清单

| 文件 | 改动 |
| --- | --- |
| `scripts/autoload/rule_manager.gd` | 新增已爆发失魂态 `active_retribution`；暗记到期爆发：醉意 +15（clamp 100，发 `intoxication_changed`，不走酒量折算）；受伤倍率接口；土地庙消账同时清未爆暗记与已爆失魂；`to_dict/from_dict` 持久化两者；`reset()` 清干净；顶部集中定义数值常量 |
| `scripts/player/player.gd` | `take_damage()` 经 `RuleManager.get_damage_taken_multiplier()` 取倍率，整数伤害四舍五入；世界与战斗两条路径都经此结算，只乘一次 |
| `scripts/fx/atmosphere.gd` | 新增失魂灰屏状态：读 RuleManager 失魂态、平滑过渡、`get_state_snapshot()` 暴露 `soul_loss / raw_soul_loss`；模式系数表补 `soul` 列 |
| `assets/shaders/atmosphere.gdshader` | 新增 `soul_loss_strength` uniform：去饱和 + 偏冷灰调，明度只轻微下压，不压成全黑，保留人物/敌人/HUD 可读 |
| `scripts/ui/hud.gd` | `RetributionBadge` 增加持续态 `persistent`（石板灰蓝边框、弱脉动、无倒计时）；刷新逻辑：未爆显示倒计时，已爆显示「失魂：报应缠身，去土地庙上香消账」；消账后角标隐藏、退出持续态 |
| `scripts/main.gd` | 连接 `retribution_cleared`；`_on_retribution_triggered` 保留菸劇字幕并刷新 HUD；消账回调刷新 HUD |
| `tests/test_soul_loss.gd` | 新增 headless SceneTree 自测（30s 看门狗超时，末尾 `quit(0/1)`） |
| `README.md` | 更新「规则判定 / 试玩路径 / 已知问题 / M2 建议 / 验证记录」中「报应只播字幕不施加数值」的描述，补失魂单测结果 |

未改动：`data/`、`scripts/world/*`、`assets/shaders/pool_*`、`tests/test_pool_shader.gd`（并行子代理负责）。失魂本轮未碰 `scripts/battle/battle_manager.gd`（该文件当前工作区里的名牌/飘字改动属并行的高清文字层任务）；已核对敌人打玩家最终调用 `_player.take_damage(dmg, ...)`，倍率在 `take_damage` 内乘一次，战斗路径不重复乘。
交叉验证补丁（组织者）：`get_damage_taken_multiplier()` 只对 `penalty_id == P1_haunt` 返回 1.2（非失魂报应记状态但不吃倍率）；`from_dict()` 补 `collected_rules` 非字典/null 容错；`test_soul_loss.gd` 增补 JSON 往返、脏字段、空状态消账不发信号、失魂态再违规、非 P1_haunt 倍率、领域切换 6 组边界用例。

## 2. 行为与数值

### 2.1 状态流转

1. 饮酒（世界 `drink_wine_requested`）→ `RuleManager.report_violation("R1-03")` 叠 180s 暗记（未爆发）。
2. 暗记倒计时归零 → 爆发进入失魂持续态：
   - 醉意一次性 +15，上限 100，发 `intoxication_changed`；**不经过** `add_intoxication` 的酒量折算。
   - 受伤倍率 1.2；世界路径 `player.take_damage` 与战斗路径 `battle_manager._on_enemy_attack_landed` → `player.take_damage`，两条路径各只乘一次，整数伤害 `round(基础 × 倍率)`。
   - 氛围后处理去饱和 + 冷灰调，平滑过渡（`SOUL_APPROACH_SPEED = 2.8`）。
3. 失魂**不自动过期**，持续到土地庙上香：`clear_retribution_at_shrine()` 同时清未爆暗记与已爆失魂；清后倍率回 1.0、灰屏恢复、HUD 角标消失。未爆发时上香仍只清暗记。
4. 存取档：未爆暗记（含 `remaining/level`）与已爆失魂（含 `penalty_id/rule_id/name/level`）入档；旧存档缺字段可正常读，读档后 HUD、灰屏参数、受伤倍率立即一致；`reset()` 全部清干净。

### 2.2 调参入口（`rule_manager.gd` 顶部常量，带出处注释）

| 常量 | 值 | 含义 |
| --- | --- | --- |
| `HAUNT_PENALTY_ID` | `"P1_haunt"` | 失魂报应 id（对应 `data/rules/penalties.csv`） |
| `HAUNT_INTOXICATION_ADD` | `15.0` | 爆发一次性醉意增量（计划书 R1-03 · 真） |
| `HAUNT_DAMAGE_MULTIPLIER` | `1.2` | 失魂受伤倍率（+20%） |
| `BASE_DAMAGE_MULTIPLIER` | `1.0` | 常态受伤倍率 |

### 2.3 对外接口（RuleManager）

- `has_retribution() -> bool`：是否有未爆暗记（HUD 倒计时用，原语义保留）。
- `has_active_penalty() -> bool`：是否已爆发失魂态。
- `get_active_penalty_id() -> String` / `get_active_penalty_name() -> String`：失魂标识与文案。
- `get_damage_taken_multiplier() -> float`：失魂 1.2，否则 1.0。
- `clear_retribution_at_shrine() -> bool`：清暗记 + 失魂，返回是否清掉东西，有清除时发 `retribution_cleared("shrine")`。

### 2.4 氛围模式系数（`atmosphere.gd` `MODE_TABLE` 新增 `soul` 列）

| 模式 | soul 系数 |
| --- | --- |
| menu | 0.35 |
| world | 1.0 |
| battle | 1.0 |
| panel | 0.55 |
| pause | 0.45 |
| dialogue | 0.65 |

## 3. 测试命令与结果

运行前（PowerShell 7）：

```powershell
$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'
$godot = 'D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe'
$proj  = 'D:\文档\游戏文件\游戏骨架\xun'
& $godot --headless --path $proj --script res://tests/test_soul_loss.gd
```

每个脚本用 `Start-Process -PassThru -RedirectStandardOutput/Error` + `WaitForExit(90000)` 跑，超时即 Kill；日志写 `docs/qa/logs/soul_*.txt`。

### 3.1 新增测试

`tests/test_soul_loss.gd`：**75/75 通过，exit=0**（初版 58 项 + 交叉验证后补的 17 项边界）。覆盖：

- 初始干净：无失魂态、倍率 1.0、灰屏 0。
- 暗记阶段：未爆发、倍率 1.0、红边在、灰屏关、倒计时约 180s。
- 爆发：进入失魂态、`penalty_id=P1_haunt`、名称「失魂」、醉意 95→clamp 100、发 `intoxication_changed`、倍率 1.2、灰屏明显、暗记红边归零；醉意 0→15 下限复验。
- 世界路径：失魂下 100 伤害扣 120（100×1.2 四舍五入），扣血同步 `GameState.hero.hp`。
- 战斗路径：冻结敌人 AI，`_on_enemy_attack_landed` 落地，失魂下基础 100 只乘一次 1.2 → 扣 120；消账后基础 100 不加倍 → 扣 100。
- 消账：返回 true、失魂清除、倍率回 1.0、灰屏归零、HUD 角标隐藏并退出持续态。
- 存取档：未爆暗记与已爆失魂分别入档读回；读档后倍率/灰屏立即一致；`from_dict({})` 旧档容错干净；`reset()` 干净。
- 交叉验证补测（17 项）：JSON 往返（`JSON.stringify/parse_string`）、脏存档字段容错、非 `P1_haunt` 报应不吃 1.2 倍率、空状态消账返回 false 且不发信号、失魂态再违规叠暗记并到期刷新、`leave_domain` 后失魂态保留。

### 3.2 既有基线（全部原样通过，未改断言）

| 测试 | 结果 |
| --- | --- |
| `tests/run_smoke.gd` | 36/36 |
| `tests/test_player.gd` | 52/52 |
| `tests/test_world.gd` | 86/86 |
| `tests/test_battle.gd` | 39/39 |
| `tests/test_ui.gd` | 48/48 |
| `tests/test_fx.gd` | 46/46 |
| `tests/test_world_visual.gd` | 36/36 |
| `tests/test_actor_visual.gd` | 77/77 |
| `tests/test_screen_labels.gd` | 41/41 |
| `tests/qa_smoke.gd` | 179/179 |

基线断言没有与「暗记到期后清空」旧语义冲突的地方，因此**没有改动任何既有测试断言**。

## 4. 验证说明（目视）

- 头less 自测已验证数值状态、倍率、灰屏快照、HUD 角标文案与显隐、存取档一致性。
- 真实渲染验收：`tests/verify_acceptance.gd` 走主流程（`_on_start_requested` → `report_violation("R1-03")` → 暗记到期爆发 → 土地庙 `interact()`），opengl3 1920×1080 实测 17/17、exit=0，截图 `docs/qa/screenshots_v3/soul_01_active.png`（灰屏去饱和 + 顶部持续态角标「失魂：报应缠身，去土地庙上香消账」+ 醉意 14/100 + toast「报应爆发：失魂」）与 `soul_02_cleared.png`（上香后颜色恢复、角标消失、醉意 13/100 未回退）；1280×720 `--disable-vsync` 三段帧率各 60.0fps，日志 `docs/qa/logs/accept_720.out.txt` / `accept_1080.out.txt`。

## 5. 遗留问题

- P2–P8（迷向/替身/沉河/醉杀/围阵/山魈夜行/收名）与 R1-01/R1-02/R1-04 判定仍未实现；`_trigger_retribution` 里非 `P1_haunt` 报应只记录持续态，无数值效果（`get_damage_taken_multiplier()` 仅在 `penalty_id == P1_haunt` 时返回 1.2），留待 M2+。
- 失魂态下再饮酒会叠新暗记，新暗记到期会替换当前失魂态；当前没有叠加/延长规则，按计划书「持续到消账」处理。
- `hud.gd` 酒葫芦液面多边形在个别醉意档位打一条既有 `Invalid polygon data, triangulation failed` 渲染告警（自绘多边形顶点退化导致），属既有 HUD 绘制代码，与本轮失魂改动无关，未动。
- 未做 git commit/push。
