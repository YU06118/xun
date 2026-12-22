# M6 剧情 / 分镜 / 结局 / 二周目 收尾 QA 报告

> 分支：`feat/m6-story`（基线本地 `main` `b0ece49`）
> 范围：M6-1 剧情节点链与四结局、M6-2 章节完成与二周目/隐藏出身门槛、M6-3 分镜稿、M6-4 菸劇台词与本地化键、M6-5 剧情回望 UI。
> 口径来源：《醺·游戏计划书》v1.11 §3.2/§3.3/§3.4/§3.6/§5.7/§10.5/§11；与 v1.3 立项版有出入处，以 v1.11 为准。

## 1. 本轮改了什么

### 1.1 新增（代码 / 数据 / 文本）

| 类别 | 文件 | 说明 |
| --- | --- | --- |
| 剧情系统 | `scripts/systems/story_system.gd` | 章节链、节点推进、四结局判定、二周目/隐藏出身状态、成就解锁；状态随存档往返 |
| 剧情回望 UI | `scripts/ui/story_overlay.gd` | 三页签：卷正文 / 分镜 / 结局；左侧条目列表 + 右侧正文；Esc 关闭回暂停 |
| M6 测试 | `tests/test_m6_story.gd` | 节点链、结局条件、成就 id、二周目/隐藏出身、分镜查重与告别格、字段合法性 |
| 实机探针 | `tests/capture_m6_story.gd` | xvfb 1920×1080 真实点击/按键，截三页签与回暂停/回大世界 |
| 故事校验 | `tools/validate_story.py` | 必含文本、禁用体系词扫描、菸劇无「梦」字、分镜分布、字数实测与回填 |
| 剧情数据 | `data/story/chapters.csv` | 序章 + 八卷：area/boss/ghost/wine/解锁链/真相注记/字数 |
| 剧情数据 | `data/story/endings.csv` | 四结局：choice、线索/好感/出身/如实回答门槛、成就 id、真相说明 |
| 剧情数据 | `data/story/ngplus.csv` | 二周目继承项、重置项、隐藏出身解锁与加成（空坛不加属性） |
| 剧情数据 | `data/story/story_nodes.csv` | 44 个剧情节点，归属章节，`next_node` 成链 |
| 剧情数据 | `data/story/storyboards.csv` | 45 张分镜（章节 33 + 结局 12），含景别/告别格标记 |
| 剧情数据 | `data/story/system_lines.csv` | 30 条菸劇台词：章节、好感档、文本；第 1–7 章无「梦」字 |
| 剧情数据 | `data/story/npc_lines.csv` | 27 条 NPC 台词：章节、性别/出身档、说话人 |
| 正文底稿 | `data/story/texts/`（14 个 `.md`） | 序章 + 八卷正文、四结局正文、总纲/世界观/规则/分镜底稿 |

### 1.2 改动（既有文件，最小追加式修改）

| 文件 | 改动 |
| --- | --- |
| `scripts/autoload/game_state.gd` | 挂载 `story_system`；`to_dict/from_dict/reset` 存档往返 |
| `scripts/main.gd` | Esc 路由补 `event.is_input_handled()` 守卫；暂停/剧情层状态互斥 |
| `scripts/ui/pause_menu.gd` | 新增「剧情回望」按钮，打开剧情回望层 |
| `scripts/ui/system_panel.gd` | 成就页签读取 `hidden` 标记；未解锁的隐藏成就名称/描述打码 |
| `scripts/world/world_area.gd` | 封坛交互点接入 `complete_chapter`；封坛后回写章节完成 |
| `tests/validate_data.gd` | M6 剧情表行数/字段断言；新增 `ACH_ENDING_TRUE` 存在性检查 |
| `tools/validate_data.py` | M6 剧情表校验；成就表补 `hidden` 字段；结局成就 id 命中检查 |
| `data/legacy/achievements.csv` | 新增 `hidden` 列；真结局成就登记为 `ACH_ENDING_TRUE`（隐藏） |
| `data/localization/*.csv`（四语） | 新增 17 个 M6 UI 键（见 §5.2） |
| `docs/release/achievements_copy.md` | 真结局成就 id/隐藏口径同步；物化行数说明更新 |
| `docs/release/release_checklist.md` | 成就条目口径更新，指向本 QA |

## 2. 口径对照（v1.11 与任务书 M6-1..M6-5）

| 规格项 | 落地情况 |
| --- | --- |
| §3.2 八章真相分层 | `chapters.csv` 每行 `truth_note` 对应：失忆/借声/仙人的眼/照河/一魄/上一世/梦外/天门 |
| §3.3 章节名 / 区域 / Boss / 残酿 | 八卷与 `areas/bosses/ghosts` 残酿 id 一一命中；校验无悬空引用 |
| §3.4 题记 | 八卷题记取自 §3.4，正文与 `story_nodes` 对齐 |
| §3.6 四结局条件 | 醒 / 留 / 新梦主 / 真结局；真结局需二周目隐藏出身 + 双线索 + 好感≥80 + 如实回答 |
| §5.7 菸劇台词规范 | 第 1–7 章台词无「梦」字；好感档合法；开场白/岔开话/打断话分档 |
| §10.5 分镜 | 45 张：章节 33 + 结局 12；告别格按结局/分镜标注 |
| 二周目 / 隐藏出身 | `ngplus.csv` 区分继承（线索/菸劇/残酿/系统好感）与重置（等级/装备/酒）；隐藏出身「醒者的后手」空坛不加属性 |
| 成就 22–27 | 主线编号行 `ach_22` 问天；真结局隐藏 key `ACH_ENDING_TRUE`；醒 `ach_23`；留 `ach_24`；新梦主 `ach_25`；二周目 `ach_26`；隐藏出身 `ach_27` |

### 2.1 结局接入玩法的方式

- **章节完成**：世界层封坛交互点（`world_area.gd`）在主祟封坛后调用 `StorySystem.complete_chapter`，回写章节完成状态。
- **结局触发**：剧情回望层结局页签对已解锁结局展示触发入口；入口进入 `StorySystem.resolve_ending_choice`，按结局条件判定，命中后解锁对应成就并落结局状态。
- **门槛字段来源**：好感、线索、出身、如实回答四项目前由测试/探针预置写入；玩法层主动回写（NPC 对话、线索收集、问答判定）属后续阶段接入，见 §6 遗留项。

## 3. 测试与校验数字（本轮实测）

| 脚本 / 检查 | 结果 | 说明 |
| --- | --- | --- |
| `tests/test_m6_story.gd`（headless） | **pass=112 fail=0** | M6 专属单测 |
| `tools/validate_data.py` | **pass=151 fail=0** | 数据校验 Python 侧 |
| `tests/validate_data.gd`（headless） | **pass=68 fail=0** | 数据校验 GDScript 侧 |
| `tools/validate_story.py` | **pass=5 fail=0** | 故事文本/分镜/台词校验 |
| `tools/check_localization.py` | **pass=887 fail=4** | 4 条为基线历史遗留（`en_US`/`ja_JP` 键集合与顺序差异），非本轮引入 |
| 全量回归 `run_reg.sh` | **total_pass=1568 total_fail=0 script_error=0** | 25 个测试脚本 + `validate_data.gd`；基线 1448，含 M6 新增 112 |

> 基线对照：本轮改动前 `test_m6_story.gd` 即为 112/0；本轮未削弱既有断言，全量回归无新增失败、无 SCRIPT ERROR。

## 4. 正文字数实测表

口径：去除空白后的中文字符计数；不含 UI 文案、不含三语翻译；由 `validate_story.py` 实测并回填 `chapters.csv` 的 `word_count`。

| 卷 | 文件 | 实测字数 |
| --- | --- | --- |
| 序章 | `ch00.md` | 1433 |
| 第 1 章 荒村假人 | `ch01.md` | 1949 |
| 第 2 章 雾锁幽篁 | `ch02.md` | 1677 |
| 第 3 章 泥胎睁眼 | `ch03.md` | 1556 |
| 第 4 章 河灯照鬼 | `ch04.md` | 1385 |
| 第 5 章 窖底醉尸 | `ch05.md` | 1293 |
| 第 6 章 将军不归 | `ch06.md` | 1262 |
| 第 7 章 妖山夜话 | `ch07.md` | 1213 |
| 第 8 章 天门一目 | `ch08.md` | 1294 |
| **正文合计** | — | **13062** |

### 4.1 字数缺口与后续专项

- 定稿目标：**21.1 万字**（其中主线正文预算 **14.4 万字**，其余为支线/系统/菸劇等文本，以 v1.11 §11 为准）。
- 当前初稿：**1.306 万字**。
- **缺口：19.794 万字**（按 21.1 万计，实测 13062 字，缺口 197938 字；按主线 14.4 万计缺口 13.094 万）。
- 本轮交付定位为「可玩的剧情系统 + 现有连贯初稿」，**未为凑字数在云端灌水扩写**。二轮逐卷扩写建议：先补第 4–8 章对话与场景描写，再回填序章与第 1 章的过场文字；每卷扩写后重跑 `validate_story.py` 回填字数，禁止预估或虚报。
- 现状：第 1–8 章为细纲 + 关键场景成稿，可支撑玩法走到结局；人物对话密度、支线过场、感官描写待二轮补齐。

## 5. 分镜与本地化口径

### 5.1 分镜（v1.11 为准）

- 共 **45 张**：章节 33 张（八卷分配见 `storyboards.csv`）+ 结局 12 张。
- 景别：远景 / 中景 / 近景 / 特写 / 过场；结局段含告别格标记。
- v1.3 任务书与 v1.11 在分镜张数上若有出入，**以 v1.11 为准**；本表 45 张与 `storyboards.csv` 一致。
- 当前分镜为文字稿（景别 + 描述），**尚未成图**；成图与实机过场插入属后续阶段。

### 5.2 本地化新增键（17 个，四语同步）

`story.title`、`story.tab_chapter`、`story.tab_storyboard`、`story.tab_ending`、`story.ending_unlocked`、`story.ending_locked`、`story.ending_triggered`、`story.ending_blocked`、`story.question_locked`、`story.choice_wake`、`story.choice_stay`、`story.choice_succeed`、`story.sb_half`、`story.sb_cross`、`story.sb_closeup`、`story.sb_farewell`、`pause.story`。

- 四语 `zh_CN / zh_TW / en_US / ja_JP` 均已收录上述 17 键。
- 成就名称/描述当前随 `achievements.csv` 中文走，未抽本地化键；三语成就名待文案专项补齐。

## 6. 遗留项（P2 / 待确认）

### 6.1 本轮未完成项

1. **三语全文翻译**：九卷/结局/规则/分镜正文未进 `zh_TW`/`en_US`/`ja_JP` 本地化表；当前仅 UI 键四语同步。
2. **配音表**：未落地；菸劇与 NPC 台词配音角色、时长、采样待配。
3. **分镜成图**：45 张分镜为文字稿，未生成画面资产。
4. **正文体量缺口**：1.306 万 / 21.1 万，缺口 19.794 万字（见 §4.1）。
5. **玩法门槛字段回写**：好感/线索/出身/如实回答目前由测试预置；玩法层主动写入待接入。
6. **Steamworks 成就对接**：未接入；成就解锁判定与平台配置属 M8 范围。
7. **隐藏成就「四人同归」**：`achievements.csv` 已登记占位行 `ACH_SAME_RETURN`（隐藏）；其触发副本「夜渡留影」尚未落地，成就判定随副本接入。
8. **真结局成就并列两行**：主线编号行 `ach_22`（问天，普通）与 M6 隐藏 key `ACH_ENDING_TRUE`（问天，隐藏）暂并存；M8 成就对接时核对是否合并为一条。

### 6.2 待哲确认项

- **已拍板：道侣称谓**：文本与 UI 统一称「道侣」，不写具体真名，不留真名占位；原 `endings.md` 真名叙述与占位行已清理，全量 grep 无残留（规则 R3-04「别报真名」指不报自己姓名，与道侣无关，保留）。
- **【待定】二周目继承范围**：现按 `ngplus.csv` 继承线索/菸劇/残酿/系统好感，重置等级/装备/酒；是否调整待确认。
- **【待定】普通结局支线门槛**：醒 / 留 / 新梦主三结局的支线好感门槛细则待主线补。
- **【待定】成就总数口径**：见 §7 M8 交接。

## 7. 给 M8 的交接说明

- **M8-2 任务书旧口径**：写「43 成就对齐 `achievements.csv` 44 行」。本轮新口径：`achievements.csv` 物化 **46 条**（47 行含表头）= 附录 C 主线/系统 42（`ach_01`–`ach_42`）+ 雅咪彩蛋 2 + `ACH_SAME_RETURN`（四人同归，隐藏占位）+ `ACH_ENDING_TRUE`（真结局隐藏）；**隐藏 5 条**（`ach_26`、`ach_27`、`ach_42`、`ACH_ENDING_TRUE`、`ACH_SAME_RETURN`）。
- **成就 id 稳定**：真结局成就内部 key 为 `ACH_ENDING_TRUE`，面板按 CSV id 判定解锁；M8 成就对照脚本以此为准。
- **隐藏展示**：`hidden=1` 且未解锁的成就，页签名称/描述打码；解锁后显示完整文案。
- **待 M8 核对**：成就解锁条件与游戏内触发一一对应；存档槽读写、手柄键鼠、窗口全屏走查；Steam 成就数量与游戏内同步。

## 8. 截图清单（仅本地，未入 git）

实机探针 `capture_m6_story.gd`（xvfb 1920×1080，opengl3）产出，绝对路径：

- `/home/user/Doubao/chats/38461253024314370/.work/cloud/wt-m6story/xun/docs/qa/screenshots_m6_story/story_world.png`
- `/home/user/Doubao/chats/38461253024314370/.work/cloud/wt-m6story/xun/docs/qa/screenshots_m6_story/story_tab_chapter.png`
- `/home/user/Doubao/chats/38461253024314370/.work/cloud/wt-m6story/xun/docs/qa/screenshots_m6_story/story_tab_storyboard.png`
- `/home/user/Doubao/chats/38461253024314370/.work/cloud/wt-m6story/xun/docs/qa/screenshots_m6_story/story_tab_ending.png`
- `/home/user/Doubao/chats/38461253024314370/.work/cloud/wt-m6story/xun/docs/qa/screenshots_m6_story/story_back_pause.png`

探针结果：**pass=6 fail=0**（大世界进入、回望按钮在位、剧情层打开、STORY 状态、关闭回暂停、回大世界）。
