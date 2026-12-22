# -*- coding: utf-8 -*-
"""
《醺》剧情文本校验脚本（M6）。

校验项：
  - 章节正文文件齐全；word_count 与实测字数一致（去空白，不含 UI 文案与三语翻译）
  - 结局文本、分镜底稿、规则/总纲/世界观文本在位
  - 禁用口径扫描：不借用《神秘复苏》《诡秘之主》《十日终焉》的体系词与专名
  - 菸劇台词第 1–7 章不得出现「梦」字；好感档合法
  - 分镜 46 张（章节 34 + 结局 12），分布与 CP 告别格正确
  - 输出各章实测字数与距 21.1 万字定稿目标的缺口

用法：
  python3 tools/validate_story.py            # 校验
  python3 tools/validate_story.py --backfill # 把实测字数回填 chapters.csv
退出码：0 全部通过；1 存在错误。
"""
import csv
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STORY_DIR = os.path.join(ROOT, "data", "story")
TEXT_DIR = os.path.join(STORY_DIR, "texts")

ERRORS = []
PASSES = 0

# §3.5.11：不借用的体系词（诡秘之主序列/途径/源质；生肖为跨作品借用）
BANNED_TERMS = ["序列", "途径", "源质", "生肖"]

# 章节分镜分布（§10.5）
CHAPTER_DIST = {"ch01": 4, "ch02": 3, "ch03": 4, "ch04": 4, "ch05": 4,
                "ch06": 5, "ch07": 5, "ch08": 5}
ENDING_IDS = ["ending_wake", "ending_stay", "ending_newdream", "ending_true"]
TARGET_WORDS = 211000


def ok(msg):
    global PASSES
    PASSES += 1
    print("PASS", msg)


def fail(msg):
    ERRORS.append(msg)
    print("FAIL", msg)


def read_csv(fname):
    path = os.path.join(STORY_DIR, fname)
    if not os.path.exists(path):
        fail(f"缺少文件 {fname}")
        return []
    with open(path, newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))


def count_chars(text):
    return len(re.sub(r"\s", "", text))


def main():
    backfill = "--backfill" in sys.argv

    chapters = read_csv("chapters.csv")
    endings = read_csv("endings.csv")
    storyboards = read_csv("storyboards.csv")
    system_lines = read_csv("system_lines.csv")
    npc_lines = read_csv("npc_lines.csv")

    # 1. 章节正文与字数
    total = 0
    counts = {}
    for row in chapters:
        cid = row["id"]
        path = os.path.join(TEXT_DIR, f"{cid}.md")
        if not os.path.exists(path):
            fail(f"章节正文缺失：{cid}.md")
            continue
        with open(path, encoding="utf-8") as f:
            text = f.read()
        n = count_chars(text)
        counts[cid] = n
        total += n
        csv_count = int(row.get("word_count", 0) or 0)
        if csv_count != n:
            fail(f"{cid} word_count={csv_count} 与实测 {n} 不符")
    if chapters and not any("正文缺失" in e for e in ERRORS):
        ok(f"章节正文齐全（{len(chapters)} 章），实测 {total} 字")

    # 2. 文本文件齐全性
    required_texts = ["endings.md", "storyboards.md", "rules.md", "overview.md", "worldview.md"]
    missing = [t for t in required_texts if not os.path.exists(os.path.join(TEXT_DIR, t))]
    if missing:
        fail(f"基础文本缺失：{missing}")
    else:
        ok("基础文本（结局/分镜/规则/总纲/世界观）齐全")

    for row in endings:
        tf = row.get("text_file", "")
        if not tf:
            fail(f"结局 {row['id']} 缺 text_file")
            continue
        if not os.path.exists(os.path.join(STORY_DIR, tf)):
            fail(f"结局 {row['id']} 文本文件缺失：{tf}")

    # 3. 禁用口径扫描（正文 + 结局 + 台词；overview/worldview 为元文档，禁令本身允许引用）
    scan_files = []
    for f in os.listdir(TEXT_DIR):
        if f.endswith(".md") and f not in ("overview.md", "worldview.md"):
            scan_files.append(os.path.join(TEXT_DIR, f))
    line_texts = [str(r.get("text", "")) for r in system_lines + npc_lines]
    for term in BANNED_TERMS:
        hits = []
        for path in scan_files:
            with open(path, encoding="utf-8") as f:
                if term in f.read():
                    hits.append(os.path.basename(path))
        for lt in line_texts:
            if term in lt:
                hits.append("台词")
        if hits:
            fail(f"禁用体系词「{term}」出现在：{hits}")
    if not any("禁用体系词" in e for e in ERRORS):
        ok("禁用体系词扫描通过（无序列/途径/源质/生肖）")

    # 4. 菸劇红线：第 1–7 章无「梦」
    dream_hits = []
    for row in system_lines:
        ch = int(row["chapter"])
        if ch in (1, 2, 3, 4, 5, 6, 7) and "梦" in row["text"]:
            dream_hits.append(f"{row['line_id']}(第{ch}章)")
        if row["affection"] not in ("0", "1", "2", "3"):
            fail(f"system_lines {row['line_id']} affection 档非法: {row['affection']}")
    if dream_hits:
        fail(f"菸劇第 1–7 章出现「梦」字：{dream_hits}")
    else:
        ok("菸劇第 1–7 章无「梦」字，好感档合法")

    # 5. 分镜数量与分布
    if len(storyboards) != 46:
        fail(f"分镜总数应为 46，实际 {len(storyboards)}")
    ch_count = {}
    sb_parents = set()
    for row in storyboards:
        sb_parents.add(row["parent"])
        if row["parent"] in CHAPTER_DIST:
            ch_count[row["parent"]] = ch_count.get(row["parent"], 0) + 1
    if dict(ch_count) != CHAPTER_DIST:
        fail(f"章节分镜分布不符：{dict(ch_count)}")
    for eid in ENDING_IDS:
        rows_e = [r for r in storyboards if r["parent"] == eid]
        if len(rows_e) != 3:
            fail(f"结局 {eid} 分镜应为 3，实际 {len(rows_e)}")
        farewell = [r for r in rows_e if r["cp_farewell"] == "1"]
        if len(farewell) != 1:
            fail(f"结局 {eid} CP 告别格应为 1 张")
    if len(storyboards) == 46 and dict(ch_count) == CHAPTER_DIST:
        ok("分镜 46 张（章节 34 + 结局 12），分布与告别格正确")

    # 6. 字数台账
    print("\n== 字数实测（去空白，不含 UI/三语翻译） ==")
    for cid in sorted(counts):
        print(f"  {cid}: {counts[cid]} 字")
    print(f"  正文合计: {total} 字")
    print(f"  定稿目标: {TARGET_WORDS} 字；缺口: {TARGET_WORDS - total} 字（初稿阶段，如实列示）")

    # 7. 回填
    if backfill and chapters:
        for row in chapters:
            row["word_count"] = str(counts.get(row["id"], 0))
        with open(os.path.join(STORY_DIR, "chapters.csv"), "w", newline="", encoding="utf-8") as f:
            writer = csv.DictWriter(f, fieldnames=chapters[0].keys())
            writer.writeheader()
            writer.writerows(chapters)
        print("\n已回填 chapters.csv word_count")

    print("\nRESULT pass=%d fail=%d" % (PASSES, len(ERRORS)))
    if ERRORS:
        sys.exit(1)


if __name__ == "__main__":
    main()
