# 第一章审查清单 P2 修复报告（CH1-13 / CH1-14）

- 基线分支：`feat/hd-pixel-art`
- 起点基线提交：`af8ec44`（P0 CH1-01～06）
- P2 完成时分支 HEAD（含测试时序稳定性修正）：`a425a2253dca59416d1409b1bf9b67aa826908c9`
- 执行方式：CH1-13、CH1-14 各由独立子代理在独立 worktree / 分支并行实现，主控审查、解合并、补跨区与测试稳定性修正后合入。未 `git push`，未改数据表已有行。

## 一、CH1-13 白盒占位交互点与封印点坐标硬编码

- 子代理提交：`af90fc6aae55b814d822e4a136eba84a97f08691`（分支 `feat/ch1-13-p2`）
- 合入 merge commit：`d873afe`
- 关键改动（`xun/scripts/world/world_area.gd`）：
  - 新增 `@export var debug_interactables: bool = false`。默认正式游玩隐藏 M3b 白盒调试点；调试/测试置 true 并重建交互点后恢复可交互。
  - `_build_m3b_interactables()`：开关关闭直接返回；打开时 `role_claim`、3 个 `action`、`taboo` 对齐祠堂前广场，`mechanic`、`press_line` 对齐酒糟池沿。不恢复 P0 已停用的旧 `kind="seal"` 封坛点。
  - `_build_boss_seal()` / 新增 `_boss_seal_pos()`：第一章 Boss 封印点由 `world_width - 320, 460` 改为绑定祠堂前广场 `_hall_pos + Vector2(0, 100)`（避开祠堂建筑碰撞体）；`b7h` 相对主封印点 `+100` 偏移。Boss 封印属于正式玩法，不受 `debug_interactables=false` 影响。其他章节仍用通用公式。
  - 副玩法 `FISHING_SPOT_DEFAULT` / `FARMING_SPOT_DEFAULT` / `DICE_SPOT_DEFAULT` 改为对齐场景地标（酒糟池南岸 `(1980,915)`、田块东埂 `(780,1420)`、酒坊屋前空场 `(1560,600)`）。
- 钓鱼/种田/酒令骰不挂开关的决定与依据：世界内进入这三个副玩法的唯一入口是 `mg:fishing` / `mg:farming` / `mg:dice` 交互点（`main.gd` 监听 `minigame_requested` 打开面板，无其他菜单入口），若随开关默认隐藏会导致正式游玩无法进入副玩法，故对齐坐标后保留正式入口。
- 旧测试最小兼容：`test_m3b_world.gd`、`test_v115_fb_painter.gd` 直接覆盖白盒点，在拿到 World 后显式 `debug_interactables = true` 并 `_rebuild_interactables()`，未改断言口径。
- 新增回归：`xun/tests/test_ch1_13_fix.gd`（35 断言，含默认隐藏、开关切换重建、坐标对齐地标距离断言、封印点绑定祠堂地标、无旧 `seal` 点）。

## 二、CH1-14 写死第一章 / 读档重置 / HUD 只追踪第一个任务

- 子代理提交：`0c5f75e780be8808dc116b3789c4521c60b2e4de`、`233b4b9aa1f1d19abe6121924dc2d93c08e1ea4f`（分支 `feat/ch1-14-p2`）
- 合入 merge commit：`4186063`
- 关键改动：
  - `xun/scripts/world/world_area.gd`
    - 删除全工程无引用的 `const GM_CHAPTER := 1`。
    - 新增 `_chapter_main_quest_id()` / `_row_is_main()`：按 `_current_chapter()` 从 `quests` 表匹配 `chapter`，排除 `sidequests` 表支线，类型优先读行内 `type/category/quest_type/kind` 字段、缺省回落 `QuestManager.quest_type`（再兜底 id 含 `main`）。
    - `_boss_seal_gate()`：改用动态主线 id；第一章解析为 `q1_main`（接取或完成算推进，口径同 P0）；本章未配置主线时不卡「主线任务尚未接取」，避免后续未配置章节被永久锁死。
    - 持久化：`GameState.flags["read_notes"]`、`GameState.flags["defeated_encounters"]`，条目为 `"area_id:id"` 命名空间字符串数组，随 `to_dict/from_dict` 存档往返。`_interact_note` 与 `on_battle_finished` 胜利时写入；`_load_notes` 与 `reset_world` 从 flags 恢复。
    - `_persist_keyed()`（主控审查后由子代理补 `233b4b9`）：持久化时保留 flags 里非当前区域的条目再合并本区条目，防止跨区后覆盖抹掉前一区域记录。
    - 遭遇恢复后 `defeated=true`，自动遭遇、`_find_nearest`、`_interact_encounter` 三路均先跳过 `defeated`，不会冷却到点复活或 F 重打。
  - `xun/scripts/ui/hud.gd`
    - `_refresh_quest()`：主线优先追踪（无主线时取一条支线），其余支线折叠为一行「其他支线 ×N：标题…」。
    - 去掉每个步骤行重复的 `step/total`；meta 只显示百分比 `round(min(step,total)/total*100)`；步骤完成标记保留 `i < step`。
- 新增回归：`xun/tests/test_ch1_14_fix.gd`（25 断言，含章节主线查询与空门槛、已读/已击败随存档往返与 reset 恢复、跨区 flags 保留、HUD 主线优先/支线折叠/无重复 step-total/百分比正确）。

## 三、合并后测试时序消抖

- 现象：合并后连续紧挨着跑测试时，`test_m3b_world.gd` 偶发 `13/12`（F 交互全部返回 false）。
- 根因：测试在 `_on_start_requested()` 之前预设 `ya_mimi_start_met=true`，而 `_on_start_requested()` 内 `GameState.reset()` 会把该 flag 清回 false，导致新档必遇雅咪猫照旧刷出；猫追人撞击后 `open_dialogue()` 调 `set_world_active(false)` 的时机随帧负载变化，偶发在测试期间弹层关掉 `_world_active`（非 CH1-13/14 逻辑冲突）。
- 修正（提交 `a425a2253dca59416d1409b1bf9b67aa826908c9`）：`test_m3b_world.gd`、`test_ch1_13_fix.gd`、`test_ch1_14_fix.gd` 统一在 `_on_start_requested()` 之后设 `forced_roll=0.99`、调用 `_despawn_cat()` 并确保 `_world_active=true`。修后连续 5 轮复测均 `25/0`、`35/0`、`25/0`。

## 四、P2 验证汇总

| 验证项 | 结果 |
|---|---|
| Godot headless 加载检查（`--quit-after 5`） | 退出码 0，`SCRIPT ERROR=0`，`Parse Error=0` |
| `tests/test_ch1_13_fix.gd` | `pass=35 fail=0` |
| `tests/test_ch1_14_fix.gd` | `pass=25 fail=0` |
| `tests/test_ch1_p0_fixes.gd` | `pass=70 fail=0` |
| `tests/test_hd_pixel_hud.gd` | `pass=90 fail=0` |
| `tests/test_m3b_world.gd` | `pass=25 fail=0`（5 轮复测稳定） |
| `tests/test_v115_fb_painter.gd` | `pass=30 fail=0` |
| 全量 `pwsh -File tests/run_regression.ps1` | `RESULT pass=4584 fail=0 script_error=0`（退出码 0） |
| `python tools/validate_data.py` | `RESULT pass=177 fail=0`（退出码 0） |
| `python tools/check_localization.py` | `L10N CHECK pass=1764 fail=0`（退出码 0） |

## 五、遗留风险

1. 钓鱼/种田/酒令骰暂对齐到现有场景近似地标（酒坊屋前空场代酒令骰、西北田块东埂代自留地），待 M6 真实道具落地后再微调。
2. 第 2～8 章 Boss 封印点仍沿用 `world_width - 320, 460` 通用公式，未逐区绑定地标。
3. 已击败遭遇以 `area_id:enc_id` 存入 flags；当前 `enc_01...` 由 `ENCOUNTER_SPOTS` 顺序生成，若未来大幅重排遭遇表顺序，旧存档的击败条目可能与点位错位。
4. 主计划外部审查清单文档未修改（按要求只读）。
