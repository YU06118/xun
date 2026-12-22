#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""素材台账只读校验（M7-6）。

校验 docs/credits.csv：
1. 九列字段齐全，关键列非空；
2. 不出现 NC（非商业）协议；自制 / CC0 / 自制免限制 / 项目内自制视为豁免；
3. 来源 URL 为空或「待补」记为警告（warning），不计入 fail；
4. 台账音频行与 data/numbers/audio_manifest.csv 及 assets/audio 实际文件一一对应。

退出码：fail=0 时 0，否则 1。
"""
import csv
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CREDITS = os.path.join(ROOT, "docs", "credits.csv")
MANIFEST = os.path.join(ROOT, "data", "numbers", "audio_manifest.csv")
AUDIO_DIR = os.path.join(ROOT, "assets", "audio")

COLS = ["id", "type", "source_url", "author", "license",
        "attribution_required", "modified", "used_in", "note"]
# 合规豁免关键词（自制类 / 宽松开源授权不判 NC）
EXEMPT_LICENSE = ("自制", "CC0", "项目内", "OFL", "MIT", "Apache")
# 已知宽松授权（仅登记口径，不做署名强制判定）
OPEN_LICENSE = ("SIL OFL 1.1", "OFL", "CC0", "MIT", "Apache 2.0")
NC_MARKERS = ("NC", "非商业", "BY-NC")


def load_csv(path):
    with open(path, encoding="utf-8") as f:
        return list(csv.DictReader(f))


def main() -> int:
    passes = 0
    fails = []
    warnings = []

    if not os.path.exists(CREDITS):
        print("FAIL: 台账不存在 docs/credits.csv")
        return 1
    if not os.path.exists(MANIFEST):
        print("FAIL: manifest 不存在 data/numbers/audio_manifest.csv")
        return 1

    rows = load_csv(CREDITS)
    manifest = load_csv(MANIFEST)

    # 1. 字段齐全
    seen_ids = set()
    for i, row in enumerate(rows, start=2):
        for col in COLS:
            if not str(row.get(col, "")).strip():
                fails.append("第 %d 行字段 %s 为空" % (i, col))
        rid = str(row.get("id", "")).strip()
        if rid in seen_ids:
            fails.append("台账 id 重复：%s" % rid)
        seen_ids.add(rid)
        # 2. 协议不得为 NC
        license_txt = str(row.get("license", ""))
        if any(m in license_txt for m in NC_MARKERS) and not any(
                e in license_txt for e in EXEMPT_LICENSE):
            fails.append("第 %d 行 %s 协议疑似 NC：%s" % (i, rid, license_txt))
        # 3. 来源待补记警告
        source = str(row.get("source_url", "")).strip()
        if source == "" or source == "待补":
            warnings.append("%s 来源待补（字体/未确认素材）" % rid)
        passes += 1

    # 4. 台账 ↔ manifest ↔ 磁盘文件一一对应
    manifest_ids = {r["id"] for r in manifest}
    credit_audio_ids = {r["id"] for r in rows if str(r["type"]).startswith(("BGM", "环境音", "音效", "配音"))}

    missing_in_credit = sorted(manifest_ids - credit_audio_ids)
    extra_in_credit = sorted(credit_audio_ids - manifest_ids)
    for rid in missing_in_credit:
        fails.append("manifest 音频 %s 未登记进台账" % rid)
    for rid in extra_in_credit:
        fails.append("台账音频 %s 不在 manifest 中" % rid)

    for r in manifest:
        rel = r["file"].replace("/", os.sep)
        disk = os.path.join(ROOT, rel)
        if not os.path.exists(disk):
            fails.append("manifest 文件缺失：%s（%s）" % (r["id"], r["file"]))

    # 磁盘上 assets/audio 下的文件都应在 manifest 登记
    disk_files = set()
    for root, _, files in os.walk(AUDIO_DIR):
        for name in files:
            if name.lower().endswith((".wav", ".ogg", ".mp3")):
                disk_files.add(os.path.relpath(os.path.join(root, name), ROOT).replace(os.sep, "/"))
    manifest_files = {r["file"].replace(os.sep, "/") for r in manifest}
    for rel in sorted(disk_files - manifest_files):
        fails.append("磁盘音频未登记 manifest：%s" % rel)

    for w in warnings:
        print("WARN: " + w)
    for f in fails:
        print("FAIL: " + f)
    print("RESULT pass=%d fail=%d warn=%d" % (passes, len(fails), len(warnings)))
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
