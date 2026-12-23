extends Node
## AudioManager：BGM 淡入淡出、环境音分层、音效并发池（设计书 10.6 / 12.4）。
## 数据驱动：曲目与场景映射读 data/numbers/audio_manifest.csv 与 audio_cues.csv，
## 脚本内不硬编码素材路径。headless / 无声卡（dummy 驱动）下缺文件静默返回，不报错。
## 兼容旧签名：play_bgm(path, fade_time)、stop_bgm(fade_time)、play_sfx(path, volume_db)、
## make_click_stream() 保留可用；新增按 manifest id 播放的 play_bgm_id / play_sfx_id 与环境音接口。

const SFX_POOL_SIZE := 12
const BGM_BASE_DB := -10.0
const AMBIENT_BASE_DB := -18.0
const _MANIFEST_TABLE := "audio_manifest"
const _CUES_TABLE := "audio_cues"

## 场景 cue 键 -> 行字典（{bgm_id, ambient_ids: Array, note}）
var _cues: Dictionary = {}
## manifest id -> 行字典（{file, kind, loop, used_in, title, ...}）
var _manifest: Dictionary = {}

var _bgm_player: AudioStreamPlayer
var _bgm_tween: Tween
var _current_bgm_id: String = ""
## 环境音层：ambient id -> {player: AudioStreamPlayer, tween: Tween}
var _ambient: Dictionary = {}
var _sfx_pool: Array = []
var _sfx_cursor: int = 0

# ---- 音量设置（读 GameState.settings，随存档往返）----
var _master_volume: float = 1.0
var _muted: bool = false
var _ambient_volume: float = 0.7


func _ready() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "BgmPlayer"
	add_child(_bgm_player)
	for i in range(SFX_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.name = "SfxPlayer%d" % i
		add_child(player)
		_sfx_pool.append(player)
	_load_manifest()
	_load_cues()
	_read_settings_from_state()
	_apply_volume()


## 退出清理：停止播放并释放 stream，避免强制退出时 AudioStreamPlayback 仍持有 BGM 资源。
func _exit_tree() -> void:
	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()
	for entry in _ambient.values():
		var ap: AudioStreamPlayer = entry.get("player") if entry is Dictionary else null
		if ap != null:
			ap.stop()
			ap.stream = null
		var tw: Tween = entry.get("tween") if entry is Dictionary else null
		if tw != null and tw.is_valid():
			tw.kill()
	for p in _sfx_pool:
		if p != null:
			p.stop()
			p.stream = null
	if _bgm_player != null:
		_bgm_player.stop()
		_bgm_player.stream = null


# ============================================================ 表读取

func _table_rows(table: String) -> Array:
	var dt := get_tree().root.get_node_or_null("DataTables")
	if dt != null and dt.has_method("get_table"):
		return dt.call("get_table", table)
	return []


func _load_manifest() -> void:
	_manifest.clear()
	for row in _table_rows(_MANIFEST_TABLE):
		var id := str(row.get("id", ""))
		if id == "":
			continue
		_manifest[id] = {
			"file": str(row.get("file", "")),
			"kind": str(row.get("kind", "")),
			"loop": int(row.get("loop", 0)),
			"used_in": str(row.get("used_in", "")),
			"title": str(row.get("title", "")),
		}


func _load_cues() -> void:
	_cues.clear()
	for row in _table_rows(_CUES_TABLE):
		var cue := str(row.get("cue", ""))
		if cue == "":
			continue
		var amb_raw := str(row.get("ambient_ids", ""))
		var amb_ids: Array = []
		for part in amb_raw.split(","):
			var pid := part.strip_edges()
			if pid != "":
				amb_ids.append(pid)
		_cues[cue] = {
			"bgm_id": str(row.get("bgm_id", "")),
			"ambient_ids": amb_ids,
			"note": str(row.get("note", "")),
		}


## 重新读表（外部数据热更/测试兜底用）。
func reload_tables() -> void:
	_load_manifest()
	_load_cues()


func manifest_row(id: String) -> Dictionary:
	return _manifest.get(id, {})


func cue_row(cue: String) -> Dictionary:
	return _cues.get(cue, {})


func cue_keys() -> Array:
	return _cues.keys()


## 由 area_id 取场景 cue 键；night=true 走夜曲变体。未登记区域回落 area_01。
func cue_for_area(area_id: String, night: bool = false) -> String:
	var base := area_id.strip_edges()
	if base == "":
		base = "area_01"
	if night and _cues.has(base + "_night"):
		return base + "_night"
	if _cues.has(base):
		return base
	return "area_01"


# ============================================================ 资源解析

## id 命中 manifest 取其 file；否则按路径原样解析。返回存在的路径，空串表示无可用资源。
func _resolve_file(id_or_path: String) -> String:
	var token := id_or_path.strip_edges()
	if token == "":
		return ""
	if _manifest.has(token):
		return str(_manifest[token].get("file", ""))
	return token


func _resource_path(path: String) -> String:
	if path == "":
		return ""
	if path.begins_with("res://") or path.begins_with("user://"):
		return path
	return "res://" + path


func _load_stream(path: String) -> AudioStream:
	var res_path := _resource_path(path)
	if res_path == "" or not ResourceLoader.exists(res_path):
		return null
	var res: Resource = load(res_path)
	if res is AudioStream:
		return res
	return null


func _configure_loop(stream: AudioStream, loop: bool) -> void:
	if stream is AudioStreamWAV and loop:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		if wav.data.size() > 0:
			wav.loop_end = wav.data.size() / 2


# ============================================================ BGM

## 播放 BGM（旧路径签名，兼容既有调用）。path 为空或资源不存在则淡出。
func play_bgm(path: String, fade_time: float = 0.6) -> void:
	var res_path := _resource_path(path)
	if res_path == "" or not ResourceLoader.exists(res_path):
		stop_bgm(fade_time)
		return
	var stream := _load_stream(path)
	if stream == null:
		return
	if _bgm_player.stream == stream and _bgm_player.playing:
		return
	_current_bgm_id = ""
	_bgm_player.stream = stream
	_bgm_player.volume_db = -40.0
	_bgm_player.play()
	_fade_bgm(BGM_BASE_DB, fade_time)


## 按 manifest id 播放 BGM；同曲重播不重启。id 未登记/缺文件静默回落停止。
func play_bgm_id(id: String, fade_time: float = 0.6) -> void:
	var row: Dictionary = _manifest.get(id, {})
	if row.is_empty():
		return
	var stream := _load_stream(str(row.get("file", "")))
	if stream == null:
		return
	_configure_loop(stream, int(row.get("loop", 0)) == 1)
	if _current_bgm_id == id and _bgm_player.stream == stream and _bgm_player.playing:
		return
	_current_bgm_id = id
	_bgm_player.stream = stream
	_bgm_player.volume_db = -40.0
	_bgm_player.play()
	_fade_bgm(BGM_BASE_DB, fade_time)


func stop_bgm(fade_time: float = 0.6) -> void:
	_current_bgm_id = ""
	if not _bgm_player.playing:
		return
	_fade_bgm(-40.0, fade_time)
	if fade_time > 0.0:
		var tween := create_tween()
		tween.tween_interval(fade_time)
		tween.tween_callback(_bgm_player.stop)
	else:
		_bgm_player.stop()


func _fade_bgm(target_db: float, fade_time: float) -> void:
	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()
	if fade_time <= 0.0:
		_bgm_player.volume_db = target_db
		return
	_bgm_tween = create_tween()
	_bgm_tween.tween_property(_bgm_player, "volume_db", target_db, fade_time)


## 当前 BGM 的 manifest id（无则空串）。
func current_bgm_id() -> String:
	return _current_bgm_id


# ============================================================ 环境音分层

## 播放一层环境音（按 manifest id）；重复调用同 id 不重启。
func play_ambient(id: String, fade_time: float = 0.8) -> void:
	var row: Dictionary = _manifest.get(id, {})
	if row.is_empty():
		return
	var existing: Dictionary = _ambient.get(id, {})
	if not existing.is_empty() and existing.get("player", null) != null and (existing["player"] as AudioStreamPlayer).playing:
		return
	var player := AudioStreamPlayer.new()
	player.name = "Amb_" + id
	add_child(player)
	var stream := _load_stream(str(row.get("file", "")))
	if stream == null:
		player.queue_free()
		return
	_configure_loop(stream, true)
	player.stream = stream
	player.volume_db = -40.0
	player.play()
	var tween := create_tween()
	tween.tween_property(player, "volume_db", _ambient_target_db(), fade_time)
	_ambient[id] = {"player": player, "tween": tween}


## 淡出并停止指定环境音层。
func stop_ambient(id: String, fade_time: float = 0.6) -> void:
	var existing: Dictionary = _ambient.get(id, {})
	if existing.is_empty():
		return
	var player: AudioStreamPlayer = existing.get("player", null)
	if player == null:
		_ambient.erase(id)
		return
	if fade_time > 0.0:
		var tween := create_tween()
		tween.tween_property(player, "volume_db", -40.0, fade_time)
		tween.tween_callback(player.stop)
		tween.tween_callback(player.queue_free)
	else:
		player.stop()
		player.queue_free()
	_ambient.erase(id)


## 停止全部环境音层。
func stop_all_ambient(fade_time: float = 0.4) -> void:
	for id in _ambient.keys():
		stop_ambient(str(id), fade_time)


func active_ambient_ids() -> Array:
	return _ambient.keys()


## 按 cue 键切换场景配乐：换 BGM 并对齐环境音层（旧层淡出，新层淡入）。
func play_cue(cue: String, fade_time: float = 0.6) -> void:
	var row: Dictionary = _cues.get(cue, {})
	if row.is_empty():
		return
	var bgm_id := str(row.get("bgm_id", ""))
	if bgm_id != "":
		play_bgm_id(bgm_id, fade_time)
	var new_amb: Array = row.get("ambient_ids", [])
	for id in _ambient.keys():
		if not new_amb.has(str(id)):
			stop_ambient(str(id), 0.5)
	for pid in new_amb:
		play_ambient(str(pid), fade_time)


# ============================================================ 音效并发池

## 播放音效（旧路径签名，兼容既有调用）；资源不存在静默返回 false。
func play_sfx(path: String, volume_db: float = 0.0) -> bool:
	if path == "" or not ResourceLoader.exists(path):
		return false
	var stream := _load_stream(path)
	if stream == null:
		return false
	return _spawn_sfx(stream, volume_db)


## 按 manifest id 播放音效；未登记/缺文件返回 false，不报错。
func play_sfx_id(id: String, volume_db: float = 0.0) -> bool:
	var row: Dictionary = _manifest.get(id, {})
	if row.is_empty():
		return false
	var stream := _load_stream(str(row.get("file", "")))
	if stream == null:
		return false
	return _spawn_sfx(stream, volume_db)


func _spawn_sfx(stream: AudioStream, volume_db: float) -> bool:
	var player: AudioStreamPlayer = null
	for p in _sfx_pool:
		if not p.playing:
			player = p
			break
	if player == null:
		# 池满：轮询覆盖最旧一路，保证同类可叠层且不无限建节点
		player = _sfx_pool[_sfx_cursor % _sfx_pool.size()]
		_sfx_cursor = (_sfx_cursor + 1) % _sfx_pool.size()
	player.stream = stream
	player.volume_db = volume_db + _sfx_volume_offset()
	player.play()
	return true


# ============================================================ 音量设置

func _read_settings_from_state() -> void:
	var gs := get_tree().root.get_node_or_null("GameState")
	if gs == null:
		return
	if gs.has_method("get_setting"):
		_master_volume = clampf(float(gs.call("get_setting", "audio_master_volume", 1.0)), 0.0, 1.0)
		_muted = bool(gs.call("get_setting", "audio_muted", false))
		_ambient_volume = clampf(float(gs.call("get_setting", "audio_ambient_volume", 0.7)), 0.0, 1.0)
	else:
		var settings: Dictionary = gs.get("settings") if gs.get("settings") is Dictionary else {}
		_master_volume = clampf(float(settings.get("audio_master_volume", 1.0)), 0.0, 1.0)
		_muted = bool(settings.get("audio_muted", false))
		_ambient_volume = clampf(float(settings.get("audio_ambient_volume", 0.7)), 0.0, 1.0)


## 读 GameState.settings 并重放音量（读档/设置变更后调用）。
func apply_settings() -> void:
	_read_settings_from_state()
	_apply_volume()


func get_master_volume() -> float:
	return _master_volume


func set_master_volume(v: float) -> void:
	_master_volume = clampf(v, 0.0, 1.0)
	_persist_setting("audio_master_volume", _master_volume)
	_apply_volume()


func is_muted() -> bool:
	return _muted


func set_muted(muted: bool) -> void:
	_muted = bool(muted)
	_persist_setting("audio_muted", _muted)
	_apply_volume()


func get_ambient_volume() -> float:
	return _ambient_volume


func set_ambient_volume(v: float) -> void:
	_ambient_volume = clampf(v, 0.0, 1.0)
	_persist_setting("audio_ambient_volume", _ambient_volume)
	_apply_volume()


func _persist_setting(key: String, value: Variant) -> void:
	var gs := get_tree().root.get_node_or_null("GameState")
	if gs != null and gs.has_method("set_setting"):
		gs.call("set_setting", key, value)


func _linear_to_db(v: float) -> float:
	if v <= 0.0:
		return -80.0
	return linear_to_db(v)


func _sfx_volume_offset() -> float:
	if _muted:
		return -80.0
	return _linear_to_db(_master_volume)


func _ambient_target_db() -> float:
	if _muted:
		return -80.0
	return AMBIENT_BASE_DB + _linear_to_db(_ambient_volume)


func _apply_volume() -> void:
	var bgm_db := -80.0 if _muted else BGM_BASE_DB + _linear_to_db(_master_volume)
	if _bgm_player != null:
		_bgm_player.volume_db = bgm_db
	for existing in _ambient.values():
		var p: AudioStreamPlayer = existing.get("player", null)
		if p != null:
			p.volume_db = _ambient_target_db()


# ============================================================ 兼容旧接口

## 运行时合成一个简易点击音，提供给 UI 按钮用，不依赖外部音频文件。
static func make_click_stream(frequency: float = 660.0, duration: float = 0.06) -> AudioStreamWAV:
	var sample_rate: int = 22050
	var frames: int = int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in range(frames):
		var t: float = float(i) / float(sample_rate)
		var env: float = 1.0 - float(i) / float(frames)
		var sample_value: float = sin(TAU * frequency * t) * env * 0.35
		var v: int = int(clampf(sample_value, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = data
	return stream
