## M7 音频接入测试（headless，不依赖场景/玩家节点）
## 断言：manifest 索引、BGM 切换/同曲不重启/淡出、ambient 按区映射、sfx 并发与缺文件容错、
## 音量/静音设置往返、各场景选曲映射正确、headless 不报错。
## 运行：$G --headless --path <xun> --script res://tests/test_m7_audio.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _done: bool = false

var _am: Node
var _gs: Node
var _dt: Node


func _initialize() -> void:
	_am = root.get_node_or_null("AudioManager")
	_gs = root.get_node_or_null("GameState")
	_dt = root.get_node_or_null("DataTables")


func _process(_delta: float) -> bool:
	if _done:
		return false
	_done = true
	_run()
	_finish()
	return false


func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
		print("FAIL: " + label)


func _run() -> void:
	_check("AudioManager 已就绪", _am != null)
	_check("GameState 已就绪", _gs != null)
	_check("DataTables 已就绪", _dt != null)
	if _am == null:
		return

	# ---------- manifest 索引 ----------
	_check("manifest 共 112 条", _am.manifest_row("bgm_menu_theme").size() > 0 and _am.manifest_row("amb_wind_forest").size() > 0 and _am.manifest_row("sfx_battle_hit_light_01").size() > 0)
	var bgm_cnt := 0
	var amb_cnt := 0
	var sfx_b_cnt := 0
	var sfx_u_cnt := 0
	var all_files_exist := true
	for id in _am._manifest.keys():
		var row: Dictionary = _am._manifest[id]
		match str(row.get("kind", "")):
			"bgm": bgm_cnt += 1
			"ambient": amb_cnt += 1
			"sfx_battle": sfx_b_cnt += 1
			"sfx_ui": sfx_u_cnt += 1
		var p: String = _am._resource_path(str(row.get("file", "")))
		if not ResourceLoader.exists(p):
			all_files_exist = false
	_check("BGM 32 条", bgm_cnt == 32)
	_check("环境音 8 条", amb_cnt == 8)
	_check("战斗音效 62 条", sfx_b_cnt == 62)
	_check("界面音效 28 条", sfx_u_cnt == 28)
	_check("manifest 全部文件在磁盘存在", all_files_exist)
	var menu_row: Dictionary = _am.manifest_row("bgm_menu_theme")
	_check("菜单 BGM 行字段齐全", str(menu_row.get("kind", "")) == "bgm" and str(menu_row.get("file", "")) != "")

	# ---------- cue 映射表 ----------
	var cues: Array = _am.cue_keys()
	for cue in ["menu", "area_01", "area_02", "area_03", "area_04", "area_05", "area_06", "area_07", "area_08", "battle_normal", "boss", "ending_sad", "ending_dawn", "tavern", "wine_cellar", "ferry", "shop_rest", "shrine", "forest", "road_travel", "chase"]:
		_check("cue 表含 %s" % cue, cues.has(cue))
	_check("八区映射完整", cues.has("area_01") and cues.has("area_02") and cues.has("area_03") and cues.has("area_04") and cues.has("area_05") and cues.has("area_06") and cues.has("area_07") and cues.has("area_08"))
	_check("夜曲变体已登记", cues.has("area_01_night"))

	# 选曲正确性
	_check("主菜单选曲", str(_am.cue_row("menu").get("bgm_id", "")) == "bgm_menu_theme")
	_check("普通战斗选曲", str(_am.cue_row("battle_normal").get("bgm_id", "")) == "bgm_encounter")
	_check("Boss 选曲", str(_am.cue_row("boss").get("bgm_id", "")) == "bgm_boss_soul")
	_check("悲凉结局选曲", str(_am.cue_row("ending_sad").get("bgm_id", "")) == "bgm_sad_ending")
	_check("破晓结局选曲", str(_am.cue_row("ending_dawn").get("bgm_id", "")) == "bgm_dawn")
	_check("第五区专属曲", str(_am.cue_row("area_05").get("bgm_id", "")) == "bgm_area05_cellar")
	_check("酒肆环境音", _am.cue_row("tavern").get("ambient_ids", []).has("amb_tavern_crowd"))
	_check("山林环境音", _am.cue_row("area_02").get("ambient_ids", []).has("amb_wind_forest"))
	# M7 补：八区专属探索曲 / 八区 Boss 曲 / 普通战斗轮换二
	_check("第二区专属曲", str(_am.cue_row("area_02").get("bgm_id", "")) == "bgm_area02_bamboo")
	_check("第八区专属曲", str(_am.cue_row("area_08").get("bgm_id", "")) == "bgm_area08_pass")
	_check("战斗轮换二选曲", str(_am.cue_row("battle_normal_b").get("bgm_id", "")) == "bgm_encounter_b")
	_check("第一区 Boss 专属曲", str(_am.cue_row("boss_area01").get("bgm_id", "")) == "bgm_boss_area01")
	_check("第八区 Boss 专属曲", str(_am.cue_row("boss_area08").get("bgm_id", "")) == "bgm_boss_area08")

	# area cue 解析
	_check("area_id 解析 area_01", _am.cue_for_area("area_01") == "area_01")
	_check("夜曲变体解析", _am.cue_for_area("area_01", true) == "area_01_night")
	_check("未登记区域回落 area_01", _am.cue_for_area("area_99") == "area_01")

	# ---------- BGM 切换 / 同曲不重启 / 停止 ----------
	_am.play_bgm_id("bgm_menu_theme")
	_check("播放后 current_bgm_id 为菜单曲", _am.current_bgm_id() == "bgm_menu_theme")
	var stream_before: AudioStream = _am._bgm_player.stream
	_am.play_bgm_id("bgm_menu_theme")
	_check("同曲重播不重启（流对象不变）", _am._bgm_player.stream == stream_before)
	_check("同曲重播 current 不变", _am.current_bgm_id() == "bgm_menu_theme")
	_am.play_bgm_id("bgm_encounter")
	_check("切曲后 current 为遭遇战", _am.current_bgm_id() == "bgm_encounter")
	_am.stop_bgm(0.0)
	_check("停止后 current 清空", _am.current_bgm_id() == "")
	var before_cursor: String = _am.current_bgm_id()
	_am.play_bgm_id("not_exist_track")
	_check("未登记 BGM id 不污染 current", _am.current_bgm_id() == before_cursor)
	# 旧路径签名兼容
	_am.play_bgm("res://assets/audio/bgm/menu_theme.wav", 0.0)
	_check("旧 play_bgm 路径签名可播放", _am._bgm_player.stream != null)
	_am.play_bgm("res://assets/audio/bgm/no_such.wav", 0.0)
	_check("旧 play_bgm 缺文件静默停止", not _am._bgm_player.playing)

	# ---------- 环境音分层 ----------
	_am.stop_all_ambient(0.0)
	_am.play_ambient("amb_wind_forest")
	_check("挂一层环境音", _am.active_ambient_ids().has("amb_wind_forest"))
	_am.play_ambient("amb_wind_forest")
	_check("同环境音重复挂不叠加", _am.active_ambient_ids().size() == 1)
	_am.stop_ambient("amb_wind_forest", 0.0)
	_check("停止指定环境音", not _am.active_ambient_ids().has("amb_wind_forest"))

	_am.play_cue("area_02", 0.0)
	_check("cue 挂山林环境音", _am.active_ambient_ids().has("amb_wind_forest"))
	_am.play_cue("tavern", 0.0)
	_check("切场景移除旧环境音层", not _am.active_ambient_ids().has("amb_wind_forest"))
	_check("cue 挂酒肆环境音", _am.active_ambient_ids().has("amb_tavern_crowd"))
	_am.stop_all_ambient(0.0)
	_check("停止全部环境音", _am.active_ambient_ids().is_empty())

	# ---------- 音效并发池与容错 ----------
	_check("音效池容量 ≥12", _am._sfx_pool.size() >= 12)
	var ok_real: bool = _am.play_sfx_id("sfx_battle_hit_light_01")
	_check("真实音效 id 播放返回 true", ok_real)
	var ok_missing: bool = _am.play_sfx_id("sfx_not_exist")
	_check("未登记音效 id 返回 false", ok_missing == false)
	var ok_path: bool = _am.play_sfx("res://assets/audio/sfx/no_such.wav")
	_check("缺文件路径返回 false", ok_path == false)
	for i in range(20):
		_am.play_sfx_id("sfx_battle_swing_01")
	_check("并发 20 路不无限建节点（池容量不变）", _am._sfx_pool.size() == 12)

	# ---------- 音量 / 静音设置往返 ----------
	_check("默认主音量 1.0", absf(_am.get_master_volume() - 1.0) < 0.001)
	_check("默认未静音", not _am.is_muted())
	_check("默认环境音量 0.7", absf(_am.get_ambient_volume() - 0.7) < 0.001)
	_am.set_master_volume(0.3)
	_check("主音量设置往返", absf(_am.get_master_volume() - 0.3) < 0.001)
	_check("主音量写入 GameState", absf(float(_gs.get_setting("audio_master_volume", 1.0)) - 0.3) < 0.001)
	_am.set_muted(true)
	_check("静音标记往返", _am.is_muted())
	_check("静音写入 GameState", bool(_gs.get_setting("audio_muted", false)))
	_am.set_ambient_volume(0.4)
	_check("环境音量设置往返", absf(_am.get_ambient_volume() - 0.4) < 0.001)
	_am.set_master_volume(1.8)
	_check("主音量越界 clamp 到 1.0", absf(_am.get_master_volume() - 1.0) < 0.001)
	_am.set_master_volume(-0.5)
	_check("主音量负值 clamp 到 0.0", absf(_am.get_master_volume() - 0.0) < 0.001)
	# apply_settings 从 GameState 重读
	_gs.set_setting("audio_master_volume", 0.55)
	_gs.set_setting("audio_muted", false)
	_gs.set_setting("audio_ambient_volume", 0.25)
	_am.apply_settings()
	_check("apply_settings 重读主音量", absf(_am.get_master_volume() - 0.55) < 0.001)
	_check("apply_settings 重读环境音量", absf(_am.get_ambient_volume() - 0.25) < 0.001)
	# 复位，避免污染后续用例
	_am.set_master_volume(1.0)
	_am.set_muted(false)
	_am.set_ambient_volume(0.7)

	# ---------- 设置面板音量/画质控件接线（静态断言；设置逻辑在共享 SettingsPanel） ----------
	var settings_src := FileAccess.get_file_as_string("res://scripts/ui/settings_panel.gd")
	_check("设置面板挂主音量接口", settings_src.contains("set_master_volume"))
	_check("设置面板挂静音接口", settings_src.contains("set_muted"))
	_check("设置面板挂环境音量接口", settings_src.contains("set_ambient_volume"))
	_check("设置面板挂画质档接口", settings_src.contains("set_quality_tier"))

	# ---------- 画质三档（M7） ----------
	_check("默认画质档 medium", _gs.get_quality_tier() == "medium")
	_gs.set_quality_tier("low")
	_check("画质档 low 往返", _gs.get_quality_tier() == "low")
	_gs.set_quality_tier("high")
	_check("画质档 high 往返", _gs.get_quality_tier() == "high")
	_gs.set_quality_tier("ultra")
	_check("非法画质档回落 medium", _gs.get_quality_tier() == "medium")
	_gs.set_quality_tier("medium")
	var atm_script := load("res://scripts/fx/atmosphere.gd")
	_check("atmosphere 含三档参数表", atm_script != null and atm_script.QUALITY_TABLE.size() == 3)


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
