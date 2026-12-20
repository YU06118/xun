# -*- coding: utf-8 -*-
"""UI 材质：漆器九宫格面板、金框、按钮三态、暗角、宣纸、标题墨迹、水墨飞白、图标（48×48）。
运行：python tools/art/gen_ui.py
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from artlib import (BAMBOO, DREG, FONT_KAI, FONT_XING, GOLD, INK, LAMP, MIST, MOON, TEAL, WINE, fbm, hx,
                    load_font, mix, periodic_noise, save)

# 各文件尺寸（与 ui 代理约定）
PANEL_SIZE = 96       # 九宫格：四角 32px
PANEL_MARGIN = 32
BTN_SIZE = 64         # 九宫格：四角 16px
BTN_MARGIN = 16


def _grad_v(w, h, c_top, c_bot):
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    for y in range(h):
        t = y / max(1, h - 1)
        c = mix(c_top, c_bot, t)
        arr[y, :] = c
    return Image.fromarray(arr, "RGBA")


def _grad_h(w, h, c_left, c_right):
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    for x in range(w):
        t = x / max(1, w - 1)
        c = mix(c_left, c_right, t)
        arr[:, x] = c
    return Image.fromarray(arr, "RGBA")


def panel_lacquer(size=96, accent=False):
    """漆器面板九宫格：深墨底 + 细金双线 + 四角回纹 + 内发光 + 顶部高光。中心区保持纯净可拉伸。"""
    S = size
    m = PANEL_MARGIN
    # 底：上暖下冷的暗漆渐变 + 细颗粒
    base = _grad_v(S, S, hx("#1B1A18"), hx("#111112")).convert("RGBA")
    arr = np.array(base)
    rng = np.random.default_rng(7)
    grain = (rng.random((S, S, 1)) - 0.5) * 8
    arr[:, :, :3] = np.clip(arr[:, :, :3].astype(np.float32) + grain, 0, 255).astype(np.uint8)
    # 漆面竖向光泽（仅两端，中心平稳）
    for y in range(S):
        v = math.sin(y / (S - 1) * math.pi)
        arr[y, :, :3] = np.clip(arr[y, :, :3].astype(np.float32) + v * 6, 0, 255).astype(np.uint8)
    im = Image.fromarray(arr, "RGBA")
    d = ImageDraw.Draw(im)
    gold = hx("#C9A14A") if accent else hx("#B08D57")
    gold_hi = hx("#F0D9A6")
    gold_dk = hx("#6F542E")
    # 外框 1px 暗线
    d.rectangle([0, 0, S - 1, S - 1], outline=hx("#070707"))
    d.rectangle([1, 1, S - 2, S - 2], outline=gold_dk)
    # 主金线（外）
    d.rectangle([2, 2, S - 3, S - 3], outline=(gold[0], gold[1], gold[2], 235))
    # 高光角（左上）
    for i in range(3, S // 2, 1):
        pass
    # 内细线（双线）
    d.rectangle([6, 6, S - 7, S - 7], outline=(gold[0], gold[1], gold[2], 120))
    d.rectangle([7, 7, S - 8, S - 8], outline=(gold_dk[0], gold_dk[1], gold_dk[2], 170))
    # 四角回纹（L 形勾云，仅在内侧 32px 区域）
    k = 10
    for (ox, oy, sx, sy) in ((k, k, 1, 1), (S - 1 - k, k, -1, 1), (k, S - 1 - k, 1, -1), (S - 1 - k, S - 1 - k, -1, -1)):
        # 回纹主笔
        pts = [(0, 12), (0, 0), (12, 0)]
        d.line([(ox + sx * px, oy + sy * py) for px, py in pts], fill=(gold[0], gold[1], gold[2], 220), width=2)
        pts2 = [(3, 9), (3, 3), (9, 3), (9, 6), (6, 6)]
        d.line([(ox + sx * px, oy + sy * py) for px, py in pts2], fill=(gold_hi[0], gold_hi[1], gold_hi[2], 200), width=1)
        # 角点金珠
        d.rectangle([ox + sx * 10 - 1, oy + sy * 2 - 1, ox + sx * 10 + 1, oy + sy * 2 + 1], fill=(gold_hi[0], gold_hi[1], gold_hi[2], 220))
    # 四边中点的回纹小饰（仅靠边，不侵入中心拉伸区）
    cx, cy = S // 2, S // 2
    for (px, py, sx, sy) in ((cx, 3, 1, 1), (cx, S - 4, 1, -1)):
        d.line([(px - 5, py), (px - 2, py + sy * 2), (px + 2, py + sy * 2), (px + 5, py)], fill=(gold[0], gold[1], gold[2], 200), width=1)
    # 顶边高光（模拟漆面反光）
    d.line([(m, 2), (S - m, 2)], fill=(gold_hi[0], gold_hi[1], gold_hi[2], 150), width=1)
    d.line([(m, S - 3), (S - m, S - 3)], fill=(gold_dk[0], gold_dk[1], gold_dk[2], 200), width=1)
    # 内阴影（四边向内的柔和暗带，位于被拉伸区之前，保证中心均匀）
    sh = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    dsh = ImageDraw.Draw(sh)
    for i in range(8):
        a = int(46 * (1 - i / 8.0) ** 1.6)
        dsh.rectangle([8 + i, 8 + i, S - 9 - i, S - 9 - i], outline=(0, 0, 0, a))
    im = Image.alpha_composite(im, sh)
    return im


def button_state(kind):
    """按钮九宫格 64×64，四角 16px。
    normal：墨漆底 + 细金线；hover：金线加亮 + 内发光；pressed：金底 + 深色边（文字为墨色）。"""
    S = BTN_SIZE
    if kind == "normal":
        top, bot = hx("#23211E"), hx("#121211")
        line = hx("#B08D57"); line_hi = hx("#DDBB78"); bg_line = hx("#3A2E1E")
        glow = None
    elif kind == "hover":
        top, bot = hx("#33291C"), hx("#1A1510")
        line = hx("#F0D9A6"); line_hi = hx("#FFF3D0"); bg_line = hx("#8A6C42")
        glow = (224, 164, 88, 46)
    else:  # pressed
        top, bot = hx("#DDBB78"), hx("#9A7A44")
        line = hx("#FFF3D0"); line_hi = hx("#FFFFFF"); bg_line = hx("#463426")
        glow = None
    base = _grad_v(S, S, top, bot).convert("RGBA")
    # 细颗粒
    arr = np.array(base)
    rng = np.random.default_rng(11 if kind != "pressed" else 13)
    g = (rng.random((S, S, 1)) - 0.5) * 7
    arr[:, :, :3] = np.clip(arr[:, :, :3].astype(np.float32) + g, 0, 255).astype(np.uint8)
    im = Image.fromarray(arr, "RGBA")
    if glow is not None:
        gim = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        gd = ImageDraw.Draw(gim)
        gd.rectangle([4, 4, S - 5, S - 5], outline=glow)
        gim = gim.filter(ImageFilter.GaussianBlur(2.2))
        im = Image.alpha_composite(im, gim)
    d = ImageDraw.Draw(im)
    # 外描边
    d.rectangle([0, 0, S - 1, S - 1], outline=hx("#070707"))
    d.rectangle([1, 1, S - 2, S - 2], outline=bg_line)
    d.rectangle([2, 2, S - 3, S - 3], outline=line)
    # 内细线
    d.rectangle([5, 5, S - 6, S - 6], outline=(line[0], line[1], line[2], 90))
    # 四角小切角饰
    for (ox, oy, sx, sy) in ((4, 4, 1, 1), (S - 5, 4, -1, 1), (4, S - 5, 1, -1), (S - 5, S - 5, -1, -1)):
        d.line([(ox + sx * 0, oy + sy * 5), (ox + sx * 0, oy + sy * 0), (ox + sx * 5, oy + sy * 0)], fill=(line_hi[0], line_hi[1], line_hi[2], 220), width=1)
    # 顶边内高光条（漆面反光）
    if kind != "pressed":
        for x in range(6, S - 6):
            a = int(50 * math.sin((x - 6) / max(1, S - 13) * math.pi))
            d.point((x, 3), fill=(255, 240, 210, a))
    else:
        for x in range(6, S - 6):
            d.point((x, 3), fill=(255, 248, 225, 120))
    return im


def vignette(size=512):
    """径向暗角：中心透明，四周墨黑（alpha 渐进，乘性叠在 HUD/世界之上）。"""
    S = size
    y, x = np.mgrid[0:S, 0:S]
    nx = (x + 0.5) / S * 2 - 1
    ny = (y + 0.5) / S * 2 - 1
    # 椭圆（略宽），半径归一化
    r = np.sqrt((nx * 0.98) ** 2 + (ny * 0.98) ** 2)
    # 从 0.55 开始出现，到 1.2 完全暗；渐进曲线
    t = np.clip((r - 0.52) / 0.66, 0, 1)
    a = (t ** 1.7) * 0.92
    # 底部与四角更重
    corner = np.clip((np.abs(nx) * np.abs(ny)) * 1.3, 0, 1) * 0.25
    a = np.clip(a + corner * (t > 0.25), 0, 0.97)
    # 加入极细噪点避免色带
    rng = np.random.default_rng(23)
    a = a + (rng.random((S, S)) - 0.5) * 0.012
    a = np.clip(a, 0, 1)
    arr = np.zeros((S, S, 4), dtype=np.uint8)
    arr[:, :, 0] = 7
    arr[:, :, 1] = 9
    arr[:, :, 2] = 11
    arr[:, :, 3] = (a * 255).astype(np.uint8)
    return Image.fromarray(arr, "RGBA")


def paper_note(size=128):
    """宣纸/旧纸底纹（可平铺的方形）：泛黄纸色 + 纤维 + 水渍 + 边缘微暗。用作 StyleBoxTexture 底。"""
    S = size
    h = fbm(S, 301, sigmas=(16.0, 6.0, 2.0), weights=(0.5, 0.3, 0.2))
    base = hx("#D9D0B8")
    arr = np.zeros((S, S, 4), dtype=np.uint8)
    for y in range(S):
        for x in range(S):
            v = h[y, x]
            c = mix(hx("#BEB394"), hx("#E6DFC9"), v)
            arr[y, x] = c
    rng = np.random.default_rng(302)
    # 纤维（短斜线）
    for i in range(240):
        x, y = rng.integers(0, S), rng.integers(0, S)
        ln = rng.integers(2, 7)
        dx, dy = rng.choice([-1, 0, 1]), rng.choice([-1, 0, 1])
        c = hx("#A89878") if i % 3 else hx("#F2ECD9")
        for k in range(ln):
            xx, yy = (x + dx * k) % S, (y + dy * k) % S
            r, g, b, _ = arr[yy, xx]
            r, g, b = int(r), int(g), int(b)
            t = 0.35
            arr[yy, xx] = (int(r + (int(c[0]) - r) * t), int(g + (int(c[1]) - g) * t), int(b + (int(c[2]) - b) * t), 255)
    # 水渍圈 / 霉点（淡而断续的旧纸渍，避免规则圆环）
    for i in range(10):
        cx, cy = rng.integers(0, S), rng.integers(0, S)
        rr = rng.integers(4, 12)
        start = rng.integers(0, 360)
        span = rng.integers(90, 230)
        for a_ in range(start, start + span, 7):
            if rng.random() < 0.38:
                continue
            r2 = rr + rng.uniform(-1.2, 1.2)
            for ox in (-S, 0, S):
                for oy in (-S, 0, S):
                    xx = int(cx + math.cos(math.radians(a_)) * r2 + ox) % S
                    yy = int(cy + math.sin(math.radians(a_)) * r2 * 0.82 + oy) % S
                    r, g, b, _ = arr[yy, xx]
                    arr[yy, xx] = (int(r * 0.94), int(g * 0.91), int(b * 0.85), 255)
    for i in range(26):
        x, y = rng.integers(0, S), rng.integers(0, S)
        r, g, b, _ = arr[y, x]
        arr[y, x] = (int(r * 0.82), int(g * 0.8), int(b * 0.72), 255)
    return Image.fromarray(arr, "RGBA")


def title_ink(w=640, h=260):
    """标题飞白墨迹：一道行书横掠的大笔触（起笔顿、行笔弧、收笔枯），沿笔势拉出飞白丝。"""
    S2 = 3
    W, H = w * S2, h * S2
    rng = np.random.default_rng(404)

    def spine(t):
        # (x, y, 半径因子)
        x = W * (0.06 + 0.86 * t)
        y = H * (0.66 - 0.26 * math.sin(t * math.pi * 0.9) + 0.06 * t)
        r = 0.36 + 0.30 * math.sin(t * math.pi) ** 0.7 + 0.22 * math.exp(-((t - 0.04) / 0.06) ** 2)
        r *= (1.0 - 0.55 * max(0.0, t - 0.72) / 0.28)
        return x, y, r

    layer = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(layer)
    steps = 150
    for i in range(steps + 1):
        t = i / steps
        x, y, r = spine(t)
        ry = H * 0.24 * r
        d.ellipse([x - ry * 0.55, y - ry * 0.5, x + ry * 0.55, y + ry * 0.5], fill=255)
    # 飞白：沿笔势的细长擦痕
    for i in range(170):
        t = rng.uniform(0.0, 0.97)
        x, y, r = spine(t)
        ry = H * 0.24 * r
        yy = y + rng.uniform(-0.86, 0.86) * ry * 0.5
        ln = rng.uniform(0.02, 0.09) * W * (0.5 + 0.7 * t)
        x2, y2, r2 = spine(min(1.0, t + 0.08))
        ang = math.atan2(y2 - y, x2 - x) if t < 0.9 else 0.0
        er = rng.uniform(1.2, 4.2) * S2 * (0.5 + 0.5 * t)
        d.line([(x, yy), (x + ln, yy + math.sin(ang) * ln * 0.8)], fill=0, width=max(1, int(er)))
    # 笔尖枯丝（收笔处）
    x, y, r = spine(0.99)
    for i in range(26):
        yy = y + rng.uniform(-0.5, 0.5) * H * 0.09
        ln = rng.uniform(0.02, 0.07) * W
        d.line([(x - ln * 0.3, yy), (x + ln, yy + rng.uniform(-2, 2) * S2)], fill=0, width=int(rng.uniform(0.8, 2.0) * S2))
    # 墨点飞溅（少量，贴近笔势上下）
    for i in range(34):
        t = rng.uniform(0.0, 1.0)
        x, y, r = spine(t)
        rx = rng.uniform(1.5, 6.0) * S2
        yy = y + rng.choice([-1, 1]) * H * rng.uniform(0.16, 0.34)
        xx = x + rng.uniform(-0.02, 0.02) * W
        d.ellipse([xx - rx, yy - rx * 0.7, xx + rx, yy + rx * 0.7], fill=int(rng.integers(120, 230)))
    layer = layer.resize((w, h), Image.LANCZOS)
    layer = layer.filter(ImageFilter.GaussianBlur(0.4))
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    arr[:, :, 0] = 10
    arr[:, :, 1] = 10
    arr[:, :, 2] = 12
    arr[:, :, 3] = np.array(layer)
    return Image.fromarray(arr, "RGBA")


def ink_swash(w, h, seed, horizontal=True):
    """水墨飞白条：横向/竖向笔触，供标题、分隔、转场。"""
    rng = np.random.default_rng(seed)
    layer = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(layer)
    n = 14
    for i in range(n):
        t = i / (n - 1)
        xx = (t * 0.92 + 0.04) * w
        yy = h * (0.5 + 0.12 * math.sin(t * 2.8 + seed) + rng.uniform(-0.05, 0.05))
        rx = w * (0.035 + 0.03 * math.sin(t * math.pi))
        ry = h * (0.28 + 0.16 * math.sin(t * math.pi + 0.4)) * rng.uniform(0.6, 1.0)
        d.ellipse([xx - rx, yy - ry, xx + rx, yy + ry], fill=230)
    for i in range(40):
        t = rng.uniform(0.08, 0.95)
        xx = t * w
        yy = h * (0.5 + rng.uniform(-0.22, 0.22))
        ln = rng.uniform(0.03, 0.16) * w
        d.line([(xx, yy), (xx + ln, yy + rng.uniform(-2, 2))], fill=0, width=rng.integers(1, 3))
    layer = layer.filter(ImageFilter.GaussianBlur(0.5))
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    arr[:, :, 0] = 9
    arr[:, :, 1] = 11
    arr[:, :, 2] = 12
    arr[:, :, 3] = np.array(layer)
    return Image.fromarray(arr, "RGBA")


# ============================================================ 图标 48×48
def _icon_canvas():
    p_img = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    return p_img


def _icon_base(bg=True):
    """图标底：圆角墨漆牌 + 金线（统一图标外框）。"""
    S = 48
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    if bg:
        d.rounded_rectangle([2, 2, 45, 45], radius=7, fill=(18, 18, 19, 235), outline=(70, 54, 30, 255), width=1)
        d.rounded_rectangle([3, 3, 44, 44], radius=6, outline=(176, 141, 87, 170), width=1)
        # 顶部高光
        d.arc([6, 5, 41, 26], 200, 340, fill=(240, 217, 166, 70), width=1)
    return im, d


def icon_gourd():
    """酒葫芦图标：金葫芦 + 红绳 + 高光。48×48。"""
    im, d = _icon_base()
    # 葫芦
    d.ellipse([12, 24, 36, 42], fill=(70, 48, 22, 255))
    d.ellipse([13, 25, 35, 41], fill=(201, 161, 74, 255))
    d.ellipse([16, 27, 28, 37], fill=(240, 217, 166, 200))
    d.ellipse([19, 10, 29, 24], fill=(70, 48, 22, 255))
    d.ellipse([20, 11, 28, 23], fill=(201, 161, 74, 255))
    d.ellipse([21, 12, 26, 18], fill=(240, 217, 166, 190))
    # 红绳腰
    d.rectangle([17, 23, 31, 25], fill=(140, 47, 50, 255))
    d.line([17, 23, 31, 23], fill=(194, 90, 86, 255))
    # 塞
    d.rectangle([21, 6, 27, 10], fill=(107, 78, 54, 255))
    d.line([21, 6, 27, 6], fill=(176, 141, 87, 255))
    # 红穗
    d.line([31, 25, 35, 34], fill=(140, 47, 50, 255), width=2)
    d.line([35, 34, 34, 41], fill=(201, 161, 74, 255))
    d.line([35, 34, 37, 40], fill=(140, 47, 50, 255))
    return im


def icon_heart():
    """心/生命图标：酒红心 + 金边 + 高光。"""
    im, d = _icon_base()
    # 心形（多边形+圆）
    d.ellipse([10, 13, 24, 27], fill=(75, 23, 26, 255))
    d.ellipse([24, 13, 38, 27], fill=(75, 23, 26, 255))
    d.polygon([(11, 23), (37, 23), (24, 40)], fill=(75, 23, 26, 255))
    d.ellipse([12, 14, 23, 25], fill=(168, 65, 66, 255))
    d.ellipse([25, 14, 36, 25], fill=(168, 65, 66, 255))
    d.polygon([(13, 23), (35, 23), (24, 38)], fill=(168, 65, 66, 255))
    d.ellipse([14, 16, 20, 20], fill=(218, 124, 116, 180))
    d.arc([11, 13, 37, 34], 180, 360, fill=(240, 217, 166, 170), width=1)
    # 小裂纹
    d.line([(24, 18), (21, 24), (26, 28), (23, 34)], fill=(75, 23, 26, 220), width=1)
    return im


def icon_sword():
    """剑图标：斜置长剑 + 金格 + 红穗。"""
    im, d = _icon_base()
    # 剑身（斜向）
    d.polygon([(36, 8), (40, 10), (17, 35), (14, 32)], fill=(150, 170, 174, 255))
    d.polygon([(36, 8), (38, 9), (16, 34), (15, 33)], fill=(232, 228, 216, 255))
    d.line([(35, 10), (16, 33)], fill=(92, 122, 128, 255), width=1)
    # 剑格（金）
    d.line([(10, 29), (19, 38)], fill=(176, 141, 87, 255), width=4)
    d.line([(11, 29), (19, 37)], fill=(240, 217, 166, 255), width=1)
    # 剑柄
    d.line([(13, 36), (8, 41)], fill=(70, 52, 36, 255), width=3)
    d.line([(13, 36), (9, 40)], fill=(176, 141, 87, 255), width=1)
    # 穗
    d.line([(7, 42), (5, 45)], fill=(140, 47, 50, 255), width=2)
    d.line([(7, 42), (9, 46)], fill=(201, 161, 74, 255), width=1)
    # 剑气高光
    d.point((34, 10), fill=(255, 255, 255, 230))
    d.line([(28, 17), (20, 26)], fill=(255, 255, 255, 130))
    return im


def icon_wine_jar():
    """酒坛图标：陶坛 + 红布封口 + 黄封条。"""
    im, d = _icon_base()
    d.ellipse([11, 16, 37, 42], fill=(42, 24, 16, 255))
    d.ellipse([13, 17, 35, 40], fill=(92, 58, 38, 255))
    d.ellipse([16, 19, 26, 34], fill=(138, 90, 58, 190))
    d.ellipse([17, 21, 21, 27], fill=(240, 217, 184, 160))
    # 坛颈
    d.rectangle([18, 11, 30, 17], fill=(74, 46, 30, 255))
    # 红布
    d.polygon([(14, 13), (17, 8), (24, 6), (31, 8), (34, 13), (29, 15), (24, 13), (19, 15)], fill=(140, 47, 50, 255))
    d.line([(17, 9), (24, 8), (30, 10)], fill=(194, 90, 86, 255))
    # 麻绳
    d.line([(15, 13), (33, 13)], fill=(181, 162, 122, 255), width=2)
    d.line([(16, 15), (32, 15)], fill=(122, 101, 64, 255), width=1)
    # 封条
    d.rectangle([20, 20, 28, 36], fill=(201, 161, 74, 255))
    d.rectangle([20, 20, 28, 22], fill=(140, 106, 46, 255))
    # 「酒」字简笔
    d.line([(22, 25), (26, 25)], fill=(97, 30, 34, 255))
    d.line([(24, 24), (24, 28)], fill=(97, 30, 34, 255))
    d.line([(22, 29), (26, 29)], fill=(97, 30, 34, 255))
    d.line([(22, 29), (22, 33)], fill=(97, 30, 34, 255))
    d.line([(26, 29), (26, 33)], fill=(97, 30, 34, 255))
    d.line([(22, 31), (26, 31)], fill=(97, 30, 34, 255))
    return im


def icon_scroll():
    """卷轴/纸条图标。"""
    im, d = _icon_base()
    # 纸
    d.polygon([(13, 12), (35, 10), (37, 34), (30, 38), (14, 36)], fill=(90, 84, 64, 255))
    d.polygon([(14, 12), (34, 10), (35, 33), (29, 36), (15, 34)], fill=(217, 208, 184, 255))
    # 字行
    for i in range(4):
        yy = 16 + i * 5
        d.line([(18, yy), (30 - (i % 2) * 3, yy - 1)], fill=(27, 26, 22, 220), width=1)
        d.line([(18, yy + 1), (24, yy)], fill=(58, 56, 48, 170))
    # 红印
    d.rectangle([26, 28, 31, 33], fill=(140, 47, 50, 255))
    d.rectangle([27, 29, 30, 32], outline=(217, 208, 184, 255))
    # 卷轴杆
    d.line([(8, 11), (39, 8)], fill=(58, 42, 28, 255), width=4)
    d.line([(9, 10), (38, 7)], fill=(176, 141, 87, 255), width=1)
    d.ellipse([6, 9, 11, 14], fill=(201, 161, 74, 255))
    d.ellipse([36, 5, 41, 10], fill=(176, 141, 87, 255))
    return im


def icon_lock():
    """规则/锁图标：金锁 + 锁梁 + 红芯。"""
    im, d = _icon_base()
    # 锁梁
    d.arc([15, 8, 33, 30], 180, 360, fill=(201, 161, 74, 255), width=4)
    d.arc([16, 9, 32, 29], 180, 360, fill=(240, 217, 166, 255), width=1)
    d.line([(15, 19), (15, 26)], fill=(201, 161, 74, 255), width=4)
    d.line([(33, 19), (33, 26)], fill=(140, 106, 46, 255), width=4)
    # 锁体
    d.rounded_rectangle([10, 22, 38, 41], radius=4, fill=(70, 52, 28, 255))
    d.rounded_rectangle([12, 24, 36, 39], radius=3, fill=(176, 141, 87, 255))
    d.rectangle([14, 25, 34, 28], fill=(240, 217, 166, 140))
    # 锁孔
    d.ellipse([21, 29, 27, 35], fill=(35, 23, 14, 255))
    d.polygon([(22, 32), (26, 32), (27, 38), (21, 38)], fill=(35, 23, 14, 255))
    d.ellipse([22, 30, 24, 32], fill=(140, 47, 50, 255))
    return im


def icon_moon():
    """月/夜图标：冷月 + 云气 + 山影。"""
    im, d = _icon_base()
    d.ellipse([14, 10, 34, 34], fill=(232, 228, 216, 255))
    d.ellipse([14, 10, 34, 34], outline=(240, 217, 166, 150))
    # 月面阴影（桂花纹理感）
    d.ellipse([20, 16, 26, 22], fill=(180, 176, 165, 110))
    d.ellipse([26, 24, 30, 28], fill=(180, 176, 165, 100))
    d.ellipse([18, 26, 22, 30], fill=(180, 176, 165, 90))
    # 云气（横过月前）
    d.arc([6, 20, 28, 36], 200, 350, fill=(154, 163, 163, 210), width=2)
    d.arc([18, 24, 44, 40], 190, 340, fill=(154, 163, 163, 170), width=2)
    # 底部山影
    d.polygon([(6, 42), (14, 34), (21, 40), (29, 33), (42, 42)], fill=(46, 74, 60, 235))
    d.line([(14, 34), (21, 40), (29, 33)], fill=(127, 160, 131, 170))
    return im


def main():
    save(panel_lacquer(PANEL_SIZE, False), "ui/panel_ink.png")
    save(panel_lacquer(PANEL_SIZE, True), "ui/panel_gold_frame.png")
    save(button_state("normal"), "ui/button_normal.png")
    save(button_state("hover"), "ui/button_hover.png")
    save(button_state("pressed"), "ui/button_pressed.png")
    save(vignette(512), "ui/vignette.png")
    save(paper_note(128), "ui/paper_note.png")
    save(title_ink(640, 260), "ui/title_ink.png")
    for i in range(3):
        save(ink_swash(512, 96, 500 + i), "ui/ink_swash_%d.png" % (i + 1))
    icons = {
        "gourd": icon_gourd(), "heart": icon_heart(), "sword": icon_sword(), "wine_jar": icon_wine_jar(),
        "scroll": icon_scroll(), "lock": icon_lock(), "moon": icon_moon(),
    }
    for name, im in icons.items():
        save(im, "ui/icons/%s.png" % name)
    print("ui done")


if __name__ == "__main__":
    main()
