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
        "exp", "loot_id", "wine_tag", "burnable", "performable", "desc"], 40),
    "bosses.csv": (NUM_DIR, ["id", "name", "chapter", "region", "seat", "phase1_hp",
        "phase2_hp", "phase3_hp", "atk", "def", "exp", "loot_id", "wine_tag",
        "rule_id", "desc"], 10),
    "wines.csv": (NUM_DIR, ["id", "name", "category", "effect_type", "effect_value",
        "duration", "intox_gain", "price", "desc"], 10),
    "skills.csv": (NUM_DIR, ["id", "class", "name", "kind", "tier", "mult", "mp_cost",
        "cooldown", "req_wine", "unlock_chapter", "effect", "effect_value", "desc"], None),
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
    "loot.csv": (NUM_DIR, ["id", "name", "type", "rarity", "price", "desc"], None),
    "shop.csv": (NUM_DIR, ["id", "item_id", "price", "stock", "desc"], None),
    "starting_inventory.csv": (NUM_DIR, ["item_id", "type", "count"], 11),
    "breakthrough_mats.csv": (NUM_DIR, ["realm", "material_id", "count"], 20),
    "attrs.csv": (NUM_DIR, ["attr_id", "cn_name", "category", "allocatable", "per_point",
        "cap", "unit", "base", "desc"], 15),
    "stats_rules.csv": (NUM_DIR, ["key", "value", "desc"], 12),
    "combat_rules.csv": (NUM_DIR, ["key", "value", "desc"], 16),
    "brewing_recipes.csv": (NUM_DIR, ["wine_id", "name", "materials", "ferment_days",
        "initial_known", "desc"], 3),
    "brewing_config.csv": (NUM_DIR, ["key", "value", "desc"], 11),
    "rules.csv": (RULE_DIR, ["rule_id", "chapter", "text", "truth_type", "source",
        "trigger_event", "trigger_cond", "delay_sec", "penalty_id", "break_hint",
        "hidden_clause", "boss_rule_lock", "probe_scene", "narrative_role",
        "enforceable"], 41),
    "ghosts.csv": (RULE_DIR, ["ghost_id", "chapter", "name", "wine_id", "role", "taboo",
        "taboo_event", "taboo_cond", "action_1", "action_2", "action_3", "press_line",
        "press_effect", "domain_anomaly", "true_anchor", "rule_id", "frenzy_threshold",
        "frenzy_behavior", "seal_flag"], 8),
    "quests.csv": (STORY_DIR, ["id", "chapter", "title", "giver", "objective", "steps",
        "reward", "next_id", "desc"], 3),
    "chapters.csv": (STORY_DIR, ["chapter_id", "chapter_no", "title", "volume_file", "word_count",
        "unlock_condition", "quest_id", "area_id", "boss_id", "ghost_id", "residual_wine", "summary"], 9),
    "story_nodes.csv": (STORY_DIR, ["node_id", "chapter_id", "order", "scene", "speaker", "beat",
        "next_node", "flags"], 59),
    "endings.csv": (STORY_DIR, ["ending_id", "name", "choice", "truth_required", "origin_req",
        "clue_lover", "clue_waker", "affinity_min", "text_file", "summary"], 4),
    "storyboards.csv": (STORY_DIR, ["shot_id", "chapter_id", "shot_no", "title", "scene", "desc",
        "speaker_line", "sfx", "duration_sec", "camera", "text_ref"], 44),
"zh_CN.csv": (LOC_DIR, ["key", "text"], 136),
    "achievements.csv": (LEGACY_DIR, ["achievement_id", "name", "category", "condition", "description"], 44),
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
        unique_skip = {"faces.csv", "trial_bosses_mech.csv", "breakthrough_mats.csv"}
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
    for region in map(str, range(1, 9)):
        if region_count.get(region, 0) != 5:
            fail(f"monsters 第 {region} 区应为 5 行，实际 {region_count.get(region, 0)}")
    if len(region_count) == 8 and all(region_count.get(str(i)) == 5 for i in range(1, 9)):
        ok("monsters 八区各 5 行")

    # bosses 引用
    bh, bb = tables["bosses.csv"]
    for r in bb:
        if r[bh.index("loot_id")] not in loot_ids:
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

    # ---- M6 剧情与分镜：章节/节点/结局/分镜引用与正文文件存在 ----
    ch_h, ch_b = tables["chapters.csv"]
    chapter_ids = {r[ch_h.index("chapter_id")] for r in ch_b}
    for r in ch_b:
        vf = r[ch_h.index("volume_file")]
        if not os.path.exists(os.path.join(STORY_DIR, vf)):
            fail(f"chapters {r[0]} 正文文件缺失: {vf}")
        if int(r[ch_h.index("word_count")]) <= 0:
            fail(f"chapters {r[0]} 字数应 >0")
    ok("chapters 九卷正文文件齐全且字数非空")

    nd_h, nd_b = tables["story_nodes.csv"]
    for r in nd_b:
        if r[nd_h.index("chapter_id")] not in chapter_ids:
            fail(f"story_nodes {r[0]} chapter_id 未命中 chapters.csv: {r[nd_h.index('chapter_id')]}")
    ok("story_nodes 章节引用齐全（%d 节点）" % len(nd_b))

    en_h, en_b = tables["endings.csv"]
    for r in en_b:
        tf = r[en_h.index("text_file")]
        if not os.path.exists(os.path.join(STORY_DIR, tf)):
            fail(f"endings {r[0]} 正文文件缺失: {tf}")
    ok("endings 四结局正文文件齐全")

    sb_h, sb_b = tables["storyboards.csv"]
    sb_parents = chapter_ids | {r[en_h.index("ending_id")] for r in en_b}
    for r in sb_b:
        if r[sb_h.index("chapter_id")] not in sb_parents:
            fail(f"storyboards {r[0]} 所属未命中章节/结局: {r[sb_h.index('chapter_id')]}")
        ref = r[sb_h.index("text_ref")]
        if ref and not os.path.exists(os.path.join(STORY_DIR, ref)):
            fail(f"storyboards {r[0]} 正文引用缺失: {ref}")
    if len(sb_b) != 44:
        fail(f"storyboards 应为 44 张，实际 {len(sb_b)}")
    else:
        ok("storyboards 44 张，章节/结局引用与正文齐全")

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

    # enforceable 口径：仅 G.4-H 为 true，其余隐藏条文与 G.5-F 为 false；
    # R7-04 虽为假规则，但仍是可判罚的基础规则，enforceable=true。
    for r in hidden + fake:
        rid = r[rh.index("rule_id")]
        if rid == "G.4-H":
            if r[rh.index("enforceable")] != "true":
                fail("G.4-H 应为 enforceable=true")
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

    print("\nRESULT pass=%d fail=%d" % (PASSES, len(ERRORS)))
    if ERRORS:
        sys.exit(1)


if __name__ == "__main__":
    main()
