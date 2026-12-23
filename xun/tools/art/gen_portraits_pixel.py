# -*- coding: utf-8 -*-
"""《醺》主角 HD 像素头像生成器（8 情绪变体，64×64 硬边像素）。

替代旧平滑手绘头像：限色板、1px 墨黑轮廓、与主角 HD 图集同一套造型。
纯标准库 zlib/struct 写 PNG，固定参数，重复运行结果一致。

产物：assets/art/hd_pixel/ui/hero_portrait_{calm,smile,surprised,angry,drunk,confused,sad,resolute}.png
头像为直接贴图路径引用（不在 pixel_animations.json 动画清单内）。
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)

from hd_pixel_lib import Canvas, write_png, ART_DIR  # noqa: E402

# ---------------------------------------------------------------- 色板（与 gen_hero_hd_pixel.py 对齐）
OUTLINE = (20, 20, 20, 255)
HAIR = (13, 15, 16, 255)
HAIR_M = (59, 67, 70, 255)
SKIN = (200, 154, 124, 255)
SKIN_D = (138, 101, 82, 255)
SKIN_L = (218, 178, 148, 255)
ROBE_D = (16, 28, 31, 255)
ROBE_M = (33, 59, 64, 255)
ROBE_L = (58, 96, 105, 255)
MOON = (232, 228, 216, 255)
WINE = (140, 47, 50, 255)
GOLD = (176, 141, 87, 255)
CHEEK = (176, 96, 86, 255)

W, H = 64, 64

# 表情参数：眉形/眼形/嘴形
# brow: ("line", y, x0, x1) 或 ("v", ...) 等；eye: 姿态串；mouth: 姿态串
EMOTIONS = {
    "calm":     {"brow": "line", "brow_y": 22, "eye": "half",   "mouth": "line",  "blush": False},
    "smile":    {"brow": "line", "brow_y": 21, "eye": "soft",  "mouth": "smile",  "blush": False},
    "surprised":{"brow": "arch", "brow_y": 20, "eye": "round",  "mouth": "open",   "blush": False},
    "angry":    {"brow": "v",    "brow_y": 22, "eye": "narrow", "mouth": "tight",  "blush": False},
    "drunk":    {"brow": "droop", "brow_y": 23, "eye": "drowsy","mouth": "slack",  "blush": True},
    "confused": {"brow": "asym",  "brow_y": 22, "eye": "half",  "mouth": "wave",   "blush": False},
    "sad":      {"brow": "inner", "brow_y": 22, "eye": "down",  "mouth": "frown",  "blush": False},
    "resolute": {"brow": "firm",  "brow_y": 22, "eye": "steady", "mouth": "pressed","blush": False},
}


def _draw_brows(cv: Canvas, spec: dict) -> None:
    y = spec["brow_y"]
    b = spec["brow"]
    if b == "line":
        cv.line(23, y, 29, y, HAIR, 2)
        cv.line(35, y, 41, y, HAIR, 2)
    elif b == "arch":
        cv.line(22, y + 1, 28, y, HAIR, 2)
        cv.line(36, y, 42, y + 1, HAIR, 2)
    elif b == "v":
        cv.line(22, y - 1, 29, y + 3, HAIR, 2)
        cv.line(42, y - 1, 35, y + 3, HAIR, 2)
    elif b == "droop":
        cv.line(23, y + 2, 29, y, HAIR, 2)
        cv.line(35, y, 41, y + 2, HAIR, 2)
    elif b == "asym":
        cv.line(23, y - 1, 29, y, HAIR, 2)
        cv.line(35, y + 1, 41, y + 2, HAIR, 2)
    elif b == "inner":
        cv.line(24, y, 29, y + 3, HAIR, 2)
        cv.line(40, y, 35, y + 3, HAIR, 2)
    elif b == "firm":
        cv.line(22, y, 30, y, HAIR, 2)
        cv.line(34, y, 42, y, HAIR, 2)


def _draw_eyes(cv: Canvas, spec: dict) -> None:
    eye = spec["eye"]
    for sx in (-1, 1):
        ex = 32 + sx * 7
        if eye == "half":
            cv.rect(ex - 4, 27, ex + 3, 30, OUTLINE)
            cv.set(ex - 1, 28, SKIN_L)
        elif eye == "soft":
            cv.rect(ex - 4, 27, ex + 3, 30, OUTLINE)
            cv.set(ex - 1, 28, MOON)
        elif eye == "round":
            cv.ellipse(ex, 28, 4, 4, OUTLINE)
            cv.ellipse(ex, 28, 2, 2, MOON)
            cv.set(ex, 28, OUTLINE)
        elif eye == "narrow":
            cv.line(ex - 4, 29, ex + 3, 28, OUTLINE, 2)
        elif eye == "drowsy":
            cv.line(ex - 4, 28, ex + 3, 28, OUTLINE, 2)
            cv.rect(ex - 3, 29, ex + 2, 30, OUTLINE)
        elif eye == "down":
            cv.rect(ex - 4, 29, ex + 3, 30, OUTLINE)
        elif eye == "steady":
            cv.rect(ex - 4, 27, ex + 3, 30, OUTLINE)
            cv.set(ex, 29, MOON)
            cv.set(ex, 29, OUTLINE)


def _draw_mouth(cv: Canvas, spec: dict) -> None:
    m = spec["mouth"]
    if m == "line":
        cv.line(28, 38, 36, 38, OUTLINE, 2)
    elif m == "smile":
        cv.line(27, 38, 32, 40, OUTLINE, 2)
        cv.line(32, 40, 37, 38, OUTLINE, 2)
    elif m == "open":
        cv.ellipse(32, 39, 3, 3, OUTLINE)
        cv.ellipse(32, 39, 1, 1, SKIN_D)
    elif m == "tight":
        cv.line(27, 38, 37, 38, OUTLINE, 2)
        cv.line(32, 38, 32, 39, OUTLINE)
    elif m == "slack":
        cv.ellipse(32, 39, 3, 2, OUTLINE)
    elif m == "wave":
        cv.line(27, 39, 32, 38, OUTLINE)
        cv.line(32, 38, 37, 39, OUTLINE)
    elif m == "frown":
        cv.line(28, 39, 32, 37, OUTLINE, 2)
        cv.line(32, 37, 36, 39, OUTLINE, 2)
    elif m == "pressed":
        cv.line(27, 38, 37, 38, OUTLINE, 2)


def draw_portrait(emotion: str) -> Canvas:
    spec = EMOTIONS[emotion]
    cv = Canvas(W, H)

    # 后发（藏在脸后）
    cv.ellipse(32, 26, 17, 19, HAIR)
    # 发髻
    cv.ellipse(32, 7, 7, 6, HAIR)
    cv.rect(29, 6, 35, 9, HAIR_M)
    # 束发红带
    cv.rect(27, 9, 37, 12, WINE)

    # 颈
    cv.rect(29, 42, 35, 46, SKIN)
    # 袍身肩部
    cv.poly([(14, 63), (20, 46), (44, 46), (50, 63)], ROBE_M)
    cv.poly([(20, 46), (32, 46), (30, 63), (14, 63)], ROBE_D)
    cv.poly([(44, 46), (32, 46), (34, 63), (50, 63)], ROBE_L)
    # 月白交领 V
    cv.poly([(27, 44), (32, 51), (37, 44)], MOON)
    cv.line(32, 44, 32, 51, ROBE_D)

    # 脸（大头胸像）
    cv.ellipse(32, 28, 15, 17, SKIN)
    # 受光左侧 / 暗部右侧
    cv.ellipse(29, 26, 8, 13, SKIN_L)
    cv.ellipse(37, 28, 7, 13, SKIN_D)
    # 额前刘海
    cv.poly([(18, 23), (23, 15), (32, 13), (41, 15), (46, 23), (39, 21), (32, 23), (25, 21)], HAIR)
    # 鬓发
    cv.line(19, 25, 18, 36, HAIR)
    cv.line(45, 25, 46, 36, HAIR)

    _draw_brows(cv, spec)
    _draw_eyes(cv, spec)
    _draw_mouth(cv, spec)

    if spec["blush"]:
        cv.set(24, 33, CHEEK)
        cv.set(25, 34, CHEEK)
        cv.set(39, 33, CHEEK)
        cv.set(38, 34, CHEEK)

    # 1px 墨黑外轮廓（含对角）
    cv.outline(OUTLINE, diag=True)
    return cv


def main() -> None:
    out_dir = os.path.join(ART_DIR, "ui")
    os.makedirs(out_dir, exist_ok=True)
    for emo in EMOTIONS:
        cv = draw_portrait(emo)
        path = os.path.join(out_dir, "hero_portrait_%s.png" % emo)
        write_png(path, W, H, cv.rows())
        print("OK", os.path.relpath(path, ROOT))


if __name__ == "__main__":
    main()
