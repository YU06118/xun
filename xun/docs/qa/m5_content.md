# M5 八区内容线 · QA 报告

- 工作树：`/home/user/Doubao/chats/38461253024314370/.work/cloud/wt-m5content`
- 分支：`feat/m5content`（基线 main `b0ece49`）
- 本地提交：见本分支 git log 顶部（未 push、未合并、未打 tag）
- 范围：8 区数据、33 NPC、对话、纸条/笔记、24 条支线、8 套行当与封坛、酒肆夜话、探索度、区域切换、区域面板
- 日期：2026-12-22

## 1. 口径对照

| 任务书/计划书口径 | 本轮实现 | 状态 |
| --- | --- | --- |
| 八区一章一区，区域/章节/主祟/残酿一一映射 | `areas.csv` 8 行，`chapter 1–8`，`boss_id/ghost_id/wine_id` 与 `bosses.csv/ghosts.csv/wines.csv` 引用完整 | 符合 |
| 33 NPC，每章 3–5 人，挂对话 | `npcs.csv` 33 行；`dialogues.csv` 33 条，speaker/lines/next_id 齐全 | 符合 |
| 32 条基础规则纸条 | `notes.csv` 32 行，每条命中 `rules.csv` 规则号 | 符合 |
| 24 条支线，每章 3 条 | `sidequests.csv` 24 行，章节/接取人/步骤/事件/奖励/CP 标记字段齐 | 符合 |
| rules 32 基础 + 8 隐藏 + 1 伪造 G.5-F | `rules.csv` 41 行，拆分 32 / 8 / 1 | 符合 |
| 8 主祟 ghost 行 21 列 | `ghosts.csv` 8 行 21 列（追加 `boss_id`、`relic_text`） | 符合 |
| 主祟锁定规则 8 条 | R1-04、R2-01、R3-01、R4-01、R5-01、R6-02、R7-03、R8-01，`boss_rule_lock` 章节前缀正确 | 符合 |
| 探索度四档 | 0 未到访 / 1 粗探 / 2 深访 / 3 尽览；阈值 0、1、ceil(total·0.5)、total | 符合 |
| 封坛写档（Boss 胜利后） | `GameState.set_sealed(ghost_id)`，重复封坛幂等，随存档往返 | 符合 |
| 区域面板只读：八区/探索/行当/夜话/规则收录/封坛 | `scripts/ui/region_panel.gd`，M 键打开，Esc 关闭，发 `area_selected/panel_closed` | 符合 |
| 旧表留档不删 | 旧 `legacy/{areas,npcs,dialogues,notes}.csv` 改名 `*_v1.csv`，避免 basename 覆盖新表 | 符合 |

### 八区映射

| area_id | 章 | 区域 | boss | ghost | 残酿 | 行当 |
| --- | --- | --- | --- | --- | --- | --- |
| area_01 | 1 | 荒废古村 | b1 | G1 | zao_hun_niang | 剑修 |
| area_02 | 2 | 幽篁迷雾林 | b2 | G2 | wu_huang_chun | 酒修 |
| area_03 | 3 | 破败道观 | b3 | G3 | ni_tai_niang | 体修 |
| area_04 | 4 | 古镇渡口 | b4 | G4 | he_deng_niang | 旁门 |
| area_05 | 5 | 地底酒窖·矿洞 | b5 | G5 | zui_shi_niang | 逐火者 |
| area_06 | 6 | 剑冢古战场 | b6 | G6 | bu_gui_niang | 司烬客 |
| area_07 | 7 | 妖隐山脉 | b7 | G7 | shan_gui_niang | 百戏客 |
| area_08 | 8 | 登天古道 | b8 | G8 | wen_tian_niang | 山鬼客 |

## 2. 数据表与行数

| 文件 | 行数 | 列数 |
| --- | --- | --- |
| `data/numbers/areas.csv` | 8 | 21 |
| `data/story/npcs.csv` | 33 | 10 |
| `data/story/dialogues.csv` | 33 | 4 |
| `data/story/notes.csv` | 32 | 8 |
| `data/story/sidequests.csv` | 24 | 12 |
| `data/rules/ghosts.csv` | 8 | 21 |
| `data/rules/rules.csv` | 41（32 基础 + 8 隐藏 + 1 伪造） | 15 |

支线章节分布：每章 3 条（1–8 章各 3）。
事件集合：`talk_npc / read_note / enemy_killed / wine_drunk / battle_won / explore_mark`。
CP 标记：`sq5_01` 客座·逐火者、`sq6_01` 客座·司烬客、`sq7_01` 客座·百戏客、`sq8_03` 守门人（淮）；`sq4_02` 隐藏支线·醺客（兰）标注在 desc。

## 3. 存档键（GameState.flags，随 to_dict/from_dict 往返，旧档缺字段容错）

- `current_area`：String，当前区域 id；非 String 或空串回落 `area_01`。
- `explore`：`{area_id: {"visited": [标记]}}`；坏类型回落空字典。
- `sealed`：`{ghost_id: true}`；坏类型回落 false。

容错覆盖：坏 `explore` 回落空列表、坏 `sealed` 回落 false、坏 `current_area` 回落默认区、缺表/缺行返回空数组/空字典、空表不崩。

## 4. 测试与校验数字

| 项目 | 结果 |
| --- | --- |
| `tests/test_m5_content.gd` | RESULT pass=467 fail=0（无 SCRIPT ERROR；断言 ≥50 达标） |
| `tools/validate_data.py` | RESULT pass=145 fail=0 |
| `tests/validate_data.gd` | RESULT pass=65 fail=0 |
| `tools/check_localization.py` | pass=877 fail=4 |
| 全量回归（`run_reg.sh`） | total_pass=1920 total_fail=0 script_error=0 |

本地化 4 个 fail 为既有债：`en_US/ja_JP` 缺少历史旧 zh 键（键集合与顺序不一致），与本轮新增 15 个 UI 键无关；本轮 15 键在 zh_CN / en_US / ja_JP / zh_TW 四语均在。`zh_CN` 数据行 214（含表头 215 行），py/gd 两个校验器字面量已同步。

## 5. 实机截图（xvfb opengl3 1920×1080，PNG 仅本地，未入 git）

目录：`/home/user/Doubao/chats/38461253024314370/.work/cloud/wt-m5content/xun/docs/qa/screenshots_m5_content/`

| 文件 | 内容 |
| --- | --- |
| `world_area01.png` | 大世界 area_01 荒废古村，HUD 区域名 + 探索度档位 |
| `region_panel.png` | M 键区域总览面板：八区卡片、探索、行当、夜话、规则收录、封坛位；area_02 夜话带「与规则簿记载相左」标记 |
| `world_area02.png` | 切换 area_02 幽篁迷雾林，HUD 区域名与 NPC 在位 |
| `world_area04.png` | 切换 area_04 古镇渡口 |
| `npc_dialogue.png` | 走近 NPC 触发对话框（摆渡老艄，1/3 页） |
| `boss_battle.png` | 主祟战 b1：强敌挡路横幅、Boss 血条、压祟句 |

探针结果：PROBE RESULT pass=9 fail=0，0 SCRIPT ERROR。FPS 仅作冒烟参考，不作独显性能结论。

## 6. 默认奖励数值（底稿未定，占位）

- 24 条支线奖励统一占位：**浮生钱×30；经验×20**。
- 主线样例 `q1_main` 奖励维持原有「浮生钱×50；糟魂酿线索」未改。
- 占位数值待计划书/数值表定稿后回填 `sidequests.csv`，脚本不写死奖励。

## 7. P2 遗留

- 客座职业线 / 隐藏支线的署名（鸣、兰、淮）目前仅部分落在 `cp_flag`，`sq4_02`（兰·醺客）标注在 desc；完整客座/隐藏/守门人归属需对照计划书 §4 与客座职业设定稿复核。
- 区域面板规则收录计数按章节统计已收录规则数；规则簿逐规则标注/收录交互沿用既有 RuleManager 口径，未在本轮扩展。
- 夜话冲突仅保留 area_02 / R2-01 一条；其余章节夜话是否需要再设相左条目，待文案定稿。
- 探索标记来源（NPC 交谈、读纸条、隐藏物）当前通用 `explore_mark`，隐藏物系统接入后再细化标记类型。
- 既有本地化债 4 条（en/ja 缺旧 zh 键）未在本轮处理。

## 8. 待哲确认项

1. 支线奖励「浮生钱×30 / 经验×20」是否定稿，还是按章节/难度分档。
2. 客座、隐藏、守门人支线的 CP 署名与归属是否以计划书 §4 为准，需要补全 `cp_flag`。
3. 八区行当命名（剑修/酒修/体修/旁门/逐火者/司烬客/百戏客/山鬼客）是否与 §8 行当表一致。
4. 夜话冲突条目是否只保留 area_02 一条，其余章节是否补充。
5. 探索度四档阈值（0 / 1 / 50% / 100%）是否符合 M5-S1 区域开放口径。
