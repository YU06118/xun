# -*- coding: utf-8 -*-
"""地砖/地表可无缝平铺贴图（128×128，128 的幂尺寸）与水面/雾纹。

运行：python tools/art/gen_tiles.py
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from artlib import (BAMBOO, GOLD, INK, LAMP, MIST, MOON, TEAL, WINE, fbm, hx, mix, periodic_noise,
                    ramp_map, save, wrap_stamp)

S = 128

DIRT = ["#141715", "#1B1F1C", "#222722", "#2A3029", "#333A30", "#3D4438", "#484F40", "#565C49", "#666B56"]
MUD = ["#121310", "#191A15", "#20211A", "#28291F", "#303126", "#3A3B2C", "#454634", "#52533D"]
GRASS = ["#0C1610", "#122019", "#182B20", "#1F3629", "#274434", "#30543F", "#3B654A", "#4A7757", "#5C8B68"]
STONE = ["#12181A", "#1B2426", "#252F32", "#303C40", "#3D4A4E", "#4B595D", "#5A696D", "#6B7B7F", "#7F9094"]
MOSS = ["#16261C", "#1E3426", "#274430", "#32573C", "#3E6B4A", "#4E7F59", "#60936A"]

DIRT_BASE = [hx(c) for c in DIRT]
MUD_BASE = [hx(c) for c in MUD]
GRASS_BASE = [hx(c) for c in GRASS]
STONE_BASE = [hx(c) for c in STONE]
MOSS_BASE = [hx(c) for c in MOSS]


def arr_to_img(arr):
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def tint_noise(h, ramp, seed, dark_tint=None):
    """把高度噪声映射成色阶，并叠加色相扰动避免单调。"""
    im = ramp_map(h, ramp, seed=seed, jitter=0.10)
    return im


def stamp_px(im, x, y, col, a=255):
    """周期画布上落一个像素。"""
    x = int(x) % S
    y = int(y) % S
    r, g, b, _ = im.getpixel((x, y))
    t = a / 255.0
    im.putpixel((x, y), (int(r * (1 - t) + col[0] * t), int(g * (1 - t) + col[1] * t),
                         int(b * (1 - t) + col[2] * t), 255))


def stamp_blob(im, cx, cy, rx, ry, col, a=220, seed=0):
    rng = np.random.default_rng(seed)
    for y in range(int(cy - ry - 1), int(cy + ry + 2)):
        for x in range(int(cx - rx - 1), int(cx + rx + 2)):
            dx = (x - cx) / max(rx, 0.01)
            dy = (y - cy) / max(ry, 0.01)
            d = dx * dx + dy * dy
            if d <= 1.0:
                stamp_px(im, x, y, col, int(a * (0.75 + 0.25 * rng.random())))


def tuft(im, x, y, col_hi, col_mid, col_dark, h=7, blades=5, seed=0):
    rng = np.random.default_rng(seed)
    for i in range(blades):
        ang = (i - (blades - 1) / 2.0) * 0.42 + rng.uniform(-0.12, 0.12)
        hh = h * rng.uniform(0.65, 1.0)
        bx = x + rng.uniform(-1.5, 1.5)
        for k in range(int(hh)):
            t = k / max(hh - 1, 1)
            px = bx + math.sin(ang) * k * 0.8
            py = y - k
            c = col_dark if t < 0.3 else (col_mid if t < 0.7 else col_hi)
            stamp_px(im, px, py, c, 235)
            if t > 0.55 and i % 2 == 0:
                stamp_px(im, px + 1, py, col_mid, 170)


def tiny_flower(im, x, y, col, seed=0):
    rng = np.random.default_rng(seed)
    stamp_px(im, x, y, col, 240)
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        if rng.random() < 0.6:
            stamp_px(im, x + dx, y + dy, mix(col, MOON, 0.4), 170)
    stamp_px(im, x + 1, y + 2, hx("#2E4A3C")[0:3], 200)


def crack(im, x0, y0, length, col, seed=0, width=1):
    rng = np.random.default_rng(seed)
    x, y = float(x0), float(y0)
    ang = rng.uniform(0, math.tau)
    for i in range(length):
        ang += rng.uniform(-0.45, 0.45)
        x += math.cos(ang)
        y += math.sin(ang)
        for w in range(width):
            stamp_px(im, x + w, y, col, 130 - i * 2)
        if rng.random() < 0.12:
            # 分叉
            bx, by, ba = x, y, ang + rng.uniform(-1.1, 1.1)
            for j in range(max(2, length // 4)):
                bx += math.cos(ba)
                by += math.sin(ba)
                stamp_px(im, bx, by, col, 110)
    return x, y


def pebble(im, cx, cy, rx, ry, seed=0, light_col=None, dark_col=None):
    rng = np.random.default_rng(seed)
    c_body = hx("#3D4A4E")[:3]
    c_hi = hx("#6B7B7F")[:3] if light_col is None else light_col[:3]
    c_dk = hx("#1B2426")[:3] if dark_col is None else dark_col[:3]
    # 暗底影（偏右下）
    stamp_blob(im, cx + 1, cy + 1, rx + 0.8, ry + 0.6, c_dk, 150, seed)
    stamp_blob(im, cx, cy, rx, ry, c_body, 235, seed + 1)
    stamp_blob(im, cx - rx * 0.25, cy - ry * 0.3, rx * 0.55, ry * 0.45, c_hi, 210, seed + 2)
    stamp_px(im, cx - rx * 0.4, cy - ry * 0.5, mix(c_hi, (255, 255, 255, 255), 0.35), 220)


def make_ground_dirt():
    rng = np.random.default_rng(101)
    h = fbm(S, 11, sigmas=(24.0, 10.0, 4.0, 1.5), weights=(0.45, 0.25, 0.18, 0.12))
    # 细颗粒
    h = np.clip(h + (np.random.default_rng(5).random((S, S)) - 0.5) * 0.10, 0, 1)
    im = tint_noise(h, DIRT_BASE, 3).convert("RGBA")
    # 暖色土斑（酒糟色土渍）
    warm = fbm(S, 77, sigmas=(30.0, 12.0), weights=(0.6, 0.4))
    for y in range(S):
        for x in range(S):
            if warm[y, x] > 0.66:
                t = (warm[y, x] - 0.66) * 1.6
                r, g, b, _ = im.getpixel((x, y))
                im.putpixel((x, y), (int(r + (hx("#C9A14A")[0] - r) * t * 0.38),
                                     int(g + (hx("#C9A14A")[1] - g) * t * 0.33),
                                     int(b + (hx("#C9A14A")[2] - b) * t * 0.22), 255))
    # 小石子
    for i in range(34):
        x, y = rng.integers(0, S), rng.integers(0, S)
        rx, ry = rng.uniform(1.2, 2.6), rng.uniform(0.9, 1.9)
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                if -4 < x + ox < S + 4 and -4 < y + oy < S + 4:
                    pebble(im, x + ox, y + oy, rx, ry, seed=1000 + i)
    # 干裂纹
    for i in range(7):
        crack(im, rng.integers(0, S), rng.integers(0, S), rng.integers(10, 26), hx("#0C0E0D")[:3], seed=200 + i)
    # 草簇（稀疏）
    for i in range(9):
        x, y = rng.integers(0, S), rng.integers(0, S)
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                if -2 < x + ox < S + 2 and -12 < y + oy < S + 2:
                    tuft(im, x + ox, y + oy, hx("#6F9670")[:3], hx("#3F6350")[:3], hx("#1D3329")[:3],
                         h=rng.integers(5, 10), blades=4, seed=300 + i)
    # 枯草点 / 碎叶
    for i in range(26):
        x, y = rng.integers(0, S), rng.integers(0, S)
        c = [hx("#7A6A45"), hx("#5A4C2E"), hx("#8C7A4A")][i % 3]
        stamp_px(im, x, y, c[:3], 190)
        stamp_px(im, x + 1, y + (i % 2), c[:3], 120)
    # 极淡的小白花
    for i in range(4):
        tiny_flower(im, rng.integers(0, S), rng.integers(0, S), hx("#D8D2BE")[:3], seed=400 + i)
    return im


def make_ground_mud():
    rng = np.random.default_rng(202)
    h = fbm(S, 21, sigmas=(26.0, 9.0, 3.0), weights=(0.5, 0.3, 0.2))
    im = tint_noise(h, MUD_BASE, 4).convert("RGBA")
    # 湿泥高光带
    wet = fbm(S, 33, sigmas=(14.0, 5.0), weights=(0.6, 0.4))
    for y in range(S):
        for x in range(S):
            if wet[y, x] > 0.72:
                t = (wet[y, x] - 0.72) * 2.0
                r, g, b, _ = im.getpixel((x, y))
                c = hx("#8A8A6E")
                im.putpixel((x, y), (int(r + (c[0] - r) * t * 0.3), int(g + (c[1] - g) * t * 0.3),
                                     int(b + (c[2] - b) * t * 0.3), 255))
    # 脚印窝 / 车辙浅坑
    for i in range(12):
        cx, cy = rng.integers(0, S), rng.integers(0, S)
        rx, ry = rng.uniform(3.5, 7.0), rng.uniform(2.0, 3.6)
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                stamp_blob(im, cx + ox, cy + oy, rx, ry, hx("#0C0C09")[:3], 130, seed=500 + i)
                stamp_blob(im, cx + ox, cy + oy - 1.2, rx * 0.8, ry * 0.55, hx("#3A3B2C")[:3], 120, seed=510 + i)
    for i in range(5):
        crack(im, rng.integers(0, S), rng.integers(0, S), rng.integers(12, 30), hx("#070806")[:3], seed=600 + i, width=2)
    for i in range(5):
        x, y = rng.integers(0, S), rng.integers(0, S)
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                tuft(im, x + ox, y + oy, hx("#5C8B68")[:3], hx("#30543F")[:3], hx("#122019")[:3],
                     h=rng.integers(4, 8), blades=3, seed=700 + i)
    return im


def make_ground_grass():
    rng = np.random.default_rng(303)
    h = fbm(S, 31, sigmas=(20.0, 8.0, 3.5), weights=(0.45, 0.3, 0.25))
    im = tint_noise(h, GRASS_BASE, 5).convert("RGBA")
    # 密草叶：短斜线
    for i in range(420):
        x, y = rng.integers(0, S), rng.integers(0, S)
        ln = rng.integers(2, 5)
        lean = rng.choice([-1, 0, 1])
        ramp = [hx("#122019"), hx("#30543F"), hx("#4A7757"), hx("#7FA083")]
        ci = rng.integers(1, 4)
        for k in range(ln):
            for ox in (-S, 0, S):
                for oy in (-S, 0, S):
                    if 0 <= x + ox + lean * (k // 2) < S and 0 <= y + oy - k < S:
                        stamp_px(im, x + ox + lean * (k // 2), y + oy - k, ramp[ci][:3], 200)
        if rng.random() < 0.35:
            for ox in (-S, 0, S):
                for oy in (-S, 0, S):
                    if 0 <= x + ox < S and 0 <= y + oy - ln < S:
                        stamp_px(im, x + ox, y + oy - ln, hx("#93ADB2")[:3], 150)
    # 草簇（较亮）
    for i in range(22):
        x, y = rng.integers(0, S), rng.integers(0, S)
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                tuft(im, x + ox, y + oy, hx("#7FA083")[:3], hx("#3F6350")[:3], hx("#16261F")[:3],
                     h=rng.integers(5, 10), blades=5, seed=800 + i)
    # 草间泥斑
    for i in range(7):
        cx, cy = rng.integers(0, S), rng.integers(0, S)
        rx, ry = rng.uniform(5, 12), rng.uniform(3, 6)
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                stamp_blob(im, cx + ox, cy + oy, rx, ry, hx("#2A3029")[:3], 150, seed=900 + i)
    for i in range(6):
        tiny_flower(im, rng.integers(0, S), rng.integers(0, S), hx("#E8E4D8")[:3], seed=950 + i)
    for i in range(3):
        tiny_flower(im, rng.integers(0, S), rng.integers(0, S), hx("#C9A14A")[:3], seed=960 + i)
    return im


def make_ground_moss():
    rng = np.random.default_rng(404)
    h = fbm(S, 41, sigmas=(22.0, 9.0, 3.0, 1.0), weights=(0.4, 0.3, 0.2, 0.1))
    im = tint_noise(h, MOSS_BASE, 6).convert("RGBA")
    # 苔藓绒点
    for i in range(900):
        x, y = rng.integers(0, S), rng.integers(0, S)
        c = [hx("#6FA06F"), hx("#4E7F59"), hx("#A3C0A4"), hx("#274430")][i % 4]
        stamp_px(im, x, y, c[:3], rng.integers(90, 190))
    # 石缝间露土
    for i in range(5):
        crack(im, rng.integers(0, S), rng.integers(0, S), rng.integers(14, 34), hx("#11180F")[:3], seed=1100 + i, width=2)
    for i in range(10):
        cx, cy = rng.integers(0, S), rng.integers(0, S)
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                stamp_blob(im, cx + ox, cy + oy, rng.uniform(2, 5), rng.uniform(1.5, 3), hx("#2A3029")[:3], 170, seed=1200 + i)
    # 小蘑菇
    for i in range(3):
        x, y = rng.integers(0, S), rng.integers(0, S)
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                stamp_px(im, x + ox, y + oy, hx("#D8D2BE")[:3], 230)
                stamp_px(im, x + ox + 1, y + oy, hx("#B08D57")[:3], 230)
                stamp_px(im, x + ox, y + oy + 1, hx("#8C7A4A")[:3], 220)
                stamp_px(im, x + ox + 1, y + oy + 1, hx("#6B5A38")[:3], 220)
    return im


def make_ground_stone():
    """青石板路：不规则大石板 + 缝隙青苔 + 凿痕。"""
    rng = np.random.default_rng(505)
    h = fbm(S, 51, sigmas=(18.0, 7.0, 2.5), weights=(0.45, 0.3, 0.25))
    im = tint_noise(h, STONE_BASE, 7).convert("RGBA")
    # 石板分格：2 行 × 2 列，错缝
    seams = []
    # 横向主缝
    for y in (2, 64):
        seams.append(("h", y))
    # 竖向缝，上下错开
    seams.append(("v", 30, 0, 64))
    seams.append(("v", 98, 0, 64))
    seams.append(("v", 64, 64, 128))
    seams.append(("v", 126, 64, 128))
    for kind, *a in seams:
        if kind == "h":
            y = a[0]
            for x in range(S):
                j = int(rng.integers(-1, 2))
                for k in range(3):
                    stamp_px(im, x, y + k + j, hx("#0B0F10")[:3], 220 - k * 55)
                stamp_px(im, x, y + 4, hx("#7F9094")[:3], 95)
                if rng.random() < 0.12:
                    stamp_px(im, x, y + 1, hx("#16261F")[:3], 170)
        else:
            x0, y0, y1 = a
            for y in range(y0, y1):
                j = int(rng.integers(-1, 2))
                for k in range(3):
                    stamp_px(im, x0 + k + j, y, hx("#0B0F10")[:3], 220 - k * 55)
                stamp_px(im, x0 + 4, y, hx("#7F9094")[:3], 95)
                if rng.random() < 0.14:
                    stamp_px(im, x0 + 1, y, hx("#16261F")[:3], 170)
    # 石板内凿痕（斜向平行短线）
    for i in range(46):
        x, y = rng.integers(0, S), rng.integers(0, S)
        ln = rng.integers(2, 6)
        for k in range(ln):
            stamp_px(im, x + k, y - k, hx("#6B7B7F")[:3], 90)
            stamp_px(im, x + k, y - k + 1, hx("#12181A")[:3], 80)
    # 磨损与缺口
    for i in range(16):
        cx, cy = rng.integers(0, S), rng.integers(0, S)
        stamp_blob(im, cx, cy, rng.uniform(3, 7), rng.uniform(2, 4), hx("#12181A")[:3], 90, seed=1300 + i)
        stamp_blob(im, cx - 1, cy - 1, rng.uniform(2, 5), rng.uniform(1.5, 3), hx("#7F9094")[:3], 60, seed=1310 + i)
    # 缝内青苔
    for i in range(40):
        x = int(rng.integers(0, S))
        y = 2 + int(rng.integers(-1, 4))
        for ox in (-S, 0, S):
            stamp_px(im, x + ox, y, hx("#274430")[:3], 200)
            if rng.random() < 0.5:
                stamp_px(im, x + ox + 1, y, hx("#3E6B4A")[:3], 170)
            if rng.random() < 0.25:
                stamp_px(im, x + ox, y - 1, hx("#4E7F59")[:3], 150)
    # 苔斑
    for i in range(6):
        cx, cy = rng.integers(0, S), rng.integers(0, S)
        for k in range(18):
            stamp_px(im, cx + int(rng.integers(-5, 6)), cy + int(rng.integers(-3, 4)),
                     hx("#2E4A3C")[:3] if k % 3 else hx("#4E7F59")[:3], 130)
    # 裂纹
    for i in range(4):
        crack(im, rng.integers(0, S), rng.integers(0, S), rng.integers(8, 20), hx("#0B0F10")[:3], seed=1400 + i)
    # 落叶
    for i in range(9):
        x, y = rng.integers(0, S), rng.integers(0, S)
        c = [hx("#8C6A2E"), hx("#6E5226"), hx("#5A4C2E")][i % 3]
        stamp_px(im, x, y, c[:3], 220)
        stamp_px(im, x + 1, y, c[:3], 200)
        stamp_px(im, x + 2, y - 1, c[:3], 160)
    return im


def make_water_ripple():
    """水面/酒糟液面：256×256 可平铺，深浅青灰 + 月白细鳞波。"""
    S2 = 256
    h = fbm(S2, 61, sigmas=(26.0, 10.0, 4.0), weights=(0.5, 0.3, 0.2))
    ramp = [hx(c) for c in ["#0E1719", "#132124", "#192C30", "#20383D", "#28464C", "#335A61", "#416E75", "#5C7A80"]]
    im = ramp_map(h, ramp, seed=9, jitter=0.08)
    d = ImageDraw.Draw(im)
    rng = np.random.default_rng(62)
    # 细密小波纹
    for i in range(90):
        x, y = rng.integers(0, S2), rng.integers(0, S2)
        ln = rng.integers(4, 14)
        for k in range(ln):
            xx = (x + k) % S2
            yy = int(y + math.sin(k * 0.9 + i) * 1.2) % S2
            r, g, b, _ = im.getpixel((xx, yy))
            c = hx("#93ADB2")
            t = 0.25 + 0.35 * math.sin(k / max(ln - 1, 1) * math.pi)
            im.putpixel((xx, yy), (int(r + (c[0] - r) * t), int(g + (c[1] - g) * t), int(b + (c[2] - b) * t), 255))
            if k % 3 == 0:
                r, g, b, _ = im.getpixel((xx, (yy + 1) % S2))
                im.putpixel((xx, (yy + 1) % S2), (int(r * 0.72), int(g * 0.72), int(b * 0.72), 255))
    # 月白高光点
    for i in range(70):
        x, y = rng.integers(0, S2), rng.integers(0, S2)
        r, g, b, _ = im.getpixel((x, y))
        c = hx("#E8E4D8")
        im.putpixel((x, y), (int(r + (c[0] - r) * 0.55), int(g + (c[1] - g) * 0.55), int(b + (c[2] - b) * 0.55), 255))
    return im


def main():
    save(make_ground_dirt(), "tiles/ground_dirt_a.png")
    save(make_ground_mud(), "tiles/ground_mud_a.png")
    save(make_ground_grass(), "tiles/ground_grass_a.png")
    save(make_ground_moss(), "tiles/ground_moss_a.png")
    save(make_ground_stone(), "tiles/ground_stone_a.png")
    save(make_water_ripple(), "tiles/water_ripple.png")
    print("tiles done")


if __name__ == "__main__":
    main()
