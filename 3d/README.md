# VSlice-3D-1 · 《醺》3D 白盒微验证（单 Boss 白盒最小闭环）

Godot 4.8 / GDScript / Windows PC。在 VSlice-3D-0 已封版能力（第三人称可旋转视角、鼠标左键随视角攻击、Shift 闪避无敌帧、按 F 交互、二段跳上高台）之上，追加**单只 Boss 白盒最小闭环**：休眠 → 旧戏台界碑按 F 激活 → 两种带地面白盒范围指示的可读前摇攻击 → 受击闪白/硬直 → 死亡清理 → 结束卡。全部几何体与材质在运行时程序化生成，**不依赖任何外部 .glb / .png / .wav**。

## 文件列表与职责

| 文件 | 职责 |
|---|---|
| `project.godot` | Godot 4.8 工程配置，主场景指向 `res://scenes/vslice3d_main.tscn`，视口 1280×720 |
| `scenes/vslice3d_main.tscn` | 最小场景：仅一个 `Node3D` 根节点并挂载 `Main.gd`，其余节点全部在 `_ready()` 中程序化 `add_child()` |
| `scripts/GameConfig.gd` | 手感常量、Boss 参数、地面范围指示参数与流程文本的唯一出处 |
| `scripts/Main.gd` | 主控：程序化搭建世界、Phase 状态机、统一「靠近→按 F」交互、界碑门禁与 Boss 激活、结束判定 |
| `scripts/CameraRig.gd` | 第三人称动作相机：Yaw/Pitch + SpringArm3D + Camera3D，鼠标直接移动旋转、Q/E 备用、滚轮缩放、防穿地/高台 |
| `scripts/PlayerController.gd` | 玩家：相对相机 WASD 移动、跳跃/二段跳、鼠标左键普攻（随视角）、Shift 闪避（残影/高亮/无敌帧）、受击红闪/硬直/击退、100 HP |
| `scripts/DummyEnemy.gd` | 假人：慢速追踪、0.7s 前摇、受击闪白/硬直/击退、死亡清理 |
| `scripts/BossEnemy.gd` | 单 Boss 白盒：状态机、重砸/突进两招、前摇变色 + 地面白盒范围指示、受击闪白/硬直、死亡清理 |
| `scripts/HudController.gd` | HUD：玩家血条、Boss 血条、右上角目标、F 提示、对话框、Toast、键位角标、结束卡、死亡面板 |
| `scripts/WhiteboxExporter.gd` | UE 迁移只读预导出：F10 手动导出 `layout.json` 与可选 `whiteslice.glb`，不改变玩法与白盒变换 |

## 在 Godot 里创建 / 挂载 / 运行（5 步）

1. **打开工程**：Godot 4.8 → 导入/新建项目，目录选本目录（`VSlice-3D-1`），渲染器 Forward+。
2. **确认主场景**：项目 → 项目设置 → 应用 → 运行 → 主场景为 `res://scenes/vslice3d_main.tscn`。
3. **确认脚本挂载**：双击 `scenes/vslice3d_main.tscn`，选中根节点 `Main`，右侧脚本栏应为 `res://scripts/Main.gd`（工程已配好）。
4. **运行**：按 F5。
5. **操作**：`WASD` 移动 / `Space` 跳跃·二段跳 / **鼠标左键** 攻击 / `Shift` 闪避 / `F` 交互 / **鼠标直接移动**旋转视角（`Q`·`E` 备用）/ **滚轮**缩放 / `R` 重玩 / `Esc` 关闭对话·退出 / `H` 隐藏键位 / **`F10` 导出 UE 预导出快照**。

> 全部脚本用 `res://scripts/...` 相对工程路径 `preload`，不依赖绝对路径。

## VSlice-3D-1 单 Boss 白盒闭环

| 环节 | 实现 |
|---|---|
| 入口门禁 | 旧戏台界碑 `BOSS_POINT_POS = (7.6, 0, 4.6)`；进入 `REACH_STAGE` 后靠近 2.2m 显示「按 F 唤醒 3D Boss 白盒」；按 F 弹出确认短句（`Esc` 只关闭、不推进、不激活）；再按 F 才激活 |
| 休眠态 | Boss `DORMANT`：不追踪、不攻击、无伤害判定、`collision_layer/mask = 0`，不干扰玩家碰撞；地面范围指示隐藏 |
| 激活后 | 状态进入 `TRACK`，目标刷新为「击败 3D Boss 白盒」，Boss 血条出现（150 血），碰撞开启 |
| 攻击 A 重砸 | 前摇 **0.85s**；前摇期变橙高亮、抬臂，地面出现半径 **2.6m** 的半透明范围圆盘 + 亮边圆环，亮度随前摇进度增强；释放瞬间做半径 + 扇形判定，命中扣 25 血 |
| 攻击 B 突进 | 前摇 **0.5s**；前摇期变橙高亮，地面出现 **3.4m × 5.0m** 的前方路径白盒矩形；释放后沿玩家方向突进 5.0m / 0.34s，命中扣 20 血（每次突进只判定一次） |
| 地面指示清理 | 释放或进入后摇时立即隐藏地面指示；死亡、重玩/复位时隐藏并清空 `attack_range / attack_damage / attack_arc_cos` |
| 防连发 | 每次攻击后进入 **0.8s 后摇**，随后 **1.8s 攻击冷却**；受击硬直不打断 `WINDUP/RELEASE`（避免玩家无限压状态） |
| 受击 | 扣血 + 闪白 0.14s + 短硬直 `STUN` 0.26s + 击退；闪白只覆盖颜色，不打断前摇状态 |
| 死亡清理 | 状态 `DEAD`、碰撞全关、速度/击退/突进/计时器清空、攻击参数归零、地面范围指示隐藏、模型变暗，不再产生任何伤害 |
| 结束 | 击杀后 `FINISHED`：右上角「已完成：VSlice-3D-1」，隐藏 Boss 血条与顶部 Toast，显示结束卡（含要求五项已完成、下一步「多Boss/完整阶段暂未开放」、`按 R 重玩 · Esc 退出`） |
| 玩家失败 | 血量归零进入 `DEAD`，显示「试玩结束，按 R 重试」；隐藏结束卡与交互提示，不黑屏、不报错 |
| 重玩 | `R` 调用 `reload_current_scene()`：玩家血量、Boss 血量/位置/状态、界碑门禁、攻击/闪避计时、HUD 面板与目标文案全部复位 |

### Boss 白盒公开字段（供测试与后续表现层读取）

```gdscript
# scripts/BossEnemy.gd
enum State { DORMANT, IDLE, TRACK, WINDUP, RELEASE, RECOVERY, STUN, DEAD }
enum AttackType { NONE, SMASH, LUNGE }

signal boss_hp_changed(current_hp: int, max_hp: int)
signal boss_state_changed(state: int)
signal boss_attack_released(attack_type: int)
signal boss_hit_player(damage: int, knock_dir: Vector3)
signal boss_died()

var state: int                 # 当前状态
var attack_type: int           # 当前攻击类型
var is_windup: bool            # 前摇中
var windup_progress: float     # 前摇进度 0~1
var attack_range: float        # 本次攻击判定半径
var attack_arc_cos: float      # 本次攻击扇形半角余弦
var flash_timer: float         # 受击闪白
var stun_timer: float          # 受击硬直
var telegraph_root: Node3D     # 地面白盒范围指示根节点
var smash_indicator: MeshInstance3D  # 重砸范围圆盘
var smash_ring: MeshInstance3D       # 重砸范围圆环
var lunge_indicator: MeshInstance3D  # 突进路径矩形
```

## 可旋转 3D 相机

| 项目 | 实现 |
|---|---|
| 结构 | `CameraRig`（Node3D，跟随玩家）→ `Pivot`（Yaw/Pitch）→ `SpringArm3D`（防穿模）→ `Camera3D` |
| 水平旋转 | **鼠标直接移动**（灵敏度 0.28°/px），或 `Q` / `E` 键（100°/s） |
| 垂直旋转 | 鼠标上下移动（灵敏度 0.22°/px），俯仰钳制在向上 30°~向下 55° |
| 缩放 | 鼠标滚轮，距离 3.0m~6.5m，默认 4.8m |
| 默认俯角 | 12°，默认距离 4.8m，枢轴高度 1.45m，肩部偏移 0.72m |
| 移动方向 | WASD 相对当前相机水平朝向（`CameraRig.horizontal_forward/right`） |
| 防穿模 | SpringArm3D 只与「地面 + 高台」碰撞；边界墙 / NPC / 告示牌 / 假人 / Boss 不参与相机遮挡 |

## 流程顺序

1. 出生在 `(-8, 0, 4)`，目标「当前目标：靠近陈老栓，按 F 对话」。
2. 陈老栓 `(-5, 0, 4)` 附近按 F 两段短对话，结束后目标刷新为告示牌。
3. 告示牌 `(-9, 0, 2.8)` 按 F 看告示，再按 F 关闭并激活田埂假人。
4. 鼠标左键打退假人（每下 20 伤害，假人 60 血）。
5. 酒糟池 `(2, 0, 2)` 按 F 查看，解锁二段跳，目标上高台。
6. 跳跃/二段跳上高台 `(6, 0, -2)`（顶面 1.85m），触发环境文本，目标去界碑（不弹结束卡）。
7. 旧戏台界碑 `(7.6, 0, 4.6)` 按 F 弹确认短句（Esc 只关闭），再按 F 激活 Boss。
8. Boss 两种攻击：重砸（0.85s 前摇 + 地面 2.6m 范围圆盘/圆环，25 伤）与突进（0.5s 前摇 + 地面 3.4m×5m 路径矩形，5m/0.34s 突进，20 伤）；每次后摇 0.8s + 冷却 1.8s。
9. 鼠标左键打掉 Boss 150 血（8 下），进入 `FINISHED`，显示结束卡；玩家血量归零显示「试玩结束，按 R 重试」。

## 人工验收清单

**流程与门禁（VSlice-3D-0 不回退）**
- [ ] 出生不自动弹对话；未靠近可交互物时无 F 提示、按 F 无事件
- [ ] 陈老栓/告示牌/酒糟池均为「靠近显示 F 提示 → 按 F 触发」；陈老栓与告示牌交互半径不重叠
- [ ] 对话期间移动/攻击/闪避锁定，结束后解锁；对话中按 Esc 只关闭，不推进阶段
- [ ] 告示牌关闭前假人休眠；关闭后假人才追踪并带 0.7s 前摇
- [ ] 酒糟池交互有台词、池面微光/涟漪、提示「已解锁二段跳」
- [ ] 一段跳上不去高台，二段跳可自然上台；高台后不弹结束卡、不锁死
- [ ] H 隐藏/显示键位角标；非对话时 Esc 退出游戏；R 重玩彻底复位
- [ ] 键位提示中无 J/K 字样

**单 Boss 白盒（VSlice-3D-1）**
- [ ] 开局 Boss 完全休眠：不追踪、不攻击、无伤害判定、无碰撞阻挡、无地面指示
- [ ] 靠近界碑出现「按 F 唤醒 3D Boss 白盒」；按 F 弹确认短句；Esc 只关闭不激活；再按 F 才激活
- [ ] 激活前左键/Shift 不会伤害 Boss；激活后目标为「击败 3D Boss 白盒」，Boss 血条出现（150/150）
- [ ] 重砸有 0.85s 长前摇，前摇期 Boss 变橙高亮 + 地面出现半径 2.6m 圆盘/圆环，释放命中扣 25 血
- [ ] 突进有 0.5s 中前摇，前摇期变橙高亮 + 地面出现前方路径矩形；可被 Shift 无敌帧躲开；一次突进只扣一次血
- [ ] 每次攻击后进入后摇与冷却，不会无限连发；前摇/释放期受击不被打断
- [ ] 非前摇/释放期命中 Boss：闪白 + 短硬直 + 击退；左键可连续命中
- [ ] Boss 死亡：停止行动、碰撞与攻击参数清零、地面范围指示立即隐藏、无残留伤害
- [ ] 前摇中途击杀 Boss 也能正常清理地面指示并弹出结束卡
- [ ] 击杀后目标为「已完成：VSlice-3D-1」，Toast 隐藏，结束卡显示完整已完成项、下一步「多Boss/完整阶段暂未开放」与「按 R 重玩 · Esc 退出」
- [ ] 结束卡与底部键位提示、右上角目标不重叠，1280×720 内不溢出
- [ ] 玩家血量归零显示「试玩结束，按 R 重试」，不黑屏、不覆盖结束卡
- [ ] 按 R 重玩后：玩家满血、Boss 满血回到出生点重新休眠、目标复位、Boss 血条/结束卡/死亡面板隐藏、地面指示隐藏

**动作第三人称相机与输入**
- [ ] 默认近距背后/轻微越肩视角，不是俯视镜头
- [ ] 鼠标直接移动即可左右 360° 旋转、上下调俯仰，无需按右键；Q/E 可备用旋转
- [ ] 滚轮缩放限制在 3.0m~6.5m；俯仰限制在向上 30°~向下 55°
- [ ] WASD 相对当前相机朝向；只旋转镜头时玩家位置不变
- [ ] 角色朝向、攻击白盒、伤害判定始终同向并位于角色前方（远离相机侧）
- [ ] 鼠标左键普攻命中假人/Boss；Shift 闪避约 2.8m、有半透明高亮与残影、0.30s 无敌帧、0.78s 冷却
- [ ] 高台旁/场地边缘镜头不被墙顶死贴脸，不穿地

## 技术约束落实情况

| 约束 | 落实 |
|---|---|
| 仅用 Godot 4 节点 | `Node3D` / `CharacterBody3D` / `StaticBody3D` / `Area3D` / `Camera3D` / `SpringArm3D` / `MeshInstance3D` / `CollisionShape3D` / `CanvasLayer` |
| 无 Godot 3 节点 | 未使用 `Spatial` / `KinematicBody` / `KinematicBody2D` |
| 无外部素材 | 全部白盒几何体 + `StandardMaterial3D` 运行时生成；中文字体用 `SystemFont` 取系统字体，不引入 .ttf/.png/.wav/.glb |
| 最小场景 + 程序化搭建 | `.tscn` 仅一个挂 `Main.gd` 的 `Node3D`，世界在 `_ready()` 中构建 |
| 不挂旧 autoload | 无 autoload、无 `GameState` / `QuestManager` / `RuleManager` / `GhostManager` / `BattleManager` |
| 交互统一「靠近提示 → 按 F 才触发」 | 全部走 `_update_interact_prompt()` + `_try_world_interact()`；无 `body_entered` 自动弹框/自动开战 |
| 禁磁吸/瞬移/自动对准 | 二段跳只给一次向上冲量，纯抛物线；镜头不自动锁定 Boss |
| 参数集中常量 | 手感、Boss 招式、地面指示颜色/透明度/高度均在 `GameConfig.gd` |
| 鼠标唯一攻击 | `PlayerController._unhandled_input` 只认 `MOUSE_BUTTON_LEFT`；`Shift` 只认闪避；无 J/K |

## 关键手感参数

| 参数 | 值 | 说明 |
|---|---|---|
| `MOVE_SPEED` / `GRAVITY` | 5.5 m/s / 24 m/s² | 相对相机移动，略重手感 |
| `JUMP_VELOCITY` / `DOUBLE_JUMP_VELOCITY` | 7.2 / 10.2 | 一段跳约 1.14m，二段跳最高约 2.87m |
| `DODGE_SPEED` / `DODGE_DURATION` | 14 m/s / 0.20 s | Shift 闪避约 2.8m 位移 |
| `DODGE_INVULN` / `DODGE_COOLDOWN` | 0.30 s / 0.78 s | 无敌帧与冷却 |
| `ATTACK_RANGE` / `ATTACK_DAMAGE` / `ATTACK_COOLDOWN` | 1.95 m / 20 / 0.34 s | 鼠标左键普攻 |
| `BOSS_MAX_HP` / `BOSS_MOVE_SPEED` | 150 / 2.2 m/s | 单 Boss 白盒血量与移速 |
| `BOSS_TRIGGER_RANGE` | 6.5 m | 激活后玩家进入此距离 Boss 开始接近/出招 |
| `BOSS_SMASH_WINDUP` / `BOSS_SMASH_RANGE` / `BOSS_SMASH_DAMAGE` | 0.85 s / 2.6 m / 25 | 重砸前摇、范围圆盘半径与伤害 |
| `BOSS_LUNGE_WINDUP` / `BOSS_LUNGE_DISTANCE` / `BOSS_LUNGE_TIME` / `BOSS_LUNGE_RANGE` / `BOSS_LUNGE_DAMAGE` | 0.50 s / 5.0 m / 0.34 s / 1.7 m / 20 | 突进中前摇、路径矩形 3.4m×5.0m、命中半径与伤害 |
| `BOSS_RECOVERY_TIME` / `BOSS_ATTACK_COOLDOWN` | 0.80 s / 1.80 s | 后摇与攻击冷却 |
| `BOSS_STUN_TIME` / `BOSS_FLASH_TIME` / `BOSS_KNOCKBACK_SPEED` | 0.26 s / 0.14 s / 2.2 m/s | 受击硬直、闪白、击退 |
| `BOSS_TELEGRAPH_COLOR` / `ALPHA_MIN~MAX` | 橙色 / 0.16~0.36 | 地面范围指示颜色与随前摇进度透明度 |

## UE 迁移预导出（只读快照）

运行游戏时按 **`F10`** 手动触发，不在 `_ready()` 阻塞启动；实际输出路径打印到控制台。开发期也可在控制台/脚本中调用 `main.export_ue_snapshot()`（结果同时保存在 `main.last_export_result`）。

| 产物 | 优先路径 | 回退路径 | 内容 |
|---|---|---|---|
| `layout.json` | `res://export/layout.json` | `user://export/layout.json` | `meta`（meters / Godot Y-up / UTC 时间 / VSlice-3D-1）、`config`（全部手感与 Boss 参数、交互半径）、`entities`（全部白盒实体 id/type/position/rotation/size 或 radius、color、interact_radius、collision_layer、notes）、`flow`（阶段枚举与激活顺序）、`ue_notes`（Godot 米/Y-up → UE 厘米/Z-up 换算说明） |
| `whiteslice.glb` | `res://export/whiteslice.glb` | `user://export/whiteslice.glb` | 可见白盒网格的 glTF 2.0 binary 只读快照；导出失败只打印提示，不影响玩法；编辑器兜底方式：**场景 → 导出为 → glTF 2.0 (.glb)** |

导出只读，不修改任何白盒位置、尺寸、颜色、交互半径或核心状态。

## 验证记录

在 Godot 4.8（`4.8.stable.official.6b1d9928d`）下实际运行：

- **headless 自动化测试合计 354 项通过，0 失败**：
  - 流程回归 `flow_test.gd`：80 项
  - 相机专项 `cam_test.gd`：36 项
  - 攻击专项 `attack_test.gd`：34 项
  - 闪避专项 `dodge_test.gd`：23 项
  - Boss 专项 `boss_test.gd`：82 项（含地面范围指示显示/尺寸/释放与死亡清理、前摇中击杀 Boss、R 重玩复位）
  - 导出专项 `export_test.gd`：99 项（F10 触发、layout.json 字段完整可解析、GLB 容错、只读不改动白盒、回退路径与失败提示）
- **真窗口探针合计 57 项通过，0 失败，1280×720，Vulkan Forward+**：历史玩法探针 35 项（鼠标默认捕获、鼠标移动旋转与俯仰、滚轮缩放、界碑 F 提示与二段式门禁、重砸圆盘/圆环与突进路径矩形可见、左键命中 Boss、Shift 闪避、结束卡布局不重叠、独立一局死亡面板、R 重载彻底复位）；本轮 `ui_check.gd` 9 项（HUD/结束卡不重叠）；本轮 F10 预导出专项 13 项（真实窗口按 F10 导出 `layout.json` + `whiteslice.glb`、字段可解析、GLB 无 UI/相机节点、对话中 F10 只读不改状态、对话中 Esc 只关闭不退出）；并保存 1280×720 截图目检通过。

> headless 与自动探针只覆盖逻辑、输入链路与布局；最终手感仍需按上方人工验收清单实机走一遍。