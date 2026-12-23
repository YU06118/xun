# 成就触发接线复核待处理

> 状态：待处理（登记 2026-12-23）
> 关联：`xun/docs/release/achievements_copy.md`「计数口径」与「触发状态」列、`xun/docs/handoff/specs/《醺·游戏计划书》v1.15.md` 成就章

## 1. 问题描述

成就总表已定版 46 条，但只有 2 条雅咪成就证实可触发，1 条「七度起身」标为已接入待复验，其余多数在代码侧未见 `unlock_achievement()` 调用证据；「四人同归」待夜渡留影副本，`ach_42` 依赖其余成就；Steam 成就对接尚未实装。

## 2. 证据（`achievements_copy.md` 2026-12-23 修订）

- 目标数 46（`xun/data/legacy/achievements.csv` 2026-12-23 实测 46 条数据行，含 `ACH_XIN_SEVEN_DEATHS`「七度起身」）
- 已证实可触发 2 条：雅咪两条（`xun/scripts/systems/ya_mimi_system.gd` 调用 `GameState.unlock_achievement()`）
- 已接入待复验 1 条：`ACH_XIN_SEVEN_DEATHS`「七度起身」（feat/hd-pixel-art）
- 待实装 / 未见触发接线证据 43 条：「四人同归」待夜渡留影副本；`ach_42` 依赖其余成就；其余 41 条只读核查未见 `unlock_achievement` 调用证据【待代码侧全仓复核后回填】
- 计划书 v1.15 定版口径：「已证实可触发2条雅咪成就，其余触发接线待代码侧全仓复核」
- Steam 成就对接尚未实装

## 3. 处理方法

1. 以 `xun/data/legacy/achievements.csv` 的 46 条为底表，逐条在 `xun/scripts/` 全仓检索 `unlock_achievement` 调用与对应事件/条件，标明「已接线 / 待接线 / 待设计」；
2. 补齐缺失的解锁判定接线，并给每条接线补测试或实测证据；
3. 「四人同归」按夜渡留影副本落地，「七度起身」补真机复验；
4. 回写 `achievements_copy.md`「触发状态」列与计数口径，清理【待代码侧复核】标注。

## 4. 验收标准

- 46 条成就逐条有明确触发状态与证据（代码位置 + 测试或实测）；
- 可触发的接线齐全并有测试覆盖；暂不能触发的写明原因与目标版本；
- `achievements_copy.md` 计数口径三数（目标数 / 物化数 / 可触发数）自洽，无【待代码侧复核】遗留。

## 5. 状态记录

- 2026-12-23：计划书 v1.15 定版记「已证实可触发 2 条雅咪成就，其余触发接线待代码侧全仓复核」；在本目录补登。