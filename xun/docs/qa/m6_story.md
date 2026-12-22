# M6 剧情 / 分镜 / 结局 / 二周目 收尾 QA 报告

> 分支：`feat/m6-story`（基线本地 `main` `b0ece49`）
> 范围：M6-1 剧情节点链与四结局、M6-2 章节完成与二周目/隐藏出身门槛、M6-3 分镜稿、M6-4 菸劇台词与本地化键、M6-5 剧情回望 UI。
> 口径来源：《醺·游戏计划书》v1.13（唯一权威）§3.2/§3.3/§3.4/§3.6/§3.7/§4.7/§4.8/§5.7/§8.3/§10.5/§11/附录 C；《醺·v1.13 第七章与第八章改版交接说明》。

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
| 剧情数据 | `data/story/story_nodes.csv` | 45 个剧情节点，归属章节，`next_node` 成链 |
| 剧情数据 | `data/story/storyboards.csv` | 46 张分镜（章节 34 + 结局 12），含景别/告别格标记 |
| 剧情数据 | `data/story/system_lines.csv` | 30 条菸劇台词：章节、好感档、文本；第 1–7 章无「梦」字 |
| 剧情数据 | `data/story/npc_lines.csv` | 27 条 NPC 台词：章节、性别/出身档、说话人 |
| 正文底稿 | `data/story/texts/`（14 个 `.md`） | 序章 + 八卷正文、四结局正文、总纲/世界观/规则/分镜底稿 |

### 1.2 v1.13 改版同步（本轮追加改动）

| 文件 | 改动 |
| --- | --- |
| `data/legacy/achievements.csv` | 回到附录 C 恰好 **45 条**；删除重复的 `ACH_ENDING_TRUE`；真结局成就为 `ach_22`（问天，隐藏）；隐藏 5 条 |
| `data/story/endings.csv` | 真结局成就 id `ACH_ENDING_TRUE` → `ach_22` |
| `data/story/texts/ch07.md` | 补第六章末：梦外大将封坛后望月台裂隙现出「淮」（全部设定占位，待《第七章章末 Boss 设定集》）；妖族台词「你不是妖，也不是人，你是从上面掉下来的」 |
| `data/story/texts/ch08.md` | 全量重写：登天古道/倒悬宫殿/前人留言/问天·天门一目三阶段/天门问答；NPC 换扫阶人无名、问碑翁；删除枯禅、无脸引路人、守门人淮旧设定 |
| `data/story/texts/overview.md`、`worldview.md`、`rules.md`、`storyboards.md`、`ch06.md` | 同步 v1.13 第 7/8 章口径；清理旧第 8 章词与旧 Boss 表述 |
| `data/story/story_nodes.csv`、`storyboards.csv`、`npc_lines.csv`、`chapters.csv` | 第 7 章加淮占位节点与占位分镜；第 8 章节点/分镜/NPC 行替换；真相注记更新 |
| `data/rules/ghosts.csv` | G8 行当换「守瞳人」：忌讳闭眼对天门许愿、三件事望乡台上香/扶正三盏长明灯/天门前供酒、压祟句只答所问，不答所求 |
| `data/rules/rules.csv` | R8-01 破法改酒渍/刻痕；R8-02 旧影非残魂；R8-03 补假醒白光 10 秒回上一香炉点叠收名；清理纸鹤/枯禅/引路引用 |
| `data/numbers/bosses.csv`、`enemy_tags.csv`、`loot.csv`、`monsters.csv` | b8 换名「问天·天门一目」与三阶段描述；掉落问天眼核/浮生钱/概率法宝天门瞳；旧「上一世的旧物」主材更名 |
| `tools/validate_data.py`、`tools/validate_story.py`、`tests/validate_data.gd`、`tests/test_m6_story.gd` | 成就 45、分镜 46（章节 34）、节点 45 断言同步 |
| `docs/release/achievements_copy.md`、`release_checklist.md`、`credits_and_notices.md`、`docs/localization/glossary_en_ja.md` | 成就 45 条/隐藏 5、守瞳人译名、淮署名改第七章章末占位 |

## 2. 口径对照（v1.13 与任务书 M6-1..M6-5）

| 规格项 | 落地情况 |
| --- | --- |
| §3.2 八章真相分层 | `chapters.csv` 每行 `truth_note` 对应：失忆/借声/仙人的眼/照河/一魄/上一世/梦外+淮占位/天门一目 |
| §3.3 章节名 / 区域 / Boss / 残酿 | 第 7 章 Boss 梦外大将 → 淮（章末终章 Boss，占位）；第 8 章 Boss 问天·天门一目；八卷与 `areas/bosses/ghosts` 残酿 id 一一命中 |
| §3.4 题记 | 八卷题记取自 §3.4，正文与 `story_nodes` 对齐 |
| §3.6 四结局条件 | 醒 / 留 / 新梦主 / 真结局；真结局需二周目隐藏出身 + 双线索 + 好感≥80 + 如实回答 |
| §5.7 菸劇台词规范 | 第 1–7 章台词无「梦」字；好感档合法；开场白/岔开话/打断话分档 |
| §10.5 分镜 | 46 张：章节 34 + 结局 12；告别格按结局/分镜标注 |
| 二周目 / 隐藏出身 | `ngplus.csv` 区分继承（线索/菸劇/残酿/系统好感）与重置（等级/装备/酒）；隐藏出身「醒者的后手」空坛不加属性 |
| 成就 22–27 | `ach_22` 问天（真结局，隐藏）；醒 `ach_23`；留 `ach_24`；新梦主 `ach_25`；二周目 `ach_26`；隐藏出身 `ach_27` |

### 2.1 结局接入玩法的方式

- **章节完成**：世界层封坛交互点（`world_area.gd`）在主祟封坛后调用 `StorySystem.complete_chapter`，回写章节完成状态。
- **结局触发**：剧情回望层结局页签对已解锁结局展示触发入口；入口进入 `StorySystem.resolve_ending_choice`，按结局条件判定，命中后解锁对应成就并落结局状态。
- **门槛字段来源**：好感、线索、出身、如实回答四项目前由测试/探针预置写入；玩法层主动回写（NPC 对话、线索收集、问答判定）属后续阶段接入，见 §6 遗留项。

## 3. v1.13 改版对照表与验收

### 3.1 旧 → 新口径对照

| 范围 | v1.11 旧口径 | v1.13 新口径（落地状态） |
| --- | --- | --- |
| 第 7 章 Boss | 单一梦外大将 | 梦外大将 → 淮（章末终章 Boss，全部设定占位）；已落 `ch07.md` 第六节、节点 `ch07-n6`、分镜 `SB07-05` |
| 第 8 章章末 Boss | 守门人·淮（上一世的自己） | 问天·天门一目（主祟「问天」现形，不借人脸）；已落 `ch08.md`、`bosses.csv`、`enemy_tags.csv` |
| 第 8 章行当 | 守门人；忌讳拆开纸鹤；压祟句天门前不说谎 | 守瞳人；忌讳闭眼对天门许愿；三件事望乡台上香/扶正三盏长明灯/天门前供酒；压祟句只答所问，不答所求；已落 `ghosts.csv` |
| 第 8 章 NPC | 无脸引路人、枯禅、道侣残影、醒者残影 | 扫阶人「无名」、问碑翁、道侣残影、醒者残影；已落 `npc_lines.csv`、`ch08.md` |
| 第 8 章 Boss 规则锁 | 镜像流派 → 四派轮换 → 十六式大招 | 三答案球一真两假 → 四问柱辨原句 → 四层眼睑与眼核，本派大招四/客座第二大招破局；已落 Boss 描述 |
| 第 8 章掉落 | 上一世的旧物 | 问天眼核、浮生钱、概率法宝天门瞳；已落 `loot.csv` |
| 主线 Boss 总数 | 8 场 | 9 场（8 主祟位 + 第 7 章章末淮）；淮为占位，不计入主祟 |
| 雅咪 9.8 刷新 | 土地庙旁 25%、3 次保底 | 全地图低概率随机刷新 3%、每 90 秒检查、冷却 60 秒、无保底、不固定土地庙；`ya_mimi_system.gd`/`ya_mimi_config.json` 已是该口径，本轮未改 |

### 3.2 验收清单（对照交接说明 §5）

- [x] 第 7 章 Boss 顺序为梦外大将 → 淮；淮未出现未确认的身份、阶段、招式、数值、掉落、规则锁与专属台词。
- [x] 第 8 章章末 Boss 为问天·天门一目，三阶段口径落表落文；封坛后进天门问答。
- [x] 第 8 章规则簿与 Boss 规则锁文案一致：R8-01 不再提纸鹤；R8-02 旧影非残魂；R8-03 原句不答；R8-04 半真；G.8-H 千万别醒。
- [x] 第 8 章行当显示守瞳人，忌讳、三件事、压祟句与 `ghosts.csv` 一致。
- [x] 第 8 章不再出现无脸引路人、枯禅、守门人行当、纸鹤行当、天门前不说谎（压祟句口径）、复制流派、上一世的旧物。
- [x] 成就 45 条逐条对齐附录 C；真结局 `ach_22`「问天」隐藏。
- [x] 道侣全文统一称「道侣」，不写真名、不留占位。
- [x] M6 数据/文案内「弹反」清零：无名剑客词条与 R6-02 破法提示统一为「格挡」口径（音频素材标签遗留见 §7.1-11）。

## 4. 测试与校验数字（本轮实测）

| 脚本 / 检查 | 结果 | 说明 |
| --- | --- | --- |
| `tests/test_m6_story.gd`（headless） | **pass=112 fail=0** | M6 专属单测 |
| `tools/validate_data.py` | **pass=151 fail=0** | 数据校验 Python 侧 |
| `tests/validate_data.gd`（headless） | **pass=68 fail=0** | 数据校验 GDScript 侧 |
| `tools/validate_story.py` | **pass=5 fail=0** | 故事文本/分镜/台词校验 |
| `tools/check_localization.py` | **pass=887 fail=4** | 4 条为基线历史遗留（`en_US`/`ja_JP` 键集合与顺序差异），非本轮引入 |
| 全量回归 `run_reg.sh` | **total_pass=1568 total_fail=0 script_error=0** | 25 个测试脚本 + `validate_data.gd` |

> 基线对照：本轮未削弱既有断言；全量回归无新增失败、无 SCRIPT ERROR。

## 5. 正文字数实测表

口径：去除空白后的中文字符计数；不含 UI 文案、不含三语翻译；由 `validate_story.py` 实测并回填 `chapters.csv` 的 `word_count`。

| 卷 | 文件 | 实测字数 |
| --- | --- | --- |
| 序章 | `ch00.md` | 1433 |
| 第 1 章 荒村假人 | `ch01.md` | 1949 |
| 第 2 章 雾锁幽篁 | `ch02.md` | 1677 |
| 第 3 章 泥胎睁眼 | `ch03.md` | 1556 |
| 第 4 章 河灯照鬼 | `ch04.md` | 1385 |
| 第 5 章 窖底醉尸 | `ch05.md` | 1293 |
| 第 6 章 将军不归 | `ch06.md` | 1263 |
| 第 7 章 妖山夜话 | `ch07.md` | 1350 |
| 第 8 章 天门一目 | `ch08.md` | 1465 |
| **正文合计** | — | **13371** |

### 5.1 字数缺口与后续专项

- 定稿目标：**21.1 万字**（其中主线正文预算 **14.4 万字**，其余为支线/系统/菸劇等文本，以 v1.13 §11 为准）。
- 当前初稿：**1.337 万字**。
- **缺口：19.763 万字**（按 21.1 万计，实测 13371 字，缺口 197629 字；按主线 14.4 万计缺口 13.063 万）。
- 本轮交付定位为「可玩的剧情系统 + 现有连贯初稿」，**未为凑字数在云端灌水扩写**。二轮逐卷扩写建议：先补第 4–8 章对话与场景描写，再回填序章与第 1 章的过场文字；每卷扩写后重跑 `validate_story.py` 回填字数，禁止预估或虚报。
- 现状：第 1–8 章为细纲 + 关键场景成稿，可支撑玩法走到结局；人物对话密度、支线过场、感官描写待二轮补齐。

## 6. 分镜与本地化口径

### 6.1 分镜（v1.13 为准）

- 共 **46 张**：章节 34 张（ch01 4 / ch02 3 / ch03 4 / ch04 4 / ch05 4 / ch06 5 / ch07 5 / ch08 5）+ 结局 12 张。
- ch07 第 5 格为望月台裂隙中的章末 Boss 占位（待设定集）；ch08 五格为天梯、倒悬宫殿、旧居、前人留言、天门前一目。
- 当前分镜为文字稿（景别 + 描述），**尚未成图**；成图与实机过场插入属后续阶段。

### 6.2 本地化新增键（17 个，四语同步）

`story.title`、`story.tab_chapter`、`story.tab_storyboard`、`story.tab_ending`、`story.ending_unlocked`、`story.ending_locked`、`story.ending_triggered`、`story.ending_blocked`、`story.question_locked`、`story.choice_wake`、`story.choice_stay`、`story.choice_succeed`、`story.sb_half`、`story.sb_cross`、`story.sb_closeup`、`story.sb_farewell`、`pause.story`。

- 四语 `zh_CN / zh_TW / en_US / ja_JP` 均已收录上述 17 键。
- 成就名称/描述当前随 `achievements.csv` 中文走，未抽本地化键；三语成就名待文案专项补齐。

## 7. 遗留项（P2 / 待确认）

### 7.1 本轮未完成项

1. **三语全文翻译**：九卷/结局/规则/分镜正文未进 `zh_TW`/`en_US`/`ja_JP` 本地化表；当前仅 UI 键四语同步。
2. **配音表**：未落地；菸劇与 NPC 台词配音角色、时长、采样待配。
3. **分镜成图**：46 张分镜为文字稿，未生成画面资产。
4. **正文体量缺口**：1.337 万 / 21.1 万，缺口 19.763 万字（见 §5.1）。
5. **玩法门槛字段回写**：好感/线索/出身/如实回答目前由测试预置；玩法层主动写入待接入。
6. **Steamworks 成就对接**：未接入；成就解锁判定与平台配置属 M8 范围。
7. **隐藏成就「四人同归」**：`achievements.csv` 已登记占位行 `ACH_SAME_RETURN`（隐藏）；其触发副本「夜渡留影」尚未落地，成就判定随副本接入。
8. **第七章章末 Boss 淮**：全部设定占位，待《第七章章末 Boss 设定集》补入；到位前不填身份、阶段、招式、数值、掉落、台词与成就。
9. **v1.13 动作特性（M1/M3 动作模块范围，本 commit 未落地）**：空中翻滚（每轮离地 1 次、二段跳不刷新、落地/抓边/站平台重置、与地面闪避同难度无敌帧）、通用格挡（左 Shift/手柄 LB，正面普通伤害 −70%、移速 −45%，不挡背击/规则报应/红光）、Input Map 新增 `block` 动作、手柄大招由 LB 改 R3。本 commit 只把数据文案里的「弹反」口径改为「格挡」，mechanic 实现与按键映射留给动作专项。
10. **ach_28 大招数口径**：成就文案已按附录 C 对齐为「二十般武艺 / 解锁全部 20 个大招」；技能表当前基础四派各 4 共 16 大招，客座四式未计入技能表，20 大招合计口径待技能模块核对。
11. **音频素材标签遗留**：`audio_manifest.csv`、`tools/audio/generate_audio.py`、`docs/audio/README.md` 中音效标签仍写「弹反」（id `sfx_battle_parry`），属音频/动作专项范围，本轮未改。

### 7.2 待哲确认项

- **已拍板：道侣称谓**：文本与 UI 统一称「道侣」，不写具体真名，不留真名占位；全量 grep 无残留（规则 R3-04「别报真名」指不报自己姓名，与道侣无关，保留）。
- **已拍板：成就总数 45**：对齐 v1.13 附录 C；真结局成就 `ach_22`「问天」隐藏；不再保留重复的 `ACH_ENDING_TRUE` 行。
- **【待定】二周目继承范围**：现按 `ngplus.csv` 继承线索/菸劇/残酿/系统好感，重置等级/装备/酒；是否调整待确认。
- **【待定】普通结局支线门槛**：醒 / 留 / 新梦主三结局的支线好感门槛细则待主线补。

## 8. 给 M8 的交接说明

- **成就口径（v1.13 最终）**：`achievements.csv` 物化 **45 条**（46 行含表头）= 附录 C 主线/系统 42（`ach_01`–`ach_42`）+ 雅咪彩蛋 2 + `ACH_SAME_RETURN`（四人同归，隐藏占位）；**隐藏 5 条**：`ach_22`（问天，真结局）、`ach_26`、`ach_27`、`ach_42`、`ACH_SAME_RETURN`。
- **M8-2 任务书旧口径**：写「43 成就对齐 `achievements.csv` 44 行」，已作废；按上述 45 条、46 行含表头核对。
- **成就 id 稳定**：真结局成就内部 key 为 `ach_22`，面板按 CSV id 判定解锁；M8 成就对照脚本以此为准。
- **隐藏展示**：`hidden=1` 且未解锁的成就，页签名称/描述打码；解锁后显示完整文案。
- **待 M8 核对**：成就解锁条件与游戏内触发一一对应；存档槽读写、手柄键鼠、窗口全屏走查；Steam 成就数量与游戏内同步。

## 9. 截图清单（仅本地，未入 git）

实机探针 `capture_m6_story.gd`（xvfb 1920×1080，opengl3）产出，绝对路径：

- `/home/user/Doubao/chats/38461253024314370/.work/cloud/wt-m6story/xun/docs/qa/screenshots_m6_story/story_world.png`
- `/home/user/Doubao/chats/38461253024314370/.work/cloud/wt-m6story/xun/docs/qa/screenshots_m6_story/story_tab_chapter.png`
- `/home/user/Doubao/chats/38461253024314370/.work/cloud/wt-m6story/xun/docs/qa/screenshots_m6_story/story_tab_storyboard.png`
- `/home/user/Doubao/chats/38461253024314370/.work/cloud/wt-m6story/xun/docs/qa/screenshots_m6_story/story_tab_ending.png`
- `/home/user/Doubao/chats/38461253024314370/.work/cloud/wt-m6story/xun/docs/qa/screenshots_m6_story/story_back_pause.png`

探针结果：**pass=6 fail=0**（大世界进入、回望按钮在位、剧情层打开、STORY 状态、关闭回暂停、回大世界）。
