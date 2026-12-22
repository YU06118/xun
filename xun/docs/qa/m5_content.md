# M5 八区内容线 · QA 报告

- 工作树：`/home/user/Doubao/chats/38461253024314370/.work/cloud/wt-m5content`
- 分支：`feat/m5-content`（基线 main `b0ece49`）
- 本地提交：见本分支 git log 顶部（未 push、未合并、未打 tag）
- 范围：8 区数据、33 NPC、对话、纸条/笔记、24 条支线、8 套行当与封坛、酒肆夜话、探索度、区域切换、区域面板
- 权威口径：主计划书 v1.13（SHA256 `44899073…82ab2`），第七/八章内容与 v1.12 一致，本轮按 v1.13 追加口径（格挡/空中翻滚、成就 45、弹反清零）落地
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
| 区域开放闸门（M5-S1 未开放不可前往） | `area_01` 默认开放；第 n 章区需前一区主祟（G n-1）封坛后解锁；`switch_area` 与面板选中均校验，未开放提示并留在本区 | 符合 |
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
| area_07 | 7 | 妖隐山脉 | b7（主祟位）+ b7h（淮占位） | G7 | shan_gui_niang | 守岭人 |
| area_08 | 8 | 登天古道 | b8 | G8 | wen_tian_niang | 守瞳人 |

> 行当列以 `ghosts.csv` 的 `role` 为准；`areas.csv` 的 `role_name` 列仍混装流派/客座，语义问题见第 7 节遗留。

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

其余 20 条支线 `cp_flag` 留空。v1.13 口径下淮署名归第 7 章章末终章 Boss 占位（`b7h`），不再挂第 8 章支线；原 `sq8_03` 的「淮｜守门人·淮」标记已移除。

### NPC 姓名 / 身份对齐计划书 §4.2–4.8

R1 保持计划原名：陈老栓、阿寿、白五、老周、青阳子。R2–R8 按计划书 NPC 表回填 `npcs.csv` 的 `name/role/description`，并同步 `dialogues.csv` speaker、`sidequests.csv` 标题/目标/步骤/描述、`areas.csv` 酒肆夜话称谓。

| 章 | NPC（npc_id 尾段） | 计划书姓名 | 身份 |
| --- | --- | --- | --- |
| 2 | linpo | 竹婆 | 看林人 |
| 2 | kanchai | 瘸腿老吴 | 猎户 |
| 2 | caoyao | 阿萝 | 采药女 |
| 2 | shoulin | 小竹 | 竹灵小孩 |
| 3 | gu | 玄诚道长 | 观主 |
| 3 | yadi | 阿灰 | 守炉童子 |
| 3 | jiang | 赤阳 | 疯道士 |
| 3 | qigai | 柳娘 | 香客 |
| 4 | shao | 老渡 | 船夫 |
| 4 | tong | 灯婆 | 河灯铺老婆婆 |
| 4 | xiyi | 三娘 | 酒肆老板娘 |
| 4 | shang | 半仙 | 说书人 |
| 5 | kuang | 石老黑 | 矿头 |
| 5 | huofu | 阿酿 | 年轻酿酒师 |
| 5 | laoku | 独眼七 | 守窖老兵 |
| 5 | taofu | 金算盘 | 地下酒商 |
| 6 | baizu | 青锋 | 剑灵少年 |
| 6 | laobing | 赵哑子 | 老兵 |
| 6 | furen | 苏婆婆 | 军医 |
| 6 | shuoshu | 老铁 | 扫碑人 |
| 7 | humian | 阿狸 | 白狐少女 |
| 7 | liehu | 狼七 | 守山口 |
| 7 | miaozhu | 槐公 | 老树妖 |
| 7 | sheng | 鹿婆婆 | 鹿妖老人 |
| 8 | shoubei | 扫阶人「无名」 | 扫灰老仆 |
| 8 | lvzhe | 问碑翁 | 守碑老人 |
| 8 | zhike | 道侣残影 | 仙人道侣残影 |
| 8 | shoumen | 醒者残影 | 上一任醒者残影（二周目隐藏出身线索） |

v1.13 口径下第 8 章旧 NPC 无脸引路人、枯禅、守门人·淮已移出正文；醒者残影本轮已占 `npc_08_shoumen` 槽位，二周目触发条件接入后再细化演出。

## 3. 存档键（GameState.flags，随 to_dict/from_dict 往返，旧档缺字段容错）

- `current_area`：String，当前区域 id；非 String 或空串回落 `area_01`。
- `explore`：`{area_id: {"visited": [标记]}}`；坏类型回落空字典。
- `sealed`：`{ghost_id: true}`；坏类型回落 false。

容错覆盖：坏 `explore` 回落空列表、坏 `sealed` 回落 false、坏 `current_area` 回落默认区、缺表/缺行返回空数组/空字典、空表不崩。

## 4. 测试与校验数字

| 项目 | 结果 |
| --- | --- |
| `tests/test_m5_content.gd` | RESULT pass=601 fail=0（无 SCRIPT ERROR） |
| `tools/validate_data.py` | RESULT pass=146 fail=0 |
| `tests/validate_data.gd` | RESULT pass=65 fail=0 |
| `tools/check_localization.py` | pass=877 fail=4 |
| 全量回归（`run_reg.sh`） | v1.13 收尾复跑：total_pass=2054 total_fail=0 script_error=0，全测试文件（含 validate_data.gd 65/0）通过；`test_m5_content.gd` 601/0、`test_m4_6_equipment.gd` 156/0、`test_m3b_world.gd` 25/0、`test_m3c_brewing_panel.gd` 15/0。此前改版后首轮采样曾有 13 个 fail：1 个法宝表行数断言（6→7，已随天门瞳修正为 7），12 个为 `test_m3b_world.gd` 并发帧计时抖动（单跑 25/0，连跑 3 次全绿），本轮复跑未复现 |

本地化 4 个 fail 为既有债：`en_US/ja_JP` 缺少历史旧 zh 键（键集合与顺序不一致），与本轮改动无关；本轮 v1.13 新名（扫阶人「无名」/问碑翁/守瞳人/问天·天门一目/问天眼核/天门瞳）未进本地化 CSV，运行时回落 zh 表文案。`zh_CN` 数据行 214（含表头 215 行），py/gd 两个校验器字面量已同步。

## 4.1 v1.13 改版对照表（改版前 → 改版后）

依据《醺·v1.13 第七章与第八章改版交接说明》与主计划书 v1.13（SHA256 `44899073…82ab2`），本轮在 `feat/m5-content` 收尾 commit 上落地。v1.13 第七/八章内容与 v1.12 一致，追加空中翻滚、通用格挡两项动作特性的文案与口径清理：

| 范围 | v1.11 旧口径（改版前） | v1.13 新口径（本轮实现） | 落点 |
| --- | --- | --- | --- |
| 第七章 Boss | 单一 Boss 梦外大将 | 双 Boss：梦外大将（主祟位 b7）→ 淮（章末终章 Boss，占位 b7h） | `bosses.csv` 增 `b7h`（chapter 7 / seat `sub`，HP/数值/掉落/酒/规则锁/成就/演出全空或占位）；`enemy_tags.csv` 增 b7h 占位行 |
| 第七章淮设定 | 旧第八章守门人·淮设定残留 | 全部占位，待《第七章章末 Boss 设定集》；不写身份/阶段/招式/数值/掉落/规则锁/台词 | `b7h.desc`；`ghosts.csv` G7 `press_effect` 追加「对章末 Boss 淮的效果待设定集确定」 |
| 第八章章末 Boss | 守门人·淮（上一世的自己） | 问天·天门一目（主祟「问天」现形，不借人脸） | `bosses.csv` b8 整行替换；三阶段：问名（三答案球一真两假）→ 涂字（四问柱辨原句）→ 开眼（四层眼睑眼核，大招四/客座第二大招破局） |
| 第八章行当 | 守门人；忌讳拆开纸鹤；压祟句天门前不说谎 | 守瞳人；忌讳闭眼对天门许愿；压祟句只答所问，不答所求 | `ghosts.csv` G8 整行替换（role/taboo/taboo_event/taboo_cond/action_1~3/press_line/press_effect/frenzy_behavior） |
| 第八章三件事 | 望乡台上香 / 放一只纸鹤 / 天门前供酒 | 望乡台上香 / 扶正倒悬宫殿的三盏长明灯 / 天门前供酒 | `ghosts.csv` G8 `action_1/2/3`：`incense_wangxiang / upright_long_lamps / gate_offering` |
| 第八章 Boss 掉落 | 上一世的旧物（`shiyi_jiuwu`） | 问天眼核、浮生钱、概率掉法宝「天门瞳」 | `loot.csv` 删 `shiyi_jiuwu`，增 `wentian_yanhe`（材料）、`tianmen_tong`（法宝）；`artifacts.csv` 增 `tianmen_tong`；`monsters.csv` m8_5 精英掉落改 `yun_si` |
| 第八章 NPC | 无脸引路人、枯禅、道侣残影、守门人·淮 | 扫阶人「无名」、问碑翁、道侣残影、醒者残影 | `npcs.csv` / `dialogues.csv` / `sidequests.csv` 四行同步；旧称谓与旧支线名全部替换 |
| R8-01 破法 | 每段石阶可留纸鹤标记 | 每段石阶可留酒渍或刻痕标记；不再提纸鹤 | `rules.csv` R8-01 break_hint；`notes.csv` note_8_03 标题/描述改石壁刻字 |
| R8-02 叙事 | 那个自己是上一世想醒的人 | 上一世留在石阶上的旧影，不是第二个残魂；真身已与醒者后手合成菸劇 | `rules.csv` R8-02 narrative_role |
| R8-03 报应 | 被判定愿意醒，梦送回上一段 | 拉进「假醒」白光 10 秒、回到上一个香炉点并叠收名；原句不答 | `rules.csv` R8-03 narrative_role |
| R8-04 分歧 | 四结局分歧 | 结局分歧（一周目三基础结局，二周目真结局） | `rules.csv` R8-04 break_hint |
| 淮署名 | `sq8_03` 淮｜守门人·淮 | 淮归第 7 章章末终章 Boss 占位；第 8 章支线 cp_flag 留空 | `sidequests.csv` sq8_03 cp_flag 清空；b7h 占位行承载归属 |
| 忘川醪用途 | 剧情限定，普通战斗不能随便喝 | 只能带入第 8 章战斗（含一谎蛇精英与问天·天门一目）与二周目隐藏奖励，不能带入前 7 章（含淮）与挑战重打 | `wines.csv` 忘川醪 desc |
| 防御动作称呼 | 弹反 / 格挡可硬吃一次 / 无名剑客容易被弹反 | 全文统一「格挡」；R6-02 破法=按住格挡键正面挡下这一次冲锋；无名剑客=容易被格挡 | `rules.csv` R6-02 break_hint；`monsters.csv`/`enemy_tags.csv` m6_4；`audio_manifest.csv` 旧弹反音源标签改格挡 |
| 成就总数 | 44 行（缺夜渡留影隐藏成就） | 45 个：主线/系统 44 + 隐藏「四人同归」1（夜渡留影三守夜人生还） | `legacy/achievements.csv` 增 `ach_siyuan`；py/gd 校验行数契约 44→45 |
| v1.13 动作特性 | 闪避仅地面翻滚；无独立格挡动作；手柄大招 LB | 空中翻滚（复用 dodge，离地 1 次、二段跳不刷新、落地/抓边/站平台重置，同难度无敌帧）；通用格挡（左 Shift / LB，正面普伤 −70%、移速 −45%，不挡背击/规则报应/红光）；手柄大招改 R3 | 机制实现与 `block` 输入动作、手柄 LB/R3 映射属 M1 动作系统轮次，见第 7 节遗留；本轮完成数据文案侧口径 |
| 主线 Boss 总数 | 8 场 | 9 场（8 只主祟 + 第 7 章章末淮占位） | `bosses.csv` 11 行（8 main + 1 sub 占位 + 2 trial）；校验器行数契约同步 |

未改动：八主祟（换脸/回头/睁眼/照河/泡酒/不归/借路/问天）、八残酿、八行当其余七行、R7 规则 R7-01~04 与 G.7-H、四结局与二周目真结局结构。

### 交接说明第 5 节验收清单（逐项勾选）

| 验收项 | 结果 | 依据 |
| --- | --- | --- |
| 第 7 章 Boss 顺序为梦外大将 → 淮；淮无未确认身份/阶段/招式/数值/掉落/规则锁/台词 | ✅ 通过 | `b7` main 既有内容保留；`b7h` sub 占位，loot_id/wine_tag/rule_id 空，HP/atk/def/exp=0，desc 标注占位待设定集 |
| 第 8 章章末 Boss 为问天·天门一目，三阶段可完整走通并进天门问答 | ⚠️ 数据层通过，战斗机制另有人做 | b8 行三阶段文案落表；三阶段战斗代码机制不在本轮范围 |
| R8-01 不再提纸鹤；R8-02/03/04 与 G.8-H 正确显示 | ✅ 通过 | `rules.csv` R8-01~04、G.8-H 按 v1.13 重写；`notes.csv` 同步 |
| 第 8 章行当显示守瞳人，忌讳/三件事/压祟句与数据表一致 | ✅ 通过 | `ghosts.csv` G8 role=守瞳人，忌讳=闭眼对天门许愿，三件事=上香/正灯/供酒，压祟句=只答所问，不答所求 |
| 第 8 章不再出现无脸引路人、枯禅、守门人行当、纸鹤行当、天门前不说谎（压祟句）、复制流派、上一世的旧物 | ✅ 通过 | 全表 grep 旧词：R8 NPC/支线/对话/鬼怪/掉落无残留；R8-04 规则原文「天门前不说谎」为计划书保留的条文，非旧压祟句 |
| 忘川醪只能带入第 8 章战斗与二周目隐藏奖励，不能带入前 7 章（含淮）与挑战重打 | ✅ 通过 | `wines.csv` 忘川醪 desc 写明限制 |
| 全文「弹反」清零；R6-02 改按住格挡键正面挡下冲锋；无名剑客改容易被格挡 | ✅ 通过 | `rules.csv`/`monsters.csv`/`enemy_tags.csv`/`audio_manifest.csv`/`generate_audio.py`/`README.md` 已改；数据表与源码 grep 无「弹反」残留，历史留档 `docs/handoff/specs/*v1.3*` 与编译产物 `.translation` 不处理 |
| 成就总数 45（主线/系统 44 + 隐藏 1） | ✅ 通过 | `achievements.csv` 45 行，含隐藏成就「四人同归」；校验器契约同步 45 |
| 空中翻滚 / 通用格挡机制、`block` 输入动作、手柄 LB 格挡与 R3 大招映射 | ⚠️ 待 M1 动作系统轮次 | 本轮为 M5 内容线，未实现动作机制与控制器事件；数据文案口径已按 v1.13 对齐 |
| 三语文案、成就、图鉴、CREDITS 与附录口径一致 | ⚠️ 部分通过 | 数据表/图鉴引用已同步；本地化 CSV 未为新名单独加键（回落 zh）；成就表无旧 R8 条目；CREDITS 署名位随 b7h 占位 |
| 主计划书版本记录保留 v1.7/v1.8 历史，当前实现以 v1.13 为准 | ✅ 通过 | 本轮未改历史 changelog；旧 `legacy/*_v1.csv` 留档不删 |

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
- `tests/test_m3c_brewing_panel.gd` 批量回归偶发 11 个 fail，单跑 15/0，另一次批量全绿；归因为并发帧计时抖动，非本轮 M5 改动引入。
- `role_name` 列语义混装：基础流派（剑修/酒修/体修/旁门）与客座行当（逐火者/司烬客/百戏客/山鬼客）同列，「流派 vs 行当」口径待与 §8 行当表对齐；「山鬼客」命名待哲确认。
- 8 区残酿（`zao_hun_niang / wu_huang_chun / ni_tai_niang / he_deng_niang / zui_shi_niang / bu_gui_niang / shan_gui_niang / wen_tian_niang`）目前只在 areas/ghosts 引用，未入 `wines.csv` 酒表，待残酿/酒库存系统接入。
- 实机截图 `world_area01.png` 存在空卡片、村景白盒，属探针/视觉打磨问题，未在本轮修。
- 第 8 章「醒者残影」为二周目隐藏出身触发角色，本轮无 NPC 槽位，留待二周目内容接入。
- v1.13 动作特性（空中翻滚、通用格挡、`block` 输入动作、手柄 LB 格挡与 R3 大招映射）机制实现与控制器事件归 M0/M1 动作系统轮次；本轮 M5 只做数据/文案口径，数据表与源码「弹反」已清零改「格挡」。现状 `input_setup.gd` 仅注册键鼠键位，无手柄事件；`press_line`（C/RT）、`block`（左 Shift/LB）动作尚未注册，`attack` 仅有鼠标左键，均留待动作系统轮次补齐。
- 已整改：原 `world_area.gd` 硬编码 `GM_CHAPTER=1`，主祟/行当调用改为按当前区章节 `_current_chapter()` 取值；面板/HUD 探索/行当/规则/夜话/区域标签改走 `dt.t()` 既有本地化键。

## 8. 待哲确认项

1. ~~支线奖励按章节/难度分档~~ 已拍板：低 20/10、中 40/25、高 70/50（见第 6 节）。
2. ~~客座、隐藏、守门人支线 CP 署名补全~~ 已按计划书 §4 落地（见第 2 节 cp_flag 表）；cp_flag 文案格式（`署名｜类别·职业`）如哲有偏好可再调。
3. 八区行当命名（剑修/酒修/体修/旁门/逐火者/司烬客/百戏客/山鬼客）是否与 §8 行当表一致。
4. ~~夜话冲突条目是否只保留 area_02 一条~~ 已拍板：仅保留 area_02/R2-01 一条。
5. ~~探索度四档阈值~~ 已拍板：0 / 30% / 70% / 100%。
