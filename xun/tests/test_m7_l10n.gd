## M7 四语切换测试（headless，不依赖场景节点）
## 断言：四语 locale 切换、t() 回落 zh_CN、settings.language 往返、关键 UI 键四语齐全非空、
## locale_changed 信号、持久化字典。
## 运行：$G --headless --path <xun> --script res://tests/test_m7_l10n.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _done: bool = false

var _dt: Node
var _gs: Node
var _signal_fired: bool = false


func _initialize() -> void:
	_dt = root.get_node_or_null("DataTables")
	_gs = root.get_node_or_null("GameState")
	if _dt != null:
		_dt.locale_changed.connect(_on_locale_changed)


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


func _on_locale_changed(lang: String) -> void:
	_signal_fired = true


func _locale_text(locale: String, key: String) -> String:
	var rows: Array = _dt.get_table(locale)
	for row in rows:
		if str(row.get("key", "")) == key:
			return str(row.get("text", ""))
	return ""


func _run() -> void:
	_check("DataTables 已就绪", _dt != null)
	_check("GameState 已就绪", _gs != null)
	if _dt == null or _gs == null:
		return

	# ---------- locale 切换与回落 ----------
	_check("默认语言 zh_CN", _dt.locale == "zh_CN")
	_dt.set_locale("en_US")
	_check("切到 en_US", _dt.locale == "en_US")
	_dt.set_locale("ja_JP")
	_check("切到 ja_JP", _dt.locale == "ja_JP")
	_dt.set_locale("zh_TW")
	_check("切到 zh_TW", _dt.locale == "zh_TW")
	_dt.set_locale("not_a_locale")
	_check("非法语言回落 zh_CN", _dt.locale == "zh_CN")
	_check("切换触发 locale_changed 信号", _signal_fired)

	# ---------- t() 回落 ----------
	# 四语缺键已补齐；用不存在的探测键验证：查不到时回落传入的默认串
	_dt.set_locale("en_US")
	var probe_fb: String = _dt.t("settings.__no_such_key__", "fallback_probe")
	_dt.set_locale("zh_CN")
	_check("不存在键回落默认串", probe_fb == "fallback_probe")

	# ---------- 新增 UI 键四语齐全非空 ----------
	var new_keys := ["settings.language", "settings.lang_zh_CN", "settings.lang_zh_TW", "settings.lang_en_US", "settings.lang_ja_JP", "pause.back_to_title", "settings.master_volume", "settings.muted", "settings.muted_on", "settings.ambient_volume", "settings.quality", "settings.quality_low", "settings.quality_medium", "settings.quality_high"]
	var locales := ["zh_CN", "zh_TW", "en_US", "ja_JP"]
	for key in new_keys:
		var missing: Array = []
		for loc in locales:
			if _locale_text(loc, key).strip_edges() == "":
				missing.append(loc)
		_check("键 %s 四语齐全非空" % key, missing.is_empty())

	# 既有键四语非空（抽查）
	for key in ["pause.resume", "pause.quit"]:
		var missing: Array = []
		for loc in locales:
			if _locale_text(loc, key).strip_edges() == "":
				missing.append(loc)
		_check("既有键 %s 四语齐全非空" % key, missing.is_empty())

	# 四语取值：英文语言名在 en_US 表为英文，日文在 ja_JP 表为日文
	_check("en_US 表语言名为 English", _locale_text("en_US", "settings.lang_en_US") == "English")
	_check("ja_JP 表语言名含日本語", _locale_text("ja_JP", "settings.lang_ja_JP") == "日本語")

	# ---------- GameState 语言持久化 ----------
	_check("默认语言 zh_CN", _gs.get_language() == "zh_CN")
	_gs.set_language("en_US")
	_check("set_language 写入并读回", _gs.get_language() == "en_US")
	_check("语言落进 settings 字典", str(_gs.settings.get("language", "")) == "en_US")
	_gs.set_language("fr_FR")
	_check("非法语言设置回落 zh_CN", _gs.get_language() == "zh_CN")
	# 字典往返：把 settings 序列化后新读回
	var saved: Dictionary = _gs.settings.duplicate(true)
	_gs.settings["language"] = "ja_JP"
	_check("改 settings 后 get_language 跟随", _gs.get_language() == "ja_JP")
	_gs.settings["language"] = saved.get("language", "zh_CN")
	_check("settings 字典可还原", _gs.get_language() == str(saved.get("language", "zh_CN")))

	# 复位
	_dt.set_locale("zh_CN")
	_gs.set_language("zh_CN")


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
