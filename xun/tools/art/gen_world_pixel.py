# -*- coding: utf-8 -*-
"""《醺》P1 第一章荒废古村 高清像素图集程序化生成（方案 B，32 网格）。

纯标准库实现（zlib/struct 写 PNG），不依赖 PIL / numpy；固定种子，重复运行结果一致。
输出：
  assets/art/hd_pixel/tiles/world_tiles.png     32×32 地块集（160×96）
  assets/art/hd_pixel/props/world_props.png      小道具图集（256×256）
  assets/art/hd_pixel/props/world_buildings.png 建筑/地标图集（320×608）

色板遵循高清像素规范：墨黑 #141414、冷青灰 #5C7A80、月白 #E8E4D8、
酒红 #8C2F32、鎏金 #B08D57、雾灰 #9AA3A3；暗部偏冷青，亮部偏米白。
"""
import os
import struct
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
HD_DIR = os.path.join(ROOT, "assets", "art", "hd_pixel")
TILE_DIR = os.path.join(HD_DIR, "tiles")
PROP_DIR = os.path.join(HD_DIR, "props")

# ---------------------------------------------------------------- 色板（4 阶明暗）
DARK = (20, 20, 20)
INK = (20, 20, 20)
TEAL = (92, 122, 128)
MOON = (232, 228, 216)
WINE = (140, 47, 50)
GOLD = (176, 141, 87)
MIST = (154, 163, 163)

RAMP = {
    "dirt":  [(27, 23, 18), (46, 39, 30), (69, 58, 42), (93, 78, 56)],
    "grass": [(26, 40, 36), (38, 58, 52), (56, 82, 72), (78, 106, 96)],
    "moss":  [(30, 44, 40), (44, 62, 56), (62, 86, 78), (86, 112, 102)],
    "mud":   [(30, 26, 20), (48, 40, 30), (68, 56, 40), (88, 72, 52)],
    "stone": [(38, 46, 48), (58, 68, 70), (84, 96, 96), (116, 130, 128)],
    "field": [(36, 28, 18), (56, 44, 26), (80, 62, 36), (106, 84, 50)],
    "ridge": [(40, 34, 20), (62, 52, 28), (88, 72, 38), (112, 92, 50)],
    "puddle":[(20, 38, 44), (30, 56, 62), (52, 86, 92), (90, 120, 120)],
    "wood":  [(26, 19, 13), (44, 32, 21), (66, 48, 30), (92, 66, 40)],
}

# 低对比烘焙接触影（α ≤ 0.5，硬边像素，不做柔边渐变）
SHADOW = (16, 18, 17, 92)

# 地块斑驳阈值（概率区间，0~1；降低散点密度以减少纸纹噪点）
TILE_RATIO_DARK = 0.08    # 落入暗部的像素比例上限
TILE_RATIO_MID = 0.80     # 落入中间亮部的阈值
TILE_RATIO_LIGHT = 0.93   # 落入高光部的阈值


def h01(x, y, seed=0):
    """确定性散列 0..1（无随机）。"""
    n = (x * 374761393 + y * 668265263 + seed * 2246822519) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFFFF) / 4294967295.0


class Canvas:
    """RGBA 透明底像素画布，1 单位 = 1 像素。"""

    def __init__(self, w, h):
        self.w, self.h = int(w), int(h)
        self.buf = bytearray(self.w * self.h * 4)

    def setpx(self, x, y, c, a=255):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            i = (y * self.w + x) * 4
            self.buf[i:i + 3] = bytes((c[0], c[1], c[2]))
            self.buf[i + 3] = int(a)

    def rect(self, x0, y0, x1, y1, c, a=255):
        for y in range(int(y0), int(y1) + 1):
            for x in range(int(x0), int(x1) + 1):
                self.setpx(x, y, c, a)

    def ell(self, cx, cy, rx, ry, c, a=255):
        for y in range(int(cy - ry), int(cy + ry) + 1):
            for x in range(int(cx - rx), int(cx + rx) + 1):
                if rx <= 0 or ry <= 0:
                    continue
                if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0:
                    self.setpx(x, y, c, a)

    def line(self, x0, y0, x1, y1, c, w=1, a=255):
        dx, dy = abs(x1 - x0), abs(y1 - y0)
        sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
        err = dx - dy
        x, y = x0, y0
        while True:
            for oy in range(w):
                for ox in range(w):
                    self.setpx(x + ox - w // 2, y + oy - w // 2, c, a)
            if x == x1 and y == y1:
                break
            e2 = 2 * err
            if e2 > -dy:
                err -= dy
                x += sx
            if e2 < dx:
                err += dx
                y += sy

    def poly(self, pts, c, a=255):
        # 简单多边形填充（扫描线），坐标为局部整数。
        pts = [(int(x), int(y)) for x, y in pts]
        ys = [p[1] for p in pts]
        for y in range(min(ys), max(ys) + 1):
            xs = []
            for i in range(len(pts)):
                x1, y1 = pts[i]
                x2, y2 = pts[(i + 1) % len(pts)]
                if (y1 <= y < y2) or (y2 <= y < y1):
                    xs.append(x1 + (y - y1) * (x2 - x1) / (y2 - y1))
            xs.sort()
            for k in range(0, len(xs) - 1, 2):
                for x in range(int(xs[k]), int(xs[k + 1]) + 1):
                    self.setpx(x, y, c, a)

    def paste(self, other, ox=0, oy=0):
        for y in range(other.h):
            for x in range(other.w):
                i = (y * other.w + x) * 4
                if other.buf[i + 3] > 0:
                    self.setpx(x + ox, y + oy, tuple(other.buf[i:i + 3]), other.buf[i + 3])

    def save(self, rel):
        os.makedirs(os.path.dirname(os.path.join(ROOT, rel)), exist_ok=True)
        raw = bytearray()
        for y in range(self.h):
            raw.append(0)
            raw += self.buf[y * self.w * 4:(y + 1) * self.w * 4]

        def chunk(t, d):
            body = t + d
            return struct.pack(">I", len(d)) + body + struct.pack(">I", zlib.crc32(body))

        ihdr = struct.pack(">IIBBBBB", self.w, self.h, 8, 6, 0, 0, 0)
        png = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr)
               + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b""))
        path = os.path.join(ROOT, rel)
        with open(path, "wb") as f:
            f.write(png)
        return path


# ---------------------------------------------------------------- 地块绘制
def draw_tile(kind, variant):
    c = Canvas(32, 32)
    ramp = RAMP[kind]
    c.rect(0, 0, 31, 31, ramp[1])
    # 底色斑驳：暗部 / 亮部散点，落在整数像素上
    for y in range(32):
        for x in range(32):
            r = h01(x, y, variant + len(kind) * 17)
            if r < TILE_RATIO_DARK:
                c.setpx(x, y, ramp[0])
            elif r > TILE_RATIO_LIGHT:
                c.setpx(x, y, ramp[3])
            elif r > TILE_RATIO_MID:
                c.setpx(x, y, ramp[2])
    if kind in ("grass", "moss"):
        # 草叶/苔簇：几束竖短线
        for k in range(5):
            bx = int(h01(k, variant, 3) * 28) + 2
            by = int(h01(k, variant, 5) * 24) + 4
            c.line(bx, by + 4, bx + 1, by, ramp[3])
            c.line(bx + 2, by + 5, bx + 2, by + 1, ramp[2])
    elif kind == "field":
        # 垄沟横垄 + 稻茬
        for ry in (9, 19, 27):
            c.line(2, ry, 29, ry, ramp[0])
            c.line(2, ry - 1, 29, ry - 1, ramp[2])
        for k in range(7):
            fx = int(h01(k, variant, 8) * 26) + 3
            fy = int(h01(k, variant, 9) * 24) + 4
            c.line(fx, fy + 3, fx + 1, fy, ramp[3])
    elif kind == "ridge":
        c.rect(0, 0, 31, 3, ramp[2])
        c.rect(0, 28, 31, 31, ramp[0])
    elif kind == "puddle":
        c.ell(16, 16, 12, 9, ramp[0])
        c.ell(16, 15, 10, 7, ramp[1])
        c.line(10, 13, 18, 12, ramp[2])
        c.line(14, 17, 21, 16, ramp[3])
    elif kind == "stone":
        # 石板拼缝
        c.line(10, 0, 10, 31, ramp[0])
        c.line(21, 0, 21, 31, ramp[0])
        c.line(0, 15, 31, 15, ramp[0])
        c.line(3, 6, 8, 6, ramp[2])
        c.line(15, 22, 19, 22, ramp[3])
    elif kind == "mud":
        for k in range(4):
            px = int(h01(k, variant, 12) * 26) + 3
            py = int(h01(k, variant, 13) * 26) + 3
            c.ell(px, py, 2, 1, ramp[0])
    return c


# ---------------------------------------------------------------- 建筑/地标
def draw_house(variant):
    """旧屋 160×128；variant 0..3 区分冷暖与墙面。"""
    c = Canvas(160, 128)
    wall = RAMP["wood"] if variant % 2 == 0 else RAMP["stone"]
    roof = RAMP["mud"] if variant == 0 else RAMP["stone"]
    warm = variant in (0, 2)
    # 落地接触影（低 α 烘焙）
    c.ell(80, 118, 66, 8, SHADOW)
    # 墙体
    c.rect(18, 52, 142, 112, wall[1])
    c.rect(18, 52, 142, 56, wall[2])
    # 右侧面体积（2.5D 侧墙暗面）
    c.rect(128, 52, 142, 112, wall[0])
    # 墙脚暗边
    c.rect(18, 106, 142, 112, wall[0])
    # 木梁/石缝
    for bx in (40, 80, 120):
        c.line(bx, 54, bx, 110, wall[0])
    # 屋顶（双坡），出檐
    c.poly([(10, 56), (80, 14), (150, 56)], roof[0])
    c.poly([(16, 54), (80, 20), (144, 54)], roof[1])
    c.line(22, 50, 138, 50, roof[2])
    c.line(80, 20, 80, 54, roof[3])
    # 瓦垄
    for rx in range(28, 134, 16):
        c.line(rx, 30, rx - 6, 50, roof[2])
    # 门
    c.rect(66, 78, 94, 112, wall[0])
    c.rect(70, 82, 90, 112, (30, 22, 15))
    c.line(80, 84, 80, 110, wall[0])
    # 窗
    win_col = (214, 158, 84) if warm else (70, 92, 92)
    c.rect(30, 70, 50, 90, wall[0])
    c.rect(33, 73, 47, 87, win_col)
    c.line(40, 73, 40, 87, wall[0])
    c.rect(110, 70, 130, 90, wall[0])
    c.rect(113, 73, 127, 87, win_col)
    c.line(120, 73, 120, 87, wall[0])
    return c


def draw_hall():
    """祠堂 224×160。"""
    c = Canvas(224, 160)
    wall = RAMP["stone"]
    roof = RAMP["mud"]
    c.ell(112, 150, 96, 9, SHADOW)
    # 台基
    c.rect(24, 120, 200, 150, wall[0])
    c.rect(30, 126, 194, 150, wall[1])
    # 主体墙
    c.rect(30, 56, 194, 126, wall[1])
    c.rect(30, 56, 194, 66, wall[2])
    # 右侧面体积（2.5D 侧墙暗面）
    c.rect(180, 56, 194, 126, wall[0])
    for bx in (58, 96, 136, 176):
        c.line(bx, 58, bx, 124, wall[0])
    # 大屋顶
    c.poly([(18, 60), (112, 12), (206, 60)], roof[0])
    c.poly([(26, 58), (112, 20), (198, 58)], roof[1])
    c.line(34, 54, 190, 54, roof[2])
    c.line(112, 20, 112, 58, roof[3])
    for rx in range(44, 184, 18):
        c.line(rx, 30, rx - 7, 54, roof[2])
    # 双扇大门
    c.rect(88, 80, 136, 126, wall[0])
    c.rect(93, 84, 110, 124, (32, 24, 16))
    c.rect(116, 84, 133, 124, (32, 24, 16))
    c.line(112, 84, 112, 124, wall[0])
    # 匾额
    c.rect(92, 62, 132, 76, GOLD)
    c.line(96, 69, 128, 69, DARK)
    # 侧窗
    for wx in (44, 164):
        c.rect(wx, 84, wx + 26, 104, wall[0])
        c.rect(wx + 3, 87, wx + 23, 101, (70, 92, 92))
    # 门前石阶
    c.rect(76, 126, 148, 134, wall[2])
    c.rect(66, 135, 158, 144, wall[1])
    return c


def draw_shrine():
    """土地庙 96×96。"""
    c = Canvas(96, 96)
    stone = RAMP["stone"]
    c.ell(48, 88, 36, 6, SHADOW)
    # 基座
    c.rect(22, 66, 74, 88, stone[1])
    c.rect(22, 66, 74, 72, stone[0])
    # 小墙身
    c.rect(28, 38, 68, 66, stone[2])
    # 屋顶
    c.poly([(20, 40), (48, 16), (76, 40)], stone[0])
    c.poly([(25, 38), (48, 22), (71, 38)], stone[1])
    c.line(30, 35, 66, 35, stone[2])
    # 门洞
    c.rect(40, 48, 56, 66, (24, 20, 16))
    c.rect(43, 52, 53, 64, DARK)
    # 金匾
    c.rect(38, 40, 58, 46, GOLD)
    c.line(42, 43, 54, 43, DARK)
    # 两侧小石灯
    for sx in (18, 78):
        c.rect(sx - 4, 60, sx + 4, 70, stone[1])
        c.rect(sx - 3, 50, sx + 3, 60, stone[2])
        c.setpx(sx, 54, (214, 158, 84))
    return c


def draw_well():
    """老井 96×128。"""
    c = Canvas(96, 128)
    stone = RAMP["stone"]
    wood = RAMP["wood"]
    c.ell(48, 118, 34, 6, SHADOW)
    # 井圈石身
    c.rect(24, 78, 72, 116, stone[1])
    c.rect(24, 78, 72, 86, stone[0])
    c.ell(48, 80, 24, 10, stone[0])
    c.ell(48, 79, 20, 8, (16, 22, 24))
    # 石缝
    c.line(36, 88, 36, 114, stone[0])
    c.line(60, 88, 60, 114, stone[0])
    # 立柱 + 横梁
    c.rect(30, 40, 36, 80, wood[1])
    c.rect(60, 40, 66, 80, wood[1])
    c.rect(26, 36, 70, 44, wood[2])
    c.line(30, 44, 36, 78, wood[0])
    c.line(60, 44, 66, 78, wood[0])
    # 井亭小屋顶
    c.poly([(22, 38), (48, 16), (74, 38)], wood[0])
    c.poly([(27, 36), (48, 22), (69, 36)], wood[1])
    c.line(32, 33, 64, 33, wood[2])
    # 吊桶
    c.line(48, 44, 48, 66, wood[0])
    c.rect(42, 66, 54, 76, wood[1])
    return c


def draw_tree():
    """老槐树 128×192。"""
    c = Canvas(128, 192)
    wood = RAMP["wood"]
    leaf_d = RAMP["grass"]
    c.ell(64, 182, 44, 8, SHADOW)
    # 树干（微弯、上分枝）
    c.poly([(56, 184), (60, 120), (54, 90), (62, 60), (72, 90), (70, 124), (74, 184)], wood[1])
    c.line(62, 120, 44, 96, wood[1])
    c.line(66, 110, 86, 92, wood[1])
    c.line(60, 150, 50, 180, wood[0])
    c.line(70, 150, 80, 180, wood[0])
    c.line(62, 100, 62, 176, wood[0])
    # 叶簇（多层 blob，暗部打底 + 受光叶缘）
    blobs = [(64, 56, 38, 30), (36, 70, 26, 22), (92, 70, 26, 22),
             (48, 36, 26, 18), (82, 38, 24, 18), (64, 22, 24, 16)]
    for bx, by, rx, ry in blobs:
        c.ell(bx, by, rx, ry, leaf_d[0])
        c.ell(bx, by - 2, rx - 5, ry - 5, leaf_d[1])
    # 受光叶缘
    for bx, by, rx, ry in blobs:
        for k in range(6):
            a = k * 1.05 - 1.2
            lx = bx + int(math_cos(a) * rx * 0.8)
            ly = by + int(math_sin(a) * ry * 0.7)
            c.setpx(lx, ly, leaf_d[3])
    # 疏枝露出
    c.line(44, 96, 34, 78, wood[0])
    c.line(86, 92, 96, 76, wood[0])
    return c


def math_cos(a):
    import math
    return math.cos(a)


def math_sin(a):
    import math
    return math.sin(a)


# ---------------------------------------------------------------- 小道具
def draw_jar():
    c = Canvas(64, 64)
    body = WINE
    c.ell(32, 56, 22, 5, SHADOW)
    c.ell(32, 36, 18, 20, body)
    c.ell(32, 30, 10, 8, body)
    c.rect(27, 14, 37, 20, body)
    c.rect(26, 12, 38, 16, RAMP["mud"][2])
    c.rect(28, 16, 36, 19, DARK)
    # 高光
    c.setpx(24, 28, MOON)
    c.setpx(23, 33, MOON)
    c.setpx(25, 38, (196, 150, 120))
    # 暗部侧
    c.ell(40, 38, 8, 14, (90, 30, 32))
    return c


def draw_basket():
    c = Canvas(64, 64)
    weave = GOLD
    c.ell(32, 52, 20, 5, SHADOW)
    c.poly([(16, 30), (48, 30), (44, 52), (20, 52)], weave)
    c.rect(16, 28, 48, 32, RAMP["wood"][2])
    # 编织纹
    for ry in (36, 43, 49):
        c.line(20, ry, 44, ry, RAMP["wood"][0])
    for rx in (24, 32, 40):
        c.line(rx, 32, rx, 51, RAMP["wood"][1])
    # 提梁
    c.line(22, 28, 32, 16, weave)
    c.line(42, 28, 32, 16, weave)
    c.line(26, 22, 38, 22, weave)
    return c


def draw_vat():
    c = Canvas(64, 64)
    wood = RAMP["wood"]
    c.ell(32, 56, 20, 5, SHADOW)
    c.rect(16, 26, 48, 54, wood[1])
    c.ell(32, 26, 16, 7, wood[0])
    c.ell(32, 25, 13, 5, (20, 26, 26))
    # 桶箍
    c.rect(16, 34, 48, 37, wood[2])
    c.rect(16, 46, 48, 49, wood[2])
    c.line(24, 28, 24, 54, wood[0])
    c.line(40, 28, 40, 54, wood[0])
    return c


def draw_grindstone():
    c = Canvas(64, 64)
    stone = RAMP["stone"]
    c.ell(32, 54, 18, 5, SHADOW)
    c.ell(32, 34, 20, 16, stone[1])
    c.ell(32, 32, 15, 11, stone[2])
    c.ell(32, 32, 4, 4, stone[0])
    c.line(20, 28, 44, 28, stone[3])
    # 摇柄
    c.line(48, 30, 58, 22, RAMP["wood"][1])
    c.setpx(58, 22, RAMP["wood"][0])
    return c


def draw_firewood():
    c = Canvas(64, 64)
    wood = RAMP["wood"]
    c.ell(32, 56, 22, 5, SHADOW)
    # 三叠木柴
    logs = [(18, 44, 28, 12), (30, 36, 26, 12), (20, 28, 24, 12)]
    for lx, ly, lw, lh in logs:
        c.rect(lx, ly, lx + lw, ly + lh, wood[1])
        c.rect(lx, ly, lx + lw, ly + 2, wood[2])
        c.ell(lx + 2, ly + lh // 2, 3, 4, wood[0])
        c.line(lx + 6, ly + 3, lx + lw - 4, ly + 3, wood[0])
    return c


def draw_stump():
    c = Canvas(64, 64)
    wood = RAMP["wood"]
    c.ell(32, 56, 20, 5, SHADOW)
    c.poly([(20, 54), (22, 26), (42, 26), (44, 54)], wood[1])
    c.ell(32, 26, 12, 6, wood[2])
    c.ell(32, 26, 8, 4, wood[1])
    c.ell(32, 26, 4, 2, wood[3])
    # 树皮竖纹
    c.line(25, 30, 25, 52, wood[0])
    c.line(38, 30, 38, 52, wood[0])
    # 根须
    c.line(22, 52, 16, 56, wood[0])
    c.line(42, 52, 48, 56, wood[0])
    return c


def draw_stone():
    c = Canvas(64, 64)
    stone = RAMP["stone"]
    c.ell(32, 54, 18, 5, SHADOW)
    c.poly([(18, 46), (22, 28), (38, 22), (48, 32), (46, 46), (34, 52)], stone[1])
    c.poly([(22, 30), (38, 24), (44, 32), (30, 36)], stone[2])
    c.line(24, 40, 40, 40, stone[0])
    c.setpx(28, 28, stone[3])
    return c


def draw_stele():
    c = Canvas(64, 96)
    stone = RAMP["stone"]
    c.ell(32, 90, 22, 5, SHADOW)
    # 底座
    c.rect(16, 80, 48, 90, stone[1])
    c.rect(12, 86, 52, 92, stone[0])
    # 碑身
    c.poly([(22, 80), (22, 22), (32, 14), (42, 22), (42, 80)], stone[2])
    c.rect(25, 26, 39, 76, stone[1])
    # 刻痕
    c.line(29, 32, 35, 32, stone[0])
    c.line(29, 40, 35, 40, stone[0])
    c.line(29, 48, 33, 48, stone[0])
    c.line(29, 56, 35, 56, stone[0])
    c.line(29, 64, 34, 64, stone[0])
    c.setpx(30, 26, stone[3])
    return c


def draw_fence():
    c = Canvas(96, 64)
    wood = RAMP["wood"]
    # 两根立柱 + 两道横栏
    for px in (16, 76):
        c.rect(px - 3, 14, px + 3, 56, wood[1])
        c.rect(px - 3, 14, px + 3, 18, wood[2])
    c.rect(10, 22, 86, 28, wood[2])
    c.rect(10, 40, 86, 46, wood[1])
    c.line(10, 25, 86, 25, wood[0])
    c.line(10, 43, 86, 43, wood[0])
    # 栏板斜撑
    c.line(22, 28, 30, 40, wood[0])
    c.line(66, 28, 58, 40, wood[0])
    return c


def draw_haystack():
    c = Canvas(64, 64)
    hay = RAMP["ridge"]
    c.ell(32, 54, 22, 5, SHADOW)
    c.poly([(14, 52), (20, 28), (32, 16), (44, 28), (50, 52)], hay[1])
    c.poly([(22, 30), (32, 20), (42, 30), (38, 48), (26, 48)], hay[2])
    # 草茎纹
    for k in range(6):
        fx = 20 + k * 5
        c.line(fx, 34, fx - 2, 50, hay[0])
    c.setpx(28, 24, hay[3])
    return c


def draw_clothesline():
    c = Canvas(128, 64)
    wood = RAMP["wood"]
    # 双杆
    for px in (14, 114):
        c.rect(px - 3, 10, px + 3, 56, wood[1])
        c.rect(px - 4, 8, px + 4, 12, wood[2])
    # 绳（下垂）
    c.line(14, 16, 114, 16, wood[0])
    c.line(30, 16, 30, 22, wood[0])
    c.line(96, 16, 96, 22, wood[0])
    # 两件衣物
    c.rect(24, 22, 44, 44, MIST)
    c.rect(24, 22, 44, 26, (120, 128, 128))
    c.line(34, 26, 34, 42, (120, 128, 128))
    c.rect(88, 22, 108, 44, WINE)
    c.rect(88, 22, 108, 26, (110, 38, 40))
    c.line(98, 26, 98, 42, (110, 38, 40))
    return c


def draw_brew_station():
    c = Canvas(128, 96)
    wood = RAMP["wood"]
    stone = RAMP["stone"]
    c.ell(64, 90, 46, 5, SHADOW)
    # 灶台
    c.rect(20, 60, 76, 88, stone[1])
    c.rect(20, 60, 76, 66, stone[0])
    # 灶釜
    c.ell(44, 58, 18, 10, wood[1])
    c.ell(44, 54, 14, 7, wood[2])
    c.ell(44, 54, 8, 4, (20, 26, 26))
    # 晾架
    c.rect(88, 24, 94, 88, wood[1])
    c.rect(108, 24, 114, 88, wood[1])
    c.line(88, 32, 114, 32, wood[2])
    c.line(88, 52, 114, 52, wood[2])
    # 架上酒坛
    for rx in (92, 104):
        c.ell(rx, 44, 5, 7, WINE)
        c.rect(rx - 2, 36, rx + 2, 40, WINE)
    # 地面酒坛
    c.ell(28, 80, 8, 10, WINE)
    c.ell(64, 82, 8, 9, RAMP["mud"][2])
    return c


# ---------------------------------------------------------------- 图集装配
def build_tiles():
    atlas = Canvas(160, 96)  # 5 列 × 3 行
    slots = [
        ("dirt", 0), ("dirt", 1), ("grass", 0), ("grass", 1), ("moss", 0),
        ("moss", 1), ("mud", 0), ("mud", 1), ("stone", 0), ("stone", 1),
        ("field", 0), ("field", 1), ("ridge", 0), ("puddle", 0), ("grass", 2),
    ]
    for i, (kind, var) in enumerate(slots):
        col, row = i % 5, i // 5
        atlas.paste(draw_tile(kind, var), col * 32, row * 32)
    return atlas.save("assets/art/hd_pixel/tiles/world_tiles.png")


def build_props():
    atlas = Canvas(288, 288)  # 9 列 × 9 行，32 网格
    layout = [
        ("jar",          0, 0, 64, 64),
        ("basket",      64, 0, 64, 64),
        ("vat",        128, 0, 64, 64),
        ("grindstone", 192, 0, 64, 64),
        ("firewood",     0, 64, 64, 64),
        ("stump",       64, 64, 64, 64),
        ("stone",      128, 64, 64, 64),
        ("stele",       192, 64, 64, 96),
        ("fence",        0, 128, 96, 64),
        ("haystack",    96, 128, 64, 64),
        ("clothesline",160, 128, 128, 64),
        ("brew_station", 0, 192, 128, 96),
    ]
    drawers = {
        "jar": draw_jar, "basket": draw_basket, "vat": draw_vat,
        "grindstone": draw_grindstone, "firewood": draw_firewood,
        "stump": draw_stump, "stone": draw_stone, "stele": draw_stele,
        "fence": draw_fence, "haystack": draw_haystack,
        "clothesline": draw_clothesline, "brew_station": draw_brew_station,
    }
    for name, x, y, w, h in layout:
        block = Canvas(w, h)
        block.paste(drawers[name](), 0, 0)
        atlas.paste(block, x, y)
    return atlas.save("assets/art/hd_pixel/props/world_props.png")


def build_buildings():
    atlas = Canvas(320, 608)  # 10 列 × 19 行
    layout = [
        ("hall",       0,   0, 224, 160),
        ("house_a",    0, 160, 160, 128),
        ("house_b",  160, 160, 160, 128),
        ("house_c",    0, 288, 160, 128),
        ("house_d",  160, 288, 160, 128),
        ("shrine",     0, 416,  96,  96),
        ("well",      96, 416,  96, 128),
        ("tree",     192, 416, 128, 192),
    ]
    drawers = {
        "hall": draw_hall, "house_a": lambda: draw_house(0),
        "house_b": lambda: draw_house(1), "house_c": lambda: draw_house(2),
        "house_d": lambda: draw_house(3), "shrine": draw_shrine,
        "well": draw_well, "tree": draw_tree,
    }
    for name, x, y, w, h in layout:
        block = Canvas(w, h)
        block.paste(drawers[name](), 0, 0)
        atlas.paste(block, x, y)
    return atlas.save("assets/art/hd_pixel/props/world_buildings.png")


def main():
    paths = [build_tiles(), build_props(), build_buildings()]
    for p in paths:
        print("OK", os.path.relpath(p, ROOT))


if __name__ == "__main__":
    main()
