# -*- coding: utf-8 -*-
"""NPC 与敌人像素立绘（单帧 64×80，精英/特殊 96×112），透明底，1px 墨线描边。
运行：python tools/art/gen_chars.py
"""
import math
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from artlib import (BAMBOO, GOLD, INK, LAMP, MIST, MOON, TEAL, WINE, Pix, alpha, dark, hx, light,
                    mix, save)

W, H = 64, 80

# 通用色
SKIN = hx("#C89A7C"); SKIN_D = hx("#8A6552"); SKIN_L = hx("#DAB294"); SKIN_OLD = hx("#B98E72"); SKIN_PALE = hx("#C9B8A0")
HAIR = hx("#0D0F10"); HAIR_L = hx("#3B4346"); HAIR_G = hx("#7C8585"); HAIR_G_D = hx("#4F5859")
STRAW = hx("#C9A14A"); STRAW_D = hx("#7A6034"); STRAW_L = hx("#F0D9A6")
BURLAP = hx("#8C7A5A"); BURLAP_D = hx("#57492F"); BURLAP_L = hx("#B5A27A")
ROPE = hx("#A88654"); ROPE_D = hx("#6B5433")
RED = hx("#8C2F32"); RED_L = hx("#C25A56"); RED_D = hx("#4B171A")


def _eye(p, x, y, blink=False, white=False, glow=None):
    if blink:
        p.hline(x, x + 2, y + 1, HAIR, 1)
        return
    if glow is not None:
        p.rect(x, y, x + 2, y + 1, glow)
        p.p(x + 1, y, light(glow, 0.5))
        return
    p.rect(x, y, x + 2, y + 1, HAIR)
    if white:
        p.p(x + 1, y, MOON, 210)


def _face(p, cx, cy, skin=SKIN, eye_y=None, brow=True, mouth="line", blink=False, shadow=True, beard=None):
    p.ell(cx, cy + 3.0, 6.6, 6.8, skin)
    p.ell(cx, cy + 4.6, 6.0, 5.4, skin)
    eye_y = cy + 4 if eye_y is None else eye_y
    # 光影
    p.ell(cx + 4.0, cy + 6.4, 2.4, 3.4, SKIN_D, 140)
    p.ell(cx - 4.0, cy + 4.0, 1.3, 1.8, SKIN_L, 170)
    p.p(cx, eye_y + 2, SKIN_D)
    _eye(p, cx - 4, eye_y, blink)
    _eye(p, cx + 2, eye_y, blink)
    if brow:
        p.hline(cx - 5, cx - 2, eye_y - 2, HAIR, 1)
        p.hline(cx + 2, cx + 5, eye_y - 2, HAIR, 1)
    if mouth == "line":
        p.hline(cx - 1, cx + 1, cy + 8, hx("#6E4A39"), 1)
    elif mouth == "smile":
        p.p(cx - 2, cy + 8, hx("#6E4A39")); p.p(cx - 1, cy + 9, hx("#6E4A39")); p.p(cx, cy + 9, hx("#6E4A39")); p.p(cx + 1, cy + 8, hx("#6E4A39"))
    elif mouth == "open":
        p.rect(cx - 1, cy + 8, cx + 1, cy + 9, hx("#2A0E0E"))
        p.p(cx, cy + 8, hx("#611E22"))
    elif mouth == "down":
        p.p(cx - 2, cy + 8, hx("#6E4A39")); p.p(cx - 1, cy + 9, hx("#6E4A39")); p.p(cx + 1, cy + 9, hx("#6E4A39")); p.p(cx + 2, cy + 8, hx("#6E4A39"))
    if beard is not None:
        # 胡须：自下颌垂下
        col, length = beard
        for i in range(length):
            w = max(1, 4 - i // 3)
            for k in range(-w, w + 1):
                if (k + i) % 2 == 0 or i < length // 2:
                    p.p(cx + k, cy + 9 + i, col if (k + i) % 3 else light(col, 0.2))
        p.p(cx - 2, cy + 8, col); p.p(cx + 2, cy + 8, col)
    # 耳
    p.p(cx - 7, cy + 4, SKIN_D)
    p.p(cx + 7, cy + 4, SKIN_D)


def _robe(p, cx, ty, hem_w=13.0, col=hx("#213B40"), dark_c=hx("#101C1F"), light_c=hx("#3A6069"), hi=hx("#4A727A"),
          trim=hx("#8A6C42"), trim_l=hx("#C9A14A"), hem_y=31, sash=None, sash_l=None, inner=None, cross=True,
          patch=None, collar_line=True, sway=0.0, shadow_side=1):
    """通用袍身。cx 为中心，ty 为肩线 y，hem_y 为下摆相对 ty 的偏移。"""
    # 下摆后片
    p.poly([(cx - 8, ty + 16), (cx + 8, ty + 16), (cx + hem_w + sway, ty + hem_y), (cx - hem_w - sway, ty + hem_y)], dark_c)
    # 主体
    body = [(cx - 10, ty), (cx + 10, ty), (cx + 8, ty + 16), (cx + hem_w - 1 + sway, ty + hem_y - 1),
            (cx - hem_w + 1 - sway, ty + hem_y - 1), (cx - 8, ty + 16)]
    p.poly(body, col)
    # 明暗
    if shadow_side > 0:
        p.poly([(cx + 2, ty + 1), (cx + 10, ty), (cx + 8, ty + 16), (cx + hem_w - 1 + sway, ty + hem_y - 1),
                (cx + 3 + sway, ty + hem_y - 1), (cx + 2, ty + 16)], dark_c, 190)
        p.poly([(cx - 10, ty + 1), (cx - 5, ty), (cx - 4, ty + 8), (cx - 9, ty + 10)], light_c, 200)
        p.poly([(cx - 10, ty + 2), (cx - 8, ty + 1), (cx - 8, ty + 6), (cx - 10, ty + 7)], hi, 210)
    else:
        p.poly([(cx - 10, ty), (cx - 2, ty + 1), (cx - 2, ty + 16), (cx - 3 - sway, ty + hem_y - 1),
                (cx - hem_w + 1 - sway, ty + hem_y - 1), (cx - 8, ty + 16)], dark_c, 190)
        p.poly([(cx + 10, ty + 1), (cx + 5, ty), (cx + 4, ty + 8), (cx + 9, ty + 10)], light_c, 200)
        p.poly([(cx + 10, ty + 2), (cx + 8, ty + 1), (cx + 8, ty + 6), (cx + 10, ty + 7)], hi, 210)
    if cross:
        # 交领
        p.poly([(cx - 4, ty + 1), (cx, ty + 7), (cx + 4, ty + 1), (cx + 2, ty + 1), (cx, ty + 3), (cx - 2, ty + 1)],
               inner if inner is not None else MOON)
        p.line(cx - 5, ty + 1, cx + 1, ty + 9, trim, 2)
        p.line(cx - 4, ty + 1, cx + 1, ty + 8, trim_l, 1)
        p.line(cx + 5, ty + 1, cx + 1, ty + 9, trim, 2)
        p.line(cx + 5, ty + 1, cx + 2, ty + 7, trim_l, 1)
    if collar_line:
        p.line(cx + 1, ty + 9, cx + 1, ty + 14, dark_c, 1)
    # 褶
    p.pline([(cx - 4, ty + 15), (cx - 6, ty + 23), (cx - hem_w + 3 - sway, ty + hem_y - 2)], dark_c, 1)
    p.pline([(cx + 5, ty + 15), (cx + 7, ty + 23), (cx + hem_w - 2 + sway, ty + hem_y - 2)], dark_c, 1, 190)
    p.pline([(cx + 2, ty + 16), (cx + 3, ty + 24), (cx + 4 + sway, ty + hem_y - 2)], light_c, 1, 140)
    # 下摆金缘
    p.pline([(cx - hem_w - sway, ty + hem_y - 1), (cx + hem_w + sway, ty + hem_y - 1)], trim, 1)
    p.p(cx - hem_w - sway, ty + hem_y - 1, trim_l)
    p.p(cx + hem_w + sway, ty + hem_y - 1, trim_l)
    # 破损缺口
    p.p(cx - 6 - sway, ty + hem_y, (0, 0, 0, 0))
    p.p(cx - 5 - sway, ty + hem_y, (0, 0, 0, 0))
    p.p(cx + 7 + sway, ty + hem_y, (0, 0, 0, 0))
    if sash is not None:
        sl = sash_l if sash_l is not None else light(sash, 0.25)
        p.rect(cx - 9, ty + 14, cx + 9, ty + 17, sash)
        p.hline(int(cx - 8), int(cx + 8), int(ty + 14), sl, 1, 200)
        p.hline(int(cx - 9), int(cx + 9), int(ty + 17), dark(sash, 0.45), 1)
        p.line(cx + 5, ty + 17, cx + 6, ty + 25, sash, 2)
        p.p(cx + 6, ty + 25, sl)
    if patch is not None:
        p.rect(patch[0], patch[1], patch[2], patch[3], patch[4])
        p.p(patch[0], patch[1], light(patch[4], 0.25))
        for k in range(patch[0] + 1, patch[2], 2):
            p.p(k, patch[1], trim_l, 170)


def _sleeve(p, cx, s, ty, yb=22, col=hx("#213B40"), dark_c=hx("#101C1F"), light_c=hx("#3A6069"), trim=hx("#8A6C42"),
            trim_l=hx("#C9A14A"), skin=SKIN, bell=False, hang=1.0, wide=2.0):
    x0 = cx + s * 10
    x1 = cx + s * (15 + wide)
    x2 = cx + s * (16 + wide)
    yy = ty + yb * hang
    pts = [(x0, ty + 1), (x1, ty + 3), (x2, yy), (x0 + s * 2, yy + 1), (x0 - s * 1, ty + 12)]
    p.poly(pts, col)
    p.poly([(x0 + s * 2, ty + 6), (x1, ty + 7), (x2, yy), (x0 + s * 3.5, yy + 0.5)], dark_c, 200)
    p.line(x0 + s * 2, yy + 1, x2, yy, trim, 2)
    p.line(x0 + s * 2, yy, x2, yy - 1, trim_l, 1)
    p.pline([(x0, ty + 4), (x0 + s * 2, ty + 12), (x0 + s * 2, yy - 2)], light_c, 1, 160)
    hx_ = x0 + s * 1.2
    if bell:
        p.ell(hx_, yy + 3.2, 2.0, 2.4, skin)
        p.p(hx_ - 0.5, yy + 2.2, SKIN_L)
    else:
        p.ell(hx_, yy + 2.5, 1.9, 2.1, skin)
        p.p(hx_ - 0.5, yy + 1.5, SKIN_L)
        p.p(hx_ + 1, yy + 3, SKIN_D)


def _boots(p, cx, ty, col=hx("#14100C"), light_c=hx("#463426"), y=75):
    p.rect(cx - 6, ty + 28, cx - 1, y - 2, col)
    p.rect(cx + 1, ty + 28, cx + 6, y - 2, col)
    for s, x in ((-1, cx - 4), (1, cx + 4)):
        p.rect(x - 3.2, y - 5, x + 3.6, y + 0.5, col)
        p.ell(x + 0.6 * s, y, 4.6, 2.2, col)
        p.ell(x - 1.0 * s, y - 0.8, 2.2, 1.1, light_c, 180)
        p.hline(int(x - 4), int(x + 4), int(y + 2.2), hx("#08090A"), 1, 200)


# ============================================================ NPC
def npc_chen():
    """陈老栓：老村长，灰须、拄杖、深褐旧袍、布巾束发。"""
    p = Pix(W, H)
    cx = 32
    ty = 37
    col, dk, lt, hi = hx("#3B3128"), hx("#1E1812"), hx("#5A4B3B"), hx("#75634E")
    # 拐杖（屏幕右，手扶）
    p.line(cx + 15, ty + 8, cx + 17, 76, hx("#2A2018"), 3)
    p.line(cx + 15, ty + 8, cx + 17, 76, hx("#6B4E36"), 1)
    p.ell(cx + 15, ty + 6, 2.6, 2.6, hx("#8A6C42"))
    p.p(cx + 14, ty + 5, hx("#C9A14A"))
    p.line(cx + 16, ty + 14, cx + 15, ty + 26, RED, 1)  # 拐杖红穗
    # 杖身竹节
    for yy in (ty + 26, ty + 48):
        p.hline(cx + 15, cx + 17, yy, hx("#463426"), 1)
    # 靴
    _boots(p, cx, ty, y=75)
    # 袍（宽大） + 下摆拖地暗边
    _robe(p, cx, ty, hem_w=14.0, col=col, dark_c=dk, light_c=lt, hi=hi, trim=hx("#7A6034"), trim_l=hx("#C9A14A"),
          hem_y=33, sash=hx("#5C4A36"), sash_l=hx("#8A744C"), inner=hx("#B4B0A5"), shadow_side=1)
    # 老态：驼背轮廓 + 左肩补丁
    p.rect(cx - 6, ty + 20, cx - 2, ty + 24, hx("#4A5A5A"))
    p.p(cx - 6, ty + 20, hx("#7C8C8C"))
    p.p(cx - 4, ty + 23, hx("#B08D57"), 180)
    # 袖子
    _sleeve(p, cx, -1, ty, yb=21, col=col, dark_c=dk, light_c=lt, trim=hx("#7A6034"), trim_l=hx("#C9A14A"),
            skin=SKIN_OLD, hang=1.05, wide=2.5)
    _sleeve(p, cx, 1, ty, yb=19, col=col, dark_c=dk, light_c=lt, trim=hx("#7A6034"), trim_l=hx("#C9A14A"),
            skin=SKIN_OLD, hang=0.95, wide=2.5)
    # 右手搭在杖上
    p.ell(cx + 15.5, ty + 16, 2.3, 2.2, SKIN_OLD)
    p.p(cx + 15, ty + 15, SKIN_L)
    # 颈
    p.rect(cx - 2, ty - 3, cx + 2, ty + 1, SKIN_D)
    # 头：布巾束发 + 长灰须
    hy = 25
    p.ell(cx, hy - 1, 8.6, 8.4, HAIR_G_D)
    p.ell(cx, hy - 8.0, 4.4, 3.4, hx("#5C6567"))  # 布巾
    p.hline(cx - 4, cx + 4, hy - 7.4, hx("#9AA3A3"), 1)
    p.p(cx + 4, hy - 6.6, hx("#D0D6D6"))
    p.pline([(cx + 5, hy - 5), (cx + 9, hy - 1), (cx + 9, hy + 4)], hx("#6F797A"), 2)
    p.ell(cx, hy + 1.0, 8.4, 8.0, hx("#6F797A"))  # 后发
    _face(p, cx, hy, skin=SKIN_OLD, mouth="down", blink=False, beard=(hx("#C4CBCB"), 13))
    # 白眉
    p.hline(cx - 6, cx - 2, hy + 1, hx("#D0D6D6"), 1)
    p.hline(cx + 2, cx + 6, hy + 1, hx("#D0D6D6"), 1)
    # 皱纹
    p.hline(cx - 1, cx + 1, hy + 2, SKIN_D, 1, 150)
    p.hline(cx + 3, cx + 5, hy + 6, SKIN_D, 1, 140)
    p.hline(cx - 5, cx - 3, hy + 6, SKIN_D, 1, 140)
    # 额带
    p.hline(cx - 7, cx + 7, hy - 3, hx("#7C8585"), 1)
    p.outline(INK)
    return p


def npc_ashou():
    """阿寿：诡异小孩，短褐、大眼无瞳高光、红肚兜/红绳、手中小纸人。"""
    p = Pix(W, H)
    cx = 32
    ty = 44  # 小孩身子矮
    col, dk, lt, hi = hx("#3F2A26"), hx("#1E1311"), hx("#61413B"), hx("#7E5750")
    # 小纸人（左手持）
    p.rect(cx - 22, ty + 4, cx - 15, ty + 17, hx("#E8E4D8"))
    p.p(cx - 21, ty + 12, hx("#B4B0A5"))
    p.rect(cx - 20, ty + 6, cx - 19, ty + 12, hx("#8C2F32"))  # 纸人红纹
    p.rect(cx - 17, ty + 6, cx - 16, ty + 12, hx("#8C2F32"))
    p.ell(cx - 14, ty + 12, 2.0, 2.0, SKIN)
    p.p(cx - 14, ty + 16, RED)
    # 腿（短）
    p.rect(cx - 4, ty + 21, cx - 1, 70, hx("#8A6552"))
    p.rect(cx + 1, ty + 21, cx + 4, 70, hx("#8A6552"))
    # 赤脚/布鞋
    for s, x in ((-1, cx - 3), (1, cx + 3)):
        p.rect(x - 3, 69, x + 3, 74, hx("#2A2018"))
        p.ell(x + 0.5 * s, 74.5, 4.0, 1.8, hx("#2A2018"))
        p.p(x - 1 * s, 72, hx("#463426"))
    # 短褐
    _robe(p, cx, ty, hem_w=10.0, col=col, dark_c=dk, light_c=lt, hi=hi, trim=hx("#8C2F32"), trim_l=hx("#C25A56"),
          hem_y=22, sash=RED, sash_l=RED_L, inner=hx("#B4B0A5"), shadow_side=1)
    # 肚兜红纹（胸前）
    p.rect(cx - 3, ty + 8, cx + 3, ty + 14, hx("#8C2F32"))
    p.hline(cx - 2, cx + 2, ty + 9, RED_L, 1)
    p.p(cx, ty + 11, hx("#C9A14A"))
    p.p(cx, ty + 12, hx("#C9A14A"))
    # 袖子短，露小臂
    _sleeve(p, cx, -1, ty, yb=13, col=col, dark_c=dk, light_c=lt, trim=hx("#8C2F32"), trim_l=RED_L, skin=SKIN, hang=1.0, wide=1.6)
    _sleeve(p, cx, 1, ty, yb=13, col=col, dark_c=dk, light_c=lt, trim=hx("#8C2F32"), trim_l=RED_L, skin=SKIN, hang=1.0, wide=1.6)
    # 左手伸向纸人
    p.line(cx - 14, ty + 14, cx - 11, ty + 12, SKIN, 2)
    p.p(cx - 15, ty + 14, SKIN)
    # 红绳缠腕
    p.hline(cx + 12, cx + 15, ty + 16, RED, 1)
    p.hline(cx - 15, cx - 12, ty + 16, RED, 1)
    # 颈与头（大头，不 Q 但略大）
    p.rect(cx - 2, ty - 4, cx + 2, ty + 1, SKIN_D)
    hy = 27
    p.ell(cx, hy, 9.0, 9.0, HAIR)
    p.ell(cx, hy - 8.6, 3.0, 2.6, HAIR)   # 小发髻
    p.hline(cx - 3, cx + 3, hy - 7.0, RED, 1)
    p.p(cx + 3, hy - 6.4, RED_L)
    _face(p, cx, hy, skin=SKIN, eye_y=hy + 3, brow=True, mouth="flight", blink=False) if False else None
    # 自绘：大眼无高光（诡异）+ 小口
    p.ell(cx, hy + 3.0, 7.0, 7.0, SKIN)
    p.ell(cx, hy + 4.4, 6.4, 5.8, SKIN)
    p.ell(cx + 4.4, hy + 6.4, 2.4, 3.2, SKIN_D, 130)
    p.ell(cx - 4.2, hy + 4.0, 1.3, 1.8, SKIN_L, 170)
    p.ell(cx, hy - 2.4, 8.6, 5.2, HAIR)
    p.hline(cx - 6, cx + 6, hy - 1.0, HAIR, 1)
    # 刘海凌乱
    p.line(cx - 4, hy, cx - 5, hy + 3, HAIR, 1)
    p.line(cx, hy, cx, hy + 2, HAIR, 1)
    p.line(cx + 4, hy, cx + 5, hy + 3, HAIR, 1)
    # 大眼：全黑 + 一点冷青反光
    for ex in (cx - 5, cx + 3):
        p.rect(ex, hy + 3, ex + 2, hy + 5, hx("#08090A"))
        p.p(ex + 1, hy + 4, hx("#5C7A80"), 220)
    # 眼下黑眼圈
    p.hline(cx - 5, cx - 2, hy + 7, hx("#6E4A39"), 1, 130)
    p.hline(cx + 2, cx + 5, hy + 7, hx("#6E4A39"), 1, 130)
    # 小口（微张，红）
    p.ell(cx, hy + 8.6, 1.6, 1.0, hx("#611E22"))
    p.p(cx, hy + 9, hx("#A84142"))
    p.p(cx - 7, hy + 4, SKIN_D)
    p.p(cx + 7, hy + 4, SKIN_D)
    # 额上红点
    p.p(cx, hy + 0.5, RED)
    p.outline(INK)
    return p


def npc_baiwu():
    """白五：外来人，冷灰青披风/斗篷、斗笠背在身后、行囊、面容冷白。"""
    p = Pix(W, H)
    cx = 32
    ty = 37
    col, dk, lt, hi = hx("#3A4648"), hx("#1C2426"), hx("#55666A"), hx("#6F8286")
    # 背上的斗笠（左上露出）
    p.ell(cx + 14, ty + 2, 8.0, 3.2, BURLAP_D)
    p.ell(cx + 14, ty + 1, 7.5, 2.8, BURLAP)
    p.ell(cx + 14, ty, 4.2, 2.0, BURLAP_L)
    p.line(cx + 9, ty + 4, cx + 19, ty + 4, ROPE, 1)
    # 行囊（左侧腰后，布袋 + 卷轴）
    p.ell(cx - 11, ty + 17, 5.0, 6.0, BURLAP_D)
    p.ell(cx - 11, ty + 16, 4.4, 5.2, BURLAP)
    p.ell(cx - 12, ty + 14, 2.0, 2.4, BURLAP_L, 190)
    p.hline(cx - 15, cx - 7, ty + 13, ROPE_D, 1)
    p.rect(cx - 14, ty + 6, cx - 9, ty + 10, hx("#E8E4D8"))  # 行囊里露出一卷纸
    p.hline(cx - 14, cx - 9, ty + 8, hx("#B4B0A5"), 1)
    p.p(cx - 13, ty + 7, hx("#8C2F32"))
    # 靴
    _boots(p, cx, ty, col=hx("#1E1711"), light_c=hx("#57402D"), y=75)
    # 袍/披风（长，带风帽褶皱）
    _robe(p, cx, ty, hem_w=14.0, col=col, dark_c=dk, light_c=lt, hi=hi, trim=hx("#B08D57"), trim_l=hx("#C9A14A"),
          hem_y=33, sash=hx("#2A2018"), sash_l=hx("#6B4E36"), inner=hx("#9AA3A3"), shadow_side=1)
    # 披风斜襟覆盖（从左肩斜下的布片）
    p.poly([(cx - 9, ty + 2), (cx - 3, ty + 2), (cx - 6, ty + 18), (cx - 12, ty + 16)], lt, 230)
    p.pline([(cx - 3, ty + 2), (cx - 6, ty + 18)], hx("#B08D57"), 1)
    # 腰间皮囊 + 短匕
    p.rect(cx + 7, ty + 15, cx + 11, ty + 20, hx("#463426"))
    p.hline(cx + 7, cx + 11, ty + 15, hx("#82603F"), 1)
    p.p(cx + 9, ty + 17, hx("#C9A14A"))
    p.line(cx + 12, ty + 13, cx + 14, ty + 21, hx("#5C6567"), 2)
    # 袖
    _sleeve(p, cx, -1, ty, yb=22, col=col, dark_c=dk, light_c=lt, trim=hx("#B08D57"), trim_l=hx("#C9A14A"), skin=SKIN_PALE, wide=2.2)
    _sleeve(p, cx, 1, ty, yb=21, col=col, dark_c=dk, light_c=lt, trim=hx("#B08D57"), trim_l=hx("#C9A14A"), skin=SKIN_PALE, wide=2.2)
    # 颈
    p.rect(cx - 2, ty - 3, cx + 2, ty + 1, SKIN_D)
    # 头：束发 + 冷白脸 + 一道旧疤
    hy = 25
    p.ell(cx, hy - 1, 8.6, 8.6, HAIR)
    p.ell(cx, hy - 9.4, 3.2, 2.8, HAIR)
    p.hline(cx - 3, cx + 3, hy - 7.8, hx("#9AA3A3"), 1)
    p.p(cx + 3, hy - 7.2, hx("#D0D6D6"))
    _face(p, cx, hy, skin=SKIN_PALE, mouth="line", shadow=False)
    # 冷峻眉眼
    p.hline(cx - 6, cx - 2, hy + 1, HAIR, 1)
    p.hline(cx + 2, cx + 6, hy + 1, HAIR, 1)
    p.p(cx - 5, hy + 8, hx("#6E4A39"))
    # 旧疤（右颊十字）
    p.line(cx + 3, hy + 5, cx + 5, hy + 8, hx("#8A5A52"), 1)
    p.line(cx + 4, hy + 6, cx + 6, hy + 7, hx("#8A5A52"), 1, 160)
    # 散发几缕
    p.pline([(cx - 7, hy - 1), (cx - 9, hy + 4), (cx - 8, hy + 8)], HAIR, 1)
    p.p(cx - 6, hy - 5, HAIR_L, 180)
    p.outline(INK)
    return p


def npc_qingyang():
    """青阳子：游方道人，月白/冷青道袍、太极纹、道冠、拂尘。"""
    p = Pix(W, H)
    cx = 32
    ty = 37
    col, dk, lt, hi = hx("#8E9BA0"), hx("#4C585C"), hx("#B4C0C4"), hx("#D0D6D6")
    # 拂尘（屏幕左，长柄 + 白丝）
    p.line(cx - 17, ty + 2, cx - 19, ty + 40, hx("#463426"), 2)
    p.line(cx - 17, ty + 2, cx - 19, ty + 40, hx("#82603F"), 1)
    p.p(cx - 17, ty + 1, hx("#C9A14A"))
    for i in range(9):
        ang = -0.9 + i * 0.2
        p.pline([(cx - 18, ty + 4), (cx - 18 + math.sin(ang) * 4, ty + 9 + i % 3),
                 (cx - 18 + math.sin(ang) * 6, ty + 19 - i)], hx("#E8E4D8"), 1, 200)
    # 靴
    _boots(p, cx, ty, col=hx("#1E1C1A"), light_c=hx("#57402D"), y=75)
    # 道袍（长，八卦纹）
    _robe(p, cx, ty, hem_w=14.0, col=col, dark_c=dk, light_c=lt, hi=hi, trim=hx("#5C7A80"), trim_l=hx("#93ADB2"),
          hem_y=33, sash=hx("#5C7A80"), sash_l=hx("#93ADB2"), inner=hx("#E8E4D8"), shadow_side=1)
    # 太极纹（下摆正中）
    p.ell(cx, ty + 24, 4.2, 4.2, MOON)
    p.ell(cx, ty + 24, 3.6, 3.6, hx("#2B3A3D"))
    p.poly([(cx, ty + 20.5), (cx + 3.6, ty + 24), (cx, ty + 24)], MOON) if False else None
    p.ell(cx, ty + 22.4, 1.8, 1.8, MOON)
    p.ell(cx, ty + 25.6, 1.8, 1.8, hx("#2B3A3D"))
    p.p(cx, ty + 22.4, hx("#2B3A3D"))
    p.p(cx, ty + 25.6, MOON)
    p.ell(cx, ty + 24, 4.6, 4.6, hx("#B08D57"), 0)  # noop
    # 肩部云纹（金线）
    p.pline([(cx - 8, ty + 6), (cx - 5, ty + 5), (cx - 5, ty + 8), (cx - 2, ty + 7)], hx("#C9A14A"), 1, 210)
    # 袖（宽大）
    _sleeve(p, cx, -1, ty, yb=23, col=col, dark_c=dk, light_c=lt, trim=hx("#5C7A80"), trim_l=hx("#93ADB2"), skin=SKIN, wide=2.8, hang=1.05)
    _sleeve(p, cx, 1, ty, yb=22, col=col, dark_c=dk, light_c=lt, trim=hx("#5C7A80"), trim_l=hx("#93ADB2"), skin=SKIN, wide=2.8, hang=1.0)
    # 左手握拂尘
    p.ell(cx - 17, ty + 15, 2.2, 2.2, SKIN)
    p.p(cx - 17.5, ty + 14, SKIN_L)
    # 颈
    p.rect(cx - 2, ty - 3, cx + 2, ty + 1, SKIN_D)
    # 头：道冠（莲形金冠）+ 长须
    hy = 25
    p.ell(cx, hy - 1.0, 8.6, 8.4, HAIR)
    _face(p, cx, hy, skin=SKIN, mouth="line", beard=(hx("#3B4346"), 11))
    # 道冠
    p.rect(cx - 4, hy - 11, cx + 4, hy - 7, hx("#B08D57"))
    p.hline(cx - 3, cx + 3, hy - 12, hx("#F0D9A6"), 1)
    p.p(cx - 4, hy - 11, hx("#F0D9A6"))
    p.p(cx + 4, hy - 11, hx("#F0D9A6"))
    p.rect(cx - 1, hy - 10, cx + 1, hy - 8, hx("#5C7A80"))
    p.p(cx, hy - 13, hx("#C9A14A"))
    # 簪
    p.line(cx - 7, hy - 9, cx + 7, hy - 9, hx("#E8E4D8"), 1)
    # 鬓发
    p.pline([(cx - 8, hy + 1), (cx - 9, hy + 6), (cx - 8, hy + 10)], HAIR, 1)
    p.pline([(cx + 8, hy + 1), (cx + 9, hy + 6), (cx + 8, hy + 10)], HAIR, 1)
    # 眉目（清癯）
    p.p(cx - 5, hy + 8, hx("#6E4A39"))
    p.outline(INK)
    return p


def npc_laozhou():
    """老周：货郎，斗笠、褐衣、挑担（两只货篓）+ 拨浪鼓。"""
    p = Pix(W, H)
    cx = 32
    ty = 38
    col, dk, lt, hi = hx("#4A3A28"), hx("#241B12"), hx("#6B563B"), hx("#8A704C")
    # 扁担（肩后横担）
    p.line(cx - 26, ty + 4, cx + 26, ty + 1, hx("#463426"), 3)
    p.line(cx - 26, ty + 3, cx + 26, ty + 0, hx("#82603F"), 1)
    # 左货篓
    p.line(cx - 23, ty + 3, cx - 23, ty + 16, ROPE_D, 1)
    p.poly([(cx - 29, ty + 16), (cx - 17, ty + 16), (cx - 18, ty + 29), (cx - 28, ty + 29)], BURLAP_D)
    p.poly([(cx - 28, ty + 17), (cx - 18, ty + 17), (cx - 19, ty + 28), (cx - 27, ty + 28)], BURLAP)
    for yy in (ty + 20, ty + 24):
        p.hline(cx - 27, cx - 19, yy, ROPE_D, 1)
    p.rect(cx - 27, ty + 14, cx - 19, ty + 16, hx("#C9A14A"))  # 篓口麻布
    p.ell(cx - 23, ty + 15, 4.0, 2.2, hx("#C9A14A"))
    p.p(cx - 25, ty + 14, STRAW_L)
    # 篓里货物：小酒坛、布卷
    p.ell(cx - 24, ty + 13, 2.4, 2.6, hx("#5C7A80"))
    p.p(cx - 25, ty + 12, hx("#93ADB2"))
    p.rect(cx - 21, ty + 11, cx - 19, ty + 13, RED)
    # 右货篓
    p.line(cx + 23, ty + 2, cx + 23, ty + 15, ROPE_D, 1)
    p.poly([(cx + 17, ty + 15), (cx + 29, ty + 15), (cx + 28, ty + 28), (cx + 18, ty + 28)], BURLAP_D)
    p.poly([(cx + 18, ty + 16), (cx + 28, ty + 16), (cx + 27, ty + 27), (cx + 19, ty + 27)], BURLAP)
    for yy in (ty + 19, ty + 23):
        p.hline(cx + 19, cx + 27, yy, ROPE_D, 1)
    p.rect(cx + 19, ty + 13, cx + 27, ty + 15, hx("#C9A14A"))
    p.ell(cx + 23, ty + 14, 4.0, 2.2, hx("#C9A14A"))
    p.p(cx + 25, ty + 13, STRAW_L)
    # 货物：月白布卷 + 拨浪鼓
    p.rect(cx + 21, ty + 10, cx + 25, ty + 12, MOON)
    p.hline(cx + 21, cx + 25, ty + 11, hx("#B4B0A5"), 1)
    p.line(cx + 26, ty + 8, cx + 27, ty + 14, hx("#82603F"), 1)
    p.ell(cx + 26, ty + 14, 2.0, 2.0, RED)
    p.p(cx + 25, ty + 13, RED_L)
    # 靴
    _boots(p, cx, ty,  y=75)
    # 短褐
    _robe(p, cx, ty, hem_w=13.0, col=col, dark_c=dk, light_c=lt, hi=hi, trim=hx("#8C7A5A"), trim_l=hx("#C9A14A"),
          hem_y=31, sash=hx("#3B2A1E"), sash_l=hx("#6B563B"), inner=hx("#B4B0A5"), shadow_side=1)
    # 腰间挂的货（小葫芦、钱袋）
    p.ell(cx + 10, ty + 20, 2.6, 3.2, hx("#C9A14A"))
    p.ell(cx + 10, ty + 17.4, 1.6, 1.6, hx("#C9A14A"))
    p.p(cx + 9, ty + 19, STRAW_L)
    p.line(cx + 8, ty + 15, cx + 9, ty + 17, RED, 1)
    p.ell(cx - 10, ty + 21, 3.0, 3.4, hx("#5A4A36"))
    p.hline(cx - 12, cx - 8, ty + 18, ROPE_D, 1)
    # 袖
    _sleeve(p, cx, -1, ty, yb=22, col=col, dark_c=dk, light_c=lt, trim=hx("#8C7A5A"), trim_l=hx("#C9A14A"), skin=SKIN, wide=2.0)
    _sleeve(p, cx, 1, ty, yb=18, col=col, dark_c=dk, light_c=lt, trim=hx("#8C7A5A"), trim_l=hx("#C9A14A"), skin=SKIN, wide=2.0, hang=0.9)
    # 右手举手扶担
    p.ell(cx + 15, ty + 10, 2.2, 2.2, SKIN)
    p.p(cx + 14.5, ty + 9, SKIN_L)
    # 颈
    p.rect(cx - 2, ty - 3, cx + 2, ty + 1, SKIN_D)
    # 头：斗笠（大竹笠）+ 花白短须
    hy = 26
    p.ell(cx, hy, 8.4, 8.2, HAIR_G_D)
    _face(p, cx, hy, skin=SKIN_OLD, mouth="smile", beard=(hx("#8E9797"), 6))
    # 斗笠（遮住额与发顶）
    p.poly([(cx - 15, hy - 2), (cx - 5, hy - 11), (cx + 5, hy - 11), (cx + 15, hy - 2), (cx + 12, hy - 0.5), (cx - 12, hy - 0.5)], BURLAP_D)
    p.poly([(cx - 13, hy - 3), (cx - 4, hy - 10.6), (cx + 4, hy - 10.6), (cx + 13, hy - 3), (cx + 11, hy - 1.4), (cx - 11, hy - 1.4)], hx("#A8916A"))
    # 竹纹放射线
    for k in range(-4, 5):
        p.line(cx + k * 2.6, hy - 9.6, cx - 13, hy - 2, hx("#6B5A3A"), 1, 170)
    p.line(cx, hy - 11, cx, hy - 1, hx("#6B5A3A"), 1)
    p.hline(cx - 13, cx + 13, hy - 2, ROPE_D, 1)
    p.ell(cx, hy - 11.4, 1.8, 1.4, ROPE)
    p.p(cx - 10, hy - 7, STRAW_L, 220)
    # 鬓发
    p.p(cx - 8, hy + 3, HAIR_G); p.p(cx + 8, hy + 3, HAIR_G)
    # 鼻与笑纹
    p.p(cx - 5, hy + 8, hx("#6E4A39"))
    p.p(cx + 5, hy + 8, hx("#6E4A39"))
    p.outline(INK)
    return p


# ============================================================ 敌人
def enemy_scarecrow():
    """稻草假人：十字木架、破麻布头、竹斗笠、红纸符、草束四肢。"""
    p = Pix(W, H)
    cx = 32
    # 木桩（插入土里，底部有土堆）
    p.ell(cx + 6, 76, 10, 3.0, hx("#1B1F1C"))
    p.ell(cx + 4, 75, 6, 2.2, hx("#3A3F30"))
    p.rect(cx - 2, 56, cx + 2, 75, hx("#2A2018"))
    p.line(cx - 1, 56, cx - 1, 74, hx("#6B4E36"), 1)
    # 横木架（袖管，左低右高，破旧）
    p.line(cx - 22, 39, cx + 23, 42, hx("#2A2018"), 5)
    p.line(cx - 22, 38, cx + 23, 41, hx("#57402D"), 2)
    p.line(cx - 22, 40, cx + 23, 43, hx("#14100C"), 1, 200)
    # 草束：袖口（两侧）
    rng = __import__("random").Random(17)
    for side in (-1, 1):
        ox = cx + side * 23
        oy = 40 + (1.5 if side > 0 else -1)
        for i in range(11):
            ang = rng.uniform(-0.9, 0.9) + (0.4 if side > 0 else -0.4)
            ln = rng.randint(6, 12)
            for k in range(ln):
                c = [STRAW, STRAW_D, STRAW_L, hx("#A88A42")][i % 4]
                p.p(ox + side * k * 0.5 + math.sin(ang) * k * 0.4, oy + math.cos(ang) * k * 0.8 - 1, c, 235)
        # 麻绳束口
        p.vline(ox - side * 2, oy - 4, oy + 4, ROPE, 2)
        p.p(ox - side * 2, oy + 4, ROPE_D)
    # 破麻布上衣（斜挂，露出木架）
    p.poly([(cx - 13, 38), (cx + 13, 39), (cx + 16, 55), (cx + 9, 60), (cx + 4, 56), (cx - 2, 62), (cx - 9, 58), (cx - 16, 54)], BURLAP_D)
    p.poly([(cx - 12, 39), (cx + 12, 40), (cx + 14, 54), (cx + 8, 57), (cx + 3, 54), (cx - 3, 59), (cx - 9, 55), (cx - 14, 52)], BURLAP)
    # 麻布纹理（经纬线 + 破洞 + 补丁）
    for yy in range(42, 58, 3):
        p.hline(cx - 13, cx + 13, yy, BURLAP_D, 1, 110)
    for xx in range(cx - 12, cx + 14, 4):
        p.vline(xx, 40, 58, BURLAP_D, 1, 70)
    # 破洞（露出内部稻草和木架）
    for (hx_, hy_, w_) in ((cx + 7, 47, 4), (cx - 8, 51, 4), (cx - 1, 44, 3), (cx + 2, 55, 3)):
        p.ell(hx_, hy_, w_ * 0.6, w_ * 0.5, hx("#0B0908"))
        p.ell(hx_ - 0.6, hy_ - 0.4, w_ * 0.3, w_ * 0.3, hx("#3A2A1A"))
        for k in range(w_ + 1):
            p.p(hx_ - w_ * 0.5 + k, hy_ + (k % 2) - 0.5, STRAW, 220)
    # 红纸符（胸前，黄纸朱砂）
    p.rect(cx - 4, 41, cx + 2, 55, hx("#C9A14A"))
    p.poly([(cx - 5, 41), (cx - 4, 40), (cx - 4, 41)], hx("#7A6034"))
    p.hline(cx - 4, cx + 2, 41, hx("#7A6034"), 1)
    p.p(cx - 1, 43, RED); p.p(cx, 43, RED); p.p(cx + 1, 44, RED); p.p(cx, 45, RED)
    p.p(cx - 1, 46, RED); p.p(cx, 47, RED); p.p(cx - 2, 48, RED); p.p(cx + 1, 48, RED)
    p.p(cx, 49, RED); p.p(cx, 50, RED); p.p(cx - 1, 51, RED); p.p(cx + 1, 52, RED); p.p(cx, 53, RED)
    p.p(cx - 2, 46, hx("#611E22")); p.p(cx + 2, 46, hx("#611E22"))
    # 红纸符下角卷起
    p.poly([(cx, 55), (cx + 2, 55), (cx + 2, 57)], hx("#8C7A4A"))
    p.p(cx + 1, 56, hx("#0B0908"))
    # 腰绳
    p.hline(cx - 12, cx + 12, 54, ROPE_D, 2)
    p.hline(cx - 11, cx + 11, 53, ROPE, 1)
    p.p(cx + 2, 55, ROPE); p.p(cx + 3, 57, ROPE_D)
    # 头：麻布头（圆）/布袋 + 缝线五官
    hy = 24
    p.ell(cx, hy, 9.2, 10.2, BURLAP_D)
    p.ell(cx, hy - 0.6, 8.6, 9.4, BURLAP)
    p.ell(cx - 2.6, hy - 3.6, 4.0, 4.4, BURLAP_L, 150)
    p.ell(cx + 3.2, hy + 4.2, 4.0, 3.6, BURLAP_D, 140)
    # 麻布纹理
    for yy in range(int(hy - 8), int(hy + 10), 3):
        p.hline(cx - 8, cx + 8, yy, hx("#5E5035"), 1, 90)
    # 头顶缝合线
    p.pline([(cx - 2, hy - 10), (cx, hy - 6), (cx + 2, hy - 10)], hx("#3A2F1E"), 1)
    # 五官：扣子/纽扣眼 + 粗线歪嘴
    p.ell(cx - 4, hy - 2, 2.2, 2.4, hx("#1B1712"))
    p.ell(cx + 4, hy - 1, 2.2, 2.4, hx("#1B1712"))
    p.p(cx - 4, hy - 2, hx("#8C7A4A")); p.p(cx + 4, hy - 1, hx("#8C7A4A"))
    p.pline([(cx - 5, hy + 5), (cx - 2, hy + 4), (cx + 2, hy + 6), (cx + 5, hy + 5)], hx("#2A2018"), 1)
    for k in (-3, -1, 1, 3):
        p.p(cx + k, hy + 5 + (1 if k > 0 else 0), hx("#E8E4D8"), 180)
    # 缝线疤
    p.line(cx + 5, hy - 8, cx + 7, hy - 3, hx("#3A2F1E"), 1)
    p.hline(cx + 5, cx + 7, hy - 6, hx("#3A2F1E"), 1)
    # 竹斗笠（斜戴，破了一角）
    p.poly([(cx - 14, hy - 7), (cx - 4, hy - 16), (cx + 6, hy - 16), (cx + 15, hy - 8), (cx + 11, hy - 6), (cx - 10, hy - 6)], BURLAP_D)
    p.poly([(cx - 12, hy - 8), (cx - 3, hy - 15.4), (cx + 5, hy - 15.4), (cx + 13, hy - 8.4), (cx + 10, hy - 7), (cx - 9, hy - 7)], hx("#A8916A"))
    for k in range(-4, 5):
        p.line(cx + k * 2.6, hy - 14, cx - 11, hy - 7.6, hx("#6B5A3A"), 1, 170)
    p.hline(cx - 11, cx + 11, hy - 7.4, ROPE_D, 1)
    p.ell(cx, hy - 16.4, 1.6, 1.2, ROPE)
    # 斗笠破洞缺口
    p.ell(cx + 8, hy - 12, 2.0, 1.4, (0, 0, 0), 0)
    p.p(cx + 8, hy - 12, hx("#14100C")); p.p(cx + 9, hy - 11, hx("#14100C"))
    # 笠下散草（头发）
    for k in range(6):
        p.pline([(cx - 8 + k * 3, hy - 6.5), (cx - 9 + k * 3.4, hy - 3 + (k % 2))], STRAW if k % 2 else STRAW_D, 1)
    # 破布条垂肩
    p.poly([(cx + 9, 38), (cx + 15, 39), (cx + 17, 47), (cx + 13, 49), (cx + 11, 43)], RED_D)
    p.p(cx + 14, 44, RED)
    # 草束腰/下摆（从衣摆露出）
    for k in range(9):
        xx = cx - 11 + k * 2.6
        for j in range(rng.randint(4, 8)):
            p.p(xx + rng.uniform(-1, 1), 57 + j, [STRAW, STRAW_D, STRAW_L][k % 3], 220)
    p.outline(INK)
    return p


def enemy_strawking():
    """稻草王（精英）：96×112 大图，高耸稻草木桩身、破斗笠冠、多层草束披风、红眼、手持钉耙/木叉。"""
    W2, H2 = 96, 112
    p = Pix(W2, H2)
    cx = 48
    # 木桩腿（底部粗桩 + 根须）
    p.ell(cx + 6, 107, 26, 5.0, hx("#141715"))
    p.ell(cx + 2, 105, 20, 4.0, hx("#2A3029"))
    p.poly([(cx - 12, 74), (cx + 12, 74), (cx + 10, 106), (cx - 10, 106)], hx("#2A2018"))
    p.poly([(cx - 9, 74), (cx + 6, 74), (cx + 5, 105), (cx - 7, 105)], hx("#463426"))
    p.line(cx - 4, 78, cx - 3, 104, hx("#14100C"), 2)
    p.line(cx + 3, 80, cx + 2, 102, hx("#6B4E36"), 2)
    # 根须
    for k in (-1, 1):
        p.pline([(cx + k * 9, 102), (cx + k * 16, 106), (cx + k * 20, 105)], hx("#2A2018"), 3)
        p.pline([(cx + k * 9, 102), (cx + k * 16, 106)], hx("#57402D"), 1)
    # 木叉（右臂方向，斜举）：长柄 + 三齿
    p.line(cx + 30, 88, cx + 42, 22, hx("#2A2018"), 5)
    p.line(cx + 29, 88, cx + 41, 22, hx("#57402D"), 2)
    for dx, dy in ((-8, -2), (0, 0), (8, 2)):
        p.line(cx + 42, 22, cx + 42 + dx, 9 + dy, hx("#2A2018"), 3)
        p.line(cx + 41, 22, cx + 41 + dx, 9 + dy, hx("#82603F"), 1)
        p.p(cx + 42 + dx, 8 + dy, hx("#C9A14A"))
    p.hline(cx + 37, cx + 46, 23, ROPE, 2)
    # 横木肩架
    p.line(cx - 34, 50, cx + 36, 54, hx("#2A2018"), 7)
    p.line(cx - 34, 49, cx + 36, 53, hx("#57402D"), 2)
    # 草束披风（两肩大片草束，放射）
    rng = __import__("random").Random(29)
    for side in (-1, 1):
        ox = cx + side * 33
        oy = 51 + (2 if side > 0 else -1)
        for i in range(26):
            ang = rng.uniform(0.2, 2.9) * side
            ln = rng.randint(10, 26)
            col = [STRAW, STRAW_D, STRAW_L, hx("#A88A42"), hx("#7A6034")][i % 5]
            for k in range(ln):
                xx = ox + side * abs(math.sin(ang)) * k * 0.7 + rng.uniform(-0.4, 0.4)
                yy = oy + math.cos(ang) * k * 0.9 + k * 0.35
                p.p(xx, yy, col, 225)
        # 绳捆
        p.vline(ox - side * 3, oy - 9, oy + 9, ROPE, 3)
        p.vline(ox - side * 3, oy - 9, oy + 9, ROPE_D, 1)
        p.hline(ox - side * 4, ox - side * 2, oy - 2, ROPE_D, 1)
        p.hline(ox - side * 4, ox - side * 2, oy + 3, ROPE_D, 1)
    # 破麻布大氅
    p.poly([(cx - 28, 48), (cx + 28, 50), (cx + 34, 78), (cx + 24, 88), (cx + 15, 80), (cx + 6, 92),
            (cx - 4, 84), (cx - 14, 94), (cx - 24, 84), (cx - 34, 76)], BURLAP_D)
    p.poly([(cx - 26, 50), (cx + 26, 52), (cx + 31, 77), (cx + 23, 84), (cx + 14, 77), (cx + 5, 87),
            (cx - 4, 80), (cx - 13, 88), (cx - 23, 80), (cx - 31, 74)], BURLAP)
    # 经纬与阴影、破洞、补丁
    for yy in range(54, 88, 4):
        p.hline(cx - 28, cx + 28, yy, BURLAP_D, 1, 100)
    for xx in range(cx - 26, cx + 28, 5):
        p.vline(xx, 52, 86, BURLAP_D, 1, 60)
    p.poly([(cx + 8, 52), (cx + 26, 52), (cx + 31, 77), (cx + 20, 82), (cx + 8, 60)], BURLAP_D, 130)
    for (hx_, hy_, r_) in ((cx + 16, 64, 4.5), (cx - 14, 68, 5.0), (cx + 2, 72, 3.6), (cx - 4, 58, 3.0)):
        p.ell(hx_, hy_, r_, r_ * 0.9, hx("#0B0908"))
        p.ell(hx_ + 0.8, hy_ + 0.6, r_ * 0.55, r_ * 0.5, hx("#2A2018"))
        for k in range(int(r_ * 2) + 1):
            p.p(hx_ - r_ + k, hy_ + (k % 3) - 1.5, STRAW if k % 2 else STRAW_D, 230)
    # 补丁
    p.rect(cx - 22, 60, cx - 14, 68, hx("#4A5A5A"))
    p.hline(cx - 22, cx - 14, 60, hx("#7C8C8C"), 1)
    for k in range(cx - 21, cx - 14, 3):
        p.p(k, 68, hx("#C9A14A"), 180)
    p.rect(cx + 12, 74, cx + 19, 80, hx("#6B3A2A"))
    p.p(cx + 12, 74, hx("#9A5A40"))
    # 胸口红纸符（多张，重叠）
    p.poly([(cx - 5, 52), (cx + 7, 51), (cx + 8, 74), (cx - 4, 75)], hx("#C9A14A"))
    p.poly([(cx - 7, 53), (cx + 4, 52), (cx + 5, 70), (cx - 6, 71)], hx("#B8923E"))
    for yy in range(55, 72, 2):
        p.hline(cx - 3, cx + 3, yy, RED, 1)
        p.p(cx + (1 if yy % 4 == 1 else -2), yy, hx("#611E22"))
    p.p(cx - 1, 62, MOON, 200)
    p.p(cx, 63, RED_L); p.p(cx, 64, RED_L)
    # 腰绳粗麻，垂挂小稻草人
    p.hline(cx - 26, cx + 26, 72, ROPE_D, 3)
    p.hline(cx - 25, cx + 25, 71, ROPE, 1)
    p.ell(cx + 18, 73, 2.4, 2.4, ROPE); p.p(cx + 17, 72, STRAW_L)
    p.line(cx + 18, 75, cx + 20, 86, ROPE_D, 1)
    for k in range(4):
        p.p(cx + 19 + k, 86 + (k % 2), STRAW)
    p.p(cx + 20, 84, STRAW_L); p.p(cx + 20, 85, STRAW_D)
    # 颈：一束草
    for k in range(8):
        p.line(cx - 6 + k * 1.6, 44, cx - 7 + k * 1.9, 50, STRAW if k % 2 else STRAW_D, 1)
    # 头：更高的麻布头 + 三眼 + 裂口 + 破斗笠冠
    hy = 30
    p.ell(cx, hy, 14.0, 15.0, BURLAP_D)
    p.ell(cx, hy - 0.8, 13.0, 13.8, BURLAP)
    p.ell(cx - 4, hy - 5, 6.0, 6.4, BURLAP_L, 150)
    p.ell(cx + 5, hy + 6, 6.0, 5.0, BURLAP_D, 150)
    for yy in range(hy - 12, hy + 14, 4):
        p.hline(cx - 12, cx + 12, yy, hx("#5E5035"), 1, 90)
    for xx in range(cx - 12, cx + 13, 5):
        p.vline(xx, hy - 13, hy + 13, hx("#5E5035"), 1, 60)
    # 三只眼：两只红眼 + 额心第三眼（竖缝）
    for ex, ey, r_ in ((cx - 6, hy - 2, 3.0), (cx + 6, hy - 1, 3.0)):
        p.ell(ex, ey, r_ + 0.8, r_ + 1.0, hx("#14100C"))
        p.ell(ex, ey, r_ - 0.2, r_ - 0.1, hx("#C23A34"))
        p.ell(ex, ey, r_ * 0.5, r_ * 0.5, hx("#F2C77A"))
        p.p(ex, ey, hx("#F6F0DC"))
    # 第三眼：竖缝
    p.rect(cx - 1, hy - 11, cx + 1, hy - 5, hx("#14100C"))
    p.rect(cx, hy - 10, cx, hy - 6, hx("#C23A34"))
    p.p(cx, hy - 8, hx("#F2C77A"))
    # 裂口（露出里面稻草）
    p.poly([(cx - 9, hy + 7), (cx - 3, hy + 5), (cx + 2, hy + 6), (cx + 9, hy + 5), (cx + 7, hy + 11), (cx - 1, hy + 13), (cx - 8, hy + 11)], hx("#0B0908"))
    for k in range(13):
        p.p(cx - 8 + k * 1.3, hy + 6 + (k % 4), STRAW if k % 2 else STRAW_D)
        p.p(cx - 8 + k * 1.2, hy + 11 - (k % 3), hx("#C23A34") if k % 3 == 0 else STRAW_D)
    # 缝线疤（右颊）
    p.line(cx + 8, hy - 12, cx + 11, hy - 4, hx("#3A2F1E"), 2)
    p.line(cx + 7, hy - 9, cx + 12, hy - 9, hx("#3A2F1E"), 1)
    p.line(cx + 8, hy - 6, cx + 13, hy - 7, hx("#3A2F1E"), 1)
    # 草束头冠（向上炸开的稻草 + 小斗笠冠）
    for i in range(22):
        ang = -math.pi / 2 + (i - 10.5) * 0.13
        ln = rng.randint(8, 15)
        for k in range(ln):
            p.p(cx + math.cos(ang) * k * 0.8, hy - 13 + math.sin(ang) * k * 0.8, [STRAW, STRAW_D, STRAW_L][i % 3], 230)
    # 破斗笠（歪戴在冠上）
    p.poly([(cx - 16, hy - 18), (cx - 6, hy - 27), (cx + 5, hy - 28), (cx + 16, hy - 19), (cx + 12, hy - 16), (cx - 13, hy - 16)], BURLAP_D)
    p.poly([(cx - 14, hy - 19), (cx - 5, hy - 26), (cx + 4, hy - 26.5), (cx + 14, hy - 19.5), (cx + 11, hy - 17.5), (cx - 11, hy - 17.5)], hx("#A8916A"))
    for k in range(-5, 6):
        p.line(cx + k * 2.6, hy - 25, cx - 13, hy - 18.4, hx("#6B5A3A"), 1, 170)
    p.hline(cx - 13, cx + 13, hy - 18, ROPE_D, 1)
    # 斗笠缺口
    p.poly([(cx + 7, hy - 27), (cx + 12, hy - 22), (cx + 5, hy - 22)], hx("#14100C"))
    # 垂下的破红布条（肩与冠后）
    for (x0, y0, w_, h_) in ((cx - 30, 62, 6, 24), (cx + 28, 66, 6, 20), (cx - 12, 88, 5, 16), (cx + 12, 86, 5, 14)):
        p.poly([(x0, y0), (x0 + w_, y0 + 1), (x0 + w_ + 2, y0 + h_), (x0 + w_ - 1, y0 + h_ - 4), (x0 + 1, y0 + h_)], RED_D)
        p.line(x0 + 1, y0 + 2, x0 + w_ - 1, y0 + h_ - 5, RED, 1)
        p.p(x0 + 2, y0 + 3, RED_L, 200)
    p.outline(INK)
    return p


def enemy_lotus():
    """藕鬼：荷塘溺死鬼，青灰藕节四肢与躯干、莲蓬头（孔洞发光）、残破荷叶、水草与滴泥。"""
    p = Pix(W, H)
    cx = 32
    # 脚下水渍与滴落泥水
    p.ell(cx, 75, 16, 4.0, hx("#132124"))
    p.ell(cx, 74, 12, 2.6, hx("#20383D"))
    for x0, y0, y1 in ((cx - 11, 40, 60), (cx + 12, 36, 62), (cx - 4, 58, 70)):
        p.line(x0, y0, x0 - 1, y1, hx("#5C7A80"), 1, 120)
        p.p(x0 - 1, y1, hx("#93ADB2"), 200)
    # 藕节腿（两段，弯曲）
    for side in (-1, 1):
        x0 = cx + side * 5
        p.ell(x0, 66, 3.4, 8.0, hx("#8A7D6A"))
        p.ell(x0 - 0.610 if False else x0 - 0.6, 65, 2.6, 7.0, hx("#B5A68C"))
        p.hline(x0 - 3, x0 + 3, 62, hx("#5E5446"), 1)
        p.hline(x0 - 3, x0 + 3, 60, hx("#6E6252"), 1)
        p.ell(x0 + side * 1.5, 72, 2.8, 4.6, hx("#8A7D6A"))
        p.ell(x0 + side * 1.5 - 0.6, 72, 2.0, 3.8, hx("#B5A68C"))
        p.p(x0 + side * 1.5 - 1.4, 68, hx("#E8E4D8"), 150)
    # 躯干：藕节（三段圆柱），中段略粗，带莲孔断口
    p.poly([(cx - 10, 46), (cx + 10, 46), (cx + 11, 58), (cx + 7, 62), (cx - 7, 62), (cx - 11, 58)], hx("#7E7260"))
    p.poly([(cx - 8, 47), (cx + 5, 47), (cx + 5, 58), (cx + 3, 60), (cx - 8, 60)], hx("#B5A68C"))
    p.hline(cx - 10, cx + 10, 52, hx("#5E5446"), 1)
    p.hline(cx - 10, cx + 10, 53, hx("#9A8C74"), 1)
    p.hline(cx - 9, cx + 9, 57, hx("#5E5446"), 1)
    # 藕断口（左腰，露出七个孔）
    p.ell(cx - 10, 55, 3.0, 5.0, hx("#8A7D6A"))
    p.ell(cx - 10.5, 55, 2.2, 4.0, hx("#D8CFB8"))
    for (dx, dy) in ((0, -2.4), (-1, -0.8), (1, -0.8), (0, 0.8), (-1, 2.4), (1, 2.4)):
        p.p(cx - 10.5 + dx, 55 + dy, hx("#3A3428"))
    # 残破荷叶裙（垂片，叶脉）
    for (x0, y0, x1, y1, x2, y2) in ((cx - 12, 58, cx - 19, 74, cx - 4, 66), (cx + 2, 58, cx + 12, 72, cx + 16, 60), (cx - 6, 60, cx - 8, 74, cx + 2, 64)):
        p.poly([(x0, y0), (x1, y1), (x2, y2)], hx("#274430"))
        p.poly([(x0, y0), (x1, y1), ((x0 + x2) / 2, (y0 + y2) / 2 + 2)], hx("#3E6B4A"), 200)
        p.line(x0, y0, x1, y1, hx("#60936A"), 1, 190)
        p.line((x0 + x2) / 2, (y0 + y2) / 2, x1, y1, hx("#16261C"), 1, 170)
        p.p(x1, y1, hx("#0C1610"))
    # 左臂（垂向下的藕节，末端烂藕手）
    p.pline([(cx - 11, 48), (cx - 17, 54), (cx - 18, 62)], hx("#5E5446"), 6)
    p.pline([(cx - 11, 47), (cx - 16, 53), (cx - 17, 61)], hx("#B5A68C"), 4)
    p.pline([(cx - 12, 49), (cx - 15, 53)], hx("#E8E4D8"), 1, 150)
    for (dx, dy) in ((-3, 2), (-2, 3), (0, 3), (-1, 4)):
        p.line(cx - 18 + dx, 62, cx - 19 + dx, 68 + dy, hx("#8A7D6A"), 2)
        p.p(cx - 19 + dx, 68 + dy, hx("#D8CFB8"))
    p.line(cx - 17, 60, cx - 17, 64, hx("#5E5446"), 1)
    # 右臂（抬起，湿滴水）
    p.pline([(cx + 11, 48), (cx + 18, 44), (cx + 19, 36)], hx("#5E5446"), 6)
    p.pline([(cx + 11, 47), (cx + 17, 43), (cx + 18, 35)], hx("#B5A68C"), 4)
    p.pline([(cx + 13, 46), (cx + 17, 43)], hx("#E8E4D8"), 1, 150)
    for (dx, dy) in ((-3, 0), (-1, -2), (1, -1), (2, 2)):
        p.line(cx + 19 + dx, 35, cx + 20 + dx, 29 + dy, hx("#8A7D6A"), 2)
        p.p(cx + 20 + dx, 29 + dy, hx("#D8CFB8"))
    p.hline(cx + 16, cx + 20, 40, hx("#5E5446"), 1)
    # 枯荷茎（背后斜出）+ 残荷叶
    p.pline([(cx - 4, 42), (cx - 12, 30), (cx - 16, 16)], hx("#274430"), 3)
    p.pline([(cx - 4, 42), (cx - 12, 30)], hx("#3E6B4A"), 1)
    p.poly([(cx - 16, 16), (cx - 26, 12), (cx - 24, 20), (cx - 14, 22)], hx("#274430"))
    p.poly([(cx - 16, 16), (cx - 25, 12), (cx - 22, 16), (cx - 16, 18)], hx("#3E6B4A"))
    p.line(cx - 16, 16, cx - 25, 13, hx("#60936A"), 1)
    p.line(cx - 16, 16, cx - 22, 19, hx("#16261C"), 1)
    # 莲蓬头（椭圆形莲蓬，孔洞 + 发光 + 斗笠碎布）
    hy = 26
    p.ell(cx, hy, 12.0, 11.0, hx("#4A5A3A"))
    p.ell(cx, hy - 0.5, 11.0, 10.0, hx("#6E8052"))
    p.ell(cx - 3.4, hy - 4.0, 5.4, 4.6, hx("#93A56C"), 150)
    p.ell(cx + 4.6, hy + 4.4, 5.4, 4.2, hx("#3A4A2E"), 150)
    # 莲蓬孔（7 孔，暗心 + 微光）
    holes = [(-5, -4), (0, -5), (5, -3), (-6, 2), (-1, 1), (4, 3), (0, 6)]
    for i, (dx, dy) in enumerate(holes):
        p.ell(cx + dx, hy + dy, 2.0, 2.2, hx("#141C10"))
        p.ell(cx + dx, hy + dy + 0.4, 1.2, 1.3, hx("#C9A14A") if i % 2 else hx("#8C2F32"))
        p.p(cx + dx - 0.5, hy + dy, hx("#F0D9A6") if i % 2 else hx("#C25A56"))
    # 莲蓬顶残斗笠（破布短檐）
    p.poly([(cx - 15, hy - 6), (cx - 6, hy - 14), (cx + 6, hy - 14), (cx + 15, hy - 6), (cx + 11, hy - 3), (cx - 11, hy - 3)], hx("#57402D"))
    p.poly([(cx - 13, hy - 7), (cx - 5, hy - 13), (cx + 5, hy - 13), (cx + 13, hy - 7), (cx + 10, hy - 5), (cx - 10, hy - 5)], hx("#8C7A5A"))
    p.hline(cx - 10, cx + 10, hy - 5, hx("#463426"), 1)
    p.poly([(cx + 6, hy - 13), (cx + 9, hy - 9), (cx + 4, hy - 9)], hx("#14100C"))
    # 垂下的水草（头两侧）
    for i in range(7):
        x0 = cx - 16 + i * 5.4
        p.pline([(x0, hy + 4), (x0 - 1, hy + 10), (x0 + 1, hy + 15 + (i % 3))], hx("#274430"), 1)
        p.p(x0 + 1, hy + 15 + (i % 3), hx("#60936A"))
    # 滴泥
    p.p(cx - 14, hy + 16, hx("#5C7A80"), 180)
    p.p(cx + 10, hy + 15, hx("#5C7A80"), 180)
    p.outline(INK)
    return p


def enemy_skinchanger():
    """借皮客：高瘦，身披剥下的整张人皮作氅（有缝线/空洞眼位）、斗笠、瘦长双手、腰间镶皮镜。"""
    p = Pix(W, H)
    cx = 32
    # 瘦长腿
    for side in (-1, 1):
        p.rect(cx + side * 3 - 2, 60, cx + side * 3 + 2, 74, hx("#1E1711"))
        p.ell(cx + side * 3.5, 75, 3.6, 1.8, hx("#0C0A08"))
        p.line(cx + side * 3 - 1, 62, cx + side * 3 - 1, 72, hx("#57402D"), 1)
    # 人皮氅（身后披开的皮，边缘不规则，带空洞眼与缝线）
    p.poly([(cx - 12, 22), (cx - 22, 34), (cx - 24, 54), (cx - 20, 70), (cx - 12, 62), (cx - 10, 44)], hx("#9C8A7A"))
    p.poly([(cx + 12, 22), (cx + 22, 34), (cx + 24, 54), (cx + 19, 68), (cx + 12, 58), (cx + 10, 42)], hx("#8A7868"))
    # 皮氅上的人脸空洞（左氅）
    p.ell(cx - 18, 40, 3.4, 3.8, hx("#3A2E28"))
    p.p(cx - 19, 40, hx("#0C0A08")); p.p(cx - 17, 40, hx("#0C0A08"))
    p.hline(cx - 20, cx - 16, 45, hx("#5A4038"), 1)
    # 缝线
    for yy in range(48, 68, 3):
        p.line(cx - 22, yy, cx - 16, yy + 1, hx("#4B3A30"), 1)
        p.p(cx - 19, yy, hx("#C9A14A"), 200)
    for yy in range(36, 58, 4):
        p.line(cx + 16, yy, cx + 22, yy + 1, hx("#4B3A30"), 1)
        p.p(cx + 19, yy, hx("#E8E4D8"), 200)
    # 皮氅边缘滴血
    p.p(cx - 20, 70, hx("#8C2F32")); p.p(cx - 20, 71, hx("#611E22"))
    p.p(cx + 19, 68, hx("#8C2F32")); p.p(cx + 19, 69, hx("#611E22"))
    # 躯干：瘦长旧袍
    p.poly([(cx - 9, 36), (cx + 9, 36), (cx + 10, 54), (cx + 12, 66), (cx - 12, 66), (cx - 10, 54)], hx("#3A2C26"))
    p.poly([(cx - 8, 37), (cx + 3, 37), (cx + 3, 54), (cx + 4, 65), (cx - 10, 65)], hx("#5C463C"))
    p.poly([(cx + 3, 37), (cx + 9, 36), (cx + 10, 54), (cx + 12, 66), (cx + 4, 66), (cx + 3, 54)], hx("#2A1E1A"), 200)
    # 交领（裂口露出皮）
    p.poly([(cx - 3, 37), (cx, 42), (cx + 3, 37), (cx + 1, 37), (cx, 39), (cx - 1, 37)], hx("#C9A694"))
    p.line(cx - 4, 37, cx + 1, 44, hx("#8C7A5A"), 2)
    p.line(cx + 4, 37, cx + 1, 44, hx("#8C7A5A"), 2)
    # 腰间缝线 + 镶皮小镜
    p.hline(cx - 10, cx + 10, 54, hx("#241813"), 2)
    p.ell(cx + 6, 57, 3.6, 3.6, hx("#8C7A5A"))
    p.ell(cx + 6, 57, 2.8, 2.8, hx("#B4C0C4"))
    p.ell(cx + 6, 57, 2.0, 2.0, hx("#5C7A80"))
    p.p(cx + 5, 56, hx("#E8E4D8"))
    p.p(cx + 7, 58, hx("#2B3A3D"))
    # 衣摆破条
    for k in range(5):
        p.poly([(cx - 11 + k * 5, 66), (cx - 9 + k * 5, 66), (cx - 8 + k * 5.4, 71 + (k % 2) * 2), (cx - 11 + k * 5.2, 70)], hx("#3A2C26"))
        p.p(cx - 10 + k * 5.3, 70, hx("#6A5244"))
    # 瘦长袖（垂长，露枯手）
    for side in (-1, 1):
        p.poly([(cx + side * 9, 38), (cx + side * 15, 42), (cx + side * 17, 54), (cx + side * 14, 56), (cx + side * 11, 48), (cx + side * 8, 44)], hx("#3A2C26"))
        p.line(cx + side * 15, 42, cx + side * 17, 54, hx("#5C463C"), 2)
        p.line(cx + side * 14, 56, cx + side * 17, 54, hx("#8C7A5A"), 2)
        # 手：特别长的手指
        for k in range(4):
            p.line(cx + side * 15 + k * 0.9 * side, 56, cx + side * 15.4 + k * 1.2 * side, 65 + (k % 2), hx("#B9A492"), 1)
        p.p(cx + side * 15.4, 65, hx("#E8E4D8")); p.p(cx + side * 17.4, 66, hx("#E8E4D8"))
    # 颈（瘦长）
    p.rect(cx - 2, 32, cx + 2, 37, hx("#9C8A7A"))
    p.hline(cx - 2, cx + 2, 34, hx("#5A4038"), 1)
    # 头：瘦长苍白脸 + 斗笠（低垂遮眼）+ 缝合嘴角
    hy = 22
    p.ell(cx, hy, 8.4, 9.6, hx("#1E1711"))  # 后发/兜帽
    p.ell(cx, hy + 2.0, 6.4, 8.0, hx("#C9B6A2"))  # 长脸
    p.ell(cx, hy + 5.0, 5.4, 5.6, hx("#C9B6A2"))
    p.ell(cx + 3.6, hy + 6.0, 2.4, 3.4, hx("#8A7868"), 150)
    p.ell(cx - 3.6, hy + 3.6, 1.2, 1.8, hx("#E8D8C4"), 180)
    # 斗笠（压得很低）
    p.poly([(cx - 18, hy - 1), (cx - 6, hy - 12), (cx + 6, hy - 12), (cx + 18, hy - 1), (cx + 14, hy + 1), (cx - 14, hy + 1)], hx("#2A2018"))
    p.poly([(cx - 16, hy - 2), (cx - 5, hy - 11), (cx + 5, hy - 11), (cx + 16, hy - 2), (cx + 13, hy - 0.4), (cx - 13, hy - 0.4)], hx("#3A2E22"))
    for k in range(-5, 6):
        p.line(cx + k * 2.6, hy - 10, cx - 15, hy - 1, hx("#14100C"), 1, 170)
    p.hline(cx - 14, cx + 14, hy - 1, hx("#6B4E36"), 1)
    p.ell(cx, hy - 12.4, 1.6, 1.4, hx("#6B4E36"))
    # 笠下阴影 + 发丝
    p.rect(cx - 7, hy, cx + 7, hy + 2, hx("#0C0A08"), 170)
    for k in range(4):
        p.line(cx - 7 + k * 4, hy + 1, cx - 8 + k * 4.4, hy + 9, hx("#1E1711"), 1)
    # 眼：缝起的细缝（看不到眼）+ 一点冷光
    p.hline(cx - 5, cx - 2, hy + 3, hx("#1E1711"), 1)
    p.hline(cx + 2, cx + 5, hy + 3, hx("#1E1711"), 1)
    p.p(cx - 4, hy + 3, hx("#B4C0C4")); p.p(cx + 3, hy + 3, hx("#B4C0C4"))
    for k in (cx - 4, cx - 2, cx + 3, cx + 5):
        p.p(k, hy + 4, hx("#1E1711"))
    # 鼻
    p.p(cx, hy + 6, hx("#8A7868"))
    # 缝合的嘴（黑线十字）
    p.hline(cx - 3, cx + 3, hy + 9, hx("#1E1711"), 1)
    for k in (cx - 3, cx - 1, cx + 1, cx + 3):
        p.vline(k, hy + 8, hy + 10, hx("#1E1711"), 1)
    p.p(cx + 1, hy + 10, hx("#8C2F32"))
    p.p(cx - 3, hy + 8, hx("#8A7868"))
    # 耳侧垂下的皮条
    p.pline([(cx - 8, hy + 2), (cx - 10, hy + 8), (cx - 9, hy + 13)], hx("#9C8A7A"), 2)
    p.outline(INK)
    return p


def enemy_crier():
    """哭丧傀：白麻孝服、高孝帽、纸钱串、木偶关节、红泪空洞眼。"""
    p = Pix(W, H)
    cx = 32
    C_WHITE = hx("#D8D2C2"); C_WHITE_D = hx("#9A9688"); C_WHITE_L = hx("#F6F3EA")
    # 纸钱串（左手垂持）
    p.line(cx - 15, 40, cx - 17, 70, hx("#6B5433"), 1)
    for k in range(6):
        yy = 46 + k * 4
        p.ell(cx - 17, yy, 2.6, 2.2, C_WHITE)
        p.p(cx - 17, yy, hx("#B4B0A5"))
        if k % 2:
            p.p(cx - 18, yy - 1, C_WHITE_L)
    p.rect(cx - 18.5, 70, cx - 15.5, 74, C_WHITE)
    p.p(cx - 17, 72, hx("#B4B0A5"))
    # 木偶关节（膝/踝处可见球形关节）
    for side in (-1, 1):
        p.rect(cx + side * 3 - 2.4, 62, cx + side * 3 + 2.4, 73, C_WHITE_D)
        p.rect(cx + side * 3 - 2.0, 62, cx + side * 3 + 0.4, 72, C_WHITE)
        p.ell(cx + side * 3, 64, 2.6, 2.6, hx("#5A4038"))
        p.p(cx + side * 3 - 0.6, 63, hx("#B08D57"))
        # 白布鞋（孝鞋）
        p.ell(cx + side * 3.5, 75, 4.0, 2.0, C_WHITE_D)
        p.ell(cx + side * 3.5, 74.4, 3.6, 1.6, C_WHITE)
        p.hline(cx + side * 3 - 2, cx + side * 3 + 4, 76, hx("#08090A"), 1, 200)
        p.p(cx + side * 3, 74, hx("#8C2F32"))  # 孝鞋红点
    # 孝服长袍（白麻，下摆参差，腰束麻绳）
    p.poly([(cx - 9, 38), (cx + 9, 38), (cx + 8, 52), (cx + 13, 64), (cx + 8, 68), (cx + 3, 64), (cx - 2, 69),
            (cx - 7, 64), (cx - 13, 66), (cx - 8, 52)], C_WHITE_D)
    p.poly([(cx - 9, 38), (cx + 9, 39), (cx + 8, 52), (cx + 12, 62), (cx + 7, 65), (cx + 2, 61), (cx - 3, 65),
            (cx - 7, 61), (cx - 12, 63), (cx - 8, 52)], C_WHITE)
    # 衣褶（冷灰线）与阴影
    p.poly([(cx + 2, 39), (cx + 9, 39), (cx + 8, 52), (cx + 12, 62), (cx + 5, 64), (cx + 4, 53)], C_WHITE_D, 160)
    p.poly([(cx - 9, 39), (cx - 4, 39), (cx - 5, 48), (cx - 9, 50)], C_WHITE_L, 170)
    for (x0, y0, x1, y1, x2, y2) in ((cx - 3, 48, cx - 5, 56, cx - 9, 63), (cx + 3, 48, cx + 5, 57, cx + 9, 63),
                                     (cx + 1, 50, cx + 2, 58, cx + 2, 62), (cx - 6, 42, cx - 7, 46, cx - 8, 50)):
        p.pline([(x0, y0), (x1, y1), (x2, y2)], hx("#7C7768"), 1, 190)
    # 粗麻绳腰带（白麻，打了结，两条垂带）
    p.hline(cx - 9, cx + 9, 48, hx("#B5A27A"), 2)
    p.hline(cx - 9, cx + 9, 49, ROPE_D, 1)
    p.ell(cx - 1, 49, 2.4, 2.2, ROPE)
    p.p(cx - 2, 48, STRAW_L)
    p.pline([(cx - 2, 51), (cx - 4, 58), (cx - 3, 64)], ROPE, 1)
    p.pline([(cx, 51), (cx + 2, 57), (cx + 1, 62)], ROPE_D, 1)
    p.p(cx - 3, 64, hx("#D0C6A8"))
    # 孝服袖（宽大，木偶肘关节外露）
    for side in (-1, 1):
        p.poly([(cx + side * 9, 39), (cx + side * 15, 42), (cx + side * 17, 55), (cx + side * 12, 56), (cx + side * 11, 46), (cx + side * 8, 42)], C_WHITE_D)
        p.poly([(cx + side * 9, 39), (cx + side * 14, 42), (cx + side * 16, 54), (cx + side * 13, 54), (cx + side * 12, 45), (cx + side * 8, 41)], C_WHITE)
        p.line(cx + side * 13, 54, cx + side * 16, 54, hx("#8C2F32"), 1)
        p.line(cx + side * 12, 43, cx + side * 14, 52, hx("#B08D57"), 1, 150)  # 纸扎竹骨
        p.ell(cx + side * 13.4, 57, 2.2, 2.2, hx("#5A4038"))
        p.p(cx + side * 13 - 0.4, 56.2, hx("#B08D57"))
        # 细长的纸扎手
        p.line(cx + side * 13, 59, cx + side * 14, 65, C_WHITE_D, 2)
        p.ell(cx + side * 14, 66, 2.0, 2.2, C_WHITE)
        p.p(cx + side * 14 - 0.6, 65.4, C_WHITE_L)
    # 右手攥着一条白哭丧棒
    p.line(cx + 15, 34, cx + 17, 68, hx("#D8D2C2"), 2)
    p.line(cx + 15, 34, cx + 17, 68, hx("#9A9688"), 1)
    for k in range(6):
        p.p(cx + 16 + (k % 2), 66 + k, hx("#F6F3EA"))
    # 颈：纸扎的竹节颈
    p.rect(cx - 2, 31, cx + 2, 38, C_WHITE_D)
    p.hline(cx - 2, cx + 2, 33, hx("#8C2F32"), 1)
    p.hline(cx - 2, cx + 2, 35, hx("#8C2F32"), 1)
    # 头：白纸面具脸 + 高孝帽 + 红泪
    hy = 21
    p.ell(cx, hy, 8.4, 9.0, C_WHITE_D)
    p.ell(cx, hy + 1.0, 7.4, 8.4, hx("#E4DFD2"))
    p.ell(cx, hy + 4.0, 6.6, 6.6, hx("#E4DFD2"))
    p.ell(cx + 4.0, hy + 5.4, 2.6, 4.0, C_WHITE_D, 130)
    p.ell(cx - 4.2, hy + 2.6, 1.4, 2.0, hx("#F6F3EA"), 190)
    # 纸面具裂纹
    p.pline([(cx + 2, hy - 6), (cx + 4, hy - 1), (cx + 3, hy + 3), (cx + 5, hy + 7)], hx("#9A9688"), 1)
    p.pline([(cx - 6, hy + 2), (cx - 3, hy + 4)], hx("#9A9688"), 1)
    p.p(cx + 4, hy - 1, hx("#9A9688")); p.p(cx + 3, hy + 3, hx("#9A9688"))
    # 空洞眼 + 红泪
    for ex in (cx - 5, cx + 2):
        p.ell(ex + 1, hy + 2, 2.6, 2.8, hx("#0C0A08"))
        p.p(ex, hy + 2, hx("#611E22"))
        p.p(ex + 1, hy + 3, hx("#F6F3EA"), 160)
    p.line(cx - 4, hy + 5, cx - 5, hy + 11, hx("#8C2F32"), 1)
    p.p(cx - 5, hy + 12, hx("#C25A56"))
    p.line(cx + 4, hy + 5, cx + 5, hy + 10, hx("#8C2F32"), 1)
    p.p(cx + 5, hy + 11, hx("#C25A56"))
    # 哭嘴（大张，红黑）
    p.ell(cx, hy + 8.4, 3.2, 2.6, hx("#2A0E0E"))
    p.ell(cx, hy + 8.6, 2.2, 1.6, hx("#611E22"))
    p.hline(cx - 2, cx + 2, hy + 7, hx("#0C0A08"), 1)
    p.p(cx, hy + 9.4, hx("#C25A56"))
    # 眉：八字哭眉（红墨）
    p.line(cx - 6, hy - 1, cx - 2, hy, hx("#8C2F32"), 1)
    p.line(cx + 6, hy - 1, cx + 2, hy, hx("#8C2F32"), 1)
    # 高孝帽（白色高帽，竹骨，垂麻布条）
    p.poly([(cx - 8, hy - 3), (cx - 5, hy - 15), (cx + 5, hy - 15), (cx + 8, hy - 3), (cx + 6, hy - 2), (cx - 6, hy - 2)], C_WHITE_D)
    p.poly([(cx - 7, hy - 4), (cx - 4, hy - 14), (cx + 4, hy - 14), (cx + 7, hy - 4), (cx + 5, hy - 3), (cx - 5, hy - 3)], C_WHITE)
    p.pline([(cx - 6, hy - 5), (cx - 3, hy - 13)], hx("#9A9688"), 1)
    p.pline([(cx + 6, hy - 5), (cx + 3, hy - 13)], hx("#9A9688"), 1)
    p.hline(cx - 5, cx + 5, hy - 4, hx("#8C2F32"), 1)  # 红孝带
    p.hline(cx - 4, cx + 4, hy - 10, hx("#B08D57"), 1, 160)
    p.hline(cx - 4, cx + 4, hy - 14, hx("#9A9688"), 1)
    # 帽两侧垂下的麻布条
    p.poly([(cx - 9, hy - 3), (cx - 6, hy - 3), (cx - 7, hy + 10), (cx - 11, hy + 12), (cx - 10, hy + 2)], C_WHITE)
    p.line(cx - 8, hy - 2, cx - 9, hy + 10, hx("#9A9688"), 1)
    p.poly([(cx + 9, hy - 3), (cx + 6, hy - 3), (cx + 7, hy + 8), (cx + 11, hy + 10), (cx + 10, hy + 2)], C_WHITE_D)
    p.line(cx + 8, hy - 2, cx + 9, hy + 8, hx("#7C7768"), 1)
    p.p(cx + 8, hy + 9, hx("#8C2F32"))
    p.outline(INK)
    return p


def main():
    save(npc_chen(), "chars/npc_chen.png")
    save(npc_ashou(), "chars/npc_ashou.png")
    save(npc_baiwu(), "chars/npc_baiwu.png")
    save(npc_qingyang(), "chars/npc_qingyang.png")
    save(npc_laozhou(), "chars/npc_laozhou.png")
    save(enemy_scarecrow(), "chars/enemy_scarecrow.png")
    save(enemy_strawking(), "chars/enemy_strawking.png")
    save(enemy_lotus(), "chars/enemy_lotus.png")
    save(enemy_skinchanger(), "chars/enemy_skinchanger.png")
    save(enemy_crier(), "chars/enemy_crier.png")
    print("chars done")


if __name__ == "__main__":
    main()
