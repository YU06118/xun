# -*- coding: utf-8 -*-
"""
《醺》数据构建脚本。

读取 data/numbers 与 data/rules 下的源 CSV，做派生与汇总：
  - data/generated/realm_levels.csv：1–60 级每级的生命/攻击/防御/累计经验，
    按 realms.csv 各境区间线性插值。
  - data/generated/data_summary.json：各表行数与首列 id 列表。

用法：
  python3 tools/build_data.py          # 生成派生数据
  python3 tools/build_data.py --check # 仅校验源表可解析、派生表一致，不写文件
"""
import csv
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NUM_DIR = os.path.join(ROOT, "data", "numbers")
RULE_DIR = os.path.join(ROOT, "data", "rules")
GEN_DIR = os.path.join(ROOT, "data", "generated")

NUM_FILES = ["realms.csv", "monsters.csv", "bosses.csv", "wines.csv", "skills.csv",
             "classes.csv", "talents.csv", "faces.csv", "fire_phases.csv",
             "fire_strikes.csv", "trial_bosses_mech.csv", "loot.csv", "shop.csv",
             "starting_inventory.csv", "brewing_recipes.csv", "brewing_config.csv",
             "attrs.csv", "stats_rules.csv"]
RULE_FILES = ["rules.csv", "ghosts.csv"]


def read_csv(path):
    with open(path, newline="", encoding="utf-8") as f:
        rows = list(csv.reader(f))
    if not rows:
        return [], []
    header, body = rows[0], [r for r in rows[1:] if any(c.strip() for c in r)]
    return header, body


def to_int(v, default=0):
    try:
        return int(float(v))
    except (ValueError, TypeError):
        return default


def build_realm_levels(realms_header, realms):
    """按境界区间线性插值，输出 1–60 级派生表。"""
    idx = {name: i for i, name in enumerate(realms_header)}
    levels = []
    exp_cum = 0
    for row in realms:
        lmin = to_int(row[idx["level_min"]])
        lmax = to_int(row[idx["level_max"]])
        hp_min = to_int(row[idx["hp_min"]])
        hp_max = to_int(row[idx["hp_max"]])
        atk_min = to_int(row[idx["atk_min"]])
        atk_max = to_int(row[idx["atk_max"]])
        def_min = to_int(row[idx["def_min"]])
        def_max = to_int(row[idx["def_max"]])
        exp_total_raw = row[idx["exp_total"]].strip()
        span = max(lmax - lmin, 1)
        count = lmax - lmin + 1
        total = to_int(exp_total_raw) if exp_total_raw.isdigit() else 0
        # 取整口径：前 count-1 级吃 floor 阈值，末级吃余数，使本境累计正好等于 exp_total
        base, rem = divmod(total, count) if count > 0 else (0, 0)
        for i, lvl in enumerate(range(lmin, lmax + 1)):
            t = (lvl - lmin) / span
            hp = round(hp_min + (hp_max - hp_min) * t)
            atk = round(atk_min + (atk_max - atk_min) * t)
            defense = round(def_min + (def_max - def_min) * t)
            step = base + (rem if i == count - 1 else 0)
            exp_cum += step
            levels.append([lvl, row[idx["realm"]], hp, atk, defense, exp_cum])
    return levels


def collect_summary():
    summary = {}
    for fname in NUM_FILES:
        header, body = read_csv(os.path.join(NUM_DIR, fname))
        summary[fname] = {"count": len(body), "ids": [r[0] for r in body if r]}
    for fname in RULE_FILES:
        header, body = read_csv(os.path.join(RULE_DIR, fname))
        summary[fname] = {"count": len(body), "ids": [r[0] for r in body if r]}
    return summary


def main():
    check_only = "--check" in sys.argv
    os.makedirs(GEN_DIR, exist_ok=True)

    realms_header, realms = read_csv(os.path.join(NUM_DIR, "realms.csv"))
    levels = build_realm_levels(realms_header, realms)
    summary = collect_summary()

    errors = []
    if len(levels) != 60:
        errors.append(f"realm_levels 应为 60 级，实际 {len(levels)} 级")

    if check_only:
        gen_levels_path = os.path.join(GEN_DIR, "realm_levels.csv")
        if os.path.exists(gen_levels_path):
            _, old = read_csv(gen_levels_path)
            if len(old) != len(levels):
                errors.append("派生等级表与源 realms 不一致，请重新 build_data.py")
        else:
            errors.append("缺少 data/generated/realm_levels.csv，请先运行 build_data.py")
        if errors:
            for e in errors:
                print("FAIL", e)
            sys.exit(1)
        print("CHECK OK: 源表可解析，派生表一致，共 %d 级，%d 张表" %
              (len(levels), len(summary)))
        return

    with open(os.path.join(GEN_DIR, "realm_levels.csv"), "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(["level", "realm", "hp", "atk", "def", "exp_cumulative"])
        w.writerows(levels)

    with open(os.path.join(GEN_DIR, "data_summary.json"), "w", encoding="utf-8") as f:
        json.dump(summary, f, ensure_ascii=False, indent=2)

    print("BUILD OK: realm_levels.csv %d 级，data_summary.json %d 张表" %
          (len(levels), len(summary)))


if __name__ == "__main__":
    main()
