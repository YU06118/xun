# M6 剧情与分镜模块 QA 报告

- 模块：《醺》M6 剧情与分镜（章节 / 节点 / 结局 / 44 分镜数据、剧情系统、水墨剧情阅览层、结局触发与存档、实机探针截图）
- 工作目录：`D:\文档\游戏文件\游戏骨架\_wt\m6-story\xun`（worktree `feat/m6-story`，基线 main `da27566` + M6 文本底稿）
- 依据：《醺·游戏计划书》v1.11 §3.6 四结局、§10.5 分镜、§4 区域剧情、§9 任务/剧情；《醺》全量开发任务书 v1.3 立项版 M6 行（21.1 万字正文定稿、44 张水墨分镜、四结局、三语文本初稿；验收「单周目可从头走到任一结局」）。
- 运行环境：Godot 4.8 标准版，opengl3 兼容渲染，窗口 1920×1080；headless 单测 + 真实窗口探针。

## 1. 口径与依据

| 项 | 落点 | 说明 |
| --- | --- | --- |
| 章节结构 | 序章 + 八卷，对齐 v1.3 八区八 Boss；章节名沿用底稿卷题 | 未新造专名；boss/ghost/残酿/区域 id 与既有 `data/numbers/bosses.csv`、`data/rules/ghosts.csv` 对齐 |
| 四结局 | 醒 / 留 / 新梦主 / 真结局（醒到现实之外） | 条件字段：是否如实回答、隐藏出身、道侣/醒者线索、好感阈值、天门选择；判定顺序先隐藏条件后玩家选择 |
| 44 分镜 | 剧情 32（八卷各章节点）+ 结局 12（四结局各 3） | 镜号 S1-01…S8-05、E1-01…E4-03，字段含景别/场景/画面/台词/音效/时长/镜头 |
| 禁用口径自查 | 代码与新 CSV 中未出现清明、夜渡留影、留影巷、留影酿、醺客、影差、借影、守门人单字名「淮」等旧 v1.10 词 | 仅 `data/story/texts/worldview.md`、`overview.md` 在「禁用口径说明」语境中列出这些旧词（自底稿复制的参考文档），正文/规则/分镜 CSV 未引入 |
| 存档口径 | 状态挂 `GameState.flags["story"]`，与 QuestManager 同模式；`to_dict/from_dict/reset`，旧档缺字段/坏类型回落默认 | 运行态探针输入存 `flags["story_probe"]`，可被测试注入覆盖 |

## 2. 改动文件清单

### 新增文件

- `data/story/chapters.csv`：9 条章节（chapter_id, chapter_no, title, volume_file, word_count, unlock_condition, quest_id, area_id, boss_id, ghost_id, residual_wine, summary）。
- `data/story/story_nodes.csv`：59 条分场/对话节点（node_id, chapter_id, order, scene, speaker, beat, next_node, flags）。
- `data/story/endings.csv`：4 条结局（ending_id, name, choice, truth_required, origin_req, clue_lover, clue_waker, affinity_min, text_file, summary）。
- `data/story/storyboards.csv`：44 张分镜（shot_id, chapter_id, shot_no, title, scene, desc, speaker_line, sfx, duration_sec, camera, text_ref）。
- `data/story/texts/`：九卷正文 `ch00.md`…`ch08.md`，加 `endings.md`、`rules.md`、`storyboards.md`、`overview.md`、`worldview.md`、`locale_sample.md`（自 `docs/story/` 底稿整理复制，数据驱动载入，脚本不写死正文）。
- `scripts/systems/story_system.gd`：`StorySystem` 自动加载。章节解锁推进、节点播放进度、剧情 flags、结局条件判定与触发、存档往返、旧档容错；信号 `chapter_done` / `ending_triggered`。
- `scripts/ui/story_overlay.gd`：`StoryOverlay` 墨色水墨阅览层。三页签（卷正文 / 分镜 / 结局）、卷选择列表、逐页正文、分镜卡片详情、结局演出；Esc 关闭；复用 UiTheme 配色与字号。
- `tests/test_m6_story.gd`：headless 单测，51 条断言。
- `tests/probe_m6_story.gd`：真实窗口探针（opengl3，1920×1080），7 条断言 + 5 张截图。
- `tools/build_m6_story_data.py`：数据生成器（复制底稿到 texts、按场景表/分镜表生成 CSV、统计字数），底稿改动后可重跑刷新。
- `docs/qa/screenshots_m6/`：5 张实拍截图。

### 共享文件改动点

| 文件 | 改动 |
| --- | --- |
| `project.godot` | autoload 注册 `StorySystem`（排在 YamiSystem 后） |
| `scripts/main.gd` | 构建剧情层节点并接 `story_closed`；公开入口 `open_story_overlay()`；从世界打开时停用世界、关闭后恢复；新增 `_on_story_requested` / `_close_story` |
| `scripts/ui/pause_menu.gd` | 新增信号 `story_requested` 与「剧情回望」按钮 |
| `tests/validate_data.gd` | 新增 chapters/story_nodes/endings/storyboards 行数契约与正文文件存在性校验 |
| `tools/validate_data.py` | 同上 Python 侧契约：行数、章节/节点/结局/分镜引用齐全、正文文件存在、44 张分镜计数 |

未改动：`game_state.gd`（状态走 flags 子字典，零字段追加）、`system_panel.gd`、既有任务/规则/战斗链路。

## 3. 数据与字数统计（实测，去空白字符口径）

### 九卷章节字数

| 章节 | 字数（去空白） |
| --- | --- |
| chapter_00 序章 · 村口醒来 | 2347 |
| chapter_01 卷 01 · 荒村假人 | 4181 |
| chapter_02 卷 02 · 雾锁幽篁 | 3368 |
| chapter_03 卷 03 · 泥胎睁眼 | 2877 |
| chapter_04 卷 04 · 河灯照鬼 | 2877 |
| chapter_05 卷 05 · 窖底醉尸 | 2880 |
| chapter_06 卷 06 · 将军不归 | 2613 |
| chapter_07 卷 07 · 妖山夜话 | 2731 |
| chapter_08 卷 08 · 天门一目 | 2976 |
| **九卷合计** | **26850** |

其余参考正文（去空白）：结局全文 3468、规则文本 5283、分镜表 5471、总纲 6473、口径说明 2323、三语样例 2401。

- 任务书 M6 目标：21.1 万字正文定稿。本轮九卷正文实测 2.69 万字，**缺口约 18.4 万字**，未虚报字数；差距列入遗留 P2，后续按卷扩写补足。
- 节点 59、结局 4、分镜 44，计数与契约校验一致。

## 4. 测试结果

### headless 单测 `test_m6_story.gd`

`RESULT pass=51 fail=0`，覆盖：
- 章节 9 条、编号顺序、正文文件存在非空；序章默认解锁、卷 01 初始锁定；节点 9 条 order 递增、推进完结后解锁下一章。
- 分镜 44 张、编号无重复、八卷 + 四结局前缀全覆盖。
- 结局条件判定：「醒」满足可判定；未如实回答 / 选择不符不触发；「留」「新梦主」满足可判定；真结局好感不足、缺醒者线索分别拦截；全条件满足可判定；未知结局返回 `unknown_ending`。
- 触发去重：重复触发返回 `already_triggered`；结局 flag 写入 GameState；真结局成就入账。
- 存档往返：`to_dict/from_dict` 一致；空字典旧档容错；坏类型字段回落默认；结局正文非空。
- 剧情层脚本可加载、打开可见、关闭、缺正文文件兜底文案。

### 数据校验

- `python tools/validate_data.py`：`RESULT pass=110 fail=0`。
- Godot 侧 `validate_data.gd`：`RESULT pass=44 fail=0`，含 chapters 9 / story_nodes 59 / endings 4 / storyboards 44 与正文存在性。

### 全量回归 `run_regression.ps1`

`RESULT pass=1158 fail=0 script_error=0`（20 个脚本 + 数据校验全绿）。

> 备注：回归中 `test_m3b_world.gd`、`test_m3c_brewing_panel.gd` 存在偶发时序抖动，单独复跑均 25/0、15/0，与本模块改动无关；最终一轮全量 0 fail 0 script_error。

### 实机探针 `probe_m6_story.gd`

`PROBE RESULT pass=7 fail=0`，平均 FPS 26.9（133 帧样本）。流程：主菜单 → 大世界 → 打开剧情层 → 卷正文 → 分镜 → 结局 → 注入满足条件触发「醒」→ Esc 关闭回世界。全程 0 SCRIPT ERROR，文字无溢出。

截图清单（`xun/docs/qa/screenshots_m6/`）：

| 文件 | 内容 |
| --- | --- |
| `01_chapter_prologue.png` | 卷正文页：序章节点列表 + 序章正文 |
| `02_storyboard.png` | 分镜页：S1-01 景别/场景/画面/台词/音效/时长/镜头详情 |
| `03_ending_locked.png` | 结局页：四结局未解锁状态 + 「醒」概述 |
| `04_ending_unlocked.png` | 结局页：「醒」已解锁（绿标）+ 结局全文 |
| `05_back_to_world.png` | Esc 关闭后回到大世界，HUD/任务追踪/对话完整 |

## 5. 已知问题与遗留 P2

1. **正文扩写缺口（P2）**：九卷正文 2.69 万字，距 21.1 万字目标差约 18.4 万字；现有底稿为完整可读初稿，分场/节点/结局/分镜结构已就位，后续按卷扩写对话、场景描写与过场文字。
2. **结局战斗链路未打通（P2）**：八主祟真实战斗通关 → 结局分歧的主链路未接；本轮结局条件判定、数据与触发 API 真实可测，未要求打通战斗。`trigger_ending(ending_id, probe)` 可由后续主线流程在天门问答节点调用。
3. **探针输入字段未由玩法层写入（P2）**：好感、道侣/醒者线索、隐藏出身、如实回答标记当前由测试注入或 `flags["story_probe"]` 回落；NPC 好感、线索收集、二周目隐藏出身的玩法写入留待后续模块。
4. **三语初稿未全量翻译（P2）**：仅搬运底稿 `locale_sample.md` 样例；结局/分镜正文的繁中、英文翻译待补。
5. **真结局成就 ID 未登记（待确认）**：代码内真结局成就用 `ACH_ENDING_TRUE`，`achievements.csv` 未登记该 ID；`unlock_achievement` 内部去重兜底不报错。是否补登记成就条目、定名待哲确认。
6. **序章开场自动播放未接入主流程（P2）**：为避免卡住现有自动化测试与世界流程，新游戏不强制弹序章；默认入口为暂停菜单「剧情回望」，外部可调用 `Main.open_story_overlay()`。序章开场可跳过演出留待后续接入。
7. **结局道侣真名未定（待确认）**：E4-03 分镜台词与真结局正文保留底稿占位「真名，待确认设定后填入」，未擅自定名。

## 6. 怎么用

- 游戏内入口：大世界按 Esc 打开暂停菜单 →「剧情回望」；页签切换卷正文 / 分镜 / 结局，左侧列表选择条目，Esc 或「关闭（Esc）」退出。
- 代码入口：`Main.open_story_overlay()`；结局触发 `StorySystem.trigger_ending(ending_id, probe_dict)`；章节查询 `StorySystem.chapters()/nodes()/endings()/storyboards()`。
- 数据刷新：改完 `docs/story/` 底稿后重跑 `python tools/build_m6_story_data.py`，再跑 `python tools/validate_data.py` 与回归脚本。
