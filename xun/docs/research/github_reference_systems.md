# GitHub 参考系统调研：规则 / 叙事 / 数据驱动（只读）

> **历史/状态横幅（2026-12-22 加）**：2026-12-20 只读调研快照（stars/协议为当日数值），依据的契约/计划书 v1.1 已被 v1.15 取代。仅借鉴思路、未复制代码的结论仍成立；「工程不含第三方」的延伸结论已作废，现行第三方登记见 `../audio/licenses.md` 与 `license_audit.md` 更正注记。正文保留原文，不回改。
> 调研日期：2026-12-20。范围：Godot 4 的对话、任务、CSV/JSON 数据表、规则引擎、HUD/UI 主题、规则驱动调查类游戏。
> 原则：**只借鉴设计思路与实现模式，不复制代码、不引入插件、不装任何东西**。所有建议都以 `docs/architecture/contracts.md`（下称"契约"）与《醺·游戏计划书》v1.1 为准。
> 数据快照：stars、协议、push 时间取自 GitHub REST API（`/repos/{owner}/{repo}`）与仓库 README，均为调研当日数值，会随时间变化。许可汇总见同目录 `license_audit.md`。

## 0. 检索方式与受限说明（如实记录）

- 本环境 `agent-reach` 不在 PATH；其可执行文件实际位于 `C:\Users\TDavid\.local\bin\agent-reach.exe`，直接调用后：`github search` 走本地 `gh`（已登录账号 token 失效 401）→ 返回 `RATE_LIMITED`；随后 `github read` 也被渠道暂停（要求等待约 1 小时）。按 agent-reach skill 规则未换账号、未重试登录。
- 按 skill 的"Reach 不可用可兜底"条款，改用 GitHub 只读 REST API v3（`search/repositories`、`repos/{owner}/{repo}`、`contents`、`git/trees`）与 `README` 原文。匿名配额（60 次/小时/IP）中途耗尽，个别文件未取到全文，已在下文标注"仅树/README"。
- 未克隆任何仓库、未下载 zip、未安装插件、未向 `xun/` 写入任何第三方文件。本步骤对工程的写入仅限 `docs/research/` 下两份调研文档。
- 同批另一条调研（动作玩法/存档/相机）已产出 `docs/research/github_reference_code.md`；本文不重复其仓库清单，许可结论由 `license_audit.md` 汇总。

## 1. 结论速览

| 主题 | 首选参考 | 可直接吸收的做法（重写，不抄代码） | 对《醺》的落点 |
| --- | --- | --- | --- |
| 规则判定引擎 | `rvbatt/rule-based-godot` | `if(条件) → then(动作)` 的数据化规则结构；条件用 AND/OR/NOT 组合原子条件；求值时机分"每帧/定时/显式调用"；命中后由仲裁器只选一条生效 | `RuleManager` 保持现有显式 `report_violation()` 入口，用 `rules.csv` 的 `trigger_event` + `trigger_cond` 约定判定器，M1 先做 M1 四条，不引入插件 |
| 延迟惩罚 / 报应 | `rvbatt/rule-based-godot`（仲裁 + 显式迭代）+ 计划书 3.5.5 | 违规只"记暗记"不改血量；单暗记槽、重复违规压缩剩余时间；状态机 `idle → marked → triggered → cleared` | 现有 `RuleManager` 已实现单槽/30 秒压缩/升档/土地庙清账；建议补 `trigger_event` 语义约定与爆发后的 `penalty_id → effect_text` 读取 |
| 任务系统 | `shomykohai/quest-system`、`ClarkWain/godot-arpg-kit` | "可用 / 进行中 / 已完成"三池状态机；同一任务不可重复接取；`start/update/complete` 生命周期钩子；事件总线按事件名解耦（击杀、对话、物品、到达）；任务目标计数与"目标完成才可交付" | 现有 `QuestManager` 已是事件名驱动 + 目标计数；可借"三池"思路补 `available/completed` 查询，以及"全部目标达成自动完成"与奖励发放的幂等保护（契约已定，M1 不改接口） |
| 对话系统 | `nathanhoad/godot_dialogue_manager`、`godothub/konado`、`ephread/inkgd` | 对话节点带 `id / next_id / responses[]`；条件与变量修改作为文本内指令；逐字显示、选项、历史、自动播放、已读跳过；CSV/表格导出的本地化流程 | 契约的 `dialogues.csv`（`dialogue_id,speaker,lines,next_id`）已是"线性对话 + 跳转"模型；`DialogueBox` 的逐字显示/推进/选项接口可直接按 DM 的"行对象 + 下一行"思路实现，不引入插件 |
| CSV/JSON 数据表 | `timothyqiu/godot-csv-data-importer`、`LiGameAcademy/GDDataForge`、`ClarkWain/godot-arpg-kit` | 表头→字典、数值/布尔类型自动识别、约定配置项（分隔符/表头/空行）、加载失败降级、缓存与热重载、数据模型/表结构分离 | 现有 `DataTables` 已做表头解析、BOM/注释行/引号转义、索引文件；可补"空单元格默认值"与缺表告警的规范化，不建议引入导入插件（会改写导入管线） |
| HUD / 中文水墨 UI | `yaotao3000/godot-4-rpg-hud-theme-free`、`Inspiaaa/ThemeGen` | 用 `Theme` + `theme_type_variation`（如 `Health`/`Guard`）区分血条/护盾等同类控件；程序化生成配色与样式（颜色常量、语义色、样式继承/合并）；`ProgressBar` 直接绑定数值 | 现有 `scripts/ui/ui_theme.gd` 已是程序化主题，建议对齐其"语义色常量 + type variation 复用"做法；水墨质感用 `_draw()`/自定义 StyleBox，不引入外部素材 |
| 规则驱动调查/恐怖游戏 | 见 §2 补充检索结果 | 小体量项目多为"线索收集 + 推理板 + 日记/归档 UI"，可借"证据条目结构、状态标记、可回看日志"，不取具体文案/美术 | 对应《醺》的规则簿：卡片 = 原文 + 出处 + 旁证 + 标注 + 触发记录，与计划书 3.5.4 一致，无需另起炉灶 |

**一句话**：没有任何一个仓库值得整包引入；`QuestManager` / `RuleManager` / `DataTables` / `DialogueBox` 的现有契约已经覆盖 M1 需求，下面给出可落地的字段约定与实现细节建议，全部要求按契约重写。

## 2. 仓库清单（只读快照）

### 2.1 主题参考仓库（本文重点）

| 仓库 | URL | Stars | 最近 push | 协议 | 引擎/语言 | 可借鉴点 |
| --- | --- | --- | --- | --- | --- | --- |
| nathanhoad/godot_dialogue_manager | https://github.com/nathanhoad/godot_dialogue_manager | 4057 | 2026-12-19 | MIT | Godot 4.6+，GDScript | 无状态分支对话运行时：行对象、跳转、选项、条件/变量修改、标签、导出 CSV 翻译 |
| shomykohai/quest-system | https://github.com/shomykohai/quest-system | 484 | 2026-12-03 | MIT | Godot 4.4+，GDScript | 任务三池 + Resource 化任务 + 自定义任务子类 + 序列化 + 单元测试 |
| ClarkWain/godot-arpg-kit | https://github.com/ClarkWain/godot-arpg-kit | 25 | 2026-10-10 | MIT | Godot 4.5+，纯 GDScript | 组件化 ARPG 系统：任务事件总线、计数/状态目标、伤害计算、状态效果、大量测试 |
| timothyqiu/godot-csv-data-importer | https://github.com/timothyqiu/godot-csv-data-importer | 129 | 2026-06-22 | MIT | Godot 4 编辑器导入插件 | CSV/TSV 导入选项：分隔符、表头、数字/布尔自动识别 |
| LiGameAcademy/GDDataForge | https://github.com/LiGameAcademy/GDDataForge | 33 | 2026-10-08 | MIT | Godot 4.4，GDScript | 数据表类型/模型类型注册、CSV/JSON 加载器工厂、同步/异步加载、缓存 |
| rvbatt/rule-based-godot | https://github.com/rvbatt/rule-based-godot | 7 | 2024-03-01 | MIT | Godot 4.1+，GDScript | 规则系统框架：条件（AND/OR/NOT + 原子匹配）→ 动作；迭代时机；仲裁器；JSON 规则编辑 |
| Inspiaaa/ThemeGen | https://github.com/Inspiaaa/ThemeGen | 272 | 2026-05-02 | MIT | Godot 4.x，GDScript（编辑器脚本） | 代码生成 `Theme`：语义色、样式继承/合并/包含、变体主题、实时预览 |
| yaotao3000/godot-4-rpg-hud-theme-free | https://github.com/yaotao3000/godot-4-rpg-hud-theme-free | 0 | 2026-12-15 | MIT | Godot 4.6，GDScript | 可运行 HUD 示例：`sample.tres` 原生 Theme + `Health`/`Guard` 类型变体 + 纯几何占位图 + headless 验收脚本 |
| godothub/konado | https://github.com/godothub/konado | 150 | 2026-11-24 | MIT | Godot 4，GDScript | 对话 toolkit：脚本语言、编辑器集成、逐字音效、对话模板；体量 200MB+，仅作广度参考 |
| paulloz/godot-ink | https://github.com/paulloz/godot-ink | 798 | 2026-07-04 | MIT | Godot 4 **C#/.NET** | Ink 叙事语言集成；本项目标准版无 .NET，**不适用** |
| ephread/inkgd | https://github.com/ephread/inkgd | 402 | 2024-08-03 | MIT | Godot 4，纯 GDScript | Ink 的纯 GDScript 实现，可参考"叙事脚本 → 运行时"分层；不作为依赖（仅搜索结果快照，未取全文） |

### 2.2 规则驱动调查 / 恐怖 / 解谜（补充检索）

按 `godot investigation game`、`godot mystery game`、`godot horror game`、`godot rule based` 等关键词检索，Godot 4 的规则驱动调查类多为小体量个人项目，**未发现与《醺》"规则怪谈 + 延迟报应 + 规则簿"结构直接对应且许可宽松、维护活跃的仓库**。检索到的样本（如 `amy-ev/8-Bit-Forensics`、`vladoskolkoff/godot-detective-game`、`OtterKun/InvestigationGameGodot`、`itathiyoutchiha-jpg/TheHollowHouse` 等）多为 0–2 stars、无 LICENSE 或无正式发布，许可与质量均不足以作为代码参考；处置见 `license_audit.md`（列为"仅作观察，不借鉴代码"）。同批动作类调研已读过 `MagicMaze`（Godot 4.8 近战灰盒）等，其价值在战斗手感而非规则系统。

结论：规则怪谈这一块**以计划书 3.5 与附录 G 为唯一依据**，参考引擎只解决"条件 → 动作 + 延迟"的通用结构。

## 3. 分主题：可借鉴的设计与代码位置

> 代码位置均相对各仓库根目录；本次仅阅读 README 与少量文件正文（受匿名 API 配额限制，部分文件只确认了路径与大小）。

### 3.1 规则判定与延迟惩罚

**rvbatt/rule-based-godot**（MIT）
- 规则结构：`addons/rule_based_godot/resources/rule.gd`——`Rule` 由 `condition: AbstractMatch` + `actions: Array[AbstractAction]` 组成，可序列化为 `{"if": condition, "then": [actions]}`（`json_format()` / `to_json_repr()` / `build_from_repr()`）。
- 条件组合：`resources/matches/boolean/{AND_match,OR_match,NOT_match}.gd`；原子条件包括 `atomic/area_detection_match.gd`、`distance_match.gd`、`numeric_match.gd`、`string_match.gd`、`variables_match.gd`、`hierarchy_match.gd`。
- 动作：`resources/actions/{call_method_action,emit_signal_action,set_property_action}.gd`——动作只做三件事：调方法、发信号、改属性。
- 求值时机：`system/rule_based_system.gd` 的 `IterationUpdate { EVERY_FRAME, ON_TIMER, ON_CALL }`，`iterate()` 先取 `rule_list.satisfied_rules()`，再由 `arbiter` 只选一条触发（"同一时刻只生效一条"）；`arbiters/{first_applicable_arbiter,least_recently_used_arbiter}.gd`。
- 数据：`system/rule_db.gd` 按 JSON 构造匹配/动作；`rules_format_loader.gd` 载入规则列表。
- 可借鉴：**规则是纯数据（条件+动作），引擎只负责求值与仲裁**；"只选一条触发"天然适合《醺》的"同一时间只叠一层报应"。
- 不采纳：插件节点/Timer 驱动、编辑器 Inspector 工作流、《醺》不装插件、规则来自 CSV 而非 `.tres`。

**对《醺》`RuleManager` / `rules.csv` 的建议（不改契约字段）**
1. `trigger_event` 统一采用 snake_case 事件名，与 `QuestManager.report_event` 的事件名同风格，避免两套命名；建议枚举（按附录 G）：`enter_area`、`talk_npc`、`accept_follow`、`answer_name`、`open_door`、`drink`、`eat`、`pickup_red_rope`、`rest_tree`、`stay_at_place`、`look_statue`、`count_bell`、`say_real_name`、`board_boat`、`pickup_token`、`say_fear`、`stare_tail`、`cross_ridge`、`attack_self`、`look_back`、`swing_lamp`、`moon_rises` 等；M1 只需 `R1-01..R1-04` 用到的几个。
2. `trigger_cond` 用**扁平 JSON 字符串**（附录 G.9 允许 JSON 或表达式），建议 schema：
   `{"when":"moon_rises","within":15,"unless":"player.on_high_ground","level":1,"label":"未及时到高处"}`
   字段含义：`when` 触发事件（同 `trigger_event`）、`within` 判定窗口秒、`unless` 豁免条件、`level` 作用面（1 世界 / 2 战斗 / 3 对话）、`label` 给日志/调试看的人话。解析失败一律"不触发 + `push_warning`"，禁止崩溃。
3. 判定器分层（M1 简化，不新增接口）：
   - 事件层：世界/对话/战斗在动作发生时调用 `RuleManager.report_violation(rule_id)`（由调用方根据 `trigger_event` 选择规则，M1 硬编码映射 R1-01..R1-04 即可）；
   - 计时层：`RuleManager._process` 只做倒计时与爆发（已有）；
   - 表现层：订阅 `rule_violated / retribution_started / retribution_tick / retribution_triggered / retribution_cleared / rule_annotation_changed`（已有）。
4. 报应签名：`penalties.csv` 的列是 `penalty_id,area_id,name,effect_text,duration_sec`。当前 `RuleManager._trigger_retribution()` 发出的文本取 `penalty.get("name")`（见 `scripts/autoload/rule_manager.gd` 第 163–169 行），建议 lead 改为 `effect_text`（或 `name + "：" + effect_text`），否则 HUD 只能看到"失魂"二字而看不到"刷出借皮客与哭丧傀，持续 60 秒"的说明；`duration_sec` 可用于 HUD 红边持续时间和 M2 的惩罚生成。
5. 升档语义：现有实现重复违规把 `retribution["remaining"]` 压到 30 秒并 `level += 1`，但 `penalty_id` 不换；建议在 M2 由 `level >= 2` 时读取 `penalties.csv` 同区更强的一档或让世界多刷一组敌人，M1 保持现状即可（契约已写"升档"但未定义升什么，属已知留白）。
6. 规则簿旁证：`get_journal_entries()` 返回的 `clues` 是 `collected_rules[rule_id]["clues"]`（初始化为 `[]`，目前没有写入路径），而 CSV 的 `clues` 列（`；` 分隔）没有合并进去。建议 UI 或 lead 的兼容处理：当 `entry["clues"]` 为空时回退读 `entry["clues"]` 之前先看原始字段——注意合并时同名键会覆盖，推荐在 `get_journal_entries()` 中把 `clues` 列按 `；` 拆成数组写入 `entry["clues"]`；`sources` 同理已由 `collect_rule` 写入默认 `source` 列。这是世界/UI 展示"至少 2 条旁证线索"的前置条件。

### 3.2 任务系统

**shomykohai/quest-system**（MIT）
- 三池：`addons/quest_system/available_pool.gd`、`active_pool.gd`、`completed_pool.gd`，继承 `base_quest_pool.gd`（增删查、是否在池中）。
- 生命周期：`addons/quest_system/quest_resource.gd`——`Quest` 提供 `start(args) / update(args) / complete(args)` 钩子，各发 `started / updated / completed` 信号；`objective_completed` 未达成时 `complete_quest()` 拒绝完成（`require_objective_completed` 配置可关），见 `quest_manager.gd` 的 `start_quest/complete_quest/update_quest`。
- 可借鉴：任务状态迁移集中管理（不允许重复接取已完成任务）、"目标完成才可交付"、自定义任务通过继承扩展（不修改管理器）。
- 不采纳：Resource 化任务与编辑器资源文件；《醺》任务来自 `quests.csv`，由 `QuestManager.accept/report_event` 驱动。

**ClarkWain/godot-arpg-kit**（MIT）
- 任务事件总线：`scripts/quest/quest_event_bus.gd`——以信号声明领域事件：`enemy_killed(enemy_type, enemy_id, enemy_level)`、`item_collected/item_used/item_equipped`、`npc_talked(npc_id, dialogue_id)`、`object_interacted(object_id, interaction_type)`、到达位置等；`task_manager.gd` 订阅事件推进任务。
- 目标模型：`scripts/quest/objectives/{count_objective,state_objective,task_objective}.gd`；条件：`scripts/quest/conditions/{level_condition,task_condition}.gd`；奖励：`scripts/quest/rewards/{experience_reward,item_reward,task_reward}.gd`；任务实例：`task_instance.gd`；数据：`task_data.gd`。
- 测试组织：`tests/quest/` 下按框架/条件/目标/集成分文件，搭配 mock 对象。
- 可借鉴：**事件名 + 载荷参数**的约定（"enemy_killed 带 killed 数"）、计数目标与状态目标分离、奖励按类型拆分（经验/物品/任务）。
- 对《醺》`QuestManager` / `quests.csv` 的建议：
  1. 事件名沿用契约示例：`enemy_killed`、`rule_collected`、`wine_drunk`、`battle_won`、`talk_npc`、`reach_point`、`read_note`；新增事件先写入 `contracts.md` 第 2 节 `QuestManager` 列表，避免世界/对话/战斗各造一套名字。
  2. `q1_01` 的 `talk_npc→read_note→enemy_killed×3` 是**顺序目标还是并行计数器**要明确：现有 `report_event()` 对同一事件的多个目标会同时累加，若设计为"按顺序推进"需要额外门控；M1 的 q1_01 目标事件互不重复，天然满足"并行计数"，无需改代码。若 `talk_npc` 在纸条前发生，也仍能完成——这是允许的（计划书任务无时限、无顺序硬要求）。
  3. 奖励发放幂等：`_complete()` 里 `_grant_rewards` 只调一次、`active_quests.erase` 后再次 `report_event` 不会重复触发；`GameState.gain_exp` 内部若联动 `QuestManager` 需确保不递归，属 lead 集成时验证项。
  4. `chievements.csv` 与任务系统解耦：成就判定器后续可订阅同一事件总线（M1 不做）。

### 3.3 对话系统

**nathanhoad/godot_dialogue_manager**（MIT）
- 运行时：`addons/dialogue_manager/dialogue_manager.gd`（约 80KB，核心 API，含 `get_next_dialogue_line` 等；本次仅树，未取全文）；`dialogue_line.gd`（对话行：文本、speaker、id、下一行 id、responses、标签）；`dialogue_resource.gd`；`constants.gd`。
- 语法层：`compiler/`（`compilation.gd`、`compiler_regex.gd`、`expression_parser.gd` 等）——文本内指令支持变量、条件跳转、选项、标签。
- 编辑器集成：`components/`（`code_edit.gd`、`cue_list.gd` 等），`export_to_csv_dialog.py` 类导出能力（`export_to_csv_dialog.gd`）。
- 可借鉴：
  1. **行对象 + 游标**：每次只取"当前行"，推进 = 取 `next_id`，选项 = 取 `responses[i]`；`DialogueBox.show_dialogue(speaker, lines, on_finished)` / `show_choices(prompt, options, on_choice)` 可直接按此实现，避免维护复杂对话树。
  2. **条件/变量修改与显示分离**：`dialogues.csv` 是渲染数据，条件与副作用由系统层负责（如 NPC 是否已读过规则 → 换 `dialogue_id`）。
  3. **已读/跳过/历史**：运行时记录 `seen` 行集合即可支持"跳过已读"；历史仅需保留已显示行数组（计划书 11.3）。
  4. **CSV 导出翻译**：以后做三语时，把 `dialogues.csv` 的 `lines` 作为翻译键源，按 `dialogue_id + 行号` 生成翻译表。
- 不采纳：GDScript 侧插件、自定义 `.dialogue` 语法编辑器（M1 无编辑器，数据是 CSV）；`godot-ink` 需要 .NET，标准版不可用。
- **godothub/konado**（MIT）：`addons/konado/` 有对话编辑器、逐字音效等；README 显示偏向视觉小说；体量 200MB+、与编辑器强绑定，只作"逐字音效/模板"思路参考，鉴定为**不引入**。
- **对《醺》`Dialogues` 数据与 `DialogueBox` 的建议**：
  - `dialogues.csv` 的 `next_id` 留空表示结束；选项节点可后续扩展 `choices` 表（M1 不做）。菸劇台词统一 `speaker=菸劇`，世界读纸条时 `dialogue_requested` 用纸条标题做 `speaker` 亦可。
  - 逐字显示：用 `Label.visible_characters` 或 `visible_ratio` 按每秒字数推进，左键/空格/F 第一次按下"补全整句"，第二次按下"下一句"；此交互与 DM 的"推进/快进"习惯一致，便于测试。
  - 对话期间 `Main` 应禁用玩家输入并暂停世界逻辑；`DialogueBox` 本身不碰 `Input` 全局状态，避免与暂停菜单、面板抢输入。

### 3.4 CSV / JSON 数据表驱动

**timothyqiu/godot-csv-data-importer**（MIT）
- `addons/csv-data-importer/import_plugin.gd`：把 CSV/TSV 导入为自定义 Resource，导入选项含 **Delimiter / Headers / Detect Numbers / Force Float / Detect Booleans**；`README.md`、`README-zh_CN.md` 给出 `preload("res://example.csv").records` 的用法。
- 可借鉴：导入选项的语义化拆分（表头→Dictionary、数字/布尔自动识别）；"空值不转 0"与默认值策略需显式决定。**不采纳**为依赖：导入插件会接管 `.csv` 资源导入，与现有 `DataTables` 运行时解析冲突，且《醺》禁止加插件。

**LiGameAcademy/GDDataForge**（MIT）
- `source/data_manager.gd`：加载器工厂 `_data_loader_factory = {"csv": CsvLoader.new(), "json": JsonLoader.new()}`，`register_data_loader()` 可扩展格式；表类型/模型类型注册（`_table_types` / `_model_types`）；线程池异步加载，`load_data_table()` 有缓存复用（`table_type.is_loaded` 直接回调），信号 `load_completed / batch_load_completed`；`source/data_loader/csv_loader.gd`（3765B）、`json_loader.gd`（2517B）。
- 可借鉴：
  1. "表名 → 加载器"的可扩展注册思路（《醺》M1 只需 CSV，`index.json` 已承担"表名 → 路径"的注册）；
  2. **加载结果缓存**（`DataTables` 已缓存 `_tables`，但 `get_table()` 每次 `duplicate(true)`，任务/规则每帧查询会有拷贝开销——`RuleManager`/`QuestManager`/UI 是低频调用，M1 可接受；若 HUD 每帧取进度，应避免在 `_process` 里调 `get_table`）；
  3. 缺表/坏行给出可诊断信息（`DataTables.last_error` 已有，`push_warning` 已有）。
- 对《醺》`DataTables` 的补充建议（属 lead 维护范围，只记录不改）：
  - `get_table()` 每次深拷贝：对 `rules`、`quests`、`achievements` 这类只读表，调用方不要把返回值缓存成"实时数据"；修改请写回 autoload 状态。
  - `to_number/to_int` 已处理空串与非法值，建议调用方统一传默认值；`index.json` 一旦存在只加载登记表，新增表必须登记（契约已写）。
  - CSV 解析按行读取（`f.get_line()`），**单元格内换行**目前不支持（注释说支持换行转义，但实现是按行切分后再解析引号）；规则 `text`/`description` 需保持单行，角色台词用 `|` 分隔（契约已如此约定），规避该限制。

### 3.5 HUD / 中文水墨 UI 主题

**yaotao3000/godot-4-rpg-hud-theme-free**（MIT）
- `sample.tres`（原生 `Theme`，含 `Health`、`Guard` 两个 `theme_type_variation`，`ProgressBar` 直接用 `max_value/value`）；`sample.gd` 演示"护盾优先"扣血逻辑与主题分离；`coast.gd` 用 Godot 图元程序绘制背景、不导入美术；`tests/acceptance.gd` 用 `godot --headless --path . --script ...` 做无头验收。
- 可借鉴：
  - 血条/灵力条/醉意条用 `Theme` 的类型变体区分（`Health` / `Mana` / `Drunk`），同一 `ProgressBar` 基型复用样式；
  - 逻辑与主题分离（数值计算在 autoload/HUD 脚本，颜色与样式只在主题）；
  - **无头验收脚本**覆盖 HUD 逻辑（本工程 `tests/test_ui.gd` 可照此组织）；
  - 程序化占位几何图形的做法，与《醺》"无外部素材"约束一致。
- 注意：该仓库 0 stars、新仓，仅作模式参考，不复制其具体像素/布局；免费仓与作者付费包并存的商业披露已读，MIT 覆盖本仓库代码。

**Inspiaaa/ThemeGen**（MIT）
- `addons/theme_gen/programmatic_theme.gd`：`ProgrammaticTheme` 提供 `define_theme()` 钩子与 `define_style / define_variant_style / define_default_font / define_default_font_size / inherit / merge / copy / include / stylebox_flat / stylebox_line / stylebox_empty / stylebox_texture`，把配色与样式写成 GDScript 字典再生成 `Theme` 资源；支持多主题变体。
- 可借鉴：
  - **语义色常量集中一处**（《醺》计划书 10.1 六色：墨黑 #141414、冷青灰 #5C7A80、月白 #E8E4D8、酒红 #8C2F32、鎏金 #B08D57、雾灰 #9AA3A3）；
  - 样式"继承/合并"：如按钮常态 → 悬停只改边色，不重复写整套 `StyleBoxFlat`；面板样式与 `Label` 样式共享圆角/边宽常量；
  - `stylebox_*` 字典映射到 `StyleBoxFlat/Line/Empty` 的工厂函数写法。
- 不采纳：`@tool` 编辑器脚本与保存同步插件（本工程 UI 全部运行时代码构建，不引入编辑器插件、不生成 `.tres` 资源文件）。
- 对《醺》`scripts/ui/` 的建议：
  - 现有 `scripts/ui/ui_theme.gd` 若已有颜色常量与 `StyleBoxFlat` 工厂，保持为唯一色板来源；HUD/面板/对话/暂停/主菜单都从它取色，不在各脚本内散落十六进制；
  - 中文水墨感靠：墨黑半透明底 + 鎏金 1–2px 边框 + 月白正文 + 酒红/鎏金强调；字体用 Godot 默认字体（契约 4.4 已定），**不加载任何外部 ttf**；
  - 所有 `Control` 容器设 `mouse_filter = MOUSE_FILTER_IGNORE`（HUD 例外除外），避免遮挡世界鼠标输入（计划书 7.1 用鼠标左键普攻）；
  - 醉意/报应晕影用 `ColorRect` + shader 或 `_draw()` 渐变（M1 可只用 `ColorRect` 四边渐隐），别在 `_process` 里重建节点；
  - `DialogueBox` 的逐字、选项按钮的 hover 色沿用同一色板；选项用 `VBoxContainer` + `Button` 即可，键盘焦点可选。

**关于"中文水墨 UI 主题"的额外检索结论**：按 `godot ink`、`godot chinese ink`、`godot ink wash` 检索，Godot 侧没有成熟、活跃的"中文水墨 UI 主题"仓库（结果多为 Ink 叙事语言集成、编辑器主题或三维山水美术工具）。水墨视觉只能在《醺》工程内用色板 + 程序化绘制实现；`godot-minimal-theme`、`catppuccin/godot` 等是 Godot **编辑器**主题，与游戏内 UI 无关，排除。

## 4. 与《醺》现有实现的对照（只读核对，供 lead 整合）

> 只读查看了 `scripts/autoload/rule_manager.gd`、`quest_manager.gd`、`data_tables.gd` 与契约。以下为"差一点就对不上"的点，**未修改任何代码**。

| 契约条目 | 现状 | 建议（由 lead 决定是否改） |
| --- | --- | --- |
| `RuleManager.retribution_triggered(penalty_id, text)` | 发 `penalty.get("name", penalty_id)`（`rule_manager.gd:163-169`） | 改发 `effect_text` 或 `name：effect_text`，让 HUD 能显示"刷出借皮客与哭丧傀…"类报应表现说明 |
| `RuleManager.get_journal_entries()` 的旁证线索 | `clues` 仅取玩家收录字典（初始 `[]`，无写入路径），未合并 CSV 的 `clues` 列 | 收录时把 CSV `clues` 按 `；` 拆成数组；或 UI 读原始 `clues` 列自行拆分（需先确认覆盖顺序） |
| `RuleManager.report_violation(rule_id) -> bool` | 实现为 `report_violation(rule_id, player_has_delayed_mark := false) -> bool`，第二参数未使用 | 兼容契约（可选参数），可忽略或移除，不影响调用方 |
| `rules.csv` 的 `trigger_event / trigger_cond` | `RuleManager` 未读取这两列；判定责任在世界/对话/战斗脚本 | M1 由世界对 R1-01..R1-04 用显式事件调用 `report_violation()`；`trigger_event/trigger_cond` 作为数据约定与 M2 判定器输入，按 §3.1 建议写值 |
| 规则簿隐藏条文 | `get_journal_entries()` 直接透传 CSV 列；隐藏条文若 `hidden_clause=true` 且未收录，`get_journal_entries` 不会自动带出隐藏句 | UI 按契约显示 `hidden_clause_text`（若该行已收录才显示），M1 可让 `R1-H` 走"读到才显示" |
| 任务奖励幂等 | `_complete()` 内发奖励并移出 `active_quests` | 现状可接受；集成时确认 `GameState.gain_exp` 不反向触发 `QuestManager.report_event` |
| `DataTables` 单元格换行 | 按行解析后再处理引号，单元格内换行不支持 | 数据表文本保持单行；`rules.text` ≤22 字、`dialogues.lines` 用 `\|` 分隔 |

## 5. 参考清单（不引入任何第三方代码）

- 规则引擎：`rvbatt/rule-based-godot` — https://github.com/rvbatt/rule-based-godot （MIT）
- 任务系统：`shomykohai/quest-system` — https://github.com/shomykohai/quest-system （MIT）；`ClarkWain/godot-arpg-kit` — https://github.com/ClarkWain/godot-arpg-kit （MIT）
- 对话系统：`nathanhoad/godot_dialogue_manager` — https://github.com/nathanhoad/godot_dialogue_manager （MIT）；`godothub/konado` — https://github.com/godothub/konado （MIT）；`paulloz/godot-ink` — https://github.com/paulloz/godot-ink （MIT，.NET 不适用）；`ephread/inkgd` — https://github.com/ephread/inkgd （MIT）
- 数据表：`timothyqiu/godot-csv-data-importer` — https://github.com/timothyqiu/godot-csv-data-importer （MIT）；`LiGameAcademy/GDDataForge` — https://github.com/LiGameAcademy/GDDataForge （MIT）
- UI/主题：`yaotao3000/godot-4-rpg-hud-theme-free` — https://github.com/yaotao3000/godot-4-rpg-hud-theme-free （MIT）；`Inspiaaa/ThemeGen` — https://github.com/Inspiaaa/ThemeGen （MIT）

许可结论、可复制边界与登记表见 `docs/research/license_audit.md`。
