# 《醺》M1 游戏骨架 · QA 报告与问题单

> 日期：2026-12-20 ｜ QA 代理（agent-8）｜ 基线：`v0.1.0-skeleton`（commit `ed1d490`）
> 被检对象：真实工程 `xun/`（`scenes/main.tscn` + 全部 autoload/模块脚本）｜ 引擎：Godot 4.8.stable.official.6b1d9928d
> 参考：`docs/qa/integration_report.md`、`docs/architecture/contracts.md`

---

## 1. 结论与验收意见

**验收结论：有条件通过（M1 核心闭环可交付；无阻断级/崩溃级缺陷；5 项中优先级功能缺陷 + 2 项低优先级缺陷/设计取舍需修复或登记为已知问题）。**

- 按契约 0 节的总目标，用**真实输入事件**（`Input.parse_input_event` 注入按键/鼠标、真实点击 UI 按钮）在 **headless 与带窗口 OpenGL 两种模式**下走通了全链路：
  **主菜单 → 世界 → 读纸条（规则收录）→ NPC 对话 → 酒糟池饮酒（醉意↑、R1-03 报应暗记）→ 土地庙消账 → Tab 五页签与规矩标注 → 真实走位+真实左键普攻清怪（战斗）→ 结算回世界 → 任务 q1_01/q1_02 → 战败流程 → Esc 暂停 · 槽位存读档 → 回标题 → 继续 → 新的微醺（重置）。**
- QA 全链路走查 `tests/qa_smoke.gd`：**179/179 通过，exit=0**（headless 与带窗口均为 179/179；headless 视口因 64×64 窗口为 1920×1920，窗口模式为 1920×1080）。
- 主对话提供的 5 个既有测试复跑全部通过且退出码 0：`run_smoke` 36/36、`test_player` 52/52、`test_world` 84/84、`test_ui` 48/48、`test_battle` 39/39。
- 主场景 headless 启动（`--quit-after 300`）与带窗口运行（`--quit-after 80`）**stderr 均为空**，无脚本错误/警告；6 张渲染截图人工复核无遮挡重叠（仅 02 截图中右上 Toast 会临时压住世界内交互物名标签，属低优先级观感项，见 §5.3）。
- **不通过放行的条件（必须修或明确登记）**：QA-02（读档回满 HP/MP）、QA-05（q1_02 被同一场战斗提前完成）两项直接影响“存档读档”“任务推进”两条验收口径，建议在 M1 收尾轮修复；其余 5 项（QA-01/03/04 中优先级、QA-06/07 低优先级）可带问题放行并在已知问题中列明。

> 说明：QA 只写 `tests/**`、`docs/qa/**`，**未改动任何源码**。所有修复建议仅列在问题单中，由 lead 决定是否本轮修复。

---

## 2. 环境与复现命令

```powershell
# 工程根：D:\文档\游戏文件\游戏骨架\xun
$godot = 'D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe'
$env:APPDATA = "$env:USERPROFILE\AppData\Roaming"   # 必须；否则 user:// 回退到工程根 ./Godot/ 并出现 shader cache 警告

# 1) 既有测试复跑（全部 exit=0）
& $godot --headless --path xun --script res://tests/run_smoke.gd
& $godot --headless --path xun --script res://tests/test_player.gd
& $godot --headless --path xun --script res://tests/test_world.gd
& $godot --headless --path xun --script res://tests/test_ui.gd
& $godot --headless --path xun --script res://tests/test_battle.gd

# 2) QA 全链路走查（真实输入；179/179；exit=0）
& $godot --headless --path xun --script res://tests/qa_smoke.gd
& $godot --path xun --rendering-driver opengl3 --resolution 1280x720 --script res://tests/qa_smoke.gd

# 3) 主场景启动（stderr 为空）
& $godot --headless --path xun --quit-after 300
& $godot --path xun --rendering-driver opengl3 --resolution 1280x720 --quit-after 80

# 4) 数据校验（可选）
python xun\tools\validate_data.py    # 14 表 259 行，0 错误 0 警告
```

- Windows 复现环境：GPU NVIDIA RTX 3050 Laptop / OpenGL API 3.3.0（Compatibility 渲染器）；Godot 4.8 stable console 版。
- headless 模式下 `--script` 不注册 autoload 全局名，测试均用 `root.get_node_or_null("...")` 访问单例（沿用既有约定）；`qa_smoke.gd` 在 `_initialize` 中 `call_deferred` 后访问，可正常取到 6 个单例。
- 鼠标事件需按 `root.get_final_transform()` 把逻辑视口坐标换算为窗口坐标后再注入（headless 窗口 64×64、窗口模式 1280×720 拉伸到 1920×1080 时坐标尺度不同）；`qa_smoke.gd` 的 `_win_pos()` 已封装此换算。

### 原始日志（`docs/qa/logs/`）

| 日志 | 对应运行 | 结果 |
| --- | --- | --- |
| `run_smoke.out.txt` / `.err.txt` | `--headless --script res://tests/run_smoke.gd` | pass=36 fail=0；stderr 0 字节 |
| `test_player.out.txt` / `.err.txt` | 玩家单测 | passed=52 failed=0；stderr 空 |
| `test_world.out.txt` / `.err.txt` | 世界单测 | passed=84 failed=0；stderr 空 |
| `test_ui.out.txt` / `.err.txt` | UI 单测 | checks=48 failures=0；stderr 空 |
| `test_battle.out.txt` / `.err.txt` | 战斗单测 | 39/39 PASS；stderr 为**测试用例预期的** 1 条 warning（见 §5.3） |
| `main_boot.out.txt` / `.err.txt` | `--headless --quit-after 300` | 仅 Godot 版本横幅；stderr 空 |
| `main_window.out.txt` / `.err.txt` | `--rendering-driver opengl3 --quit-after 80` | 版本横幅 + OpenGL 设备行；stderr 空 |
| `qa_smoke_headless.out.txt` / `.err.txt` | `--headless --script res://tests/qa_smoke.gd` | pass=179 fail=0；7 条已知问题复现记录；stderr 空 |
| `qa_smoke_window.out.txt` / `.err.txt` | 带窗口 + opengl3 跑 `qa_smoke.gd` | pass=179 fail=0；同上；stderr 空 |
| `qa_probe*` / `qa_debug_probe*` / `qa_input_probe*` | QA 定位过程临时探针日志（脚本已删除，日志保留备查） | — |

---

## 3. 测试结果汇总

| 检查项 | 命令 | 结果 | 退出码 |
| --- | --- | --- | --- |
| 集成冒烟（既有） | `--headless --script res://tests/run_smoke.gd` | pass=36 fail=0 | 0 |
| 玩家单测 | `--headless --script res://tests/test_player.gd` | 52/52 | 0 |
| 世界单测 | `--headless --script res://tests/test_world.gd` | 84/84 | 0 |
| UI 单测 | `--headless --script res://tests/test_ui.gd` | 48/48 | 0 |
| 战斗单测 | `--headless --script res://tests/test_battle.gd` | 39/39（含 1 条预期 warning） | 0 |
| 主场景 headless 启动 | `--headless --quit-after 300` | 无脚本错误/警告 | 0 |
| 主场景带窗口启动 | opengl3 1280×720 `--quit-after 80` | 无脚本错误/警告 | 0 |
| QA 全链路（真实输入，headless） | `--headless --script res://tests/qa_smoke.gd` | **pass=179 fail=0**；已知问题复现 7 条 | 0 |
| QA 全链路（真实输入，带窗口） | opengl3 1280×720 `--script res://tests/qa_smoke.gd` | **pass=179 fail=0**；已知问题复现 7 条 | 0 |
| 数据校验 | `python tools/validate_data.py` | 14 表 259 行，规则 41 条，0 错误 0 警告 | 0 |

> 说明：`qa_smoke.gd` 的 `[ISSUE][QA-xx]` 记录**不计入** pass/fail，用于确认已知问题是否在当前基线上复现；7 条全部复现。

---

## 4. 全链路走查记录（`tests/qa_smoke.gd`，真实输入）

| 环节 | 做法（均为真实输入/真实状态断言） | 实测结果 |
| --- | --- | --- |
| 启动/主菜单 | 加载 `main.tscn`；检查三按钮、继续禁用、标题 | 通过 |
| 菜单→世界 | 真实鼠标点击「新的微醺」；校验任务 q1_01、追踪、玩家在 `area_01` 出生点、相机/血量/HUD | 通过 |
| 世界操作 | 真实按 D 移动 80.7px；按住 D + 空格翻滚 167.3px 且处于无敌帧；左键出刀进入冷却且不位移 | 通过 |
| 读纸条→规则收录 | 走近村口告示出 HUD 提示 → 真实按 F → R1-01 收录、弹对话、锁定玩家输入、Tab 无效 → 空格逐句推进（4 次）关闭 → 恢复输入；出处拆为「村口告示/菸劇提醒」、4 条旁证、初始标注「未验证」 | 通过（伴随 QA-03） |
| 已读纸条重读 | 回到纸条旁按 F 重读，说话人正确，出处不重复（仍 2 条）；Esc 直接关闭对话并回世界态 | 通过 |
| NPC 对话 | 真实 F 与陈老栓交谈，说话人正确，空格推进结束；q1_01「交谈」1/1 | 通过 |
| 饮酒/醉意/报应 | 真实 F 饮浊酒：醉意 0 → 11.92（+12，脱战微衰减），`wines_drunk=1`，R1-03 收录并叠报应暗记（倒计时 180s），HUD 顶部显示「报应暗记：…」，醉意档位「清醒」 | 通过 |
| 土地庙 | 先受击 200 扣血 → 真实 F 上香：暗记清除、HP 回满且节点与 GameState 同步、写 `shrine_pos`、auto 存档、HUD 倒计时隐藏 | 通过 |
| Tab 系统面板 | 真实 Tab 打开；真实点击 5 个页签逐一校验内容（属性 290 字/任务 166/成就 1605/图鉴 1910/规矩 365）；规矩页显示 R1-01/R1-03 原文、出处、旁证、违反记录 1 次、无 `旁证：·[]`；Esc 关闭恢复输入；M 键出占位 toast | 通过（标注点击见 QA-04；清空醉意后标注「存疑」可写入并重建） |
| 战斗（第一场） | 走近遭遇点自动进战、世界隐藏、相机切到战斗玩家、3 敌、Tab 无效；真实 WASD 走位 + 真实鼠标左键普攻击杀 3 敌（本机 4.4s / 6~9 次挥砍，含命中与暴击）；受击后玩家节点 hp 与 GameState 一致 | 通过（HUD 血条见 QA-01） |
| 结算回世界 | 胜利后世界可见、相机回到世界玩家、击杀统计 ≥3、遭遇点标记已击败、q1_01 完成并接取 q1_02、经验/货币入账、auto 存档、玩家恢复操作 | 通过（任务推进见 QA-05） |
| q1_02 | 再次饮酒完成「喝下一种酒」→ 再次上香消账 → 第二遭遇点真实普攻胜利 → q1_02 完成、货币 ≥300、相机正常 | 通过（但 q1_02 的「赢一场战斗」在接取时已被上一场战斗打满，见 QA-05） |
| 战败流程 | 第三遭遇点击杀玩家 → 战斗结束回世界、HP 恢复为 30% 上限（360/1200→后 600/2000）、玩家回出生点附近且可操作、相机回到世界玩家、`deaths=1`、HUD 显示 30% 血量 | 通过 |
| 暂停/存读档 | 真实 Esc 暂停（`paused=true`、输入禁用）；槽位 2「读」禁用；真实点击「存」写 slot_1；篡改货币/等级/规则簿后真实点击槽位 1「读」：货币、等级、规则条数、R1-01 标注（存疑）、q1_02 完成态全部恢复，暂停关闭；左键点槽位 2 = 存入 slot_2，右键槽位 2 = 读取；「继续游戏」关闭暂停 | 通过（HP 见 QA-02；世界遭遇点见 QA-06） |
| 回标题/继续/新游戏 | 真实点击「回到标题」→ 主菜单（世界/HUD 隐藏、未暂停）→「继续」可用且带摘要（第1章·Lv.x·江余）→ 真实点击「继续」进入世界并恢复等级/任务/可操作/相机/追踪任务 → 再回标题点「新的微醺」：等级 1、货币 0、规则簿清空、重新接 q1_01、遭遇点重置、玩家回出生点、醉意归零 | 通过 |

**验收口径对照**：菜单→世界→战斗→结算→回世界→规则收录→喝酒醉意→存档读档→Tab 面板，全部环节均被真实输入触发并观察到预期状态变化；其中“存档读档”在 HP/MP 与世界遭遇点两项上保真度不足（QA-02、QA-06）。

---

## 5. 问题单

> 严重级：**阻断**（无法继续/崩溃）＞**高**（核心链路不可用）＞**中**（功能错误但有绕过/影响体验）＞**低**（轻微/观感）＞**建议**。
> 本基线**无阻断、无高危**问题。

### 5.1 中优先级（建议 M1 收尾轮修复）

#### QA-01（中）战斗中受击后 HUD 血量条/文本不刷新（清醒状态必现）
- **现象**：醉意 = 0 时进入战斗，玩家受击 77 点后 `GameState.hero.hp` 与战斗玩家节点 `hp` 均变为 923，但 HUD 左上仍显示 `1000 / 1000`；不按任何键会一直不刷新。醉意 > 0 时因醉意每帧发信号“顺带”刷新，表现为间歇正常。
- **复现**：`qa_smoke.gd` 的 `[ISSUE][QA-01]`（headless 与带窗口均复现）；步骤：新游戏 → 进战 → `set_intoxication(0)` → 受击 → 读 HUD `_hp_text`。
- **定位**：`scripts/player/player.gd:263-279`（`take_damage` 只写 `GameState.hero["hp"] = hp` 并只发自身 `health_changed`）；`scripts/player/player.gd:335-337`（`_sync_hero` 同样只写字典）；`scripts/ui/hud.gd:572-594`（HUD 只订阅 GameState 的 5 个信号）；`scripts/battle/battle_manager.gd:447-453` 只消费 `health_changed` 做飘字，不转发给 HUD；`scripts/ui/hud.gd:479` 的 `refresh()` 未被战斗中的扣血路径触发。
- **修复建议**（任选其一，推荐 1）：
  1. 在 `player.gd` 的 `_sync_hero()` 以及 `take_damage()` 写回 `GameState.hero["hp"]` 后补发 `GameState.stat_changed.emit("hp", hp)` 与 `GameState.stat_changed.emit("mp", mp)`（HUD 的 `_on_any_signal` 通用刷新）；
  2. 或让 `Main` 在 `BattleManager` 开始战斗后把战斗玩家的 `health_changed` / `mana_changed` 连到 `hud.refresh()`（需新增连接点，改动更大）。
  - 回归建议：`test_ui.gd` 增补「模拟 player.take_damage 后 HUD 文本变化」用例。

#### QA-02（中）暂停读档 / 「继续」后玩家 HP、MP 被回满，存档残血状态丢失
- **复现**：`qa_smoke.gd` 的 `[ISSUE][QA-02]`：存档时 `HP 600/2000`，读档后 `2000/2000`（同一次运行中 `slot_1` 读档与「继续」读最新自动存档均复现；等级/经验/货币/任务/规则/标注均可恢复，仅 HP/MP 不保真）。
- **定位**：`scripts/main.gd:392-403`（`_on_loaded` 调 `_world.call("reset_world")`）；`scripts/main.gd:133-144`（`_enter_world` 的读档路径同样调 `reset_world`）；`scripts/world/world_area.gd:199-228`（`reset_world` 第 210-212 行把 `GameState.hero["hp"/"mp"]` 覆写为上限，第 218-219 行 `player.refill()`）；`scripts/autoload/save_manager.gd:18-53` 本身正确保存/恢复了 hero。
- **修复建议**：`reset_world()` 不应再覆写 HP/MP 或 `refill()`。新游戏的满血由 `GameState.reset()`（`main.gd:158`）保证；改为在 `reset_world()` 里只调用 `player.reset_state(_spawn_point)` + `player.sync_from_game_state()`。若失败回世界需满血，可在 `Main` 的新游戏分支显式 `refill()`。回归：`qa_smoke.gd` L 段 HP 观察点应由 `[ISSUE]` 转为 `[PASS]`。

#### QA-03（中）用空格推进对话结束时，同一按键被玩家当作「翻滚」消费，对话关闭后玩家立刻滚走
- **现象**：与纸条/NPC 对话逐句按空格推进，最后一句结束的瞬间玩家即在原地按当前朝向翻滚（`qa_smoke.gd` 实测位移 130.7px，离开交互范围 90px）；左键点击推进同理会给世界玩家留下一次攻击冷却。F 键因世界内无对应动作不受影响。
- **定位**：`scripts/ui/dialogue_box.gd:364-382`（`_unhandled_input` 中空格触发 `advance()`）；`scripts/ui/dialogue_box.gd:282-298`（`_finish_dialogue` 同步发 `dialogue_finished`）；`scripts/main.gd:204-207`（`_on_dialogue_finished` 同步 `_resume_world()` → `set_world_active(true)` → 恢复玩家输入）；`scripts/player/player.gd:99-103`（`_physics_process` 里 `Input.is_action_just_pressed("dodge")` 在同一输入帧仍为真）。
- **修复建议**（任选其一）：
  1. `main.gd:_on_dialogue_finished` 改为延迟一帧恢复：`_resume_world.call_deferred()`（或 `await get_tree().process_frame` 后恢复）；更稳妥是 `set_world_active(true).call_deferred()`；
  2. 或在 `player.gd:set_input_enabled(true)` 时加一帧“输入保护”（`_input_guard = 1`），保护帧内不消费 `is_action_just_pressed`；
  3. 或在 `dialogue_box.gd` 里对结束对话的按键调用 `accept_event()` 并在 Main 恢复输入前 `Input.action_release("dodge")`。
  - 回归：`qa_smoke.gd` 的 `[ISSUE][QA-03]` 应转为位移 < 40px。

#### QA-04（中）醉意 > 0 时系统面板每 0.25 秒整页销毁重建，点击规矩页「标注」按钮会丢点击
- **现象**：醉意 > 0 时在系统面板规矩页点「存疑」，真实鼠标 down/up 落在重建窗口内时点击无效（`qa_smoke.gd` 观察点复现：mark 仍为 `unverified`，点击丢失）；实测 1 秒内规矩页标注按钮实例被重建 3 次。清空醉意后同一按钮点击正常写入 `doubt`。面板打开时整页重建也会造成滚动位置/焦点抖动风险。
- **定位**：
  - `scripts/autoload/game_state.gd:82-94`（`_process` 每帧 `tick_intoxication(delta)`；`decay = delta/4` 使数值每帧都在变）；
  - `scripts/autoload/game_state.gd:97-105`（`set_intoxication(v, silent)` 中 `silent` 参数两分支都 `emit("intoxication_changed")`，脱战消退时用 `silent=true` 也每帧发信号——实测 1 秒 61 帧 = 61 次）；
  - `scripts/ui/system_panel.gd:258-291`（订阅 `intoxication_changed` 等所有信号 → `_on_generic_signal` 置 `_dirty`）、`:305-317`（`_process` 每 0.25s 执行 `_rebuild(false)`）、`:332-358`（`_rebuild` 移除并 `queue_free()` 全部内容子节点，包括 `Mark_*` 按钮）；按钮按下/抬起间隔内被抓走导致 `pressed` 不触发。
- **修复建议**：
  1. `game_state.gd:set_intoxication`：值未变（`is_equal_approx`）时直接返回；且 `silent=true` 时不 emit。`tick_intoxication` 改为按整数/0.5 档节流发信号（如 `int(intox) != int(prev)` 或每 0.25s 一次），HUD 的 `_process` 已直接读醉意，游戏观感不受影响；
  2. `system_panel.gd`：`_on_generic_signal` 收到 `intoxication_changed` 时不要整页重建，仅更新属性页的醉意文本（或把重建节流时间拉长到 ≥1s，并保留滚动位置/避免在鼠标按下期间重建）；
  3. 也可在规矩页把标注按钮做成不随整页销毁的持久控件。
  - 回归：`qa_smoke.gd` 的 QA-04 两条观察点应消失。

#### QA-05（中）q1_02「酒糟池底」接取瞬间就被接取它的那场战斗打满「赢得一场战斗」，喝完酒任务直接完成，跳过第二场战斗
- **现象**：`qa_smoke.gd` 实测：第一场战斗击杀 3 只田埂假人 → q1_01 完成 → 自动接取 q1_02；此时（尚未再饮酒）q1_02 目标为 `obj_1（喝酒）=0、obj_2（赢一场战斗）=1`。玩家随后去酒糟池喝一口，q1_02 立刻完成并发放 500 经验/200 钱，**无需再打第二场**。与数据表描述「喝下残酿，再赢下一场战斗」不符。
- **定位**：`scripts/battle/battle_manager.gd:475-499`（`_finish` 先 `QuestManager.report_event("enemy_killed", _kills)` 触发 q1_01 完成 → 再 `battle_finished.emit`）；`scripts/main.gd:342-348`（`_on_quest_completed` 同步 `QuestManager.accept(SECOND_QUEST_ID)`，q1_02 进入 active）；`scripts/main.gd:307-329`（`_on_battle_finished` 调 `_world.call("on_battle_finished", result)`）；`scripts/world/world_area.gd:175-189`（第 185-186 行 `QuestManager.report_event("battle_won")` 打到了刚接取的 q1_02 上）。
- **修复建议**：在 `main.gd:_on_quest_completed` 中把接取 q1_02 延后到本帧末尾，使其在 `battle_won` 上报之后才变为 active：
  `QuestManager.call_deferred("accept", SECOND_QUEST_ID)`（并把对应的「接到新任务」toast 放到 accept 成功后，可同样 deferred）；或让 `world_area.gd` 在 `on_battle_finished` 里上报 `battle_won` 之后再做任务接取；或给 q1_02 的 `battle_won` 目标加「接取后才计数」的语义。修复后 q1_02 完成应需要：先饮酒、再赢一场战斗。
  - 回归：`qa_smoke.gd` J 段应变为：喝酒后 q1_02 仅 obj_1=1，第二场战斗胜利后 q1_02 才完成。

### 5.2 低优先级 / 设计取舍与已知限制

#### QA-06（低，设计取舍/契约未覆盖）读档后世界状态不恢复：已击败遭遇点复活、可重复刷经验/钱；已读纸条重置
- **现象**：`qa_smoke.gd` 的 `[ISSUE][QA-06]`：存档前第一遭遇点 `defeated=true`，暂停读档后变为 `false`，三个遭遇点全部可再打；已读纸条也回到未读态（规则簿、任务完成进度与规则标注仍保留，不会因重复读纸条把已完成任务再计数，因为已完成任务不在 active 列表里）。
- **定位**：`scripts/autoload/save_manager.gd:18-53`（只存 GameState+QuestManager+RuleManager，未存世界状态）；`scripts/world/world_area.gd:199-228`（`reset_world()` 清空 `_read_notes`、`enc["defeated"]=false`）；`scripts/main.gd:392-403`、`:133-144` 在读档路径调用 `reset_world()`。
- **说明**：契约 4.5 与 SaveManager 契约只要求存 3 个系统，并明确「读档后世界重置到初始（reload 或 reset_world）」，因此这属于 M1 已知取舍而非违约；但会造成读档后可重复刷遭遇点经验/浮生钱（每次 3 假人 ≈ 90 经验、30 钱），属可利用的数值漏洞。
- **建议**：M1 内最省事的修法是在 `RuleManager`/`GameState.flags` 或 `SaveManager` 里追加 `world` 段（`read_notes` 与 `encounters_defeated` 两个数组，`world.to_dict()/from_dict()`），`reset_world()` 仅在 `fresh_game=true` 时清空；若本轮不修，请在 README「已知问题」与契约中明确登记「读档后世界遭遇点/纸条重置，可重复刷取」。

#### QA-07（低）`set_intoxication(value, silent)` 的 `silent` 参数无效，两个分支都发 `intoxication_changed`
- **定位**：`scripts/autoload/game_state.gd:97-105`（`if not silent: emit(...) else: emit(...)` 实际等价）。这是 QA-04 的根因之一，也是 HUD/SystemPanel 每帧刷新的来源。
- **建议**：`silent` 为 true 时不发信号；同时把 `_process` 里的脱战消退改为按整数/档位节流发信号（HUD 自身每帧直读醉意，无需信号驱动）。

### 5.3 观察项 / 非缺陷（无需修复或仅建议）

| # | 内容 | 严重级 | 证据/位置 |
| --- | --- | --- | --- |
| O-1 | `test_battle.gd` 的「缺 Boss 表回退默认值」用例会向 stderr 打印一条预期 warning（`[BattleManager] bosses 表缺少 Boss：m1_php，使用默认数值`），不是运行期缺陷；主场景/QA 走查 stderr 为空 | 信息 | `test_battle.err.txt`、`battle_manager.gd:234` |
| O-2 | headless 下 `--script` 不注册 autoload 全局名；`APPDATA` 为空时 `user://` 回退到工程根 `./Godot/` 并报 `Can't create shader cache folder`。已按约定显式设置 `APPDATA`；本轮所有运行均未生成 `xun/Godot/` | 信息（环境） | 集成报告 §4.2；本轮 `qa_smoke` 输出 `user:// = C:/Users/<user>/AppData/Roaming/Godot/app_userdata/Xun/` |
| O-3 | 02 截图（`docs/qa/screenshots/02_world_start.png`）中右上「WASD 移动…」初始提示 Toast 会临时压住世界内交互物名标签（如「村口告示」「老周」）；Toast 下移到 y=440 后不再与右侧任务追踪重叠（复核 03/04/06 无重叠）。属瞬时观感，不阻塞 | 建议 | 截图 02；`hud.gd:369-382` |
| O-4 | 渲染截图 6 张复核：01 主菜单（继续按钮带存档摘要）、02 世界开场、03 纸条对话（对话框覆盖底部 HUD 属正常叠层）、04 酒糟池饮酒（醉意 12/100、红边与报应倒计时、Toast 列不与任务追踪重叠）、05 系统面板规矩页（出处/旁证/违反记录完整）、06 战斗（3 敌均在视野内、HUD/字幕正常） | 信息 | `docs/qa/screenshots/01..06*.png` |
| O-5 | `M` 键占位提示、`QER/X/1-4` 无动作、天气/昼夜/大地图/选角/酿酒等未接线，与集成报告 §4 及 M1 范围一致 | 信息（范围） | 走查中 `M` 提示可见；`input_setup.gd:8-26` 已注册键位但无消费 |

---

## 6. QA 产出物清单

| 路径 | 说明 |
| --- | --- |
| `xun/tests/qa_smoke.gd` | QA 全链路自动走查脚本（真实输入注入；headless 与带窗口均可跑；179 项断言 + 7 条已知问题观察点；退出码 0/1） |
| `xun/docs/qa/qa_report.md` | 本报告与问题单 |
| `xun/docs/qa/logs/*.txt` | 本轮全部运行的 stdout/stderr 原始日志（含既有测试复跑、主场景启动、QA 走查两种模式） |

### 修复后的复跑建议（给 lead）
1. 先跑 `qa_smoke.gd`（headless 一条命令即可看到 `[ISSUE]` 是否消失）；再跑既有 5 个测试，确认无回归（尤其 `test_world.gd` 的 `reset_world` 断言——若按 QA-02 修 `reset_world` 不再回满 HP，该测试的 `reset_world 恢复生命并同步` 用例可能需要同步调整）。
2. 若修 QA-05 采用 deferred accept，请补一条断言：q1_02 接取时 `obj_2 == 0`。
3. 若修 QA-04/07 改动 `GameState` 信号频率，请同时复核 `test_ui.gd` 中依赖 `intoxication_changed` 的用例与 `system_panel` 的醉意面板刷新。
4. 数据表若有重建，确认 `data/**/*.csv.import` 仍为 `importer="keep"` 且 `.godot` 下无 `.translation`（本轮核对：14 个 `.import` 均为 keep，0 个 `.translation`）。
