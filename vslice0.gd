## VSlice-9 救援切片总控：在 VSlice-8 独立预演场 arena_b1 内为千面假人加入 66% 二阶段定则最小闭环（献脸小假人、贴假脸反转与挣脱、定则扫击、V9 结算）；不扩全量系统
## 叙事顺序：老槐树出生 → 陈老栓 → 告示 → 田埂假人 → 酒糟池 → 陈老栓 → 天黑响铃 → 祠堂门口/屋檐 → 祠堂内三线索 → 回酒糟池打捞糟魂酿 → 二段跳上高台 → 封坛台按 F 进入独立预演场 → 千面假人一阶段/二阶段定则 → VSlice-9 结束
## 只有本文件知道各模块在哪里；player.gd / dummy.gd / mask_dummy.gd / boss_mask.gd / ui_simple.gd 互不引用。
extends Node2D

const FONT_NAMES := ["Microsoft YaHei", "微软雅黑", "SimHei", "PingFang SC", "Noto Sans CJK SC", "WenQuanYi Zen Hei"]

# —— 世界与布局（世界 1920×1080，视口 1280×720）——
const WORLD_SIZE := Vector2(1920.0, 1080.0)
const TREE_POS := Vector2(350.0, 796.0)
# 陈老栓在出生点/老槐树旁；告示牌在村口路边；两点中心距约 172px
const CHEN_POS := Vector2(460.0, 770.0)
const NOTICE_POS := Vector2(630.0, 742.0)
# 两个交互半径各 82px（和 164px），小于中心距，区域不重叠
const CHEN_INTERACT_RADIUS := 82.0
const NOTICE_INTERACT_RADIUS := 82.0
const POOL_CENTER := Vector2(1480.0, 760.0)
const POOL_RADII := Vector2(190.0, 112.0)
const POOL_TRIGGER_SCALE := 0.95
const POOL_JAR_POS := Vector2(1586.0, 704.0)
# VSlice-6.3 高台：池东侧；高 118px，一段跳最高约 73px 上不去；二段跳在最高点附近再按，最高约 156px，高出台面约 38px
const HIGH_PLATFORM_POS := Vector2(1750.0, 820.0)
const HIGH_PLATFORM_HEIGHT := 118.0
# 玩家脚底本地 y（与 player.gd::FOOT_LOCAL_Y 一致）；木台顶面按它和台高平移，脚底与台面共用同一坐标系
const PLAYER_FOOT_LOCAL_Y := 16.0
# 台面投影（水平地面坐标）：在旧视觉台面 164×20 基础上两侧各放宽 20px、纵深各放宽 14px（均在 12～24px 容错内）。
# 木台可视顶面 = 此矩形向上平移 PLAYER_FOOT_LOCAL_Y - HIGH_PLATFORM_HEIGHT；落地/站台/台壁均读同一矩形，脚踩到哪都在木台顶面内。
const PLATFORM_FOOTPRINT := Rect2(1648.0, 790.0, 204.0, 48.0)
const PLATFORM_NEAR_RADIUS := 132.0
# —— VSlice-7.1/7.2 封坛台/千面假人预演（只做最小一阶段，不做二/三阶段与召唤物）——
# V7.2：封坛台、祭台、交互圈、Boss 出生点与场地整体向左上平移 (-120, -72)，旧坐标见行尾注释
const SEAL_ALTAR_POS := Vector2(1240.0, 520.0)  # 原 (1360, 592)
const SEAL_ALTAR_RADIUS := 88.0
const SEAL_ALTAR_FRONT_POS := Vector2(1202.0, 552.0)  # 原 (1322, 624)
const BOSS_SLAM_SAFE_JUMP_HEIGHT := 44.0
# —— VSlice-8 独立战斗场景 arena_b1（同祠堂模式：单屏 1280×720、锁镜头、边界限制；只做一阶段三招）——
const ARENA_B1_ROOM := Rect2(160.0, 180.0, 1280.0, 720.0)
const ARENA_B1_WALK_BOUNDS := Rect2(250.0, 450.0, 1100.0, 330.0)
const ARENA_B1_BOSS_BOUNDS := Rect2(285.0, 475.0, 1030.0, 290.0)
const ARENA_B1_ENTRY_POS := Vector2(760.0, 650.0)
const ARENA_B1_BOSS_SPAWN := Vector2(1000.0, 540.0)
const ARENA_B1_ALTAR_POS := Vector2(800.0, 372.0)
const ARENA_B1_RING_CENTER := Vector2(800.0, 610.0)
const ARENA_FADE_OUT_TIME := 0.22
const ARENA_FADE_HOLD_TIME := 0.08
const ARENA_FADE_IN_TIME := 0.28
# —— VSlice-9 二阶段定则（仅独立预演场内；不做三阶段/全量系统）——
const BOSS_PHASE2_MARK := "二阶段·定则"
const BOSS_PHASE2_LINE := "面具碎了——它会叫人献脸。清掉小假人，别被贴上脸。"
const BOSS_PHASE2_LINE_SECONDS := 3.8
const BOSS_FACE_MASK_SECONDS := 5.0
const BOSS_SPIN_SAFE_JUMP_HEIGHT := 52.0
const OFFERING_SPAWN_INTERVAL_MIN := 6.0
const OFFERING_SPAWN_INTERVAL_MAX := 8.0
const OFFERING_MAX_ALIVE := 2
const OFFERING_MOVE_SPEED := 110.0
const OFFERING_REACH_RADIUS := 48.0
const OFFERING_BODY_RADIUS := 16.0
const OFFERING_HEAL_RATIO := 0.04
const OFFERING_SPAWN_POINTS := [
	Vector2(286.0, 756.0),
	Vector2(1314.0, 756.0),
	Vector2(286.0, 492.0),
	Vector2(1314.0, 492.0),
]
# 预演场：池西北岸的梯形木台（上窄下宽）；V7.2 底边停在酒糟池北岸外，与池沿/高台/祠堂门口留出间隔
const SEAL_ARENA_LEFT := 1118.0  # 原 1238
const SEAL_ARENA_RIGHT := 1532.0  # 原 1652
const SEAL_ARENA_TOP := 436.0  # 原 508
const SEAL_ARENA_BOTTOM := 580.0  # 原 652
# 酒糟池标签移到池左下外侧，避免压在预演场木台上
const POOL_LABEL_POS := Vector2(1208.0, 850.0)
const AFTER_HALL_NIGHT_SCALE := 0.72
const HALL_POS := Vector2(1700.0, 450.0)
const HALL_SHELTER_POS := Vector2(1700.0, 468.0)
const HALL_TRIGGER_RADIUS := 52.0
const HALL_LOOK_POS := Vector2(1700.0, 580.0)
const HALL_LOOK_RADIUS := 44.0
const NIGHT_MASK_POS := Vector2(1560.0, 540.0)
const NIGHT_ALPHA := 0.34
const NIGHT_FADE_SECONDS := 1.0
# —— VSlice-5 祠堂门口与内部（1280×720 单屏房间，镜头锁在房间内不穿帮）——
const HALL_DOOR_POS := Vector2(1700.0, 490.0)
# 门框/台阶/门廊的大交互区：覆盖正门与整段石阶，不再要求站精确点才触发
const HALL_DOOR_ZONE := Rect2(1592.0, 398.0, 216.0, 136.0)
const HALL_OUT_POS := Vector2(1700.0, 520.0)
const HALL_ROOM := Rect2(160.0, 180.0, 1280.0, 720.0)
const HALL_WALK_BOUNDS := Rect2(230.0, 420.0, 1060.0, 420.0)
const HALL_INTERIOR_ENTRY := Vector2(960.0, 690.0)
const HALL_ALTAR_POS := Vector2(960.0, 392.0)
const HALL_ALTAR_RADIUS := 70.0
const HALL_LAMP_POS := Vector2(1160.0, 398.0)
const HALL_LAMP_RADIUS := 58.0
const HALL_PAPER_BASE := Vector2(520.0, 648.0)
const HALL_PAPER_POS := Vector2(595.0, 602.0)
const HALL_PAPER_RADIUS := 88.0
const HALL_INTERIOR_DOOR_POS := Vector2(960.0, 815.0)
const HALL_INTERIOR_DOOR_RADIUS := 62.0

# —— 相机 ——
const CAMERA_OFFSET := Vector2(0.0, -24.0)
const CAMERA_SMOOTHING_SPEED := 6.0

# —— 文案（每句一行 / 最多两句）——
const CHEN_NAME := "陈老栓"
const CHEN_INTRO_1 := "我孙子阿寿走丢了，你帮我找找。"
const CHEN_INTRO_2 := "旁边告示看看，天黑别在屋外待着。"
const CHEN_LINE := "旁边告示看看，天黑别在屋外待着。"
const CHEN_MID_FIGHT := "田埂上那假人还没退，先打退它。"
const CHEN_MID_POOL := "去酒糟池边看一眼。"
const CHEN_REVISIT_1 := "池边是不对劲，天也快黑了。"
const CHEN_REVISIT_2 := "先别管别的，赶紧躲一躲。"
const CHEN_HINT := "按 F 对话"
const NOTICE_SPEAKER := "村口告示"
const NOTICE_RULE := "R1-01：白天别信活人，晚上别信假人。"
const NOTICE_HINT := "按 F 查看村口告示"
const POOL_SPEAKER := "菸劇"
const POOL_LINE := "酒糟池里的水也不行，看看就看看。"
const POOL_HINT := "按 F 探看酒糟池"
const HALL_HINT := "按 F 躲进祠堂屋檐"
const HALL_LOOK_HINT := "按 F 查看"
const HALL_LOOK_SPEAKER := "祠堂门口"
const HALL_LOOK_TEXT := "门缝里透出一股冷香灰味，里头半点声响也没有。"
const HALL_LOOK_QUIP := "冷成这样，里头怕是不欢迎活人。"
const MASK_QUIP := "菸劇：面具都笑裂了，还装死。"
const NIGHT_SPEAKER := "菸劇"
const NIGHT_LINE := "天黑了，别在屋外头待着。去祠堂门口躲一躲。"
const SHELTER_LINE := "先缩这儿。里面现在进不得。"
const ALTAR_SPEAKER := "供桌"
const ALTAR_TEXT := "供桌下压着旧纸：喝过池水的人，魂被换走了。"
const ALTAR_QUIP := "喝池水就换魂？这村子比池子还浑。"
const ALTAR_QUIP_LEAVE := "喝池水就换魂？行了，天亮前别指望他们记得自己。先出去。"
const LAMP_LINE := "添点油，亮堂些了。屋里总算不那么冷。"
const PAPER_SPEAKER := "菸劇"
const PAPER_LINE := "纸人背后写着名字……最边上那个，是阿寿。"
const LEAVE_LINE := "行了，天亮前别指望他们记得自己。先出去。"
const HALL_DONE_LINE := "祠堂看完，池底那坛子该能动了。回酒糟池看看。"
const DREDGE_HINT := "按 F 下池打捞"
const DREDGE_SPEAKER := "酒糟池"
const DREDGE_TEXT := "捞起一坛酒。坛腹刻着：糟魂酿。"
const DREDGE_LINE := "喝下去，脚底能借一口没散尽的酒气。"
const UNLOCK_NOTICE := "已解锁：二段跳（空中再按一次跳跃）"
const UNLOCK_SUB := "跳跃键：空格 · 空中再按空格"
const PLATFORM_SPEAKER := "高台"
const PLATFORM_ENV_TEXT := "站在高处，酒糟池的微光和祠堂屋脊都落在脚下。"
const PLATFORM_LINE := "行。房子、房梁、月亮，往后都能借这口气上去。"
const PLATFORM_HINT := "按空格跳跃，空中再按空格上高台"
const HALL_ENTER_HINT := "按 F 进入"
const HALL_EXIT_HINT := "按 F 走出祠堂"
const HALL_EXIT_INCOMPLETE_BOTH := "灯还没亮，还没看全。先别急着走。"
const HALL_EXIT_INCOMPLETE_LAMP := "灯还没亮，先别急着走。"
const HALL_EXIT_INCOMPLETE_READ := "还没看全，先别急着走。"
const MISSING_ALTAR := "供桌线索"
const MISSING_PAPER := "红纸人"
const MISSING_LAMP := "长明灯"
const MISSING_PREFIX := "还差："
const ALTAR_HINT := "按 F 查看供桌"
const LAMP_HINT := "按 F 添油拨亮"
const PAPER_HINT := "按 F 摆正红纸人"
const GOAL_INTRO := "靠近陈老栓，按 F 对话"
const GOAL_NOTICE := "去告示牌看看"
const GOAL_FIGHT := "打退田埂假人"
const GOAL_POOL := "去酒糟池边看看"
const GOAL_CHEN := "回村口找陈老栓"
const GOAL_NIGHT := "去祠堂门口躲一躲"
const GOAL_SHELTERED := "已躲进祠堂屋檐"
const GOAL_ENTER_HALL := "进祠堂里面看看"
const GOAL_HALL_CLUES := "在祠堂里找找线索"
const GOAL_LEAVE_HALL := "走出祠堂门口"
const GOAL_RETURN_POOL := "回酒糟池底打捞"
const GOAL_TEST_PLATFORM := "用二段跳上高台"
const GOAL_PLATFORM_DONE := "已用二段跳上高台"
const GOAL_SEAL_ALTAR := "去封坛台进入预演场"
const GOAL_BOSS_FIGHT := "击退千面假人（预演）"
const GOAL_BOSS_DONE := "封坛预演完成"
const SEAL_LABEL := "封坛台"
const SEAL_HINT := "按 F 进入封坛预演场"
const BOSS_INTRO_LINE := "脸多，别看花。它扑你就闪，它砸你就跑。"
const BOSS_ARENA_NOTE := "菸劇：先在这封坛台试个手，真家伙回头在祠堂上头等你。"
const BOSS_ARENA_NOTE_SECONDS := 4.5
const ANGRY_TIP_LINE := "菸劇：红脸要砸地，看圈就往外走。"
const ANGRY_TIP_SECONDS := 3.5
const BOSS_WIN_LINE := "行了，脸散了。真家伙回头再跟你算。"
const PHASE3_MARK := "三阶段·封坛"
const PHASE3_LINE := "它要爬高了。看见第二个月亮，就往上躲。"
const MOON_WARN_LINE := "菸劇：第二个月亮升起来了，二段跳上高台！"
const BOSS_SEAL_LINE := "行了，封回坛里了。"
const ARENA_B1_PLATFORM_FOOTPRINT := Rect2(300.0, 690.0, 220.0, 56.0)
const ARENA_B1_PLATFORM_HEIGHT := 118.0
const BOSS_FAIL_TITLE := "预演失败，按 R 重试"
const BOSS_FAIL_SUB := "已回到预演场入口 · 按 R 重新开始预演"
const TIP_COMBAT_DONE := "田埂清静了，去酒糟池边看看。"
const TIP_POOL_EARLY := "田埂上的假人还没打退。"
const TIP_SECONDS := 3.0
const END_TITLE := "VSlice-10 结束"
const END_CHECKLIST := "✓ 老槐树开场与托付\n✓ 村口告示与田埂假人\n✓ 酒糟池动态\n✓ 回访陈老栓\n✓ 天黑响铃\n✓ 祠堂门口查看\n✓ 夜间借皮客\n✓ 祠堂屋檐躲藏\n✓ 祠堂内部线索（供桌·长明灯·红纸人）\n✓ 回酒糟池\n✓ 打捞糟魂酿\n✓ 解锁二段跳\n✓ 二段跳上高台\n✓ 封坛台入口与独立预演场\n✓ 千面假人一阶段\n✓ 二阶段定则\n✓ 献脸小假人\n✓ 贴假脸挣脱\n✓ 三阶段封坛\n✓ 第二个月亮砸地\n✓ 二段跳上高台躲避\n✓ 封坛收束"
const END_NEXT := "下一步：完整章节收尾与正式三阶段演出暂未开放"
const END_HINT := "按 R 重玩 · Esc 退出"
const SUSPENDED_HINT := "按 F 继续对话"
const DIALOGUE_CLOSE_INPUT_COOLDOWN := 0.12
const FAIL_TITLE := "你倒下了"
const FAIL_SUBTITLE := "VSlice-6 · 田埂"

# —— 战斗反馈 ——
const HITSTOP_MS := 60
const HITSTOP_SCALE := 0.05
# 千面假人霸体期间不触发顿帧；仅非施法期给更短、更轻的 Boss 受击顿帧
const BOSS_HITSTOP_MS := 30
const BOSS_HITSTOP_SCALE := 0.55

# —— 音效参数（降低尖锐度：音量下调、音高降低、铃声低通柔化；后续微调改这里）——
const bell_pitch := 0.88
const sfx_volume := -9.0
const bell_softness := 0.82
const sfx_pitch := 0.92
const bell_volume_db := -8.0
const hit_volume_db := -10.0
const ui_volume_db := -12.0

# —— 配色 ——
const COL_BG := Color(0.055, 0.070, 0.080)
const COL_SKY := Color(0.085, 0.105, 0.115)
const COL_FIELD := Color(0.100, 0.115, 0.092)
const COL_PATH := Color(0.175, 0.155, 0.118)

@onready var _player = $World/Player
@onready var _dummy = $World/Dummy
@onready var _mask = $World/MaskDummy
@onready var _boss = $World/MaskBoss
@onready var _ui = $UI

var _font: Font
var _camera: Camera2D
var _tufts: Array = []
var _pebbles: Array = []
var _mode := "play"  # play | line | pause | end
var _line_after := "resume"  # resume | end
var _line_kind := ""  # chen_intro | chen | notice | pool | chen_revisit | hall_look | night | shelter | altar | lamp | paper | leave_incomplete | hall_done | dredge | platform_done | boss_intro | boss_win
var _line_auto_close := 0.0
var _line_queue: Array = []
var _dialogue_suspended := false  # Esc 只藏起对话 UI 时的挂起标记：不改阶段/目标/队列，F 再继续确认
var _input_cooldown := 0.0  # 关闭对话后的短暂输入冷却，防同帧 F/交互再次触发
var _hint_text := ""
var _key_help_visible := true
var _goal_stage := 0  # 0 开场陈老栓（按 F） | 1 看告示 | 2 打退假人 | 3 去酒糟池 | 4 回村口找陈老栓 | 5 天黑去祠堂 | 6 已躲檐 | 7 进祠堂 | 8 祠堂内线索 | 9 出祠堂过渡 | 10 回酒糟池打捞 | 11 用二段跳上高台 | 12 已上高台 | 13 去封坛台入口 | 14 击退千面假人（预演） | 15 封坛预演完成
var _highlight := "chen"  # notice | pool | chen | hall | platform | seal
var _chen_intro_done := false
var _hall_examine_done := false
var clue_altar := false
var clue_paper := false
var lamp_lit := false
var _notice_read := false
var _notes_open := false
var got_zao_hun_niang := false
var double_jump_test_done := false
var _boss_active := false
var _boss_preview_done := false
var _boss_preview_failed := false
var _boss_phase_two := false
var _offering_minions: Array = []
var _offering_spawn_t := 0.0
var _offering_spawn_cursor := 0
var _dredge_t := 0.0
var _dredge_ripple_t := -1.0
var _bubble_t := 0.0
var _pool_dyn_t := 0.0
var _leave_goal_set := false
var _in_hall := false
var _in_arena_b1 := false
var _transition_active := false
var _transition_phase := ""  # out | hold | in
var _transition_t := 0.0
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _lamp_glow_t := 0.0
var _tip_text := ""
var _tip_t := 0.0
var _angry_tip_shown := false
var _moon_warning_active := false
var _seal_finale_active := false
var _dummy_dead := false
var _mask_dead := false
var _pool_triggered := false
var _pool_awake := false
var _pool_blocked_tip := false
var _night_active := false
var _night_t := 0.0
var _dust: Array = []
var _fx_t := 0.0
var _hitstop_until_ms := 0
var _sfx_player: AudioStreamPlayer
var _bubble_player: AudioStreamPlayer
var _hit_player: AudioStreamPlayer
var _ui_player: AudioStreamPlayer
var _bell_player: AudioStreamPlayer
var _night_layer: CanvasLayer
var _night_rect: ColorRect


func _ready() -> void:
	Engine.time_scale = 1.0
	_hitstop_until_ms = 0
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(FONT_NAMES)
	_seed_scatter()
	_setup_camera()
	_setup_night_overlay()
	_setup_scene_fade()
	_build_sfx()
	_build_bell_sfx()
	_player.attack_active.connect(_on_player_attack)
	_player.hp_changed.connect(_ui.set_hp)
	_player.died.connect(_on_player_died)
	_dummy.attack_swing.connect(_on_dummy_swing)
	_dummy.died.connect(_on_dummy_died)
	_dummy.set_target(_player)
	_dummy.set_passive(true)
	_mask.attack_swing.connect(_on_dummy_swing)
	_mask.died.connect(_on_mask_died)
	_mask.set_target(_player)
	_boss.set_target(_player)
	_boss.hp_changed.connect(_ui.set_boss_hp)
	_boss.face_changed.connect(_on_boss_face_changed)
	_boss.dash_hit.connect(_on_boss_dash_hit)
	_boss.slam_attack.connect(_on_boss_slam)
	_boss.spin_attack.connect(_on_boss_spin)
	_boss.face_grab_hit.connect(_on_boss_face_grab_hit)
	_boss.face_grab_miss.connect(_on_boss_face_grab_miss)
	_boss.moon_warning.connect(_on_moon_warning)
	_boss.moon_slam.connect(_on_moon_slam)
	_boss.phase_changed.connect(_on_boss_phase_changed)
	_boss.died.connect(_on_boss_died)
	_player.face_mask_changed.connect(_on_player_face_mask_changed)
	_player.face_mask_stripped.connect(_on_player_face_mask_stripped)
	_player.configure_platform(PLATFORM_FOOTPRINT, HIGH_PLATFORM_HEIGHT)
	_ui.set_hp(_player.hp, _player.get_max_hp())
	_ui.set_goal(GOAL_INTRO)
	_ui.set_hint("")
	_ui.set_key_help_visible(true)
	_key_help_visible = true
	_ui.pause_resume.connect(_resume_from_pause)
	_ui.pause_restart.connect(_restart)
	_ui.pause_quit.connect(_quit_game)
	# 开场不自动弹对话：只显示目标条，玩家靠近陈老栓后出现“按 F 对话”，按 F 才触发两句短对话
	_mode = "play"
	_player.input_enabled = true
	queue_redraw()


func _setup_camera() -> void:
	_camera = Camera2D.new()
	_camera.position = CAMERA_OFFSET
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = CAMERA_SMOOTHING_SPEED
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = int(WORLD_SIZE.x)
	_camera.limit_bottom = int(WORLD_SIZE.y)
	_camera.limit_smoothed = true
	_player.add_child(_camera)
	_camera.make_current()
	_camera.reset_smoothing()


func _new_wav(mix_rate: int) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	return stream


func _make_sfx_player(stream: AudioStreamWAV, volume_db: float, pitch: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	add_child(player)
	return player


## 柔化起音的死亡尘土音：低通噪声 + 渐入包络 + 软限幅，避免硬削波和突然起音。
func _make_death_stream() -> AudioStreamWAV:
	var mix_rate := 22050
	var frames := 3749
	var stream := _new_wav(mix_rate)
	var data := PackedByteArray()
	data.resize(frames * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261223
	var lp := 0.0
	for i in range(frames):
		var t := float(i) / float(mix_rate)
		var noise := rng.randf_range(-1.0, 1.0)
		lp += (noise - lp) * 0.14
		var attack := smoothstep(0.0, 0.030, t)
		var decay := 1.0 - float(i) / float(frames)
		var value := tanh(lp * attack * decay * decay * 1.9) * 0.60
		var sample := int(clampf(value, -0.92, 0.92) * 32767.0)
		data[i * 2] = sample & 0xFF
		data[i * 2 + 1] = (sample >> 8) & 0xFF
	stream.data = data
	return stream


## 命中/受击的闷响：低频短促正弦 + 渐入 + 软限幅，不使用高频合成尖音。
func _make_hit_stream() -> AudioStreamWAV:
	var mix_rate := 22050
	var frames := 2646
	var stream := _new_wav(mix_rate)
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in range(frames):
		var t := float(i) / float(mix_rate)
		var attack := smoothstep(0.0, 0.022, t)
		var env := attack * exp(-26.0 * t)
		var raw := sin(TAU * 132.0 * t) * 0.62 + sin(TAU * 198.0 * t) * 0.16
		var value := tanh(raw * env) * 0.52
		var sample := int(clampf(value, -0.92, 0.92) * 32767.0)
		data[i * 2] = sample & 0xFF
		data[i * 2 + 1] = (sample >> 8) & 0xFF
	stream.data = data
	return stream


## UI 提示轻响：低音木鱼感短音 + 渐入 + 软限幅。
func _make_ui_stream() -> AudioStreamWAV:
	var mix_rate := 22050
	var frames := 1984
	var stream := _new_wav(mix_rate)
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in range(frames):
		var t := float(i) / float(mix_rate)
		var attack := smoothstep(0.0, 0.016, t)
		var env := attack * exp(-34.0 * t)
		var raw := sin(TAU * 330.0 * t) * 0.45 + sin(TAU * 495.0 * t) * 0.12
		var value := tanh(raw * env) * 0.38
		var sample := int(clampf(value, -0.92, 0.92) * 32767.0)
		data[i * 2] = sample & 0xFF
		data[i * 2 + 1] = (sample >> 8) & 0xFF
	stream.data = data
	return stream


## 运行时合成柔化音效（不依赖外部音频资源）。
func _make_bubble_stream() -> AudioStreamWAV:
	var mix_rate := 22050
	var frames := 4410
	var stream := _new_wav(mix_rate)
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in range(frames):
		var t := float(i) / float(mix_rate)
		var env := smoothstep(0.0, 0.03, t) * exp(-8.0 * t)
		var sweep := 150.0 + 90.0 * smoothstep(0.0, 0.16, t)
		var raw := sin(TAU * sweep * t) * 0.50
		var value := tanh(raw * env) * 0.22
		var sample := int(clampf(value, -0.92, 0.92) * 32767.0)
		data[i * 2] = sample & 0xFF
		data[i * 2 + 1] = (sample >> 8) & 0xFF
	stream.data = data
	return stream


func _build_sfx() -> void:
	_sfx_player = _make_sfx_player(_make_death_stream(), sfx_volume, sfx_pitch)
	_hit_player = _make_sfx_player(_make_hit_stream(), hit_volume_db, sfx_pitch)
	_ui_player = _make_sfx_player(_make_ui_stream(), ui_volume_db, sfx_pitch)
	_bubble_player = _make_sfx_player(_make_bubble_stream(), -28.0, 1.0)


## 天黑叠层：世界之上、UI 之下的一层冷色压暗（只做表现）。
func _setup_night_overlay() -> void:
	_night_layer = CanvasLayer.new()
	_night_layer.name = "NightLayer"
	_night_layer.layer = 5
	add_child(_night_layer)
	_night_rect = ColorRect.new()
	_night_rect.name = "NightDim"
	_night_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_night_rect.color = Color(0.02, 0.04, 0.10, 0.0)
	_night_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_night_rect.visible = false
	_night_layer.add_child(_night_rect)


## VSlice-8 场景切换黑屏层：在 UI 之上，进入封坛预演场时短暂淡出/黑屏/淡入；不依赖 Tween 或 autoload。
func _setup_scene_fade() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.name = "SceneFade"
	_fade_layer.layer = 30
	add_child(_fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.name = "FadeBlack"
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.010, 0.012, 0.018, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.visible = false
	_fade_layer.add_child(_fade_rect)


## 运行时合成一声柔化远处闷铃：低基频 + 低通 + 缓起音 + 软限幅，不使用高频合成尖音。
func _make_bell_stream() -> AudioStreamWAV:
	var soft := clampf(bell_softness, 0.0, 1.0)
	var mix_rate := 22050
	var duration := 1.6
	var frames := int(duration * float(mix_rate))
	var stream := _new_wav(mix_rate)
	var data := PackedByteArray()
	data.resize(frames * 2)
	var freq := 340.0 - 40.0 * soft
	var lp := 0.0
	var lp_alpha := clampf(0.10 + (1.0 - soft) * 0.45, 0.06, 0.60)
	var attack_time := lerpf(0.018, 0.045, soft)
	for i in range(frames):
		var t := float(i) / float(mix_rate)
		var raw := sin(TAU * freq * t) * 0.62 + sin(TAU * freq * 2.0 * t) * 0.18 + sin(TAU * freq * 3.0 * t) * 0.05
		lp += (raw - lp) * lp_alpha
		var attack := smoothstep(0.0, attack_time, t)
		var decay := exp(-2.2 * t)
		var tail := clampf((duration - t) / 0.25, 0.0, 1.0)
		var value := tanh(lp * attack * decay * tail * 1.05) * 0.66
		var sample := int(clampf(value, -0.92, 0.92) * 32767.0)
		data[i * 2] = sample & 0xFF
		data[i * 2 + 1] = (sample >> 8) & 0xFF
	stream.data = data
	return stream


func _build_bell_sfx() -> void:
	_bell_player = _make_sfx_player(_make_bell_stream(), bell_volume_db, bell_pitch)


func _play_sfx(player: AudioStreamPlayer) -> void:
	if player == null:
		return
	player.stop()
	player.play()


func _play_bell() -> void:
	_play_sfx(_bell_player)


func _process(_delta: float) -> void:
	if _hitstop_until_ms > 0 and Time.get_ticks_msec() >= _hitstop_until_ms:
		_hitstop_until_ms = 0
		Engine.time_scale = 1.0


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	_hitstop_until_ms = 0


func _apply_hitstop(ms: int = HITSTOP_MS, scale: float = HITSTOP_SCALE) -> void:
	_hitstop_until_ms = maxi(_hitstop_until_ms, Time.get_ticks_msec() + ms)
	Engine.time_scale = scale


func _physics_process(delta: float) -> void:
	if _input_cooldown > 0.0:
		_input_cooldown = maxf(0.0, _input_cooldown - delta)
	if _mode == "pause":
		return
	if _transition_active:
		_update_scene_transition(delta)
		return
	_update_dust(delta)
	_fx_t += delta
	_pool_dyn_t += delta * (0.72 if got_zao_hun_niang else 1.0)
	queue_redraw()
	if _in_hall:
		_lamp_glow_t = move_toward(_lamp_glow_t, 1.0 if lamp_lit else 0.0, delta * 1.6)
	if _dredge_ripple_t >= 0.0:
		_dredge_ripple_t += delta
		if _dredge_ripple_t > 1.8:
			_dredge_ripple_t = -1.0
	if not _in_arena_b1 and not _in_hall and _mode == "play":
		_bubble_t += delta
		if _bubble_t >= 4.8:
			_bubble_t = 0.0
			_play_sfx(_bubble_player)
	if got_zao_hun_niang or _line_kind == "dredge":
		_dredge_t = minf(_dredge_t + delta * 2.6, 1.0)
	if _night_active:
		_night_t = minf(_night_t + delta, NIGHT_FADE_SECONDS)
	if _in_hall or _night_active:
		_update_night_overlay()
	if _mode == "line":
		if _line_auto_close > 0.0:
			_line_auto_close -= delta
			if _line_auto_close <= 0.0:
				_finish_dialogue()
		return
	if _mode == "play":
		var pos: Vector2 = _player.global_position
		if _notes_open:
			if _hint_text != "":
				_hint_text = ""
				_ui.set_hint("")
			return
		if _dialogue_suspended:
			# 对话被 Esc 收起但未确认：不推进任何阶段，只提示可按 F 继续
			var suspended_hint := SUSPENDED_HINT if _input_cooldown <= 0.0 else ""
			if suspended_hint != _hint_text:
				_hint_text = suspended_hint
				_ui.set_hint(suspended_hint)
			return
		if _boss_active and _in_arena_b1 and _boss_phase_two:
			_update_offering_minions(delta)
		# 玩家自己二段跳并自然落到台面后触发收束；这里只读取落台状态，不改位置、不吸附、不重置镜头
		if _goal_stage == 11 and not double_jump_test_done and _player.is_on_platform():
			_complete_double_jump_test()
			return
		if _tip_t > 0.0:
			_tip_t = maxf(0.0, _tip_t - delta)
		var in_pool: bool = _in_pool(pos, POOL_TRIGGER_SCALE)
		var interact := _nearest_interaction(pos)
		var hint := ""
		if not interact.is_empty():
			hint = String(interact["hint"])
		elif _goal_stage == 11 and not double_jump_test_done and _near_high_platform(pos):
			hint = PLATFORM_HINT
		elif _tip_t > 0.0:
			hint = _tip_text
		if hint != _hint_text:
			var became_interact := hint != "" and not interact.is_empty() and hint == String(interact["hint"])
			_hint_text = hint
			_ui.set_hint(hint)
			if became_interact:
				_play_sfx(_ui_player)
		if _goal_stage < 3 and in_pool and not _pool_blocked_tip and _tip_t <= 0.0:
			_pool_blocked_tip = true
			_tip_text = TIP_POOL_EARLY
			_tip_t = TIP_SECONDS


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	if k.keycode == KEY_ESCAPE or k.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_handle_escape()


## Esc 全局响应：只在 _input 阶段处理（_unhandled_input 不再处理 Esc），先于 UI 控件，按钮有焦点时也不会被 ui_cancel 吞掉。
## 对话中只收起 UI 不推进；正常游玩开暂停；暂停返回；结束卡退出。
func _handle_escape() -> void:
	if _mode == "end":
		_quit_game()
	elif _mode == "line":
		close_dialogue_only()
	elif _mode == "pause":
		_resume_from_pause()
	elif _mode == "play":
		if _notes_open:
			_toggle_notes()
		else:
			_open_pause()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	if _mode == "play" and _player.is_face_masked() and (k.keycode == KEY_F or k.keycode == KEY_J):
		return
	if k.keycode == KEY_F11:
		get_viewport().set_input_as_handled()
		_toggle_fullscreen()
		return
	if k.keycode == KEY_H and _mode != "end":
		get_viewport().set_input_as_handled()
		_toggle_key_help()
		return
	if _mode == "play" and k.keycode == KEY_TAB:
		get_viewport().set_input_as_handled()
		_toggle_notes()
		return
	if _mode == "play" and _notes_open:
		return
	if _mode == "play" and _boss_preview_failed and k.keycode == KEY_R:
		get_viewport().set_input_as_handled()
		_retry_boss_preview()
		return
	if _mode == "play" and _dialogue_suspended:
		# 挂起对话只能按 F/Enter 继续确认；冷却期内吞掉交互键，防同帧误触发
		if _is_interact_key(k.keycode):
			get_viewport().set_input_as_handled()
			if _input_cooldown <= 0.0:
				confirm_dialogue()
		return
	if _mode == "pause":
		if k.keycode == KEY_R:
			get_viewport().set_input_as_handled()
			_restart()
		return
	if _mode == "end":
		if k.keycode == KEY_R:
			get_viewport().set_input_as_handled()
			_restart()
		return
	if _mode == "line":
		if k.keycode in [KEY_F, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			get_viewport().set_input_as_handled()
			confirm_dialogue()
		return
	if _mode != "play":
		return
	if _is_interact_key(k.keycode):
		if _input_cooldown > 0.0:
			get_viewport().set_input_as_handled()
			return
		var act := _nearest_interaction(_player.global_position)
		if act.is_empty():
			return
		var kind := String(act.get("kind", ""))
		if kind == "chen":
			get_viewport().set_input_as_handled()
			_talk_chen()
		elif kind == "notice":
			get_viewport().set_input_as_handled()
			_enter_line(NOTICE_SPEAKER, NOTICE_RULE, "resume", 0.0, "notice")
		elif kind == "pool":
			get_viewport().set_input_as_handled()
			_pool_triggered = true
			_enter_line(POOL_SPEAKER, POOL_LINE, "resume", 0.0, "pool")
		elif kind == "dredge":
			get_viewport().set_input_as_handled()
			_dredge_pool()
		elif kind == "hall_shelter":
			get_viewport().set_input_as_handled()
			_trigger_shelter()
		elif kind == "hall_look":
			get_viewport().set_input_as_handled()
			_inspect_hall()
		elif kind == "hall_enter":
			get_viewport().set_input_as_handled()
			_enter_hall()
		elif kind == "hall_exit":
			get_viewport().set_input_as_handled()
			_leave_hall()
		elif kind == "altar":
			get_viewport().set_input_as_handled()
			_interact_altar()
		elif kind == "lamp":
			get_viewport().set_input_as_handled()
			_interact_lamp()
		elif kind == "paper":
			get_viewport().set_input_as_handled()
			_interact_paper()
		elif kind == "seal_altar":
			get_viewport().set_input_as_handled()
			_begin_arena_entry()


func _is_interact_key(keycode: int) -> bool:
	return keycode == KEY_F or keycode == KEY_ENTER or keycode == KEY_KP_ENTER


func _toggle_fullscreen() -> void:
	var w := get_window()
	if w == null:
		return
	if w.mode == Window.MODE_FULLSCREEN:
		w.mode = Window.MODE_WINDOWED
	else:
		w.mode = Window.MODE_FULLSCREEN


func _restart() -> void:
	Engine.time_scale = 1.0
	_hitstop_until_ms = 0
	get_tree().reload_current_scene()


func _quit_game() -> void:
	get_tree().quit()


func _enter_line(speaker: String, text: String, after: String, auto_close: float = 0.0, kind: String = "") -> void:
	_mode = "line"
	_dialogue_suspended = false
	_line_after = after
	_line_kind = kind
	_line_auto_close = auto_close
	_line_queue.clear()
	_tip_t = 0.0
	_tip_text = ""
	_player.input_enabled = false
	_hint_text = ""
	_ui.set_hint("")
	_ui.show_line(speaker, text)
	if kind == "notice":
		# 读告示期间：田埂假人慢步逼近，不攻击；特殊假人保持装死
		_dummy.set_stalking(true)
		_mask.process_mode = Node.PROCESS_MODE_DISABLED
	else:
		_dummy.process_mode = Node.PROCESS_MODE_DISABLED
		_mask.process_mode = Node.PROCESS_MODE_DISABLED
	_refresh_boss_process_mode()


func _enter_sequence(entries: Array, after: String, kind: String) -> void:
	if entries.is_empty():
		return
	var first: Array = entries[0]
	_enter_line(first[0], first[1], after, 0.0, kind)
	for i in range(1, entries.size()):
		_line_queue.append(entries[i])


## F/继续：推进当前对话或确认挂起对话；这是唯一会进入下一句或执行阶段结算的入口。冷却期内不响应。
func confirm_dialogue() -> void:
	if _input_cooldown > 0.0:
		return
	if _mode == "line":
		_advance_or_finish_dialogue()
		return
	if _mode == "play" and _dialogue_suspended:
		_confirm_suspended_dialogue()


func _advance_or_finish_dialogue() -> void:
	if _line_queue.size() > 0:
		var nxt: Array = _line_queue.pop_front()
		_ui.show_line(nxt[0], nxt[1])
		return
	_finish_dialogue()


## 挂起对话后按 F：有后续行就继续显示下一句；没有则完成确认并执行原本的收尾/阶段结算。
func _confirm_suspended_dialogue() -> void:
	_dialogue_suspended = false
	if _line_queue.size() > 0:
		var nxt: Array = _line_queue.pop_front()
		_mode = "line"
		_line_auto_close = 0.0
		_hint_text = ""
		_ui.set_hint("")
		_ui.show_line(nxt[0], nxt[1])
		_player.input_enabled = false
		_dummy.process_mode = Node.PROCESS_MODE_DISABLED
		_mask.process_mode = Node.PROCESS_MODE_DISABLED
		return
	_finish_dialogue()


## Esc 关闭对话（VSlice-6.3）：只隐藏对话框、解锁玩家、冻结假人并加短暂输入冷却；
## 不推进对话、不执行 _line_kind 结算、不改 _goal_stage/目标/本地布尔，也不进结束卡。
func close_dialogue_only() -> void:
	if _mode != "line":
		return
	_line_auto_close = 0.0
	_ui.hide_line()
	_mode = "play"
	_dialogue_suspended = true
	_input_cooldown = DIALOGUE_CLOSE_INPUT_COOLDOWN
	_hint_text = ""
	_ui.set_hint("")
	_player.input_enabled = true
	_dummy.process_mode = Node.PROCESS_MODE_DISABLED
	_mask.process_mode = Node.PROCESS_MODE_DISABLED


## F 确认到最后一句后才走到这里：执行原有收尾与阶段推进（kind 结算）。
func _finish_dialogue() -> void:
	_line_auto_close = 0.0
	_ui.hide_line()
	_dialogue_suspended = false
	var kind := _line_kind
	_line_kind = ""
	_line_queue.clear()
	if _line_after == "end":
		_mode = "end"
		_notes_open = false
		_ui.set_notes_visible(false)
		_player.input_enabled = false
		_hint_text = ""
		_ui.set_hint("")
		_ui.show_end(END_TITLE, END_CHECKLIST, END_NEXT, END_HINT)
		_play_sfx(_ui_player)
		queue_redraw()
		return
	_mode = "play"
	_player.input_enabled = true
	_refresh_actor_process_modes()
	if kind == "chen_intro":
		_chen_intro_done = true
		if _goal_stage == 0:
			_goal_stage = 1
			_highlight = "notice"
			_ui.set_goal(GOAL_NOTICE)
			queue_redraw()
	elif kind == "notice":
		_notice_read = true
		_dummy.set_stalking(false)
		if _goal_stage == 1:
			_goal_stage = 2
			_highlight = ""
			_ui.set_goal(GOAL_FIGHT)
			_update_combat_stage()
			queue_redraw()
	elif kind == "pool":
		_pool_awake = true
		if _goal_stage < 4:
			_goal_stage = 4
		_ui.set_goal(GOAL_CHEN)
		_highlight = "chen"
		queue_redraw()
	elif kind == "chen_revisit":
		_start_night()
	elif kind == "hall_look":
		_hall_examine_done = true
	elif kind == "shelter":
		if _goal_stage == 6:
			_goal_stage = 7
			_highlight = "hall"
			_ui.set_goal(GOAL_ENTER_HALL)
			queue_redraw()
	elif kind == "altar" or kind == "paper" or kind == "lamp":
		_sync_hall_goal()
	elif kind == "dredge":
		queue_redraw()
	elif kind == "platform_done":
		if _goal_stage == 12:
			_goal_stage = 13
			_highlight = "seal"
			_ui.set_goal(GOAL_SEAL_ALTAR)
			# 菸劇说明：当前只是池边临时预演，不是正式三阶段
			_tip_text = BOSS_ARENA_NOTE
			_tip_t = BOSS_ARENA_NOTE_SECONDS
			queue_redraw()
	elif kind == "boss_intro":
		if _boss.is_intro_animating():
			_start_boss_fight()


## 回访陈老栓结束 → 天黑响铃：压暗、铃响 1 声、菸劇短句、目标切到祠堂门口、祠堂附近激活笑脸假人做夜间轻压力。
func _start_night() -> void:
	_night_active = true
	_night_t = 0.0
	if _night_rect != null:
		_night_rect.visible = true
	_play_bell()
	_goal_stage = 5
	_ui.set_goal(GOAL_NIGHT)
	_highlight = "hall"
	_mask_dead = false
	_mask.revive_at(NIGHT_MASK_POS)
	_enter_line(NIGHT_SPEAKER, NIGHT_LINE, "resume", 0.0, "night")
	queue_redraw()


## 走到祠堂屋檐触发区：铃响第 2 声 + 菸劇短反馈 + 目标完成 → 对话后目标刷新为进祠堂，门可进入。
func _trigger_shelter() -> void:
	if _goal_stage != 5:
		return
	_goal_stage = 6
	_highlight = "hall"
	_ui.set_goal(GOAL_SHELTERED)
	_play_bell()
	_enter_line(NIGHT_SPEAKER, SHELTER_LINE, "resume", 0.0, "shelter")
	queue_redraw()


## 按本地布尔与是否在室内/阶段统一刷新两个假人的处理状态；祠堂线索齐后（阶段≥9）假人退场。
func _refresh_actor_process_modes() -> void:
	var outdoor_active := not _in_hall and not _in_arena_b1 and _goal_stage < 9 and not _dialogue_suspended and _mode == "play"
	_dummy.process_mode = Node.PROCESS_MODE_INHERIT if outdoor_active and not _dummy_dead else Node.PROCESS_MODE_DISABLED
	_mask.process_mode = Node.PROCESS_MODE_INHERIT if outdoor_active and not _mask_dead else Node.PROCESS_MODE_DISABLED
	_refresh_boss_process_mode()


## 千面假人只在独立预演场 arena_b1 内运行：intro 演出与死亡淡出在台词期间继续；暂停/线索页/场外则冻结。
func _refresh_boss_process_mode() -> void:
	if _boss == null:
		return
	if not _in_arena_b1:
		_boss.process_mode = Node.PROCESS_MODE_DISABLED
		return
	var should_run: bool = _boss.is_intro_animating() or _boss.is_fading()
	if _boss_active and _mode == "play" and not _dialogue_suspended and not _notes_open:
		should_run = true
	_boss.process_mode = Node.PROCESS_MODE_INHERIT if should_run else Node.PROCESS_MODE_DISABLED


## 祠堂门口 → 祠堂内部最小单屏房间：锁定镜头到房间矩形，禁用夜间假人，目标提示找线索。
func _enter_hall() -> void:
	if _in_hall or _goal_stage != 7:
		return
	_in_hall = true
	_goal_stage = 8
	_highlight = ""
	_tip_t = 0.0
	_tip_text = ""
	_hint_text = ""
	_ui.set_hint("")
	_ui.set_goal(_missing_goal_text())
	_player.global_position = HALL_INTERIOR_ENTRY
	_player.reset_jump_state()
	_player.set_bounds_override(HALL_WALK_BOUNDS)
	_camera.limit_left = int(HALL_ROOM.position.x)
	_camera.limit_top = int(HALL_ROOM.position.y)
	_camera.limit_right = int(HALL_ROOM.end.x)
	_camera.limit_bottom = int(HALL_ROOM.end.y)
	_camera.reset_smoothing()
	_dummy.visible = false
	_mask.visible = false
	_refresh_actor_process_modes()
	_lamp_glow_t = 1.0 if lamp_lit else 0.0
	_update_night_overlay()
	queue_redraw()


## 祠堂内部正门 → 回到门外：三项齐则自动给菸劇新目标（回酒糟池底打捞）不再结束；未齐仍给反馈与缺项。
func _leave_hall() -> void:
	if not _in_hall:
		return
	_in_hall = false
	_hint_text = ""
	_ui.set_hint("")
	_player.reset_jump_state()
	_player.set_bounds_override(Rect2())
	_player.global_position = HALL_OUT_POS
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = int(WORLD_SIZE.x)
	_camera.limit_bottom = int(WORLD_SIZE.y)
	_camera.reset_smoothing()
	_dummy.visible = not _dummy_dead
	_mask.visible = not _mask_dead
	_highlight = "hall"
	if _all_clues_done():
		_goal_stage = 10
		_ui.set_goal(GOAL_RETURN_POOL)
		_highlight = "pool"
		_mask.visible = false
		_refresh_actor_process_modes()
		_update_night_overlay()
		queue_redraw()
		_enter_line(NIGHT_SPEAKER, HALL_DONE_LINE, "resume", 0.0, "hall_done")
		return
	_goal_stage = 7
	_ui.set_goal(_missing_goal_text())
	_refresh_actor_process_modes()
	_update_night_overlay()
	queue_redraw()
	_enter_line(NIGHT_SPEAKER, _incomplete_exit_line(), "resume", 0.0, "leave_incomplete")


func _all_clues_done() -> bool:
	return clue_altar and clue_paper and lamp_lit


func _missing_items() -> Array:
	var missing: Array = []
	if not clue_altar:
		missing.append(MISSING_ALTAR)
	if not clue_paper:
		missing.append(MISSING_PAPER)
	if not lamp_lit:
		missing.append(MISSING_LAMP)
	return missing


func _missing_goal_text() -> String:
	if _all_clues_done():
		return GOAL_LEAVE_HALL
	return MISSING_PREFIX + "、".join(PackedStringArray(_missing_items()))


func _incomplete_exit_line() -> String:
	if not lamp_lit and (not clue_altar or not clue_paper):
		return HALL_EXIT_INCOMPLETE_BOTH
	if not lamp_lit:
		return HALL_EXIT_INCOMPLETE_LAMP
	return HALL_EXIT_INCOMPLETE_READ


## 祠堂内任一线索变化后同步目标：三项齐才刷新“走出祠堂门口”，否则目标条列出缺哪几项。
func _sync_hall_goal() -> void:
	if _all_clues_done():
		if not _leave_goal_set:
			_leave_goal_set = true
			_ui.set_goal(GOAL_LEAVE_HALL)
	else:
		_ui.set_goal(_missing_goal_text())
	if not _in_hall:
		_highlight = "hall"
	queue_redraw()


func _interact_altar() -> void:
	if not _in_hall or clue_altar:
		return
	var completes_all := clue_paper and lamp_lit
	clue_altar = true
	var second_line := ALTAR_QUIP_LEAVE if completes_all else ALTAR_QUIP
	_enter_sequence([[ALTAR_SPEAKER, ALTAR_TEXT], [NIGHT_SPEAKER, second_line]], "resume", "altar")
	queue_redraw()


func _interact_lamp() -> void:
	if not _in_hall or lamp_lit:
		return
	var completes_all := clue_altar and clue_paper
	lamp_lit = true
	if completes_all:
		_enter_sequence([[NIGHT_SPEAKER, LAMP_LINE], [NIGHT_SPEAKER, LEAVE_LINE]], "resume", "lamp")
	else:
		_enter_line(NIGHT_SPEAKER, LAMP_LINE, "resume", 0.0, "lamp")
	queue_redraw()


func _interact_paper() -> void:
	if not _in_hall or clue_paper:
		return
	var completes_all := clue_altar and lamp_lit
	clue_paper = true
	if completes_all:
		_enter_sequence([[PAPER_SPEAKER, PAPER_LINE], [NIGHT_SPEAKER, LEAVE_LINE]], "resume", "paper")
	else:
		_enter_line(PAPER_SPEAKER, PAPER_LINE, "resume", 0.0, "paper")
	queue_redraw()


## 角落键位表：H 隐藏/显示，首次进入默认显示；不弹窗、不锁操作。
func _toggle_key_help() -> void:
	_key_help_visible = not _key_help_visible
	_ui.set_key_help_visible(_key_help_visible)
	_play_sfx(_ui_player)


## 正常游玩中按 Esc：打开极简暂停条，锁玩家/假人并暂停场景刷新。
func _open_pause() -> void:
	if _mode != "play" or _notes_open:
		return
	_mode = "pause"
	_hint_text = ""
	_ui.set_hint("")
	_player.input_enabled = false
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_dummy.process_mode = Node.PROCESS_MODE_DISABLED
	_mask.process_mode = Node.PROCESS_MODE_DISABLED
	_boss.process_mode = Node.PROCESS_MODE_DISABLED
	_ui.show_pause()
	_play_sfx(_ui_player)


## 暂停条“继续”或再按 Esc：恢复输入与假人处理状态，不重置位置/镜头。
func _resume_from_pause() -> void:
	if _mode != "pause":
		return
	_mode = "play"
	_ui.hide_pause()
	_player.process_mode = Node.PROCESS_MODE_INHERIT
	_player.input_enabled = true
	_refresh_actor_process_modes()
	_play_sfx(_ui_player)


## 只读规矩/线索页：Tab 开关；打开期间锁移动/攻击并暂停假人，不判真假、不行当、不探索度。
func _toggle_notes() -> void:
	if _mode != "play":
		return
	_notes_open = not _notes_open
	if _notes_open:
		_hint_text = ""
		_ui.set_hint("")
		_player.input_enabled = false
		_dummy.process_mode = Node.PROCESS_MODE_DISABLED
		_mask.process_mode = Node.PROCESS_MODE_DISABLED
		_boss.process_mode = Node.PROCESS_MODE_DISABLED
		_ui.set_notes_content(_notice_read, clue_altar, clue_paper, lamp_lit, got_zao_hun_niang)
		_ui.set_notes_visible(true)
	else:
		_ui.set_notes_visible(false)
		_player.input_enabled = true
		_refresh_actor_process_modes()
	_play_sfx(_ui_player)


## 酒糟池打捞：仅祠堂三线索齐且未领取时可触发；记本地布尔、立即解锁二段跳并弹一次 HUD 提示。
func _dredge_pool() -> void:
	if got_zao_hun_niang or _goal_stage != 10:
		return
	got_zao_hun_niang = true
	_dredge_t = 0.0
	_dredge_ripple_t = 0.0
	_goal_stage = 11
	_highlight = "platform"
	_ui.set_goal(GOAL_TEST_PLATFORM)
	_player.set_double_jump_unlocked(true)
	_ui.show_unlock_notice(UNLOCK_NOTICE, UNLOCK_SUB)
	_play_sfx(_ui_player)
	_enter_sequence([[DREDGE_SPEAKER, DREDGE_TEXT], [NIGHT_SPEAKER, DREDGE_LINE]], "resume", "dredge")
	queue_redraw()


func _near_high_platform(pos: Vector2) -> bool:
	return pos.distance_to(HIGH_PLATFORM_POS) <= PLATFORM_NEAR_RADIUS


## 木台可视顶面：与落地投影同一矩形，只按脚底偏移和台高上移。
## 玩家站在 PLATFORM_FOOTPRINT 内任意点，脚底世界 y = global_position.y + FOOT_LOCAL_Y - HIGH_PLATFORM_HEIGHT，正好落在该顶面内。
func _platform_deck_rect() -> Rect2:
	return Rect2(
		PLATFORM_FOOTPRINT.position.x,
		PLATFORM_FOOTPRINT.position.y + PLAYER_FOOT_LOCAL_Y - HIGH_PLATFORM_HEIGHT,
		PLATFORM_FOOTPRINT.size.x,
		PLATFORM_FOOTPRINT.size.y)


## 玩家自己二段跳落到高台后收束：记本地布尔、刷新目标并播两句反馈；不瞬移玩家、不移动镜头；台词确认后目标切到封坛台。
func _complete_double_jump_test() -> void:
	if double_jump_test_done:
		return
	double_jump_test_done = true
	_goal_stage = 12
	_highlight = ""
	_ui.set_goal(GOAL_PLATFORM_DONE)
	_enter_sequence([[PLATFORM_SPEAKER, PLATFORM_ENV_TEXT], [NIGHT_SPEAKER, PLATFORM_LINE]], "resume", "platform_done")
	queue_redraw()


## VSlice-8：村口封坛台按 F 进入独立预演场（先短淡出/黑屏，不原地开战；模式锁防连按）。
func _begin_arena_entry() -> void:
	if _mode != "play" or _goal_stage != 13 or _in_hall or _in_arena_b1 or _boss_active or _boss_preview_done or _transition_active:
		return
	Engine.time_scale = 1.0
	_hitstop_until_ms = 0
	_transition_active = true
	_transition_phase = "out"
	_transition_t = 0.0
	_mode = "transition"
	_hint_text = ""
	_ui.set_hint("")
	_ui.hide_unlock_notice()
	_player.input_enabled = false
	_dummy.process_mode = Node.PROCESS_MODE_DISABLED
	_mask.process_mode = Node.PROCESS_MODE_DISABLED
	_boss.process_mode = Node.PROCESS_MODE_DISABLED
	_fade_rect.color = Color(0.010, 0.012, 0.018, 0.0)
	_fade_rect.visible = true
	_play_sfx(_ui_player)


## 场景切换黑屏三段：淡出 → 短暂全黑（黑屏时切到 arena_b1）→ 淡入；淡入完成后才现身/台词/Boss 血条。
func _update_scene_transition(delta: float) -> void:
	_transition_t += delta
	if _transition_phase == "out":
		var k := clampf(_transition_t / ARENA_FADE_OUT_TIME, 0.0, 1.0)
		_fade_rect.color.a = k
		if k >= 1.0:
			_enter_arena_b1()
			_transition_phase = "hold"
			_transition_t = 0.0
	elif _transition_phase == "hold":
		_fade_rect.color.a = 1.0
		if _transition_t >= ARENA_FADE_HOLD_TIME:
			_transition_phase = "in"
			_transition_t = 0.0
	elif _transition_phase == "in":
		var k := clampf(_transition_t / ARENA_FADE_IN_TIME, 0.0, 1.0)
		_fade_rect.color.a = 1.0 - k
		if k >= 1.0:
			_fade_rect.visible = false
			_fade_rect.color.a = 0.0
			_transition_active = false
			_transition_phase = ""
			_mode = "play"
			_player.input_enabled = true
			_begin_arena_boss_intro()


## 黑屏时切到独立战斗场景 arena_b1：锁 1280×720 单屏镜头、限制玩家/Boss 边界、隐藏室外假人。
func _enter_arena_b1() -> void:
	_in_arena_b1 = true
	_in_hall = false
	_goal_stage = 13
	_highlight = ""
	_tip_t = 0.0
	_tip_text = ""
	_hint_text = ""
	_ui.set_hint("")
	_dust.clear()
	_player.global_position = ARENA_B1_ENTRY_POS
	_player.facing = Vector2(0.0, -1.0)
	_player.reset_jump_state()
	_player.set_bounds_override(ARENA_B1_WALK_BOUNDS)
	_player.configure_platform(ARENA_B1_PLATFORM_FOOTPRINT, ARENA_B1_PLATFORM_HEIGHT)
	_player.reset_jump_state()
	_camera.limit_left = int(ARENA_B1_ROOM.position.x)
	_camera.limit_top = int(ARENA_B1_ROOM.position.y)
	_camera.limit_right = int(ARENA_B1_ROOM.end.x)
	_camera.limit_bottom = int(ARENA_B1_ROOM.end.y)
	_camera.reset_smoothing()
	_dummy.visible = false
	_mask.visible = false
	_boss.reset_preview()
	_boss.set_arena_bounds(ARENA_B1_BOSS_BOUNDS)
	_player.clear_face_mask()
	_reset_boss_phase_state()
	_ui.set_boss_bar_visible(false)
	_ui.set_boss_face("", Color(0.84, 0.76, 0.58))
	_refresh_actor_process_modes()
	_update_night_overlay()
	queue_redraw()


## 淡入后：菸劇短台词 + 千面假人现身 + Boss 血条；确认台词后按 F 才开战（不自动进战）。
func _begin_arena_boss_intro() -> void:
	if not _in_arena_b1 or _boss_active or _boss_preview_done or _mode != "play":
		return
	_boss_preview_failed = false
	_highlight = ""
	_ui.hide_unlock_notice()
	_boss.reset_preview()
	_boss.set_arena_bounds(ARENA_B1_BOSS_BOUNDS)
	_player.clear_face_mask()
	_reset_boss_phase_state()
	_boss.begin_intro(ARENA_B1_BOSS_SPAWN)
	_ui.set_boss_hp(_boss.hp, _boss.MAX_HP)
	_ui.set_boss_face("", Color(0.84, 0.76, 0.58))
	_ui.set_boss_bar_visible(true)
	_ui.set_goal(GOAL_BOSS_FIGHT)
	_enter_line(NIGHT_SPEAKER, BOSS_INTRO_LINE, "resume", 0.0, "boss_intro")
	queue_redraw()


func _start_boss_fight() -> void:
	if not _in_arena_b1 or _goal_stage != 13 or _boss_preview_done:
		return
	_boss_active = true
	_boss_preview_failed = false
	_boss_phase_two = false
	_offering_minions.clear()
	_offering_spawn_t = 0.0
	_offering_spawn_cursor = 0
	_highlight = ""
	_goal_stage = 14
	_ui.set_boss_phase("", Color(0.84, 0.76, 0.58))
	_ui.set_face_mask_prompt(false, 0)
	_ui.set_goal(GOAL_BOSS_FIGHT)
	_boss.start_fight()
	_refresh_actor_process_modes()
	_refresh_boss_process_mode()
	queue_redraw()


func _reset_boss_phase_state() -> void:
	_clear_offering_minions()
	_boss_phase_two = false
	_offering_spawn_cursor = 0
	_ui.set_boss_phase("", Color(0.84, 0.76, 0.58))
	_ui.set_face_mask_prompt(false, 0)


func _on_boss_face_changed(face_id: String, face_label: String, face_color: Color) -> void:
	if not _in_arena_b1:
		return
	_ui.set_boss_face(face_label, face_color)
	_play_sfx(_ui_player)
	if face_id == "angry" and _boss_active and not _angry_tip_shown:
		_angry_tip_shown = true
		_tip_text = ANGRY_TIP_LINE
		_tip_t = ANGRY_TIP_SECONDS


func _on_boss_dash_hit(origin: Vector2, damage: float) -> void:
	if not _boss_active or not _in_arena_b1:
		return
	if _player.take_damage(damage, origin):
		_play_sfx(_hit_player)


func _on_boss_slam(center: Vector2, radius: float, damage: float) -> void:
	if not _boss_active or not _in_arena_b1:
		return
	_spawn_dust(center + Vector2(0.0, 8.0))
	# 预警圈砸地：走出范围或跳到安全高度（二段跳更稳）都能躲开
	if _player.global_position.distance_to(center) <= radius and _player.jump_height < BOSS_SLAM_SAFE_JUMP_HEIGHT:
		if _player.take_damage(damage, center):
			_play_sfx(_hit_player)


## 二阶段定则扫击命中：可走出范围/闪避/二段跳躲；命中后贴假脸，左右反转 5 秒。
func _on_boss_spin(center: Vector2, radius: float, damage: float) -> void:
	if not _boss_active or not _in_arena_b1:
		return
	if _player.global_position.distance_to(center) <= radius and _player.jump_height < BOSS_SPIN_SAFE_JUMP_HEIGHT:
		if _player.take_damage(damage, center):
			_play_sfx(_hit_player)
			if _boss_active and _player.hp > 0.0:
				_player.apply_face_mask(BOSS_FACE_MASK_SECONDS)


func _on_boss_phase_changed(new_phase: int) -> void:
	if new_phase < 2 or not _in_arena_b1 or not _boss_active or _boss_preview_done:
		return
	if new_phase == 3:
		_ui.set_boss_phase(PHASE3_MARK, Color(0.96, 0.82, 0.48))
		_play_sfx(_ui_player)
		_enter_line(NIGHT_SPEAKER, PHASE3_LINE, "resume", 3.6, "boss_phase3")
		queue_redraw()
		return
	if _boss_phase_two:
		return
	_boss_phase_two = true
	_clear_offering_minions()
	_offering_spawn_t = randf_range(OFFERING_SPAWN_INTERVAL_MIN, OFFERING_SPAWN_INTERVAL_MAX)
	_offering_spawn_cursor = 0
	_ui.set_boss_phase(BOSS_PHASE2_MARK, Color(0.95, 0.44, 0.36))
	_play_sfx(_ui_player)
	_enter_line(NIGHT_SPEAKER, BOSS_PHASE2_LINE, "resume", BOSS_PHASE2_LINE_SECONDS, "boss_phase2")
	queue_redraw()


func _spawn_offering_minion() -> void:
	if _offering_minions.size() >= OFFERING_MAX_ALIVE:
		return
	var p: Vector2 = OFFERING_SPAWN_POINTS[_offering_spawn_cursor % OFFERING_SPAWN_POINTS.size()]
	_offering_spawn_cursor += 1
	p.x = clampf(p.x, ARENA_B1_WALK_BOUNDS.position.x, ARENA_B1_WALK_BOUNDS.end.x)
	p.y = clampf(p.y, ARENA_B1_WALK_BOUNDS.position.y, ARENA_B1_WALK_BOUNDS.end.y)
	var minion := OfferingMinion.new()
	minion.setup(_boss, ARENA_B1_WALK_BOUNDS, OFFERING_MOVE_SPEED, OFFERING_REACH_RADIUS, float(_offering_spawn_cursor) * 1.7)
	minion.arrived.connect(_on_offering_arrived)
	minion.killed.connect(_on_offering_killed)
	_offering_minions.append(minion)
	add_child(minion)
	minion.global_position = p
	queue_redraw()


func _update_offering_minions(delta: float) -> void:
	if not _boss_active or not _in_arena_b1 or not _boss_phase_two:
		_clear_offering_minions()
		return
	if _offering_minions.size() >= OFFERING_MAX_ALIVE:
		return
	_offering_spawn_t -= delta
	if _offering_spawn_t <= 0.0:
		_spawn_offering_minion()
		_offering_spawn_t = randf_range(OFFERING_SPAWN_INTERVAL_MIN, OFFERING_SPAWN_INTERVAL_MAX)


func _on_offering_arrived(minion: Node2D, at_pos: Vector2) -> void:
	_remove_offering_minion(minion)
	if not _boss_active or not _boss_phase_two or not is_instance_valid(_boss):
		return
	_boss.heal(_boss.get_max_hp() * OFFERING_HEAL_RATIO)
	_spawn_dust(at_pos)
	_play_sfx(_ui_player)


func _on_offering_killed(minion: Node2D, at_pos: Vector2) -> void:
	_remove_offering_minion(minion)
	_spawn_dust(at_pos)


func _remove_offering_minion(minion: Node2D) -> void:
	var idx := _offering_minions.find(minion)
	if idx >= 0:
		_offering_minions.remove_at(idx)
	if is_instance_valid(minion):
		if minion.arrived.is_connected(_on_offering_arrived):
			minion.arrived.disconnect(_on_offering_arrived)
		if minion.killed.is_connected(_on_offering_killed):
			minion.killed.disconnect(_on_offering_killed)
	queue_redraw()


func _clear_offering_minions() -> void:
	var items: Array = _offering_minions.duplicate()
	_offering_minions.clear()
	for item in items:
		if is_instance_valid(item):
			if item.arrived.is_connected(_on_offering_arrived):
				item.arrived.disconnect(_on_offering_arrived)
			if item.killed.is_connected(_on_offering_killed):
				item.killed.disconnect(_on_offering_killed)
			item.destroy()
	_offering_spawn_t = 0.0
	queue_redraw()


func _on_boss_face_grab_hit(origin: Vector2) -> void:
	if not _boss_active or not _in_arena_b1:
		return
	_spawn_dust(origin)
	_play_sfx(_hit_player)
	if _player.hp > 0.0:
		_player.apply_face_mask(BOSS_FACE_MASK_SECONDS)


func _on_boss_face_grab_miss(_origin: Vector2) -> void:
	_play_sfx(_ui_player)


func _on_moon_warning(active: bool) -> void:
	_moon_warning_active = active
	if active and _boss_active and not _seal_finale_active:
		_tip_text = MOON_WARN_LINE
		_tip_t = 2.0
	queue_redraw()


func _on_moon_slam(center: Vector2, radius: float, damage: float) -> void:
	_moon_warning_active = false
	if not _boss_active or not _in_arena_b1 or _seal_finale_active:
		return
	_spawn_dust(center + Vector2(0.0, 8.0))
	if _player.is_on_platform() or _player.jump_height >= ARENA_B1_PLATFORM_HEIGHT - 1.0:
		return
	if _player.global_position.distance_to(center) <= radius:
		if _player.take_damage(damage, center):
			_play_sfx(_hit_player)
	queue_redraw()


func _on_player_face_mask_changed(active: bool, presses_left: int) -> void:
	_ui.set_face_mask_prompt(active, presses_left)


func _on_player_face_mask_stripped() -> void:
	_spawn_dust(_player.global_position)
	_play_sfx(_ui_player)


## Boss 血条归零：假人停止、泥皮裂开淡出、清掉小假人/预警圈/计时/受击判定与玩家贴脸状态；菸劇短台词后进 VSlice-9 结束卡。
func _on_boss_died() -> void:
	if not _boss_active or not _in_arena_b1:
		return
	_boss_active = false
	_boss_preview_done = true
	_boss_preview_failed = false
	_seal_finale_active = true
	_moon_warning_active = false
	_goal_stage = 15
	_highlight = ""
	_reset_boss_phase_state()
	_player.clear_face_mask()
	_player.reset_jump_state()
	_player.global_position = ARENA_B1_ALTAR_POS + Vector2(0.0, 48.0)
	_player.set("state", 0)
	_player.set("hp", maxf(1.0, float(_player.get("hp"))))
	_spawn_dust(_player.global_position)
	_spawn_dust(_boss.global_position)
	_ui.set_boss_bar_visible(false)
	_ui.set_boss_phase("", Color(0.84, 0.76, 0.58))
	_ui.set_boss_face("", Color(0.84, 0.76, 0.58))
	_ui.set_goal(GOAL_BOSS_DONE)
	_play_sfx(_sfx_player)
	_refresh_boss_process_mode()
	_enter_line(NIGHT_SPEAKER, BOSS_SEAL_LINE, "end", 0.0, "boss_seal")
	queue_redraw()


## 预演失败：不黑屏、不弹结束卡；清掉 Boss 预警/计时/受击判定，满血复位到独立场景入口，目标条持续提示按 R 重试。
func _handle_boss_preview_loss() -> void:
	Engine.time_scale = 1.0
	_hitstop_until_ms = 0
	_line_auto_close = 0.0
	_line_kind = ""
	_line_queue.clear()
	_dialogue_suspended = false
	_input_cooldown = 0.0
	_tip_t = 0.0
	_tip_text = ""
	_mode = "play"
	_notes_open = false
	_ui.set_notes_visible(false)
	_ui.hide_line()
	_hint_text = ""
	_ui.set_hint("")
	_boss_active = false
	_boss_preview_done = false
	_boss_preview_failed = true
	_moon_warning_active = false
	_seal_finale_active = false
	_boss.reset_preview()
	_reset_boss_phase_state()
	_ui.set_boss_bar_visible(false)
	_ui.set_boss_face("", Color(0.84, 0.76, 0.58))
	_player.restore_full_hp()
	_player.input_enabled = true
	if _in_arena_b1:
		_player.global_position = ARENA_B1_ENTRY_POS
		_player.facing = Vector2(0.0, -1.0)
		_player.reset_jump_state()
		_camera.reset_smoothing()
		_goal_stage = 13
		_highlight = ""
		_ui.set_goal(BOSS_FAIL_TITLE)
	else:
		_player.global_position = SEAL_ALTAR_FRONT_POS
		_goal_stage = 13
		_highlight = "seal"
		_ui.set_goal(GOAL_SEAL_ALTAR)
	_ui.show_unlock_notice(BOSS_FAIL_TITLE, BOSS_FAIL_SUB)
	_refresh_actor_process_modes()
	queue_redraw()


## 预演失败后按 R：留在独立预演场入口重新走现身/台词/开战；不黑屏、不重载整场。
func _retry_boss_preview() -> void:
	if _mode != "play" or not _boss_preview_failed:
		return
	if _in_arena_b1:
		_boss_preview_failed = false
		_goal_stage = 13
		_player.restore_full_hp()
		_player.input_enabled = true
		_player.global_position = ARENA_B1_ENTRY_POS
		_player.facing = Vector2(0.0, -1.0)
		_player.reset_jump_state()
		_camera.reset_smoothing()
		_ui.hide_unlock_notice()
		_begin_arena_boss_intro()
	else:
		_restart()


## 天黑叠层：室外是冷蓝压暗，出祠堂后略退；室内未点灯偏暗，添油后略变暖变亮（只改颜色与亮度）。
func _update_night_overlay() -> void:
	if _night_rect == null:
		return
	if _in_arena_b1:
		_night_rect.visible = false
		return
	if _in_hall:
		_night_rect.visible = true
		var unlit := Color(0.012, 0.018, 0.035, 0.38)
		var lit := Color(0.065, 0.045, 0.015, 0.24)
		_night_rect.color = unlit.lerp(lit, clampf(_lamp_glow_t, 0.0, 1.0))
	elif _night_active:
		_night_rect.visible = true
		var dim_scale := AFTER_HALL_NIGHT_SCALE if _goal_stage >= 10 else 1.0
		_night_rect.color = Color(0.02, 0.04, 0.10, NIGHT_ALPHA * dim_scale * clampf(_night_t / NIGHT_FADE_SECONDS, 0.0, 1.0))
	else:
		_night_rect.visible = false


func _near_hall(pos: Vector2) -> bool:
	return pos.distance_to(HALL_SHELTER_POS) <= HALL_TRIGGER_RADIUS


func _near_hall_look(pos: Vector2) -> bool:
	return pos.distance_to(HALL_LOOK_POS) <= HALL_LOOK_RADIUS


## 祠堂门口可交互点：靠近按 F，给一句环境文本 + 菸劇一句短吐槽；本地布尔防重复。
func _inspect_hall() -> void:
	if _hall_examine_done:
		return
	_enter_sequence([[HALL_LOOK_SPEAKER, HALL_LOOK_TEXT], [NIGHT_SPEAKER, HALL_LOOK_QUIP]], "resume", "hall_look")


## 汇总当前位置可触发的交互（含距离），交给 _pick_nearest_interaction 只选最近的一个。
func _nearest_interaction(pos: Vector2) -> Dictionary:
	var candidates: Array = []
	if _in_arena_b1:
		return {}
	if _in_hall:
		if _goal_stage == 8:
			if not clue_altar:
				var d_altar := pos.distance_to(HALL_ALTAR_POS)
				if d_altar <= HALL_ALTAR_RADIUS:
					candidates.append({"kind": "altar", "hint": ALTAR_HINT, "dist": d_altar})
			if not lamp_lit:
				var d_lamp := pos.distance_to(HALL_LAMP_POS)
				if d_lamp <= HALL_LAMP_RADIUS:
					candidates.append({"kind": "lamp", "hint": LAMP_HINT, "dist": d_lamp})
			if not clue_paper:
				var d_paper := pos.distance_to(HALL_PAPER_POS)
				if d_paper <= HALL_PAPER_RADIUS:
					candidates.append({"kind": "paper", "hint": PAPER_HINT, "dist": d_paper})
			var d_exit := pos.distance_to(HALL_INTERIOR_DOOR_POS)
			if d_exit <= HALL_INTERIOR_DOOR_RADIUS:
				candidates.append({"kind": "hall_exit", "hint": HALL_EXIT_HINT, "dist": d_exit})
		return _pick_nearest_interaction(candidates)
	if _goal_stage <= 4:
		var d_chen := pos.distance_to(CHEN_POS)
		if d_chen <= CHEN_INTERACT_RADIUS:
			candidates.append({"kind": "chen", "hint": CHEN_HINT, "dist": d_chen})
	if _goal_stage == 1:
		var d_notice := pos.distance_to(NOTICE_POS)
		if d_notice <= NOTICE_INTERACT_RADIUS:
			candidates.append({"kind": "notice", "hint": NOTICE_HINT, "dist": d_notice})
	if _goal_stage == 3 and _in_pool(pos, POOL_TRIGGER_SCALE):
		candidates.append({"kind": "pool", "hint": POOL_HINT, "dist": pos.distance_to(POOL_CENTER)})
	if _goal_stage == 10 and not got_zao_hun_niang and _in_pool(pos, POOL_TRIGGER_SCALE):
		candidates.append({"kind": "dredge", "hint": DREDGE_HINT, "dist": pos.distance_to(POOL_CENTER)})
	if _goal_stage == 5 and _near_hall(pos):
		candidates.append({"kind": "hall_shelter", "hint": HALL_HINT, "dist": pos.distance_to(HALL_SHELTER_POS)})
	if _goal_stage == 7 and HALL_DOOR_ZONE.has_point(pos):
		candidates.append({"kind": "hall_enter", "hint": HALL_ENTER_HINT, "dist": pos.distance_to(HALL_DOOR_POS)})
	if _goal_stage <= 7 and not _hall_examine_done and _near_hall_look(pos):
		candidates.append({"kind": "hall_look", "hint": HALL_LOOK_HINT, "dist": pos.distance_to(HALL_LOOK_POS)})
	if _goal_stage == 13 and not _boss_active and not _boss_preview_done:
		var d_seal := pos.distance_to(SEAL_ALTAR_POS)
		if d_seal <= SEAL_ALTAR_RADIUS:
			candidates.append({"kind": "seal_altar", "hint": SEAL_HINT, "dist": d_seal})
	return _pick_nearest_interaction(candidates)


func _pick_nearest_interaction(candidates: Array) -> Dictionary:
	var best: Dictionary = {}
	var best_dist := INF
	for candidate in candidates:
		var item: Dictionary = candidate
		var d := float(item.get("dist", INF))
		if d < best_dist:
			best_dist = d
			best = item
	return best


func _talk_chen() -> void:
	if _goal_stage >= 5:
		return
	if _goal_stage == 0:
		if _chen_intro_done:
			return
		_enter_sequence([[CHEN_NAME, CHEN_INTRO_1], [CHEN_NAME, CHEN_INTRO_2]], "resume", "chen_intro")
	elif _goal_stage == 4:
		_enter_sequence([[CHEN_NAME, CHEN_REVISIT_1], [CHEN_NAME, CHEN_REVISIT_2]], "resume", "chen_revisit")
	elif _goal_stage == 3:
		_enter_line(CHEN_NAME, CHEN_MID_POOL, "resume", 0.0, "chen")
	elif _goal_stage == 2:
		_enter_line(CHEN_NAME, CHEN_MID_FIGHT, "resume", 0.0, "chen")
	else:
		_enter_line(CHEN_NAME, CHEN_LINE, "resume", 0.0, "chen")


func _update_combat_stage() -> void:
	if _goal_stage == 2 and _dummy_dead and _mask_dead:
		_goal_stage = 3
		_ui.set_goal(GOAL_POOL)
		_highlight = "pool"
		_tip_text = TIP_COMBAT_DONE
		_tip_t = TIP_SECONDS
		queue_redraw()


func _on_dummy_died() -> void:
	_dummy_dead = true
	_on_enemy_died(_dummy.global_position)


func _on_mask_died() -> void:
	_mask_dead = true
	_on_enemy_died(_mask.global_position)
	_tip_text = MASK_QUIP
	_tip_t = TIP_SECONDS


func _on_enemy_died(pos: Vector2) -> void:
	_spawn_dust(pos)
	_play_sfx(_sfx_player)
	_update_combat_stage()


func _spawn_dust(pos: Vector2) -> void:
	for i in range(10):
		var ang := TAU * float(i) / 10.0 + 0.3
		var spd := 38.0 + float(i % 3) * 16.0
		_dust.append({
			"pos": pos + Vector2(0.0, 10.0),
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd * 0.45 - 26.0),
			"life": 0.5,
			"max": 0.5,
			"r": 6.0 if i % 2 == 0 else 8.0,
		})
	queue_redraw()


func _update_dust(delta: float) -> void:
	if _dust.is_empty():
		return
	for i in range(_dust.size() - 1, -1, -1):
		var d: Dictionary = _dust[i]
		d["life"] = float(d["life"]) - delta
		if float(d["life"]) <= 0.0:
			_dust.remove_at(i)
			continue
		var p: Vector2 = d["pos"]
		var v: Vector2 = d["vel"]
		d["pos"] = p + v * delta
		d["vel"] = v * 0.92
	queue_redraw()


func _on_player_attack(origin: Vector2, dir: Vector2, reach: float, half_arc_deg: float, damage: float) -> void:
	if _dialogue_suspended:
		# 对话挂起期间假人冻结，挥击只播动作不结算伤害
		return
	if _boss_active:
		var hit_any := false
		if _in_arena_b1 and not _offering_minions.is_empty():
			# 二阶段献脸小假人：一击清掉，杀小假人不触发 Boss 顿帧
			for i in range(_offering_minions.size() - 1, -1, -1):
				var minion: Node2D = _offering_minions[i]
				var mpos: Vector2 = minion.global_position
				var to_m := mpos - origin
				var md := to_m.length()
				if md > reach + OFFERING_BODY_RADIUS:
					continue
				if md > 0.01 and dir.length_squared() > 0.0001:
					if dir.normalized().dot(to_m / md) < cos(deg_to_rad(half_arc_deg)):
						continue
				minion.destroy()
				hit_any = true
		# V7.2/V9：霸体招式（喜脸前摇/冲刺、怒脸前摇/砸地、定则扫击前摇/出招）不触发任何全局顿帧；
		# 非施法期只给更轻的 Boss 顿帧；阶段台词/击杀帧不触发顿帧。
		var boss_armored: bool = _boss.is_super_armored()
		if _boss.receive_attack(origin, dir, reach, half_arc_deg, damage):
			hit_any = true
			if not boss_armored and _boss_active and _mode == "play":
				_apply_hitstop(BOSS_HITSTOP_MS, BOSS_HITSTOP_SCALE)
		if hit_any:
			_play_sfx(_hit_player)
		return
	if _in_hall or _in_arena_b1:
		return
	var hit := false
	if _dummy.receive_attack(origin, dir, reach, half_arc_deg, damage):
		hit = true
	if _mask.receive_attack(origin, dir, reach, half_arc_deg, damage):
		hit = true
	if hit:
		_apply_hitstop()
		_play_sfx(_hit_player)


func _on_dummy_swing(origin: Vector2, dir: Vector2, reach: float, half_arc_deg: float, damage: float) -> void:
	if _player.receive_attack(origin, dir, reach, half_arc_deg, damage):
		_play_sfx(_hit_player)


func _on_player_died() -> void:
	if _seal_finale_active:
		return
	if _boss_active:
		_handle_boss_preview_loss()
		return
	Engine.time_scale = 1.0
	_hitstop_until_ms = 0
	_line_auto_close = 0.0
	_line_kind = ""
	_line_queue.clear()
	_dialogue_suspended = false
	_input_cooldown = 0.0
	_tip_t = 0.0
	_tip_text = ""
	_mode = "end"
	_notes_open = false
	_ui.set_notes_visible(false)
	_player.input_enabled = false
	_hint_text = ""
	_ui.set_hint("")
	_ui.hide_line()
	_ui.show_end(FAIL_TITLE, FAIL_SUBTITLE, "", "按 R 重玩")
	_dummy.process_mode = Node.PROCESS_MODE_DISABLED
	_mask.process_mode = Node.PROCESS_MODE_DISABLED


func _in_pool(pos: Vector2, scale: float) -> bool:
	var dx := (pos.x - POOL_CENTER.x) / (POOL_RADII.x * scale)
	var dy := (pos.y - POOL_CENTER.y) / (POOL_RADII.y * scale)
	return dx * dx + dy * dy <= 1.0


# —————————————————— 背景与场景绘制 ——————————————————

func _seed_scatter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261223
	_tufts.clear()
	_pebbles.clear()
	for i in range(420):
		var p := Vector2(rng.randf_range(14.0, 1906.0), rng.randf_range(272.0, 1072.0))
		if _in_pool(p, 1.25):
			continue
		var col := Color(0.24, 0.30, 0.17, 0.85) if i % 3 == 0 else Color(0.17, 0.23, 0.14, 0.85)
		_tufts.append({"pos": p, "col": col, "h": rng.randf_range(5.0, 11.0)})
	for i in range(60):
		var sp := Vector2(rng.randf_range(30.0, 1870.0), rng.randf_range(285.0, 1050.0))
		if _in_pool(sp, 1.05):
			continue
		_pebbles.append(sp)


func _draw() -> void:
	if _in_arena_b1:
		_draw_arena_b1()
		return
	if _in_hall:
		_draw_hall_interior()
		return
	draw_rect(Rect2(0.0, 0.0, WORLD_SIZE.x, WORLD_SIZE.y), COL_BG)
	draw_rect(Rect2(0.0, 0.0, WORLD_SIZE.x, 260.0), COL_SKY)
	# 月亮
	draw_circle(Vector2(1600.0, 96.0), 56.0, Color(0.78, 0.82, 0.76, 0.10))
	draw_circle(Vector2(1600.0, 96.0), 32.0, Color(0.88, 0.88, 0.80, 0.82))
	# 远山与屋顶剪影
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, 260.0), Vector2(0.0, 150.0), Vector2(220.0, 190.0), Vector2(430.0, 125.0),
		Vector2(660.0, 205.0), Vector2(900.0, 140.0), Vector2(1120.0, 200.0), Vector2(1360.0, 135.0),
		Vector2(1580.0, 195.0), Vector2(1780.0, 150.0), Vector2(1920.0, 180.0), Vector2(1920.0, 260.0)]),
		Color(0.045, 0.060, 0.070))
	_draw_roof(Vector2(1520.0, 238.0), 120.0, 58.0)
	_draw_roof(Vector2(1290.0, 248.0), 86.0, 40.0)
	_draw_roof(Vector2(560.0, 254.0), 92.0, 42.0)
	# 田块
	draw_rect(Rect2(0.0, 260.0, WORLD_SIZE.x, WORLD_SIZE.y - 260.0), COL_FIELD)
	# 田埂
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, 860.0), Vector2(0.0, 1000.0), Vector2(1920.0, 672.0), Vector2(1920.0, 540.0)]), COL_PATH)
	draw_line(Vector2(0.0, 860.0), Vector2(1920.0, 540.0), Color(0.24, 0.22, 0.17, 0.75), 3.0)
	draw_line(Vector2(0.0, 1000.0), Vector2(1920.0, 672.0), Color(0.11, 0.10, 0.08, 0.90), 4.0)
	# 草簇
	for t in _tufts:
		var p: Vector2 = t["pos"]
		var col: Color = t["col"]
		var h: float = t["h"]
		draw_line(p, p + Vector2(-2.0, -h), col, 1.6)
		draw_line(p + Vector2(2.0, 0.0), p + Vector2(3.0, -h * 0.8), col, 1.6)
	for sp in _pebbles:
		draw_circle(sp, 2.2, Color(0.20, 0.20, 0.19, 0.70))
	_draw_gate()
	_draw_locust_tree()
	if _highlight == "pool":
		_draw_pool_highlight()
	_draw_pool()
	_draw_pool_mist()
	if got_zao_hun_niang:
		_draw_dredge_fx()
	_draw_seal_arena()
	if _highlight == "seal":
		_draw_seal_altar_highlight()
	_draw_seal_altar()
	if _highlight == "notice":
		_draw_notice_highlight()
	_draw_notice()
	if _highlight == "chen":
		_draw_chen_highlight()
	_draw_chen()
	_draw_hall()
	_draw_hall_look_point()
	if _highlight == "hall":
		_draw_hall_highlight()
	if _highlight == "platform":
		_draw_high_platform_highlight()
	_draw_high_platform()
	_draw_dust()
	_label_centered("荒村", Vector2(135.0, 612.0), 22, Color(0.90, 0.84, 0.68, 0.90))
	_label_centered("老槐树", Vector2(TREE_POS.x, 530.0), 20, Color(0.80, 0.88, 0.68, 0.95))
	_label_centered("村口告示", Vector2(NOTICE_POS.x, NOTICE_POS.y - 96.0), 20, Color(0.95, 0.88, 0.70, 0.95))
	_label_centered("酒糟池", POOL_LABEL_POS, 20, Color(0.95, 0.82, 0.58, 0.95))
	_label_centered("祠堂门口", Vector2(HALL_POS.x + 132.0, 516.0), 20, Color(0.95, 0.82, 0.58, 0.95))


func _draw_gate() -> void:
	var wood := Color(0.24, 0.17, 0.10)
	draw_rect(Rect2(70.0, 680.0, 16.0, 180.0), wood)
	draw_rect(Rect2(196.0, 680.0, 16.0, 180.0), wood)
	draw_rect(Rect2(52.0, 664.0, 178.0, 14.0), wood)
	draw_colored_polygon(PackedVector2Array([
		Vector2(40.0, 664.0), Vector2(242.0, 664.0), Vector2(246.0, 654.0),
		Vector2(136.0, 622.0), Vector2(30.0, 654.0)]), Color(0.032, 0.042, 0.050))


## 村口老槐树：出生点旁的地标（只做场景绘制，不加交互）。
func _draw_locust_tree() -> void:
	var base := TREE_POS
	draw_circle(base + Vector2(4.0, 4.0), 34.0, Color(0.0, 0.0, 0.0, 0.26))
	# 树干与树根
	draw_colored_polygon(PackedVector2Array([
		base + Vector2(-15.0, 0.0), base + Vector2(-10.0, -106.0),
		base + Vector2(10.0, -108.0), base + Vector2(16.0, 0.0)]), Color(0.23, 0.16, 0.10))
	draw_line(base + Vector2(-5.0, -6.0), base + Vector2(2.0, -88.0), Color(0.34, 0.24, 0.15), 3.0)
	draw_line(base + Vector2(-12.0, -4.0), base + Vector2(-32.0, 6.0), Color(0.20, 0.14, 0.09), 5.0)
	draw_line(base + Vector2(12.0, -4.0), base + Vector2(34.0, 7.0), Color(0.20, 0.14, 0.09), 5.0)
	# 枝干
	draw_line(base + Vector2(-4.0, -92.0), base + Vector2(-42.0, -136.0), Color(0.22, 0.15, 0.09), 7.0)
	draw_line(base + Vector2(4.0, -96.0), base + Vector2(46.0, -140.0), Color(0.22, 0.15, 0.09), 7.0)
	# 层叠树冠
	var canopy := base + Vector2(0.0, -160.0)
	draw_circle(canopy, 74.0, Color(0.10, 0.19, 0.11))
	draw_circle(canopy + Vector2(-46.0, 16.0), 46.0, Color(0.10, 0.19, 0.11))
	draw_circle(canopy + Vector2(50.0, 10.0), 48.0, Color(0.10, 0.19, 0.11))
	draw_circle(canopy + Vector2(-8.0, -44.0), 48.0, Color(0.12, 0.23, 0.13))
	draw_circle(canopy + Vector2(-34.0, -10.0), 40.0, Color(0.14, 0.26, 0.15))
	draw_circle(canopy + Vector2(34.0, -22.0), 38.0, Color(0.13, 0.24, 0.14))
	draw_circle(canopy + Vector2(-18.0, -28.0), 22.0, Color(0.19, 0.32, 0.18))
	draw_circle(canopy + Vector2(28.0, -36.0), 16.0, Color(0.18, 0.30, 0.17))
	# 槐花点
	for i in range(12):
		var ang := float(i) * 0.7 + 0.4
		var rr := 22.0 + float((i * 17) % 42)
		var bp := canopy + Vector2(cos(ang) * rr, sin(ang) * rr * 0.72 - 8.0)
		draw_circle(bp, 3.0, Color(0.86, 0.84, 0.62, 0.72))


func _draw_roof(base: Vector2, w: float, h: float) -> void:
	draw_colored_polygon(PackedVector2Array([
		base + Vector2(-w * 0.5, 0.0), base + Vector2(0.0, -h), base + Vector2(w * 0.5, 0.0)]),
		Color(0.032, 0.042, 0.050))
	draw_rect(Rect2(base + Vector2(-w * 0.30, 0.0), Vector2(w * 0.60, 22.0)), Color(0.055, 0.065, 0.070))


func _draw_pool() -> void:
	var breath := 0.5 + 0.5 * sin(_pool_dyn_t * 1.5)
	draw_colored_polygon(_ellipse_points(POOL_CENTER, POOL_RADII + Vector2(26.0, 20.0), 44), Color(0.78, 0.56, 0.22, 0.10 + 0.04 * breath))
	draw_colored_polygon(_ellipse_points(POOL_CENTER, POOL_RADII + Vector2(12.0, 8.0), 44), Color(0.20, 0.15, 0.09, 0.95))
	draw_colored_polygon(_ellipse_points(POOL_CENTER, POOL_RADII, 44), Color(0.47, 0.33, 0.13, 1.0))
	draw_colored_polygon(_ellipse_points(POOL_CENTER + Vector2(0.0, 3.0), POOL_RADII * 0.86, 40), Color(0.56, 0.40, 0.15, 1.0))
	var glint := Vector2(sin(_pool_dyn_t * 0.85) * 10.0, cos(_pool_dyn_t * 0.65) * 4.0)
	draw_colored_polygon(_ellipse_points(POOL_CENTER + Vector2(-42.0, -32.0) + glint, Vector2(66.0, 28.0), 24), Color(0.80, 0.64, 0.32, 0.16 + 0.10 * breath))
	for i in range(3):
		var rp := fposmod(_pool_dyn_t * 0.32 + float(i) * 0.33, 1.0)
		var rc := POOL_CENTER + Vector2(-16.0 + float(i) * 24.0, 2.0 - float(i) * 9.0)
		var pts := _ellipse_points(rc, Vector2(22.0 + rp * 108.0, 7.0 + rp * 36.0), 30)
		pts.append(pts[0])
		draw_polyline(pts, Color(0.92, 0.78, 0.46, (1.0 - rp) * 0.26), 1.4)
	for i in range(6):
		var bp := fposmod(_pool_dyn_t * (0.38 + 0.04 * float(i)) + float(i) * 0.17, 1.0)
		var bc := POOL_CENTER + Vector2(sin(float(i) * 2.3) * 112.0, cos(float(i) * 1.7) * 56.0 - bp * 7.0)
		var br := (2.5 + 4.2 * bp) * (1.0 - 0.55 * smoothstep(0.82, 1.0, bp))
		var ba := sin(bp * PI) * 0.55
		draw_circle(bc, br, Color(0.94, 0.82, 0.52, ba))
		if bp > 0.84:
			draw_arc(bc, br + 4.0 * (bp - 0.84) / 0.16, 0.0, TAU, 14, Color(0.98, 0.88, 0.62, (1.0 - bp) * 2.2), 1.2)


func _draw_pool_highlight() -> void:
	draw_colored_polygon(_ellipse_points(POOL_CENTER, POOL_RADII + Vector2(46.0, 34.0), 48), Color(0.95, 0.82, 0.45, 0.12))


func _draw_pool_mist() -> void:
	for i in range(4):
		var ph := _pool_dyn_t * (0.6 + 0.15 * float(i)) + float(i) * 1.7
		var offset := Vector2(sin(ph) * 46.0, sin(ph * 0.7) * 12.0 - float(i % 2) * 18.0 - 8.0)
		var a := 0.10 + 0.05 * sin(ph * 1.3)
		var rad := Vector2(104.0 - float(i) * 12.0, 30.0 - float(i) * 3.0)
		draw_colored_polygon(_ellipse_points(POOL_CENTER + offset, rad, 26), Color(0.86, 0.84, 0.72, maxf(0.02, a)))
	draw_colored_polygon(_ellipse_points(POOL_CENTER, POOL_RADII + Vector2(30.0, 22.0), 44), Color(0.95, 0.85, 0.55, 0.10 + 0.05 * sin(_pool_dyn_t * 2.0)))


## VSlice-6 打捞演出：池面水纹/微光 + 小坛子浮出；只做绘制，不新增节点。
func _draw_dredge_fx() -> void:
	var k := clampf(_dredge_t, 0.0, 1.0)
	if _dredge_ripple_t >= 0.0:
		var rp := clampf(_dredge_ripple_t / 1.8, 0.0, 1.0)
		for i in range(3):
			var lag := maxf(0.0, rp - float(i) * 0.16)
			var r := Vector2(24.0 + lag * 160.0, 8.0 + lag * 58.0)
			var pts := _ellipse_points(POOL_JAR_POS + Vector2(0.0, 18.0), r, 36)
			pts.append(pts[0])
			draw_polyline(pts, Color(0.98, 0.88, 0.56, (1.0 - lag) * 0.55), 2.4)
	for i in range(3):
		var ph := fposmod(_pool_dyn_t * 0.85 + float(i) * 0.33, 1.0)
		var rad := Vector2(30.0 + ph * 52.0, 10.0 + ph * 18.0)
		draw_colored_polygon(_ellipse_points(POOL_JAR_POS + Vector2(0.0, 18.0), rad, 28), Color(0.98, 0.86, 0.52, (1.0 - ph) * 0.24))
	var shimmer := 0.5 + 0.5 * sin(_pool_dyn_t * 2.4)
	draw_colored_polygon(_ellipse_points(POOL_JAR_POS + Vector2(-6.0, 16.0), Vector2(58.0, 20.0), 28), Color(0.98, 0.88, 0.58, 0.08 + 0.05 * shimmer))
	if k < 1.0:
		var jar := POOL_JAR_POS + Vector2(0.0, (1.0 - k) * 24.0)
		var a := 0.35 + 0.65 * k
		draw_circle(jar + Vector2(6.0, 12.0), 15.0, Color(0.0, 0.0, 0.0, 0.25 * a))
		draw_rect(Rect2(jar.x - 4.0, jar.y - 24.0, 8.0, 8.0), Color(0.22, 0.14, 0.09, a))
		draw_rect(Rect2(jar.x - 9.0, jar.y - 28.0, 18.0, 5.0), Color(0.38, 0.26, 0.15, a))
		draw_colored_polygon(_ellipse_points(jar, Vector2(16.0, 17.0), 24), Color(0.34, 0.22, 0.12, a))
		draw_rect(Rect2(jar.x - 10.0, jar.y - 6.0, 20.0, 9.0), Color(0.66, 0.14, 0.11, 0.90 * a))
		draw_circle(jar + Vector2(-9.0, -4.0), 3.0, Color(0.86, 0.72, 0.44, 0.38 * a))
		if k > 0.45:
			var ta := clampf((k - 0.45) / 0.55, 0.0, 1.0)
			_label_centered("糟魂酿", jar + Vector2(0.0, -38.0), 18, Color(0.96, 0.86, 0.62, 0.95 * ta))
	else:
		draw_colored_polygon(_ellipse_points(POOL_JAR_POS + Vector2(0.0, 10.0), Vector2(22.0, 9.0), 24), Color(0.14, 0.10, 0.06, 0.62))
		draw_arc(POOL_JAR_POS + Vector2(0.0, 10.0), 18.0, 0.0, TAU, 20, Color(0.92, 0.78, 0.46, 0.25 + 0.10 * shimmer), 1.3)


## VSlice-7.1/7.2 封坛台预演场：池西北岸的梯形木台 + 石砖边界 + 临池矮栏 + 红布条，让战斗区和酒糟池在视觉上分开。
## V7.2 全部内部分缝/圆环/栏杆位置从 SEAL_ARENA_* 常量派生，不再写死旧坐标；只做绘制，不加碰撞体、不加转场。
func _seal_arena_edge_x(y: float, left_edge: bool) -> float:
	var top_y := SEAL_ARENA_TOP + 2.0
	var bottom_y := SEAL_ARENA_BOTTOM - 2.0
	var k := clampf((y - top_y) / (bottom_y - top_y), 0.0, 1.0)
	if left_edge:
		return lerpf(SEAL_ARENA_LEFT + 32.0, SEAL_ARENA_LEFT + 3.0, k)
	return lerpf(SEAL_ARENA_RIGHT - 32.0, SEAL_ARENA_RIGHT - 3.0, k)


func _draw_seal_arena() -> void:
	var stone := Color(0.31, 0.28, 0.24)
	var stone_light := Color(0.40, 0.36, 0.30)
	var stone_dark := Color(0.16, 0.14, 0.12)
	var deck := Color(0.25, 0.19, 0.13)
	var deck_alt := Color(0.28, 0.21, 0.14)
	var deck_dark := Color(0.13, 0.095, 0.065)
	var wood_post := Color(0.24, 0.17, 0.11)
	var wood_cap := Color(0.43, 0.32, 0.20)
	var wood_rail := Color(0.38, 0.27, 0.16)
	# 台底阴影：停在池岸外侧，与酒糟池留出清晰间隔
	draw_colored_polygon(PackedVector2Array([
		Vector2(SEAL_ARENA_LEFT - 22.0, SEAL_ARENA_BOTTOM + 6.0),
		Vector2(SEAL_ARENA_RIGHT + 22.0, SEAL_ARENA_BOTTOM + 6.0),
		Vector2(SEAL_ARENA_RIGHT + 32.0, SEAL_ARENA_BOTTOM + 24.0),
		Vector2(SEAL_ARENA_LEFT - 32.0, SEAL_ARENA_BOTTOM + 24.0)]), Color(0.0, 0.0, 0.0, 0.32))
	# 石砖外框
	var outer := PackedVector2Array([
		Vector2(SEAL_ARENA_LEFT + 22.0, SEAL_ARENA_TOP - 8.0),
		Vector2(SEAL_ARENA_RIGHT - 22.0, SEAL_ARENA_TOP - 8.0),
		Vector2(SEAL_ARENA_RIGHT + 8.0, SEAL_ARENA_BOTTOM + 8.0),
		Vector2(SEAL_ARENA_LEFT - 8.0, SEAL_ARENA_BOTTOM + 8.0)])
	draw_colored_polygon(outer, stone)
	draw_line(Vector2(SEAL_ARENA_LEFT + 22.0, SEAL_ARENA_TOP - 8.0), Vector2(SEAL_ARENA_RIGHT - 22.0, SEAL_ARENA_TOP - 8.0), stone_light, 2.0)
	var outer_closed := PackedVector2Array([outer[0], outer[1], outer[2], outer[3], outer[0]])
	draw_polyline(outer_closed, stone_dark, 3.0)
	# 木台内框：逐行铺板，沿梯形收边
	var inner_top := SEAL_ARENA_TOP + 2.0
	var inner_bottom := SEAL_ARENA_BOTTOM - 2.0
	var inner := PackedVector2Array([
		Vector2(_seal_arena_edge_x(inner_top, true), inner_top),
		Vector2(_seal_arena_edge_x(inner_top, false), inner_top),
		Vector2(_seal_arena_edge_x(inner_bottom, false), inner_bottom),
		Vector2(_seal_arena_edge_x(inner_bottom, true), inner_bottom)])
	draw_colored_polygon(inner, deck)
	var row_step := inner_bottom - inner_top
	var row_ys := [
		inner_top,
		inner_top + row_step * (20.0 / 140.0),
		inner_top + row_step * (42.0 / 140.0),
		inner_top + row_step * (65.0 / 140.0),
		inner_top + row_step * (88.0 / 140.0),
		inner_top + row_step * (112.0 / 140.0),
		inner_bottom]
	for i in range(row_ys.size() - 1):
		var ya: float = row_ys[i]
		var yb: float = row_ys[i + 1]
		if i % 2 == 1:
			draw_colored_polygon(PackedVector2Array([
				Vector2(_seal_arena_edge_x(ya, true), ya),
				Vector2(_seal_arena_edge_x(ya, false), ya),
				Vector2(_seal_arena_edge_x(yb, false), yb),
				Vector2(_seal_arena_edge_x(yb, true), yb)]), deck_alt)
		draw_line(Vector2(_seal_arena_edge_x(yb, true), yb), Vector2(_seal_arena_edge_x(yb, false), yb), deck_dark, 1.5)
	for i in range(1, 8):
		var f := float(i) / 8.0
		var xt := lerpf(SEAL_ARENA_LEFT + 32.0, SEAL_ARENA_RIGHT - 32.0, f)
		var xb := lerpf(SEAL_ARENA_LEFT + 3.0, SEAL_ARENA_RIGHT - 3.0, f)
		draw_line(Vector2(xt, inner_top), Vector2(xb, inner_bottom), Color(0.13, 0.095, 0.065, 0.55), 1.5)
	var inner_closed := PackedVector2Array([inner[0], inner[1], inner[2], inner[3], inner[0]])
	draw_polyline(inner_closed, deck_dark, 2.0)
	# 石砖边界分缝：上下边与左右斜边
	for i in range(1, 8):
		var f := float(i) / 8.0
		var top_x := lerpf(SEAL_ARENA_LEFT + 22.0, SEAL_ARENA_RIGHT - 22.0, f)
		draw_line(Vector2(top_x, SEAL_ARENA_TOP - 8.0), Vector2(top_x, SEAL_ARENA_TOP + 2.0), stone_dark, 1.5)
		var bottom_x := lerpf(SEAL_ARENA_LEFT - 8.0, SEAL_ARENA_RIGHT + 8.0, f)
		draw_line(Vector2(bottom_x, SEAL_ARENA_BOTTOM - 2.0), Vector2(bottom_x, SEAL_ARENA_BOTTOM + 8.0), stone_dark, 1.5)
	for i in range(1, 4):
		var f := float(i) / 4.0
		var y := lerpf(SEAL_ARENA_TOP - 8.0, SEAL_ARENA_BOTTOM + 8.0, f)
		var k := (y - inner_top) / (inner_bottom - inner_top)
		var outer_l := lerpf(SEAL_ARENA_LEFT + 22.0, SEAL_ARENA_LEFT - 8.0, k)
		var outer_r := lerpf(SEAL_ARENA_RIGHT - 22.0, SEAL_ARENA_RIGHT + 8.0, k)
		draw_line(Vector2(outer_l, y), Vector2(_seal_arena_edge_x(y, true), y), stone_dark, 1.5)
		draw_line(Vector2(_seal_arena_edge_x(y, false), y), Vector2(outer_r, y), stone_dark, 1.5)
	# 木台中央浅色圆环：提示预演场范围，不参与任何判定；位置随场地整体平移
	var ring_center := Vector2((SEAL_ARENA_LEFT + SEAL_ARENA_RIGHT) * 0.5 + 43.0, SEAL_ARENA_TOP + 82.0)
	var ring := _ellipse_points(ring_center, Vector2(104.0, 28.0), 36)
	ring.append(ring[0])
	draw_polyline(ring, Color(0.82, 0.66, 0.40, 0.18), 2.0)
	# 临池矮栏：只围战斗区南侧（池沿），左前方留出祭台入口；红布条标记临时预演场
	var rail_y := SEAL_ARENA_BOTTOM - 4.0
	var post_xs := [SEAL_ARENA_LEFT + 160.0, SEAL_ARENA_LEFT + 236.0, SEAL_ARENA_LEFT + 312.0, SEAL_ARENA_RIGHT - 28.0]
	draw_line(Vector2(post_xs[0], rail_y + 3.0), Vector2(post_xs[post_xs.size() - 1], rail_y + 3.0), Color(0.0, 0.0, 0.0, 0.28), 7.0)
	draw_line(Vector2(post_xs[0], rail_y - 24.0), Vector2(post_xs[post_xs.size() - 1], rail_y - 24.0), wood_rail, 4.0)
	draw_line(Vector2(post_xs[0], rail_y - 13.0), Vector2(post_xs[post_xs.size() - 1], rail_y - 13.0), deck_dark, 3.0)
	for i in range(post_xs.size()):
		var px: float = float(post_xs[i])
		draw_rect(Rect2(px - 5.0, rail_y - 32.0, 10.0, 34.0), wood_post)
		draw_rect(Rect2(px - 5.0, rail_y - 32.0, 3.0, 34.0), wood_rail)
		draw_rect(Rect2(px - 7.0, rail_y - 37.0, 14.0, 6.0), wood_cap)
		if i == 1 or i == 2:
			draw_rect(Rect2(px + 5.0, rail_y - 26.0, 6.0, 13.0), Color(0.62, 0.16, 0.13, 0.95))
			draw_line(Vector2(px + 8.0, rail_y - 26.0), Vector2(px + 10.0, rail_y - 17.0), Color(0.52, 0.13, 0.11, 0.95), 2.5)


## VSlice-7 封坛台：池北侧预演场上的小地标/光圈，只在二段跳上高台并确认台词后高亮可交互。
func _draw_seal_altar_highlight() -> void:
	var p := SEAL_ALTAR_POS
	var pulse := 0.5 + 0.5 * sin(_fx_t * 3.0)
	var c := p + Vector2(0.0, 10.0)
	draw_colored_polygon(_ellipse_points(c, Vector2(88.0, 36.0), 40), Color(0.96, 0.80, 0.42, 0.11 + 0.06 * pulse))
	var ring := _ellipse_points(c, Vector2(84.0, 33.0), 40)
	ring.append(ring[0])
	draw_polyline(ring, Color(0.98, 0.84, 0.48, 0.38 + 0.24 * pulse), 2.5)
	var inner := _ellipse_points(c, Vector2(64.0, 24.0), 34)
	inner.append(inner[0])
	draw_polyline(inner, Color(0.98, 0.84, 0.48, 0.18 + 0.14 * pulse), 1.8)
	for i in range(4):
		var a := _fx_t * 0.9 + float(i) * TAU / 4.0
		var sp := c + Vector2(cos(a) * 68.0, sin(a) * 26.0)
		draw_circle(sp, 2.5, Color(0.98, 0.88, 0.56, 0.55 + 0.25 * pulse))


func _draw_seal_altar() -> void:
	var label_col := Color(0.98, 0.86, 0.56, 0.98) if _highlight == "seal" else Color(0.84, 0.76, 0.58, 0.92)
	_draw_seal_altar_at(SEAL_ALTAR_POS, label_col)


## 封坛台祭台/酒坛/红布封口/供碗绘制；村口入口与 arena_b1 固定坛位共用，show_label=false 时不画头顶文字。
func _draw_seal_altar_at(p: Vector2, label_col: Color, show_label: bool = true) -> void:
	var wood := Color(0.23, 0.16, 0.10)
	var wood_light := Color(0.40, 0.29, 0.17)
	var wood_dark := Color(0.14, 0.10, 0.07)
	# 台基与木案
	draw_colored_polygon(_ellipse_points(p + Vector2(0.0, 16.0), Vector2(48.0, 17.0), 28), Color(0.0, 0.0, 0.0, 0.28))
	draw_rect(Rect2(p.x - 50.0, p.y - 2.0, 100.0, 16.0), Color(0.20, 0.17, 0.14))
	draw_rect(Rect2(p.x - 56.0, p.y - 10.0, 112.0, 9.0), wood)
	draw_rect(Rect2(p.x - 56.0, p.y - 10.0, 112.0, 3.0), wood_light)
	for i in range(4):
		var lx := p.x - 42.0 + float(i) * 28.0
		draw_line(Vector2(lx, p.y - 5.0), Vector2(lx + 12.0, p.y - 5.0), wood_dark, 2.0)
	# 酒坛与红布封口
	var jar := p + Vector2(0.0, -36.0)
	draw_colored_polygon(_ellipse_points(jar, Vector2(24.0, 28.0), 28), Color(0.27, 0.18, 0.12))
	draw_colored_polygon(_ellipse_points(jar + Vector2(-7.0, -4.0), Vector2(12.0, 18.0), 20), Color(0.36, 0.25, 0.16, 0.55))
	draw_rect(Rect2(jar.x - 11.0, jar.y - 34.0, 22.0, 9.0), Color(0.33, 0.22, 0.13))
	draw_rect(Rect2(jar.x - 27.0, jar.y - 40.0, 54.0, 11.0), Color(0.58, 0.13, 0.11))
	draw_rect(Rect2(jar.x - 27.0, jar.y - 40.0, 54.0, 3.0), Color(0.74, 0.22, 0.17))
	draw_colored_polygon(PackedVector2Array([
		Vector2(jar.x - 25.0, jar.y - 29.0), Vector2(jar.x - 18.0, jar.y - 29.0), Vector2(jar.x - 23.0, jar.y - 15.0)]), Color(0.54, 0.12, 0.10))
	draw_colored_polygon(PackedVector2Array([
		Vector2(jar.x + 25.0, jar.y - 29.0), Vector2(jar.x + 18.0, jar.y - 29.0), Vector2(jar.x + 22.0, jar.y - 15.0)]), Color(0.54, 0.12, 0.10))
	draw_line(Vector2(jar.x - 24.0, jar.y - 30.0), Vector2(jar.x + 24.0, jar.y - 30.0), Color(0.78, 0.62, 0.32), 2.0)
	# 交叉封条
	draw_rect(Rect2(jar.x - 7.0, jar.y - 12.0, 14.0, 24.0), Color(0.82, 0.74, 0.50))
	draw_line(Vector2(jar.x, jar.y - 8.0), Vector2(jar.x, jar.y + 8.0), Color(0.42, 0.12, 0.10), 2.0)
	draw_line(Vector2(jar.x - 4.0, jar.y - 3.0), Vector2(jar.x + 4.0, jar.y - 3.0), Color(0.42, 0.12, 0.10), 1.5)
	# 两侧小供碗
	draw_rect(Rect2(p.x - 42.0, p.y - 18.0, 16.0, 7.0), Color(0.44, 0.37, 0.24))
	draw_rect(Rect2(p.x + 26.0, p.y - 18.0, 16.0, 7.0), Color(0.44, 0.37, 0.24))
	if show_label:
		_label_centered(SEAL_LABEL, Vector2(p.x, p.y - 94.0), 20, label_col)


## VSlice-6.3 高台：池东侧木架高台，高 118px；高亮与顶面都读 _platform_deck_rect()，与落地投影严格对齐。
func _draw_high_platform_highlight() -> void:
	var p := HIGH_PLATFORM_POS
	var deck := _platform_deck_rect()
	var pulse := 0.5 + 0.5 * sin(_fx_t * 2.8)
	draw_colored_polygon(_ellipse_points(Vector2(p.x, p.y + 8.0), Vector2(118.0, 38.0), 32), Color(0.98, 0.82, 0.45, 0.10 + 0.05 * pulse))
	draw_colored_polygon(_ellipse_points(deck.get_center(), Vector2(deck.size.x * 0.58, deck.size.y * 0.58), 28), Color(0.98, 0.86, 0.52, 0.10 + 0.06 * pulse))


func _draw_high_platform() -> void:
	var p := HIGH_PLATFORM_POS
	var deck := _platform_deck_rect()
	var deck_top := deck.position.y
	var deck_bottom := deck.end.y
	var wood := Color(0.25, 0.17, 0.10)
	var wood_light := Color(0.38, 0.27, 0.16)
	var wood_dark := Color(0.16, 0.11, 0.07)
	draw_colored_polygon(_ellipse_points(Vector2(p.x, p.y + 8.0), Vector2(112.0, 25.0), 30), Color(0.0, 0.0, 0.0, 0.30))
	draw_rect(Rect2(p.x - 104.0, p.y + 2.0, 32.0, 10.0), Color(0.17, 0.16, 0.14))
	draw_rect(Rect2(p.x + 72.0, p.y + 2.0, 32.0, 10.0), Color(0.17, 0.16, 0.14))
	var leg_top := deck_bottom - 4.0
	var rear_leg_h := maxf(12.0, (p.y - 12.0) - leg_top)
	draw_rect(Rect2(p.x - 78.0, leg_top, 13.0, rear_leg_h), wood_dark)
	draw_rect(Rect2(p.x + 65.0, leg_top, 13.0, rear_leg_h), wood_dark)
	draw_line(Vector2(p.x - 68.0, deck_bottom - 6.0), Vector2(p.x + 68.0, p.y - 8.0), Color(0.20, 0.14, 0.09), 4.0)
	draw_line(Vector2(p.x + 68.0, deck_bottom - 6.0), Vector2(p.x - 68.0, p.y - 8.0), Color(0.20, 0.14, 0.09), 4.0)
	var post_h := (p.y + 6.0) - leg_top
	draw_rect(Rect2(p.x - 95.0, leg_top, 12.0, post_h), wood)
	draw_rect(Rect2(p.x + 83.0, leg_top, 12.0, post_h), wood)
	# 可视顶面：与落地投影同尺寸（204×48），脚底落在投影内任意点都在木台内
	draw_rect(deck, wood)
	draw_rect(Rect2(deck.position.x, deck_top, deck.size.x, 5.0), wood_light)
	for i in range(5):
		var lx := deck.position.x + deck.size.x * (float(i + 1) / 6.0)
		draw_line(Vector2(lx, deck_top + 7.0), Vector2(lx, deck_bottom - 4.0), wood_dark, 2.0)
	draw_line(Vector2(deck.position.x + 4.0, deck_top + deck.size.y * 0.5), Vector2(deck.end.x - 4.0, deck_top + deck.size.y * 0.5), Color(0.20, 0.14, 0.09, 0.85), 2.0)
	draw_rect(Rect2(deck.position.x, deck_bottom, deck.size.x, 7.0), wood_dark)
	var ladder_bottom_a := Vector2(p.x - 112.0, p.y + 4.0)
	var ladder_top_a := Vector2(p.x - 100.0, deck_bottom - 4.0)
	var ladder_bottom_b := Vector2(p.x - 86.0, p.y + 4.0)
	var ladder_top_b := Vector2(p.x - 74.0, deck_bottom - 4.0)
	draw_line(ladder_bottom_a, ladder_top_a, wood_light, 4.0)
	draw_line(ladder_bottom_b, ladder_top_b, wood_light, 4.0)
	for i in range(4):
		var f := (float(i) + 0.7) / 4.4
		draw_line(ladder_bottom_a.lerp(ladder_top_a, f), ladder_bottom_b.lerp(ladder_top_b, f), wood, 3.0)
	_label_centered("高台", Vector2(p.x, deck_top - 36.0), 20, Color(0.95, 0.82, 0.58, 0.95))


## VSlice-8 独立战斗场景 arena_b1：1280×720 单屏暗色封坛厅，含后墙、封坛台、石砖地面、边界矮栏、火把与尘土层。
## 只做绘制；玩家边界由 ARENA_B1_WALK_BOUNDS 限制，Boss 边界由 ARENA_B1_BOSS_BOUNDS 限制（同祠堂式场景切换）。
func _draw_arena_b1() -> void:
	var room := ARENA_B1_ROOM
	var wall_bottom := 420.0
	# 暗色底/后墙/顶部压边
	draw_rect(room, Color(0.038, 0.040, 0.050))
	draw_rect(Rect2(room.position.x, room.position.y, room.size.x, wall_bottom - room.position.y), Color(0.070, 0.064, 0.072))
	draw_rect(Rect2(room.position.x, room.position.y, room.size.x, 22.0), Color(0.026, 0.028, 0.036))
	# 后墙砖缝
	for i in range(5):
		var ly := room.position.y + 54.0 + float(i) * 40.0
		draw_line(Vector2(room.position.x, ly), Vector2(room.end.x, ly), Color(0.045, 0.042, 0.050, 0.75), 2.0)
	for i in range(16):
		var lx := room.position.x + float(i) * 84.0 + (0.0 if i % 2 == 0 else 42.0)
		draw_line(Vector2(lx, room.position.y + 22.0), Vector2(lx, wall_bottom - 42.0), Color(0.046, 0.042, 0.049, 0.55), 1.5)
	# 两侧立柱与横梁
	for px in [room.position.x + 36.0, room.end.x - 36.0]:
		draw_rect(Rect2(px - 15.0, room.position.y + 22.0, 30.0, wall_bottom - room.position.y - 22.0), Color(0.058, 0.050, 0.048))
		draw_rect(Rect2(px - 15.0, room.position.y + 22.0, 30.0, wall_bottom - room.position.y - 22.0), Color(0.17, 0.13, 0.10), false, 2.0)
		draw_rect(Rect2(px - 22.0, wall_bottom - 34.0, 44.0, 14.0), Color(0.085, 0.070, 0.058))
	draw_line(Vector2(room.position.x, wall_bottom - 26.0), Vector2(room.end.x, wall_bottom - 26.0), Color(0.18, 0.13, 0.09), 5.0)
	draw_line(Vector2(room.position.x, wall_bottom - 22.0), Vector2(room.end.x, wall_bottom - 22.0), Color(0.085, 0.068, 0.056), 3.0)
	# 匾额：封坛预演场（放在左墙，避开顶部 Boss 血条与结束卡标题）
	draw_rect(Rect2(220.0, 295.0, 260.0, 44.0), Color(0.11, 0.085, 0.062))
	draw_rect(Rect2(220.0, 295.0, 260.0, 44.0), Color(0.58, 0.44, 0.24), false, 2.0)
	_label_centered("封坛预演场", Vector2(350.0, 325.0), 24, Color(0.93, 0.84, 0.62, 0.98))
	# 墙上两支火把（暖光弱闪）
	var flick := 0.88 + 0.12 * sin(_fx_t * 3.4)
	for tx in [610.0, 990.0]:
		draw_circle(Vector2(tx, 304.0), 86.0, Color(1.0, 0.60, 0.28, 0.040 * flick))
		draw_circle(Vector2(tx, 304.0), 40.0, Color(1.0, 0.66, 0.32, 0.075 * flick))
		draw_rect(Rect2(tx - 3.0, 304.0, 6.0, 28.0), Color(0.26, 0.18, 0.11))
		draw_rect(Rect2(tx - 12.0, 300.0, 24.0, 7.0), Color(0.34, 0.25, 0.15))
		draw_circle(Vector2(tx, 292.0), 8.0 * flick, Color(1.0, 0.72, 0.32, 0.92))
		draw_circle(Vector2(tx, 295.0), 4.0, Color(1.0, 0.90, 0.64, 0.95))
	# 地面（略抬亮度，保证暗场景下石砖分缝/边界/围栏可辨）
	draw_rect(Rect2(room.position.x, wall_bottom, room.size.x, room.end.y - wall_bottom), Color(0.125, 0.106, 0.092))
	# 地面透视与石砖分缝
	for i in range(11):
		var f := float(i) / 10.0
		var top_x := lerpf(room.position.x, room.end.x, f)
		var bot_x := 800.0 + (top_x - 800.0) * 1.42
		draw_line(Vector2(top_x, wall_bottom + 6.0), Vector2(bot_x, room.end.y), Color(0.070, 0.060, 0.052, 0.85), 2.0)
	for i in range(1, 7):
		var ly2 := wall_bottom + float(i) * 68.0
		draw_line(Vector2(room.position.x, ly2), Vector2(room.end.x, ly2), Color(0.070, 0.060, 0.052, 0.60), 2.0)
	# 场地中心圆环
	var ring := _ellipse_points(ARENA_B1_RING_CENTER, Vector2(400.0, 138.0), 48)
	ring.append(ring[0])
	draw_polyline(ring, Color(0.82, 0.66, 0.40, 0.30), 3.0)
	var ring2 := _ellipse_points(ARENA_B1_RING_CENTER, Vector2(290.0, 98.0), 40)
	ring2.append(ring2[0])
	draw_polyline(ring2, Color(0.82, 0.66, 0.40, 0.16), 2.0)
	# 场地边界：石框 + 三面矮栏（左/右/南），与玩家可行走边界留出视觉间隔
	draw_rect(Rect2(230.0, 410.0, 1140.0, 404.0), Color(0.055, 0.050, 0.052))
	draw_rect(Rect2(234.0, 414.0, 1132.0, 396.0), Color(0.17, 0.14, 0.11), false, 4.0)
	_draw_arena_fence(Vector2(232.0, 438.0), Vector2(232.0, 806.0))
	_draw_arena_fence(Vector2(1368.0, 438.0), Vector2(1368.0, 806.0))
	_draw_arena_fence(Vector2(232.0, 812.0), Vector2(1368.0, 812.0))
	# 后墙底部封坛台与酒坛位（arena 内不重复画“封坛台”文本，避免与顶部 Boss 血条/匾额拥挤）
	_draw_seal_altar_at(ARENA_B1_ALTAR_POS, Color(0.94, 0.84, 0.60, 0.96), false)
	if _boss_phase_two:
		# 画在地面/边界/祭台之后，保证暗红裂纹不被后画的场地底板盖住
		_draw_arena_phase2_overlay(room, wall_bottom)
	_draw_arena_b1_platform()
	if _moon_warning_active:
		_draw_moon_screen_warning(room)
	_draw_dust()


func _draw_arena_b1_platform() -> void:
	var deck := Rect2(
		ARENA_B1_PLATFORM_FOOTPRINT.position.x,
		ARENA_B1_PLATFORM_FOOTPRINT.position.y + PLAYER_FOOT_LOCAL_Y - ARENA_B1_PLATFORM_HEIGHT,
		ARENA_B1_PLATFORM_FOOTPRINT.size.x,
		ARENA_B1_PLATFORM_FOOTPRINT.size.y)
	var pulse := 0.5 + 0.5 * sin(_fx_t * 2.2)
	draw_rect(Rect2(deck.position.x + 12.0, deck.position.y + deck.size.y, 16.0, ARENA_B1_PLATFORM_HEIGHT - deck.size.y + 8.0), Color(0.24, 0.16, 0.10))
	draw_rect(Rect2(deck.end.x - 28.0, deck.position.y + deck.size.y, 16.0, ARENA_B1_PLATFORM_HEIGHT - deck.size.y + 8.0), Color(0.24, 0.16, 0.10))
	draw_rect(deck, Color(0.34, 0.24, 0.14))
	draw_rect(Rect2(deck.position.x, deck.position.y, deck.size.x, 8.0), Color(0.86, 0.72, 0.44, 0.75 + 0.20 * pulse))
	draw_rect(deck, Color(0.95, 0.82, 0.52, 0.10 + 0.12 * pulse), false, 3.0)
	for i in range(4):
		var lx := deck.position.x + 18.0 + float(i) * 56.0
		draw_line(Vector2(lx, deck.position.y + deck.size.y), Vector2(lx + 10.0, deck.position.y + ARENA_B1_PLATFORM_HEIGHT + 12.0), Color(0.16, 0.10, 0.07), 3.0)
	var tip := "二段跳上高台" if _boss.get("phase") == 3 else "高台"
	_label_centered(tip, Vector2(deck.get_center().x, deck.position.y - 20.0), 17, Color(0.96, 0.84, 0.58, 0.92))


func _draw_moon_screen_warning(room: Rect2) -> void:
	var pulse := 0.5 + 0.5 * sin(_fx_t * 12.0)
	var col := Color(0.96, 0.24, 0.18, 0.35 + 0.35 * pulse)
	draw_rect(room, col, false, 10.0)
	_label_centered("第二个月亮 · 二段跳上高台", Vector2(room.get_center().x, room.position.y + 62.0), 22, Color(1.0, 0.52, 0.40, 0.96))


## 二阶段定则场地表现：整体略暗并出现从中央圆环扩散的暗红裂纹与红边（只做表现，不改碰撞）。
func _draw_arena_phase2_overlay(room: Rect2, wall_bottom: float) -> void:
	draw_rect(Rect2(room.position.x, room.position.y, room.size.x, room.end.y - room.position.y), Color(0.08, 0.012, 0.018, 0.14))
	draw_rect(Rect2(room.position.x, wall_bottom, room.size.x, room.end.y - wall_bottom), Color(0.18, 0.025, 0.028, 0.14))
	var pulse := 0.62 + 0.38 * sin(_fx_t * 4.2)
	var c := ARENA_B1_RING_CENTER
	for i in range(8):
		var ang := TAU * float(i) / 8.0 + 0.28
		var p0 := c + Vector2(cos(ang) * 74.0, sin(ang) * 26.0)
		var p1 := c + Vector2(cos(ang + 0.14) * 420.0, sin(ang + 0.14) * 142.0)
		var p2 := c + Vector2(cos(ang - 0.10) * 560.0, sin(ang - 0.10) * 204.0)
		draw_polyline(PackedVector2Array([p0, p1, p2]), Color(0.78, 0.15, 0.13, 0.28 * pulse), 2.4)
	var red_ring := _ellipse_points(c, Vector2(404.0, 140.0), 48)
	red_ring.append(red_ring[0])
	draw_polyline(red_ring, Color(0.88, 0.24, 0.18, 0.46 * pulse), 3.5)
	var red_ring2 := _ellipse_points(c, Vector2(292.0, 100.0), 40)
	red_ring2.append(red_ring2[0])
	draw_polyline(red_ring2, Color(0.88, 0.30, 0.20, 0.24 * pulse), 2.0)
	draw_rect(Rect2(room.position.x + 7.0, room.position.y + 7.0, room.size.x - 14.0, room.size.y - 14.0), Color(0.66, 0.12, 0.10, 0.20 * pulse), false, 10.0)


## 献脸小假人：从场地边缘慢速走向 Boss；一击可清，带一只小血条与“献脸小假人”标签。
class OfferingMinion extends Node2D:
	signal arrived(minion: Node2D, at_pos: Vector2)
	signal killed(minion: Node2D, at_pos: Vector2)
	var target: Node2D = null
	var bounds: Rect2 = Rect2()
	var speed: float = 110.0
	var reach_radius: float = 48.0
	var bob_phase: float = 0.0
	var alive: bool = true
	var _fx_t: float = 0.0
	var _font: Font

	func _ready() -> void:
		_font = SystemFont.new()
		_font.font_names = PackedStringArray(["Microsoft YaHei", "微软雅黑", "SimHei", "PingFang SC", "Noto Sans CJK SC", "WenQuanYi Zen Hei"])

	func setup(t: Node2D, b: Rect2, spd: float, reach: float, bob: float) -> void:
		target = t
		bounds = b
		speed = spd
		reach_radius = reach
		bob_phase = bob

	func _physics_process(delta: float) -> void:
		_fx_t += delta
		queue_redraw()
		if not alive or target == null or not is_instance_valid(target):
			return
		var to_boss := target.global_position - global_position
		var dist := to_boss.length()
		var step := speed * delta
		if dist <= reach_radius or (dist > 0.01 and step >= dist - reach_radius):
			deliver()
			return
		if dist > 0.01:
			var p: Vector2 = global_position + to_boss / dist * step
			if bounds.size.x > 0.0 and bounds.size.y > 0.0:
				p.x = clampf(p.x, bounds.position.x, bounds.end.x)
				p.y = clampf(p.y, bounds.position.y, bounds.end.y)
			global_position = p

	func deliver() -> void:
		if not alive:
			return
		alive = false
		var at_pos := global_position
		arrived.emit(self, at_pos)
		queue_free()

	func destroy() -> void:
		if not alive:
			return
		alive = false
		var at_pos := global_position
		killed.emit(self, at_pos)
		queue_free()

	func _draw() -> void:
		var bob := sin(_fx_t * 6.0 + bob_phase) * 1.4
		draw_circle(Vector2(0.0, 2.0), 11.0, Color(0.0, 0.0, 0.0, 0.32))
		draw_rect(Rect2(-9.0, -24.0 + bob, 18.0, 24.0), Color(0.36, 0.25, 0.18))
		draw_rect(Rect2(-9.0, -4.0 + bob, 18.0, 4.0), Color(0.14, 0.10, 0.08))
		draw_line(Vector2(-7.0, -19.0 + bob), Vector2(7.0, -12.0 + bob), Color(0.74, 0.18, 0.14, 0.92), 3.0)
		draw_line(Vector2(7.0, -19.0 + bob), Vector2(-7.0, -12.0 + bob), Color(0.74, 0.18, 0.14, 0.76), 2.0)
		var mask_c := Vector2(0.0, -32.0 + bob)
		draw_circle(mask_c + Vector2(1.0, 1.5), 11.0, Color(0.0, 0.0, 0.0, 0.24))
		draw_circle(mask_c, 10.5, Color(0.86, 0.81, 0.68))
		draw_arc(mask_c, 10.5, 0.0, TAU, 18, Color(0.48, 0.18, 0.15, 0.95), 2.0)
		draw_circle(mask_c + Vector2(-4.0, -2.0), 1.4, Color(0.12, 0.09, 0.09))
		draw_circle(mask_c + Vector2(4.0, -2.0), 1.4, Color(0.12, 0.09, 0.09))
		draw_arc(mask_c + Vector2(0.0, 2.0), 4.5, 0.1, PI - 0.1, 10, Color(0.66, 0.16, 0.13), 1.8)
		var bar_y := -56.0 + bob
		draw_rect(Rect2(-15.0, bar_y - 2.0, 30.0, 6.0), Color(0.04, 0.03, 0.03, 0.88))
		draw_rect(Rect2(-13.0, bar_y, 26.0, 2.0), Color(0.84, 0.28, 0.23, 0.96))
		if _font != null:
			var text := "献脸小假人"
			var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			draw_string(_font, Vector2(-w * 0.5, bar_y - 7.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.96, 0.76, 0.58, 0.96))


func _draw_arena_fence(a: Vector2, b: Vector2) -> void:
	var wood := Color(0.25, 0.17, 0.10)
	var wood_light := Color(0.40, 0.29, 0.17)
	var wood_dark := Color(0.14, 0.10, 0.07)
	draw_line(a + Vector2(2.0, 4.0), b + Vector2(2.0, 4.0), Color(0.0, 0.0, 0.0, 0.30), 8.0)
	draw_line(a, b, wood, 6.0)
	draw_line(a + Vector2(0.0, -3.0), b + Vector2(0.0, -3.0), wood_light, 2.0)
	var seg_len := a.distance_to(b)
	var posts := int(seg_len / 150.0) + 1
	for i in range(posts + 1):
		var k := float(i) / float(max(1, posts))
		var p := a.lerp(b, k)
		draw_rect(Rect2(p.x - 6.0, p.y - 34.0, 12.0, 40.0), wood)
		draw_rect(Rect2(p.x - 6.0, p.y - 34.0, 4.0, 40.0), wood_light)
		draw_rect(Rect2(p.x - 9.0, p.y - 40.0, 18.0, 7.0), wood_dark)
		if i % 2 == 1:
			draw_rect(Rect2(p.x - 7.0, p.y - 26.0, 14.0, 15.0), Color(0.62, 0.16, 0.13, 0.95))
			draw_line(Vector2(p.x, p.y - 26.0), Vector2(p.x + 3.0, p.y - 14.0), Color(0.50, 0.12, 0.10, 0.95), 2.0)


func _draw_notice_highlight() -> void:
	var c := NOTICE_POS + Vector2(0.0, -50.0)
	draw_colored_polygon(_ellipse_points(c, Vector2(84.0, 68.0), 36), Color(0.95, 0.82, 0.45, 0.10))
	draw_colored_polygon(_ellipse_points(c, Vector2(60.0, 50.0), 36), Color(0.95, 0.82, 0.45, 0.08))


func _draw_chen_highlight() -> void:
	var c := CHEN_POS + Vector2(0.0, -8.0)
	draw_colored_polygon(_ellipse_points(c, Vector2(46.0, 54.0), 28), Color(0.95, 0.82, 0.45, 0.16))


func _draw_notice() -> void:
	var x := NOTICE_POS.x
	var y := NOTICE_POS.y
	draw_rect(Rect2(x - 5.0, y - 30.0, 10.0, 54.0), Color(0.25, 0.18, 0.11))
	draw_rect(Rect2(x - 42.0, y - 78.0, 84.0, 56.0), Color(0.21, 0.15, 0.09))
	draw_rect(Rect2(x - 42.0, y - 78.0, 84.0, 4.0), Color(0.36, 0.27, 0.16))
	draw_rect(Rect2(x - 34.0, y - 71.0, 68.0, 42.0), Color(0.84, 0.79, 0.64))
	for i in range(3):
		var lw := 54.0 - float(i) * 9.0
		draw_rect(Rect2(x - 27.0, y - 64.0 + float(i) * 10.0, lw, 2.5), Color(0.25, 0.21, 0.16, 0.85))
	draw_circle(Vector2(x + 21.0, y - 37.0), 5.0, Color(0.65, 0.18, 0.14, 0.90))


func _draw_chen() -> void:
	var p := CHEN_POS
	draw_circle(p + Vector2(0.0, 16.0), 14.0, Color(0.0, 0.0, 0.0, 0.32))
	draw_rect(Rect2(p + Vector2(-10.0, -8.0), Vector2(20.0, 30.0)), Color(0.36, 0.37, 0.38))
	draw_rect(Rect2(p + Vector2(-10.0, 16.0), Vector2(20.0, 4.0)), Color(0.15, 0.15, 0.15))
	draw_circle(p + Vector2(0.0, -18.0), 9.0, Color(0.84, 0.72, 0.55))
	draw_arc(p + Vector2(0.0, -18.0), 9.0, PI, TAU, 12, Color(0.75, 0.75, 0.74), 3.0)
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(-4.0, -10.0), p + Vector2(4.0, -10.0), p + Vector2(0.0, 2.0)]), Color(0.83, 0.82, 0.78))
	draw_line(p + Vector2(12.0, -2.0), p + Vector2(15.0, 26.0), Color(0.30, 0.22, 0.13), 3.0)
	_label_centered(CHEN_NAME, p + Vector2(0.0, -44.0), 20, Color(0.95, 0.88, 0.70, 0.95))


func _draw_hall() -> void:
	var cx := HALL_POS.x
	var base_y := HALL_POS.y
	# 台基与门前石阶
	draw_rect(Rect2(cx - 92.0, base_y - 2.0, 184.0, 26.0), Color(0.17, 0.17, 0.16))
	draw_rect(Rect2(cx - 76.0, base_y + 24.0, 152.0, 10.0), Color(0.13, 0.13, 0.12))
	draw_colored_polygon(_ellipse_points(Vector2(cx, base_y + 10.0), Vector2(96.0, 28.0), 32), Color(0.21, 0.18, 0.14))
	# 后墙与门洞
	draw_rect(Rect2(cx - 64.0, base_y - 96.0, 128.0, 96.0), Color(0.19, 0.135, 0.085))
	draw_rect(Rect2(cx - 22.0, base_y - 72.0, 44.0, 72.0), Color(0.025, 0.030, 0.040))
	draw_rect(Rect2(cx - 26.0, base_y - 76.0, 4.0, 76.0), Color(0.34, 0.24, 0.14))
	draw_rect(Rect2(cx + 22.0, base_y - 76.0, 4.0, 76.0), Color(0.34, 0.24, 0.14))
	draw_rect(Rect2(cx - 26.0, base_y - 76.0, 52.0, 4.0), Color(0.34, 0.24, 0.14))
	# 门柱
	draw_rect(Rect2(cx - 68.0, base_y - 104.0, 12.0, 104.0), Color(0.34, 0.12, 0.10))
	draw_rect(Rect2(cx + 56.0, base_y - 104.0, 12.0, 104.0), Color(0.34, 0.12, 0.10))
	# 屋檐与翘檐
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 104.0, base_y - 96.0), Vector2(cx - 52.0, base_y - 152.0),
		Vector2(cx + 52.0, base_y - 152.0), Vector2(cx + 104.0, base_y - 96.0)]),
		Color(0.055, 0.065, 0.075))
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 104.0, base_y - 96.0), Vector2(cx - 120.0, base_y - 104.0), Vector2(cx - 92.0, base_y - 88.0)]),
		Color(0.075, 0.085, 0.095))
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx + 104.0, base_y - 96.0), Vector2(cx + 120.0, base_y - 104.0), Vector2(cx + 92.0, base_y - 88.0)]),
		Color(0.075, 0.085, 0.095))
	draw_line(Vector2(cx - 52.0, base_y - 152.0), Vector2(cx + 52.0, base_y - 152.0), Color(0.18, 0.19, 0.20), 3.0)
	draw_line(Vector2(cx - 104.0, base_y - 96.0), Vector2(cx + 104.0, base_y - 96.0), Color(0.24, 0.26, 0.26), 2.5)
	# 匾额
	draw_rect(Rect2(cx - 28.0, base_y - 136.0, 56.0, 24.0), Color(0.12, 0.09, 0.06))
	draw_rect(Rect2(cx - 28.0, base_y - 136.0, 56.0, 24.0), Color(0.55, 0.42, 0.22), false, 1.5)
	_label_centered("祠堂", Vector2(cx, base_y - 117.0), 18, Color(0.90, 0.82, 0.60, 0.98))
	# 门灯
	var glow_a := 0.26 if _night_active else 0.12
	for lx in [-44.0, 44.0]:
		draw_circle(Vector2(cx + lx, base_y - 84.0), 12.0, Color(0.95, 0.55, 0.25, glow_a))
		draw_circle(Vector2(cx + lx, base_y - 84.0), 5.0, Color(0.88, 0.42, 0.20, 0.95))


func _draw_hall_highlight() -> void:
	var c := HALL_POS + Vector2(0.0, 14.0)
	var pulse := 0.5 + 0.5 * sin(_fx_t * 2.6)
	draw_colored_polygon(_ellipse_points(c, Vector2(116.0, 44.0), 36), Color(0.98, 0.82, 0.45, 0.12 + 0.06 * pulse))
	draw_colored_polygon(_ellipse_points(c, Vector2(82.0, 30.0), 32), Color(0.98, 0.86, 0.52, 0.10 + 0.05 * pulse))


## 祠堂门口查看点：门前石阶下的香炉，提示玩家可在此按 F 查看。
func _draw_hall_look_point() -> void:
	var p := HALL_LOOK_POS
	draw_circle(p + Vector2(0.0, 14.0), 20.0, Color(0.0, 0.0, 0.0, 0.28))
	draw_rect(Rect2(p.x - 22.0, p.y + 4.0, 44.0, 12.0), Color(0.20, 0.19, 0.17))
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(-15.0, -8.0), p + Vector2(15.0, -8.0),
		p + Vector2(11.0, 8.0), p + Vector2(-11.0, 8.0)]), Color(0.28, 0.22, 0.14))
	draw_rect(Rect2(p.x - 15.0, p.y - 12.0, 30.0, 5.0), Color(0.38, 0.30, 0.18))
	for i in range(3):
		var sx := float(i - 1) * 6.0
		draw_line(p + Vector2(sx, -12.0), p + Vector2(sx * 1.3, -32.0), Color(0.42, 0.28, 0.18), 2.0)
		draw_circle(p + Vector2(sx * 1.3, -32.0), 2.0, Color(0.95, 0.50, 0.25, 0.85 if _night_active else 0.45))


func _draw_dust() -> void:
	for d in _dust:
		var k := clampf(float(d["life"]) / float(d["max"]), 0.0, 1.0)
		var p: Vector2 = d["pos"]
		draw_circle(p, float(d["r"]) * (1.3 - 0.5 * k), Color(0.62, 0.55, 0.42, 0.45 * k))


func _ellipse_points(center: Vector2, radii: Vector2, steps: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(steps):
		var a := TAU * float(i) / float(steps)
		pts.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	return pts


func _label_centered(text: String, pos: Vector2, font_size: int, color: Color) -> void:
	if _font == null:
		return
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(_font, Vector2(pos.x - w * 0.5, pos.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


# —————————————————— VSlice-5 祠堂内部最小场景（单屏，全部用色块绘制） ——————————————————

func _draw_hall_interior() -> void:
	var room := HALL_ROOM
	var flicker := 0.90 + 0.10 * sin(_fx_t * 3.2)
	var glow_k := clampf(_lamp_glow_t, 0.0, 1.0)
	# 房间底色与后墙
	draw_rect(room, Color(0.050, 0.046, 0.052))
	draw_rect(Rect2(room.position, Vector2(room.size.x, 222.0)), Color(0.075, 0.068, 0.072))
	draw_rect(Rect2(room.position.x, room.position.y, room.size.x, 22.0), Color(0.045, 0.040, 0.042))
	draw_line(Vector2(room.position.x, room.position.y + 22.0), Vector2(room.end.x, room.position.y + 22.0), Color(0.14, 0.115, 0.095), 3.0)
	# 地板与透视线
	draw_rect(Rect2(room.position.x, 402.0, room.size.x, room.end.y - 402.0), Color(0.105, 0.090, 0.078))
	for i in range(13):
		var lx := room.position.x + float(i) * 106.0
		var bx := 960.0 + (lx - 960.0) * 1.55
		draw_line(Vector2(lx, 402.0), Vector2(bx, room.end.y), Color(0.070, 0.060, 0.052, 0.85), 2.0)
	for i in range(4):
		var ly := 470.0 + float(i) * 112.0
		draw_line(Vector2(room.position.x, ly), Vector2(room.end.x, ly), Color(0.070, 0.060, 0.052, 0.55), 2.0)
	draw_rect(Rect2(room.position.x, 388.0, room.size.x, 14.0), Color(0.065, 0.052, 0.043))
	# 两侧木柱
	for px in [room.position.x + 34.0, room.end.x - 34.0]:
		draw_rect(Rect2(px - 13.0, room.position.y, 26.0, room.size.y), Color(0.052, 0.046, 0.046))
		draw_rect(Rect2(px - 13.0, room.position.y, 26.0, room.size.y), Color(0.16, 0.12, 0.09), false, 2.0)
	# 长明灯微光：未点灯只有灯芯一圈弱光；添油后范围更大、更暖
	var lamp_flame := Vector2(HALL_LAMP_POS.x, 290.0)
	if glow_k > 0.01:
		var g := glow_k * flicker
		draw_circle(lamp_flame, 130.0, Color(1.0, 0.68, 0.34, 0.085 * g))
		draw_circle(lamp_flame, 250.0, Color(1.0, 0.62, 0.30, 0.045 * g))
		draw_circle(lamp_flame, 390.0, Color(1.0, 0.58, 0.28, 0.028 * g))
		draw_colored_polygon(_ellipse_points(Vector2(1060.0, 530.0), Vector2(350.0, 160.0), 36), Color(1.0, 0.64, 0.32, 0.05 * g))
	else:
		draw_circle(lamp_flame, 74.0, Color(1.0, 0.68, 0.36, 0.07 * flicker))
		draw_circle(lamp_flame, 138.0, Color(1.0, 0.64, 0.32, 0.035 * flicker))
	_draw_hall_interior_door()
	_draw_hall_interior_altar()
	_draw_hall_interior_lamp()
	_draw_hall_interior_paper()
	_label_centered("供桌", Vector2(960.0, 238.0), 18, Color(0.86, 0.80, 0.68, 0.86))
	_label_centered("长明灯", Vector2(1160.0, 264.0), 18, Color(0.86, 0.80, 0.68, 0.86))
	_label_centered("红纸人", Vector2(552.0, 548.0), 18, Color(0.88, 0.78, 0.66, 0.86))
	_label_centered("正门", Vector2(960.0, 730.0), 16, Color(0.86, 0.78, 0.62, 0.88))


func _draw_hall_interior_altar() -> void:
	var cx := 960.0
	var pulse := 0.5 + 0.5 * sin(_fx_t * 2.8)
	if not clue_altar:
		draw_colored_polygon(_ellipse_points(Vector2(cx, 374.0), Vector2(132.0, 64.0), 32), Color(0.95, 0.80, 0.45, 0.06 + 0.04 * pulse))
	# 暗红帷幕与供牌
	draw_rect(Rect2(cx - 120.0, 246.0, 240.0, 118.0), Color(0.13, 0.045, 0.045))
	draw_rect(Rect2(cx - 120.0, 246.0, 240.0, 6.0), Color(0.24, 0.10, 0.08))
	draw_rect(Rect2(cx - 26.0, 256.0, 52.0, 62.0), Color(0.16, 0.12, 0.085))
	draw_rect(Rect2(cx - 26.0, 256.0, 52.0, 62.0), Color(0.45, 0.34, 0.20), false, 2.0)
	for i in range(4):
		draw_line(Vector2(cx - 10.0, 270.0 + float(i) * 12.0), Vector2(cx + 10.0, 270.0 + float(i) * 12.0), Color(0.62, 0.50, 0.30, 0.65), 2.0)
	# 供桌桌体与红桌布
	draw_rect(Rect2(cx - 118.0, 326.0, 236.0, 20.0), Color(0.25, 0.15, 0.085))
	draw_rect(Rect2(cx - 118.0, 326.0, 236.0, 5.0), Color(0.38, 0.25, 0.14))
	draw_rect(Rect2(cx - 104.0, 346.0, 208.0, 48.0), Color(0.30, 0.075, 0.065))
	draw_rect(Rect2(cx - 104.0, 346.0, 208.0, 5.0), Color(0.48, 0.15, 0.11))
	draw_rect(Rect2(cx - 108.0, 346.0, 12.0, 54.0), Color(0.19, 0.115, 0.065))
	draw_rect(Rect2(cx + 96.0, 346.0, 12.0, 54.0), Color(0.19, 0.115, 0.065))
	draw_rect(Rect2(cx - 10.0, 346.0, 20.0, 32.0), Color(0.36, 0.11, 0.085))
	# 香炉与蜡烛
	draw_rect(Rect2(cx - 18.0, 310.0, 36.0, 16.0), Color(0.24, 0.20, 0.16))
	draw_rect(Rect2(cx - 21.0, 306.0, 42.0, 6.0), Color(0.35, 0.29, 0.20))
	for i in range(3):
		var sx := float(i - 1) * 7.0
		draw_line(Vector2(cx + sx, 306.0), Vector2(cx + sx * 1.2, 288.0), Color(0.36, 0.26, 0.18), 2.0)
		draw_circle(Vector2(cx + sx * 1.2, 286.0), 2.0, Color(0.86, 0.44, 0.22, 0.55))
	for sx2 in [-82.0, 82.0]:
		draw_rect(Rect2(cx + sx2 - 3.0, 304.0, 6.0, 22.0), Color(0.64, 0.55, 0.42))
		draw_circle(Vector2(cx + sx2, 298.0), 4.0, Color(0.95, 0.62, 0.28, 0.70))
	# 供桌下压着的旧纸（拿到线索后不再露出）
	if not clue_altar:
		draw_rect(Rect2(cx - 34.0, 388.0, 68.0, 14.0), Color(0.78, 0.72, 0.56, 0.95))
		draw_line(Vector2(cx - 24.0, 393.0), Vector2(cx + 24.0, 393.0), Color(0.30, 0.24, 0.18, 0.8), 2.0)
		draw_line(Vector2(cx - 20.0, 398.0), Vector2(cx + 16.0, 398.0), Color(0.30, 0.24, 0.18, 0.7), 1.5)
		draw_colored_polygon(_ellipse_points(Vector2(cx, 395.0), Vector2(58.0, 22.0), 24), Color(0.95, 0.82, 0.48, 0.05 + 0.04 * pulse))


func _draw_hall_interior_lamp() -> void:
	var base := Vector2(HALL_LAMP_POS.x, 408.0)
	var flicker := 0.88 + 0.12 * sin(_fx_t * 3.7)
	if not lamp_lit:
		var pulse := 0.5 + 0.5 * sin(_fx_t * 2.8)
		draw_colored_polygon(_ellipse_points(HALL_LAMP_POS, Vector2(46.0, 56.0), 28), Color(0.95, 0.80, 0.45, 0.06 + 0.04 * pulse))
	draw_circle(Vector2(base.x, base.y + 4.0), 26.0, Color(0.0, 0.0, 0.0, 0.30))
	draw_rect(Rect2(base.x - 24.0, base.y - 8.0, 48.0, 10.0), Color(0.20, 0.16, 0.12))
	draw_rect(Rect2(base.x - 7.0, base.y - 86.0, 14.0, 80.0), Color(0.28, 0.21, 0.14))
	draw_rect(Rect2(base.x - 18.0, base.y - 90.0, 36.0, 8.0), Color(0.34, 0.26, 0.16))
	draw_colored_polygon(PackedVector2Array([
		Vector2(base.x - 26.0, base.y - 104.0), Vector2(base.x + 26.0, base.y - 104.0),
		Vector2(base.x + 16.0, base.y - 88.0), Vector2(base.x - 16.0, base.y - 88.0)]), Color(0.34, 0.28, 0.18))
	draw_rect(Rect2(base.x - 28.0, base.y - 108.0, 56.0, 6.0), Color(0.46, 0.36, 0.22))
	var flame := Vector2(base.x, 290.0)
	if lamp_lit:
		draw_circle(flame, 18.0, Color(1.0, 0.60, 0.25, 0.20))
		draw_circle(flame, 10.0 * flicker, Color(1.0, 0.72, 0.32, 0.95))
		draw_circle(flame + Vector2(0.0, 2.0), 5.0, Color(1.0, 0.92, 0.68, 0.95))
		draw_circle(Vector2(base.x - 8.0, base.y - 100.0), 3.0, Color(1.0, 0.82, 0.52, 0.60))
	else:
		draw_circle(flame, 5.0, Color(1.0, 0.64, 0.30, 0.42 * flicker))
		draw_circle(flame, 2.5, Color(1.0, 0.84, 0.55, 0.55))


func _draw_hall_interior_paper() -> void:
	var anchor := HALL_PAPER_BASE
	var pulse := 0.5 + 0.5 * sin(_fx_t * 2.8)
	if not clue_paper:
		draw_colored_polygon(_ellipse_points(Vector2(566.0, 626.0), Vector2(84.0, 38.0), 30), Color(0.95, 0.78, 0.45, 0.06 + 0.04 * pulse))
		draw_circle(anchor + Vector2(30.0, 2.0), 26.0, Color(0.0, 0.0, 0.0, 0.25))
		draw_set_transform(anchor, 1.35, Vector2.ONE)
	else:
		draw_circle(anchor + Vector2(0.0, 2.0), 20.0, Color(0.0, 0.0, 0.0, 0.28))
		draw_set_transform(anchor, 0.03, Vector2.ONE)
	var red := Color(0.66, 0.12, 0.10) if not clue_paper else Color(0.72, 0.14, 0.11)
	var red_dark := Color(0.38, 0.065, 0.06)
	var paper_light := Color(0.94, 0.88, 0.78, 0.82)
	# 两条腿
	draw_line(Vector2(-6.0, -16.0), Vector2(-8.0, 2.0), red_dark, 4.0)
	draw_line(Vector2(6.0, -16.0), Vector2(8.0, 2.0), red_dark, 4.0)
	# 剪纸菱形躯干
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, -62.0), Vector2(17.0, -44.0), Vector2(11.0, -14.0),
		Vector2(-11.0, -14.0), Vector2(-17.0, -44.0)]), red)
	draw_line(Vector2(-17.0, -44.0), Vector2(17.0, -44.0), red_dark, 1.5)
	# 双臂
	draw_line(Vector2(-15.0, -42.0), Vector2(-28.0, -26.0), red, 4.0)
	draw_line(Vector2(15.0, -42.0), Vector2(28.0, -26.0), red, 4.0)
	# 圆头与剪口眼
	draw_circle(Vector2(0.0, -72.0), 10.5, red)
	draw_arc(Vector2(0.0, -72.0), 10.5, 0.0, TAU, 18, red_dark, 1.5)
	draw_line(Vector2(-4.5, -74.0), Vector2(-1.5, -71.0), paper_light, 1.8)
	draw_line(Vector2(1.5, -74.0), Vector2(4.5, -71.0), paper_light, 1.8)
	# 背后的名字痕
	for i in range(3):
		draw_line(Vector2(-6.0, -54.0 + float(i) * 10.0), Vector2(6.0, -54.0 + float(i) * 10.0), paper_light, 1.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_hall_interior_door() -> void:
	var cx := 960.0
	# 门洞外的夜色
	draw_rect(Rect2(cx - 70.0, 742.0, 140.0, 158.0), Color(0.020, 0.030, 0.045))
	draw_rect(Rect2(cx - 62.0, 754.0, 124.0, 146.0), Color(0.028, 0.045, 0.065))
	# 门槛与门前木板
	draw_rect(Rect2(cx - 78.0, 796.0, 156.0, 10.0), Color(0.25, 0.19, 0.12))
	draw_rect(Rect2(cx - 92.0, 806.0, 184.0, 94.0), Color(0.13, 0.11, 0.09))
	# 门框与半开门扇
	draw_rect(Rect2(cx - 86.0, 724.0, 18.0, 176.0), Color(0.30, 0.20, 0.115))
	draw_rect(Rect2(cx + 68.0, 724.0, 18.0, 176.0), Color(0.30, 0.20, 0.115))
	draw_rect(Rect2(cx - 96.0, 712.0, 192.0, 18.0), Color(0.35, 0.24, 0.13))
	draw_rect(Rect2(cx - 68.0, 744.0, 22.0, 154.0), Color(0.18, 0.075, 0.065))
	draw_rect(Rect2(cx + 46.0, 744.0, 22.0, 154.0), Color(0.18, 0.075, 0.065))
	draw_rect(Rect2(cx - 54.0, 796.0, 108.0, 6.0), Color(0.22, 0.16, 0.10))
	# 门外冷光提示可进出
	draw_colored_polygon(_ellipse_points(Vector2(cx, 848.0), Vector2(72.0, 20.0), 28), Color(0.16, 0.24, 0.30, 0.18))
	# 线索齐后轻微高亮正门
	if _all_clues_done():
		var pulse := 0.5 + 0.5 * sin(_fx_t * 2.8)
		draw_colored_polygon(_ellipse_points(Vector2(cx, 830.0), Vector2(86.0, 34.0), 32), Color(0.98, 0.82, 0.45, 0.08 + 0.05 * pulse))