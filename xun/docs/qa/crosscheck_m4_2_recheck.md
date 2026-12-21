# M4-2 属性体系与加点/洗点 · 独立交叉复验报告（recheck）

- 被验快照：`xun_m4_2_recheck`（整改 commit `ad74bc9`，基于 main `e8db06d` 的 worktree 分支 `feat/m4-2-stats`）。
- 复验方式：只读快照；独立 headless 探针 + 独立真实窗口探针 + 自跑回归/校验；未执行 git 写命令，未改动主工程、xun_v13、docs/reference、docs/plan、_crop、游戏计划书。
- 复验时间：2026-12-21；引擎 `D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe` v4.8-stable；opengl3，1920×1080 真实窗口。
- 对照基准：任务书 v1.3 表 41（行 760–777）、§6.3（778–781）、表 47/§6.7（852–868）、面板/HUD 行 705–715；快照内实现方报告 `docs/qa/m4_2_stats.md` 仅作参照，结论以本次独立实测为准。

## 1. 总体结论

**通过。** 上一轮 P1-1（同会话升级/突破后加点加成被清）与 P2-1～P2-5 全部关闭；回归基线 403 未削弱，M4-2 断言 148；独立探针 headless 38/0、真实窗口 19/0；空闲锁 60fps 通过；未发现新的 P0/P1 问题。

## 2. P1-1 关闭核对（升级 / 跨多级连升 / 突破后加点保留）

| 项 | 证据 | 实测摘录 |
| --- | --- | --- |
| 升级回执补发点后重算 | `scripts/autoload/game_state.gd:391-395` `_on_realm_level_changed`：先 `stats_system.on_level_up(self, _sync_level, new_level)`，再 `stats_system.recalc(self)` | 探针 A1–A3：升 1 级后 attack=157.0、max_hp=3725.0（= 2 级基准 + 攻击 3×4、生命 2×50），与期望逐项相等 |
| 跨多级连升保留加点 | `game_state.gd:391-395`；测试用例 `tests/test_m4_2_stats.gd:354-360`（连升到本境封顶后攻击/生命上限仍保留加点） | 探针 A4–A5：封顶 9 级 attack=332.0、max_hp=8100.0（= 基准 320/8000 + 加点部分）；上一轮失败值为 320/8000，本次已保留 |
| 突破回执重算保留加点 | `game_state.gd:399-401` `_on_realm_changed`：切换境界、等级落新境下限后 `stats_system.recalc(self)`；测试用例 `test_m4_2_stats.gd:369-384` | 探针 B1–B6：喂满一酌 9 级 → 加攻击 3 点 → 占位突破两盏 10 级，attack=612.0（= 基准 + 12），max_hp=15000.0，攻击/生命均不低于突破前 |
| 读档往返一致 | `test_m4_2_stats.gd:361-366`；探针 C1–C4 | A6/A7：读档后攻击/生命上限与存档时一致；C4：二次往返点数不翻倍；C2/C3：攻击加点、洗尘丹数量往返一致 |
| 真实窗口复跑 J1/J2 | 探针 `tests/xc_m4_2_recheck/probe_window.gd`，真实 `push_input` 鼠标点 +1 | 05_after_levelup：level=3，生命 4400/4400（= 基准 4250 + 3×50），攻击 170（基准，无攻击加点），可用点 17（= 应发 20 − 3）；截图 `docs/qa/screenshots_xc_m4_2_recheck/05_after_levelup.png` |

结论：P1-1 关闭。升级、连升、突破、读档四条路径下，已分配到生命/攻击的加点加成在同会话保留，不再出现「掉回基准、读档才恢复」。

## 3. P2 逐条关闭核对

### P2-1 `crit_dmg_cap` 登记规则表，两侧校验期望同步

| 证据 | 内容 |
| --- | --- |
| `data/numbers/stats_rules.csv:13` | `crit_dmg_cap,4.0,暴伤封顶倍率（§6.7 行868；基础 250%、封顶 400%）`；表内共 12 键 |
| `scripts/systems/stats_system.gd:300-301` | `crit_damage_cap()` 返回 `rule("crit_dmg_cap", 4.0)`，从规则表读封顶口径，不写死 |
| `tools/validate_data.py:85` | `stats_rules.csv` 期望 12 行；`validate_data.py:252-255` 必需键集合含 `crit_dmg_cap`，键集合不符即 fail |
| `tests/validate_data.gd:103` | GDScript 侧同步期望 12 行；回归内含 23 断言通过 |
| 探针 F1 | `crit_damage_cap()=4.0`，与规则表一致 |

结论：P2-1 关闭。

### P2-2 上限跟随口径：满值跟随补满，半血/读档保留并夹取

| 证据 | 内容 |
| --- | --- |
| `stats_system.gd:245-246` | recalc 先记录 `old_max_hp` / `old_max_mp` |
| `stats_system.gd:257-258` | 当前 hp/mp 先 `clampf` 到新上限内 |
| `stats_system.gd:259-263` | 上限提升且当前值原本已满（`>= old_max - 0.001`）才随上限补满；半血保留现状不强制回满 |
| 探针 D1–D4 | D1：满血加生命 3 点后当前血补到新上限；D2：半血（1575）再加生命 2 点，当前血不强制回满（hp=1575.0，max_hp=3250.0）；D3：当前血夹在上限内；D4：读档后当前血保留并夹取 |
| 截图 | 04_after_allocate：3150/3150；05_after_levelup：4400/4400（满值跟随）；06_after_wash：4250/4250 |

结论：P2-2 关闭。口径与任务书一致：升级/突破/加点提升上限时，原本满值才补满；半血与读档不抬血，只做夹取。

### P2-3 「授予洗尘丹」按钮默认不构建，不写存档

| 证据 | 内容 |
| --- | --- |
| `scripts/autoload/game_state.gd:83` | `var show_debug_actions: bool = false`，默认关闭 |
| `game_state.gd:437-439` | `to_dict` 只序列化 `attr_points` / `attrs` / `consumables`，调试开关不进存档 |
| `scripts/ui/system_panel.gd:623-629` | 授丹按钮仅在 `gs.show_debug_actions` 为真时构建（`if gs != null and gs.show_debug_actions:`），否则不加入面板 |
| 探针默认路径 | `probe_window.gd` 开场不置调试开关，`GiveDanButton` 查找为 null，断言「默认路径调试授丹按钮不构建」PASS；截图 `02_panel_default.png` 面板无授丹按钮 |
| 探针开启后 | 置 `show_debug_actions=true` 重开面板，授丹按钮在位（03/04/07 截图可见「授予洗尘丹（调试）」） |

结论：P2-3 关闭。正式画面默认不出现调试入口，开关不落存档。

### P2-4 点数型上限不上界面，比例/层数型显示上限

| 证据 | 内容 |
| --- | --- |
| `system_panel.gd:677-680` | 点数型（unit=point）行信息为「当前 x　每点 y　加点 n」，不甩上限占位 |
| `system_panel.gd:681-683` | 比例型可加点行显示「加点 n / 上限」 |
| `system_panel.gd:684-686` | 进阶/特色只读行显示「上限」 |
| `system_panel.gd:725-733` | `_fmt_cap`：ratio 按 %、layer 按「层」；`cap >= 999999` 视为「不限」，不把大数字甩到界面 |
| 截图核对 | 04_after_allocate：生命行「当前 3150　每点 +50　加点 3」，无 999999 占位；08_adv_special：破甲 50%、韧性 60%、吸血 20%、霸体 3 层；酒量 50%、悟性 20%、气运 20%、魅力 10%，比例/层数行均带上限 |

结论：P2-4 关闭。

### P2-5 十五项口径写明（QA 与 data_notes）

| 证据 | 内容 |
| --- | --- |
| `docs/research/data_notes.md:120-175` | §7：7.1 `attrs.csv` 15 行表（七项基础 + 进阶/特色），7.2 `stats_rules.csv` 12 键值与引用行号；172 行登记 `crit_dmg_cap 4.0`，175 行写明暴伤封顶口径归 M4-7 |
| `docs/qa/m4_2_stats.md` §1 表、§2 清单 | 15 项每点效果、上限、换算口径逐项列出 |
| `data/localization/zh_CN.csv:74-85` | M4-2 文案键 12 条齐全：free_points / wash / wash_ok / wash_no_item / wash_no_points / alloc_not_enough / alloc_over_cap / alloc_not_allocatable / group_base / group_adv / group_special / give_dan |
| `data/numbers/attrs.csv:2-16` | 15 行：7 基础（生命/灵力/攻击/防御/速度/暴击/闪避）+ 4 进阶（破甲/韧性/吸血/霸体）+ 4 特色（酒量/悟性/气运/魅力） |

结论：P2-5 关闭。

## 4. 独立探针复验（不复用实现方断言）

### 4.1 headless 探针 `tests/xc_m4_2_recheck/probe_headless.gd`

- 结果：`RESULT pass=38 fail=0`，0 SCRIPT ERROR（日志 `tests/xc_m4_2_recheck/probe_headless_out.txt`）。
- 覆盖：
  - 初始 10 点、15 键齐全（F5/F6）；坏档点数钳 0、攻击负值钳 0、丹药正常（F2–F4）；空档回落 10 点（F5）。
  - 升 1 级 / 连升封顶 / 突破后攻击与生命上限保留加点；读档往返一致（A1–A7、B1–B6）。
  - 满血补满、半血保留、读档夹取（D1–D4）。
  - 洗点全额返还、加点清零、扣丹、可重分（E1–E7）；3 级应发 20，重分 2 点后 18。
  - 拒绝路径：未知 id（F7）、不可加点属性（F8）、负加点数（F9）拒绝后点数/加点不变（F10）。
  - 暴伤封顶 4.0 读规则表（F1）。
- 边界抽查：断言均为真实数值比较（`absf(...) < 0.01` / 等值比较），无空断言。

### 4.2 真实窗口探针 `tests/xc_m4_2_recheck/probe_window.gd`

- 环境：opengl3，1920×1080 真实窗口，`Input.parse_input_event` 真实鼠标移动/按下/松开；主菜单 → 大世界 → TAB 面板 → 点 +1。
- 结果：`PROBE RESULT pass=19 fail=0`（日志 `tests/xc_m4_2_recheck/probe_window_out.txt`）。
- 读数链：
  - 开场 level=1，可用点 10，hp=3000/3000，mp=100/100。
  - 生命 +3：可用点 7，生命 3150/3150，攻击 120，生命加点记 3。
  - 升到 3 级：生命 4400/4400（基准 4250 + 3×50），攻击 170（基准），可用点 17。
  - 授丹 → 洗点：可用点 20，生命 4250/4250，加点 0，洗尘丹扣 1。
  - 再授丹 → 重分 2 点：可用点 18，生命 4350/4350，加点 2，洗尘丹 ×1。
- 探针存档只用槽 2，跑完 `clear_slot(2)`；user:// 下仅存既有 `auto.json`（12/20），无 slot 1/2 残留。

### 4.3 截图核对（目录 `docs/qa/screenshots_xc_m4_2_recheck/`，8 张）

| 文件 | 阶段 | 核对 |
| --- | --- | --- |
| 01_world_before.png | 大世界开场 1 级 | HUD Lv.1、气血 3000/3000、灵力 100/100；任务追踪、NPC、木桩、灯笼、像素场景齐备；无缺贴图、无叠压退化 |
| 02_panel_default.png | 面板默认路径 | 可用点 10，生命 3000/3000，攻击 120，防御 40，速度 220，暴击 5%，闪避 0%；无授丹按钮；文字清晰，暗金漆器风格延续旧 Demo |
| 03_panel_before.png | 开调试后面板开场 | 可用点 10，洗尘丹 ×0；面板分区在位 |
| 04_after_allocate.png | 生命 +3（1 级） | 可用点 7，生命当前 3150、每点 +50、加点 3；点数行无上限占位；+1 按钮金边可用 |
| 05_after_levelup.png | 升到 3 级 | 攻击 170、防御 55、基准生命 4250、生命当前 4400、加点 3；加点加成同会话保留；可用点 17 |
| 06_after_wash.png | 洗点后（3 级） | 可用点 20，生命 4250、加点 0，洗尘丹 ×0；洗点按钮置灰禁用 |
| 07_reallocate.png | 重分 2 点后（3 级） | 可用点 18，生命 4350、加点 2，洗尘丹 ×1；洗点按钮可用 |
| 08_adv_special.png | 进阶/特色只读行 | 破甲 50%、韧性 60%、吸血 20%、霸体 3 层；酒量 50%、悟性 20%、气运 20%、魅力 10%；只读行无 +1；醉意档位、已解锁能力分区在位 |

视觉结论：无缺贴图、无控件叠压、无灰黑默认控件；文字分辨率清晰；旧 Demo 像素 + 水墨 HD-2D 表现延续。

## 5. 回归与校验汇总

### 5.1 全量回归 `pwsh -File tests/run_regression.ps1`

| 脚本 | pass | fail | script_error |
| --- | --- | --- | --- |
| test_battle_exp.gd | 28 | 0 | 0 |
| test_intox_stats.gd | 36 | 0 | 0 |
| test_m4_1_realm.gd | 146 | 0 | 0 |
| test_m4_2_stats.gd | 148 | 0 | 0 |
| test_quest_flow.gd | 39 | 0 | 0 |
| test_rule_book.gd | 34 | 0 | 0 |
| test_save_load.gd | 32 | 0 | 0 |
| test_state_core.gd | 23 | 0 | 0 |
| test_wine_effects.gd | 42 | 0 | 0 |
| validate_data.gd | 23 | 0 | 0 |
| **合计** | **551** | **0** | **0** |

- 基线 403（旧 7 测 380 + M4-1 146 + 校验 23）未削弱；M4-2 断言 148（上一轮候选为 134，本轮新增升级/连升/突破保留与往返断言）。
- 日志：`tests/xc_m4_2_recheck/regression_run.txt`。

### 5.2 数据校验

- Python `python tools/validate_data.py`：`RESULT pass=72 fail=0`（日志 `validate_data_py_out.txt`）。
- GDScript `validate_data.gd`：23/0（回归内含，0 SCRIPT ERROR）。

### 5.3 性能实测（`tests/bench_60fps.gd`，真实窗口）

| 段 | 样本 | 平均 fps | p95 帧时 | max 帧时 | 备注 |
| --- | --- | --- | --- | --- | --- |
| 大世界空闲（锁 60 / vsync 开） | 150 帧 / 2.50s | 60.0 | 16.77 ms | 20.65 ms | `Engine.max_fps=60`，`idle_ok=true` |
| 大世界（禁 vsync、不限帧） | 236 帧 / 2.00s | 117.8 | 11.72 ms | 14.66 ms | 参考段 |
| 遭遇战 3×m1_1（禁 vsync、不限帧） | 199 帧 / 2.00s | 99.5 | 11.76 ms | 17.40 ms | 参考段 |

- 日志：`tests/xc_m4_2_recheck/bench_out.txt`。
- 空闲段样本 ≥120，平均 fps 60.0，max_fps=60 门禁通过。

## 6. 新增问题

### P0
无。

### P1
无。

### P2（观察项，不阻断本次结论）
1. `04_after_allocate.png` 底部灵力行被滚动裁切，属滚动位置表现，非控件缺陷；如需展示完整加点列表，可在面板打开时滚动到首行。
2. WorldArea `area_01` 默认配置 WARNING（未找到区域数据 / NPC / 纸条，回退默认），基线既有，非本轮 M4-2 引入；正式区域数据接入后复核。

## 7. 未验证事项

1. 满级 60 级完整成长路径未实跑：60 级累计 305 点经 `expected_granted(60)=305` 断言（`test_m4_2_stats.gd:307-310`）与规则表核对，未逐级走满全程。
2. 完整战斗公式归 M4-7：减伤率公式、暴伤封顶只验口径函数与规则键；伤害结算、装备/天赋对暴伤上限的加成未接入。
3. 装备词条加成（M4-6）、天赋加成、悟性突破成功率判定（M4-4）在本模块尚未接线；`recalc` 目前只叠境界基准与加点。
4. 非 opengl3 渲染驱动、非 1080p 分辨率未测。
5. 真实历史旧档（v1.10 及以前）往返未做比对；坏档/空档/类型错/越界容错由探针构造场景验证（F2–F6、C 段）。
6. 洗尘丹正式获取途径（掉落、商店、任务奖励）未接；面板授丹入口为调试开关，正式画面默认隐藏。

## 8. 后续模块归属

| 口径/模块 | 归属 |
| --- | --- |
| 悟性突破成功率判定（取 `insight_breakthrough_bonus()` 口径值） | M4-4 |
| 装备词条在换算链路追加、装备/天赋对暴伤上限的加成 | M4-6 |
| 完整战斗公式：减伤率结算、暴伤结算、暴击/闪避/防御/速度在实战中的生效 | M4-7 |
| 洗尘丹正式获取途径与投放 | 后续玩法模块（掉落/商店/任务奖励） |

## 9. 附：本轮探针与日志位置（快照内只读新增）

- `tests/xc_m4_2_recheck/probe_headless.gd` / `probe_headless_out.txt`
- `tests/xc_m4_2_recheck/probe_window.gd` / `probe_window_out.txt`
- `tests/xc_m4_2_recheck/regression_run.txt` / `validate_data_py_out.txt` / `bench_out.txt`
- `docs/qa/screenshots_xc_m4_2_recheck/`（8 张 1920×1080 截图）
