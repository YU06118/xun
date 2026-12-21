# M4-3 天赋（10 选 3 · 忘忧散一次换一）QA 报告

- 模块：M4-3 天赋系统（旧 Demo 主线，像素 + 水墨 HD-2D，已合入 v1.3 规则基线 + M4-1 等级境界）
- 工作目录：`D:\文档\游戏文件\_worktrees_xun\m4-3-talent`（worktree `feat/m4-3-talent`，基于 main @e8db06d）
- 探针存档：仅用槽 1，跑完清理；未触碰全局旧存档、未 kill 其他 Godot 进程。

## 1. 口径与依据

| 项 | 依据 |
| --- | --- |
| 10 选 3、确认前可重选、之后忘忧散一次换一 | v1.3 立项版全文 行 781（§6.3 属性点、洗点与天赋，行 778） |
| 10 条天赋效果/数值 | v1.3 表 42，行 783–793；工程数据 `data/numbers/talents.csv`（10 行） |
| 忘忧散道具 id | `loot.csv` consumable，id `wangyou_san`（行 8）；未另造道具 |
| 任务边界 | 任务书《醺》全量开发任务书（v1.3 立项版）M4-3（行 82） |

### 天赋落地对照表

| id | 名称 | CSV 效果 / value | 生效落点 | 状态 |
| --- | --- | --- | --- | --- |
| t1 | 力大无穷 | 攻击 +12% / 0.12 | `stats_system.recalc` 攻击静态乘区 → 面板攻击 | 已生效 |
| t2 | 手快 | 攻速 +12%，连击窗口 +0.3 秒 / 0.12 | `player.gd` 攻击冷却按攻速折算；醉步追斩连击窗口 +0.3s | 已生效 |
| t3 | 铁骨头 | 防御 +15% / 0.15 | `recalc` 防御静态乘区 → 面板防御 | 已生效 |
| t4 | 血厚 | 生命 +20% / 0.20 | `recalc` 生命静态乘区 → 面板生命上限 | 已生效 |
| t5 | 眼尖 | 暴击率 +8% / 0.08 | `recalc` 暴击率追加（绝对值，受上限夹取） | 已生效 |
| t6 | 灵巧 | 闪避 +6% / 0.06 | `recalc` 闪避追加（写入 dodge_rate） | 部分生效，见遗留 2 |
| t7 | 大酒量 | 酒量 +20 / 20 | 醉意增长乘区、酒回复乘区叠加天赋酒量点数 | 已生效 |
| t8 | 千杯不醉 | 醉意增长 −25% / -0.25 | `add_intox` 入账乘区（0.75，与酒量乘区叠乘） | 已生效 |
| t9 | 一醉方休 | 醉意 ≥60 时攻击 +15% / 0.15 | 战斗结算动态乘区，按当前醉意判定 | 已生效 |
| t10 | 醉打金枝 | 对眩晕或倒地敌人伤害 +20% / 0.20 | 战斗结算动态乘区，识别 `stunned`/`downed` 标志或「眩晕/倒地」标签 | 占位钩子，见遗留 1 |

## 2. 改动文件清单

### 新增文件（M4-3 自有）

- `scripts/systems/talent_system.gd`：读 talents.csv；已选列表（上限 3）；`select` / `unselect` / `replace` / `confirm`；确认锁定闸门；`sanitize` 清洗未知 id；效果乘区与加成查询；失败原因枚举。
- `tests/test_m4_3_talent.gd`：headless 测试，137 条断言。
- `tests/capture_m4_3_talent.gd`：真实窗口探针（opengl3，1920×1080，真实 push_input 键鼠）。
- `docs/qa/screenshots_m4_3/`：3 张实拍截图。

### 共享文件改动点（小而集中）

| 文件 | 改动 |
| --- | --- |
| `scripts/autoload/game_state.gd` | 新增 `talent_system` 字段、`talent_wangsan_used` 计数、`talent_confirmed` 锁定标志（随存档往返、bool 容错）、`debug_mode` 调试开关（不随存档往返）；`_ready` 实例化 TalentSystem 并 `sanitize`；`to_dict`/`from_dict` 序列化往返；`_coerce_talents` 容错；`recalc_after_talent_change` 供天赋变更后即时重算三围并刷新 HUD/面板；醉意增长/酒回复乘区叠加天赋酒量与 t8 乘区 |
| `scripts/systems/stats_system.gd` | `recalc` 接入 t1/t3/t4 静态乘区、t5/t6 追加值；乘区缺失时回落 1.0 |
| `scripts/battle/battle_manager.gd` | 玩家攻击结算叠加 t9/t10 动态攻击乘区（防御/生命/暴击/闪避已在 recalc 落静态部分） |
| `scripts/player/player.gd` | t2 攻速折算攻击冷却；醉步追斩连击窗口 +0.3s；系统缺失时回落默认 |
| `scripts/ui/system_panel.gd` | 新增第 6 页签「天赋」（`TAB_TALENT=5`）；10 条天赋卡片、已选 3 槽、剩余槽位/忘忧散数量、选择/替换/卸下按钮；选满 3 出「确认天赋」按钮，确认后显示锁定状态；白盒补忘忧散入口仅 `debug_mode` 开启时可见；结果提示成功金/失败红；按钮名 `TalentBtn_<id>`、`GiveWangsanBtn`、`ConfirmTalentBtn` |
| `data/localization/zh_CN.csv` | 天赋页文案；行数 85 → 106（含确认/锁定/拒绝原因 4 条新增） |
| `tests/validate_data.gd` | zh_CN 期望行数同步为 106 |
| `tools/validate_data.py` | zh_CN 行数期望同步为 106 |

未改动：其他 worktree、主工程 `游戏骨架\xun`、`xun_v13`（只读参考）、`docs/reference`、`docs/plan`、`docs/qa/_crop`、`游戏计划书`；未执行 git 命令。

## 2A. 独立验证整改逐条处置表（本轮）

独立验证结论「有条件通过」，无 P0；本轮 1 条 P1 + 6 条 P2 全部处置完毕。

| 编号 | 级别 | 问题 | 处置落点 | 验证依据 |
| --- | --- | --- | --- | --- |
| P1-1 | P1 | 选/卸/换天赋后未触发 `stats_system.recalc`，t1/t3/t4/t5/t6 静态加成当前会话不落面板与战斗数值，需读档/升级/加点才刷新（选后仍 120/3000，重算后 134.4/3600） | TalentSystem 成功变更后调 `GameState.recalc_after_talent_change()`：重算三围、夹 hp/mp、发 `hp_changed/mp_changed/attrs_changed/state_changed` 刷新 HUD/面板；不再等下一次读档/升级/加点 | headless `_test_instant_recalc`（选 t1/t3/t4 即时落值、卸下恢复、换一组合对应）；探针选后即时读 `attack=134.40 defense=46.00 max_hp=3000.0 crit=0.050` |
| P2-1 | P2 | t6 闪避掷骰未接入 | 归属战斗/闪避系统模块；本切片 `dodge_rate` 已写入并参与面板数值，闪避命中减免结算待后续模块，不在 M4-3 改 | QA 遗留 2 注明归属 |
| P2-2 | P2 | t10 控制状态占位 | 归属控制流模块；钩子已留，识别 `stunned`/`downed` 布尔标志或「眩晕/倒地」标签，状态系统落地后即可触发 | QA 遗留 1 注明归属 |
| P2-3 | P2 | 忘忧散白盒 +1 调试按钮默认可见 | GameState 加 `debug_mode` 运行时开关（默认 false，不随存档往返）；面板「补充忘忧散 +1」仅开关开启时渲染；探针开启开关后再点 | 探针 `world` 阶段置 `debug=true`，`GiveWangsanBtn` 仅此时可见 |
| P2-4 | P2 | 「确认闸门」交互缺失（v1.3 行781：确认前可重选；之后用忘忧散更换，一次换一个） | 按原文实现最小确认步骤：确认前可自由选/卸；选满 3 出现确认按钮；确认后锁定，直选/直卸拒 `locked`，仅忘忧散 `replace`；`talent_confirmed` 随存档往返、bool 容错 | headless `_test_confirm_gate`（未满拒 `not_full`、锁定拒 `locked`、换一仍允许、往返保留锁定、坏档容错）；探针确认后锁定、替换后仍锁定 |
| P2-5 | P2 | 基线 WARNING 归属待明确 | 归属 `world_area.gd:396/447/487`（区域配置/NPC/纸条缺表警告，M3 基线既有，非 M4-3 引入）；M4-3 未改动这些路径 | QA 遗留 5 注明归属 |
| P2-6 | P2 | 未知天赋 id 在降级容错路径也应被剔除（与正常读档一致） | `TalentSystem.sanitize()` 与 `_coerce_talents()`：表加载后按表内 id 剔除表外未知 id、去重、夹到 3；表缺失降级路径按契约 `VALID_IDS` 兜底，不保留表外 id；`GameState._ready` 实例化后调用 sanitize | headless `_test_sanitize_unknown`（表在）+ `_test_coerce_dt_null`（表缺失兜底）；既有坏档 `bad_id` 丢弃断言保留 |

## 3. 怎么用（本地实机）

1. 启动后进大世界，按 `Tab` 打开系统面板，切到「天赋」页签。
2. 确认前（未锁定）：未满 3 个可自由选/卸；选满 3 个后出现「确认天赋」按钮，点击即锁定。
3. 确认后（锁定）：直选/直卸被拒；更换只能走忘忧散一次换一——点未选天赋「替换」进入替换选择，再点一个已选天赋完成换一；每次换一消耗 1 个忘忧散。
4. 白盒调试入口：仅调试开关 `debug_mode` 开启时，面板才出现「补充忘忧散 +1（调试）」按钮，直接 +1 个忘忧散；正式获取来源归后续酒馆/悬赏模块。
5. 失败拒绝口径：未知 id、重复选择、满员直选、锁定后直选/直卸、未满确认、无忘忧散、被换者未选、新天赋已在槽、同天赋，均拒绝且状态/库存不变。

## 4. 怎么测

```powershell
$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'
$G = "D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe"
# 全量 headless 回归（含 validate_data.gd）
pwsh -File tests/run_regression.ps1
# 数据校验（Python 侧）
python tools/validate_data.py
# 单模块 headless 测试
& $G --headless --path . --script res://tests/test_m4_3_talent.gd
# 真实窗口探针（截图 + 状态核验）
& $G --path . --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/capture_m4_3_talent.gd
# 60fps 空闲实测 + 禁 vsync bench
& $G --path . --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/bench_60fps.gd
```

## 5. 测试结果

### 5.1 headless 回归（run_regression.ps1）

```
[PASS] test_battle_exp.gd      pass=28  fail=0 script_err=0
[PASS] test_intox_stats.gd     pass=36  fail=0 script_err=0
[PASS] test_m4_1_realm.gd      pass=146 fail=0 script_err=0
[PASS] test_m4_3_talent.gd     pass=137 fail=0 script_err=0
[PASS] test_quest_flow.gd      pass=39  fail=0 script_err=0
[PASS] test_rule_book.gd       pass=34  fail=0 script_err=0
[PASS] test_save_load.gd       pass=32  fail=0 script_err=0
[PASS] test_state_core.gd      pass=23  fail=0 script_err=0
[PASS] test_wine_effects.gd   pass=42  fail=0 script_err=0
[PASS] validate_data.gd        pass=23  fail=0 script_err=0
RESULT pass=540 fail=0 script_error=0
```

- 基线保留：main 7 个 234 + M4-1 146 + 校验 23 = 403，未删改弱化；M4-3 本轮 137（首轮 116 + 整改新增 21）。
- 0 SCRIPT ERROR。

### 5.2 数据校验

- GDScript `validate_data.gd`：pass=23 fail=0。
- Python `validate_data.py`：pass=73 fail=0（zh_CN 106 行、talents 10 行 id 唯一，列名一致）。

### 5.3 探针输出摘录（真实窗口）

```
STEP[world] state=1 level=1 realm=一酌 debug=true
PASS 开场为 1 级
PASS 开场境界一酌
STEP[panel] 天赋已选 0 个，忘忧散 0
PASS 选择前已选 0 个
STEP[pick] 点击天赋 t1
STEP[pick] 点击天赋 t2
STEP[pick] 点击天赋 t3
STEP[full3] 已选 3 个：["t1", "t2", "t3"] attack=134.40 defense=46.00 max_hp=3000.0 crit=0.050
PASS 选满 3 个
PASS 已含 t1/t2/t3
PASS t1 攻击即时 ×1.12 ≈134.4
PASS t3 防御即时 ×1.15 ≈46
PASS 未选 t4 生命保持 3000
PASS 未选 t5 暴击保持 0.05
STEP[confirm] 点击确认天赋
PASS 确认后天赋锁定
STEP[replace_give] 点击补充忘忧散
STEP[replace_pick] 点选要换上的 t4（进入替换选择）
STEP[replace_swap] 点下已选 t1 完成换一
STEP[after_replace] 已选 3 个：["t2", "t3", "t4"] 忘忧散余量=0 已用=1
PASS 替换后 t4 入槽
PASS 替换后 t1 离槽
PASS 替换后仍是 3 个
PASS 替换后仍锁定
PASS 忘忧散换一扣到 0
PASS 已用忘忧散记账 1
PROBE RESULT pass=16 fail=0
```

### 5.4 测试覆盖（test_m4_3_talent.gd，137 断言）

- 表加载：10 行齐全，id/名称/效果/描述非空。
- 选择与上限：选满 3；第 4 个 `slots_full` 拒绝且状态不变；重复 `already_selected`；非法 id `unknown`。
- 忘忧散换一：卸下 t1 换入 t4，扣 1 个、`talent_wangsan_used` 记 1。
- 替换拒绝：无道具 `no_wangsan`、被换者未选 `remove_not_selected`、新天赋非法 `unknown`、新天赋已在槽 `add_already_selected`、同天赋 `same_talent`；均不改状态、不扣道具。
- 卸下：未满可卸；卸未选天赋拒绝。
- 静态效果：t1 攻击 ×1.12、t3 防御 ×1.15、t4 生命 ×1.20、t5 暴击 +0.08、t6 闪避 +0.06。
- 酒量/醉意：t7 酒量 20、醉意增长按酒量折算、酒回复 +10%；t8 乘区 0.75；t7+t8 叠乘 0.675；t8 下正增长按 0.75 入账。
- t2：攻速 ×1.12、连击窗口 +0.3s。
- t9：醉意 50 不加，60/85 攻击 ×1.15。
- t10：普通敌人占位不加；眩晕标志、倒地标签识别 ×1.20；非控制不加成。
- 存档往返：已选天赋、忘忧散记账、锁定标志、余量、数量一致。
- P1-1 即时落值：选 t1/t3/t4 后三围即时落值（不等读档/升级/加点）；卸下 t1 攻击恢复、防御仍含 t3；忘忧散换一 t3→t5 暴击落值、防御恢复。
- P2-4 确认闸门：未满确认拒 `not_full`；选满 3 确认成功；锁定后直选/直卸拒 `locked`；锁定后忘忧散换一仍允许；往返保留锁定；坏档 `confirmed` 容错为 false。
- P2-6 容错清洗：表在时 `sanitize` 剔除表外未知 id 并去重；表缺失降级路径按 `VALID_IDS` 兜底剔除未知 id；既有坏档 `bad_id` 丢弃、重复去重、越界夹 3、坏类型回落空列表、坏计数回落 0。

## 6. 截图清单（1920×1080，opengl3）

| 阶段 | 绝对路径 |
| --- | --- |
| 选择前（0 已选） | `D:\文档\游戏文件\_worktrees_xun\m4-3-talent\xun\docs\qa\screenshots_m4_3\talent_before_select.png` |
| 选满 3（t1/t2/t3） | `D:\文档\游戏文件\_worktrees_xun\m4-3-talent\xun\docs\qa\screenshots_m4_3\talent_full_3.png` |
| 替换后（t1→t4，t2/t3/t4） | `D:\文档\游戏文件\_worktrees_xun\m4-3-talent\xun\docs\qa\screenshots_m4_3\talent_after_replace.png` |

逐张核对：无缺贴图、无控件叠压、无灰黑退化控件；文字清晰可读；漆器金框 + 暗色卡片视觉与旧 Demo 延续。

## 7. FPS / Bench（bench_60fps.gd，真实渲染窗口）

| 段 | 采样 | 平均 fps | p95 帧时 | 最大帧时 | 备注 |
| --- | --- | --- | --- | --- | --- |
| world_idle_60（锁 60 / vsync 开） | 150 帧 / 2.50s | 60.0 | 16.75 ms | 17.07 ms | idle_ok=true，p95 ≤ 18ms |
| world_bench_novsync（禁 vsync / 不限帧） | 260 帧 / 2.00s | 129.7 | 10.58 ms | 13.60 ms | 大世界空闲 |
| battle_bench_novsync（禁 vsync / 不限帧） | 217 帧 / 2.00s | 108.3 | 10.21 ms | 11.80 ms | 3×m1_1 遭遇战 |

## 8. 遗留与占位

1. **t10 控制状态判定（占位）**：当前切片敌人无眩晕/倒地状态字段，控制流状态属后续模块。钩子已留：识别 `stunned`/`downed` 布尔标志或「眩晕/倒地」标签；状态系统落地后即可触发，无需改面板与选择逻辑。
2. **t6 闪避掷骰未接入**：dodge_rate 已写入并参与面板数值；本切片敌人攻击沿用无敌帧，未做闪避掷骰减免。闪避命中结算待战斗/闪避系统模块。
3. **天赋点与忘忧散正式来源**：v1.3 未设独立天赋点，选择槽位即名额；忘忧散正式获取归酒馆/悬赏（后续模块）。白盒「补充忘忧散 +1」按钮默认隐藏，仅 `debug_mode` 调试开关开启时在面板出现，不入正式存档。
4. **t2 连击窗口 +0.3s 解析口径**：CSV 数值列只承载攻速 0.12，窗口 0.3s 从 effect 文本「连击窗口 +0.3 秒」正则解析；解析失败回落 0，不报错。
5. **基线 WARNING 归属（P2-5）**：探针启动时 `world_area.gd:396/447/487` 报区域配置/NPC/纸条缺表警告，属 M3 基线既有，非 M4-3 引入；M4-3 未改动这些路径。
6. 面板天赋卡片较多，长列表在滚动容器内；探针已用 `ensure_control_visible` 保证目标按钮在可见区域再点击。
