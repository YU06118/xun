# 《醺》M3b 复苏度三格 / GhostManager / 祟醒 12 秒失控模板 QA 报告

> 工程：`D:\文档\游戏文件\_worktrees_xun\m3b-revive-frenzy\xun`（Godot 4.8，像素 + 水墨 HD-2D）
> 分支：`feat/m3b-revive-frenzy`，基于 main @43541ad（v1.3 规则基线已合入）
> 权威依据：任务书《醺》全量开发任务书（v1.3 立项版）M3b 行；`docs/reference/立项版v1.3_全文.txt`（按行号）
> 参考库：`xun_v13`（冻结只读，未改动；按旧 Demo 的 autoload 接口与场景树适配，未整盘复制）
> 报告日期：2026-12-21

## 0. 结论先行

M3b 三项已落地：复苏度三格（字段 + 接口 + 序列化往返 + 旧档容错）、GhostManager 自动加载（行当/戏份/入戏/出戏/压祟句标记/祟醒倒计时）、祟醒 12 秒失控模板（触发 → 玩家接管走位 → 结束回原位 → 结算）。

**门禁状态：**

- headless 全量回归 **`RESULT pass=332 fail=0 script_error=0`**（既有 7 个 `test_*.gd` 共 234 断言未删改弱；本轮新增 `test_m3b_revive_frenzy.gd` 50 断言、`test_m3b_world.gd` 25 断言；数据校验 23 断言）。
- 真实窗口（opengl3，1920×1080）探针完整跑通一次祟醒：初态 0 格 → 入戏 2 格 → 祟醒中 3 格失控 → 满 12 秒结束恢复（复苏清零、醉意 +20、回原位），**0 SCRIPT ERROR**。
- 4 张截图逐张 Read 核对：无缺贴图、无叠压、无控件退化，文字清晰；三格金边/酒渍/祟醒红格与抖动、2 格水痕按口径表现。
- 空闲实测 **60.0 fps**（p95 16.78 ms，max 17.22 ms）；禁 vsync 大世界 138.0 fps、战斗 118.9 fps。

## 1. 口径与依据（v1.3 全文行号）

| 口径 | 依据行号 | 落地位置 |
|---|---|---|
| 复苏度是全局三格，挂酒葫芦右侧，与醉意分开算、不互算 | §8.3.3 行 992；§5.3 行 713 | `ghost_manager.gd` 状态/接口；`hud.gd` `ReviveCells` |
| 0 稳（葫芦干净）/ 1 渍（酒渍 + 反话）/ 2 逆（边缘水痕加深）/ 3 祟醒（失控 12 秒） | 表 53 行 995–998 | `hud.gd` 三格 + 酒渍/水痕；`ghost_manager.gd` 第 1 格反话 |
| 涨格：带冷却主动残酿技、压祟句各 +1；做错忌讳且戏份 >0 时 +1 并出戏 | 行 999；§3.5.9 行 270、275 | `add_revive(source, area)`；`taboo_violation` |
| 降格：土地庙供一碗酒 −1；祟醒结束自动清零 | 行 1000 | `shrine_offering()`；`tick()` 结束结算 |
| 入戏保护：本区残酿技/压祟句只停在 2 格；违规报应与做错忌讳仍可推到 3 | 行 1001；行 269 | `add_revive` 封顶 `cap=2`（protected + in_role） |
| 祟醒 12 秒：玩家不能控制，走向本区忌讳物执行一次动作；期间不判违规、不叠暗记、不出戏、复苏锁定、生命 ≥1；只清当前区戏份 | 行 283；行 1002 | `start_frenzy/tick`；`player.gd` 失控态；`rule_manager.gd` 失控守卫 |
| 结束结算：复苏归零、醉意 +20（绝对，不乘酒量系数）、清当前区戏份、回原位、战斗可继续；掉血/消耗酒照常计算 | 行 283；表 53 行 998 | `tick()` 结束分支；`player.gd` `_on_frenzy_ended` |
| 压祟句一场战斗一次 | §3.5.10 行 261；§8.3.4 行 1004 | `mark_press_line_used` + `reset_battle_marks` |
| 未领行当：忌讳不结算、不涨格 | §3.5.8 行 266；行 986 | `taboo_violation` 无 role 直接返回 |

**中断口径（按原文写清）**：v1.3 原文未给祟醒中可被压祟句/其它手段中断的途径；本轮实现为失控 12 秒内不可被外部中断（重复触发 no-op、复苏锁定、禁止主动饮酒/普攻/翻滚），时间到由 GM 自动结算结束。后续若设计加入中断手段，再在 GM 侧补 `interrupt_frenzy()`。

## 2. 改动文件清单

### 2.1 新增

| 文件 | 作用 |
|---|---|
| `scripts/autoload/ghost_manager.gd` | GhostManager 自动加载：行当领取、三件事戏份、入戏/出戏、复苏度三格、压祟句每场一次标记、祟醒 12 秒倒计时与结束结算、`to_dict/from_dict` 往返与容错、HUD 状态字典、祟醒目标信息 |
| `tests/test_m3b_revive_frenzy.gd` | 白盒：三格增消/供酒降格、入戏封顶 2、祟醒触发与 12 秒结束结算、中断锁定、压祟句每场一次、存档往返、旧档容错、未领行当不涨格、HUD 字典（50 断言） |
| `tests/test_m3b_world.gd` | 实例化 `main.tscn`：M3b 占位点齐全、F 交互链路接入 GM、祟醒在世界内触发并由 player 接管、结束回原位（25 断言） |
| `tests/capture_m3b_revive_frenzy.gd` | 真实窗口探针：初态/入戏 2 格/祟醒中/结束恢复四段截图，分步 dump 复苏度、失控态、醉意、生命、玩家状态 |
| `docs/qa/screenshots_m3b/` | 4 张实机截图（见第 6 节） |

### 2.2 修改（共享文件，改动点集中列出）

| 文件 | 改动点 |
|---|---|
| `project.godot` | autoload 注册 `GhostManager="*res://scripts/autoload/ghost_manager.gd"`，顺序在 GameState 之后、RuleManager 之前 |
| `scripts/main.gd` | ① 新游戏开始 `_on_start_requested` 调 `GhostManager.reset()`；② `try_drink_slot` 祟醒失控态拒绝主动饮酒；③ 战斗结束 `_on_battle_finished` 调 `reset_battle_marks()` 跨战复位压祟句标记；④ 新增 `_gm()/_gm_in_frenzy()` 辅助取节点 |
| `scripts/world/world_area.gd` | ① `_rebuild_interactables` 补 M3b 占位点：领行当、三件事、忌讳、残酿技调试、压祟句调试；② `interact()` 分发到 `_interact_role/_interact_action/_interact_taboo/_interact_mechanic/_interact_press_line`；③ 土地庙交互追加 `shrine_offering()`（供酒 −1）；④ 新增 `get_interactables()`（白盒访问）与 `get_frenzy_target_position()`（祟醒走位目标）；⑤ 文案/动作 ID 读 `ghosts.csv`，不写死 |
| `scripts/player/player.gd` | ① 新增 `state` 与失控态字段；② 接入 GM `frenzy_action_requested/frenzy_ended` 信号：起始存原位、解析走位目标、`_process_frenzy` 自动走向忌讳物执行一次动作，结束回原位恢复可控；③ `try_attack/try_dodge` 失控态拒绝；④ `take_damage` 失控态锁生命 ≥1、不硬直击退；⑤ `reset_state` 清失控态 |
| `scripts/ui/hud.gd` | ① 新增 `ReviveCells` 内绘控件：三格（空/填/祟醒红）、入戏金边、祟醒抖动；② 酒葫芦 `stain` 酒渍（≥1 格）；③ 边缘水痕（≥2 格，青蓝半透）；④ `_process` 每帧读 GM `get_revive_hud_state()` 同步三格/金边/失控/酒渍/水痕 |
| `scripts/autoload/rule_manager.gd` | `report_violation` 补祟醒失控守卫：失控中不判违规、不叠暗记（与 `on_event` 既有守卫一致） |

### 2.3 未改动

- `scripts/autoload/game_state.gd`：未改。`revive/frenzy_protect/current_chapter/flags` 字段与序列化、容错沿用基线；GM 镜像 `revive` 并把行当状态存 `flags["ghosts"]`。
- 既有 7 个 `test_*.gd`：未删、未改弱。
- 未改主工程 `D:\文档\游戏文件\游戏骨架\xun`、`xun_v13`（只读参考）、`docs/reference`、`docs/plan`、`docs/qa/_crop`、`D:\文档\游戏文件\游戏计划书`。

## 3. 怎么测

### 3.1 headless 白盒

```powershell
$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'
$G = 'D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe'
Set-Location 'D:\文档\游戏文件\_worktrees_xun\m3b-revive-frenzy\xun'

# 单测
& $G --headless --path . --script res://tests/test_m3b_revive_frenzy.gd
& $G --headless --path . --script res://tests/test_m3b_world.gd

# 数据校验
& $G --headless --path . --script res://tests/validate_data.gd

# 全量回归（自动扫 test_*.gd + validate_data.gd）
pwsh -File tests/run_regression.ps1
```

### 3.2 真实窗口探针（截图 + 读数）

```powershell
& $G --path . --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/capture_m3b_revive_frenzy.gd
```

### 3.3 fps/bench

```powershell
& $G --path . --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/bench_60fps.gd
```

## 4. 测试结果

### 4.1 全量回归（headless）

```
[PASS] test_battle_exp.gd          pass=28 fail=0 script_err=0
[PASS] test_intox_stats.gd         pass=36 fail=0 script_err=0
[PASS] test_m3b_revive_frenzy.gd   pass=50 fail=0 script_err=0
[PASS] test_m3b_world.gd           pass=25 fail=0 script_err=0
[PASS] test_quest_flow.gd          pass=39 fail=0 script_err=0
[PASS] test_rule_book.gd           pass=34 fail=0 script_err=0
[PASS] test_save_load.gd           pass=32 fail=0 script_err=0
[PASS] test_state_core.gd           pass=23 fail=0 script_err=0
[PASS] test_wine_effects.gd        pass=42 fail=0 script_err=0
[PASS] validate_data.gd            pass=23 fail=0 script_err=0
----------------------------------------
RESULT pass=332 fail=0 script_error=0
```

数据校验：`ghosts.csv` 8 行、忌讳/压祟句非空；`zh_CN.csv` 85 行；其余契约行数与基线一致。

### 4.2 M3b 白盒覆盖点

- 三格增消：复位 0 格；残酿技 +1；土地庙供酒 −1 回 0；连加到 3 触发祟醒。
- 入戏保护：领行当 + 三件事满 3 入戏；残酿技/压祟句封顶 2；忌讳违规仍推到 3。
- 祟醒触发/结束：11.9 秒仍失控；满 12 秒结束；复苏清零、保护标志关闭、醉意绝对 +20、当前区戏份清零、本轮动作清空、退出入戏。
- 中断口径：失控中复苏锁定、残酿技/压祟句/忌讳不涨格、重复触发 no-op、`on_event`/`report_violation` 不叠暗记。
- 压祟句每场一次：首次标记成功、二次拒绝；跨战复位后可再标记。
- 存档往返：行当已领/戏份/已做动作/复苏度保留；写回 `GameState.flags["ghosts"]`。
- 旧档容错：空字典、类型错字段、越界（999 → 钳 3）均不崩；缺字段回落默认。
- 未领行当：忌讳不涨格。
- 世界链路：占位点齐全、F 领取/做事/忌讳/残酿技/压祟句分发正确；玩家进失控态、结束回原位（距离 ≤6 px）。

## 5. 探针输出摘录

真实窗口 `capture_m3b_revive_frenzy.gd`（1920×1080，opengl3）：

```
SHOT 01_revive_zero.png
[probe] 初态 revive=0 frenzy=false intox=0.0 hp=3000 state=idle
SHOT 02_in_role_revive_two.png
[probe] 入戏 2 格 revive=2 frenzy=false intox=0.0 hp=3000 state=idle
SHOT 03_frenzy_active.png
[probe] 祟醒中 revive=3 frenzy=true intox=0.0 hp=3000 state=frenzy
SHOT 04_frenzy_ended.png
[probe] 结束恢复 revive=0 frenzy=false intox=20.0 hp=3000 state=idle
```

领行当一步走真实按键链路：探针用 `Input.parse_input_event` 推 `KEY_F`（按下/松开），经世界 `_unhandled_input` → `interact()` 分发到 GM；其余三件事/残酿技/忌讳由 GM 接口直驱以便复现确定性档位。

## 6. 截图清单（绝对路径）

目录：`D:\文档\游戏文件\_worktrees_xun\m3b-revive-frenzy\xun\docs\qa\screenshots_m3b\`

| 文件 | 状态 | 核对要点 |
|---|---|---|
| `01_revive_zero.png` | 复苏度初态（0 格） | 三格全空、葫芦干净、无酒渍；玩家/HUD 无退化 |
| `02_in_role_revive_two.png` | 入戏 + 复苏 2 格 | 两格红填、一格空；金边；葫芦两端酒渍；边缘水痕加深 |
| `03_frenzy_active.png` | 祟醒失控中 | 三格祟醒红、抖动；玩家面向忌讳物（灯笼）；`state=frenzy` |
| `04_frenzy_ended.png` | 结束恢复 | 三格清空；醉意 20/100（微醺）；玩家回原位、`state=idle` |

## 7. fps / bench

`bench_60fps.gd`（真实窗口，opengl3，1920×1080）：

| 段 | 帧数 | 时长 | fps | p95 帧时 | 最大帧时 | 备注 |
|---|---|---|---|---|---|---|
| 大世界空闲（锁 60 / vsync 开） | 150 | 2.50 s | 60.0 | 16.78 ms | 17.22 ms | `idle_ok=true`，≥120 帧、p95 ≤18 ms |
| 大世界（禁 vsync / 不限帧） | 276 | 2.00 s | 138.0 | 9.98 ms | 10.87 ms | — |
| 遭遇战（禁 vsync / 不限帧） | 238 | 2.00 s | 118.9 | 9.42 ms | 12.84 ms | — |

## 8. 遗留与未决

1. **占位点位置为占位排布**：领行当/三件事/忌讳/残酿技/压祟句五个点的坐标是白盒占位，待 M5 场景落地按实际可交互物替换；`get_frenzy_target_position()` 随之接真实忌讳物。
2. **忌讳动作模板占位**：失控走到忌讳物后当前发一次朝向目标的挥砍请求（`attack_requested`，伤害 0）；`ghosts.csv` 的 `frenzy_behavior` 已读取并传入 player，具体动作表现（吹灯/翻供/倒酒等）待对应场景与动画落地。
3. **2 格水痕在夜间夜景下偏含蓄**：沿用 v13 参考色值（青蓝半透，边缘 42 px）；若实机评审觉得不明显，再调透明度/带宽，不改动规则口径。
4. **既有渲染告警（非 M3b 引入）**：HUD 酒葫芦酒液多边形在部分帧报 `Invalid polygon data, triangulation failed`（`hud.gd` 酒液 `draw_colored_polygon`）。该段代码与主工程基线逐行一致，属既有遗留；不影响三格/酒渍/水痕绘制，未在本轮改动范围内重构。
5. **祟醒中断手段未开放**：原文未给中断途径，本轮按 12 秒不可中断实现；后续设计补中断时再扩 GM 接口。
6. **存档槽位**：探针不写任何存档槽；未依赖 `user://` 旧档。本轮未做槽 4 往返持久化实测（GM 往返由 `test_m3b_revive_frenzy.gd` 字典级覆盖），随后续存档模块联调。
