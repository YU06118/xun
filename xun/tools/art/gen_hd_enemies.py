# -*- coding: utf-8 -*-
"""P1 第一章普通敌人 ×3 + Boss b1 千面假人 程序化像素图集生成器。

规范：方案 §3.1/§3.2/§3.3；1 美术像素 = 1 世界单位；1px 深色轮廓；RGBA 透明底。
运行：python tools/art/gen_hd_enemies.py
产物：
  assets/art/hd_pixel/enemies/*.png
  assets/art/hd_pixel/bosses/*.png
  docs/qa/hd_pixel/fragments/animations_enemies.json（仅 animations 对象）
可重复生成；脚本内固定姿态参数，不依赖随机数。
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hd_pixel_lib import (Canvas, hx, write_png, pack_atlas, ART_DIR, ROOT,
                          mix, light, dark)

# ---------------------------------------------------------------- 色板
STRAW = hx("#C2A566")
STRAW_D = hx("#8E7444")
STRAW_L = hx("#E2C98D")
BURLAP = hx("#A88F67")
BURLAP_D = hx("#74603F")
WOOD = hx("#4A3A2A")
WOOD_L = hx("#6B5440")
ROPE = hx("#7C6848")
RED_PAPER = hx("#9C2F2E")

LOTUS_F = hx("#A9B8A6")
LOTUS_F_D = hx("#7C8E80")
LOTUS_F_L = hx("#D6DACB")
MUD = hx("#3E3A2E")
MUD_L = hx("#5A523E")
MUD_D = hx("#26231B")
LOTUS_PINK = hx("#B98386")
OOZE = hx("#4F5A3E")

SKIN = hx("#D9C6BC")
SKIN_D = hx("#9E8B93")
SKIN_DD = hx("#6E5B6E")
ROBE = hx("#3A3040")
ROBE_D = hx("#241D28")

WINE = hx("#8C2F32")
WINE_D = hx("#5A1C20")
WINE_L = hx("#B2494C")
GOLD = hx("#B08D57")
GOLD_L = hx("#D9BD85")
GOLD_D = hx("#7A5C38")
MASK = hx("#E4D9C4")
MASK_D = hx("#B3A58C")
MASK_DD = hx("#85785F")
INK = hx("#141414")
INK_L = hx("#3A3030")

MOON = hx("#E8E4D8")
TEAL = hx("#5C7A80")
MIST = hx("#9AA3A3")

OUTLINE = hx("#1B1715")

# ---------------------------------------------------------------- 尺寸档
NFW, NFH = 64, 96          # 普通怪帧
BFW, BFH = 128, 160        # Boss 帧
NCOLS, BCOLS = 4, 2

ANIMS = {}  # 动画清单（fragment JSON）


def _add_anim(anim_id, atlas_rel, frame_size, slots, cols, fps, loop, anchor, note=""):
    """slots: 帧槽位序号列表；frames 矩形由网格算出。"""
    fw, fh = frame_size
    frames = []
    for i in slots:
        col, row = i % cols, i // cols
        frames.append([col * fw, row * fh, fw, fh])
    entry = {
        "atlas": "res://assets/art/hd_pixel/" + atlas_rel,
        "frame_size": [fw, fh],
        "frames": frames,
        "fps": fps,
        "loop": loop,
        "anchor": anchor,
        "flip": "none",
    }
    if note:
        entry["note"] = note
    ANIMS[anim_id] = entry


# ================================================================ 田埂假人
def _scarecrow(cv, pose):
    bob = pose.get("bob", 0)
    sway = pose.get("sway", 0)
    arm_f = pose.get("arm_forward", 0)   # -1 后摆 ~ 1 前伸
    lean = pose.get("lean", 0)
    cy = 0 + bob

    # 竖杆（脚到头）
    cv.line(32, 90, 32, 14 + cy, WOOD, 2)
    cv.line(33, 90, 33, 14 + cy, WOOD_L, 1)
    # 横杆（肩高）
    cv.line(10 + sway, 34 + cy, 54 + sway, 34 + cy, WOOD, 2)
    cv.line(10 + sway, 34 + cy, 54 + sway, 34 + cy, WOOD_L, 1)

    # 稻草裙摆（下摆参差）
    for i in range(7):
        x = 16 + i * 3.3
        ln = 26 + (4 if i % 2 else 0)
        cv.line(x, 58 + cy, x + sway * 0.4, 58 + cy + ln, STRAW_D if i % 2 else STRAW, 2)
    # 麻布衣躯干
    cv.poly([(20, 36 + cy), (44, 36 + cy), (46, 60 + cy), (18, 60 + cy)], BURLAP)
    cv.poly([(20, 36 + cy), (28, 36 + cy), (27, 60 + cy), (18, 60 + cy)], BURLAP_D)
    # 补丁
    cv.rect(35, 42 + cy, 42, 50 + cy, BURLAP_D)
    # 腰绳
    cv.rect(19, 55 + cy, 45, 58 + cy, ROPE)
    # 胸前红纸符
    cv.rect(26, 39 + cy, 36, 52 + cy, RED_PAPER)
    cv.rect(26, 39 + cy, 36, 41 + cy, hx("#7A2222"))
    cv.line(31, 41 + cy, 31, 50 + cy, MOON, 1)
    cv.line(28, 45 + cy, 34, 45 + cy, MOON, 1)

    # 破袖 + 草束（横杆两端）
    for s in (-1, 1):
        sx = 10 if s < 0 else 54
        cv.poly([(sx, 30 + cy), (sx + s * 8, 26 + cy), (sx + s * 7, 38 + cy), (sx + s * 2, 38 + cy)], INK_L)
        for k in range(3):
            cv.line(sx + s * (2 + k * 2), 36 + cy, sx + s * (6 + k * 2), 48 + cy + k, STRAW_D, 1)

    # 手臂（前伸 / 后摆，稻草人草臂）
    for s in (-1, 1):
        ax = 22 if s < 0 else 42
        ex = 32 + s * (18 + arm_f * 10)
        ey = 30 + cy - arm_f * 6
        cv.line(ax, 36 + cy, ex, ey, STRAW, 2)
        cv.line(ex, ey, ex + s * 6, ey + 6, STRAW_D, 1)

    # 麻布袋头
    hc = 30 + cy
    cv.ellipse(32 + sway * 0.3, hc, 11, 12, BURLAP)
    cv.ellipse(29 + sway * 0.3, hc + 2, 8, 9, BURLAP_D)
    cv.line(23, hc + 9, 41, hc + 9, ROPE, 1)
    # 缝线 X 眼
    for s in (-1, 1):
        exx = 32 + s * 6
        cv.line(exx - 3, hc - 4, exx + 3, hc + 2, INK, 1)
        cv.line(exx + 3, hc - 4, exx - 3, hc + 2, INK, 1)
        cv.set(exx, hc - 1, hx("#B8402E"))
    # 缝合嘴
    cv.line(26, hc + 5, 38, hc + 5, INK, 1)
    for k in range(4):
        cv.line(27 + k * 3, hc + 2, 27 + k * 3, hc + 8, INK, 1)

    # 斗笠（宽檐锥顶）
    cv.poly([(8, hc - 6), (20, hc - 10), (32, hc - 22), (44, hc - 10), (56, hc - 6)], hx("#B79B63"))
    cv.poly([(8, hc - 6), (20, hc - 10), (32, hc - 11), (32, hc - 6)], hx("#8F7646"))
    cv.rect(28, hc - 24, 36, hc - 21, STRAW_L)
    for k in range(3):
        cv.line(16 + k * 4, hc - 12 - k * 3, 48 - k * 4, hc - 12 - k * 3, hx("#6B5636"), 1)
    # 帽下红绳
    cv.line(25, hc - 4, 26, hc + 8, RED_PAPER, 1)
    cv.line(39, hc - 4, 38, hc + 8, RED_PAPER, 1)


def _frame_scarecrow(pose):
    cv = Canvas(NFW, NFH)
    _scarecrow(cv, pose)
    cv.outline(OUTLINE, diag=True)
    return cv


# ================================================================ 糟池藕鬼
def _lotus(cv, pose):
    bob = pose.get("bob", 0)
    sway = pose.get("sway", 0)
    arm_f = pose.get("arm_forward", 0)
    lift = pose.get("lift", 0)
    cy = 0 + bob

    # 泥浆裙（下半身没入酒糟）
    cv.poly([(18, 52 + cy), (46, 52 + cy), (52, 86 + cy), (34, 90 + cy),
             (28, 84 + cy), (16, 88 + cy)], MUD)
    cv.poly([(22, 54 + cy), (38, 54 + cy), (44, 80 + cy), (30, 82 + cy)], MUD_L)
    # 泥中露出藕节
    for i in range(3):
        lx = 20 + i * 12 + sway * 0.3
        cv.ellipse(lx, 74 + (3 if i % 2 else 0) + cy, 4, 6, LOTUS_F_D)
        cv.set(lx - 1, 72 + cy, MUD_D)
        cv.set(lx + 2, 72 + cy, MUD_D)

    # 藕身躯干（分节）
    for i in range(3):
        sy = 52 + cy - i * 11
        sw = 13 - i
        cv.ellipse(sway * 0.2, sy, sw, 6, LOTUS_F_D)
        cv.ellipse(sway * 0.2 - 1, sy - 1, sw - 2, 5, LOTUS_F)
    # 胸前藕孔切面
    cv.ellipse(32, 44 + cy, 8, 8, LOTUS_F_L)
    for hx_ in (-4, 4, 0):
        cv.set(32 + hx_, 42 + cy, MUD_D)
    # 泥斑
    cv.ellipse(24, 50 + cy, 3, 2, MUD_D)
    cv.ellipse(40, 48 + cy, 3, 2, MUD_D)

    # 长藕节臂（两侧前探 / 抬起）
    for s in (-1, 1):
        shx = 24 if s < 0 else 40
        elx = 32 + s * (16 + arm_f * 6 + lift * 3)
        ely = 34 + cy - lift * 8 - arm_f * 3
        hdx = 32 + s * (22 + arm_f * 8)
        hdy = 30 + cy - lift * 6
        cv.line(shx, 46 + cy, elx, ely, LOTUS_F_D, 4)
        cv.line(shx, 46 + cy, elx, ely, LOTUS_F, 3)
        cv.line(elx, ely, hdx, hdy, LOTUS_F_D, 3)
        cv.line(elx, ely, hdx, hdy, LOTUS_F, 2)
        # 藕节环
        cv.line(elx - 4, ely, elx + 4, ely, MUD, 1)
        # 三指藕指
        for k in range(3):
            fa = -0.5 + k * 0.5
            cv.line(hdx, hdy, hdx + s * 6 + fa * 4, hdy + 4 + k, LOTUS_F_D, 1)

    # 颈须 / 水草
    for i in range(6):
        nx = 27 + i * 2
        cv.line(nx * 0.8, 30 + cy, nx + sway * 0.4, 40 + cy + (i % 3), OOZE, 1)

    # 莲蓬头（上宽下窄）
    hc = 26 + cy
    cv.poly([(18, hc - 8), (46, hc - 8), (38, hc + 8), (26, hc + 8)], LOTUS_F_D)
    cv.poly([(20, hc - 6), (44, hc - 6), (36, hc + 6), (28, hc + 6)], LOTUS_F)
    # 顶面切面 + 7 孔
    cv.ellipse(32, hc - 9, 14, 6, LOTUS_F_L)
    holes = [(-6, -1), (6, -1), (-3, -3), (3, -3), (0, -1), (-9, 1), (9, 1)]
    for i, (dx, dy) in enumerate(holes):
        col = MUD_D if i != 5 else hx("#B84032")
        cv.set(32 + dx, hc - 9 + dy, col)
    # 藕孔双眼（幽绿微光）
    for s in (-1, 1):
        exx = 32 + s * 6
        cv.ellipse(exx, hc + 2, 4, 4, MUD_D)
        cv.ellipse(exx, hc + 2, 2.5, 2.5, hx("#9FC78E"))
    # 面部藕孔（鼻 + 嘴部）
    cv.set(30, hc + 6, MUD_D)
    cv.set(34, hc + 6, MUD_D)
    cv.line(28, hc + 9, 36, hc + 9, MUD_D, 1)
    # 头顶枯荷残叶
    cv.poly([(38, hc - 12), (48, hc - 20), (52, hc - 12), (44, hc - 8)], MUD)
    cv.line(38, hc - 12, 52, hc - 13, MUD_L, 1)


def _frame_lotus(pose):
    cv = Canvas(NFW, NFH)
    _lotus(cv, pose)
    cv.outline(OUTLINE, diag=True)
    return cv


# ================================================================ 借皮客
def _skinchanger(cv, pose):
    bob = pose.get("bob", 0)
    sway = pose.get("sway", 0)
    arm_f = pose.get("arm_forward", 0)
    lean = pose.get("lean", 0)
    cy = 0 + bob

    # 紫黑破袍（下摆参差）
    cv.poly([(22, 34 + cy), (42, 34 + cy), (48, 88 + cy), (34, 90 + cy),
             (30, 84 + cy), (18, 88 + cy)], ROBE)
    cv.poly([(22, 34 + cy), (32, 34 + cy), (31, 84 + cy), (18, 88 + cy)], ROBE_D)
    # 袍面拼缝
    cv.line(32, 36 + cy, 32, 86 + cy, hx("#1A151E"), 1)
    # 露出的人皮肩 / 颈
    cv.poly([(24, 34 + cy), (40, 34 + cy), (38, 44 + cy), (26, 44 + cy)], SKIN_D)
    # 胸口缝线补丁
    cv.rect(26, 44 + cy, 38, 52 + cy, SKIN)
    for k in range(3):
        cv.line(28 + k * 4, 45 + cy, 28 + k * 4, 51 + cy, SKIN_DD, 1)

    # 手臂（一只披皮垂落，一只持面具前伸）
    for s in (-1, 1):
        ax = 24 if s < 0 else 40
        ex = 32 + s * (15 + arm_f * 8)
        ey = 36 + cy - arm_f * 4
        cv.line(ax, 38 + cy, ex, ey, ROBE, 3)
        cv.line(ex, ey, ex + s * 5, ey + 5, SKIN_D, 2)
    # 手持面具（前伸那侧）
    hx_ = 32 + (16 + arm_f * 8)
    hy = 34 + cy
    cv.ellipse(hx_, hy, 5, 6, MASK)
    cv.set(hx_ - 2, hy - 1, INK)
    cv.set(hx_ + 2, hy - 1, INK)
    cv.line(hx_ - 3, hy + 3, hx_ + 3, hy + 3, INK, 1)

    # 头部：披皮兜帽 + 人脸
    hc = 26 + cy
    cv.poly([(22, hc - 10), (42, hc - 10), (44, hc + 8), (20, hc + 8)], SKIN_DD)
    cv.ellipse(32, hc, 9, 10, SKIN)
    cv.ellipse(29, hc + 2, 7, 8, SKIN_D)
    # 剥落皮边（左肩垂皮）
    cv.poly([(22, hc - 6), (20, hc + 10), (24, hc + 12), (25, hc - 2)], SKIN)
    # 缝线五官
    for s in (-1, 1):
        exx = 32 + s * 4
        cv.line(exx - 2, hc - 3, exx + 2, hc - 3, INK, 1)
        cv.set(exx, hc - 2, hx("#8A3A3A"))
    cv.line(27, hc + 4, 37, hc + 4, SKIN_DD, 1)
    # 兜帽尖角
    cv.poly([(24, hc - 10), (32, hc - 20), (40, hc - 10)], ROBE_D)


def _frame_skinchanger(pose):
    cv = Canvas(NFW, NFH)
    _skinchanger(cv, pose)
    cv.outline(OUTLINE, diag=True)
    return cv


# ================================================================ Boss b1
def _boss(cv, pose):
    bob = pose.get("bob", 0)
    sway = pose.get("sway", 0)
    arm_f = pose.get("arm_forward", 0)
    wind = pose.get("windup", 0)
    cy = 0 + bob

    # 背后六臂（三对：上兜头 / 平探 / 下垂），厚袍袖 + 傀儡木臂；臂段露出袍外
    pairs = [
        # 肩, 肘, 手（绝对坐标，左右对称）
        [(50, 58), (32, 34), (38, 54)],
        [(78, 58), (96, 34), (90, 54)],
        [(46, 68), (22, 64), (14, 74)],
        [(82, 68), (106, 64), (114, 74)],
        [(48, 88), (30, 106), (32, 126)],
        [(80, 88), (98, 106), (96, 126)],
    ]
    for idx, (sh, el, hd) in enumerate(pairs):
        sx, sy = sh
        ex, ey = el
        hx_, hy = hd
        # 平探一对随前摇 / 前伸抬起
        if idx in (2, 3):
            if wind > 0:
                ex, ey = sx - (sx - 22) * 0.9 * wind, 64 - 34 * wind
                hx_, hy = sx - (sx - 14) * 1.1 * wind, 74 - 30 * wind
            if arm_f > 0:
                ex, ey = sx - (sx - 22) * 0.9 * arm_f, 64 - 18 * arm_f
                hx_, hy = sx - (sx - 14) * 1.1 * arm_f, 74 - 12 * arm_f
        cv.line(sx, sy + cy, ex, ey + cy, WINE_D, 8)
        cv.line(sx, sy + cy, ex, ey + cy, WINE, 5)
        cv.line(ex, ey + cy, hx_, hy + cy, WOOD, 5)
        cv.line(ex, ey + cy, hx_, hy + cy, WOOD_L, 3)
        # 傀儡手三指
        for k in range(3):
            fa = -0.5 + k * 0.5
            sgn = 1 if hx_ > 64 else -1
            cv.line(hx_, hy + cy, hx_ + sgn * 6 + fa * 5, hy + cy + 6, MASK_D, 2)

    # 长袍（宽肩垂坠，下摆贴地）
    cv.poly([(30, 44 + cy), (98, 44 + cy), (112, 116 + cy), (96, 128 + cy),
             (64, 124 + cy), (32, 128 + cy), (16, 116 + cy)], INK_L)
    cv.poly([(36, 46 + cy), (92, 46 + cy), (100, 116 + cy), (80, 120 + cy),
             (64, 116 + cy), (48, 120 + cy), (28, 116 + cy)], WINE)
    cv.poly([(36, 46 + cy), (56, 46 + cy), (54, 114 + cy), (28, 116 + cy)], WINE_L)
    cv.poly([(92, 46 + cy), (72, 46 + cy), (74, 114 + cy), (100, 116 + cy)], WINE_D)
    # 袍褶
    for k in range(5):
        fx = 40 + k * 12
        cv.line(fx, 50 + cy, fx + sway * 0.3, 116 + cy, hx("#3A1215"), 1)
    # 鎏金压边
    cv.rect(24, 110 + cy, 104, 113 + cy, GOLD)

    # 交领 + 腰封
    cv.poly([(52, 40 + cy), (64, 62 + cy), (76, 40 + cy), (70, 36 + cy),
             (64, 52 + cy), (58, 36 + cy)], MASK_D)
    cv.line(50, 40 + cy, 64, 60 + cy, GOLD, 2)
    cv.line(78, 40 + cy, 64, 60 + cy, GOLD, 2)
    cv.rect(40, 58 + cy, 88, 64 + cy, GOLD_D)
    cv.rect(40, 58 + cy, 88, 60 + cy, GOLD)
    cv.ellipse(64, 61 + cy, 6, 6, GOLD)
    cv.ellipse(64, 61 + cy, 3, 3, WINE)

    # 腰间垂挂小面具 ×3
    for i in range(3):
        mx = 48 + i * 16
        cv.line(mx, 66 + cy, mx + sway * 0.3, 76 + cy, GOLD_D, 1)
        cv.ellipse(mx + sway * 0.3, 80 + cy, 4, 5, MASK_D if i != 1 else MASK)
        cv.set(mx - 2, 79 + cy, INK)
        cv.set(mx + 2, 79 + cy, INK)

    # 主臂（前伸持扇刃）
    hx_a = 64 + (34 + arm_f * 14)
    hy_a = 50 + cy - arm_f * 10
    cv.line(64 + 24, 52 + cy, hx_a, hy_a, WINE_D, 6)
    cv.line(64 + 24, 52 + cy, hx_a, hy_a, WINE, 4)
    cv.line(hx_a, hy_a, hx_a + 16, hy_a + 6, GOLD, 2)

    # —— 头部：千面主面（后层错位面具） ——
    hc = 30 + cy
    rears = [(-30, 6, MASK_D), (30, 6, MASK_D), (0, -16, MASK_DD)]
    for dx, dy, col in rears:
        cv.ellipse(64 + dx, hc + dy, 16, 20, col)
        cv.ellipse(64 + dx, hc + dy - 1, 4, 6, INK)
    # 主面（面具弧线，下巴尖）
    cv.poly([(46, hc - 18), (64, hc - 28), (82, hc - 18), (80, hc + 8),
             (72, hc + 22), (64, hc + 28), (56, hc + 22), (48, hc + 8)], MASK_D)
    cv.poly([(49, hc - 16), (64, hc - 25), (79, hc - 16), (77, hc + 6),
             (70, hc + 20), (64, hc + 24), (58, hc + 20), (51, hc + 6)], MASK)
    cv.poly([(49, hc - 16), (58, hc - 24), (60, hc + 22), (51, hc + 6)], MASK_D)
    # 金色冠饰
    cv.poly([(58, hc - 24), (64, hc - 36), (70, hc - 24), (67, hc - 21),
             (64, hc - 27), (61, hc - 21)], GOLD)
    cv.set(64, hc - 30, hx("#B83A3A"))
    # 凤眼 + 朱砂眼尾
    for s in (-1, 1):
        exx = 64 + s * 12
        cv.poly([(exx - s * 9, hc - 2), (exx, hc - 6), (exx + s * 10, hc - 3),
                 (exx + s * 4, hc + 3)], INK)
        cv.ellipse(exx + s * 2, hc - 2, 3.5, 2.5, hx("#D9A84A"))
        cv.line(exx + s * 8, hc - 3, exx + s * 13, hc - 7, hx("#B83A3A"), 1)
    # 眼下裂纹
    cv.line(66, hc - 8, 68, hc + 8, MASK_DD, 1)
    cv.line(76, hc - 12, 72, hc - 2, MASK_DD, 1)
    # 额心朱砂竖纹
    cv.line(64, hc - 18, 64, hc - 10, hx("#B83A3A"), 2)
    # 嘴：诡异上扬裂口 + 金齿
    cv.poly([(52, hc + 10), (76, hc + 10), (70, hc + 18), (64, hc + 20), (58, hc + 18)], INK)
    for k in range(4):
        tx = 58 + k * 4
        cv.line(tx, hc + 13, tx, hc + 16, GOLD_L, 1)
    # 面右颊纸穗
    for k in range(3):
        fx = 64 + 18 + k * 3
        cv.line(fx, hc + 12, fx + sway * 0.4, hc + 22 + k * 4,
                GOLD_D if k != 1 else hx("#B83A3A"), 1)


def _frame_boss(pose):
    cv = Canvas(BFW, BFH)
    _boss(cv, pose)
    cv.outline(OUTLINE, diag=True)
    return cv


# ---------------------------------------------------------------- 帧生成
def _normal_frames(builder):
    idle = [{"bob": b, "sway": s} for b, s in [(0, -1), (-1, 0), (0, 1), (1, 0)]]
    walk = [{"bob": b, "sway": s, "arm_forward": a} for b, s, a in
            [(0, -2, 1), (-1, -1, 0), (0, 2, -1), (1, 1, 0)]]
    attack = [{"arm_forward": -0.6, "lean": -1}, {"arm_forward": 1.0, "lean": 1}]
    hit = [{"bob": -1, "lean": -1}]
    frames = []
    for p in idle + walk + attack + hit:
        frames.append(builder(p))
    return frames


def _boss_frames():
    idle = [{"bob": b, "sway": s} for b, s in [(0, -2), (-1, 0), (0, 2), (1, 0)]]
    walk = [{"bob": b, "sway": s, "arm_forward": a} for b, s, a in
            [(0, -3, 0.5), (-1, -1, 0), (0, 3, -0.5), (1, 1, 0)]]
    windup = [{"windup": 0.5}, {"windup": 1.0}]
    attack = [{"arm_forward": 0.6}, {"arm_forward": 1.0}]
    frames = []
    for p in idle + walk + windup + attack:
        frames.append(_frame_boss(p))
    return frames


def main():
    # —— 普通怪 ——
    normal_specs = [
        ("m1_1", "enemies/m1_1_scarecrow.png", _frame_scarecrow, "田埂假人",
         {"wind": 0}),
        ("m1_2", "enemies/m1_2_lotus.png", _frame_lotus, "糟池藕鬼", {}),
        ("m1_3", "enemies/m1_3_skinchanger.png", _frame_skinchanger, "借皮客", {}),
    ]
    for eid, rel, builder, name, _ in normal_specs:
        frames = _normal_frames(builder)
        atlas_path = os.path.join(ART_DIR, rel)
        pack_atlas(frames, NCOLS, NFW, NFH, atlas_path)
        anchor = [NFW // 2, NFH]
        _add_anim("enemy.%s.idle" % eid, rel, [NFW, NFH], [0, 1, 2, 3], NCOLS, 6, True, anchor, "待机呼吸循环")
        _add_anim("enemy.%s.walk" % eid, rel, [NFW, NFH], [4, 5, 6, 7], NCOLS, 10, True, anchor, "移动循环")
        _add_anim("enemy.%s.attack" % eid, rel, [NFW, NFH], [8, 9], NCOLS, 14, False, anchor, "前摇 + 攻击")
        _add_anim("enemy.%s.hit" % eid, rel, [NFW, NFH], [10], NCOLS, 6, False, anchor, "受击硬直")

    # —— Boss b1 ——
    boss_frames = _boss_frames()
    boss_rel = "bosses/b1_qianmian_jiaren.png"
    pack_atlas(boss_frames, BCOLS, BFW, BFH, os.path.join(ART_DIR, boss_rel))
    anchor = [BFW // 2, BFH]
    _add_anim("boss.b1.idle", boss_rel, [BFW, BFH], [0, 1, 2, 3], BCOLS, 6, True, anchor, "待机呼吸循环")
    _add_anim("boss.b1.walk", boss_rel, [BFW, BFH], [4, 5, 6, 7], BCOLS, 10, True, anchor, "移动循环")
    _add_anim("boss.b1.windup", boss_rel, [BFW, BFH], [8, 9], BCOLS, 10, False, anchor, "招式前摇蓄力")
    _add_anim("boss.b1.attack", boss_rel, [BFW, BFH], [10, 11], BCOLS, 14, False, anchor, "招式攻击")
    # 三阶段复用同一套帧；阶段二/三由绘制侧叠红气场与裂纹特效，不整体缩放。
    for ph in (2, 3):
        for act in ("idle", "walk", "windup", "attack"):
            src = ANIMS["boss.b1.%s" % act]
            ANIMS["boss.b1.phase%d.%s" % (ph, act)] = dict(src)
            ANIMS["boss.b1.phase%d.%s" % (ph, act)]["note"] = \
                "阶段%d复用帧；绘制侧叠阶段气场/裂纹特效（方案 §3.1 不整体缩放）" % ph

    # —— P1 占位备注（统一前缀） ——
    for entry in ANIMS.values():
        note = str(entry.get("note", ""))
        if not note.startswith("P1 占位"):
            entry["note"] = "P1 占位：" + note

    # —— 写 fragment JSON（仅 animations 对象，供五路并行合并） ——
    fragment = {"animations": ANIMS}
    frag_dir = os.path.join(ROOT, "docs", "qa", "hd_pixel", "fragments")
    os.makedirs(frag_dir, exist_ok=True)
    with open(os.path.join(frag_dir, "animations_enemies.json"), "w", encoding="utf-8") as f:
        json.dump(fragment, f, ensure_ascii=False, indent=2)

    # —— 写主清单（本路线只含 enemy.* / boss.* 键；其他路线键由集成人合并） ——
    main_doc = {
        "version": 1,
        "grid": 32,
        "art_base": [960, 540],
        "zoom": 2.0,
        "animations": ANIMS,
    }
    art_dir = os.path.join(ROOT, "data", "art")
    os.makedirs(art_dir, exist_ok=True)
    with open(os.path.join(art_dir, "pixel_animations.json"), "w", encoding="utf-8") as f:
        json.dump(main_doc, f, ensure_ascii=False, indent=2)

    print("生成完成：")
    for eid, rel, _, name, _ in normal_specs:
        print("  %s %s -> %s" % (eid, name, rel))
    print("  b1 千面假人 -> %s" % boss_rel)
    print("  动画条目 %d 条" % len(ANIMS))


if __name__ == "__main__":
    main()
