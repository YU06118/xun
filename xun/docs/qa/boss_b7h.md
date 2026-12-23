# 第七章章末终章 Boss「淮」（b7h）接入 QA

- 分支：`feat/boss-b7h`（基线 `feat/height-layer-b` @ `b6ef03a`）
- 工作树：`_worktrees_xun/boss-b7h`
- 依据：`docs/handoff/specs/《醺·第七章章末终章Boss「淮」设定定稿》.md`（v1.0，2026-12-22）

## 已实现

### 数据与剧情

| 文件 | 改动 |
| --- | --- |
| `data/numbers/bosses.csv` | b7h 行改为定稿：名称「淮」，chapter=7 / region=7 / seat=sub，phase1/2/3=100/66/33，wine_tag=zuixianniang，rule_id=R7-04；atk/def/exp 保持 0，loot_id 留空 |
| `data/numbers/enemy_tags.csv` | b7h 标签「阴邪」，备注写明癫狂琉璃盏/魂浴/魂火/封坛三阶段 |
| `data/rules/ghosts.csv` | G7 压祟句效果追加 `boss7_no_vanish_summon_5s`（保留 `boss7_no_rift_drag_5s`），对淮 5 秒不能虚化、不能召分身 |
| `data/story/story_nodes.csv` | ch07-n6 改为章末终章 Boss·淮定稿摘要（战后去向待定） |
| `data/story/storyboards.csv` | SB07-05 备注改为望月台裂隙中的淮（立绘与演出占位） |
| `data/numbers/boss_b7h_mech.csv` | 新增 35 行：已定稿参数 22 条 + 招式/转场/防反/封坛 12 条（阶段一 6、阶段二/封坛 6），`desc` 按「触发｜动作｜备注｜数值」记录；配 `.import`（importer=keep） |
| `data/index.json` | 注册 `boss_b7h_mech` |
| `data/story/texts/ch07.md` | 第六节「章末裂隙中的淮」替换为定稿正文，战后去向写明尚未定 |
| `data/story/texts/overview.md` | 两处淮占位改为定稿简述 |
| `data/story/texts/worldview.md` | 第 7、24 行最小补充「半魂体内汇集前世孽魂」 |
| `data/story/chapters.csv` | ch07 的 truth_note 改定稿口径 |

### 机制实现

- 新增 `scripts/systems/boss_b7h_mechanics.gd`（`BossB7hMechanics`），全部阈值与参数从 `bosses.csv`（b7h）和 `boss_b7h_mech.csv` 读取，表缺失时回落定稿默认值。
- 三阶段：显形 100–66% / 定则 66–33% / 封坛 33–0%；血量到 66% 或开战满 600 秒先到先算，强制进阶段二并记 `phase2_forced_by_time`；阶段切换同步到 `boss.phase` 并触发既有 `_on_enemy_phase_changed`。
- 癫狂琉璃盏：未破 45% 减伤（承伤 ×0.55），破灯永久改受伤 +25%（承伤 ×1.25）；未破灯无法硬直；仅在淮出招（前摇/攻击动画）时露出才累计耐久；6 格，普攻 −1、技能 −1、大招 −4；归零即永久破碎。传入 `attack_kind=dot` 不扣耐久。
- 魂浴：开局常驻；主角所有伤害（普攻/技能/大招/灼烧）35% miss，miss 不结算伤害不扣灯；被淮命中进入癫狂 300 秒、重复命中刷新；癫狂期间受击硬直 0.45→0.6 秒；被灵魂攻击命中同样走 `on_boss_hit_lands()` 入口。
- 魂火：阶段二被淮命中后写入独立 DoT（0.5% 最大生命/秒）并受伤 +25%，持续到战斗结束；DoT 走 `bypass_iframe/no_hit_stun`，不触发防反计数。
- 防反：记录成功格挡次数与无敌帧吃伤害次数，分别按 CSV 阈值（4/4）置 `counter_triggered` 与来源；细节待补，未编造反击招式与伤害。
- 压祟句：G7 已用后 `apply_press_lock()` 进入 5 秒锁，`can_vanish()/can_summon_clone()/can_use_move()` 拦截虚化与召分身类招式（似梦非醒斩、潜入半生梦、八方斩），魂浴不受限。
- 阶段三封坛：`policy_damage()` 把前两阶段血量停在 33% 门口不归零；阶段三归零即 `sealed`，回执带 `sealed=true` 并写 `GameState.flags["b7h_sealed"]=true`；未封坛时 `_finish` 不判胜。
- `scripts/battle/battle_manager.gd`：支持 `boss=b7h`，挂载控制器，接入伤害结算/命中回执/玩家受击/DoT/阶段同步/封坛回执；`b7h_controller()` 可取控制器。
- `scripts/player/player.gd`：新增 `is_iframe_active()`、`last_hit_blocked/last_hit_iframed` 回执，`take_damage` 支持 `source.hit_stun_time/bypass_iframe/no_hit_stun`。
- `scripts/world/world_area.gd`：梦外大将（G7）封坛后，area_07 望月台裂隙动态追加淮入口（`boss_seal:b7h`）；淮封坛后入口转 `boss_seal_sealed:b7h`；`seal_current_boss()` 封坛后重建交互点。低成本接通第七章双 Boss 顺序，战后去向保持待定（不自动推进剧情）。

### 文档

- `docs/handoff/specs/《醺·游戏计划书》v1.14.md`：清理全部淮占位段落，同步 §1.4/§3.2/§3.3/§3.5.6/§3.5.7/§3.5.10/§3.7/G.7/§4.7/§4.9/§4.11/§7.5/§5.1/§10.2/§13.2/§13.5/附录 A/D 及版本记录前向指针。
- `docs/handoff/specs/《醺·第七章章末终章Boss「淮」设定定稿》.md`：定稿原样收入（字节一致）。
- `data/story/texts/worldview.md`：仅做「半魂体内汇集前世孽魂」最小补充。
- 未改旧根目录的 v1.10 计划书，未改 v1.12/v1.13 旧计划书与交接说明。

### 测试

| 测试 | 结果 |
| --- | --- |
| `tests/test_boss_b7h.gd`（新增） | pass=149 fail=0 |
| `tests/validate_data.gd`（补 b7h / boss_b7h_mech / G7 检查） | pass=104 fail=0 |
| `tests/test_m5_content.gd`（b7h 占位断言改定稿） | pass=603 fail=0 |
| `tests/test_b7_boss_mechanics.gd`（G7 压祟句断言改包含两项效果） | pass=115 fail=0 |
| 全量回归 `tests/run_regression.ps1`（共 40 个脚本） | pass=3334 fail=0 script_error=0 |

说明：首次全量回归中 `test_m3c_brewing_panel.gd` 出现 11 条失败（pass=4 fail=11），单跑通过（pass=15 fail=0），复跑全量通过；该测试未涉及本次改动文件，判断为既有 UI 计时抖动。`battle_manager._process` 中 `face_change/fire_furnace/guest_slot_*` 的 InputMap 报错为既有问题，不计入脚本错误。

## 保留为占位 / 待补项

- `bosses.csv` b7h：`atk/def/exp=0`、`loot_id` 为空（定稿只给掉落名：魂灯芯 + 浮生钱 + 概率法宝「琉璃盏」，属性文案与 loot 表 id 待填）。
- 招式数值：全部倍率/伤害/前摇/冷却/范围/判定/段数数值未给，CSV 招式行统一标「数值：待补」。
- 触发条件：十字斩「待原案作者补」；似梦非醒斩、噬魂斩、燕回触发「待补」；燕回触发权重待补；防反触发后计数是否清零、是否计独立招式、伤害段数与数值待补；封坛具体演出与收尾待补。
- 十字斩剑气的参数中，仅录入定稿原文给出的「1.5 秒后飞出」，其余待补。
- 阶段三封坛：已实现封禁条语义（33% 后血量归零即封坛）与回执，具体演出/UI 表现待补。
- 招式编排：招式名称、阶段归属、触发与动作备注已数据化（`moves_for_phase/move_names_for_phase/get_move` 可读取），但未为缺数值的招式编造专用伤害/动画逻辑；似梦非醒斩等虚化/召分身招式仅预留压祟句锁定入口。
- 魂浴/癫狂：Debuff 数值、刷新逻辑与硬直变化已落地；灵魂攻击独立命中源与「潜入半生梦」三次穿刺投技的逐段判定未接。
- 防反：仅计数与触发标记，反击动作本身未实现。
- 战后去向：保持待定，封坛后不自动推进剧情节点。
- 美术/音频/立绘：沿用占位（SB07-05 备注「立绘与演出占位」）。
- 文档残留说明：v1.12/v1.13 旧计划书与交接说明保留旧占位措辞；计划书 §12.6/§F 历史记录保留旧称谓「守门人·淮」；`storyboards.md` 35/65 行旧「占位」未在本次文件清单内改动。