extends RefCounted

# ============================================================
# VSlice-3D-2 双 Boss 顺序白盒 —— 唯一参数出处
# 继承 VSlice-3D-1 已验收操控参数；新增 Boss A / Boss B 与转场参数
# ============================================================

# --- 玩家基础 / 继承操控 ---
const MOVE_SPEED: float = 5.5
const GRAVITY: float = 24.0
const JUMP_VELOCITY: float = 7.2
const DOUBLE_JUMP_VELOCITY: float = 10.2
const PLAYER_MAX_HP: int = 100
const PLAYER_HIT_STUN: float = 0.22
const PLAYER_HIT_FLASH: float = 0.16
const PLAYER_INVULN_ON_HIT: float = 0.35

const DODGE_SPEED: float = 14.0
const DODGE_DURATION: float = 0.20
const DODGE_COOLDOWN: float = 0.78
const DODGE_INVULN: float = 0.30

const ATTACK_COOLDOWN: float = 0.34
const ATTACK_RANGE: float = 1.95
const ATTACK_HALF_ANGLE_COS: float = 0.25
const ATTACK_DAMAGE: int = 20
const ATTACK_VISUAL_TIME: float = 0.12

# --- 场地 24m×16m 灰/深青灰白盒 ---
const GROUND_SIZE_X: float = 24.0
const GROUND_SIZE_Z: float = 16.0
const BOUNDARY_X: float = 11.2
const BOUNDARY_Z: float = 7.2
const PLAYER_SPAWN_POS: Vector3 = Vector3(5.2, 0.0, 2.7)
const ENTRY_CAM_YAW_DEG: float = -90.0
const BOSS_POINT_POS: Vector3 = Vector3(7.6, 0.0, 4.6)
const BOSS_A_SPAWN_POS: Vector3 = Vector3(7.6, 0.0, 0.6)
const BOSS_B_SPAWN_POS: Vector3 = Vector3(1.6, 0.0, -4.2)
const INTERACT_RADIUS_BOSS_POINT: float = 2.2

# --- Boss A：重砸/横扫型（血量 120，长前摇 0.85s）---
const BOSS_A_MAX_HP: int = 120
const BOSS_A_MOVE_SPEED: float = 2.0
const BOSS_A_TRIGGER_RANGE: float = 6.5
const BOSS_A_ATTACK_COOLDOWN: float = 1.6
const BOSS_A_STUN_TIME: float = 0.26
const BOSS_A_FLASH_TIME: float = 0.14
const BOSS_A_KNOCKBACK_SPEED: float = 2.0
const BOSS_A_SMASH_WINDUP: float = 0.85
const BOSS_A_SMASH_RANGE: float = 2.6
const BOSS_A_SMASH_DAMAGE: int = 25
const BOSS_A_SMASH_ARC_COS: float = -0.2
const BOSS_A_RECOVERY_TIME: float = 0.9
const BOSS_A_RADIUS: float = 0.62
const BOSS_A_HEIGHT: float = 2.2
const BOSS_A_TELEGRAPH_COLOR: Color = Color(1.0, 0.40, 0.12)
const BOSS_A_NORMAL_COLOR: Color = Color(0.36, 0.17, 0.18)
const BOSS_A_DORMANT_COLOR: Color = Color(0.15, 0.10, 0.11)
const BOSS_A_RECOVERY_COLOR: Color = Color(0.24, 0.12, 0.13)
const BOSS_A_ARM_COLOR: Color = Color(0.48, 0.36, 0.30)
const BOSS_A_DORMANT_ARM_COLOR: Color = Color(0.22, 0.17, 0.16)
const BOSS_A_RECOVERY_ARM_COLOR: Color = Color(0.30, 0.23, 0.21)

# --- Boss B：突进/连击型（血量 150，中前摇 + 后摇，不无限连发）---
const BOSS_B_MAX_HP: int = 150
const BOSS_B_MOVE_SPEED: float = 2.6
const BOSS_B_TRIGGER_RANGE: float = 8.0
const BOSS_B_STAND_RANGE: float = 2.0
const BOSS_B_ATTACK_COOLDOWN: float = 1.5
const BOSS_B_STUN_TIME: float = 0.22
const BOSS_B_FLASH_TIME: float = 0.12
const BOSS_B_KNOCKBACK_SPEED: float = 1.8
const BOSS_B_LUNGE_WINDUP: float = 0.55
const BOSS_B_LUNGE_DISTANCE: float = 5.0
const BOSS_B_LUNGE_TIME: float = 0.34
const BOSS_B_LUNGE_RANGE: float = 1.7
const BOSS_B_LUNGE_DAMAGE: int = 20
const BOSS_B_LUNGE_ARC_COS: float = 0.1
const BOSS_B_COMBO_WINDUP: float = 0.45
const BOSS_B_COMBO_RANGE: float = 2.4
const BOSS_B_COMBO_DAMAGE: int = 15
const BOSS_B_COMBO_ARC_COS: float = 0.0
const BOSS_B_RECOVERY_TIME: float = 0.9
const BOSS_B_RADIUS: float = 0.48
const BOSS_B_HEIGHT: float = 1.9
const BOSS_B_TELEGRAPH_COLOR: Color = Color(1.0, 0.68, 0.14)
const BOSS_B_NORMAL_COLOR: Color = Color(0.18, 0.34, 0.42)
const BOSS_B_DORMANT_COLOR: Color = Color(0.10, 0.14, 0.17)
const BOSS_B_RECOVERY_COLOR: Color = Color(0.12, 0.22, 0.28)
const BOSS_B_ARM_COLOR: Color = Color(0.34, 0.50, 0.58)
const BOSS_B_DORMANT_ARM_COLOR: Color = Color(0.14, 0.19, 0.22)
const BOSS_B_RECOVERY_ARM_COLOR: Color = Color(0.20, 0.30, 0.36)

# --- 共享地面范围指示参数 ---
const BOSS_TELEGRAPH_RING_WIDTH: float = 0.14
const BOSS_TELEGRAPH_ALPHA_MIN: float = 0.16
const BOSS_TELEGRAPH_ALPHA_MAX: float = 0.36
const BOSS_TELEGRAPH_DISC_Y: float = 0.03
const BOSS_TELEGRAPH_RING_Y: float = 0.05
const BOSS_TELEGRAPH_LANE_Y: float = 0.03

# --- Boss A 死亡到 Boss B 激活的白盒转场停顿（不黑屏）---
const BOSS_TRANSITION_PAUSE: float = 1.2

# --- 相机（与 VSlice-3D-1 一致）---
const CAM_DISTANCE_DEFAULT: float = 4.8
const CAM_DISTANCE_MIN: float = 3.0
const CAM_DISTANCE_MAX: float = 6.5
const CAM_PITCH_DEFAULT_DEG: float = 12.0
const CAM_PITCH_MIN_DEG: float = -30.0
const CAM_PITCH_MAX_DEG: float = 55.0
const CAM_ROT_SENSITIVITY: float = 0.28
const CAM_PITCH_SENSITIVITY: float = 0.22
const CAM_KEY_ROT_SPEED: float = 100.0
const CAM_ZOOM_STEP: float = 0.55
const CAM_ZOOM_SMOOTH: float = 12.0
const CAM_FOLLOW_LAG: float = 16.0
const CAM_SPRING_MARGIN: float = 0.45
const CAM_HEIGHT_OFFSET: float = 1.45
const CAM_SHOULDER_OFFSET: float = 0.72
const CAM_AIM_CONVERGE: float = 0.25
const CAM_FOV: float = 62.0
const CAM_LOOK_AHEAD: float = 1.1
const CAM_IDLE_FACE_SPEED: float = 6.0

# --- 碰撞层（与 VSlice-3D-1 一致）---
const LAYER_WORLD: int = 1
const LAYER_PLAYER: int = 2
const LAYER_CAM_BLOCK: int = 4
const CAM_COLLISION_MASK: int = LAYER_CAM_BLOCK
const CAM_BLOCK_LAYER: int = LAYER_WORLD | LAYER_CAM_BLOCK

# --- 流程与 UI 文本 ---
const GOAL_START: String = "靠近旧戏台，按 F 开始"
const GOAL_FIGHT_BOSS_A: String = "当前目标：击败双Boss白盒 1/2"
const GOAL_FIGHT_BOSS_B: String = "当前目标：击败双Boss白盒 2/2"
const GOAL_FINISHED: String = "已完成：VSlice-3D-2"
const BOSS_POINT_PROMPT: String = "按 F 开始双Boss白盒"
const BOSS_POINT_LINE: String = "鼓声一起，灯后的影就醒了。"
const BOSS_A_ACTIVATE_LINE: String = "第一阵：重影醒了。"
const TRANSITION_TEXT: String = "阶段转换：第二阵即将开始"
const BOSS_B_ACTIVATE_LINE: String = "第二阵：突进者上场。"
const KEYS_TEXT: String = "WASD 移动 | Space 跳跃/二段跳 | 鼠标左键 攻击 | Shift 闪避 | F 交互 | 鼠标移动旋转视角 | 滚轮缩放 | R 重玩 | Esc 暂停/退出 | H 隐藏键位"
const END_CARD_TEXT: String = "VSlice-3D-2 结束\n\n已完成：第三人称可旋转视角 / 鼠标左键随视角攻击 / Shift闪避无敌帧 / 双Boss前摇与受击 / 阶段转换与击杀闭环\n下一步：完整章节玩法暂未开放\n\n按 R 重玩 · Esc 退出"
const DEATH_TEXT: String = "试玩结束，按 R 重试"