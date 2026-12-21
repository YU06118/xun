# 《醺》M5 内容数据底稿

纯数据创作课题，只在本目录新增文件，不碰运行期代码。依据 v1.3 立项版计划书、任务书 M5 行、客座职业设定稿；字段对齐 `xun_v13` 现有数据契约。所有数值有 v1.3 行号/表号依据，无法确定的列入 `pending_confirm.md`。

## 一、统计表

| 文件 | 内容 | 总行数（不含表头） | 口径依据 |
| --- | --- | --- | --- |
| areas.csv | 八区 | 8 | 表33；行354/395/436/477/518/559/600/641；表56 |
| npcs.csv | NPC | 33 | 表18/20/22/24/26/28/30/32 |
| dialogues_m5.csv | NPC 开场 + 酒肆夜话 | 57（NPC 开场 33 + 夜话 24） | 行262/1005；各章 NPC 表 |
| sidequests.csv | 支线 | 24（每章 3 条） | 任务书 M5；各章 NPC 支线描述 |
| mobs.csv | 小怪 | 40（每章 5，含精英 1） | 表34；monsters.csv |
| trial_bosses.csv | 主祟/试炼 Boss | 10（八主祟 8 + E3 食面者、E4 食火者占位 2） | 表35；附录G；任务书 E3/E4 |
| rules_32_8.csv | 规则 + 隐藏条文 | 40（基础规则 32 + 隐藏条文 8） | 附录G 行1597-1681 |
| hangye_封坛.csv | 行当三件事 + 封坛 + 夜话解锁 | 8 | 表16；附录G；行259/261/262/1004/1005 |
| minigames.csv | 副玩法 | 3（钓鱼/种田/酒令大骰） | 行1079-1081 |
| minigames.md | 副玩法规则与数值占位 | — | 行1077-1081；成就7/12/15/41 |
| economy.csv | 产消平衡草表 | 12 | 表51/52；loot.csv/shop.csv；行997-1001 |
| pending_confirm.md | 待确认清单 | 26 条 + 已做假设 | — |

## 二、与 v13 现有表的并入方式

| M5 底稿文件 | 并入目标（xun_v13） | 方式 | 字段对照 |
| --- | --- | --- | --- |
| areas.csv | 新增表 `numbers/areas.csv`（worktree 已有区域骨架，字段对齐） | 新增 | area_id ↔ area_id；chapter ↔ chapter；name ↔ name；recommended_level ↔ recommended_level_min/max；seal_boss_ref ↔ boss_id；signature_wine ↔ signature_wine |
| npcs.csv | `story/npcs.csv` | 追加 | npc_id ↔ npc_id；name ↔ name；role ↔ role；area_id ↔ area_id；sidequest_id ↔ quest_id；dialogue_id ↔ dialogue_id |
| dialogues_m5.csv | `story/dialogues.csv` | 追加 | dialogue_id ↔ dialogue_id；speaker ↔ speaker；lines ↔ lines；新增 area_id/chapter/line_type/related_rule/conflicts_with_rule，不影响既有 next_id 列 |
| sidequests.csv | 新增表 `story/sidequests.csv` | 新增（不并入主线 quests.csv） | sidequest_id/chapter/area_id/giver_npc/prerequisite/objective/steps/reward/mainline_cross；与 quests.csv 主线字段分离 |
| mobs.csv | `numbers/monsters.csv` | 追加 | id ↔ id；name ↔ name；region ↔ region；elite ↔ elite；level_range ↔ level_range；attr ↔ attr；skill ↔ desc；loot_id ↔ loot_id；tags ↔ tags；burnable/performable ↔ 同名；新增 frenzy_link（祟醒触发关联） |
| trial_bosses.csv | `numbers/bosses.csv` | 追加 | id ↔ id；name ↔ name；chapter ↔ chapter；region ↔ region；seat ↔ seat；phase ↔ phase；rule_id ↔ rule_id；loot_id ↔ loot_id；wine_tag ↔ wine_tag；新增 technique/weakness/counter_class/residue_drop/mechanic_tags |
| rules_32_8.csv | `rules/rules.csv` | 追加 | rule_id/chapter/truth_type/trigger_event/trigger_cond/delay_sec/penalty_id/text/hidden_clause/break_hint/boss_rule_lock/probe_scene/narrative_role/enforceable/source 与 v13 同名同口径；M5 追加 name（短标签）、penalty（违规后果描述）、is_hidden（是否隐藏）、collect_method（收集方式） |
| hangye_封坛.csv | `rules/ghosts.csv` | 追加 | ghost_id ↔ ghost_id；chapter ↔ chapter；name ↔ name；wine_id ↔ wine_id；role ↔ role；taboo ↔ taboo；action_1/2/3 ↔ 同名；press_line ↔ press_line；press_effect ↔ press_effect；新增 seal_flow_condition/nighttalk_unlock |
| minigames.csv | 新增表 `numbers/minigames.csv` | 新增 | game_id/game_name/type/rule/probability/income/cooldown/realm_link |
| economy.csv | 新增表 `numbers/economy.csv` | 新增（口径参考 loot.csv/shop.csv） | category/item/source/amount_basis/consume_destination/reference_price/balance_note |

## 三、兼容性结论

- 全部 CSV 为 UTF-8 带表头；`trigger_cond` 等 JSON 字符串内含逗号，已用双引号包裹，可被 Python `csv` 正确解析。
- 新表列名尽量沿用 v13 既有列名；M5 新增列只做追加，不改既有列名与顺序。
- 规则 id（R1-01…R8-04、G.1-H…G.8-H）与 v13 rules.csv 口径一致、不重复；伪造规则 G.5-F 不计入 32+8，见 pending_confirm.md 第 21 条。
- 小怪/Boss 掉落 id 复用 v13 loot.csv 既有 id（dao_sui/luo_pi/zhu_xie/wuzhu_xin/xiang_hui/nitaixin/he_sha/hedeng_xin/jiu_zao/jiushi_dan/tie_xie/jiangjun_ling/shan_mao/mengwai_suanpian/yun_si/shiyi_jiuwu），未新造掉落表。
- 残酿名与 ghosts.csv、表52 一致；基础酒名与 wines.csv、表51 一致。

## 四、未引入的旧 v1.10 口径

按任务书要求，未写入旧 v1.10 专属剧情概念：清明、夜渡留影、留影巷酿、醺客影差借影。

说明：R1-03 违规后果描述里的“失魂”沿用 v13 rules.csv 既有报应名（penalty_id=P1_hunpo），不是旧 v1.10 剧情设定；如要统一改名，列入 pending_confirm.md 第 21 条。
