# -*- coding: utf-8 -*-
"""
M6 剧情与分镜数据生成器。

把 docs/story/ 下的底稿整理为游戏可载入的 data/story/ 结构：
  - texts/*.md：逐卷/结局/规则/分镜正文（数据驱动，脚本不写死大段文本）
  - chapters.csv：序章 + 八卷章节条目
  - story_nodes.csv：每卷分场/对话节点
  - endings.csv：四结局条件与演出文本引用
  - storyboards.csv：44 张水墨分镜

字数口径：去除所有空白后的字符数（中文按字计），写入 chapters.csv.word_count。
本脚本可重复运行；输入底稿改动后重跑即可刷新数据。

用法：python tools/build_m6_story_data.py
"""
import csv
import os
import re
import shutil
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DOCS = os.path.join(ROOT, "docs", "story")
DATA = os.path.join(ROOT, "data", "story")
TEXTS = os.path.join(DATA, "texts")

# ---- 章节元数据：chapter_id -> (标题, 底稿文件, area, boss, ghost, 残酿, 任务, 摘要) ----
CHAPTER_META = [
    ("chapter_00", 0, "序章 · 村口醒来", "卷00_序章.md", "area_01", "", "", "", "q1_main",
     "古村外围醒来，绑定菸劇，选角，接下第一条主线。"),
    ("chapter_01", 1, "卷 01 · 荒村假人", "卷01_荒村假人.md", "area_01", "b1", "G1", "zao_hun_niang", "q1_main",
     "走访失忆村民，天黑避祸，池底捞糟魂酿，封坛千面假人。"),
    ("chapter_02", 2, "卷 02 · 雾锁幽篁", "卷02_雾锁幽篁.md", "area_02", "b2", "G2", "wu_huang_chun", "",
     "迷雾竹林辨布条与双生树，树洞取线索，封坛雾中巨物。"),
    ("chapter_03", 3, "卷 03 · 泥胎睁眼", "卷03_泥胎睁眼.md", "area_03", "b3", "G3", "ni_tai_niang", "",
     "破道观神像睁眼，藏经洞留「别让眼睁开」，封坛成精神像。"),
    ("chapter_04", 4, "卷 04 · 河灯照鬼", "卷04_河灯照鬼.md", "area_04", "b4", "G4", "he_deng_niang", "",
     "渡口灯影与旧戏台，沉船见旧影，封坛河水鬼。"),
    ("chapter_05", 5, "卷 05 · 窖底醉尸", "卷05_窖底醉尸.md", "area_05", "b5", "G5", "zui_shi_niang", "",
     "地底酒窖坛林，积水遇到自己，封坛酒尸。"),
    ("chapter_06", 6, "卷 06 · 将军不归", "卷06_将军不归.md", "area_06", "b6", "G6", "bu_gui_niang", "",
     "剑冢古战场辨鼓点，将军认人，封坛将军残魂。"),
    ("chapter_07", 7, "卷 07 · 妖山夜话", "卷07_妖山夜话.md", "area_07", "b7", "G7", "shan_gui_niang", "",
     "妖市以物换物，山脊封路，望月台封坛梦外大将。"),
    ("chapter_08", 8, "卷 08 · 天门一目", "卷08_天门一目.md", "area_08", "b8", "G8", "wen_tian_niang", "",
     "登天古道见道侣残影与前人留言，天门前对上一世的自己，结局分歧。"),
]

# 序章场景表（来自 卷00_序章.md §1）
PROLOGUE_NODES = [
    ("P-01", "chapter_00", 1, "开场翻页", "无", "游戏启动，可跳过的半页插画翻页文字。"),
    ("P-02", "chapter_00", 2, "古村村口 · 老槐树下", "陈老栓", "可跳过开场后落地；主角在老槐树下醒来。"),
    ("P-03", "chapter_00", 3, "村口石板路", "失忆村民", "主角迈出第一步；告示与撕碎的红纸。"),
    ("P-04", "chapter_00", 4, "酒糟池边 · 系统绑定点", "菸劇", "走到池边，菸劇在酒葫芦里开口。"),
    ("P-05", "chapter_00", 5, "选角界面", "无", "绑定后弹出，性别/名字/出身/流派/天赋可全部重选。"),
    ("P-06", "chapter_00", 6, "村口 · 接第一条主线", "陈老栓", "选角确认后回到场景，接走访村子的第一条主线。"),
]

# 额外正文底稿复制到 texts 的映射：底稿文件 -> 目标文件名
EXTRA_TEXTS = {
    "四结局_全文.md": "endings.md",
    "规则怪谈文本_32+8.md": "rules.md",
    "分镜_44.md": "storyboards.md",
    "00_总纲.md": "overview.md",
    "世界观与禁用口径说明.md": "worldview.md",
    "三语试译样例.md": "locale_sample.md",
}

ENDING_META = [
    ("ending_wake", "醒", "wake", "true", "", 0, 0, 0,
     "texts/endings.md", "天门问答如实回答，选择「醒」推开天门；醒后回到分不清现实还是另一场梦的床边。"),
    ("ending_stay", "留", "stay", "true", "", 0, 0, 0,
     "texts/endings.md", "选择「留下」，用自己补上梦的缺口；多年后村口多了一张没人记得的新面孔。"),
    ("ending_newdream", "新梦主", "succeed", "true", "", 0, 0, 0,
     "texts/endings.md", "选择「接替守门」坐上倒悬王座；世界按记忆重画，名字被一笔笔涂掉。"),
    ("ending_true", "真结局 · 醒到现实之外", "wake", "true", "waker", 1, 1, 80,
     "texts/endings.md", "二周目隐藏出身「醒者的后手」，集齐道侣/醒者残影线索，好感 ≥80，说出真话后违抗「千万别醒」穿过天门。"),
]

# 分镜前缀 -> chapter_id / ending_id
SHOT_PREFIX = {
    "S1": "chapter_01", "S2": "chapter_02", "S3": "chapter_03", "S4": "chapter_04",
    "S5": "chapter_05", "S6": "chapter_06", "S7": "chapter_07", "S8": "chapter_08",
    "E1": "ending_wake", "E2": "ending_stay", "E3": "ending_newdream", "E4": "ending_true",
}
SHOT_TEXT_REF = {
    "S1": "texts/ch01.md", "S2": "texts/ch02.md", "S3": "texts/ch03.md", "S4": "texts/ch04.md",
    "S5": "texts/ch05.md", "S6": "texts/ch06.md", "S7": "texts/ch07.md", "S8": "texts/ch08.md",
    "E1": "texts/endings.md", "E2": "texts/endings.md", "E3": "texts/endings.md", "E4": "texts/endings.md",
}


def nonspace_len(text: str) -> int:
    return len(re.sub(r"\s", "", text))


def parse_scene_table(doc_text: str):
    """抽取章节场景表行：[编号, 场景名, 时间, 天气, 在场 NPC, 触发条件]。"""
    rows = []
    in_table = False
    for line in doc_text.splitlines():
        if line.startswith("## 1"):
            in_table = True
            continue
        if in_table and line.startswith("## "):
            break
        if not in_table or not line.startswith("|"):
            continue
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        if not cells or re.match(r"^[\s-]+$", cells[0]):
            continue
        if re.match(r"^\d-\d{2}$", cells[0]):
            rows.append(cells)
    return rows


def parse_storyboard_table(doc_text: str):
    """抽取 44 张分镜行：[镜号, 所属区与触发, 景别, 画面描述, 台词, 音效, 时长, 镜头运动]。"""
    rows = []
    for line in doc_text.splitlines():
        if not line.startswith("|"):
            continue
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        if not cells or re.match(r"^[\s-]+$", cells[0]):
            continue
        if re.match(r"^[SE]\d-\d{2}$", cells[0]):
            rows.append(cells)
    return rows


def split_speaker(npc: str) -> str:
    if not npc:
        return "无"
    head = re.split(r"[、（(]", npc, 1)[0].strip()
    return head if head else npc


def write_csv(path: str, header: list, rows: list):
    with open(path, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(header)
        w.writerows(rows)


def write_keep_import(csv_path: str):
    import_path = csv_path + ".import"
    rel = "res://" + os.path.relpath(csv_path, ROOT).replace(os.sep, "/")
    content = '[remap]\n\nimporter="keep"\n\nsource_file="%s"\n\n[deps]\n\n[params]\n' % rel
    with open(import_path, "w", encoding="utf-8") as f:
        f.write(content)


def main():
    os.makedirs(TEXTS, exist_ok=True)
    chapter_files = {}
    chapters_rows = []
    nodes_rows = []

    for idx, (cid, no, title, doc_name, area, boss, ghost, wine, quest, summary) in enumerate(CHAPTER_META):
        src = os.path.join(DOCS, doc_name)
        if not os.path.exists(src):
            print("FAIL 底稿缺失: %s" % src)
            sys.exit(1)
        text = open(src, encoding="utf-8").read()
        target_name = "ch00.md" if no == 0 else "ch%02d.md" % no
        chapter_files[cid] = target_name
        with open(os.path.join(TEXTS, target_name), "w", encoding="utf-8") as f:
            f.write(text)
        word_count = nonspace_len(text)
        unlock = "start" if no == 0 else "chapter_done:chapter_%02d" % (no - 1)
        chapters_rows.append([cid, no, title, "texts/" + target_name, word_count,
                              unlock, quest, area, boss, ghost, wine, summary])

        # 节点：序章用硬编码表；其余解析场景表
        if cid == "chapter_00":
            scenes = [(n, sc, sp, beat) for (n, _, _, sc, sp, beat) in PROLOGUE_NODES]
        else:
            scenes = []
            for cells in parse_scene_table(text):
                # [编号, 场景名, 时间, 天气, NPC, 触发条件]
                scenes.append((cells[0], cells[1], split_speaker(cells[4]), cells[5] if len(cells) > 5 else ""))
        for i, (nid, scene, speaker, beat) in enumerate(scenes):
            next_node = scenes[i + 1][0] if i + 1 < len(scenes) else ""
            flags = "boss" if boss and nid.endswith("08") else ""
            nodes_rows.append([nid, cid, i + 1, scene, speaker, beat, next_node, flags])

    # 额外正文底稿
    for doc_name, target_name in EXTRA_TEXTS.items():
        src = os.path.join(DOCS, doc_name)
        if os.path.exists(src):
            shutil.copyfile(src, os.path.join(TEXTS, target_name))

    # 结局表
    endings_rows = []
    for eid, name, choice, truth, origin, clue_lover, clue_waker, affinity, text_file, summary in ENDING_META:
        endings_rows.append([eid, name, choice, truth, origin, clue_lover, clue_waker, affinity, text_file, summary])

    # 分镜表
    sb_doc = open(os.path.join(DOCS, "分镜_44.md"), encoding="utf-8").read()
    sb_rows = []
    for cells in parse_storyboard_table(sb_doc):
        sid = cells[0]
        prefix = sid[:2]
        chapter_id = SHOT_PREFIX.get(prefix, "")
        text_ref = SHOT_TEXT_REF.get(prefix, "")
        shot_no = sid.split("-")[1] if "-" in sid else ""
        duration = re.sub(r"[^\d.]", "", cells[6]) if len(cells) > 6 else ""
        sb_rows.append([sid, chapter_id, shot_no, cells[2], cells[1], cells[3],
                        cells[4], cells[5], duration, cells[7], text_ref])

    write_csv(os.path.join(DATA, "chapters.csv"),
              ["chapter_id", "chapter_no", "title", "volume_file", "word_count", "unlock_condition",
               "quest_id", "area_id", "boss_id", "ghost_id", "residual_wine", "summary"],
              chapters_rows)
    write_csv(os.path.join(DATA, "story_nodes.csv"),
              ["node_id", "chapter_id", "order", "scene", "speaker", "beat", "next_node", "flags"],
              nodes_rows)
    write_csv(os.path.join(DATA, "endings.csv"),
              ["ending_id", "name", "choice", "truth_required", "origin_req", "clue_lover",
               "clue_waker", "affinity_min", "text_file", "summary"],
              endings_rows)
    write_csv(os.path.join(DATA, "storyboards.csv"),
              ["shot_id", "chapter_id", "shot_no", "title", "scene", "desc", "speaker_line",
               "sfx", "duration_sec", "camera", "text_ref"],
              sb_rows)

    for fname in ("chapters.csv", "story_nodes.csv", "endings.csv", "storyboards.csv"):
        write_keep_import(os.path.join(DATA, fname))

    total_words = sum(r[4] for r in chapters_rows)
    print("chapters=%d nodes=%d endings=%d storyboards=%d" % (
        len(chapters_rows), len(nodes_rows), len(endings_rows), len(sb_rows)))
    print("正文底稿字数(去空白, 仅九卷): %d" % total_words)


if __name__ == "__main__":
    main()
