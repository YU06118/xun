# M5 三副玩法接线 QA 报告（钓鱼 / 种田 / 酒令大话骰）

- 模块：M5 副玩法游戏内接线——UI 面板、世界入口、GameState 持久化与奖励、本地化、headless 测试、实机截图。
- 工作目录：`D:\文档\游戏文件\游戏骨架\_wt\m5-minigames`（worktree 分支 `feat/m5-minigames`，起点 main `de991c0`，已合 EXT-03 副玩法模块与 main 上 M4-7 等）。
- 边界：未改动主工作树 `xun`，未 push，未合并 main，未改计划书，未改 `xun_v13`；未新增/改动成就表口径。
- 本轮结论：**通过**，无 P0；全量回归 0 fail / 0 script_error；实机探针 0 SCRIPT ERROR。遗留 P2 见 §7。

## 1. 怎么玩

### 1.1 钓鱼（`minigame_fishing_panel.gd`，逻辑委托 EXT-03 `fishing.gd`）

1. 进面板默认「钓鱼」页，点「抛竿」进入等待。
2. 咬钩时状态切到「咬钩」，在起竿窗口内点「起竿」挂钩。
3. 拉扯阶段：鱼挣扎时松线（松开「按住收线」），鱼松劲时按住收线，控制张力不崩断、收线进度拉满。
4. 钓起：鱼获计数 +1、图鉴去重登记，按鱼档给浮生钱；错过窗口 / 张力崩断则脱钩，不发奖励。
5. 界面：鱼线张力、收线进度、鱼体力三条进度条；状态文案随阶段切换；底部显示渔获条数与图鉴种类。

### 1.2 种田（`minigame_farming_panel.gd`，逻辑委托 EXT-03 `farming.gd`）

1. 种子行选择作物，地块卡片选地块，点「播种」。
2. 点「浇水」减少生长天数；点「歇一日」推进一天生长。
3. 作物成熟（进度达到所需天数）后点「收获」，作物入材料库存，地块清空。
4. 界面：6 块地块卡片显示空地 / 作物与生长进度；种子按钮显示余量；播种 / 浇水 / 歇一日 / 收获四个操作。

### 1.3 酒令大话骰（`minigame_dice_panel.gd`，逻辑委托 EXT-03 `liar_dice.gd`）

1. 选对手开局（注额按对手表）。
2. 选点数（1–6）、调个数，点「喊价」抬价；轮到对手由内置简单 AI 抬价或开盅。
3. 任一方点「开盅」结算：比对实际点数与喊价，判定胜负；赢家按注额收浮生钱，输家扣钱（余额不为负）。
4. 界面：双方骰子、当前喊价、点数 / 个数选择、喊价 / 开盅按钮、欠账与利酒记录、结算结果文案。

## 2. 入口

| 入口 | 位置 / 触发 | 接线 |
| --- | --- | --- |
| 世界交互点·河边钓鱼 | 钓鱼点占位坐标，靠近按 F | `world_area.gd` 注册 `kind=minigame,minigame=fishing`，发 `minigame_requested("fishing")`；`main.gd` `_on_minigame_requested` → `_open_minigame` |
| 世界交互点·自留地 | 农田占位坐标，靠近按 F | 同上，`minigame=farming` |
| 世界交互点·酒肆骰桌 | 骰桌占位坐标，靠近按 F | 同上，`minigame=dice` |
| 系统面板入口 | 系统面板标题行「酒肆小游戏」按钮 | `system_panel.gd` 发 `minigame_open_requested`；`main.gd` `_on_panel_minigame` 先关系统面板回世界，再开副玩法面板 |

- 面板节点：`MinigamePanel`（CanvasLayer，`PROCESS_MODE_ALWAYS`，layer 14）；三页签切换，子面板挂总面板下。
- 关闭：Esc 或「离开（Esc）」回到大世界；打开期间世界停用、HUD 变暗。
- 世界交互点当前为占位坐标（`FISH_SPOT_DEFAULT` / `FARM_SPOT_DEFAULT` / `DICE_SPOT_DEFAULT`），随 M6 场景落地调整。

## 3. 数据与状态持久化

- 中枢：`scripts/systems/minigame_hub.gd`（RefCounted，无 `class_name`），持有钓鱼 / 种田 / 骰局三个 EXT-03 实例，负责奖励入账、跨局统计、存档往返。
- GameState 字段：`minigame_hub: RefCounted`；`_ready` 构造并 `setup(self)`；`to_dict` 带 `minigames` 段；`from_dict` 容错回填；`reset` 复位并重新发新手种子。
- 存档段结构：`fishing` / `farming` / `dice`（各模块自身序列化）+ `stats`（`catches`、`catalog`、`harvests`、`dice_wins`、`dice_losses`、`dice_streak`、`dice_played`）。
- 往返覆盖：种田地块状态、鱼获计数 / 图鉴、骰局战绩与池余额；存档后重进恢复。
- 旧档容错：空档、坏类型字段（字符串 / 数字 / 空字典混入）不崩溃；缺 `minigames` 段按空档重建。

## 4. 奖励口径

| 玩法 | 入账 | 说明 |
| --- | --- | --- |
| 钓鱼 | 鱼获进材料库存计数（`materials[fish_id]`），图鉴登记 `fish_id`；鱼档 `reward_currency` 发浮生钱 | `loot.csv` 无鱼道具行，当前不建独立道具；鱼获以计数 + 钱入账（见 §7 P2-2） |
| 种田 | 收获作物进材料库存（`materials[crop_id] += yield_qty`），收成次数 +1 | 作物 10 种，生长天数 / 浇水加成 / 产量读 `minigames_farming.csv` |
| 酒令骰 | 结算 `coin_delta` 回冲浮生钱（`flags["money"]`），余额夹到非负；记胜负 / 连赢 / 对局数 | 债务 / 利酒仅记录，未接偿还流程（见 §7 P2-4） |

- 新手种子：新档下发 `jiu_zao / dao_sui / zhu_xie / xiang_hui` 各 3 份。
- 成就：本轮只记录战绩，**未改动** `achievements.csv`；7/12/15/41 等成就口径是否接入待确认（见 §8）。

## 5. 测试数字

### 5.1 headless 单测 / 校验

| 脚本 | 结果 |
| --- | --- |
| `tests/test_m5_minigames_ui.gd`（M5 接线） | pass=61 fail=0 |
| `tests/test_ext_minigames_fishing.gd`（EXT-03 回归） | pass=19 fail=0 |
| `tests/test_ext_minigames_farming.gd`（EXT-03 回归） | pass=28 fail=0 |
| `tests/test_ext_minigames_dice.gd`（EXT-03 回归） | pass=38 fail=0 |
| `tests/validate_data.gd`（GDScript 数据校验） | pass=38 fail=0 |
| `tools/validate_data.py`（Python 数据校验） | pass=94 fail=0 |

### 5.2 全量回归（`tests/run_regression.ps1`）

- **RESULT pass=1247 fail=0 script_error=0**。
- 既有断言未削弱：本轮新增 M5 用例 61 条；回归总数 1247 = 基线 1186 + 新增 61。

### 5.3 本地化

- 新增 `mg.*` 键 58 个，`zh_CN / en_US / ja_JP / zh_TW` 四语均补齐。
- `tools/check_localization.py`：fail=4，与基线一致（`en_US` / `ja_JP` 相对 `zh_CN` 的旧键集合与顺序差异为既有问题，非本轮新增）；缺译运行时回落 `zh_CN`。本轮未新增 fail。

### 5.4 实机探针（opengl3，1920×1080）

- 探针脚本：`tests/probe_m5_minigames.gd`（未纳入本次提交，复跑见 §9）。
- 结果：**pass=15 fail=0，0 SCRIPT ERROR**；探针脚本化单局测得 FPS=6.0（未做长时间交互压测，见 §7 P2-1）。
- 覆盖：钓鱼起竿钓起、种田播种浇水歇一日收获、骰桌开局喊价开盅结算；面板打开 / 关闭 / 回世界。

## 6. 截图清单

目录：`D:\文档\游戏文件\游戏骨架\_wt\m5-minigames\xun\docs\qa\screenshots_m5_minigames\`

| 文件 | 内容 |
| --- | --- |
| `01_fishing_open.png` | 钓鱼页初始状态：待竿、三条空进度条、渔获 0 条 · 图鉴 0 种 |
| `02_fishing_caught.png` | 钓鱼结果：钓起鲈鱼（uncommon），浮生钱 +30 ×1，渔获 1 条 · 图鉴 1 种 |
| `03_farming_open.png` | 种田页初始：第 1 天，6 块空地，四种新手种子各 3 |
| `04_farming_harvest.png` | 种田结果：第 2 天，收获入库酒糟 ×2，地块清空，种子余量更新 |
| `05_dice_open.png` | 骰桌页初始：5 名对手、骰子 ？？？、喊价 / 开盅待选 |
| `06_dice_result.png` | 骰局结算：你赢了，浮生钱 +10（余 40），喊 2 个 3，实出 4 |

- 已逐张自检：无文字截断、无控件叠压、无缺失按钮；墨黑 / 鎏金配色与既有面板一致。

## 7. 已知问题与遗留 P2

1. **FPS 待真机复核**：实机 FPS 为脚本化单局测量（6.0），未做长时间交互压测；真实游玩帧率需交互式真机复核。
2. **鱼获无独立道具行**：`loot.csv` 未建鱼道具条目，当前鱼获走材料库存计数 + 浮生钱；图鉴仅存 `fish_id` 列表，无详情页。
3. **世界点位为占位坐标**：钓鱼 / 种田 / 骰桌交互点位置随 M6 场景落地调整。
4. **骰桌 AI 与债务流程**：NPC 为面板内置简单抬价 / 开盅，未接性格 / 话术分支；亏损债务与利酒仅记录，未接偿还流程。
5. **种田时间推进**：生长靠「歇一日」按钮推进，未接游戏内真实天数流逝 / 时间系统。
6. **旧键缺译**：`en_US` / `ja_JP` 部分既有中文键本就缺译（基线 fail），本轮只保证 `mg.*` 58 键四语齐全。

## 8. 待哲确认项

1. 鱼获是否需要补 `loot.csv` 独立道具行，并做图鉴详情展示。
2. 骰局亏损债务 / 利酒的后续偿还规则是否在本模块落地，还是留到后续债务系统。
3. 三玩法对应成就（7 / 12 / 15 / 41 口径）是否本轮接入 `achievements.csv`；当前只记战绩，未改成就表。

## 9. 复跑命令

```powershell
$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'
$G = 'D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe'
# M5 接线单测
& $G --headless --path . --script res://tests/test_m5_minigames_ui.gd
# 全量回归
pwsh -File tests/run_regression.ps1
# 数据校验
python tools/validate_data.py
& $G --headless --path . --script res://tests/validate_data.gd
# 实机探针（截图落 docs/qa/screenshots_m5_minigames/）
& $G --rendering-driver opengl3 --path . --script res://tests/probe_m5_minigames.gd
```
