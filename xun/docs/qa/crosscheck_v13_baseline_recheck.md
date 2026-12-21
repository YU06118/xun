# 《醺》v1.3 规则基线 · 整改后只读复验报告

- 复验对象：新冻结快照 `xun_baseline_recheck`（实现 commit `2c87606` → 整改 `3ab5c4c`）
- 对照快照（只读保留）：`xun_baseline_candidate`；上一轮报告 `docs/qa/crosscheck_v13_baseline.md`
- 复验方式：独立只读复核，未改业务脚本、未执行 git 写命令、未改动原工程；回归 / 数据校验 / 实机探针 / 截图 / 帧率均由本轮复跑
- 环境：Windows，Godot v4.8-stable，渲染 opengl3，1920×1080 真实窗口，设备 NVIDIA RTX 3050 Laptop（NVIDIA 591.86）
- 探针与日志：`tests/xc/xc_recheck_probe.gd`、`docs/qa/logs/xc_recheck.log`；帧率探针 `tests/xc/xc_fps_probe.gd`、`docs/qa/logs/xc_fps.log`

## 一、总体结论

**有条件通过。**

上一轮 4 个 P1（任务 id、快捷栏报应收口、报应信号签名、经验口径）逐条复核均已关闭；本轮全量回归 257/0/0、数据校验 72/0 与 23/0，实机探针 25/0、0 SCRIPT ERROR，11 张截图未见缺贴图、叠压、灰黑退化或报错浮层。

未达到「无条件通过」的原因：复核发现 1 处显示层缺陷（报应倒计时访问器缺失，倒计时恒显示 0 秒）和若干 P2 残留（旧 API 截图脚本、死代码分支、文档漂移、收录口径小出入）。这些不影响主线任务链路、战斗结算与存档往返，但建议在下一迭代收口。未发现 P0，未发现新增 P1。

## 二、回归与数据校验汇总（本轮独立复跑）

| 项目 | 命令 / 脚本 | 结果 |
|---|---|---|
| Python 数据校验 | `python tools/validate_data.py` | **pass 72 / fail 0** |
| GDScript 数据校验 | `tests/validate_data.gd`（headless） | **pass 23 / fail 0** |
| 一键回归 | `pwsh -File tests/run_regression.ps1` | **RESULT pass=257 fail=0 script_error=0** |

一键回归逐脚本明细（本轮复跑日志 `docs/qa/logs/xc_regression.log`）：

| 脚本 | pass | fail | script_err |
|---|---|---|---|
| test_battle_exp.gd | 28 | 0 | 0 |
| test_intox_stats.gd | 36 | 0 | 0 |
| test_quest_flow.gd | 39 | 0 | 0 |
| test_rule_book.gd | 34 | 0 | 0 |
| test_save_load.gd | 32 | 0 | 0 |
| test_state_core.gd | 23 | 0 | 0 |
| test_wine_effects.gd | 42 | 0 | 0 |
| validate_data.gd | 23 | 0 | 0 |

断言真实性抽查：`tests/test_quest_flow.gd` 运行结果 `RESULT pass=39 fail=0`。39 条断言均读取活状态（任务表 id 口径、接取 / 进行中 / 追踪文本、跳步拒绝、逐步完成、完成与步骤信号、领奖入账、线索持久化、重复领奖拒绝、存档往返、饮酒违规收录、暗记 P1_hunpo / due 为正、入账信号、土地庙消账与消账信号），非空计数、非空跑。

## 三、P1 逐条关闭表

### P1-① 任务 id 与完成回调整改 —— 已关闭

| 复核点 | 证据（文件:行号） | 自测输出 / 截图 |
|---|---|---|
| 任务常量改为新 id | `scripts/main.gd:18-19`：`FIRST_QUEST_ID="q1_main"`、`SECOND_QUEST_ID="q2_side"` | 探针日志 `xc_recheck.log:31-35`：开场 `active=1 all=1`，追踪 `初入荒村（0/4）` |
| 完成回调查表列改 `id` | `scripts/main.gd:526`：`DataTables.get_row("quests", quest_id, "id")` | `xc_recheck.log:57-62`：q1_main 完成后自动接 q2_side，追踪刷新 `阿寿捉迷藏（0/4）`，`active=1 all=2 money=50` |
| 旧镜像删除 | `scripts/autoload/quest_manager.gd` 无 `active_quests / tracked_quest_id / tracked_quest / get_tracked_quest` 残留（grep 0 命中）；v13 接口在位：`get_active` :83、`get_all` :92、`get_tracker_text` :100、`quest_type` :146 | 探针断言「开场接取 q1_main」「追踪文本含任务标题 / 步骤进度」「q1_main 已完成」「自动接取 q2_side」「进行中列表非空」「追踪文本刷新」全部 PASS |
| 面板 / HUD 走 v13 接口 | 面板任务页 `06_panel_tab_1.png`：追踪 `阿寿捉迷藏（0/4）`、进行中 `阿寿捉迷藏 支线（0/4）` 四步、已完成 `初入荒村 ✓`；HUD 追踪 `02_world_hud.png` | 截图 `docs/qa/screenshots_xc_recheck/06_panel_tab_1.png`、`02_world_hud.png` |
| 旧错误 id 不残留 | `data/` 活动表无 `q1_01 / q1_02`；残留仅在 `docs/` 历史报告与日志、`tests/legacy/`、`data/legacy/` 归档 | 见「新增问题 NEW-P2-⑥」 |

### P1-② 快捷栏饮酒报应收口 —— 已关闭

| 复核点 | 证据（文件:行号） | 自测输出 / 截图 |
|---|---|---|
| 统一收口函数 | `scripts/main.gd:292-296` `_report_wine_violation()` 调 `RuleManager.report_violation(WINE_VIOLATION_RULE)`（`R1-03`，常量 `main.gd:21`） | 探针断言「快捷栏饮酒叠上报应暗记」「暗记对应 R1-03」「饮酒规则已收录」「报应角标可见」PASS |
| 酒池路径收口 | `scripts/main.gd:288` 酒池饮酒后调 `_report_wine_violation()` | `xc_recheck.log:39-42`：饮酒后 `collected=1 marks=1` |
| 快捷栏路径收口 | `scripts/main.gd:465` 快捷栏结算后调 `_report_wine_violation()` | `xc_recheck.log:41`：暗记 `R1-03 / P1_hunpo / due 180.0`，`badge_visible=true` |
| 实测读数 | 饮酒前浊酒 3 → 饮酒后 2，醉意 12.0；规则收录 R1-03；暗记入账后 HUD 红边刷新 | 截图 `04_drink.png`（场景红框 + 顶部报应条 + 规矩收录 / 报应已叠提示） |

### P1-③ 报应信号签名 —— 已关闭

| 复核点 | 证据（文件:行号） | 自测输出 |
|---|---|---|
| 旧兼容信号删除 | `scripts/autoload/rule_manager.gd` 全文无 `retribution_triggered` / `retribution_cleared`（grep 0 命中）；现存 v13 信号：`mark_added(rule_id, due_sec)` :10、`marks_cleared` :12；发射点 :158 `marks_cleared.emit()`、:234 `mark_added.emit(rule_id, delay)` | 本轮实机全程 **0 信号 arity ERROR**，上一轮复现的 “Method expected 2 argument(s), but called with 1” 未再出现 |
| main 连接 v13 信号 | `scripts/main.gd:133-134` 连 `mark_added` / `marks_cleared`；处理器 `_on_mark_added(rule_id, _due_sec)` :552（2 参）、`_on_marks_cleared()` :560（0 参），签名对齐 | 探针「暗记入账信号触发」「消账信号触发」在 `test_quest_flow.gd` 断言通过 |
| HUD / 面板连接 v13 信号 | HUD `scripts/ui/hud.gd:1271-1272`；处理器 `_on_mark_added(_rule_id, _due_sec)` :1300、`_on_marks_cleared()` :1305；面板 `scripts/ui/system_panel.gd:308-309` 连 `marks_cleared` / `mark_added` | 实机暗记入账后红边 / 角标真刷新（`04_drink.png`） |
| 暗记入账真执行 | 探针 `test_quest_flow.gd:104-121`：违规入账成功、规则收录、暗记 `P1_hunpo`、due 为正、入账信号触发、土地庙消账后无暗记且消账信号触发 | 39 条断言全 PASS |

### P1-④ 经验口径核对 —— 已关闭（口径说明，非缺陷）

| 复核点 | 证据（文件:行号） | 自测输出 |
|---|---|---|
| `add_exp` 口径 | `scripts/systems/realm_system.gd:156-189`：原始 `amount` 并入存量 `gs.exp`（:166），按 `per_level` 逐级消耗（:169-179），不足一级的残量写回 `gs.exp`（:172-173）；封顶时残量丢弃记满（:181-184） | 实测 3×m1_1 原始 450：战斗后 `level=4 exp=50`（`xc_recheck.log:53`），与逐级消耗后残量 50 吻合 |
| 战斗调用原始总经验 | `scripts/battle/battle_manager.gd:777` `result.exp = _total_exp`（原始累计）；`:786` `GameState.add_exp(int(result["exp"]))` | 与面板「本级经验」残量口径一致 |
| 面板标签 | 属性页标签已由「经验」改「本级经验」，读数为本级残量 | 截图 `06_panel_tab_0.png`：等级 Lv.4、本级经验 50、浮生钱 50 |
| 遗留观察 | 战斗胜利 toast 文案仍写「经验」（`main.gd:497-500`），未区分原始获得 / 本级残量；见 NEW-P2-⑤ | — |

## 四、P2 逐条关闭表

| # | 复核点 | 结论 | 证据 |
|---|---|---|---|
| P2-1 | 旧 schema 校验器迁 legacy | 已关闭 | `tests/legacy/validate_data_v110_schema.gd` 归档；`tools/` 现仅 `build_data.py`、`validate_data.py`（`tools/` 目录列表复核） |
| P2-2 | classes/skills「清明」清理后数据校验 72/0、23/0 | 已关闭 | `data/` 下「清明」grep 0 命中；Python 72/0、GDScript 23/0；skills 88 行、classes 8 行 id 唯一 |
| P2-3 | 残留注释 / 死分支清理 | **部分关闭** | HUD `RetributionBadge.persistent` 分支（`hud.gd:450` 注释、:469-489 绘制）为死代码：`persistent` 仅在 :1376 / :1382 赋 `false`，从未置 `true`；注释仍残留「失魂持续态」。其余业务脚本「失魂」字样仅存注释。见 NEW-P2-③ |
| P2-4 | 规矩页标题 zh_CN 新键（期望 85 行） | 已关闭 | `data/localization/zh_CN.csv` 85 数据行（+1 表头共 86 行）；新键 `rulebook.rules_summary` 文案「本区规矩 · 共 {total} 条 · 已收录 {collected} 条」；替换逻辑 `system_panel.gd:877-878`。截图 `06_panel_tab_4.png`：标题「本区规矩 · 共 41 条 · 已收录 1 条」 |
| P2-5 | 旧冒烟 / 截图脚本迁 legacy | 已关闭 | `tests/legacy/` 含 `qa_smoke.gd`、`run_smoke.gd`、`verify_acceptance.gd`、`capture_m3_02_interrupt/slots`、`capture_m3_03_filter` 等归档；`tests/` 顶层活跃脚本仅新回归与探针 |

## 五、新增问题（本轮复核发现）

### P0：无。

### P1：无。

### P2

- **NEW-P2-① 报应倒计时访问器缺失，倒计时恒显示 0 秒。**
  - 现象：HUD 顶部报应条与规矩页倒计时均显示「约 0 秒 / 0 秒后爆发」，而暗记 `due=180.0`。
  - 证据：`rule_manager.gd` 未定义 `get_retribution_remaining`；调用方 `hud.gd:1332-1333`、`system_panel.gd:906-907` 用 `has_method` 守卫，方法缺失时 `remaining` 恒 0.0。倒计时内部递减（`rule_manager.gd:125-127`）与到期判定（`trigger_due` :131-145）不受影响，属显示层缺陷。
  - 建议：在 `RuleManager` 补 `get_retribution_remaining()` 返回当前暗记最小剩余 `due`；或移除倒计时文案。
  - 定级说明：用户可见倒计时错误，但不影响报应爆发与消账主流程，定 P2；若产品视倒计时为关键反馈，可上调 P1。

- **NEW-P2-② 顶层截图脚本仍读旧醉意 API。**
  - 证据：`tests/capture_visual_shots.gd:217/221/223/251` 读 `intoxication`、调 `set_intoxication` / `intoxication_tier`；现 `GameState` 字段为 `intox`（`game_state.gd:39`）、方法为 `intox_tier()`（:205），无旧 API。该脚本未进 `run_regression.ps1`，不影响回归；其余旧 API 引用均已落在 `tests/legacy/` 归档。
  - 建议：把该脚本一并迁入 legacy，或按新 API 适配。

- **NEW-P2-③ HUD `persistent` 死代码分支与「失魂」注释残留。**
  - 证据：`hud.gd:450` 注释「失魂持续态」；:469-489 为 `persistent=true` 绘制分支，但 `persistent` 全程只被赋 `false`（:1376 / :1382），分支不可达。上一轮 QA 称该分支已清，实际代码仍在，属出入。
  - 建议：删除不可达分支与过时注释；若「失魂 / 爆发持续态」后续要做，再按新需求补回。

- **NEW-P2-④ 规矩页「已收录」计数口径小出入。**
  - 证据：`system_panel.gd:872-875` `collected_count` 按条目 `mark=="verified"` 计数；而「收录」语义对应规则簿 `collected_rules`（已收录规则）。当前首区仅 R1-03 收录、标注未验证，计数与收录展示一致但口径名实有别。
  - 建议：确认「已收录」应统计已收录规则还是已验证标注；统一命名。

- **NEW-P2-⑤ 战斗 toast 未对齐「本级经验」口径。**
  - 证据：`main.gd:497-500` 胜利 toast 用原始 `result.exp`（`_total_exp`），文案写「经验 +N」；面板「本级经验」展示残量。二者口径未在文案上区分。
  - 建议：toast 文案注明为本级残量或原始获得，避免玩家把「本级经验 50」与「经验 +450」误读。

- **NEW-P2-⑥ 文档漂移：README / 历史文档仍沿用旧任务 id 与旧 QA-05 描述。**
  - 证据：`README.md` 多处 `q1_01 / q1_02` 及 QA-05 旧复现描述；`docs/architecture/contracts.md`、`docs/research/data_notes.md` 同。历史 `docs/qa/logs/` 下日志为当时运行记录，不计入漂移。
  - 建议：在文档收口迭代中同步到 `q1_main / q2_side / q3_side` 新口径。

## 六、实机探针复验摘要

探针 `tests/xc/xc_recheck_probe.gd`，真实窗口 1920×1080、真实 `push_input`，流程：主菜单 → 世界移动 → NPC 对话 → 快捷栏饮酒（报应入账 / 角标）→ 战斗（普攻 / 技能 / 闪避 / 胜利）→ 任务逐步完成 → 领奖 → 自动接支线 → 面板五页签 → 暂停存读档往返 → 旧 v1.10 档识别 → 酿酒入口排查。

- 结果：**XC RESULT pass=25 fail=0**，日志 `docs/qa/logs/xc_recheck.log`；全程 **0 SCRIPT ERROR**。
- 关键读数：
  - 开场 `hp=3000/3000 mp=100/100 atk=120 def=40 spd=220 crit=0.050 intox=0.0 level=1 exp=0 realm=一酌`；酒库 `zhuojiu:3, qingmeiniang:2, gaoliangshao:2, shaodaozi:1`。
  - 快捷栏饮酒：浊酒 3→2，醉意 12.0；`collected=1 marks=1`，暗记 `R1-03 / P1_hunpo / due 180.0`，角标 `badge_visible=true`。
  - 战斗结束：`hp=4875/4875 mp=100/100 atk=195 def=62 spd=220 level=4 exp=50`；击杀 3，战斗胜 1。
  - 任务：q1_main 完成后自动接 q2_side；追踪 `阿寿捉迷藏（0/4）`；`active=1 all=2 money=50`；线索 `糟魂酿线索` 入账。
  - 存读档往返：槽 0 写入后读回 `hp=1800.0 mp=66.0 level=4 exp=50 marker=777`，等级 / 经验 / 酒库往返一致。
  - 旧 v1.10 档（version=1）：识别为 1，读取空字典不崩。
  - 酿酒入口：`found=false`；交互物 kinds = note×4、npc×5、shrine、wine、encounter×3（M3c 后续模块未接入）。

## 七、截图核对（11 张，`docs/qa/screenshots_xc_recheck/`）

| 文件 | 核对结论 |
|---|---|
| 01_main_menu.png | 标题「醺」、新的微醺 / 继续（暂无存档）/ 退出，月夜酒葫芦场景完整，无缺贴图、无叠压 |
| 02_world_hud.png | HUD 气血 / 灵力、醉意条、快捷栏四酒；右侧任务追踪 `初入荒村（0/4）` 四步；文字清晰 |
| 03_dialogue.png | 陈老栓对话 1/2「外乡人？你来得正好……」，自动 / 跳过 / 继续提示在位 |
| 04_drink.png | 饮酒后场景红框报应边框；顶部报应条；规矩收录 / 报应已叠提示；荼剧台词与交互提示在位 |
| 05_battle.png | 3 只田埂假人；报应暗记红条；饮酒回复 / 规矩收录 / 报应已叠系统行；无报错浮层 |
| 06_panel_tab_0.png | 属性境界：Lv.4、本级经验 50、浮生钱 50、生命 4875/4875、攻 195 / 防 62 / 速 220；醉意档位条 |
| 06_panel_tab_1.png | 任务页：追踪阿寿捉迷藏（0/4）；进行中支线四步；已完成初入荒村 ✓ |
| 06_panel_tab_2.png | 成就页：已达成 0/0，暂无成就数据，渲染正常 |
| 06_panel_tab_3.png | 怪物图鉴（40）：田埂假人 / 糟池藕鬼 / 借皮客 / 哭丧傀 / 稻草大王（精英，弱点 zhuojiu）/ 雾竹妖 |
| 06_panel_tab_4.png | 规矩页：标题「本区规矩 · 共 41 条 · 已收录 1 条」；R1-01/02/03 卡片；标注按钮 未验证 / 存疑 / 照做 / 已划掉 |
| 07_pause.png | 暂停：继续游戏 / 回到标题 / 退出游戏；5 个手动槽；醉意滤镜 100%；第1章·Lv.4·50 文；背景残留战斗胜利 / 任务完成 / 接新任务 toast |

未观察到缺贴图、元素叠压、文字糊化或灰黑退化；与上一轮对照快照风格一致。

## 八、性能复验

- 配置：`project.godot:14` `run/max_fps=60` 在位。
- 空闲采样（探针 `xc_fps_probe.gd`，大世界静置 240 帧）：**samples=241，avg_fps=60.00，avg_frame_ms=16.666，p95_frame_ms=16.667，max_frame_ms=16.667**；日志 `docs/qa/logs/xc_fps.log`，0 ERROR。
- 结论：空闲帧时锁定 16.667ms，无超帧；帧率被 `max_fps=60` 上限约束。
- 未独立复现实现方上报的禁 vsync 世界 136.9fps / 战斗 119.8fps：只读运行时无法解除 `max_fps` 上限，`Viewport` 未暴露 `max_fps` 覆写；该项以实现方 QA 报告 `docs/qa/v13_rules_baseline.md` 为线索，本轮未做无上限基准，标注为未独立验证。

## 九、未验证 / 本轮未覆盖事项

1. 酿酒闭环（M3c）：酿酒台交互节点未接入，配方 / 材料 / 天数闭环未实测。
2. E1–E6 机制、GhostManager（M3b）：本轮未触发与实测。
3. 行当戏份、入戏、复苏度相关流程未走通。
4. Boss 绝对血量与规则锁高亮：仅见普通遭遇战，未打 Boss。
5. 土地庙消账仅在 headless 单测链路验证（`test_quest_flow.gd`），实机上香消账流程未走完整一遍。
6. 八区内容、成就 42 条达成、地图 M 界面未验证。
7. 客座 / 克制职业（拆戏人、熄炉人）数值与技能未实测。
8. 规则标注持久化（存档往返后标注保留）未在本轮探针中断言。
9. 世界 areas / npcs / notes 内容接入：启动期 3 条 WARNING（`area_01` 区域 / NPC / 纸条缺数据走默认配置），属已知 M5 内容缺口，非运行报错；对应内容填充未验证。
10. 无上限帧率基准、战斗复杂场景帧时未独立采样。

## 十、复跑命令留痕

```powershell
$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'
# Python 数据校验
python tools/validate_data.py
# GDScript 数据校验（headless）
& 'D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe' --headless --path <snap> --script res://tests/validate_data.gd
# 一键回归
pwsh -File tests/run_regression.ps1
# 实机探针（真实窗口）
& 'D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe' --rendering-driver opengl3 --path <snap> --script res://tests/xc/xc_recheck_probe.gd
# 空闲帧率探针
& 'D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe' --rendering-driver opengl3 --path <snap> --script res://tests/xc/xc_fps_probe.gd
```
