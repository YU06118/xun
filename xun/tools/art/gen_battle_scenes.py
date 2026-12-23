# -*- coding: utf-8 -*-
"""《醺》第一章 Boss「千面假人」三阶段场地背景 + 月亮砸地预警叠加层（HD-2D 像素）。

纯标准库实现（zlib/struct 写 PNG），不依赖 PIL / numpy；固定散列，重复运行结果一致。
输出（1600×928，与现有 battle_area01_bg 同规格）：
  assets/art/hd_pixel/battle/battle_area01_bg.png  一阶段酒池庭院（不含第二个月亮，避免抢走三阶段表现）
  assets/art/hd_pixel/battle/b1_attic_bg.png       二阶段祠堂阁楼内景（木梁窄室）
  assets/art/hd_pixel/battle/b1_roof_bg.png        三阶段祠堂屋顶外景（瓦檐/夜空/可落点房梁）
  assets/art/hd_pixel/battle/b1_moon_slam_overlay.png  第二个月亮砸地预警叠加层（透明底）

色板沿用高清像素规范：墨黑 #141414、冷青灰 #5C7A80、月白 #E8E4D8、酒红 #8C2F32、
鎏金 #B08D57、雾灰 #9AA3A3；暗部偏冷青，亮部偏米白；全部硬边像素，不做柔边渐变。
"""
import os
import struct
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
BATTLE_DIR = os.path.join(ROOT, "assets", "art", "hd_pixel", "battle")

W, H = 1600, 928

# ---------------------------------------------------------------- 色板
INK = (20, 20, 20)
TEAL = (92, 122, 128)
MOON = (232, 228, 216)
WINE = (140, 47, 50)
GOLD = (176, 141, 87)
MIST = (154, 163, 163)

SKY_TOP = (10, 16, 19)
SKY_MID = (22, 36, 41)
SKY_LOW = (30, 46, 48)
STONE_D = (30, 38, 40)
STONE_M = (56, 66, 68)
STONE_L = (88, 102, 102)
WOOD_D = (26, 19, 13)
WOOD_M = (46, 33, 21)
WOOD_L = (68, 48, 30)
POOL_D = (38, 26, 16)
POOL_M = (110, 74, 34)
POOL_L = (156, 116, 52)
HALL_D = (70, 24, 26)
HALL_M = (110, 38, 40)
LAMP = (224, 164, 88)
TILE_D = (34, 42, 44)
TILE_M = (56, 68, 70)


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
        if rx <= 0 or ry <= 0:
            return
        for y in range(max(0, int(cy - ry)), min(self.h, int(cy + ry) + 1)):
            for x in range(max(0, int(cx - rx)), min(self.w, int(cx + rx) + 1)):
                if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0:
                    self.setpx(x, y, c, a)

    def ell_ring(self, cx, cy, rx, ry, width, c, a=255):
        """描边椭圆（环带）。"""
        for y in range(max(0, int(cy - ry - width)), min(self.h, int(cy + ry + width) + 1)):
            for x in range(max(0, int(cx - rx - width)), min(self.w, int(cx + rx + width) + 1)):
                d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
                if 1.0 - (float(width) / min(rx, ry)) <= d <= 1.0:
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


def _sky(c, horizon, top, mid, low, seed):
    """夜空三段横带 + 确定性墨云散点。"""
    c.rect(0, 0, W - 1, horizon, top)
    c.rect(0, horizon, W - 1, horizon + 120, mid)
    c.rect(0, horizon + 120, W - 1, H - 1, low)
    for y in range(0, horizon + 120, 3):
        for x in range(0, W, 3):
            r = h01(x, y, seed)
            if r < 0.10:
                c.setpx(x, y, (top[0] + 18, top[1] + 18, top[2] + 18))
            elif r > 0.93:
                c.setpx(x, y, (mid[0] + 14, mid[1] + 14, mid[2] + 14))


def build_pool():
    """一阶段：封坛石院 + 酒糟池 + 右侧祠堂外观；夜空不画月亮。"""
    c = Canvas(W, H)
    horizon = 470
    _sky(c, horizon, SKY_TOP, SKY_MID, SKY_LOW, 11)

    # 远村/屋脊剪影
    c.rect(0, horizon - 26, W - 1, horizon, (24, 32, 33))
    for k in range(9):
        bx = int(h01(k, 3, 5) * 1500) + 20
        bw = 90 + int(h01(k, 7, 6) * 90)
        c.poly([(bx, horizon - 26), (bx + bw // 2, horizon - 52), (bx + bw, horizon - 26)], (20, 27, 28))

    # 石院地面
    c.rect(0, horizon, W - 1, H - 1, STONE_M)
    for y in range(horizon + 18, H, 56):
        c.line(0, y, W - 1, y, STONE_D, 1)
    for x in range(60, W, 150):
        c.line(x, horizon, x, H - 1, STONE_D, 1)
    for y in range(horizon, H, 3):
        for x in range(0, W, 3):
            r = h01(x, y, 13)
            if r < 0.07:
                c.setpx(x, y, STONE_D)
            elif r > 0.94:
                c.setpx(x, y, STONE_L)

    # 酒糟池（左侧）：石沿 + 酒液分层 + 横向高光
    pcx, pcy, prx, pry = 360, 690, 300, 150
    c.ell(pcx, pcy, prx + 16, pry + 14, STONE_L)
    c.ell(pcx, pcy - 2, prx, pry, STONE_D)
    c.ell(pcx, pcy - 4, prx - 24, pry - 22, POOL_D)
    c.ell(pcx - 18, pcy - 18, prx - 60, pry - 46, POOL_M)
    for k in range(7):
        ly = pcy - 60 + k * 18
        c.line(pcx - prx + 60, ly, pcx + prx - 70, ly - 6, POOL_L, 1)
    # 池边浮沫散点
    for k in range(26):
        fx = int(h01(k, 2, 21) * (prx * 2)) + pcx - prx
        fy = int(h01(k, 5, 22) * (pry * 2)) + pcy - pry
        c.setpx(fx, fy, MIST)

    # 右侧祠堂外观：墙 + 双坡屋顶 + 门 + 灯笼
    c.rect(1080, 380, 1500, 700, HALL_M)
    c.rect(1080, 380, 1500, 430, HALL_D)
    c.rect(1470, 380, 1500, 700, HALL_D)
    c.poly([(1050, 384), (1290, 300), (1530, 384)], INK)
    c.poly([(1060, 382), (1290, 312), (1520, 382)], WOOD_D)
    for rx in range(1110, 1480, 28):
        c.line(rx, 330, rx - 10, 380, WOOD_M, 1)
    c.rect(1200, 540, 1360, 700, INK)
    c.rect(1210, 550, 1275, 700, (32, 24, 16))
    c.rect(1285, 550, 1350, 700, (32, 24, 16))
    for lx in (1130, 1450):
        c.rect(lx - 6, 440, lx + 6, 470, WOOD_D)
        c.ell(lx, 456, 10, 12, LAMP, 220)
        c.line(lx, 430, lx, 440, INK, 1)

    # 中央封坛金环（三圈同心椭圆）
    scx, scy = 820, 700
    c.ell_ring(scx, scy, 170, 70, 6, GOLD)
    c.ell_ring(scx, scy, 138, 56, 4, GOLD)
    c.ell_ring(scx, scy, 106, 42, 4, (120, 92, 44))
    c.ell(scx, scy, 70, 28, STONE_D)
    # 环上刻痕
    for k in range(8):
        a = k * 0.785
        c.setpx(int(scx + 138 * __import__("math").cos(a)), int(scy + 56 * __import__("math").sin(a)), GOLD)

    return c.save("assets/art/hd_pixel/battle/battle_area01_bg.png")


def build_attic():
    """二阶段：祠堂阁楼内景，窄室木梁 + 烛光；不画月亮。"""
    c = Canvas(W, H)
    # 后墙（暗木）
    c.rect(0, 0, W - 1, 660, WOOD_D)
    c.rect(0, 0, W - 1, 180, (20, 15, 10))
    # 立柱
    for px in (180, 560, 960, 1340):
        c.rect(px - 18, 120, px + 18, 660, WOOD_M)
        c.rect(px + 10, 120, px + 18, 660, WOOD_D)
    # 墙板竖缝
    for wx in range(80, W, 120):
        c.line(wx, 180, wx, 660, WOOD_D, 1)
    # 顶部椽梁（横梁 + 斜撑）
    c.rect(0, 120, W - 1, 150, WOOD_M)
    for rx in range(120, W, 260):
        c.line(rx, 120, rx - 60, 180, WOOD_D, 2)
        c.line(rx, 120, rx + 60, 180, WOOD_D, 2)

    # 木地板
    c.rect(0, 660, W - 1, H - 1, WOOD_M)
    for y in range(690, H, 52):
        c.line(0, y, W - 1, y, WOOD_D, 1)
    for x in range(100, W, 170):
        c.line(x, 660, x, H - 1, WOOD_D, 1)
    for y in range(660, H, 3):
        for x in range(0, W, 3):
            r = h01(x, y, 31)
            if r < 0.08:
                c.setpx(x, y, WOOD_D)
            elif r > 0.94:
                c.setpx(x, y, WOOD_L)

    # 供案 + 红纸人（背景剪影，不画五官开口）
    c.rect(620, 520, 980, 660, WOOD_D)
    c.rect(640, 530, 960, 560, WOOD_M)
    for fx in (700, 800, 900):
        c.ell(fx, 510, 16, 20, WINE)
        c.rect(fx - 10, 516, fx + 10, 548, WINE)

    # 两侧烛台烛光（暖光晕 + 火苗）
    for lx in (260, 1340):
        c.rect(lx - 10, 470, lx + 10, 560, WOOD_M)
        c.ell(lx, 430, 70, 60, LAMP, 40)
        c.ell(lx, 430, 18, 16, LAMP, 150)
        c.setpx(lx, 422, MOON)
    # 悬灯
    c.rect(790, 180, 810, 250, INK)
    c.ell(800, 236, 26, 30, LAMP, 200)
    c.ell(800, 232, 14, 16, MOON, 160)

    # 暗角压边
    c.rect(0, 0, W - 1, 60, INK)
    c.rect(0, H - 60, W - 1, H - 1, INK)
    c.rect(0, 0, 60, H - 1, INK)
    c.rect(W - 60, 0, W - 1, H - 1, INK)
    return c.save("assets/art/hd_pixel/battle/b1_attic_bg.png")


def build_roof():
    """三阶段：祠堂屋顶外景，瓦檐 + 夜空 + 可落点房梁；背景不画月亮（叠加层负责）。"""
    c = Canvas(W, H)
    horizon = 560
    _sky(c, horizon, SKY_TOP, SKY_MID, SKY_LOW, 41)

    # 远村剪影 + 零星窗火
    c.rect(0, horizon - 40, W - 1, horizon, (26, 34, 35))
    for k in range(11):
        bx = int(h01(k, 4, 43) * 1480) + 20
        bw = 70 + int(h01(k, 8, 44) * 80)
        c.poly([(bx, horizon - 40), (bx + bw // 2, horizon - 70), (bx + bw, horizon - 40)], (22, 29, 30))
        if h01(k, 9, 45) > 0.5:
            c.setpx(bx + bw // 2 - 4, horizon - 24, LAMP, 150)

    # 前景瓦屋面
    c.rect(0, horizon, W - 1, H - 1, TILE_D)
    for y in range(horizon + 16, H, 40):
        c.line(0, y, W - 1, y, TILE_M, 1)
    for x in range(0, W, 64):
        c.line(x, horizon, x, H - 1, TILE_D, 1)
    for y in range(horizon, H, 3):
        for x in range(0, W, 3):
            r = h01(x, y, 47)
            if r < 0.07:
                c.setpx(x, y, INK)
            elif r > 0.93:
                c.setpx(x, y, TILE_M)

    # 可落点横梁（横向主梁 + 支撑短柱）
    c.rect(120, 640, 1480, 672, WOOD_M)
    c.rect(120, 640, 1480, 650, WOOD_L)
    c.rect(120, 666, 1480, 672, WOOD_D)
    for bx in (260, 620, 980, 1340):
        c.rect(bx - 14, 672, bx + 14, H - 1, WOOD_D)
    # 檐口暗影（顶部压边）
    c.rect(0, horizon - 24, W - 1, horizon, INK)
    return c.save("assets/art/hd_pixel/battle/b1_roof_bg.png")


def build_moon_overlay():
    """第二个月亮砸地预警叠加层（透明底）：预警月 + 落地点同心环 + 警示光。"""
    c = Canvas(W, H)
    # 预警月（上部居中）
    mx, my, mr = 800, 250, 150
    c.ell(mx, my, mr, mr, MOON, 235)
    # 月面暗斑
    for k in range(9):
        cx = int(h01(k, 1, 51) * mr * 1.4) + mx - int(mr * 0.7)
        cy = int(h01(k, 4, 52) * mr * 1.4) + my - int(mr * 0.7)
        c.ell(cx, cy, 12, 10, (196, 190, 172), 220)
    # 月亮外警示环（金/酒红交替）
    c.ell_ring(mx, my, mr + 22, mr + 22, 6, GOLD, 210)
    c.ell_ring(mx, my, mr + 36, mr + 36, 4, WINE, 170)

    # 砸地落点同心环（下部居中）
    fx, fy = 800, 760
    c.ell_ring(fx, fy, 260, 90, 6, GOLD, 200)
    c.ell_ring(fx, fy, 190, 64, 4, WINE, 180)
    c.ell_ring(fx, fy, 120, 40, 4, GOLD, 160)
    # 径向警示线（月到落点）
    for ang in (-0.5, -0.25, 0.25, 0.5):
        c.line(int(mx + 120 * __import__("math").cos(ang)), int(my + 120 * __import__("math").sin(ang)),
               int(fx + 180 * __import__("math").cos(ang)), int(fy - 20 * __import__("math").sin(ang)),
               GOLD, 1, 120)
    # 落点警示光（低 α 光晕）
    c.ell(fx, fy, 300, 100, WINE, 28)
    return c.save("assets/art/hd_pixel/battle/b1_moon_slam_overlay.png")


def main():
    paths = [build_pool(), build_attic(), build_roof(), build_moon_overlay()]
    for p in paths:
        print("OK", os.path.relpath(p, ROOT))


if __name__ == "__main__":
    main()
