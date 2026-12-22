# b7 梦外大将 · 三阶段专属机制 QA 报告

- 工作树：`/home/user/Doubao/chats/38461253024314370/.work/cloud/wt-b7b8`
- 分支：`feat/b7b8-bosses`（续 WIP commit `3a5d2ef`，基线 `feat/m5-content d3e0ae8`）
- 范围：第 7 章主祟 Boss「梦外大将」（b7）三阶段机制、压祟句钩子、area_07 封印触发链、单测与校验
- 日期：2026-12-22
- 口径依据：《醺·游戏计划书》v1.12 §4.7（801 行起）、§3.5.6 第 7 行（Boss 规则锁）、§3.5.10 第 7 行、§4.9/§4.11 第 7 章两行、§G.7（2580 行起）；《v1.12 第七章与第八章改版交接说明》§2（第七章状态与淮占位边界）。v1.13 交接说明 §2.1/§2.2 复核：梦外大将三阶段、压祟句、掉落与淮占位边界口径未变；v1.13 新增的空中翻滚/通用格挡动作特性、雅咪刷新口径属动作系统与彩蛋任务线，不在本轮 b7 Boss 机制范围内。

## 1. 任务卡

| 项 | 口径（v1.12） | 本轮实现 | 状态 |
| --- | --- | --- | --- |
| 身份 | 第 7 章主祟 Boss 位，主祟「借路」现形 | `bosses.csv` b7 行：chapter 7、rule_id R7-03、loot_id `mengwai_suanpian`；`areas.csv` area_07 → boss_id b7 / ghost_id G7 | 符合（数据表为内容代理基线，本轮未改共享表） |
| 阶段阈值 | 100–66 显形 / 66–33 定则 / 33–0 封坛 | 控制器读 `bosses.csv` b7 行 `phase2_hp=66`、`phase3_hp=33`，`_update_phase` 按血量百分比推段 | 符合 |
| 一阶段 显形 | 长柄刀挥出直线刀路/空间裂缝，几何直线弹幕，玩家侧移躲避 | `_tick_b7` 阶段一按 `blade_path_cycle` 周期生成刀路；`drain_blades` 回执给战斗层落地；`blade_hit_test` 矩形条带判定，移出宽度记闪避 | 符合 |
| 二阶段 定则 | 撕隙放出梦外斥候，山脊地形一块块拉走，落脚点逐步减少/缩圈；清斥候、抢剩余落脚点 | `_tick_b7` 阶段二按 `rift_drag_cycle` 撕隙：`footholds -1`（保底 `foothold_min`）并按 `scout_per_rift` 放斥候；`notify_scout_killed` 记清斥候数 | 符合 |
| 三阶段 封坛 | 望月台拖进梦外，漂浮石块与冷光；基础四派大招三 / 客座第 5 章大招或职业机制抢回落脚点 3 次，再打碎胸口眼形核心；封禁条归零=封坛成功，非击杀 | `grab_point(valid)` 仅三阶段计数，抢满 `required_grabs=3` 后核心暴露；`damage_eye_core` 击碎 `eye_core_hp=3` 层后置 `sealed=true`；战斗回执带 `sealed` 标记 | 符合 |
| 压祟句 | 「三声别动，四声再退」，Boss 战一次，5 秒不能撕隙拉走落脚点 | 控制器 `apply_press_lock()` 置 `rift_drag_disabled`（读 `press_lock_sec=5.0`）；`can_rift_drag()` 锁定期返回 false；战斗层进战接现有 `GhostManager.is_press_line_used` 钩子施加 | 符合（接入方式见 §5 遗留） |
| 掉落 | 梦外残片、浮生钱、概率法宝「天外铁」 | 掉落实体走现有 `bosses.csv loot_id` → `_drop_items` 链路；`mengwai_suanpian`（梦外残片）、`tianwai_tie`（天外铁）、`fuchen_qian`（浮生钱）均在 `loot.csv`；概率法宝掉落行由内容代理在 m5-content 补，测试对 loot id 取容错 | 机制侧符合；概率掉落配置待内容层 |
| 淮（章末终章 Boss） | 全部设定占位：不实现战斗/数值/技能/台词/掉落/规则锁；b7 回执不得臆造淮内容 | 本轮代码、CSV、测试、本地化均无淮的身份/阶段/招式/数值/台词/掉落；WIP 中涉及旧第 8 章预留钩子已剥离（见 §4） | 符合 |

## 2. 三阶段机制对照表

| 阶段 | 血量区间 | 计划书口径 | 控制器状态 | 回执 / 落地 |
| --- | --- | --- | --- | --- |
| 一 显形 | 100%–66% | 直线几何刀路、空间裂缝，侧移躲避 | `phase=1`；`_blade_timer` 周期到点生成刀路 `{pos, dir, width, reach}` | `drain_blades()` → `BattleManager._special_blades`，冷色长条带绘制；命中由 `blade_hit_test` 判定 |
| 二 定则 | 66%–33% | 撕隙放斥候、拉走山脊落脚点，场地缩窄 | `phase=2`；`_rift_timer` 周期到点（锁定期外）：`footholds` 减 1（保底 2），追加 `mengwai_chihou` | `drain_scouts()` → `_spawn_special_summon` 落地为精英召唤物；击杀回执 `notify_scout_killed` |
| 三 封坛 | 33%–0% | 大招三/客座第 5 章大招或职业机制抢 3 次落脚点，打碎眼形核心，封坛一击收束 | `phase=3`；`grabbed_points` 计合格抢点；满 3 次 `core_exposed()`；`eye_core_hp` 3 层击碎后 `eye_core_broken/sealed=true` | **战斗层已接线（P1-1 整改）**：`BattleManager._deal_player_damage` 统一收口普攻/技能/灼烧 DoT；三阶段未封坛时核心未暴露→本体血条钳在 1 点不归零；核心暴露→命中转打眼核一层、本体不掉血；核心破碎即 `_finish(true)` 封坛收束。`_finish` 兜底：b7 `sealed` 非真时不判胜利，转失败重来。Main 封档消费 `result.sealed`：带 sealed 标记时仅 `sealed=true` 才写封坛，无标记旧 Boss 沿用胜利即封坛 |

## 3. 机制参数（`data/numbers/boss_b7_mech.csv`，10 行）

| phase | mechanic | value | 口径 |
| --- | --- | --- | --- |
| 1 | blade_path_cycle | 3.0 秒 | 一阶段刀路周期 |
| 1 | blade_reach | 1600 像素 | 刀路纵深 |
| 1 | blade_width | 46 像素 | 判定宽度，移出即闪避 |
| 2 | rift_drag_cycle | 6.0 秒 | 二阶段撕隙周期 |
| 2 | scout_per_rift | 1 个 | 每隙斥候数 |
| 2 | foothold_init | 6 块 | 初始落脚点 |
| 2 | foothold_min | 2 块 | 落脚点保底 |
| 3 | required_grabs | 3 次 | 抢回落脚点次数 |
| 3 | eye_core_hp | 3 层 | 眼形核心层数 |
| press | press_lock_sec | 5.0 秒 | 压祟句禁撕隙时长 |

数值为实现占位默认值，随 `bosses.csv` b7 行阈值；平衡数值待内容/策划侧复核，本轮不写死在脚本里。

## 4. 与 WIP（`3a5d2ef`）的差距补齐清单

WIP 状态：b7/b8 混在同一控制器与测试中，b7 三阶段未补完，area_07 触发验证、测试与 QA 未完成。

| WIP 现状 | 本轮处理 |
| --- | --- |
| 控制器含 b8 镜像流派/四派轮换/十六式/残酿全开/天门问答占位字段与流程 | 已剥离：控制器改为 b7 专用；`b8` 常量、镜像/轮换/缩圈/ volley/问答标记全部移除。b8 由独立分支按 v1.12 新设计（问天·天门一目）落地，不在本分支 |
| 机制表 `boss_special_mech.csv` 混装 b7/b8 两行组 | 替换为 b7 专用表 `boss_b7_mech.csv`（10 行），旧表与 `.import` 已删；`validate_data.py` 契约与首列唯一跳过名单同步改名 |
| 压祟句仅在进战读标记，控制器未暴露独立锁接口 | 保留现有 `GhostManager.is_press_line_used` 进战钩子；控制器补 `apply_press_lock()` / `can_rift_drag()` / `rift_drag_disabled` 可读状态，测试直接覆盖锁定期与到期解除 |
| 三阶段抢点无合格判定，`grab_point()` 不接大招口径 | 补 `grab_point(valid)`：无效大招不计次；战斗层 `_is_b7_grab_ultimate` 按 `skills.csv` 解锁章节 + `classes.csv` 类型判定（基础流派第 7 章=大招三；guest 第 5 章=客座大招） |
| 眼核破碎无封坛回执 | 补 `sealed` 标记与存档往返；`_finish` 回执带 `sealed=true`；移除旧 `gate_question_pending` 回执 |
| 刀路/斥候周期计时器初始为 0，进场首帧即触发 | 初始计时器置为一个周期值，首拍不出刀/不撕隙，与测试口径一致 |
| 旧测试 `test_b7_b8_boss_mechanics.gd`（含 b8 用例） | 删除；新增 `tests/test_b7_boss_mechanics.gd`（b7 专用，101 断言） |
| 本地化含 4 条 b8 旧键（`boss.special.b8.*`） | 四语 CSV 已删；保留 7 条 b7/世界入口键，尾部键序三语一致 |

## 5. P1-1 整改记录（复验「有条件通过」后）

复验指出：首轮 `damage_eye_core()`/`core_exposed()` 仅控制器与单测引用，战斗层无调用点；`result["sealed"]` 为死信号，Main 封档不读 sealed；纯 DPS 打空血条即可胜利封 G7，绕过规则锁。本轮整改：

1. `BattleManager._deal_player_damage(enemy, amount, origin, flash)` 收口三处玩家伤害（普攻、技能、灼烧 DoT）；非 b7 / 已封坛走原 `take_damage`。
2. b7 三阶段未封坛：核心未暴露→本体伤害钳在血条 1 点；核心暴露→命中转打眼核一层，本体不掉血；眼核破碎即 `_finish(true)`。
3. `_finish` 兜底：`victory && _special != null && !sealed` 强制 `victory=false`，转失败重来路径。
4. `main.gd` 封档：回执含 `sealed` 键时仅 `sealed=true` 调 `seal_current_boss()`；无标记旧 Boss 行为不变。
5. 控制器补 `is_sealed()` 读取封装。
6. 补真实战斗层测试（`test_b7_boss_mechanics.gd` 场景一/二）：打血到 33% 进三阶段→未抢点不胜利、核心未暴露→抢 3 点暴露→眼核受击→核心碎→`sealed=true`→回执带 sealed；另断言未破核心时血条压到 1 点也不直接胜利。

## 6. 测试与校验数字

### 单测 `tests/test_b7_boss_mechanics.gd`

- 结果：`RESULT pass=115 fail=0`，无 SCRIPT ERROR / Parse Error。
- 覆盖：
  - 三阶段阈值：开场一阶段、66/33 读 CSV、65% 进二阶段、32% 进三阶段、血量回升回一阶段（6 断言）
  - 一阶段刀路：周期生成、字段齐全、宽度 46、中线命中、侧移闪避、纵深外不命中、第二周期再出刀（8 断言）
  - 二阶段：初始落脚点 6、进二阶段、撕隙减 1、斥候 id、二阶段不出刀路、保底 2 块、清斥候计数、保底后仍放斥候（10 断言）
  - 压祟句：时长 5 秒、锁定期禁撕隙、落脚点不动、不放斥候、2 秒仍在锁、5 秒解除、解锁后下一拍恢复撕隙并放斥候（9 断言）
  - 三阶段抢点/眼核：未暴露不可击碎、无效大招不计、抢 1/2/3 次、计数 3、层数 3、两层未破、三层破碎、封坛标记、破碎后再击无效（14 断言）
  - 合格口径对照 skills/classes 表：剑修大招三第 7 章、剑修大招一第 5 章非大招三、司烬客/百戏客客座第 5 章大招、旁门大招一非大招三、二阶段抢点无效（6 断言）
  - 存档往返/坏档：抢点/斥候/阶段/落脚点/封坛标记往返保留；坏档类型错回落默认、阶段钳制 3、空字典不崩（8 断言）
  - 数据映射：area_07→b7、G7、b7 第 7 章、R7-03、G7 压祟句效果 `boss7_no_rift_drag_5s`、主材/法宝 loot id 命中、机制表 10 行且招式键非空（10 断言）
  - 本地化：7 键 × 四语（zh_CN/en_US/ja_JP/zh_TW）齐全非空（28 断言）
  - 世界链路：World 构建、area_07 封印入口存在、指向 b7、回执 `boss=b7`、`area_id=area_07`（5 断言）
  - 真实战斗层封坛闭环（P1-1 新增）：b7 战斗启动、挂载控制器、压至三阶段、未破核心血条不归零、未抢点核心未暴露/不发胜利回执、抢满 3 点暴露、眼核剩 1 层、核心未碎不封坛、本体血条保留、核心破碎 sealed、回执胜利带 sealed；场景二血条钳 1 点不胜利（14 断言）

### 校验

| 项 | 命令 | 结果 |
| --- | --- | --- |
| Python 数据校验 | `python3 tools/validate_data.py` | `RESULT pass=146 fail=0` |
| Godot 数据校验 | `$G --headless --path . --script res://tests/validate_data.gd` | `RESULT pass=65 fail=0` |
| 本地化校验 | `python3 tools/check_localization.py` | `L10N CHECK pass=912 fail=4`；4 条为基线历史旧债（en/ja 缺 talent/breakthrough 等旧键集与顺序），本轮新增 7 键三语齐全、顺序一致，未新增 fail |
| 全量回归 | `run_reg.sh <xun>` | `total_pass=2058 total_fail=11 script_error=0`；唯一失败 `test_m3c_brewing_panel.gd` 为已知并发抖动，单跑 `pass=15 fail=0`（与提示口径一致），非本轮引入 |

## 7. area_07 触发验证

- 数据：`areas.csv` area_07 → `boss_id=b7`、`ghost_id=G7`、`wine_id=shan_gui_niang`；`bosses.csv` b7 行在位（chapter 7、66/33、R7-03）。
- 世界链路测试（`_world_link_test`）：`main.tscn` 启动 → 切 area_07 → `_build_boss_seal` 生成封印节点 → 走近按 F → `battle_requested` 回执 `{boss: "b7", area_id: "area_07"}`，5 项断言全过。
- 封档：胜利后 Main 调 `world.seal_current_boss()`，按 area_07 `ghost_id=G7` 写 `GameState.sealed.G7`，幂等；已封坛节点显示「主祟已封坛」占位。

## 8. 遗留与待确认

1. **斥候召唤物缺表**：`mengwai_chihou` 不在 `monsters.csv`，战斗层走占位模板（region 7 精英，hp/atk/def/exp 兜底）；待内容代理补 monsters 行与名称/数值，本轮不改共享表。
2. **概率法宝掉落**：`tianwai_tie`（天外铁）概率掉落行与掉落权重由内容层/m5-content 配置；本轮机制侧只保证 `bosses.loot_id` 主材回执链路与 loot id 容错，测试未断言概率。
3. **压祟句战斗内按键**：现有压祟句在世界白盒占位点激活（`world_area._interact_press_line` 标记一次），战斗层进战读标记施加 5 秒机制锁；战斗内 C/RT 实时发动压祟句的输入接线属既有全局任务，本轮未新增，待输入层统一接入后复核 `apply_press_lock` 调用点。
4. **刀路方向校正**：控制器刀路 `dir` 为占位 `Vector2.RIGHT`，纵深/宽度来自 CSV；战斗层按 Boss→玩家校正方向的表现层接线待战斗场景落地时补（命中判定不依赖朝向）。
5. **三阶段场地表现**：漂浮石块、冷光、望月台拖入梦外的视觉/音效为表现层内容，本轮只做状态与回执，未接场景演出。
6. **平衡数值**：周期、宽度、落脚点数量、核心层数、斥候属性均为 CSV 占位默认值，待策划复核。
7. **合并 v1.12 内容分支后需复核**：area_07 行的 boss_id/ghost_id、b7 行阈值与规则锁、G7 压祟句效果、loot 引用若被内容分支调整，需重跑本测试与全量回归；`bosses.csv` b8 行旧名/旧规则在内容分支清理前，本分支不做改动。

## 9. 淮占位边界确认

- 本轮未实现淮的任何战斗、阶段、招式、血量/数值、场地、BGM、规则锁、台词、掉落、成就或后续去向；代码、CSV、测试、本地化、QA 中除本边界说明外不出现淮的设定内容。
- 旧第 8 章绑定词（守门人、纸鹤、无脸引路人、枯禅、天门前不说谎、上一世的自己、复制流派、借淮、折鹤）未出现在本轮新增/修改的代码与数据文件中（已扫描）。
- b7 战斗结束回执只带 `victory/exp/money/boss/area_id/duration/sealed`，不挂任何淮出场或后续剧情钩子；淮的 Boss 节点/空行由内容代理在数据表预留，本分支不填未确认数值。
