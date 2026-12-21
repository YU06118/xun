import csv
import re
import sys
from pathlib import Path

BASE = Path(__file__).resolve().parent.parent / "data" / "localization"
FILES = ["zh_CN.csv", "en_US.csv", "ja_JP.csv"]
PH = re.compile(r"\{[^{}]+\}|%[sd]")
pass_n = 0
fail_n = 0


def check(cond, msg):
    global pass_n, fail_n
    if cond:
        pass_n += 1
    else:
        fail_n += 1
        print("FAIL:", msg)


def placeholders(s):
    return sorted(PH.findall(s))


tables = {}
headers = {}
for name in FILES:
    path = BASE / name
    try:
        with path.open(encoding="utf-8", newline="") as f:
            rows = list(csv.reader(f))
        check(True, "")
        if not rows:
            check(False, name + ": empty file")
            tables[name] = []
            headers[name] = []
            continue
        headers[name] = rows[0]
        check(len(rows[0]) == 2, name + ": header column count != 2")
        check(rows[0] == ["key", "text"], name + ": header must be key,text")
        bad = [i + 1 for i, r in enumerate(rows) if len(r) != len(rows[0])]
        check(not bad, name + ": inconsistent column count at rows " + str(bad))
        data = [r for r in rows[1:] if len(r) >= 2]
        keys = [r[0] for r in data]
        dup = sorted({k for k in keys if keys.count(k) > 1})
        check(not dup, name + ": duplicate keys " + str(dup))
        tables[name] = data
    except Exception as e:
        check(False, name + ": unreadable/parse error " + str(e))
        tables[name] = []
        headers[name] = []

for name in FILES:
    for r in tables[name]:
        check(r[1].strip() != "", name + ": empty text at key " + r[0])

zh_keys = [r[0] for r in tables["zh_CN.csv"]]
for name in ["en_US.csv", "ja_JP.csv"]:
    keys = [r[0] for r in tables[name]]
    check(set(keys) == set(zh_keys), name + ": key set differs from zh_CN.csv")
    check(keys == zh_keys, name + ": key order differs from zh_CN.csv")

zh_map = {r[0]: r[1] for r in tables["zh_CN.csv"]}
for name in ["en_US.csv", "ja_JP.csv"]:
    for r in tables[name]:
        k = r[0]
        if k in zh_map:
            check(placeholders(r[1]) == placeholders(zh_map[k]), name + ": placeholder mismatch at key " + k)

print("L10N CHECK pass=%d fail=%d" % (pass_n, fail_n))
sys.exit(1 if fail_n else 0)
