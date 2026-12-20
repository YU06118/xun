# -*- coding: utf-8 -*-
"""《醺》程序化美术工具库（Pillow + numpy）。

所有生成脚本仅依赖本文件；随机数全部使用固定种子，重复运行结果一致。
色板与规范见 docs/art/visual_style.md。
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
ART_DIR = os.path.join(ROOT, "assets", "art")

FONT_KAI = r"C:\Windows\Fonts\STKAITI.TTF"
FONT_XING = r"C:\Windows\Fonts\STXINGKA.TTF"
FONT_SONG = r"C:\Windows\Fonts\STSONG.TTF"


def hx(s, a=255):
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), int(a))


# ---------------------------------------------------------------- 六色骨架
INK = hx("#141414")
TEAL = hx("#5C7A80")
MOON = hx("#E8E4D8")
WINE = hx("#8C2F32")
GOLD = hx("#B08D57")
MIST = hx("#9AA3A3")
# 辅助三色
BAMBOO = hx("#2E4A3C")
DREG = hx("#C9A14A")   # 酒糟金
LAMP = hx("#E0A458")   # 灯火暖橙

# ---------------------------------------------------------------- 色阶（暗→亮）
RINK = ["#08090A", "#0D0F10", "#141414", "#1B1E20", "#24292B", "#2E3436", "#3B4346", "#4C5659"]
RTEAL = ["#101C1F", "#182A2E", "#213B40", "#2B4E55", "#3A6069", "#4A727A", "#5C7A80", "#75939A", "#93ADB2", "#B9CBCE"]
RMOON = ["#5A5850", "#767268", "#949085", "#B4B0A5", "#D2CEC2", "#E8E4D8", "#F6F3EA"]
RWINE = ["#230C0E", "#351114", "#4B171A", "#611E22", "#78262A", "#8C2F32", "#A84142", "#C25A56", "#DA7C74"]
RGOLD = ["#2C2114", "#40301C", "#574024", "#6F542E", "#8A6C42", "#A07E4C", "#B08D57", "#C9A14A", "#DDBB78", "#F0D9A6"]
RMIST = ["#3A4143", "#4A5254", "#5C6567", "#6F797A", "#828C8D", "#9AA3A3", "#B4BCBC", "#D0D6D6"]
RBAMBOO = ["#0A1510", "#101F18", "#16261F", "#1D3329", "#253F33", "#2E4A3C", "#3F6350", "#587F66", "#7FA083", "#A3C0A4"]
RLAMP = ["#3A2210", "#522F16", "#6B3F1E", "#845026", "#9A5E2C", "#B26F36", "#C07F3D", "#D5924A", "#E0A458", "#F2C77A"]
RSKIN = ["#55382C", "#6E4A39", "#8A6552", "#A47B62", "#B98E72", "#C89A7C", "#DAB294", "#E8C8AA"]
RWOOD = ["#14100C", "#1E1711", "#2A2018", "#37291E", "#463426", "#57402D", "#6B4E36", "#82603F", "#9A744C"]

WHITE_RAMP = [hx(c) for c in RMOON]
TEAL_RAMP = [hx(c) for c in RTEAL]
GOLD_RAMP = [hx(c) for c in RGOLD]
BAMBOO_RAMP = [hx(c) for c in RBAMBOO]
WINE_RAMP = [hx(c) for c in RWINE]
RINK_RAMP = [hx(c) for c in RINK]
LAMP_RAMP = [hx(c) for c in RLAMP]
WOOD_RAMP = [hx(c) for c in RWOOD]


def mix(c1, c2, t, a=None):
    t = max(0.0, min(1.0, float(t)))
    r = int(round(c1[0] + (c2[0] - c1[0]) * t))
    g = int(round(c1[1] + (c2[1] - c1[1]) * t))
    b = int(round(c1[2] + (c2[2] - c1[2]) * t))
    if a is None:
        a = c1[3] if len(c1) > 3 else 255
    return (r, g, b, int(a))


def dark(c, t, a=None):
    return mix(c, (0, 0, 0, 255), t, a)


def light(c, t, a=None):
    return mix(c, (255, 255, 255, 255), t, a)


def alpha(c, a):
    return (c[0], c[1], c[2], int(a))


def periodic_noise(size, seed, sigma):
    """周期（可无缝平铺）的平滑噪声，0..1。"""
    rng = np.random.default_rng(seed)
    w = rng.standard_normal((size, size))
    F = np.fft.fft2(w)
    ky = np.fft.fftfreq(size)[:, None]
    kx = np.fft.fftfreq(size)[None, :]
    G = np.exp(-2.0 * (math.pi ** 2) * (sigma ** 2) * (kx * kx + ky * ky))
    n = np.fft.ifft2(F * G).real
    lo, hi = float(n.min()), float(n.max())
    return (n - lo) / (hi - lo + 1e-9)


def fbm(size, seed, sigmas=(20.0, 8.0, 3.0, 1.2), weights=(0.5, 0.28, 0.15, 0.07)):
    out = np.zeros((size, size))
    for i, (s, w) in enumerate(zip(sigmas, weights)):
        out += periodic_noise(size, seed + i * 131, s) * w
    lo, hi = float(out.min()), float(out.max())
    return (out - lo) / (hi - lo + 1e-9)


def ramp_map(h, ramp, seed=0, jitter=0.06):
    """把 0..1 高度图映射到色阶列表（带轻微有序抖动）。"""
    arr = np.zeros((h.shape[0], h.shape[1], 4), dtype=np.uint8)
    rng = np.random.default_rng(seed)
    idx = np.floor((h + (rng.random(h.shape) - 0.5) * jitter) * (len(ramp) - 1) + 0.5)
    idx = np.clip(idx, 0, len(ramp) - 1).astype(int)
    for i, c in enumerate(ramp):
        m = idx == i
        if m.any():
            arr[m] = c
    return Image.fromarray(arr, "RGBA")


def save(im, rel):
    if not isinstance(im, Image.Image):
        im = im.image()
    path = os.path.join(ART_DIR, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im.save(path, "PNG", optimize=True)
    return path


def load_font(path, size):
    for p in (path, FONT_KAI, FONT_SONG):
        try:
            return ImageFont.truetype(p, size)
        except Exception:
            continue
    return ImageFont.load_default()


class Pix:
    """像素画布：1 单位 = 1 像素，无抗锯齿填充，RGBA 透明底。"""

    def __init__(self, w, h):
        self.w, self.h = int(w), int(h)
        self.im = Image.new("RGBA", (self.w, self.h), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)

    # -- 基础图元（坐标上限为包含） --------------------------------
    def p(self, x, y, c, a=None):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            if a is None:
                a = c[3] if len(c) > 3 else 255
            if a >= 255:
                self.im.putpixel((x, y), (c[0], c[1], c[2], 255))
            else:
                old = self.im.getpixel((x, y))
                if old[3] >= 250:
                    self.im.putpixel((x, y), mix(old, c, a / 255.0))
                else:
                    na = old[3] + int(a * (1 - old[3] / 255.0))
                    self.im.putpixel((x, y), (c[0], c[1], c[2], min(255, na)))

    def rect(self, x0, y0, x1, y1, c, a=None):
        if x1 < x0:
            x0, x1 = x1, x0
        if y1 < y0:
            y0, y1 = y1, y0
        self.d.rectangle([int(round(x0)), int(round(y0)), int(round(x1)), int(round(y1))],
                         fill=alpha(c, a if a is not None else (c[3] if len(c) > 3 else 255)))

    def poly(self, pts, c, a=None):
        self.d.polygon([(int(round(x)), int(round(y))) for x, y in pts],
                       fill=alpha(c, a if a is not None else (c[3] if len(c) > 3 else 255)))

    def ell(self, cx, cy, rx, ry, c, a=None):
        self.d.ellipse([int(round(cx - rx)), int(round(cy - ry)), int(round(cx + rx)), int(round(cy + ry))],
                       fill=alpha(c, a if a is not None else (c[3] if len(c) > 3 else 255)))

    def line(self, x0, y0, x1, y1, c, w=1, a=None):
        self.d.line([(int(round(x0)), int(round(y0))), (int(round(x1)), int(round(y1)))],
                    fill=alpha(c, a if a is not None else (c[3] if len(c) > 3 else 255)), width=int(w))

    def pline(self, pts, c, w=1, a=None):
        self.d.line([(int(round(x)), int(round(y))) for x, y in pts],
                    fill=alpha(c, a if a is not None else (c[3] if len(c) > 3 else 255)),
                    width=int(w), joint="curve")

    def hline(self, x0, x1, y, c, w=1, a=None):
        self.rect(x0, y, x1, y + w - 1, c, a)

    def vline(self, x, y0, y1, c, w=1, a=None):
        self.rect(x, y0, x + w - 1, y1, c, a)

    # -- 图层合成 ---------------------------------------------------
    def paste(self, other, x=0, y=0):
        layer = Image.new("RGBA", (self.w, self.h), (0, 0, 0, 0))
        layer.paste(other.im if isinstance(other, Pix) else other, (int(x), int(y)))
        self.im = Image.alpha_composite(self.im, layer)
        self.d = ImageDraw.Draw(self.im)

    def overlay(self, layer):
        """叠加一张同尺寸 RGBA PIL 图。"""
        self.im = Image.alpha_composite(self.im, layer)
        self.d = ImageDraw.Draw(self.im)

    # -- 轮廓：在所有不透明像素外侧补 1px 墨线 -----------------------
    def outline(self, c=INK, diag=False, corner_cut=False, c_alpha=255):
        arr = np.array(self.im)
        mask = arr[:, :, 3] > 40
        pad = np.pad(mask, 1, mode="constant", constant_values=False)
        nb = np.zeros_like(mask)
        shifts = [(0, 0), (0, 2), (2, 0), (2, 2)]
        if diag:
            shifts += [(0, 1), (0, 1)]
        # 上、下、左、右
        nb |= pad[0:-2, 1:-1] | pad[2:, 1:-1] | pad[1:-1, 0:-2] | pad[1:-1, 2:]
        if diag:
            nb |= pad[0:-2, 0:-2] | pad[0:-2, 2:] | pad[2:, 0:-2] | pad[2:, 2:]
        edge = nb & ~mask
        rgb = alpha(c, c_alpha)
        arr[edge] = rgb[:4]
        self.im = Image.fromarray(arr, "RGBA")
        self.d = ImageDraw.Draw(self.im)
        return self

    def inner_outline(self, c=INK, a=160):
        """给不透明区域边缘内侧压 1px 暗线（体积感）。"""
        arr = np.array(self.im)
        mask = arr[:, :, 3] > 200
        pad = np.pad(mask, 1, mode="constant", constant_values=False)
        nb = pad[0:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, 0:-2] & pad[1:-1, 2:]
        edge = mask & ~nb
        tint = np.array(alpha(c, a), dtype=np.float32)
        col = arr[edge].astype(np.float32)
        t = a / 255.0
        col[:, :3] = col[:, :3] * (1 - t) + tint[:3] * t
        arr[edge] = col.astype(np.uint8)
        self.im = Image.fromarray(arr, "RGBA")
        self.d = ImageDraw.Draw(self.im)
        return self

    def rotated_copy(self):
        return Pix(self.w, self.h)

    # -- 输出 -------------------------------------------------------
    def flipped_h(self):
        p = Pix(self.w, self.h)
        p.im = self.im.transpose(Image.FLIP_LEFT_RIGHT)
        p.d = ImageDraw.Draw(p.im)
        return p

    def blurred(self, radius):
        return self.im.filter(ImageFilter.GaussianBlur(radius))

    def image(self):
        return self.im

    def save(self, rel):
        return save(self.im, rel)


def wrap_stamp(draw, x, y, fn, size):
    """在 size×size 周期画布上做环绕绘制。fn(dx, dy) 实际落笔。"""
    for ox in (-size, 0, size):
        for oy in (-size, 0, size):
            if -16 <= x + ox <= size + 16 and -16 <= y + oy <= size + 16:
                fn(x + ox, y + oy)


def text_on(draw, xy, txt, size, fill, font_path=FONT_KAI, anchor="mm", stroke=0, stroke_fill=None):
    font = load_font(font_path, size)
    draw.text(xy, txt, font=font, fill=fill, anchor=anchor, stroke_width=stroke, stroke_fill=stroke_fill)
