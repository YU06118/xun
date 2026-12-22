# -*- coding: utf-8 -*-
"""场景物件贴图（透明底 PNG，带 1px 墨线描边与体积光）。

锚点约定（与 world 代理对接）：
- house_hall.png 416×240：脚点 foot 对齐 (208, 224)
- house_a..d.png 256×192：脚点对齐 (128, 176)
- shrine.png 160×128：脚点对齐 (80, 112)
- well.png 144×144：井心对齐 (72, 104)
- tree_huai.png 352×352：脚点对齐 (176, 304)
- pool_edge.png 400×300：中心对齐 (200, 150)
- scarecrow.png 64×96：脚点对齐 (32, 88)
- note_scroll.png 48×48：中心
- lantern.png 48×64：顶心 (24, 6)
- jar_wine.png 80×96、basket.png 72×64、stump.png 128×96：脚点居中
运行：python tools/art/gen_props.py
"""
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from artlib import (BAMBOO, GOLD, INK, LAMP, MIST, MOON, TEAL, WINE, Pix, alpha, dark, fbm, hx, light,
                    load_font, mix, periodic_noise, ramp_map, save)


def T(x):
    return hx(x)


TILE = ["#0F1517", "#162023", "#1F2C2F", "#293A3D", "#35484C", "#43595E", "#546C71", "#6A8388"]
WALL = ["#14191A", "#1C2426", "#263032", "#323E40", "#414D4F", "#525E60", "#66716F", "#7C8683"]
C_WALL_SHADE = T("#273032")
PLASTER = ["#4A4E48", "#5E6159", "#74766B", "#8A8A7C"]

TILE_R = [hx(c) for c in TILE]
WALL_R = [hx(c) for c in WALL]
PLASTER_R = [hx(c) for c in PLASTER]


def roof_tile_rows(p, x0, x1, y0, y1, pitch=6, col_a=T("#1B2426"), col_b=T("#2A3639"), col_c=T("#3D4C50"), edge=T("#0C1113")):
    """瓦垄：竖向凸棱 + 横向叠瓦线（冷青灰瓦）。x0..x1 为屋顶横向范围，y0..y1 竖向。"""
    # 竖向瓦垄
    x = int(x0)
    i = 0
    while x <= x1:
        shade = [col_a, col_b, col_b, col_c][i % 4]
        p.vline(x, y0, y1, shade, 3)
        p.vline(x, y0, y1, col_a, 1)
        p.vline(x + 2, y0, y1, light(shade, 0.12), 1, 200)
        x += max(4, pitch)
        i += 1
    # 横向瓦片叠线
    y = y0
    while y <= y1:
        p.hline(x0, x1, y, edge, 1, 170)
        p.hline(x0, x1, y + 1, light(col_c, 0.12), 1, 70)
        y += 5
    # 破损瓦（缺角露出椽木）
    for (ux, uy) in ((x0 + (x1 - x0) * 0.18, y0 + (y1 - y0) * 0.45), (x0 + (x1 - x0) * 0.66, y0 + (y1 - y0) * 0.62)):
        uw, uh = 16, 12
        p.rect(ux, uy, ux + uw, uy + uh, T("#3A2A1C"))
        p.hline(ux, ux + uw, uy, T("#14100C"), 1)
        p.vline(ux + uw * 0.5, uy, uy + uh, T("#6B4E36"), 1)
        p.p(ux, uy + uh, T("#14100C"))


def eave(p, x0, x1, y, thick=8):
    """檐口：出檐阴影 + 瓦当圆头 + 金线。"""
    p.rect(x0, y, x1, y + thick, T("#0C1113"))
    p.hline(x0, x1, y + thick, T("#3D4C50"), 2)
    p.hline(x0 + 2, x1 - 2, y + thick + 1, T("#8C7A5A"), 1)
    for x in range(int(x0) + 4, int(x1) - 2, 10):
        p.ell(x, y + thick + 3, 3.2, 3.2, T("#1B2426"))
        p.ell(x, y + thick + 3, 2.2, 2.2, T("#2A3639"))
        p.p(x - 1, y + thick + 2, T("#6A8388"))


def ridge(p, x0, x1, y, col=T("#2A3639"), col_l=T("#7C8C8C")):
    """屋脊：脊瓦 + 翘角。"""
    p.rect(x0, y - 6, x1, y, T("#14191A"))
    p.hline(x0, x1, y - 6, col_l, 2)
    p.hline(x0, x1, y - 3, col, 2)
    p.hline(x0, x1, y, T("#0C1113"), 1)
    # 瓦当纹
    for x in range(int(x0) + 6, int(x1) - 4, 14):
        p.ell(x, y - 3, 3.0, 2.6, T("#43595E"))
        p.p(x - 1, y - 4, T("#8CA5AA"))
        p.p(x + 1, y - 2, T("#1B2426"))
    # 脊兽（两端小兽首，翘起）
    for s, x in ((-1, x0 + 2), (1, x1 - 2)):
        p.poly([(x, y - 1), (x + s * 2, y - 9), (x + s * 10, y - 15), (x + s * 7, y - 10), (x + s * 13, y - 11), (x + s * 5, y - 4)], T("#2A3639"))
        p.poly([(x + s * 2, y - 7), (x + s * 8, y - 13), (x + s * 5, y - 8)], T("#6A8388"), 170)
        p.p(x + s * 8, y - 12, T("#C9A14A"))


def wall_plaster(p, x0, y0, x1, y1, base=T("#3A4446"), dark_c=T("#1A2123"), light_c=T("#55646A"), stone_h=26, seed=1):
    """墙身：上灰泥 + 下青砖墙裙 + 水渍裂纹 / 青苔。"""
    p.rect(x0, y0, x1, y1, base)
    # 灰泥色阶（斑驳）
    import random
    rng = random.Random(seed)
    w, h = int(x1 - x0), int(y1 - y0)
    # 上部左侧受光、右侧与檐下阴影
    p.poly([(x0, y0), (x0 + w * 0.34, y0), (x0 + w * 0.30, y0 + h * 0.5), (x0, y0 + h * 0.55)], light_c, 150)
    p.poly([(x0 + w * 0.62, y0), (x1, y0), (x1, y1), (x0 + w * 0.66, y1)], dark_c, 150)
    # 檐下阴影渐层
    for k in range(8):
        p.hline(x0, x1, y0 + k, T("#0C1113"), 1, 70 - k * 7)
    # 灰泥剥落斑（露出砖）
    for i in range(max(2, w // 40)):
        cx = x0 + rng.randint(8, max(9, w - 16))
        cy = y0 + rng.randint(10, max(11, h - stone_h - 12))
        rw, rh = rng.randint(4, 11), rng.randint(5, 13)
        p.ell(cx, cy, rw, rh, T("#2A2018"), 160)
        p.ell(cx - 1, cy - 1, rw * 0.7, rh * 0.6, T("#3A4446"))
        p.p(cx - rw * 0.6, cy - rh * 0.5, T("#7C8683"), 180)
        p.hline(int(cx - rw), int(cx + rw * 0.5), int(cy + rh * 0.5), T("#0C1113"), 1, 160)
        # 露砖纹
        for yy in range(int(cy - rh * 0.5), int(cy + rh * 0.4), 3):
            p.hline(int(cx - rw * 0.5), int(cx + rw * 0.4), yy, T("#14100C"), 1, 150)
    # 水渍（自上而下的竖直脏痕）
    for i in range(max(2, w // 34)):
        sx = x0 + rng.randint(8, max(9, w - 8))
        ln = rng.randint(14, int(h * 0.5))
        for k in range(ln):
            p.p(sx + rng.uniform(-0.8, 0.8), y0 + k, T("#11181A"), 90 - k * 2)
            if rng.random() < 0.3:
                p.p(sx + 1 + rng.uniform(-1, 1), y0 + k, T("#5E6B6E"), 50)
    # 裂纹
    for i in range(2):
        x, y = x0 + rng.randint(10, max(11, w - 10)), y0 + rng.randint(8, 20)
        for k in range(rng.randint(10, 22)):
            x += rng.choice((-1, 0, 1))
            y += 1
            p.p(x, y, T("#0C1113"), 190)
            if rng.random() < 0.25:
                p.p(x + 1, y, T("#66716F"), 100)
    # 青苔（靠近砖裙与墙角）
    for i in range(max(3, w // 18)):
        mx = x0 + rng.randint(0, w)
        my = y1 - stone_h - rng.randint(0, 8)
        for k in range(rng.randint(4, 10)):
            p.p(mx + rng.uniform(-4, 4), my + rng.uniform(-2, 2), T("#2E4A3C") if k % 3 else T("#4E7F59"), 190)
    # 砖墙裙
    sy = y1 - stone_h
    p.rect(x0, sy, x1, y1, T("#1C2426"))
    p.hline(x0, x1, sy, T("#0C1113"), 2)
    p.hline(x0, x1, sy + 2, T("#546C71"), 2, 200)
    rows = 5
    rh = stone_h / rows
    for r in range(rows):
        yy = sy + 3 + r * rh
        off = 0 if r % 2 == 0 else 9
        bx = int(x0) - off
        while bx < x1:
            bw = 18
            p.hline(bx, min(x1, bx + bw), int(yy + rh), T("#0C1113"), 1, 200)
            p.hline(bx + 1, min(x1, bx + bw - 1), int(yy + 1), T("#43595E"), 1, 130)
            # 砖面高光与污渍
            c = [T("#263032"), T("#2E3B3E"), T("#323F42"), T("#243032")][(r + bx) % 4]
            p.rect(bx + 1, yy + 1, min(x1 - 1, bx + bw - 1), yy + rh - 1, c, 170)
            if rng.random() < 0.3:
                p.p(bx + rng.randint(2, bw - 2), yy + rng.randint(1, int(rh) - 1), T("#4E6468"), 120)
            if rng.random() < 0.18:
                p.p(bx + rng.randint(2, bw - 2), yy + rng.randint(1, int(rh) - 1), T("#0C1113"), 150)
            bx += bw
        # 竖缝
        for bx in range(int(x0) - off, int(x1), 18):
            if x0 < bx < x1:
                p.vline(bx, int(yy), int(yy + rh), T("#0C1113"), 1, 210)
    # 墙脚青苔与泥渍
    for i in range(max(4, w // 12)):
        mx = x0 + rng.randint(0, w)
        p.ell(mx, y1 - 1, rng.uniform(3, 8), rng.uniform(1.5, 3.5), T("#1E3426"), 200)
        if rng.random() < 0.5:
            p.p(mx - 1, y1 - 3, T("#4E7F59"), 190)
            p.p(mx + 1, y1 - 4, T("#3E6B4A"), 170)


def door(p, cx, y0, y1, w=42, warm=False, plaque=None, font=None):
    """木门：门框（木柱）+ 双扇板门 + 铜钉门环 + 门匾。"""
    x0, x1 = cx - w / 2, cx + w / 2
    # 门洞暗
    p.rect(x0 - 3, y0, x1 + 3, y1, T("#0B0908"))
    # 门框木柱
    for s in (-1, 1):
        xx = cx + s * (w / 2 - 2)
        p.rect(xx - 3, y0 - 2, xx + 3, y1, T("#2A2018"))
        p.vline(xx - 2, y0 - 1, y1, T("#6B4E36"), 1)
        p.vline(xx + 2, y0 - 1, y1, T("#14100C"), 1)
    # 门楣
    p.rect(x0 - 6, y0 - 4, x1 + 6, y0 + 2, T("#2A2018"))
    p.hline(x0 - 5, x1 + 5, y0 - 4, T("#82603F"), 1)
    # 双扇门板
    mid = cx
    for s in (-1, 1):
        bx0 = mid if s > 0 else x0 + 2
        bx1 = x1 - 2 if s > 0 else mid
        # 门板底色（旧木：暗红褐）
        p.rect(bx0, y0 + 3, bx1, y1 - 1, T("#3A231C"))
        # 竖向木纹板条
        for xx in range(int(bx0) + 2, int(bx1), 5):
            p.vline(xx, y0 + 4, y1 - 2, T("#2A1814"), 1)
            p.vline(xx + 1, y0 + 5, y1 - 4, T("#4E3026"), 1, 130)
        # 门框内缘阴影
        p.vline(bx0 if s < 0 else bx1, y0 + 3, y1 - 1, T("#0B0908"), 2)
        # 横带（铜钉）
        for yy in (y0 + 14, y1 - 18):
            p.hline(bx0 + 2, bx1 - 2, yy, T("#1E1711"), 3)
            p.hline(bx0 + 2, bx1 - 2, yy - 1, T("#6B4E36"), 1, 180)
            for xx in range(int(bx0) + 5, int(bx1) - 2, 8):
                p.ell(xx, yy + 1, 1.8, 1.8, T("#B08D57"))
                p.p(xx - 0.6, yy, T("#F0D9A6"))
                p.p(xx + 0.8, yy + 2, T("#2C2114"))
        # 铜环
        rx = bx1 - 7 if s > 0 else bx0 + 7
        p.ell(rx, y0 + 26, 3.6, 3.6, T("#3A2A1A"))
        p.ell(rx, y0 + 26, 2.8, 2.8, T("#B08D57"))
        p.ell(rx, y0 + 26, 1.8, 1.8, T("#2A2018"))
        p.p(rx - 1, y0 + 24, T("#F0D9A6"))
        p.ell(rx, y0 + 32, 4.6, 4.6, T("#8A6C42"))
        p.ell(rx, y0 + 32, 3.8, 3.8, T("#B08D57"))
        p.ell(rx, y0 + 32, 2.2, 2.2, T("#3A2A1A"))
        p.p(rx - 2, y0 + 30, T("#F0D9A6"), 200)
        # 门下缝隙漏光（暖）
        if warm:
            for xx in range(int(bx0) + 2, int(bx1) - 2, 2):
                p.p(xx, y1 - 1, T("#E0A458"), 150)
    # 门缝
    p.vline(cx, y0 + 4, y1 - 2, T("#0B0908"), 2)
    # 门槛石
    p.rect(x0 - 6, y1 - 3, x1 + 6, y1 + 4, T("#3E4444"))
    p.hline(x0 - 5, x1 + 5, y1 - 3, T("#7C8683"), 1)
    p.hline(x0 - 5, x1 + 4, y1 + 4, T("#0C1113"), 2)
    p.hline(x0 + 2, x1 - 2, y1 + 1, T("#2A3030"), 1)
    # 门匾（若指定文字）
    if plaque and font is not None:
        pw = len(plaque) * 30 + 24
        px0 = cx - pw / 2
        py0 = y0 - 42
        p.rect(px0, py0, px0 + pw, py0 + 26, T("#1A1712"))
        p.rect(px0 + 2, py0 + 2, px0 + pw - 2, py0 + 24, T("#2A2018"))
        p.hline(px0 + 1, px0 + pw - 1, py0 + 1, T("#B08D57"), 1)
        p.hline(px0 + 1, px0 + pw - 1, py0 + 25, T("#6F542E"), 1)
        p.rect(px0 + 1, py0 + 1, px0 + 2, py0 + 25, T("#B08D57"))
        p.rect(px0 + pw - 2, py0 + 1, px0 + pw - 1, py0 + 25, T("#6F542E"))
        d = ImageDraw.Draw(p.im)
        tw = len(plaque) * 30
        for i, ch in enumerate(plaque):
            tx = cx - tw / 2 + i * 30 + 15
            d.text((tx + 1, py0 + 13 + 1), ch, font=font, fill=(10, 8, 6, 230), anchor="mm")
            d.text((tx, py0 + 13), ch, font=font, fill=(232, 210, 160, 255), anchor="mm")
        p.d = ImageDraw.Draw(p.im)


def window(p, cx, cy, w=34, h=30, warm=False, lattice=True):
    """窗：木框 + 窗棂方格（冰裂/方格）+ 暗内或暖光内 + 窗台。"""
    x0, x1 = cx - w / 2, cx + w / 2
    y0, y1 = cy - h / 2, cy + h / 2
    # 窗洞底
    if warm:
        p.rect(x0, y0, x1, y1, T("#8A5A24"))
        p.rect(x0 + 1, y0 + 1, x1 - 1, y1 - 1, T("#C9893E"))
        p.ell(cx, cy + 1, w * 0.26, h * 0.24, T("#F2C77A"))
        p.ell(cx, cy + 1, w * 0.14, h * 0.14, T("#FFF0C8"))
    else:
        p.rect(x0, y0, x1, y1, T("#0A0D0E"))
        p.poly([(x0, y0), (x0 + w * 0.5, y0), (x0 + w * 0.34, y1), (x0, y1)], T("#1A2224"), 170)
        # 屋内隐约的蛛网 / 破纸
        p.line(x0 + 2, y1 - 2, x1 - 2, y0 + 2, T("#2A3639"), 1, 150)
        p.line(x0 + 2, y0 + 2, x1 - 2, y1 - 2, T("#2A3639"), 1, 150)
    # 窗棂
    cols = 4
    rows = 3
    for i in range(1, cols):
        xx = x0 + w * i / cols
        p.vline(xx, y0, y1, T("#382A1E"), 2)
        p.vline(xx - 0.5, y0, y1, T("#7A5C3C"), 1, 160)
    for j in range(1, rows):
        yy = y0 + h * j / rows
        p.hline(x0, x1, yy, T("#382A1E"), 2)
        p.hline(x0, x1, yy - 0.5, T("#7A5C3C"), 1, 160)
    if lattice:
        # 菱格
        for i in range(cols):
            for j in range(rows):
                mx = x0 + w * (i + 0.5) / cols
                my = y0 + h * (j + 0.5) / rows
                p.p(mx, my, T("#382A1E"), 200)
    # 窗框
    p.rect(x0 - 3, y0 - 3, x0, y1 + 3, T("#2A2018"))
    p.rect(x1, y0 - 3, x1 + 3, y1 + 3, T("#14100C"))
    p.rect(x0 - 3, y0 - 3, x1 + 3, y0, T("#382A1E"))
    p.rect(x0 - 3, y1, x1 + 3, y1 + 3, T("#1E1711"))
    p.hline(x0 - 2, x1 + 2, y0 - 3, T("#82603F"), 1)
    p.vline(x0 - 2, y0 - 2, y1 + 2, T("#6B4E36"), 1)
    # 窗台
    p.rect(x0 - 6, y1 + 4, x1 + 6, y1 + 8, T("#3A4446"))
    p.hline(x0 - 5, x1 + 5, y1 + 4, T("#7C8683"), 1)
    p.hline(x0 - 5, x1 + 4, y1 + 8, T("#0C1113"), 1)
    # 冰裂纹破窗（一个窗格缺格）
    if not warm:
        p.rect(x0 + w * 0.25 + 2, y0 + 2, x0 + w * 0.5 - 2, y0 + h / 3 - 1, T("#0A0D0E"))
        p.line(x0 + w * 0.25 + 2, y0 + 2, x0 + w * 0.5 - 2, y0 + h / 3 - 1, T("#5E6B6E"), 1, 160)


def ground_shadow(p, cx, cy, rx, ry, a=120):
    p.ell(cx, cy, rx, ry, (0, 0, 0), a)


def wood_column(p, x, y0, y1, w=10, base=T("#2A2018"), lite=T("#6B4E36"), dark_c=T("#14100C")):
    p.rect(x - w / 2, y0, x + w / 2, y1, base)
    p.vline(x - w / 2 + 1, y0, y1, lite, 2)
    p.vline(x + w / 2 - 1, y0, y1, dark_c, 2)
    # 柱础石
    p.rect(x - w / 2 - 3, y1 - 8, x + w / 2 + 3, y1 + 2, T("#3A4446"))
    p.hline(x - w / 2 - 2, x + w / 2 + 2, y1 - 8, T("#7C8683"), 1)
    p.hline(x - w / 2 - 2, x + w / 2 + 2, y1 + 2, T("#0C1113"), 1)
    p.hline(x - w / 2, x + w / 2, y1 - 2, T("#263032"), 1)
    # 柱上漆皮剥落
    for k in range(3):
        yy = y0 + (y1 - y0) * (0.25 + k * 0.22)
        p.rect(x - 2, yy, x + 1, yy + 4, T("#3A231C"))
        p.p(x - 2, yy, T("#82603F"))


def lantern(p, cx, top_y, size=1.0, warm=True):
    """红灯笼：挂绳 + 顶盖 + 灯身（暖光）+ 流苏。top_y 为挂点。"""
    s = size
    p.line(cx, top_y, cx, top_y + 6 * s, T("#1E1711"), 1)
    # 顶盖
    p.rect(cx - 4 * s, top_y + 6 * s, cx + 4 * s, top_y + 9 * s, T("#6B4E36"))
    p.hline(cx - 3 * s, cx + 3 * s, top_y + 6 * s, T("#B08D57"), 1)
    # 灯身（椭圆）
    cy = top_y + 18 * s
    p.ell(cx, cy, 8.4 * s, 10.0 * s, T("#4B171A"))
    p.ell(cx, cy, 7.4 * s, 9.2 * s, T("#8C2F32"))
    p.ell(cx - 1.0 * s, cy - 1.5 * s, 4.4 * s, 5.6 * s, T("#B03A3A"))
    p.ell(cx - 2.2 * s, cy - 3.0 * s, 2.0 * s, 2.8 * s, T("#E0705E"), 200)
    p.ell(cx, cy + 1, 2.8 * s, 4.4 * s, T("#E0A458"), 130)  # 内部透光
    # 骨架竖线
    for k in (-4, -2, 0, 2, 4):
        p.vline(cx + k * s, cy - 9 * s + abs(k) * 0.6 * s, cy + 9 * s - abs(k) * 0.6 * s, T("#611E22"), 1, 170)
    # 横箍
    p.hline(cx - 7 * s, cx + 7 * s, cy - 4 * s, T("#611E22"), 1, 150)
    p.hline(cx - 7 * s, cx + 7 * s, cy + 4 * s, T("#611E22"), 1, 150)
    # 底盖 + 流苏
    p.rect(cx - 4 * s, cy + 9 * s, cx + 4 * s, cy + 12 * s, T("#6B4E36"))
    p.hline(cx - 3 * s, cx + 3 * s, cy + 9 * s, T("#B08D57"), 1)
    for k in (-2, 0, 2):
        p.pline([(cx + k * s, cy + 12 * s), (cx + k * 1.3 * s, cy + 17 * s), (cx + k * 1.1 * s, cy + 21 * s)], T("#C9A14A") if k == 0 else T("#8A6C42"), 1)
    # 顶盖红绳结
    p.p(cx, top_y + 7 * s, T("#B08D57"))


# ======================================================= 房屋
def make_house_hall():
    """祠堂：416×240，脚点 (208, 224)。重檐庑殿、斗拱、匾额「祠堂」、双灯笼、石阶、砖墙。"""
    W, H = 416, 240
    p = Pix(W, H)
    cx = 208
    foot_y = 224
    # 地台（石阶 / 月台）
    p.rect(cx - 168, foot_y - 18, cx + 168, foot_y + 10, T("#1C2426"))
    p.rect(cx - 160, foot_y - 24, cx + 160, foot_y - 16, T("#323E40"))
    p.hline(cx - 160, cx + 160, foot_y - 24, T("#7C8683"), 2)
    p.hline(cx - 160, cx + 160, foot_y - 22, T("#55646A"), 1)
    # 台基石纹
    import random
    rng = random.Random(11)
    for i in range(70):
        sx = rng.randint(cx - 158, cx + 158)
        sy = rng.randint(foot_y - 23, foot_y - 17)
        p.p(sx, sy, [T("#263032"), T("#43595E"), T("#0C1113")][i % 3], 170)
    # 台阶（正中）
    for k in range(4):
        yy = foot_y - 16 + k * 5
        p.rect(cx - 34, yy, cx + 34, yy + 4, T("#3A4446") if k % 2 == 0 else T("#2A3436"))
        p.hline(cx - 34, cx + 34, yy, T("#8A9698") if k % 2 == 0 else T("#5E6B6E"), 1)
        p.hline(cx - 34, cx + 34, yy + 4, T("#0C1113"), 1)
    # 台基左右石栏/抱鼓石
    for s in (-1, 1):
        p.rect(cx + s * 96 - 6, foot_y - 26, cx + s * 96 + 6, foot_y - 2, T("#323E40"))
        p.ell(cx + s * 96, foot_y - 28, 8, 6, T("#43595E"))
        p.p(cx + s * 96 - 3, foot_y - 30, T("#93ADB2"))
    # 墙身
    wall_x0, wall_x1 = cx - 148, cx + 148
    wall_top, wall_bot = 118, foot_y - 24
    wall_plaster(p, wall_x0, wall_top, wall_x1, wall_bot, base=T("#35403F"), dark_c=T("#1A2123"), light_c=T("#5A6A6E"),
                 stone_h=30, seed=21)
    # 红漆木柱（六根，前廊）
    for xx in (wall_x0 + 4, wall_x0 + 52, cx - 60, cx + 60, wall_x1 - 52, wall_x1 - 4):
        wood_column(p, xx, wall_top - 4, wall_bot + 2, w=12, base=T("#3A231C"), lite=T("#8C5A3A"), dark_c=T("#140C0C"))
        # 柱上褪色漆皮与金箍
        p.hline(xx - 6, xx + 6, wall_top + 2, T("#B08D57"), 2)
        p.hline(xx - 5, xx + 5, wall_bot - 6, T("#6F542E"), 1)
    # 门（正中，双扇）
    font = load_font(r"c:\windows\fonts\stkaity.ttf", 22) if False else None
    from artlib import FONT_XING, FONT_KAI
    fnt = load_font(FONT_XING, 26)
    door(p, cx, wall_top + 22, wall_bot + 4, w=92, warm=True, plaque=None, font=fnt)
    # 墙上的告示黄纸（左）与破损
    p.rect(wall_x0 + 20, wall_top + 26, wall_x0 + 36, wall_top + 46, T("#C9A14A"))
    p.hline(wall_x0 + 20, wall_x0 + 36, wall_top + 26, T("#8C6A2E"), 1)
    for k in range(4):
        p.hline(wall_x0 + 23, wall_x0 + 33, wall_top + 30 + k * 3, T("#8C2F32"), 1)
    p.poly([(wall_x0 + 36, wall_top + 43), (wall_x0 + 36, wall_top + 46), (wall_x0 + 32, wall_top + 46)], T("#0C1113"))
    # 窗（左右各一，暖灯）
    window(p, wall_x0 + 92, wall_top + 46, w=36, h=38, warm=True)
    window(p, wall_x1 - 92, wall_top + 46, w=36, h=38, warm=True)
    # 前廊横梁（额枋）+ 斗拱
    beam_y = wall_top + 2
    p.rect(wall_x0 - 10, beam_y - 6, wall_x1 + 10, beam_y + 8, T("#2A2018"))
    p.hline(wall_x0 - 8, wall_x1 + 8, beam_y - 6, T("#6B4E36"), 2)
    p.hline(wall_x0 - 8, wall_x1 + 8, beam_y - 3, T("#4E3026"), 1)
    p.hline(wall_x0 - 8, wall_x1 + 8, beam_y + 8, T("#140C0C"), 2)
    # 额枋回纹金线
    for xx in range(wall_x0 + 8, wall_x1 - 12, 24):
        p.pline([(xx, beam_y + 3), (xx + 12, beam_y + 3), (xx + 12, beam_y + 0), (xx + 5, beam_y + 0), (xx + 5, beam_y + 5), (xx + 9, beam_y + 5)], T("#A07E4C"), 1, 200)
    # 斗拱（层层挑出，檐下阴影）
    for xx in range(wall_x0 + 14, wall_x1 - 8, 30):
        p.rect(xx - 6, beam_y - 22, xx + 6, beam_y - 8, T("#1E1711"))
        p.rect(xx - 4, beam_y - 20, xx + 4, beam_y - 9, T("#3A2A1C"))
        p.hline(xx - 8, xx + 8, beam_y - 14, T("#2A2018"), 3)
        p.hline(xx - 7, xx + 7, beam_y - 15, T("#6B4E36"), 1)
        p.hline(xx - 9, xx + 9, beam_y - 10, T("#140C0C"), 2)
        p.p(xx - 2, beam_y - 18, T("#B08D57"))
        p.p(xx + 2, beam_y - 18, T("#8A6C42"))
    # 檐下阴影带
    p.rect(wall_x0 - 14, beam_y + 10, wall_x1 + 14, beam_y + 22, T("#0C1113"), 120)
    # 屋顶（重檐上檐大，下檐小）
    # 下檐（正檐，覆盖前廊）：梯形
    lower_roof = [(cx - 176, beam_y - 14), (cx - 140, beam_y - 52), (cx + 140, beam_y - 52), (cx + 176, beam_y - 14)]
    p.poly(lower_roof, T("#1B2426"))
    roof_tile_rows(p, cx - 156, cx + 156, beam_y - 50, beam_y - 16, pitch=7)
    # 翘角
    for s in (-1, 1):
        ex = cx + s * 176
        p.poly([(ex, beam_y - 14), (ex + s * 14, beam_y - 26), (ex + s * 8, beam_y - 18), (ex + s * 4, beam_y - 22), (ex, beam_y - 22)], T("#1B2426"))
        p.line(ex + s * 2, beam_y - 18, ex + s * 12, beam_y - 25, T("#6A8388"), 2)
        p.p(ex + s * 12, beam_y - 26, T("#B08D57"))
    # 下檐檐口
    eave(p, cx - 172, cx + 172, beam_y - 14, thick=9)
    # 上檐（歇山重檐）
    up_roof_top = 28
    p.poly([(cx - 118, 56), (cx - 96, up_roof_top), (cx + 96, up_roof_top), (cx + 118, 56)], T("#1B2426"))
    roof_tile_rows(p, cx - 108, cx + 108, up_roof_top + 4, 54, pitch=8)
    # 上檐两端翘角 + 博风板
    for s in (-1, 1):
        p.poly([(cx + s * 118, 56), (cx + s * 130, 44), (cx + s * 120, 52), (cx + s * 114, 48), (cx + s * 110, 56)], T("#1B2426"))
        p.line(cx + s * 114, 52, cx + s * 126, 44, T("#6A8388"), 2)
        p.p(cx + s * 127, 43, T("#B08D57"))
    # 屋脊（上檐）
    ridge(p, cx - 100, cx + 100, up_roof_top + 2)
    # 两檐之间的墙与气窗
    p.rect(cx - 110, 58, cx + 110, 70, T("#2A3436"))
    p.rect(cx - 108, 60, cx + 108, 68, T("#1A2224"))
    for xx in range(cx - 84, cx + 84, 24):
        p.rect(xx, 61, xx + 14, 67, T("#3A2A1C"))
        p.hline(xx + 1, xx + 13, 64, T("#1A2224"), 1)
    # 匾额上方竖匾「祠堂」已在门上；这里加正中大匾在额枋上
    # 匾（黑底金字，金框）
    p.rect(cx - 46, 96, cx + 46, 122, T("#0C0A08"))
    p.rect(cx - 44, 98, cx + 44, 120, T("#1E1711"))
    p.hline(cx - 46, cx + 46, 96, T("#B08D57"), 2)
    p.hline(cx - 46, cx + 46, 122, T("#6F542E"), 2)
    p.rect(cx - 46, 96, cx - 43, 122, T("#B08D57"))
    p.rect(cx + 43, 96, cx + 46, 122, T("#6F542E"))
    for xx in (cx - 40, cx + 37):
        p.ell(xx + 1.5, 109, 2.4, 2.4, T("#C9A14A"))
        p.p(xx + 1, 108, T("#F0D9A6"))
    # 匾上金字「祠堂」
    d = ImageDraw.Draw(p.im)
    for i, ch in enumerate("祠堂"):
        tx = cx - 26 + i * 52
        d.text((tx + 2, 110), ch, font=fnt, fill=(8, 6, 4, 235), anchor="mm")
        d.text((tx, 109), ch, font=fnt, fill=(226, 196, 130, 255), anchor="mm")
        d.text((tx, 108), ch, font=fnt, fill=(244, 222, 170, 180), anchor="mm")
    p.d = ImageDraw.Draw(p.im)
    # 门槛前石阶两侧的灯笼
    for s in (-1, 1):
        lx = cx + s * 112
        # 灯笼光晕
        p.ell(lx, 128, 16, 17, T("#E0A458"), 22)
        lantern(p, lx, 102, size=1.2)
    # 地面投影
    ground_shadow(p, cx, foot_y + 8, 196, 14, 130)
    p.outline(T("#0A0D0E"))
    return p


def make_house_letter(letter):
    """旧屋 a..d：256×192，脚点 (128, 176)，差异化。"""
    W, H = 256, 192
    p = Pix(W, H)
    cx = 128
    foot_y = 176
    style = {"a": dict(roof="#233236", wall="#3A4446", warm=True, w=150, door_x=-34, chimney=True, side_porch=True, plaque=None, window_x=(52,), seed=31, lean=0),
             "b": dict(roof="#2E3A3C", wall="#42403A", warm=False, w=168, door_x=44, chimney=False, side_porch=False, plaque=None, window_x=(-46,), seed=41, lean=1),
             "c": dict(roof="#1F2B2E", wall="#384344", warm=True, w=142, door_x=4, chimney=True, side_porch=False, plaque=None, window_x=(-52, 52), seed=51, lean=0),
             "d": dict(roof="#2A3538", wall="#3E4440", warm=False, w=160, door_x=-40, chimney=False, side_porch=True, plaque=None, window_x=(46,), seed=61, lean=-1),
             }[letter]
    # 投影
    ground_shadow(p, cx, foot_y + 6, style["w"] * 0.56 + 14, 13, 125)
    # 侧廊/柴垛（a、d）：右侧低矮披屋
    if style["side_porch"]:
        px0, px1 = cx + style["w"] / 2 - 8, cx + style["w"] / 2 + 34
        p.rect(px0, foot_y - 58, px1, foot_y, T("#2A3436"))
        # 披屋瓦
        p.poly([(px0 - 6, foot_y - 58), (px0 + 6, foot_y - 82), (px1 + 2, foot_y - 82), (px1 + 8, foot_y - 58)], T("#1B2426"))
        for xx in range(int(px0), int(px1) + 6, 6):
            p.vline(xx, foot_y - 80, foot_y - 60, T("#2A3639"), 2)
            p.vline(xx + 1, foot_y - 80, foot_y - 60, T("#0C1113"), 1)
        p.hline(px0 - 6, px1 + 8, foot_y - 58, T("#546C71"), 2)
        p.hline(px0 - 6, px1 + 8, foot_y - 56, T("#0C1113"), 2)
        # 披屋下的柴垛 / 酒坛
        for k in range(3):
            p.ell(px0 + 8 + k * 9, foot_y - 8, 4.0, 5.0, T("#3A2A1C"))
            p.ell(px0 + 7 + k * 9, foot_y - 9, 2.6, 3.6, T("#5C4030"))
            p.hline(px0 + 4 + k * 9, px0 + 12 + k * 9, foot_y - 13, T("#B08D57"), 1)
            p.p(px0 + 7 + k * 9, foot_y - 14, T("#C9A14A"))
    # 墙
    wall_x0, wall_x1 = cx - style["w"] / 2, cx + style["w"] / 2
    wall_top, wall_bot = foot_y - 92, foot_y - 4
    wall_plaster(p, wall_x0, wall_top, wall_x1, wall_bot, base=T(style["wall"]), dark_c=T("#181E20"), light_c=T("#5A6A6E"),
                 stone_h=26, seed=style["seed"])
    # 墙之上部灰泥的受光
    p.hline(wall_x0 + 1, wall_x1 - 1, wall_top + 1, T("#7C8683"), 1, 160)
    # 门
    door_x = cx + style["door_x"]
    door(p, door_x, wall_top + 22, wall_bot + 4, w=40, warm=style["warm"])
    # 窗
    for wx in style["window_x"]:
        window(p, cx + wx, wall_top + 40, w=30, h=30, warm=style["warm"], lattice=True)
    # 檐下木梁
    beam_y = wall_top
    p.rect(wall_x0 - 12, beam_y - 6, wall_x1 + 12, beam_y + 6, T("#2A2018"))
    p.hline(wall_x0 - 10, wall_x1 + 10, beam_y - 6, T("#6B4E36"), 2)
    p.hline(wall_x0 - 10, wall_x1 + 10, beam_y + 6, T("#140C0C"), 2)
    for xx in range(int(wall_x0) + 12, int(wall_x1) - 8, 26):
        p.rect(xx - 4, beam_y - 14, xx + 4, beam_y - 6, T("#1E1711"))
        p.hline(xx - 5, xx + 5, beam_y - 12, T("#3A2A1C"), 2)
        p.p(xx, beam_y - 11, T("#8A6C42"))
    # 门边竹竿/雨搭（c：门口挂草帘）
    if letter == "c":
        p.rect(door_x - 24, wall_top + 18, door_x + 24, wall_top + 26, T("#C9A14A"))
        p.hline(door_x - 24, door_x + 24, wall_top + 26, T("#6B5433"), 1)
        for k in range(int(door_x) - 22, int(door_x) + 23, 3):
            p.vline(k, wall_top + 20, wall_top + 26, T("#7A6034"), 1, 170)
    if letter == "b":
        # 墙上张贴的黄纸
        p.rect(wall_x0 + 18, wall_top + 30, wall_x0 + 34, wall_top + 50, T("#C9A14A"))
        p.hline(wall_x0 + 18, wall_x0 + 34, wall_top + 30, T("#8C6A2E"), 1)
        for k in range(4):
            p.hline(wall_x0 + 21, wall_x0 + 31, wall_top + 34 + k * 3, T("#8C2F32"), 1)
        p.poly([(wall_x0 + 34, wall_top + 47), (wall_x0 + 34, wall_top + 50), (wall_x0 + 30, wall_top + 50)], T("#0C1113"))
    if letter == "d":
        # 屋檐下挂晒的干菜/草药束
        for k in range(3):
            xx = wall_x0 + 24 + k * 16
            p.line(xx, beam_y + 6, xx, beam_y + 16, T("#6B5433"), 1)
            p.ell(xx, beam_y + 20, 4.4, 6.0, [T("#5C6B3E"), T("#7A6A45"), T("#3E5438")][k])
            p.ell(xx - 1, beam_y + 18, 2.0, 2.6, [T("#93AD6B"), T("#B5A27A"), T("#6E8B5C")][k], 190)
            p.hline(xx - 3, xx + 3, beam_y + 16, T("#8C2F32"), 1)
    # 屋顶（单坡大屋顶）
    if style["lean"] == 0:
        roof_pts = [(wall_x0 - 22, beam_y - 6), (wall_x0 + 16, beam_y - 64), (wall_x1 - 16, beam_y - 64), (wall_x1 + 22, beam_y - 6)]
        rtop = beam_y - 62
    elif style["lean"] == 1:
        roof_pts = [(wall_x0 - 22, beam_y - 8), (wall_x0 + 14, beam_y - 58), (wall_x1 - 10, beam_y - 66), (wall_x1 + 24, beam_y - 10)]
        rtop = beam_y - 62
    else:
        roof_pts = [(wall_x0 - 24, beam_y - 10), (wall_x0 + 10, beam_y - 66), (wall_x1 - 14, beam_y - 58), (wall_x1 + 22, beam_y - 8)]
        rtop = beam_y - 62
    p.poly(roof_pts, T(style["roof"]))
    roof_tile_rows(p, int(wall_x0) - 8, int(wall_x1) + 8, int(rtop) + 2, int(beam_y) - 12, pitch=7)
    # 屋脊（沿顶边）
    p.line(wall_x0 + 16, beam_y - 64, wall_x1 - 16, beam_y - 64, T("#7C8C8C"), 2)
    p.line(wall_x0 + 16, beam_y - 61, wall_x1 - 16, beam_y - 61, T("#2A3639"), 3)
    p.line(wall_x0 + 16, beam_y - 58, wall_x1 - 16, beam_y - 58, T("#0C1113"), 1)
    if letter in ("b", "d"):
        p.line(wall_x0 + 14, beam_y - 60, wall_x1 - 10, beam_y - 64, T("#7C8C8C"), 2)
        p.line(wall_x0 + 14, beam_y - 57, wall_x1 - 10, beam_y - 61, T("#2A3639"), 3)
    # 翘角
    for s, ex in ((-1, wall_x0 - 22), (1, wall_x1 + 22)):
        yy = beam_y - (8 if s > 0 else 6)
        p.poly([(ex, yy), (ex + s * 10, yy - 9), (ex + s * 5, yy - 2)], T("#1B2426"))
        p.line(ex + s * 1, yy - 2, ex + s * 9, yy - 8, T("#6A8388"), 1)
    eave(p, wall_x0 - 18, wall_x1 + 18, beam_y - 9, thick=7)
    # 烟囱（局部屋外露出，f a c）
    if style["chimney"]:
        chx = wall_x1 - 30
        p.rect(chx, rtop - 26, chx + 10, rtop + 2, T("#2A3436"))
        p.rect(chx - 2, rtop - 30, chx + 12, rtop - 24, T("#3A4446"))
        p.hline(chx - 1, chx + 11, rtop - 24, T("#7C8683"), 1)
        p.vline(chx + 1, rtop - 22, rtop - 2, T("#55646A"), 2)
        for k in range(4):
            p.p(chx + (k % 2), rtop - 22 + k * 5, T("#0C1113"))
        # 炊烟
        for k in range(7):
            p.ell(chx + 5 + math.sin(k * 1.1) * 4, rtop - 34 - k * 6, 4 + k * 0.8, 3 + k * 0.5, T("#9AA3A3"), 22 - k * 2)
    # 屋后枯树枝（b、d）
    if letter in ("b", "d"):
        tx = wall_x0 - 16 if letter == "b" else wall_x1 + 6
        p.pline([(tx, wall_top - 14), (tx - 6, wall_top - 40), (tx - 2, wall_top - 62)], T("#1E1711"), 4)
        p.pline([(tx - 6, wall_top - 40), (tx - 18, wall_top - 52), (tx - 24, wall_top - 54)], T("#1E1711"), 2)
        p.pline([(tx - 4, wall_top - 50), (tx + 4, wall_top - 66)], T("#1E1711"), 2)
        p.pline([(tx - 6, wall_top - 40), (tx - 18, wall_top - 52)], T("#6B4E36"), 1, 180)
    p.outline(T("#0A0D0E"))
    return p


def make_shrine():
    """土地庙：160×128，脚点 (80, 112)。翘檐小庙、石台、香炉三炷香、红布条、牌位、青苔。"""
    W, H = 160, 128
    p = Pix(W, H)
    cx = 80
    foot = 112
    # 香火暖光晕
    for r_, a_ in ((54, 16), (40, 20), (26, 24)):
        p.ell(cx, foot - 40, r_, r_ * 0.9, T("#E0A458"), a_)
    # 投影
    ground_shadow(p, cx, foot + 4, 58, 12, 130)
    # 石台两层
    p.rect(cx - 50, foot - 12, cx + 50, foot + 8, T("#2A3436"))
    p.rect(cx - 48, foot - 12, cx + 48, foot - 9, T("#55646A"))
    p.hline(cx - 48, cx + 48, foot + 8, T("#0A0D0E"), 2)
    # 台基石缝
    for xx in range(int(cx) - 44, int(cx) + 44, 18):
        p.vline(xx, foot - 8, foot + 7, T("#0C1113"), 1, 200)
        p.p(xx, foot - 6, T("#6A8388"), 150)
    for xx in range(int(cx) - 36, int(cx) + 40, 22):
        p.hline(xx, xx + 14, foot - 3, T("#3D4C50"), 1)
    p.rect(cx - 40, foot - 20, cx + 40, foot - 12, T("#323E40"))
    p.hline(cx - 40, cx + 40, foot - 20, T("#7C8683"), 2)
    p.hline(cx - 40, cx + 40, foot - 12, T("#0C1113"), 1)
    # 台基青苔
    for (mx, my) in ((-44, foot - 2), (-30, foot + 4), (38, foot - 4), (44, foot + 2), (12, foot - 13)):
        p.ell(mx, my, 5, 2.2, T("#2E4A3C"))
        p.p(mx - 1, my - 1, T("#587F66"))
    # 庙身（石砌小殿，宽 64，高 50）
    bx0, bx1 = cx - 32, cx + 32
    btop, bbot = foot - 20 - 46, foot - 20
    p.rect(bx0, btop, bx1, bbot, T("#3A4446"))
    # 石砖纹理
    import random
    rng = random.Random(77)
    for r in range(6):
        yy = btop + 3 + r * 8
        off = 0 if r % 2 == 0 else 8
        for xx in range(int(bx0) - off, int(bx1), 16):
            x0_, x1_ = max(bx0, xx), min(bx1, xx + 15)
            if x1_ > x0_:
                p.hline(x0_, x1_, int(yy + 7), T("#0C1113"), 1, 200)
                p.hline(x0_ + 1, x1_ - 1, int(yy + 1), T("#66716F"), 1, 100)
                p.p(rng.randint(int(x0_) + 2, int(x1_) - 1), rng.randint(int(yy) + 2, int(yy) + 6), T("#263032"), 160)
                p.vline(xx, int(yy), int(yy + 7), T("#0C1113"), 1, 190)
    # 右侧阴影、左侧受光
    p.poly([(cx + 8, btop), (bx1, btop), (bx1, bbot), (cx + 10, bbot)], T("#14191A"), 130)
    p.poly([(bx0, btop), (cx - 22, btop), (cx - 22, bbot), (bx0, bbot)], T("#66716F"), 70)
    # 门洞 + 土地公牌位
    p.rect(cx - 12, btop + 16, cx + 12, bbot, T("#080707"))
    p.rect(cx - 10, btop + 17, cx + 10, bbot - 1, T("#14100C"))
    # 牌位（木质，金字「土」）
    p.rect(cx - 7, btop + 24, cx + 7, bbot - 2, T("#3A231C"))
    p.hline(cx - 7, cx + 7, btop + 24, T("#B08D57"), 1)
    p.vline(cx - 7, btop + 24, bbot - 2, T("#6B4E36"), 1)
    p.vline(cx + 6, btop + 24, bbot - 2, T("#140C0C"), 1)
    # 牌位上的金色「土」字（像素笔画）
    gy = btop + 32
    p.hline(cx - 3, cx + 3, gy, T("#DDBB78"), 1)
    p.vline(cx, gy, gy + 7, T("#DDBB78"), 1)
    p.hline(cx - 4, cx + 4, gy + 3, T("#C9A14A"), 1)
    p.hline(cx - 3, cx + 3, gy + 7, T("#DDBB78"), 2)
    # 牌位前供品（小盏）
    p.ell(cx - 4, bbot - 3, 3.0, 1.6, T("#8A6C42"))
    p.p(cx - 4, bbot - 4, T("#F0D9A6"))
    p.ell(cx + 4, bbot - 3, 3.0, 1.6, T("#8A6C42"))
    p.p(cx + 4, bbot - 4, T("#C9A14A"))
    # 庙门两侧红纸对联
    for s in (-1, 1):
        xx = cx + s * 17 - 3
        p.rect(xx, btop + 18, xx + 6, btop + 40, T("#7A2024"))
        p.hline(xx, xx + 6, btop + 18, T("#C25A56"), 1)
        for k in range(4):
            p.p(xx + 3, btop + 23 + k * 4, T("#E8C8AA"))
            p.p(xx + 2, btop + 24 + k * 4, T("#D8B090"))
    # 门洞两侧小石柱
    for s in (-1, 1):
        xx = cx + s * 16
        p.rect(xx - 2, btop + 12, xx + 2, bbot, T("#2A3436"))
        p.vline(xx - 2, btop + 12, bbot, T("#66716F"), 1)
        p.rect(xx - 4, bbot - 4, xx + 4, bbot + 2, T("#3A4446"))
        p.hline(xx - 4, xx + 4, bbot - 4, T("#7C8683"), 1)
    # 屋檐梁
    p.rect(bx0 - 6, btop - 4, bx1 + 6, btop + 8, T("#2A2018"))
    p.hline(bx0 - 4, bx1 + 4, btop - 4, T("#6B4E36"), 2)
    p.hline(bx0 - 4, bx1 + 4, btop + 8, T("#140C0C"), 2)
    # 小翘檐屋顶（双层，飞檐）
    ry = btop - 4
    roof_pts = [(cx - 46, ry - 2), (cx - 34, ry - 14), (cx - 18, ry - 30), (cx + 18, ry - 30), (cx + 34, ry - 14), (cx + 46, ry - 2)]
    p.poly(roof_pts, T("#1B2426"))
    roof_tile_rows(p, cx - 38, cx + 38, ry - 28, ry - 4, pitch=6)
    # 飞檐翘角
    for s in (-1, 1):
        p.poly([(cx + s * 46, ry - 2), (cx + s * 58, ry - 14), (cx + s * 50, ry - 6), (cx + s * 42, ry - 8)], T("#1B2426"))
        p.line(cx + s * 46, ry - 6, cx + s * 56, ry - 13, T("#6A8388"), 2)
        p.p(cx + s * 57, ry - 14, T("#C9A14A"))
    p.hline(cx - 48, cx + 48, ry - 2, T("#546C71"), 2)
    p.hline(cx - 46, cx + 46, ry, T("#0C1113"), 2)
    # 屋脊 + 宝顶
    p.rect(cx - 20, ry - 35, cx + 20, ry - 29, T("#2A3639"))
    p.hline(cx - 20, cx + 20, ry - 35, T("#7C8C8C"), 2)
    ridge(p, cx - 21, cx + 21, ry - 30)
    p.ell(cx, ry - 40, 3.2, 4.4, T("#B08D57"))
    p.p(cx - 1, ry - 42, T("#F0D9A6"))
    p.ell(cx, ry - 46, 2.0, 2.4, T("#C9A14A"))
    # 屋脊两端的红布条（垂落飘动）
    for s in (-1, 1):
        x0 = cx + s * 22
        p.pline([(x0, ry - 28), (x0 + s * 4, ry - 18), (x0 + s * 2, ry - 6), (x0 + s * 5, ry + 4)], T("#7A2024"), 3)
        p.pline([(x0 + s * 1, ry - 26), (x0 + s * 4, ry - 18), (x0 + s * 3, ry - 8)], T("#C25A56"), 1, 220)
        p.p(x0 + s * 5, ry + 5, T("#C25A56"))
        p.ell(x0, ry - 29, 2.4, 2.4, T("#B08D57"))
        p.p(x0 - 1, ry - 30, T("#F0D9A6"))
    # 香炉（石/铜炉，居中于石台上，庙门前）
    sx, sy = cx, foot - 24
    p.ell(sx, sy + 1, 14, 4.4, T("#14100C"), 200)  # 炉座影
    p.rect(sx - 6, sy - 8, sx + 6, sy + 2, T("#3A2A1C"))
    p.ell(sx, sy + 2, 9.0, 4.4, T("#463426"))
    p.ell(sx, sy - 1, 10.0, 6.0, T("#6B4E36"))
    p.ell(sx, sy - 2, 8.6, 4.4, T("#8A6C42"))
    p.ell(sx, sy - 3, 7.0, 3.0, T("#14100C"))
    p.hline(sx - 9, sx + 9, sy + 1, T("#B08D57"), 1, 190)
    p.p(sx - 5, sy - 4, T("#C9A14A"))
    p.ell(sx - 7, sy + 3, 2.2, 2.2, T("#463426"))
    p.ell(sx + 7, sy + 3, 2.2, 2.2, T("#463426"))
    # 炉耳
    for s in (-1, 1):
        p.rect(sx + s * 10 - 1, sy - 8, sx + s * 10 + 1, sy - 2, T("#6B4E36"))
    # 三炷香 + 红点 + 青烟
    for i, dx in enumerate((-5, 0, 5)):
        p.line(sx + dx, sy - 4, sx + dx - (1 if i == 0 else 0), sy - 22 - (i == 1) * 2, T("#3A2A1C"), 2)
        p.line(sx + dx - 0.5, sy - 5, sx + dx - 1, sy - 21, T("#82603F"), 1, 150)
        ey = sy - 23 - (i == 1) * 2
        p.ell(sx + dx - (1 if i == 0 else 0), ey, 2.0, 2.2, T("#F06A2A"))
        p.p(sx + dx - (1 if i == 0 else 0), ey - 1, T("#FFE08A"))
        # 烟
        for k in range(7):
            p.ell(sx + dx - (1 if i == 0 else 0) + math.sin(k * 0.9 + i * 1.7) * (3 + k * 0.8), ey - 5 - k * 5, 2.6 + k * 0.7, 2.0 + k * 0.4, T("#B4BCBC"), 40 - k * 4)
    # 门前小香灰/香脚
    p.pline([(sx - 12, foot - 18), (sx - 16, foot - 12)], T("#C9A14A"), 1)
    p.pline([(sx + 11, foot - 16), (sx + 15, foot - 11)], T("#C9A14A"), 1)
    # 墙边青苔
    for (mx, my) in ((bx0 + 3, bbot - 8), (bx1 - 4, bbot - 20), (bx0 + 12, bbot - 2)):
        p.ell(mx, my, 3.4, 2.6, T("#2E4A3C"))
        p.p(mx - 1, my - 1, T("#587F66"))
    p.outline(T("#0A0D0E"))
    return p


def make_well():
    """枯井：144×144，井心 (72, 104)。石井栏、井口、辘轳木架、断绳、青苔、碎石。"""
    W, H = 144, 144
    p = Pix(W, H)
    cx, cy = 72, 104
    # 地面投影 + 湿泥
    p.ell(cx, cy + 10, 52, 18, (0, 0, 0), 120)
    p.ell(cx, cy + 12, 42, 13, T("#1B1F1C"), 200)
    p.ell(cx, cy + 10, 34, 9, T("#2A3029"), 200)
    # 井栏石圈（外圈）
    p.ell(cx, cy, 44, 26, T("#14191A"))
    p.ell(cx, cy - 2, 44, 26, T("#3A4446"))
    p.ell(cx, cy - 4, 43, 25, T("#4E5C60"))
    # 井沿分块石（10 块）
    for i in range(10):
        a = math.tau * i / 10 + 0.2
        sx, sy = cx + math.cos(a) * 36, cy - 4 + math.sin(a) * 20
        p.ell(sx, sy, 8.0, 5.2, [T("#55646A"), T("#43595E"), T("#5E6E72")][i % 3])
        p.p(sx - 2, sy - 2, T("#8C9A9C"))
        p.p(sx + 3, sy + 2, T("#1B2426"))
    # 井口（内壁 + 深黑）
    p.ell(cx, cy - 4, 30, 16, T("#263032"))
    p.ell(cx, cy - 4, 26, 13, T("#0A0D0E"))
    p.ell(cx, cy - 2, 24, 11, T("#050606"))
    # 内壁砖缝（上半部可见）
    for k in range(3):
        p.ell(cx, cy - 4 + k, 29 - k, 15 - k, T("#3A4446"), 0)
    # 井口上的碎石 / 枯叶 / 苔
    for (dx, dy, c) in ((-12, -2, "#2E4A3C"), (-10, 1, "#587F66"), (15, 0, "#2A3639"), (8, -6, "#1E3426")):
        p.ell(cx + dx, cy + dy, 3.0, 1.8, T(c))
    p.p(cx - 14, cy - 2, T("#6A8388"))
    # 井栏外沿高光（左上）
    for i in range(14):
        a = math.pi + i * 0.11
        p.p(cx + math.cos(a) * 42, cy - 4 + math.sin(a) * 24, T("#8C9A9C"), 200)
        p.p(cx + math.cos(a) * 43, cy - 2 + math.sin(a) * 25, T("#263032"), 200)
    # 井台石板（井周围一圈铺地）
    for i, (dx, dy, rw, rh) in enumerate(((-50, 12, 14, 4), (-34, 20, 16, 4), (-6, 24, 16, 4), (22, 22, 14, 4), (46, 12, 12, 4),
                                          (52, 2, 8, 4), (-52, 2, 8, 3))):
        p.ell(cx + dx, cy + dy, rw, rh, T("#263032"))
        p.ell(cx + dx, cy + dy - 1, rw - 1, rh - 1, T("#3A4446"))
        p.p(cx + dx - 3, cy + dy - 2, T("#7C8683"), 180)
    # 井栏上的裂纹
    p.pline([(cx - 30, cy + 2), (cx - 24, cy + 6), (cx - 26, cy + 11), (cx - 20, cy + 14)], T("#0C1113"), 1)
    p.pline([(cx + 28, cy - 12), (cx + 32, cy - 7), (cx + 30, cy - 2)], T("#0C1113"), 1)
    # 青苔（井沿阴面）
    for (dx, dy) in ((30, 8), (35, 4), (-34, 4), (-38, 8), (12, 16), (-10, 17)):
        for k in range(5):
            p.p(cx + dx + k * 1.4 - 3, cy + dy + (k % 2), T("#2E4A3C") if k % 2 else T("#4E7F59"), 220)
    # 辘轳木架（立柱 + 横轴 + 摇把 + 断绳）
    # 右立柱（在井后）
    rx, top = cx + 30, cy - 74
    p.rect(rx - 5, top + 10, rx + 5, cy + 2, T("#2A2018"))
    p.vline(rx - 4, top + 10, cy + 2, T("#6B4E36"), 2)
    p.vline(rx + 3, top + 10, cy + 2, T("#14100C"), 2)
    p.rect(rx - 7, cy - 4, rx + 7, cy + 4, T("#3A4446"))
    p.hline(rx - 6, rx + 6, cy - 4, T("#7C8683"), 1)
    # 木纹节疤
    for yy in (top + 22, top + 40, top + 56):
        p.ell(rx, yy, 2.0, 2.6, T("#14100C"))
        p.p(rx - 1, yy - 1, T("#82603F"))
    # 斜撑（柱到井台）
    p.line(rx - 4, top + 36, rx - 22, cy + 4, T("#2A2018"), 4)
    p.line(rx - 4, top + 35, rx - 22, cy + 3, T("#57402D"), 1)
    # 横轴（辘轳滚筒，粗木）
    ay = top + 18
    p.rect(cx - 26, ay - 5, rx + 4, ay + 5, T("#3A2A1C"))
    p.hline(cx - 26, rx + 4, ay - 5, T("#82603F"), 2)
    p.hline(cx - 26, rx + 4, ay - 3, T("#57402D"), 1)
    p.hline(cx - 26, rx + 4, ay + 4, T("#140C0C"), 2)
    # 滚筒上缠的绳（细麻绳）
    for xx in range(int(cx) - 20, int(rx) - 2, 3):
        p.vline(xx, ay - 4, ay + 4, T("#B5A27A") if (xx // 3) % 2 else T("#8C7A5A"), 2)
        p.p(xx, ay + 4, T("#6B5433"))
    # 轴的铁箍
    for xx in (cx - 24, cx + 8):
        p.vline(xx, ay - 5, ay + 5, T("#55646A"), 2)
        p.p(xx, ay - 5, T("#93ADB2"))
    # 左侧轴端铁箍
    p.ell(cx - 27, ay, 3.0, 4.4, T("#3A4446"))
    p.p(cx - 28, ay - 1, T("#8C9A9C"))
    # 摇把（右侧，曲柄）
    hx_, hy_ = rx + 2, ay
    p.line(hx_, hy_, hx_ + 10, hy_ - 6, T("#3A2A1C"), 4)
    p.line(hx_ + 1, hy_ - 1, hx_ + 10, hy_ - 6, T("#82603F"), 1)
    p.line(hx_ + 10, hy_ - 6, hx_ + 10, hy_ - 18, T("#3A2A1C"), 4)
    p.line(hx_ + 9, hy_ - 6, hx_ + 9, hy_ - 18, T("#82603F"), 1)
    p.ell(hx_ + 10, hy_ - 20, 3.0, 4.0, T("#463426"))
    p.p(hx_ + 9, hy_ - 21, T("#8A6C42"))
    # 断绳（从滚筒垂下，断口散开）
    for k in range(18):
        p.p(cx - 6 + math.sin(k * 0.4) * 1.2, ay + 5 + k, T("#B5A27A") if k % 3 else T("#8C7A5A"), 230)
        if k % 4 == 0:
            p.p(cx - 5 + math.sin(k * 0.4) * 1.2, ay + 5 + k, T("#6B5433"))
    ry0 = ay + 23
    for k in (-2, 0, 2, 4):
        p.pline([(cx - 6, ry0), (cx - 6 + k * 0.6, ry0 + 5), (cx - 7 + k, ry0 + 9)], T("#B5A27A") if k % 2 else T("#8C7A5A"), 1)
    # 井口悬着的木桶（半空，破）
    bx, by = cx - 8, cy - 6
    p.line(cx - 6, ay + 5, bx, by - 12, T("#B5A27A"), 1)
    p.poly([(bx - 8, by - 12), (bx + 8, by - 12), (bx + 6, by + 2), (bx - 6, by + 2)], T("#3A2A1C"))
    p.poly([(bx - 7, by - 11), (bx + 2, by - 11), (bx + 1, by + 1), (bx - 5, by + 1)], T("#6B4E36"))
    for yy in (by - 8, by - 2):
        p.hline(bx - 8, bx + 8, yy, T("#2A2018"), 1)
        p.p(bx - 6, yy, T("#C9A14A"))
    p.ell(bx, by - 12, 8.4, 2.6, T("#14100C"))
    p.ell(bx, by - 12, 7.2, 1.8, T("#0A0D0E"))
    # 桶的破口 / 缺板
    p.poly([(bx + 2, by - 11), (bx + 8, by - 11), (bx + 6, by - 5)], T("#0A0D0E"))
    p.p(bx + 7, by - 3, T("#8C2F32"))
    # 井绳挂钩
    p.ell(bx, by - 14, 1.8, 1.8, T("#55646A"))
    # 井边枯草
    for i in range(7):
        gx = cx - 44 + i * 15
        for k in range(4):
            p.pline([(gx, cy + 19), (gx - 2 + k * 1.4, cy + 8 + (k % 2) * 2)], T("#7A6A45") if k % 2 else T("#5A4C2E"), 1)
    p.outline(T("#0A0D0E"))
    return p


def make_tree_huai():
    """老槐树：352×352，脚点 (176, 304)。粗壮虬曲树干、多团树冠（冷青灰绿多层受光）、垂挂红布条、树洞、树根。"""
    W, H = 352, 352
    p = Pix(W, H)
    cx, foot = 176, 304
    import random
    rng = random.Random(3030)
    # 树下接触影（只压树根附近，不再铺到路面的大投影椭圆）
    p.ell(cx, foot + 5, 54, 12, (0, 0, 0), 90)
    p.ell(cx, foot + 4, 38, 9, (0, 0, 0), 60)
    # 树根（虬结外扩）
    for s, ln in ((-1, 86), (1, 90)):
        for k in range(3):
            pts = [(cx + s * (20 + k * 8), foot - 14 + k * 3), (cx + s * (44 + k * 10), foot - 4 + k * 5),
                   (cx + s * (ln - k * 14), foot + 8 + k * 2), (cx + s * (ln - k * 14 + 6), foot + 12 + k * 2)]
            p.pline(pts, T("#2A2018"), 9 - k * 2)
            p.pline([(x, y - 2) for x, y in pts], T("#57402D"), 2)
            p.pline([(x, y + 2) for x, y in pts], T("#140C0C"), 2)
    # 主干（上细下粗，略扭）
    trunk_pts = [(cx - 32, foot + 2), (cx - 26, foot - 40), (cx - 20, foot - 90), (cx - 12, foot - 140),
                 (cx + 6, foot - 146), (cx + 16, foot - 96), (cx + 24, foot - 44), (cx + 34, foot + 2)]
    p.poly(trunk_pts, T("#3A2A1C"))
    # 树干明暗：左侧受光
    p.poly([(cx - 32, foot + 2), (cx - 26, foot - 40), (cx - 20, foot - 90), (cx - 12, foot - 140),
            (cx - 2, foot - 142), (cx - 8, foot - 90), (cx - 10, foot - 40), (cx - 12, foot + 2)], T("#6B4E36"))
    p.poly([(cx - 28, foot - 4), (cx - 24, foot - 40), (cx - 18, foot - 86), (cx - 12, foot - 130),
            (cx - 6, foot - 132), (cx - 12, foot - 86), (cx - 16, foot - 40), (cx - 18, foot - 4)], T("#8A6C42"), 170)
    # 右侧暗面
    p.poly([(cx + 8, foot - 140), (cx + 16, foot - 96), (cx + 24, foot - 44), (cx + 34, foot + 2),
            (cx + 12, foot + 2), (cx + 10, foot - 50), (cx + 8, foot - 100)], T("#1E1711"), 200)
    # 树皮纹（竖向扭曲沟纹）
    for i in range(11):
        x0 = cx - 26 + i * 5 + rng.randint(-1, 1)
        y0 = foot - rng.randint(10, 60)
        ys = y0
        pts = [(x0, y0)]
        for k in range(rng.randint(6, 12)):
            x0 += rng.uniform(-1.6, 1.6) + (1 if i > 5 else -0.3)
            ys -= rng.uniform(3, 6)
            pts.append((x0, ys))
        p.pline(pts, T("#140C0C") if i % 2 else T("#57402D"), 2 if i % 2 == 0 else 1, 200)
        if i % 3 == 0:
            p.pline([(x + 1, y) for x, y in pts], T("#82603F"), 1, 150)
    # 树洞（可藏物），位于干中部偏右
    ty = foot - 88
    p.ell(cx + 8, ty, 11, 17, T("#0C0A08"))
    p.ell(cx + 8, ty - 1, 8.6, 14, T("#050505"))
    p.arc = None
    # 树洞边缘木纹环
    for k in range(8):
        a = math.tau * k / 8
        p.p(cx + 8 + math.cos(a) * 12, ty + math.sin(a) * 18, T("#82603F"), 220)
        p.p(cx + 8 + math.cos(a) * 13, ty + math.sin(a) * 19, T("#14100C"), 200)
    # 树洞里的红布包裹
    p.rect(cx + 4, ty + 10, cx + 12, ty + 16, T("#7A2024"))
    p.hline(cx + 4, cx + 12, ty + 10, T("#C25A56"), 1)
    p.hline(cx + 5, cx + 11, ty + 13, T("#C9A14A"), 1)
    # 树瘤
    p.ell(cx - 12, foot - 56, 8, 6, T("#3A2A1C"))
    p.ell(cx - 13, foot - 57, 5.6, 4.0, T("#6B4E36"))
    p.ell(cx - 14, foot - 58, 2.6, 1.8, T("#8A6C42"))
    p.ell(cx - 11, foot - 55, 3.0, 2.0, T("#140C0C"))
    # 根部青苔
    for k in range(14):
        mx = cx - 54 + k * 8 + rng.randint(-3, 3)
        p.ell(mx, foot + rng.randint(-4, 4), rng.uniform(3, 6), rng.uniform(1.5, 3), [T("#2E4A3C"), T("#3F6350"), T("#1E3426")][k % 3], 220)
        p.p(mx - 1, foot - 2, T("#7FA083"), 170)
    # 主枝（向四方伸展，分叉）
    branches = [
        [(cx - 4, foot - 124), (cx - 44, foot - 156), (cx - 82, foot - 178), (cx - 110, foot - 198)],
        [(cx + 4, foot - 128), (cx + 40, foot - 148), (cx + 78, foot - 166), (cx + 110, foot - 176)],
        [(cx - 6, foot - 140), (cx - 18, foot - 184), (cx - 36, foot - 218), (cx - 62, foot - 244)],
        [(cx + 6, foot - 142), (cx + 20, foot - 180), (cx + 40, foot - 214), (cx + 58, foot - 236)],
        [(cx - 64, foot - 170), (cx - 90, foot - 162), (cx - 116, foot - 152)],
        [(cx + 64, foot - 160), (cx + 92, foot - 154), (cx + 120, foot - 146)],
        [(cx - 8, foot - 176), (cx + 4, foot - 206), (cx + 16, foot - 236)],
    ]
    for br in branches:
        w_ = 10
        p.pline(br, T("#2A2018"), w_)
        p.pline([(x, y - 2) for x, y in br], T("#57402D"), max(2, w_ - 5))
        p.pline([(x, y - 3) for x, y in br], T("#8A6C42"), 1, 170)
        p.pline([(x, y + 3) for x, y in br], T("#140C0C"), 2)
    # 树冠：多团叠层（暗底 → 中间 → 受光 → 高光叶簇）
    # 坐标相对 (cx, foot)
    blobs = [
        (-106, -190, 60, 38, 0), (-52, -218, 68, 44, 1), (12, -230, 74, 48, 2), (74, -216, 66, 44, 1),
        (116, -182, 55, 36, 0), (-118, -160, 46, 30, 0), (128, -152, 42, 28, 0), (-36, -178, 60, 38, 0),
        (46, -184, 60, 38, 1), (0, -196, 62, 40, 0), (-80, -150, 42, 27, 2), (82, -152, 42, 27, 2),
        (-14, -256, 44, 25, 2), (40, -250, 38, 23, 1), (-130, -196, 34, 23, 1),
    ]
    # 底层暗色大团
    for (dx, dy, rx, ry, lvl) in blobs:
        p.ell(cx + dx, foot + dy + 6, rx + 4, ry + 4, T("#0E1A16"), 235)
    # 中间色
    for (dx, dy, rx, ry, lvl) in blobs:
        base = [T("#1D3329"), T("#223D2F"), T("#284634")][lvl]
        p.ell(cx + dx, foot + dy, rx, ry, base)
    # 受光叶团（左上偏移）
    for (dx, dy, rx, ry, lvl) in blobs:
        if lvl >= 1:
            p.ell(cx + dx - rx * 0.18, foot + dy - ry * 0.3, rx * 0.72, ry * 0.62, T("#35594A") if lvl == 1 else T("#3F6B56"))
    # 高光叶簇（很多小亮叶点，零散分布在上半受光面）
    leaf_cols = [T("#587F66"), T("#6E9A7C"), T("#8FC0A0"), T("#A8D2B4"), T("#3F6B56")]
    for i in range(900):
        (dx, dy, rx, ry, lvl) = blobs[rng.randint(0, len(blobs) - 1)]
        aa = rng.uniform(0, math.tau)
        rr = rng.random() ** 0.6
        lx = cx + dx + math.cos(aa) * rx * rr
        ly = foot + dy + math.sin(aa) * ry * rr
        # 受光偏左上：y 偏上的更容易亮
        light_bias = (foot + dy - ly) / ry * 0.5 + 0.4
        ci = rng.randint(0, 2) + (1 if light_bias > 0.5 else 0)
        c = leaf_cols[min(ci + 1, len(leaf_cols) - 1)]
        if rng.random() < 0.55:
            p.ell(lx, ly, rng.uniform(2.0, 4.2), rng.uniform(1.2, 2.4), c, 220)
            if rng.random() < 0.4:
                p.p(lx - 1, ly - 1, T("#B7DCC2"), 180)
    # 深色叶隙（藤蔓/阴影）
    for i in range(160):
        (dx, dy, rx, ry, lvl) = blobs[rng.randint(0, len(blobs) - 1)]
        aa = rng.uniform(0.2, 2.8)
        rr = rng.uniform(0.35, 1.0)
        lx = cx + dx + math.cos(aa) * rx * rr
        ly = foot + dy + math.sin(aa) * ry * rr
        p.ell(lx, ly, rng.uniform(2, 5), rng.uniform(1.2, 2.4), T("#0C1512"), 200)
    # 树冠间露出的枝（穿插）
    for br in (branches[1], branches[4], branches[5]):
        p.pline(br, T("#2A2018"), 4, 200)
        p.pline([(x, y - 1) for x, y in br], T("#57402D"), 1, 180)
    # 红布条（垂挂，带符字）
    ribbons = [(-88, -162, 44), (-38, -190, 50), (16, -198, 58), (66, -180, 42), (102, -158, 36), (-8, -232, 32), (48, -226, 28)]
    for i, (dx, dy, ln) in enumerate(ribbons):
        x0 = cx + dx
        y0 = foot + dy
        # 系绳结
        p.ell(x0, y0, 3.0, 2.6, T("#8C2F32"))
        p.p(x0 - 1, y0 - 1, T("#C25A56"))
        # 飘带（两片，随风弯曲）
        pts_l = [(x0, y0 + 2), (x0 - 3, y0 + ln * 0.3), (x0 - 1, y0 + ln * 0.62), (x0 - 4, y0 + ln)]
        pts_r = [(x0 + 3, y0 + 2), (x0 + 6, y0 + ln * 0.28), (x0 + 5, y0 + ln * 0.58), (x0 + 8, y0 + ln * 0.86)]
        p.pline(pts_l, T("#611E22"), 4)
        p.pline([(x - 0.5, y) for x, y in pts_l], T("#A84142"), 1)
        p.pline(pts_r, T("#4B171A"), 3)
        p.pline([(x - 0.4, y) for x, y in pts_r[:3]], T("#8C2F32"), 1)
        # 布条上的符字（金色/月白点线）
        for k in range(4):
            yy = y0 + 8 + k * (ln / 6)
            p.hline(x0 - 2, x0 + 4, int(yy), T("#DDBB78") if k % 2 else T("#B4BCBC"), 1, 190)
            p.p(x0 + (k % 3) - 1, yy + 1, T("#DDBB78"), 190)
        p.p(x0 + 8, y0 + ln * 0.86, T("#C25A56"))
        p.p(x0 - 4, y0 + ln, T("#C25A56"))
        # 流苏
        for k in range(3):
            p.pline([(x0 - 4, y0 + ln), (x0 - 5 + k * 2, y0 + ln + 5 + k)], T("#C25A56"), 1)
    # 树冠光斑（透过叶隙的暖光点）
    for i in range(26):
        (dx, dy, rx, ry, lvl) = blobs[rng.randint(2, 5)]
        lx = cx + dx + rng.uniform(-rx * 0.6, rx * 0.6)
        ly = foot + dy + rng.uniform(-ry * 0.6, ry * 0.6)
        p.ell(lx, ly, rng.uniform(1.5, 3.2), rng.uniform(1.0, 2.0), T("#F2D9A0"), 110)
        p.p(lx, ly - 1, T("#FFF3D0"), 150)
    p.outline(T("#0A0D0E"))
    return p


def make_pool_edge():
    """酒糟池池沿：400×300，中心 (200,150)。椭圆石砌池沿 + 木栈桥头 + 酒坛堆 + 苔，中心透明可直接叠水面。
    池内椭圆挖空（透明）由 alpha 实现。"""
    W, H = 400, 300
    p = Pix(W, H)
    cx, cy = 200, 150
    rx, ry = 164, 104
    # 外围石沿（外一圈大椭圆）
    p.ell(cx, cy, rx + 16, ry + 14, T("#0C1113"))
    p.ell(cx, cy, rx + 14, ry + 12, T("#2A3436"))
    p.ell(cx, cy - 1, rx + 12, ry + 11, T("#3D4C50"))
    p.ell(cx, cy - 2, rx + 6, ry + 6, T("#4E5C60"))
    p.ell(cx, cy - 2, rx - 2, ry - 2, T("#263032"))
    # 石沿块状分割（沿椭圆切线的小石）
    import random
    rng = random.Random(505)
    N = 46
    for i in range(N):
        a = math.tau * i / N
        sx = cx + math.cos(a) * (rx + 4)
        sy = cy - 2 + math.sin(a) * (ry + 2)
        # 石块
        nrm = math.atan2(math.sin(a), math.cos(a))
        p.ell(sx, sy, 10.5, 7.0, T("#2A3436"))
        p.ell(sx, sy - 1.2, 10.0, 6.4, [T("#4E5C60"), T("#55646A"), T("#43595E"), T("#5E6E72")][i % 4])
        # 受光
        p.ell(sx - 2, sy - 3, 6.0, 2.6, T("#7C8C8C"), 160)
        p.p(sx - 3, sy - 4, T("#A4B2B2"), 200)
        # 缝
        p.p(sx + 7, sy + 3, T("#0C1113"))
        p.p(sx - 8, sy + 3, T("#0C1113"))
        # 青苔（朝外偏下的一侧）
        if math.sin(a) > -0.1 and i % 3 == 0:
            for k in range(4):
                p.p(sx + rng.randint(-6, 6), sy + rng.randint(1, 5), T("#2E4A3C") if k % 2 else T("#4E7F59"), 220)
        # 湿痕
        if i % 4 == 1:
            p.p(sx + 2, sy + 2, T("#14191A"), 200)
            p.p(sx + 3, sy + 4, T("#0A0D0E"), 200)
    # 内侧池壁（深色 U 形可见面，下沿厚）
    # 先填内圈深色，最后再挖透明中心
    p.ell(cx, cy - 2, rx - 8, ry - 8, T("#0B0F10"))
    # 池内暗色（酒糟液面边），中心将被透明
    p.ell(cx, cy - 2, rx - 12, ry - 12, T("#1A2A26"))
    p.ell(cx, cy - 1, rx - 22, ry - 20, T("#203530"))
    # 液面边上的浮沫（酒糟渣）
    for i in range(40):
        a = rng.uniform(0, math.tau)
        rr = rng.uniform(0.78, 0.92)
        fx, fy = cx + math.cos(a) * (rx - 16) * rr, cy - 2 + math.sin(a) * (ry - 14) * rr
        p.ell(fx, fy, rng.uniform(2.6, 5.4), rng.uniform(1.4, 2.6), T("#C9A14A"), rng.randint(70, 150))
        if rng.random() < 0.5:
            p.p(fx - 1, fy - 1, T("#F0D9A6"), 170)
    # 木栈桥（右侧探入池中的木栈板）
    bx0, bx1 = cx + 30, cx + 190
    by0, by1 = cy - 30, cy + 16
    # 栈板（横条木板，透视）
    for k in range(4):
        yy = by0 + k * 12
        xa = bx0 + (bx1 - bx0) * (0.0 + k * 0.03)
        xb = bx1 - 18 + k * 6
        p.rect(xa, yy, xb, yy + 10, T("#2A2018"))
        p.rect(xa, yy, xb, yy + 2, T("#6B4E36"))
        p.rect(xa, yy + 1, xb, yy + 3, T("#8A6C42"), 130)
        p.hline(xa, xb, yy + 10, T("#140C0C"), 2)
        # 木纹
        for xx in range(int(xa) + 8, int(xb), 16):
            p.hline(xx, xx + 7, yy + 5, T("#1E1711"), 1, 180)
            p.p(xx + 3, yy + 4, T("#57402D"))
            p.p(xx + 11, yy + 8, T("#0C0A08"))
    # 栈桥立柱（插入池中，露出水面）
    for k in range(3):
        px = bx0 + 28 + k * 42
        p.rect(px - 4, by1 + 4, px + 4, by1 + 26, T("#1E1711"))
        p.vline(px - 3, by1 + 4, by1 + 26, T("#6B4E36"), 2)
        p.vline(px + 2, by1 + 4, by1 + 26, T("#0C0A08"), 2)
        p.ell(px, by1 + 27, 5, 2.4, T("#0B0F10"))
        p.hline(px - 4, px + 4, by1 + 12, T("#2A2018"), 1)
        p.p(px - 3, by1 + 12, T("#8A6C42"))
        # 水线青苔
        p.hline(px - 4, px + 4, by1 + 22, T("#2E4A3C"), 1)
    # 栈桥木桩系绳 + 挂的小酒旗
    px = bx0 + 112
    p.line(px, by0, px, by0 - 46, T("#2A2018"), 4)
    p.line(px - 1, by0, px - 1, by0 - 46, T("#6B4E36"), 1)
    p.rect(px + 1, by0 - 42, px + 24, by0 - 22, T("#7A2024"))
    p.rect(px + 1, by0 - 42, px + 24, by0 - 40, T("#B08D57"))
    p.hline(px + 3, px + 22, by0 - 24, T("#611E22"), 1)
    # 旗上「酒」字（像素化）
    gy = by0 - 38
    for (xx, yy, w_, h_) in ((px + 8, gy, 9, 1), (px + 11, gy, 1, 8), (px + 8, gy + 8, 8, 1), (px + 8, gy + 2, 1, 3), (px + 16, gy + 2, 1, 3), (px + 12, gy + 3, 6, 1), (px + 12, gy + 6, 6, 1)):
        p.rect(xx, yy, xx + w_, yy + h_, T("#E8E4D8"))
    p.p(px + 12, gy + 13, T("#C9A14A"))
    # 栈桥边的酒坛堆（左侧，三只）
    for (jx, jy, s) in ((cx - 150, cy + 40, 1.0), (cx - 118, cy + 46, 0.9), (cx - 138, cy + 14, 0.8)):
        # 影子
        p.ell(jx + 3, jy + 22 * s, 14 * s, 5 * s, (0, 0, 0), 150)
        # 坛身
        p.ell(jx, jy, 13 * s, 16 * s, T("#2A2018"))
        p.ell(jx - 1.2 * s, jy - 1, 11.4 * s, 14.4 * s, T("#5C4030"))
        p.ell(jx - 4 * s, jy - 4 * s, 6 * s, 8 * s, T("#8A5A3C"), 180)
        p.ell(jx - 7 * s, jy - 6 * s, 2.4 * s, 3.6 * s, T("#C99A6A"), 200)
        # 坛口红布 + 麻绳 + 封泥
        p.rect(jx - 7 * s, jy - 17 * s, jx + 7 * s, jy - 12 * s, T("#7A2024"))
        p.hline(jx - 7 * s, jx + 7 * s, jy - 17 * s, T("#C25A56"), 1)
        p.hline(jx - 8 * s, jx + 8 * s, jy - 12 * s, T("#B5A27A"), 2)
        p.ell(jx, jy - 19 * s, 6.4 * s, 2.6 * s, T("#D8C8A8"))
        p.ell(jx - 1, jy - 19.6 * s, 3.4 * s, 1.4 * s, T("#F6F0DC"))
        # 坛身红纸封条 + 「酒」字
        p.rect(jx - 3, jy - 8, jx + 3, jy + 5, T("#C9A14A"))
        p.hline(jx - 3, jx + 3, jy - 8, T("#8C6A2E"), 1)
        for (dx, dy, w_, h_) in ((-1, -5, 3, 1), (0, -5, 1, 4), (-1, -1, 3, 1), (-1, -3, 1, 2), (1, -3, 1, 2), (-1, 2, 3, 1)):
            p.rect(jx + dx, jy + dy, jx + dx + w_ - 1, jy + dy + h_ - 1, T("#611E22"))
        # 釉面高光
        p.p(jx - 8 * s, jy - 1, T("#E8D8B8"), 180)
        p.p(jx - 9 * s, jy + 1, T("#E8D8B8"), 120)
    # 池边零散酒糟渣 / 落叶 / 小石子
    for i in range(26):
        a = rng.uniform(0.15, 1.35) * math.pi
        rr = rng.uniform(0.95, 1.06)
        sx = cx + math.cos(a) * (rx + 8) * rr
        sy = cy + math.sin(a) * (ry + 8) * rr
        p.ell(sx, sy, rng.uniform(2, 4), rng.uniform(1, 2), [T("#C9A14A"), T("#8C6A2E"), T("#5A4C2E"), T("#6B4E36")][i % 4], 220)
    # 池边垂草
    for i in range(12):
        a = rng.uniform(0.1, 0.9) * math.pi
        gx = cx + math.cos(a) * (rx + 24)
        gy = cy + math.sin(a) * (ry + 16)
        for k in range(4):
            p.pline([(gx, gy), (gx - 2 + k * 1.6, gy - 8 - (k % 2) * 2)], T("#3F6350") if k % 2 else T("#587F66"), 1)
    # 中心挖空为半透明（池内交给 world 叠水面贴图）：内椭圆 alpha 置 0（保留池沿一圈不挖）
    arr = p.im.load()
    for y in range(H):
        for x in range(W):
            dx = (x - cx) / (rx - 26)
            dy = (y - (cy - 2)) / (ry - 24)
            if dx * dx + dy * dy <= 1.0:
                r_, g_, b_, a_ = arr[x, y]
                if a_ > 0:
                    arr[x, y] = (r_, g_, b_, 0)
    # 只在外轮廓加描边（内孔不算外轮廓；outline 会给内孔也描，先描外边再挖孔）
    # 重新构图：用 outline 前先把内孔恢复不透明暗色，outline 后再挖
    return p


def make_scarecrow_prop():
    """田埂假人：64×96，脚点 (32, 88)。细长木架 + 旧衣 + 破斗笠 + 草臂。"""
    W, H = 64, 96
    p = Pix(W, H)
    cx = 32
    # 地面阴影 / 土堆
    p.ell(cx + 4, 88, 14, 3.6, (0, 0, 0), 140)
    p.ell(cx + 2, 86, 9, 2.6, T("#2A3029"))
    # 木桩
    p.rect(cx - 2, 66, cx + 2, 88, T("#2A2018"))
    p.vline(cx - 1, 66, 88, T("#6B4E36"), 1)
    # 横木架
    p.line(cx - 22, 50, cx + 23, 53, T("#2A2018"), 4)
    p.line(cx - 22, 49, cx + 23, 52, T("#57402D"), 1)
    # 草束手臂
    import random
    rng = random.Random(9)
    for side in (-1, 1):
        ox = cx + side * 23
        oy = 51 + (1.5 if side > 0 else 0)
        for i in range(9):
            ang = rng.uniform(-0.7, 0.7) + (0.35 if side > 0 else -0.35)
            ln = rng.randint(5, 10)
            for k in range(ln):
                p.p(ox + side * k * 0.5 + math.sin(ang) * k * 0.4, oy + math.cos(ang) * k * 0.7, [T("#C9A14A"), T("#7A6034"), T("#F0D9A6")][i % 3], 230)
        p.vline(ox - side * 2, oy - 4, oy + 4, T("#A88654"), 2)
    # 破衣（旧灰蓝短褂，补丁）
    p.poly([(cx - 13, 49), (cx + 13, 50), (cx + 15, 66), (cx + 7, 70), (cx + 2, 66), (cx - 5, 72), (cx - 11, 68), (cx - 15, 66)], T("#1E2426"))
    p.poly([(cx - 12, 50), (cx + 12, 51), (cx + 13, 64), (cx + 6, 68), (cx + 1, 64), (cx - 5, 69), (cx - 10, 66), (cx - 13, 64)], T("#3E4A4C"))
    for yy in range(53, 68, 3):
        p.hline(cx - 12, cx + 13, yy, T("#1E2426"), 1, 100)
    for xx in range(cx - 10, cx + 13, 4):
        p.vline(xx, 52, 68, T("#1E2426"), 1, 60)
    # 破洞露草
    for (hx_, hy_, r_) in ((cx + 6, 57, 3.4), (cx - 6, 61, 3.0)):
        p.ell(hx_, hy_, r_, r_, T("#0B0908"))
        for k in range(5):
            p.p(hx_ - r_ + k, hy_ + (k % 2) - 0.5, T("#C9A14A"), 230)
    # 补丁
    p.rect(cx - 9, 54, cx - 4, 58, T("#4A3A28"))
    p.p(cx - 9, 54, T("#82603F"))
    p.p(cx - 6, 58, T("#C9A14A"), 180)
    # 红布条
    p.poly([(cx + 11, 50), (cx + 17, 51), (cx + 18, 60), (cx + 14, 62), (cx + 12, 54)], T("#611E22"))
    p.line(cx + 14, 52, cx + 15, 60, T("#A84142"), 1)
    # 草裙
    for k in range(8):
        xx = cx - 9 + k * 2.4
        for j in range(rng.randint(3, 6)):
            p.p(xx + rng.uniform(-1, 1), 69 + j, [T("#C9A14A"), T("#7A6034"), T("#F0D9A6")][k % 3], 220)
    # 头：麻布头 + 破斗笠 + 缝线眼
    hy = 36
    p.ell(cx, hy, 8.2, 8.6, T("#57492F"))
    p.ell(cx, hy - 0.4, 7.6, 7.8, T("#8C7A5A"))
    p.ell(cx - 2.4, hy - 3.4, 3.6, 3.6, T("#B5A27A"), 150)
    p.hline(cx - 6, cx + 6, hy + 2, T("#57492F"), 1, 100)
    # 扣子眼
    p.ell(cx - 3.4, hy, 1.8, 2.0, T("#1B1712"))
    p.ell(cx + 3.4, hy, 1.8, 2.0, T("#1B1712"))
    p.p(cx - 3.4, hy, T("#8C7A4A")); p.p(cx + 3.4, hy, T("#8C7A4A"))
    # 歪嘴缝线
    p.pline([(cx - 4, hy + 5), (cx - 1, hy + 4), (cx + 3, hy + 6)], T("#2A2018"), 1)
    # 斗笠
    p.poly([(cx - 15, hy - 7), (cx - 4, hy - 16), (cx + 5, hy - 16), (cx + 15, hy - 8), (cx + 11, hy - 6), (cx - 11, hy - 6)], T("#57492F"))
    p.poly([(cx - 13, hy - 8), (cx - 3, hy - 15), (cx + 4, hy - 15), (cx + 13, hy - 8), (cx + 10, hy - 7), (cx - 10, hy - 7)], T("#A8916A"))
    for k in range(-4, 5):
        p.line(cx + k * 2.6, hy - 14, cx - 11, hy - 7.6, T("#6B5A3A"), 1, 170)
    p.hline(cx - 11, cx + 11, hy - 7.2, T("#8C7A5A"), 1)
    p.ell(cx, hy - 16.2, 1.6, 1.2, T("#A88654"))
    # 笠下散草
    for k in range(5):
        p.pline([(cx - 7 + k * 3, hy - 6.4), (cx - 8 + k * 3.4, hy - 3 + (k % 2))], T("#C9A14A") if k % 2 else T("#7A6034"), 1)
    p.outline(T("#0A0D0E"))
    return p


def make_note_scroll():
    """纸条：48×48 中心。泛黄宣纸卷，卷边、折痕、字迹（墨点行列）、朱砂印、细绳。"""
    W = H = 48
    p = Pix(W, H)
    # 投影
    p.rect(6, 8, 43, 43, (0, 0, 0), 110)
    p.rect(5, 6, 41, 40, (0, 0, 0), 110)
    # 纸身（微微倾斜的纸页，卷角）
    paper = [(7, 7), (40, 5), (43, 37), (35, 42), (9, 40)]
    p.poly(paper, T("#5A5440"))
    p.poly([(7, 6), (39, 4), (41, 36), (33, 40), (9, 38)], T("#C9B98A"))
    p.poly([(8, 6), (38, 4), (39, 20), (8, 22)], T("#DCD0A8"))
    # 纸纹（斑驳 + 泛黄边）
    import random
    rng = random.Random(88)
    for i in range(26):
        p.p(rng.randint(9, 39), rng.randint(6, 38), [T("#B5A27A"), T("#E8DFC0"), T("#A8966C")][i % 3], rng.randint(60, 130))
    # 上下卷轴木杆
    for (x0, y0, x1, y1) in ((3, 6, 42, 3), (6, 41, 45, 37)):
        p.pline([(x0, y0), (x1, y1)], T("#3A2A1C"), 4)
        p.pline([(x0 + 1, y0 - 1), (x1 - 1, y1 - 2)], T("#82603F"), 1)
        p.ell(x0, y0, 2.0, 2.2, T("#B08D57")); p.p(x0, y0 - 1, T("#F0D9A6"))
        p.ell(x1, y1, 2.0, 2.2, T("#8A6C42")); p.p(x1, y1 - 1, T("#DDBB78"))
    # 折痕
    p.pline([(10, 18), (24, 17), (39, 16)], T("#A8966C"), 1, 160)
    p.pline([(10, 28), (25, 27), (40, 26)], T("#A8966C"), 1, 140)
    # 字迹（墨点行列，模拟小楷）
    for row in range(5):
        yy = 12 + row * 4
        for col in range(6):
            if row == 4 and col > 3:
                continue
            xx = 12 + col * 4
            c = T("#1B1A16") if rng.random() < 0.8 else T("#3A3830")
            p.p(xx, yy, c, 230)
            p.p(xx + 1, yy, c, 200)
            if rng.random() < 0.45:
                p.p(xx, yy + 1, c, 190)
            if rng.random() < 0.3:
                p.p(xx + 2, yy + 1, c, 150)
    # 朱砂印（右下）
    p.rect(30, 27, 38, 35, T("#8C2F32"), 230)
    p.rect(31, 28, 37, 34, T("#C9B98A"))
    p.hline(32, 36, 29, T("#8C2F32")); p.vline(34, 28, 34, T("#8C2F32"))
    p.hline(32, 36, 32, T("#8C2F32")); p.hline(32, 36, 33, T("#611E22"))
    p.p(33, 30, T("#8C2F32")); p.p(35, 31, T("#8C2F32"))
    # 漏印缺口
    p.p(37, 34, T("#C9B98A")); p.p(31, 33, T("#C9B98A"))
    # 卷角（右上角卷起露背）
    p.poly([(39, 4), (41, 2), (41, 9), (36, 10)], T("#E8DFC0"))
    p.line(39, 5, 37, 10, T("#A8966C"), 1)
    # 左下破角
    p.poly([(9, 38), (7, 42), (13, 41)], T("#C9B98A"))
    p.line(9, 38, 8, 41, T("#A8966C"), 1)
    p.outline(T("#0A0D0E"))
    return p


def make_lantern_prop():
    """灯笼：48×64，顶心 (24, 6)。红纸灯笼 + 金盖 + 流苏 + 挂绳（透明底）。"""
    W, H = 48, 64
    p = Pix(W, H)
    cx = 24
    # 绳
    p.line(cx, 0, cx, 7, T("#1E1711"), 2)
    p.p(cx, 3, T("#8C7A5A"))
    # 顶盖
    p.rect(cx - 7, 7, cx + 7, 12, T("#463426"))
    p.rect(cx - 6, 7, cx + 6, 9, T("#8A6C42"))
    p.hline(cx - 7, cx + 7, 12, T("#B08D57"), 1)
    p.p(cx - 5, 8, T("#F0D9A6")); p.p(cx + 5, 10, T("#2C2114"))
    # 提梁/环
    p.ell(cx, 4, 2.4, 2.4, T("#8A6C42"))
    p.ell(cx, 4, 1.2, 1.2, (0, 0, 0), 0)
    # 灯身（饱满椭圆，红纸 + 暖光内透）
    cy = 32
    p.ell(cx, cy, 16.5, 19.5, T("#3A1012"))
    p.ell(cx, cy, 15.0, 18.0, T("#7A2024"))
    p.ell(cx - 2, cy - 1, 10.0, 13.0, T("#A83534"))
    p.ell(cx - 1, cy + 1, 7.0, 10.0, T("#E0A458"), 150)
    p.ell(cx, cy + 1, 4.4, 6.0, T("#F2C77A"), 170)
    p.ell(cx - 5, cy - 6, 3.0, 4.6, T("#E07A5C"), 170)
    p.p(cx - 7, cy - 9, T("#FFE8C0"), 200)
    # 骨架（竖棱，随椭圆弯曲）
    for k in range(-4, 5):
        if k == 0:
            p.vline(cx, cy - 18, cy + 18, T("#4B171A"), 1, 130)
            continue
        xx = cx + k * 3.4
        half_h = 18.4 * math.sqrt(max(0.05, 1 - (k * 3.4 / 15.4) ** 2))
        p.vline(xx, cy - half_h, cy + half_h, T("#4B171A"), 1, 125)
    # 横箍
    for yy, w_ in ((cy - 11, 12.6), (cy, 15.0), (cy + 11, 12.6)):
        p.hline(cx - w_, cx + w_, yy, T("#4B171A"), 1, 130)
    # 灯身金边纹 + 中心字纹（「酒」形纹样）
    p.hline(cx - 8, cx + 8, cy - 14, T("#C9A14A"), 1, 180)
    p.hline(cx - 8, cx + 8, cy + 14, T("#C9A14A"), 1, 180)
    p.rect(cx - 3, cy - 5, cx + 3, cy + 6, T("#B08D57"), 120)
    p.hline(cx - 2, cx + 2, cy - 4, T("#F0D9A6"), 1)
    p.vline(cx, cy - 4, cy + 4, T("#F0D9A6"), 1)
    p.hline(cx - 2, cx + 2, cy + 1, T("#F0D9A6"), 1)
    # 底盖
    p.rect(cx - 7, 51, cx + 7, 56, T("#463426"))
    p.rect(cx - 6, 51, cx + 6, 53, T("#8A6C42"))
    p.hline(cx - 7, cx + 7, 56, T("#B08D57"), 1)
    # 流苏（金红穗）
    p.rect(cx - 3, 57, cx + 3, 59, T("#B08D57"))
    p.p(cx - 1, 57, T("#F0D9A6"))
    for k in range(-4, 5):
        ln = 11 - abs(k)
        p.pline([(cx + k * 0.9, 59), (cx + k * 1.1, 59 + ln), (cx + k * 0.8, 62 + ln * 0.4)], T("#C9A14A") if k % 2 else T("#8C2F32"), 1)
    p.p(cx, 63, T("#F0D9A6"))
    p.outline(T("#0A0D0E"))
    return p


def make_jar_wine():
    """酒坛：80×96，脚点居中 (40, 88)。灰褐陶坛、红布封口麻绳、黄纸「酒」封条、釉面高光、破损裂纹。"""
    W, H = 80, 96
    p = Pix(W, H)
    cx, foot = 40, 88
    p.ell(cx + 2, foot, 24, 6.0, (0, 0, 0), 140)
    # 坛身
    cy = 56
    p.ell(cx, cy, 26, 31, T("#1C130E"))
    p.ell(cx, cy, 24.4, 29.4, T("#3A2418"))
    p.ell(cx - 1, cy - 1, 22.0, 27.0, T("#5C3A26"))
    p.ell(cx - 6, cy - 4, 12.0, 16.0, T("#7C5236"), 170)
    # 高光
    p.ell(cx - 12, cy - 10, 3.2, 6.4, T("#C99A6A"), 170)
    p.p(cx - 13, cy - 16, T("#F0D9B8"), 200)
    p.ell(cx - 9, cy + 4, 1.8, 4.0, T("#B08D57"), 110)
    # 坛身釉色变化（下半暗、右侧反光）
    p.ell(cx + 12, cy + 8, 8.0, 14.0, T("#2A1810"), 140)
    p.p(cx + 16, cy + 2, T("#8C6A4A"), 110)
    p.p(cx + 16, cy + 4, T("#8C6A4A"), 90)
    # 陶坛肩部弦纹
    for yy, w_ in ((cy - 18, 17), (cy - 15, 19.5), (cy + 18, 20), (cy + 21, 18)):
        p.hline(cx - w_, cx + w_, yy, T("#2A1810"), 1, 170)
        p.hline(cx - w_ + 1, cx + w_ - 1, yy + 1, T("#8C6A4A"), 1, 90)
    # 环形纹带（回纹，腰下）
    for xx in range(int(cx) - 18, int(cx) + 16, 8):
        p.pline([(xx, cy + 8), (xx + 5, cy + 8), (xx + 5, cy + 5), (xx + 2, cy + 5), (xx + 2, cy + 11)], T("#A07E4C"), 1, 150)
    # 龟裂纹（右肩）
    p.pline([(cx + 10, cy - 14), (cx + 14, cy - 8), (cx + 12, cy - 2)], T("#1C130E"), 1, 200)
    p.p(cx + 14, cy - 8, T("#D8B890"), 150)
    # 坛颈
    p.rect(cx - 11, 20, cx + 11, 32, T("#2A1810"))
    p.rect(cx - 10, 20, cx + 8, 32, T("#4A2E1E"))
    p.vline(cx - 9, 21, 30, T("#7C5236"), 2)
    # 红布封口（荷叶边）
    p.poly([(cx - 16, 22), (cx - 13, 14), (cx - 4, 11), (cx + 5, 12), (cx + 14, 15), (cx + 17, 22), (cx + 12, 26), (cx + 5, 23), (cx - 3, 27), (cx - 10, 24)], T("#5C1618"))
    p.poly([(cx - 14, 21), (cx - 12, 15), (cx - 4, 12), (cx + 5, 13), (cx + 13, 16), (cx + 15, 21), (cx + 5, 20), (cx - 3, 23)], T("#8C2F32"))
    p.pline([(cx - 10, 15), (cx - 2, 13), (cx + 8, 14)], T("#C25A56"), 1)
    p.p(cx - 8, 15, T("#DA7C74")); p.p(cx - 1, 13, T("#DA7C74"))
    # 麻绳捆扎（两圈）
    p.hline(cx - 16, cx + 16, 22, T("#B5A27A"), 2)
    p.hline(cx - 15, cx + 15, 24, T("#7A6540"), 1)
    p.hline(cx - 17, cx + 17, 26, T("#B5A27A"), 2)
    p.hline(cx - 16, cx + 16, 28, T("#7A6540"), 1)
    for xx in range(int(cx) - 14, int(cx) + 16, 5):
        p.p(xx, 23, T("#5C4A2E")); p.p(xx + 2, 27, T("#5C4A2E"))
    # 绳结与垂绳
    p.ell(cx + 12, 26, 2.6, 2.6, T("#D0C09A"))
    p.p(cx + 11, 25, T("#F0E4C0"))
    p.pline([(cx + 12, 28), (cx + 15, 36), (cx + 13, 44)], T("#B5A27A"), 2)
    p.pline([(cx + 13, 28), (cx + 17, 34), (cx + 18, 40)], T("#8C7A5A"), 1)
    p.p(cx + 13, 44, T("#D0C09A")); p.p(cx + 18, 40, T("#B5A27A"))
    # 封口盖（顶面：陶盖 + 红布）
    p.ell(cx, 13, 12.5, 4.4, T("#3A1012"))
    p.ell(cx, 12, 11.0, 3.6, T("#8C2F32"))
    p.ell(cx - 2, 11, 6.0, 1.8, T("#C25A56"), 180)
    p.ell(cx, 12.6, 3.0, 1.2, T("#B08D57"))
    # 黄纸封条（正面，竖条 + 「酒」字）
    p.rect(cx - 7, 34, cx + 7, 60, T("#5A4A2E"))
    p.rect(cx - 6, 34, cx + 6, 58, T("#C9A14A"))
    p.rect(cx - 6, 34, cx + 6, 36, T("#8C6A2E"))
    p.hline(cx - 6, cx + 6, 58, T("#7A5A2A"), 1)
    # 「酒」字像素笔画（朱砂）
    gy = 39
    for (x0, y0, x1, y1) in ((cx - 4, gy, cx + 4, gy), (cx - 2, gy, cx - 3, gy + 3), (cx - 3, gy + 2, cx + 3, gy + 2),
                             (cx + 1, gy, cx + 1, gy + 4), (cx - 4, gy + 5, cx - 1, gy + 5), (cx - 4, gy + 5, cx - 4, gy + 10),
                             (cx - 4, gy + 9, cx - 1, gy + 9), (cx, gy + 7, cx + 3, gy + 7), (cx + 3, gy + 5, cx + 3, gy + 10),
                             (cx, gy + 11, cx + 3, gy + 11)):
        p.rect(x0, y0, x1, y1, T("#611E22"))
    # 朱印
    p.rect(cx + 1, 52, cx + 5, 56, T("#8C2F32"))
    p.p(cx + 3, 54, T("#C9A14A"))
    # 封条破损（右下撕角）
    p.poly([(cx + 6, 51), (cx + 6, 58), (cx + 1, 58)], T("#5C3A26"))
    # 坛底阴影与苔（脚边）
    p.hline(cx - 16, cx + 16, 84, T("#140C08"), 2, 200)
    for k in range(5):
        p.p(cx - 22 + k * 11, 88 - (k % 2), T("#2E4A3C"), 200)
    p.outline(T("#0A0D0E"))
    return p


def make_basket():
    """竹篓：72×64，脚点居中 (36, 58)。竹编篓、粗绳耳、篓里露出的布卷/葫芦。"""
    W, H = 72, 64
    p = Pix(W, H)
    cx, foot = 36, 58
    p.ell(cx + 1, foot, 22, 5.0, (0, 0, 0), 140)
    # 篓内物件（先画，被篓口遮）
    p.ell(cx - 7, 22, 8.0, 11.0, T("#B08D57"))  # 葫芦
    p.ell(cx - 7, 15, 4.6, 4.6, T("#B08D57"))
    p.ell(cx - 9, 21, 3.0, 5.0, T("#F0D9A6"), 190)
    p.p(cx - 7, 10, T("#463426")); p.p(cx - 7, 12, T("#8C2F32"))
    p.rect(cx + 2, 14, cx + 13, 26, T("#D8D2C2"))  # 布卷
    p.hline(cx + 2, cx + 13, 17, T("#9A9688"), 1)
    p.hline(cx + 2, cx + 13, 20, T("#8C2F32"), 1)
    p.p(cx + 4, 15, T("#F6F3EA"))
    # 篓口（椭圆，粗竹圈）
    p.ell(cx, 26, 23.0, 7.0, T("#3A2A1C"))
    p.ell(cx, 25, 22.0, 6.0, T("#8A6C42"))
    p.ell(cx, 25.4, 18.6, 4.6, T("#2A2018"))
    for k in range(10):
        a = math.tau * k / 10
        p.ell(cx + math.cos(a) * 22, 25 + math.sin(a) * 6, 3.4, 2.0, T("#A07E4C"))
        p.p(cx + math.cos(a) * 21, 24 + math.sin(a) * 5.4, T("#DDBB78"))
    # 篓身（上宽下窄，竹编横竖纹）
    body = [(cx - 22, 27), (cx + 22, 27), (cx + 17, 55), (cx + 12, 59), (cx - 12, 59), (cx - 17, 55)]
    p.poly(body, T("#2A2018"))
    p.poly([(cx - 21, 28), (cx + 21, 28), (cx + 16, 55), (cx + 11, 58), (cx - 11, 58), (cx - 16, 55)], T("#7A5A34"))
    # 竹编：竖篾条
    for k in range(-5, 6):
        x_top = cx + k * 3.8
        x_bot = cx + k * 2.8
        p.line(x_top, 29, x_bot, 57, T("#4A341E") if k % 2 else T("#9A744C"), 2)
        p.line(x_top + 1, 29, x_bot + 1, 57, T("#C9A14A") if k % 2 == 0 else T("#5C3F22"), 1, 170)
    # 横篾条（交错压一挑一）
    for row, yy in enumerate(range(32, 58, 4)):
        w_ = 20 - row * 0.9
        p.hline(cx - w_, cx + w_, yy, T("#B08D57") if row % 2 else T("#4A341E"), 1, 220)
        p.hline(cx - w_, cx + w_, yy + 1, T("#1E140C"), 1, 120)
        for k in range(-5, 6):
            if (k + row) % 2 == 0:
                p.p(cx + k * 3.3, yy, T("#F0D9A6"), 180)
            else:
                p.p(cx + k * 3.3, yy, T("#140C08"), 170)
    # 右侧阴影、左侧受光
    p.poly([(cx + 8, 28), (cx + 21, 28), (cx + 16, 55), (cx + 11, 58), (cx + 6, 58), (cx + 9, 44)], T("#140C08"), 110)
    p.poly([(cx - 21, 28), (cx - 14, 28), (cx - 16, 55), (cx - 12, 57), (cx - 17, 54)], T("#E8C890"), 70)
    # 篓口绳耳（两侧弧形提手）
    for s in (-1, 1):
        pts = [(cx + s * 20, 26), (cx + s * 24, 18), (cx + s * 22, 12), (cx + s * 18, 22)]
        p.pline(pts, T("#8C7A5A"), 3)
        p.pline([(x - 0.5, y - 1) for x, y in pts], T("#D0C09A"), 1)
    p.pline([(cx - 18, 12), (cx, 9), (cx + 18, 12)], T("#A88654"), 2)
    p.pline([(cx - 18, 11), (cx, 8), (cx + 18, 11)], T("#E8D8B8"), 1, 180)
    # 底部竹圈
    p.hline(cx - 13, cx + 13, 58, T("#3A2A1C"), 3)
    p.hline(cx - 12, cx + 12, 59, T("#8A6C42"), 1)
    p.outline(T("#0A0D0E"))
    return p


def make_stump():
    """枯树桩：128×96，脚点居中 (64, 84)。断面年轮、树皮、根部、树舌蘑菇、苔。"""
    W, H = 128, 96
    p = Pix(W, H)
    cx, foot = 64, 84
    import random
    rng = random.Random(66)
    p.ell(cx + 4, foot + 4, 50, 11, (0, 0, 0), 135)
    # 根部外扩
    for s in (-1, 1):
        pts = [(cx + s * 24, foot - 14), (cx + s * 36, foot - 4), (cx + s * 50, foot + 4)]
        p.pline(pts, T("#2A2018"), 9)
        p.pline([(x, y - 2) for x, y in pts], T("#6B4E36"), 2)
        p.pline([(x, y + 3) for x, y in pts], T("#140C0C"), 2)
    # 桩身
    p.poly([(cx - 34, 30), (cx + 34, 30), (cx + 40, foot - 4), (cx + 28, foot + 2), (cx - 26, foot + 2), (cx - 40, foot - 4)], T("#2A2018"))
    p.poly([(cx - 32, 32), (cx + 10, 32), (cx + 12, foot), (cx - 26, foot), (cx - 38, foot - 8)], T("#57402D"))
    p.poly([(cx + 12, 32), (cx + 34, 32), (cx + 40, foot - 4), (cx + 28, foot + 2), (cx + 12, foot + 2)], T("#1E1711"), 200)
    # 树皮纹
    for i in range(9):
        x0 = cx - 30 + i * 7 + rng.randint(-1, 1)
        pts = [(x0, 36)]
        yy = 36
        for k in range(rng.randint(5, 8)):
            x0 += rng.uniform(-1.4, 1.4)
            yy += rng.uniform(5, 7)
            pts.append((x0, min(yy, foot)))
        p.pline(pts, T("#140C0C") if i % 2 else T("#82603F"), 2 if i % 3 else 1, 200)
    # 断面（椭圆，受光浅色 + 年轮 + 裂心）
    p.ell(cx, 30, 35, 12, T("#1E140C"))
    p.ell(cx, 29, 33, 10.6, T("#8A6C42"))
    p.ell(cx - 1, 28.6, 30, 9.2, T("#B08D57"))
    p.ell(cx - 3, 27.6, 22, 6.6, T("#C9A14A"), 190)
    for k in range(6):
        rr = 26 - k * 4.0
        p.ell(cx, 28.4, rr, rr * 0.30, T("#8A6C42") if k % 2 else T("#DDBB78"), 0)
        # 用椭圆描边近似：一圈点
        for j in range(36):
            a = math.tau * j / 36
            p.p(cx + math.cos(a) * rr, 28.4 + math.sin(a) * rr * 0.30, T("#7A5A34") if k % 2 else T("#E0C080"), 190)
    # 裂心
    p.pline([(cx, 28), (cx + 8, 26), (cx + 16, 28), (cx + 24, 26)], T("#2A1810"), 2)
    p.pline([(cx, 28), (cx - 8, 30), (cx - 16, 28)], T("#2A1810"), 2)
    p.pline([(cx, 28), (cx + 2, 34), (cx - 2, 38)], T("#0C0A08"), 2)
    # 断面边缘高光
    for j in range(40):
        a = math.tau * j / 40
        p.p(cx + math.cos(a) * 33, 29 + math.sin(a) * 10.6, T("#E8C890") if math.sin(a) < 0.2 else T("#5C3F22"), 200)
    # 树舌（两片层叠蘑菇）+ 小蘑菇
    for (mx, my, rw, rh) in ((cx - 38, foot - 30, 9, 4), (cx - 41, foot - 23, 11, 4.6), (cx - 37, foot - 15, 8, 3.6)):
        p.ell(mx, my, rw, rh, T("#5C3F22"))
        p.ell(mx, my - 1, rw - 1, rh - 1, T("#B08D57"))
        p.ell(mx - 2, my - 2, rw * 0.5, rh * 0.45, T("#F0D9A6"), 190)
        p.hline(mx - rw + 2, mx + rw - 2, my + int(rh * 0.7), T("#3A2418"), 1)
    # 青苔
    for k in range(14):
        mx = cx - 40 + k * 6 + rng.randint(-3, 3)
        my = foot - rng.randint(-2, 10)
        p.ell(mx, my, rng.uniform(3, 6), rng.uniform(1.6, 3), [T("#2E4A3C"), T("#3F6350"), T("#1E3426")][k % 3], 220)
        p.p(mx - 1, my - 2, T("#7FA083"), 170)
    # 枯叶
    for k in range(8):
        lx = cx + rng.randint(-48, 48)
        ly = foot + rng.randint(0, 8)
        p.ell(lx, ly, 3.0, 1.4, [T("#8C6A2E"), T("#6E5226"), T("#5A4C2E")][k % 3], 230)
        p.p(lx, ly - 1, T("#C9A14A"), 160)
    p.outline(T("#0A0D0E"))
    return p


def finish_pool_edge(p):
    """池沿：先描边，再挖中心透明。"""
    p.outline(T("#0A0D0E"))
    cx, cy, rx, ry = 200, 150, 164, 104
    arr = p.im.load()
    for y in range(p.h):
        for x in range(p.w):
            dx = (x - cx) / (rx - 26)
            dy = (y - (cy - 2)) / (ry - 24)
            if dx * dx + dy * dy <= 1.0:
                r_, g_, b_, a_ = arr[x, y]
                arr[x, y] = (r_, g_, b_, 0)
    return p


def main():
    which = sys.argv[1:] if len(sys.argv) > 1 else ["all"]
    if "all" in which or "house" in which:
        save(make_house_hall(), "props/house_hall.png")
        for L in "abcd":
            save(make_house_letter(L), "props/house_%s.png" % L)
    if "all" in which or "shrine" in which:
        save(make_shrine(), "props/shrine.png")
    if "all" in which or "well" in which:
        save(make_well(), "props/well.png")
    if "all" in which or "tree" in which:
        save(make_tree_huai(), "props/tree_huai.png")
    if "all" in which or "pool" in which:
        save(finish_pool_edge(make_pool_edge()), "props/pool_edge.png")
    if "all" in which or "small" in which:
        save(make_scarecrow_prop(), "props/scarecrow.png")
        save(make_note_scroll(), "props/note_scroll.png")
        save(make_lantern_prop(), "props/lantern.png")
        save(make_jar_wine(), "props/jar_wine.png")
        save(make_basket(), "props/basket.png")
        save(make_stump(), "props/stump.png")
    print("props done:", which)


if __name__ == "__main__":
    main()
