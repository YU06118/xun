# VSlice-3D-7 · 第1章最小切片 + 3D-7 战斗深度

《醺》3D 白盒微验证 · Godot 4.8 · GDScript · Windows PC · 纯程序化白盒（无外部素材、无 Godot3 节点、无旧 autoload、无 `body_entered` 自动开战）。

工程目录：`D:\文档\游戏文件\第一章3D化\VSlice-3D-7`。`VSlice-3D-0` 到 `VSlice-3D-6` 为封版目录，只读保留。当前入口：

| 项 | 值 |
| --- | --- |
| `project.godot` 名称 | `VSlice-3D-7` |
| 主场景 | `res://scenes/vslice3d_ch1_slice.tscn` |
| 场景根节点 | `VSlice3D7Combat` |
| 主脚本 | `res://scripts/Main.gd` |
| 分辨率 | 1280×720 |

## 运行方式

1. 用 Godot 4.8 打开 `D:\文档\游戏文件\第一章3D化\VSlice-3D-7`，确认窗口标题与主场景是上面的入口后再按 F5。不要继续用旧 `VSlice-3D-6` 编辑器进程试 3D-7。
2. 正常启动固定从序章开场翻页开始，不再自动读档跳村口。
3. 流程：序章开场 3 页 → 井边醒来走向光亮处 → 自动进村 → 村口①②③ → 酒糟池绑定（4 句 + Tab 面板演示）→ 5 步纯鼠标选角 → 确认后写档并进入第 1 章主线。
4. 任意时刻 `F10` 只读导出 `export/layout.json` 与 `export/whiteslice.glb`，失败回退 `user://export/`。
5. 按 `R` 删档并重载场景，彻底回到序章开场/井边，重新走绑定与选角。

## 启动 / 存档 / 门禁策略

| 项 | 规则 |
| --- | --- |
| 启动策略常量 | `PrologueConfig.STARTUP_FRESH_ON_LAUNCH = true`，`STARTUP_SAVE_POLICY = "clear_stale_save_and_start_from_prologue"` |
| 旧存档 | 启动时 `PrologueController.discard_stale_save_on_startup()` 清除 `user://vslice3d_prologue_save.json`；3D-6 目录里的旧档不会被 3D-7 读取 |
| 自动读档 | 禁止；`resume_from_save()` 在 fresh 策略下直接返回 `false` |
| 默认角色 | 启动不加载沈酩等预设名，`player_name=""`、未确认、无天赋加点、基础血量 100/100；沈酩只作为选角 Step1 的预设按钮 |
| 写档条件 | `_save_progress()` 仅在 `phase == MAINLINE` 且 `mainline_started/confirmed/pool_bound/panel_demo_done` 全部成立时写入，即酒糟池绑定并在 5 步选角确认后 |
| R 重玩 | `Main.restart_run(reload=true)` 删档、清空角色与选角、清空战斗/探索/Boss 状态并 `reload_current_scene()`，回序章开场与井边 |

存档字段不变：`magic / version / prologue_done / mainline_started / selection / applied / progress / saved_at_unix`，路径 `user://vslice3d_prologue_save.json`，单槽、无云存档。

## 3D-7 功能范围

继承 3D-5/6 全部已验收内容：序章 7 阶段、井边过渡、5 步纯鼠标选角、第 1 章「荒村假人」探索度 11 点四档、陈老栓找阿寿、白五/青阳子/老周白盒 NPC、田埂假人/糟池藕鬼/借皮客/哭丧傀 + 精英稻草大王、75% 枯井地窖与无脸新郎、100% 酒糟池打捞糟魂酿、千面假人封坛结束卡、规则 4 条/延迟报应/失魂/土地庙/规则簿/守祠人行当/复苏度祟醒/压祟句。

3D-7 新增战斗深度：

- 醉意 0–100 五档（20/40/60/85），攻击 +0/+8/+18/+30/+50%，大醉/醉生 3 秒霸体与隐藏物占位。
- 快捷栏 1–4 酒：浊酒回血、青梅酿回灵力、高粱烧攻击 buff、竹叶青闪避 buff；喝酒动作锁操作、受击打断、酒引 X 占位。
- 右键格挡：正面普通伤害 −70%，5 格格挡值，满 5 格破防 2.5 秒；背击/月砸/规则报应/失魂/祟醒不可格挡。
- 体力方案 A：上限 100，地面翻滚 20、空中翻滚 25、一段跳 10、二段跳 15，延迟 0.8s 后战斗 18/s、脱战 30/s 回复。
- 高度带：`ground_melee / slam / low_sweep / anti_air / air_attack / legacy_all`，月砸对地面 0 判高度，房梁/跳跃可躲。
- 四流派 Q/E 最小技能（剑修挑灯/点星、酒修温酒/泼酒、体修踏地/熊抱、旁门毒瘴/贴符），Ctrl 占位，X 酒引大招占位。
- 键位：WASD 移动、鼠标直接旋转视角、滚轮缩放、左键攻击（随视角，指示与判定在角色前方）、右键格挡、Shift 闪避、Space 跳跃/二段跳、F 交互、1–4 喝酒、Q/E 技能、X 酒引、C 压祟句、Tab 规则簿、R 重玩、Esc 暂停/关闭、H 键位、F10 导出；禁止 J/K。

明确不做：第 2 章、客座职业、完整技能树、10 酒/酿酒、装备法宝、副玩法、夜渡留影、四结局、四语、Boss 三阶段新增、旧 autoload、外部素材。

## 测试与验收（2026-12-26 本轮）

```powershell
$g = "D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe"
$p = "D:\文档\游戏文件\第一章3D化\VSlice-3D-7"
& $g --headless --path $p --script res://restart_test.gd
& $g --headless --path $p --script res://prologue_test.gd
& $g --headless --path $p --script res://chapter1_test.gd
& $g --headless --path $p --script res://combat_test.gd
& $g --headless --path $p --script res://pause_test.gd
& $g --path $p --script res://hy7_flash_check.gd
```

| 测试 | 结果 |
| --- | --- |
| `restart_test.gd` | 30 项 / 0 失败（新增：预置沈酩 132 血旧档 → 启动清档 → 回序章开场/井边 → 基础 100/100 → HUD 3D-7 键位；R 后再重走选角） |
| `prologue_test.gd` | 112 项 / 0 失败（第 10 段由「读档续接」改为「启动清旧档不续接」） |
| `chapter1_test.gd` | 82 项 / 0 失败 |
| `combat_test.gd` | 84 项 / 0 失败（灵力不足检查前重置 `_mp_frac`，隔离被动灵力回复） |
| `pause_test.gd` | 36 项 / 0 失败 |
| `hy7_flash_check.gd`（真窗口） | 98 项 / 0 失败 |
| `hy6_pres_check.gd`（真窗口） | 39 项 / 0 失败 |
| `hy6_flash_check.gd`（真窗口） | 48 项 / 0 失败 |
| `prologue_ui_check.gd` / `pause_ui_check.gd`（真窗口） | 20 / 18 项，0 失败 |

自动测试只覆盖逻辑、输入模拟与真窗口 UI，不替代人工 3～5 分钟实机试玩手感验收。

## Hy 只读接口新增字段

- `PrologueConfig.HY_FIELDS`：`startup_from_fresh`、`startup_save_discarded`、`startup_save_policy`、`run_version`、`main_scene`。
- `PrologueController.get_hooks()`：`startup_from_fresh`、`startup_save_discarded`、`startup_save_policy`、`run_version`、`main_scene`（保留 `save_exists/last_save_ok/save_payload/resumed_from_save/save_wiped_for_restart`）。
- `Main.get_chapter1_hooks()`：`run_version`、`main_scene`、`startup_from_fresh`、`startup_save_policy`、`startup_save_discarded`、`prologue_phase`、`opening_active`、`keys_text`。
- `Main.get_combat_hooks()`：`keys_text`、`hud_keys_text`、`run_version`、`block_max_pips`、`tipsy_tier_names`、`wine_slot_count`、`wine_lure_key`。
- F10 `layout.json`：新增 `flow.prologue.startup`（`fresh_on_launch/save_policy/clear_stale_save/resume_from_save/initial_hp/pre_confirm_player_name/run_version/main_scene`）、`flow.prologue.save.write_rule/startup_rule/resume_rule`、`config.prologue.startup_fresh_on_launch/startup_save_policy/run_version/main_scene`。

## 依据与未验证项

- 依据：本地 `游戏计划书_v1.16_3D权威版.md`（开局 30 分钟、7.1 键位、7.3 动作与受击、7.9 体力方案 A、7.10 高度分层、附录 A 主角五预设名与随机池）以及本轮用户指定的启动清档白盒策略（计划书未显式规定启动清档）。
- 已修改文件：`scripts/PrologueConfig.gd`、`scripts/PrologueController.gd`、`scripts/Main.gd`、`scripts/WhiteboxExporter.gd`、`prologue_test.gd`、`restart_test.gd`、`combat_test.gd`、`README.md`、`MEMORY.md`、`export/layout.json`。
- 未验证项：未做人工实机试玩复核；未修复/关闭用户正在运行的旧 VSlice-3D-6 编辑器进程。