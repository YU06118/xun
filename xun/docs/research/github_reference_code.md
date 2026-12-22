# GitHub 动作玩法代码参考（只读调研）

> **历史/状态横幅（2026-12-22 加）**：2026-12-20 只读调研快照（stars/协议为当日数值）。仅借鉴思路、未复制代码的结论仍成立；但「工程不含第三方」的延伸结论已作废，现行第三方登记见 `../audio/licenses.md` 与 `license_audit.md` 更正注记。正文保留原文，不回改。
> 调研日期：2026-12-20。仅借鉴设计思路与实现模式，**不复制任何第三方代码**（所有建议均要求按《醺》契约用 GDScript 重写）。
> 工具说明：当前环境未安装 `agent-reach` 命令（`agent-reach` 不可用），按 agent-reach skill 的兜底规则改用 GitHub REST API v3（只读 GET：search / contents / git trees）读取仓库元数据与源码。stars、push 时间为调研当日快照，会随时间变化。

## 1. 结论速览

| 结论 | 内容 |
| --- | --- |
| 可放心借鉴 | 下表中标注 **MIT** 的仓库（abyssal-walker、godot-2d-topdown-template、OVERSIZED、Gunpowder-Grimoires、top-down-action-rpg-template）可用于理解思路；若未来要引用任何片段，必须保留原作者版权声明与 MIT 许可文本，并逐文件核对。 |
| 只可借鉴思路、不可抄代码 | 无 LICENSE 的仓库（GodotGameDemo、MagicMaze、arpg_game）默认保留所有权利，**不得复制代码/资源/文档**；本文只记录其公开可见的设计模式。 |
| 不纳入参考 | GPL-3.0 / AGPL-3.0 仓库（如 Cold-Mint/Traveller、db0/hypnagonia 等），与闭源/Steam 发行目标不兼容；含未声明许可的第三方素材或插件依赖的模板整包导入亦有风险。 |
| 引擎版本差异 | 抽样仓库多为 Godot 4.2–4.7（OVERSIZED 4.7 Forward+、abyssal-walker 4.6 GL Compatibility、template 4.7 GL Compatibility、Gunpowder 4.7.2、MagicMaze 4.8）。本项目为 4.8 GL Compatibility，写法只做思路参考，API 以 4.8 文档为准。 |
| 最佳参考组合 | **玩家状态机/翻滚无敌帧** → MagicMaze 的翻滚模型（思路）+ OVERSIZED 的输入缓冲；**近战扇形命中** → abyssal-walker 的锥形判定（含体宽容差）；**敌人 AI** → abyssal-walker/enemy.tscn 的追击-停步-计时攻击模式；**相机** → Gunpowder 的 look-ahead 与 OVERSIZED 的 trauma^2 震屏；**场景切换/自动加载** → stesproject 的 SceneManager 信号与 GameCamera 平滑切换；**存档** → abyssal-walker 的 temp→backup→promote 原子写入。 |

## 2. 仓库清单（只读快照）

| 仓库 | URL | Stars | 最近 push | 协议 | 引擎/说明 | 借鉴价值 |
| --- | --- | --- | --- | --- | --- | --- |
| EeroLai/abyssal-walker | https://github.com/EeroLai/abyssal-walker | 97 | 2026-03-12 | MIT | Godot 4.6（GL Compatibility），GDScript 动作 RPG 原型 | 近战扇形/圆形判定、伤害管线、敌人追击与攻击计时、带备份的存档服务 |
| stesproject/godot-2d-topdown-template | https://github.com/stesproject/godot-2d-topdown-template | 201 | 2026-09-07 | MIT（含 TileBitTools 版权） | Godot 4.7（GL Compatibility），2D 俯视角模板 | SceneManager 信号式场景切换、GameCamera 平滑开关、状态机与交互区域、Resource 存档 |
| jamesdileva/OVERSIZED | https://github.com/jamesdileva/OVERSIZED | 0 | 2026-11-10 | MIT | Godot 4.7（Forward+），类幸存者近战割草 | 纯逻辑挥砍状态机、冲刺无敌与输入缓冲、trauma^2 相机震动、伤害飘字 |
| Warmoder/Gunpowder-Grimoires | https://github.com/Warmoder/Gunpowder-Grimoires | 1 | 2026-12-01 | MIT | Godot 4.7.2，2.5D 俯视角 Roguelite 射击 | 鼠标朝向前瞻相机 + 衰减震屏、CanvasLayer 淡入淡出切场景、暂停菜单与鼠标模式 |
| noidexe/top-down-action-rpg-template | https://github.com/noidexe/top-down-action-rpg-template | 169 | 2024-01-08 | MIT | Godot 4.2（GDScript），俯视角动作 RPG 模板 | 玩家/敌人共用状态枚举（IDLE/WALK/ATTACK/ROLL/DIE/HURT）、翻滚方向锁定、Hurtbox 受击思路 |
| MikaSwissRoll/GodotGameDemo | https://github.com/MikaSwissRoll/GodotGameDemo | 1 | 2026-09-21 | **无 LICENSE** | Godot 4.7.2（Compatibility），俯视角像素动作 RPG + Roguelite | 仅参考：输入缓冲、受击无敌、击退衰减、镜头基础偏移；**代码与素材不可复用** |
| qweR1041/MagicMaze | https://github.com/qweR1041/MagicMaze | 1 | 2026-12-11 | **无 LICENSE**（仓库根无 LICENSE 文件） | Godot 4.8，2D 俯视角近战灰盒 | 仅参考：翻滚无敌窗口 `iframe_from/iframe_to`、扇形近战 `angle_difference` 判定、同一次挥砍去重、`--headless` 冒烟测试组织 |
| Tunacanman2EZ/Elusion_RPG | https://github.com/Tunacanman2EZ/Elusion_RPG | 8 | 2026-12-13 | MIT | Godot 4，俯视角像素动作 RPG（单/多人，体量极大） | 仅作广度参考（`src/characters/player.gd` 154KB、`src/enemies/baseenemy.gd` 190KB，耦合高，不建议细读或借用） |
| AlvaroFalcon/arpg_game | https://github.com/AlvaroFalcon/arpg_game | 3 | 2026-11-24 | **无 LICENSE** | Godot 4 + C#，2D 模拟 + 体素渲染 HD-2D | 排除（语言、许可均不适合） |
| Cold-Mint/Traveller、db0/hypnagonia | — | 46 / 114 | 2025-06-05 / 2025-04-10 | GPL-3.0 / AGPL-3.0 | Godot 4 | 排除（copyleft，与 Steam 发行目标不兼容） |

## 3. 分主题关键文件与可借鉴点

### 3.1 移动、翻滚与无敌帧

- **MagicMaze** `mm2d/scripts/player/player.gd`
  - 翻滚参数：`roll_duration = 0.22`、`roll_cooldown = 0.70`、`iframe_from = 0.03`、`iframe_to = 0.16`——与本项目契约 0.22 秒位移、0.7 秒冷却高度一致。
  - 无敌判定用"翻滚已经过的时长是否落在 `[iframe_from, iframe_to]`"计算（`elapsed = roll_duration - roll_time_left`），而不是简单的布尔开关；受击时先调 `is_rolling_invulnerable()` 再扣血。
  - 翻滚方向：优先取当前移动输入向量，无输入时退回朝向 `aim_dir`。
- **OVERSIZED** `scenes/run/player/player.gd`
  - `DASH_TIME = 0.13`、`DASH_SPEED = 1150`，开始冲刺时把无敌时间设为 `DASH_TIME + 0.05`（无敌略长于位移，避免"翻滚结束瞬间吃伤害"）。
  - 输入缓冲：按键后记录 `_dash_queue_left = 0.25`，动作键稍早按下在解锁后仍能生效。
  - `hurt(amount, push_dir)`：无敌中或已死亡直接返回；扣血后给 `contact_invuln = 0.6` 秒受击无敌并叠加击退。
- **noidexe/top-down-action-rpg-template** `scenes/characters/Player.gd`
  - 单枚举状态机 `STATE_IDLE / STATE_WALKING / STATE_ATTACK / STATE_ROLL / STATE_DIE / STATE_HURT`；进入翻滚时锁定 `roll_direction`，滚动期间只沿该方向位移（俯视角常见手感）。
  - 局限：状态间转换靠零散 if，没有集中 `change_state`；受击/攻击动画依赖 AnimationPlayer 与场景节点路径 `$anims`，不适用于本项目的纯 `_draw()` 视觉。
- **GodotGameDemo**（无许可，仅思路）`scripts/player/player.gd`
  - 攻击/闪避冷却与 `_invulnerability_left` 统一在物理帧递减；击退向量 `move_toward(Vector2.ZERO, 900 * delta)` 衰减；受击闪红用 `modulate` 计时。可借鉴"计时器集中递减"的组织方式。

### 3.2 近战扇形命中

- **EeroLai/abyssal-walker** `scripts/entities/player/components/combat/attack/attack_targeting_service.gd`
  - 锥形判定 `get_enemies_in_cone(center, forward, radius, angle_deg)`：有效半径 = `radius + 敌人碰撞半径`；对每个敌人取 `to_enemy` 距离与点积，并用 `asin(clamp(敌人半径/距离, 0, 0.95))` 做角度宽容，使敌人身体边缘贴到扇形边缘时也能命中；极近处（距离 ≤ 敌人半径）直接命中。
  - 距离判定同样加上目标半径（`get_melee_target_reach_distance`），从碰撞形状 `CircleShape2D.radius` 读取体宽。形态与契约"reach = 90"可无缝对应。
  - 另提供 `get_enemies_in_circle`（旋风斩）与 `find_arc_chain_target`（连锁目标）思路，M1 不需要。
- **MagicMaze**（无许可，仅思路）`mm2d/scripts/player/player.gd`
  - 最简判定：`to_target.length() <= melee_reach + 10` 且 `absf(angle_difference(aim_dir.angle(), to_target.angle())) <= half_arc`（`melee_arc_deg = 150`）；用 `_hit_targets` 数组保证一次挥砍同一敌人只结算一次。
  - 挥砍分 `WINDUP → ACTIVE → RECOVERY` 三阶段，只在 ACTIVE 帧做命中。
- **OVERSIZED** `scripts/combat/sword_swing.gd`
  - 纯逻辑 `RefCounted` 状态机（不依赖节点树，可直接单测）：`windup/active/recovery` 时长、`arc_half_angle = 65°`、`hit_window_width` 定义"扫过的尾部有效带"、`sweep_dir` 每次交替、相位切换时把子帧剩余时间 `leftover` 带入下一阶段以保持节奏准确。这个"纯逻辑类 + 场景只负责 `advance(dt)` 与渲染"的拆分值得学。

### 3.3 敌人 AI

- **EeroLai/abyssal-walker** `scripts/entities/enemies/enemy_base.gd`
  - 每物理帧：目标失效则按组 `"enemies"/"player"` 重新查找；`distance <= engage_distance` 时 `velocity = Vector2.ZERO`，否则朝玩家归一化方向 × `move_speed` 追击，`move_and_slide()`。
  - 攻击用 Timer：进入可攻击距离才 `attack_timer.start()`，离开则 `stop()`；超时时再次检查 `distance > atk_range` 才调用目标 `take_damage()`——把"射程复核"放在出手瞬间，避免玩家走出范围后仍被判定命中。
  - Boss 三阶段阈值 `[0.66, 0.33]`、前摇（telegraph）期间停步并显示预警再结算伤害——本项目 Boss 阶段横幅可直接沿用 66%/33% 阈值。
  - 注意体量 37KB 且依赖 `StatTypes / StatusController / DamageCalculator` 等类和场景节点（`$Sprite2D/$AttackTimer`），不可整段搬。
- **top-down-action-rpg-template** `scenes/characters/Enemy.gd`、`scripts/state_machine/states/state_follow.gd`
  - 模板的 `StateFollow` 明确注释"只直线跟随、不避障；避障请用 StateNavigation"，本项目骨架敌人是直线追击，可直接采用这种"简单追击 + 间隔攻击"的定位。
  - 其敌人受击靠 Hurtbox 区域收到的 `area.name == "player_sword"` 判断来源；按名称字符串识别攻击来源脆弱，本项目契约是用 `attack_requested` 信号 + 管理器结算，不采纳该做法。

### 3.4 相机跟随、限位与震屏

- **stesproject/godot-2d-topdown-template** `scenes/system/game_camera.gd`
  - Camera2D 在 `_physics_process` 里直接 `global_position = target_position`；场景切换期间关闭 `position_smoothing_enabled`，切换完成（`target_reached` 信号）后再开启，避免切场景后镜头长距离滑行。
  - 局限：没有设置 `limit_*`，限位需按本项目世界尺寸自行设置（`limit_left=0, limit_top=0, limit_right=map_w, limit_bottom=map_h`，并在传送后 `reset_smoothing()`）。
- **Warmoder/Gunpowder-Grimoires** `game/camera_2d.gd`
  - 鼠标朝向前瞻：取鼠标相对视口中心的偏移 × `0.06`、限制最大 38px、用 `lerp` 平滑到 `offset`；震屏强度按 `lerp(strength, 0, 5*delta)` 衰减后随机偏移。本项目俯视角、鼠标瞄准左键攻击，前瞻与此玩法契合。
- **OVERSIZED** `scenes/run/camera_rig.gd`
  - `trauma` 累积（上限 1）、每帧按 `2.2*dt` 衰减，偏移按 `trauma^2` 缩放、用 `FastNoiseLite` 采样两轴噪声——小伤几乎不晃、大击杀晃得重。M1 可只保留 `offset = random * strength * trauma^2` 的简化版。

### 3.5 场景切换与自动加载

- **stesproject/godot-2d-topdown-template** `scripts/autoloads/SceneManager.gd`、`scripts/autoloads/DataManager.gd`
  - SceneManager 作为 autoload 提供 `load_start / scene_added / load_complete` 信号与加载画面，用 `has_method` 回调（`_on_content_finished_loading` 等）解耦场景逻辑，而不是在管理器里硬编码 `is SomeClass`；同一时间只允许一个加载，重复请求被拒绝。
  - DataManager 用"约定方法名"在存档与节点间传递数据：`RECEIVE_DATA_METHOD = "receive_data"`、`GET_DATA_METHOD = "get_data"`，遍历组内节点调用——比逐个保存节点路径稳。
  - 局限：模板 `project.godot` 的 `[autoload]` 带入第三方 `DialogueManager` 插件（`addons/dialogue_manager`）并启用 `[editor_plugins]`；本项目明确不装插件，只借"信号 + 异步加载 + 加载画面"的模式。本项目 M1 世界与战斗是常驻子场景、由 Main 切换显隐，不需要动态 `change_scene`。
- **Warmoder/Gunpowder-Grimoires** `game/level_transition.gd`、`game/pause_menu.gd`
  - `level_transition.gd`：CanvasLayer + ColorRect/Label，用 `create_tween()` 先 `tween_interval(1.5)` 再并行淡出文字与黑幕，结束后 `queue_free()`。
  - `pause_menu.gd`：暂停时显式设 `get_tree().paused = false` 再切菜单、恢复 `Input.mouse_mode`——提醒本项目暂停/对话状态切换时要成对恢复输入与鼠标模式。
  - 注意该仓库为 140MB 完整项目、脚本含乌克兰语注释并大量 `preload` 音频/场景，不可整包参考。
- **MagicMaze**（无许可，仅思路）`mm2d/scripts/autoload/event_bus.gd`
  - 独立信号总线 autoload，声明玩家/战斗/探索信号，系统间只通过信号通信，不互相 `get_node`——与本项目"世界只发信号、Main 统筹"的契约同构、可作命名参照，但不要照搬代码。
- `mm2d/tools/smoke_test.gd`：`extends Node` 的 headless 冒烟测试，`_ready` 里依次 `await` 各检查并统计 `_checks/_failures`，最后 `get_tree().quit(0 或 1)`——可作本项目 `tests/run_smoke.gd` 组织方式的思路参考。

### 3.6 存档

- **EeroLai/abyssal-walker** `scripts/autoload/save_service.gd`
  - 原子写入：先写 `save.tmp` → 若有旧档把主档重命名为 `.bak` → 把 tmp 提升为主档；失败时清理 tmp 并给出 `_last_error` 与 `save_failed` 信号。
  - 读取顺序 `[主档, 备份]`，校验 `schema_version > 0` 与 `snapshot` 为 Dictionary，坏档回退备份；`has_save()` 只要主档或备份存在即为真。
  - 注意它用 `FileAccess.store_var` 存 Variant 二进制；本项目 `SaveManager`（lead 已实现）序列化为 JSON，思路可用、实现不同。
- **stesproject** `scripts/SaveFileManager.gd`
  - 用 `Resource` + `ResourceSaver/ResourceLoader` 存 `.tres`（调试）或 `.res`（发布）；优点是类型安全，缺点是可被编辑器直接改、跨版本不如 JSON 稳。本项目不采纳。

## 4. 为什么不能直接抄

1. **协议虽宽松仍需署名**：MIT 允许商用与修改，但要求保留版权声明与许可文本；本项目若使用任何片段需在 `license_audit.md` 登记来源。本文所有清单均按"重写"处理，不引入第三方文件。
2. **无许可仓库默认保留权利**：GodotGameDemo、MagicMaze、arpg_game 没有 LICENSE，公开可读不等于可复用，只能学习思路。
3. **引擎版本与渲染器差异**：参考工程基于 Godot 4.2/4.6/4.7（OVERSIZED 用 Forward+），本项目是 4.8 GL Compatibility；且本项目禁止外部图片/音频素材，而多数参考工程依赖 `preload` 贴图、音频与 `.tscn` 子节点路径（`$Sprite2D`、`$anims`、`$AttackTimer`），无法直接运行。
4. **契约接口不同**：本项目玩家/敌人伤害通过 `attack_requested` 信号在 BattleManager 结算、属性来自 `GameState.hero`，而这些工程多为节点内自结算或使用各自的 `StatContainer/EventBus`，直接移植会破坏 contracts.md。
5. **体量与耦合**：abyssal-walker 的 `enemy_base.gd` 约 37KB、Elusion_RPG 的 `player.gd` 约 154KB，引用一个片段往往牵连整套 `class_name`、资源与自动加载，超出 M1 骨架范围。
6. **代码质量与安全隐患**：模板按节点名 `"player_sword"` 识别受击来源、StateMachine 暴露大量 `@tool` 类；这些做法脆弱或过度设计，不适合在 M1 照搬。

## 5. 给《醺》骨架的可借鉴清单（文件级建议）

> 以下仅为实现建议，由对应 owner 按 `docs/architecture/contracts.md` 自行实现；不修改他人文件。

| 目标文件（owner） | 借鉴来源 | 具体做法 |
| --- | --- | --- |
| `scripts/player/player.gd`（player） | MagicMaze 翻滚窗口；OVERSIZED 冲刺时长/输入缓冲；noidexe 状态枚举 | 用显式计时器集中递减（`_roll_time_left`、`_roll_cd_left`、`_attack_cd_left`、`_invulnerable_left`）；无敌判定按"翻滚已进行时间 ∈ [0.03, 0.16]"或"翻滚全程无敌"二选一并注释；翻滚方向优先取移动输入，静止时取当前朝向；闪避开始即锁方向；受击先检查 `is_invulnerable()`（翻滚中 + 受击短暂无敌 + 已死亡早退），击退向量用 `move_toward(Vector2.ZERO, 900 * delta)` 衰减；攻击仅在冷却结束且未处于翻滚/受击硬直时发 `attack_requested`，落点与朝向用 `get_global_mouse_position()` 相对 `global_position` 的方向。所有数值以契约 0.22/0.7/0.35/90 为准。 |
| `scripts/battle/battle_manager.gd`、敌人脚本（combat） | abyssal-walker 锥形判定 + 伤害管线；MagicMaze 单次挥砍去重 | 收到 `attack_requested(origin, direction, damage, reach)` 后：`to = enemy.global_position - origin`；`to.length() <= reach + enemy_radius`；`abs(angle_difference(direction.angle(), to.angle())) <= deg_to_rad(半角)`（建议半角 55°–65°，或按 `asin(enemy_radius/dist)` 放宽边缘，参考 abyssal-walker）。每次攻击用局部 Dictionary/Array 记录已命中敌人，保证只结算一次。伤害计算抽成静态函数（如 `_calc_damage(base, defense)` 或按设计书 6.7 的"攻击×(1−减伤)×暴击×等级压制×醉意加成"），并单独可测；敌人攻击在出手帧再检查一次 `distance <= attack_range`；Boss 阶段阈值 66%/33%。 |
| `scripts/world/world_area.gd`（world） | stesproject GameCamera；Warmoder/OVERSIZED 相机 | 在 `_ready` 取 `map_width/map_height` 后设 `camera.limit_left = 0; limit_top = 0; limit_right = map_w; limit_bottom = map_h`，`camera.position_smoothing_enabled = true`；切回世界/传送玩家后调 `camera.reset_smoothing()`（避免镜头从战斗场地或旧位置滑过来）；交互判定可直接按"玩家到交互物距离 ≤ 90"的最近者发 `interact_hint_changed` 与响应 `interact`，无需照搬模板的 Area2D + 状态机。 |
| `scripts/main.gd`（lead） | stesproject SceneManager 的信号解耦；Gunpowder 的暂停恢复；MagicMaze 信号总线 | M1 世界与战斗均为常驻子场景，切显隐即可，无需加载插件；保持"子系统只发信号、Main 用 `set_world_active`/`set_input_enabled` 统一开关"的契约结构；暂停/对话结束时成对恢复输入、`get_tree().paused` 与鼠标模式（若用了）。 |
| `scenes/player.tscn`、`scenes/battle/battle.tscn`（player/world/combat） | 全部参考工程的共同反例 | 这些工程普遍依赖 `.tscn` 子节点路径与外部贴图/动画；本项目纯 `_draw()` 程序化绘制，节点内不要 `preload` 任何外部素材，碰撞半径与判定用 `CollisionShape2D` 的 `CircleShape2D.radius` 或常量统一维护。 |
| `tests/run_smoke.gd`（qa，后续阶段） | MagicMaze `mm2d/tools/smoke_test.gd` | 冒烟脚本 `extends Node` 或 `SceneTree`，逐项 `await` 检查、累计 `_checks/_failures`，结尾 `quit(0/1)`；可覆盖翻滚无敌、扇形命中、存档读档往返。 |
| `scripts/autoload/save_manager.gd`（lead，已就绪，**无需改动**） | abyssal-walker 的 tmp→bak→promote | 若未来要增强稳健性：先写临时文件再改名替换、读取失败回退备份、带 schema 版本号；M1 以现有 JSON 存档为准。 |
| `scripts/autoload/*`（lead） | abyssal-walker DataManager；stesproject DataManager | 当前 autoload 顺序与契约已定，无需参考工程结构；只注意模块间通过信号/autoload 方法通信，不互相持有节点引用。 |

## 6. 许可结论

- **可直接借鉴（思路，重写实现）**：EeroLai/abyssal-walker（MIT）、stesproject/godot-2d-topdown-template（MIT）、jamesdileva/OVERSIZED（MIT）、Warmoder/Gunpowder-Grimoires（MIT）、noidexe/top-down-action-rpg-template（MIT）。
- **仅可学习思路、不得复制代码/资源**：MikaSwissRoll/GodotGameDemo、qweR1041/MagicMaze、AlvaroFalcon/arpg_game（均无 LICENSE）。
- **排除**：GPL-3.0 / AGPL-3.0 仓库。
- 本步骤是只读调研，**未向 `xun/` 工程写入任何第三方代码、素材或插件**；也未克隆或下载任何仓库。若后续任何 owner 决定复用代码片段，须先取得 lead 同意并在许可审计文档中登记"仓库 URL + 文件路径 + 版权行 + 许可全文位置"。
