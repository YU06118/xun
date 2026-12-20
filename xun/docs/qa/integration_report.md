# 整合报告（主对话）

## 0. v0.2 画质升级轮（2026-12-20 晚）

**用户反馈**：上一版画面「太粗制滥造」，要求「画面一定要非常精细」。

### 0.1 本轮改动
| 模块 | 内容 | 负责人 |
| --- | --- | --- |
| 美术素材 | 62 张程序化生成 PNG（tiles 6 / chars 22 / props 15 / ui 18 / keyart 1）+ 7 个确定性生成脚本；`docs/art/visual_style.md` + `asset_ledger.md` | art |
| 大世界 | 4 层画布（静态 SubViewport 烘焙 2600×1800 单贴图 / 动态 / 实体 y 排序 / 前景氛围）；精细古村绘制 + 贴图优先加载 + 程序化精细回退；实测 60fps | world |
| 角色/战斗 | 主角 4 向行走/待机/攻击精灵表自动探测；精细战斗场景（祠堂夜景、灯笼、萤火、暗角）、6 类敌人造型、攻击预警、伤害书法数字、Boss 横幅、震屏与粒子 | actors |
| UI | 运行时加载系统行楷/楷体（不打包字体）；漆器/水墨面板、菜单关键图、金属边血条、酒葫芦醉意条、卷轴任务追踪、五页签漆器面板、卷轴对话框、暂停菜单 | ui |
| 氛围后处理 | `XunAtmosphere`（CanvasLayer 4）：暗角/颗粒/宣纸纹/醉意重影模糊/报应红边/低血量红晕 + 浮尘萤光落叶薄雾粒子，按状态调档 | fx |
| 合并 | `main.gd` 接入 `Atmosphere` 节点并在 7 个状态切换点调用 `set_mode` | lead |
| QA 修复 | QA-01（受击后 HUD 血量）：player 扣血/回血同步发 `stat_changed`；QA-02（读档回满）：`reset_world(preserve_vitals := true)` 保留 HP/MP，`reset_state(pos, preserve_vitals)`；QA-03（对话结束按键被翻滚消费）：`_on_dialogue_finished` 延迟 2 帧恢复输入；QA-04/07（醉意每帧发信号触发面板整页重建）：`set_intoxication(silent)` 生效、HUD `_process` 自行同步醉意条；QA-05（q1_02 被同一场战斗提前完成）：`call_deferred` 接取第二任务 | lead |

### 0.2 本轮验证
| 测试 | 结果 |
| --- | --- |
| test_player | 52/52 |
| test_world | 86/86（新增 preserve_vitals 两项断言） |
| test_ui | 48/48 |
| test_battle | 39/39 |
| run_smoke | 36/36 |
| test_fx | 46/46 |
| test_world_visual | 36/36（headless）；真实渲染 37/37 |
| test_actor_visual | 77/77 |
| 主场景 headless `--quit-after 120` | 无脚本错误 |
| 渲染截图（`tests/capture_shots.gd`，opengl3 1280×720） | 6 张已更新并人工审阅：菜单/世界/纸条对话/酒糟池/系统面板规矩页/战斗 |

### 0.3 已知遗留
- QA-06（读档后遭遇点复活、已读纸条清空）按低优先级登记，未改。
- HUD 自绘暗角与 FX 暗角叠加，边角略深（目视可接受）。
- 视觉细节以 `docs/qa/visual_review.md`（视觉质检轮）为准。

### 0.4 视觉质检（visual-qa）问题处理结果（lead 修复）
| 编号 | 级别 | 问题 | 处理 |
| --- | --- | --- | --- |
| VQ-01 | P0 | Boss 血条右侧 HP 数值出屏被裁 | `battle_enemy.gd`：数值改到血条左侧右对齐并放大到 10 号；720p 复核 `20_boss_banner.png` 不再裁切 |
| VQ-02 | P1 | 对话时左下醉意 HUD 被对话框压住透出 | `hud.gd` 新增 `set_intox_visible()`；`main.gd` 进入对话隐藏、回到世界恢复；复核 `06_note_dialogue.png` 左下已干净 |
| VQ-03 | P1 | 3 只假人并排时名字/血条/伤害数字叠成一团 | `battle_enemy.gd` 新增 `plate_row` 名牌错层（每行抬高 16px）+ 受击瞬间隐去名字；`battle_manager.gd` 生成时按 `i % 3` 赋行号、伤害/击杀飘字上移并按行错开；复核 `18_battle_hit.png` 可读 |
| VQ-04 | P1 | 任务页奖励行重复 | `system_panel.gd`：仅在 exp/money 均为 0 时用 `reward_text` 兜底；复核 `11_panel_quest.png` 只显示「经验 +200 浮生钱 +100」 |
| VQ-05 | P1 | 战斗帧率 31–46fps | 定位到 `BackdropLayer` 每帧重放整幅矢量背景；改为 `SubViewport` 离屏烘焙 1600×900 贴图一次（headless 自动回退直接绘制）。实测：战斗 idle 从约 33fps 提升到 **58–61fps**；世界 idle 57–60fps（RTX 3050 Laptop，opengl3，1280×720，`--disable-vsync`） |
| VQ-11 | P2 | 暂停时背景 HUD 透出 | `main.gd` 暂停/面板时 `hud.set_dimmed(true)`（整层压到 25% 透明度），恢复时还原 |

未处理（登记为后续 P2）：VQ-06（720p 小字）、VQ-07（Boss 受击闪白）、VQ-08（醉意重影幅度）、VQ-09/10（世界标签与老槐树红布条密度）、VQ-12/13。
修复后全量复跑：player 52 / world 86 / ui 48 / battle 39 / run_smoke 36 / test_fx 46 / test_world_visual 36 / test_actor_visual 77 全部通过；720p 与 1080p 全套 21 张截图已重出（`docs/qa/screenshots_v2/`）。

---

## 1. 第一轮（M1 骨架）整合报告

> 日期：2026-12-20 ｜ 阶段：M1 游戏骨架（v0.1 骨架版）整合与首轮验证

## 1. 结论

真实工程已可启动并跑通核心闭环：

**主菜单 → 荒废古村探索（读纸条/与 NPC 交谈/酒糟池饮酒/土地庙消账）→ 遭遇田埂假人进入独立战斗 → 击杀结算回到世界 → 任务完成 → Tab 系统面板（五页签）→ Esc 暂停存读档 → 继续。**

- 主场景 `res://scenes/main.tscn` 已在 Godot 4.8 headless 下启动，无脚本错误。
- 集成冒烟 `tests/run_smoke.gd`：**36/36 通过**。
- 子代理自测在主工程复跑：player **52/52**、world **84/84**、ui **48/48**、battle **39/39**，全部 exit=0。
- 带渲染截图 6 张已验证（`docs/qa/screenshots/`）：主菜单、世界开场、纸条对话、酒糟池饮酒、系统面板规矩页、战斗场景。

## 2. 主对话整合时修正的问题

| # | 问题 | 位置 | 处理 |
| --- | --- | --- | --- |
| 1 | `INDEX_PATH` 未声明导致 DataTables 解析失败（阻塞所有 autoload） | `scripts/autoload/data_tables.gd` | 补 `const INDEX_PATH := "res://data/index.json"` |
| 2 | 新增 `scripts/main.gd` + `scenes/main.tscn`（契约 4.5） | 新增 | 状态机 MENU/WORLD/BATTLE/DIALOGUE/PANEL/PAUSE；酒/土地庙/任务/面板/存读档接线 |
| 3 | 战斗内醉意双倍衰减（GameState 每 4 秒 −1 + BattleManager 每 8 秒 −1） | `game_state.gd` + `battle_manager.gd` | GameState 增加 `in_battle` 标记，战斗中由 BattleManager 接管 |
| 4 | 规则簿缺出处拆分与旁证线索（UI 显示 `旁证：·[]`） | `rule_manager.gd` | 收录时按 `；` 拆分 source 并去重；`get_journal_entries()` 合并 CSV `clues` |
| 5 | 菸劇字幕重复前缀「菸劇 菸劇：」 | `main.gd` 系统台词 | HUD 自带「菸劇」前缀，台词去掉重复前缀 |
| 6 | Toast 与右侧任务追踪重叠 | `scripts/ui/hud.gd` `_build_toast_box` | Toast 下移到 y=440（任务面板下方） |
| 7 | 战斗敌人出生点离玩家过远，进场看不到敌人 | `battle_manager.gd` `_spawn_enemies` | 普通怪出生点移到玩家前方 (520~640, 450±)；Boss 移到 (900,450) |
| 8 | Godot 把 `data/**/*.csv` 当翻译表导入（110 个 `.translation` + 大量 locale 警告） | `data/**/*.csv.import` | 写入 `importer="keep"`（附 `source_file`），不再生成 translation；`tools/build_data.py` 重建 CSV 后需补回 `.import`（见 §5） |

> 事故记录与恢复：整合中一次清理 `.import` 的命令（`-Include` 与 `-LiteralPath` 混用）误删了 14 个 CSV 与 `index.json`；已用 `tools/build_data.py` 完整重建（14 表 259 行，`validate_data.py` 0 错误 0 警告），并重跑全部测试通过。

## 3. 当前验证结果

| 测试 | 命令（`godot` = `D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe`） | 结果 |
| --- | --- | --- |
| 集成冒烟 | `--headless --path xun --script res://tests/run_smoke.gd` | pass=36 fail=0 |
| 玩家单测 | `--script res://tests/test_player.gd` | passed=52 failed=0 |
| 世界单测 | `--script res://tests/test_world.gd` | passed=84 failed=0 |
| UI 单测 | `--script res://tests/test_ui.gd` | checks=48 failures=0 |
| 战斗单测 | `--script res://tests/test_battle.gd` | 39/39 PASS（其中「缺 Boss 表回退默认值」用例会打印预期 warning） |
| 主场景启动 | `--headless --path xun --quit-after 180` | 无脚本报错 |
| 数据校验 | `python tools/validate_data.py` | 14 表 259 行，规则 32+8+1，0 错误 0 警告 |
| 渲染截图 | `--path xun --rendering-driver opengl3 --resolution 1280x720 --script res://tests/capture_shots.gd` | 6 张已生成并人工检查 |

## 4. 已知问题 / 留给 QA 与后续

1. **headless 下的 `--script` 不注册 autoload 全局名**：单测须用 `root.get_node_or_null("GameState")` 访问单例（现有测试已如此）。
2. **运行时 `user://` 警告**：当前环境 `APPDATA` 为空时 Godot 回退到 `./Godot`（工程根下），会在 `xun/Godot/` 生成用户目录与开启时打印 `Can't create shader cache folder` / `Could not open 'user://'`。设置 `APPDATA` 后正常；建议 QA 运行时显式设置 `$env:APPDATA`，不要把 `xun/Godot/` 当源码提交（已加入 .gitignore）。
3. **天气/昼夜/大地图/技能 QER/大招 X/道具 1-4** 未接线：HUD 占位、M 键提示「大地图将在 M2 开放」，QER/X/1-4 在当前骨架中无动作（符合 M1 范围）。
4. **选角、酿酒、钓鱼、种田、骰子、八区自由切换** 未实现（骨架仅第一区可玩，八区数据齐全）。
5. **规则判定**：世界中已接线 R1-03（酒糟池饮酒触发报应，土地庙可消账）与 R1-01/R1-02/R1-04 的收录；其余触发条件（跟村民走、夜里出门、第二个月亮等）未做世界侧判定，属 M5 内容。
6. **战斗酒类特攻**：`GameState.flags["battle_active_wine"]` 由 Main 在饮酒时写入，战斗结算读取；闪避/翻滚已有；技能未做。
7. **掉落的 `drop_item` 文案**：战斗结算只累加物品，未在获胜 Toast 中列出。
8. `test_world.gd` 部分断言依赖 world 私有字段（`_notes` 等），仅测试用，不影响游戏。

## 5. QA 复现步骤（建议）

在 `xun` 工程根、设置好 `$env:APPDATA` 后：

1. 复跑上表全部命令，确认退出码为 0。
2. 运行 `--headless --path xun --quit-after 300` 检查启动日志无脚本错误。
3. 带窗口运行 `--path xun --rendering-driver opengl3 --resolution 1280x720`，人工或脚本走一遍：
   - 主菜单「新的微醺」→ 世界；WASD/空格/左键手感；F 读村口告示；对话推进；
   - 陈老栓 → 纸条 → 3 只假人战斗（左键打死、翻滚无敌）；
   - 酒糟池饮酒 → 醉意上升、红边与报应倒计时 → 土地庙消账；
   - Tab 五页签、规矩页 Mark 切换与旁证显示；
   - Esc 暂停 → 存 slot_1 → 继续 → 修改状态 → 读档恢复。
4. 若重建数据表（`tools/build_data.py`），确认 14 个 CSV 旁的 `.csv.import` 为 `importer="keep"` 且无 `.translation` 生成；否则 Godot 会重新按翻译表导入。
5. 检查 `docs/qa/screenshots/` 六张截图无遮挡/重叠（Toast 已下移）。

## 6. 数据与代码约定补充

- `data/**/*.csv.import`：`importer="keep"` + `source_file="res://data/..."`，**属于工程必要文件**，需提交。
- `scripts/autoload/game_state.gd` 新增 `in_battle: bool`；`BattleManager` 开战前置 true，结束置 false。
- `RuleManager.collect_rule()` 收录时将 CSV `source` 按 `；` 拆分写入 `sources`；`get_journal_entries()` 的 `clues` = 玩家记录 + CSV `clues`（去重）。
