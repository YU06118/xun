# 《醺》v1.3 规则基线候选 · 独立只读交叉验证报告

> 验证方身份：独立交叉验证（非实现者，未参与实现过程）。
> 被验快照：`agents\o_000DhNERn1g\work\snapshots\xun_baseline_candidate`
> 原工程：`D:\文档\游戏文件\游戏骨架\xun`（分支 `feat/v1.3-rules-baseline`，实现 commit `2c87606`）
> 对照基准：任务书《醺》全量开发任务书（v1.3 立项版）、`docs/reference/立项版v1.3_全文.txt`、`docs/plan/migration_v13_inventory.md`、冻结参考库 `xun_v13\docs\qa\`、旧视觉基线 `docs\qa\screenshots_v3\`、实现方 QA `docs\qa\v13_rules_baseline.md`（仅作线索，结论以本次自测为准）。
> 验证日期：2026-12-21。执行环境：Windows，Godot `D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe` v4.8 stable，opengl3，1920×1080 真实窗口，NVIDIA RTX 3050 Laptop。
> 约束遵守：只读快照业务文件；探针/报告写入快照 `tests/xc\` 与 `docs\qa\`；未改原工程、`xun_v13`、`docs/reference`、`docs/plan`、`_crop`、游戏计划书；未执行 git 写命令；未调用 send_message。

## 0. 总体结论

**有条件通过。**

核心可玩循环（菜单 → 世界移动/交互 → 对话 → 饮酒 → 遭遇战 → 胜利结算 → 面板五页签 → 暂停存读档 → 旧档拒绝）在真实窗口跑通；数据校验与回归全绿；画面无缺贴图、无文字叠压、无灰黑控件退化、文字清晰；空闲锁 60fps 达标。

但存在 **3 个 P1**（任务接取链路断线、快捷栏饮酒不落报应暗记、报应信号处理器参数个数不匹配），均影响规则簿/任务系统的主流程边界与门禁闭合，**合入 M1/M2/M3a 门禁前必须修**。未发现 P0：主循环未被打断、无坏档、回归 0 SCRIPT ERROR、无视觉降级成色块。

---

## 1. 环境与方法

- 每步执行前重置：`$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'`。
- 快照初始无 `.godot` 缓存，首次 headless 跑数据校验时 `game_state.gd` 解析报 RealmSystem/StatsSystem 类型找不到；用 `--editor --headless --quit --path <快照>` 重建缓存后复跑干净。缓存重建属登记项，未改业务文件。
- 独立探针目录：`tests/xc\`（`xc_probe.gd` 主流程、`diag_rule.gd` 规则入账、`diag_flow.gd` 快捷栏饮酒、`diag_pause.gd` 暂停树/帧、`diag_dialogue.gd` 对话帧、`perf_probe.gd` 性能、`inspect_vsync.gd` API 探查）。
- 实机走真实 `Input.parse_input_event` 键鼠，非 headless；截图落 `docs\qa\screenshots_xc_baseline\`，日志落 `docs\qa\logs\`。

## 2. 回归与数据校验（本次独立复跑，非抄实现方）

| 脚本 | 命令 | RESULT | SCRIPT ERROR |
|---|---|---|---|
| `tools/validate_data.py` | `python tools/validate_data.py` | **pass=72 fail=0** | 0 |
| `tests/validate_data.gd` | `--headless --script res://tests/validate_data.gd` | **pass=23 fail=0** | 0 |
| `tests/run_regression.ps1` | `pwsh -File tests/run_regression.ps1` | **pass=218 fail=0 script_error=0** | 0 |

回归逐脚本：

| 文件 | pass | fail | script_err |
|---|---|---|---|
| `test_battle_exp.gd` | 28 | 0 | 0 |
| `test_intox_stats.gd` | 36 | 0 | 0 |
| `test_rule_book.gd` | 34 | 0 | 0 |
| `test_save_load.gd` | 32 | 0 | 0 |
| `test_state_core.gd` | 23 | 0 | 0 |
| `test_wine_effects.gd` | 42 | 0 | 0 |
| `validate_data.gd` | 23 | 0 | 0 |

合计 195 条测试断言 + 23 条数据校验。

断言真实性抽查：
- `tests/test_save_load.gd`：`_check(desc, 条件布尔)` 真实比较，覆盖槽位往返字段一致、空槽/坏档/空文件/旧 v1.10 档拒绝、版本号识别、非法槽位、旧字符串接口、GameState 容错读取；非空断言、非计数空跑。
- `tests/test_wine_effects.gd`：覆盖十种酒 effect_type、回复/临时 buff/灼烧待触发与消耗/解毒/冷却倍率/特攻标签/清醉、上品 ×1.10、酒引登记、buff 到期、快照往返、未知酒拒绝。

## 3. 数据独立复核

以快照 `data\` 现状为准（行数 = CSV 数据行，不含表头）：

| 表 | 行数 | 复核结论 |
|---|---|---|
| `rules/rules.csv` | 41 | 列 `rule_id,chapter,text,truth_type,source,trigger_event,trigger_cond,delay_sec,penalty_id,break_hint,hidden_clause,boss_rule_lock,probe_scene,narrative_role,enforceable`；truth_type 分布 true 28 / half 8 / rewritten 3 / fake 2；隐藏条文 8 条（`G.1-H`…`G.8-H`），伪造规则 1 条（`G.5-F`）；rule_id 无重复，关键值无空。 |
| `numbers/wines.csv` | 10 | ID：`zhuojiu / qingmeiniang / gaoliangshao / shaodaozi / zhuyeqing / nverhong / zuixianniang / leiyinjiu / huangquanniang / wangchuanlao`；effect_type 覆盖 heal_pct / mp_pct / atk_pct_temp / burn_next_attack / dodge_temp / heal_pct_cleanse / cd_reduce_temp / thunder_temp / ghost_bonus_temp / clear_intox_full；酒名与 v1.3 全文酒目一致；id 无重复。 |
| `numbers/realms.csv` | 7 | 一酌 / 两盏 / 三巡 / 五斗 / 七醉 / 九问 / 开天门；HP/攻/防区间与表 47 口径一致。 |
| `generated/realm_levels.csv` | 60 | 60 级境界表就位。 |
| `numbers/skills.csv` | 88 | 4 基础派各 14（10 主动 + 4 大招）= 56；4 客座/隐藏各 8（6 主动 + 2 大招）= 32；mult 无空值；skill id 无重复。 |
| `numbers/monsters.csv` | 40 | 无重复 id，列名 v13 口径（`id/region/elite/hp/atk/def` 等）。 |
| `numbers/bosses.csv` | 10 | main 8 + trial 2（`shi_mian_zhe` / `shi_huo_zhe`）；阶段阈值 E3 100/65/30、E4 100/70/35。 |
| `numbers/talents.csv` | 10 | 就位。 |
| `story/quests.csv` | 3 | id：`q1_main / q2_side / q3_side`；表头 `id,chapter,title,giver,objective,steps,reward,next_id,desc`。 |
| `numbers/loot.csv` | 29 | 就位。 |
| `localization/zh_CN.csv` | 84 | 就位，无空文案。 |

legacy 归档：`data/legacy/` 下 6 表（achievements 42 / areas / dialogues / notes / npcs / penalties）保留完整，不入运行期直读；与原工程逐字节一致（实现方登记，本次抽查列结构完整）。`.csv.import` 共 30 个，全部 `importer="keep"`。

启动期 3 条 WARNING（`areas/npcs/notes` 表缺 area_01 走默认配置），属已知 M5 内容缺口，非报错。

## 4. 旧 v1.10 残留检索

全库脚本检索 `sanity / 失魂灰屏 / 夜渡 / 留影 / 影差 / 借影 / 醺客 / haunt / P1_haunt / wine_crude / hero[ / hero.get / SOUL`：

**运行期已清除的旧口径**
- 无 `P1_haunt`；`rules.csv` 惩罚 id 为新 `P1_hunpo`。
- `RuleManager.has_active_penalty()` 恒 false、`get_damage_taken_multiplier()` 恒 1.0（v13 口径不再叠受伤倍率）。
- `atmosphere.gd` 的 soul/shader 通道：`_target_soul()` 仅在 `_raw_soul_loss` 为真时取值，而 `_raw_soul_loss` 来自恒 false 的 `has_active_penalty()`，旧失魂灰屏通道不实际触发，属闲置死通道。
- GameState 无旧 `hero` 字典镜像；表现层 `hero[` / `hero.get(` 引用 0 处。

**遗留垫片与注释（不触发主流程，登记待清）**
- `rule_manager.gd:15-16` 旧兼容信号 `retribution_triggered(rule_id)` / `retribution_cleared()`；旧接口 `enter_domain / leave_domain / get_rule_row / clear_retribution_at_shrine`。
- `system_panel.gd:549` 守卫式读 `unlocked_abilities`（返回 null，能力槽为空）。
- `atmosphere.gd:208` 快照键名 `raw_intoxication`；`player.gd:439` 注释「失魂 1.2」；`hud.gd` 失魂角标兜底文案。
- `tools/validate_data.gd` 为旧 v1.10 schema 校验器（旧列 `monster_id/area_id/kind/level/attack`、旧酒 `wine_crude`、旧列 `intox_add`），直接跑出 122 条 ERR、0 SCRIPT ERROR；**未被 `run_regression.ps1` 调用**（回归入口是 `tests/validate_data.gd`）。
- `tests/legacy/` 13 个旧耦合测试已归档；顶层 `capture_m3_02_interrupt.gd / capture_m3_02_slots.gd / capture_m3_03_filter.gd / qa_smoke.gd / run_smoke.gd / verify_acceptance.gd` 仍引用旧 `wine_crude / dead_drunk / hero.get` / 旧魂体断言，未纳入回归，待按新状态适配后再启用。
- 客座职业数据文案残留「清明」：`classes.csv` / `skills.csv`；E1/E2 模块 deferred，措辞待后续按设定稿核。

## 5. 实机验证摘要（真实窗口，真实输入）

探针 `tests/xc/xc_probe.gd`，汇总 **XC RESULT pass=15 fail=0**，0 SCRIPT ERROR。分步读数（日志 `docs\qa\logs\xc_probe.log`）：

| 步骤 | 实测读数 |
|---|---|
| 主菜单 | `state=0`，鼠标真实点击「新的微醺」进入世界。 |
| 世界移动 | `(700.0,1100.0) → (806.3,1130.0)`，D 键位移 >20px，移动通过。 |
| F 交互/对话 | 走近陈老栓按 F，`state=3`；对话框在 24 帧后完整渲染（说话人「陈老栓」、1/2、台词、自动/跳过按钮）。 |
| 饮酒 | 快捷键 1 饮浊酒，库存 `3 → 2`，醉意 `0.0 → 12.0`，档位 0 清醒。 |
| 遭遇战 | `state=2`，3×`m1_1`；左键普攻、Q 技能、空格闪避均真实触发并标记。 |
| 胜利结算 | 回到世界 `state=1`；`hp=4875/4875 mp=100/100 atk=195 def=62 spd=220 crit=5%`，等级 1→4，`exp=50`；`flags.kills=3 battle_won=1`。 |
| 系统面板 | `state=4`，五页签（属性/任务/成就/图鉴/规矩）逐个切换并截图。 |
| 暂停存读档 | 槽 0 写入 `hp=1800.0 mp=66.0 level=4 exp=50 marker=777`，读回字段全部一致；酿酒台入口 `found=false`（世界交互物 note/npc/shrine/wine/encounter，无 brew），归后续模块。 |
| 旧 v1.10 档 | 塞 `version=1` 信封，`load_version=1`，`load(2)` 返回空字典，未崩、未静默覆盖。 |

截图清单（`docs\qa\screenshots_xc_baseline\`，1920×1080）：

| 文件 | 看图核对结论 |
|---|---|
| `01_main_menu.png` | 标题「醺」、月夜酒壶、三按钮、键位提示清晰；无缺贴图/叠压/退化。 |
| `02_world_hud.png` | 进世界首帧时序瑕疵，与 01 近似；非游戏缺陷。 |
| `03_world_move.png` | 大世界 HUD：Lv.1 逐火者、气血 3000/3000、灵力 100/100、醉意条、四酒槽、陈老栓、灯笼/告示/房屋；正常。 |
| `04_dialogue.png` | 早期帧，对话框未合成；以 `11_diag_dialogue_24.png` 为准。 |
| `05_drink.png` | 饮酒后世界；HUD 醉意/槽位刷新滞后一帧（时序现象）；无缺贴图/叠压/退化。 |
| `06_battle.png` | 3 只田埂假人、酒坛、伤害数字、闪避弧光、饮浊酒 toast；正常。 |
| `07_battle_victory.png` | 战斗收尾过渡帧；等级刷新滞后；非缺陷。 |
| `08_panel_tab_0.png` | 属性境界：一酌 Lv.4 4875/4875、灵力 100/100、醉意 12 清醒、攻 195/防 62/速 220/暴击 5%/闪避 0%、可用属性点 25、浮生钱 0；无叠压/退化。 |
| `08_panel_tab_1.png` | 任务页：「暂无追踪任务 / 没有进行中的任务」（见 P1-① 证据）。 |
| `08_panel_tab_2.png` | 成就页：已达成 0/0、暂无成就数据（M5 缺口）。 |
| `08_panel_tab_3.png` | 图鉴页：怪物图鉴(40)，田埂假人/糟池藕鬼/借皮客/哭丧傀/稻草大王(精英)/雾竹妖等卡片；正常。 |
| `08_panel_tab_4.png` | 规矩页：41 条目录、R1-01/02/03 卡片与未验证/存疑/照做/已划掉标注按钮；正常。 |
| `09_pause.png` | 早期帧，暂停面板未合成；以 `12_diag_pause_30/42.png` 为准。 |
| `10_diag_pause.png` | 同早期帧，树遍历控件尺寸/visible 正常但未绘制；后期帧复现正常。 |
| `11_diag_dialogue_12.png` | 对话早期过渡帧。 |
| `11_diag_dialogue_24.png` | 对话框完整渲染，正常。 |
| `12_diag_pause_30.png` | 暂停面板完整：压暗世界、继续游戏/回到标题/退出游戏、醉意滤镜 100%、5 槽存/读、第 1 章·Lv.1·0 文；正常。 |
| `12_diag_pause_42.png` | 暂停面板二次确认，正常。 |

与旧 `screenshots_v3` 风格对照：水墨/暗紫基调、字体、控件边框、HUD 布局延续旧视觉基线，未出现色块化或默认控件退化。

## 6. 性能

配置核对：`project.godot` `run/max_fps=60`，视口 1920×1080，stretch `canvas_items/expand`。

`tests/xc/perf_probe.gd` 实测（日志 `docs\qa\logs\xc_perf.txt`）：

| 段 | 配置 | 样本 | 平均帧时 | p95 | 最大帧时 | 平均 FPS |
|---|---|---|---|---|---|---|
| 大世界空闲 | vsync 开，max_fps=60 | 180 | 16.666 ms | 16.667 ms | 16.667 ms | 60.00 |

空闲样本 ≥120，p95 ≈16.67ms，锁 60fps 达标。

禁 vsync 不限帧 bench：本只读环境运行时未能解除 `max_fps=60` 上限——`Viewport` 未暴露 `max_fps` 覆写属性，`DisplayServer.window_set_vsync_mode(VSYNC_DISABLED)` 已调用但世界/战斗帧时仍锁 16.667ms，无法复现实现方 QA 所报世界 139.5fps / 战斗 120.1fps（`v13_rules_baseline.md` §8.3）。该项本次未独立复现，列为存疑（见 §8）。世界/战斗在 60 帧上限内帧时稳定，无掉帧。

## 7. 问题清单

### P0（阻断）

无。主循环可玩、无坏档、回归 0 SCRIPT ERROR、无视觉降级成色块。

### P1（影响主流程边界 / 门禁缺口，合入前必修）

**P1-① 任务接取 id 不匹配，任务链路断线**
- 证据：`scripts/main.gd:18-19` 常量 `FIRST_QUEST_ID="q1_01"`、`SECOND_QUEST_ID="q1_02"`；而 `data/story/quests.csv` 实际 id 为 `q1_main / q2_side / q3_side`。`scripts/autoload/quest_manager.gd:31-40` `start_quest(id)` → `_row(id)` 按 `id` 列查表（`quest_manager.gd:165-169`），未命中返回 false。
- 实测：进世界后 `QUEST active=0 all=0`；面板任务页「暂无追踪任务 / 没有进行中的任务」（`08_panel_tab_1.png`）。`_accept_second_quest`（`main.gd:527-529`）同样接不到。
- 旁证：`main.gd:519` 完成回调 `DataTables.get_row("quests", quest_id, "quest_id")` 按 `quest_id` 列查，CSV 表头列为 `id`，查不到行，标题回落为 id。
- 影响：M2 门禁「一条任务接到完成全跑通」不闭合；回归套件无任务流测试覆盖（活跃测试：battle_exp / intox_stats / rule_book / save_load / state_core / wine_effects）。实现方 QA §8.2 将其归为「任务数据未接」，实测数据在位、是接线 id 错配。
- 处置建议：把 `main.gd:18-19` 常量改为 CSV 实际 id（或由 QuestManager 从表读取首任务），并修正 `main.gd:519` 查列名；补一条任务接取→推进→完成的回归断言。

**P1-② 快捷栏饮酒不落报应暗记（主路径漏报违规）**
- 证据：世界酒池信号路径 `main.gd:261-292` `_on_drink_wine_requested` 在 `main.gd:288` 调 `RuleManager.report_violation(WINE_VIOLATION_RULE)`；快捷栏结算路径 `main.gd:438-458` `_settle_slot_drink` 未调 `report_violation`。
- 实测：`diag_flow.gd` 快捷键 1 饮酒后 `FLOW collected=0 marks=[]`，`flags.rules={}`；对照 `diag_rule.gd` 直调 `report_violation("R1-03")` 可正常 `collected=1 marks=1`（暗记 `R1-03 / P1_hunpo / due 180.0`）。
- 影响：R1-03「别喝别吃村里的东西」的报应暗记只在酒池路径入账，主玩法快捷栏饮酒完全跳过规则簿，规则怪谈核心反馈断链。
- 处置建议：两条饮酒路径统一收口到同一违规入账逻辑（或 `_settle_slot_drink` 补 `report_violation`）。

**P1-③ 报应信号处理器参数个数不匹配，可达路径上报 SCRIPT ERROR**
- 证据：`rule_manager.gd:15` `signal retribution_triggered(rule_id: String)`（1 参）、`rule_manager.gd:16` `signal retribution_cleared()`（0 参）；`main.gd:532` `_on_retribution_triggered(_penalty_id: String, text: String)`（要 2 参）、`main.gd:538` `_on_retribution_cleared(_reason: String)`（要 1 参）。
- 实测：`diag_rule.gd` 直调 `report_violation("R1-03")` 复现：
  > `ERROR: Error calling from signal 'retribution_triggered' to callable: 'Node(main.gd)::_on_retribution_triggered': Method expected 2 argument(s), but called with 1.`
  > 抛出点 `rule_manager.gd:437`，回栈 `diag_rule.gd:19`。
- 影响：暗记本身入账成功（`marks=1`），但信号回调体被跳过，报应系统提示/HUD 红边不刷新；消账信号同理。该路径在违规入账、土地庙消账时可达。
- 处置建议：对齐信号与处理器参数（信号补 `text` 参 / 清除信号处理器去掉形参），或把表现层改连 v13 信号 `mark_added / penalty_burst / marks_cleared`（`rule_manager.gd:10-12`）。

**P1-④ 战斗结算提示经验与状态经验口径不一致（证据不足，待核）**
- 证据：`main.gd:490-493` toast 直接用 `result.exp`；`09_pause.png` 系统行「战斗胜利：经验 +450，浮生钱 +0」，而探针日志状态 `exp=50`。
- 影响：提示文案与入池经验口径差 9 倍；不确定是否等级/境界折算所致，现有测试 `test_battle_exp` 覆盖遭遇战经验合计与入池，但未核对提示文案一致性。列 P1 待核：若属折算则降 P2，若属漏算则升 P0。

### P2（表现细节 / 文档口径 / 遗留登记）

- **P2-①** `tools/validate_data.gd` 旧 v1.10 schema 残留：122 条 ERR（旧列名/旧酒 `wine_crude`/旧列 `intox_add`），未接入回归；建议删除或按 v13 schema 重写，避免误用。
- **P2-②** 客座职业文案残留「清明」（`classes.csv` / `skills.csv`）；E1/E2 deferred，待按设定稿核。
- **P2-③** 旧垫片/注释遗留：`rule_manager.gd` 旧兼容信号与方法、`game_state` 槽位垫片、`system_panel.gd:339` 注释旧信号名、`atmosphere.gd:208` 键名 `raw_intoxication`、`player.gd:439` 注释「失魂 1.2」、`hud.gd` 失魂角标兜底文案；运行期不触发，随对应 v13 层落地后清。
- **P2-④** 规矩页口径文案：标题「已收录 41 条」，实测 `collected=0`（目录全量列出）；「已收录」措辞易误导，建议区分「规则总数」与「已收录」。
- **P2-⑤** 视口/基线数值口径：`project.godot` 视口 1920×1080；任务书表述为 640×360 逻辑视口 / 1920×1080 窗口；可用属性点 25、浮生钱 0、初始攻 120/防 40/速 220 沿用旧 Demo，待 M4/E 模块核。
- **P2-⑥** 未纳入回归的旧冒烟脚本（`capture_m3_02_* / capture_m3_03_* / qa_smoke / run_smoke / verify_acceptance`）仍含已删垫片旧写法，待适配后再启用。
- **P2-⑦** 探针时序观察：`02/04/05/09/10` 早期帧 HUD/对话/暂停面板未合成；非游戏缺陷，后期帧（`11_24`、`12_30/42`）渲染正常。探针截图时序建议留足 30 帧再采集。

## 8. 未验证事项

- **酿酒闭环（M3c）**：世界无酿酒台交互节点；`brewing_recipes / brewing_config` 数据就位，配方/材料/天数/加热玩法未通。
- **E1–E6 机制、GhostManager（M3b）、行当戏份/入戏/复苏度**：本切片未实装。
- **Boss 绝对血量、规则锁高亮、土地庙消账实测、八区内容、成就 42 条、地图 M**：未在本基线验证。
- **客座/克制职业数值**：沿用旧 Demo，E 模块按设定稿核。
- **规则标注持久化**：规矩页标注当前守卫跳过，未写回规则簿。
- **禁 vsync 不限帧 bench**：只读环境未能解除 `max_fps=60` 上限，实现方所报 139.5/120.1 fps 本次未独立复现；如需压测余量，需在可写工程配置下调高/关闭 max_fps 后再跑。
- **areas/npcs/notes/dialogues 世界内容**：旧表归档 legacy，世界走默认布局；v13 故事/NPC/纸条内容未接入。

## 9. 后续模块遗留（不算本基线缺陷）

- 对话/NPC/纸条/任务目标/掉落/商店/酒槽玩法仍是旧骨架；`loot_id/shop` 未接入战斗奖励；浮生钱存 `flags.money`，未接商店/结算展示。
- 角色档案姓名/性别/出身/流派 v13 无字段，面板固定「逐火者」，其余「—」，待角色创建模块（M4-2/E）。
- 报应是否涨格留 M5 拍板；Boss 血量按区域默认，待 v13 数值表补。

## 10. 附：复跑命令

```powershell
$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'
$G = 'D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe'
Set-Location '<快照根>'

python tools/validate_data.py
& $G --headless --path . --script res://tests/validate_data.gd
pwsh -File tests/run_regression.ps1
& $G --rendering-driver opengl3 --path . --script res://tests/xc/xc_probe.gd
& $G --rendering-driver opengl3 --path . --script res://tests/xc/perf_probe.gd
```
