# -*- coding: utf-8 -*-
"""AI 生成场地/序章插画 -> 引擎内 HD 像素资产的规范化管线（纯标准库，无 PIL/numpy）。

步骤：中心裁剪到目标宽高比 -> 最近邻缩放 -> 统一色板最近色量化 -> 写 RGBA/真彩 PNG。
源图由 image_edit 以《醺》keyart/场景为参考生成，放在 $REGEN_SRC（目录不入库）。

用法：
  set REGEN_SRC=<暂存目录>
  python tools/art/regen_normalize.py

输出规格：战斗背景 1600×928（32 网格），序章插画 960×512（32 网格）。
不改战斗/剧情接线；月亮砸地预警叠加层仍由 gen_battle_scenes.py 程序化生成。
"""
import struct, zlib, os

XUN = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = os.environ.get("REGEN_SRC", os.path.join(XUN, "tools", "art", "_regen_src"))

# ---- 统一色板（沿用 gen_battle_scenes / hd_pixel 规范）----
BASE = [
    (20, 20, 20), (92, 122, 128), (232, 228, 216), (140, 47, 50),
    (176, 141, 87), (154, 163, 163), (10, 16, 19), (22, 36, 41),
    (30, 46, 48), (30, 38, 40), (56, 66, 68), (88, 102, 102),
    (26, 19, 13), (46, 33, 21), (68, 48, 30), (38, 26, 16),
    (110, 74, 34), (156, 116, 52), (70, 24, 26), (110, 38, 40),
    (224, 164, 88), (34, 42, 44), (56, 68, 70),
]
INK = (20, 20, 20)
MOON = (232, 228, 216)


def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


PALETTE = list(BASE)
for c in BASE:
    if c in (INK, MOON):
        continue
    PALETTE.append(mix(c, INK, 0.35))
    PALETTE.append(mix(c, INK, 0.70))
    PALETTE.append(mix(c, MOON, 0.30))
_seen = set()
PAL = []
for c in PALETTE:
    if c not in _seen:
        _seen.add(c)
        PAL.append(c)


def read_png(path):
    data = open(path, "rb").read()
    assert data[:8] == b"\x89PNG\r\n\x1a\n"
    pos = 8
    w = h = ctype = None
    idat = b""
    while pos < len(data):
        (ln,) = struct.unpack(">I", data[pos:pos+4]); pos += 4
        typ = data[pos:pos+4]; pos += 4
        chunk = data[pos:pos+ln]; pos += ln; pos += 4
        if typ == b"IHDR":
            w, h, _, ctype, _, _, _ = struct.unpack(">IIBBBBB", chunk)
        elif typ == b"IDAT":
            idat += chunk
    raw = zlib.decompress(idat)
    ch = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}[ctype]
    stride = w * ch
    px = bytearray(w * h * 3)
    prev = bytearray(stride)
    p = 0
    for y in range(h):
        f = raw[p]; p += 1
        line = bytearray(raw[p:p+stride]); p += stride
        for i in range(stride):
            a = line[i-ch] if i >= ch else 0
            b = prev[i]
            c = prev[i-ch] if i >= ch else 0
            if f == 1: line[i] = (line[i]+a) & 255
            elif f == 2: line[i] = (line[i]+b) & 255
            elif f == 3: line[i] = (line[i]+((a+b)//2)) & 255
            elif f == 4:
                pp = a+b-c
                pa, pb, pc = abs(pp-a), abs(pp-b), abs(pp-c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                line[i] = (line[i]+pr) & 255
        for i in range(w):
            o = i*ch
            px[(y*w+i)*3:(y*w+i)*3+3] = line[o:o+3]
        prev = line
    return w, h, px


def nearest_color(r, g, b):
    best = PAL[0]; bd = 1 << 30
    for c in PAL:
        d = (r-c[0])**2 + (g-c[1])**2 + (b-c[2])**2
        if d < bd:
            bd, best = d, c
    return best


def write_png(path, w, h, rgb):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        raw += rgb[y*w*3:(y+1)*w*3]
    def chunk(t, d):
        body = t + d
        return struct.pack(">I", len(d)) + body + struct.pack(">I", zlib.crc32(body))
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)
    png = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr)
           + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b""))
    open(path, "wb").write(png)


def normalize(src_name, out_rel, tw, th):
    sw, sh, px = read_png(os.path.join(SRC, src_name + ".png"))
    tar = tw / th
    src = sw / sh
    if src > tar:
        nw = int(sh * tar); nx = (sw - nw) // 2; sx0, sx1 = nx, nx + nw; sy0, sy1 = 0, sh
    else:
        nh = int(sw / tar); ny = (sh - nh) // 2; sx0, sx1 = 0, sw; sy0, sy1 = ny, ny + nh
    cw, chh = sx1 - sx0, sy1 - sy0
    out = bytearray(tw * th * 3)
    for ty in range(th):
        sy = sy0 + int(ty * chh / th)
        for tx in range(tw):
            sx = sx0 + int(tx * cw / tw)
            i = (sy * sw + sx) * 3
            c = nearest_color(px[i], px[i+1], px[i+2])
            o = (ty * tw + tx) * 3
            out[o], out[o+1], out[o+2] = c
    write_png(os.path.join(XUN, out_rel), tw, th, out)
    print("OK", out_rel, tw, th)


JOBS = [
    ("pool",  "assets/art/hd_pixel/battle/battle_area01_bg.png", 1600, 928),
    ("attic", "assets/art/hd_pixel/battle/b1_attic_bg.png",     1600, 928),
    ("roof",  "assets/art/hd_pixel/battle/b1_roof_bg.png",       1600, 928),
    ("dream", "assets/art/hd_pixel/prologue/prologue_dream.png",  960, 512),
    ("village","assets/art/hd_pixel/prologue/prologue_village.png",960, 512),
    ("gourd", "assets/art/hd_pixel/prologue/prologue_gourd.png",  960, 512),
]

if __name__ == "__main__":
    for s, o, w, h in JOBS:
        normalize(s, o, w, h)
