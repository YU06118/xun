# VSlice-3D-8 · 第1章最小切片 + 序章/地图2倍/HUD/Tab 系统面板/定向修复

《醺》3D 白盒微验证 · Godot 4.8 · GDScript · Windows PC · 纯程序化白盒（无外部素材、无 Godot3 节点、无旧 autoload、无 `body_entered` 自动开战）。

工程目录：`D:\文档\游戏文件\第一章3D化\VSlice-3D-8`。`VSlice-3D-0` 到 `VSlice-3D-7` 为封版目录，只读保留。当前入口：

| 项 | 值 |
| --- | --- |
| `project.godot` 名称 | `VSlice-3D-8` |
| 主场景 | `res://scenes/vslice3d_ch1_slice.tscn` |
| 场景根节点 | `VSlice3D8Village` |
| 主脚本 | `res://scripts/Main.gd` |
| 分辨率 | 1280×720 |
| 导出 | F10 写 `export/layout.json` + `export/whiteslice.glb`，`EXPORT_VERSION = VSlice-3D-8` |

## 运行方式

1. 用 Godot 4.8 打开 `D:\文档\游戏文件\第一章3D化\VSlice-3D-8`，确认窗口标题与主场景是上面的入口后再按 F5。
2. 正常启动固定从序章开场翻页开始，不自动读档跳村口。
3. 流程：序章开场 3 页 → 井边醒来走向光亮处 → 自动进村 → 村口①失忆村民对话 ②田埂假人 ③酒糟池绑定（4 句 + Tab 面板演示）→ 5 步纯鼠标选角 → 确认后写档并进入第 1 章主线。
4. 任意时刻 `F10` 只读导出 `export/layout.json` 与 `export/whiteslice.glb`，失败回退 `user://export/`。
5. 按 `R` 删档并重载场景，彻底回到序章开场/井边，重新走绑定与选角。

## 第四轮定向修复（2026-12-26：作者真名单 / 未选角状态 / §2.3 流程 / 怪物掉血围攻）

| 项 | 结果 |
| --- | --- |
| 主角名单 | 男：晏清（默认预选）/ 朗润 / 昭晖 / 景行 / 温叙；女：栖梧（默认预选）/ 归朴 / 安澜 / 灵均 / 望舒。删除沈酩/谢无咎/陆玄醺/顾长梦/江余、随机池、自定义入口与 NPC 名阿寿；`NAME_GENDER_SPLIT=true`，切换性别改用对应名单并回到该性别默认预选。计划书 md/docx 附录 A 同步。 |
| 未选角状态 | 未确认前 `player_name=""`、无头顶名牌、不应用属性；Tab 在未绑定菸劇时只在引导条提示「尚未绑定菸劇」1.8s，不打开系统面板；绑定未选角时属性页显示「未定名 / 选角进行中（第 X/5 步）/ 属性未确认」，不出现 HP/攻击/流派/天赋确认值；确认后才写入玩家并写档；R 重玩清空旧选角与旧档。 |
| §2.3 流程 | 开场翻页 → 井边醒来 → 村口自由探索（失忆村民/田埂假人可选，贴近不自动开战；田埂假人靠近按 F 才激活）→ 酒糟池按 F 绑定（不依赖村民/假人门禁，4 句菸劇 + Tab 面板演示）→ 5 步纯鼠标选角 → 确认后接第 1 章主线与卡关提示。 |
| 怪物不掉血 | 根因：受击硬直/破防分支无条件清空 `attack_requested`，点击被吞；`PlayerController` 增加 0.65s 攻击输入缓冲，硬直中点击恢复后仍结算；`Chapter1Enemy.take_damage` 立即刷新约略血条并广播 `hp_changed`；第 1 章交互 F 激活田埂假人后左键/Q/E 均可扣血并回写 `damage_settled`。 |
| 多怪围攻 | 田埂假人改为仅 F 激活（`manual_only`）；`Chapter1Controller.can_enemy_auto_activate` 限制同一时刻只允许一个非召唤敌人激活，精英优先阻断；各小怪缩短仇恨/追击半径并加脱战回桩；稻草大王独立刷新点，不与田埂假人/借皮客重叠。 |
| Hy 字段 | `Main.get_ui_hooks()/get_chapter1_hooks()/PrologueController.get_hooks()` 暴露男女名单与当前选中、确认状态/未定名、`flow_stage/flow_stage_name`、`enemy_hp_ratios/enemy_active_states/enemy_label_priorities`、`damage_settled/last_attack_target/last_attack_damage/last_attack_hp_before/last_attack_hp_after/damage_settled_count`；`WhiteboxExporter` 三处 names 导出同步新名单（`shared_list=false`）。 |
| 自测 | 新增 `vslice3d8_directed_test.gd`（39 项）；更新 `chapter1_test.gd`、`prologue_test.gd`、`restart_test.gd`、`v8_test.gd`、`fix8_test.gd`、`fix8_directed_test.gd` 的旧名单/旧门禁断言。无头回归全部 0 失败。 |

## 本轮定向修复（2026-12-26）

| 问题 | 修复结果 |
| --- | --- |
| 1. 靠近失忆村民按 F 无对话框/无表示/不推进 | 绑定前也允许交互点 F 提示；靠近失忆村民显示「按 F 和失忆村民说话」，不自动弹框。按 F 打开真实文本框（标题「失忆村民」，2 行原文），锁定移动/攻击/闪避/技能/相机，鼠标切 VISIBLE；Esc 只关闭不推进，再按 F 确认后 `memory_talked=true` 并推进 `village_step 0→1`。 |
| 2. 酒糟池绑定后仍是空壳 | 绑定完成立即 `hud_stage=2`，快捷栏 1–4（四酒短名+数量，与 `combat.wine_counts` 同源）、酒葫芦醉意（真实值/档位）、技能区（未选流派显示默认锁定图标，确认后显示当前流派 Q/E 名称+冷却/灵力）全部真实可见；Tab 系统面板、规则簿、M 地图/背包/图鉴、探索度、图鉴机制均可查询；绑定前仍只显示小引导与交互点 F 提示，不出现系统 HUD。 |
| 3. Tab 系统面板无鼠标，五页签点不了 | `SystemPanelController` 重写：打开 `MOUSE_MODE_VISIBLE` 并锁相机；五个页签（属性境界/任务/成就/图鉴/规矩）真实鼠标可点，条目/规则卡/标注按钮可点，`ScrollContainer` 可滚轮滚动，右上「关闭 Esc」可点；Esc/Tab/B 或关闭按钮关闭后 `MOUSE_MODE_CAPTURED`，`CameraRig` 解锁并保留 0.18s 恢复保护，避免鼠标甩镜；Esc 不弹暂停、不推进阶段、不死锁。 |
| 4. 主角预设名男女口径 | 以作者最新名单为准（见上方第四轮）：男 晏清/朗润/昭晖/景行/温叙，女 栖梧/归朴/安澜/灵均/望舒；`NAME_GENDER_SPLIT=true`、`male_presets/female_presets` 各五名、`shared_list=false`、`NAME_RULE_STATUS="confirmed_author_list"`；无自定义/随机入口；阿寿仅附录 B NPC。 |
| 5. 快捷栏/醉意/技能区空行与占位残影 | `CombatPresentation` 技能区 3 行改为真实内容：Q/E 未选流派显示「待选流派解锁」默认图标，确认后显示当前流派技能名+`就绪/CD x.xs`+灵力，第 3 行显示 `X 酒引：剩余 x.xs` 或 `X 酒引：先喝酒（1–4）`；删除「Ctrl 技能 3 · 占位未开放」。快捷栏 4 格始终有短名+数量，醉意显示实时值与档位，不再出现空行。 |

## 第三轮定向修复（2026-12-26 下午）

| 问题 | 修复结果 |
| --- | --- |
| 1. 选角确认后头顶/面板仍可能显示沈酩 | `CharacterSelectController.debug_fill_default()` 不再重置 `gender/name/school/appearance`，只夹取范围并填天赋/属性点；`try_confirm()` → `PrologueController._on_select_confirmed()` → `apply_character()` 将所选名字 strip 后写入 `player_name`/`applied["name"]`，`_ensure_name_label()` 与 `_on_select_confirmed()` 强制刷新头顶 `Label3D("PlayerNameTag")` 文本与可见性；`load_run_character()` 同样刷新；`wipe_save_for_restart()` 清空并释放标签。系统面板属性页、Hy 的 `applied_name/player_name_label/name_applied_ok` 同步读取应用后名字。 |
| 2. 格挡值 0/长按仍可保持格挡、长衰减条常驻 | `BLOCK_HOLD_DECAY_TIME=2.0`、`BLOCK_RECOVER_TIME=2.0`、新增 `BLOCK_REARM_DELAY=0.30`；`CombatSystem` 新增 `block_requires_release/block_exhausted/block_exhaust_count/block_break_count/block_last_stop_reason` 与 `ack_block_input_released()/block_can_start()`；长按衰减到 0 或满 5 格破防立即 `blocking=false` 并锁存释放，右键未松开不会恢复，需松开后过 0.30s 重按；`PlayerController` 轮询物理右键抬起清锁存；暂停/切面板 `force_release_block()` 强制停格挡并锁存。 |
| 3. 快捷栏酒全 ×0 时醉意异常大块红色/满档 | `CombatSystem` 仅在 `add_tipsy/set_tipsy/自然消退` 改醉意时更新 `tipsy_revision/tipsy_change_source/tipsy_last_delta`；`Main` 用 revision+delta 生成 `tipsy_changing/tipsy_direction/tipsy_change_seq/tipsy_change_source`；`CombatPresentation` 的 `_gourd_fill` 与 `_tipsy_bar_fill` 仅 `tipsy>0` 可见，0 醉意只保留底条与指针；空槽事件单独记录，不触碰醉意值/档位/刻度提示。 |
| 4. 血条下方多余长条/空占位 | `_shield_bg` 保存节点并缩为 x250–302、宽 52px 的紧凑衰减条，仅在格挡中且 `0<beff<1` 显示；`_lt_bg` 高度动态 122（无格挡区）/158（格挡/破防/耗尽区）；`_block_label` 空闲隐藏，格挡中显示“格挡中 · 减伤 X%”，破防显示“破防喘气 X.Xs”，耗尽显示“格挡耗尽 · 松开重按”；`get_bar_flags()` 暴露状态条显隐/几何给 Hy。 |

本轮修改文件：`scripts/GameConfig.gd`、`CombatSystem.gd`、`PlayerController.gd`、`CombatPresentation.gd`、`CharacterSelectController.gd`、`PrologueConfig.gd`、`PrologueController.gd`、`Main.gd`、`SystemPanelController.gd`、`WhiteboxExporter.gd`；新增 `fix8_directed_test.gd`；更新旧测试断言 `fix8_test.gd`、`hy8_fix_check.gd`、`hy8_pres_check.gd`；重导 `export/layout.json`。

## 序章井体碰撞与出生点修复（2026-12-26 第二轮）

| 项 | 修复前 | 修复后 |
| --- | --- | --- |
| 井体碰撞 | 只有视觉 `CylinderMesh`，无碰撞，玩家可直接穿井/站进井体 | `WakeArea/WakeWellCollision`：`StaticBody3D` + `CollisionShape3D(CylinderShape3D)` 实心柱（含顶面），`collision_layer=LAYER_WORLD`，无 `body_entered` 信号；碰撞半径 1.45m（视觉底半径 1.35m，略大防贴边穿模），高度 1.25m（视觉井高 0.90m、月亮顶 1.20m，底面贴地 y=0、顶面封口），中心 `(60,0.625,65.6)`。 |
| 出生点 | `(60,0,67.6)`，井心距 2.0m，胶囊到井面仅 0.30m | `(58.3,0,68.2)`，井心距 3.106m，胶囊到碰撞面 1.306m（1.0~1.5m 内），出生朝向 `-5.8°`（朝北偏东面向出口，井在右前方）；距南墙内面 0.65m、离边界夹紧 0.4m，不重叠不卡边界。 |
| 脚印石 | 固定沿 x≈60 直线，第 2 块落在井内 | 按 `WAKE_PATH_AVOID_POINT(57.2,0,65.2)` 分两段绕开井体，9 块石头距井面最小间隙 0.54m，仍无碰撞，不卡脚。 |
| 路线/防卡住 | 井正挡在出生点与出口之间 | 默认朝向下按住 W 沿井西侧滑行绕过（全程中心距 ≥1.80m），约 7.4s 慢走到出口自动触发进村；正面直推井体在 z=67.40 被挡住，全程 y≈0 不穿井、不站上井面。 |
| 出口/门禁 | 出口 `(60,0,51.6)`，距出生 16.0m | 出口不变，距新出生点 16.69m（14~18m 内）；慢走倍率 0.38、动作锁、自动进村触发圈 1.5m、醒来缓冲 0.5s 均未改。 |
| 导出/Hy | 无井碰撞/朝向字段 | `flow.prologue.wake`、`flow.v8.prologue`、`config.prologue`、`PrologueController.get_hooks()`、`Main.get_ui_hooks().wake_well` 同步井中心/半径/高度、出生点新坐标、朝向、井标签位置 `(60,2.1,65.6)` 与安全距离。 |

所有新参数集中在 `GameConfig.gd`：`WAKE_WELL_VISUAL_RADIUS_TOP/BOTTOM/HEIGHT`、`WAKE_WELL_COLLISION_RADIUS/HEIGHT`、`WAKE_PLAYER_CAPSULE_RADIUS`、`WAKE_SPAWN_POS`、`WAKE_SPAWN_YAW_DEG`、`WAKE_PATH_AVOID_POINT`、`WAKE_SPAWN_WELL_CLEARANCE_MIN/MAX`；`PrologueConfig` 只保留别名与场景坐标。

## HUD 阶段（3D-8 修正后）

| 阶段 | 触发 | 显示 |
| --- | --- | --- |
| 0 | 未绑定 | 仅小引导、旁白、交互点 F 提示（靠近失忆村民/假人/酒糟池） |
| 2 | 绑定完成（`pool_bound`）立即 | 基础（HP/灵力/体力/格挡值/目标/时段）+ 快捷栏 1–4 + 醉意葫芦 + 技能区（真实默认/当前流派）+ 探索 |
| 3 | 已进入主线且行当解锁 / 获得糟魂酿 / 入戏 | 行当、复苏度变化提示、规则提示 |
| 4 | Boss 战 / 疯狂 / 有暗记或失魂 / 祟醒 | Boss 条、报应条、月砸提示、贴脸反转 |

Stage1 保留常量但不再返回；绑定后直接 Stage2，避免旧版「绑定后技能/酒仍隐藏」的空壳。HUD 数据仍单源：`combat.wine_counts`、`GameConfig.SKILLS`、`CombatSystem`；系统面板与 M 面板只读实时数据，不另存一份。

## 启动 / 存档 / 门禁策略

| 项 | 规则 |
| --- | --- |
| 启动策略常量 | `PrologueConfig.STARTUP_FRESH_ON_LAUNCH = true`，`STARTUP_SAVE_POLICY = "clear_stale_save_and_start_from_prologue"` |
| 旧存档 | 启动时 `PrologueController.discard_stale_save_on_startup()` 清除 `user://vslice3d_prologue_save.json` |
| 自动读档 | 禁止；`resume_from_save()` 在 fresh 策略下直接返回 `false` |
| 默认角色 | 启动不加载预设名，`player_name=""`、未确认、无天赋加点、基础血量 100/100；男女各五名预设只作选角 Step1 按钮 |
| 写档条件 | `_save_progress()` 仅在 `phase == MAINLINE` 且 `mainline_started/confirmed/pool_bound/panel_demo_done` 全部成立时写入 |
| 绑定后解锁 | `pool_bound=true`（4 句菸劇演完）即解锁系统 HUD Stage2、Tab 系统面板/规则簿、M 面板、快捷栏/醉意/技能区、图鉴与探索；`panel_demo_done` 仍为选角前置演示门禁 |
| R 重玩 | `Main.restart_run(reload=true)` 删档、清空角色与选角、清空战斗/探索/Boss/对话/系统面板状态并 `reload_current_scene()`，回序章开场与井边 |

存档字段：`magic / version / prologue_done / mainline_started / selection / applied / progress / saved_at_unix`，路径 `user://vslice3d_prologue_save.json`，单槽、无云存档。

## 3D-8 功能范围

继承 3D-7 及以前全部已验收内容：序章 7 阶段、井边过渡、5 步纯鼠标选角、第 1 章「荒村假人」探索度 11 点四档、陈老栓找阿寿、白五/青阳子/老周白盒 NPC、田埂假人/糟池藕鬼/借皮客/哭丧傀 + 精英稻草大王、75% 枯井地窖与无脸新郎、100% 酒糟池打捞糟魂酿、千面假人封坛结束卡；规则 4 条（R1-01…R1-04）/延迟报应 150–180s（重复违规压缩到 min(剩余,30s)）/失魂 60s/土地庙 F 消未爆暗记/最小规则簿/守祠人行当/复苏度祟醒 12s/压祟句。

3D-7 战斗深度保留：

- 醉意 0–100 五档（20/40/60/85）；大醉/醉生 3 秒霸体与隐藏物占位。
- 快捷栏 1–4 酒：浊酒/青梅酿/高粱烧/竹叶青；喝酒 0.6s 动作锁操作、受击打断、酒引 X 为白盒占位（不结算正式伤害）。
- 右键格挡：正面普通伤害 −70%，5 格格挡值，满 5 格破防 2.5 秒；背击/月砸/规则报应/失魂/祟醒不可格挡；长按 2.0 秒线性衰减、松开 2.0 秒恢复；衰减耗尽/破防/切面板立即强制退出，需松开右键并过 0.30 秒重按；HUD 仅显示 52px 短衰减条，空闲隐藏。
- 体力方案 A：上限 100，地面翻滚 20、空中翻滚 25、一段跳 10、二段跳 15；不足只飘字+闪红。
- 高度带：`ground_melee 0–0.52 / slam 0–0.36 / low_sweep 0–0.88 / anti_air 0.80–1.80`。
- 四流派 Q/E 最小技能：剑修挑灯/点星、酒修温酒/泼酒、体修踏地/熊抱、旁门毒瘴/贴符。Ctrl 仍保留占位（未实装），HUD 不再显示该占位行。
- 键位：WASD 移动、鼠标旋转视角、滚轮缩放、左键攻击、右键格挡、Shift 闪避、Space 跳跃/二段跳、F 交互、1–4 喝酒、Q/E 技能、X 酒引、C 压祟句、Tab 系统面板/规则簿、M 地图/背包/图鉴、R 重玩、Esc 暂停/关闭、H 键位、F10 导出；禁止 J/K。

明确不做：第 2 章、客座职业、完整技能树、10 酒/酿酒、装备法宝、副玩法、夜渡留影、四结局、四语、Boss 三阶段新增、旧 autoload、外部素材、正式美术/音频、`body_entered` 自动开战、无预警秒杀。

## 测试与验收（2026-12-26 本轮）

```powershell
$g = "D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe"
$p = "D:\文档\游戏文件\第一章3D化\VSlice-3D-8"
# 无头
& $g --headless --path $p --script res://v8_test.gd
& $g --headless --path $p --script res://fix8_test.gd
& $g --headless --path $p --script res://fix8_well_test.gd
& $g --headless --path $p --script res://prologue_test.gd
& $g --headless --path $p --script res://pause_test.gd
& $g --headless --path $p --script res://chapter1_test.gd
& $g --headless --path $p --script res://combat_test.gd
& $g --headless --path $p --script res://restart_test.gd
# 真窗口 1280×720（不要加 --headless）
& $g --path $p --resolution 1280x720 --script res://fix8_well_ui_check.gd
& $g --path $p --resolution 1280x720 --script res://fix8_ui_check.gd
& $g --path $p --resolution 1280x720 --script res://hy7_bind_gate_check.gd
& $g --path $p --resolution 1280x720 --script res://hy7_flash_check.gd
& $g --path $p --resolution 1280x720 --script res://hy8_pres_check.gd
& $g --path $p --resolution 1280x720 --script res://hy6_pres_check.gd
& $g --path $p --resolution 1280x720 --script res://hy6_flash_check.gd
& $g --path $p --resolution 1280x720 --script res://prologue_ui_check.gd
& $g --path $p --resolution 1280x720 --script res://pause_ui_check.gd
```

| 测试 | 结果 |
| --- | --- |
| `v8_test.gd`（无头） | 50 项 / 0 失败（Stage2 期望已按绑定解锁更新） |
| `fix8_test.gd`（无头，新增） | 78 项 / 0 失败（村民 F 对话/绑定解锁/五页签真实数据/规则标注/鼠标模式/共用五名/无自定义随机/Q&E 冷却/R 重置） |
| `fix8_well_test.gd`（无头，新增） | 41 项 / 0 失败（井体实心碰撞/出生安全距离 1.306m/正面直推被挡/不穿井不站井面/默认朝向 W 绕井 7.4s 自动进村/Hy 与 layout.json 字段） |
| `prologue_test.gd`（无头） | 112 项 / 0 失败 |
| `pause_test.gd`（无头） | 36 项 / 0 失败 |
| `chapter1_test.gd`（无头） | 82 项 / 0 失败（含 F10 导出 layout.json 第1章字段） |
| `combat_test.gd`（无头） | 84 项 / 0 失败 |
| `restart_test.gd`（无头） | 30 项 / 0 失败 |
| `fix8_directed_test.gd`（无头，新增） | 52 项 / 0 失败（启动空名/附录A来源与待确认状态/选名应用与头顶面板同步/R 重玩与手动读档/格挡 2.0s 耗尽锁存与 0.30s 重按/破防强制退出/Esc 暂停释放/0 醉意不显示红块/空槽不改醉意/喝酒才变化与 Hy 字段） |
| `vslice3d8_directed_test.gd`（无头，新增） | 39 项 / 0 失败（男女十名/未选角空状态/未绑定 Tab 提示/§2.3 流程/绑定未选角面板未定名/切女名确认与 R 清空/田埂假人 F 激活与左键掉血/受击硬直输入缓冲/多怪隔离/Hy 字段） |
| `fix8_well_ui_check.gd`（真窗，新增） | 12 项 / 0 失败（出生画面/井与标签在视野内/脚印石绕井/推井被挡/实际按键慢走到出口自动进村；截图 `export/fix8_well_01_spawn.png`、`fix8_well_02_blocked.png`、`fix8_well_03_near_exit.png`） |
| `fix8_ui_check.gd`（真窗，新增） | 27 项 / 0 失败（真实 `Input.mouse_mode`、真实鼠标点击五页签/条目/规则卡/标注/关闭、滚轮滚动、Esc 恢复相机、截图 6 张） |
| `hy7_bind_gate_check.gd`（真窗） | 71 项 / 0 失败（更新：绑定前交互点允许 F 提示） |
| `hy7_flash_check.gd`（真窗） | 60 项 / 0 失败（更新：技能区第 3 行为 X 酒引真实提示） |
| `hy8_pres_check.gd`（真窗） | 73 项 / 0 失败（更新：绑定后 Stage2 即显示酒/醉意/技能；格挡短条 52px 与空闲隐藏断言） |
| `hy8_fix_check.gd`（真窗） | 30 项 / 0 失败（更新：0 醉意不显示填充；按 1 喝酒用物理帧等待 0.6s 完成） |
| `hy6_pres_check.gd`（真窗） | 39 项 / 0 失败 |
| `hy6_flash_check.gd`（真窗） | 36 项 / 0 失败 |
| `prologue_ui_check.gd` / `pause_ui_check.gd`（真窗） | 20 / 18 项，0 失败 |

`hy5_pres_check.gd` / `hy5b_pres_check.gd` 是 3D-4 期遗留脚本，在未改动的旧目录上也不通过，不计入本轮回归。真窗截图：`export/fix8_01_villager_dialogue.png`（村口对话）、`fix8_02_bound_hud.png`（绑定后 HUD）、`fix8_03_panel_attrs.png`（属性页签）、`fix8_04_panel_codex.png`（图鉴页签）、`fix8_05_panel_rules.png`（规矩页签+标注）、`fix8_06_journal_map.png`（M 地图）。

自动测试覆盖逻辑、输入模拟与真窗口鼠标点击；不替代人工 3～5 分钟实机试玩手感/焦点验收。

## Hy 只读接口

- `Main.get_dialogue_hooks()`：`open`、`source`、`title`、`text`、`hint`、`stage`（showing/closed）、`memory_stage`（idle/showing/done）、`memory_talked`、`memory_text`、`memory_lines`、`controls_locked`、`camera_input_locked`、`mouse_mode`、`mouse_mode_intended`、`mouse_mode_required`（visible/captured）。
- `Main.get_system_panel_hooks()` / `SystemPanelController.get_hooks()`：`is_open`、`tab_index`、`tab_name`、`tab_names`、`selected_entry_index`、`selected_rule_index`、`selected_detail`、`entry_count`、`rule_button_count`、`annotation_button_count`、`scroll_vertical`、`scroll_max`、`scrollable`、`mouse_mode_required`（`Input.MOUSE_MODE_VISIBLE`）、`mouse_mode_required_name`（`visible`）、`mouse_mode`、`clickable`、`data`、`tabs_data`、`current_tab_data`。每页真实数据位于 `data.attrs/tasks/achievements/codex/rules`，`tabs_data[0..4]` 与 `current_tab_data.entries/note` 可直接取用。
- `Main.get_ui_hooks()`：`memory_dialogue`、`binding_completed`、`pool_bound`、`panel_demo_done`、`system_panel_open`、`system_panel`、`system_panel_tab_index/name`、`mouse_mode`、`mouse_mode_intended`、`mouse_mode_required`、`camera_input_locked`、`hud_stage`、`wake_well`、`selection`（含 `selected_name/selected_gender/name_list_source/name_source_file/name_source_lines/name_appendix_raw/name_gender_rule_status`）、`applied_name`、`name_applied_ok`、`prologue`、`names`（`gender_split=false`、`presets`、`male_presets=[]`、`female_presets=[]`、`shared_list=true`、`list_source="appendix_a_single_row"`、`source_file`、`source_lines`、`appendix_raw`、`rule_status="pending_author_confirmation"`、`random_pool`、`custom_enabled=false`、`random_enabled=false`、`note`）、`journal`、`combat`。
- 序章井边（新增）：`PrologueController.get_wake_well_info()` / `get_hooks()` 暴露 `wake_spawn_pos=(58.3,0,68.2)`、`wake_spawn_yaw_deg=-5.8`、`wake_spawn_forward`、`wake_well_pos=(60,0,65.6)`、`wake_well_collision_center=(60,0.625,65.6)`、`wake_well_collision_radius=1.45`、`wake_well_collision_height=1.25`、`wake_well_label_pos=(60,2.1,65.6)`、`wake_spawn_well_clearance=1.306` 及完整 `wake_well` 字典（含视觉半径/高度、中心距、边缘间隙、胶囊间隙、路径绕行点）；`Main.get_ui_hooks().wake_well` 同步。
- `Main.get_combat_hooks()` 新增：`skills_unlocked`、`skills`、`skills_display`、`quickbar`、`tipsy_value`、`tipsy_tier`、`tipsy_tier_name`、`tipsy_tier_desc`、`tipsy_changing`、`tipsy_direction`、`tipsy_change_seq`、`tipsy_change_source`、`tipsy_changed_by_empty`、`empty_slot_events`、`hud_stage`、`hud_quickbar_labels`、`hud_quickbar_visible`、`hud_tipsy_label`、`hud_tipsy_visible`、`hud_skill_labels`、`hud_skills_visible`、`blocking`、`block_pips`、`block_effect`、`block_requires_release`、`block_exhausted`、`block_can_restart`、`block_stop_reason`、`block_rearm_remaining`、`block_decay{hold_decay_time,recover_time,rearm_delay,effect,remaining_decay,requires_release,exhausted,can_restart,stop_reason,rearm_remaining}`、`hud_bars{block_section_visible,block_label_visible,block_pips_visible,shield_bg_visible,decay_bar_visible,decay_bar_width,decay_bar_bounds,extra_long_bar_visible,lt_bg_rect,lt_bg_height,tipsy_bar_bg_visible,tipsy_bar_fill_visible,gourd_fill_visible,tipsy_ticks_visible,tipsy_pointer_visible,empty_x_visible}`。
- `Main.get_chapter1_hooks()` 追加：`name_gender_split=false`、`name_custom_enabled=false`、`name_random_enabled=false`、`name_presets`、`male_presets=[]`、`female_presets=[]`、`name_list_shared=true`、`name_list_source`、`name_source_file`、`name_source_lines`、`name_appendix_raw`、`name_gender_rule_status`、`selected_name`、`applied_name`、`name_applied_source`、`name_applied_ok`、`system_panel_open`、`system_panel_tab_index/name`、`mouse_mode_required`、`mouse_mode`。
- `PrologueController.get_hooks()` 追加：`binding_completed`、`memory_dialogue_stage/open/title/text/lines`、`system_panel_open/tab_index/tab_name/mouse_mode_required`、`name_gender_split`、`name_presets`、`male_presets=[]`、`female_presets=[]`、`name_list_shared`、`name_list_source`、`name_source_file`、`name_source_lines`、`name_appendix_raw`、`name_gender_rule_status`、`selected_name`、`selected_gender`、`name_applied_source`、`applied_name`、`player_name_label`、`player_name_label_visible`、`name_applied_ok`。
- `CharacterSelectController.get_hooks()` 追加：`name_gender_split`、`name_presets`、`name_random_pool`、`name_custom_enabled`、`name_random_enabled`、`male_presets=[]`、`female_presets=[]`、`name_list_shared`、`current_gender_name_list`、`name_list_source`、`name_source_file`、`name_source_lines`、`name_appendix_raw`、`name_gender_rule_status`、`selected_name`、`selected_gender`。
- `JournalController.get_hooks()` 追加：`exploration_percent`、`map_point_count`、`map_explored_count`、`backpack_wines`、`mouse_mode`。
- F10 `layout.json`：`flow.v8` 新增 `prologue.memory_villager`、`prologue.binding_unlock`、`system_panel`、`dialogue`、更新 `hud_stage` 映射与 `names`；`config.selection` 增加共用名/禁用自定义随机字段；`ue_notes.hy_ui_fields` 汇总以上只读字段。`PrologueConfig.HY_FIELDS` 同步追加。

## 命名依据（作者最新名单 / 计划书附录 A 同步）

- 计划书 `docs/plan/游戏计划书_v1.16_3D权威版.md` 附录 A 与同名 `.docx` 已同步为：
  > 主角可选名：男：晏清（默认预选）/ 朗润 / 昭晖 / 景行 / 温叙；女：栖梧（默认预选）/ 归朴 / 安澜 / 灵均 / 望舒；仅从上述十名选取，不支持自命名。
- 附录 B 第 2480 行：荒废古村 NPC 含陈老栓、阿寿（陈老栓之孙，早已喝池水变成假人）、白五、青阳子、老周；阿寿只作 NPC，不进入主角预设。
- 旧名沈酩/谢无咎/陆玄醺/顾长梦/江余、随机起名池、自定义输入入口均已从代码与导出中清除；旧存档若含旧名，启动或读档时丢弃并回到未定名状态。

## 依据与未验证项

- 依据：本地 `D:\文档\游戏文件\游戏计划书\Markdown文档\00_主文档\游戏计划书_v1.16_3D权威版.md` 附录 A（2447–2474 行）、附录 B（2480 行）、附录 E（2577–2643 行）；3D-8 既有已验收功能（规则/报应/行当/千面假人封坛/R 重置）与用户本轮定向修复要求。
- 第一轮（村民对话/绑定/Tab 面板/共用名）修改文件：`scripts/HudController.gd`、`scripts/Main.gd`、`scripts/CombatPresentation.gd`、`scripts/SystemPanelController.gd`、`scripts/CharacterSelectController.gd`、`scripts/PrologueController.gd`、`scripts/PrologueConfig.gd`、`scripts/JournalController.gd`、`scripts/PlayerController.gd`、`scripts/WhiteboxExporter.gd`；新增 `fix8_test.gd`、`fix8_ui_check.gd`；更新 `v8_test.gd`、`hy7_bind_gate_check.gd`、`hy7_flash_check.gd`、`hy8_pres_check.gd`。
- 第二轮（序章井体碰撞/出生点）修改文件：`scripts/GameConfig.gd`、`scripts/PrologueConfig.gd`、`scripts/PrologueController.gd`、`scripts/WakePresentation.gd`、`scripts/Main.gd`、`scripts/WhiteboxExporter.gd`；新增 `fix8_well_test.gd`、`fix8_well_ui_check.gd`；更新 `README.md`、`MEMORY.md`、`export/layout.json`；真窗截图 `export/fix8_well_01_spawn.png`、`fix8_well_02_blocked.png`、`fix8_well_03_near_exit.png`。
- 第三轮（选角名字应用/附录A男女名单核对/格挡耗尽强退/醉意与状态条清理）修改文件见上方「第三轮定向修复」段；引用本地计划书 `游戏计划书_v1.16_3D权威版.md` 附录 A 第 2447/2474 行、附录 B 第 2480 行；`游戏计划书_v1.15_最新权威版.md` 附录 A 第 2442/2469 行、文首勘误第 9 行。
- 未改：序章动作锁/慢走移速/自动进村触发圈与缓冲；第 1 章规则数值、报应/失魂/土地庙、行当/复苏度/祟醒、千面假人封坛与 Boss 数值、选角流程（仍为 5 步纯鼠标、未满 3 天赋/10 点不可确认）、操控核心（左键随相机攻击、Shift 闪避无敌帧/冷却核心值、双 Boss 转场、R 重玩语义、F10 只读导出、1280×720 排版）；未新增 J/K、Godot3 节点、autoload、外部素材、`body_entered` 自动开战、Boss 三阶段或无预警秒杀。
- 未验证项：未做人工实机 3～5 分钟试玩复核；真窗口测试依赖桌面焦点，若在无桌面/锁屏环境运行可能需重跑；未验证非 1280×720 窗口下的新系统面板细节（沿用固定 1280×720 设计）。
