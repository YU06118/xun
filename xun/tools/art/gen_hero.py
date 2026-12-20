# -*- coding: utf-8 -*-
"""主角「江余」像素精灵：hero_down/up/left/right.png（4 帧行走，每格 64×80）
以及 _idle / _attack 附加精灵表。

轮廓：1px 墨黑外描边；受光左上（高光）、背光右下（阴影）。
脚底基线：y=76（格内 64×80），角色水平居中 x≈32，行走主体宽约 34px。
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from artlib import (BAMBOO, GOLD, INK, LAMP, MIST, MOON, TEAL, WINE, Pix, alpha, dark, hx, light,
                    mix, save)

W, H = 64, 80

# 角色专用色阶
C_ROBE_D = hx("#101C1F")
C_ROBE = hx("#213B40")
C_ROBE_L = hx("#3A6069")
C_ROBE_H = hx("#4A727A")
C_INNER = hx("#B4B0A5")
C_INNER_D = hx("#767268")
C_TRIM = hx("#8A6C42")
C_TRIM_L = hx("#C9A14A")
C_SKIN = hx("#C89A7C")
C_SKIN_D = hx("#8A6552")
C_SKIN_L = hx("#DAB294")
C_HAIR = hx("#0D0F10")
C_HAIR_L = hx("#3B4346")
C_HAIR_H = hx("#5C6567")
C_SASH = hx("#78262A")
C_SASH_L = hx("#A84142")
C_BOOT = hx("#14100C")
C_BOOT_L = hx("#463426")
C_GOURD = hx("#C9A14A")
C_GOURD_D = hx("#7A6034")
C_GOURD_L = hx("#F0D9A6")
C_CORD = hx("#8C2F32")
C_SHEATH = hx("#2A2018")
C_SHEATH_L = hx("#6B4E36")


def _gourd(p, cx, cy, sway=0, cord_from=None, cord_to=None, scale=1.0, shadow=True):
    """酒葫芦：双肚 + 塞 + 红绳，受光高光。cx,cy 为葫芦重心。"""
    cx += sway
    if cord_from is not None:
        p.line(cord_from[0], cord_from[1], cx, cy - 7 * scale, C_CORD, 1)
        p.p(cx, cy - 7 * scale, C_CORD, 220)
    if shadow:
        p.ell(cx + 1, cy + 1, 4.2 * scale, 5.8 * scale, (0, 0, 0), 120)
    # 下大肚
    p.ell(cx, cy + 2.5 * scale, 4.4 * scale, 4.6 * scale, C_GOURD_D)
    p.ell(cx - 0.4, cy + 2.2 * scale, 3.6 * scale, 3.9 * scale, C_GOURD)
    p.ell(cx - 1.3, cy + 1.0 * scale, 1.6 * scale, 2.2 * scale, C_GOURD_L, 210)
    # 上小肚
    p.ell(cx, cy - 2.8 * scale, 2.9 * scale, 2.8 * scale, C_GOURD_D)
    p.ell(cx - 0.3, cy - 3.0 * scale, 2.3 * scale, 2.3 * scale, C_GOURD)
    p.ell(cx - 1.0, cy - 3.6 * scale, 1.0 * scale, 1.2 * scale, C_GOURD_L, 200)
    # 腰纹红绳
    p.hline(int(cx - 2), int(cx + 2), int(cy - 0.5 * scale), C_CORD, 1)
    # 塞子
    p.rect(cx - 1, cy - 7 * scale, cx + 1, cy - 6 * scale, hx("#463426"))
    p.p(cx - 1, cy - 7 * scale, hx("#82603F"))
    # 底部暗边
    p.hline(int(cx - 3), int(cx + 2), int(cy + 6.4 * scale), hx("#3A2210"), 1, 160)


def _sword_sheath(p, hilt, tip, body=True):
    """斜挂剑鞘：墨褐鞘身 + 鎏金鞘口/鞘尾 + 缠绳剑柄。"""
    p.pline([hilt, tip], C_SHEATH, 4)
    p.pline([hilt, tip], C_SHEATH_L, 1)
    # 鞘尾金饰
    p.ell(tip[0], tip[1], 1.8, 1.8, C_TRIM)
    p.p(tip[0], tip[1] - 1, C_TRIM_L)
    # 鞘口与缠绳
    p.line(hilt[0], hilt[1], hilt[0] - 3, hilt[1] + 4, hx("#8C2F32"), 2)
    p.p(hilt[0] - 3, hilt[1] + 4, C_TRIM_L)
    p.line(hilt[0], hilt[1], hilt[0] + 2, hilt[1] - 3, C_TRIM, 2)


def _head_front(p, cx, cy, look=0, blink=False):
    """正面头部：发髻 + 刘海 + 脸 + 眉眼鼻口 + 发带。"""
    # 后发
    p.ell(cx, cy - 1, 9.2, 9.0, C_HAIR)
    # 发髻 + 发带
    p.ell(cx, cy - 9.5, 3.4, 3.2, C_HAIR)
    p.ell(cx - 1, cy - 10.5, 1.6, 1.4, C_HAIR_L)
    p.hline(int(cx - 3), int(cx + 3), int(cy - 7.6), C_SASH, 1)
    p.p(cx + 3, cy - 7, C_SASH_L)
    # 侧发（两鬓）
    p.ell(cx - 8.4, cy + 2.4, 1.8, 5.0, C_HAIR)
    p.ell(cx + 8.4, cy + 2.4, 1.8, 5.0, C_HAIR)
    p.vline(int(cx - 9.5), int(cy + 2), int(cy + 8), C_HAIR, 1)
    p.vline(int(cx + 9.5), int(cy + 2), int(cy + 8), C_HAIR, 1)
    # 脸
    p.ell(cx, cy + 3.0, 7.0, 7.2, C_SKIN)
    p.ell(cx, cy + 4.4, 6.4, 5.8, C_SKIN)
    # 脸部阴影（右颊与下颌）
    p.ell(cx + 4.4, cy + 6.4, 2.6, 3.6, C_SKIN_D, 150)
    p.hline(int(cx - 2), int(cx + 2), int(cy + 9.6), C_SKIN_D, 1, 140)
    # 左颊受光
    p.ell(cx - 4.2, cy + 4.0, 1.4, 2.0, C_SKIN_L, 190)
    # 发顶与刘海（遮住上额）
    p.ell(cx, cy - 2.6, 8.6, 5.4, C_HAIR)
    p.ell(cx - 1.2, cy - 4.4, 5.2, 2.2, C_HAIR_L, 170)
    # 刘海发丝
    p.line(cx - 6, cy - 1, cx - 6.6, cy + 2.4, C_HAIR, 1)
    p.line(cx - 3, cy - 1, cx - 3, cy + 1.6, C_HAIR, 1)
    p.line(cx + 3, cy - 1, cx + 3.4, cy + 1.6, C_HAIR, 1)
    p.p(cx - 7, cy - 4, C_HAIR_H, 200)
    p.p(cx - 6, cy - 5, C_HAIR_H, 160)
    # 眉
    eye_y = int(cy + 4.4)
    ex = int(look)
    p.hline(int(cx - 5) + ex, int(cx - 2) + ex, eye_y - 2, C_HAIR, 1)
    p.hline(int(cx + 2) + ex, int(cx + 5) + ex, eye_y - 2, C_HAIR, 1)
    # 眼（墨黑 + 一点月白）
    if blink:
        p.hline(int(cx - 5) + ex, int(cx - 2) + ex, eye_y + 1, C_HAIR, 1)
        p.hline(int(cx + 2) + ex, int(cx + 5) + ex, eye_y + 1, C_HAIR, 1)
    else:
        p.rect(cx - 5 + ex, eye_y, cx - 3 + ex, eye_y + 1, C_HAIR)
        p.rect(cx + 3 + ex, eye_y, cx + 5 + ex, eye_y + 1, C_HAIR)
        p.p(cx - 4 + ex, eye_y, hx("#E8E4D8"), 210)
        p.p(cx + 4 + ex, eye_y, hx("#E8E4D8"), 210)
    # 鼻影与口
    p.p(cx, cy + 7, C_SKIN_D)
    p.hline(int(cx - 1), int(cx + 1), int(cy + 8.6), hx("#6E4A39"), 1)
    # 耳
    p.p(cx - 9.6, cy + 4, C_SKIN_D)
    p.p(cx + 9.6, cy + 4, C_SKIN_D)


def _head_back(p, cx, cy):
    """背面头部：满发 + 发髻 + 发带 + 束发辫尾。"""
    p.ell(cx, cy, 9.4, 9.4, C_HAIR)
    p.ell(cx, cy - 9.6, 3.6, 3.4, C_HAIR)
    p.ell(cx - 1, cy - 10.6, 1.7, 1.5, C_HAIR_L)
    p.hline(int(cx - 3), int(cx + 3), int(cy - 7.6), C_SASH, 1)
    p.p(cx + 3, cy - 7, C_SASH_L)
    # 发丝高光
    p.pline([(cx - 5, cy - 4), (cx - 6, cy + 1), (cx - 4, cy + 5)], C_HAIR_L, 1)
    p.pline([(cx, cy - 5), (cx + 1, cy + 1), (cx - 1, cy + 6)], C_HAIR_L, 1, 180)
    p.p(cx - 3, cy - 3, C_HAIR_H, 200)
    p.p(cx - 2, cy - 4, C_HAIR_H, 160)
    # 辫尾 + 红绳
    p.pline([(cx + 5, cy + 5), (cx + 7, cy + 10), (cx + 7, cy + 16)], C_HAIR, 2)
    p.p(cx + 7, cy + 16, C_HAIR)
    p.hline(cx + 6, cx + 8, cy + 11, C_SASH, 1)
    # 耳
    p.p(cx - 9.4, cy + 3, C_SKIN_D)
    p.p(cx + 9.4, cy + 3, C_SKIN_D)


def _boot(p, cx, base_y, lift=0, flip=1):
    """靴：墨褐靴身 + 受光鞋面 + 鞋底墨线。cx 为脚踝中心。"""
    y = base_y - lift
    p.ell(cx + 1 * flip, y + 2.0, 4.8, 2.2, (0, 0, 0), 110)
    p.rect(cx - 3.2, y - 3.2, cx + 3.8, y + 1.2, C_BOOT)
    p.ell(cx + 0.6 * flip, y + 1.0, 4.6, 2.2, C_BOOT)
    p.ell(cx - 1.0 * flip, y + 0.2, 2.4, 1.2, C_BOOT_L, 190)
    p.hline(int(cx - 4), int(cx + 4), int(y + 2.6), hx("#08090A"), 1, 200)


def _robe_body_front(p, cx, top_y, bob, sway, sleeveless=False):
    """正面袍身：肩—腰—下摆 + 交领 + 褶 + 腰带 + 补丁 + 破边。"""
    ty = top_y + bob
    # 下摆（先画后片深色）
    hem = [(cx - 9, ty + 16), (cx + 9, ty + 16), (cx + 14 + sway, ty + 32), (cx - 14 - sway, ty + 32)]
    p.poly(hem, C_ROBE_D)
    # 主体
    body = [(cx - 10, ty), (cx + 10, ty), (cx + 8, ty + 16), (cx + 12 + sway, ty + 31),
            (cx + 6 + sway, ty + 31), (cx + 4, ty + 22), (cx, ty + 24), (cx - 4, ty + 22),
            (cx - 6 - sway, ty + 31), (cx - 12 - sway, ty + 31), (cx - 8, ty + 16)]
    p.poly(body, C_ROBE)
    # 右半身阴影
    p.poly([(cx + 2, ty + 1), (cx + 10, ty), (cx + 8, ty + 16), (cx + 12 + sway, ty + 31),
            (cx + 4 + sway, ty + 31), (cx + 3, ty + 18)], C_ROBE_D, 190)
    # 左肩受光
    p.poly([(cx - 10, ty + 1), (cx - 5, ty), (cx - 4, ty + 8), (cx - 9, ty + 10)], C_ROBE_L, 210)
    p.poly([(cx - 10, ty + 2), (cx - 8, ty + 1), (cx - 8, ty + 6), (cx - 10, ty + 7)], C_ROBE_H, 220)
    # 交领（内衬月白 + 金线缘）
    p.poly([(cx - 4, ty + 1), (cx, ty + 7), (cx + 4, ty + 1), (cx + 2, ty + 1), (cx, ty + 3), (cx - 2, ty + 1)], C_INNER)
    p.line(cx - 5, ty + 1, cx + 1, ty + 9, C_TRIM, 2)
    p.line(cx - 4, ty + 1, cx + 1, ty + 8, C_TRIM_L, 1)
    p.line(cx + 5, ty + 1, cx + 1, ty + 9, C_TRIM, 2)
    p.line(cx + 5, ty + 1, cx + 2, ty + 7, C_TRIM_L, 1)
    # 前襟中线与褶
    p.line(cx + 1, ty + 9, cx + 1, ty + 22, C_ROBE_D, 1)
    p.pline([(cx - 4, ty + 14), (cx - 6, ty + 22), (cx - 8 - sway, ty + 30)], C_ROBE_D, 1)
    p.pline([(cx + 5, ty + 14), (cx + 7, ty + 22), (cx + 10 + sway, ty + 30)], C_ROBE_D, 1, 190)
    p.pline([(cx + 2, ty + 15), (cx + 3, ty + 23), (cx + 4 + sway, ty + 30)], C_ROBE_L, 1, 150)
    # 下摆金缘与破边
    p.pline([(cx - 11 - sway, ty + 30), (cx + 11 + sway, ty + 30)], C_TRIM, 1)
    p.p(cx - 11 - sway, ty + 30, C_TRIM_L)
    p.p(cx + 11 + sway, ty + 30, C_TRIM_L)
    # 破口缺口
    p.p(cx - 7 - sway, ty + 31, (0, 0, 0, 0))
    p.p(cx - 8 - sway, ty + 31, (0, 0, 0, 0))
    p.p(cx + 6 + sway, ty + 31, (0, 0, 0, 0))
    # 补丁（左襟下方，土褐布 + 缝线）
    p.rect(cx - 5, ty + 18, cx - 1, ty + 22, hx("#6B4E36"))
    p.p(cx - 5, ty + 18, hx("#9A744C"))
    for yy in (ty + 18, ty + 22):
        p.p(cx - 3, yy, hx("#C9A14A"), 180)
    # 腰带（酒红）+ 金扣 + 垂结
    p.rect(cx - 9, ty + 14, cx + 9, ty + 17, C_SASH)
    p.hline(int(cx - 8), int(cx + 8), int(ty + 14), C_SASH_L, 1, 200)
    p.hline(int(cx - 9), int(cx + 9), int(ty + 17), hx("#351114"), 1)
    p.rect(cx - 2, ty + 13, cx + 2, ty + 18, C_TRIM)
    p.hline(int(cx - 2), int(cx + 2), int(ty + 13), C_TRIM_L, 1)
    p.p(cx, ty + 15, hx("#463426"))
    p.p(cx, ty + 16, hx("#F0D9A6"))
    # 垂带
    p.line(cx + 5, ty + 17, cx + 6, ty + 26, C_SASH, 2)
    p.p(cx + 6, ty + 26, C_SASH_L)
    p.line(cx + 7, ty + 17, cx + 8, ty + 23, hx("#611E22"), 1)


def _sleeve_front(p, cx, side, ty, swing=0, gourd=False):
    """宽袖（side=-1 左/屏幕左，+1 右）：袖口金缘 + 手。"""
    s = side
    x0 = cx + s * 10
    x1 = cx + s * 15
    x2 = cx + s * 16
    yb = ty + 23 + swing
    p.poly([(x0, ty + 1), (x1, ty + 3), (x2, yb), (x0 + s * 1.5, yb + 1), (x0 - s * 1, ty + 12)], C_ROBE)
    # 袖内阴影
    p.poly([(x0 + s * 2, ty + 6), (x1, ty + 7), (x2, yb), (x0 + s * 3.5, yb + 0.5)], C_ROBE_D, 200)
    # 袖口金缘
    p.line(x0 + s * 1.5, yb + 1, x2, yb, C_TRIM, 2)
    p.line(x0 + s * 1.5, yb, x2, yb - 1, C_TRIM_L, 1)
    # 袖褶
    p.pline([(x0, ty + 4), (x0 + s * 2, ty + 12), (x0 + s * 2, yb - 2)], C_ROBE_L, 1, 170)
    p.p(x1, ty + 5, C_ROBE_H, 200)
    # 手（垂在袖口下）
    hx_ = x0 + s * 1.2
    p.ell(hx_, yb + 2.5, 2.0, 2.2, C_SKIN)
    p.p(hx_ - 0.5, yb + 1.5, C_SKIN_L)
    p.p(hx_ + 1, yb + 3, C_SKIN_D)


def draw_hero_front(p, frame, bob=0, anim="walk"):
    cx = 32
    ty = 36 + bob
    # 行走相位
    if anim == "walk":
        lift_l = [0, 1, 3, 1][frame]
        lift_r = [3, 1, 0, 1][frame]
        sway = [1, 0, -1, 0][frame]
        arm_l = [1, 0, -1, 0][frame]
        arm_r = [-1, 0, 1, 0][frame]
        gourd_sway = [1, 0, -1, 0][frame]
    elif anim == "idle":
        lift_l = lift_r = 0
        sway = 0
        arm_l = arm_r = 0
        gourd_sway = [0, 1, 0, -1][frame]
    else:  # attack
        lift_l = lift_r = 0
        sway = [0, -1, -2, -1][frame]
        arm_l = [0, -2, -4, -2][frame]
        arm_r = [0, 2, 4, 2][frame]
        gourd_sway = [-1, 0, 1, 0][frame]
    # 剑鞘（身后、屏幕左腰）
    if anim != "attack":
        _sword_sheath(p, (18, ty + 20), (12 + 0, ty + 33))
    else:
        _sword_sheath(p, (16, ty + 17), (8, ty + 29))
    # 腿与靴（袍下）
    p.rect(cx - 6, ty + 28, cx - 1, ty + 37, C_BOOT)
    p.rect(cx + 1, ty + 28, cx + 6, ty + 37, C_BOOT)
    _boot(p, cx - 4, 75, lift_l, -1)
    _boot(p, cx + 4, 75, lift_r, 1)
    # 袍身
    _robe_body_front(p, cx, ty, 0, sway)
    # 酒葫芦（屏幕右腰，挂绳自腰带）
    _gourd(p, cx + 12, ty + 24, sway=gourd_sway, cord_from=(cx + 8, ty + 17), cord_to=(cx + 12, ty + 17), scale=1.0)
    # 袖子
    _sleeve_front(p, cx, -1, ty, arm_l)
    _sleeve_front(p, cx, 1, ty, arm_r)
    # 颈部
    p.rect(cx - 2, ty - 3, cx + 2, ty + 1, C_SKIN_D)
    # 头
    _head_front(p, cx, 24 + bob)


def draw_hero_back(p, frame, bob=0, anim="walk"):
    cx = 32
    ty = 36 + bob
    if anim == "walk":
        lift_l = [0, 1, 3, 1][frame]
        lift_r = [3, 1, 0, 1][frame]
        sway = [1, 0, -1, 0][frame]
        arm_l = [1, 0, -1, 0][frame]
        arm_r = [-1, 0, 1, 0][frame]
    elif anim == "idle":
        lift_l = lift_r = 0
        sway = 0
        arm_l = arm_r = 0
    else:
        lift_l = lift_r = 0
        sway = [0, -1, -2, -1][frame]
        arm_l = [0, 2, 4, 2][frame]
        arm_r = [0, -2, -4, -2][frame]
    # 剑鞘（背影：剑在左腰，屏幕右侧被身体挡住一半，露出一截）
    _sword_sheath(p, (22, ty + 19), (15, ty + 33))
    # 腿与靴
    p.rect(cx - 6, ty + 28, cx - 1, ty + 37, C_BOOT)
    p.rect(cx + 1, ty + 28, cx + 6, ty + 37, C_BOOT)
    _boot(p, cx - 4, 75, lift_r, -1)
    _boot(p, cx + 4, 75, lift_l, 1)
    # 袍身（背面）
    hem = [(cx - 9, ty + 16), (cx + 9, ty + 16), (cx + 14 + sway, ty + 32), (cx - 14 - sway, ty + 32)]
    p.poly(hem, C_ROBE_D)
    body = [(cx - 10, ty), (cx + 10, ty), (cx + 8, ty + 16), (cx + 12 + sway, ty + 31),
            (cx - 12 - sway, ty + 31), (cx - 8, ty + 16)]
    p.poly(body, C_ROBE)
    # 背光面（右侧大阴影，左侧受光边）
    p.poly([(cx + 2, ty + 1), (cx + 10, ty), (cx + 8, ty + 16), (cx + 12 + sway, ty + 31),
            (cx + 3 + sway, ty + 31), (cx + 2, ty + 16)], C_ROBE_D, 190)
    p.poly([(cx - 10, ty + 1), (cx - 5, ty), (cx - 4, ty + 8), (cx - 9, ty + 10)], C_ROBE_L, 210)
    p.poly([(cx - 10, ty + 2), (cx - 8, ty + 1), (cx - 8, ty + 6), (cx - 10, ty + 7)], C_ROBE_H, 210)
    # 后背中缝 + 衣褶
    p.line(cx, ty + 2, cx, ty + 28, C_ROBE_D, 1)
    p.pline([(cx - 4, ty + 9), (cx - 6, ty + 20), (cx - 8 - sway, ty + 30)], C_ROBE_D, 1)
    p.pline([(cx + 5, ty + 11), (cx + 7, ty + 21), (cx + 10 + sway, ty + 30)], C_ROBE_D, 1, 190)
    p.pline([(cx - 1, ty + 8), (cx - 2, ty + 20), (cx - 3 - sway, ty + 30)], C_ROBE_L, 1, 140)
    # 肩头补丁
    p.rect(cx - 7, ty + 5, cx - 4, ty + 8, hx("#6B4E36"))
    p.p(cx - 7, ty + 5, hx("#9A744C"))
    p.p(cx - 5, ty + 6, hx("#C9A14A"), 170)
    # 下摆金缘 + 破边
    p.pline([(cx - 11 - sway, ty + 30), (cx + 11 + sway, ty + 30)], C_TRIM, 1)
    p.p(cx - 11 - sway, ty + 30, C_TRIM_L)
    p.p(cx + 11 + sway, ty + 30, C_TRIM_L)
    p.p(cx - 5 - sway, ty + 31, (0, 0, 0, 0))
    p.p(cx + 8 + sway, ty + 31, (0, 0, 0, 0))
    # 腰带 + 背后结与两条垂带
    p.rect(cx - 9, ty + 14, cx + 9, ty + 17, C_SASH)
    p.hline(int(cx - 8), int(cx + 8), int(ty + 14), C_SASH_L, 1, 200)
    p.hline(int(cx - 9), int(cx + 9), int(ty + 17), hx("#351114"), 1)
    p.ell(cx, ty + 15.5, 2.6, 2.2, C_SASH)
    p.p(cx - 1, ty + 15, C_SASH_L)
    p.line(cx - 1, ty + 17, cx - 3, ty + 25 + sway, C_SASH, 2)
    p.line(cx + 1, ty + 17, cx + 3, ty + 23 - sway, C_SASH, 2)
    p.p(cx - 3, ty + 25 + sway, C_SASH_L)
    p.p(cx + 3, ty + 23 - sway, C_SASH_L)
    # 酒葫芦（背对时在屏幕左腰）
    _gourd(p, cx - 12, ty + 24, sway=-sway, cord_from=(cx - 8, ty + 17), cord_to=(cx - 12, ty + 17), scale=1.0)
    # 袖子
    _sleeve_front(p, cx, -1, ty, arm_r)
    _sleeve_front(p, cx, 1, ty, arm_l)
    # 颈与头
    p.rect(cx - 2, ty - 3, cx + 2, ty + 1, C_SKIN_D)
    _head_back(p, cx, 24 + bob)


def draw_hero_side(p, frame, bob=0, anim="walk", attack_swing=0):
    """向右站立的侧面（left 由镜像得到）。"""
    cx = 32
    ty = 36 + bob
    if anim == "walk":
        stride = [3, 0, -3, 0][frame]
        lift_f = [0, 1, 0, 2][frame]
        lift_b = [0, 2, 0, 1][frame]
        arm = [2, 0, -2, 0][frame]
        sway = [1, 0, -1, 0][frame]
    elif anim == "idle":
        stride = 0
        lift_f = lift_b = 0
        arm = 0
        sway = 0
    else:
        stride = [0, 2, 3, 1][frame]
        lift_f = lift_b = 0
        arm = [-2, -4, 2, 0][frame]
        sway = [0, -1, -2, 0][frame]
        attack_swing = frame
    # 剑鞘：背后斜出（屏幕左后方）
    _sword_sheath(p, (cx - 2, ty + 18), (cx - 14, ty + 27))
    # 远侧腿（后腿）
    _boot(p, cx - 1 - stride, 75, lift_b, 1)
    # 远侧袖（先画）
    p.poly([(cx - 2, ty + 2), (cx + 3, ty + 3), (cx + 4 + arm, ty + 17), (cx - 3 + arm, ty + 19)], C_ROBE_D)
    # 袍身
    hem = [(cx - 6, ty + 16), (cx + 6, ty + 16), (cx + 8 + sway, ty + 32), (cx - 9 - sway, ty + 32)]
    p.poly(hem, C_ROBE_D)
    body = [(cx - 7, ty), (cx + 6, ty), (cx + 6, ty + 16), (cx + 8 + sway, ty + 31),
            (cx - 9 - sway, ty + 31), (cx - 6, ty + 16)]
    p.poly(body, C_ROBE)
    # 胸前受光（面朝右，右前侧略亮）
    p.poly([(cx + 1, ty + 1), (cx + 6, ty), (cx + 6, ty + 16), (cx + 8 + sway, ty + 31),
            (cx + 2 + sway, ty + 31), (cx + 2, ty + 16)], C_ROBE_L, 190)
    p.poly([(cx - 7, ty + 1), (cx - 3, ty), (cx - 4, ty + 16), (cx - 9 - sway, ty + 31),
            (cx - 9 - sway, ty + 24), (cx - 6, ty + 14)], C_ROBE_D, 170)
    # 交领
    p.pline([(cx + 1, ty + 1), (cx + 3, ty + 6), (cx + 4, ty + 10)], C_TRIM, 2)
    p.pline([(cx + 1, ty + 1), (cx + 3, ty + 6)], C_INNER, 1)
    # 中缝褶
    p.pline([(cx - 2, ty + 10), (cx - 3, ty + 20), (cx - 5 - sway, ty + 30)], C_ROBE_D, 1)
    p.pline([(cx + 3, ty + 13), (cx + 4, ty + 22), (cx + 6 + sway, ty + 30)], C_ROBE_D, 1, 170)
    # 下摆金缘 + 破边
    p.pline([(cx - 8 - sway, ty + 30), (cx + 7 + sway, ty + 30)], C_TRIM, 1)
    p.p(cx + 7 + sway, ty + 30, C_TRIM_L)
    p.p(cx - 8 - sway, ty + 31, (0, 0, 0, 0))
    p.p(cx + 3 + sway, ty + 31, (0, 0, 0, 0))
    # 腰带
    p.rect(cx - 7, ty + 14, cx + 7, ty + 17, C_SASH)
    p.hline(int(cx - 6), int(cx + 6), int(ty + 14), C_SASH_L, 1, 200)
    p.hline(int(cx - 7), int(cx + 7), int(ty + 17), hx("#351114"), 1)
    p.rect(cx + 3, ty + 13, cx + 6, ty + 18, C_TRIM)
    p.p(cx + 4, ty + 13, C_TRIM_L)
    p.p(cx + 4, ty + 15, hx("#463426"))
    p.line(cx - 2, ty + 17, cx - 4, ty + 24 - sway, C_SASH, 2)
    p.p(cx - 4, ty + 24 - sway, C_SASH_L)
    # 酒葫芦（近侧腰后，略靠后）
    _gourd(p, cx - 9, ty + 24, sway=-sway, cord_from=(cx - 6, ty + 17), cord_to=(cx - 9, ty + 17), scale=1.0)
    # 近侧腿（前腿）
    _boot(p, cx + 2 + stride, 75, lift_f, 1)
    # 近侧宽袖
    if anim == "attack" and attack_swing in (1, 2):
        # 挥砍：袖/手臂前伸
        sx = cx + 8 + (2 if attack_swing == 2 else 0)
        sy = ty + 8 + (3 if attack_swing == 1 else -2)
        p.poly([(cx - 1, ty + 2), (cx + 4, ty + 2), (sx + 2, sy + 2), (sx - 2, sy + 6), (cx - 2, ty + 12)], C_ROBE)
        p.ell(sx + 2, sy + 2, 2.2, 2.2, C_SKIN)
        p.p(sx + 2, sy + 1, C_SKIN_L)
        p.line(sx - 2, sy + 6, sx + 2, sy + 2, C_TRIM, 2)
    else:
        p.poly([(cx - 3, ty + 2), (cx + 2, ty + 3), (cx + 3 + arm, ty + 18), (cx - 4 + arm, ty + 20)], C_ROBE)
        p.poly([(cx - 1, ty + 7), (cx + 1, ty + 8), (cx + 1 + arm, ty + 18), (cx - 2 + arm, ty + 19)], C_ROBE_D, 190)
        p.line(cx - 4 + arm, ty + 20, cx + 3 + arm, ty + 18, C_TRIM, 2)
        p.line(cx - 4 + arm, ty + 19, cx + 3 + arm, ty + 17, C_TRIM_L, 1)
        p.pline([(cx - 2, ty + 4), (cx - 2 + arm, ty + 12), (cx - 3 + arm, ty + 19)], C_ROBE_L, 1, 170)
        p.ell(cx - 1 + arm, ty + 21.5, 2.0, 2.2, C_SKIN)
        p.p(cx - 1 + arm, ty + 20.5, C_SKIN_L)
    # 颈
    p.rect(cx - 1, ty - 3, cx + 3, ty + 1, C_SKIN_D)
    # 侧面头部（朝右）
    hcx, hcy = cx + 1, 24 + bob
    p.ell(hcx - 1.5, hcy - 1.0, 8.6, 9.0, C_HAIR)
    # 发髻 + 发带 + 辫尾
    p.ell(hcx - 2.5, hcy - 9.5, 3.4, 3.2, C_HAIR)
    p.ell(hcx - 3.5, hcy - 10.5, 1.5, 1.4, C_HAIR_L)
    p.hline(int(hcx - 5), int(hcx + 1), int(hcy - 7.6), C_SASH, 1)
    p.pline([(hcx - 6, hcy + 4), (hcx - 9, hcy + 10), (hcx - 8, hcy + 16)], C_HAIR, 2)
    p.hline(int(hcx - 9), int(hcx - 7), int(hcy + 11), C_SASH, 1)
    # 脸（朝右露出面部轮廓）
    p.ell(hcx + 3.0, hcy + 3.0, 5.6, 6.4, C_SKIN)
    # 下颌阴影（极淡，避免读成胡须）
    p.ell(hcx + 4.4, hcy + 8.0, 2.2, 1.6, C_SKIN_D, 70)
    # 鼻子轮廓
    p.poly([(hcx + 8.0, hcy + 3.4), (hcx + 9.6, hcy + 5.2), (hcx + 8.0, hcy + 5.8)], C_SKIN)
    p.p(hcx + 9, hcy + 5, C_SKIN_D)
    # 脸颊受光
    p.ell(hcx + 4.0, hcy + 2.6, 1.4, 1.8, C_SKIN_L, 190)
    # 头发覆盖上半与后脑
    p.ell(hcx - 0.8, hcy - 2.6, 7.4, 5.6, C_HAIR)
    p.ell(hcx + 0.4, hcy - 4.4, 4.0, 2.2, C_HAIR_L, 170)
    # 鬓角
    p.vline(int(hcx + 0.2), int(hcy + 0.5), int(hcy + 6.5), C_HAIR, 2)
    p.pline([(hcx - 2, hcy - 3), (hcx - 4, hcy + 2), (hcx - 5, hcy + 6)], C_HAIR_L, 1, 170)
    # 眉眼
    p.hline(int(hcx + 5), int(hcx + 8), int(hcy + 1.6), C_HAIR, 1)
    p.rect(hcx + 5.4, hcy + 2.8, hcx + 6.8, hcy + 4.4, C_HAIR)
    p.p(hcx + 5.6, hcy + 3, hx("#E8E4D8"), 210)
    # 口
    p.hline(int(hcx + 6), int(hcx + 8), int(hcy + 7.6), hx("#6E4A39"), 1)
    # 耳（后侧）
    p.p(hcx - 1.6, hcy + 3.4, C_SKIN_D)
    p.p(hcx - 1.6, hcy + 4.4, C_SKIN_D)


def make_sheet(direction, anim):
    sheet = Image.new("RGBA", (W * 4, H), (0, 0, 0, 0))
    for f in range(4):
        p = Pix(W, H)
        if anim == "walk":
            bob = [0, -1, 0, -1][f] if direction in ("down", "up") else [-1, 0, 0, -1][f]
        elif anim == "idle":
            bob = [0, 0, 1, 1][f]
        else:  # attack
            bob = [0, -1, 1, 0][f]
        if direction == "down":
            draw_hero_front(p, f, bob, anim)
        elif direction == "up":
            draw_hero_back(p, f, bob, anim)
        elif direction == "right":
            draw_hero_side(p, f, bob, anim)
        else:
            tmp = Pix(W, H)
            draw_hero_side(tmp, f, bob, anim)
            p.im = tmp.im.transpose(Image.FLIP_LEFT_RIGHT)
            p.d = ImageDraw.Draw(p.im)
        p.outline(INK)
        # 待机/攻击时脚下极淡接地影（行走精灵不含影，避免与运行时影子叠加）
        sheet.paste(p.image(), (f * W, 0))
    return sheet


from PIL import Image, ImageDraw  # noqa: E402  (供镜像时使用)


def main():
    for d in ("down", "up", "left", "right"):
        save(make_sheet(d, "walk"), "chars/hero_%s.png" % d)
        save(make_sheet(d, "idle"), "chars/hero_%s_idle.png" % d)
        save(make_sheet(d, "attack"), "chars/hero_%s_attack.png" % d)
    print("hero done")


if __name__ == "__main__":
    main()
