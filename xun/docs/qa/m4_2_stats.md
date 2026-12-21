# M4-2 属性体系 · QA 报告

- 模块：15 项属性（7 基础可加点 / 4 进阶 / 4 特色）、属性点发放（初始 10、每级 +5、60 级累计 305）、洗尘丹全额返还洗点、面板真实可点、HUD 随重算刷新、减伤率公式与后续模块复用口径。
- 基线：旧 Demo 像素 + 水墨 HD-2D 表现层，规则基线 v1.3（`docs/qa/v13_rules_baseline.md`），M4-1 等级境界已合入。
- 工程根：`D:\文档\游戏文件\_worktrees_xun\m4-2-stats\xun`（worktree 分支 `feat/m4-2-stats`）。
- 本版含交叉验证整改：P1-1 升级/突破后加点加成保留；P2-1 暴伤封顶键登记规则表；P2-2 当前生命/灵力跟随上限；P2-3 调试授丹入口默认隐藏；P2-4 点数型上限显示口径；P2-5 十五项口径写明。处置对照见 §3。

## 1. 口径依据

| 口径 | v1.3 原文位置 | 本模块落地 |
| --- | --- | --- |
| 15 项属性定义（7 基础 / 4 进阶 / 4 特色），每点效果与上限 | §6.2 表41，`docs/reference/立项版v1.3_全文.txt` 行 760–777 | `data/numbers/attrs.csv` 15 行；`StatsSystem` 经 DataTables 读表，脚本不写死规则数值 |
| 属性点：初始 10、每级 +5；60 级累计 305（10 + 5×59） | §6.3 属性点/洗点，行 778–781；附录 E 表73 行 1527–1533 | `stats_rules.csv`：`initial_attr_points=10`、`attr_points_per_level=5`、`level_max=60`、`total_attr_points_at_60=305`；`expected_granted(level)` 按口径累计 |
| 洗尘丹洗点全额返还，扣 1 个洗尘丹 | §6.3 行 780 | `wash(gs)`：返还比例 `wash_return_ratio=1.0`，七项基础加点清零，`consume_consumable("xichen_dan")` 扣丹；无丹/无可洗点数拒绝且状态不变 |
| 暴击上限 60%、闪避上限 30%；减伤率上限 75% | §6.7 表47 与战斗公式，行 852–866；表73 行 1533 | `attrs.csv` cap 列；`recalc()` 对暴击/闪避夹上限；`defense_reduction()` 夹到 75% |
| 减伤率公式：防御 /（防御 + 同级标准防御 × 3） | §6.7 行 866；表73 行 1533 | `defense_reduction(defense, standard_def)`：标准防御倍数 `defense_standard_mult=3`；防御或标准防御为 0 返回 0 |
| 暴伤基础 250%、封顶 400% | §6.7 行 868 | 规则键 `crit_dmg_cap=4.0`；`crit_damage_cap()` 读规则表，封顶 400%；完整伤害结算归 M4-7 |
| 悟性突破加成（每点 0.2%，上限 +20%）；霸体层数、破甲/韧性/吸血等派生 | 表41 行 760–777 | `insight_breakthrough_bonus(gs)` 夹到悟性上限；`derived_value(gs, cn)` 比率夹上限、层数原样返回 |

## 2. 改动文件清单

### 新增
- `tests/test_m4_2_stats.gd`：headless 测试，148 条断言。覆盖：初始 10 点 / 15 键 / 7 可加点；升级按 `expected_granted` 发点；连升多级累计一致；存档往返不重复发点；加点扣点写入 `attrs`；点数不足拒绝；暴击 60 点、闪避 30 点触顶拒绝与封顶；洗点全额返还 / 加点清零 / 扣丹；无丹拒绝、无点拒绝；15 项换算区间；减伤 25% / 75% / 0 公式；M3a 酒量系数、M3c 气运派生、M4-1 基准兼容；坏档容错；往返一致；60 级累计 305；悟性加成 / 暴伤上限 / 霸体层数 / 破甲派生；未知属性、非法点数拒绝；**升级 1 级 / 跨多级连升 / 突破后攻击与生命上限保留加点部分，读档往返一致**；加点后当前生命补到新上限。
- `tests/capture_m4_2_stats.gd`：真实窗口探针（opengl3，1920×1080，`Input.parse_input_event` 真实鼠标）。主菜单 → 大世界 1 级 → 面板 → 生命 +1 三次（点数 10→7、血上限 3000→3150）→ 升级到 3 级核对加点保留 → 授丹 → 洗点（加点清零、生命回到当前等级基准、丹扣 1）→ 再授丹重分两点。探针只写槽 1，跑完 `clear_slot(1)`；调试授丹入口由探针置 `show_debug_actions=true` 开启。
- `docs/qa/screenshots_m4_2/`：实机截图 7 张（见 §8）。

### 修改
- `scripts/systems/stats_system.gd`
  - 基线骨架保留：15 项定义、点数发放、`allocate` / `wash` 拒绝口径、`recalc` 换算、减伤公式、`panel_summary`。
  - 后续模块复用口径：`insight_breakthrough_bonus(gs)`、`crit_damage_cap()`、`derived_value(gs, cn)`。
  - `recalc` 当前值跟随口径：上限提升且当前值原本已满时，当前值随上限补满；半血/读档保留现状并夹取，避免 3000/3100 半血观感。
- `scripts/autoload/game_state.gd`（共享文件，见 §4）
  - 升级回执 `_on_realm_level_changed`：补发属性点后按基准 + 加点重算三围；突破回执 `_on_realm_changed`：切换境界后重算基准 + 加点，保证同会话升级/突破后已分配加成不丢。
  - 新增调试开关 `show_debug_actions: bool = false`（不写存档）；`reset()` 扩展重置 M4-1/M4-2 状态；既有存档往返、缺字段默认、类型错/越界钳制、未知键保留、读档不重复发点流程未改。
- `scripts/ui/system_panel.gd`（共享文件，见 §4）
  - 属性境界页「属性加点」卡片：头部行显示可用属性点、洗尘丹 ×N、洗点按钮；七项基础各一行（名称、当前值、每点效果、加点数、+1 按钮，命名 `Alloc_<attr_id>`）；四项进阶、四项特色只读行。
  - 洗点/授丹/加点三个处理器；失败走 HUD `show_toast`，文案映射 `zh_CN.csv` 键。
  - 显示格式化：`point` 单位不上界面，`ratio` 按 %、`layer` 按「层」；点数型行不甩上限占位，比例/层数型行显示「加点 n / 上限」；只读行用「上限」。
  - 调试授丹按钮仅在 `show_debug_actions` 开启时构建，默认正式画面隐藏。
- `data/localization/zh_CN.csv`
  - M4-2 文案键 12 条：`attr.free_points`、`attr.wash`、`attr.wash_ok`、`attr.wash_no_item`、`attr.wash_no_points`、`attr.alloc_not_enough`、`attr.alloc_over_cap`、`attr.alloc_not_allocatable`、`attr.group_base`、`attr.group_adv`、`attr.group_special`、`attr.give_dan`。
- `data/numbers/stats_rules.csv`（12 行）
  - 新增 `crit_dmg_cap,4.0,暴伤封顶倍率（§6.7 行868；基础 250%、封顶 400%）`；校验期望在 Python 与 GDScript 两侧同步。
- `docs/research/data_notes.md`
  - 补 §7：`attrs.csv` 15 行口径（七项基础表 + 进阶/特色表）、`stats_rules.csv` 12 键值与引用行号、减伤公式与暴伤封顶口径。

### 既有数据表（核对口径，数值未改）
- `data/numbers/attrs.csv`（15 行）：规则数值表，由 `build_data.py` / `data_summary.json` 生成；本轮未改数值。

## 3. 交叉验证问题处置对照

| 编号 | 问题 | 处置 | 验证 |
| --- | --- | --- | --- |
| P1-1 | 同会话升级/突破后，已分配到生命/攻击/防御的加点加成被清掉，读档后才恢复 | 根因：`realm_system.refresh_base_stats` 基准重置后，`game_state` 升级回执只发点未调 `stats_system.recalc`。修复：升级回执补发点后 `recalc` 叠入加点；新增突破回执 `_on_realm_changed` 切换境界后 `recalc`；`recalc` 内保留加点换算 | headless：升级 1 级、跨多级连升到封顶、突破到两盏后攻击/生命上限均保留加点部分；存档往返一致。探针：加点后升到 3 级，生命 4400 = 基准 4250 + 3×50，攻击 170 = 基准 |
| P2-1 | `crit_dmg_cap` 未登记规则表 | 已登记 `stats_rules.csv`：`crit_dmg_cap=4.0`；Python 校验键集合与行数、GDScript 行数期望同步为 12 | Python `validate_data.py` 72/0；GDScript `validate_data.gd` 23/0 |
| P2-2 | 加生命/灵力上限后当前 hp/mp 跟随口径不清 | 口径：上限提升且当前值原本已满时，当前值随上限补满；半血/读档保留现状并夹取（不强制回满）。`recalc` 统一处理，加点/升级/突破链路一致 | headless：加生命 2 点后当前生命 = 新上限；探针：加点后 3150/3150，升级后 4400/4400 |
| P2-3 | 「授予洗尘丹（调试）」按钮在正式画面可见 | 按钮改为仅 `GameState.show_debug_actions=true` 时构建；默认关闭、不写存档；探针/测试手动开启 | 代码 gate 核对；探针流程开启后按钮在位，正式默认路径不构建 |
| P2-4 | 点数型 `max_points` 显示口径粗糙（999999 占位甩出） | 点数型行只显示「加点 n」；比例/层数型行显示「加点 n / 上限（% / 层）」；`cap≥999999` 不再上界面 | 截图 03/04/05 点数行无上限占位；06 比例/层数行带上限 |
| P2-5 | 15 项口径需在 QA 写明 | 本报告 §1 表 + §2 清单 + `data_notes.md` §7 两张表列全 15 项（含霸体 layer、悟性/气运等特色项）每点效果与上限 | 见 §1、§8 与 `docs/research/data_notes.md` |

## 4. 共享文件改动（便于组织者合入）

| 共享文件 | 改动点 | 影响面 |
| --- | --- | --- |
| `scripts/autoload/game_state.gd` | 升级/突破回执补 `recalc`；新增调试开关 `show_debug_actions`；`reset()` 重置字段并重算基准；字段、存档结构、读档口径未变 | 向后兼容；旧档可读；新游戏重置更干净；调试入口默认不出现 |
| `scripts/ui/system_panel.gd` | 属性境界页加点卡片、三处理器、显示格式化、调试按钮 gate；未改任务/成就/图鉴/规矩四个页签 | 仅属性境界页；HUD 已连 `hp_changed/mp_changed/state_changed`，`recalc` 会发这三个信号，无需改 HUD |
| `data/localization/zh_CN.csv` | 追加 12 条 M4-2 文案键；既有键未改 | 仅新增键；回退文案在代码 `DataTables.t(key, fallback)` 内 |

## 5. 怎么用

1. 主菜单进入大世界，按 Tab 打开系统面板，停在「属性境界」页。
2. 「属性加点」卡片头部显示可用属性点与洗尘丹数量；七项基础右侧 +1 按钮各加 1 点，点数不足或触顶时按钮禁用，点击失败弹 toast 说明原因。
3. 洗点：有洗尘丹且已加点时点「洗点（洗尘丹）」，全部加点退回为可用点，扣 1 个洗尘丹；未加点时洗点按钮置灰。
4. 进阶、特色八项为只读派生行，当前值与上限随加点与境界基准刷新。
5. 「授予洗尘丹（调试）」为调试入口，正式画面默认隐藏；测试/探针置 `GameState.show_debug_actions=true` 后显示。

## 6. 怎么测

环境：本地 Windows，仅 PowerShell；每步先 `$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'`。Godot：`D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe`。

- 数据校验（Python）：`python tools/validate_data.py`
- headless 回归：`pwsh -File tests/run_regression.ps1`（自动遍历 `test_*.gd` + `validate_data.gd`）
- 单测：`& $G --headless --path . --script res://tests/test_m4_2_stats.gd`
- 实机探针：`& $G --rendering-driver opengl3 --resolution 1920x1080 --path . --script res://tests/capture_m4_2_stats.gd`
- 60fps / bench：`& $G --rendering-driver opengl3 --resolution 1920x1080 --path . --script res://tests/bench_60fps.gd`

## 7. 测试结果

### headless 单测（test_m4_2_stats.gd）
- `RESULT pass=148 fail=0`，0 条 SCRIPT ERROR。

### 全量回归（run_regression.ps1）
- `RESULT pass=551 fail=0 script_error=0`。
- 基线既有测试全部保持通过：test_battle_exp 28、test_intox_stats 36、test_m4_1_realm 146、test_quest_flow 39、test_rule_book 34、test_save_load 32、test_state_core 23、test_wine_effects 42；validate_data.gd 23。
- 新增 test_m4_2_stats 148。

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
STEP[allocate] 可用点=7 生命=3150/3150 攻击=120
PASS 三次加点后可用点 7
PASS 生命上限随加点抬高
PASS 生命加点记 3
SHOT res://docs/qa/screenshots_m4_2/03_after_allocate.png
STEP[levelup] level=3 生命=4400/4400 攻击=170 基准生命=4250 基准攻击=170
PASS 升级后生命上限保留 3 点加点
PASS 升级后攻击保留基准（无攻击加点）
SHOT res://docs/qa/screenshots_m4_2/03b_after_levelup.png
STEP[grant_dan] 洗尘丹=1
PASS 调试授予洗尘丹 1 个
STEP[wash] 可用点=20 生命=4250/4250 洗尘丹=0 生命加点=0 基准生命=4250
PASS 洗后可用点=当前等级应发口径
PASS 洗后生命加点清零
PASS 洗后生命上限回到当前等级基准
PASS 洗后洗尘丹扣 1
SHOT res://docs/qa/screenshots_m4_2/04_after_wash.png
STEP[reallocate] 可用点=18 生命加点=2 洗尘丹=1
PASS 再用丹后重分两点
PASS 重分后可用点=应发口径减 2
SHOT res://docs/qa/screenshots_m4_2/05_reallocate.png
SHOT res://docs/qa/screenshots_m4_2/06_adv_special.png
PROBE RESULT pass=15 fail=0
```
- 读数核对：加点 3 次生命上限 3000→3150；升到 3 级后生命 4400 = 基准 4250 + 3×50，攻击 170 = 基准（无攻击加点）；洗点后加点清零、生命回到当前等级基准 4250、洗尘丹扣 1；重分 2 点后生命 4350、点数 18、洗尘丹 ×1。
- 点数口径：3 级应发 10 + 5×2 = 20；洗后 20，重分 2 点后 18。
- 探针存档只用槽 1，跑完已 `clear_slot(1)`；未依赖全局 user:// 旧存档；未 kill 其他 Godot 进程。

## 8. 截图清单（1920×1080，opengl3）

目录：`D:\文档\游戏文件\_worktrees_xun\m4-2-stats\xun\docs\qa\screenshots_m4_2\`

| 文件 | 阶段 | 核对结论 |
| --- | --- | --- |
| `01_before_allocate.png` | 大世界开场 1 级 | HUD Lv.1，气血 3000/3000，灵力 100/100；任务追踪、NPC、木桩、灯笼齐备；文字清晰，无缺贴图、无叠压退化 |
| `02_panel_before.png` | 面板属性境界页开场 | 可用属性点 10，洗尘丹 ×0；信息卡与基准三围在位；自绘漆器面板风格延续；调试授丹按钮未在默认路径构建 |
| `03_after_allocate.png` | 生命加点 3 次后（1 级） | 可用点 7，生命 3150，加点 3；点数型行不显示上限占位；+1 按钮金色边框可用 |
| `03b_after_levelup.png` | 加点后升到 3 级 | 可用点 17，生命 4400（基准 4250 + 3×50），攻击 170（基准）；加点加成同会话保留；基准三围分区在位 |
| `04_after_wash.png` | 洗点后（3 级） | 可用点 20，生命 4250，加点 0；洗尘丹 ×0；洗点按钮置灰禁用 |
| `05_reallocate.png` | 再授丹重分两点后（3 级） | 可用点 18，洗尘丹 ×1，生命 4350，加点 2；洗点按钮可用 |
| `06_adv_special.png` | 进阶 / 特色只读行（滚到底部） | 破甲 上限 50%、韧性 60%、吸血 20%、霸体 3 层；酒量 50%、悟性 20%、气运 20%、魅力 10%；只读行无 +1 按钮；醉意档位、已解锁能力分区在位 |

## 9. FPS / bench 实测

- 环境：本地 Windows，OpenGL 3.3 Compatibility，1920×1080，`tests/bench_60fps.gd`。
- 段一 大世界空闲（锁 60fps + vsync 开）：150 帧 / 2.50s，**60.0 fps**，p95 帧时 16.83 ms，max 17.07 ms；`idle_ok=true`。
- 段二 大世界 bench（禁 vsync、不限帧）：252 帧 / 2.00s，**125.8 fps**，p95 10.93 ms，max 11.69 ms。
- 段三 遭遇战 bench（禁 vsync、不限帧）：187 帧 / 2.00s，**93.5 fps**，p95 15.17 ms，max 18.09 ms。遭遇战帧时受本机后台负载影响有波动；空闲段 60fps 门禁通过。

## 10. 遗留与待接

1. 完整战斗公式归 M4-7：本模块只给减伤率公式、暴伤封顶口径与派生值；伤害结算、装备/天赋对暴伤上限的加成未接入。
2. 装备加成（M4-6 以后）暂未接入：`recalc` 只叠境界基准与加点；后续装备词条需在换算链路上追加。
3. 悟性突破成功率判定归 M4-4：本模块只给 `insight_breakthrough_bonus()` 口径值，突破流程与失败率未实现。
4. 洗尘丹正式获取途径（掉落、商店、任务奖励）由后续玩法模块接入；面板授丹入口为调试开关，正式画面默认隐藏。
5. 进阶/特色八项当前为派生口径展示，其在战斗、酿酒、好感等系统中的实际生效效果，随对应模块逐项落地。
