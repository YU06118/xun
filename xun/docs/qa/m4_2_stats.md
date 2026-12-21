# M4-2 属性体系 · QA 报告

- 模块：15 项属性（7 基础可加点 / 4 进阶 / 4 特色）、属性点发放（初始 10、每级 +5、60 级累计 305）、洗尘丹全额返还洗点、面板真实可点、HUD 随重算刷新、减伤率公式与后续模块复用口径。
- 基线：旧 Demo 像素 + 水墨 HD-2D 表现层，规则基线 v1.3（`docs/qa/v13_rules_baseline.md`），M4-1 等级境界已合入。
- 工程根：`D:\文档\游戏文件\_worktrees_xun\m4-2-stats\xun`（worktree 分支 `feat/m4-2-stats`）。

## 1. 口径依据

| 口径 | v1.3 原文位置 | 本模块落地 |
| --- | --- | --- |
| 15 项属性定义（7 基础 / 4 进阶 / 4 特色），每点效果与上限 | §6.2 表41，`docs/reference/立项版v1.3_全文.txt` 行 760–777 | `data/numbers/attrs.csv` 15 行；`StatsSystem` 经 DataTables 读表，脚本不写死规则数值 |
| 属性点：初始 10、每级 +5；60 级累计 305（10 + 5×59） | §6.3 属性点/洗点，行 778–781；附录 E 表73 行 1527–1533 | `stats_rules.csv`：`initial_attr_points=10`、`attr_points_per_level=5`、`level_max=60`、`total_attr_points_at_60=305`；`expected_granted(level)` 按口径累计 |
| 洗尘丹洗点全额返还，扣 1 个洗尘丹 | §6.3 行 780 | `wash(gs)`：返还比例 `wash_return_ratio=1.0`，七项基础加点清零，`consume_consumable("xichen_dan")` 扣丹；无丹/无可洗点数拒绝且状态不变 |
| 暴击上限 60%、闪避上限 30%；减伤率上限 75% | §6.7 表47 与战斗公式，行 852–866；表73 行 1533 | `attrs.csv` cap 列；`recalc()` 对暴击/闪避夹上限；`defense_reduction()` 夹到 75% |
| 减伤率公式：防御 /（防御 + 同级标准防御 × 3） | §6.7 行 866；表73 行 1533 | `defense_reduction(defense, standard_def)`：标准防御倍数 `defense_standard_mult=3`；防御或标准防御为 0 返回 0 |
| 暴伤基础 250%、封顶 400% | §6.7 行 868 | `crit_damage_cap()` 给封顶口径，回落默认 4.0（400%）；完整伤害结算归 M4-7 |
| 悟性突破加成（每点 0.2%，上限 +20%）；霸体层数、破甲/韧性/吸血等派生 | 表41 行 760–777 | `insight_breakthrough_bonus(gs)` 夹到悟性上限；`derived_value(gs, cn)` 比率夹上限、层数原样返回 |

## 2. 改动文件清单

### 新增
- `tests/test_m4_2_stats.gd`：headless 测试，134 条断言。覆盖：初始 10 点 / 15 键 / 7 可加点；升级按 `expected_granted` 发点；连升多级累计一致；存档往返不重复发点；加点扣点写入 `attrs`；点数不足拒绝；暴击 60 点、闪避 30 点触顶拒绝与封顶；洗点全额返还 / 加点清零 / 扣丹；无丹拒绝、无点拒绝；15 项换算区间；减伤 25% / 75% / 0 公式；M3a 酒量系数、M3c 气运派生、M4-1 基准兼容；坏档容错；往返一致；60 级累计 305；悟性加成 / 暴伤上限 / 霸体层数 / 破甲派生；未知属性、非法点数拒绝。
- `tests/capture_m4_2_stats.gd`：真实窗口探针（opengl3，1920×1080，`Input.parse_input_event` 真实鼠标）。主菜单 → 大世界 1 级 → 面板 → 生命 +1 三次（血上限 3000→3150、点数 10→7）→ 授丹 → 洗点（回 10、血回 3000、丹 1→0）→ 再授丹重分两点（点数 8、丹 ×1）。探针只写槽 1，跑完 `clear_slot(1)`。
- `docs/qa/screenshots_m4_2/`：实机截图 6 张（见 §7）。

### 修改
- `scripts/systems/stats_system.gd`
  - 基线骨架保留：15 项定义、点数发放、`allocate` / `wash` 拒绝口径、`recalc` 换算、减伤公式、`panel_summary`。
  - 本轮补后续模块复用口径：`insight_breakthrough_bonus(gs)`（悟性每点 0.2%，夹到 +20%）、`crit_damage_cap()`（回落 4.0 即 400% 封顶）、`derived_value(gs, cn)`（进阶/特色派生值，比率夹上限、层数原样）。
- `scripts/autoload/game_state.gd`（共享文件，见 §3）
  - `reset()` 扩展重置 M4-1/M4-2 状态：level=1、exp=0、realm=一酌、attr_points=10、attrs={}、consumables={}、_sync_level=1，再走境界基准刷新与 `stats_system.recalc`。
  - 既有存档往返（`to_dict/from_dict`）、缺字段默认、类型错/越界钳制、未知键保留、attrs 15 键补齐、读档不重复发点的流程未改。
- `scripts/ui/system_panel.gd`（共享文件，见 §3）
  - 属性境界页新增「属性加点」卡片：头部行显示可用属性点、洗尘丹 ×N、洗点按钮、调试授丹按钮；七项基础各一行（名称、当前值、每点效果、加点数 / 上限、+1 按钮，命名 `Alloc_<attr_id>`）；四项进阶、四项特色只读行。
  - 三个处理器：`_on_allocate_pressed` / `_on_wash_pressed` / `_on_give_dan_pressed`；失败走 HUD `show_toast`，文案映射到 `zh_CN.csv` 键。
  - 显示格式化：`point` 单位不上界面，`ratio` 按 %、`layer` 按「层」；`cap ≥ 999999` 显示「不限」；只读行用「上限」不写「加点」。
- `data/localization/zh_CN.csv`
  - M4-2 文案键 12 条：`attr.free_points`、`attr.wash`、`attr.wash_ok`、`attr.wash_no_item`、`attr.wash_no_points`、`attr.alloc_not_enough`、`attr.alloc_over_cap`、`attr.alloc_not_allocatable`、`attr.group_base`、`attr.group_adv`、`attr.group_special`、`attr.give_dan`。
- `docs/research/data_notes.md`
  - 补 §7：`attrs.csv` 15 行口径（七项基础表 + 进阶/特色表）、`stats_rules.csv` 11 键值与引用行号、减伤公式与暴伤封顶待接说明。

### 既有数据表（核对口径，数值未改）
- `data/numbers/attrs.csv`（15 行）、`data/numbers/stats_rules.csv`（11 行）：规则数值表，由 `build_data.py` / `data_summary.json` 生成；本轮未改数值。

## 3. 共享文件改动（便于组织者合入）

| 共享文件 | 改动点 | 影响面 |
| --- | --- | --- |
| `scripts/autoload/game_state.gd` | 仅扩展 `reset()` 重置字段并重算基准；字段、存档结构、读档口径未变 | 向后兼容；旧档可读；新游戏重置更干净 |
| `scripts/ui/system_panel.gd` | 属性境界页新增属性加点卡片与三个处理器；未改任务/成就/图鉴/规矩四个页签 | 仅属性境界页；HUD 已连 `hp_changed/mp_changed/state_changed`，`recalc` 会发这三个信号，无需改 HUD |
| `data/localization/zh_CN.csv` | 追加 12 条 M4-2 文案键；既有键未改 | 仅新增键；回退文案在代码 `DataTables.t(key, fallback)` 内 |

## 4. 怎么用

1. 主菜单进入大世界，按 Tab 打开系统面板，停在「属性境界」页。
2. 「属性加点」卡片头部显示可用属性点与洗尘丹数量；七项基础右侧 +1 按钮各加 1 点，点数不足或触顶时按钮禁用，点击失败弹 toast 说明原因。
3. 洗点：有洗尘丹且已加点时点「洗点（洗尘丹）」，全部加点退回为可用点，扣 1 个洗尘丹；未加点时洗点按钮置灰。
4. 「授予洗尘丹（调试）」为调试入口，测试/探针授丹用；正式玩法的洗尘丹获取途径由后续模块接入。
5. 进阶、特色八项为只读派生行，当前值与上限随加点与境界基准刷新。

## 5. 怎么测

环境：本地 Windows，仅 PowerShell；每步先 `$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'`。Godot：`D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe`。

- 数据校验（Python）：`python tools/validate_data.py`
- headless 回归：`pwsh -File tests/run_regression.ps1`（自动遍历 `test_*.gd` + `validate_data.gd`）
- 单测：`& $G --headless --path . --script res://tests/test_m4_2_stats.gd`
- 实机探针：`& $G --rendering-driver opengl3 --resolution 1920x1080 --path . --script res://tests/capture_m4_2_stats.gd`
- 60fps / bench：`& $G --rendering-driver opengl3 --resolution 1920x1080 --path . --script res://tests/bench_60fps.gd`

## 6. 测试结果

### headless 单测（test_m4_2_stats.gd）
- `RESULT pass=134 fail=0`，0 条 SCRIPT ERROR。

### 全量回归（run_regression.ps1）
- `RESULT pass=537 fail=0 script_error=0`。
- 基线既有测试全部保持通过：test_battle_exp 28、test_intox_stats 36、test_m4_1_realm 146、test_quest_flow 39、test_rule_book 34、test_save_load 32、test_state_core 23、test_wine_effects 42；validate_data.gd 23。
- 新增 test_m4_2_stats 134。

### 数据校验
- Python `validate_data.py`：`RESULT pass=72 fail=0`。
- GDScript `validate_data.gd`：23 断言通过（回归内含，0 SCRIPT ERROR）。

### 探针输出摘录（capture_m4_2_stats.gd，实机 1920×1080）
```
STEP[world] state=1 level=1 free_points=10 hp=3000/3000 mp=100/100
PASS 开场为 1 级
PASS 开场可用点 10
SHOT res://docs/qa/screenshots_m4_2/01_before_allocate.png
STEP[panel] 可用点=10 洗尘丹=0 生命=3000/3000
PASS 面板可用点显示 10
SHOT res://docs/qa/screenshots_m4_2/02_panel_before.png
STEP[allocate] 可用点=7 生命=3000/3150 攻击=120
PASS 三次加点后可用点 7
PASS 生命上限随加点抬高
PASS 生命加点记 3
SHOT res://docs/qa/screenshots_m4_2/03_after_allocate.png
PASS 调试授予洗尘丹 1 个
STEP[wash] 可用点=10 生命=3000/3000 洗尘丹=0 生命加点=0
PASS 洗后可用点回 10
PASS 洗后生命加点清零
PASS 洗后生命上限回到基准
PASS 洗后洗尘丹扣 1
SHOT res://docs/qa/screenshots_m4_2/04_after_wash.png
PASS 再用丹后重分两点
PASS 重分后可用点 8
SHOT res://docs/qa/screenshots_m4_2/05_reallocate.png
SHOT res://docs/qa/screenshots_m4_2/06_adv_special.png
PROBE RESULT pass=13 fail=0
```
- 读数核对：加点 3 次生命上限 3000→3150（每点 +50）；洗点后回 3000、点数回 10、洗尘丹扣 1；重分 2 点后生命 3100、点数 8、洗尘丹 ×1。
- 探针存档只用槽 1，跑完已 `clear_slot(1)`；未依赖全局 user:// 旧存档；未 kill 其他 Godot 进程。

## 7. 截图清单（1920×1080，opengl3）

目录：`D:\文档\游戏文件\_worktrees_xun\m4-2-stats\xun\docs\qa\screenshots_m4_2\`

| 文件 | 阶段 | 核对结论 |
| --- | --- | --- |
| `01_before_allocate.png` | 大世界开场 1 级 | HUD Lv.1，气血 3000/3000，灵力 100/100；任务追踪、NPC、木桩、灯笼齐备；文字清晰，无缺贴图、无叠压退化 |
| `02_panel_before.png` | 面板属性境界页开场 | 可用属性点 10，洗尘丹 ×0；信息卡与基准三围在位；自绘漆器面板风格延续 |
| `03_after_allocate.png` | 生命加点 3 次后 | 可用点 7，生命 3150，加点 3 / 不限；+1 按钮金色边框可用；`point` 单位未外露，上限显示「不限」 |
| `04_after_wash.png` | 洗点后 | 可用点 10，生命 3000，加点 0 / 不限；洗尘丹 ×0；洗点按钮置灰禁用 |
| `05_reallocate.png` | 再授丹重分两点后 | 可用点 8，洗尘丹 ×1，生命 3100，加点 2；洗点按钮可用 |
| `06_adv_special.png` | 进阶 / 特色只读行（滚到底部） | 破甲 上限 50%、韧性 60%、吸血 20%、霸体 3 层；酒量 50%、悟性 20%、气运 20%、魅力 10%；只读行无 +1 按钮；醉意档位、已解锁能力分区在位 |

## 8. FPS / bench 实测

- 环境：本地 Windows，OpenGL 3.3 Compatibility，1920×1080，`tests/bench_60fps.gd`。
- 段一 大世界空闲（锁 60fps + vsync 开）：150 帧 / 2.50s，**60.0 fps**，p95 帧时 16.74 ms，max 17.02 ms；`idle_ok=true`。
- 段二 大世界 bench（禁 vsync、不限帧）：272 帧 / 2.01s，**135.6 fps**，p95 10.17 ms，max 10.55 ms。
- 段三 遭遇战 bench（禁 vsync、不限帧）：229 帧 / 2.00s，**114.5 fps**，p95 9.94 ms，max 12.64 ms。

## 9. 遗留与待接

1. 完整战斗公式归 M4-7：本模块只给减伤率公式、暴伤封顶口径与派生值；伤害结算、装备/天赋对暴伤上限的加成未接入。`crit_damage_cap()` 目前回落默认 4.0（400%），该键尚未登记进 `stats_rules.csv`，M4-7 接入时补齐。
2. 装备加成（M4-6 以后）暂未接入：`recalc` 只叠境界基准与加点；后续装备词条需在换算链路上追加。
3. 悟性突破成功率判定归 M4-4：本模块只给 `insight_breakthrough_bonus()` 口径值，突破流程与失败率未实现。
4. 洗尘丹正式获取途径（掉落、商店、任务奖励）由后续玩法模块接入；面板「授予洗尘丹（调试）」仅测试用。
5. 进阶/特色八项当前为派生口径展示，其在战斗、酿酒、好感等系统中的实际生效效果，随对应模块逐项落地。
