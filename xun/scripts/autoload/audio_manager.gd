extends Node
## AudioManager：BGM 淡入淡出、音效池（设计书 10.6 / 12.4）
## 骨架阶段没有音频素材，先提供稳定接口与占位音效（运行时用程序生成的点击音）。

const SFX_POOL_SIZE := 8

var _bgm_player: AudioStreamPlayer
var _sfx_pool: Array = []
var _bgm_tween: Tween


func _ready() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "BgmPlayer"
	_bgm_player.volume_db = -8.0
	add_child(_bgm_player)
	for i in range(SFX_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.name = "SfxPlayer%d" % i
		add_child(player)
		_sfx_pool.append(player)


## 播放 BGM：path 为空则淡出；同曲重播不重启。
func play_bgm(path: String, fade_time: float = 0.6) -> void:
	if path == "" or not ResourceLoader.exists(path):
		stop_bgm(fade_time)
		return
	var stream: AudioStream = load(path)
	if stream == null:
		return
	if _bgm_player.stream == stream and _bgm_player.playing:
		return
	_bgm_player.stream = stream
	_bgm_player.volume_db = -40.0
	_bgm_player.play()
	_fade_bgm(-10.0, fade_time)


func stop_bgm(fade_time: float = 0.6) -> void:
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


## 播放音效；path 不存在时静默返回 false（骨架阶段无音频资源）。
func play_sfx(path: String, volume_db: float = 0.0) -> bool:
	if path == "" or not ResourceLoader.exists(path):
		return false
	var stream: AudioStream = load(path)
	if stream == null:
		return false
	for player in _sfx_pool:
		if not player.playing:
			player.stream = stream
			player.volume_db = volume_db
			player.play()
			return true
	return false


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
