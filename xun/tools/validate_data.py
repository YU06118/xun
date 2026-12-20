# -*- coding: utf-8 -*-
"""《醺》M1 数据表校验脚本（data 代理）。

校验内容：
  1. data/index.json 存在、可解析，登记的 14 张表文件全部存在；
  2. 每个 CSV 为 UTF-8 无 BOM、LF 换行、表头与 docs/architecture/contracts.md 第 3 节完全一致；
  3. 每行字段数与表头一致，必填列非空，主键唯一；
  4. 数据量：怪物 40（第一区 4 普通 + 1 精英）、Boss 8、酒 10、技能 56（40 主动 + 16 大招）、
     境界 7、区域 8、天赋 10、成就 42、规则 41（32 基础 + 8 隐藏 + 1 伪造）、报应 8、
     任务 9（含 q1_01/q1_02/q2_01..q8_01）、NPC 5（第一区）、纸条 4（R1-01..R1-04）；
  5. 规则：rule_domain=area_01..08、隐藏条文 hidden_clause=true 且 delay_sec=0、原文 ≤22 字、
     penalty_id 在 penalties 表中、clues 至少 2 条（用 '；' 分隔）、第一区延迟 180；
  6. 第一区：areas.area_01 为 2600×1800、spawn (700,1100)；
  7. q1_01 目标 talk_npc×1 → read_note×1 → enemy_killed×3，奖励 exp 200 / money 100；
     q1_02 目标 wine_drunk×1 → battle_won×1，奖励 exp 500 / money 200；
  8. 引用完整性：monsters/bosses/areas 的 area_id、bosses.boss_id、wines 的 required_wine、
     npcs.dialogue_id、notes.rule_id 等。

运行：python tools/validate_data.py   （退出码 0=通过，1=有错误）
"""
import csv
import json
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
DATA = os.path.join(ROOT, "data")

EXPECTED_TABLES = {
    # table: (relative path, headers, expected row count or None, required columns)
    "monsters": ("numbers/monsters.csv", [
        "monster_id", "name", "area_id", "kind", "level", "hp", "attack", "defense", "speed",
        "attack_range", "attack_cooldown", "exp", "drop_money", "weak_wine", "faction", "description",
    ], 40, ["monster_id", "name", "area_id", "kind", "level", "hp", "attack", "defense", "speed"]),
    "bosses": ("numbers/bosses.csv", [
        "boss_id", "name", "area_id", "level", "max_hp", "attack", "defense", "speed",
        "phase2_pct", "phase3_pct", "exp", "drop_money", "drop_item", "weak_wine",
        "faction", "grants_residue", "rule_lock", "description",
    ], 8, ["boss_id", "name", "area_id", "level", "max_hp", "attack", "defense", "phase2_pct", "phase3_pct"]),
    "wines": ("numbers/wines.csv", [
        "wine_id", "name", "category", "price", "heal_pct", "mp_pct", "intox_add",
        "effect_type", "effect_value", "duration", "description", "quote",
    ], 10, ["wine_id", "name", "category", "intox_add", "effect_type"]),
    "skills": ("numbers/skills.csv", [
        "skill_id", "name", "sect", "type", "multiplier", "mp_cost", "cooldown",
        "level_req", "ultimate_slot", "required_wine", "description",
    ], 56, ["skill_id", "name", "sect", "type", "multiplier", "mp_cost", "cooldown"]),
    "realms": ("numbers/realms.csv", [
        "realm_id", "name", "level_min", "level_max", "base_hp_min", "base_hp_max",
        "base_attack_min", "base_attack_max", "base_defense_min", "base_defense_max", "exp_to_clear",
    ], 7, ["realm_id", "name", "level_min", "level_max"]),
    "areas": ("numbers/areas.csv", [
        "area_id", "chapter", "name", "recommended_level_min", "recommended_level_max", "boss_id",
        "residue_name", "residue_effect", "signature_wine", "bgm_name",
        "color_bg", "color_ground", "color_accent", "spawn_x", "spawn_y",
        "map_width", "map_height", "description",
    ], 8, ["area_id", "chapter", "name", "boss_id", "spawn_x", "spawn_y", "map_width", "map_height"]),
    "talents": ("numbers/talents.csv", [
        "talent_id", "name", "effect", "value", "description",
    ], 10, ["talent_id", "name", "effect", "value"]),
    "achievements": ("numbers/achievements.csv", [
        "achievement_id", "name", "category", "condition", "description",
    ], 42, ["achievement_id", "name", "category", "condition"]),
    "rules": ("rules/rules.csv", [
        "rule_id", "chapter", "rule_domain", "text", "truth_type", "source", "trigger_event",
        "trigger_cond", "delay_sec", "penalty_id", "break_hint", "clues", "hidden_clause",
        "hidden_clause_text", "is_boss_lock", "note",
    ], 41, ["rule_id", "chapter", "rule_domain", "text", "truth_type", "source", "trigger_event",
            "delay_sec", "penalty_id", "break_hint", "clues"]),
    "penalties": ("rules/penalties.csv", [
        "penalty_id", "area_id", "name", "effect_text", "duration_sec",
    ], 8, ["penalty_id", "area_id", "name", "effect_text", "duration_sec"]),
    "quests": ("story/quests.csv", [
        "quest_id", "chapter", "type", "title", "description",
        "objective_1_text", "objective_1_event", "objective_1_target",
        "objective_2_text", "objective_2_event", "objective_2_target",
        "objective_3_text", "objective_3_event", "objective_3_target",
        "objective_4_text", "objective_4_event", "objective_4_target",
        "reward_exp", "reward_money", "reward_text",
    ], 9, ["quest_id", "chapter", "type", "title", "objective_1_event", "objective_1_target"]),
    "dialogues": ("story/dialogues.csv", [
        "dialogue_id", "speaker", "lines", "next_id",
    ], None, ["dialogue_id", "speaker", "lines"]),
    "npcs": ("story/npcs.csv", [
        "npc_id", "name", "role", "x", "y", "area_id", "dialogue_id", "quest_id", "description",
    ], 5, ["npc_id", "name", "role", "x", "y", "area_id", "dialogue_id"]),
    "notes": ("story/notes.csv", [
        "note_id", "area_id", "x", "y", "rule_id", "title", "text", "description",
    ], 4, ["note_id", "area_id", "x", "y", "rule_id", "title", "text"]),
}

PRIMARY_KEYS = {
    "monsters": "monster_id", "bosses": "boss_id", "wines": "wine_id", "skills": "skill_id",
    "realms": "realm_id", "areas": "area_id", "talents": "talent_id", "achievements": "achievement_id",
    "rules": "rule_id", "penalties": "penalty_id", "quests": "quest_id", "dialogues": "dialogue_id",
    "npcs": "npc_id", "notes": "note_id",
}

TRUTH_TYPES = {"true", "half", "rewritten", "fake"}
MONSTER_KINDS = {"normal", "elite", "boss"}
SKILL_SECTS = {"sword", "wine", "body", "occult"}
SKILL_TYPES = {"active", "ultimate"}
WINE_EFFECTS = {"heal", "mp", "attack_pct", "burn_next", "dodge", "heal_cleanse",
                "cooldown", "thunder", "ghost_slayer", "cleanse_full"}
QUEST_TYPES = {"main", "side", "bounty"}
ACH_CATEGORIES = {"chapter", "combat", "explore", "wine", "system"}
FACTION_ENUM = {"ghost", "yinxie", "demon", "beast", "human", "none"}

errors = []
warnings = []


def err(msg):
    errors.append(msg)


def warn(msg):
    warnings.append(msg)


def load_csv(rel_path):
    full = os.path.join(DATA, rel_path)
    with open(full, "rb") as f:
        raw = f.read()
    if raw.startswith(b"\xef\xbb\xbf"):
        err("%s: 含 UTF-8 BOM" % rel_path)
    if b"\r\n" in raw:
        err("%s: 含 CRLF 换行" % rel_path)
    text = raw.decode("utf-8")
    rows = list(csv.reader(text.splitlines()))
    return rows


def as_int(value, label):
    try:
        return int(float(value))
    except Exception:
        err("%s 不是合法整数：%r" % (label, value))
        return None


def main():
    # 1. index.json
    index_path = os.path.join(DATA, "index.json")
    if not os.path.exists(index_path):
        err("缺少 data/index.json")
        tables = {}
    else:
        with open(index_path, "rb") as f:
            raw = f.read()
        if raw.startswith(b"\xef\xbb\xbf"):
            err("index.json: 含 UTF-8 BOM")
        try:
            parsed = json.loads(raw.decode("utf-8"))
            tables = parsed.get("tables", {})
        except Exception as e:
            err("index.json 解析失败：%s" % e)
            tables = {}
    if set(tables.keys()) != set(EXPECTED_TABLES.keys()):
        missing = sorted(set(EXPECTED_TABLES.keys()) - set(tables.keys()))
        extra = sorted(set(tables.keys()) - set(EXPECTED_TABLES.keys()))
        if missing:
            err("index.json 未登记表：%s" % ", ".join(missing))
        if extra:
            err("index.json 多出未定义表：%s" % ", ".join(extra))
    for name, (rel, headers, _, _) in EXPECTED_TABLES.items():
        expect = "res://data/" + rel
        if tables.get(name) != expect:
            err("index.json[%s]=%r，应为 %r" % (name, tables.get(name), expect))

    # 2. 读表与结构检查
    data = {}
    for name, (rel, headers, expected_rows, required) in EXPECTED_TABLES.items():
        full = os.path.join(DATA, rel)
        if not os.path.exists(full):
            err("%s 缺少文件 %s" % (name, rel))
            continue
        rows = load_csv(rel)
        if not rows:
            err("%s: 空文件" % rel)
            continue
        got_headers = rows[0]
        if got_headers != headers:
            err("%s 表头不一致：\n  期望 %s\n  实际 %s" % (rel, headers, got_headers))
        dicts = []
        pk = PRIMARY_KEYS[name]
        seen = set()
        for i, cells in enumerate(rows[1:], start=2):
            if len(cells) != len(headers):
                err("%s 第 %d 行字段数 %d != 表头 %d" % (rel, i, len(cells), len(headers)))
                cells = (cells + [""] * len(headers))[:len(headers)]
            d = dict(zip(headers, cells))
            dicts.append(d)
            if pk in d:
                if d[pk].strip() == "":
                    err("%s 第 %d 行主键 %s 为空" % (rel, i, pk))
                elif d[pk] in seen:
                    err("%s 主键重复：%s" % (rel, d[pk]))
                seen.add(d[pk])
            for col in required:
                if d.get(col, "").strip() == "":
                    err("%s 第 %d 行（%s）必填列 %s 为空" % (rel, i, d.get(pk, "?"), col))
        data[name] = dicts
        if expected_rows is not None and len(dicts) != expected_rows:
            err("%s 行数 %d != 期望 %d" % (rel, len(dicts), expected_rows))

    # 3. 枚举与数值域检查
    for m in data.get("monsters", []):
        if m["kind"] not in MONSTER_KINDS:
            err("monsters %s kind=%s 非法" % (m["monster_id"], m["kind"]))
        if m["faction"] not in FACTION_ENUM:
            err("monsters %s faction=%s 非法" % (m["monster_id"], m["faction"]))
        for col in ("hp", "attack", "defense", "speed", "attack_range", "attack_cooldown", "exp", "drop_money", "level"):
            as_int(m[col], "monsters.%s.%s" % (m["monster_id"], col))
    for b in data.get("bosses", []):
        if b["faction"] not in FACTION_ENUM:
            err("bosses %s faction=%s 非法" % (b["boss_id"], b["faction"]))
    for w in data.get("wines", []):
        if w["effect_type"] not in WINE_EFFECTS:
            err("wines %s effect_type=%s 不在建议枚举内" % (w["wine_id"], w["effect_type"]))
        ia = as_int(w["intox_add"], "wines.%s.intox_add" % w["wine_id"])
        if ia is not None and not (0 <= ia <= 30):
            err("wines %s intox_add=%s 超出 0..30" % (w["wine_id"], ia))
    for s in data.get("skills", []):
        if s["sect"] not in SKILL_SECTS:
            err("skills %s sect=%s 非法" % (s["skill_id"], s["sect"]))
        if s["type"] not in SKILL_TYPES:
            err("skills %s type=%s 非法" % (s["skill_id"], s["type"]))
    for a in data.get("achievements", []):
        if a["category"] not in ACH_CATEGORIES:
            err("achievements %s category=%s 非法" % (a["achievement_id"], a["category"]))
    for q in data.get("quests", []):
        if q["type"] not in QUEST_TYPES:
            err("quests %s type=%s 非法" % (q["quest_id"], q["type"]))

    # 4. 规则专项
    rules = data.get("rules", [])
    penalties = {p["penalty_id"]: p for p in data.get("penalties", [])}
    base_count = hidden_count = fake_count = 0
    for r in rules:
        rid = r["rule_id"]
        if r["truth_type"] not in TRUTH_TYPES:
            err("rules %s truth_type=%s 非法" % (rid, r["truth_type"]))
        if r["rule_domain"] not in {"area_%02d" % i for i in range(1, 9)}:
            err("rules %s rule_domain=%s 应为 area_01..area_08" % (rid, r["rule_domain"]))
        if r["penalty_id"] not in penalties:
            err("rules %s penalty_id=%s 不在 penalties.csv" % (rid, r["penalty_id"]))
        if len(r["text"]) > 22:
            err("rules %s 原文超过 22 字（%d 字）：%s" % (rid, len(r["text"]), r["text"]))
        clues = [c for c in r["clues"].split("；") if c.strip()]
        if len(clues) < 2:
            err("rules %s clues 少于 2 条" % rid)
        sources = [c for c in r["source"].split("；") if c.strip()]
        if len(sources) < 2:
            err("rules %s source 少于 2 处" % rid)
        hidden = r["hidden_clause"].strip().lower() == "true"
        if hidden:
            hidden_count += 1
            if r["delay_sec"] != "0":
                err("rules %s 隐藏条文 delay_sec 应为 0" % rid)
            if r["hidden_clause_text"].strip() == "":
                err("rules %s 隐藏条文缺少 hidden_clause_text" % rid)
        else:
            if rid == "R5-F":
                pass
            elif r["truth_type"] == "fake":
                base_count += 1
                fake_count += 1
            else:
                base_count += 1
            if r["hidden_clause_text"].strip() != "":
                err("rules %s 非隐藏条文不应填 hidden_clause_text" % rid)
        ch = int(r["chapter"])
        expect_area = "area_%02d" % ch
        if r["rule_domain"] != expect_area:
            err("rules %s rule_domain 与 chapter 不一致" % rid)
        expect_delay = {1: 180, 2: 150, 3: 120, 4: 120, 5: 90, 6: 90, 7: 60, 8: 45}[ch]
        if not hidden and rid != "R5-F" and int(r["delay_sec"]) != expect_delay:
            err("rules %s delay_sec=%s 应为 %d" % (rid, r["delay_sec"], expect_delay))
    if base_count != 32:
        err("基础规则数 %d != 32" % base_count)
    if hidden_count != 8:
        err("隐藏条文数 %d != 8" % hidden_count)
    if fake_count != 1:
        err("truth_type=fake 的基础规则数 %d != 1（R7-04）" % fake_count)
    r54 = next((r for r in rules if r["rule_id"] == "R5-F"), None)
    if r54 is None:
        err("缺少伪造规则 R5-F")
    elif r54["truth_type"] != "fake":
        err("R5-F truth_type 应为 fake，实际 %s" % r54["truth_type"])
    rule_ids = {r["rule_id"] for r in rules}
    expect_ids = {"R%d-%02d" % (ch, i) for ch in range(1, 9) for i in range(1, 5)}
    expect_ids |= {"R%d-H" % ch for ch in range(1, 9)}
    expect_ids.add("R5-F")
    if rule_ids != expect_ids:
        err("规则编号集合不符：缺 %s，多 %s" % (sorted(expect_ids - rule_ids), sorted(rule_ids - expect_ids)))
    # 第一区 4 条真规则
    for i in range(1, 5):
        rid = "R1-%02d" % i
        row = next((r for r in rules if r["rule_id"] == rid), None)
        if row is None:
            err("缺少 %s" % rid)
        elif row["truth_type"] != "true" or row["delay_sec"] != "180" or row["penalty_id"] != "P1_haunt":
            err("%s 应为 真 / 180 / P1_haunt" % rid)

    # 5. 引用完整性
    area_ids = {a["area_id"] for a in data.get("areas", [])}
    boss_ids = {b["boss_id"] for b in data.get("bosses", [])}
    dialogue_ids = {d["dialogue_id"] for d in data.get("dialogues", [])}
    wine_names = {w["name"] for w in data.get("wines", [])}
    quest_ids = {q["quest_id"] for q in data.get("quests", [])}
    for a in data.get("areas", []):
        if a["boss_id"] not in boss_ids:
            err("areas %s boss_id=%s 不在 bosses.csv" % (a["area_id"], a["boss_id"]))
        for col in ("color_bg", "color_ground", "color_accent"):
            if not (a[col].startswith("#") and len(a[col]) == 7):
                err("areas %s %s=%s 不是 #RRGGBB" % (a["area_id"], col, a[col]))
    for m in data.get("monsters", []):
        if m["area_id"] not in area_ids:
            err("monsters %s area_id 非法" % m["monster_id"])
    for b in data.get("bosses", []):
        if b["area_id"] not in area_ids:
            err("bosses %s area_id 非法" % b["boss_id"])
    for s in data.get("skills", []):
        if s["type"] == "ultimate" and s["required_wine"] and s["required_wine"] not in wine_names:
            err("skills %s required_wine=%s 不在 wines.csv" % (s["skill_id"], s["required_wine"]))
    for n in data.get("npcs", []):
        if n["dialogue_id"] and n["dialogue_id"] not in dialogue_ids:
            err("npcs %s dialogue_id=%s 无对应对话" % (n["npc_id"], n["dialogue_id"]))
        if n["quest_id"] and n["quest_id"] not in quest_ids:
            err("npcs %s quest_id=%s 无对应任务" % (n["npc_id"], n["quest_id"]))
    for note in data.get("notes", []):
        if note["rule_id"] not in rule_ids:
            err("notes %s rule_id=%s 不在 rules.csv" % (note["note_id"], note["rule_id"]))

    # 6. 第一区与任务专项
    area1 = next((a for a in data.get("areas", []) if a["area_id"] == "area_01"), None)
    if area1 is None:
        err("缺少 area_01")
    else:
        if (area1["map_width"], area1["map_height"]) != ("2600", "1800"):
            err("area_01 地图尺寸应为 2600x1800，实际 %sx%s" % (area1["map_width"], area1["map_height"]))
        if (area1["spawn_x"], area1["spawn_y"]) != ("700", "1100"):
            err("area_01 spawn 应为 (700,1100)，实际 (%s,%s)" % (area1["spawn_x"], area1["spawn_y"]))
        if area1["name"] != "荒废古村":
            err("area_01 名称应为 荒废古村")
        w, h = 2600, 1800
    for npc in data.get("npcs", []):
        x, y = as_int(npc["x"], "npcs.%s.x" % npc["npc_id"]), as_int(npc["y"], "npcs.%s.y" % npc["npc_id"])
        if x is not None and y is not None and not (0 <= x <= 2600 and 0 <= y <= 1800):
            err("npcs %s 坐标越界 (%s,%s)" % (npc["npc_id"], x, y))
    for note in data.get("notes", []):
        x, y = as_int(note["x"], "notes.%s.x" % note["note_id"]), as_int(note["y"], "notes.%s.y" % note["note_id"])
        if x is not None and y is not None and not (0 <= x <= 2600 and 0 <= y <= 1800):
            err("notes %s 坐标越界 (%s,%s)" % (note["note_id"], x, y))
    quests = {q["quest_id"]: q for q in data.get("quests", [])}
    q101 = quests.get("q1_01")
    if q101 is None:
        err("缺少 q1_01")
    else:
        got = [(q101["objective_%d_event" % i], q101["objective_%d_target" % i]) for i in (1, 2, 3)]
        if got != [("talk_npc", "1"), ("read_note", "1"), ("enemy_killed", "3")]:
            err("q1_01 目标应为 talk_npc×1 → read_note×1 → enemy_killed×3，实际 %s" % got)
        if (q101["reward_exp"], q101["reward_money"]) != ("200", "100"):
            err("q1_01 奖励应为 exp 200 / money 100，实际 %s/%s" % (q101["reward_exp"], q101["reward_money"]))
    q102 = quests.get("q1_02")
    if q102 is None:
        err("缺少 q1_02")
    else:
        got = [(q102["objective_%d_event" % i], q102["objective_%d_target" % i]) for i in (1, 2)]
        if got != [("wine_drunk", "1"), ("battle_won", "1")]:
            err("q1_02 目标应为 wine_drunk×1 → battle_won×1，实际 %s" % got)
        if (q102["reward_exp"], q102["reward_money"]) != ("500", "200"):
            err("q1_02 奖励应为 exp 500 / money 200，实际 %s/%s" % (q102["reward_exp"], q102["reward_money"]))
    for i in range(2, 9):
        if "q%d_01" % i not in quests:
            err("缺少区域占位主线 q%d_01" % i)

    # 7. 汇总
    print("== 表行数 ==")
    total = 0
    for name, (rel, _, expected, _) in EXPECTED_TABLES.items():
        n = len(data.get(name, []))
        total += n
        mark = "OK" if expected is None or n == expected else "!!"
        print("  %-13s %3d 行  %s  %s" % (name, n, mark, rel))
    print("  合计 %d 行，%d 张表" % (total, len(EXPECTED_TABLES)))
    print("== 规则构成 ===")
    print("  基础 %d + 隐藏 %d + 伪造 %d = %d" % (base_count, hidden_count, fake_count, len(rules)))
    if warnings:
        print("== 警告 ==")
        for w in warnings:
            print("  WARN " + w)
    if errors:
        print("== 失败：%d 项错误 ==" % len(errors))
        for e in errors:
            print("  ERR  " + e)
        return 1
    print("== 校验通过（0 错误，0 警告）==" if not warnings else "== 校验通过（0 错误）==")
    return 0


if __name__ == "__main__":
    sys.exit(main())
