extends CanvasLayer


const GameConfig = preload("res://scripts/GameConfig.gd")
const PrologueConfig = preload("res://scripts/PrologueConfig.gd")
const PrologueSave = preload("res://scripts/PrologueSave.gd")

enum Phase { PROLOGUE_INTRO, PROLOGUE_WAKE, TRANSITION_TO_VILLAGE, VILLAGE_PROLOGUE, BOUND, SELECTING, MAINLINE }

var main = null
var player = null
var hud = null
var camera_rig = null
var select_ctrl = null
var dummy = null

var phase: int = Phase.PROLOGUE_INTRO
var mainline_started: bool = false

var opening_active: bool = false
var opening_page: int = 0
var opening_page_count: int = PrologueConfig.OPENING_PAGES.size()
var opening_elapsed: float = 0.0
var opening_skipped: bool = false
var opening_auto_unlocked: bool = false
var opening_history: Array = []

var task_text: String = PrologueConfig.GOAL_WAKE
var task_badge: String = PrologueConfig.TASK_BADGE

var memory_talked: bool = false
var dummy_defeated: bool = false
var pool_bound: bool = false
var binding_active: bool = false
var binding_index: int = 0
var binding_played_count: int = 0

var panel_demo_done: bool = false
var panel_open_count: int = 0
var panel_open: bool = false
var panel_tabs: Array = PrologueConfig.PANEL_TABS.duplicate()

var narrator_speaker: String = ""
var narrator_text: String = ""
var narrator_timer: float = 0.0
var narrator_history: Array = []
var smoke_puff_active: bool = false
var smoke_puff_timer: float = 0.0
var _narrator_owned: bool = false

var stuck_seconds: float = 0.0
var stuck_hint_count: int = 0
var stuck_phase: String = ""
var stuck_seconds_override: float = -1.0
var stuck_hinted_phases: Array = []
var _stuck_anchor: Vector3 = Vector3.ZERO
var _stuck_anchor_valid: bool = false
var _last_opening_advance_frame: int = -1

var transition_active: bool = false
var transition_phase: String = ""
var transition_timer: float = 0.0
var transition_alpha: float = 0.0
var transition_count: int = 0
var _fade_rect: ColorRect = null
var _wake_root: Node3D = null
var _wake_line_shown: bool = false
var _wake_guide_index: int = 0
var _marker_labels: Dictionary = {}
var _marker_data: Dictionary = {}
var _step_ring: MeshInstance3D = null
var _step_ring_mat: StandardMaterial3D = null
var _ring_time: float = 0.0
var camera_input_locked: bool = false
var mouse_mode_intended: int = Input.MOUSE_MODE_CAPTURED
var wake_elapsed: float = 0.0

var applied: Dictionary = {}
var bonuses: Dictionary = {}
var player_name: String = ""
var gender: String = ""
var origin_name: String = ""
var school_name: String = ""
var school_color: Color = Color(0.9, 0.9, 0.9)
var talents: Array = []
var points: Dictionary = {}
var appearance_name: String = ""
var body_scale: float = 1.0
var confirmed: bool = false
var reselect_count: int = 0

var save_exists: bool = false
var resumed_from_save: bool = false
var startup_from_fresh: bool = true
var startup_save_discarded: bool = false
var save_wiped_for_restart: bool = false
var last_save_ok: bool = false
var save_payload: Dictionary = {}

var _ui_font: Font
var _opening_root: Control
var _opening_title: Label
var _opening_body: Label
var _opening_page_label: Label
var _opening_hint: Label
var _name_label: Label3D

const PHASE_NAMES: Array = ["PROLOGUE_INTRO", "PROLOGUE_WAKE", "TRANSITION_TO_VILLAGE", "VILLAGE_PROLOGUE", "BOUND", "SELECTING", "MAINLINE"]

func _ready() -> void:
	layer = 6
	_ui_font = _build_cjk_font()
	_build_opening_ui()
	visible = true

func setup(main_node: Node, player_node: Node, hud_node: Node, camera_node: Node) -> void:
	main = main_node
	player = player_node
	hud = hud_node
	camera_rig = camera_node
	_build_fade_layer()
	_build_wake_area()
	_build_markers()
	_build_step_highlight()

func attach_select(select_node: CanvasLayer) -> void:
	select_ctrl = select_node
	if select_ctrl != null and select_ctrl.has_signal("confirmed"):
		select_ctrl.confirmed.connect(_on_select_confirmed)
		select_ctrl.closed.connect(_on_select_closed)
	if select_ctrl != null and select_ctrl.has_signal("cancelled"):
		select_ctrl.cancelled.connect(_on_select_cancelled)

func attach_dummy(dummy_node: CharacterBody3D) -> void:
	dummy = dummy_node

func _build_cjk_font() -> Font:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "SimSun",
		"Noto Sans CJK SC", "Source Han Sans SC", "DengXian", "sans-serif",
	])
	sf.allow_system_fallback = true
	sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return sf

func _rect(ctrl: Control, al: float, at: float, ar: float, ab: float, ol: float, ot: float, or_: float, ob: float) -> void:
	ctrl.anchor_left = al
	ctrl.anchor_top = at
	ctrl.anchor_right = ar
	ctrl.anchor_bottom = ab
	ctrl.offset_left = ol
	ctrl.offset_top = ot
	ctrl.offset_right = or_
	ctrl.offset_bottom = ob

func _build_opening_ui() -> void:
	_opening_root = Control.new()
	_opening_root.name = "OpeningRoot"
	_rect(_opening_root, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.0, 0.0)
	_opening_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_opening_root)

	var bg := ColorRect.new()
	bg.color = Color(0.015, 0.018, 0.026, 0.94)
	_rect(bg, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.0, 0.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_opening_root.add_child(bg)

	var band := ColorRect.new()
	band.color = Color(0.06, 0.05, 0.045, 0.96)
	_rect(band, 0.5, 0.5, 0.5, 0.5, -430.0, -210.0, 430.0, 210.0)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_opening_root.add_child(band)

	_opening_title = Label.new()
	_opening_title.text = ""
	_opening_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_opening_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_opening_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.66))
	_rect(_opening_title, 0.5, 0.5, 0.5, 0.5, -410.0, -190.0, 410.0, -130.0)
	if _ui_font != null:
		_opening_title.add_theme_font_override("font", _ui_font)
	_opening_title.add_theme_font_size_override("font_size", 34)
	_opening_root.add_child(_opening_title)

	_opening_body = Label.new()
	_opening_body.text = ""
	_opening_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_opening_body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_opening_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_opening_body.add_theme_color_override("font_color", Color(0.90, 0.92, 0.94))
	_rect(_opening_body, 0.5, 0.5, 0.5, 0.5, -390.0, -110.0, 390.0, 90.0)
	if _ui_font != null:
		_opening_body.add_theme_font_override("font", _ui_font)
	_opening_body.add_theme_font_size_override("font_size", 20)
	_opening_root.add_child(_opening_body)

	_opening_page_label = Label.new()
	_opening_page_label.text = ""
	_opening_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_opening_page_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_opening_page_label.add_theme_color_override("font_color", Color(0.72, 0.76, 0.80))
	_rect(_opening_page_label, 0.5, 0.5, 0.5, 0.5, -200.0, 120.0, 200.0, 156.0)
	if _ui_font != null:
		_opening_page_label.add_theme_font_override("font", _ui_font)
	_opening_page_label.add_theme_font_size_override("font_size", 16)
	_opening_root.add_child(_opening_page_label)

	_opening_hint = Label.new()
	_opening_hint.text = PrologueConfig.OPENING_HINT
	_opening_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_opening_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_opening_hint.add_theme_color_override("font_color", Color(0.80, 0.84, 0.88))
	_rect(_opening_hint, 0.5, 0.5, 0.5, 0.5, -400.0, 168.0, 400.0, 200.0)
	if _ui_font != null:
		_opening_hint.add_theme_font_override("font", _ui_font)
	_opening_hint.add_theme_font_size_override("font_size", 15)
	_opening_root.add_child(_opening_hint)

func reset_all() -> void:
	phase = Phase.PROLOGUE_INTRO
	mainline_started = false
	opening_active = true
	opening_page = 0
	opening_elapsed = 0.0
	opening_skipped = false
	opening_auto_unlocked = false
	opening_history.clear()
	task_text = PrologueConfig.GOAL_WAKE
	task_badge = PrologueConfig.TASK_BADGE
	memory_talked = false
	dummy_defeated = false
	pool_bound = false
	binding_active = false
	binding_index = 0
	binding_played_count = 0
	panel_demo_done = false
	panel_open_count = 0
	panel_open = false
	narrator_speaker = ""
	narrator_text = ""
	narrator_timer = 0.0
	narrator_history.clear()
	smoke_puff_active = false
	smoke_puff_timer = 0.0
	_narrator_owned = false
	stuck_seconds = 0.0
	stuck_hint_count = 0
	stuck_phase = ""
	stuck_hinted_phases.clear()
	_stuck_anchor = Vector3.ZERO
	_stuck_anchor_valid = false
	applied.clear()
	bonuses.clear()
	player_name = ""
	gender = ""
	origin_name = ""
	school_name = ""
	school_color = Color(0.9, 0.9, 0.9)
	talents.clear()
	points.clear()
	appearance_name = ""
	body_scale = 1.0
	confirmed = false
	reselect_count = 0
	resumed_from_save = false
	startup_from_fresh = true
	startup_save_discarded = false
	save_wiped_for_restart = false
	last_save_ok = false
	save_payload.clear()
	save_exists = PrologueSave.exists()
	if _name_label != null and is_instance_valid(_name_label):
		_name_label.queue_free()
		_name_label = null
	if player != null:
		player.controls_locked = true
		player.max_hp = GameConfig.PLAYER_MAX_HP
		player.hp = GameConfig.PLAYER_MAX_HP
		player.normal_color = Color(0.28, 0.68, 0.82)
		player.speed_mult = 1.0
		player.attack_cd_mult = 1.0
		player.damage_taken_mult = 1.0
		if player.body_mesh != null:
			player.body_mesh.scale = Vector3.ONE
	if select_ctrl != null and select_ctrl.has_method("reset_all"):
		select_ctrl.reset_all()
	if hud != null:
		hud.set_goal(PrologueConfig.GOAL_WAKE)
		hud.set_f_prompt("")
		hud.hide_dialogue()
		hud.set_narrator("", "", "")
	if _opening_root != null:
		_opening_root.visible = true
	transition_active = false
	transition_phase = ""
	transition_timer = 0.0
	transition_alpha = 0.0
	transition_count = 0
	_wake_line_shown = false
	_wake_guide_index = 0
	_last_opening_advance_frame = -1
	wake_elapsed = 0.0
	if _fade_rect != null:
		_fade_rect.visible = false
		_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_enter_wake()
	_update_markers()
	_render_opening()

func discard_stale_save_on_startup() -> bool:
	var had_save: bool = PrologueSave.exists()
	if had_save:
		PrologueSave.clear()
	startup_from_fresh = true
	startup_save_discarded = had_save
	resumed_from_save = false
	last_save_ok = false
	save_payload.clear()
	save_exists = PrologueSave.exists()
	return had_save

func resume_from_save() -> bool:
	if PrologueConfig.STARTUP_FRESH_ON_LAUNCH:
		resumed_from_save = false
		return false
	var d: Dictionary = PrologueSave.load_dict()
	if d.is_empty():
		save_exists = PrologueSave.exists()
		return false
	var selection: Dictionary = d.get("selection", {})
	if selection.is_empty() or not selection_payload_valid(selection):
		PrologueSave.clear()
		save_exists = false
		save_payload.clear()
		return false
	apply_character(selection)
	var progress: Dictionary = d.get("progress", {})
	memory_talked = bool(progress.get("memory_talked", false))
	dummy_defeated = bool(progress.get("dummy_defeated", false))
	pool_bound = bool(progress.get("pool_bound", true))
	panel_demo_done = bool(progress.get("panel_demo_done", true))
	if dummy != null and dummy.has_method("reset_state"):
		dummy.reset_state()
		if dummy_defeated:
			dummy.dead = true
			dummy.activated = false
			dummy.collision_layer = 0
			dummy.collision_mask = 0
			if dummy.col_shape != null:
				dummy.col_shape.disabled = true
			dummy.rotation_degrees = Vector3(82.0, dummy.rotation_degrees.y, 0.0)
	phase = Phase.MAINLINE
	mainline_started = true
	opening_active = false
	confirmed = true
	resumed_from_save = true
	save_exists = true
	save_payload = d
	_exit_wake_instant()
	_update_markers()
	if _opening_root != null:
		_opening_root.visible = false
	if player != null:
		player.controls_locked = false
	task_badge = PrologueConfig.MAINLINE_BADGE
	task_text = PrologueConfig.MAINLINE_TASK_TEXT
	if hud != null:
		hud.set_goal(PrologueConfig.GOAL_MAINLINE)
		hud.set_f_prompt("")
	return true

func _render_opening() -> void:
	if _opening_root == null:
		return
	var pages: Array = PrologueConfig.OPENING_PAGES
	var idx: int = clampi(opening_page, 0, pages.size() - 1)
	var page: Dictionary = pages[idx]
	_opening_title.text = str(page.get("title", ""))
	var lines: Array = page.get("lines", [])
	var joined: Array[String] = []
	for l in lines:
		joined.append(str(l))
	_opening_body.text = "\n".join(PackedStringArray(joined))
	_opening_page_label.text = PrologueConfig.OPENING_PAGE_FORMAT % [idx + 1, pages.size()]
	_opening_hint.text = PrologueConfig.OPENING_HINT
	var tw := create_tween()
	tw.tween_property(_opening_body, "modulate:a", 0.0, 0.0)
	tw.tween_property(_opening_body, "modulate:a", 1.0, 0.28)

func _show_narrator(text: String, tag: String = "prologue") -> void:
	if text.strip_edges() == "":
		return
	if narrator_text == text and narrator_timer > 0.0 and narrator_speaker == PrologueConfig.BIND_SPEAKER:
		return
	narrator_speaker = PrologueConfig.BIND_SPEAKER
	narrator_text = text
	narrator_timer = 7.0
	_narrator_owned = true
	smoke_puff_active = true
	smoke_puff_timer = 1.2
	narrator_history.append({"speaker": narrator_speaker, "text": text, "tag": tag})
	if hud != null:
		hud.set_narrator(narrator_speaker, text, tag)

func _clear_narrator() -> void:
	if not _narrator_owned:
		return
	narrator_speaker = ""
	narrator_text = ""
	narrator_timer = 0.0
	_narrator_owned = false
	if hud != null:
		hud.set_narrator("", "", "")

func tick(delta: float) -> void:
	_ring_time += delta
	if _step_ring != null and _step_ring.visible and _step_ring_mat != null:
		var pulse: float = 0.5 + 0.5 * sin(_ring_time * 3.2)
		_step_ring_mat.emission_energy_multiplier = 0.65 + 0.65 * pulse
		_step_ring_mat.albedo_color.a = 0.45 + 0.35 * pulse
	if opening_active:
		opening_elapsed += delta
		if opening_elapsed >= PrologueConfig.OPENING_AUTO_UNLOCK_TIME:
			opening_auto_unlocked = true
			_close_opening(true, "auto")
		return
	if narrator_timer > 0.0:
		narrator_timer = maxf(0.0, narrator_timer - delta)
		if narrator_timer <= 0.0:
			_clear_narrator()
	if smoke_puff_timer > 0.0:
		smoke_puff_timer = maxf(0.0, smoke_puff_timer - delta)
		if smoke_puff_timer <= 0.0:
			smoke_puff_active = false
	if transition_active:
		_tick_transition(delta)
		return
	if phase == Phase.PROLOGUE_WAKE:
		_update_markers()
		wake_elapsed += delta
		if player != null:
			var walked: float = _dist_xz(player.global_position, PrologueConfig.WAKE_SPAWN_POS)
			while _wake_guide_index + 1 < PrologueConfig.WAKE_GUIDE_LINES.size():
				var nxt: Dictionary = PrologueConfig.WAKE_GUIDE_LINES[_wake_guide_index + 1]
				if walked < float(nxt.get("dist", 0.0)):
					break
				_wake_guide_index += 1
				_show_narrator(str(nxt.get("text", "")), "wake")
		if player != null and wake_elapsed >= PrologueConfig.WAKE_WAKEUP_BUFFER:
			var d_exit: float = _dist_xz(player.global_position, PrologueConfig.WAKE_EXIT_POS)
			if d_exit <= PrologueConfig.WAKE_TRIGGER_RADIUS:
				start_transition_to_village()
				return
		if main != null and bool(main.get("dialogue_open")):
			return
		_tick_stuck(delta)
		return
	if phase == Phase.VILLAGE_PROLOGUE or phase == Phase.BOUND:
		_update_markers()
	if phase == Phase.SELECTING or binding_active:
		return
	if main != null and bool(main.get("dialogue_open")):
		return
	if main != null and bool(main.get("rulebook_open")):
		return
	_tick_stuck(delta)

func _tick_stuck(delta: float) -> void:
	if player == null:
		return
	var p: Vector3 = player.global_position
	if not _stuck_anchor_valid:
		_stuck_anchor = p
		_stuck_anchor_valid = true
		stuck_seconds = 0.0
		return
	var d: float = Vector2(p.x - _stuck_anchor.x, p.z - _stuck_anchor.z).length()
	if d > PrologueConfig.STUCK_HINT_RADIUS:
		_stuck_anchor = p
		stuck_seconds = 0.0
		return
	stuck_seconds += delta
	var limit: float = stuck_seconds_override if stuck_seconds_override > 0.0 else PrologueConfig.STUCK_HINT_SECONDS
	if stuck_seconds < limit:
		return
	var key: String = phase_key()
	if phase == Phase.VILLAGE_PROLOGUE:
		key = "VILLAGE_%d" % village_step()
	if stuck_hinted_phases.has(key):
		stuck_seconds = 0.0
		return
	var hint: String = str(PrologueConfig.STUCK_HINTS.get(key, ""))
	if hint == "":
		stuck_seconds = 0.0
		return
	stuck_hinted_phases.append(key)
	stuck_hint_count += 1
	stuck_phase = key
	stuck_seconds = 0.0
	_show_narrator(hint, "stuck")

func phase_key() -> String:
	match phase:
		Phase.PROLOGUE_INTRO:
			return "PROLOGUE_INTRO"
		Phase.PROLOGUE_WAKE:
			return "PROLOGUE_WAKE"
		Phase.TRANSITION_TO_VILLAGE:
			return "TRANSITION_TO_VILLAGE"
		Phase.VILLAGE_PROLOGUE:
			return "VILLAGE"
		Phase.BOUND:
			return "BOUND"
		Phase.SELECTING:
			return "SELECTING"
		Phase.MAINLINE:
			return "MAINLINE"
	return "UNKNOWN"

func phase_name() -> String:
	return str(PHASE_NAMES[clampi(phase, 0, PHASE_NAMES.size() - 1)])

func flow_stage() -> String:
	if opening_active:
		return "OPENING"
	match phase:
		Phase.PROLOGUE_WAKE:
			return "WAKE"
		Phase.TRANSITION_TO_VILLAGE:
			return "TRANSITION"
		Phase.VILLAGE_PROLOGUE:
			return "FREE_EXPLORE"
		Phase.BOUND:
			if binding_active:
				return "BINDING"
			if not panel_demo_done:
				return "PANEL_DEMO"
			return "SELECT_READY"
		Phase.SELECTING:
			return "CHARACTER_SELECT"
		Phase.MAINLINE:
			return "MAINLINE"
	return "UNKNOWN"

func flow_stage_name() -> String:
	match flow_stage():
		"OPENING":
			return "开场翻页"
		"WAKE":
			return "井边醒来"
		"TRANSITION":
			return "进村过渡"
		"FREE_EXPLORE":
			return "自由探索"
		"BINDING":
			return "系统绑定"
		"PANEL_DEMO":
			return "系统面板演示"
		"SELECT_READY":
			return "待选角"
		"CHARACTER_SELECT":
			return "选角"
		"MAINLINE":
			return "第1章主线"
	return "未知"

func _close_opening(skipped: bool, reason: String = "") -> void:
	if not opening_active:
		return
	opening_active = false
	opening_skipped = skipped
	phase = Phase.PROLOGUE_WAKE
	task_badge = PrologueConfig.TASK_BADGE
	task_text = PrologueConfig.WAKE_GOAL
	opening_history.append({"page": opening_page, "reason": reason, "skipped": skipped})
	if _opening_root != null:
		_opening_root.visible = false
	_enter_wake()
	if player != null:
		player.controls_locked = false
	if hud != null:
		hud.set_goal(PrologueConfig.WAKE_GOAL)
		hud.set_f_prompt("")
	if not _wake_line_shown:
		_wake_line_shown = true
		_wake_guide_index = 0
		var first: Dictionary = PrologueConfig.WAKE_GUIDE_LINES[0]
		_show_narrator(str(first.get("text", PrologueConfig.WAKE_LINE)), "wake")
	_update_markers()
	_stuck_anchor_valid = false
	stuck_seconds = 0.0

func handle_key(ke: InputEventKey) -> bool:
	if ke == null or not ke.pressed or ke.echo:
		return false
	if opening_active:
		match ke.keycode:
			KEY_F, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
				advance_opening()
				return true
			KEY_B:
				back_opening()
				return true
			KEY_ESCAPE:
				skip_opening()
				return true
		return true
	if binding_active:
		if ke.keycode == KEY_F or ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER:
			advance_binding()
			return true
		return false
	return false

func advance_opening() -> void:
	if not opening_active:
		return
	if Engine.get_process_frames() == _last_opening_advance_frame:
		return
	_last_opening_advance_frame = Engine.get_process_frames()
	if opening_page + 1 >= PrologueConfig.OPENING_PAGES.size():
		_close_opening(false, "finish")
		return
	opening_page += 1
	_render_opening()

func back_opening() -> void:
	if not opening_active:
		return
	opening_page = maxi(0, opening_page - 1)
	_render_opening()

func skip_opening() -> void:
	_close_opening(true, "skip")

func debug_force_opening_timeout() -> void:
	opening_elapsed = PrologueConfig.OPENING_AUTO_UNLOCK_TIME
	opening_auto_unlocked = true
	_close_opening(true, "auto")

func blocks_interaction() -> bool:
	if opening_active or binding_active or transition_active:
		return true
	if select_ctrl != null and bool(select_ctrl.get("is_open")):
		return true
	if main != null and bool(main.get("dialogue_open")):
		return true
	return false

func village_step() -> int:
	if not memory_talked:
		return 0
	if not dummy_defeated:
		return 1
	return 2

func village_step_goal() -> String:
	match village_step():
		0:
			return PrologueConfig.GOAL_STEP_A
		1:
			return PrologueConfig.GOAL_STEP_B
	return PrologueConfig.GOAL_STEP_C

func get_candidate() -> Dictionary:
	if mainline_started or blocks_interaction():
		return {}
	if player == null:
		return {}
	var p: Vector3 = player.global_position
	if phase == Phase.PROLOGUE_WAKE:
		return {}
	if phase != Phase.VILLAGE_PROLOGUE and phase != Phase.BOUND:
		return {}
	var best: Dictionary = {}
	var best_dist: float = 999.0
	if not memory_talked:
		var d1: float = _dist_xz(p, PrologueConfig.MEMORY_VILLAGER_POS)
		if d1 <= PrologueConfig.MEMORY_VILLAGER_RADIUS and d1 < best_dist:
			best_dist = d1
			best = {"id": "memory_villager", "prompt": PrologueConfig.MEMORY_VILLAGER_PROMPT, "dist": d1}
	if not dummy_defeated and dummy != null and not bool(dummy.get("activated")):
		var d2: float = _dist_xz(p, PrologueConfig.PROLOGUE_DUMMY_POS)
		if d2 <= PrologueConfig.PROLOGUE_DUMMY_RADIUS and d2 < best_dist:
			best_dist = d2
			best = {"id": "prologue_dummy", "prompt": PrologueConfig.PROLOGUE_DUMMY_PROMPT, "dist": d2}
	var d3: float = _dist_xz(p, GameConfig.POOL_POS)
	if d3 <= PrologueConfig.BIND_RADIUS and d3 < best_dist:
		var prompt: String = PrologueConfig.BIND_PROMPT
		if phase == Phase.BOUND:
			prompt = PrologueConfig.BIND_SELECT_PROMPT if panel_demo_done else PrologueConfig.BIND_PANEL_PROMPT
		best_dist = d3
		best = {"id": "wine_pool", "prompt": prompt, "dist": d3}
	return best

func try_interact() -> bool:
	var cand: Dictionary = get_candidate()
	var id: String = str(cand.get("id", ""))
	if id == "":
		return false
	match id:
		"memory_villager":
			if main != null and main.has_method("open_prologue_dialogue"):
				main.open_prologue_dialogue("memory_villager", PrologueConfig.MEMORY_VILLAGER_TITLE, PrologueConfig.MEMORY_VILLAGER_TEXT, PrologueConfig.DIALOGUE_CONFIRM_HINT)
				return true
		"prologue_dummy":
			if dummy != null and not bool(dummy.get("dead")):
				var ok: bool = bool(dummy.activate(player))
				if ok and hud != null:
					hud.show_toast(PrologueConfig.PROLOGUE_DUMMY_ACTIVATE_TEXT, 2.4)
				return ok
		"wine_pool":
			if phase == Phase.VILLAGE_PROLOGUE:
				return start_binding()
			if phase == Phase.BOUND:
				if panel_demo_done:
					return open_selection()
				if hud != null:
					hud.show_toast(PrologueConfig.BIND_BLOCKED_PANEL_TEXT, 2.2)
				return true
	return false

func _dist_xz(a: Vector3, b: Vector3) -> float:
	var dx: float = a.x - b.x
	var dz: float = a.z - b.z
	return sqrt(dx * dx + dz * dz)

func start_binding() -> bool:
	if phase != Phase.VILLAGE_PROLOGUE or binding_active or pool_bound:
		return false
	binding_active = true
	binding_index = 0
	binding_played_count = 0
	phase = Phase.BOUND
	task_text = PrologueConfig.GOAL_BIND
	if hud != null:
		hud.set_goal(PrologueConfig.GOAL_BIND)
		hud.set_f_prompt("")
	var lines: Array = PrologueConfig.BIND_LINES
	if lines.is_empty():
		return false
	binding_played_count = 1
	_show_narrator(str(lines[0]), "bind")
	return true

func advance_binding() -> void:
	if not binding_active:
		return
	var lines: Array = PrologueConfig.BIND_LINES
	binding_index += 1
	if binding_index < lines.size():
		binding_played_count += 1
		_show_narrator(str(lines[binding_index]), "bind")
		return
	binding_active = false
	pool_bound = true
	panel_demo_done = false
	binding_index = 0
	if hud != null:
		hud.set_goal(PrologueConfig.GOAL_PANEL)
		hud.show_toast(PrologueConfig.BIND_DONE_TEXT, 3.0)
	task_text = PrologueConfig.BIND_TASK_TEXT
	if player != null:
		player.controls_locked = false

func binding_line_count() -> int:
	return PrologueConfig.BIND_LINES.size()

func on_panel_opened() -> void:
	panel_open = true
	panel_open_count += 1
	if phase == Phase.BOUND and not panel_demo_done:
		panel_demo_done = true
		task_text = PrologueConfig.GOAL_SELECT
		if hud != null:
			hud.set_goal(PrologueConfig.GOAL_SELECT)
			hud.show_toast(PrologueConfig.PANEL_DEMO_DONE_TEXT, 3.0)

func on_panel_closed() -> void:
	panel_open = false

func open_selection() -> bool:
	if select_ctrl == null:
		return false
	if phase != Phase.BOUND or not panel_demo_done:
		if hud != null:
			hud.show_toast(PrologueConfig.BIND_BLOCKED_PANEL_TEXT, 2.2)
		return true
	phase = Phase.SELECTING
	task_text = PrologueConfig.GOAL_SELECT
	if player != null:
		player.controls_locked = true
	_set_camera_locked(true)
	if hud != null:
		hud.set_f_prompt("")
		hud.set_goal(PrologueConfig.GOAL_SELECT)
	select_ctrl.open()
	_update_markers()
	return true

func _on_select_cancelled() -> void:
	if player != null:
		player.controls_locked = false
	_set_camera_locked(false)
	if phase == Phase.SELECTING:
		phase = Phase.BOUND
		task_text = PrologueConfig.GOAL_SELECT
		if hud != null:
			hud.set_goal(PrologueConfig.GOAL_SELECT)
			hud.set_f_prompt("")
			hud.show_toast(PrologueConfig.SELECT_CANCELLED_TEXT, 2.6)
	_update_markers()

func _on_select_closed() -> void:
	if phase == Phase.SELECTING and not confirmed:
		if player != null:
			player.controls_locked = false
		_set_camera_locked(false)

func _on_select_confirmed(payload: Dictionary) -> void:
	if not selection_payload_valid(payload):
		if hud != null:
			hud.show_toast(PrologueConfig.SELECT_BLOCK_NAME, 2.2)
		return
	apply_character(payload)
	confirmed = true
	phase = Phase.MAINLINE
	mainline_started = true
	task_badge = PrologueConfig.MAINLINE_BADGE
	task_text = PrologueConfig.MAINLINE_TASK_TEXT
	_stuck_anchor_valid = false
	stuck_seconds = 0.0
	if player != null:
		player.controls_locked = false
		_ensure_name_label(body_scale)
	if _name_label != null and is_instance_valid(_name_label):
		_name_label.text = player_name
		_name_label.visible = true
	_set_camera_locked(false)
	_update_markers()
	if hud != null:
		hud.set_goal(PrologueConfig.GOAL_MAINLINE)
		hud.show_toast(PrologueConfig.SELECT_OK_TEXT, 3.2)
	_show_narrator("菸劇：名字有了，皮囊也有了。走吧，先去村口。", "select")
	_save_progress()

func load_run_character(payload: Dictionary) -> bool:
	if payload.is_empty() or not selection_payload_valid(payload):
		return false
	apply_character(payload)
	mainline_started = true
	phase = Phase.MAINLINE
	opening_active = false
	confirmed = true
	resumed_from_save = true
	if _name_label != null and is_instance_valid(_name_label):
		_name_label.text = player_name
		_name_label.visible = true
	_exit_wake_instant()
	_update_markers()
	if _opening_root != null:
		_opening_root.visible = false
	_set_camera_locked(false)
	if hud != null:
		hud.set_goal(PrologueConfig.GOAL_MAINLINE)
		hud.show_toast("已读档：角色与进度已恢复", 2.4)
	return true

func is_valid_preset_name(gender_text: String, raw_name: String) -> bool:
	if gender_text == "男":
		return PrologueConfig.MALE_NAME_PRESETS.has(raw_name)
	if gender_text == "女":
		return PrologueConfig.FEMALE_NAME_PRESETS.has(raw_name)
	return false

func selection_payload_valid(payload: Dictionary) -> bool:
	var g: String = str(payload.get("gender", ""))
	var n: String = str(payload.get("name", "")).strip_edges()
	return is_valid_preset_name(g, n)

func apply_character(payload: Dictionary) -> void:
	applied = payload.duplicate(true)
	var raw_name: String = str(payload.get("name", "")).strip_edges()
	player_name = raw_name if raw_name != "" else "未定名"
	applied["name"] = player_name
	if str(applied.get("name_source", "")) == "":
		applied["name_source"] = PrologueConfig.NAME_SOURCE_LINES
	gender = str(payload.get("gender", "男"))
	origin_name = str(payload.get("origin", "标准"))
	school_name = str(payload.get("school", "剑修"))
	talents = payload.get("talents", []).duplicate()
	points = payload.get("points", {}).duplicate(true)
	appearance_name = str(payload.get("appearance", "青衫"))
	var sc: Array = payload.get("school_color", [0.9, 0.9, 0.9, 1.0])
	school_color = Color(float(sc[0]), float(sc[1]), float(sc[2]), float(sc[3]))
	var ac: Array = payload.get("appearance_color", [0.28, 0.68, 0.82, 1.0])
	var body_color: Color = Color(float(ac[0]), float(ac[1]), float(ac[2]), float(ac[3]))
	var body_scale: float = float(payload.get("body_scale", 1.0))
	self.body_scale = body_scale
	bonuses = payload.get("bonuses", {}).duplicate(true)
	if bonuses.is_empty():
		bonuses = {
			"attack_mult": 0.0, "attack_cd_mult": 1.0, "damage_taken_mult": 1.0,
			"speed_mult": 1.0, "hp_mult": 0.0, "hp_flat": 0, "mp_flat": 0,
			"crit_bonus": 0.0, "dodge_bonus": 0.0, "tipsy_gain_mult": 1.0,
			"liquor_capacity": 0.0, "drunk_attack_bonus": 0.0, "stunned_damage_bonus": 0.0,
		}
	if player != null:
		var base_hp: int = GameConfig.PLAYER_MAX_HP
		var hp_mult: float = float(bonuses.get("hp_mult", 0.0))
		var hp_flat: int = int(bonuses.get("hp_flat", 0))
		var new_max: int = int(round(float(base_hp) * (1.0 + hp_mult))) + hp_flat
		player.max_hp = maxi(1, new_max)
		player.hp = player.max_hp
		player.normal_color = body_color
		player.speed_mult = float(bonuses.get("speed_mult", 1.0))
		player.attack_cd_mult = float(bonuses.get("attack_cd_mult", 1.0))
		player.damage_taken_mult = float(bonuses.get("damage_taken_mult", 1.0))
		if player.body_mesh != null:
			player.body_mesh.scale = Vector3(body_scale, 1.0, body_scale)
		_ensure_name_label(body_scale)
	if main != null and main.has_method("apply_combat_loadout"):
		main.apply_combat_loadout(bonuses)
	if hud != null:
		hud.set_hp(player.hp, player.max_hp)

func _ensure_name_label(body_scale: float) -> void:
	if player == null:
		return
	if _name_label == null or not is_instance_valid(_name_label):
		_name_label = Label3D.new()
		_name_label.name = "PlayerNameTag"
		_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_name_label.no_depth_test = false
		_name_label.font_size = 44
		_name_label.pixel_size = 0.006
		_name_label.outline_size = 10
		_name_label.outline_modulate = Color(0.05, 0.04, 0.03, 0.9)
		if _ui_font != null:
			_name_label.font = _ui_font
		player.add_child(_name_label)
	_name_label.text = player_name
	_name_label.modulate = school_color
	_name_label.position = Vector3(0.0, 2.05 + 0.1 * (body_scale - 1.0), 0.0)
	_name_label.visible = true

func attack_damage() -> int:
	var mult: float = 1.0 + float(bonuses.get("attack_mult", 0.0))
	return maxi(1, int(round(float(GameConfig.ATTACK_DAMAGE) * mult)))

func handle_player_attack(origin: Vector3, dir: Vector3) -> bool:
	if dummy == null or bool(dummy.get("dead")) or not bool(dummy.get("activated")):
		return false
	var dir_n: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if dir_n.length_squared() < 0.0001:
		dir_n = Vector3(0.0, 0.0, -1.0)
	dir_n = dir_n.normalized()
	var target: Vector3 = dummy.global_position
	if absf(target.y - origin.y) > GameConfig.ATTACK_HIT_Y_TOLERANCE:
		return false
	var to: Vector3 = Vector3(target.x - origin.x, 0.0, target.z - origin.z)
	var dist: float = to.length()
	if dist > GameConfig.ATTACK_RANGE:
		return false
	if dist >= 0.05 and dir_n.dot(to / dist) < GameConfig.ATTACK_HALF_ANGLE_COS:
		return false
	var knock: Vector3 = to.normalized() if dist >= 0.05 else dir_n
	var actual: int = int(dummy.take_damage(attack_damage(), knock))
	return actual > 0

func on_memory_talked() -> void:
	memory_talked = true
	if hud != null:
		hud.show_toast("失忆村民：昨天吃了什么……想不起来了。", 2.6)
	_refresh_village_task()
	_update_markers()

func on_dummy_defeated() -> void:
	dummy_defeated = true
	if hud != null:
		hud.show_toast(PrologueConfig.PROLOGUE_DUMMY_DEFEAT_TEXT, 2.8)
	_refresh_village_task()
	_update_markers()

func _refresh_village_task() -> void:
	if mainline_started or phase != Phase.VILLAGE_PROLOGUE:
		return
	task_text = village_step_goal()
	if hud != null:
		hud.set_goal(task_text)

func _save_progress() -> void:
	if not (phase == Phase.MAINLINE and mainline_started and confirmed and pool_bound and panel_demo_done):
		last_save_ok = false
		save_exists = PrologueSave.exists()
		return
	save_payload = {
		"prologue_done": true,
		"mainline_started": true,
		"selection": applied.duplicate(true),
		"applied": {
			"max_hp": int(player.max_hp) if player != null else GameConfig.PLAYER_MAX_HP,
			"attack_damage": attack_damage(),
			"attack_mult": float(bonuses.get("attack_mult", 0.0)),
			"attack_cd_mult": float(bonuses.get("attack_cd_mult", 1.0)),
			"damage_taken_mult": float(bonuses.get("damage_taken_mult", 1.0)),
			"speed_mult": float(bonuses.get("speed_mult", 1.0)),
		},
		"progress": {
			"memory_talked": memory_talked,
			"dummy_defeated": dummy_defeated,
			"pool_bound": pool_bound,
			"panel_demo_done": panel_demo_done,
		},
	}
	last_save_ok = PrologueSave.save_dict(save_payload)
	save_exists = PrologueSave.exists()

func wipe_save_for_restart() -> void:
	PrologueSave.clear()
	save_wiped_for_restart = true
	save_exists = PrologueSave.exists()
	# R 重玩必须重走选角：清掉上一局的选角结果与已应用数值，禁止沿用旧名字/天赋/衣服/属性
	applied.clear()
	bonuses.clear()
	player_name = ""
	gender = ""
	origin_name = ""
	school_name = ""
	school_color = Color(0.9, 0.9, 0.9)
	talents.clear()
	points.clear()
	appearance_name = ""
	body_scale = 1.0
	confirmed = false
	resumed_from_save = false
	last_save_ok = false
	save_payload.clear()
	if _name_label != null and is_instance_valid(_name_label):
		_name_label.text = ""
		_name_label.visible = false
		_name_label.queue_free()
		_name_label = null
	if select_ctrl != null and select_ctrl.has_method("reset_all"):
		select_ctrl.reset_all()

func debug_complete_opening() -> void:
	debug_force_opening_timeout()

func debug_complete_wake() -> void:
	if phase == Phase.PROLOGUE_WAKE:
		start_transition_to_village()
		while transition_active:
			tick(0.05)

func debug_complete_binding() -> void:
	if phase == Phase.VILLAGE_PROLOGUE:
		start_binding()
	while binding_active:
		advance_binding()

func debug_open_selection(fill: bool = true) -> bool:
	if phase == Phase.PROLOGUE_INTRO:
		debug_complete_opening()
	if phase == Phase.PROLOGUE_WAKE:
		debug_complete_wake()
	if phase == Phase.VILLAGE_PROLOGUE:
		debug_complete_binding()
	if phase == Phase.BOUND and not panel_demo_done:
		on_panel_opened()
	var ok: bool = open_selection()
	if ok and fill and select_ctrl != null and select_ctrl.has_method("debug_fill_default"):
		select_ctrl.debug_fill_default()
	return ok

func debug_skip_to_mainline(write_save: bool = false) -> bool:
	if phase == Phase.PROLOGUE_INTRO:
		debug_complete_opening()
	if not confirmed:
		if not debug_open_selection(true):
			return false
		var r: Dictionary = select_ctrl.try_confirm()
		if not bool(r.get("ok", false)):
			return false
	if write_save:
		_save_progress()
	return mainline_started

func _build_fade_layer() -> void:
	_fade_rect = ColorRect.new()
	_fade_rect.name = "PrologueFade"
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_rect(_fade_rect, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.0, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.visible = false
	add_child(_fade_rect)

func _build_wake_area() -> void:
	if main == null or not (main is Node3D):
		return
	var root := Node3D.new()
	root.name = "WakeArea"
	main.add_child(root)
	_wake_root = root

	_wake_box(root, Vector3(14.0, 0.4, 19.0), PrologueConfig.WAKE_CENTER + Vector3(0.0, -0.2, 0.0), Color(0.10, 0.12, 0.16), GameConfig.CAM_BLOCK_LAYER)
	_wake_box(root, Vector3(0.6, 6.0, 19.0), PrologueConfig.WAKE_CENTER + Vector3(-7.0, 3.0, 0.0), Color(0.075, 0.09, 0.12), GameConfig.LAYER_WORLD)
	_wake_box(root, Vector3(0.6, 6.0, 19.0), PrologueConfig.WAKE_CENTER + Vector3(7.0, 3.0, 0.0), Color(0.075, 0.09, 0.12), GameConfig.LAYER_WORLD)
	_wake_box(root, Vector3(14.0, 6.0, 0.6), PrologueConfig.WAKE_CENTER + Vector3(0.0, 3.0, -9.5), Color(0.075, 0.09, 0.12), GameConfig.LAYER_WORLD)
	_wake_box(root, Vector3(14.0, 6.0, 0.6), PrologueConfig.WAKE_CENTER + Vector3(0.0, 3.0, 9.5), Color(0.075, 0.09, 0.12), GameConfig.LAYER_WORLD)

	var well_body := StaticBody3D.new()
	well_body.name = "WakeWellCollision"
	well_body.position = PrologueConfig.WAKE_WELL_POS + Vector3(0.0, GameConfig.WAKE_WELL_COLLISION_HEIGHT * 0.5, 0.0)
	well_body.collision_layer = GameConfig.LAYER_WORLD
	well_body.collision_mask = GameConfig.LAYER_WORLD
	root.add_child(well_body)
	var well_shape := CollisionShape3D.new()
	well_shape.name = "WakeWellShape"
	var well_cyl := CylinderShape3D.new()
	well_cyl.radius = GameConfig.WAKE_WELL_COLLISION_RADIUS
	well_cyl.height = GameConfig.WAKE_WELL_COLLISION_HEIGHT
	well_shape.shape = well_cyl
	well_body.add_child(well_shape)

	var well := MeshInstance3D.new()
	well.name = "WakeWellMesh"
	var well_mesh := CylinderMesh.new()
	well_mesh.top_radius = GameConfig.WAKE_WELL_VISUAL_RADIUS_TOP
	well_mesh.bottom_radius = GameConfig.WAKE_WELL_VISUAL_RADIUS_BOTTOM
	well_mesh.height = GameConfig.WAKE_WELL_VISUAL_HEIGHT
	well_mesh.radial_segments = 24
	well.mesh = well_mesh
	well.position = PrologueConfig.WAKE_WELL_POS + Vector3(0.0, GameConfig.WAKE_WELL_VISUAL_HEIGHT * 0.5, 0.0)
	well.material_override = _wake_mat(Color(0.20, 0.22, 0.26))
	root.add_child(well)

	var moon := MeshInstance3D.new()
	var moon_mesh := SphereMesh.new()
	moon_mesh.radius = 0.42
	moon_mesh.height = 0.84
	moon.mesh = moon_mesh
	moon.position = PrologueConfig.WAKE_WELL_POS + Vector3(0.0, 0.78, 0.0)
	moon.material_override = _wake_emissive(Color(0.86, 0.90, 0.82), 1.6)
	root.add_child(moon)

	var moon_light := OmniLight3D.new()
	moon_light.position = PrologueConfig.WAKE_WELL_POS + Vector3(0.0, 1.4, 0.0)
	moon_light.light_color = Color(0.72, 0.82, 0.90)
	moon_light.light_energy = 1.1
	moon_light.omni_range = 7.0
	root.add_child(moon_light)

	var beam := MeshInstance3D.new()
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.95
	beam_mesh.bottom_radius = 1.05
	beam_mesh.height = 3.0
	beam_mesh.radial_segments = 24
	beam.mesh = beam_mesh
	beam.position = PrologueConfig.WAKE_EXIT_POS + Vector3(0.0, 1.5, 0.0)
	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(1.0, 0.82, 0.46, 0.30)
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_mat.emission_enabled = true
	beam_mat.emission = Color(1.0, 0.78, 0.42)
	beam_mat.emission_energy_multiplier = 1.9
	beam.material_override = beam_mat
	root.add_child(beam)

	var exit_light := OmniLight3D.new()
	exit_light.position = PrologueConfig.WAKE_EXIT_POS + Vector3(0.0, 1.6, 0.0)
	exit_light.light_color = Color(1.0, 0.80, 0.48)
	exit_light.light_energy = 1.4
	exit_light.omni_range = 6.0
	root.add_child(exit_light)

func _wake_box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, layer: int) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.collision_layer = layer
	sb.collision_mask = GameConfig.LAYER_WORLD
	parent.add_child(sb)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _wake_mat(color)
	sb.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	sb.add_child(cs)

func _wake_mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m

func _wake_emissive(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m

func _build_markers() -> void:
	if main == null or not (main is Node3D):
		return
	for m in PrologueConfig.ENTITY_MARKERS:
		var id: String = str(m["id"])
		var label := Label3D.new()
		label.name = "Marker_" + id
		label.text = (str(m.get("mark", "")) + " " + str(m["label"])).strip_edges()
		label.font_size = 54 if id == "exit_light" else 38
		label.pixel_size = 0.0065 if id == "exit_light" else 0.0050
		label.outline_size = 10
		label.outline_modulate = Color(0.04, 0.04, 0.05, 0.92)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		if _ui_font != null:
			label.font = _ui_font
		label.position = _marker_world_pos(id) + _marker_label_offset(id)
		label.modulate = PrologueConfig.MARK_NORMAL_COLOR
		label.visible = false
		main.add_child(label)
		_marker_labels[id] = label

func _build_step_highlight() -> void:
	if main == null or not (main is Node3D):
		return
	_step_ring = MeshInstance3D.new()
	_step_ring.name = "StepHighlightRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.92
	torus.outer_radius = 1.10
	torus.rings = 24
	torus.ring_segments = 8
	_step_ring.mesh = torus
	_step_ring_mat = StandardMaterial3D.new()
	_step_ring_mat.albedo_color = Color(PrologueConfig.MARK_HIGHLIGHT_COLOR.r, PrologueConfig.MARK_HIGHLIGHT_COLOR.g, PrologueConfig.MARK_HIGHLIGHT_COLOR.b, 0.72)
	_step_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_step_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_step_ring_mat.emission_enabled = true
	_step_ring_mat.emission = PrologueConfig.MARK_HIGHLIGHT_COLOR
	_step_ring_mat.emission_energy_multiplier = 0.9
	_step_ring.material_override = _step_ring_mat
	_step_ring.position = Vector3.ZERO
	_step_ring.visible = false
	main.add_child(_step_ring)

func _marker_world_pos(id: String) -> Vector3:
	match id:
		"memory_villager":
			return PrologueConfig.MEMORY_VILLAGER_POS + Vector3(0.0, 2.05, 0.0)
		"prologue_dummy":
			return PrologueConfig.PROLOGUE_DUMMY_POS + Vector3(0.0, 1.95, 0.0)
		"wine_pool":
			return GameConfig.POOL_POS + Vector3(0.0, 1.25, 0.0)
		"chen":
			return GameConfig.CHEN_POS + Vector3(0.0, 2.25, 0.0)
		"notice":
			return GameConfig.NOTICE_POS + Vector3(0.0, 2.05, 0.0)
		"hall":
			return Vector3(GameConfig.HALL_CENTER.x, GameConfig.HALL_SIZE.y + 0.8, GameConfig.HALL_CENTER.z)
		"well":
			return PrologueConfig.WAKE_WELL_POS + Vector3(0.0, PrologueConfig.WAKE_WELL_LABEL_HEIGHT, 0.0)
		"exit_light":
			return PrologueConfig.WAKE_EXIT_POS + Vector3(0.0, 2.95, 0.0)
	return Vector3.ZERO

func _marker_label_offset(id: String) -> Vector3:
	match id:
		"well":
			return PrologueConfig.WAKE_WELL_LABEL_OFFSET
		"exit_light":
			return Vector3(-1.0, 0.60, 0.0)
	return Vector3.ZERO

func _marker_radius(id: String) -> float:
	match id:
		"memory_villager":
			return PrologueConfig.MEMORY_VILLAGER_RADIUS
		"prologue_dummy":
			return PrologueConfig.PROLOGUE_DUMMY_RADIUS
		"wine_pool":
			return PrologueConfig.BIND_RADIUS
		"chen", "notice":
			return 2.2
		"well":
			return 2.4
		"exit_light":
			return PrologueConfig.WAKE_EXIT_RADIUS
	return 0.0

func _marker_visible(id: String) -> bool:
	if phase == Phase.PROLOGUE_WAKE:
		return id == "well" or id == "exit_light"
	if phase == Phase.VILLAGE_PROLOGUE or phase == Phase.BOUND or phase == Phase.SELECTING:
		return id != "well" and id != "exit_light"
	return false

func _highlighted_marker() -> String:
	match phase:
		Phase.PROLOGUE_WAKE:
			return "exit_light"
		Phase.VILLAGE_PROLOGUE:
			match village_step():
				0:
					return "memory_villager"
				1:
					return "prologue_dummy"
			return "wine_pool"
		Phase.BOUND, Phase.SELECTING:
			return "wine_pool"
	return ""

func _update_markers() -> void:
	var hl: String = _highlighted_marker()
	for m in PrologueConfig.ENTITY_MARKERS:
		var id: String = str(m["id"])
		var label: Label3D = _marker_labels.get(id)
		if label == null or not is_instance_valid(label):
			continue
		var vis: bool = _marker_visible(id)
		label.visible = vis
		if not vis:
			continue
		if id == hl:
			label.modulate = PrologueConfig.MARK_HIGHLIGHT_COLOR
		elif str(m.get("mark", "")) != "":
			label.modulate = PrologueConfig.MARK_DIM_COLOR
		else:
			var c: Color = m.get("color", PrologueConfig.MARK_NORMAL_COLOR)
			label.modulate = c
	var hl_label: Label3D = _marker_labels.get(hl) if hl != "" else null
	if _step_ring != null:
		_step_ring.visible = hl_label != null and bool(hl_label.visible)
		if _step_ring.visible:
			var rp: Vector3 = _marker_world_pos(hl)
			_step_ring.position = Vector3(rp.x, 0.06, rp.z)
			if hl == "wine_pool":
				_step_ring.scale = Vector3(1.35, 1.0, 1.35)
			else:
				_step_ring.scale = Vector3.ONE

func get_entity_markers() -> Array:
	var out: Array = []
	var hl: String = _highlighted_marker()
	for m in PrologueConfig.ENTITY_MARKERS:
		var id: String = str(m["id"])
		var vis: bool = _marker_visible(id)
		var c: Color = m.get("color", PrologueConfig.MARK_NORMAL_COLOR)
		out.append({
			"id": id,
			"label": str(m["label"]),
			"mark": str(m.get("mark", "")),
			"pos": _marker_world_pos(id),
			"radius": _marker_radius(id),
			"color": [c.r, c.g, c.b, c.a],
			"suggested_color": [PrologueConfig.MARK_HIGHLIGHT_COLOR.r, PrologueConfig.MARK_HIGHLIGHT_COLOR.g, PrologueConfig.MARK_HIGHLIGHT_COLOR.b, 1.0],
			"highlighted": id == hl,
			"dimmed": vis and id != hl and str(m.get("mark", "")) != "",
			"visible": vis,
			"phase": str(m.get("phase", "")),
		})
	return out

func _set_camera_locked(locked: bool) -> void:
	camera_input_locked = locked
	mouse_mode_intended = Input.MOUSE_MODE_VISIBLE if locked else Input.MOUSE_MODE_CAPTURED
	if camera_rig != null and camera_rig.has_method("set_input_locked"):
		camera_rig.set_input_locked(locked)
	else:
		Input.mouse_mode = mouse_mode_intended

func _enter_wake() -> void:
	if player == null:
		return
	wake_elapsed = 0.0
	player.global_position = PrologueConfig.WAKE_SPAWN_POS
	player.velocity = Vector3.ZERO
	player.bounds_center = PrologueConfig.WAKE_CENTER
	player.bounds_half = PrologueConfig.WAKE_BOUNDS_HALF
	player.respawn_pos = PrologueConfig.WAKE_SPAWN_POS
	player.actions_enabled = not GameConfig.PROLOGUE_WAKE_LOCK_ACTIONS
	player.move_speed_mult = GameConfig.PROLOGUE_WAKE_MOVE_MULT
	if camera_rig != null:
		camera_rig.yaw = PrologueConfig.WAKE_CAM_YAW_DEG

func _exit_wake_instant() -> void:
	if player == null:
		return
	player.global_position = GameConfig.PLAYER_SPAWN_POS
	player.velocity = Vector3.ZERO
	player.bounds_center = Vector3.ZERO
	player.bounds_half = Vector2(GameConfig.BOUNDARY_X, GameConfig.BOUNDARY_Z)
	player.respawn_pos = GameConfig.PLAYER_SPAWN_POS
	player.actions_enabled = true
	player.move_speed_mult = 1.0
	if camera_rig != null:
		camera_rig.yaw = GameConfig.ENTRY_CAM_YAW_DEG

func start_transition_to_village() -> bool:
	if phase != Phase.PROLOGUE_WAKE or transition_active:
		return false
	transition_active = true
	transition_phase = "out"
	transition_timer = 0.0
	transition_alpha = 0.0
	transition_count += 1
	phase = Phase.TRANSITION_TO_VILLAGE
	task_text = "序章：走向村口…"
	if player != null:
		player.controls_locked = true
	_set_camera_locked(true)
	if hud != null:
		hud.set_f_prompt("")
		hud.set_goal(task_text)
	if _fade_rect != null:
		_fade_rect.visible = true
		_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	for id in _marker_labels.keys():
		var ml: Label3D = _marker_labels[id]
		if ml != null and is_instance_valid(ml):
			ml.visible = false
	if _step_ring != null:
		_step_ring.visible = false
	_stuck_anchor_valid = false
	stuck_seconds = 0.0
	return true

func _tick_transition(delta: float) -> void:
	transition_timer += delta
	match transition_phase:
		"out":
			transition_alpha = clampf(transition_timer / maxf(PrologueConfig.FADE_OUT_TIME, 0.001), 0.0, 1.0)
			if transition_timer >= PrologueConfig.FADE_OUT_TIME:
				transition_phase = "hold"
				transition_timer = 0.0
				_exit_wake_instant()
		"hold":
			transition_alpha = 1.0
			if transition_timer >= PrologueConfig.FADE_HOLD_TIME:
				transition_phase = "in"
				transition_timer = 0.0
		"in":
			transition_alpha = 1.0 - clampf(transition_timer / maxf(PrologueConfig.FADE_IN_TIME, 0.001), 0.0, 1.0)
			if transition_timer >= PrologueConfig.FADE_IN_TIME:
				_finish_transition()
	if _fade_rect != null:
		_fade_rect.color = Color(0.0, 0.0, 0.0, transition_alpha)
		_fade_rect.visible = transition_alpha > 0.001

func _finish_transition() -> void:
	transition_active = false
	transition_phase = ""
	transition_alpha = 0.0
	phase = Phase.VILLAGE_PROLOGUE
	if player != null:
		player.actions_enabled = true
		player.move_speed_mult = 1.0
	if _fade_rect != null:
		_fade_rect.visible = false
		_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	if player != null:
		player.controls_locked = false
	_set_camera_locked(false)
	task_text = village_step_goal()
	if hud != null:
		hud.set_goal(task_text)
		hud.set_f_prompt("")
	_update_markers()
	_stuck_anchor_valid = false
	stuck_seconds = 0.0

func get_wake_well_info() -> Dictionary:
	var well_pos: Vector3 = PrologueConfig.WAKE_WELL_POS
	var col_center: Vector3 = well_pos + Vector3(0.0, GameConfig.WAKE_WELL_COLLISION_HEIGHT * 0.5, 0.0)
	var spawn_pos: Vector3 = PrologueConfig.WAKE_SPAWN_POS
	var center_dist: float = _dist_xz(spawn_pos, well_pos)
	var edge_clearance: float = center_dist - GameConfig.WAKE_WELL_COLLISION_RADIUS
	var capsule_clearance: float = edge_clearance - GameConfig.WAKE_PLAYER_CAPSULE_RADIUS
	var label_pos: Vector3 = well_pos + Vector3(0.0, PrologueConfig.WAKE_WELL_LABEL_HEIGHT, 0.0) + PrologueConfig.WAKE_WELL_LABEL_OFFSET
	var yaw_deg: float = PrologueConfig.WAKE_SPAWN_YAW_DEG
	var fwd := Vector3(-sin(deg_to_rad(yaw_deg)), 0.0, -cos(deg_to_rad(yaw_deg)))
	var v_center := well_pos + Vector3(0.0, GameConfig.WAKE_WELL_VISUAL_HEIGHT * 0.5, 0.0)
	return {
		"well_pos": [snappedf(well_pos.x, 0.001), snappedf(well_pos.y, 0.001), snappedf(well_pos.z, 0.001)],
		"collision_center": [snappedf(col_center.x, 0.001), snappedf(col_center.y, 0.001), snappedf(col_center.z, 0.001)],
		"collision_radius": GameConfig.WAKE_WELL_COLLISION_RADIUS,
		"collision_height": GameConfig.WAKE_WELL_COLLISION_HEIGHT,
		"collision_shape": "CylinderShape3D",
		"collision_layer": GameConfig.LAYER_WORLD,
		"visual_center": [snappedf(v_center.x, 0.001), snappedf(v_center.y, 0.001), snappedf(v_center.z, 0.001)],
		"visual_radius_top": GameConfig.WAKE_WELL_VISUAL_RADIUS_TOP,
		"visual_radius_bottom": GameConfig.WAKE_WELL_VISUAL_RADIUS_BOTTOM,
		"visual_height": GameConfig.WAKE_WELL_VISUAL_HEIGHT,
		"spawn_pos": [snappedf(spawn_pos.x, 0.001), snappedf(spawn_pos.y, 0.001), snappedf(spawn_pos.z, 0.001)],
		"spawn_yaw_deg": yaw_deg,
		"spawn_forward": [snappedf(fwd.x, 0.001), snappedf(fwd.y, 0.001), snappedf(fwd.z, 0.001)],
		"spawn_well_center_distance": snappedf(center_dist, 0.001),
		"spawn_well_edge_clearance": snappedf(edge_clearance, 0.001),
		"spawn_well_capsule_clearance": snappedf(capsule_clearance, 0.001),
		"spawn_well_clearance_min": GameConfig.WAKE_SPAWN_WELL_CLEARANCE_MIN,
		"spawn_well_clearance_max": GameConfig.WAKE_SPAWN_WELL_CLEARANCE_MAX,
		"label_pos": [snappedf(label_pos.x, 0.001), snappedf(label_pos.y, 0.001), snappedf(label_pos.z, 0.001)],
		"path_avoid_point": [snappedf(GameConfig.WAKE_PATH_AVOID_POINT.x, 0.001), snappedf(GameConfig.WAKE_PATH_AVOID_POINT.y, 0.001), snappedf(GameConfig.WAKE_PATH_AVOID_POINT.z, 0.001)],
	}

func get_hooks() -> Dictionary:
	var wake_well: Dictionary = get_wake_well_info()
	var ch1_hooks: Dictionary = main.chapter1.get_hooks() if main != null and main.get("chapter1") != null else {}
	return {
		"phase": phase,
		"phase_name": phase_name(),
		"flow_stage": flow_stage(),
		"flow_stage_name": flow_stage_name(),
		"mainline_started": mainline_started,
		"opening_active": opening_active,
		"opening_page": opening_page,
		"opening_page_count": opening_page_count,
		"opening_elapsed": opening_elapsed,
		"opening_skipped": opening_skipped,
		"opening_auto_unlocked": opening_auto_unlocked,
		"opening_history": opening_history.duplicate(true),
		"task_text": task_text,
		"task_badge": task_badge,
		"memory_talked": memory_talked,
		"dummy_defeated": dummy_defeated,
		"pool_bound": pool_bound,
		"binding_active": binding_active,
		"binding_completed": pool_bound and not binding_active,
		"binding_line_index": binding_index,
		"binding_line_count": binding_line_count(),
		"binding_played_count": binding_played_count,
		"memory_dialogue_stage": ("showing" if (main != null and bool(main.get("dialogue_open")) and str(main.get("dialogue_source")) == "memory_villager") else ("done" if memory_talked else "idle")),
		"memory_dialogue_open": main != null and bool(main.get("dialogue_open")) and str(main.get("dialogue_source")) == "memory_villager",
		"memory_dialogue_title": PrologueConfig.MEMORY_VILLAGER_TITLE,
		"memory_dialogue_text": PrologueConfig.MEMORY_VILLAGER_TEXT,
		"memory_dialogue_lines": PrologueConfig.MEMORY_VILLAGER_TEXT.split("\n"),
		"system_panel_open": main != null and bool(main.get("rulebook_open")),
		"system_panel_tab_index": int(main.system_panel.get("tab_index")) if main != null and main.get("system_panel") != null else -1,
		"system_panel_tab_name": str(PrologueConfig.PANEL_TABS[int(main.system_panel.get("tab_index"))]) if main != null and main.get("system_panel") != null else "",
		"system_panel_mouse_mode_required": "visible",
		"name_gender_split": PrologueConfig.NAME_GENDER_SPLIT,
		"name_presets": PrologueConfig.NAME_PRESETS.duplicate(),
		"male_presets": PrologueConfig.MALE_NAME_PRESETS.duplicate(),
		"female_presets": PrologueConfig.FEMALE_NAME_PRESETS.duplicate(),
		"name_random_pool": [],
		"name_list_shared": false,
		"name_list_source": PrologueConfig.NAME_LIST_SOURCE,
		"name_source_file": PrologueConfig.NAME_SOURCE_FILE,
		"name_source_lines": PrologueConfig.NAME_SOURCE_LINES,
		"name_appendix_raw": PrologueConfig.NAME_APPENDIX_RAW,
		"name_gender_rule_status": PrologueConfig.NAME_RULE_STATUS,
		"name_default_male": PrologueConfig.NAME_DEFAULT_MALE,
		"name_default_female": PrologueConfig.NAME_DEFAULT_FEMALE,
		"name_custom_enabled": PrologueConfig.NAME_CUSTOM_ENABLED,
		"name_random_enabled": PrologueConfig.NAME_RANDOM_ENABLED,
		"name_applied_source": str(applied.get("name_source", "")),
		"selected_name": select_ctrl.name_text() if select_ctrl != null and select_ctrl.has_method("name_text") else "",
		"name_selected_gender": str(PrologueConfig.GENDERS[select_ctrl.gender_index]) if select_ctrl != null and select_ctrl.gender_index >= 0 and select_ctrl.gender_index < PrologueConfig.GENDERS.size() else "",
		"selected_gender": str(PrologueConfig.GENDERS[select_ctrl.gender_index]) if select_ctrl != null and select_ctrl.gender_index >= 0 and select_ctrl.gender_index < PrologueConfig.GENDERS.size() else "",
		"applied_name": player_name if confirmed else "",
		"name_selected_confirmed": player_name if confirmed else "",
		"name_confirmed": confirmed,
		"name_unnamed": not confirmed,
		"player_name_display": player_name if confirmed and player_name != "" else "未定名",
		"player_name_label_visible": _name_label != null and is_instance_valid(_name_label) and _name_label.visible,
		"name_applied_ok": confirmed and player_name != "" and str(applied.get("name", "")) == player_name and _name_label != null and is_instance_valid(_name_label) and _name_label.visible and _name_label.text == player_name,
		"panel_tabs": panel_tabs.duplicate(),
		"panel_open": panel_open,
		"panel_open_count": panel_open_count,
		"panel_demo_done": panel_demo_done,
		"narrator_speaker": narrator_speaker,
		"narrator_text": narrator_text,
		"narrator_timer": narrator_timer,
		"narrator_history": narrator_history.duplicate(true),
		"smoke_puff_active": smoke_puff_active,
		"smoke_puff_timer": smoke_puff_timer,
		"stuck_seconds": stuck_seconds,
		"stuck_hint_count": stuck_hint_count,
		"stuck_phase": stuck_phase,
		"stuck_seconds_limit": stuck_seconds_override if stuck_seconds_override > 0.0 else PrologueConfig.STUCK_HINT_SECONDS,
		"confirmed": confirmed,
		"player_name": player_name,
		"gender": gender,
		"origin": origin_name,
		"school": school_name,
		"school_color": [school_color.r, school_color.g, school_color.b, school_color.a],
		"talents": talents.duplicate(),
		"points": points.duplicate(true),
		"remaining_points": int(select_ctrl.remaining_points()) if select_ctrl != null and select_ctrl.has_method("remaining_points") else 0,
		"appearance": appearance_name,
		"body_scale": body_scale,
		"bonuses": bonuses.duplicate(true),
		"attack_damage": attack_damage(),
		"max_hp": int(player.max_hp) if player != null else 0,
		"hp": int(player.hp) if player != null else 0,
		"reselect_count": select_ctrl.get("reselect_count") if select_ctrl != null else 0,
		"save_exists": PrologueSave.exists(),
		"last_save_ok": last_save_ok,
		"save_path": PrologueConfig.SAVE_PATH,
		"save_payload": save_payload.duplicate(true),
		"resumed_from_save": resumed_from_save,
		"startup_from_fresh": startup_from_fresh,
		"startup_save_discarded": startup_save_discarded,
		"startup_save_policy": PrologueConfig.STARTUP_SAVE_POLICY,
		"run_version": PrologueConfig.RUN_VERSION,
		"main_scene": PrologueConfig.MAIN_SCENE_PATH,
		"save_wiped_for_restart": save_wiped_for_restart,
		"player_name_label": _name_label.text if _name_label != null and is_instance_valid(_name_label) else "",
		"village_step": village_step(),
		"village_step_name": ["A", "B", "C"][clampi(village_step(), 0, 2)],
		"village_step_count": 3,
		"village_step_goal": village_step_goal(),
		"transition_active": transition_active,
		"transition_phase": transition_phase,
		"transition_alpha": transition_alpha,
		"transition_count": transition_count,
		"wake_elapsed": wake_elapsed,
		"wake_wakeup_buffer": PrologueConfig.WAKE_WAKEUP_BUFFER,
		"wake_trigger_radius": PrologueConfig.WAKE_TRIGGER_RADIUS,
		"wake_spawn_exit_distance": PrologueConfig.WAKE_SPAWN_EXIT_DISTANCE,
		"wake_auto_transition": PrologueConfig.WAKE_AUTO_TRANSITION,
		"wake_f_interact": PrologueConfig.WAKE_F_INTERACT,
		"wake_spawn_pos": [snappedf(PrologueConfig.WAKE_SPAWN_POS.x, 0.001), snappedf(PrologueConfig.WAKE_SPAWN_POS.y, 0.001), snappedf(PrologueConfig.WAKE_SPAWN_POS.z, 0.001)],
		"wake_spawn_yaw_deg": PrologueConfig.WAKE_SPAWN_YAW_DEG,
		"wake_spawn_forward": wake_well.get("spawn_forward", []),
		"wake_well_pos": wake_well.get("well_pos", []),
		"wake_well_collision_center": wake_well.get("collision_center", []),
		"wake_well_collision_radius": wake_well.get("collision_radius", 0.0),
		"wake_well_collision_height": wake_well.get("collision_height", 0.0),
		"wake_well_label_pos": wake_well.get("label_pos", []),
		"wake_spawn_well_clearance": wake_well.get("spawn_well_capsule_clearance", 0.0),
		"wake_well": wake_well,
		"wake_exit_pos": [PrologueConfig.WAKE_EXIT_POS.x, PrologueConfig.WAKE_EXIT_POS.y, PrologueConfig.WAKE_EXIT_POS.z],
		"camera_input_locked": camera_input_locked,
		"mouse_mode": int(Input.mouse_mode),
		"mouse_mode_intended": mouse_mode_intended,
		"entity_markers": get_entity_markers(),
		"entity_labels_visible": _marker_labels.size(),
		"select_step": int(select_ctrl.get("step")) if select_ctrl != null else 0,
		"select_step_name": str(select_ctrl.call("step_name")) if select_ctrl != null and select_ctrl.has_method("step_name") else "",
		"select_step_count": PrologueConfig.SELECT_STEP_COUNT,
		"select_mouse_only": PrologueConfig.SELECT_MOUSE_ONLY,
		"select_cancel_popup": bool(select_ctrl.get("_popup").visible) if select_ctrl != null and select_ctrl.get("_popup") != null else false,
		"select_can_next": bool(select_ctrl.call("can_next")) if select_ctrl != null and select_ctrl.has_method("can_next") else false,
		"select_next_block_reason": str(select_ctrl.call("next_block_reason")) if select_ctrl != null and select_ctrl.has_method("next_block_reason") else "",
		"enemy_hp_ratios": ch1_hooks.get("enemy_hp_ratios", {}),
		"enemy_active_states": ch1_hooks.get("enemy_active_states", {}),
		"enemy_label_priorities": ch1_hooks.get("enemy_label_priorities", {}),
		"damage_settled": ch1_hooks.get("damage_settled", false),
		"last_attack_target": ch1_hooks.get("last_attack_target", ""),
		"last_attack_damage": ch1_hooks.get("last_attack_damage", 0),
		"last_attack_hp_before": ch1_hooks.get("last_attack_hp_before", 0),
		"last_attack_hp_after": ch1_hooks.get("last_attack_hp_after", 0),
		"damage_settled_count": ch1_hooks.get("damage_settled_count", 0),
	}

func set_stuck_seconds_override(value: float) -> void:
	stuck_seconds_override = value
	stuck_seconds = 0.0

func reset_stuck_state() -> void:
	stuck_seconds = 0.0
	stuck_hinted_phases.clear()
	stuck_hint_count = 0
	stuck_phase = ""
	_stuck_anchor_valid = false

func get_dummy_hooks() -> Dictionary:
	if dummy != null and dummy.has_method("get_hooks"):
		return dummy.get_hooks()
	return {}
