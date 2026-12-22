# 《醺》v1.12 第八章关底 Boss「问天·天门一目」专属机制 QA 报告

> 工程：`.work/cloud/wt-b8v112/xun`（Godot 4.8，headless 验收）
> 分支：`feat/b8-tianmen-boss`，基线 `d3e0ae8`（feat/m5-content HEAD）；worktree `wt-b8v112`
> 权威依据：《醺·游戏计划书》v1.13 §4.8（行 899–906）、§3.5.6、§3.5.10、§8.3、§G.8（行 2617、2619）；《v1.13 第七章与第八章改版交接说明》§3、§5。v1.12 同口径小节已复核一致。
> 报告日期：2026-12-22

## 0. 结论先行

**v1.13 口径复核**：v1.13 交接说明与主计划书 §3.4/§4.8/§G.8 中，b8「问天·天门一目」的身份、三阶段规则锁、压祟句、掉落口径与 v1.12 完全一致；v1.13 新增的「空中翻滚」「通用格挡」与手柄 R3 大招键位调整属通用动作系统（7.1/7.3/12.2/12.6 M1），不在本 b8 机制分支范围，由动作系统任务承接。本分支凝视期间背击失效与通用格挡「背击不可格挡」为两层独立规则，互不冲突。

v1.13 新第八章关底 Boss「问天·天门一目」三阶段专属机制已在本分支实现并通过 headless 验收：

- 控制器单测 `test_b8_boss_mechanics.gd`：**pass=104 fail=0，0 SCRIPT ERROR**。
- 战斗层流程测试 `test_b8_battle_flow.gd`：**pass=34 fail=0，0 SCRIPT ERROR**（经 BattleManager 命中分发/背击守卫/结算回执走通三阶段）。
- 全量回归 `run_reg.sh`：**total_pass=2106 total_fail=0 script_error=0**，既有测试未删改弱。
- 数据校验：`validate_data.py` **pass=146 fail=0**；`validate_data.gd` **pass=65 fail=0**。
- 本地化：`check_localization.py` **pass=917 fail=4**；4 条 fail 为基线既有债（en_US/ja_JP 键集合与顺序与 zh_CN 不一致），本分支未新增 fail。

**战斗层接线（复验 P1-1 整改）**：`battle_manager.gd` 已把控制器接口接入真实战斗流程——普攻/主动技/大招命中 b8 主祟时按阶段分发 `hit_ball`/`hit_pillar`/`break_eyelayer`；大招按流派判定 `sect_ult_4`/客座 `guest_ult_2`；眼核显形后命中走 `strike_core()` 封坛收束；凝视期间背击命中在攻击弧判定处被挡下；「醒了吗」管理器默认静默不答；失败结算不挂天门问答钩子、不落 Boss 掉落。

**范围边界（与内容代理分工）**：本分支只做机制控制器、最小战斗/世界链路接入、机制 CSV、测试与 QA。`bosses.csv / ghosts.csv / rules.csv / npcs.csv / loot.csv` 等内容表由另一代理在 `feat/m5-content` 上修改，本分支未触碰；测试按 `id=b8`、`ghost_id=G8` 健壮匹配，合并后需复核名称、行当、压祟句效果与掉落表行。

## 1. 任务卡

| 项 | 内容 |
| --- | --- |
| Boss 身份 | 第 8 章主祟「问天」现形：天路上没被回答的追问与不敢说出口的真话，按「天门是第三只眼」的潜意识聚成的一只半睁眼；无脸，不借任何人的模样（§4.8 行 901；§G.8 行 2610） |
| 阶段一「问名」100%–66% | 三枚答案球（一真两假）；真球剥落一层眼睑；假球叠收名并召 2 只问心傀儡；每 20 秒一次「凝视」，被凝视停步面向天门 1.5 秒，背击失效 |
| 阶段二「涂字」66%–33% | 规则簿被涂掉；4 根问柱只有未被改写的原句可打；酒气感知/阴阳眼照改写层；打对破封印，打错叠收名并缩圈；召旧梦残影与无脸登者干扰 |
| 阶段三「开眼」33%–0% | 四层眼睑包眼核；仅本派大招四（问天酿解锁）或客座职业第二大招可破；未破时被问「醒了吗」，按 R8-03 不答；四层破完眼核显形，封坛一击收束；封坛后挂天门问答钩子 |
| 压祟句 | 守瞳人压祟句「只答所问，不答所求」：Boss 战一次，「问天」5 秒不能涂改规则簿与改写答案（§4.8 行 912；§G.8 行 2612） |
| 掉落 | 问天眼核、浮生钱、概率法宝「天门瞳」；本分支只做机制掉落实体/回执与测试断言，掉落表行由内容代理补 |
| 场地/入口 | `area_08` 天门前平台封印节点触发 b8 战；按 `areas.csv` 的 `boss_id=b8` 构建 |

## 2. 三阶段机制对照表

### 阶段一「问名」（100%–66%）

| 口径条目 | 实现位置 | 测试覆盖 |
| --- | --- | --- |
| 三枚答案球，一真两假 | 控制器 `_enter_phase1()`：`ball_count=3`、`true_ball_count=1`；`answer_balls` 元素 `{id, is_true, hit}` | `_test_phase1_balls_gaze()`：球数 3、真球 1、假球 2 |
| 打中真球剥落一层眼睑 | `hit_ball(i)`：`is_true` → `peeled_layers += 1`，回执 `result="true"` | 真球命中剥落计数；真球不召傀儡、不叠收名 |
| 打中假球叠收名 + 召 2 只问心傀儡 | `hit_ball(i)`：假球 → `name_stolen += 1`，按 `scout_per_false=2` 向 `_pending_summons` 追加 `wenxin_kulei`；回执 `result="false"`、`summons` 列表 | 假球收名 +1、召唤 2 只问心傀儡；同球重复命中回执 `used` |
| 每 20 秒一次凝视 | `_tick_phase1()`：`gaze_cycle=20.0` 周期推进；到点 `gaze_active=true`，`gaze_hold_left=gaze_hold=1.5` | 凝视周期与 1.5 秒停步时长读 CSV；锁定结束自动解除 |
| 被凝视停步面向天门，不能绕背偷袭 | `back_attack_valid()` 返回 `not gaze_active` | 凝视期间背击判定失效；解除后背击恢复 |
| 越界/重复命中容错 | `hit_ball` 校验阶段、下标、已命中 | 非法下标回执 `invalid`；已命中球回执 `used` |

### 阶段二「涂字」（66%–33%）

| 口径条目 | 实现位置 | 测试覆盖 |
| --- | --- | --- |
| 规则簿开始被涂掉 | `_tick_phase2()`：`erase_duration=60.0` 周期，到点向 `erased_rules` 追加占位规则 id；压祟句锁定期不推进涂字 | 锁定期规则簿不被涂掉；非锁定期按周期涂掉一条 |
| 4 根问柱，只有未被改写的原句可打 | `_enter_phase2()`：`pillar_count=4`；`pillars` 元素 `{id, rewritten, resolved}`，占位排布偶数下标为原句、奇数下标为改写层 | 问柱数量 4；原句柱打对回执 `correct`；改写层柱打错回执 `wrong` |
| 酒气感知/阴阳眼照出改写层 | `can_perceive()` 读快照 `{perception: bool}`；现能力位占位 false（待 M6 接入） | 感知能力位读取断言；占位 false 时不参与判定 |
| 打对破一层封印 | `hit_pillar(i)`：未改写 → `result="correct"`，不缩圈、不叠收名 | 正确原句柱不缩圈、不收名 |
| 打错叠收名并缩小场地 | 改写层柱 → `name_stolen += 1`，`shrink_stage += shrink_per_wrong(1)`，回执 `result="wrong"`、`shrink=true` | 错柱收名 +1、缩圈档位 +1；同柱重复命中 `used` |
| 召旧梦残影与无脸登者干扰 | `_enter_phase2()` 向 `_pending_summons` 追加 `jiumeng_canying`、`wulian_dengzhe` | 进场召唤回执含两类占位召唤物 |
| 越界/重复命中容错 | `hit_pillar` 校验阶段、下标、已 resolved | 非法下标回执 `invalid`；已解决柱回执 `used` |

### 阶段三「开眼」（33%–0%）

| 口径条目 | 实现位置 | 测试覆盖 |
| --- | --- | --- |
| 四层眼睑包眼核 | `_enter_phase3()`：`eyelayer_count=4` 初始化 | 眼睑层数读 CSV 4；开局进入三阶段 |
| 仅本派大招四 / 客座第二大招可破 | `break_eyelayer(kind)`：合法集合读 CSV `valid_break_kinds=sect_ult_4;guest_ult_2`；其余方式返回 false | `sect_ult_4`、`guest_ult_2` 各破一层；`normal_slash` 等普通攻击无效且不掉层 |
| 未破时被强制问「醒了吗」，按 R8-03 不答 | 进场 `wake_question_active=true`，`wake_timer=wake_question_window=5.0`；`answer_wake(answered)`：不答 `valid=true`；作答 `penalty=true`、叠收名 | 问话未了结前不可破眼睑；不答合规；作答判假醒、收名 +1；窗口超时不答合规通过 |
| 四层破完眼核显形 | `break_eyelayer`：`eyelayers_left` 归零时 `core_exposed=true` | 连破四层后眼核显形 |
| 封坛一击收束 | `strike_core()`：眼核显形且未破碎时置 `eye_core_broken=true`、`sealed=true`、`gate_question_pending=true`、`_build_drops()` | 未显形不可封坛；显形后封坛成功；眼核破碎、封坛标记置位 |
| 封坛后挂天门问答钩子 | `gate_question_pending` 标记；战斗结束回执透传 | 封坛后问答钩子置位；回执带 `gate_question_pending` |

## 3. 压祟句 / 掉落回执 / 场地入口

### 压祟句「只答所问，不答所求」

- 接口：`apply_press_lock()` 按 `press_lock_sec=5.0` 上锁；`can_rewrite()` 返回 `press_lock <= 0.0`；锁定期间二阶段不推进规则簿涂掉。
- 接入：`battle_manager._setup_b8()` 查 `GhostManager.is_press_line_used(chapter)`，本场已用压祟句则进战即上锁。
- 测试：锁定期间禁涂改；锁定时长读 CSV 5 秒；锁定期内规则簿不被涂掉。
- 说明：现有压祟句系统以「本场已用标记」形式接入；若后续压祟句系统扩展为可配置效果，`can_rewrite()/apply_press_lock()` 即为可对接的接口位。

### 掉落回执

- 控制器 `_build_drops()`：固定回执 `tianyan_core`（问天眼核）、`fusheng_qian`（浮生钱）；概率位 `tianmen_tong`（天门瞳）按 `drop_tianmen_tong_prob=0.25` 占位随机，`drop_tianmen_tong` 布尔位记录是否命中。
- 战斗结束回执：`result["boss_drops"] = pending_drops` 副本。
- 边界：具体掉落表行、数量、概率与法宝属性由内容代理在 `loot.csv`/图鉴补齐；本分支只断言回执含两类固定掉落与概率位存在。

### 场地 / 入口链路（area_08）

- `world_area._build_boss_seal()`：仅当 `get_area_data().boss_id == "b8"` 构建封印节点；未封坛为 `boss_seal`，已封坛（`GameState.is_sealed(ghost_id)`）为 `boss_seal_sealed`；位置 `Vector2(world_width - 320.0, 460.0)`（白盒占位）。
- `_interact_boss_seal()`：发 `battle_requested.emit({enemies: [], boss: b8, area_id})`；`_pending_encounter_id` 非空时让出遭遇点。
- 测试 `_world_link_test()`：加载 `main.tscn` → 切 `area_08` → 找到封印节点 → 校验 `boss_id=b8` → 玩家贴近 → `interact()` → 回执断言 `boss=b8`、`area_id=area_08`。
- 验证结论：headless 下封印节点存在、指向 b8、交互后战斗回执带正确 boss 与 area_id。

## 4. 改动文件清单

| 文件 | 改动 |
| --- | --- |
| `scripts/systems/boss_b8_mechanics.gd` | 新增：`BossB8Mechanics` 控制器（RefCounted），三阶段状态机、压祟锁、掉落回执、序列化往返与坏档容错 |
| `data/numbers/boss_special_mech.csv` | 新增：16 行 b8 机制参数（答案球/凝视/问柱/眼睑/破层枚举/问话窗口/压祟锁/掉落概率） |
| `data/numbers/boss_special_mech.csv.import` | 新增：CSV 侧车导入配置 |
| `scripts/battle/battle_manager.gd` | 增量接入：仅 `_boss_id=="b8"` 挂 `_b8` 控制器；命中分发答案球/问柱/眼睑破层；大招流派判定；凝视背击守卫；眼核显形封坛；失败结算不挂钩子；召唤落地；结束回执透传 `gate_question_pending` 与 `boss_drops` |
| `scripts/autoload/ghost_manager.gd` | 增量：只读接口 `is_press_line_used(chapter)` |
| `scripts/world/world_area.gd` | 增量：`boss_seal/boss_seal_sealed` 交互点构建、`interact` 分派、提示走本地化键 |
| `tests/test_b8_boss_mechanics.gd` | 新增：控制器三阶段/压祟/掉落/链路/往返/坏档/本地化测试 |
| `tests/test_b8_battle_flow.gd` | 新增：经 BattleManager 接口走通三阶段、背击守卫、胜负结算回执差异 |
| `tests/validate_data.gd` | 同步：`zh_CN.csv` 行数字面量 214 → 222 |
| `tools/validate_data.py` | 同步：注册 `boss_special_mech.csv` 契约与 `unique_skip`；`zh_CN.csv` 行数 214 → 222 |
| `data/localization/{zh_CN,en_US,ja_JP,zh_TW}.csv` | 各新增 8 键（Boss 名/答案球/问柱/眼睑/眼核/天门问答/封印提示/已封坛） |

未改动：`bosses.csv`、`ghosts.csv`、`rules.csv`、`npcs.csv`、`loot.csv` 等内容表；既有战斗数值与既有测试。

## 5. 校验数字汇总

| 校验项 | 结果 |
| --- | --- |
| `test_b8_boss_mechanics.gd` 控制器单测 | pass=104 fail=0，0 SCRIPT ERROR |
| `test_b8_battle_flow.gd` 战斗层流程 | pass=34 fail=0，0 SCRIPT ERROR |
| 全量回归 `run_reg.sh` | total_pass=2106 total_fail=0 script_error=0 |
| `validate_data.py` | pass=146 fail=0 |
| `validate_data.gd` | pass=65 fail=0 |
| `check_localization.py` | pass=917 fail=4（4 条为基线既有债，未新增） |
| 四语新键 | 8 键 × 4 语齐全且非空 |

## 6. 遗留与待确认

1. **内容表待合并复核**：基线 `bosses.csv` b8 行名称/描述仍是旧 v1.3 文案，`ghosts.csv` G8 行的行当、忌讳、压祟句、压祟效果字段均为旧 v1.3 值（旧字段名与旧词见交接说明 §4 旧→新术语对照表）。本分支未改这些行；合并 `feat/m5-content` 后需复核 Boss 名称、行当（守瞳人）、忌讳、三件事、压祟句效果字段与本控制器口径一致。
2. **感知能力位占位**：酒气感知/阴阳眼照改写层能力现以快照 `{perception: false}` 占位，待 M6 能力系统接入；接入后 `hit_pillar` 的改写层辨识才会随玩家能力变化。
3. **问柱改写层排布为占位**：四根问柱的原句/改写层按下标奇偶占位，待规则簿与 R8-01～R8-04、G.8-H 规则句落地后按真实规则句生成。
4. **召唤物缺表占位**：`wenxin_kulei`（问心傀儡）、`jiumeng_canying`（旧梦残影）、`wulian_dengzhe`（无脸登者）缺 `monsters` 表行，战斗层走占位模板（hp/atk/def/exp 占位值）；怪物表补齐后替换为正式数值。
5. **掉落表行待补**：`tianyan_core`、`fusheng_qian`、`tianmen_tong` 的掉落表行、数量、概率与法宝属性由内容代理补；本分支概率 0.25 仅为占位。
6. **天门问答过场未接**：封坛后仅置 `gate_question_pending` 标记（占位事件钩子）；天门问答、四结局分歧（醒/留/新梦主）、二周目真结局、水墨分镜与制作名单未在本分支接入，待剧情/过场阶段落地。
7. **缩圈仅记档位**：打错问柱只推 `shrink_stage` 计数，未裁剪实际战斗边界；待场地边界系统接入后落地缩圈表现。
8. **封印点位置为白盒占位**：`world_width - 320, 460` 为占位坐标，待 M5 场景/摆位落地替换。
9. **R8-02 盗记忆 / 规则簿涂掉表现**：控制器只维护 `erased_rules` 占位 id 与计时，规则簿 UI 的涂掉/恢复表现待规则簿阶段对接。
10. **通用动作特性不在本分支**：v1.13 新增的空中翻滚、通用格挡、`block` 输入映射与手柄 R3 大招键位由动作系统任务落地；本分支不接入，仅保证 Boss 凝视背击失效规则与之兼容。

## 7. v1.13 改版说明与旧词清理

- 旧第八章关底 Boss 整章废止；旧 v1.3 b8 实现（wt-b8boss/feat/b8-boss）已全部丢弃：worktree 移除、分支删除，未保留、未合并、未 push。
- 本分支新增/改动脚本与机制 CSV 已按交接说明 §5 清单检索旧第八章废止术语，均未出现；完整旧→新对照见交接说明 §4。
- 注意：小怪名「无脸登者」为 v1.12 保留的小怪（§4.8 行 895），与已废止的旧第八章引路人不是同一角色，控制器与测试中保留。
- 内容表（bosses/ghosts 等）里的旧词由内容代理在 `feat/m5-content` 统一清理，本分支不越界修改。

## 8. 第七章待续项（本分支不负责）

- 第七章 b7「梦外大将」与章末终章 Boss「淮」由另一代理在 worktree `wt-b7b8`（`feat/b7b8-bosses`）接手；本分支不记录其进度，也未改动该 worktree。
- 淮的全部设定保持占位，待《第七章章末 Boss 设定集》补入；本分支不涉及第七章任何内容。
