extends RefCounted

const MOVE_SPEED: float = 5.5
const GRAVITY: float = 24.0
const JUMP_VELOCITY: float = 7.2
const DOUBLE_JUMP_VELOCITY: float = 10.2
const PLAYER_MAX_HP: int = 100
const PLAYER_HIT_STUN: float = 0.22
const PLAYER_HIT_FLASH: float = 0.16
const PLAYER_INVULN_ON_HIT: float = 0.35

const DODGE_SPEED: float = 14.0
const DODGE_DURATION: float = 0.16
const DODGE_COOLDOWN: float = 0.75
const DODGE_INVULN: float = 0.24

const ATTACK_COOLDOWN: float = 0.34
const ATTACK_RANGE: float = 1.95
const ATTACK_HALF_ANGLE_COS: float = 0.25
const ATTACK_DAMAGE: int = 20
const ATTACK_VISUAL_TIME: float = 0.12

const DUMMY_MAX_HP: int = 60
const DUMMY_MOVE_SPEED: float = 1.25
const DUMMY_WINDUP_TIME: float = 0.70
const DUMMY_ATTACK_RANGE: float = 1.9
const DUMMY_ATTACK_DAMAGE: int = 20
const DUMMY_ATTACK_COOLDOWN: float = 1.25
const DUMMY_STUN_TIME: float = 0.26
const DUMMY_FLASH_TIME: float = 0.12
const DUMMY_KNOCKBACK_SPEED: float = 5.0

const INTERACT_RADIUS_NPC: float = 1.8
const INTERACT_RADIUS_SIGN: float = 1.8
const INTERACT_RADIUS_POOL: float = 2.3

const GROUND_SIZE_X: float = 24.0
const GROUND_SIZE_Z: float = 16.0
const BOUNDARY_X: float = 11.2
const BOUNDARY_Z: float = 7.2
const SPAWN_POS: Vector3 = Vector3(-8.0, 0.0, 4.0)
const SIGN_POS: Vector3 = Vector3(-9.0, 0.0, 2.8)
const NPC_POS: Vector3 = Vector3(-5.0, 0.0, 4.0)
const POOL_POS: Vector3 = Vector3(2.0, 0.0, 2.0)
const DUMMY_POS: Vector3 = Vector3(-1.0, 0.0, -2.0)
const PLATFORM_POS: Vector3 = Vector3(6.0, 0.0, -2.0)
const PLATFORM_SIZE: Vector3 = Vector3(3.6, 1.85, 3.6)
const PLATFORM_TOP_Y: float = 1.85
const PLATFORM_EDGE_TOLERANCE: float = 0.18

const CAM_DISTANCE_DEFAULT: float = 9.5
const CAM_DISTANCE_MIN: float = 6.0
const CAM_DISTANCE_MAX: float = 14.0
const CAM_PITCH_DEFAULT_DEG: float = 35.0
const CAM_PITCH_MIN_DEG: float = 15.0
const CAM_PITCH_MAX_DEG: float = 65.0
const CAM_ROT_SENSITIVITY: float = 0.35
const CAM_PITCH_SENSITIVITY: float = 0.22
const CAM_KEY_ROT_SPEED: float = 120.0
const CAM_ZOOM_STEP: float = 0.8
const CAM_FOLLOW_LAG: float = 14.0
const CAM_SPRING_MARGIN: float = 0.35
const CAM_HEIGHT_OFFSET: float = 1.0

const LAYER_WORLD: int = 1
const LAYER_PLAYER: int = 2
const LAYER_CAM_BLOCK: int = 4
const CAM_COLLISION_MASK: int = LAYER_CAM_BLOCK
const CAM_BLOCK_LAYER: int = LAYER_WORLD | LAYER_CAM_BLOCK

const GOAL_TALK_CHEN: String = "当前目标：靠近陈老栓，按 F 对话"
const GOAL_READ_SIGN: String = "当前目标：去村口告示牌看看"
const GOAL_FIGHT_DUMMY: String = "当前目标：打退田埂假人"
const GOAL_GO_POOL: String = "当前目标：去酒糟池边看看"
const GOAL_PLATFORM: String = "当前目标：解锁二段跳，上旁边高台"
const SIGN_TEXT: String = "R1-01：白天别信活人，晚上别信假人。"
const KEYS_TEXT: String = "WASD 移动 | Space 跳跃/二段跳 | J 攻击 | K 闪避 | F 交互 | Q/E 或右键拖动旋转镜头 | 滚轮缩放 | R 重玩 | Esc 暂停/退出 | H 隐藏键位"
const END_CARD_TEXT: String = "VSlice-3D-0 结束\n\n已完成：3D移动与可旋转相机 / 按F交互 / 告示 / 假人战斗 / 酒糟池反馈 / 二段跳上高台\n下一步：3D Boss白盒暂未开放\n\n按 R 重玩 · Esc 退出"
const DEATH_TEXT: String = "试玩结束，按 R 重试"

const CHEN_LINE_1: String = "菸劇，托你帮我找找阿寿。"
const CHEN_LINE_2: String = "顺道看看旁边告示牌，天黑别在外头晃。"
const POOL_LINE: String = "酒糟味冲得很……这池子底下怕是不太平。"
const PLATFORM_LINE: String = "高台风声渐起，酒糟味却淡了。"
