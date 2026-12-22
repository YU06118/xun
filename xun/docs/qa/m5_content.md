# M5 八区内容线 · QA 报告

- 工作树：`/home/user/Doubao/chats/38461253024314370/.work/cloud/wt-m5content`
- 分支：`feat/m5-content`（基线 main `b0ece49`）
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
| 探索度四档 | 0 未到访 / 1 粗探 / 2 深访 / 3 尽览；阈值 0、30%、70%、100%（集中在 `GameState.explore_tier`） | 符合（已拍板口径） |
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
CP 标记（`cp_flag`，已按计划书 §4 与客座职业设定稿补全）：

| 支线 | cp_flag | 归属 |
| --- | --- | --- |
| `sq4_02` | 兰｜隐藏·醺客（夜渡留影） | 兰：第 4 章隐藏支线副本「夜渡留影」原案，守影人「醺客」 |
| `sq5_01` | 鸣｜客座·逐火者 | 鸣：客座职业原案「逐火者」 |
| `sq6_01` | 鸣｜客座·司烬客 | 鸣：客座职业原案（司烬客，原案逐火者） |
| `sq7_01` | 鸣｜客座·百戏客 | 鸣：客座职业原案（百戏客，原案小丑/无面戏） |
| `sq8_03` | 淮｜守门人·淮 | 淮：第 8 章最终 Boss「守门人·淮」人物原型 |

其余 19 条支线 `cp_flag` 留空。

## 3. 存档键（GameState.flags，随 to_dict/from_dict 往返，旧档缺字段容错）

- `current_area`：String，当前区域 id；非 String 或空串回落 `area_01`。
- `explore`：`{area_id: {"visited": [标记]}}`；坏类型回落空字典。
- `sealed`：`{ghost_id: true}`；坏类型回落 false。

容错覆盖：坏 `explore` 回落空列表、坏 `sealed` 回落 false、坏 `current_area` 回落默认区、缺表/缺行返回空数组/空字典、空表不崩。

## 4. 测试与校验数字

| 项目 | 结果 |
| --- | --- |
| `tests/test_m5_content.gd` | RESULT pass=515 fail=0（无 SCRIPT ERROR） |
| `tools/validate_data.py` | RESULT pass=145 fail=0 |
| `tests/validate_data.gd` | RESULT pass=65 fail=0 |
| `tools/check_localization.py` | pass=877 fail=4 |
| 全量回归（`run_reg.sh`） | total_pass=1957 total_fail=11 script_error=0；11 个 fail 全部来自 `tests/test_m3c_brewing_panel.gd`，为既有债，与本轮 M5 改动无关（已 stash 对照确认） |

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

## 6. 支线奖励分档（已由哲拍板）

24 条支线按章节分三档，数值只写在 `data/story/sidequests.csv` 的 `reward` 列，领奖脚本不写死档位；解析兼容旧格式，空串 / 非数字 / 未知文本容错不崩。

| 档位 | 章节 | 浮生钱 | 经验 | 覆盖支线 |
| --- | --- | --- | --- | --- |
| 低 | 第 1–2 章 | 20 | 10 | sq1_01 / 02 / 03、sq2_01 / 02 / 03 |
| 中 | 第 3–5 章 | 40 | 25 | sq3_01 / 02 / 03、sq4_01 / 02 / 03、sq5_01 / 02 / 03 |
| 高 | 第 6–8 章 | 70 | 50 | sq6_01 / 02 / 03、sq7_01 / 02 / 03、sq8_01 / 02 / 03 |

边界章节：第 2 章走低档、第 3 章走中档、第 5 章走中档、第 6 章走高档。

旧口径对照：第一批占位为统一 **浮生钱×30；经验×20**，已被上表三档替换。主线样例 `q1_main` 奖励维持原有「浮生钱×50；糟魂酿线索」未改。

## 7. 遗留与待复核

- 区域面板规则收录计数按章节统计已收录规则数；规则簿逐规则标注/收录交互沿用既有 RuleManager 口径，未在本轮扩展。
- 夜话冲突：已拍板仅保留 area_02 / R2-01 一条，其余章节不硬加。
- 探索标记来源（NPC 交谈、读纸条、隐藏物）当前通用 `explore_mark`，隐藏物系统接入后再细化标记类型。
- 既有本地化债 4 条（en/ja 缺旧 zh 键）未在本轮处理。
- `tests/test_m3c_brewing_panel.gd` 11 个 fail 为既有债，非本轮 M5 改动引入（stash 对照复现）。

## 8. 待哲确认项

1. ~~支线奖励按章节/难度分档~~ 已拍板：低 20/10、中 40/25、高 70/50（见第 6 节）。
2. ~~客座、隐藏、守门人支线 CP 署名补全~~ 已按计划书 §4 落地（见第 2 节 cp_flag 表）；cp_flag 文案格式（`署名｜类别·职业`）如哲有偏好可再调。
3. 八区行当命名（剑修/酒修/体修/旁门/逐火者/司烬客/百戏客/山鬼客）是否与 §8 行当表一致。
4. ~~夜话冲突条目是否只保留 area_02 一条~~ 已拍板：仅保留 area_02/R2-01 一条。
5. ~~探索度四档阈值~~ 已拍板：0 / 30% / 70% / 100%。
