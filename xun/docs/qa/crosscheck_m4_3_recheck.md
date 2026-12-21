# M4-3 天赋 · 整改复验交叉验证报告（XC recheck）

- 被验快照：`work\snapshots\xun_m4_3_recheck`（整改 commit `967b589`，含 `.godot` 缓存）
- 复验方式：快照内只读实跑；独立探针写 `tests/xc_m4_3/`，截图写 `docs/qa/screenshots_xc_m4_3/`；未改主工程 `xun`、`xun_v13`、`docs/reference`、`docs/plan`、`_crop`、游戏计划书；未执行 git 写命令；未 kill 其他 Godot 进程；探针存档只用槽 2（槽 0 未触碰），跑完清理。
- 基准：任务书 M4-3；v1.3 §6.3 行 781「天赋 10 选 3，确认前可重选；之后用『忘忧散』更换，一次换一个」、表 42 行 783–793；`data/numbers/talents.csv`、`data/numbers/loot.csv`。
- 引擎：Godot v4.8-stable，`D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe`；每步 `$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'`。
- 上一轮报告：`crosscheck_m4_3.md`（结论「有条件通过」，1 条 P1 + 6 条 P2）。

## 1. 总体结论

**通过。** 上一轮 P1-1 与 P2-3、P2-4、P2-6 全部关闭并复测通过；无新增 P0/P1；P2-1、P2-2 为按既定归属保留的占位项，P2-5 归属 M3 基线既有警告。回归 540/0/0，基线 403 未削弱，0 SCRIPT ERROR。

## 2. 整改逐条关闭表

| 编号 | 级别 | 上一轮问题 | 处置落点（代码取证） | 本次复测结果 | 结论 |
| --- | --- | --- | --- | --- | --- |
| P1-1 | P1 | 选/卸/换天赋后未触发重算，静态加成当前会话不落面板与战斗数值 | `talent_system.gd:169-171` `_refresh_gs()` 调 `GameState.recalc_after_talent_change()`；`game_state.gd:410-418` 重算三围、夹 hp/mp、发 `hp_changed/mp_changed/attrs_changed/state_changed`；`select/unselect/replace` 成功分支均走 `_refresh_gs()`（`talent_system.gd:123-124,135-136,163-164`） | 独立 headless 探针：选 t1/t3/t4 即时攻击 ×1.12、防御 ×1.15、生命 ×1.20，未选 t5 暴击保持；卸 t1 攻击恢复、防御仍含 t3；换 t3→t5 暴击 +0.08、防御恢复基准。真实窗口：选满后 `atk=134.40 def=46.00 hp=3000.0 crit=0.050`，无需读档/升级/加点 | **关闭** |
| P2-3 | P2 | 忘忧散白盒 +1 按钮默认可见 | `game_state.gd:90` `debug_mode` 默认 false；`system_panel.gd:976-981` 补忘忧散按钮仅 `debug_mode` 开启时渲染；`debug_mode` 不入 `to_dict`（`game_state.gd:463-468` 无该键），读档不恢复 | 独立探针：默认 false；置 true 后 `to_dict` 无 `debug_mode` 键；带 `debug_mode:true` 读档回落 false。窗口探针仅在置 `debug=true` 后可见该按钮 | **关闭** |
| P2-4 | P2 | 确认闸门缺失 | `talent_system.gd:103-109` `confirm()` 未满拒 `not_full`、满员置锁定；`select/unselect` 锁定拒 `locked`（`114-115,130-131`）；`replace` 锁定后仍允许（`143-165`）；`talent_confirmed` 随存档往返（`game_state.gd:466,545-546`），bool 优先识别、字符串回落 false | 独立探针：未满确认拒 `not_full`；选满确认成功；锁定直选/直卸拒 `locked` 且 t1 仍在槽；锁定后忘忧散换一成功；往返保留锁定、已选 t2/t3/t4；坏档 `confirmed:"x"` 容错 false，布尔 `true` 保留。窗口探针：确认后锁定标记显示，替换后仍锁定 | **关闭** |
| P2-6 | P2 | 未知 id 降级容错路径也应剔除 | `talent_system.gd:175-187` `sanitize()`：表在按表内 id，表缺失按 `VALID_IDS`（`19`）兜底，去重、夹 3；`game_state.gd:593-609` `_coerce_talents()` 同双路径；`_ready` 实例化后调 `sanitize()`（`game_state.gd:116-117`） | 独立探针：表在 `["ghost_id","t1","ghost_id"]` 清洗为 `["t1"]`；移除 DataTables 后 `_coerce_talents(["ghost_id","t1","t1",5])` 兜底剔未知，结果 `["t1"]` | **关闭** |
| P2-1 | P2 | t6 闪避掷骰未接入 | 归属战斗/闪避系统模块；`dodge_rate` 已写入并参与面板数值（`stats_system.gd:258,267`） | 复核 `scripts/battle/` 全目录无 `dodge_rate/闪避` 引用；本切片敌人攻击沿用无敌帧，闪避减免未实战生效。报告遗留 2 已注明归属 | **保留占位（归属后续模块）** |
| P2-2 | P2 | t10 控制状态占位 | 归属控制流模块；钩子识别 `stunned/downed` 布尔标志或「眩晕/倒地」标签（`talent_system.gd:287-297`） | 复核 `battle_enemy.gd` 无 `stunned/downed` 字段；钩子就绪，状态系统落地后即可触发。报告遗留 1 已注明归属 | **保留占位（归属后续模块）** |
| P2-5 | P2 | 基线 WARNING 归属待明确 | `world_area.gd:396/447/487` 区域配置/NPC/纸条缺表警告，M3 基线既有，M4-3 未改这些路径 | 窗口实机日志仅这三条 `[WorldArea]` 警告，backtrace 与上述行号一致；无其他新警告/报错 | **归属基线，不属 M4-3** |

## 3. 自跑校验与回归汇总

### 3.1 数据校验（自跑抄录）

| 项 | 命令 | 实测结果 |
| --- | --- | --- |
| Python 数据校验 | `python tools/validate_data.py` | `RESULT pass=73 fail=0`；talents 10 行 id 唯一、列名一致；zh_CN 106 行 |
| GDScript 数据校验 | `--headless --script res://tests/validate_data.gd` | `RESULT pass=23 fail=0`，0 SCRIPT ERROR |

### 3.2 全量 headless 回归（`tests/run_regression.ps1`，日志 `tests/xc_m4_3/regression.log`）

| 测试脚本 | pass | fail | script_err | 对照基线 |
| --- | --- | --- | --- | --- |
| test_battle_exp.gd | 28 | 0 | 0 | 基线 28 |
| test_intox_stats.gd | 36 | 0 | 0 | 基线 36 |
| test_m4_1_realm.gd | 146 | 0 | 0 | M4-1 146 |
| test_m4_3_talent.gd | 137 | 0 | 0 | M4-3 本轮 137（首轮 116 + 整改新增 21） |
| test_quest_flow.gd | 39 | 0 | 0 | 基线 39 |
| test_rule_book.gd | 34 | 0 | 0 | 基线 34 |
| test_save_load.gd | 32 | 0 | 0 | 基线 32 |
| test_state_core.gd | 23 | 0 | 0 | 基线 23 |
| test_wine_effects.gd | 42 | 0 | 0 | 基线 42 |
| validate_data.gd | 23 | 0 | 0 | 校验 23 |
| **合计** | **540** | **0** | **0** | 基线 403（234 + 146 + 23）未削弱 |

- 7 个旧测试文件与主工程逐字节相同（MD5 比对 `same=True`）；旧断言未被改弱。
- `test_m4_3_talent.gd` 独立重跑：`PASS=137 FAIL=0 SCRIPT ERROR=0`；新增 `_test_instant_recalc`（313-334）、`_test_confirm_gate`（338-371）、`_test_sanitize_unknown`（375-379）、`_test_coerce_dt_null`（383-391）均为真实数值/状态/原因比对，非空断言。
- zh_CN：`data/localization/zh_CN.csv` 106 数据行；20 条 `talent.*` 键含确认/锁定/未满拒绝；`validate_data.gd:98`、`validate_data.py:99` 期望 106，三处一致。

### 3.3 独立探针

- `tests/xc_m4_3/probe_xc_recheck.gd`（headless，不复用实现方测试）：**26 pass / 0 fail / 0 SCRIPT ERROR**，覆盖即时重算、确认闸门往返与 bool 容错、双路径清洗、debug_mode 不入序列化、表 42 名称顺序。
- `tests/xc_m4_3/probe_xc_window.gd`（真实窗口）：**19 pass / 0 fail**（16 条流程断言 + 3 条 fps 断言），日志 `tests/xc_m4_3/window_probe.log`。

## 4. 实机复验摘要（非 headless，opengl3，1920×1080，真实 push_input）

流程：主菜单 → 大世界（1 级/一酌，置 debug=true）→ 面板切天赋页 → 点选 t1/t2/t3 → 点「确认天赋」锁定 → 补忘忧散 → t4 换下 t1。

### 4.1 截图清单（逐张 Read 核对）

| 阶段 | 文件 | 视觉核对 |
| --- | --- | --- |
| 选择前（0 已选） | `docs/qa/screenshots_xc_m4_3/xc_before_select.png` | 天赋页签高亮；已选 0/3 · 忘忧散 0；剩余 3/3；提示「确认前可重选，之后用忘忧散一次换一个」；卡片与按钮完整，文字清晰，无缺贴图/叠压/灰黑退化控件 |
| 选满 3（t1/t2/t3） | `docs/qa/screenshots_xc_m4_3/xc_full_3.png` | 已选 3/3；剩余 0/3；「确认天赋」按钮出现；三卡已选金边、按钮「替换」；即时三围 `atk=134.40 def=46.00 hp=3000.0 crit=0.050` |
| 替换后（t1→t4，t2/t3/t4） | `docs/qa/screenshots_xc_m4_3/xc_after_replace.png` | 锁定标记「已锁定 · 忘忧散一次换一」；状态「已用忘忧散换下『力大无穷』，换上『血厚』」；力大无穷回到未选；面板刷新正常；漆器金框 + 暗色卡片风格延续 |

### 4.2 空闲性能（真实窗口，锁 60 / vsync 开）

| 段 | 采样 | 平均 fps | p95 帧时 | 最大帧时 | 配置 |
| --- | --- | --- | --- | --- | --- |
| world_idle | 150 帧 / 2.50s | 60.0 | 16.74 ms | 16.92 ms | `Engine.max_fps=60`，vsync=1；`project.godot:14` `run/max_fps=60` |

采样 ≥120 帧达标；平均 fps ≥59、p95 ≤18ms 达标。

## 5. 新增问题

### P0
无。

### P1
无。

### P2（观察项，不阻断）

- **P2-x1 确认后无重置入口**：锁定后只能走忘忧散换一，不能直接清空重选；与 v1.3 行 781「之后用忘忧散更换」原文一致，属口径预期，仅记录，后续若需要「重置天赋」入口再议。
- **P2-x2 忘忧散正式来源仍归后续模块**：`shop.csv:12` 有条目，购买/兑换流程未接；白盒按钮受 `debug_mode` 开关控制，不入正式存档。
- **P2-x3 基线警告**：`area_01` 区域/NPC/纸条缺表警告属 M3 基线遗留（见 P2-5），非本轮引入。

## 6. 未验证事项

- t9/t10 在真实遭遇战中的伤害飘字拍屏：本轮仅 headless 数值复验，未进真实战斗场景截图。
- t6 闪避减免、t10 控制加成的实战触发：状态/闪避系统未落地，无法在本切片验证。
- 商店购买忘忧散、酒馆/悬赏兑换链路：流程未接，未测。
- 二周目天赋继承/重置口径：属后续周目模块，未测。
- 除简体中文外的文案：项目口径仅保留 zh_CN，未测其他语种。
- 性能仅本机（RTX 3050 Laptop / OpenGL 3.3 Compatibility）实测，未覆盖其他硬件。

## 7. 后续模块归属

| 事项 | 归属方向 |
| --- | --- |
| t6 闪避掷骰、t10 眩晕/倒地状态接入 | M4-7 战斗公式与异常叠层 |
| 忘忧散正式购买/兑换 | M4-6 装备法宝/商店或后续经济模块 |
| 天赋重置入口（如需） | 角色创建/成长流程模块 |
| 流派技能控制效果（眩晕 3 秒等） | M4-5 四流派技能 |
| 天赋二周目继承/重置 | 后续周目继承模块 |

## 8. 取证索引

- 规则与数据：`data/numbers/talents.csv:2-11`、`data/numbers/loot.csv:27`、`data/localization/zh_CN.csv`（106 行，20 条 `talent.*`）
- 实现：`scripts/systems/talent_system.gd:19,92-137,143-165,169-187,277-297`；`scripts/autoload/game_state.gd:77,84,86,88,90,116-117,275-293,410-418,463-468,542-546,593-609`；`scripts/systems/stats_system.gd:247-268`；`scripts/battle/battle_manager.gd:683-687`；`scripts/player/player.gd:210-215,396-401`；`scripts/ui/system_panel.gd:965-981,1024-1084,1087-1106,1117-1138`；`scripts/world/world_area.gd:396,447,487`
- 本次探针与日志：`tests/xc_m4_3/probe_xc_recheck.gd`（26/0，`recheck_headless.log`）、`tests/xc_m4_3/probe_xc_window.gd`（19/0，`window_probe.log`）、`tests/xc_m4_3/regression.log`
- 截图：`docs/qa/screenshots_xc_m4_3/xc_before_select.png`、`xc_full_3.png`、`xc_after_replace.png`
