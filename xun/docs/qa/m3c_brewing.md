# M3c 酿酒小游戏 QA 报告

> 工程：`D:\文档\游戏文件\_worktrees_xun\m3c-brewing\xun`（Godot 4.8，像素 + 水墨 HD-2D，已迁 v1.3 规则基线）
> 工作分支：`feat/m3c-brewing`（worktree，基于 main @43541ad）；报告日期：2026-12-21
> 参考库：`xun_v13`（冻结只读，未改动）；基线报告：`docs/qa/v13_rules_baseline.md`

## 0. 结论先行

M3c 酿酒闭环在旧 Demo 主线落地：**选料 → 发酵（天数占位）→ 蒸馏 → 火候三段黄区（气运容错）→ 出酒**，可完整游玩，上品 +10%、试错两次记方、入库、存档往返均通过。

- headless 回归 **`RESULT pass=366 fail=0 script_error=0`**（基线业务 234 断言未删改弱；新增规则 87 + 面板 15 + 饮酒品质透传 7）。
- 数据校验：Python **72/0**、GDScript **23/0**；`brewing_config` 11 行、`zh_CN` 86 行，期望已同步。
- 真实窗口（opengl3，1920×1080，真实 push_input 键鼠）探针 **24/0**，0 SCRIPT ERROR；6 张截图逐张核对，无缺贴图、叠压、退化默认控件，文字清晰。
- 空闲 60fps 实测：大世界 60.0 fps / 酿酒面板 60.1 fps，p95 帧时 ≈16.7ms；禁 vsync bench 大世界 151.5 fps、面板 154.8 fps。
- 本轮交叉验证整改：P1-1 上品倍率在世界酒池与快捷栏两条饮酒路径闭环；P2-1/P2-3/P2-4 已修，P2-2/P2-5 标注遗留。

## 1. 范围与验收对照

- 任务书《醺》全量开发任务书（v1.3 立项版）M3c 行：酿酒小游戏（选料 → 发酵 → 蒸馏 → 火候三段黄区 → 出酒）；验收「酿出第一坛」。
- v1.3 全文 `docs/reference/立项版v1.3_全文.txt` 口径：
  - 行 1021 §8.5：流程 选料 → 发酵（按游戏内天数计）→ 蒸馏 → 火候小游戏 → 出酒。
  - 行 1023：三段火候按键停在黄区；命中黄区出普通，三次全中出「上品」，多 10% 效果。
  - 行 1024：配方来源（买/换/古方/奖励/试错），同一种配方试错两次后自动记下。
  - 行 1025、行 952–954、行 963：自酿只能出浊酒、青梅酿、高粱烧；其余酒靠买、掉、剧情。
  - 行 776：气运每点：火候容错 +0.3%。
- 基线接口：GameState 已预置 `day / materials / wine_premium / known_recipes / trial_fails / active_brew` 字段与存档往返/容错；WineEffects 已支持 `ctx.premium` 倍率；本模块不破坏基线属性接口与既有 7 个测试。

### 1.1 交叉验证逐条处置表（独立验证「有条件通过」：无 P0，1 条 P1 + 5 条 P2）

| 编号 | 问题 | 处置 | 状态 |
|---|---|---|---|
| P1-1 | 上品 +10% 在真实饮酒路径未闭环：`main.gd` 世界酒池与快捷栏两处 `apply_wine_compat` 第三参写死 1.0，`wine_effects.gd` ctx.premium 恒 false；探针复现上品浊酒 value=0.25 未乘 1.10（应 0.275） | 两条路径先 `consume_wine / consume_slot_with_quality` 取库存返回品质，透传 `apply_wine_compat(..., quality)` → `ctx.premium`；删除写死 1.0；compat 回执补 `premium/value/duration`；新增 `test_m3c_drink_quality.gd`（酒池上品 ×1.10、快捷栏普通不乘，共 7 断言）；真实窗口探针复测两条路径，上品 0.275、普通 0.25 | 已修 |
| P2-1 | `burn_next_attack` 上品层数 int 截断口径未明确 | 口径写入 §2 表与 §9 第 5 条：层数取 `int(value)` 向零截断（非负等价 floor），不随上品倍率上浮；自酿三酒不含该类型 | 已登记口径 |
| P2-3 | 火候光标振幅 0.38 写死在面板 | 入 `brewing_config.csv` 键 `heat_cursor_amplitude=0.38`，面板 `_process` 读表（保留 0.38 兜底默认）；config 键集合与校验期望同步 | 已修 |
| P2-4 | 选料行「天」后缀写死中文 | 改走 `_loc("brew.ferment_day_suffix", "天")`；`zh_CN.csv` 新增 `brew.ferment_day_suffix=天`；`validate_data.gd`/`validate_data.py` 期望行数与键集合同步 | 已修 |
| P2-2 | 基线遗留问题（非 M3c 引入） | §9 第 9 条登记，不在本模块改动范围 | 遗留 |
| P2-5 | 后续模块内容（非 M3c 范围） | §9 第 9 条登记，待对应阶段（M4/M5）处理 | 遗留 |

## 2. 口径决策与依据

| 项 | 落地口径 | 依据 |
|---|---|---|
| 流程 | 选料下单 → 发酵（`fermented_days` 达 `ferment_days`）→ 蒸馏 → 火候三段 → 出酒入库 | 行 1021 |
| 火候黄区 | 轨中心 0.5；半宽 `half = clamp(base + luck_per_point × clampi(气运,0,封顶点数), 下限, 上限)`；命中 `|cursor − center| ≤ half + 1e-6`（闭区间） | 行 776、行 1023；`brewing_config.csv` |
| 气运容错 | 气运键 `attrs["气运"]`；基准半宽 0.12，每点 +0.003（0.3%），封顶点数 20，半宽钳在 [0.06, 0.20]；气运为负钳到 0 | 行 776；config `luck_per_point/luck_cap_points/heat_min/max` |
| 品质 | 三段全中 → `premium`（上品）；任一脱靶 → `common`（普通）。上品效果值与时长 ×`premium_mult`=1.10；喝酒优先消耗上品，扣完再扣普通 | 行 1023；`wine_effects.gd` ctx.premium |
| 灼烧层数口径 | `burn_next_attack` 层数取 `int(value)` 向零截断（非负等价 floor）；上品倍率作用于效果值后再截层，不另行向上取整。自酿三酒不含该类型，商店烧刀子走此口径 | `wine_effects.gd` 灼烧分支；legacy 口径 floor(3×1.1)=3 |
| 饮酒品质透传 | 世界酒池 `_on_drink_wine_requested` 与快捷栏 `_settle_slot_drink` 两条路径均先 `consume_wine / consume_slot_with_quality` 取品质，透传到 `apply_wine_compat(..., quality)` → `ctx.premium`；无库存不生效 | 行 1023；P1-1 整改 |
| 试错记方 | `attempt_trial` 累计 `trial_fails`；满 `trial_record_count`（2）次自动写入 `known_recipes`；非自酿酒拒绝且不计次；初始三酒 `initial_known=1` | 行 1024 |
| 自酿范围 | 仅浊酒/青梅酿/高粱烧；商店/掉落/剧情酒在规则层拒绝，不下单、不扣料 | 行 1025、行 952–954 |
| 发酵天数 | `day`/`fermented_days` 为可存档占位；面板「歇一日」调 `advance_day()` 推进；M5 接真实时间/作息时替换推进入口，存档字段口径不变 | 行 1021；基线占位口径 |
| 拒绝路径回滚 | 非自酿/未知配方/材料不足/发酵未满/无在酿：不扣材料、不写在酿状态 | 规则层测试断言 |
| 存档 | `known_recipes / trial_fails / active_brew / day / materials / wine_premium` 随 `to_dict/from_dict` 往返；旧档缺字段/类型错/越界容错不崩 | 基线存档口径 |

## 3. 改动文件清单

### 3.1 新增

| 文件 | 说明 |
|---|---|
| `scripts/systems/brewing.gd` | 酿酒规则系统（`class_name Brewing`，RefCounted）。选料/可行性/发酵/蒸馏/火候/出酒/试错记方；规则与数值读 `brewing_recipes.csv`、`brewing_config.csv`，脚本不写死数值；信号 `brew_started / brew_finished` |
| `scripts/ui/brewing_panel.gd` | 酿酒面板 CanvasLayer，五页：选料 → 发酵 → 蒸馏 → 火候 → 出酒；UiTheme 漆器主题（墨黑/冷青灰/月白/酒红/鎏金/雾灰），火候轨为内部自绘 `HeatTrack` 控件；真实鼠标点击 + 键盘（1/2/3 选料、Space/Enter 上下文操作、F 停火、Esc 关闭） |
| `tests/test_m3c_brewing.gd` | headless 规则测试（87 断言） |
| `tests/test_m3c_brewing_panel.gd` | headless 面板流程测试（15 断言，加载真实 `main.tscn`） |
| `tests/test_m3c_drink_quality.gd` | headless 饮酒品质透传测试（7 断言，加载真实 `main.tscn`；酒池上品 ×1.10、快捷栏普通不乘） |
| `tests/probe_m3c_brewing.gd` | 真实窗口探针（opengl3，1920×1080，真实 push_input 键鼠），含两条饮酒路径实测，槽 5 往返后清理 |
| `tests/bench_m3c.gd` | M3c 面板空闲/禁 vsync bench |
| `docs/qa/screenshots_m3c/` | 6 张实机截图（见第 7 节） |

### 3.2 修改（共享文件改动，单列）

> 以下文件被多个模块共用，改动尽量小而集中，便于组织者合入。

**`scripts/autoload/game_state.gd`**
- `reset()`：M3c 状态复位（`materials / wine_premium / known_recipes / trial_fails / active_brew` 清空、`day=1`），材料按起始库存表重新装载；既有战斗/任务/规则字段未动。
- 新增私有 `_seed_initial_recipes()`：新游戏播种 `brewing_recipes.csv` 中 `initial_known=1` 的配方到 `known_recipes`；`reset()` 内调用。
- 新增 `consume_slot_with_quality(slot) -> String`：消耗槽位一坛酒（优先上品），返回 `"premium"/"common"/""`；`consume_slot` 保留为 bool 包装，既有调用语义不变。
- 未改 `to_dict/from_dict` 序列化结构（M3c 字段基线已带往返与容错），未改属性接口。

**`scripts/main.gd`**
- `State` 枚举末尾追加 `BREW`（第 7 个，既有枚举数值不变）。
- `_build_nodes` 建 `BrewingPanel` 节点并连 `panel_closed`；`_connect_signals` 接世界 `brew_requested`。
- `_open_brew / _close_brew / _on_brew_requested`：打开时停用世界、暗化 HUD、打开面板；关闭恢复世界；`_handle_escape` 增 `State.BREW` 分支；`_enter_menu` 同步关闭酿酒面板。
- P1-1 饮酒闭环：`_on_drink_wine_requested`（世界酒池）与 `_settle_slot_drink`（快捷栏）均先取库存消费返回的品质，透传 `apply_wine_compat(..., quality)`；新增成员 `_last_drink_result` 存最近一次结算回执（供测试/探针读取，非业务存储）；删除原写死倍率 1.0。
- 未改既有菜单/世界/战斗/对话/面板/暂停状态机分支。

**`scripts/systems/wine_effects.gd`**
- `apply_wine_compat` 第三参改为 `Variant`，兼容字符串 `"premium"`/数字倍率(>1.0)/布尔；`ctx.premium` 由品质入参推导，不再恒 false。
- compat 回执补透传 `premium / effect_type / value / duration`（原仅 applied/buff/burn_next），供上层核对上品倍率。

**`scripts/world/world_area.gd`**
- 新信号 `brew_requested()`；`_brew_pos`（默认 `(500,1060)`，钳位到世界边界）；`_rebuild_interactables` 追加 `kind="brew"`；`interact()` 派发 `"brew"` → `_interact_brew()` 发信号；新增 `get_brew_station_pos()` 与 `get_wine_station_pos()`（酒池位置，探针取用）。
- 静态道具清单追加 `brew_station`（`seed=27`）；交互提示「F 酿酒台·开坛酿酒」。
- 既有 NPC/纸条/土地庙/酒池/遭遇点交互未改。

**`scripts/ui/brewing_panel.gd`**
- P2-3：火候光标振幅由写死 0.38 改为读 `brewing_config.csv` 键 `heat_cursor_amplitude`（默认 0.38）。
- P2-4：选料行「天」后缀改走 `_loc("brew.ferment_day_suffix", "天")`，不再写死中文。

**`scripts/world/world_scene_painter.gd`**
- `_prop_static` match 新增 `brew_station` 分支；静态函数 `_brew_station` 程序化绘制灶釜（带蒸汽线）、酒坛、晾架与石料，复用既有像素水墨绘制工具与调色板。

### 3.3 未改动

- 数据 CSV：`brewing_recipes.csv`（3 行）、`starting_inventory.csv`、`wines.csv`、`loot.csv` 基线数值未改；`brewing_config.csv` 由 10 行增至 11 行（新增 `heat_cursor_amplitude=0.38`）；`zh_CN.csv` 由 85 行增至 86 行（新增 `brew.ferment_day_suffix=天`），既有 27 条 `brew.*` 文案未改。
- 既有 7 个基线 `test_*.gd` 未删改弱；`tools/validate_data.py`、`tests/validate_data.gd` 仅同步新增行的期望行数与 config 键集合，未放宽既有断言。
- 美术资源、Shader、字体策略、既有场景 `.tscn`、战斗/剧情接口未动。

## 4. 数据口径（基线已带，本轮核对）

### 4.1 brewing_recipes.csv（3 行，全部 `initial_known=1`）

| wine_id | 材料 | 发酵天数 |
|---|---|---|
| zhuojiu 浊酒 | `jiu_zao:2;dao_sui:1` | 2 |
| qingmeiniang 青梅酿 | `zhu_xie:1;xiang_hui:1;he_sha:1` | 3 |
| gaoliangshao 高粱烧 | `jiu_zao:1;tie_xie:1;shan_mao:1` | 4 |

材料中文名读 `loot.csv`：酒糟/稻草碎/竹屑/香灰/河沙/铁锈/山毛。

### 4.2 brewing_config.csv（11 行）

`heat_base_half_width=0.12`、`heat_min_half_width=0.06`、`heat_max_half_width=0.20`、`luck_per_point=0.003`、`luck_cap_points=20`、`premium_mult=1.10`、`heat_segments=3`、`heat_cursor_speed=1.6`、`heat_cursor_amplitude=0.38`、`initial_day=1`、`trial_record_count=2`。

## 5. 怎么玩 / 怎么测

### 5.1 实机流程

1. 大世界走到酿酒台（灶釜+酒坛+晾架处），提示「F 酿酒台·开坛酿酒」，按 F 打开面板。
2. 选料：浊酒/青梅酿/高粱烧三选一；材料足量按钮可点，不足给出原因且不扣料。
3. 发酵：显示 已 N 天 / 需 N 天；「歇一日」推进一天；未满天数不可蒸馏。
4. 蒸馏：期满点「入甑蒸馏」占位过场，进入火候阶段。
5. 火候：光标来回摆动，点「停火」（确认键/F）停在黄区；命中计中一段，共三段。
6. 出酒：三段全中上品，否则普通；入库存，上品单独计数，喝酒优先喝上品。

### 5.2 命令（本地 Windows，PowerShell）

```powershell
$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'
$G = 'D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe'
Set-Location 'D:\文档\游戏文件\_worktrees_xun\m3c-brewing\xun'

python tools/validate_data.py
& $G --headless --path . --script res://tests/validate_data.gd
pwsh -File tests/run_regression.ps1

# 真实窗口探针（选料→发酵→蒸馏→火候→出酒，槽 5 往返后清理）
& $G --path . --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/probe_m3c_brewing.gd

# M3c bench（世界/面板空闲 60fps + 禁 vsync）
& $G --path . --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/bench_m3c.gd
```

## 6. 测试与回归结果

### 6.1 headless 回归（`tests/run_regression.ps1`，glob 自动收 `test_*.gd`）

```
[PASS] test_battle_exp.gd        pass=28 fail=0 script_err=0
[PASS] test_intox_stats.gd      pass=36 fail=0 script_err=0
[PASS] test_m3c_brewing_panel.gd pass=15 fail=0 script_err=0
[PASS] test_m3c_brewing.gd      pass=87 fail=0 script_err=0
[PASS] test_m3c_drink_quality.gd pass=7 fail=0 script_err=0
[PASS] test_quest_flow.gd       pass=39 fail=0 script_err=0
[PASS] test_rule_book.gd        pass=34 fail=0 script_err=0
[PASS] test_save_load.gd        pass=32 fail=0 script_err=0
[PASS] test_state_core.gd        pass=23 fail=0 script_err=0
[PASS] test_wine_effects.gd      pass=42 fail=0 script_err=0
[PASS] validate_data.gd         pass=23 fail=0 script_err=0
RESULT pass=366 fail=0 script_error=0
```

基线 7 个测试 234 业务断言保持不变；新增：

| 脚本 | 断言 | 覆盖要点 |
|---|---|---|
| `test_m3c_brewing.gd` | 87 | 初始已知三酒；非自酿酒拒绝且不扣料不下单；材料不足回滚；选料→发酵→蒸馏→火候→出酒正向闭环；未满天数不可蒸馏；三段全中上品/脱靶普通；三段 0 中、2 中 1 脱靶均普通；空表回落；未知材料 id 拒绝且不扣料；气运半宽与内沿/外沿/外一点/封顶/负向钳 0 边界；上品 +10% 效果值与时长；试错两次记方；存档往返（配方/材料/上品/在酿天数）；旧档容错；上品优先消耗 |
| `test_m3c_brewing_panel.gd` | 15 | 加载真实 `main.tscn`；F 进酿酒状态；面板可见且 `PROCESS_MODE_ALWAYS`；打开时世界停用；选料在酿浊酒；发酵期满；蒸馏待火候；出酒回结果页；库存 +1、上品 1；Esc 回世界；玩家位置不变 |
| `test_m3c_drink_quality.gd` | 7 | 加载真实 `main.tscn`；世界酒池喝上品浊酒：优先消耗上品、回执 premium=true、效果值 ≈0.275（×1.10）；快捷栏喝一坛普通：回执 premium=false、效果值 ≈0.25（不乘）、库存各扣 1 |

### 6.2 数据校验

- Python `tools/validate_data.py`：**`RESULT pass=72 fail=0`**（含 brewing 3+11 行、自酿三酒/材料/天数、config 键集合交叉校验；`heat_cursor_amplitude` 已入键集合）。
- GDScript `tests/validate_data.gd`：**`RESULT pass=23 fail=0`**（zh_CN 86、brewing_config 11 行期望已同步；非空口径保持基线）。

## 7. 实机探针与截图

### 7.1 探针输出摘录（`probe_m3c_brewing.gd`，opengl3，1920×1080，真实 push_input）

```
SHOT res://docs/qa/screenshots_m3c/brew_station.png
PASS F 进入酿酒状态
PASS 酿酒面板可见
PASS 面板进程模式 ALWAYS
PASS 打开面板时世界停用
SHOT res://docs/qa/screenshots_m3c/brew_select.png
PROBE 浊酒按钮矩形=[P: (350.0, 261.0), S: (1220.0, 46.0)]
PASS 选料后在酿浊酒
PASS 蒸馏后待火候
SHOT res://docs/qa/screenshots_m3c/brew_heat.png
PASS 出酒回到结果页
PASS 浊酒入库存 +1
PASS 三段全中记上品 1
SHOT res://docs/qa/screenshots_m3c/brew_result.png
PASS 槽 5 写入
PASS 槽 5 读取非空
PASS 读档已知配方一致
PASS 读档材料一致
PASS 读档上品计数一致
PASS 读档在酿已清空
PASS 槽 5 已清理
PASS Esc 回到世界状态
PASS 酒池上品优先消耗
PASS 酒池库存扣 1
PASS 酒池回执标记上品
PASS 酒池上品效果值 ≈0.275
SHOT res://docs/qa/screenshots_m3c/brew_drink_premium.png
PASS 快捷栏库存扣 1
PASS 快捷栏回执标记普通
PASS 快捷栏普通效果值 ≈0.25
SHOT res://docs/qa/screenshots_m3c/brew_drink_common.png
STATE[probe_end] wines={zhuojiu:2,...} premium={} materials={...} known=[zhuojiu, qingmeiniang, gaoliangshao] active={}
PROBE RESULT pass=24 fail=0
```

探针存档只用槽 5，跑完 `clear_slot(5)`；未读写其他槽位，未 kill 其他 Godot 进程。饮酒两条路径均为真实 push_input：酒池走信号 `drink_wine_requested`，快捷栏走 `try_drink_slot` 动作计时结算；醉意 24/100（浊酒 intox_gain 12×2 坛，上品不改变醉意增量）。

### 7.2 截图清单（`docs/qa/screenshots_m3c/`，1920×1080）

| 绝对路径 | 核对结论 |
|---|---|
| `D:\文档\游戏文件\_worktrees_xun\m3c-brewing\xun\docs\qa\screenshots_m3c\brew_station.png` | 世界酿酒台：灶釜带蒸汽线、酒坛、晾架与石料；底部提示「F 酿酒台·开坛酿酒」；像素水墨风格一致，无缺贴图/报错 |
| `D:\文档\游戏文件\_worktrees_xun\m3c-brewing\xun\docs\qa\screenshots_m3c\brew_select.png` | 面板初态（选料）：三配方按钮含材料持有数与天数、描述、试错提示；漆器金边/月白/鎏金文字，无默认灰黑控件，文字清晰，无叠压 |
| `D:\文档\游戏文件\_worktrees_xun\m3c-brewing\xun\docs\qa\screenshots_m3c\brew_heat.png` | 火候中：自绘轨道墨底槽轨、鎏金黄区、中心参考线、月白光标箭头，火候段 0/3，停火按钮；无叠压/退化 |
| `D:\文档\游戏文件\_worktrees_xun\m3c-brewing\xun\docs\qa\screenshots_m3c\brew_result.png` | 出酒结果：浊酒·上品·一坛已入库存；酒槽浊酒 ×4（3+1）；文字清晰，无缺贴图/叠压 |
| `D:\文档\游戏文件\_worktrees_xun\m3c-brewing\xun\docs\qa\screenshots_m3c\brew_drink_premium.png` | 酒池饮上品浊酒：NPC 挑担酒坛、右下酒池光圈；HUD 浊酒 ×3；饮酒 toast「回复 25% 生命」；风格一致，无默认控件/叠压 |
| `D:\文档\游戏文件\_worktrees_xun\m3c-brewing\xun\docs\qa\screenshots_m3c\brew_drink_common.png` | 快捷栏饮普通浊酒：酒糟池场景、酒坛木牌灯笼、池水波纹；HUD 浊酒 ×2、醉意 24/100；文字清晰，无缺贴图/退化 |

## 8. fps / bench

### 8.1 `bench_m3c.gd`（RTX 3050 Laptop，OpenGL 3.3 Compatibility）

| 段 | 配置 | 帧数 | 时长 | 平均 fps | p95 帧时 | 最大帧时 |
|---|---|---|---|---|---|---|
| 大世界空闲 | vsync 开，max_fps=60 | 150 | 2.50s | 60.0 | 16.79 ms | 17.86 ms |
| 酿酒面板空闲 | vsync 开，max_fps=60 | 91 | 1.51s | 60.1 | 16.72 ms | 16.79 ms |
| 大世界 bench | vsync 关，不限帧 | 304 | 2.01s | 151.5 | 7.28 ms | 10.97 ms |
| 酿酒面板 bench | vsync 关，不限帧 | 310 | 2.00s | 154.8 | 7.08 ms | 9.66 ms |

`RESULT idle_ok=true`（世界空闲 ≥120 帧、≥59 fps、p95 ≤18ms）。

### 8.2 基线 `bench_60fps.gd` 复测

| 段 | 平均 fps | p95 帧时 | 最大帧时 |
|---|---|---|---|
| 大世界空闲 60 | 60.0 | 16.82 ms | 17.62 ms |
| 大世界 bench（禁 vsync） | 127.5 | 11.27 ms | 14.99 ms |
| 遭遇战 bench（禁 vsync） | 116.4 | 9.70 ms | 13.65 ms |

`RESULT idle_ok=true`，基线世界/战斗帧率未因 M3c 改动回落。

## 9. 遗留与已知缺口

1. **天数推进为白盒占位**：面板「歇一日」调 `advance_day()`；未接真实时间/作息/休息系统。M5 替换推进入口，存档字段口径保持不变。
2. **蒸馏为占位过场**：无独立画面表现与音效；火候反馈/音效待后续表现模块补。
3. **配方来源仅实现「自试错两次记下」**：酒馆买/换、探索古方、系统奖励属 M5；接口已留（`attempt_trial` / `known_recipes` / `brewing_recipes.csv` 的 `initial_known=0` 行可直接扩展）。
4. **材料体系最小占位**：种田/掉落材料表在 M4/M5 扩展；当前材料来自起始库存表。
5. **上品倍率边界（P2-1，口径已明确）**：倍率对治疗/灵力/攻击类效果值与时长生效；`burn_next_attack` 层数取 `int(value)` 向零截断（非负等价 floor），不随上品倍率上浮。自酿三酒不含该类型，商店烧刀子走此口径。
6. **面板不暂停树**：沿用基线系统面板口径，打开时停用世界（`set_world_active(false)`）而非 `get_tree().paused=true`；面板 `PROCESS_MODE_ALWAYS` 响应。
7. **世界数据仍为基线旧骨架**：NPC/纸条/区域数据缺省走默认配置（启动 3 条 legacy WARNING，非 SCRIPT ERROR）；本模块未接入世界剧情内容。
8. **本地构建缓存**：`.godot/global_script_class_cache.cfg` 为本地工程产物，已补 `Brewing` 条目；若后续新增 `class_name` 脚本需同步补缓存条目（合入时不纳入源码差异）。
9. **交叉验证 P2-2 / P2-5（基线遗留/后续模块，不在 M3c 范围）**：经核对属基线既有骨架与后续章节内容，本模块不改；登记待对应阶段（M4/M5）处理。
10. **酒池饮酒口径变更说明**：世界酒池路径按 v13 饮酒口径改为扣库存（优先上品），库存不足则不生效；旧 Demo 免费喝场景酒的行为已随 P1-1 闭环一并收紧。若后续设计要求场景酒免费，需回到本模块调整 `_on_drink_wine_requested`。

## 10. 依据文件索引

- 任务书：`D:\文档\游戏文件\游戏计划书\《醺》全量开发任务书（v1.3 立项版）.md`（M3c 行）
- v1.3 全文：`docs/reference/立项版v1.3_全文.txt`（行 776、952–954、963、1021–1025）
- 基线报告：`docs/qa/v13_rules_baseline.md`（接口/遗留/怎么跑）
- 只读参考：`xun_v13/scripts/systems/brewing.gd`、`xun_v13/scripts/ui/brewing_panel.gd`、`xun_v13/tests/test_m3c_brewing.gd`、`xun_v13/docs/qa/m3c_brewing.md`
- 独立验证快照：`work/snapshots/xun_m3c_candidate/docs/qa/crosscheck_m3c.md`（组织者环境；逐条处置见 §1.1）
