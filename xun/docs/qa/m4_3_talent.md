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

- `scripts/systems/talent_system.gd`：读 talents.csv；已选列表（上限 3）；`select` / `unselect` / `replace`；效果乘区与加成查询；失败原因枚举。
- `tests/test_m4_3_talent.gd`：headless 测试，116 条断言。
- `tests/capture_m4_3_talent.gd`：真实窗口探针（opengl3，1920×1080，真实 push_input 键鼠）。
- `docs/qa/screenshots_m4_3/`：3 张实拍截图。

### 共享文件改动点（小而集中）

| 文件 | 改动 |
| --- | --- |
| `scripts/autoload/game_state.gd` | 新增 `talent_system` 字段与 `talent_wangsan_used` 计数；`_ready` 实例化 TalentSystem；`to_dict`/`from_dict` 序列化往返；`_coerce_talents` 容错（去重、丢未知 id、夹到 3、坏类型回落空列表、坏计数回落 0）；醉意增长/酒回复乘区叠加天赋酒量与 t8 乘区 |
| `scripts/systems/stats_system.gd` | `recalc` 接入 t1/t3/t4 静态乘区、t5/t6 追加值；乘区缺失时回落 1.0 |
| `scripts/battle/battle_manager.gd` | 玩家攻击结算叠加 t9/t10 动态攻击乘区（防御/生命/暴击/闪避已在 recalc 落静态部分） |
| `scripts/player/player.gd` | t2 攻速折算攻击冷却；醉步追斩连击窗口 +0.3s；系统缺失时回落默认 |
| `scripts/ui/system_panel.gd` | 新增第 6 页签「天赋」（`TAB_TALENT=5`）；10 条天赋卡片、已选 3 槽、剩余槽位/忘忧散数量、选择/替换/卸下按钮、白盒补忘忧散入口；结果提示成功金/失败红；按钮名 `TalentBtn_<id>`、`GiveWangsanBtn` |
| `data/localization/zh_CN.csv` | 新增 17 条天赋页文案（页签、槽位、忘忧散、选择/替换/卸下、7 条失败原因、提示与调试入口）；行数 85 → 102 |
| `tests/validate_data.gd` | zh_CN 期望行数同步为 102 |
| `tools/validate_data.py` | zh_CN 行数期望同步为 102（原先 None 不校验） |

未改动：其他 worktree、主工程 `游戏骨架\xun`、`xun_v13`（只读参考）、`docs/reference`、`docs/plan`、`docs/qa/_crop`、`游戏计划书`；未执行 git 命令。

## 3. 怎么用（本地实机）

1. 启动后进大世界，按 `Tab` 打开系统面板，切到「天赋」页签。
2. 未满 3 个：点未选天赋卡片的「选择」入槽；点已选卡片的「卸下」移出。
3. 满员后：点未选天赋「替换」进入替换选择（提示先选要换上的天赋），再点一个已选天赋完成换一；每次换一消耗 1 个忘忧散。
4. 白盒调试入口：面板内「补充忘忧散 +1（调试）」按钮，直接 +1 个忘忧散。正式获取来源归后续酒馆/悬赏模块。
5. 失败拒绝口径：未知 id、重复选择、满员直选、无忘忧散、被换者未选、新天赋已在槽、同天赋，均拒绝且状态/库存不变。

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
[PASS] test_m4_3_talent.gd     pass=116 fail=0 script_err=0
[PASS] test_quest_flow.gd      pass=39  fail=0 script_err=0
[PASS] test_rule_book.gd       pass=34  fail=0 script_err=0
[PASS] test_save_load.gd       pass=32  fail=0 script_err=0
[PASS] test_state_core.gd      pass=23  fail=0 script_err=0
[PASS] test_wine_effects.gd   pass=42  fail=0 script_err=0
[PASS] validate_data.gd        pass=23  fail=0 script_err=0
RESULT pass=519 fail=0 script_error=0
```

- 基线保留：main 7 个 234 + M4-1 146 + 校验 23 = 403，未删改弱化；M4-3 新增 116。
- 0 SCRIPT ERROR。

### 5.2 数据校验

- GDScript `validate_data.gd`：pass=23 fail=0。
- Python `validate_data.py`：pass=73 fail=0（zh_CN 102 行、talents 10 行 id 唯一，列名一致）。

### 5.3 探针输出摘录（真实窗口）

```
STEP[world] state=1 level=1 realm=一酌
PASS 开场为 1 级
PASS 开场境界一酌
STEP[panel] 天赋已选 0 个，忘忧散 0
PASS 选择前已选 0 个
STEP[pick] 点击天赋 t1
STEP[pick] 点击天赋 t2
STEP[pick] 点击天赋 t3
STEP[full3] 已选 3 个：["t1", "t2", "t3"]
PASS 选满 3 个
PASS 已含 t1/t2/t3
STEP[replace_give] 点击补充忘忧散
STEP[replace_pick] 点选要换上的 t4（进入替换选择）
STEP[replace_swap] 点下已选 t1 完成换一
STEP[after_replace] 已选 3 个：["t2", "t3", "t4"] 忘忧散余量=0 已用=1
PASS 替换后 t4 入槽
PASS 替换后 t1 离槽
PASS 替换后仍是 3 个
PASS 忘忧散换一扣到 0
PASS 已用忘忧散记账 1
PROBE RESULT pass=10 fail=0
```

### 5.4 测试覆盖（test_m4_3_talent.gd，116 断言）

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
- 存档往返：已选天赋、忘忧散记账、余量、数量一致。
- 容错：空档缺字段；未知 id 丢弃、重复去重、越界夹 3、坏类型回落空列表、坏计数回落 0。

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
| world_idle_60（锁 60 / vsync 开） | 151 帧 / 2.52s | 60.0 | 16.77 ms | 16.97 ms | idle_ok=true，p95 ≤ 18ms |
| world_bench_novsync（禁 vsync / 不限帧） | 275 帧 / 2.00s | 137.2 | 10.00 ms | 10.32 ms | 大世界空闲 |
| battle_bench_novsync（禁 vsync / 不限帧） | 234 帧 / 2.00s | 116.9 | 9.60 ms | 12.99 ms | 3×m1_1 遭遇战 |

## 8. 遗留与占位

1. **t10 控制状态判定（占位）**：当前切片敌人无眩晕/倒地状态字段，控制流状态属后续模块。钩子已留：识别 `stunned`/`downed` 布尔标志或「眩晕/倒地」标签；状态系统落地后即可触发，无需改面板与选择逻辑。
2. **t6 闪避掷骰未接入**：dodge_rate 已写入并参与面板数值；本切片敌人攻击沿用无敌帧，未做闪避掷骰减免。闪避命中结算待战斗/闪避系统模块。
3. **天赋点与忘忧散正式来源**：v1.3 未设独立天赋点，选择槽位即名额；忘忧散正式获取归酒馆/悬赏（后续模块）。本切片仅提供面板白盒「补充忘忧散 +1」调试入口，QA 第 3 节已注明用法。
4. **t2 连击窗口 +0.3s 解析口径**：CSV 数值列只承载攻速 0.12，窗口 0.3s 从 effect 文本「连击窗口 +0.3 秒」正则解析；解析失败回落 0，不报错。
5. **「确认前可重选」的确认步骤**：本切片未做确认闸门。未满可直接卸下重选；满员后更换必须走忘忧散一次换一。后续若加确认流程，选择/替换规则在 TalentSystem 内收口。
6. 面板天赋卡片较多，长列表在滚动容器内；探针已用 `ensure_control_visible` 保证目标按钮在可见区域再点击。
