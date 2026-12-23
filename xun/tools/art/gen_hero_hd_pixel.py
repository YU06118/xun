# -*- coding: utf-8 -*-
"""P1 主角「江余」HD 像素图集生成脚本（纯 Python stdlib，无 PIL/numpy 依赖）。

输出：
  assets/art/hd_pixel/chars/hero/hero_{down,up,left}.png
  docs/qa/hd_pixel/fragments/animations_hero.json（动画清单 hero.* 片段，供集成合并）

规格（《醺·高清像素画风整体改版方案》§2 / §3.1 / §3.3 / §5 P1）：
  - 单帧 64×88 美术像素，脚底锚点居中 [32, 88]；RGBA 透明底。
  - 图集每行帧高 96（88 像素底部对齐），宽高均为 32 的整数倍：256×768。
  - 1 美术像素 = 1 世界单位 = 2 屏幕像素；1px 深色轮廓（取色板深色，不纯黑 #000）。
  - 四向：down / up / left / right；right 复用 left 图集，flip=horizontal。
  - 八动作：idle 4@6、walk 6@10、run 6@12、jump 3(不循环)、dodge 4@16、
    block 2@6、hit 2(不循环)、attack 4@14。

注意：本脚本产物为 P1 占位美术，动作帧为简化实现；像素全部落在整数网格上，
无抗锯齿、无平滑渐变、无模糊。重复运行结果一致（无随机数）。
"""
import json
import math
import os
import struct
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
ART_DIR = os.path.join(ROOT, "assets", "art", "hd_pixel", "chars", "hero")
FRAG_DIR = os.path.join(ROOT, "docs", "qa", "hd_pixel", "fragments")

# ---------------------------------------------------------------- 规格常量
FRAME_W, FRAME_H = 64, 88
COLS, ROWS, ROW_PITCH = 4, 8, 96
ATLAS_W, ATLAS_H = FRAME_W * COLS, ROW_PITCH * ROWS
ANCHOR = [32, 88]

ACTIONS = [
    # (action_id, frames, fps, loop)
    ("idle", 4, 6, True),
    ("walk", 6, 10, True),
    ("run", 6, 12, True),
    ("jump", 3, 0, False),
    ("dodge", 4, 16, True),
    ("block", 2, 6, True),
    ("hit", 2, 0, False),
    ("attack", 4, 14, True),
]
DIRS = ["down", "up", "left"]  # right 由 left 水平翻转得到

# ---------------------------------------------------------------- 色板（4 阶明暗）
OUTLINE = (20, 20, 20, 255)          # 墨黑 #141414（轮廓，不纯黑）
ROBE_D = (16, 28, 31, 255)
ROBE_M = (33, 59, 64, 255)
ROBE_L = (58, 96, 105, 255)
ROBE_H = (74, 114, 122, 255)
LINEN = (180, 176, 165, 255)
LINEN_D = (118, 114, 104, 255)
SKIN = (200, 154, 124, 255)
SKIN_D = (138, 101, 82, 255)
SKIN_L = (218, 178, 148, 255)
HAIR = (13, 15, 16, 255)
HAIR_M = (59, 67, 70, 255)
SASH = (120, 38, 42, 255)
SASH_L = (168, 65, 66, 255)
BOOT = (20, 16, 12, 255)
BOOT_L = (70, 52, 38, 255)
GOLD = (138, 108, 66, 255)
GOLD_L = (201, 161, 74, 255)
GOURD = (201, 161, 74, 255)
GOURD_D = (122, 96, 52, 255)
CORD = (140, 47, 50, 255)
SHEATH = (42, 32, 24, 255)
STEEL = (232, 228, 216, 255)         # 月白 #E8E4D8（刃）
STEEL_D = (154, 163, 163, 255)       # 雾灰 #9AA3A3


# ---------------------------------------------------------------- 像素画布
class Pix:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.buf = bytearray(w * h * 4)

    def set(self, x, y, c, a=255):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            i = (y * self.w + x) * 4
            self.buf[i] = c[0]
            self.buf[i + 1] = c[1]
            self.buf[i + 2] = c[2]
            self.buf[i + 3] = a

    def rect(self, x0, y0, x1, y1, c):
        for y in range(max(0, y0), min(self.h, y1 + 1)):
            for x in range(max(0, x0), min(self.w, x1 + 1)):
                self.set(x, y, c)

    def ellipse(self, cx, cy, rx, ry, c):
        if rx <= 0 or ry <= 0:
            return
        for y in range(int(math.floor(cy - ry)), int(math.ceil(cy + ry)) + 1):
            t = (y - cy) / ry
            if abs(t) <= 1.0:
                dx = rx * math.sqrt(max(0.0, 1.0 - t * t))
                for x in range(int(math.floor(cx - dx)), int(math.ceil(cx + dx)) + 1):
                    self.set(x, y, c)

    def line(self, x0, y0, x1, y1, c, w=1):
        x0, y0, x1, y1 = int(x0), int(y0), int(x1), int(y1)
        dx, dy = abs(x1 - x0), abs(y1 - y0)
        sx = 1 if x0 < x1 else -1
        sy = 1 if y0 < y1 else -1
        err = dx - dy
        half = (w - 1) // 2
        while True:
            for ox in range(-half, half + 1):
                for oy in range(-half, half + 1):
                    self.set(x0 + ox, y0 + oy, c)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 > -dy:
                err -= dy
                x0 += sx
            if e2 < dx:
                err += dx
                y0 += sy

    def polygon(self, pts, c):
        # 简单扫描线多边形填充（顶点按顺序给出）
        ys = [p[1] for p in pts]
        for y in range(int(min(ys)), int(max(ys)) + 1):
            xs = []
            for i in range(len(pts)):
                x1, y1 = pts[i]
                x2, y2 = pts[(i + 1) % len(pts)]
                if (y1 <= y < y2) or (y2 <= y < y1):
                    xs.append(x1 + (y - y1) * (x2 - x1) / (y2 - y1))
            xs.sort()
            for k in range(0, len(xs) - 1, 2):
                self.rect(int(math.ceil(xs[k])), y, int(math.floor(xs[k + 1])), y, c)

    def outline(self):
        # 外侧 1px 墨黑轮廓：透明像素四邻域贴到不透明像素即描边
        src = bytes(self.buf)
        for y in range(self.h):
            for x in range(self.w):
                i = (y * self.w + x) * 4
                if src[i + 3] > 0:
                    continue
                near = False
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= nx < self.w and 0 <= ny < self.h:
                        j = (ny * self.w + nx) * 4
                        if src[j + 3] > 0:
                            near = True
                            break
                if near:
                    self.buf[i:i + 4] = bytes(OUTLINE)

    def png_bytes(self):
        raw = bytearray()
        for y in range(self.h):
            raw.append(0)
            raw += self.buf[y * self.w * 4:(y + 1) * self.w * 4]
        comp = zlib.compress(bytes(raw), 9)

        def chunk(typ, data):
            body = typ + data
            return (struct.pack(">I", len(data)) + body +
                    struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF))

        ihdr = struct.pack(">IIBBBBB", self.w, self.h, 8, 6, 0, 0, 0)
        return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) +
                chunk(b"IDAT", comp) + chunk(b"IEND", b""))


# ---------------------------------------------------------------- 姿态参数
def _base_pose():
    return {
        "dy": 0, "lean": 0, "head_dx": 0, "head_dy": 0,
        "arm_f": (0.0, 0.0), "arm_b": (0.0, 0.0),
        "foot_l": (0.0, 0.0), "foot_r": (0.0, 0.0),
        "flare": 0, "tuck": 0.0, "sword": 0, "back_flap": 0,
    }


def make_pose(view, action, frame, total):
    p = _base_pose()
    if action == "idle":
        # 呼吸：胸腹轻微起伏，衣摆 1px 开合
        p["dy"] = -1 if frame == 1 else 0
        p["head_dy"] = 1 if frame == 3 else 0
        p["flare"] = 1 if frame == 1 else 0
    elif action == "walk":
        sw = [(-1, 1), (0, 0), (1, -1), (1, 1), (0, 0), (-1, -1)][frame]
        p["foot_l"] = (sw[0] * 2, max(0, sw[1]))
        p["foot_r"] = (-sw[0] * 2, max(0, -sw[1]))
        p["arm_f"] = (-sw[0] * 2, 0)
        p["arm_b"] = (sw[0] * 2, 0)
        p["dy"] = -1 if frame in (1, 4) else 0
    elif action == "run":
        sw = [(-2, 2), (0, 0), (2, -2), (2, 2), (0, 0), (-2, -2)][frame]
        p["foot_l"] = (sw[0] * 2, max(0, sw[1]))
        p["foot_r"] = (-sw[0] * 2, max(0, -sw[1]))
        p["arm_f"] = (-sw[0] * 3, -2)
        p["arm_b"] = (sw[0] * 3, -2)
        p["lean"] = -2 if view == "left" else 0
        p["dy"] = -2 if frame in (1, 4) else 0
        p["back_flap"] = 2
    elif action == "jump":
        if frame == 0:  # 起跳蹲身
            p["dy"] = 2
            p["tuck"] = 0.3
            p["foot_l"] = (-2, 1)
            p["foot_r"] = (2, 1)
        elif frame == 1:  # 腾空
            p["dy"] = -2
            p["foot_l"] = (-2, -3)
            p["foot_r"] = (2, -2)
            p["tuck"] = 0.2
        else:  # 落地缓冲
            p["dy"] = 2
            p["flare"] = 2
    elif action == "dodge":
        # 团身翻滚：逐帧收拢、前倾，残影由特效层另做
        p["tuck"] = 0.55 + 0.1 * frame
        p["dy"] = 1
        p["lean"] = -3 + frame * 2
        p["foot_l"] = (-2, 2)
        p["foot_r"] = (2, 2)
        p["arm_f"] = (-3, 1)
        p["arm_b"] = (3, 1)
    elif action == "block":
        p["arm_f"] = (-6, -8)
        p["lean"] = 1
        if frame == 1:
            p["arm_f"] = (-5, -7)
    elif action == "hit":
        p["lean"] = 3 if frame == 0 else 4
        p["head_dx"] = 2
        p["head_dy"] = -1
        p["arm_f"] = (4, -4)
        p["arm_b"] = (-4, -2)
    elif action == "attack":
        p["sword"] = frame + 1
        if frame == 0:  # 抬剑蓄力
            p["arm_b"] = (3, -6)
            p["lean"] = 1
        elif frame == 1:  # 高位劈出
            p["arm_f"] = (-8, -6)
            p["lean"] = -1
        elif frame == 2:  # 顺势低位
            p["arm_f"] = (-9, 3)
            p["lean"] = -2
        else:  # 收势
            p["arm_f"] = (-3, 0)
    return p


# ---------------------------------------------------------------- 身体绘制
def _draw_leg(c, base_x, base_y, off, robe_color, boot_color, tuck=0.0):
    dx, lift = off
    x0 = int(base_x - 2 + dx)
    top = int(62 - lift - tuck * 4)
    c.rect(x0, top, x0 + 4, 80, robe_color)
    c.rect(x0 - 1, 79 - int(lift), x0 + 5, 83, boot_color)
    c.rect(x0 - 1, 79 - int(lift), x0 + 5, 79 - int(lift), BOOT_L)


def _draw_arm(c, shoulder, hand_off, sleeve, skin, tuck=0.0):
    sx, sy = shoulder
    hx = sx + hand_off[0] * (1.0 - tuck * 0.5)
    hy = sy + hand_off[1] + tuck * 3
    c.line(sx, sy, int(hx), int(hy), sleeve, 3)
    c.set(int(hx), int(hy), skin)
    c.set(int(hx) + 1, int(hy), skin)


def _draw_sword(c, hand, sword_stage, facing):
    if sword_stage <= 0:
        return
    # 剑从手部沿挥砍方向伸出：1px 月白刃 + 雾灰背，鎏金剑柄
    hx, hy = hand
    if facing == "left":
        dirs = {1: (-1, -2), 2: (-3, -1), 3: (-3, 1), 4: (-1, 0)}
    else:
        dirs = {1: (0, -3), 2: (0, -3), 3: (0, 2), 4: (0, -1)}
    d = dirs.get(sword_stage, (-1, 0))
    length = 14 if sword_stage in (2, 3) else 11
    tip = (hx + d[0] * length, hy + d[1] * length // 3)
    c.line(hx, hy, int(tip[0]), int(tip[1]), STEEL, 1)
    c.line(hx, hy, int(tip[0]), int(tip[1]), STEEL_D, 1)
    c.line(hx, hy, hx + d[0] * 2, hy + d[1] * 2, GOLD, 2)


def paint_front(c, view, p):
    dy, lean = p["dy"], p["lean"]
    tuck = p["tuck"]
    # 后臂（远侧）
    _draw_arm(c, (44, 34 + dy), p["arm_b"], ROBE_M, SKIN_D, tuck)
    # 袍身（前片）
    flare = p["flare"]
    robe = [
        (20 + lean * 0.4, 32 + dy),
        (44 + lean * 0.4, 32 + dy),
        (47 + lean * 0.5 + flare, 62 + dy),
        (17 + lean * 0.5 - flare, 62 + dy),
    ]
    c.polygon(robe, ROBE_M)
    c.rect(19 + lean // 2, 34 + dy, 21 + lean // 2, 60 + dy, ROBE_L)
    c.rect(43 + lean // 2, 34 + dy, 45 + lean // 2, 60 + dy, ROBE_D)
    # 领口内衬
    c.rect(29 + lean // 2, 32 + dy, 35 + lean // 2, 37 + dy, LINEN)
    # 腰带
    c.rect(19 + lean // 2, 50 + dy, 45 + lean // 2, 53 + dy, SASH)
    c.rect(19 + lean // 2, 50 + dy, 45 + lean // 2, 50 + dy, SASH_L)
    c.set(32 + lean // 2, 51 + dy, GOLD_L)
    # 双腿
    _draw_leg(c, 37, 82, p["foot_r"], ROBE_D, BOOT, tuck)
    _draw_leg(c, 27, 82, p["foot_l"], ROBE_M, BOOT, tuck)
    # 前臂（近侧）
    _draw_arm(c, (20, 34 + dy), p["arm_f"], ROBE_L, SKIN, tuck)
    # 酒葫芦（右侧腰）
    gx, gy = 45 + lean // 2, 57 + dy
    c.line(gx, 52 + dy, gx, gy - 5, CORD, 1)
    c.ellipse(gx, gy + 2, 4, 5, GOURD_D)
    c.ellipse(gx - 1, gy + 1, 3, 4, GOURD)
    c.set(gx - 2, gy - 1, GOLD_L)
    c.rect(gx - 1, gy - 7, gx + 1, gy - 6, SHEATH)
    # 背剑鞘（左肩斜下）
    c.line(24 + lean // 2, 33 + dy, 20 + lean // 2, 62 + dy, SHEATH, 3)
    c.set(20 + lean // 2, 62 + dy, GOLD)
    # 头部
    hx, hy = 32 + lean // 2 + p["head_dx"], 22 + dy + p["head_dy"]
    c.ellipse(hx, 10 + dy, 3.5, 3, HAIR)          # 发髻
    c.rect(hx - 3, 13 + dy, hx + 3, 13 + dy, SASH)  # 发带
    c.ellipse(hx, hy, 8.5, 8, HAIR)              # 后发
    c.ellipse(hx, hy + 2, 7, 7, SKIN)            # 脸
    c.ellipse(hx + 4, hy + 4, 2.5, 3.5, SKIN_D)
    c.ellipse(hx - 4, hy + 2, 1.5, 2, SKIN_L, )
    c.ellipse(hx, hy - 2, 8, 5, HAIR)            # 刘海
    c.set(hx - 4, hy + 2, HAIR)
    c.set(hx + 4, hy + 2, HAIR)
    c.set(hx - 5, hy + 3, HAIR_M)
    c.set(hx + 5, hy + 3, HAIR_M)
    # 攻击剑（前臂延伸）
    if p["sword"] > 0:
        hand = (20 + p["arm_f"][0], 34 + dy + p["arm_f"][1])
        _draw_sword(c, hand, p["sword"], view)


def paint_back(c, view, p):
    dy, lean = p["dy"], p["lean"]
    tuck = p["tuck"]
    _draw_arm(c, (44, 34 + dy), p["arm_b"], ROBE_D, SKIN_D, tuck)
    robe = [
        (20 + lean * 0.4, 32 + dy),
        (44 + lean * 0.4, 32 + dy),
        (47 + lean * 0.5 + p["flare"], 62 + dy),
        (17 + lean * 0.5 - p["flare"], 62 + dy),
    ]
    c.polygon(robe, ROBE_M)
    c.rect(31 + lean // 2, 33 + dy, 33 + lean // 2, 60 + dy, ROBE_D)  # 背缝
    c.rect(19 + lean // 2, 34 + dy, 21 + lean // 2, 60 + dy, ROBE_L)
    # 腰带 + 背后绳结
    c.rect(19 + lean // 2, 50 + dy, 45 + lean // 2, 53 + dy, SASH)
    c.rect(19 + lean // 2, 50 + dy, 45 + lean // 2, 50 + dy, SASH_L)
    c.set(32 + lean // 2, 51 + dy, GOLD_L)
    c.line(32 + lean // 2, 53 + dy, 30 + lean // 2, 62 + dy, CORD, 1)
    c.line(32 + lean // 2, 53 + dy, 34 + lean // 2, 62 + dy, CORD, 1)
    _draw_leg(c, 37, 82, p["foot_r"], ROBE_D, BOOT, tuck)
    _draw_leg(c, 27, 82, p["foot_l"], ROBE_M, BOOT, tuck)
    _draw_arm(c, (20, 34 + dy), p["arm_f"], ROBE_L, SKIN, tuck)
    # 背剑鞘横跨后背
    c.line(23 + lean // 2, 35 + dy, 41 + lean // 2, 60 + dy, SHEATH, 3)
    c.set(41 + lean // 2, 60 + dy, GOLD)
    # 头部（后脑全发）
    hx, hy = 32 + lean // 2 + p["head_dx"], 22 + dy + p["head_dy"]
    c.ellipse(hx, 10 + dy, 3.5, 3, HAIR)
    c.rect(hx - 3, 13 + dy, hx + 3, 13 + dy, SASH)
    c.ellipse(hx, hy, 8.5, 8.5, HAIR)
    c.ellipse(hx - 2, hy - 2, 5, 4, HAIR_M)
    c.set(hx - 5, hy + 2, HAIR_M)
    c.set(hx + 5, hy + 3, HAIR_M)


def paint_side(c, view, p, facing=-1):
    # facing=-1 朝左（left 图集）；right 由水平翻转得到，不在此画反向
    dy, lean = p["dy"], p["lean"]
    tuck = p["tuck"]
    # 后臂（远离朝向一侧）
    _draw_arm(c, (38, 34 + dy), p["arm_b"], ROBE_D, SKIN_D, tuck)
    # 袍身侧面
    robe = [
        (26 + lean * 0.4, 32 + dy),
        (40 + lean * 0.4, 32 + dy),
        (41 + lean * 0.5 + p["back_flap"], 62 + dy),
        (25 + lean * 0.5, 62 + dy),
    ]
    c.polygon(robe, ROBE_M)
    c.rect(25 + lean // 2, 34 + dy, 27 + lean // 2, 60 + dy, ROBE_L)
    c.rect(39 + lean // 2, 34 + dy, 41 + lean // 2, 60 + dy, ROBE_D)
    c.rect(28 + lean // 2, 50 + dy, 38 + lean // 2, 53 + dy, SASH)
    c.rect(28 + lean // 2, 50 + dy, 38 + lean // 2, 50 + dy, SASH_L)
    # 双腿（前 / 后）
    _draw_leg(c, 36, 82, p["foot_r"], ROBE_D, BOOT, tuck)
    _draw_leg(c, 28, 82, p["foot_l"], ROBE_M, BOOT, tuck)
    # 前臂（朝向一侧）
    _draw_arm(c, (27, 34 + dy), p["arm_f"], ROBE_L, SKIN, tuck)
    # 背剑鞘（后背右侧）
    c.line(38 + lean // 2, 34 + dy, 42 + lean // 2, 61 + dy, SHEATH, 3)
    c.set(42 + lean // 2, 61 + dy, GOLD)
    # 头部侧面
    hx, hy = 31 + lean // 2 + p["head_dx"], 22 + dy + p["head_dy"]
    c.ellipse(hx + 4, 11 + dy, 3, 3, HAIR)            # 发髻
    c.rect(hx + 1, 14 + dy, hx + 7, 14 + dy, SASH)
    c.ellipse(hx + 2, hy, 7.5, 8, HAIR)               # 后发
    c.ellipse(hx - 2, hy + 2, 5.5, 6, SKIN)          # 侧脸
    c.set(hx - 8, hy + 2, SKIN)                       # 鼻尖
    c.set(hx - 4, hy + 2, HAIR)                       # 眼
    c.set(hx - 3, hy + 4, SKIN_D)
    c.ellipse(hx + 3, hy - 1, 5, 4, HAIR)
    # 攻击剑
    if p["sword"] > 0:
        hand = (27 + p["arm_f"][0], 34 + dy + p["arm_f"][1])
        _draw_sword(c, hand, p["sword"], "left")


def paint_frame(view, action, frame, total):
    c = Pix(FRAME_W, FRAME_H)
    p = make_pose(view, action, frame, total)
    if view == "down":
        paint_front(c, view, p)
    elif view == "up":
        paint_back(c, view, p)
    else:
        paint_side(c, view, p)
    c.outline()
    return c


# ---------------------------------------------------------------- 图集与清单
def frame_rect(index):
    col, row = index % COLS, index // COLS
    return [col * FRAME_W, row * ROW_PITCH, FRAME_W, FRAME_H]


def build_entries():
    entries = {}
    for view in DIRS:
        idx = 0
        for action, frames, fps, loop in ACTIONS:
            rects = [frame_rect(idx + k) for k in range(frames)]
            idx += frames
            anim_id = "hero.%s.%s" % (action, view)
            entries[anim_id] = {
                "atlas": "res://assets/art/hd_pixel/chars/hero/hero_%s.png" % view,
                "frame_size": [FRAME_W, FRAME_H],
                "frames": rects,
                "fps": fps,
                "loop": loop,
                "anchor": ANCHOR,
                "flip": "none",
                "note": "P1 占位：本工程程序化生成像素画；动作帧为简化实现，待美术复核",
            }
    # right：复用 left 图集，水平翻转
    for action, frames, fps, loop in ACTIONS:
        left_id = "hero.%s.left" % action
        rects = [list(r) for r in entries[left_id]["frames"]]
        entries["hero.%s.right" % action] = {
            "atlas": entries[left_id]["atlas"],
            "frame_size": [FRAME_W, FRAME_H],
            "frames": rects,
            "fps": fps,
            "loop": loop,
            "anchor": ANCHOR,
            "flip": "horizontal",
            "note": "P1 占位：由 hero.*.left 水平翻转；动作帧为简化实现，待美术复核",
        }
    return entries


def main():
    os.makedirs(ART_DIR, exist_ok=True)
    os.makedirs(FRAG_DIR, exist_ok=True)

    # 每个方向一张图集，按动作顺序铺帧
    for view in DIRS:
        atlas = Pix(ATLAS_W, ATLAS_H)
        idx = 0
        for action, frames, _fps, _loop in ACTIONS:
            for k in range(frames):
                frame = paint_frame(view, action, k, frames)
                col, row = idx % COLS, idx // COLS
                ox, oy = col * FRAME_W, row * ROW_PITCH
                for y in range(FRAME_H):
                    base = (y * FRAME_W) * 4
                    atlas.buf[(oy + y) * ATLAS_W * 4 + ox * 4:
                              (oy + y) * ATLAS_W * 4 + (ox + FRAME_W) * 4] = \
                        frame.buf[base:base + FRAME_W * 4]
                idx += 1
        out = os.path.join(ART_DIR, "hero_%s.png" % view)
        with open(out, "wb") as f:
            f.write(atlas.png_bytes())
        print("wrote", os.path.relpath(out, ROOT))

    entries = build_entries()
    # 片段只含 animations 对象，供总集成人合并进主清单
    fragment = {"animations": entries}
    frag_path = os.path.join(FRAG_DIR, "animations_hero.json")
    with open(frag_path, "w", encoding="utf-8") as f:
        json.dump(fragment, f, ensure_ascii=False, indent=2)
    print("wrote", os.path.relpath(frag_path, ROOT), "animations:", len(entries))


if __name__ == "__main__":
    main()
