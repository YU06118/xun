# 《醺》M4-1 等级与境界 · 独立交叉验证报告

## 0. 验证范围与环境

- 被验快照：`...\work\snapshots\xun_m4_1_candidate`（基于 main `43541ad`，worktree 分支 `feat/m4-1-realm`，实现 commit `6833d3e`）。
- 基准：任务书《醺全量开发任务书（v1.3 立项版）》M4 / M4-1（行 70、80）与 §5 门禁（行 404–436）；v1.3 全文 `docs/reference/立项版v1.3_全文.txt` 表40（行 748–758）、表41（行 760–777）、表47（行 852–862）、HUD 口径（行 711–713）。
- 验证方式：只读快照；未改主工程 `xun`、`xun_v13`、`docs/reference`、`docs/plan`、`_crop`、游戏计划书；未执行 git 写命令；未 kill 其他 Godot 进程。
- 运行环境：Windows，Godot `D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe`，渲染驱动 opengl3，实机窗口 1920×1080，`max_fps=60`（project.godot）。
- 探针与日志：`tests/xc_m4_1/`；实机截图：`docs/qa/screenshots_xc_m4_1/`。

## 1. 总体结论

**有条件通过。** 无 P0、无 P1；遗留 5 条 P2（2 条口径/断言建议，3 条 M1 既有观察项），均不阻断本模块合入。M4-1 归属范围内的境界、等级区间、小阶晋阶、经验池边界、基准三围端点、封顶/占位突破、读档不回满、击杀经验入账、面板/HUD 口径，逐条对 v1.3 原文核对一致；既有 257 断言未被削弱；0 SCRIPT ERROR；实机空闲 60fps 达标。

## 2. 回归与校验汇总（验证方自跑，非引用实现方报告）

| 项 | 命令 / 脚本 | 结果 | 证据日志 |
| --- | --- | --- | --- |
| Python 数据校验 | `python tools/validate_data.py` | `RESULT pass=72 fail=0` | `tests/xc_m4_1/validate_py_xc.log` |
| GDScript 数据校验 | `--headless --script res://tests/validate_data.gd` | `RESULT pass=23 fail=0`，0 SCRIPT ERROR | `tests/xc_m4_1/validate_gd_xc.log` |
| 全量 headless 回归 | `pwsh -File tests/run_regression.ps1` | `RESULT pass=403 fail=0 script_error=0` | `tests/xc_m4_1/regression_xc.log` |
| 独立 CSV 探针 | `python tests/xc_m4_1/probe_csv.py` | 235 pass / 5 fail（5 条均为终境占位，见 P2-1） | `tests/xc_m4_1/probe_csv_xc.log` |
| 独立运行时探针 | `--headless --script res://tests/xc_m4_1/probe_xc_m4_1.gd` | `RESULT pass=115 fail=0`，0 SCRIPT ERROR | `tests/xc_m4_1/probe_gd_xc.log` |
| 实机链路 + 性能 | `--rendering-driver opengl3 --script res://tests/xc_m4_1/probe_live.gd` | 链路全通；130 帧采样 avg 60.00 fps | `docs/qa/screenshots_xc_m4_1/probe_live_log.txt` |

回归分项（regression_xc.log 逐脚本）：

| 测试脚本 | 断言数 | 对照基线 | 结论 |
| --- | --- | --- | --- |
| test_battle_exp.gd | 28 | 台账 28 | 一致，文件 SHA256 与主工程 `xun` 相同 |
| test_intox_stats.gd | 36 | 台账 36 | 一致，哈希相同 |
| test_quest_flow.gd | 39 | 台账 39 | 一致，哈希相同 |
| test_rule_book.gd | 34 | 台账 34 | 一致，哈希相同 |
| test_save_load.gd | 32 | 台账 32 | 一致，哈希相同 |
| test_state_core.gd | 23 | 台账 23 | 一致，哈希相同 |
| test_wine_effects.gd | 42 | 台账 42 | 一致，哈希相同 |
| test_m4_1_realm.gd（新增） | 146 | — | 0 fail |
| validate_data.gd | 23 | 台账 23 | 0 fail |

既有 7 个测试合计 234 断言 + 校验 23 = 257，与 `xun/docs/qa/v13_rules_baseline.md` 行 15 台账一致；7 个旧测试文件与主工程逐字节相同，断言内容未被削弱。

## 3. 口径对照（逐项文件:行号 + 实测摘录）

### 3.1 境界与等级区间（表40，行 748–758）

- v1.3 基准：一酌 1–9、两盏 10–18、三巡 19–27、五斗 28–36、七醉 37–45、九问 46–54、开天门 55–60。
- 证据：`data/numbers/realms.csv` 7 行（level_min/level_max）；`scripts/systems/realm_system.gd`：`row_for_level` 行 62–70、`realm_for_level` 行 72–76、`level_cap` 行 78–82（`mini(level_max, LEVEL_MAX=60)`）。
- 探针实测：`probe_csv.py` 对 1–60 逐行核对境界归属，60/60 一致；无越界等级。

### 3.2 小阶初/中/后自动晋阶（表40 末列）

- 证据：`realm_system.gd:86–95` `sub_stage(level)`；9 级境按 offset 三分初/中/后；终境 55–60 按 span=5 切 55–56 初、57–58 中、59–60 后，与表40 终境行一致。
- 探针实测：`probe_xc_m4_1.gd` 第 8 项对 60 级逐一对照表40，60/60 匹配。
- 实机摘录：1 级「一酌·初」、9 级「一酌·后」、突破后 10 级「两盏·初」。

### 3.3 经验池 add_exp：存量结转 / 残量 / 边界（realm_system.gd:193–226）

| 边界 | 代码位置 | 探针实测摘录 |
| --- | --- | --- |
| 0 经验 | 行 194–195 `exp_non_positive` | 不升级，level/exp 不变 |
| 负经验 | 行 194–195 | 返回 `exp_non_positive`，等级仍 1 |
| 未知境 | 行 196–198 `realm_not_found` | 不入账，不崩 |
| 存量结转 | 行 203 `leftover = amount + gs.exp`；行 204 入池前清零 | 先攒 133 残量，再 +2 跨过一级，升级后残量入池（回归 P1-1 口径已修复） |
| 差一级残量 | 行 209–211 不足一级 `gs.exp = round(leftover)`，不溢出 | 差 1 不升级，残量留存本级 |
| 跨多级 | 行 206 `while level < cap and leftover > 0` | 一次性入账 1e8 直抵封顶，连升多级 |
| 封顶占位 | 行 219–221 封顶后 `gs.exp = exp_total`，超出不结转下一境 | 9 级封顶 exp=1200；封顶再入账 99999 不升级、经验仍记满 |
| 终境往返 | 行 207–208 `per_level <= 0` 退出；行 219–221 封顶记满 | 60 级开天门再入账 500 万，不越界、不崩，exp=0 |

### 3.4 阈值派生表与累计口径（realm_levels.csv 60 行）

- 证据：`data/generated/realm_levels.csv` 60 行连续（等级 1–60）；生成器 `tools/build_data.py`（境内线性插值、末级吃余数、累计逐级累加）；运行时 `exp_per_level` `realm_system.gd:110–116`。
- 探针实测（`probe_csv.py`）：
  - 表47 端点 1/9/10/18/27/36/45/54/55/60 三围全部命中（详见 3.6）；
  - 五斗至九问境内逐级累计差为正、单调不降；
  - 终境 56–60 累计差为 0（见 P2-1）。
- 累计口径：`exp_cumulative` 为跨境全局累计（9 级 1200、18 级 16200、27 级 136200、36 级 1,136,200、45 级 9,136,200、54 级 69,136,200），与 `xun_v13/docs/qa/m4_1_realm.md` §3.2 派生口径一致。

### 3.5 封顶与占位突破（realm_system.gd:136–137、250–274）

- `is_at_cap` 行 136–137；`can_breakthrough` 行 250–256（等级等于本境上限且 `break_to` 非空）；`apply_breakthrough` 行 261–274。
- 占位口径：直切下一大境、等级落到新境下限、经验清零、刷新基准属性；不判成功率、不校验材料（M4-4 归属）。
- 实机实测：一酌 9 级封顶 → `apply_breakthrough` 返回 `{ok: true, realm: 两盏, level: 10}`；突破后 exp=0，hp/mp 回满到新上限。

### 3.6 表47 基准三围端点（行 852–862）

- 证据：`base_attrs` `realm_system.gd:154–181`（优先派生表，缺行按 realms.csv 区间插值兜底）；灵力/速度/暴击/闪避取 `stats_rules.csv` 默认（行 157–161）。
- 探针锚点实测（`probe_xc_m4_1.gd` 第 9 项）：

| 等级 | 生命 | 攻击 | 防御 | 对照 v1.3 表47 |
| --- | --- | --- | --- | --- |
| 1 | 3000 | 120 | 40 | 一酌起点，一致 |
| 9 | 8000 | 320 | 100 | 一酌末级，一致 |
| 10 | 15000 | 600 | 200 | 两盏起点，一致 |
| 18 | 40000 | 1600 | 500 | 两盏末级，一致 |
| 60 | 120,000,000 | 5,000,000 | 1,500,000 | 开天门满级，一致 |

- 实机画面摘录：1 级 3000/3000、攻 120、防 40；9 级 8000/8000、攻 320、防 100；10 级 15000/15000、攻 600、防 200。

### 3.7 读档不回满 vs 升级/突破回满

- 证据：`recalc_base_only` `realm_system.gd:239–243`（只重算上限/攻防，不动当前 hp/mp）；`refresh_base_stats` 行 230–235（重算后 hp=max_hp、mp=max_mp）。
- 存档往返：`game_state.gd:437–523` `from_dict`；行 514 调 `recalc_base_only`；行 520 hp 夹取保留；等级/经验夹取行 494–496（越界等级夹回本境区间，经验非负且不超本境累计）。
- 探针实测：残血 100、残灵 10 存档再读回，hp/mp 保留 100/10（上限按 1 级基准 3000 重算）；走升级路径后 hp/mp 等于上限。

### 3.8 击杀发经验 by_id

- 证据：`battle_manager.gd`：Boss 行 461、小怪行 499 按行取 `exp`；击杀累计行 733 `_total_exp += int(enemy.exp_reward)`；胜利结算行 785–786 `GameState.add_exp(int(result["exp"]))`；`battle_enemy.gd:82` `exp_reward` 来自配置行。
- 数据核对：`monsters.csv` m1_1 exp=150；`bosses.csv` b1 exp=1200。
- 说明：代码路径已核；实机打死怪的结算链路本次未跑（见第 8 节未验证事项）。

### 3.9 面板 / HUD 显示口径

- HUD（表41 / 行 711–713）：`hud.gd` 等级徽章 `Lv.N` + 气血/灵力条；HUD 不显示境界名，与口径一致。
- 面板「属性境界」页：`system_panel.gd:455–469` 境界（455）、小阶（456）、等级（454）、本级经验/预算（457–458）、生命/灵力（459–460）、攻击/防御/速度/暴击/闪避（461–465）、属性点（466）、基准三围（469）。
- 实机核对：四个阶段 HUD 徽章与 GameState 等级全部一致（`hud_match=true` ×4）；面板读数 两盏 / 初 / Lv.10 / 0/1666.7 / 15000/15000 / 100/100 / 攻 600 / 防 200 / 速 220 / 暴 5% / 闪 0%，与 GameState 一致。

## 4. 测试真覆盖抽查

- `tests/test_m4_1_realm.gd` 共 146 断言，抽查第 1–13 组：断言均为真实比较（`==`、`>=`、`absf(...) <`、字典键存在），未发现空断言、恒真断言或只跑不崩的用例。
- 两处偏弱（P2-3）：
  - 行 292：空字典容错用例只判 `hp >= 0 and level >= 1`，属 smoke 级，未对回落默认值做等值断言；
  - 行 338：经验残量用例为析取判断（exp 变化或等级仍 1），覆盖偏宽。
- 独立探针 `probe_xc_m4_1.gd` 115 条断言，覆盖 0/负/差 1/结转/跨多级/封顶/终境/小阶全表/三围端点/突破回满/读档保留/往返/坏档容错，不依赖实现方断言。

## 5. 实机链路与截图核对

- 链路（真实窗口 + `root.push_input` 真实按键，非 headless）：主菜单开始 → 木桩旁 F 入账 → 一酌 9 级封顶 → 占位突破 → 两盏 10 级 → Tab 打开属性境界面板。
- 截图目录：`docs/qa/screenshots_xc_m4_1/`，均为 1920×1080，保存返回 err=0。

| 文件 | 阶段 | 逐张核对 |
| --- | --- | --- |
| `01_level1.png` | 1 级一酌·初 | HUD Lv.1，气血 3000/3000，灵力 100/100；木桩稻草人、NPC 陈老栓、村口告示、灯笼齐备；文字清晰，无缺贴图、无默认灰黑控件、无叠压退化 |
| `02_cap_level9.png` | 一酌 9 级封顶 | HUD Lv.9，气血 8000/8000；toast 逐级记录到「9 级·后」；场景与风格正常，文字清晰 |
| `03_level10.png` | 占位突破后两盏 10 级 | HUD Lv.10，气血 15000/15000；境界两盏·初；木桩与房屋、灯笼正常；无退化 |
| `04_panel.png` | 属性境界面板 | 境界两盏、小阶初、Lv.10、本级经验 0/1666.7、生命 15000/15000、灵力 100/100、攻 600、防 200、速 220、暴 5%、闪 0%、可用属性点 50、基准生命 15000、基准灵力 100；面板自绘水墨金框风格延续，文字清晰 |

- 视觉结论：旧 Demo 像素水墨风格延续；四张图无缺贴图、无控件叠压、无渲染退化、无默认灰黑控件；面板文字分辨率可辨。

## 6. 性能实测

- 采样：世界空闲态 130 帧（门槛 ≥120），跳过前 10 帧预热；`max_fps=60`（project.godot）。
- 结果：avg 60.00 fps / min 60.00 fps / max 60.02 fps（`probe_live_log.txt`），达标 60fps 锁定。

## 7. 问题清单

### P0（阻断）

无。

### P1（主流程或数值边界缺陷）

无。

### P2（记录并处置）

- **P2-1 终境经验占位口径未在派生表标注。** `realm_levels.csv` 56–60 行 `exp_cumulative` 持平（差值 0）；`realm_system.gd:99–107` 对非数字 `exp_total` 回落 0，终境经验恒 0。符合表47「开天门·满级」占位口径，但派生表未注明终境无下一级经验；实现方报告 §9.2 已列待数值模块定稿确认。建议：定稿时补口径注记，避免后续误读为累计错误。
- **P2-2 经验阈值双轨。** 运行时 `per_level = exp_total / count` 浮点（`realm_system.gd:116`）；派生表步长为 floor 加末级余数（`build_data.py`）。两种口径在每级边界存在 <1 经验的舍入差，不影响封顶与突破；建议后续统一为同一套阈值口径。
- **P2-3 两处弱断言。** `test_m4_1_realm.gd:292` 空字典用例仅判非负；`:338` 为析取判断。建议补等值/精确边界断言。
- **P2-4 木桩经验消息堆叠。** 世界右侧入账 toast 堆叠，与木桩名牌轻微叠压（M1 既有 UI，非 M4-1 引入）；本次未改既有排版。
- **P2-5 区域配置缺项告警。** 启动时 `area_01` 区域/NPC/纸条配置缺失，world 回落默认配置并打 WARNING（M1 既有基线缺项，非 M4-1 引入）；不影响 M4-1 读数与功能。

## 8. 未验证事项

1. 真实战斗击杀结算：木桩 F 为训练用经验入账；代码路径已核（`battle_manager.gd:733/786`），但未在实机打死一只小怪/Boss 验证经验入账与重复触发。
2. 多境连续突破：仅验证一酌 → 两盏占位突破；两盏 → 三巡及以后的突破链路未测。
3. 文件级存档往返：探针仅做内存 `to_dict/from_dict` 往返；`SaveManager.save_game/load_game` 槽位文件读写未在实机跑；探针只用槽 2，跑完已 `clear_slot(2)`，用户数据目录无 `slot_2.json` 残留。
4. 高境界三围：三巡及以上端点仅由独立探针全表核对，未上实机画面呈现。
5. 环境仅限本地 Windows + RTX 3050 Laptop + opengl3；未在其他 GPU、真机或 llvmpipe 复测。

## 9. 后续模块归属（不在 M4-1 验收范围）

- **M4-2 属性加点**：`stats_system.gd`；`attr_points/attrs` 状态；七项基础加点、洗尘丹全额返还、各项上限。面板「破甲/韧性/霸体/吸血/酒量/气运/悟性/魅力」等进阶/特色项当前为 0/—，其成长归 StatsSystem；本模块基准灵力/速度/暴击/闪避取 `stats_rules.csv` 默认，未自行叠加点数。
- **M4-4 完整突破**：成功率判定（首次 100%，之后基础 70% + 悟性加成）、突破材料校验、失败耗材料不掉级、隔一场再试；`can_breakthrough/apply_breakthrough` 当前为占位接口，不判成功率与材料。
- **M4-7 战斗公式**：等级压制 ±1.5%（上限 ±30%）、减伤 75% 上限、暴伤 250%→400% 等统一公式与 CSV 调参。

## 10. 探针与证据文件清单

```
tests/xc_m4_1/probe_csv.py        独立 CSV/表40/表47 核对探针（Python）
tests/xc_m4_1/probe_xc_m4_1.gd    独立运行时边界/容错/往返探针（GDScript，headless）
tests/xc_m4_1/probe_live.gd       实机链路探针（真实窗口、push_input、空闲帧采样、截图）
tests/xc_m4_1/validate_py_xc.log  validate_data.py 自跑日志（72/0）
tests/xc_m4_1/validate_gd_xc.log  validate_data.gd 自跑日志（23/0）
tests/xc_m4_1/regression_xc.log   全量回归自跑日志（403/0/script_error=0）
tests/xc_m4_1/probe_csv_xc.log    CSV 探针日志（235/5，5 条终境占位）
tests/xc_m4_1/probe_gd_xc.log    运行时探针日志（115/0）
docs/qa/screenshots_xc_m4_1/01_level1.png
docs/qa/screenshots_xc_m4_1/02_cap_level9.png
docs/qa/screenshots_xc_m4_1/03_level10.png
docs/qa/screenshots_xc_m4_1/04_panel.png
docs/qa/screenshots_xc_m4_1/probe_live_log.txt
```

附：快照内 `.godot` 缓存由引擎首次 `--import` 自动重建（登记在案），未写入主工程或参考目录。
