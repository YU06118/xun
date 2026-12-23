# -*- coding: utf-8 -*-
"""
《醺》数据表校验脚本。

校验项：
  - 列名与契约一致；行数符合契约；首列 id 唯一
  - 引用完整：monsters.loot_id→loot；bosses.loot_id/wine_tag/rule_id→loot/wines/rules；
    ghosts.wine_id/rule_id→残酿表/rules；skills.class→classes；faces.enemy_id→monsters/bosses
  - 规则原文 ≤22 字（口径：去除标点与空白后计数）
  - 每条基础规则有 break_hint 与 probe_scene
  - 真伪分布符合 §3.5.6 / 附录 G
  - ghosts 8 行，忌讳、三件事、压祟句齐全；wines 10、talents 10、monsters 40（每区 5）

用法：python3 tools/validate_data.py
退出码：0 全部通过；1 存在错误。
"""
import csv
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NUM_DIR = os.path.join(ROOT, "data", "numbers")
RULE_DIR = os.path.join(ROOT, "data", "rules")
STORY_DIR = os.path.join(ROOT, "data", "story")
LOC_DIR = os.path.join(ROOT, "data", "localization")
LEGACY_DIR = os.path.join(ROOT, "data", "legacy")
EVENT_DIR = os.path.join(ROOT, "data", "events")

# G-1：step_events 单元格内备选事件分隔符（与 quest_manager.gd EVENT_ALT_SEP 对齐）。
EVENT_ALT_SEP = "|"

ERRORS = []
PASSES = 0


def ok(msg):
    global PASSES
    PASSES += 1
    print("PASS", msg)


def fail(msg):
    ERRORS.append(msg)
    print("FAIL", msg)


def read_csv(dirpath, fname):
    path = os.path.join(dirpath, fname)
    if not os.path.exists(path):
        fail(f"缺少文件 {fname}")
        return [], []
    with open(path, newline="", encoding="utf-8") as f:
        rows = list(csv.reader(f))
    if not rows:
        return [], []
    header = rows[0]
    body = [r for r in rows[1:] if any(c.strip() for c in r)]
    return header, body


CONTRACT = {
    "realms.csv": (NUM_DIR, ["realm", "level_min", "level_max", "hp_min", "hp_max",
        "atk_min", "atk_max", "def_min", "def_max", "exp_total", "break_to",
        "break_success", "break_mats"], 7),
    "monsters.csv": (NUM_DIR, ["id", "name", "region", "elite", "hp", "atk", "def",
        "exp", "loot_id", "wine_tag", "burnable", "performable", "desc",
        "height_mode", "body_height", "behavior"], 41),
    "bosses.csv": (NUM_DIR, ["id", "name", "chapter", "region", "seat", "phase1_hp",
        "phase2_hp", "phase3_hp", "atk", "def", "exp", "loot_id", "wine_tag",
        "rule_id", "desc"], 12),
    "wines.csv": (NUM_DIR, ["id", "name", "category", "effect_type", "effect_value",
        "duration", "intox_gain", "price", "desc"], 10),
    "skills.csv": (NUM_DIR, ["id", "class", "name", "kind", "tier", "mult", "mp_cost",
        "cooldown", "req_wine", "unlock_chapter", "effect", "effect_value", "desc",
        "height_tag", "air_cast"], None),
    "classes.csv": (NUM_DIR, ["id", "name", "type", "role", "core_loop", "mechanic",
        "mechanic_name", "unlock_chapter", "active_count", "ultimate_count",
        "recommend_talents", "desc"], 8),
    "talents.csv": (NUM_DIR, ["id", "name", "effect", "value", "desc"], 10),
    "faces.csv": (NUM_DIR, ["enemy_id", "face_id", "face_name", "benxiang", "xifa_pool",
        "performable", "base_mult", "ctrl_ratio", "shield_ratio", "source"], None),
    "fire_phases.csv": (NUM_DIR, ["id", "name", "enemy_id", "effect", "mult", "desc"], 4),
    "fire_strikes.csv": (NUM_DIR, ["id", "name", "effect", "mult", "desc"], 4),
    "trial_bosses_mech.csv": (NUM_DIR, ["boss_id", "phase", "hp_from", "hp_to", "mechanic",
        "value", "unit", "desc"], None),
    "boss_b7_mech.csv": (NUM_DIR, ["boss_id", "phase", "mechanic", "value", "unit", "desc"], None),
    "boss_b7h_mech.csv": (NUM_DIR, ["boss_id", "phase", "mechanic", "value", "unit", "desc"], None),
    "boss_special_mech.csv": (NUM_DIR, ["boss_id", "phase", "mechanic", "value", "unit", "desc"], None),
    "loot.csv": (NUM_DIR, ["id", "name", "type", "rarity", "price", "desc"], None),
    "shop.csv": (NUM_DIR, ["id", "item_id", "price", "stock", "desc"], None),
    "starting_inventory.csv": (NUM_DIR, ["item_id", "type", "count"], 11),
    "breakthrough_mats.csv": (NUM_DIR, ["realm", "material_id", "count"], 20),
    "attrs.csv": (NUM_DIR, ["attr_id", "cn_name", "category", "allocatable", "per_point",
        "cap", "unit", "base", "desc"], 15),
    "stats_rules.csv": (NUM_DIR, ["key", "value", "desc"], 12),
    "combat_rules.csv": (NUM_DIR, ["key", "value", "desc"], 24),
    "sanity.csv": (NUM_DIR, ["key", "value", "desc"], 11),
    "ranks.csv": (NUM_DIR, ["rank", "label", "color", "affix_min", "affix_max", "base_mult", "desc"], 5),
    "affixes.csv": (NUM_DIR, ["id", "attr", "value", "rank_min", "rank_max", "name", "desc"], 10),
    "equipments.csv": (NUM_DIR, ["id", "slot", "name", "rank", "set_id", "affixes", "base_hp",
        "base_mp", "base_atk", "base_def", "base_speed", "crit_add", "dodge_add", "desc"], 19),
    "sets.csv": (NUM_DIR, ["set_id", "name", "two_attr", "two_value", "four_attr", "four_value", "desc"], 2),
    "artifacts.csv": (NUM_DIR, ["id", "name", "craft_material", "craft_count", "base_hp", "base_mp",
        "base_atk", "base_def", "base_speed", "crit_add", "dodge_add", "max_level", "has_spirit",
        "spirit_name", "spirit_atk", "spirit_def", "desc"], 7),
    "artifact_enhance.csv": (NUM_DIR, ["phase", "level_min", "level_max", "success_rate", "fail_result", "desc"], 4),
    "equipment_rules.csv": (NUM_DIR, ["key", "value", "desc"], 10),
    "brewing_recipes.csv": (NUM_DIR, ["wine_id", "name", "materials", "ferment_days",
        "initial_known", "desc"], 3),
    "brewing_config.csv": (NUM_DIR, ["key", "value", "desc"], 11),
    "rules.csv": (RULE_DIR, ["rule_id", "chapter", "text", "truth_type", "source",
        "trigger_event", "trigger_cond", "delay_sec", "penalty_id", "break_hint",
        "hidden_clause", "boss_rule_lock", "probe_scene", "narrative_role",
        "enforceable", "cross_check"], 41),
    "ghosts.csv": (RULE_DIR, ["ghost_id", "chapter", "name", "wine_id", "role", "taboo",
        "taboo_event", "taboo_cond", "action_1", "action_2", "action_3", "press_line",
        "press_effect", "domain_anomaly", "true_anchor", "rule_id", "frenzy_threshold",
        "frenzy_behavior", "seal_flag", "boss_id", "relic_text"], 8),
    "quests.csv": (STORY_DIR, ["id", "chapter", "title", "giver", "objective", "steps",
        "step_events", "reward", "next_id", "desc"], 3),
    "chapters.csv": (STORY_DIR, ["id", "order", "title", "area_id", "boss_id", "ghost_id",
        "wine_id", "tagline", "tag_source", "status", "unlock", "word_count", "truth_note"], 9),
    "story_nodes.csv": (STORY_DIR, ["node_id", "chapter_id", "order", "title", "scene",
        "next_node", "text_ref"], 46),
    "endings.csv": (STORY_DIR, ["id", "name", "choice", "priority", "requires_ngplus", "origin",
        "need_clue_lover", "need_clue_waker", "affinity_min", "truthful_required",
        "achievement_id", "text_file", "summary"], 4),
    "ngplus.csv": (STORY_DIR, ["section", "key", "detail"], 22),
    "storyboards.csv": (STORY_DIR, ["sb_id", "parent", "shot_no", "cross_page", "cp_farewell",
        "boss_closeup", "half_page", "file_path", "note"], 46),
    "system_lines.csv": (STORY_DIR, ["line_id", "chapter", "scene", "affection", "condition",
        "text", "example_ref"], 30),
    "npc_lines.csv": (STORY_DIR, ["npc_id", "chapter", "kind", "speaker", "text"], 27),
    "npc_state_lines.csv": (STORY_DIR, ["npc_id", "quest_id", "state", "step", "speaker", "lines"], None),
    "areas.csv": (NUM_DIR, ["area_id", "chapter", "name", "title", "color_bg", "color_ground",
        "color_accent", "spawn_x", "spawn_y", "map_width", "map_height", "boss_id", "ghost_id",
        "wine_id", "role_name", "role_class", "signature_wine", "tavern_line", "tavern_conflict",
        "explore_points", "description"], 9),
    "npcs.csv": (STORY_DIR, ["npc_id", "area_id", "chapter", "name", "role", "x", "y",
        "dialogue_id", "quest_id", "description"], 33),
    "dialogues.csv": (STORY_DIR, ["dialogue_id", "speaker", "lines", "next_id"], 33),
    "notes.csv": (STORY_DIR, ["note_id", "area_id", "x", "y", "rule_id", "title", "text",
        "description"], 32),
    "sidequests.csv": (STORY_DIR, ["id", "chapter", "area_id", "giver_npc", "title", "objective",
        "steps", "step_events", "reward", "next_id", "cp_flag", "desc"], 24),
"zh_CN.csv": (LOC_DIR, ["key", "text"], 372),
    "skill_levels.csv": (NUM_DIR, ["level", "mult_ratio", "label"], 5),
    "achievements.csv": (LEGACY_DIR, ["achievement_id", "name", "category", "condition", "description", "hidden"], 46),
}

# 八坛残酿 id（ghosts.wine_id 引用，不在 wines.csv 十种战斗酒内）
RESIDUAL_WINES = {"zao_hun_niang", "wu_huang_chun", "ni_tai_niang", "he_deng_niang",
                  "zui_shi_niang", "bu_gui_niang", "shan_gui_niang", "wen_tian_niang"}

# §3.5.6 / 附录 G 基础规则真伪分布（伪造规则 G.5-F 单独计数）
TRUTH_DIST = {
    1: {"true": 4},
    2: {"true": 3, "half": 1},
    3: {"true": 2, "half": 1, "rewritten": 1},
    4: {"true": 4},
    5: {"true": 2, "half": 1, "rewritten": 1},
    6: {"true": 2, "half": 2},
    7: {"true": 2, "half": 1, "fake": 1},
    8: {"true": 1, "half": 2, "rewritten": 1},
}

PUNCT = "，。“”、；：！？·（）()「」『』《》—…- 　"

# CH1-06：monsters.csv behavior 列合法取值
MONSTER_BEHAVIORS = {"basic", "reuse_basic", "charge", "wide_sweep"}


def strip_punct(s):
    return "".join(c for c in s if c not in PUNCT)


def main():
    tables = {}
    for fname, (dirpath, header, expect) in CONTRACT.items():
        h, body = read_csv(dirpath, fname)
        tables[fname] = (h, body)
        if h != header:
            fail(f"{fname} 列名不符：\n  期望 {header}\n  实际 {h}")
        else:
            ok(f"{fname} 列名一致")
        if expect is not None and len(body) != expect:
            fail(f"{fname} 行数应为 {expect}，实际 {len(body)}")
        elif expect is not None:
            ok(f"{fname} 行数 {len(body)}")
        # id 唯一（faces 以 enemy_id+face_id 为键、mech 以 boss_id+phase 为键，不做首列唯一）
        unique_skip = {"faces.csv", "trial_bosses_mech.csv", "breakthrough_mats.csv",
            "ngplus.csv", "npc_lines.csv", "boss_b7_mech.csv", "boss_b7h_mech.csv", "boss_special_mech.csv",
            "npc_state_lines.csv"}
        ids = [r[0] for r in body if r]
        if fname not in unique_skip and len(ids) != len(set(ids)):
            fail(f"{fname} 首列 id 存在重复")
        elif fname not in unique_skip:
            ok(f"{fname} id 唯一（{len(ids)}）")

    def col(fname, name):
        h, body = tables[fname]
        i = h.index(name)
        return [r[i] if i < len(r) else "" for r in body]

    loot_ids = set(col("loot.csv", "id"))
    wine_ids = set(col("wines.csv", "id"))
    rule_ids = set(col("rules.csv", "rule_id"))
    class_ids = set(col("classes.csv", "id"))
    monster_ids = set(col("monsters.csv", "id"))
    boss_ids = set(col("bosses.csv", "id"))

    # monsters 引用与每区 5 行
    mh, mb = tables["monsters.csv"]
    region_count = {}
    for r in mb:
        region = r[mh.index("region")]
        region_count[region] = region_count.get(region, 0) + 1
        if r[mh.index("loot_id")] not in loot_ids:
            fail(f"monsters {r[0]} loot_id 未命中 loot.csv")
        wt = r[mh.index("wine_tag")]
        if wt and wt not in wine_ids:
            fail(f"monsters {r[0]} wine_tag 未命中 wines.csv: {wt}")
        for flag in ("burnable", "performable"):
            v = r[mh.index(flag)]
            if v not in ("0", "1"):
                fail(f"monsters {r[0]} {flag} 应为 0/1，实际 {v}")
        # CH1-06：攻击行为分派（basic / reuse_basic / charge / wide_sweep）
        behavior = r[mh.index("behavior")].strip() if mh.index("behavior") < len(r) else ""
        if behavior not in MONSTER_BEHAVIORS:
            fail(f"monsters {r[0]} behavior 非法: {behavior}")
    for region in map(str, range(1, 9)):
        if region_count.get(region, 0) != 5:
            fail(f"monsters 第 {region} 区应为 5 行，实际 {region_count.get(region, 0)}")
    if len(region_count) == 8 and all(region_count.get(str(i)) == 5 for i in range(1, 9)):
        ok("monsters 八区各 5 行")

    # bosses 引用
    bh, bb = tables["bosses.csv"]
    for r in bb:
        loot = r[bh.index("loot_id")]
        if loot and loot not in loot_ids:
            fail(f"bosses {r[0]} loot_id 未命中 loot.csv")
        wt = r[bh.index("wine_tag")]
        if wt and wt not in wine_ids:
            fail(f"bosses {r[0]} wine_tag 未命中 wines.csv: {wt}")
        rid = r[bh.index("rule_id")]
        if rid and rid not in rule_ids:
            fail(f"bosses {r[0]} rule_id 未命中 rules.csv: {rid}")

    # brewing 引用与口径（M3c）
    bw_h, bw_b = tables["brewing_recipes.csv"]
    for r in bw_b:
        wid = r[bw_h.index("wine_id")]
        if wid not in wine_ids:
            fail(f"brewing_recipes {wid} wine_id 未命中 wines.csv")
        wine_row = next((w for w in tables["wines.csv"][1] if w[0] == wid), [])
        if wine_row and wine_row[tables["wines.csv"][0].index("category")] != "自酿":
            fail(f"brewing_recipes {wid} 不是自酿 category")
        mats = r[bw_h.index("materials")]
        for part in mats.split(";"):
            kv = part.split(":")
            if len(kv) != 2 or kv[0] not in loot_ids:
                fail(f"brewing_recipes {wid} 材料未命中 loot.csv: {part}")
        if int(r[bw_h.index("ferment_days")]) <= 0:
            fail(f"brewing_recipes {wid} 发酵天数应 >0")
        if r[bw_h.index("initial_known")] not in ("0", "1"):
            fail(f"brewing_recipes {wid} initial_known 应为 0/1")
    ok("brewing_recipes 自酿三酒/材料/天数口径正确")

    cfg_h, cfg_b = tables["brewing_config.csv"]
    known_cfg = {"heat_base_half_width", "heat_min_half_width", "heat_max_half_width",
                 "luck_per_point", "luck_cap_points", "premium_mult", "heat_segments",
                 "heat_cursor_speed", "heat_cursor_amplitude", "initial_day", "trial_record_count"}
    cfg_keys = [r[0] for r in cfg_b]
    if set(cfg_keys) != known_cfg:
        fail(f"brewing_config 键集合不符：{set(cfg_keys) ^ known_cfg}")
    ok("brewing_config 键集合齐全")
    for r in cfg_b:
        if r[0] == "trial_record_count" and int(r[1]) < 1:
            fail("brewing_config trial_record_count 应 ≥1")

    si_h, si_b = tables["starting_inventory.csv"]
    for r in si_b:
        iid = r[si_h.index("item_id")]
        itype = r[si_h.index("type")]
        if itype not in ("wine", "material", "consumable"):
            fail(f"starting_inventory {iid} type 非法: {itype}")
        if itype == "wine" and iid not in wine_ids:
            fail(f"starting_inventory {iid} 酒未命中 wines.csv")
        if itype == "material" and iid not in loot_ids:
            fail(f"starting_inventory {iid} 材料未命中 loot.csv")
        if itype == "consumable" and iid not in loot_ids:
            fail(f"starting_inventory {iid} 消耗品未命中 loot.csv")
    ok("starting_inventory 酒/材料/消耗品引用齐全")

    # breakthrough_mats 材料引用（M4-4）
    bm_h, bm_b = tables["breakthrough_mats.csv"]
    for r in bm_b:
        if r[bm_h.index("material_id")] not in loot_ids:
            fail(f"breakthrough_mats {r[0]} 材料未命中 loot.csv: {r[bm_h.index('material_id')]}")
        if int(r[bm_h.index("count")]) <= 0:
            fail(f"breakthrough_mats {r[0]} 数量应 >0")
    ok("breakthrough_mats 材料引用齐全")

    # 装备/法宝引用与口径（M4-6）
    rank_ids = {r[0] for r in tables["ranks.csv"][1]}
    affix_ids = {r[0] for r in tables["affixes.csv"][1]}
    set_ids = {r[0] for r in tables["sets.csv"][1]}
    gear_slots = {"weapon", "armor", "helmet", "boots", "accessory"}
    stat_attrs = {"hp", "mp", "atk", "def", "speed", "crit", "dodge"}
    gh, gb = tables["equipments.csv"]
    for r in gb:
        gid = r[gh.index("id")]
        if r[gh.index("slot")] not in gear_slots:
            fail(f"equipments {gid} slot 非法: {r[gh.index('slot')]}")
        if r[gh.index("rank")] not in rank_ids:
            fail(f"equipments {gid} rank 未命中 ranks.csv: {r[gh.index('rank')]}")
        sid = r[gh.index("set_id")]
        if sid and sid not in set_ids:
            fail(f"equipments {gid} set_id 未命中 sets.csv: {sid}")
        for part in r[gh.index("affixes")].split(";"):
            p = part.strip()
            if p and p not in affix_ids:
                fail(f"equipments {gid} 词条未命中 affixes.csv: {p}")
    ok("equipments 五格/品阶/套装/词条引用齐全")

    sh, sb = tables["sets.csv"]
    for r in sb:
        if r[sh.index("two_attr")] not in stat_attrs:
            fail(f"sets {r[0]} two_attr 非法: {r[sh.index('two_attr')]}")
        if r[sh.index("four_attr")] not in stat_attrs:
            fail(f"sets {r[0]} four_attr 非法: {r[sh.index('four_attr')]}")
    ok("sets 2/4 件套属性键合法")

    ah, ab = tables["artifacts.csv"]
    for r in ab:
        aid = r[ah.index("id")]
        if r[ah.index("craft_material")] not in loot_ids:
            fail(f"artifacts {aid} 主材未命中 loot.csv: {r[ah.index('craft_material')]}")
        if r[ah.index("has_spirit")] not in ("0", "1"):
            fail(f"artifacts {aid} has_spirit 应为 0/1")
        if int(r[ah.index("max_level")]) <= 0:
            fail(f"artifacts {aid} max_level 应 >0")
    ok("artifacts 主材/器灵/蕴养等级口径正确")

    eh, eb = tables["artifact_enhance.csv"]
    for r in eb:
        rate = float(r[eh.index("success_rate")])
        if not 0.0 <= rate <= 1.0:
            fail(f"artifact_enhance {r[0]} 成功率越界: {rate}")
        if r[eh.index("fail_result")] not in ("none", "drop_one"):
            fail(f"artifact_enhance {r[0]} fail_result 非法: {r[eh.index('fail_result')]}")
    ok("artifact_enhance 成功率/失败口径正确")

    rh, rb = tables["equipment_rules.csv"]
    required_rules = {"artifact_slot_min", "artifact_slot_max", "artifact_enhance_max",
                      "artifact_enhance_stat_pct", "artifact_nourish_growth",
                      "artifact_nourish_money_base", "artifact_nourish_material",
                      "artifact_nourish_material_count", "refine_common_material",
                      "refine_common_count"}
    rule_keys = {r[0] for r in rb}
    if not required_rules <= rule_keys:
        fail(f"equipment_rules 缺键: {required_rules - rule_keys}")
    ok("equipment_rules 规则键齐全")

    # attrs 属性定义与规则校验（M4-2）
    ah, ab = tables["attrs.csv"]
    base_names = {"生命", "灵力", "攻击", "防御", "速度", "暴击", "闪避"}
    alloc_names = set()
    for r in ab:
        cat = r[ah.index("category")]
        if cat not in ("base", "adv", "special"):
            fail(f"attrs {r[0]} category 非法: {cat}")
        if int(r[ah.index("allocatable")]) == 1:
            alloc_names.add(r[ah.index("cn_name")])
    if alloc_names != base_names:
        fail(f"attrs 可加点七项应为 {base_names}，实际 {alloc_names}")
    ok("attrs 七项基础可加点、进阶/特色不可加点")

    rh, rb = tables["stats_rules.csv"]
    required_rules = {"initial_attr_points", "attr_points_per_level", "level_max",
                      "total_attr_points_at_60", "wash_return_ratio", "defense_reduction_cap",
                      "defense_standard_mult", "crit_base", "dodge_base", "base_speed", "base_mp",
                      "crit_dmg_cap"}
    rule_keys = {r[0] for r in rb}
    if rule_keys != required_rules:
        fail(f"stats_rules 键集合不符：{rule_keys ^ required_rules}")
    init_p = int(next(r[1] for r in rb if r[0] == "initial_attr_points"))
    per_lvl = int(next(r[1] for r in rb if r[0] == "attr_points_per_level"))
    level_max = int(next(r[1] for r in rb if r[0] == "level_max"))
    total = int(next(r[1] for r in rb if r[0] == "total_attr_points_at_60"))
    if init_p + per_lvl * (level_max - 1) != total:
        fail(f"stats_rules 60 级累计点数不符：{init_p}+{per_lvl}×{level_max-1}≠{total}")
    ok("stats_rules 初始 10 / 每级 5 / 60 级 305 口径一致")

    # combat_rules 战斗公式键集合（M4-7）
    cr_h, cr_b = tables["combat_rules.csv"]
    required_combat = {
        "standard_def_base", "standard_def_per_level", "defense_reduction_cap",
        "defense_standard_mult", "level_penalty_per_level", "level_penalty_cap",
        "crit_base_mult", "crit_dmg_cap", "weak_wine_bonus", "variance_pct",
        "burn_max_stacks", "burn_duration", "burn_dps_per_stack",
        "poison_max_stacks", "poison_duration", "poison_dps_per_stack",
        "block_max_stacks", "block_multi_window", "guard_break_duration",
        "block_decay_delay", "block_decay_interval", "block_decay_amount",
        "super_armor_damage_taken", "hit_stun_time",
    }
    cr_keys = {r[0] for r in cr_b}
    if cr_keys != required_combat:
        fail(f"combat_rules 键集合不符：{cr_keys ^ required_combat}")
    else:
        ok("combat_rules 战斗公式键集合齐全（%d）" % len(cr_keys))

    # skills 引用
    sh, sb = tables["skills.csv"]
    if len(sb) < 88:
        fail(f"skills 应 ≥88 行，实际 {len(sb)}")
    else:
        ok(f"skills {len(sb)} 行")
    for r in sb:
        if r[sh.index("class")] not in class_ids:
            fail(f"skills {r[0]} class 未命中 classes.csv: {r[sh.index('class')]}")
        if r[sh.index("kind")] not in ("active", "ultimate", "mechanic"):
            fail(f"skills {r[0]} kind 非法: {r[sh.index('kind')]}")
    # M4-5：基础四派各 10 主动 + 4 大招；大招倍率/灵力/冷却/酒引/章节口径
    base_sects = {"jianxiu", "jiuxiu", "tixiu", "pangmen"}
    sect_count = {s: {"active": 0, "ultimate": 0} for s in base_sects}
    ult_total = 0
    for r in sb:
        cid = r[sh.index("class")]
        kind = r[sh.index("kind")]
        if cid not in base_sects:
            continue
        sect_count[cid][kind] += 1
        if kind == "ultimate":
            ult_total += 1
            mult = float(r[sh.index("mult")])
            mp = int(r[sh.index("mp_cost")])
            cd = float(r[sh.index("cooldown")])
            req = r[sh.index("req_wine")].strip()
            chap = int(r[sh.index("unlock_chapter")])
            if not (mult >= 15.0 and mp >= 60 and cd >= 45.0 and req and chap in (5, 6, 7, 8)):
                fail(f"skills {r[0]} 大招口径不符：倍率 {mult}/灵力 {mp}/冷却 {cd}/酒 {req}/章节 {chap}")
    for s in base_sects:
        if sect_count[s]["active"] != 10:
            fail(f"skills {s} 主动应为 10，实际 {sect_count[s]['active']}")
        if sect_count[s]["ultimate"] != 4:
            fail(f"skills {s} 大招应为 4，实际 {sect_count[s]['ultimate']}")
    if ult_total != 16:
        fail(f"基础四派大招应为 16，实际 {ult_total}")
    else:
        ok("skills 四派各 10 主动 + 16 大招，大招口径符合 §6.5")
    lv_h, lv_b = tables["skill_levels.csv"]
    ratios = [float(r[lv_h.index("mult_ratio")]) for r in lv_b]
    if ratios != [1.0, 1.2, 1.4, 1.65, 2.0]:
        fail(f"skill_levels 倍率系数不符：{ratios}")
    else:
        ok("skill_levels 五级倍率 1.0/1.2/1.4/1.65/2.0")

    # faces 引用
    fh, fb = tables["faces.csv"]
    if len(fb) < 9:
        fail(f"faces 应 ≥9 行，实际 {len(fb)}")
    else:
        ok(f"faces {len(fb)} 行")
    face_extra = {"zhi_za_xizi", "chaixiren"}
    for r in fb:
        eid = r[fh.index("enemy_id")]
        if eid not in monster_ids | boss_ids | class_ids | face_extra:
            fail(f"faces enemy_id 未命中: {eid}")

    # ghosts 引用与齐全
    gh, gb = tables["ghosts.csv"]
    for r in gb:
        if r[gh.index("wine_id")] not in RESIDUAL_WINES:
            fail(f"ghosts {r[0]} wine_id 非残酿 id: {r[gh.index('wine_id')]}")
        if r[gh.index("rule_id")] not in rule_ids:
            fail(f"ghosts {r[0]} rule_id 未命中 rules.csv")
        for f in ("taboo", "action_1", "action_2", "action_3", "press_line"):
            if not r[gh.index(f)].strip():
                fail(f"ghosts {r[0]} 缺少 {f}")
    ok("ghosts 忌讳/三件事/压祟句齐全")

    # M5 八区/角色/对话/纸条/支线引用与口径
    ghost_ids = {r[0] for r in gb}
    gh_row = tables["ghosts.csv"][0]
    gh_boss = {r[gh_row.index("boss_id")] for r in gb}
    chapter_boss = {r[bh.index("id")] for r in bb if int(r[bh.index("chapter", 0)]) in range(1, 9) and r[bh.index("seat")] == "main"}
    if not gh_boss <= boss_ids:
        fail(f"ghosts boss_id 存在未命中 bosses.csv: {gh_boss - boss_ids}")
    elif gh_boss != chapter_boss:
        fail(f"ghosts boss_id 与八章主祟不符：{gh_boss ^ chapter_boss}")
    else:
        ok("ghosts 主祟 boss_id 一一映射")

    ah, ab = tables["areas.csv"]
    area_ids = [r[ah.index("area_id")] for r in ab]
    main_ids = [aid for aid in area_ids if aid.startswith("area_0") and len(aid) == 7]
    expect_main = ["area_%02d" % i for i in range(1, 9)]
    if main_ids != expect_main:
        fail(f"areas 八区顺序不符：{main_ids}")
    else:
        ok("areas 八区 area_01–area_08 齐全有序（隐藏子区 %s）" % [aid for aid in area_ids if aid not in expect_main])
    for r in ab:
        if r[ah.index("boss_id")] not in boss_ids:
            fail(f"areas {r[0]} boss_id 未命中 bosses.csv")
        if r[ah.index("ghost_id")] not in ghost_ids:
            fail(f"areas {r[0]} ghost_id 未命中 ghosts.csv")
        if r[ah.index("wine_id")] not in RESIDUAL_WINES:
            fail(f"areas {r[0]} wine_id 非残酿 id: {r[ah.index('wine_id')]}")
        if int(r[ah.index("explore_points")]) <= 0:
            fail(f"areas {r[0]} explore_points 应 >0")

    nh, nb = tables["npcs.csv"]
    npc_ids = {r[nh.index("npc_id")] for r in nb}
    dh, db = tables["dialogues.csv"]
    dlg_ids = {r[dh.index("dialogue_id")] for r in db}
    qh, qb = tables["quests.csv"]
    quest_ids = {r[qh.index("id")] for r in qb}
    sh0, sb0 = tables["sidequests.csv"]
    sidequest_ids = {r[sh0.index("id")] for r in sb0}
    # CH1-09：NPC 可接取 quests 主任务或 sidequests 支线，quest_id 取两表并集
    quest_ref_ids = quest_ids | sidequest_ids
    for r in nb:
        did = r[nh.index("dialogue_id")]
        if did and did not in dlg_ids:
            fail(f"npcs {r[0]} dialogue_id 未命中 dialogues.csv: {did}")
        qid = r[nh.index("quest_id")]
        if qid and qid not in quest_ref_ids:
            fail(f"npcs {r[0]} quest_id 未命中 quests/sidequests.csv: {qid}")
    ok("npcs 对话/任务引用齐全")

    # CH1-10：NPC 状态台词表（npc_state_lines）引用 / state / step / speaker / lines 口径
    ns_h, ns_b = tables["npc_state_lines.csv"]
    if len(ns_b) < 13:
        fail(f"npc_state_lines 行数应 ≥13，实际 {len(ns_b)}")
    else:
        ok(f"npc_state_lines 行数 {len(ns_b)}（≥13）")
    valid_states = {"unstarted", "active", "completed"}
    for r in ns_b:
        nid = r[ns_h.index("npc_id")]
        qid = r[ns_h.index("quest_id")]
        state = r[ns_h.index("state")]
        step_raw = r[ns_h.index("step")].strip()
        speaker = r[ns_h.index("speaker")].strip()
        lines_raw = r[ns_h.index("lines")].strip()
        if nid not in npc_ids:
            fail(f"npc_state_lines {nid}/{qid} npc_id 未命中 npcs.csv")
        if qid not in quest_ids and qid not in sidequest_ids:
            fail(f"npc_state_lines {nid}/{qid} quest_id 未命中 quests.csv/sidequests.csv: {qid}")
        if state not in valid_states:
            fail(f"npc_state_lines {nid}/{qid} state 非法: {state}")
        if not step_raw.lstrip("-").isdigit():
            fail(f"npc_state_lines {nid}/{qid} step 非整数: {step_raw}")
        elif int(step_raw) < -1:
            fail(f"npc_state_lines {nid}/{qid} step 越界: {step_raw}")
        if not speaker:
            fail(f"npc_state_lines {nid}/{qid} speaker 为空")
        parts = [p.strip() for p in lines_raw.split("|")]
        if not lines_raw or not parts or any(p == "" for p in parts):
            fail(f"npc_state_lines {nid}/{qid} lines 含空段")
    ok("npc_state_lines NPC/任务引用、state/step/speaker/lines 口径正确")

    notes_h, notes_b = tables["notes.csv"]
    for r in notes_b:
        if r[notes_h.index("rule_id")] not in rule_ids:
            fail(f"notes {r[0]} rule_id 未命中 rules.csv: {r[notes_h.index('rule_id')]}")
    ok("notes 规则引用齐全（32 条基础规则）")

    sh, sb = tables["sidequests.csv"]
    VALID_EVENTS = {
        "talk_npc", "read_note", "enemy_killed", "wine_drunk", "battle_won", "explore_mark",
        "laozhou_basket", "baiwu_find_wine",
        "ashou_hide_1", "ashou_hide_2", "ashou_well",
        # G-1 主线契约事件：入夜躲屋 / Boss 入口就绪
        "night_ring_enter_house", "boss_ready",
    }
    # 单元格内 `|` 为备选事件分隔（任一命中即推进）；拆平后再走白名单校验。
    def _alt_events(cell: str) -> list:
        return [a.strip() for a in cell.split(EVENT_ALT_SEP) if a.strip()]
    # quests.csv 步骤事件同样走白名单校验（CH1-08 起不再用通用 explore_mark 推找酒步）
    for r in qb:
        events = []
        for cell in r[qh.index("step_events")].split(";"):
            events += _alt_events(cell)
        bad = [e for e in events if e not in VALID_EVENTS]
        if bad:
            fail(f"quests {r[0]} 事件非法: {bad}")
    for r in sb:
        if r[sh.index("giver_npc")] not in npc_ids:
            fail(f"sidequests {r[0]} giver_npc 未命中 npcs.csv: {r[sh.index('giver_npc')]}")
        events = []
        for cell in r[sh.index("step_events")].split(";"):
            events += _alt_events(cell)
        bad = [e for e in events if e not in VALID_EVENTS]
        if bad:
            fail(f"sidequests {r[0]} 事件非法: {bad}")
        steps = [s for s in r[sh.index("steps")].split(";") if s]
        if len(events) > len(steps):
            fail(f"sidequests {r[0]} 事件数超过步骤数")
        if not steps:
            fail(f"sidequests {r[0]} 步骤为空")
        ch = int(r[sh.index("chapter")])
        expect = (20, 10) if ch <= 2 else ((40, 25) if ch <= 5 else (70, 50))
        money = 0
        exp = 0
        for tok in r[sh.index("reward")].split(";"):
            tok = tok.strip()
            if "浮生钱" in tok:
                m = re.search(r"浮生钱[×xX]?(\d+)", tok)
                money += int(m.group(1)) if m else 0
            elif "经验" in tok:
                m = re.search(r"经验[×xX]?(\d+)", tok)
                exp += int(m.group(1)) if m else 0
        if money != expect[0] or exp != expect[1]:
            fail(f"sidequests {r[0]} 奖励档位不符: 浮生钱{money} 经验{exp}，期望 {expect}")
        flag = r[sh.index("cp_flag")]
        if flag and not any(pen in flag for pen in ("鸣", "兰", "淮")):
            fail(f"sidequests {r[0]} cp_flag 署名非法: {flag}")
    ok("sidequests 接取人/事件/步骤/奖励分档/署名口径正确（24 条）")

    # v1.14/v1.15：第 7 章章末终章 Boss 淮（b7h）定稿；第 8 章新 Boss / 守瞳人 / 掉落
    bh2, bb2 = tables["bosses.csv"]
    by_id = {r[bh2.index("id")]: r for r in bb2}
    b8 = by_id.get("b8")
    if not b8 or b8[bh2.index("name")] != "问天·天门一目":
        fail("b8 应为问天·天门一目")
    b7h = by_id.get("b7h")
    if not b7h:
        fail("缺 b7h 淮行")
    else:
        if b7h[bh2.index("name")] != "淮":
            fail("b7h 名称应为淮")
        if int(b7h[bh2.index("chapter")]) != 7 or int(b7h[bh2.index("region")]) != 7 or b7h[bh2.index("seat")] != "sub":
            fail("b7h 应为第 7 章 region=7 sub Boss")
        if (int(b7h[bh2.index("phase1_hp")]), int(b7h[bh2.index("phase2_hp")]), int(b7h[bh2.index("phase3_hp")])) != (100, 66, 33):
            fail("b7h 阶段阈值应为 100/66/33")
        if b7h[bh2.index("wine_tag")] != "zuixianniang" or b7h[bh2.index("rule_id")] != "R7-04":
            fail("b7h 酒类特攻应为 zuixianniang、规则锁应为 R7-04")
        if b7h[bh2.index("loot_id")] or int(b7h[bh2.index("atk")]) != 0 or int(b7h[bh2.index("def")]) != 0 or int(b7h[bh2.index("exp")]) != 0:
            fail("b7h atk/def/exp 与 loot_id 按定稿保持待填（0/空）")
    gh2, gb2 = tables["ghosts.csv"]
    g8 = next((r for r in gb2 if r[gh2.index("ghost_id")] == "G8"), [])
    if g8:
        if g8[gh2.index("role")] != "守瞳人":
            fail("G8 行当应为守瞳人")
        if g8[gh2.index("taboo")] != "闭眼对天门许愿":
            fail("G8 忌讳应为闭眼对天门许愿")
        if g8[gh2.index("press_line")] != "只答所问，不答所求。":
            fail("G8 压祟句应为只答所问，不答所求。")
    loot_ids = {r[0] for r in tables["loot.csv"][1]}
    for need in ("wentian_yanhe", "tianmen_tong"):
        if need not in loot_ids:
            fail(f"loot 表缺 {need}")
    art_ids = {r[0] for r in tables["artifacts.csv"][1]}
    if "tianmen_tong" not in art_ids:
        fail("artifacts 表缺天门瞳")
    old_words = ["无脸引路人", "枯禅", "守门人", "拆开纸鹤", "上一世的自己", "复制流派"]
    nh, nb = tables["npcs.csv"]
    for r in nb:
        if r[nh.index("area_id")] != "area_08":
            continue
        blob = r[nh.index("name")] + r[nh.index("role")] + r[nh.index("description")]
        for w in old_words:
            if w in blob:
                fail(f"R8 NPC {r[0]} 残留旧第八章称谓：{w}")
    ok("v1.13 第 7 章占位 / 第 8 章新 Boss·守瞳人·掉落口径正确")

    # rules 校验
    rh, rb = tables["rules.csv"]
    base = [r for r in rb if re.fullmatch(r"R\d-\d{2}", r[rh.index("rule_id")])]
    hidden = [r for r in rb if r[rh.index("rule_id")].endswith("-H")]
    fake = [r for r in rb if r[rh.index("rule_id")] == "G.5-F"]

    for r in rb:
        text = r[rh.index("text")]
        if len(strip_punct(text)) > 22:
            fail(f"规则 {r[0]} 原文超 22 字（去标点 {len(strip_punct(text))}）：{text}")
    ok("规则原文字数 ≤22（去标点口径）")

    for r in base:
        rid = r[rh.index("rule_id")]
        if not r[rh.index("break_hint")].strip():
            fail(f"基础规则 {rid} 缺 break_hint")
        if not r[rh.index("probe_scene")].strip():
            fail(f"基础规则 {rid} 缺 probe_scene")

    # 真伪分布
    dist = {}
    for r in base:
        ch = int(r[rh.index("chapter")])
        t = r[rh.index("truth_type")]
        dist.setdefault(ch, {}).setdefault(t, 0)
        dist[ch][t] += 1
    for ch, expect in TRUTH_DIST.items():
        if dist.get(ch, {}) != expect:
            fail(f"第 {ch} 章真伪分布不符：期望 {expect}，实际 {dist.get(ch, {})}")
    ok("八区基础规则真伪分布符合 §3.5.6")

    if len(fake) != 1 or fake[0][rh.index("rule_id")] != "G.5-F":
        fail("伪造规则应为 1 条 G.5-F")
    else:
        ok("伪造规则 G.5-F 在位")
    if len(hidden) != 8:
        fail(f"隐藏条文应为 8 条，实际 {len(hidden)}")
    else:
        ok("隐藏条文 8 条")

    # enforceable 口径：G.4-H 与 v1.1 方案 1 的 G.1-H（别应池底的声音，明确应声才判罚）为 true，
    # 其余隐藏条文与 G.5-F 为 false；R7-04 虽为假规则，但仍是可判罚的基础规则，enforceable=true。
    for r in hidden + fake:
        rid = r[rh.index("rule_id")]
        if rid in ("G.4-H", "G.1-H"):
            if r[rh.index("enforceable")] != "true":
                fail(f"{rid} 应为 enforceable=true")
        elif r[rh.index("enforceable")] != "false":
            fail(f"{rid} 应为 enforceable=false")
    ok("隐藏条文/伪造规则 enforceable 口径正确")

    # ---- v1.11 雅咪彩蛋：三语雅咪键对齐 / 配置键值与保底字段 ----
    YAMI_KEYS = [
        "npc.ya_mimi.name", "npc.ya_mimi.option.hello", "npc.ya_mimi.option.ignore",
        "npc.ya_mimi.ignore_text", "npc.ya_mimi.revenge_text", "item.ya_mimi_poop.name",
        "item.ya_mimi_poop.desc", "status.ya_mimi_shield.name", "ach.ya_mimi.hello.name",
        "ach.ya_mimi.ignore.name",
    ]

    def loc_keys(fname):
        h, body = read_csv(LOC_DIR, fname)
        return [r[0].strip() for r in body if r]

    for fname in ("zh_TW.csv", "en_US.csv"):
        keys = loc_keys(fname)
        missing = [k for k in YAMI_KEYS if k not in keys]
        if missing:
            fail(f"{fname} 缺 {len(missing)} 个雅咪键：{missing[:5]}")
        else:
            ok(f"{fname} 雅咪键齐全（{len(keys)}）")

    ach_ids = [r[0].strip() for r in tables["achievements.csv"][1]]
    for aid in ("ACH_YA_MIMI_HELLO", "ACH_YA_MIMI_IGNORE"):
        if aid not in ach_ids:
            fail(f"成就 {aid} 缺失")
        else:
            ok(f"成就 {aid} 存在")

    loot_ids = set(col("loot.csv", "id"))
    if "item_ya_mimi_poop" not in loot_ids:
        fail("道具 item_ya_mimi_poop 缺失")
    else:
        ok("道具 item_ya_mimi_poop 存在")

    cfg_path = os.path.join(EVENT_DIR, "ya_mimi_config.json")
    if not os.path.exists(cfg_path):
        fail("配置文件缺失 events/ya_mimi_config.json")
    else:
        with open(cfg_path, encoding="utf-8") as f:
            cfg = json.load(f)
        if abs(cfg.get("spawn_rate", -1) - 0.03) > 1e-4:
            fail("spawn_rate 应为 0.03")
        else:
            ok("spawn_rate=0.03")
        if cfg.get("explore_check_interval_sec") != 90:
            fail("explore_check_interval_sec 应为 90")
        else:
            ok("检查周期 90s")
        if cfg.get("check_cooldown_sec") != 60:
            fail("check_cooldown_sec 应为 60")
        else:
            ok("检查冷却 60s")
        if cfg.get("shield_cap") != 2:
            fail("shield_cap 应为 2")
        else:
            ok("护盾上限 2")
        if len(cfg.get("coat_pool", [])) != 6:
            fail("coat_pool 应为 6 种花色")
        else:
            ok("花色池 6 种")
        if any("pity" in str(k).lower() for k in cfg):
            fail("配置不得包含保底（pity）字段")
        else:
            ok("配置无保底字段")

    # ---- M6 剧情表：引用完整 / 分布 / 红线 ----
    _first_dir = {"areas.csv": NUM_DIR, "achievements.csv": LEGACY_DIR,
        "bosses.csv": NUM_DIR, "ghosts.csv": RULE_DIR}
    def _first_col(fname):
        h, body = read_csv(_first_dir[fname], fname)
        return [r[0] for r in body if r]
    area_ids = set(_first_col("areas.csv"))
    boss_ids = set(_first_col("bosses.csv"))
    ghost_ids = set(_first_col("ghosts.csv"))
    ach_ids = set(_first_col("achievements.csv"))

    ch_h, ch_b = tables["chapters.csv"]
    ch_ids = [r[ch_h.index("id")] for r in ch_b]
    if len(ch_ids) != len(set(ch_ids)):
        fail("chapters.csv id 重复")
    for r in ch_b:
        cid = r[ch_h.index("id")]
        aid = r[ch_h.index("area_id")]
        bid = r[ch_h.index("boss_id")]
        gid = r[ch_h.index("ghost_id")]
        wid = r[ch_h.index("wine_id")]
        if aid and aid not in area_ids:
            fail(f"chapters {cid} area_id 未命中 areas.csv: {aid}")
        if bid and bid not in boss_ids:
            fail(f"chapters {cid} boss_id 未命中 bosses.csv: {bid}")
        if gid and gid not in ghost_ids:
            fail(f"chapters {cid} ghost_id 未命中 ghosts.csv: {gid}")
        if wid and wid not in RESIDUAL_WINES:
            fail(f"chapters {cid} wine_id 非残酿 id: {wid}")
        unlock = r[ch_h.index("unlock")]
        if unlock.startswith("chapter_done:"):
            prev = unlock.split(":", 1)[1]
            if prev not in ch_ids:
                fail(f"chapters {cid} unlock 前置章节不存在: {prev}")
    ok("chapters 区域/Boss/祟/残酿引用与解锁链齐全")

    sn_h, sn_b = tables["story_nodes.csv"]
    node_ids = {r[sn_h.index("node_id")] for r in sn_b}
    for r in sn_b:
        nid = r[sn_h.index("node_id")]
        cid = r[sn_h.index("chapter_id")]
        if cid not in ch_ids:
            fail(f"story_nodes {nid} chapter_id 不存在: {cid}")
        nxt = r[sn_h.index("next_node")]
        if nxt and nxt not in node_ids:
            fail(f"story_nodes {nid} next_node 不存在: {nxt}")
    ok("story_nodes 章节归属与节点链齐全")

    en_h, en_b = tables["endings.csv"]
    ending_ids = [r[en_h.index("id")] for r in en_b]
    for r in en_b:
        eid = r[en_h.index("id")]
        if r[en_h.index("achievement_id")] not in ach_ids:
            fail(f"endings {eid} achievement_id 未命中 achievements.csv")
        if r[en_h.index("choice")] not in ("wake", "stay", "succeed"):
            fail(f"endings {eid} choice 非法: {r[en_h.index('choice')]}")
    true_row = next((r for r in en_b if r[en_h.index("id")] == "ending_true"), {})
    if true_row:
        if true_row[en_h.index("requires_ngplus")] != "1":
            fail("真结局 requires_ngplus 应为 1")
        if true_row[en_h.index("origin")] != "waker":
            fail("真结局 origin 应为 waker")
        if true_row[en_h.index("need_clue_lover")] != "1" or true_row[en_h.index("need_clue_waker")] != "1":
            fail("真结局双线索需求应为 1")
        if int(true_row[en_h.index("affinity_min")]) < 80:
            fail("真结局好感门槛应 ≥80")
    ok("endings 四结局/成就 id/真结局条件口径正确")

    ng_h, ng_b = tables["ngplus.csv"]
    ng_sections = {r[ng_h.index("section")] for r in ng_b}
    if not {"keep", "reset", "hidden_origin"} <= ng_sections:
        fail("ngplus.csv 缺 keep/reset/hidden_origin 分组")
    ng_keys = {r[ng_h.index("key")] for r in ng_b if r[ng_h.index("section")] == "hidden_origin"}
    if "waker_hand" not in ng_keys:
        fail("ngplus.csv 缺隐藏出身 waker_hand")
    if "bonus_none" not in ng_keys:
        fail("ngplus.csv 缺 bonus_none（空坛不加属性）")
    ok("ngplus 继承/重置/隐藏出身条目齐全")

    sb_h, sb_b = tables["storyboards.csv"]
    parent_ok = set(ch_ids) | set(ending_ids)
    for r in sb_b:
        if r[sb_h.index("parent")] not in parent_ok:
            fail(f"storyboards {r[sb_h.index('sb_id')]} parent 不存在: {r[sb_h.index('parent')]}")
    from collections import Counter
    ch_dist = Counter(r[sb_h.index("parent")] for r in sb_b if r[sb_h.index("parent")] in ch_ids)
    expect_dist = {"ch01": 4, "ch02": 3, "ch03": 4, "ch04": 4, "ch05": 4, "ch06": 5, "ch07": 5, "ch08": 5}
    if dict(ch_dist) != expect_dist:
        fail(f"章节分镜分布不符：{dict(ch_dist)}")
    for eid in ending_ids:
        n = sum(1 for r in sb_b if r[sb_h.index("parent")] == eid)
        if n != 3:
            fail(f"结局 {eid} 分镜应为 3，实际 {n}")
        farewell = [r for r in sb_b if r[sb_h.index("parent")] == eid and r[sb_h.index("cp_farewell")] == "1"]
        if len(farewell) != 1:
            fail(f"结局 {eid} CP 告别格应为 1 张")
    if len(sb_b) != 46:
        fail(f"storyboards 总数应为 46，实际 {len(sb_b)}")
    ok("storyboards 46 张（章节 34 + 结局 12）分布与告别格正确")

    sl_h, sl_b = tables["system_lines.csv"]
    for r in sl_b:
        ch = int(r[sl_h.index("chapter")])
        if not (0 <= ch <= 8):
            fail(f"system_lines {r[sl_h.index('line_id')]} chapter 越界: {ch}")
        if ch in (1, 2, 3, 4, 5, 6, 7) and "梦" in r[sl_h.index("text")]:
            fail(f"system_lines {r[sl_h.index('line_id')]} 第 {ch} 章出现禁字「梦」")
        if r[sl_h.index("affection")] not in ("0", "1", "2", "3"):
            fail(f"system_lines {r[sl_h.index('line_id')]} affection 档非法")
    ok("system_lines 章节/好感档合法，第 1–7 章无「梦」字")

    nl_h, nl_b = tables["npc_lines.csv"]
    valid_kinds = {"normal", "gender_male", "gender_female", "origin_waker", "origin_normal"}
    for r in nl_b:
        if r[nl_h.index("kind")] not in valid_kinds:
            fail(f"npc_lines {r[nl_h.index('npc_id')]} kind 非法: {r[nl_h.index('kind')]}")
    for ch in map(str, range(1, 9)):
        rows_ch = [r for r in nl_b if r[nl_h.index("chapter")] == ch]
        if not any(r[nl_h.index("kind")] in ("gender_male", "gender_female") for r in rows_ch):
            fail(f"npc_lines 第 {ch} 章缺性别专属台词")
        if not any(r[nl_h.index("kind")].startswith("origin_") for r in rows_ch):
            fail(f"npc_lines 第 {ch} 章缺出身专属台词")
    ok("npc_lines 每章性别/出身台词齐全")

    print("\nRESULT pass=%d fail=%d" % (PASSES, len(ERRORS)))
    if ERRORS:
        sys.exit(1)


if __name__ == "__main__":
    main()
