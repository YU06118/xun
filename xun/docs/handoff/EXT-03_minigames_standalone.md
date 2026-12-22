# EXT-03 · 钓鱼 / 种田 / 酒令大话骰 · 独立逻辑模块

> **【已交付关闭 · 历史任务卡，勿按本文执行】** 本卡任务已交付并合入 `main`，任务分支与下文的 push 指令均已失效。文中口径已被《醺·游戏计划书》v1.15（含 2026-12-22 勘误注记）与作者 2026-12-22 八项定版取代；本文仅保留作交付追溯。现行口径：文本四语（简体中文/繁体中文/英文/日文）+ AI 配音三语（中文/英文/日文，繁体文本共用中文配音）；「夜渡留影」保留、v1.0 包含；BGM 目标 32 首；水墨分镜 46 帧；成就数以代码实测为准：45个（含四人同归，隐藏5）；商店文案按完整愿景写、未落地项标注开发中；docx 为导出件、md 为唯一源；QA/反馈截图移出主仓仅为方案、尚未执行。
>
> **与现行口径的冲突点（逐项）**：
> - **依据作废**：必读的 v1.3 立项全文 §9 与 `migration_v13_inventory.md`（仓库中已不存在）已被计划书 v1.15 取代；三副玩法的现行口径见计划书 §9.7（钓鱼/种田/酒令大话骰全部保留，方向与本卡一致，细节数值以 v1.15 与现行数据表为准）。
> - **「独立模块、主线后续接线」时态作废**：本卡的「不依赖主场景、不要改主线脚本、接线由主线做」是任务期隔离要求；模块已交付合入 `main`，接线与存档挂载现状以现行代码和 `xun/docs/ext/minigames/INTEGRATION.md` 的后续状态为准，本卡的 API 清单为交付时快照，后续改动不回写本卡。
> - **内容范围勿误读**：本卡只含三个副玩法；第 4 章隐藏支线副本「夜渡留影」不在本卡内，且已定版保留、v1.0 包含，不得据本卡认为副内容只有三件套。
> - **语言口径补记**：本卡数据表与文案为中文口径；现行文本四语（简繁英日）+ AI 配音三语（中/英/日，繁体共用中文配音），副玩法新增文本须同步四语。

- **任务分支**：`ext/minigames`
- **目标**：按 v1.3 计划书“三个副玩法全部保留”的要求，独立实现三套**不依赖主场景和 UI**的纯 GDScript 逻辑模块、数据表与 headless 测试。主线后续负责把逻辑接到世界交互、HUD 和存档；本次不要改主线脚本。
- **依赖**：无。可与主线并行；只新增文件，不动已有脚本。
- **必读**：
  - `xun/docs/handoff/specs/立项版v1.3_全文.txt` 中 §9 副玩法段（约 1079–1081 行：钓鱼 20+ 鱼种/拉扯，种田默认 6 块田/按游戏天数长成，酒令大话骰喊斋/赌浮生钱与酒/可借钱还利息一坛酒）
  - `xun/docs/plan/migration_v13_inventory.md` §4.16
  - 现有代码风格：`xun/scripts/systems/wine_effects.gd`、`xun/scripts/autoload/game_state.gd`（只读参考，不要修改）

## 允许修改 / 新增的路径

- `xun/scripts/minigames/**`（新增，建议拆为 `fishing.gd`、`farming.gd`、`liar_dice.gd`，可加 `minigame_rng.gd`）
- `xun/data/numbers/minigames_fishing.csv`、`minigames_farming.csv`、`minigames_dice.csv`（新增表）
- `xun/tests/test_ext_minigames_*.gd`（新增测试，只新增此命名）
- `xun/docs/ext/minigames/**`（设计说明、接线说明、数据说明）
- `xun/tools/minigames/**`（可选：数据生成/校验脚本）
- `DELIVERY_EXT-03.md`

**禁止修改**：`scripts/autoload/**`、`scripts/main.gd`、`scripts/player/**`、`scripts/battle/**`、`scripts/ui/**`、`scripts/world/**`、`scripts/systems/**`、现有 CSV、`project.godot`、`tests/` 下已有文件、计划书原文。

## 通用接口要求

- 语言：GDScript（Godot 4.8），每个模块一个 `RefCounted` 类脚本，顶部 `class_name` 可用或由测试 `preload` 加载；不要引入 autoload、不要用 `OS.get_ticks` 等真实时间，所有随机数用传入的 `RandomNumberGenerator` 或整数 seed，保证同 seed 结果可复现。
- 纯逻辑，不创建 `Control`/节点，不读写用户存档；需要持久化的状态用 `to_dict() -> Dictionary` / `from_dict(data) -> void` 容错实现（缺字段/类型错不崩，回落默认值）。
- 数据从 `res://data/numbers/minigames_*.csv` 读取；但测试/无数据时允许构造函数注入列表，不能把全部鱼种/作物硬编码死在逻辑里。
- 每个模块提供清晰的状态查询（例如 `get_state()`），信号可选（纯逻辑测试能直接断言即可）。

## 1. 钓鱼 `fishing.gd` + `minigames_fishing.csv`

**玩法**：抛竿 → 等待咬钩 → 拉扯。鱼挣扎时应该松线（不拉/放线），鱼累了/不挣扎时收线。线张力爆表则跑鱼；收线进度满则钓起。

必须有至少 **20 种鱼**，CSV 表头固定：
`id,name,rarity,struggle_power,stamina,reel_resist,reward_currency,reward_item,reward_qty,recipe_drop,weight_min,weight_max,habitat,notes`
- `id` 唯一英文小写下划线；`rarity` 为 `common/uncommon/rare/epic/legendary`；数值为正数；`recipe_drop` 填酒方 id 或空；`habitat` 可填 `river/pond/pond_night/well/marsh` 等。

**建议 API**（可增加但不要减，测试按这些方法覆盖）：
- `init(load_data: bool = true, rng_seed: int = 0)`
- `start_cast(bait_id: String = "") -> Dictionary`：进入等待/开始一次钓鱼，返回当前状态；没有有效鱼表时返回 `{ok:false,error:...}` 不崩。
- `tick(delta: float) -> Dictionary`：推进内部时间；等待阶段随机（或按确定性时间表）进入咬钩；咬钩后给一个短暂窗口，错过则脱钩。
- `hook_fish(fish_id: String = "") -> bool`：咬钩窗口内提竿；未咬钩返回 false。
- `set_reeling(active: bool) -> void` / `tick`：收线时进度增加但张力增加；松线时张力回落但进度缓慢下降（按设计调平衡）。
- `get_state() -> Dictionary`：至少包含 `phase`（`idle/waiting/bite/hooked/escaped/caught`）、`fish_id`、`progress`、`tension`、`stamina`、`is_struggling`。
- 结果：张力 > 100 跑鱼；进度到 100 钓起并输出奖励；`to_dict/from_dict` 往返。
- 数值约束：三条常见鱼在合理操作下 5–20 次 tick 能钓起，乱拉必跑；不同稀有度有难度差异。

## 2. 种田 `farming.gd` + `minigames_farming.csv`

**玩法**：默认 6 块田（`plot_count = 6`），种下种子后按游戏天数长成，期间可浇水（加速或保持湿润由你定，但必须写进说明），成熟后收获得食材/酿酒辅料；未成熟不可收。

CSV 表头固定：
`id,name,grow_days,seed_cost,water_bonus_days,yield_qty,use_tag,unlock_chapter,notes`
- 至少 8 种作物，`grow_days` 1–7 的整数；`use_tag` 如 `brew_aux/food/herb`。

**建议 API**：
- `init(load_data: bool = true, plot_count: int = 6)`
- `plant(plot_index: int, crop_id: String, seed_count: int = 1) -> Dictionary`（返回 `{ok,error,...}`，越界/无种子/已占用/未知作物要拒绝且不改变状态）
- `water(plot_index: int) -> Dictionary`
- `advance_day(days: int = 1) -> Array`：推进游戏天数，返回成熟/变化事件列表；跨多个地块处理正确
- `harvest(plot_index: int) -> Dictionary`：仅成熟可收，返回 `{ok,items:{...},...}` 并清空地块
- `get_plot(i)` / `get_state()` / `to_dict()` / `from_dict()`
- 测试至少覆盖：6 块田边界、种/浇水/跨日长成/收获、未熟拒收、越界拒绝、序列化往返、缺字段容错。

## 3. 酒令大话骰 `liar_dice.gd` + `minigames_dice.csv`

**玩法**：玩家与 NPC 各 5 颗 6 面骰，轮流喊“数量+点数”；“喊斋”状态下 1 点不当万能（本模块实现两种模式：`wild` 1 可当万能，`zhai` 1 只算 1，由 `set_mode` 或开局参数选择，默认 `zhai` 贴合“喊斋”）。下家可以继续加注（数量加 1，或同数量点数加大）或“开/质疑”。质疑后亮骰清点：被质疑的喊法成立则质疑者输，不成立则喊者输。输家按赌注扣浮生钱或酒；浮生钱不足可借钱，借钱计入 `debt`，每次借钱还款利息为一坛酒（记录 `interest_wines_owed`）。同一对手累计输 3 次后，界面层应停手（逻辑提供 `losses_vs` 计数与 `can_continue()`；第 4 次由上层拦截）。

CSV 表头建议：`npc_id,display_name,dice_count,starting_coins,bet_coins,prefers_wild,taunt_lines`（至少 4 个 NPC，可给空/示例台词）。

**建议 API**：
- `init(load_data: bool = true, rng_seed: int = 0)`
- `start_match(npc_id: String, bet_coins: int = 10, mode: String = "zhai") -> Dictionary`：发骰、定先手；错误 NPC/非法赌注返回 `{ok:false,error}`
- `get_player_dice() -> Array[int]` / `get_npc_dice() -> Array[int]`（测试用；正常界面只暴露自己骰）
- `make_bid(player: bool, quantity: int, face: int) -> Dictionary`：校验合法加注（数量 1–总局数，点数 1–6，必须大于当前喊法）；非法拒绝不改状态
- `challenge(challenger_is_player: bool) -> Dictionary`：结算并返回 `{winner,loser,actual_count,bid_quantity,bid_face,coin_delta,debt_delta,interest_wines_owed,...}`，更新双方钱/酒/欠债/胜负计数
- `borrow_coins(player: bool, amount: int) -> Dictionary`：钱不够时可借，记 `debt`，每次借款增加对应利息（一坛酒）计数；具体规则写进说明
- `can_continue(npc_id: String = "") -> bool`：同一对手已输 3 次返回 false（“事不过三”）；`losses_vs(npc_id)`
- `get_state()` / `to_dict()` / `from_dict()`；跨局累计欠债和输局计数可序列化。

## 测试与交付

1. 新增 `xun/tests/test_ext_minigames_fishing.gd`、`test_ext_minigames_farming.gd`、`test_ext_minigames_dice.gd`（每个 `extends SceneTree`，逐条 `PASS/FAIL`，结尾 `RESULT pass=N fail=0`，`quit(0/1)`）。只跑 `tests/test_ext_minigames_*.gd`，不要求跑主线全部测试。
2. 运行方式（Godot 4.8 可执行文件路径以你机器为准）：`godot --headless --path xun --script res://tests/test_ext_minigames_fishing.gd`。
3. `xun/docs/ext/minigames/INTEGRATION.md`：写清每个模块的类名、公开方法、信号、需要主线传入/保存的字段、与存档 `GameState.to_dict/from_dict` 的字段映射建议；不要改主线脚本。
4. `xun/docs/ext/minigames/README.md`：三套玩法规则最终口径（含概率/数值表说明）与已知偏差。
5. 验收：三套测试 0 失败 0 `SCRIPT ERROR`；数据表可解析且至少 20 鱼 / 8 作物 / 4 NPC；纯逻辑可确定性复现；只改允许路径。

## 提交信息

- `git push origin HEAD:ext/minigames`
- 交付说明：`DELIVERY_EXT-03.md`（按模板），最终回复附每套测试 `RESULT pass=N fail=0` 输出。