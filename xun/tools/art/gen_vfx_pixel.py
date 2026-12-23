# -*- coding: utf-8 -*-
"""《醺》待修 VFX 像素图集重绘（尘土 / 雨 / 起手 / 残影）。

只覆盖审查清单 P1-06 中标注不合格的四个 VFX；已合格的 slash / hit_spark /
perfect_block / guard_break / wine_jar_break / leaf / fog 不在本脚本内。

契约与 data/art/pixel_animations.json 保持一致（帧尺寸 / 帧数 / 锚点不变），
脚本只写 PNG，不改动画清单。纯标准库 zlib/struct，固定参数可复现。

产物（相对 assets/art/hd_pixel/）：
  vfx/landing_dust.png   192×64（4 帧 48×48）
  vfx/rain.png            32×32（2 帧 16×16）
  vfx/skill_windup.png    384×96（4 帧 96×96）
  vfx/dodge_afterimage.png 192×96（3 帧 64×96）
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)

from hd_pixel_lib import Canvas, write_png, ART_DIR  # noqa: E402

# 与主角 HD 图集同一套限色板
INK = (20, 20, 20, 255)
MOON = (232, 228, 216, 255)
TEAL = (92, 122, 128, 255)
WINE = (140, 47, 50, 255)
GOLD = (176, 141, 87, 255)
MIST = (154, 163, 163, 255)
ROBE_D = (16, 28, 31, 255)
ROBE_M = (33, 59, 64, 255)

# 尘土暖灰棕（低饱和，不跳出色板）
DUST_D = (86, 74, 58, 255)
DUST_M = (120, 104, 82, 255)
DUST_L = (158, 140, 112, 255)


# ---------------------------------------------------------------- 落地尘土 4×48
def _dust_frame(phase: int) -> Canvas:
    c = Canvas(48, 48)
    cx, cy = 24, 39
    # 接触环（逐帧外扩再回落），贴地平铺
    ring = [11, 16, 13, 9][phase]
    c.ell(cx, cy, ring, 3, DUST_D)
    c.ell(cx, cy - 1, ring - 4, 2, DUST_M)
    # 扬起的颗粒：近层贴地、远层上移
    specks = [
        [(-7, -3), (6, -4), (-2, -8), (8, -2), (-4, -1), (3, -7)],
        [(-9, -9), (8, -11), (-3, -14), (11, -6), (0, -12), (5, -3)],
        [(-8, -13), (7, -15), (11, -9), (-5, -17), (4, -11), (-1, -6)],
        [(-6, -11), (6, -13), (9, -7), (-3, -15), (2, -8)],
    ][phase]
    for i, (dx, dy) in enumerate(specks):
        col = DUST_L if i % 2 == 0 else DUST_M
        c.set(cx + dx, cy + dy, col)
        if phase <= 1:
            c.set(cx + dx, cy + dy + 1, DUST_M)
    # 末帧残留轻雾点
    if phase == 3:
        c.ell(cx, cy - 7, 5, 3, DUST_M, 140)
    return c


def build_landing_dust() -> None:
    atlas = Canvas(192, 64)
    for i in range(4):
        atlas.paste(_dust_frame(i), i * 48, 0)
    atlas.save("vfx/landing_dust.png")


# ---------------------------------------------------------------- 雨 2×16
def _rain_frame(phase: int) -> Canvas:
    c = Canvas(16, 16)
    # 斜向雨丝（向下偏左），两帧错位避免规则阵列
    drops = [(2, 1), (8, 3), (13, 0), (5, 9), (11, 10), (1, 13), (14, 7)]
    for i, (x, y) in enumerate(drops):
        yy = (y + phase * 5) % 16
        xx = (x + phase * 2) % 16
        c.line(xx, yy, xx - 2, yy + 4, MIST, 1)
        c.set(xx, yy, TEAL)
        if i % 3 == 0:
            c.set(xx - 1, yy + 1, MOON)
    return c


def build_rain() -> None:
    atlas = Canvas(32, 32)
    atlas.paste(_rain_frame(0), 0, 0)
    atlas.paste(_rain_frame(1), 16, 0)
    atlas.save("vfx/rain.png")


# ---------------------------------------------------------------- 技能起手 4×96
def _windup_frame(phase: int) -> Canvas:
    import math
    c = Canvas(96, 96)
    cx, cy = 48, 48
    # 汇聚半径：外扩 → 收束 → 核心爆发
    radii = [30, 22, 13, 6]
    r = radii[phase]
    n = 8
    for k in range(n):
        a = math.radians(90 + k * 45) + phase * 0.35
        x = cx + int(round(math.cos(a) * r))
        y = cy - int(round(math.sin(a) * r * 0.8))
        col = WINE if k % 2 == 0 else GOLD
        c.line(cx, cy + 8, x, y, col, 1)
        c.set(x, y, col)
    # 核心：逐帧增亮
    if phase >= 1:
        c.disc(cx, cy, 3, MOON)
    if phase >= 2:
        c.disc(cx, cy, 2, WINE)
    if phase == 3:
        c.disc(cx, cy, 6, WINE)
        c.disc(cx, cy, 3, MOON)
        c.set(cx - 7, cy - 5, GOLD)
        c.set(cx + 7, cy - 5, GOLD)
    return c


def build_skill_windup() -> None:
    atlas = Canvas(384, 96)
    for i in range(4):
        atlas.paste(_windup_frame(i), i * 96, 0)
    atlas.save("vfx/skill_windup.png")


# ---------------------------------------------------------------- 翻滚残影 3×64
def _afterimage_frame(phase: int) -> Canvas:
    c = Canvas(64, 96)
    alpha = [150, 95, 55][phase]
    robe = (*ROBE_M[:3], alpha)
    robe_d = (*ROBE_D[:3], alpha)
    # 头（与袍身分一线，避免糊成一团）
    c.disc(32, 16, 5, robe)
    # 袍身：肩窄腰收，下摆略宽，手臂含在袍侧
    c.poly([(27, 23), (37, 23), (38, 64), (35, 76), (29, 76), (26, 64)], robe)
    c.poly([(29, 27), (35, 27), (33, 74), (31, 74)], robe_d)
    # 保留 1px 深色轮廓（逐级变淡，不做模糊）
    c.outline(INK, diag=False)
    return c


def build_afterimage() -> None:
    atlas = Canvas(192, 96)
    for i in range(3):
        atlas.paste(_afterimage_frame(i), i * 64, 0)
    atlas.save("vfx/dodge_afterimage.png")


def main() -> None:
    build_landing_dust()
    build_rain()
    build_skill_windup()
    build_afterimage()
    print("OK 重绘尘土/雨/起手/残影；目录 %s" % ART_DIR)


if __name__ == "__main__":
    main()
