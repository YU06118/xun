# -*- coding: utf-8 -*-
"""《醺》HD 像素 PNG 工具（仅 Python stdlib：zlib/struct）。

环境无 PIL/numpy，所有图集由本模块的 Canvas 落在整数像素网格上，
输出 RGBA 透明底 PNG；宽高须为 32 的整数倍。
"""
import os
import struct
import zlib


def _chunk(tag: bytes, data: bytes) -> bytes:
    body = tag + data
    return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)


def save_png(path: str, w: int, h: int, buf: bytearray) -> str:
    """buf 为 row-major RGBA，长度 w*h*4。"""
    assert len(buf) == w * h * 4, "buffer size mismatch"
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        raw += buf[y * w * 4:(y + 1) * w * 4]
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png = (b"\x89PNG\r\n\x1a\n" + _chunk(b"IHDR", ihdr)
           + _chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + _chunk(b"IEND", b""))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(png)
    return path


# 六色骨架 + 材质四阶明暗（暗部偏冷青/冷紫，亮部偏米白；轮廓用自身深色，不纯黑）
INK = (20, 20, 20, 255)
TEAL = (92, 122, 128, 255)
MOON = (232, 228, 216, 255)
WINE = (140, 47, 50, 255)
GOLD = (176, 141, 87, 255)
MIST = (154, 163, 163, 255)
BAMBOO = (46, 74, 60, 255)
LAMP = (224, 164, 88, 255)

# 材质四阶：dark / base / light / hi
STONE = [(58, 65, 67, 255), (154, 163, 163, 255), (180, 188, 188, 255), (208, 214, 214, 255)]
ROOF = [(30, 23, 17, 255), (55, 41, 30, 255), (87, 64, 45, 255), (107, 78, 54, 255)]
WINE_R = [(75, 23, 26, 255), (140, 47, 50, 255), (168, 65, 66, 255), (194, 90, 86, 255)]
GOLD_R = [(87, 64, 36, 255), (176, 141, 87, 255), (201, 161, 74, 255), (221, 187, 120, 255)]
TEAL_R = [(33, 59, 64, 255), (92, 122, 128, 255), (117, 147, 154, 255), (147, 173, 178, 255)]


def with_alpha(c: tuple, a: int) -> tuple:
    return (c[0], c[1], c[2], max(0, min(255, a)))


class Canvas:
    """整数像素画布；所有图元坐标取整，无抗锯齿填充。"""

    def __init__(self, w: int, h: int):
        self.w, self.h = int(w), int(h)
        self.buf = bytearray(self.w * self.h * 4)

    def _idx(self, x: int, y: int) -> int:
        return (y * self.w + x) * 4

    def set(self, x: int, y: int, c: tuple) -> None:
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            i = self._idx(x, y)
            self.buf[i:i + 4] = bytes(c)

    def get(self, x: int, y: int) -> tuple:
        i = self._idx(x, y)
        return tuple(self.buf[i:i + 4])

    def rect(self, x0: int, y0: int, w: int, h: int, c: tuple) -> None:
        for y in range(y0, y0 + h):
            for x in range(x0, x0 + w):
                self.set(x, y, c)

    def hline(self, x0: int, x1: int, y: int, c: tuple) -> None:
        self.rect(x0, y, x1 - x0 + 1, 1, c)

    def vline(self, x: int, y0: int, y1: int, c: tuple) -> None:
        self.rect(x, y0, 1, y1 - y0 + 1, c)

    def line(self, x0: int, y0: int, x1: int, y1: int, c: tuple, thick: int = 1) -> None:
        dx, dy = abs(x1 - x0), abs(y1 - y0)
        sx = 1 if x0 < x1 else -1
        sy = 1 if y0 < y1 else -1
        err = dx - dy
        x, y = x0, y0
        r = thick // 2
        while True:
            self.rect(x - r, y - r, thick, thick, c)
            if x == x1 and y == y1:
                break
            e2 = 2 * err
            if e2 > -dy:
                err -= dy
                x += sx
            if e2 < dx:
                err += dx
                y += sy

    def disc(self, cx: int, cy: int, r: int, c: tuple) -> None:
        for y in range(-r, r + 1):
            for x in range(-r, r + 1):
                if x * x + y * y <= r * r:
                    self.set(cx + x, cy + y, c)

    def ring(self, cx: int, cy: int, r: int, thick: int, c: tuple) -> None:
        for y in range(-r - thick, r + thick + 1):
            for x in range(-r - thick, r + thick + 1):
                d = (x * x + y * y) ** 0.5
                if r - thick <= d <= r:
                    self.set(cx + x, cy + y, c)

    def arc(self, cx: int, cy: int, r: int, a0: float, a1: float, thick: int, c: tuple,
            step: float = 0.06) -> None:
        import math
        a = a0
        while a <= a1:
            x = cx + int(round(math.cos(a) * r))
            y = cy + int(round(math.sin(a) * r))
            self.rect(x - thick // 2, y - thick // 2, thick, thick, c)
            a += step

    def ellipse_fill(self, cx: int, cy: int, rx: int, ry: int, c: tuple) -> None:
        for y in range(-ry, ry + 1):
            for x in range(-rx, rx + 1):
                if (x * x) / (rx * rx) + (y * y) / (ry * ry) <= 1.0:
                    self.set(cx + x, cy + y, c)

    def paste(self, other: "Canvas", ox: int, oy: int) -> None:
        for y in range(other.h):
            for x in range(other.w):
                pc = other.get(x, y)
                if pc[3] > 0:
                    self.set(ox + x, oy + y, pc)

    def save(self, rel: str, art_root: str) -> str:
        path = os.path.join(art_root, rel.replace("/", os.sep))
        return save_png(path, self.w, self.h, self.buf)
