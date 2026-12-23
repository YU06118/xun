extends SceneTree
## 《醺》数据表 Godot headless 校验脚本。
## 不依赖 autoload，直接用 FileAccess 读 CSV；断言各表可解析、行数与关键字段非空。
## 用法：$G --headless --path <xun> --script res://tests/validate_data.gd

var _pass := 0
var _fail := 0

const DATA := "res://data/"

func _check(cond: bool, msg: String) -> void:
	if cond:
		_pass += 1
		print("PASS ", msg)
	else:
		_fail += 1
		print("FAIL ", msg)

## 解析一行 CSV（引号感知），返回字符串数组。
func _parse_line(line: String) -> Array:
	var cells: Array = []
	var cur := ""
	var in_quote := false
	var i := 0
	while i < line.length():
		var ch := line[i]
		if ch == "\"":
			if in_quote and i + 1 < line.length() and line[i + 1] == "\"":
				cur += "\""
				i += 2
				continue
			in_quote = not in_quote
		elif ch == "," and not in_quote:
			cells.append(cur)
			cur = ""
		else:
			cur += ch
		i += 1
	cells.append(cur)
	return cells

## 读取 CSV，返回去掉表头与空行后的行数组（每行是字符串数组）。
func _read_csv(path: String) -> Array:
	var out: Array = []
	if not FileAccess.file_exists(path):
		_check(false, "文件存在: " + path)
		return out
	var fa := FileAccess.open(path, FileAccess.READ)
	if fa == null:
		_check(false, "打开: " + path)
		return out
	var text := fa.get_as_text()
	fa.close()
	var raw_lines := text.split("\n")
	var first := true
	for line in raw_lines:
		if first:
			first = false
			continue
		var trimmed := line.strip_edges()
		if trimmed == "":
			continue
		var cells := _parse_line(trimmed)
		var has_cell := false
		for cell in cells:
			if String(cell).strip_edges() != "":
				has_cell = true
				break
		if has_cell:
			out.append(cells)
	return out

func _row_count(path: String, expect: int, label: String) -> Array:
	var rows := _read_csv(path)
	_check(rows.size() == expect, "%s 行数=%d（期望 %d）" % [label, rows.size(), expect])
	return rows

func _min_count(path: String, min: int, label: String) -> Array:
	var rows := _read_csv(path)
	_check(rows.size() >= min, "%s 行数=%d（期望 ≥%d）" % [label, rows.size(), min])
	return rows


## 读取 CSV 表头行（去首尾空白）。
func _read_header(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var fa := FileAccess.open(path, FileAccess.READ)
	if fa == null:
		return ""
	var header := fa.get_line().strip_edges()
	fa.close()
	return header


## 雅咪三语键：三语表都必须逐字包含；现有 107 条中文键本轮未翻译，缺失时运行时回落 zh_CN。
const YAMI_KEYS: Array = [
	"npc.ya_mimi.name", "npc.ya_mimi.option.hello", "npc.ya_mimi.option.ignore",
	"npc.ya_mimi.ignore_text", "npc.ya_mimi.revenge_text", "item.ya_mimi_poop.name",
	"item.ya_mimi_poop.desc", "status.ya_mimi_shield.name", "ach.ya_mimi.hello.name",
	"ach.ya_mimi.ignore.name",
]


## 校验其他语言表包含全部雅咪键（缺键即失败）。
func _check_locale_parity(base_path: String, other_path: String) -> void:
	var other_rows := _read_csv(DATA + other_path)
	var other_keys: Array = []
	for r in other_rows:
		if r.size() >= 1:
			other_keys.append(String(r[0]).strip_edges())
	var missing: Array = []
	for k in YAMI_KEYS:
		if not other_keys.has(k):
			missing.append(k)
	_check(missing.is_empty(), "雅咪三语键对齐 %s（缺 %d 个：%s）" % [other_path, missing.size(), ", ".join(missing)])


## 雅咪配置：键与默认值正确，且不含任何保底（pity）字段。
func _check_ya_mimi_config() -> void:
	var path := DATA + "events/ya_mimi_config.json"
	if not FileAccess.file_exists(path):
		_check(false, "配置文件存在: " + path)
		return
	var fa := FileAccess.open(path, FileAccess.READ)
	if fa == null:
		_check(false, "打开: " + path)
		return
	var parsed: Variant = JSON.parse_string(fa.get_as_text())
	fa.close()
	_check(parsed is Dictionary, "雅咪配置可解析为字典")
	if not (parsed is Dictionary):
		return
	var cfg: Dictionary = parsed
	_check(absf(float(cfg.get("spawn_rate", -1.0)) - 0.03) < 0.0001, "spawn_rate=0.03")
	_check(int(cfg.get("explore_check_interval_sec", -1)) == 90, "explore_check_interval_sec=90")
	_check(int(cfg.get("check_cooldown_sec", -1)) == 60, "check_cooldown_sec=60")
	_check(int(cfg.get("shield_cap", -1)) == 2, "shield_cap=2")
	var pool: Array = cfg.get("coat_pool", [])
	_check(pool.size() == 6, "coat_pool 6 种花色")
	var has_pity := false
	for k in cfg.keys():
		if String(k).to_lower().contains("pity"):
			has_pity = true
	_check(not has_pity, "配置不含保底（pity）字段")

## M4-5：四派各 10 主动 + 16 大招；大招倍率/灵力/冷却/章节/酒引齐全
func _check_skills() -> void:
	var rows := _read_csv(DATA + "numbers/skills.csv")
	var base: Array = ["jianxiu", "jiuxiu", "tixiu", "pangmen"]
	var by_class: Dictionary = {}
	var ult_count := 0
	var ult_ok := true
	for r in rows:
		if r.size() < 13:
			continue
		var cid := String(r[1]).strip_edges()
		if not base.has(cid):
			continue
		var kind := String(r[3]).strip_edges()
		if not by_class.has(cid):
			by_class[cid] = {"active": 0, "ultimate": 0}
		by_class[cid][kind] += 1
		if kind == "ultimate":
			ult_count += 1
			var mult := float(r[5])
			var mp := int(r[6])
			var cd := float(r[7])
			var req := String(r[8]).strip_edges()
			var chap := int(r[9])
			if not (mult >= 15.0 and mp >= 60 and cd >= 45.0 and req != "" and chap in [5, 6, 7, 8]):
				ult_ok = false
	for cid in base:
		var cnt: Dictionary = by_class.get(cid, {"active": 0, "ultimate": 0})
		_check(int(cnt.get("active", 0)) == 10, "skills %s 主动=10（实得 %d）" % [cid, cnt.get("active", 0)])
		_check(int(cnt.get("ultimate", 0)) == 4, "skills %s 大招=4（实得 %d）" % [cid, cnt.get("ultimate", 0)])
	_check(ult_count == 16, "基础四派大招总数=16（实得 %d）" % ult_count)
	_check(ult_ok, "大招倍率≥1500%/灵力≥60/冷却≥45/有酒引/章节 5-8")
	var lv := _read_csv(DATA + "numbers/skill_levels.csv")
	var ratios_ok := lv.size() == 5
	var expect := [1.0, 1.2, 1.4, 1.65, 2.0]
	for i in range(lv.size()):
		var r: Array = lv[i]
		if r.size() < 2 or absf(float(r[1]) - expect[i]) > 0.001:
			ratios_ok = false
	_check(ratios_ok, "skill_levels 5 级倍率 1.0/1.2/1.4/1.65/2.0")


func _init() -> void:
	# 契约行数
	_row_count(DATA + "numbers/realms.csv", 7, "realms")
	_row_count(DATA + "numbers/monsters.csv", 41, "monsters")
	_row_count(DATA + "numbers/bosses.csv", 12, "bosses")
	_row_count(DATA + "numbers/wines.csv", 10, "wines")
	_row_count(DATA + "numbers/classes.csv", 8, "classes")
	_row_count(DATA + "numbers/talents.csv", 10, "talents")
	_min_count(DATA + "numbers/skills.csv", 88, "skills")
	_row_count(DATA + "numbers/skill_levels.csv", 5, "skill_levels")
	_min_count(DATA + "numbers/faces.csv", 9, "faces")
	_row_count(DATA + "numbers/fire_phases.csv", 4, "fire_phases")
	_row_count(DATA + "numbers/fire_strikes.csv", 4, "fire_strikes")
	_row_count(DATA + "rules/rules.csv", 41, "rules")
	_row_count(DATA + "rules/ghosts.csv", 8, "ghosts")
	_row_count(DATA + "story/quests.csv", 3, "quests")
	_row_count(DATA + "story/chapters.csv", 9, "chapters")
	_row_count(DATA + "story/story_nodes.csv", 46, "story_nodes")
	_row_count(DATA + "story/endings.csv", 4, "endings")
	_row_count(DATA + "story/ngplus.csv", 22, "ngplus")
	_row_count(DATA + "story/storyboards.csv", 46, "storyboards")
	_row_count(DATA + "story/system_lines.csv", 30, "system_lines")
	_row_count(DATA + "story/npc_lines.csv", 27, "npc_lines")
	var nsl_header := _read_header(DATA + "story/npc_state_lines.csv")
	_check(nsl_header == "npc_id,quest_id,state,step,speaker,lines", "npc_state_lines 表头 6 列顺序正确")
	_row_count(DATA + "story/npc_state_lines.csv", 16, "npc_state_lines")
	_row_count(DATA + "story/sidequests.csv", 24, "sidequests")
	_row_count(DATA + "story/npcs.csv", 33, "npcs")
	_row_count(DATA + "story/dialogues.csv", 33, "dialogues")
	_row_count(DATA + "story/notes.csv", 32, "notes")
	_row_count(DATA + "numbers/areas.csv", 9, "areas")
	_row_count(DATA + "localization/zh_CN.csv", 372, "zh_CN")
	_row_count(DATA + "numbers/brewing_recipes.csv", 3, "brewing_recipes")
	_row_count(DATA + "numbers/brewing_config.csv", 11, "brewing_config")
	_row_count(DATA + "numbers/starting_inventory.csv", 11, "starting_inventory")
	_row_count(DATA + "numbers/breakthrough_mats.csv", 20, "breakthrough_mats")
	_row_count(DATA + "numbers/attrs.csv", 15, "attrs")
	_row_count(DATA + "numbers/stats_rules.csv", 12, "stats_rules")
	_row_count(DATA + "numbers/combat_rules.csv", 24, "combat_rules")
	_row_count(DATA + "numbers/sanity.csv", 11, "sanity")
	_row_count(DATA + "numbers/ranks.csv", 5, "ranks")
	_row_count(DATA + "numbers/affixes.csv", 10, "affixes")
	_row_count(DATA + "numbers/equipments.csv", 19, "equipments")
	_row_count(DATA + "numbers/sets.csv", 2, "sets")
	_row_count(DATA + "numbers/artifacts.csv", 7, "artifacts")
	_row_count(DATA + "numbers/artifact_enhance.csv", 4, "artifact_enhance")
	_row_count(DATA + "numbers/equipment_rules.csv", 10, "equipment_rules")

	# ---- v1.11 雅咪彩蛋：成就 / 道具 / 三语 / 配置 ----
	var achievements := _read_csv(DATA + "legacy/achievements.csv")
	_check(achievements.size() == 46, "achievements 行数=%d（期望 46）" % achievements.size())
	var ach_ids: Array = []
	for r in achievements:
		if r.size() >= 1:
			ach_ids.append(String(r[0]).strip_edges())
	_check(ach_ids.has("ACH_YA_MIMI_HELLO"), "成就 ACH_YA_MIMI_HELLO 存在")
	_check(ach_ids.has("ACH_YA_MIMI_IGNORE"), "成就 ACH_YA_MIMI_IGNORE 存在")
	_check(ach_ids.has("ach_22"), "成就 ach_22（问天，真结局隐藏）存在")

	var loot := _read_csv(DATA + "numbers/loot.csv")
	var loot_ids: Array = []
	for r in loot:
		if r.size() >= 1:
			loot_ids.append(String(r[0]).strip_edges())
	_check(loot_ids.has("item_ya_mimi_poop"), "道具 item_ya_mimi_poop 存在")

	_check_locale_parity("localization/zh_CN.csv", "localization/zh_TW.csv")
	_check_locale_parity("localization/zh_CN.csv", "localization/en_US.csv")
	_check_ya_mimi_config()

	# 关键字段非空抽查
	var monsters := _read_csv(DATA + "numbers/monsters.csv")
	var monster_ok := true
	for r in monsters:
		if r.size() < 13 or String(r[1]).strip_edges() == "" or String(r[2]).strip_edges() == "":
			monster_ok = false
			break
	_check(monster_ok, "monsters 名称/区域非空")

	var rules := _read_csv(DATA + "rules/rules.csv")
	var rule_ok := true
	for r in rules:
		if r.size() < 15 or String(r[2]).strip_edges() == "":
			rule_ok = false
			break
	_check(rule_ok, "rules 规则原文非空")

	var ghosts := _read_csv(DATA + "rules/ghosts.csv")
	var ghost_ok := true
	for r in ghosts:
		# 21 列：taboo(5) / action_1(8) / action_2(9) / action_3(10) / press_line(11) / boss_id(19)
		if r.size() != 21 or String(r[5]).strip_edges() == "" or String(r[11]).strip_edges() == "" or String(r[19]).strip_edges() == "":
			ghost_ok = false
			break
	_check(ghost_ok, "ghosts 21 列/忌讳/压祟句/boss_id 非空")

	# ---- v1.12 第八章改版：问天·天门一目 / 守瞳人 ----
	var bosses := _read_csv(DATA + "numbers/bosses.csv")
	var b8_rows := bosses.filter(func(r): return r.size() >= 2 and String(r[0]).strip_edges() == "b8")
	_check(b8_rows.size() == 1 and String(b8_rows[0][1]).strip_edges() == "问天·天门一目", "b8 Boss 名为问天·天门一目")
	_check(b8_rows.size() == 1 and String(b8_rows[0][11]).strip_edges() == "wentian_yanhe", "b8 掉落问天眼核")
	_check(loot_ids.has("wentian_yanhe"), "道具 wentian_yanhe（问天眼核）存在")
	_check(loot_ids.has("tianmen_tong"), "法宝 tianmen_tong（天门瞳）存在")
	var g8_rows := ghosts.filter(func(r): return r.size() >= 12 and String(r[0]).strip_edges() == "G8")
	_check(g8_rows.size() == 1 and String(g8_rows[0][4]).strip_edges() == "守瞳人", "G8 行当为守瞳人")
	_check(g8_rows.size() == 1 and String(g8_rows[0][11]).strip_edges() == "只答所问，不答所求。", "G8 压祟句为只答所问，不答所求")

	var wines := _read_csv(DATA + "numbers/wines.csv")
	var wine_ok := true
	for r in wines:
		if r.size() < 9 or String(r[1]).strip_edges() == "" or String(r[3]).strip_edges() == "":
			wine_ok = false
			break
	_check(wine_ok, "wines 名称/效果类型非空")

	_check_skills()
	# ---- M4-6 装备/法宝引用抽查 ----
	var rank_rows := _read_csv(DATA + "numbers/ranks.csv")
	var rank_ids: Array = []
	for r in rank_rows:
		if r.size() >= 1:
			rank_ids.append(String(r[0]).strip_edges())
	var affix_rows := _read_csv(DATA + "numbers/affixes.csv")
	var affix_ids: Array = []
	for r in affix_rows:
		if r.size() >= 1:
			affix_ids.append(String(r[0]).strip_edges())
	var set_rows := _read_csv(DATA + "numbers/sets.csv")
	var set_ids: Array = []
	for r in set_rows:
		if r.size() >= 1:
			set_ids.append(String(r[0]).strip_edges())
	var gear_rows := _read_csv(DATA + "numbers/equipments.csv")
	var gear_ok := true
	var gear_slots := ["weapon", "armor", "helmet", "boots", "accessory"]
	for r in gear_rows:
		if r.size() < 14:
			gear_ok = false
			break
		if not gear_slots.has(String(r[1]).strip_edges()):
			gear_ok = false
			break
		if not rank_ids.has(String(r[3]).strip_edges()):
			gear_ok = false
			break
		var sid := String(r[4]).strip_edges()
		if sid != "" and not set_ids.has(sid):
			gear_ok = false
			break
		for part in String(r[5]).split(";"):
			var p := part.strip_edges()
			if p != "" and not affix_ids.has(p):
				gear_ok = false
				break
		if not gear_ok:
			break
	_check(gear_ok, "equipments 五格/品阶/套装/词条引用齐全")

	var art_rows := _read_csv(DATA + "numbers/artifacts.csv")
	var art_ok := true
	for r in art_rows:
		if r.size() < 17:
			art_ok = false
			break
		if not loot_ids.has(String(r[2]).strip_edges()):
			art_ok = false
			break
		if String(r[12]).strip_edges() not in ["0", "1"]:
			art_ok = false
			break
	_check(art_ok, "artifacts 主材/器灵口径正确")

	var enh_rows := _read_csv(DATA + "numbers/artifact_enhance.csv")
	var enh_ok := true
	for r in enh_rows:
		if r.size() < 6:
			enh_ok = false
			break
		var rate := float(String(r[3]))
		if rate < 0.0 or rate > 1.0:
			enh_ok = false
			break
		if String(r[4]).strip_edges() not in ["none", "drop_one"]:
			enh_ok = false
			break
	_check(enh_ok, "artifact_enhance 成功率/失败口径正确")

	# ---- B 方案：高度分层数据表（platforms / height_moves / 列追加） ----
	var idx_fa := FileAccess.open(DATA + "index.json", FileAccess.READ)
	var idx_ok := false
	if idx_fa != null:
		var idx_parsed: Variant = JSON.parse_string(idx_fa.get_as_text())
		idx_fa.close()
		if idx_parsed is Dictionary:
			var tabs: Dictionary = (idx_parsed as Dictionary).get("tables", {})
			idx_ok = tabs.has("platforms") and tabs.has("height_moves") and tabs.has("boss_b7h_mech")
	_check(idx_ok, "index.json 注册 platforms / height_moves / boss_b7h_mech")

	var plat_header := _read_header(DATA + "world/platforms.csv")
	_check(plat_header == "area_id,platform_id,scene,x,y,w,h,layer,kind,one_way,visual,note", "platforms 表头 12 列顺序正确")
	var plat_rows := _min_count(DATA + "world/platforms.csv", 5, "platforms")
	var plat_ok := true
	var layer_ok := true
	var area01_world := 0
	var area01_battle := 0
	for r in plat_rows:
		if r.size() != 12:
			plat_ok = false
			continue
		var scene := String(r[2]).strip_edges()
		if not ["world", "battle", "trial"].has(scene):
			plat_ok = false
		for ci in [3, 4, 5, 6]:
			if not String(r[ci]).strip_edges().is_valid_float():
				plat_ok = false
		if float(String(r[5])) <= 0.0 or float(String(r[6])) <= 0.0:
			plat_ok = false
		var layer_txt := String(r[7]).strip_edges()
		if not ["0", "1", "2"].has(layer_txt):
			layer_ok = false
			plat_ok = false
		if not ["0", "1"].has(String(r[9]).strip_edges()):
			plat_ok = false
		if String(r[0]).strip_edges() == "area_01":
			if scene == "world":
				area01_world += 1
			elif scene == "battle":
				area01_battle += 1
	_check(plat_ok, "platforms 12 列/场景/数值/one_way 合法")
	_check(layer_ok, "platforms layer 范围 0..2")
	_check(area01_world >= 1 and area01_battle >= 1, "area_01 至少 1 个 world 平台与 1 个 battle 平台")

	var hm_header := _read_header(DATA + "numbers/height_moves.csv")
	_check(hm_header == "move_id,owner_id,height_tag,rel_min,rel_max,air_ok,note", "height_moves 表头 7 列顺序正确")
	var hm_rows := _min_count(DATA + "numbers/height_moves.csv", 1, "height_moves")
	var hm_ok := true
	var has_b7h := false
	for r in hm_rows:
		if r.size() != 7:
			hm_ok = false
			continue
		if String(r[1]).strip_edges() == "b7h":
			has_b7h = true
			if String(r[2]).strip_edges() != "":
				hm_ok = false
	_check(hm_ok, "height_moves 7 列且 b7h 占位行不填标签")
	_check(has_b7h, "height_moves 含 owner_id=b7h 占位行")

	# ---- Boss 淮（b7h）定稿数据 ----
	var b7h_rows := bosses.filter(func(r): return r.size() >= 2 and String(r[0]).strip_edges() == "b7h")
	_check(b7h_rows.size() == 1 and String(b7h_rows[0][1]).strip_edges() == "淮", "b7h Boss 名为淮")
	_check(b7h_rows.size() == 1 and String(b7h_rows[0][2]).strip_edges() == "7" and String(b7h_rows[0][3]).strip_edges() == "7" and String(b7h_rows[0][4]).strip_edges() == "sub", "b7h chapter=7/region=7/seat=sub")
	_check(b7h_rows.size() == 1 and String(b7h_rows[0][5]).strip_edges() == "100" and String(b7h_rows[0][6]).strip_edges() == "66" and String(b7h_rows[0][7]).strip_edges() == "33", "b7h 三阶段阈值 100/66/33")
	_check(b7h_rows.size() == 1 and String(b7h_rows[0][12]).strip_edges() == "zuixianniang" and String(b7h_rows[0][13]).strip_edges() == "R7-04", "b7h 酒类特攻醉仙酿/规则锁 R7-04")
	_check(b7h_rows.size() == 1 and String(b7h_rows[0][11]).strip_edges() == "", "b7h loot_id 按定稿待填留空")
	var b7h_mech_header := _read_header(DATA + "numbers/boss_b7h_mech.csv")
	_check(b7h_mech_header == "boss_id,phase,mechanic,value,unit,desc", "boss_b7h_mech 表头 6 列顺序正确")
	var b7h_mech_rows := _min_count(DATA + "numbers/boss_b7h_mech.csv", 30, "boss_b7h_mech")
	var b7h_mech_ok := true
	var b7h_move_rows := 0
	for r in b7h_mech_rows:
		if r.size() != 6 or String(r[0]).strip_edges() != "b7h" or String(r[2]).strip_edges() == "":
			b7h_mech_ok = false
			break
		if String(r[2]).strip_edges().begins_with("move."):
			b7h_move_rows += 1
			if String(r[4]).strip_edges() != "招式" or not String(r[5]).contains("待补"):
				b7h_mech_ok = false
				break
	_check(b7h_mech_ok, "boss_b7h_mech 6 列/boss_id=b7h/招式行数值待补占位")
	_check(b7h_move_rows == 12, "boss_b7h_mech 招式行 12 条（阶段一 6 + 阶段二三/封坛 6）")
	var g7_rows := ghosts.filter(func(r): return r.size() >= 12 and String(r[0]).strip_edges() == "G7")
	_check(g7_rows.size() == 1 and String(g7_rows[0][12]).contains("boss7_no_vanish_summon_5s"), "G7 压祟句效果含 b7h 5 秒锁定")

	var sk_header := _read_header(DATA + "numbers/skills.csv")
	_check(sk_header.ends_with(",height_tag,air_cast"), "skills.csv 末尾追加 height_tag, air_cast")
	var sk_rows2 := _read_csv(DATA + "numbers/skills.csv")
	var sk_cols_ok := true
	for r in sk_rows2:
		if r.size() != 15:
			sk_cols_ok = false
			break
		var ac := String(r[14]).strip_edges()
		if ac != "" and ac != "0" and ac != "1":
			sk_cols_ok = false
			break
	_check(sk_cols_ok, "skills 每行 15 列且 air_cast 为空/0/1")

	var mo_header := _read_header(DATA + "numbers/monsters.csv")
	_check(mo_header.ends_with(",height_mode,body_height,behavior"), "monsters.csv 末尾追加 height_mode, body_height, behavior")
	var mo_rows2 := _read_csv(DATA + "numbers/monsters.csv")
	var mo_cols_ok := true
	for r in mo_rows2:
		if r.size() != 16:
			mo_cols_ok = false
			break
		var hmode := String(r[13]).strip_edges()
		if hmode != "" and not ["ground", "flyer", "boss_jumper"].has(hmode):
			mo_cols_ok = false
			break
		if not ["basic", "reuse_basic", "charge", "wide_sweep"].has(String(r[15]).strip_edges()):
			mo_cols_ok = false
			break
	_check(mo_cols_ok, "monsters 每行 16 列且 height_mode/behavior 合法")

	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
