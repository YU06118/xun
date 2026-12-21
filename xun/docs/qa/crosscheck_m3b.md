# 《醺》M3b 独立交叉验证报告：复苏度三格 / GhostManager / 祟醒 12 秒失控模板

- 被验快照：`...\work\snapshots\xun_m3b_candidate`（worktree 分支 `feat/m3b-revive-frenzy`，基于 main `43541ad`，实现 commit `d0e6eaa`）
- 验证方式：独立只读实机 + headless 白盒；探针与报告落盘在快照 `tests/xc_m3b/`、`docs/qa/`；未改主工程 `xun`、`xun_v13`、`docs/reference`、`docs/plan`、`_crop`、游戏计划书；未执行 git 写命令；未 kill 其他 Godot 进程。
- 基准：任务书《醺》全量开发任务书（v1.3 立项版）M3b 与 §5 门禁；`docs/reference/立项版v1.3_全文.txt` 行 283、713、992–1002；历史尺度 `xun_v13/docs/qa/m3b_revive_frenzy.md`、`crosscheck_m3b.md`（只读参考，旧 Demo 主线按自身场景树适配）。
- 环境：Windows 本地，Godot `Godot_v4.8-stable_win64_console.exe` 4.8.stable，渲染 opengl3（GL Compatibility），GPU NVIDIA RTX 3050 Laptop（驱动 591.86），窗口 1920×1080；每次跑前 `$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'`。

## 一、总体结论

**通过（无 P0、无 P1 阻断；遗留 6 项 P2，均为反馈细节/占位口径/后续模块归属，不卡 M3b 主线门禁）。**

- 主线闭环成立：复苏度三格增消与封顶、行当/三件事/入戏/出戏、压祟句每场一次、祟醒 12 秒失控模板、结束结算与回原位、存档往返与旧档容错、规则守卫在 RuleManager 真生效，逐条对得上 v1.3 原文行号。
- 回归 **332 pass / 0 fail / 0 SCRIPT ERROR**；基线 7 个测试 234 断言未删未改弱（与主工程逐文件 MD5 一致）。
- 真实窗口用 `Input.parse_input_event` 推 `KEY_F` 跑通完整链路：领行当 → 三件事入戏 → 残酿技/压祟句到 2 格 → 忌讳触发祟醒 → 满 12 秒结束回原位；4 张 1920×1080 截图逐张核对，无缺贴图、无叠压、无灰黑控件退化，文字清晰，像素水墨风格延续。
- 独立 headless 探针 **52 pass / 0 fail**；独立真实窗口探针 **13 pass / 0 fail**。
- 历史 v13 遗留两项 P1（玩家层生命保护未接线、压祟句跨战未复位）在本快照已关闭，本次独立复验通过（见 §六 P1 复核）。

## 二、回归与校验汇总

### 2.1 headless 全量回归（`pwsh -File tests/run_regression.ps1`）

| 脚本 | 断言 | fail | script_err | 归属 |
|---|---|---|---|---|
| test_battle_exp.gd | 28 | 0 | 0 | 基线 |
| test_intox_stats.gd | 36 | 0 | 0 | 基线 |
| test_quest_flow.gd | 39 | 0 | 0 | 基线 |
| test_rule_book.gd | 34 | 0 | 0 | 基线 |
| test_save_load.gd | 32 | 0 | 0 | 基线 |
| test_state_core.gd | 23 | 0 | 0 | 基线 |
| test_wine_effects.gd | 42 | 0 | 0 | 基线 |
| test_m3b_revive_frenzy.gd | 50 | 0 | 0 | 本轮 M3b |
| test_m3b_world.gd | 25 | 0 | 0 | 本轮 M3b |
| validate_data.gd | 23 | 0 | 0 | 数据校验 |

- 合计 **RESULT pass=332 fail=0 script_error=0**。基线 234 + 新增 M3b 75 + 校验 23 = 332，与实现方报告一致。
- 基线 7 个测试与主工程 `D:\文档\游戏文件\游戏骨架\xun\tests\` 逐文件 MD5 一致（未删断言、未改弱比较）。
- `python tools/validate_data.py`：**RESULT pass=72 fail=0**（ghosts.csv 8 行，忌讳/三件事/压祟句齐全；rules.csv 41 行；zh_CN.csv 85 行）。
- `--headless --script res://tests/validate_data.gd`：**RESULT pass=23 fail=0**，无 SCRIPT ERROR。

> 环境备注：快照首次跑前无 `.godot`，全局类名缓存未建，headless 直接 `--script` 会报 `Could not find type RealmSystem/StatsSystem`；跑一次 `--headless --import` 建好缓存后复跑即 0 SCRIPT ERROR。属缓存重建，不是实现缺陷。

### 2.2 独立探针结果

| 探针 | 位置 | 结果 |
|---|---|---|
| `tests/xc_m3b/probe_xc_m3b.gd` | headless，GM/状态/规则/存档/世界链路直驱 | RESULT pass=52 fail=0 |
| `tests/xc_m3b/probe_real_xc_m3b.gd` | 真实窗口 opengl3 1920×1080，真实 push_input | PROBE RESULT pass=13 fail=0 |
| `tests/xc_m3b/probe_list_interact.gd` | headless 枚举世界交互点（21 个：含 3 个 action） | 辅助核查，无断言 |

## 三、口径逐条对照（v1.3 行号 + 证据）

### 3.1 复苏度三格（依据行 992–1002、713）

| 口径 | 原文 | 落地证据（文件:行号） | 实测摘录 |
|---|---|---|---|
| 全局三格，与醉意分开算、不互算 | 行 992 | `ghost_manager.gd:19` `REVIVE_MAX=3`；`ghost_manager.gd:22-27` 状态字段；`game_state.gd` `revive` 镜像 | 探针复位 0 格；HUD 字典 `revive=0 max=3` |
| 0 稳 / 1 渍 / 2 逆 / 3 祟醒 | 表 53 行 995–998 | `hud.gd:328-368` ReviveCells 内绘；`hud.gd:231` `stain`、`hud.gd:323-325` 酒渍；`hud.gd` 水痕边缘 | 截图 01 三格空；02 两红填；03 三红祟醒；04 清空 |
| 涨格：残酿技、压祟句、做错忌讳（戏份>0） | 行 999 | `ghost_manager.gd:123-141` `add_revive`；`world_area.gd:1562` mechanic、`1571` press_line、`ghost_manager.gd:115` taboo | 探针：残酿技 1、压祟句 +1、忌讳推 3 |
| 入戏保护：本区残酿技/压祟句只停 2 格；忌讳/报应仍可到 3 | 行 1001、269 | `ghost_manager.gd:126-130` `protected=source in ["mechanic","press_line"]`，`cap=2 if protected and in_role else 3` | 探针入戏态 mechanic→1、press_line→2、再 mechanic 仍 2；忌讳→3 |
| 做错忌讳且戏份>0 才 +1 并出戏；戏份 0 只提示不涨；未领行当不结算 | 行 999、270、986 | `ghost_manager.gd:110-116`：无 role 直接返回；`had_scene = scene_count>0` 才 `add_revive`；随后 `_clear_chapter_state` | 探针未领行当忌讳 revive=0；戏份 0 不涨 |
| 降格：土地庙供一碗酒 −1；结束自动清零 | 行 1000 | `ghost_manager.gd:146-151` `shrine_offering`；`world_area.gd:1502` 调用；`ghost_manager.gd:196-197` 结束清零 | 探针 1 格供酒回 0；0 格再供酒不越界为负 |
| 第 1 格预警（菸劇反话） | 行 996 | `ghost_manager.gd:136-137` `prev==0 and revive==1` 触发 `_say_retort()` | 代码路径在位；台词走本地化键 |
| 第 2 格：本区规则报应延迟减半 | 行 997 | `rule_manager.gd:216-219` `_revive_level()==2` 时 `delay=floor(delay/2.0)`；`rule_manager.gd:344-353` 复苏度取值 | 基线 rule_book 34 断言通过，未削弱 |
| 入戏金边 / 祟醒抖动 / 葫芦酒渍 / 水痕 | 行 713、278–281 | `hud.gd:355-357` in_role 金边；`hud.gd` 祟醒抖动；`hud.gd:323-325` 酒渍；水痕 ≥2 格 | 02 放大图见三格金边、葫芦双侧酒渍；HUD 状态 `in_role=true` |

### 3.2 祟醒 12 秒失控模板（依据行 283、1002）

| 硬规则 | 落地证据（文件:行号） | 实测摘录 |
|---|---|---|
| 失控 12 秒 | `ghost_manager.gd:16` `FRENZY_DURATION=12.0`；`ghost_manager.gd:190-205` `tick` 倒计时 | 探针 11.9 秒仍失控；满 12 秒结束 |
| 触发阈值读 CSV，缺省 3 | `ghost_manager.gd:139-140`、`325-329` `_frenzy_threshold`；`data/rules/ghosts.csv` `frenzy_threshold=3` | 第 3 格自动进入祟醒 |
| 玩家不能控制（攻击/翻滚/移动/主动饮酒） | `player.gd:460` `input_enabled=false`；`player.gd` try_attack/try_dodge 失控拒绝；`main.gd:309-311` 饮酒被拒并提示 | 真实窗口：玩家 `state=frenzy`，走位由 `_process_frenzy` 接管 |
| 走向本区忌讳物执行一次动作 | `player.gd:463-487` `_resolve_frenzy_target` / `_process_frenzy`；`world_area.gd:1374-1378` `get_frenzy_target_position` 取忌讳点 | 截图 03 玩家走到祠堂忌讳物前 |
| 不判规则违规、不叠暗记 | `rule_manager.gd:99-100` `on_event` 早退；`rule_manager.gd:402-403` `report_violation` 早退；守卫 `rule_manager.gd:331-333` 委托 `gm.is_in_frenzy()` | 探针失控中 `on_event`/`report_violation` 后 `get_marks()` 仍为空 |
| 不出戏 | `ghost_manager.gd:108-109` 祟醒中 `taboo_violation` 直接返回 | 失控中忌讳不触发出戏清场 |
| 复苏度锁定 | `ghost_manager.gd:124-125` 失控中 `add_revive` 原样返回 | 探针失控中 taboo/mechanic 不涨格，revive 不变 |
| 生命不低于 1 | `player.gd:535-540` 玩家层 `hp=maxi(1, hp-applied)`；`game_state.gd:138-147` 状态层同口径 `frenzy_protect` 守 ≥1 | 探针：hp=2 受 50 伤后 ≥1；真实窗口玩家层 `take_damage(50)` 后 hp≥1 |
| 只清当前区戏份 | `ghost_manager.gd:202` → `332-337` `_clear_chapter_state`：清 `scene_count/actions_done/in_role`，保留 `role_claimed` | 结束后三件事可重新做满；行当不重复领 |
| 结束回原位、战斗可继续 | `player.gd:490-497` `_on_frenzy_ended` 回 `_frenzy_origin`、回 idle、恢复输入 | 真实窗口结束位置与原点距离 **0.00 px** |
| 结束结算：复苏归零、醉意 +20（绝对，不乘酒量系数）、清戏份、复位保护 | `ghost_manager.gd:196-205`：revive=0、`frenzy_protect=false`、`add_intox_absolute(20)`、清当前区、发 `frenzy_ended`；`game_state.gd` `add_intox_absolute` 绕开系数 | 探针结束醉意 = min(100, 原值+20)；截图 04 醉意 20/100 微醺 |
| 掉血、耗酒照常计算 | `player.gd:535-539` 伤害仍结算只钳到 1；`main.gd:309` 仅拒绝玩家主动饮酒 | 与 v13 口径一致 |

### 3.3 GhostManager 行当 / 三件事 / 入戏 / 出戏 / 压祟句

| 职责 | 证据（文件:行号） | 实测 |
|---|---|---|
| 领行当（重复领取不重复计） | `ghost_manager.gd:65-74` `claim_role` | 真实窗口 F 领取成功 |
| 三件事各 +1 戏份，同一件本轮不重复，满 3 入戏 | `ghost_manager.gd:79-102` `do_role_action`；`99-100` 满 3 置 `in_role` | 探针三件事 scene_count=3、in_role=true |
| 出戏清戏份 | `ghost_manager.gd:116` 忌讳后清当前区状态 | 忌讳后 scene_count=0、actions_done 空、in_role=false |
| 压祟句每场战斗一次 | `ghost_manager.gd:155-160` `mark_press_line_used`；`world_area.gd:1570-1574` 已用过拒绝 | 探针首次标记成功、二次拒绝 |
| 跨战复位标记 | `ghost_manager.gd:164-166` `reset_battle_marks`；`main.gd:507-508` 战斗结束（胜/负同一入口）调用 | 见 §六 P1-2 复核 |

### 3.4 存档往返与旧档容错

- 序列化：`ghost_manager.gd:262-298` `to_dict/from_dict`；行当状态存 `GameState.flags["ghosts"]`，复苏度镜像 `GameState.revive`（`ghost_manager.gd:340-344`）；`game_state.gd` 存档字段含 `revive/frenzy_protect/current_chapter/flags`。
- 读档还原：`ghost_manager.gd:38-45` `_on_state_restored`；旧档/中断档残留 `frenzy_protect` 但 GM 不在祟醒时复位保护标志，避免锁血。
- 容错：`from_dict` 空字典、类型错字段、越界（999 钳到 3）均不崩；`ghost_manager.gd:348-` `_safe_int` 兜底。
- 探针实测：真实 `SaveManager` 槽 1 往返后行当已领、戏份 1、复苏度 2 保留；往返后已清槽。
- 信封版本：`save_manager.gd` 旧版本档拒绝加载（基线既有行为，未改）。

### 3.5 与既有系统不冲突

- 基线规则：rule_book 34、state_core 23 通过；RuleManager 新增的早退只在祟醒态生效，未改基线判定路径。
- 饮酒：wine_effects 42 通过；失控态主动饮酒被拒（`main.gd:309-311`），既有饮酒动作/打断判定未动。
- 任务：quest_flow 39 通过；新游戏开始 `main.gd:189` `GhostManager.reset()` 与既有 QuestManager/RuleManager 复位并列。
- 战斗：battle_exp 28 通过；战斗结束 `main.gd:502-527` 统一复位压祟句标记，失败回出生点由 `reset_state` 清失控态（`player.gd:363-365`）。

## 四、测试真覆盖核查

- 抽看新增两测断言均为真实比较（格数、戏份、入戏标志、醉意、距离、状态字符串），未发现恒真/空断言：
  - `test_m3b_revive_frenzy.gd:43-159`：数值等值、空集合、字典相等、HUD 字典键存在性。
  - `test_m3b_world.gd:51-98`：占位点 kind、距离 <1px、scene_count、revive、state、回原位距离 ≤6px。
- 独立探针另验：三格增消/供酒降格/0 格不越负、入戏封顶 2、忌讳推 3、12 秒结束结算、失控锁定与规则守卫、玩家层与状态层生命保护、世界链路回原位（距离 0.00px）、真实存档往返与旧档容错。
- 覆盖薄弱点见 P2-4：新增单测未直接断言玩家层 `take_damage` 锁血与 `main.gd` 跨战复位接线，实现正确，由本次独立探针补验。

## 五、实机窗口结果（opengl3，1920×1080，真实 push_input）

### 5.1 链路复现

探针 `probe_real_xc_m3b.gd` 分步：进入大世界 → 领行当 → 三件事入戏 → 残酿技/压祟句到 2 格 → 忌讳触发祟醒 → 等满 12 秒结束回原位。关键读数：

| 阶段 | HUD 状态 | 玩家态 | 位置 |
|---|---|---|---|
| 01 初态 | revive=0 max=3 in_role=false frenzy=false | idle | 出生点 |
| 02 入戏 2 格 | revive=2 in_role=true frenzy=false | idle | 压祟句点附近 |
| 03 祟醒中 | revive=3 in_role=false frenzy=true | frenzy | 祠堂忌讳物前 |
| 04 结束 | revive=0 frenzy=false | idle | 回原点（距离 0.00px），醉意 20/100 |

### 5.2 截图清单（`docs/qa/screenshots_xc_m3b/`）

| 文件 | 核对要点 |
|---|---|
| `01_initial.png` | 三格全空、葫芦干净无酒渍；玩家/HUD 无退化；文字清晰 |
| `02_in_role_two.png` | 两格红填一格空；金边；葫芦双侧酒渍；≥2 格水痕；`in_role=true` |
| `02_cells_zoom.png` | 三格金边与酒渍放大核对（4× 最近邻） |
| `03_frenzy_active.png` | 三格祟醒红；玩家面向忌讳物；`state=frenzy` |
| `04_frenzy_ended.png` | 三格清空；醉意微醺 20/100；玩家回原位 idle |

### 5.3 视觉核对

- 无缺贴图、无控件叠压、无灰黑/黑块退化；文字（等级、气血、灵力、任务追踪、交互提示、行当/忌讳标签）清晰可读。
- 像素水墨风格与基线一致；灯笼、酒坛、祠堂、水面光斑等既有元素正常。
- 未发现 M3b 新增元素渲染异常。

## 六、问题清单

### P0（阻断）

无。

### P1（主流程 / 数值边界缺陷）

无。历史 v13 遗留两项 P1 在本快照已关闭，本次独立复验：

- **P1-1 玩家层生命保护**（v13 遗留）：已关闭。`player.gd:535-540` 失控态 `hp=maxi(1, hp-applied)`，不走 `_die()`；`game_state.gd:138-147` 状态层同口径。探针实测玩家层 hp=2 受 50 伤后 hp≥1。
- **P1-2 压祟句跨战复位**（v13 遗留）：已关闭。`main.gd:507-508` `_on_battle_finished` 入口统一调 `GhostManager.reset_battle_marks()`；`ghost_manager.gd:164-166` 清 `_press_line_used`。探针复测标记可跨战重置。

### P2（细节 / 占位口径 / 后续归属）

- **P2-1 HUD 酒液多边形 triangulation 告警每帧刷控制台**：`hud.gd:280-287`，`draw_colored_polygon` 在酒液比例临界区间多边形自交，引擎报 `Invalid polygon data, triangulation failed`。既有遗留（与基线逐行一致），画面未退化；建议后续修多边形构造或改用裁剪路径。
- **P2-2 忌讳 toast 文案与实际涨格不符**：`world_area.gd:1555` 未领行当 / 戏份 0 / 祟醒中本不涨格，提示仍固定写「触犯忌讳…（出戏，复苏度 +1）」。建议按 `taboo_violation` 返回值区分文案。
- **P2-3 第 2 格「规矩页签行当区块闪烁」反馈未实装**：`system_panel.gd` 图鉴页签为怪物/酒意图鉴，无行当区块，也未接复苏度联动；延迟减半（`rule_manager.gd:216-219`）与水痕已在。属反馈细节，待面板/规则域模块补齐。
- **P2-4 新增单测覆盖偏薄**：未直接断言玩家层 `take_damage` 锁血与 `main.gd` 跨战复位接线（仅 GM 层直测）。实现正确，本次独立探针已补验；建议后续把这两条纳入回归。
- **P2-5 供酒扣库存为占位口径**：库存为空仍可供奉、不扣酒（`ghost_manager.gd:147` `_consume_one_wine` 占位）；沿用 v13 遗留，待 M5 酒具交互落地复核。
- **P2-6 违规报应链路未接复苏度**：按 v13 口径，涨格来源仅主动残酿技、压祟句、做错忌讳；报应是否涨格、入戏保护对报应的封顶口径留 M5 报应落地时复核（沿用 v13 P1-3 处置）。

## 七、未验证事项与后续模块归属

- **M5 八区实景**：五个占位点坐标、忌讳物真实模型、导航与触发范围、失控走位动作动画（吹灯/翻供/倒酒等）均为白盒占位，`ghosts.csv` `frenzy_behavior` 已读取传入但表现未落地。
- **M4 属性成长**：本次未触达加点/成长链路，相关数值口径以基线 state_core/attrs 测试为准。
- **暂停态祟醒倒计时**：GM 进程模式 INHERIT，树暂停时倒计时冻结；headless `--script` 无法挂起整棵树验证冻结/恢复两段，留真机手工复核（进入祟醒按暂停观察倒计时不动，恢复后继续）。
- **真实存档槽联调**：探针用槽 1 往返后已清；字典级往返与容错已覆盖，端到端持久化随后续存档模块联调。
- **实景负载 60fps**：当前为白盒占位场景，帧时结论只代表占位负载；M5 实景落地后需在真机 GPU 复核 p95 帧时。
- **祟醒中断手段**：v1.3 原文未给中断途径，本轮按 12 秒不可中断实现；后续设计补中断时再扩 GM 接口。

## 八、性能核验

- 配置：`project.godot:14` `run/max_fps=60`；视口 1920×1080（`project.godot:31-32`）；渲染 `gl_compatibility`（`48-49`）。
- 真实窗口空闲采样 **130 帧**（暖机 40 帧后）：平均 **59.54 fps**，最低 **58.00**，最高 **60.00**；样本 ≥120，平均 ≥55，无谷底掉帧。
- 说明：当前白盒占位负载极低，数字不代表 M5 实景负载；结论仅覆盖 M3b 占位场景。

## 九、附：本次新增/改动文件（只读验证落盘）

- 探针：`tests/xc_m3b/probe_xc_m3b.gd`、`tests/xc_m3b/probe_real_xc_m3b.gd`、`tests/xc_m3b/probe_list_interact.gd`
- 截图：`docs/qa/screenshots_xc_m3b/01_initial.png`、`02_in_role_two.png`、`02_cells_zoom.png`、`03_frenzy_active.png`、`04_frenzy_ended.png`
- 本报告：`docs/qa/crosscheck_m3b.md`
