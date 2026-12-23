# EXT-03 小游戏模块接线说明

> **历史/状态横幅（2026-12-22 加）**：本文为 EXT-03 交付时的接线说明（「接线待办/建议挂载」口吻），副玩法现已接线入主线，文中待办不得再按未完成排期；现行接口以代码与计划书 v1.15 为准。正文保留原文，不回改。
> 口径来源：任务卡 `xun/docs/handoff/EXT-03_minigames_standalone.md`（权威）。计划书 §9 副玩法段原文（`立项版v1.3_全文.txt`）经仓库代码检索未能取回，本项目规则口径以任务卡为准，详见 `README.md`「已知偏差」。

## 1. 模块与类名

| 脚本路径（res://） | 类名 / 加载方式 | 基类 | 数据表 |
| --- | --- | --- | --- |
| `scripts/minigames/fishing.gd` | `preload` 后作为类型使用；未声明全局 `class_name`，避免与主线全局类缓存冲突 | `RefCounted` | `data/numbers/minigames_fishing.csv` |
| `scripts/minigames/farming.gd` | 同上 | `RefCounted` | `data/numbers/minigames_farming.csv` |
| `scripts/minigames/liar_dice.gd` | 同上 | `RefCounted` | `data/numbers/minigames_dice.csv` |
| `scripts/minigames/minigame_rng.gd` | 静态工具 `MiniUtil`：RNG 构造、CSV 解析、数值容错 | `RefCounted` | 无 |

所有模块均为纯逻辑：不创建节点、不读存档、不读真实时间、不依赖 autoload。随机数全部由传入的 `rng_seed` 驱动的 `RandomNumberGenerator` 产生；同 seed 与同调用序列可复现。

典型取得方式：

```gdscript
const Fishing = preload("res://scripts/minigames/fishing.gd")
const Farming = preload("res://scripts/minigames/farming.gd")
const Dice = preload("res://scripts/minigames/liar_dice.gd")

var fishing := Fishing.new(true, 12345)
var farming := Farming.new(true, 6)
var dice := Dice.new(true, 12345)
```

## 2. 公开方法

### 2.1 fishing.gd

| 方法 | 返回 | 说明 |
| --- | --- | --- |
| `init(load_data: bool = true, rng_seed: int = 0)` | `void` | 重新初始化；`_init` 同签名，故 `new(false, seed)` 亦可用 |
| `set_fish_table(rows: Array)` / `get_fish_table()` | `void` / `Array` | 注入/读取鱼表；注入行按 CSV 同字段名归一化，跳过无 id 与重复 id |
| `start_cast(bait_id: String = "")` | `Dictionary` | 进入 `waiting`；无鱼表返回 `{ok:false,error:"empty_fish_table"}`。`bait_id` 若与某鱼 `habitat` 相同则只在该栖息地池中选鱼，否则全表 |
| `tick(delta: float)` | `Dictionary` | 推进等待/咬钩窗口/拉扯；返回 `get_state()`；`delta<=0` 直接返回 |
| `hook_fish(fish_id: String = "")` | `bool` | 仅 `bite` 且窗口未过期时成功；传 fish_id 时须与咬钩鱼一致 |
| `set_reeling(active: bool)` | `void` | 收线/松线开关 |
| `get_state()` | `Dictionary` | `phase / fish_id / progress / tension / stamina / is_struggling / reeling / bite_window / bait_id / last_catch / escape_reason` |
| `to_dict()` / `from_dict(data: Dictionary)` | `Dictionary` / `void` | 含 RNG seed 与 state，保证读档后随机序列延续；缺字段/错类型回落默认 |

`phase` 取值：`idle / waiting / bite / hooked / escaped / caught`。

### 2.2 farming.gd

| 方法 | 返回 | 说明 |
| --- | --- | --- |
| `init(load_data: bool = true, plot_count: int = 6)` | `void` | `_init` 同签名 |
| `set_crop_table(rows: Array)` / `get_crop_table()` | `void` / `Array` | 注入/读取作物表 |
| `add_seeds(crop_id: String, count: int = 1)` / `set_seed_stock(...)` / `get_seeds()` | `Dictionary` / `void` / `Dictionary` | 种子库存；新实例默认无种子，主线需先发放 |
| `plant(plot_index, crop_id, seed_count: int = 1)` | `Dictionary` | 越界/未知作物/无种子/已占用/非法数量均拒绝且不改状态 |
| `water(plot_index)` | `Dictionary` | 湿润度计入 `water_count`，浇水上限为把所需天数压到 1 的次数 |
| `advance_day(days: int = 1)` | `Array` | 推进天数，返回成熟事件数组；`days<=0` 返回空数组且不推进 |
| `harvest(plot_index)` | `Dictionary` | 仅成熟可收，`items` 为 `{crop_id: yield_qty}`，收获后地块清空 |
| `get_plot(i)` / `get_state()` | `Dictionary` / `Dictionary` | 地块快照含 `crop_id / growth / water_count / ready` |
| `required_days(plot_index)` | `int` | 当前所需天数（已扣除浇水加成） |
| `to_dict()` / `from_dict(data)` | `Dictionary` / `void` | 缺字段/错类型容错；`to_dict()` 带 `crop_table` 快照，读档先恢复快照表，快照与内存表均空时兜底加载 CSV，未知作物地块原样保留不清空 |

### 2.3 liar_dice.gd

| 方法 | 返回 | 说明 |
| --- | --- | --- |
| `init(load_data: bool = true, rng_seed: int = 0)` | `void` | `_init` 同签名 |
| `set_npc_table(rows: Array)` / `get_npc_table()` | `void` / `Array` | 注入/读取 NPC 表 |
| `set_mode(mode: String)` / `set_player_coins(amount: int)` / `get_player_coins()` | `void` / `void` / `int` | 默认模式与玩家浮生钱 |
| `start_match(npc_id, bet_coins: int = 10, mode: String = "zhai")` | `Dictionary` | 错误 NPC / 非法赌注 / 非法模式返回 `{ok:false,error}`；成功返回双方骰（仅测试用） |
| `get_player_dice()` / `get_npc_dice()` / `get_current_bid()` / `is_player_turn()` | `Array` / `Array` / `Dictionary` / `bool` | 状态查询；界面只应展示玩家骰 |
| `set_dice(player_dice: Array, npc_dice: Array)` | `void` | 测试/接线用骰子注入钩子 |
| `make_bid(player: bool, quantity: int, face: int)` | `Dictionary` | 校验轮次、数量 1..总局数、点数 1..6、必须大于当前喊法 |
| `challenge(challenger_is_player: bool)` | `Dictionary` | 亮骰清点并结算；返回 `winner/loser/actual_count/bid_quantity/bid_face/coin_delta/debt_delta/interest_wines_owed/...` |
| `borrow_coins(player: bool, amount: int)` | `Dictionary` | 借款记 `debt`，每次借款 `interest_wines_owed +1` |
| `losses_vs(npc_id)` / `wins_vs(npc_id)` / `can_continue(npc_id = "")` | `int` / `int` / `bool` | 同一对手累计输 3 次后 `can_continue` 为 false |
| `get_debt()` / `get_interest_wines_owed()` / `get_state()` | `int` / `int` / `Dictionary` | 状态查询 |
| `to_dict()` / `from_dict(data)` | `Dictionary` / `void` | 跨局累计欠债/利息/胜负计数可序列化 |

## 3. 信号

| 模块 | 信号 | 参数 |
| --- | --- | --- |
| fishing | `fish_caught(result: Dictionary)` | 钓起奖励字典 |
| fishing | `fish_escaped(reason: String)` | `missed_bite / line_snap / no_fish` |
| farming | `plot_matured(plot_index: int, crop_id: String)` | 成熟地块 |
| farming | `plot_harvested(plot_index: int, crop_id: String)` | 已收获地块 |
| liar_dice | `match_finished(result: Dictionary)` | 结算结果 |

信号仅为可选通知；纯逻辑测试不依赖信号，主线可连也可不连。

## 4. 需主线传入 / 保存的字段

| 模块 | 主线需传入 | 主线需保存（模块 `to_dict()` 输出） |
| --- | --- | --- |
| fishing | `rng_seed`、当前 `bait_id`（可选）、每帧 `delta`、玩家收线输入 | `phase/fish_id/progress/tension/stamina/is_struggling/reeling/wait_elapsed/wait_needed/bite_window/hook_time/struggle_cycle/bait_id/last_catch/escape_reason/rng_seed/rng_state` |
| farming | `plot_count`（默认 6）、作物种子发放、游戏天数推进调用 `advance_day` | `day/plot_count/plots[{crop_id,growth,water_count,ready}]/seeds/crop_table` |
| liar_dice | `rng_seed`、`player_coins`、`npc_id`、`bet_coins`、`mode`、玩家喊骰/开骰输入 | `player_coins/debt/interest_wines_owed/losses/wins/npc_coins/rng_seed/rng_state/default_mode/last_result` |

## 5. 与 GameState.to_dict/from_dict 的字段映射建议

主线 `GameState` 已有 `day / materials / wines / flags / consumables` 等字段，建议按下列方式挂载（本次不改主线脚本）：

- 存档新增一个顶层键 `minigames`，其值为三模块 `to_dict()` 的合并：
  - `minigames.fishing = fishing.to_dict()`
  - `minigames.farming = farming.to_dict()`
  - `minigames.dice = dice.to_dict()`
- 天数：`farming.to_dict()["day"]` 与 `GameState.day` 同源。建议以 `GameState.day` 为准；读档后由主线调用 `farming.from_dict()` 时把 `day` 覆写为 `GameState.day`，或在 `GameState.advance day` 流程中同步调用 `farming.advance_day(1)`，避免两处天数漂移。
- 奖励入账：`fishing` 的 `last_catch.item/qty` 映射为 `GameState.materials` 或 `consumables`（依物品类型）；`last_catch.currency` 映射为浮生钱字段（主线若用 `flags["coins"]` 或独立字段，由主线决定，本模块不直接写）。
- 种子/作物：`farming.seeds` 与 `GameState.materials` 中 `*_seed` 条目二选一作为权威源；建议主线只保留一份，读档时 `farming.set_seed_stock()` 覆盖。
- 酒令欠债：`dice.debt` / `dice.interest_wines_owed` 建议镜像到 `GameState.flags["dice_debt"]` / `flags["dice_interest_wines"]`；利息 `interest_wines_owed` 计数归零时由主线按一坛酒扣除（例如 `consume_wine("zhuojiu")`，具体酒种由主线定）。
- 胜负计数：`dice.losses` 供 UI 调用 `can_continue(npc_id)` 拦截第 4 局；本模块不主动阻止 `start_match`。
- RNG：`rng_seed/rng_state` 必须随存档保存，否则读档后随机序列重置，破坏可复现性。

## 6. 数据表加载

三张 CSV 位于 `res://data/numbers/`，使用 `FileAccess.open` 读取，不依赖 Godot 的 `.import` 资源导入。若项目后续需要让 Godot 编辑器识别为资源，可自行补 `.import` 文件（`importer="keep"`）；本模块不新增 `.import` 文件。

按任务卡约定，测试/无数据场景可用 `set_*_table()` 注入行数据，逻辑未硬编码鱼种/作物/NPC 列表。

## 7. 确定性复现

- 同 `rng_seed` + 同调用序列 ⇒ 同结果（咬钩鱼种、骰子、钓鱼重量）。
- `from_dict` 恢复 `rng_state` 后继续推进，结果与未存档时一致。
- `advance_day` 不消费随机数，纯按天数推进。
