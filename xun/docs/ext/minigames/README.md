# EXT-03 三套副玩法规则与数值说明

> 口径来源：任务卡 `docs/handoff/EXT-03_minigames_standalone.md` 为权威。计划书 §9 副玩法段原文（`specs/立项版v1.3_全文.txt`，约 1079–1081 行）经仓库代码检索未能取回，故本文件规则口径以任务卡为准；若主线拿到计划书原文后发现差异，以计划书为准再调表，无需改逻辑。

## 1. 钓鱼

### 1.1 规则最终口径

抛竿 → 等待咬钩 → 短暂咬钩窗口提竿 → 拉扯 → 收线满 100 钓起 / 张力超过 100 跑鱼。

- 鱼挣扎时必须松线（不收线），鱼累了/不挣扎时才收线；乱拉必跑。
- 咬钩窗口内未提竿则脱钩（`escape_reason = missed_bite`）。
- 张力 > 100 跑鱼（`line_snap`）；进度 ≥ 100 钓起。
- `bait_id` 若匹配某鱼 `habitat`，则只在该栖息地池选鱼，否则全表。
- 鱼种按稀有度加权随机；同 seed 可复现。

### 1.2 数值表（脚本内常量）

| 常量 | 值 | 含义 |
| --- | --- | --- |
| `BITE_WINDOW` | 0.7 s | 咬钩提竿窗口 |
| `TENSION_MAX` | 100 | 张力上限，超过即跑鱼 |
| `TENSION_REEL_IDLE` | 18.0 /s | 鱼不挣扎时收线的张力增速 |
| `TENSION_REEL_STRUGGLE` | 70.0 /s | 鱼挣扎时收线的张力增速（× `reel_resist`） |
| `TENSION_SLACK_DECAY` | 40.0 /s | 松线时张力回落 |
| `PROGRESS_REEL_IDLE` | 80.0 /s | 鱼不挣扎时收线进度增速 |
| `PROGRESS_REEL_STRUGGLE` | 6.0 /s | 挣扎时收线进度增速 |
| `PROGRESS_SLACK_DECAY` | 8.0 /s | 松线时进度缓慢回落 |
| `STAMINA_DRAIN_STRUGGLE` | 6.0 + 3×`struggle_power` /s | 挣扎时体力消耗 |
| `STAMINA_DRAIN_REEL` | 1.5 /s | 不挣扎且收线时体力消耗 |
| `MAX_DELTA` | 0.5 s | 单次 tick 的 delta 上限，防卡顿跳变 |

挣扎周期 = `clamp(2.4 / struggle_power, 0.6, 2.4)` 秒；周期内前半段挣扎、后半段不挣扎。体力归零后永久不再挣扎。

### 1.3 稀有度权重与数据规模

| 稀有度 | 权重 | CSV 中条数 |
| --- | --- | --- |
| common | 50 | 10 |
| uncommon | 28 | 6 |
| rare | 14 | 4 |
| epic | 6 | 3 |
| legendary | 2 | 2 |

稀有度概率 = 权重 / 当期候选池权重和（例如全表 100 分制下 common 50%、uncommon 28%、rare 14%、epic 6%、legendary 2%）。`minigames_fishing.csv` 共 25 行鱼，表头严格按任务卡 14 列。

### 1.4 平衡校验（静态模拟，非 Godot 实机）

以 `delta = 0.2 s`、常见鱼 `struggle_power=0.5 / stamina=5`（对齐 CSV 的 `jiyu`）模拟：

- 合理操作（挣扎松线、不挣扎收线）：`hooked` 阶段 **11 tick** 钓起，落在任务卡要求的 5–20 tick 区间。
- 乱拉（全程收线）：强鱼 `struggle_power=3.0 / reel_resist=2.0` **6 tick** 张力爆表跑鱼。

tick 数与 `delta` 相关：上述结论以 0.2 s 为基准；主线若用其他帧步长，需自行复核。

## 2. 种田

### 2.1 规则最终口径

默认 6 块田。种下种子后按游戏天数长成；浇水规则为**加速成熟**（减少所需天数），不是保持湿润；成熟后收获得食材/酿酒辅料，未成熟不可收。

- 每块田记录 `crop_id / growth / water_count / ready`。
- 所需天数 = `max(1, grow_days - water_bonus_days × water_count)`，浇水次数上限为把所需天数压到 1 所需的次数。
- `advance_day(days)` 对所有未成熟地块累加生长天数并返回成熟事件；同一地块只触发一次成熟事件。
- 收获返回 `{crop_id: yield_qty}`，并清空地块；种子不返还。
- 存档快照自带作物表；读档先恢复快照表，快照与内存表均空时兜底加载 CSV，未知作物地块原样保留不清空。
- 新实例默认无种子，主线须先调用 `add_seeds()` / `set_seed_stock()`。

### 2.2 数值表

- `plot_count` 默认 6（可构造注入，范围 1–99）。
- `grow_days` 1–7（CSV 已校验）；`water_bonus_days` 0–3；`yield_qty` ≥1。
- `minigames_farming.csv` 共 10 行作物，表头严格按任务卡 9 列。
- `use_tag` 取值：`brew_aux / food / herb`，供主线把产出接到酿酒材料/食材/药材。

## 3. 酒令大话骰

### 3.1 规则最终口径

玩家与 NPC 各 5 颗 6 面骰，轮流喊「数量+点数」。下家可加注（数量 +1，或同数量点数加大）或「开/质疑」。

- 两种模式：`zhai`（喊斋，1 只算 1，默认）/ `wild`（1 可当万能，喊 1 时 1 只算 1）。默认 `zhai` 贴合「喊斋」。
- 质疑后亮骰清点：喊法成立（`actual_count >= bid_quantity`）则质疑者输，否则喊者输。
- 输家按赌注扣浮生钱；钱不够时自动借款补足，借款计入 `debt`，**每次借款利息为一坛酒**（`interest_wines_owed += 1`）。具体扣哪坛酒由主线决定。
- 同一对手累计输 3 次后 `can_continue()` 返回 false，界面层应停手；第 4 局由上层拦截（逻辑不主动阻止 `start_match`）。
- NPC 输钱时最多付出其现有浮生钱，不足部分本模块不追债。

### 3.2 数值表

| 项 | 值 |
| --- | --- |
| 每人骰数 | 由 NPC 表 `dice_count` 决定（当前 5） |
| 面数 | 6 |
| 默认赌注 | 10（NPC 表各自 `bet_coins` 供 UI 预填） |
| 默认浮生钱 | 100（可由 `set_player_coins()` 覆盖） |
| 连续输上限 | 3 |
| 借款利息 | 每次借款 +1 坛酒 |

`minigames_dice.csv` 共 5 行 NPC，表头 7 列；`prefers_wild` 为界面提示字段，逻辑不强制套用。

## 4. 已知偏差

1. 计划书 §9 原文未取回，规则口径以任务卡为准；若与计划书细节不符，需以计划书为准调整 CSV 数值或脚本常量（逻辑结构无需改）。
2. 本模块不创建节点、不读存档、不与 `GameState` 直接交互；所有主线接线（发种子、奖励入账、利息扣酒、天数同步、存档挂载）见 `INTEGRATION.md`。
3. 骰子 NPC 的喊骰策略未实现 AI 决策：`make_bid` / `challenge` 由上层驱动，本模块只做合法性校验与结算。任务卡未要求 NPC 自动出价。
4. 钓鱼「等待咬钩」使用 RNG 时间 0.4–1.0 s；若需按鱼塘/天气调整，应改脚本常量或注入鱼表，不改状态机。
5. 借款利息采用「每次借款记 1 坛酒」的简化口径；还款周期与酒种由主线定义，本模块只累计计数。
6. CSV 未附 `.import` 文件；模块以 `FileAccess` 直读，编辑器资源导入非必需。
7. 三条测试脚本已交付，但实机运行由用户执行；本仓库内未附 Godot 实机 `RESULT` 输出，静态校验结果见 `DELIVERY_EXT-03.md`。
