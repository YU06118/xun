# M4-1 等级与境界 · QA 报告

- 模块：等级 1–60、经验池（入池循环升级、残量保留、封顶不结转）、七大境 + 小阶自动晋阶、大境上限与突破占位、基准三围、历练木桩、击杀发经验、面板属性境界页。
- 基线：旧 Demo 像素 + 水墨 HD-2D 表现层，规则基线 v1.3（`docs/qa/v13_rules_baseline.md`）。
- 工程根：`D:\文档\游戏文件\_worktrees_xun\m4-1-realm\xun`（worktree 分支 `feat/m4-1-realm`，基于 main @43541ad）。

## 1. 口径依据

| 口径 | v1.3 原文位置 | 本模块落地 |
| --- | --- | --- |
| 等级上限 60；六境 + 终境「开天门」；小阶初/中/后自动晋阶 | §6.1 表40，`docs/reference/立项版v1.3_全文.txt` 行 748–759 | `RealmSystem.LEVEL_MAX=60`；`sub_stage()` 按境区间三段均分；`realm_for_level()` 锚点定位 |
| 七境等级区间与突破目标（一酌 1–9 → 两盏 10–18 → 三巡 19–27 → 五斗 28–36 → 七醉 37–45 → 九问 46–54 → 开天门 55–60） | §6.1 表40 行 751–757；`data/numbers/realms.csv` 7 行 | CSV 驱动，改 CSV 改数值；派生表 `data/generated/realm_levels.csv` 60 行 |
| 基准生命/攻击/防御端点（表47） | §6.7 表47，行 852–862 | `base_attrs()` 优先派生表，缺行兜底按 realms.csv 区间线性插值 |
| 灵力/速度/暴击/闪避默认基准（生命随境界等级成长；灵力脱战回复；暴击基础 5%；闪避上限 30%） | §6.2 表41，行 760–777 | `base_attrs()` 补 `mp/speed/crit/dodge`，取 `stats_rules.csv` 规则值；加点叠加归 StatsSystem（M4-2） |
| 首次大境突破（一酌→两盏）默认 100% 成功 | §6.1 行 759 | 占位接口 `apply_breakthrough()` 不校验成功率；材料/失败率/悟性加成留 M4-4 |
| 突破成功只开下一境等级上限，属性主要靠升级与加点 | §6.1 行 749 | 突破后落新境下限 1 级、经验清零、刷新基准上限 |
| 任务书 M4-1 范围 | 《醺》全量开发任务书（v1.3 立项版）.md 行 80 | `systems/realm_system.gd`；GameState `level/exp/realm`；`realms.csv`；基准表 §6.7 表47 |

## 2. 改动文件清单

### 新增
- `tests/test_m4_1_realm.gd`：headless 测试，146 条断言，覆盖全局/大境上限、等级定位、小阶边界、基准三围端点、经验边界（0/负/差 1/刚好满/存量结转/大额跨多级/封顶溢出/终境往返）、派生表累计一致、升级联动、突破占位、存档往返与坏档容错、refresh/recalc 区分、木桩注册、战斗经验按 id 取表、M3 既有字段兼容。
- `tests/capture_m4_1_realm.gd`：真实窗口探针（opengl3，1920×1080，`Input.parse_input_event` 真实键鼠），主菜单 → 大世界 1 级 → 木桩 F 逐级到 9 级封顶 → 面板境界页核对 → 占位突破到两盏 10 级；探针只写槽 3，跑完 `clear_slot(3)` 清理。
- `docs/qa/screenshots_m4_1/`：实机截图目录（4 张）。

### 修改（按文件）
- `scripts/systems/realm_system.gd`
  - `base_attrs(level)` 由 hp/atk/def 扩为 hp/mp/atk/def/speed/crit/dodge 七项；`mp/speed/crit/dodge` 经 `_rule_num()` 读 `stats_rules.csv`，表缺失回落默认值。
  - 新增 `is_at_cap(gs)`、`exp_budget(gs)`（未封顶为本境每级经验；封顶返回本境累计经验）。
  - 既有 `add_exp` / `refresh_base_stats` / `recalc_base_only` / `can_breakthrough` / `apply_breakthrough` 口径保持 v13 过验版本，未改语义。
- `scripts/autoload/game_state.gd`
  - 新增 `is_at_cap()`、`exp_budget()` 委托到 RealmSystem；`base_attrs()` 委托保持。
  - 存档往返（`to_dict/from_dict`）、读档只重算上限不回满 hp/mp 的既有流程未改。
- `scripts/world/world_area.gd`（共享文件，改动集中在木桩）
  - 新增信号 `dummy_exp_granted(amount, result)`；常量 `DUMMY_POS`（出生点南侧，靠近土地庙）。
  - `_rebuild_interactables()` 注册 `kind=dummy`；`interact()` 分支 `_interact_dummy()`：按当前大境每级经验入账，回执上抛 Main。
  - 就近提示「F 历练木桩（训练用，本级经验）」；名牌写入 `get_screen_labels()`；`get_dummy_pos()` 供测试/探针定位。
- `scripts/world/world_scene_painter.gd`（共享文件，改动集中在木桩）
  - 实体排序表追加 dummy；`_draw_dummy_entity()` 复用稻草人贴图与阴影，中性灰调，名牌「历练木桩」，与警戒中的田埂假人区分。
- `scripts/main.gd`（共享文件）
  - 连接 `dummy_exp_granted`；`_on_dummy_exp_granted()` 弹木桩回执 toast（升级带等级/境界/小阶，封顶提示等待突破），刷新 HUD。
- `scripts/ui/system_panel.gd`（共享文件，属性境界页）
  - 信息卡补「小阶」；「本级经验」显示 `当前 / 上限`；新增「基准三围 · 按等级」分区，展示基准生命/灵力/攻击/防御/速度/暴击/闪避（未叠加自由属性点）。
  - 沿用旧 Demo 自绘面板风格，未回退默认灰黑控件。

### 未改动（核对后确认无需动）
- `scripts/battle/battle_manager.gd`：胜利结算已走 `GameState.add_exp` → RealmSystem；敌人经验由 `monsters.csv`/`bosses.csv` 按 id 取 `exp_reward`（by_id），本模块只核对口径，未改结算代码。
- `tests/` 既有 7 个 `test_*.gd`（257 断言）未删未改弱。
- `data/numbers/realms.csv`、`data/generated/realm_levels.csv` 数值未改。

## 3. 共享文件改动（便于组织者合入）

| 共享文件 | 改动点 | 影响面 |
| --- | --- | --- |
| `scripts/autoload/game_state.gd` | 追加 `is_at_cap()`、`exp_budget()` 两个委托方法；字段与存档结构未变 | 向后兼容；旧档可读 |
| `scripts/main.gd` | 新增一行信号连接 + 一个回执处理方法；未改菜单/世界/战斗状态机 | 仅木桩回执链路 |
| `scripts/world/world_area.gd` | 木桩交互点、信号、提示、名牌、定位接口；未改 NPC/纸条/遭遇战/醉意过滤 | 木桩为新增独立实体 |
| `scripts/world/world_scene_painter.gd` | 实体表追加 dummy 分支 + 一个绘制函数；未改既有实体绘制 | 木桩视觉独立 |
| `scripts/ui/system_panel.gd` | 属性境界页补小阶/经验上限/基准三围分区；未改其余四个页签 | 仅属性境界页 |
| `scripts/battle/battle_manager.gd` | 无改动 | — |

## 4. 怎么用

1. 进入大世界（主菜单开始），出生点南侧可见稻草人「历练木桩」。
2. 走到木桩旁按 F：发放当前大境每级经验；HUD toast 显示入账经验、等级、境界、小阶。
3. 按 Tab 打开系统面板，「属性境界」页查看境界/小阶/等级/本级经验与上限/当前三围/基准三围。
4. 升到本境上限（一酌 9 级）后占位突破接口就绪；完整突破流程（任务、材料、失败率、悟性加成）由 M4-4 接入。

## 5. 怎么测

环境：本地 Windows，仅 PowerShell；每步先 `$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'`。Godot：`D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe`。

- 数据校验（Python）：`python tools/validate_data.py`
- headless 回归：`pwsh -File tests/run_regression.ps1`（自动遍历 `test_*.gd` + `validate_data.gd`）
- 单测：`& $G --headless --path . --script res://tests/test_m4_1_realm.gd`
- 实机探针：`& $G --rendering-driver opengl3 --resolution 1920x1080 --path . --script res://tests/capture_m4_1_realm.gd`
- 60fps / bench：`& $G --rendering-driver opengl3 --resolution 1920x1080 --path . --script res://tests/bench_60fps.gd`

## 6. 测试结果

### headless 单测（test_m4_1_realm.gd）
- `RESULT pass=146 fail=0`，0 条 SCRIPT ERROR。
- 覆盖断言：全局上限 60；七境上限；14 个等级锚点定位；小阶边界（初/中/后）；基准三围 1/9/10/18/60 端点 + 七项键齐全；经验 0/负/差 1/刚好满/存量结转/大额跨多级/封顶溢出/终境往返；派生表 60 行连续、累计经验与源表一致；升级联动补满；占位突破成功与终境拒破；存档往返一致、坏档/空字典容错；recalc 保留 hp/mp、refresh 补满；木桩注册与入账；战斗经验按 id 取表；M3 酒/醉意/复苏度往返兼容。

### 全量回归（run_regression.ps1）
- `RESULT pass=403 fail=0 script_error=0`。
- 既有 7 个测试 257 断言全部保持通过：test_battle_exp 28、test_intox_stats 36、test_quest_flow 39、test_rule_book 34、test_save_load 32、test_state_core 23、test_wine_effects 42。
- 新增 test_m4_1_realm 146；validate_data.gd 23。

### 数据校验
- Python `validate_data.py`：`RESULT pass=72 fail=0`。
- GDScript `validate_data.gd`：23 断言通过。

### 探针输出摘录（capture_m4_1_realm.gd，实机）
```
STEP[level1] state=1 level=1 exp=0 realm=一酌
STATE[level1] hp=3000/3000 mp=100/100 atk=120 def=40 spd=220 crit=0.050 level=1 exp=0 realm=一酌 stage=初
BASE[level1] hp=3000.0 mp=100.0 atk=120.0 def=40.0 speed=220.0 crit=0.050 dodge=0.000
STEP[capped] F 按压 8 次 level=9 exp=1200 realm=一酌
STATE[capped] hp=8000/8000 mp=100/100 atk=320 def=100 spd=220 crit=0.050 level=9 exp=1200 realm=一酌 stage=后
BASE[capped] hp=8000.0 mp=100.0 atk=320.0 def=100.0 speed=220.0 crit=0.050 dodge=0.000
STEP[panel] 境界=一酌 小阶=后 本级经验=1200 上限=1200.0
STEP[breakthrough] res={ "ok": true, "realm": "两盏", "level": 10 }
STEP[level10] level=10 exp=0 realm=两盏 小阶=初
STATE[level10] hp=15000/15000 mp=100/100 atk=600 def=200 spd=220 crit=0.050 level=10 exp=0 realm=两盏 stage=初
BASE[level10] hp=15000.0 mp=100.0 atk=600.0 def=200.0 speed=220.0 crit=0.050 dodge=0.000
PROBE RESULT pass=9 fail=0
```
- 读数与表47端点一致：1 级 3000/120/40；9 级 8000/320/100；10 级 15000/600/200。
- 木桩 F 入账 133 经验/次（一酌 1200/9 取整），8 次到 9 级封顶；突破后两盏 10 级、经验清零。
- 探针存档只用槽 3，跑完已 `clear_slot(3)`；未依赖全局 user:// 旧存档；未 kill 其他 Godot 进程。

## 7. 截图清单（1920×1080，opengl3）

目录：`D:\文档\游戏文件\_worktrees_xun\m4-1-realm\xun\docs\qa\screenshots_m4_1\`

| 文件 | 阶段 | 核对结论 |
| --- | --- | --- |
| `level_1_world.png` | 大世界 1 级，一酌·初 | HUD Lv.1，气血 3000/3000，灵力 100/100；木桩稻草人、NPC 陈老栓、村口告示、灯笼齐备；文字清晰，无缺贴图、无叠压退化 |
| `level_9_capped.png` | 一酌 9 级封顶 | HUD Lv.9，气血 8000/8000；木桩名牌可读；toast 逐级记录到「9 级·后」；无缺贴图、无退化 |
| `level_10_breakthrough.png` | 占位突破后两盏 10 级 | HUD Lv.10，气血 15000/15000；境界两盏·初；木桩与场景正常；文字清晰 |
| `panel_realm_attr.png` | 属性境界页（9 级封顶态） | 境界一酌、小阶后、等级 Lv.9、本级经验 1200/1200；攻击 320、防御 100、速度 220、暴击 5%、闪避 0%；「基准三围·按等级」分区在位（基准生命 8000、基准灵力 100，其余随面板滚动查看）；自绘面板风格保持 |

## 8. FPS / bench 实测

- 环境：NVIDIA GeForce RTX 3050 Laptop GPU，OpenGL 3.3 Compatibility，1920×1080。
- 段一 大世界空闲（锁 60fps + vsync 开）：150 帧 / 2.50s，**60.0 fps**，p95 帧时 16.76 ms，max 16.88 ms；`idle_ok=true`（门槛 ≥120 帧、≥59 fps、p95 ≤18 ms）。
- 段二 大世界 bench（禁 vsync、不限帧）：271 帧 / 2.01s，**135.1 fps**，p95 10.20 ms，max 11.38 ms。
- 段三 遭遇战 bench（3×m1_1，禁 vsync、不限帧）：235 帧 / 2.00s，**117.4 fps**，p95 9.64 ms，max 13.12 ms。

## 9. 遗留与待接

1. 突破完整流程留 M4-4：突破任务、材料清单、失败率（首战后可重试）、悟性加成成功率、失败材料消耗不掉等级；本模块 `can_breakthrough/apply_breakthrough` 仅占位接口，不校验成功率。
2. 终境「开天门」经验表为「满级」占位，无下一级；终境内部 55→60 的经验成长口径待 M4-4/后续数值模块确认。
3. 面板「基准三围」分区七项在小屏分辨率下需滚动查看；后续可随面板布局调整列宽，本次不改既有排版。
4. 世界区域 `area_01` 的 NPC/纸条/区域配置表为基线既有缺项，运行时回退默认配置并打 WARNING（非本模块引入）；不影响 M4-1 功能与读数。
5. 灵力/速度/暴击/闪避的基准成长随境界等级变化的部分，归 StatsSystem（M4-2）；本模块基准值取规则默认，未自行叠加点数。
