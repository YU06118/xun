# -*- coding: utf-8 -*-
"""《醺》P1 第一章战斗场 + 核心 VFX 程序化像素图集生成器。

输出：
  assets/art/hd_pixel/tiles/battle/ground.png      32×32 地块 ×4
  assets/art/hd_pixel/props/battle/shrine.png      宗祠立面 128×64
  assets/art/hd_pixel/props/battle/props.png      小道具 32×32 ×16
  assets/art/hd_pixel/vfx/*.png                    逐帧像素特效
  data/art/pixel_animations.json                   动画清单（本路线 battlescene.* / vfx.*）
  docs/qa/hd_pixel/fragments/animations_battlefx.json  动画片段（仅 animations 对象）

规范：RGBA 透明底；宽高 32 整数倍；1px 自身深色轮廓；材质四阶明暗；
无抗锯齿/平滑渐变/模糊投影/发光羽化。重复运行结果一致（固定种子）。
"""
import json
import os
import random

from hd_png import (Canvas, save_png, INK, TEAL, MOON, WINE, GOLD, MIST, BAMBOO, LAMP,
                    STONE, ROOF, WINE_R, GOLD_R, TEAL_R, with_alpha)

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
ART_ROOT = os.path.join(ROOT, "assets", "art", "hd_pixel")
DATA_JSON = os.path.join(ROOT, "data", "art", "pixel_animations.json")
FRAG_JSON = os.path.join(ROOT, "docs", "qa", "hd_pixel", "fragments", "animations_battlefx.json")

rng = random.Random(20261222)

ANIMS: dict = {}


def _add(anim_id: str, atlas: str, cell: list, frames: list, fps: int, loop: bool,
         anchor: list, note: str = "") -> None:
    fs = [cell[0], cell[1]] if len(cell) == 2 else [cell[2], cell[3]]
    entry = {
        "atlas": "res://assets/art/hd_pixel/" + atlas,
        "frame_size": fs,
        "frames": frames,
        "fps": fps,
        "loop": loop,
        "anchor": anchor,
    }
    if note:
        entry["note"] = note
    ANIMS[anim_id] = entry


# ---------------------------------------------------------------- 地块 32×32

def _tile_stone(r: random.Random) -> Canvas:
    c = Canvas(32, 32)
    c.rect(0, 0, 32, 32, STONE[1])
    # 2×2 石板接缝（自身深色，不纯黑）
    c.vline(15, 0, 31, STONE[0])
    c.hline(0, 31, 15, STONE[0])
    for _ in range(14):
        x, y = r.randrange(32), r.randrange(32)
        c.set(x, y, STONE[2])
    for _ in range(5):
        x, y = r.randrange(32), r.randrange(32)
        c.set(x, y, STONE[3])
    return c


def _tile_moss(r: random.Random) -> Canvas:
    c = Canvas(32, 32)
    c.rect(0, 0, 32, 32, TEAL_R[1])
    for _ in range(10):
        x, y = r.randrange(28), r.randrange(28)
        c.rect(x, y, r.randrange(2, 5), r.randrange(2, 4), BAMBOO)
    for _ in range(8):
        x, y = r.randrange(32), r.randrange(32)
        c.set(x, y, MIST)
    c.vline(15, 0, 31, TEAL_R[0])
    c.hline(0, 31, 15, TEAL_R[0])
    return c


def _tile_wet(r: random.Random) -> Canvas:
    c = Canvas(32, 32)
    c.rect(0, 0, 32, 32, (43, 52, 56, 255))
    for _ in range(6):
        y = r.randrange(32)
        x = r.randrange(20)
        c.hline(x, x + r.randrange(6, 12), y, TEAL_R[2])
    for _ in range(4):
        x, y = r.randrange(32), r.randrange(32)
        c.set(x, y, MOON)
    return c


def _tile_cracked(r: random.Random) -> Canvas:
    c = Canvas(32, 32)
    c.rect(0, 0, 32, 32, STONE[1])
    c.line(4, 6, 14, 15, STONE[0])
    c.line(14, 15, 10, 26, STONE[0])
    c.line(14, 15, 25, 20, STONE[0])
    for _ in range(8):
        x, y = r.randrange(32), r.randrange(32)
        c.set(x, y, STONE[0])
    return c


def build_ground() -> None:
    tiles = [_tile_stone(rng), _tile_moss(rng), _tile_wet(rng), _tile_cracked(rng)]
    atlas = Canvas(128, 32)
    for i, t in enumerate(tiles):
        atlas.paste(t, i * 32, 0)
    atlas.save("tiles/battle/ground.png", ART_ROOT)
    for i in range(4):
        _add("battlescene.ground_%d" % i, "tiles/battle/ground.png",
             [i * 32, 0, 32, 32], [[i * 32, 0, 32, 32]], 1, True, [16, 16])


# ---------------------------------------------------------------- 小道具 32×32

def _prop_lantern() -> Canvas:
    c = Canvas(32, 32)
    c.vline(16, 2, 5, GOLD_R[1])  # 挂钩
    c.rect(10, 6, 12, 3, GOLD_R[1])   # 上框
    c.rect(10, 19, 12, 3, GOLD_R[1])  # 下框
    c.rect(12, 9, 8, 10, WINE_R[1])   # 灯身
    c.rect(14, 11, 4, 6, LAMP)        # 灯芯暖光
    c.vline(16, 9, 18, WINE_R[0])
    c.rect(14, 22, 4, 5, WINE_R[0])   # 流苏
    return c


def _prop_jar() -> Canvas:
    c = Canvas(32, 32)
    c.ellipse_fill(16, 20, 9, 10, WINE_R[1])  # 腹
    c.rect(12, 10, 8, 5, WINE_R[0])           # 肩口
    c.rect(13, 7, 6, 3, GOLD_R[1])            # 坛沿
    c.rect(15, 4, 2, 3, ROOF[1])              # 塞
    c.rect(13, 16, 3, 8, WINE_R[2])           # 高光
    c.rect(20, 18, 3, 6, WINE_R[0])
    return c


def _prop_puddle() -> Canvas:
    c = Canvas(32, 32)
    c.ellipse_fill(16, 17, 12, 7, with_alpha(TEAL_R[0], 190))
    c.ellipse_fill(13, 15, 6, 3, with_alpha(MIST, 150))
    c.hline(10, 18, 14, MOON)
    return c


def _prop_tablet() -> Canvas:
    c = Canvas(32, 32)
    c.rect(11, 6, 10, 20, STONE[2])
    c.rect(10, 24, 12, 3, STONE[0])
    c.vline(16, 9, 22, STONE[0])
    c.line(13, 12, 19, 12, STONE[0])
    c.line(13, 16, 19, 16, STONE[0])
    c.rect(12, 7, 3, 3, STONE[3])
    return c


def _prop_tree() -> Canvas:
    c = Canvas(32, 32)
    c.vline(15, 14, 29, ROOF[1])
    c.line(15, 18, 8, 10, ROOF[0])
    c.line(15, 16, 23, 8, ROOF[0])
    c.line(8, 10, 5, 5, ROOF[0])
    c.line(23, 8, 26, 4, ROOF[0])
    c.line(15, 22, 10, 26, ROOF[0])
    c.set(6, 6, WINE_R[2])
    c.set(25, 5, WINE_R[1])
    return c


def _prop_basket() -> Canvas:
    c = Canvas(32, 32)
    c.rect(9, 13, 14, 12, GOLD_R[1])
    c.hline(9, 22, 16, GOLD_R[0])
    c.hline(9, 22, 19, GOLD_R[0])
    c.vline(13, 13, 24, GOLD_R[0])
    c.vline(18, 13, 24, GOLD_R[0])
    c.arc(16, 13, 6, 3.14, 6.28, 1, GOLD_R[2])
    return c


def _prop_broken_jar() -> Canvas:
    c = Canvas(32, 32)
    c.ellipse_fill(12, 21, 6, 6, WINE_R[0])
    c.rect(18, 18, 6, 7, WINE_R[1])
    c.rect(8, 15, 5, 4, WINE_R[2])
    c.set(20, 16, GOLD_R[1])
    c.line(10, 18, 14, 24, INK)
    return c


def _prop_stone() -> Canvas:
    c = Canvas(32, 32)
    c.ellipse_fill(16, 18, 11, 6, STONE[2])
    c.ellipse_fill(13, 16, 5, 3, STONE[3])
    return c


def _prop_leaves(r: random.Random) -> Canvas:
    c = Canvas(32, 32)
    palette = [WINE_R[1], WINE_R[2], GOLD_R[1], GOLD_R[2], ROOF[2]]
    for _ in range(16):
        x, y = r.randrange(32), r.randrange(32)
        c.set(x, y, r.choice(palette))
    return c


def _prop_grass() -> Canvas:
    c = Canvas(32, 32)
    for x in (8, 12, 16, 20, 24):
        c.line(x, 27, x + (x % 3) - 1, 18, BAMBOO)
    return c


def _prop_well() -> Canvas:
    c = Canvas(32, 32)
    c.ring(16, 17, 10, 3, STONE[2])
    c.ellipse_fill(16, 17, 7, 5, (20, 22, 24, 255))
    return c


def _prop_crate() -> Canvas:
    c = Canvas(32, 32)
    c.rect(9, 10, 14, 14, ROOF[1])
    c.hline(9, 22, 15, ROOF[0])
    c.vline(15, 10, 23, ROOF[0])
    c.line(10, 11, 22, 22, ROOF[2])
    return c


def _prop_rope() -> Canvas:
    c = Canvas(32, 32)
    c.ring(16, 17, 7, 2, GOLD_R[2])
    c.ring(16, 17, 4, 1, GOLD_R[1])
    return c


def _prop_banner() -> Canvas:
    c = Canvas(32, 32)
    c.rect(11, 6, 10, 18, WINE_R[1])
    c.vline(15, 6, 23, WINE_R[0])
    c.vline(18, 6, 23, WINE_R[2])
    c.rect(13, 25, 6, 3, WINE_R[0])
    return c


def _prop_skull() -> Canvas:
    c = Canvas(32, 32)
    c.ellipse_fill(16, 16, 8, 9, STONE[2])
    c.rect(13, 20, 6, 4, STONE[1])
    c.disc(13, 15, 2, INK)
    c.disc(19, 15, 2, INK)
    return c


def _prop_bowl() -> Canvas:
    c = Canvas(32, 32)
    c.ellipse_fill(16, 19, 9, 5, ROOF[2])
    c.rect(10, 15, 12, 3, ROOF[1])
    c.ellipse_fill(16, 16, 6, 2, LAMP)
    return c


def build_props() -> None:
    cells = [
        ("prop_lantern", _prop_lantern()),
        ("prop_jar", _prop_jar()),
        ("prop_puddle", _prop_puddle()),
        ("prop_tablet", _prop_tablet()),
        ("prop_tree", _prop_tree()),
        ("prop_basket", _prop_basket()),
        ("prop_broken_jar", _prop_broken_jar()),
        ("prop_stone", _prop_stone()),
        ("prop_leaves", _prop_leaves(rng)),
        ("prop_grass", _prop_grass()),
        ("prop_well", _prop_well()),
        ("prop_crate", _prop_crate()),
        ("prop_rope", _prop_rope()),
        ("prop_banner", _prop_banner()),
        ("prop_skull", _prop_skull()),
        ("prop_bowl", _prop_bowl()),
    ]
    atlas = Canvas(256, 64)
    for i, (name, cell) in enumerate(cells):
        ox, oy = (i % 8) * 32, (i // 8) * 32
        atlas.paste(cell, ox, oy)
        _add("battlescene." + name, "props/battle/props.png",
             [ox, oy, 32, 32], [[ox, oy, 32, 32]], 1, True, [16, 16])
    atlas.save("props/battle/props.png", ART_ROOT)


# ---------------------------------------------------------------- 宗祠立面 128×64

def build_shrine() -> None:
    c = Canvas(128, 64)
    # 侧墙
    c.rect(8, 26, 16, 32, ROOF[1])
    c.rect(104, 26, 16, 32, ROOF[1])
    # 主墙（木骨泥墙）
    c.rect(24, 32, 80, 26, ROOF[0])
    c.rect(28, 36, 16, 18, STONE[1])
    c.rect(84, 36, 16, 18, STONE[1])
    # 瓦屋顶
    c.rect(12, 18, 104, 10, ROOF[2])
    c.rect(8, 26, 112, 4, ROOF[1])
    for x in range(14, 116, 8):
        c.vline(x, 19, 25, ROOF[1])
    c.hline(6, 122, 17, ROOF[0])
    # 大门
    c.rect(54, 38, 20, 20, INK)
    c.rect(56, 40, 16, 16, ROOF[1])
    c.disc(60, 48, 2, GOLD_R[1])
    c.disc(68, 48, 2, GOLD_R[1])
    # 门匾
    c.rect(48, 28, 32, 8, ROOF[2])
    for x in (54, 60, 66):
        c.rect(x, 30, 3, 4, MOON)
    # 两侧灯笼
    for lx in (22, 100):
        c.rect(lx - 4, 34, 8, 3, GOLD_R[1])
        c.rect(lx - 3, 37, 6, 8, WINE_R[1])
        c.rect(lx - 1, 39, 2, 4, LAMP)
    c.save("props/battle/shrine.png", ART_ROOT)
    _add("battlescene.shrine", "props/battle/shrine.png",
         [0, 0, 128, 64], [[0, 0, 128, 64]], 1, True, [64, 32],
         "陈氏宗祠立面（P1 占位）")


# ---------------------------------------------------------------- VFX 图集

def _slash_frame(w: int, h: int, phase: int) -> Canvas:
    """挥砍弧光：phase 0 起手 / 1 展开 / 2 峰值 / 3 余韵。朝向默认向右，GDScript 按朝向翻转。"""
    import math
    c = Canvas(w, h)
    cx, cy = w // 2, h // 2
    sweep = [0.4, 0.75, 1.0, 0.6][phase]
    a0, a1 = math.radians(-62), math.radians(28)
    a1 = a0 + (a1 - a0) * sweep
    if phase == 3:
        c.arc(cx, cy, 36, a0, a1, 1, with_alpha(WINE_R[0], 150))
        return c
    c.arc(cx, cy, 36, a0, a1, 2, WINE_R[1])
    c.arc(cx, cy, 32, a0 + 0.1, a1 - 0.1, 1, MOON)
    if phase >= 1:
        #  leading tip 月白亮点
        tx, ty = int(round(math.cos(a1) * 36)), int(round(math.sin(a1) * 36))
        c.disc(cx + tx, cy + ty, 2, MOON)
    if phase == 2:
        c.arc(cx, cy, 28, a0 + 0.2, a1 - 0.2, 1, GOLD_R[2])
    return c


def build_slash() -> None:
    frames, cells = [], []
    for i in range(4):
        f = _slash_frame(96, 96, i)
        frames.append([i * 96, 0, 96, 96])
        cells.append(f)
    atlas = Canvas(384, 96)
    for i, f in enumerate(cells):
        atlas.paste(f, i * 96, 0)
    atlas.save("vfx/slash.png", ART_ROOT)
    _add("vfx.slash", "vfx/slash.png", [96, 96], frames, 10, False, [48, 48],
         "普攻挥砍；三档方向共用，按朝向水平翻转")


def _spark_frame(w: int, h: int, phase: int) -> Canvas:
    import math
    c = Canvas(w, h)
    cx, cy = w // 2, h // 2
    rays = 4
    length = [6, 15, 12, 5][phase]
    for k in range(rays):
        a = math.radians(45 + k * 90)
        x = cx + int(round(math.cos(a) * length))
        y = cy + int(round(math.sin(a) * length))
        c.line(cx, cy, x, y, WINE_R[2] if phase == 2 else MOON, 1)
    if phase <= 2:
        c.disc(cx, cy, 3, MOON)
    if phase == 1:
        c.disc(cx, cy, 1, GOLD_R[2])
    return c


def build_hit_spark() -> None:
    frames, cells = [], []
    for i in range(4):
        f = _spark_frame(48, 48, i)
        frames.append([i * 48, 0, 48, 48])
        cells.append(f)
    atlas = Canvas(192, 64)
    for i, f in enumerate(cells):
        atlas.paste(f, i * 48, 0)
    atlas.save("vfx/hit_spark.png", ART_ROOT)
    _add("vfx.hit_spark", "vfx/hit_spark.png", [48, 48], frames, 12, False, [24, 24],
         "命中火星：月白 + 酒红")


def _block_frame(w: int, h: int, phase: int) -> Canvas:
    c = Canvas(w, h)
    cx, cy = w // 2, h // 2
    r = [12, 17, 19][phase]
    c.ring(cx, cy, r, 2, GOLD_R[1])
    if phase >= 1:
        c.ring(cx - 3, cy - 2, r - 4, 1, MOON)
    if phase == 2:
        c.disc(cx, cy, 3, GOLD_R[2])
        for a in (0.8, 2.4, 4.0, 5.6):
            import math
            c.set(cx + int(round(math.cos(a) * (r + 3))), cy + int(round(math.sin(a) * (r + 3))), MOON)
    return c


def build_perfect_block() -> None:
    frames, cells = [], []
    for i in range(3):
        f = _block_frame(64, 64, i)
        frames.append([i * 64, 0, 64, 64])
        cells.append(f)
    atlas = Canvas(192, 64)
    for i, f in enumerate(cells):
        atlas.paste(f, i * 64, 0)
    atlas.save("vfx/perfect_block.png", ART_ROOT)
    _add("vfx.perfect_block", "vfx/perfect_block.png", [64, 64], frames, 8, False, [32, 32],
         "完美格挡：鎏金 + 月白")


def _guard_frame(w: int, h: int, phase: int) -> Canvas:
    c = Canvas(w, h)
    cx = w // 2
    # 盾体碎裂下落：phase 0 完好 / 1 裂纹 / 2 裂开 / 3 碎块下坠 / 4 余片
    if phase == 0:
        c.ellipse_fill(cx, 26, 18, 16, GOLD_R[1])
        c.ellipse_fill(cx - 5, 22, 7, 6, GOLD_R[2])
    elif phase == 1:
        c.ellipse_fill(cx, 26, 18, 16, GOLD_R[1])
        c.line(cx - 8, 16, cx + 2, 28, INK)
        c.line(cx + 2, 28, cx + 10, 20, INK)
        c.line(cx, 22, cx - 2, 36, INK)
    elif phase == 2:
        c.rect(cx - 17, 14, 10, 14, GOLD_R[1])
        c.rect(cx - 4, 12, 9, 16, GOLD_R[2])
        c.rect(cx + 6, 16, 10, 13, GOLD_R[1])
        c.rect(cx - 12, 20, 3, 5, MOON)
    elif phase == 3:
        c.rect(cx - 16, 34, 8, 10, GOLD_R[1])
        c.rect(cx - 3, 38, 7, 9, GOLD_R[2])
        c.rect(cx + 8, 32, 8, 9, GOLD_R[1])
        c.set(cx - 10, 50, MOON)
        c.set(cx + 4, 54, MOON)
        c.set(cx + 14, 48, GOLD_R[2])
    else:
        c.set(cx - 8, 56, with_alpha(GOLD_R[1], 160))
        c.set(cx + 6, 60, with_alpha(GOLD_R[2], 140))
        c.set(cx + 14, 52, with_alpha(MOON, 120))
    return c


def build_guard_break() -> None:
    frames, cells = [], []
    for i in range(5):
        f = _guard_frame(64, 96, i)
        frames.append([i * 64, 0, 64, 96])
        cells.append(f)
    atlas = Canvas(320, 96)
    for i, f in enumerate(cells):
        atlas.paste(f, i * 64, 0)
    atlas.save("vfx/guard_break.png", ART_ROOT)
    _add("vfx.guard_break", "vfx/guard_break.png", [64, 96], frames, 8, False, [32, 48],
         "格挡破防：盾片碎裂下落")


def _afterimage_frame(w: int, h: int, phase: int) -> Canvas:
    c = Canvas(w, h)
    cx = w // 2
    alpha = [150, 95, 55][phase]
    robe = with_alpha((44, 54, 57, 255), alpha)
    robe_d = with_alpha((28, 37, 40, 255), alpha)
    # 背影剪影：头 + 袍身梯形
    c.disc(cx, 18, 7, robe)
    c.rect(cx - 9, 26, 18, 30, robe)
    c.rect(cx - 5, 30, 10, 24, robe_d)
    c.rect(cx - 11, 26, 4, 18, robe_d)
    c.rect(cx + 7, 26, 4, 18, robe_d)
    return c


def build_afterimage() -> None:
    frames, cells = [], []
    for i in range(3):
        f = _afterimage_frame(64, 96, i)
        frames.append([i * 64, 0, 64, 96])
        cells.append(f)
    atlas = Canvas(192, 96)
    for i, f in enumerate(cells):
        atlas.paste(f, i * 64, 0)
    atlas.save("vfx/dodge_afterimage.png", ART_ROOT)
    _add("vfx.dodge_afterimage", "vfx/dodge_afterimage.png", [64, 96], frames, 10, True, [32, 48],
         "翻滚残影：逐级降透明，不模糊")


def _windup_frame(w: int, h: int, phase: int) -> Canvas:
    import math
    c = Canvas(w, h)
    cx, cy = w // 2, h // 2
    rise = [0.25, 0.55, 0.85, 1.0][phase]
    for k in range(5):
        a = math.radians(90 + k * 72)
        r = 30 - int(16 * rise)
        x = cx + int(round(math.cos(a) * r))
        y = cy - int(round(math.sin(a) * r * 0.7))
        col = WINE_R[1] if k % 2 == 0 else GOLD_R[1]
        c.line(cx, cy + 10, x, y, col, 1)
    if phase >= 2:
        c.disc(cx, cy - 12, 3, MOON)
    if phase == 3:
        c.disc(cx, cy - 12, 1, GOLD_R[2])
        c.set(cx - 8, cy - 6, MOON)
        c.set(cx + 8, cy - 6, MOON)
    return c


def build_skill_windup() -> None:
    frames, cells = [], []
    for i in range(4):
        f = _windup_frame(96, 96, i)
        frames.append([i * 96, 0, 96, 96])
        cells.append(f)
    atlas = Canvas(384, 96)
    for i, f in enumerate(cells):
        atlas.paste(f, i * 96, 0)
    atlas.save("vfx/skill_windup.png", ART_ROOT)
    _add("vfx.skill_windup", "vfx/skill_windup.png", [96, 96], frames, 8, False, [48, 48],
         "技能起手：气血向上汇聚")


def _jar_frame(w: int, h: int, phase: int) -> Canvas:
    c = Canvas(w, h)
    cx, cy = w // 2, h // 2
    if phase == 0:
        c.ellipse_fill(cx, cy + 2, 10, 11, WINE_R[1])
        c.rect(cx - 4, cy - 9, 8, 5, WINE_R[0])
        c.rect(cx - 3, cy - 12, 6, 3, GOLD_R[1])
        c.rect(cx - 7, cy - 2, 3, 8, WINE_R[2])
    elif phase == 1:
        c.ellipse_fill(cx, cy + 2, 10, 11, WINE_R[1])
        c.line(cx - 6, cy - 6, cx + 2, cy + 4, INK)
        c.line(cx + 2, cy + 4, cx + 8, cy - 2, INK)
    elif phase == 2:
        c.rect(cx - 11, cy - 4, 7, 10, WINE_R[0])
        c.rect(cx - 2, cy - 7, 7, 11, WINE_R[1])
        c.rect(cx + 6, cy - 2, 7, 9, WINE_R[2])
        c.set(cx - 6, cy - 9, GOLD_R[1])
    elif phase == 3:
        for dx, dy, col in [(-12, -6, WINE_R[0]), (-4, -10, WINE_R[1]), (6, -8, WINE_R[2]),
                            (12, -3, WINE_R[0]), (-8, 6, WINE_R[1]), (8, 6, WINE_R[2])]:
            c.rect(cx + dx, cy + dy, 4, 4, col)
        for dx, dy in [(-14, 2), (14, 2), (0, -14)]:
            c.disc(cx + dx, cy + dy, 2, MOON)
    elif phase == 4:
        for dx, dy, col in [(-10, 8, WINE_R[0]), (2, 10, WINE_R[1]), (11, 7, WINE_R[2])]:
            c.rect(cx + dx, cy + dy, 4, 3, col)
        c.set(cx - 6, cy - 2, MOON)
    else:
        c.rect(cx - 10, cy + 10, 5, 3, WINE_R[0])
        c.rect(cx + 4, cy + 12, 5, 3, WINE_R[1])
        c.set(cx + 11, cy + 9, WINE_R[2])
    return c


def build_wine_jar_break() -> None:
    frames, cells = [], []
    for i in range(6):
        f = _jar_frame(64, 64, i)
        frames.append([i * 64, 0, 64, 64])
        cells.append(f)
    atlas = Canvas(384, 64)
    for i, f in enumerate(cells):
        atlas.paste(f, i * 64, 0)
    atlas.save("vfx/wine_jar_break.png", ART_ROOT)
    _add("vfx.wine_jar_break", "vfx/wine_jar_break.png", [64, 64], frames, 10, False, [32, 32],
         "酒坛碎裂：坛片 + 酒液溅落")


def build_rain() -> None:
    cells = []
    for i in range(2):
        c = Canvas(16, 16)
        for k in range(5):
            x = (k * 7 + i * 3) % 16
            y = (k * 5 + i * 4) % 16
            c.line(x, y, x - 2, y + 4, TEAL_R[2], 1)
        cells.append(c)
    atlas = Canvas(32, 32)
    atlas.paste(cells[0], 0, 0)
    atlas.paste(cells[1], 16, 0)
    atlas.save("vfx/rain.png", ART_ROOT)
    _add("vfx.rain", "vfx/rain.png", [16, 16], [[0, 0, 16, 16], [16, 0, 16, 16]], 8, True, [8, 8])


def build_fog() -> None:
    cells = []
    for i in range(3):
        c = Canvas(32, 32)
        for dx, dy, r in [(8 + i * 3, 14, 6), (18 - i * 2, 18, 5), (12, 22, 4)]:
            c.disc(dx, dy, r, with_alpha(MIST, 58))
        cells.append(c)
    atlas = Canvas(96, 32)
    for i, f in enumerate(cells):
        atlas.paste(f, i * 32, 0)
    atlas.save("vfx/fog.png", ART_ROOT)
    _add("vfx.fog", "vfx/fog.png", [32, 32], [[0, 0, 32, 32], [32, 0, 32, 32], [64, 0, 32, 32]],
         2, True, [16, 16])


def build_leaf() -> None:
    cells = []
    palette = [WINE_R[1], WINE_R[2], GOLD_R[1], GOLD_R[2]]
    for i in range(4):
        c = Canvas(16, 16)
        col = palette[i]
        c.disc(8, 8, 4, col)
        c.set(8, 5, col)
        c.line(8, 9, 8, 13, ROOF[1])
        if i % 2 == 0:
            c.set(11, 9, col)
        else:
            c.set(5, 9, col)
        cells.append(c)
    atlas = Canvas(32, 32)
    atlas.paste(cells[0], 0, 0)
    atlas.paste(cells[1], 16, 0)
    atlas.paste(cells[2], 0, 16)
    atlas.paste(cells[3], 16, 16)
    atlas.save("vfx/leaf.png", ART_ROOT)
    _add("vfx.leaf", "vfx/leaf.png", [16, 16],
         [[0, 0, 16, 16], [16, 0, 16, 16], [0, 16, 16, 16], [16, 16, 16, 16]],
         6, True, [8, 8])


def main() -> None:
    build_ground()
    build_props()
    build_shrine()
    build_slash()
    build_hit_spark()
    build_perfect_block()
    build_guard_break()
    build_afterimage()
    build_skill_windup()
    build_wine_jar_break()
    build_rain()
    build_fog()
    build_leaf()

    full = {"version": 1, "grid": 32, "art_base": [960, 540], "zoom": 2.0, "animations": ANIMS}
    os.makedirs(os.path.dirname(DATA_JSON), exist_ok=True)
    with open(DATA_JSON, "w", encoding="utf-8") as f:
        json.dump(full, f, ensure_ascii=False, indent=2)
    os.makedirs(os.path.dirname(FRAG_JSON), exist_ok=True)
    with open(FRAG_JSON, "w", encoding="utf-8") as f:
        json.dump({"animations": ANIMS}, f, ensure_ascii=False, indent=2)
    print("生成图集 %d 个动画条目；输出目录 %s" % (len(ANIMS), ART_ROOT))


if __name__ == "__main__":
    main()
