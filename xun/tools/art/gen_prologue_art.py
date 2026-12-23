# -*- coding: utf-8 -*-
"""《醺》序章半页水墨像素插画（HD-2D，960×540）。

纯标准库实现（zlib/struct 写 PNG），不依赖 PIL / numpy；固定散列，重复运行结果一致。
只表现「醉梦 / 荒村 / 葫芦未醒」的氛围，不画系统绑定界面，不画菸劇开口或台词气泡。
输出：
  assets/art/hd_pixel/prologue/prologue_dream.png    醉梦：墨村化雾、悬葫芦、呼吸雾
  assets/art/hd_pixel/prologue/prologue_village.png 荒村：空巷、断篱、老树、冷晨光
  assets/art/hd_pixel/prologue/prologue_gourd.png    葫芦未醒：石上封葫芦、绳结、静雾

色板沿用高清像素规范：墨黑 #141414、冷青灰 #5C7A80、月白 #E8E4D8、酒红 #8C2F32、
鎏金 #B08D57、雾灰 #9AA3A3；硬边像素，不做柔边渐变。
"""
import os

from gen_battle_scenes import Canvas, h01, INK, TEAL, MOON, WINE, GOLD, MIST

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
PROLOGUE_DIR = os.path.join(ROOT, "assets", "art", "hd_pixel", "prologue")

W, H = 960, 512

WOOD_D = (26, 19, 13)
WOOD_M = (46, 33, 21)
STONE_D = (30, 38, 40)
STONE_M = (56, 66, 68)
PALE = (154, 163, 163)


def _wash(c, top, low, horizon, seed):
    """天空两段墨色 + 散点。"""
    c.rect(0, 0, W - 1, horizon, top)
    c.rect(0, horizon, W - 1, H - 1, low)
    for y in range(0, horizon, 3):
        for x in range(0, W, 3):
            r = h01(x, y, seed)
            if r < 0.10:
                c.setpx(x, y, (top[0] + 16, top[1] + 16, top[2] + 16))
            elif r > 0.93:
                c.setpx(x, y, (low[0] + 12, low[1] + 12, low[2] + 12))


def draw_dream():
    """醉梦：远处屋舍化入雾中，中央悬一只葫芦，上方呼吸雾。"""
    c = Canvas(W, H)
    horizon = 360
    _wash(c, (14, 22, 24), (26, 38, 38), horizon, 61)

    # 虚化屋舍（低对比、边缘散点）
    for k in range(6):
        bx = 90 + k * 130
        bw = 90 + int(h01(k, 3, 62) * 60)
        bh = 70 + int(h01(k, 5, 63) * 40)
        c.rect(bx, horizon - bh, bx + bw, horizon, STONE_M)
        c.poly([(bx - 8, horizon - bh), (bx + bw // 2, horizon - bh - 34), (bx + bw + 8, horizon - bh)], WOOD_D)
        for x in range(bx, bx + bw, 3):
            for y in range(horizon - bh, horizon, 3):
                if h01(x, y, 64) > 0.86:
                    c.setpx(x, y, (26, 38, 38))

    # 地面雾带
    c.rect(0, horizon, W - 1, horizon + 22, PALE, 30)
    c.rect(0, H - 40, W - 1, H - 1, PALE, 22)

    # 悬葫芦（中央）：上下双腹 + 束腰 + 绳
    gx, gy = W // 2, 300
    c.ell(gx, gy + 34, 54, 50, WOOD_M)
    c.ell(gx, gy - 20, 34, 30, WOOD_M)
    c.ell(gx, gy + 34, 30, 28, WOOD_D)
    c.rect(gx - 10, gy - 6, gx + 10, gy + 16, WOOD_D)
    c.line(gx, gy - 50, gx, gy - 26, WOOD_D, 2)
    c.setpx(gx - 16, gy - 26, MOON)
    # 呼吸雾（葫芦上方，多层低 α 椭圆）
    c.ell(gx, gy - 64, 40, 22, PALE, 34)
    c.ell(gx, gy - 92, 26, 16, PALE, 26)
    c.ell(gx, gy - 116, 16, 10, PALE, 18)
    return c.save("assets/art/hd_pixel/prologue/prologue_dream.png")


def draw_village():
    """荒村：空巷两侧旧屋，断篱与老树，冷晨光。"""
    c = Canvas(W, H)
    horizon = 330
    _wash(c, (46, 60, 58), (30, 38, 36), horizon, 71)

    # 两侧旧屋剪影
    c.rect(40, 200, 240, horizon, STONE_M)
    c.poly([(20, 204), (140, 150), (260, 204)], WOOD_D)
    c.rect(720, 210, 920, horizon, STONE_M)
    c.poly([(700, 214), (820, 162), (940, 214)], WOOD_D)
    # 空窗暗洞
    for wx in (90, 170, 760, 850):
        c.rect(wx, 230, wx + 34, 268, STONE_D)

    # 巷道石地（近宽远窄）
    c.poly([(300, horizon), (660, horizon), (820, H - 1), (140, H - 1)], STONE_M)
    for y in range(horizon + 20, H, 44):
        c.line(180, y, 780, y, STONE_D, 1)
    for x in range(220, 720, 110):
        c.line(x, horizon, x - 40, H - 1, STONE_D, 1)

    # 断篱（左侧）
    for fx in (70, 130, 190):
        c.rect(fx - 5, 300, fx + 5, 380, WOOD_M)
    c.line(64, 316, 196, 312, WOOD_M, 2)
    c.line(66, 344, 190, 348, WOOD_M, 2)
    # 老树（右侧，无叶枝杈）
    c.line(820, 380, 820, 250, WOOD_D, 3)
    c.line(820, 280, 770, 236, WOOD_D, 2)
    c.line(820, 268, 870, 228, WOOD_D, 2)
    c.line(770, 236, 748, 216, WOOD_D, 1)
    c.line(870, 228, 892, 210, WOOD_D, 1)

    # 冷晨光（左上方低 α 光带）
    c.rect(40, 150, 300, 330, PALE, 20)
    return c.save("assets/art/hd_pixel/prologue/prologue_village.png")


def draw_gourd():
    """葫芦未醒：石上封葫芦，绳结与静雾；无人、无台词。"""
    c = Canvas(W, H)
    horizon = 380
    _wash(c, (16, 22, 22), (28, 32, 30), horizon, 81)

    # 石地
    c.rect(0, horizon, W - 1, H - 1, STONE_M)
    for y in range(horizon + 24, H, 48):
        c.line(0, y, W - 1, y, STONE_D, 1)
    for x in range(80, W, 160):
        c.line(x, horizon, x, H - 1, STONE_D, 1)

    # 托石
    c.ell(W // 2, H - 70, 150, 34, STONE_D)
    c.ell(W // 2, H - 76, 120, 26, STONE_M)

    # 封葫芦（站立，束腰双腹）
    gx, gy = W // 2, H - 150
    c.ell(gx, gy + 40, 60, 54, WOOD_M)
    c.ell(gx, gy - 18, 38, 32, WOOD_M)
    c.ell(gx, gy + 40, 32, 30, WOOD_D)
    c.rect(gx - 12, gy - 4, gx + 12, gy + 18, WOOD_D)
    # 塞口 + 绳结
    c.rect(gx - 8, gy - 44, gx + 8, gy - 28, WOOD_D)
    c.line(gx - 18, gy - 2, gx + 18, gy - 2, WINE, 2)
    c.ell(gx, gy - 2, 10, 8, WINE)
    # 静雾（葫芦周围低 α）
    c.ell(gx, gy + 70, 90, 26, PALE, 22)
    c.ell(gx, gy - 56, 30, 14, PALE, 16)
    return c.save("assets/art/hd_pixel/prologue/prologue_gourd.png")


def main():
    paths = [draw_dream(), draw_village(), draw_gourd()]
    for p in paths:
        print("OK", os.path.relpath(p, ROOT))


if __name__ == "__main__":
    main()
