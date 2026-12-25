# VSlice-3D-2 · 双 Boss 顺序 / 阶段转换最小白盒闭环

《醺》3D 白盒微验证 · Godot 4.8 · GDScript · Windows PC · 纯程序化白盒（无外部素材、无 Godot3 节点、无旧 autoload）。

范围：旧戏台界碑 F 门禁 → Boss A（重砸，HP 120）→ 1.2s 白盒转场（不黑屏）→ Boss B（突进 + 连击横扫，HP 150）→ 结束卡 / 死亡提示 / R 彻底重置。继承已验收的第三人称可旋转相机、鼠标左键随视角攻击、Shift 闪避无敌帧、Space 跳跃/二段跳、禁 J/K、禁止 `body_entered` 自动开战。已固化只读 UE 导出与项目根 `MEMORY.md`。

## 一、文件列表与职责

### 工程核心（完整可复制 GDScript 在 `scripts/`）

| 文件 | 职责 |
| --- | --- |
| `project.godot` | 工程名 `VSlice-3D-2`，主场景 `res://scenes/vslice3d_dual_boss.tscn`，1280×720，Forward Plus，无 autoload |
| `scenes/vslice3d_dual_boss.tscn` | 唯一入口场景，根节点 `VSlice3D2DualBoss` 挂 `scripts/Main.gd` |
| `scripts/GameConfig.gd` | 玩家/相机/闪避/攻击常量 + 场地 24m×16m + 入口/出生点 + Boss A/B 全部前摇/范围/伤害/后摇/冷却 + 转场 1.2s + 全部 UI 文案 |
| `scripts/Main.gd` | 流程状态机（`REACH_STAGE / FIGHT_A / TRANSITION / FIGHT_B / FINISHED / DEAD`）、界碑 F 确认门禁、双 Boss 顺序激活、1.2s 转场、结束卡/死亡提示、R 重载、F10 导出、F/Esc/H/R、只读命中判定；Hy 流程信号与查询接口 |
| `scripts/BossEnemy.gd` | 单脚本参数化 Boss（`BossKind.A / B`）；`State { DORMANT, TRACK, WINDUP, RELEASE, RECOVERY, STUN, DEAD }`、`AttackType { NONE, SMASH, LUNGE, COMBO_SWEEP }`；前摇范围圆盘/圆环/突进矩形、受击闪白/短硬直/击退、死亡倒地与判定清理；暴露 Hy 状态/前摇/范围/血条/信号 |
| `scripts/PlayerController.gd` | 继承 3D-1 玩家操控与表现；`PLAYER_SPAWN_POS` 出生点；左键唯一攻击（随相机）、Shift 闪避无敌帧、Space 跳跃/二段跳、WASD 相对相机移动 |
| `scripts/CameraRig.gd` | 与 3D-1 相同的第三人称可旋转相机：鼠标直接旋转、滚轮缩放、Q/E 备用、SpringArm 防穿模、边界墙不顶镜头、过肩偏移 |
| `scripts/HudController.gd` | 1280×720 HUD：HP、右上目标、Boss 血条（`Boss A  120 / 120` / `Boss B  150 / 150`）、顶部 Toast（支持队列与时长）、界碑 F 提示、确认短句、结束卡、死亡面板；结束卡/死亡时清空 Toast；Boss 血条上移至 y=60..88 避免与 Toast 在 1280×720 重叠 |
| `scripts/WhiteboxExporter.gd` | 只读 UE 预导出：`export_all / export_layout / export_glb / build_layout`；写 `res://export/layout.json` 与 `whiteslice.glb`，失败回退 `user://export/`，再失败只提示不崩溃 |
| `export/layout.json` | 当前实窗 F10 导出快照（10 个实体、6 个流程阶段、ue_notes） |
| `export/whiteslice.glb` | 可选白盒视觉快照（glTF 2.0 binary，魔数/版本/长度校验通过） |
| `README.md` | 本文件：运行步骤、Hy 接口、验收清单与验证记录 |

### 回归与验收脚本（项目工作目录，不进仓库 `3d/` 镜像）

| 文件 | 职责 / 结果 |
| --- | --- |
| `dual_boss_test.gd` | 门禁休眠、F/Esc/F 确认、Boss A/B 招式前摇范围受击、Shift 无敌帧、1.2s 转场、结束卡/死亡、清理与不连发（103/103） |
| `reset_test.gd` | 6 次真实 R 重载：对话中/战斗中/转场中/FIGHT_B/结束卡/死亡，核对双 Boss/玩家/转场计时/UI 全部复位（83/83） |
| `attack_test.gd` | 左键唯一攻击、J/K 失效、右键不攻击、冷却、相机随动方向、过肩、白盒指示在前、背后不判定（35/35） |
| `controls_test.gd` | 参数、WASD 相对相机、Space 一段跳/二段跳自然抛物线、H 键位、鼠标捕获（27/27） |
| `cam_test.gd` | 相机结构、鼠标直接旋转、Q/E、Pitch/缩放钳制、WASD、防穿地、边界不顶镜头、失焦恢复（36/36） |
| `dodge_test.gd` | Shift 闪避位移、冷却、无敌帧、锁定/硬直不可闪避、视觉反馈、WASD 方向（23/23） |
| `export_test.gd` | F10 触发与只读性、layout 全字段、GLB 校验、回退与双失败容错、导出不改游戏状态（105/105） |
| `ui_check.gd` | 真窗口 1280×720：鼠标捕获、实窗 F10、9 个状态 HUD 不越界/不截断/不重叠（61/61） |

## 二、Godot 4.8 运行 5 步 + 导出触发

1. 用 Godot 4.8 打开工程：`D:\文档\游戏文件\第一章3D化\VSlice-3D-2\project.godot`（或命令行 `Godot_v4.8-stable_win64.exe --path "D:\文档\游戏文件\第一章3D化\VSlice-3D-2"`）。
2. 确认主场景为 `res://scenes/vslice3d_dual_boss.tscn`，运行（F5/F6）；窗口 1280×720，鼠标自动捕获，玩家在入口，右上目标「靠近旧戏台，按 F 开始」，两只 Boss 均为休眠暗色且无碰撞/伤害。
3. 用 WASD 靠近旧戏台界碑（红褐盖板）→ 出现「按 F 开始双Boss白盒」→ 按 F 只打开确认短句（Esc 只关闭不推进）→ 再按 F 激活 Boss A，目标变「当前目标：击败双Boss白盒 1/2」。
4. 鼠标左键攻击（方向跟随相机）、Shift 闪避、Space 二段跳；Boss A 血量 120，前摇 0.85s 重砸（范围 2.6m、伤害 25）；击杀后目标变 2/2，顶部 Toast「阶段转换：第二阵即将开始」持续 1.2s 不黑屏，随后激活 Boss B（HP 150，突进 0.55s 前摇/5m/20 伤 + 连击横扫 0.45s 前摇/2.4m/15 伤，后摇 0.9s + 冷却 1.5s）。全杀后弹出结束卡，Toast 与 Boss 血条隐藏；按 R 重玩，Esc 退出。
5. 任意时刻按 **F10** 触发只读 UE 导出，控制台打印实际路径：主路径 `res://export/layout.json` 与 `res://export/whiteslice.glb`（本机实际 `D:\文档\游戏文件\第一章3D化\VSlice-3D-2\export\layout.json`、`whiteslice.glb`）；主路径不可写时自动回退 `user://export/`（`C:\Users\TDavid\AppData\Roaming\Godot\app_userdata\VSlice-3D-2\export\`）；两条路径都失败或 GLB 失败只打印提示，不崩溃、不改变游戏状态。

### Headless 回归命令

```powershell
$console = 'D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe'
$work = 'D:\文档\游戏文件\第一章3D化\VSlice-3D-2'
foreach ($t in 'controls_test','cam_test','dodge_test','attack_test','dual_boss_test','reset_test','export_test') {
    & $console --headless --path $work --quit-after 4800 --script "res://$t.gd"
}
```

真窗口 UI 检查：

```powershell
Start-Process -FilePath $console -ArgumentList @('--path', $work, '--resolution', '1280x720', '--script', 'res://ui_check.gd') -Wait
```

## 三、双 Boss 参数（GameConfig）

| 项 | Boss A（重砸型） | Boss B（突进/连击型） |
| --- | --- | --- |
| 血量 | 120 | 150 |
| 体色（休眠/正常/前摇） | 暗紫褐 / 红褐 / 亮橙 | 暗青灰 / 深青蓝 / 暖黄 |
| 前摇 | SMASH 0.85s | LUNGE 0.55s → COMBO_SWEEP 0.45s |
| 判定 | 2.6m 地面圆盘+圆环、正面大扇形 `arc_cos=-0.2`、25 伤 | 突进 5m/0.34s、命中 1.7m、20 伤；接 2.4m 圆盘/圆环、15 伤 |
| 后摇 / 冷却 | 0.9s / 1.6s | 0.9s / 1.5s |
| 受击 | 闪白 0.14s、短硬直 0.26s、击退 2.0 | 闪白 0.12s、短硬直 0.22s、击退 1.8 |
| 激活条件 | `REACH_STAGE` 界碑二次 F 确认 | Boss A 死亡后 1.2s 转场结束 |

Boss B 一轮只释放突进 + 连击横扫 2 次；WINDUP/RELEASE 期不被打断，后摇结束才进入冷却；Shift 闪避无敌帧 0.30s 可规避 A 重砸与 B 突进。玩家 HP 100、普攻 20、攻击距离 1.95m、正面 `arc_cos=0.25`。

## 四、Hy 表现层接口（只读，不写死复杂视觉）

- `BossEnemy.gd`：
  - 枚举：`BossKind { A, B }`、`State { DORMANT, TRACK, WINDUP, RELEASE, RECOVERY, STUN, DEAD }`、`AttackType { NONE, SMASH, LUNGE, COMBO_SWEEP }`。
  - 信号：`boss_activated(kind)`、`boss_hp_changed(kind, current, max)`、`boss_state_changed(kind, new_state)`、`boss_windup_started(kind, next_attack, windup, reach)`、`boss_attack_released(kind, released_attack)`、`boss_hit_player(kind, damage, knock_dir)`、`boss_died(kind)`。
  - 公开字段：`boss_kind / boss_id / display_name / hp / max_hp / state / attack_type / activated / dead / is_windup / windup_total / windup_left / windup_progress / attack_range / attack_arc_cos / attack_damage / recovery_timer / attack_cd_timer / stun_timer / flash_timer / telegraph_root / smash_indicator / smash_ring / lunge_indicator / body_mat / arm_mat / telegraph_color / windup_color / flash_color`。
  - 方法：`setup(kind)`、`activate(player)`、`reset_state()`、`take_damage(amount, knock_dir)`、`get_hp_ratio()`、`get_state_name()`。
- `Main.gd`：
  - 阶段：`phase`、`get_phase_name()`、`get_active_boss()`、`get_transition_progress()`。
  - 信号：`phase_changed(new_phase)`、`transition_started(pause_seconds)`、`transition_finished()`。
  - 字段：`transition_timer / transition_total / dialogue_open / dialogue_source / boss_a / boss_b / player / camera_rig / hud / gate_body / last_export_result`。
- `HudController.gd`：`set_boss_hp(boss_label, current_hp, max_hp)`、`show_toast(text, duration)`、`hide_toast()`、`show_end_card()`、`show_death()` 等。

## 五、UE 只读导出约定

- `meta`：`unit/units = meters`、`coordinate_system = Godot Y-up, right-handed (-Z forward, +X right)`、`rotation_unit = degrees`、`version = VSlice-3D-2`、`flow_type = dual_boss_sequential`、`scene = res://scenes/vslice3d_dual_boss.tscn`、`read_only_snapshot = true`。
- `config`：继承玩家/相机/闪避/攻击参数 + Boss A/B 全参数 + `boss_transition_pause=1.2` + 分组 `dodge / attack / camera / boss_a / boss_b / transition / interact_radius`。
- `entities`（10）：`ground_apron`、`ground`、`wall_west / east / north / south`、`boss_point`（界碑交互点，`interact_radius=2.2`、`activates=boss_a_heavy`）、`boss_a_heavy`、`boss_b_lunge`、`player`；均含位置/旋转/尺寸或半径/颜色/交互半径/`collision_layer`/`notes`，Boss 另含 `dormant=true`、`collision_layer_active=1`、血量与前摇字段。
- `flow`：6 阶段枚举与目标文本、6 步 `activation_order`、门禁（`auto_trigger=false`、`boss_dormant_until_f=true`、`dialogue_esc`、`transition` 不黑屏）、A/B 招式参数、UI 文案、R 重置说明。
- `ue_notes`：米→厘米 `×100`；Y-up 右手系→Z-up 左手系映射 `UE(X,Y,Z)=(Godot_X*100, Godot_Z*100, Godot_Y*100)` 并按导入器规范翻转一次；GLB 兜底与 `layout.json` 手动重建说明。

## 六、验收清单与验证结果

| 验收项 | 结果 | 证据 |
| --- | --- | --- |
| 开局双 Boss 完全休眠、无伤害/碰撞/范围指示；靠近界碑不自动弹框/开战 | 通过 | `dual_boss_test` 第 1 段 |
| 界碑 F 提示 → 第一次 F 只开确认短句 → Esc 只关闭不推进 → 再 F 激活 Boss A | 通过 | `dual_boss_test` 第 2 段 |
| Boss A HP 120、0.85s 前摇、2.6m 圆盘/正面大扇形、25 伤、受击闪白/短硬直、不无限连发 | 通过 | `dual_boss_test` 第 3 段（4s 出招 1 次） |
| Boss A 死亡清理判定/碰撞/指示 → `TRANSITION` 1.2s 白盒 Toast 不黑屏 → 自动激活 Boss B；转场中 B 仍休眠无伤 | 通过 | `dual_boss_test` 第 4 段（实测约 1.2s） |
| Boss B HP 150、突进 0.55s/5m/1.7m/20 伤 → 连击横扫 0.45s/2.4m/15 伤、后摇 0.9s+冷却 1.5s、4s 内仅一轮 2 次 | 通过 | `dual_boss_test` 第 5 段 |
| Shift 闪避无敌帧可规避 A 重砸与 B 突进 | 通过 | `dual_boss_test` + `dodge_test`（无敌 0.30s） |
| Boss B 死亡清理 → `FINISHED`、结束卡文案完整、Toast 隐藏、无残留伤害 | 通过 | `dual_boss_test` 第 6 段 + `ui_check` 08 |
| 玩家死亡显示「试玩结束，按 R 重试」，不黑屏/不叠卡 | 通过 | `dual_boss_test` 第 7 段 + `ui_check` 09 |
| R 真实重载彻底重置双 Boss 血量/状态/位置/转场计时/玩家血量/UI 锁定（对话/战斗/转场/FIGHT_B/结束/死亡 6 场景） | 通过 | `reset_test` 83/83 |
| 鼠标左键唯一攻击、J/K 彻底失效、右键不攻击、冷却有效 | 通过 | `attack_test` 35/35 |
| 攻击方向/角色朝向/白盒指示/伤害判定同向且在角色前方，背后不判定 | 通过 | `attack_test` + `controls_test` |
| 第三人称可旋转相机：鼠标直接旋转、滚轮缩放、Q/E、SpringArm 防穿模、边界墙不顶镜头、过肩 | 通过 | `cam_test` 36/36 + `ui_check` 鼠标捕获 |
| WASD 相对相机、Space 一段跳/二段跳自然抛物线、H 隐藏键位、键位文案无 J/K | 通过 | `controls_test` 27/27 |
| 1280×720 真窗口全状态 HUD 不越界/不截断/不重叠（含结束卡隐藏 Toast） | 通过 | `ui_check` 61/61 + 截图 9 张 |
| F10 只读导出 `layout.json`（10 实体、6 阶段、ue_notes ×100/Y-up→Z-up）+ `whiteslice.glb`；失败回退与容错；启动不自动导出 | 通过 | `export_test` 105/105 + 实窗 F10 |
| 继承能力不回退（相机/左键攻击/Shift 无敌/二段跳/F 门禁/禁 J/K） | 通过 | 7 份 headless 共 412 项全过，真窗口 61 项全过，stderr 均为空 |
| 未动核心确认 | 已确认 | `VSlice-3D-0`、`VSlice-3D-1` 原目录未改；未引入 Godot3 节点、旧 autoload、外部素材、磁吸/瞬移/锁敌、Boss 三阶段或范围外系统 |

人工试玩提示：自动测试不替代真人 2～3 分钟实机试玩；建议重点体感 A 重砸前摇与 Shift 时机、B 突进接横扫的后摇空隙、转场 1.2s 节奏，以及 R 重玩后的初始画面。

## 七、验证记录（2026-12-25）

- Headless：`controls_test` 27/27、`cam_test` 36/36、`dodge_test` 23/23、`attack_test` 35/35、`dual_boss_test` 103/103、`reset_test` 83/83、`export_test` 105/105，合计 **412 项，0 失败**，各脚本退出码 0，stderr 0 字节。
- 真窗口（1280×720）：`ui_check` **61/61**，退出码 0，stderr 0 字节；窗口与视口均为 1280×720；启动 `MOUSE_MODE_CAPTURED`；实窗 F10 导出成功。
- 实窗探针截图：`%TEMP%\vslice3d2_probe\01_start.png` ～ `09_death.png`。
- 导出产物：`export/layout.json`（18071 bytes，10 实体）、`export/whiteslice.glb`（178376 bytes）。
- 停工边界：本切片验收完成即停工，未扩展 Boss 三阶段、完整章节、行当/复苏/报应/探索度/选角/四语/存档/开放大世界。