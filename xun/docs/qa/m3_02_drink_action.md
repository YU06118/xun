# M3-2 喝酒动作 + 快捷栏 1–4 验收报告

分支 `feat/m3-wine`。范围只含喝酒动作与快捷栏 1–4；M3-3 醉意滤镜/五档补齐、M3-4 复苏度/祟醒、M3-5 酿酒未动。

## 一、改动文件

| 文件 | 改动 |
| --- | --- |
| `xun/scripts/autoload/game_state.gd` | `wine_slots`（4 槽 `{wine_id, count, cooldown}`）、`wine_slots_changed` 信号；槽位查询/扣减/冷却推进/`add_wine` 入酒/白喝计数；`to_dict/from_dict` 存档往返与旧档容错；冷却信号按 0.1s 精度节流 |
| `xun/scripts/main.gd` | 喝酒动作状态机（0.6s 特写、输入锁定、二段饮拒绝、动作结束才结算）；战斗受击打断（白喝）；世界不打断；暂停/对话/开战/收战/面板/菜单跨状态统一取消动作；先校验酒表行与效果类型再扣量；`_input` 接入 `item_1..item_4`；结算统一走 `WineEffects.apply_wine` |
| `xun/scripts/ui/hud.gd` | 左下醉意面板内 4 个酒槽（键帽/酒名/数量/冷却剩余秒数，单行截断不叠压）；饮酒特写浮层（酒名 + 进度条）；`get_slot_states()` 供测试读取；接 `wine_slots_changed` 刷新 |
| `xun/tests/test_m3_02_drink_slot.gd` | headless 自测，58 条断言 |
| `xun/tests/run_m3_02_regression.ps1` | 全量回归脚本（14 项） |
| `xun/tests/capture_m3_02_slots.gd` | 世界槽位 + 动作特写截图脚本 |
| `xun/tests/capture_m3_02_interrupt.gd` | 战斗打断白喝截图脚本 |

数据表（`data/numbers/wines.csv`、`tools/build_data.py`）本次未改动。

## 二、口径（对照计划书 §8.4 / §5.3 / §10 / §12.6）

- **动作时长**：0.6 秒（§8.4「喝酒动作有 0.6 秒特写」）。期间锁定玩家移动/攻击输入，不可再次饮酒；二段饮按键直接拒绝，不扣数量。
- **结算时机**：动作结束才结算——扣 1 瓶数量、走 `WineEffects.apply_wine`（回复/解毒/buff/灼烧）、加醉意、记 `wines_drunk`、上报 `wine_drunk` 任务事件。扣量前先校验酒表行存在且 `effect_type` 属于合法类型集合；校验失败不扣量、不生效，只弹提示。
- **打断规则**：仅战斗中可被打断；动作期间生命下降即判打断（直击与 DoT 跳血同口径，治疗回抬不触发）。打断后**酒不生效、不扣数量**，记一次白喝（`stats.wines_wasted += 1`），HUD 提示「酒被打断，白喝了（酒名）」。世界中不受受击打断，动作照常走完。
- **跨状态取消**：进入暂停、对话、系统面板、主菜单，开战与收战切换时，进行中的饮酒动作一律 `_cancel_drink()`——不扣量、不生效、不记白喝，恢复玩家输入锁；避免旧玩家节点基线与输入锁残留。暂停态下动作计时不走（`_process` 兜底判 `paused`）。
- **槽位冷却**：读取 `wines.csv` 可选 `cooldown` 字段（秒）；当前酒表无该字段，计划书也未给逐酒冷却数值，默认 0。冷却中按键无效并给轻提示。代码已留字段位，后续表上加列即可生效。
- **默认槽位**：计划书未给初始装填，首版取合理默认——浊酒 ×3、青梅酿 ×2、高粱烧 ×2、女儿红 ×1。
- **槽位即酒库存**：四个槽位就是角色携带的酒库存；后续买酒、酿酒产物一律经 `GameState.add_wine(wine_id, count)` 入槽（同酒叠加、填空槽），M3-5 酿酒结算时对接本接口。
- **白喝计数**：计入 `stats.wines_wasted`，随存档往返；旧档缺字段回落默认槽位且不崩。

## 三、交叉验证处置记录（P1/P2）

| 编号 | 结论 | 处置 |
| --- | --- | --- |
| P1-1 | 暂停不冻结饮酒动作 | `_open_pause` 时 `_cancel_drink()`（不扣量/不生效/不记白喝）；`_process` 增加 `paused` 兜底 return；补暂停取消用例 |
| P1-2 | 跨状态动作残留 | 开战/收战/对话/面板/菜单入口统一 `_cancel_drink()`，清状态与输入锁；补对话取消、收战无残留用例 |
| P2-3 | 先扣量后校验 | 结算前先查酒表行与 `effect_type` 合法性，失败不扣量；补损坏酒名用例（数量不丢、无效果、无 buff） |
| P2-4 | 冷却信号每帧刷屏 | `tick_slot_cooldowns` 仅在跨 0.1s 显示精度或到期清零时 emit |
| P2-5 | 测试边界补齐 | 打断追加断言：醉意不因饮酒上升、wine_buffs 无新增、hp/mp 未被酒回复；补暂停/对话取消、add_wine 叠加与填空槽、冷却到期 HUD 刷新用例 |
| P2-6 | 退出 ObjectDB 泄漏 | 测试末尾 `queue_free` 主场景并等一帧；重复的 GameState 副本 `free()`；复测无泄漏警告 |
| P2-7 | 槽位 HUD 叠压 | 酒名单行截断、冷却秒数移到底行键帽下方、放宽名字区；重截两张 1080p 核对清晰 |
| P2-8 | 库存口径 | 写入本报告「槽位即酒库存」条目，买酒/酿酒经 `add_wine` 入槽 |
| P2-9 | DoT 打断口径 | DoT 跳血致生命下降按被打处理，与直击同口径打断；治疗回抬不打断；补治疗不打断、DoT 跳血打断用例 |

## 四、测试与回归

新测试 `test_m3_02_drink_slot.gd`：**58 条断言，全部通过**。覆盖：默认槽位与存档往返/旧档容错；按 1–4 扣数量；空槽/耗尽/冷却中/损坏酒名无效；动作期间二段饮被拒；动作结束才生效；暂停/对话取消；战斗打断不扣量不生效并记白喝；打断后醉意/buff/回复不触发；治疗不打断、DoT 跳血打断；世界不被打断；`add_wine` 叠加与填空槽；冷却到期刷新；HUD 槽位酒名/数量/冷却一致。

全量回归（`run_m3_02_regression.ps1`，headless，退出码 0，无 SCRIPT ERROR）：

| 测试 | 退出码 | 断言/结果 |
| --- | --- | --- |
| qa_smoke | 0 | pass=179 fail=0 |
| run_smoke | 0 | pass=36 fail=0 |
| test_player | 0 | passed=52 failed=0 |
| test_world | 0 | passed=86 failed=0 |
| test_battle | 0 | TEST_RESULT=PASS（基线 39） |
| test_ui | 0 | checks=48 failures=0 |
| test_fx | 0 | 46 checks, 0 failed |
| test_world_visual | 0 | passed=36 failed=0 |
| test_actor_visual | 0 | TEST_RESULT=PASS |
| test_screen_labels | 0 | passed=41 failed=0 |
| test_pool_shader | 0 | passed=28 failed=0 |
| test_soul_loss | 0 | 75 checks, 0 failed |
| test_wine_effects | 0 | TEST_RESULT=PASS（基线 68） |
| test_m3_02_drink_slot | 0 | pass=58 fail=0 |

## 五、性能（bench_60fps.gd）

| 分段 | 帧率 | 门槛 |
| --- | --- | --- |
| world_idle | 59.7 fps | ≥57 |
| battle_burn | 59.9 fps | ≥57 |

两段均达标（≈60 fps）。

## 六、截图（1920×1080，已逐张 Read 核对清晰可辨）

- 世界内 4 槽（不同数量 / 槽 3 冷却中 / 槽 4 耗尽）＋ 饮酒动作特写浮层：
  `D:\文档\游戏文件\游戏骨架\xun\docs\qa\screenshots_v3\m3_02_world_slots.png`
- 战斗中饮酒被受击打断后的白喝提示：
  `D:\文档\游戏文件\游戏骨架\xun\docs\qa\screenshots_v3\m3_02_battle_interrupt.png`

## 七、遗留与边界

- 酒表暂未加逐酒 `cooldown` 列；冷却逻辑已就位，加列后即生效，无需改代码。
- 动作特写目前为 HUD 居中浮层 + 进度条，未做相机推拉/角色仰头姿势动画；镜头特写留待后续表现迭代。
- 打断依据「HP 较动作开始时下降」；治疗回抬、护盾/减伤不减血不触发打断。
- 糟池互动饮酒（`drink_wine_requested`，触发 R1-03 报应）维持原有即时结算，未走槽位动作流程。
