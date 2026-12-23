# -*- coding: utf-8 -*-
"""《醺》高清像素 PNG 写出工具（仅 Python 标准库，无 PIL/numpy 依赖）。

用途：P1 高清像素路线程序化生成 UI 图集。所有像素直接落在整数网格上，
RGBA 透明底，输出无损 PNG。重复运行结果一致（无随机数）。

画布坐标以美术像素为单位，1 单位 = 1 像素；外轮廓用 1px 深色线。
"""
import struct
import zlib


# ---------------------------------------------------------------- 色板
INK = (0x14, 0x14, 0x14, 255)
INK_DEEP = (0x0B, 0x0C, 0x0D, 255)
INK_SOFT = (0x1B, 0x1F, 0x20, 255)
PANEL_BASE = (0x16, 0x16, 0x16, 255)
PANEL_BASE_DARK = (0x12, 0x13, 0x14, 255)
TEAL = (0x5C, 0x7A, 0x80, 255)
MOON = (0xE8, 0xE4, 0xD8, 255)
WINE = (0x8C, 0x2F, 0x32, 255)
GOLD = (0xB0, 0x8D, 0x57, 255)
MIST = (0x9A, 0xA3, 0xA3, 255)
GOLD_BRIGHT = (0xD9, 0xBE, 0x86, 255)
GOLD_DIM = (0x7A, 0x62, 0x40, 255)
WINE_BRIGHT = (0xB4, 0x45, 0x3F, 255)
WINE_DEEP = (0x4B, 0x17, 0x1A, 255)
TEAL_DEEP = (0x18, 0x2A, 0x2E, 255)
TEAL_HI = (0x75, 0x93, 0x9A, 255)
BAMBOO = (0x2E, 0x4A, 0x3C, 255)
BAMBOO_HI = (0x3F, 0x63, 0x50, 255)
MINT = (0x7F, 0xC9, 0xBC, 255)
# 轮廓线：自身色板深色，不纯黑 #000
OUTLINE = (0x24, 0x20, 0x1D, 255)


def _chunk(tag: bytes, data: bytes) -> bytes:
    body = tag + data
    return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)


def save_png(path: str, w: int, h: int, rgba: bytes) -> None:
    """写出 RGBA8 PNG。rgba 长度必须为 w*h*4。"""
    if len(rgba) != w * h * 4:
        raise ValueError("rgba 长度 %d != %d" % (len(rgba), w * h * 4))
    raw = bytearray()
    for y in range(h):
        raw.append(0)  # filter type 0
        raw += rgba[y * w * 4:(y + 1) * w * 4]
    comp = zlib.compress(bytes(raw), 9)
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n")
        f.write(_chunk(b"IHDR", ihdr))
        f.write(_chunk(b"IDAT", comp))
        f.write(_chunk(b"IEND", b""))


class Pix:
    """整数像素画布，RGBA 透明底。"""

    def __init__(self, w: int, h: int):
        self.w, self.h = int(w), int(h)
        self.buf = bytearray(self.w * self.h * 4)

    # -- 基础落笔 ---------------------------------------------------
    def set(self, x: int, y: int, c) -> None:
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            o = (y * self.w + x) * 4
            self.buf[o:o + 4] = bytes(c[:4])

    def get(self, x: int, y: int):
        o = (y * self.w + x) * 4
        return tuple(self.buf[o:o + 4])

    def rect(self, x0: int, y0: int, x1: int, y1: int, c) -> None:
        """ inclusive 矩形填充。"""
        x0, x1 = sorted((int(round(x0)), int(round(x1))))
        y0, y1 = sorted((int(round(y0)), int(round(y1))))
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.set(x, y, c)

    def hline(self, x0: int, x1: int, y: int, c) -> None:
        self.rect(x0, y, x1, y, c)

    def vline(self, x: int, y0: int, y1: int, c) -> None:
        self.rect(x, y0, x, y1, c)

    def ellipse(self, cx: int, cy: int, rx: int, ry: int, c) -> None:
        for y in range(int(cy - ry), int(cy + ry) + 1):
            for x in range(int(cx - rx), int(cx + rx) + 1):
                if (x - cx) ** 2 / max(rx * rx, 1) + (y - cy) ** 2 / max(ry * ry, 1) <= 1:
                    self.set(x, y, c)

    def polygon(self, pts, c) -> None:
        """扫描线填充多边形。"""
        pts = [(int(round(x)), int(round(y))) for x, y in pts]
        if len(pts) < 3:
            return
        ys = [p[1] for p in pts]
        for y in range(min(ys), max(ys) + 1):
            xs = []
            for i in range(len(pts)):
                x1, y1 = pts[i]
                x2, y2 = pts[(i + 1) % len(pts)]
                if (y1 <= y < y2) or (y2 <= y < y1):
                    xs.append(x1 + (y - y1) * (x2 - x1) / (y2 - y1))
            xs.sort()
            for i in range(0, len(xs) - 1, 2):
                self.rect(int(xs[i]), y, int(xs[i + 1]), y, c)

    # -- 轮廓 -------------------------------------------------------
    def outline(self, c=OUTLINE) -> None:
        """在所有不透明像素外侧补 1px 深色轮廓。"""
        opaque = [self.get(x, y)[3] > 40 for y in range(self.h) for x in range(self.w)]
        edge = []
        for y in range(self.h):
            for x in range(self.w):
                if opaque[y * self.w + x]:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < self.w and 0 <= ny < self.h and opaque[ny * self.w + nx]:
                        edge.append((x, y))
                        break
        for x, y in edge:
            self.set(x, y, c)

    # -- 输出 -------------------------------------------------------
    def save(self, path: str) -> None:
        save_png(path, self.w, self.h, bytes(self.buf))
