# EXT-03「钓鱼 / 种田 / 酒令大话骰」退回整改复验报告

- 验证对象：分支 `ext/minigames`，worktree `_wt/ext-minigames`；整改前基线 `157a835`（merge main 后，ext 代码与评审基线 `7878559` 在 ext 路径上 diff 为空）
- 验证方式：本地 Godot 4.8 headless 实跑三个 ext 测试 + `tests/run_regression.ps1` 全量回归；只读核对 diff 与允许路径
- 验证时间：2026-12-21（UTC+8）
- 复验口径：评审退回的 P0×2、P1×3 全部关闭；全量回归 0 fail、0 script_error

## 1. 总体结论

**通过（可合入主线），无遗留 P0、无遗留 P1。**

- 三个 ext 测试实跑结果：钓鱼 `pass=19 fail=0`，种田 `pass=28 fail=0`，大话骰 `pass=38 fail=0`，均 0 `SCRIPT ERROR`。
- 全量回归 `pwsh -File tests/run_regression.ps1`：`RESULT pass=1142 fail=0 script_error=0`（20 个 `test_*.gd` + `validate_data.gd`，ext 测试已被通配纳入）。
- 改动范围全部落在任务卡允许路径内；未改主线脚本、现有 CSV、`project.godot` 与已有测试。

## 2. 退回问题处置对照

| 编号 | 评审问题 | 处置 | 复测结果 |
| --- | --- | --- | --- |
| P0-1 | `test_ext_minigames_fishing.gd` 的 f2/f3/good/bad 四个实例漏调 `start_cast()`，钓鱼 10/9 | 四个实例在 `set_fish_table()` 后补 `start_cast()`，再进入咬钩等待流程 | 钓鱼 19/0；`hook_in_window`、`missed_bite_escapes`、`good_hook`、`good_play_catches`、`catch_reward_*`、`strong_hook`、`reckless_reeling_escapes` 全部 PASS |
| P0-2 | `test_ext_minigames_farming.gd` 反序列化实例 g2 未注入作物表即 `from_dict`，种田 27/1 | g2 在 `from_dict(snap)` 前补 `g2.set_crop_table(_rows())` | 种田 28/0；`roundtrip_plot_count`、`roundtrip_plot_crop`、`roundtrip_day` 全部 PASS |
| P1-1 | 种田 `from_dict` 静默丢弃未知作物地块 | `from_dict` 不再按当前作物表剔未知作物：地块原样保留 `crop_id/growth/water_count/ready`；`to_dict()` 增加 `crop_table` 快照，读档时先恢复快照表，避免跨版本作物被误判为未知 | 探针复测：注入表种下 `crop_a` 后往返到空表新实例，地块 `crop_a` 保留、表快照恢复；未知作物地块不再被清空 |
| P1-2 | 钓鱼测试 `good_play_ticks_5_20` 缺下界 5 | 断言由 `ticks > 0 and ticks <= 20` 改为 `ticks >= 5 and ticks <= 20` | 探针复测：同 seed=7 合理操作 12 tick 钓起，落在 5–20 区间；断言 PASS |
| P1-3 | 空表兜底需先加载 CSV | 种田 `from_dict` 在读档恢复作物表时：先取存档内 `crop_table` 快照；若内存表与快照表均为空，兜底加载 `minigames_farming.csv` 再做地块对账，不再把空表当成“无作物”直接清空 | 探针复测：空表新实例从存档恢复，表快照就位、地块不丢；CSV 兜底路径可用 |

## 3. 实跑证据

### 3.1 ext 三测试

命令（Godot 4.8，headless，工程根 `xun/`）：

```
godot --headless --path . --script res://tests/test_ext_minigames_fishing.gd
godot --headless --path . --script res://tests/test_ext_minigames_farming.gd
godot --headless --path . --script res://tests/test_ext_minigames_dice.gd
```

| 脚本 | RESULT | SCRIPT ERROR |
| --- | --- | --- |
| `test_ext_minigames_fishing.gd` | `pass=19 fail=0` | 0 |
| `test_ext_minigames_farming.gd` | `pass=28 fail=0` | 0 |
| `test_ext_minigames_dice.gd` | `pass=38 fail=0` | 0 |

### 3.2 全量回归

命令：`pwsh -File tests/run_regression.ps1`（在 `xun/` 目录下）

汇总行：`RESULT pass=1142 fail=0 script_error=0`。

逐脚本（节选 ext 与全量口径）：

| 脚本 | pass | fail | script_err |
| --- | --- | --- | --- |
| `test_ext_minigames_dice.gd` | 38 | 0 | 0 |
| `test_ext_minigames_farming.gd` | 28 | 0 | 0 |
| `test_ext_minigames_fishing.gd` | 19 | 0 | 0 |
| 其余 17 个 `test_*.gd` + `validate_data.gd` | 1057 | 0 | 0 |

## 4. 自定义探针复测

评审原探针未随仓库保留；本次按退回条目编写等价探针覆盖固定路径，结果如下：

- 钓鱼合理操作（挣扎松线、不挣扎收线）：seed=7，`GOOD_TICKS=12 phase=caught`，符合 5–20 tick 口径。
- 种田往返：存档带 `crop_table` 快照，空表新实例 `from_dict` 后 `plot0=crop_a`、`table_size=1`，地块与表快照均保留。
- CSV 兜底：空表新实例从含快照的存档恢复，地块不丢；快照表缺省时 `from_dict` 回退加载 `minigames_farming.csv`。
- 大话骰未改代码，38/0 复跑通过，借款 / 斋与万能清点 / 三败拦截 / 存档往返均保持原口径。

## 5. 改动范围合规

本次整改新增/修改文件（均在任务卡允许路径内）：

| 文件 | 变更 | 允许路径 |
| --- | --- | --- |
| `xun/scripts/minigames/farming.gd` | 修改 | `xun/scripts/minigames/**` |
| `xun/tests/test_ext_minigames_farming.gd` | 修改 | `xun/tests/test_ext_minigames_*.gd` |
| `xun/tests/test_ext_minigames_fishing.gd` | 修改 | `xun/tests/test_ext_minigames_*.gd` |
| `xun/docs/qa/crosscheck_ext_03_rework.md` | 新增 | `xun/docs/qa/**`（复验报告） |
| `DELIVERY_EXT-03.md` | 修改 | 根 `DELIVERY_EXT-03.md` |

禁止项核查：未改 `scripts/autoload/**`、`scripts/main.gd`、`scripts/player/**`、`scripts/battle/**`、`scripts/ui/**`、`scripts/world/**`、`scripts/systems/**`、现有 CSV、`project.godot`、`tests/` 下已有文件、计划书原文。

## 6. 遗留与偏差

- 种田 `to_dict()` 新增 `crop_table` 快照字段；旧主线存档若不带该字段，`from_dict` 走 CSV 兜底，兼容旧档。
- 钓鱼 / 大话骰表结构未改，存档字段与评审基线一致。
- 本模块仍为纯逻辑 RefCounted，不建节点、不读真实存档；主线接线（发种子、奖励入账、利息扣酒、天数同步、存档挂载）见 `xun/docs/ext/minigames/INTEGRATION.md`。
