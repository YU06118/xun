# -*- coding: utf-8 -*-
"""高清像素生成核心库（Python stdlib，无 PIL/numpy）。

规范见 docs/handoff/specs/配套文档/《醺·高清像素画风整体改版方案》.md：
1 美术像素 = 1 世界单位；1px 深色轮廓；RGBA 透明底；不抗锯齿、不平滑渐变。
PNG 用 zlib + struct 手写。
"""
import os
import struct
import zlib

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
ART_DIR = os.path.join(ROOT, "assets", "art", "hd_pixel")

# 主色板（方案 §3.2）
INK = "#141414"
TEAL = "#5C7A80"
MOON = "#E8E4D8"
WINE = "#8C2F32"
GOLD = "#B08D57"
MIST = "#9AA3A3"


def hx(s, a=255):
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), int(a))


def mix(c1, c2, t):
    t = max(0.0, min(1.0, float(t)))
    return tuple(int(round(c1[i] + (c2[i] - c1[i]) * t)) for i in range(3)) + (c1[3],)


def light(c, t):
    return mix(c, (255, 255, 255, 255), t)


def dark(c, t):
    return mix(c, (0, 0, 0, 255), t)


# ---------------------------------------------------------------- PNG 写入
def write_png(path, w, h, rows):
    """rows: list[list[(r,g,b,a)]]，长度 h，每行 w 个。"""
    def chunk(tag, data):
        body = tag + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body))

    raw = bytearray()
    for y in range(h):
        raw.append(0)
        row = rows[y]
        for x in range(w):
            r, g, b, a = row[x]
            raw += bytes((r, g, b, a))
    comp = zlib.compress(bytes(raw), 9)

    sig = b"\x89PNG\r\n\x1a\n"
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png = sig + chunk(b"IHDR", ihdr) + chunk(b"IDAT", comp) + chunk(b"IEND", b"")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(png)
    return path


# ---------------------------------------------------------------- 像素画布
class Canvas:
    def __init__(self, w, h):
        self.w, self.h = int(w), int(h)
        self.px = {}

    def _in(self, x, y):
        return 0 <= x < self.w and 0 <= y < self.h

    def set(self, x, y, c):
        x, y = int(round(x)), int(round(y))
        if self._in(x, y):
            self.px[(x, y)] = c

    def get(self, x, y):
        return self.px.get((x, y), (0, 0, 0, 0))

    def rect(self, x0, y0, x1, y1, c):
        if x1 < x0:
            x0, x1 = x1, x0
        if y1 < y0:
            y0, y1 = y1, y0
        for y in range(int(y0), int(y1) + 1):
            for x in range(int(x0), int(x1) + 1):
                self.set(x, y, c)

    def ellipse(self, cx, cy, rx, ry, c):
        rx, ry = float(rx), float(ry)
        for y in range(self.h):
            for x in range(self.w):
                d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
                if d <= 1.0:
                    self.set(x, y, c)

    # 常用别名：ell = 椭圆；disc = 正圆；paste = 把另一画布贴到偏移处。
    def ell(self, cx, cy, rx, ry, c, a=255):
        col = (c[0], c[1], c[2], int(a) if len(c) < 4 else c[3])
        self.ellipse(cx, cy, rx, ry, col)

    def disc(self, cx, cy, r, c):
        self.ellipse(cx, cy, r, r, c)

    def paste(self, other, ox=0, oy=0):
        for (x, y), c in other.px.items():
            self.set(x + ox, y + oy, c)

    def line(self, x0, y0, x1, y1, c, w=1):
        x0, y0, x1, y1 = map(float, (x0, y0, x1, y1))
        n = max(abs(x1 - x0), abs(y1 - y0), 1.0)
        for i in range(int(n) + 1):
            t = i / n
            x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            for dx in range(w):
                for dy in range(w):
                    self.set(x + dx - (w // 2), y + dy - (w // 2), c)

    def poly(self, pts, c):
        if len(pts) < 3:
            return
        ys = [p[1] for p in pts]
        y_min, y_max = int(min(ys)), int(max(ys))
        for y in range(y_min, y_max + 1):
            xs = []
            for i in range(len(pts)):
                x1, y1 = pts[i]
                x2, y2 = pts[(i + 1) % len(pts)]
                if (y1 <= y < y2) or (y2 <= y < y1):
                    xs.append(x1 + (y - y1) * (x2 - x1) / (y2 - y1))
            xs.sort()
            for k in range(0, len(xs) - 1, 2):
                for x in range(int(xs[k]), int(xs[k + 1]) + 1):
                    self.set(x, y, c)

    def outline(self, color=hx(INK), diag=False):
        """不透明区域外侧补 1px 深色轮廓。"""
        mask = {(x, y) for (x, y), c in self.px.items() if c[3] > 40}
        out = {}
        for (x, y) in mask:
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if (nx, ny) not in mask:
                    out[(nx, ny)] = color
            if diag:
                for dx, dy in ((1, 1), (-1, -1), (1, -1), (-1, 1)):
                    nx, ny = x + dx, y + dy
                    if (nx, ny) not in mask:
                        out.setdefault((nx, ny), color)
        for (x, y), c in out.items():
            if self._in(x, y) and (x, y) not in mask:
                self.px[(x, y)] = c

    def rows(self):
        rows = []
        for y in range(self.h):
            row = []
            for x in range(self.w):
                row.append(self.get(x, y))
            rows.append(row)
        return rows

    def save(self, rel):
        path = os.path.join(ART_DIR, rel)
        write_png(path, self.w, self.h, self.rows())
        return path


def pack_atlas(frames, cols, cell_w, cell_h, path):
    """把等尺寸帧打包成网格图集；frame 为 Canvas。"""
    rows = (len(frames) + cols - 1) // cols
    atlas_w, atlas_h = cols * cell_w, rows * cell_h
    bg = Canvas(atlas_w, atlas_h)
    for i, fr in enumerate(frames):
        cx, cy = i % cols, i // cols
        for (x, y), c in fr.px.items():
            bg.set(cx * cell_w + x, cy * cell_h + y, c)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    write_png(path, atlas_w, atlas_h, bg.rows())
    return atlas_w, atlas_h
