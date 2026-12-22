# -*- coding: utf-8 -*-
"""《醺》P1 核心 HUD 高清像素 UI 图集生成（方案 B，960×540 美术基准 ×2）。

产出目录：assets/art/hd_pixel/ui/（前缀 hud_）
  ① 面板像素九宫格：墨黑底 + 鎏金像素边 + 酒红角饰（96×96，九宫格边距 32）
  ② 槽位像素九宫格：普通 / 选中态（64×64，边距 16）
  ③ 状态条像素条框（64×32，边距 8）与填充平铺条（32×32，月白底便于着色）
  ④ 32×32 像素图标：气血 / 灵力 / 体力 / 格挡 / 醉意 / 技能 / 快捷槽 / 酒坛

同时登记动画清单 data/art/pixel_animations.json（仅新增 hud.* 键），
片段副本 docs/qa/hd_pixel/fragments/animations_hud.json。

运行：python tools/art/gen_hud_ui.py
无第三方依赖，重复运行结果一致。
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)

from pixel_png import (  # noqa: E402
    Pix, save_png,
    INK, INK_DEEP, INK_SOFT, PANEL_BASE, PANEL_BASE_DARK,
    TEAL, TEAL_DEEP, TEAL_HI, MOON, WINE, WINE_DEEP, WINE_BRIGHT,
    GOLD, GOLD_BRIGHT, GOLD_DIM, MIST, BAMBOO, BAMBOO_HI, MINT, OUTLINE,
)

UI_DIR = os.path.join(ROOT, "assets", "art", "hd_pixel", "ui")
DATA_DIR = os.path.join(ROOT, "data", "art")
FRAG_DIR = os.path.join(ROOT, "docs", "qa", "hd_pixel", "fragments")

# 动画 id → 资源描述（帧尺寸 / 图集相对路径）
ENTRIES = {}


def _register(anim_id: str, atlas: str, frame_w: int, frame_h: int, note: str = "") -> None:
    ENTRIES[anim_id] = {
        "atlas": "res://assets/art/hd_pixel/ui/" + atlas,
        "frame_size": [frame_w, frame_h],
        "frames": [[0, 0, frame_w, frame_h]],
        "fps": 0,
        "loop": False,
        "anchor": [0, 0],
        "flip": "none",
        "note": note,
    }


# ---------------------------------------------------------------- 九宫格

def panel_png(path: str) -> None:
    """96×96 面板九宫格，边距 32。墨黑底 + 鎏金像素边 + 酒红角饰。"""
    p = Pix(96, 96)
    # 底：墨黑
    p.rect(0, 0, 95, 95, INK)
    # 可拉伸中心区：稀疏暗点（4px 网格），保持平静不花
    for y in range(32, 64, 4):
        for x in range(32, 64, 4):
            p.set(x, y, PANEL_BASE_DARK)
    # 四角与边带底色微差
    p.rect(0, 0, 31, 31, PANEL_BASE)
    p.rect(64, 0, 95, 31, PANEL_BASE)
    p.rect(0, 64, 31, 95, PANEL_BASE)
    p.rect(64, 64, 95, 95, PANEL_BASE)
    # 外轮廓 1px 深色
    p.hline(0, 95, 0, OUTLINE)
    p.hline(0, 95, 95, OUTLINE)
    p.vline(0, 0, 95, OUTLINE)
    p.vline(95, 0, 95, OUTLINE)
    # 鎏金像素框（上/左亮金，下/右暗金）
    p.hline(1, 94, 1, GOLD)
    p.vline(1, 1, 94, GOLD)
    p.hline(1, 94, 94, GOLD_DIM)
    p.vline(94, 1, 94, GOLD_DIM)
    # 内圈暗金线（距离 3）
    p.hline(3, 92, 3, GOLD_DIM)
    p.hline(3, 92, 92, GOLD_DIM)
    p.vline(3, 3, 92, GOLD_DIM)
    p.vline(92, 3, 92, GOLD_DIM)
    # 酒红角饰 2×2（亮红压角内）
    for cx, cy in ((3, 3), (91, 3), (3, 91), (91, 91)):
        p.rect(cx, cy, cx + 1, cy + 1, WINE)
        p.set(cx, cy, WINE_BRIGHT)
    p.save(path)


def slot_png(path: str, selected: bool) -> None:
    """64×64 槽位九宫格，边距 16。普通墨底暗槽；选中亮金框。"""
    p = Pix(64, 64)
    frame = GOLD_BRIGHT if selected else GOLD_DIM
    inner = INK_SOFT if selected else INK_DEEP
    p.rect(0, 0, 63, 63, INK)
    p.rect(4, 4, 59, 59, inner)
    # 外轮廓
    p.hline(0, 63, 0, OUTLINE)
    p.hline(0, 63, 63, OUTLINE)
    p.vline(0, 0, 63, OUTLINE)
    p.vline(63, 0, 63, OUTLINE)
    # 槽位框
    p.hline(1, 62, 1, frame)
    p.vline(1, 1, 62, frame)
    p.hline(1, 62, 62, GOLD_DIM)
    p.vline(62, 1, 62, GOLD_DIM)
    # 角点金钉 2×2
    for cx, cy in ((3, 3), (59, 3), (3, 59), (59, 59)):
        p.rect(cx, cy, cx + 1, cy + 1, frame)
    p.save(path)


def bar_frame_png(path: str) -> None:
    """64×32 状态条框，边距 8。凹槽底 + 细金边。"""
    p = Pix(64, 32)
    p.rect(0, 0, 63, 31, INK)
    p.rect(2, 2, 61, 29, INK_DEEP)
    # 顶部内亮线
    p.hline(2, 61, 2, INK_SOFT)
    # 外轮廓 + 金边
    p.hline(0, 63, 0, OUTLINE)
    p.hline(0, 63, 31, OUTLINE)
    p.vline(0, 0, 31, OUTLINE)
    p.vline(63, 0, 31, OUTLINE)
    p.hline(1, 62, 1, GOLD_DIM)
    p.hline(1, 62, 30, GOLD_DIM)
    p.vline(1, 1, 30, GOLD_DIM)
    p.vline(62, 1, 30, GOLD_DIM)
    p.save(path)


def bar_fill_png(path: str) -> None:
    """32×32 填充平铺条：月白四阶明暗（运行时按语义色 modulate 着色）。"""
    p = Pix(32, 32)
    bands = [MOON, (0xC9, 0xC4, 0xB6, 255), (0xA8, 0xA2, 0x94, 255), (0x7E, 0x7A, 0x6E, 255)]
    for i, c in enumerate(bands):
        p.rect(0, i * 8, 31, i * 8 + 7, c)
    # 左右边缘压暗，平铺不抢眼
    p.vline(0, 0, 31, (0x6E, 0x6A, 0x5E, 255))
    p.vline(31, 0, 31, (0x6E, 0x6A, 0x5E, 255))
    p.save(path)


# ---------------------------------------------------------------- 图标

def _drop_icon(path: str, main: tuple, hi: tuple, dark: tuple) -> None:
    """水滴形图标（气血 / 灵力共用）。"""
    p = Pix(32, 32)
    p.ellipse(16, 13, 7, 7, main)
    p.polygon([(10, 15), (22, 15), (16, 28)], main)
    # 暗部下半
    p.polygon([(12, 18), (20, 18), (16, 28)], dark)
    # 高光
    p.ellipse(13, 10, 2, 2, hi)
    p.set(15, 8, hi)
    p.outline()
    p.save(path)


def _leaf_icon(path: str) -> None:
    """体力：斜叶 + 中脉。"""
    p = Pix(32, 32)
    p.polygon([(16, 4), (26, 16), (16, 28), (6, 16)], BAMBOO)
    p.polygon([(16, 4), (16, 28), (6, 16)], BAMBOO_HI)
    p.vline(16, 6, 26, MINT)
    p.outline()
    p.save(path)


def _shield_icon(path: str) -> None:
    """格挡：盾形。"""
    p = Pix(32, 32)
    p.polygon([(8, 6), (24, 6), (24, 14), (16, 26), (8, 14)], GOLD)
    p.polygon([(11, 9), (21, 9), (21, 14), (16, 21), (11, 14)], TEAL)
    p.outline()
    p.save(path)


def _gourd_icon(path: str) -> None:
    """醉意：酒葫芦。"""
    p = Pix(32, 32)
    p.ellipse(16, 20, 8, 8, WINE)
    p.ellipse(16, 11, 5, 5, WINE)
    p.rect(14, 7, 18, 11, WINE)
    # 腰绳金带
    p.hline(11, 21, 13, GOLD_DIM)
    # 高光
    p.ellipse(13, 17, 2, 2, WINE_BRIGHT)
    p.outline()
    p.save(path)


def _sword_icon(path: str) -> None:
    """技能：符剑。"""
    p = Pix(32, 32)
    # 剑身
    p.rect(15, 4, 17, 19, MOON)
    p.polygon([(15, 4), (17, 4), (16, 2)], MOON)
    # 护手 + 柄
    p.rect(12, 20, 20, 22, GOLD)
    p.rect(15, 23, 17, 27, GOLD_DIM)
    p.outline()
    p.save(path)


def _ring_icon(path: str) -> None:
    """快捷槽：空槽圆环。"""
    p = Pix(32, 32)
    p.ellipse(16, 16, 9, 9, GOLD_DIM)
    p.ellipse(16, 16, 6, 6, INK_DEEP)
    p.set(16, 16, MIST)
    p.outline()
    p.save(path)


def _jar_icon(path: str) -> None:
    """酒坛。"""
    p = Pix(32, 32)
    p.ellipse(16, 19, 8, 9, GOLD_DIM)
    p.rect(13, 7, 19, 12, GOLD_DIM)
    p.rect(12, 5, 20, 7, WINE_DEEP)
    # 酒标带
    p.hline(9, 23, 19, WINE)
    p.ellipse(13, 16, 2, 2, GOLD)
    p.outline()
    p.save(path)


# ---------------------------------------------------------------- 主流程

def main() -> None:
    os.makedirs(UI_DIR, exist_ok=True)
    os.makedirs(DATA_DIR, exist_ok=True)
    os.makedirs(FRAG_DIR, exist_ok=True)

    def out(name: str) -> str:
        return os.path.join(UI_DIR, name)

    panel_png(out("hud_panel.png"))
    slot_png(out("hud_slot.png"), False)
    slot_png(out("hud_slot_selected.png"), True)
    bar_frame_png(out("hud_bar_frame.png"))
    bar_fill_png(out("hud_bar_fill.png"))

    _drop_icon(out("hud_icon_hp.png"), WINE, WINE_BRIGHT, WINE_DEEP)
    _drop_icon(out("hud_icon_mp.png"), TEAL, TEAL_HI, TEAL_DEEP)
    _leaf_icon(out("hud_icon_stamina.png"))
    _shield_icon(out("hud_icon_block.png"))
    _gourd_icon(out("hud_icon_intox.png"))
    _sword_icon(out("hud_icon_skill.png"))
    _ring_icon(out("hud_icon_slot.png"))
    _jar_icon(out("hud_icon_wine.png"))

    # 登记动画清单
    _register("hud.panel", "hud_panel.png", 96, 96, "核心 HUD 面板九宫格（P1 占位）")
    _register("hud.slot", "hud_slot.png", 64, 64, "技能/快捷槽位九宫格（P1 占位）")
    _register("hud.slot_selected", "hud_slot_selected.png", 64, 64, "槽位选中态（P1 占位）")
    _register("hud.bar_frame", "hud_bar_frame.png", 64, 32, "状态条框（P1 占位）")
    _register("hud.bar_fill", "hud_bar_fill.png", 32, 32, "状态条填充平铺（P1 占位）")
    icon_ids = ["hp", "mp", "stamina", "block", "intox", "skill", "slot", "wine"]
    for iid in icon_ids:
        _register("hud.icon_" + iid, "hud_icon_%s.png" % iid, 32, 32, "HUD 像素图标（P1 占位）")

    anim_path = os.path.join(DATA_DIR, "pixel_animations.json")
    registry = {
        "version": 1,
        "grid": 32,
        "art_base": [960, 540],
        "zoom": 2.0,
        "animations": ENTRIES,
    }
    with open(anim_path, "w", encoding="utf-8") as f:
        json.dump(registry, f, ensure_ascii=False, indent=2)

    frag_path = os.path.join(FRAG_DIR, "animations_hud.json")
    with open(frag_path, "w", encoding="utf-8") as f:
        json.dump({"animations": ENTRIES}, f, ensure_ascii=False, indent=2)

    print("generated %d HUD ui assets + %d animation entries" % (
        len(os.listdir(UI_DIR)), len(ENTRIES)))


if __name__ == "__main__":
    main()
