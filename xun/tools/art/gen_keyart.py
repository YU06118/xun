# -*- coding: utf-8 -*-
"""主菜单水墨关键图：1920×1080 酒壶月夜。

构图（1920×1080 坐标系）：
- 左侧 0..820 留作标题与按钮区（ui 会再压暗 42%），只放淡墨远山与飞鸟；
- 右上偏中 x≈1300,y≈250 一轮冷月 + 月晕 + 墨云横掠；
- 中景：层叠远山、古村屋脊剪影、塔、枯树、石桥；中下部烟水湖面；
- 右下主体：巨大的酒葫芦与倒影（水面波纹打散）、葫芦口逸出的酒气与萤光；
- 右侧竖排题诗区域（x≈1770..1850, y≈150..620）保持低对比的夜空/淡墨。
运行：python tools/art/gen_keyart.py
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from artlib import (BAMBOO, GOLD, INK, LAMP, MIST, MOON, TEAL, WINE, fbm, hx, load_font, mix,
                    periodic_noise, save)

W, H = 1920, 1080


def vgrad(stops, w=W, h=H):
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    ys = np.linspace(0, 1, h)
    for x in range(w):
        pass
    # 垂直渐变（逐行）
    for i, (t, c) in enumerate(stops):
        pass
    for y in range(h):
        t = y / (h - 1)
        # 找区间
        c = stops[-1][1]
        for k in range(len(stops) - 1):
            t0, c0 = stops[k]
            t1, c1 = stops[k + 1]
            if t0 <= t <= t1:
                u = (t - t0) / max(1e-6, t1 - t0)
                u = u * u * (3 - 2 * u)
                c = mix(c0, c1, u)
                break
        arr[y, :] = c
    return Image.fromarray(arr, "RGBA")


def alpha_ellipse_mask(w, h, cx, cy, rx, ry, soft=0.0):
    y, x = np.mgrid[0:h, 0:w]
    d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
    if soft > 0:
        a = np.clip((1.0 + soft - d) / (2 * soft), 0, 1)
    else:
        a = (d <= 1.0).astype(np.float32)
    return a


def blur_arr(a, r):
    if r <= 0:
        return a
    im = Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8), "L")
    im = im.filter(ImageFilter.GaussianBlur(r))
    return np.asarray(im).astype(np.float32) / 255.0


def mountain_layer(rng, base_y, amp, freq, phase, color, rim, bottom_y, rough=0.0, seed=0):
    """返回一层山的 RGBA 图层：山脊曲线 + 墨色山体（下缘渐淡入雾）+ 山脊亮边。"""
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    xs = np.linspace(0, W, 480)
    ridge = (0.55 + 0.28 * np.sin(xs / W * 6.2 * freq + phase) + 0.14 * np.sin(xs / W * 17.0 * freq + phase * 2.3)
             + 0.06 * np.sin(xs / W * 39.0 * freq + seed * 5.0))
    if rough > 0:
        r = np.random.default_rng(seed + 17)
        n = np.cumsum(r.standard_normal(len(xs)) * rough)
        n -= np.linspace(0, n[-1], len(xs))
        ridge = ridge + n * 0.012
    ys = base_y - amp * ridge
    pts = [(float(x), float(y)) for x, y in zip(xs, ys)]
    poly = pts + [(W, bottom_y), (0, bottom_y)]
    d.polygon(poly, fill=color)
    # 山脊亮边（细）
    d.line(pts, fill=rim, width=2)
    # 山体内部墨晕（用噪声过曝的亮/暗斑）——简化为几笔横向淡墨
    r = np.random.default_rng(seed + 3)
    for k in range(14):
        xx = r.uniform(0, W)
        yy = r.uniform(base_y - amp * 0.8, base_y - amp * 0.1)
        d.line([(xx, yy), (xx + r.uniform(80, 300), yy + r.uniform(-4, 4))],
               fill=(255, 255, 255, int(r.uniform(4, 14))), width=int(r.uniform(2, 8)))
    # 底部渐隐（融入雾/水）
    arr = np.array(layer).astype(np.float32)
    yy = np.arange(H)[:, None]
    fade = np.clip((bottom_y - yy) / max(1.0, (bottom_y - base_y + amp)), 0, 1)
    fade = 1 - (1 - fade) ** 1.6
    # 山脚比山脊淡：在接近 bottom_y 处减少 alpha
    foot = np.clip((yy - (bottom_y - amp * 0.5)) / max(1.0, amp * 0.5), 0, 1)
    arr[:, :, 3] = arr[:, :, 3] * (1.0 - 0.55 * foot)
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def house_silhouette(d, x, y, w, h, col, lit=None):
    """村落屋脊剪影：墙 + 梯形瓦顶 + 翘角 + 屋脊。"""
    # 墙
    d.rectangle([x, y - h * 0.5, x + w, y], fill=col)
    # 屋顶
    top = y - h * 0.5 - h * 0.62
    d.polygon([(x - w * 0.14, y - h * 0.5), (x + w * 0.16, top), (x + w * 0.84, top), (x + w * 1.14, y - h * 0.5)], fill=col)
    # 翘角
    d.polygon([(x - w * 0.14, y - h * 0.5), (x - w * 0.24, y - h * 0.5 - h * 0.14), (x - w * 0.08, y - h * 0.52)], fill=col)
    d.polygon([(x + w * 1.14, y - h * 0.5), (x + w * 1.24, y - h * 0.5 - h * 0.14), (x + w * 1.08, y - h * 0.52)], fill=col)
    # 屋脊
    d.line([(x + w * 0.14, top), (x + w * 0.86, top)], fill=(col[0] + 26, col[1] + 28, col[2] + 28, 255), width=2)
    if lit is not None:
        # 暖色窗
        for k in (0.28, 0.68):
            d.rectangle([x + w * k - 4, y - h * 0.32, x + w * k + 4, y - h * 0.12], fill=lit)


def tree_silhouette(d, x, y, h, col, rng=None):
    """古树剪影：虬干 + 云团树冠。"""
    d.line([(x, y), (x - h * 0.06, y - h * 0.45), (x + h * 0.04, y - h * 0.7)], fill=col, width=max(3, int(h * 0.06)))
    d.line([(x - h * 0.03, y - h * 0.4), (x - h * 0.22, y - h * 0.62)], fill=col, width=max(2, int(h * 0.035)))
    d.line([(x + h * 0.02, y - h * 0.5), (x + h * 0.2, y - h * 0.72)], fill=col, width=max(2, int(h * 0.035)))
    rng = rng or np.random.default_rng(1)
    blobs = [(-0.28, -0.78, 0.24, 0.14), (-0.02, -0.88, 0.28, 0.16), (0.26, -0.8, 0.24, 0.14), (-0.12, -0.72, 0.3, 0.15),
             (0.14, -0.7, 0.26, 0.13), (-0.42, -0.66, 0.16, 0.1), (0.44, -0.66, 0.15, 0.09)]
    for (dx, dy, rx, ry) in blobs:
        d.ellipse([x + dx * h - rx * h, y + dy * h - ry * h, x + dx * h + rx * h, y + dy * h + ry * h], fill=col)


def banyan_foreground(d, x, y, scale, col, rng):
    """右侧前景古树（墨色剪影，部分伸出画外）。"""
    # 主干
    trunk = [(x - 26 * scale, y), (x - 18 * scale, y - 190 * scale), (x - 4 * scale, y - 360 * scale),
             (x + 16 * scale, y - 420 * scale), (x + 34 * scale, y - 350 * scale), (x + 24 * scale, y - 180 * scale),
             (x + 44 * scale, y)]
    d.polygon(trunk, fill=col)
    # 枝
    for pts in ([(x - 8 * scale, y - 300 * scale), (x - 80 * scale, y - 380 * scale), (x - 150 * scale, y - 420 * scale)],
                [(x + 10 * scale, y - 340 * scale), (x + 90 * scale, y - 400 * scale), (x + 180 * scale, y - 420 * scale)],
                [(x - 4 * scale, y - 370 * scale), (x - 30 * scale, y - 450 * scale), (x - 70 * scale, y - 500 * scale)]):
        d.line(pts, fill=col, width=int(10 * scale), joint="curve")
        d.line(pts, fill=tuple(min(255, c + 24) for c in col[:3]) + (255,), width=2)
    # 树冠（大团墨 + 叶隙透光）
    blobs = [(-150, -440, 120, 64), (-40, -480, 140, 74), (90, -470, 130, 68), (190, -430, 100, 56),
             (-220, -400, 80, 44), (250, -400, 70, 40), (20, -520, 90, 44), (-110, -520, 80, 40), (120, -510, 80, 36)]
    for (dx, dy, rx, ry) in blobs:
        cx, cy = x + dx * scale, y + dy * scale
        d.ellipse([cx - rx * scale, cy - ry * scale, cx + rx * scale, cy + ry * scale], fill=col)
    # 叶簇受光（冷月照亮的边）
    for (dx, dy, rx, ry) in blobs[:5]:
        cx, cy = x + dx * scale - rx * scale * 0.2, y + dy * scale - ry * scale * 0.25
        d.ellipse([cx - rx * scale * 0.6, cy - ry * scale * 0.5, cx + rx * scale * 0.6, cy + ry * scale * 0.5],
                  fill=(col[0] + 24, col[1] + 34, col[2] + 30, 150))
    # 垂枝
    r = rng
    for i in range(10):
        bx = x + r.uniform(-220, 220) * scale
        by = y - r.uniform(420, 500) * scale
        ln = r.uniform(60, 150) * scale
        d.line([(bx, by), (bx + r.uniform(-14, 14) * scale, by + ln)], fill=col, width=int(2 * scale))


def main():
    rng = np.random.default_rng(20261220)
    # ---------- 夜空底 ----------
    bg = vgrad([
        (0.0, hx("#070B0D")), (0.30, hx("#0C1416")), (0.52, hx("#132023")),
        (0.62, hx("#1A2A2B")), (0.66, hx("#142021")), (0.80, hx("#0B1315")), (1.0, hx("#060809")),
    ])
    img = bg.convert("RGBA")
    # 纸纹/墨斑颗粒（低频 + 高频）
    n = fbm(1024, 77, sigmas=(90.0, 30.0, 9.0, 2.0), weights=(0.4, 0.3, 0.2, 0.1))
    n = np.asarray(Image.fromarray((n * 255).astype(np.uint8), "L").resize((W, H), Image.BICUBIC)).astype(np.float32) / 255.0
    arr = np.array(img).astype(np.float32)
    arr[:, :, :3] = np.clip(arr[:, :, :3] + (n[:, :, None] - 0.5) * 26, 0, 255)
    img = Image.fromarray(arr.astype(np.uint8), "RGBA")
    d = ImageDraw.Draw(img, "RGBA")

    # ---------- 星尘（稀疏，偏右上） ----------
    for i in range(150):
        sx = rng.uniform(0, W)
        sy = rng.uniform(0, H * 0.48) ** 1.0
        if sx < 560:
            continue
        b = rng.uniform(40, 150)
        r = rng.choice([0.7, 0.9, 1.2, 1.6])
        d.ellipse([sx - r, sy - r, sx + r, sy + r], fill=(214, 222, 216, int(b)))

    # ---------- 冷月 + 月晕 ----------
    mx, my, mr = 1280.0, 250.0, 92.0
    # 外晕（多层软光）
    halo = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    hd = ImageDraw.Draw(halo)
    for (rr, a) in ((mr * 4.6, 10), (mr * 3.4, 14), (mr * 2.6, 20), (mr * 1.9, 30), (mr * 1.45, 40)):
        hd.ellipse([mx - rr, my - rr, mx + rr, my + rr], fill=(200, 210, 196, a))
    halo = halo.filter(ImageFilter.GaussianBlur(26))
    img = Image.alpha_composite(img, halo)
    d = ImageDraw.Draw(img, "RGBA")
    # 月面
    moon = Image.new("RGBA", (int(mr * 2 + 8), int(mr * 2 + 8)), (0, 0, 0, 0))
    md = ImageDraw.Draw(moon)
    md.ellipse([4, 4, mr * 2 + 4, mr * 2 + 4], fill=(232, 228, 212, 255))
    # 月面暗斑（月海）——用噪声
    msz = int(mr * 2 + 8)
    yy, xx = np.mgrid[0:msz, 0:msz]
    rr = np.sqrt(((xx - msz / 2) / mr) ** 2 + ((yy - msz / 2) / mr) ** 2)
    tex = fbm(256, 909, sigmas=(40.0, 14.0, 5.0), weights=(0.5, 0.3, 0.2))
    tex = np.asarray(Image.fromarray((tex * 255).astype(np.uint8), "L").resize((msz, msz))).astype(np.float32) / 255.0
    marr = np.array(moon).astype(np.float32)
    shade = np.clip((tex - 0.5) * 2.2, 0, 1) * 0.30
    marr[:, :, 0] = marr[:, :, 0] * (1 - shade) + 150 * shade
    marr[:, :, 1] = marr[:, :, 1] * (1 - shade) + 150 * shade
    marr[:, :, 2] = marr[:, :, 2] * (1 - shade) + 134 * shade
    # 边缘暗（球体感）
    edge = np.clip((rr - 0.72) / 0.28, 0, 1)
    marr[:, :, 0] *= (1 - 0.16 * edge)
    marr[:, :, 1] *= (1 - 0.16 * edge)
    marr[:, :, 2] *= (1 - 0.12 * edge)
    marr[:, :, 3] = np.where(rr <= 1.0, 255, 0)
    moon = Image.fromarray(np.clip(marr, 0, 255).astype(np.uint8), "RGBA")
    img.alpha_composite(moon, (int(mx - mr - 4), int(my - mr - 4)))
    d = ImageDraw.Draw(img, "RGBA")
    # 月亮左侧被墨云半掩

    # ---------- 墨云（横掠月亮） ----------
    cloud = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    cd = ImageDraw.Draw(cloud)
    r = np.random.default_rng(55)
    for i in range(7):
        cy = my + r.uniform(-60, 120)
        cx0 = mx + r.uniform(-520, 260)
        ln = r.uniform(240, 620)
        th = r.uniform(8, 26)
        pts = [(cx0 + k * ln / 40.0, cy + math.sin(k * 0.24 + i) * th * 0.5) for k in range(41)]
        for w_, a_ in ((th * 2.2, 20), (th * 1.2, 34), (th * 0.6, 52)):
            cd.line(pts, fill=(18, 28, 30, int(a_)), width=int(w_), joint="curve")
    cloud = cloud.filter(ImageFilter.GaussianBlur(5))
    img = Image.alpha_composite(img, cloud)
    d = ImageDraw.Draw(img, "RGBA")

    # ---------- 远山（三层，由远及近） ----------
    # 最远：雾灰青（低对比）
    img = Image.alpha_composite(img, mountain_layer(rng, 560, 130, 0.70, 0.4, (34, 52, 58, 120), (120, 142, 146, 80), 720, 0.4, 1))
    img = Image.alpha_composite(img, mountain_layer(rng, 610, 150, 0.95, 2.1, (24, 40, 44, 190), (108, 132, 134, 120), 760, 0.5, 2))
    # 中景：深墨青
    img = Image.alpha_composite(img, mountain_layer(rng, 680, 170, 1.25, 4.2, (15, 26, 29, 235), (86, 110, 112, 130), 820, 0.8, 3))
    d = ImageDraw.Draw(img, "RGBA")

    # ---------- 雾带（山腰横向烟云） ----------
    fog = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    fd = ImageDraw.Draw(fog)
    for (yy, x0, x1, th, a) in ((610, 200, 1150, 30, 26), (655, 0, 900, 26, 20), (700, 500, 1500, 30, 22), (735, 900, 1920, 26, 16)):
        for k in range(5):
            fd.ellipse([x0, yy - th + k * 4, x1, yy + th - k * 4], fill=(150, 166, 164, a))
    fog = fog.filter(ImageFilter.GaussianBlur(18))
    img = Image.alpha_composite(img, fog)
    d = ImageDraw.Draw(img, "RGBA")

    # ---------- 中景：古村屋脊、塔、枯树、石桥 ----------
    sil = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(sil)
    col = (8, 14, 16, 255)
    col2 = (11, 18, 20, 255)
    # 远处小塔（右下侧远景）
    tx, ty = 1640, 700
    for k in range(6):
        w_ = 54 - k * 6
        hh = 22
        yy = ty - k * 34
        sd.rectangle([tx - w_ * 0.36, yy - hh, tx + w_ * 0.36, yy], fill=col2)
        sd.polygon([(tx - w_ * 0.62, yy - hh), (tx - w_ * 0.16, yy - hh - 16), (tx + w_ * 0.16, yy - hh - 16), (tx + w_ * 0.62, yy - hh)], fill=col2)
        sd.polygon([(tx - w_ * 0.62, yy - hh), (tx - w_ * 0.8, yy - hh - 8), (tx - w_ * 0.5, yy - hh - 2)], fill=col2)
        sd.polygon([(tx + w_ * 0.62, yy - hh), (tx + w_ * 0.8, yy - hh - 8), (tx + w_ * 0.5, yy - hh - 2)], fill=col2)
        if k in (1, 3, 5):
            sd.rectangle([tx - 2, yy - hh * 0.52, tx + 2, yy - hh * 0.2], fill=(210, 146, 74, 200))
    sd.polygon([(tx - 2, ty - 6 * 34 - 16), (tx, ty - 6 * 34 - 34), (tx + 2, ty - 6 * 34 - 16)], fill=col2)
    # 村落（中景左侧到中部，山脚）
    village_y = 800
    houses = [
        (990, 34, 30), (1040, 46, 34), (1100, 40, 32), (1150, 58, 44), (1225, 44, 34),
        (1280, 38, 30), (1330, 50, 40), (1400, 40, 30), (1450, 34, 28), (1500, 44, 32),
    ]
    r = np.random.default_rng(31)
    for (hx_, hw, hh) in houses:
        house_silhouette(sd, hx_, village_y + r.uniform(-6, 8), hw, hh, col, lit=(206, 140, 70, 210) if r.random() < 0.55 else None)
    # 篱笆/田埂线与屋后树
    for (x_, h_) in ((960, 90), (1085, 70), (1200, 96), (1445, 80), (1520, 100)):
        tree_silhouette(sd, x_, village_y + 4, h_, col2, r)
    # 石拱桥（右侧，通向村庄）
    bx0, bx1, by = 1120, 1520, 840
    sd.rectangle([bx0, by - 16, bx1, by], fill=col2)
    sd.arc([bx0 + 120, by - 14, bx0 + 280, by + 58], 180, 360, fill=(0, 0, 0, 0), width=0)
    # 桥洞（用背景色近似挖空：直接画深色水面椭圆）
    sd.ellipse([bx0 + 140, by - 20, bx0 + 260, by + 30], fill=(10, 18, 20, 255))
    for k in range(bx1 - bx0):
        if k % 26 == 0:
            sd.rectangle([bx0 + k, by - 26, bx0 + k + 10, by - 16], fill=col2)
            # 栏杆立柱
            sd.rectangle([bx0 + k, by - 34, bx0 + k + 4, by - 16], fill=col2)
    sd.line([(bx0, by - 34), (bx1, by - 34)], fill=col2, width=3)
    # 桥下小舟（暖灯一点）
    sd.polygon([(1330, 872), (1392, 872), (1380, 882), (1340, 882)], fill=col)
    sd.line([(1352, 872), (1352, 856)], fill=col, width=2)
    sd.ellipse([1350, 880, 1356, 886], fill=(224, 164, 88, 180))

    # 右侧前景大古树（画在主视觉右侧边缘，树冠垂到画面右上角）
    banyan_foreground(sd, 1830, 900, 0.92, (5, 9, 10, 255), r)

    sil = sil.filter(ImageFilter.GaussianBlur(0.5))
    img = Image.alpha_composite(img, sil)
    d = ImageDraw.Draw(img, "RGBA")

    # ---------- 湖面（下半部分） ----------
    water_top = 860
    water = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    wd = ImageDraw.Draw(water)
    for y in range(water_top, H):
        t = (y - water_top) / (H - water_top)
        c = mix(hx("#122022", 235), hx("#070B0C", 250), t ** 0.8)
        wd.line([(0, y), (W, y)], fill=c)
    img = Image.alpha_composite(img, water)
    d = ImageDraw.Draw(img, "RGBA")
    # 岸线微光
    d.line([(0, water_top), (W, water_top)], fill=(120, 140, 138, 70), width=2)
    # 水纹（横向细线，稀疏；密集在月光/葫芦倒影附近）
    for i in range(110):
        yy = water_top + 6 + (H - water_top - 10) * (rng.random() ** 0.8)
        xx = rng.uniform(0, W)
        ln = rng.uniform(30, 180) * (0.5 + (yy - water_top) / (H - water_top))
        a = rng.uniform(16, 46)
        d.line([(xx, yy), (xx + ln, yy)], fill=(150, 170, 170, int(a)), width=1)

    # ---------- 月亮倒影（水面光柱） ----------
    for i in range(46):
        t = i / 45.0
        yy = water_top + 8 + t * (H - water_top - 20)
        span = mr * (0.5 + 1.2 * t)
        off = math.sin(i * 1.9) * mr * 0.5 * t
        a = (0.34 - 0.22 * t) * (0.65 + 0.35 * math.sin(i * 2.3))
        d.line([(mx - span + off, yy), (mx + span * 0.85 + off, yy)], fill=(214, 214, 196, int(a * 255)), width=int(2 + t * 2))

    # ---------- 远岸灯火 + 灯笼（几个暖橙光点） ----------
    for (lx, ly, rr, a) in ((1120, 800, 22, 30), (1230, 790, 18, 26), (1362, 800, 20, 30), (1470, 796, 16, 24)):
        glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        gd = ImageDraw.Draw(glow)
        gd.ellipse([lx - rr * 2, ly - rr * 2, lx + rr * 2, ly + rr * 2], fill=(224, 164, 88, a))
        glow = glow.filter(ImageFilter.GaussianBlur(rr * 0.8))
        img = Image.alpha_composite(img, glow)
    d = ImageDraw.Draw(img, "RGBA")

    # ---------- 主体：酒葫芦与倒影（右下 x≈1440, 水面 y≈880） ----------
    gx, gy = 1436.0, 806.0  # 葫芦底（浮于水面/立于岸边）
    gs = 1.0

    def draw_gourd(canvas, cx, base_y, s, flip=False, alpha_mul=1.0, ripple=0.0):
        """墨色酒葫芦剪影：下肚大、上肚小、细腰、斜塞、红绳；月照左缘亮。返回绘制函数内联。"""
        layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        def col(c):
            return (c[0], c[1], c[2], int(c[3] * alpha_mul))
        if not flip:
            # 下大肚
            ld.ellipse([cx - 118 * s, base_y - 210 * s, cx + 118 * s, base_y + 4 * s], fill=col((17, 26, 24, 255)))
            # 上小肚
            ld.ellipse([cx - 74 * s, base_y - 344 * s, cx + 74 * s, base_y - 178 * s], fill=col((17, 26, 24, 255)))
            # 颈
            ld.polygon([(cx - 30 * s, base_y - 352 * s), (cx + 30 * s, base_y - 352 * s), (cx + 36 * s, base_y - 300 * s), (cx - 36 * s, base_y - 300 * s)], fill=col((17, 26, 24, 255)))
            # 塞子
            ld.polygon([(cx - 24 * s, base_y - 372 * s), (cx + 18 * s, base_y - 386 * s), (cx + 30 * s, base_y - 360 * s), (cx - 18 * s, base_y - 346 * s)], fill=col((30, 22, 16, 255)))
            # 红绳（腰 + 垂穗）
            ld.line([(cx - 78 * s, base_y - 200 * s), (cx + 78 * s, base_y - 208 * s)], fill=col((120, 36, 38, 255)), width=int(11 * s))
            ld.line([(cx - 74 * s, base_y - 204 * s), (cx + 72 * s, base_y - 212 * s)], fill=col((186, 86, 80, 220)), width=2)
            ld.line([(cx + 70 * s, base_y - 206 * s), (cx + 96 * s, base_y - 140 * s), (cx + 84 * s, base_y - 84 * s)], fill=col((120, 36, 38, 255)), width=int(7 * s), joint="curve")
            ld.line([(cx + 92 * s, base_y - 146 * s), (cx + 116 * s, base_y - 96 * s), (cx + 110 * s, base_y - 58 * s)], fill=col((150, 52, 50, 240)), width=int(5 * s), joint="curve")
            # 月照左缘（冷白高光弧）
            for (bx, by, brx, bry, st, en) in ((cx, base_y - 103 * s, 118 * s, 107 * s, 118, 238), (cx, base_y - 261 * s, 74 * s, 83 * s, 120, 232)):
                for w_, a_ in ((9, 26), (5, 54), (2, 150)):
                    ld.arc([bx - brx, by - bry, bx + brx, by + bry], st, en, fill=col((182, 198, 188, a_)), width=int(w_ * s))
            # 葫芦口逸出的酒气（几缕弯曲白雾）
            for k in range(5):
                pts = []
                for j in range(14):
                    t = j / 13.0
                    pts.append((cx - 14 * s + math.sin(t * 5.2 + k * 1.3) * (18 + k * 5) * s - t * 26 * s, base_y - 380 * s - t * (110 + k * 26) * s))
                ld.line(pts, fill=col((170, 182, 176, 26 - k * 3)), width=int((10 + k * 2) * s), joint="curve")
        else:
            # 倒影：左右略拉伸、向下的椭圆 + 波纹切割
            ld.ellipse([cx - 112 * s, base_y - 130 * s, cx + 112 * s, base_y + 10 * s], fill=col((14, 24, 23, 210)))
            ld.ellipse([cx - 70 * s, base_y - 215 * s, cx + 70 * s, base_y - 120 * s], fill=col((14, 24, 23, 180)))
            ld.line([(cx - 74 * s, base_y - 128 * s), (cx + 74 * s, base_y - 128 * s)], fill=col((100, 30, 32, 170)), width=int(8 * s))
            for w_, a_ in ((7, 24), (4, 46), (2, 110)):
                ld.arc([cx - 112 * s, base_y - 130 * s, cx + 112 * s, base_y + 10 * s], 130, 240, fill=col((150, 170, 160, a_)), width=int(w_ * s))
        return layer

    # 葫芦倒影（先画，位于水面）
    refl = draw_gourd(None, gx, gy + 6, 1.0, flip=True, alpha_mul=1.0)
    # 倒影打散：横向波纹切割
    rarr = np.array(refl).astype(np.float32)
    yy = np.arange(H)[:, None]
    band = 0.55 + 0.45 * np.sin(yy * 0.42) * np.sin(yy * 1.31 + 1.0)
    rarr[:, :, 3] *= np.clip(0.35 + 0.6 * band, 0, 1)
    refl = Image.fromarray(np.clip(rarr, 0, 255).astype(np.uint8), "RGBA")
    refl = refl.filter(ImageFilter.GaussianBlur(1.6))
    img = Image.alpha_composite(img, refl)
    d = ImageDraw.Draw(img, "RGBA")

    # 葫芦左侧暖光（灯笼/萤光映亮）
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([gx - 200, gy - 320, gx + 200, gy + 40], fill=(224, 164, 88, 26))
    gd.ellipse([gx - 60, gy - 420, gx + 60, gy - 260], fill=(224, 164, 88, 22))
    glow = glow.filter(ImageFilter.GaussianBlur(40))
    img = Image.alpha_composite(img, glow)
    d = ImageDraw.Draw(img, "RGBA")

    # 葫芦本体
    body = draw_gourd(None, gx, gy, 1.0, flip=False, alpha_mul=1.0)
    img = Image.alpha_composite(img, body)
    d = ImageDraw.Draw(img, "RGBA")
    # 葫芦上的一点暖色灯影（右下边缘反光）
    d.arc([gx - 110, gy - 205, gx + 110, gy], 20, 100, fill=(224, 164, 88, 60), width=4)

    # 葫芦下方的水面涟漪圈
    for (rx, ry, a) in ((190, 30, 54), (250, 42, 34), (320, 54, 22)):
        d.ellipse([gx - rx, gy - ry, gx + rx, gy + ry], outline=(170, 184, 180, a), width=2)
    # 芦苇/水草（左下与右下角前景）
    for (ax, ay, n_, col_) in ((40, 1080, 26, (6, 12, 12, 255)), (760, 1080, 22, (6, 12, 12, 255)), (1700, 1080, 18, (5, 10, 10, 255))):
        r2 = np.random.default_rng(ax)
        for k in range(n_):
            bx = ax + r2.uniform(-60, 90)
            hh = r2.uniform(90, 270)
            lean = r2.uniform(-40, 40)
            pts = []
            for j in range(12):
                t = j / 11.0
                pts.append((bx + lean * t * t + math.sin(t * 3 + k) * 8, ay - hh * t))
            d.line(pts, fill=col_, width=r2.choice([2, 3, 4]))
            # 芦花
            if r2.random() < 0.4:
                px, py = pts[-1]
                d.ellipse([px - 5, py - 16, px + 5, py + 8], fill=(92, 108, 102, 150))

    # ---------- 画面左侧的淡墨远山（标题后方，保持低对比） ----------
    # 左下角大块墨山与枯树枝（压住左下，与 ui 底部操作提示呼应但不过重）
    d.polygon([(0, 1080), (0, 900), (140, 850), (300, 880), (420, 940), (560, 1010), (640, 1080)], fill=(9, 15, 16, 200))
    # 左侧枯枝（从左上角探入一点）
    for pts in ([(0, 60), (90, 84), (170, 138), (240, 160)], [(90, 84), (130, 40), (160, -10)], [(170, 138), (240, 190), (300, 200)]):
        d.line(pts, fill=(6, 10, 11, 230), width=5, joint="curve")

    # ---------- 飞鸟（几只墨点） ----------
    for (bx, by, s2) in ((980, 360, 1.0), (1020, 340, 0.8), (1055, 372, 0.9), (940, 392, 0.7), (1100, 330, 0.65)):
        d.line([(bx - 9 * s2, by), (bx, by - 4 * s2), (bx + 9 * s2, by - 1 * s2)], fill=(8, 12, 13, 200), width=2)

    # ---------- 萤光/酒气光点（静态点，动态萤火由 ui 叠） ----------
    for i in range(46):
        fx = rng.uniform(900, 1740)
        fy = rng.uniform(600, 1020)
        rr2 = rng.uniform(1.2, 3.4)
        a = rng.uniform(70, 190)
        d.ellipse([fx - rr2 * 3, fy - rr2 * 3, fx + rr2 * 3, fy + rr2 * 3], fill=(224, 180, 100, int(a * 0.18)))
        d.ellipse([fx - rr2, fy - rr2, fx + rr2, fy + rr2], fill=(246, 216, 150, int(a)))

    # ---------- 暗角与压边 ----------
    y, x = np.mgrid[0:H, 0:W]
    nx = (x + 0.5) / W * 2 - 1
    ny = (y + 0.5) / H * 2 - 1
    rad = np.sqrt((nx * 0.94) ** 2 + (ny * 0.98) ** 2)
    vig = np.clip((rad - 0.55) / 0.68, 0, 1) ** 1.7
    arr = np.array(img).astype(np.float32)
    arr[:, :, :3] *= (1 - vig[:, :, None] * 0.66)
    # 四周再压一点暗
    edge = np.clip(np.maximum(np.abs(nx), np.abs(ny)) - 0.86, 0, 1) / 0.14
    arr[:, :, :3] *= (1 - edge[:, :, None] * 0.30)
    # 整体颗粒（细微噪点）
    r3 = np.random.default_rng(8)
    arr[:, :, :3] = np.clip(arr[:, :, :3] + (r3.random((H, W, 1)) - 0.5) * 5.0, 0, 255)
    out = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA").convert("RGB")

    # 输出 1920×1080 RGB 不透明 PNG
    save(out, "keyart/menu_ink.png")
    print("keyart done")


if __name__ == "__main__":
    main()
