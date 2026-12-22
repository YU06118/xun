# 第一章 P1（CH1-07～12）修复与核验记录

> 日期：2026-12-23 ｜ 分支：`feat/hd-pixel-art`（基线 `9341fba`，未 push，云主机 Linux 完成）
> 说明：原始审查清单全文在哲本机（已关机），本轮按交接备忘 + 代码 + 第一轮旧草稿完成，结论以代码与测试为准。

## 一、结论

- CH1-07～12 六项全部改完，分成 4 个独立分支并行实现后依次合入 `feat/hd-pixel-art`：
  `feat/ch1-p1-a`（CH1-07/11）、`feat/ch1-p1-b`（CH1-08/09）、`feat/ch1-p1-c`（CH1-10）、`feat/ch1-p1-d`（CH1-12）。
- 合并后 Godot headless 加载检查 0 SCRIPT ERROR；全量回归（62 个脚本 = 原 58 + 新增 4）：**pass=4780 fail=0 script_error=0**（基线 9341fba 为 4584/0/0）。
- `tools/validate_data.py`：**pass=180 fail=0**（基线 177）；`tools/check_localization.py`：**pass=1764 fail=0**。
- 未在真机窗口环境核验观感与交互位置，留待 Windows 本机验收。

## 二、逐项改动

| 项 | 级别 | 改了什么 | 关键文件 | 测试证据 |
|---|---|---|---|---|
| CH1-07 阿寿捉迷藏 | P1 | `q2_side.step_events` 由 `talk_npc;explore_mark;explore_mark;explore_mark` 改为 `talk_npc;ashou_hide_1;ashou_hide_2;ashou_well`；接取并完成首句对话后，第 1 步在晒谷场（2140,1400）、第 2 步在祠堂后（1350,250）出现躲藏点「阿寿」名牌 + F 交互，校验步与点位一致才上报专用事件；第 3 步转入老井；`explore_mark` 不再误推进。计数记 `flags["ashou_hide_count"]` | `data/story/quests.csv`、`scripts/world/world_area.gd` | `test_ch1_p1_ashou_well.gd` 36/0 |
| CH1-11 老井接枯井线 | P1 | `_interact_well()` 按 q2_side 状态分流：未接取/进行中其他步保留原两段氛围文案；step==3 播阿寿带到枯井边、井壁暗缝即隐藏洞府入口台词，上报 `ashou_well` 完成 q2_side，置 `flags["ashou_well_entrance_shown"]=true` 并给系统提示；已完成台词指出井壁暗缝；hint 三态切换 | `scripts/world/world_area.gd` | `test_ch1_p1_ashou_well.gd` |
| CH1-08 白五找酒/隐藏物可拾取 | P1 | `q3_side` 第 2 步事件改 `baiwu_find_wine`；隐藏物在「醉意档可见 且 未领取」时注册 hidden 交互点，已领取不再出名牌/交互点；`hidden_wine_01`（井边藏酒，reveal_level=2）交互上报 `baiwu_find_wine` 推进第 2 步，其余给查看氛围台词；领取记 `flags["hidden_claimed"]`；`GameState.is_hidden_visible` 修正为按对象 `reveal_level` 判档；实体层为隐藏物/酒篓补贴图表现 | `scripts/world/world_area.gd`、`scripts/autoload/game_state.gd`、`data/story/quests.csv` | `test_ch1_p1_baiwu_sidequests.gd` 44/0 |
| CH1-09 第一章 3 条支线接取入口 | P1 | `npcs.csv` 给老周填 `sq1_01`、青阳子填 `sq1_02`；`_interact_npc` 改为未接取且未完成才 accept，再上报 `talk_npc`（首句对话即完成第 0 步）；`sq1_01` 第 2 步改 `laozhou_basket`，新增晒谷场东南酒篓交互点（1230,1190），拾取记 `flags["pickup_claimed"]`；`sq1_02` 沿用 read_note 读两张纸条；`sq1_03` 不删行，`QuestManager.QUEST_ALIAS` 把 `sq1_03` 重定向到 `q3_side`，不双开；`_on_quest_completed` 标题回退查 sidequests 表 | `data/story/npcs.csv`、`data/story/sidequests.csv`、`scripts/autoload/quest_manager.gd`、`scripts/main.gd`、`scripts/world/world_area.gd`、`tools/validate_data.py`、`tests/test_m5_content.gd` | `test_ch1_p1_baiwu_sidequests.gd` |
| CH1-10 NPC 台词随任务状态 | P1 | 新增 `data/story/npc_state_lines.csv`（16 行，表头 `npc_id,quest_id,state,step,speaker,lines`），覆盖陈老栓/q1_main、阿寿/q2_side、白五/q3_side 的 unstarted / active 精确步 / active(-1) 通配 / completed；`_resolve_npc_lines` 按 QuestManager 状态解析，缺表缺行回落原 dialogues 台词；接取加 active/completed 去重；validate_data.py / validate_data.gd 登记新表契约 | `data/story/npc_state_lines.csv`、`scripts/world/world_area.gd`、`tools/validate_data.py`、`tests/validate_data.gd` | `test_ch1_p1_npc_lines.gd` 41/0；`validate_data.gd` 106/0 |
| CH1-12 ch01 正文/节点/收尾演出 | P1 | 解析 `texts/ch01.md` 的 `## 小节` 映射到 story_nodes 的 ch01-n1～n5：新档进村播 n1（首卡题记）+ n2；world 翻夜发新信号 `chapter_night_bell` → n3；首次池酒违规 → n4；`story_system.chapter_completed("ch01")`（封坛后）→ n5 收尾；已播节点记 `flags["ch1_played_nodes"]`，读档不重播、同节点只播一次、队列顺序播；用 `advance_node` 同步节点位置；headless 只记状态与节点推进不切 State 不阻塞，非 headless 播片结束恢复 State.WORLD / world_active / 氛围 / HUD | `scripts/main.gd`、`scripts/world/world_area.gd` | `test_ch1_p1_ch01_story.gd` 73/0 |

## 三、提交记录（`feat/hd-pixel-art`）

| 提交 | 说明 |
|---|---|
| `1005328`（feat/ch1-p1-d） | fix(ch1): CH1-12 接入 ch01 剧情正文节点与封坛收尾演出 |
| `2469420`（feat/ch1-p1-b） | fix(ch1): CH1-08 隐藏物可交互领取与白五找酒链路；CH1-09 支线接取入口、酒篓拾取与 sq1_03 别名重定向 |
| `2f7d277`（feat/ch1-p1-a） | fix(ch1): CH1-07/11 阿寿捉迷藏专用事件接入与枯井洞府入口 |
| `82a330f`（feat/ch1-p1-c） | fix(ch1): CH1-10 NPC 台词随任务状态变化并接取去重 |
| `5cc0fd0` | merge(ch1): CH1-12 |
| `eca62ac` | merge(ch1): CH1-08/09 |
| `7d93c1b` | merge(ch1): CH1-07/11（手工合并 quests.csv 与 world_area.gd 三处冲突） |
| `71226d2` | merge(ch1): CH1-10（手工合并 world_area.gd 一处冲突） |
| `e704819` | fix(ch1): 校验白名单补齐 q2_side 捉迷藏专用事件 |
| 本次 docs 提交 | docs(qa): 记录第一章 P1 CH1-07～12 修复与核验结果 |

## 四、遗留风险

1. **未真机验收**：云主机 headless 无画面，躲藏点名单位置（晒谷场 2140,1400 / 祠堂后 1350,250）、酒篓位置（1230,1190）与酒坛补贴图是否遮挡需 Windows 本机走一遍。
2. **演出只在非 headless 可见**：n1～n5 正文翻页、封坛收尾播片、翻夜/池酒触发的排队与跳过，需真机确认手感。
3. **n4 触发面**：只挂在酒池信号 `_on_drink_wine_requested`，快捷栏槽位饮酒路径不触发（按清单指定触发点实现）。
4. **翻夜信号**沿用既有 `_update_chapter1_clock` 门槛（依赖 q1_main 激活），任务未接时行为与基线一致。
5. **sq1_03 不物理删行**，运行时靠别名重定向到 q3_side；任务面板/存档里只出现规范 id `q3_side`。
6. **隐藏物可见性口径修正**（`is_hidden_visible` 改按 reveal_level）改变了基线中「大醉对 level2 隐藏物也可见」的旧行为，属 CH1-08 必要修正，`test_intox_stats.gd` 与全量回归均绿。
7. 云主机全量回归已全绿；Windows 本机回归脚本 `tests/run_regression.ps1` 仍写死本机 Godot 路径，未改。