# 交付说明 · EXT-03

> **【归档 · 历史交付说明，勿作现状依据】** 本说明对应的 EXT 任务已交付并**已合并入 `main`**；下文「未 push / 未合并 / 等待总审」等说法均已作废。文中数量、校验输出与「需要主线接线」清单均为交付当时快照，**接线清单不再是待办清单**——是否已接线、现状如何，以现行代码、计划书 v1.15（含 2026-12-22 勘误注记）与后续 QA 报告为准，本文件不回填。正文保留作追溯。
>
> **状态注记**：
> - 「本次整改未 push、未合 main」作废：已合入 `main`。
> - 三套测试 pass 数与全量回归 `pass=1142` 为交付时快照；现行回归引用以 M8 报告的 3026 明细为唯一引用源，旧数字不可横比。
> - 「计划书 §9 原文未取回、以任务卡为准」作废：现行依据为计划书 v1.15 §9.7，三副玩法全部保留。
> - §5 接线清单（实例化、种子发放、存档 `minigames` 键等）为交付时建议，落实情况以现行代码为准；大话骰 NPC 自动出价 AI、借款还款周期等未完成项是否已补，同样查现行代码，勿据本文判断。

- 任务编号 / 名称：EXT-03 · 钓鱼 / 种田 / 酒令大话骰 · 独立逻辑模块
- 外部 Agent 标识（名称或 ID，可自行填写）：ext03-minigames
- 分支：ext/minigames
- 基于的提交：4d0db8d（任务卡给定基线；docs/ext-handoff 解析 SHA 4d0db8dd22a18036a9c6a8bede9e9126991e7bf3）
- 最终提交：主体提交 `3d40dec`（`feat(ext-03): fishing farming liar_dice logic + tests`）；退回整改复验提交见分支 `ext/minigames` 的 HEAD
- 是否已 push：本次整改未 push、未合 main（按仓库规则待复验通过后再合入主线并推送）。

## 1. 交付文件清单

| 路径 | 新增/修改 | 说明 |
| --- | --- | --- |
| `xun/scripts/minigames/fishing.gd` | 新增 | 钓鱼状态机，RefCounted，纯逻辑 |
| `xun/scripts/minigames/farming.gd` | 新增 | 6 块田种田逻辑，RefCounted |
| `xun/scripts/minigames/liar_dice.gd` | 新增 | 大话骰结算/借款/胜负计数，RefCounted |
| `xun/scripts/minigames/minigame_rng.gd` | 新增 | 静态工具：确定性 RNG、CSV 解析、数值容错 |
| `xun/data/numbers/minigames_fishing.csv` | 新增 | 25 行鱼，14 列表头按任务卡 |
| `xun/data/numbers/minigames_farming.csv` | 新增 | 10 行作物，9 列表头按任务卡 |
| `xun/data/numbers/minigames_dice.csv` | 新增 | 5 行 NPC，7 列表头按任务卡 |
| `xun/tests/test_ext_minigames_fishing.gd` | 新增 | extends SceneTree，逐条 PASS/FAIL，结尾 RESULT + quit |
| `xun/tests/test_ext_minigames_farming.gd` | 新增 | 同上 |
| `xun/tests/test_ext_minigames_dice.gd` | 新增 | 同上 |
| `xun/docs/ext/minigames/INTEGRATION.md` | 新增 | 类名/方法/信号/存档字段与 GameState 映射建议 |
| `xun/docs/ext/minigames/README.md` | 新增 | 三玩法规则口径、概率数值表、已知偏差 |
| `xun/docs/qa/crosscheck_ext_03_rework.md` | 新增 | 退回整改复验报告（P0×2 / P1×3 关闭，全量回归 1142/0/0） |
| `DELIVERY_EXT-03.md` | 新增 | 本说明 |

### 1.1 退回整改改动（相对评审基线 `7878559`）

| 文件 | 变更 | 说明 |
| --- | --- | --- |
| `xun/scripts/minigames/farming.gd` | 修改 | `to_dict()` 带 `crop_table` 快照；`from_dict` 先恢复快照表、空表兜底加载 CSV，未知作物地块原样保留不清空 |
| `xun/tests/test_ext_minigames_farming.gd` | 修改 | 反序列化实例 g2 先注入作物表再 `from_dict` |
| `xun/tests/test_ext_minigames_fishing.gd` | 修改 | 四个实例补 `start_cast()`；`good_play_ticks_5_20` 补下界 5 |

## 2. 对照验收标准逐条自检

| 验收项 | 结果（通过/未通过/部分） | 证据路径或测试名 |
| --- | --- | --- |
| Godot 4.8 GDScript、RefCounted、纯逻辑不建节点/不读存档/不用真实时间 | 通过（实跑） | 四个脚本 headless 实跑；不建节点、不读真实存档、不调 `OS.get_ticks` |
| 随机数用传入 RNG/seed，同 seed 可复现 | 通过（实跑） | `minigame_rng.gd:make_rng`；`fishing.gd` / `liar_dice.gd` 的 `to_dict/from_dict` 保存 `rng_seed`+`rng_state` |
| 完整 API（init/start_cast/tick/hook_fish/set_reeling/get_state/to_dict/from_dict 等） | 通过（实跑） | 见 `INTEGRATION.md` §2 方法表；测试逐条覆盖 |
| CSV 可解析且至少 20 鱼 / 8 作物 / 4 NPC | 通过 | 实跑 `csv_fish_count_ge_20` / `csv_crop_count_ge_8` / `csv_npc_count_ge_4` 通过；25 / 10 / 5 行 |
| 数据从 CSV 加载且允许构造注入 | 通过（实跑） | `set_fish_table / set_crop_table / set_npc_table`；注入路径由测试覆盖 |
| 序列化往返与缺字段容错 | 通过（实跑） | `roundtrip_*` / `from_dict_*_safe` 用例全部 PASS；种田未知作物地块保留不清空 |
| 三条常见鱼 5–20 tick 钓起、乱拉必跑 | 通过（实跑探针） | 探针 seed=7 合理操作 12 tick 钓起；`reckless_reeling_escapes` 乱拉跑鱼用例 PASS |
| 三套测试逐条 PASS/FAIL、RESULT、quit(0/1) | 通过（实跑） | 三个 `test_ext_minigames_*.gd`；`RESULT` 输出格式见脚本 |
| 三套测试 0 失败 0 `SCRIPT ERROR` | 通过（实跑） | 钓鱼 19/0、种田 28/0、大话骰 38/0，均 0 `SCRIPT ERROR` |
| 只改允许路径、不动主线脚本/现有 CSV/计划书 | 通过 | 清单均为任务卡允许路径；未改主线脚本、现有数据表、`project.godot` 与已有测试 |
| 代码中无注释 | 通过 | 静态扫描 7 个 .gd 文件，零 `#` 注释行 |

## 3. 执行的验证命令与结果

### 3.1 ext 三测试（Godot 4.8 headless，工程根 `xun/`）

```
godot --headless --path . --script res://tests/test_ext_minigames_fishing.gd
godot --headless --path . --script res://tests/test_ext_minigames_farming.gd
godot --headless --path . --script res://tests/test_ext_minigames_dice.gd
```

实测输出：

| 脚本 | RESULT | SCRIPT ERROR |
| --- | --- | --- |
| `test_ext_minigames_fishing.gd` | `pass=19 fail=0` | 0 |
| `test_ext_minigames_farming.gd` | `pass=28 fail=0` | 0 |
| `test_ext_minigames_dice.gd` | `pass=38 fail=0` | 0 |

### 3.2 全量回归

命令（在 `xun/` 目录下）：`pwsh -File tests/run_regression.ps1`

汇总行：`RESULT pass=1142 fail=0 script_error=0`（20 个 `test_*.gd` + `validate_data.gd`，ext 测试被通配纳入）。

### 3.3 静态校验补充

CSV 表头逐列比对、行数门槛、id 唯一性、数值合法性、`grow_days` 1–7、稀有度枚举、GDScript 零注释与括号配平均通过；25 / 10 / 5 行。
平衡探针：seed=7 合理操作 12 tick 钓起（5–20 区间内）；乱拉跑鱼用例 `reckless_reeling_escapes` PASS。

- 截图 / manifest / 日志路径：无（纯逻辑 headless 回归，未生成截图；复验明细见 `xun/docs/qa/crosscheck_ext_03_rework.md`）

## 4. 与计划书或任务卡的偏差 / 未完成项

- 计划书 §9 副玩法段原文（`specs/立项版v1.3_全文.txt`）经仓库代码检索未取回；三玩法口径以任务卡为准，已在 `README.md` 与 `INTEGRATION.md` 标注。若原文与任务卡细节不符，以计划书为准调表/调常量。
- 未新增 CSV 的 `.import` 文件；模块以 `FileAccess` 直读，不依赖 Godot 资源导入。
- 大话骰 NPC 自动喊骰/质疑 AI 未实现：任务卡只要求校验与结算接口，出价由上层驱动。
- 借款利息采用「每次借款记 1 坛酒」的简化计数；还款周期与具体酒种由主线定义。

## 5. 需要主线接线的事项

- 实例化模块并持有引用；主线负责在合适时机调用 `fishing.tick(delta)`、`farming.advance_day(day)`、骰局的 `make_bid/challenge`。
- 种子发放：新 `farming` 实例无种子，主线需调用 `add_seeds()` 或从 `GameState.materials` 同步 `set_seed_stock()`。
- 奖励入账：`fishing` 的 `last_catch.item/qty` 写入 `GameState.materials/consumables`，`currency` 写入主线浮生钱字段；模块不直接改存档。
- 天数统一：建议以 `GameState.day` 为权威，读档后覆盖 `farming` 的 `day`，或在主线推日流程里同步调用 `farming.advance_day(1)`。
- 存档挂载：建议 `GameState.to_dict/from_dict` 增加顶层 `minigames` 键，容纳三模块 `to_dict()`；务必保存 `rng_seed/rng_state` 以维持可复现；种田快照自带 `crop_table`，旧档缺该字段时走 CSV 兜底。
- 大话骰：用 `can_continue(npc_id)` 在 UI 层拦截第 4 局；`debt` / `interest_wines_owed` 镜像到 `GameState.flags`，利息归零时由主线按一坛酒扣除。
- 完整字段映射与信号清单见 `xun/docs/ext/minigames/INTEGRATION.md`。
