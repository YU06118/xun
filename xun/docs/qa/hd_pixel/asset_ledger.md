# HD 像素美术资产登记（P1）

来源：本工程程序化像素生成（`tools/art/` 下各生成脚本，Python stdlib zlib/struct 写 PNG，固定种子可重复生成）。
作者：本项目。协议：项目自有。是否改动：否（新增）。使用章节：第一章 area_01。
备注：P1 占位，均为真正落在像素网格上的像素画，非旧图滤镜/马赛克/抗锯齿。

| 文件 | 来源 | 作者 | 协议 | 是否改动 | 使用章节 | 备注 |
| --- | --- | --- | --- | --- | --- | --- |
| assets/art/hd_pixel/tiles/battle/ground.png | 本工程程序化像素生成 | 本项目 | 项目自有 | 否 | 第一章 | 32×32 石板地块 ×4（石面/青苔/湿板/裂纹），P1 占位 |
| assets/art/hd_pixel/props/battle/shrine.png | 本工程程序化像素生成 | 本项目 | 项目自有 | 否 | 第一章 | 陈氏宗祠立面 128×64，P1 占位 |
| assets/art/hd_pixel/props/battle/props.png | 本工程程序化像素生成 | 本项目 | 项目自有 | 否 | 第一章 | 32×32 小道具 ×16（灯笼/酒坛/水洼/石碑/枯树/篮筐/碎坛/踏石/落叶/草簇/井沿/木箱/绳圈/布幡/石面/灯碗），P1 占位 |
| assets/art/hd_pixel/vfx/slash.png | 本工程程序化像素生成 | 本项目 | 项目自有 | 否 | 第一章 | 普攻挥砍 96×96 ×4 帧，三档方向共用、按朝向翻转，P1 占位 |
| assets/art/hd_pixel/vfx/hit_spark.png | 本工程程序化像素生成 | 本项目 | 项目自有 | 否 | 第一章 | 命中火星 48×48 ×4 帧（月白 + 酒红），P1 占位 |
| assets/art/hd_pixel/vfx/perfect_block.png | 本工程程序化像素生成 | 本项目 | 项目自有 | 否 | 第一章 | 完美格挡 64×64 ×3 帧（鎏金 + 月白），已出图集未接入，P1 占位 |
| assets/art/hd_pixel/vfx/guard_break.png | 本工程程序化像素生成 | 本项目 | 项目自有 | 否 | 第一章 | 格挡破防 64×96 ×5 帧（盾片碎裂下落），已出图集未接入，P1 占位 |
| assets/art/hd_pixel/vfx/dodge_afterimage.png | 本工程程序化像素生成 | 本项目 | 项目自有 | 否 | 第一章 | 翻滚残影 64×96 ×3 帧（逐级降透明、不模糊），已出图集未接入，P1 占位 |
| assets/art/hd_pixel/vfx/skill_windup.png | 本工程程序化像素生成 | 本项目 | 项目自有 | 否 | 第一章 | 技能起手 96×96 ×4 帧，已出图集未接入，P1 占位 |
| assets/art/hd_pixel/vfx/wine_jar_break.png | 本工程程序化像素生成 | 本项目 | 项目自有 | 否 | 第一章 | 酒坛碎裂 64×64 ×6 帧，已出图集未接入，P1 占位 |
| assets/art/hd_pixel/vfx/rain.png | 本工程程序化像素生成 | 本项目 | 项目自有 | 否 | 第一章 | 雨 16×16 ×2 帧（32×32 衬底），已出图集未接入，P1 占位 |
| assets/art/hd_pixel/vfx/fog.png | 本工程程序化像素生成 | 本项目 | 项目自有 | 否 | 第一章 | 雾 32×32 ×3 帧，已出图集未接入，P1 占位 |
| assets/art/hd_pixel/vfx/leaf.png | 本工程程序化像素生成 | 本项目 | 项目自有 | 否 | 第一章 | 落叶 16×16 ×4 帧（32×32 衬底），已接入战斗场落叶动态层，P1 占位 |
| `assets/art/hd_pixel/chars/hero/hero_down.png` | 本工程程序化像素生成（`tools/art/gen_hero_hd_pixel.py`） | 本项目 | 项目自有 | 否 | 第一章 | P1 占位：程序化像素画；正面动作帧为简化实现，待美术复核 |
| `assets/art/hd_pixel/chars/hero/hero_up.png` | 本工程程序化像素生成（`tools/art/gen_hero_hd_pixel.py`） | 本项目 | 项目自有 | 否 | 第一章 | P1 占位：程序化像素画；背面动作帧为简化实现，待美术复核 |
| `assets/art/hd_pixel/chars/hero/hero_left.png` | 本工程程序化像素生成（`tools/art/gen_hero_hd_pixel.py`） | 本项目 | 项目自有 | 否 | 第一章 | P1 占位：程序化像素画；侧面动作帧为简化实现；right 向由本图集水平翻转，待美术复核 |
| `assets/art/hd_pixel/enemies/m1_1_scarecrow.png` | 本工程程序化像素生成（`tools/art/gen_hd_enemies.py`） | 本项目 | 项目自有 | 否 | 第一章 | P1 占位：程序化像素画；田埂假人（斗笠/麻布头/稻草裙/红纸符），动作帧为简化实现，待美术复核 |
| `assets/art/hd_pixel/enemies/m1_2_lotus.png` | 本工程程序化像素生成（`tools/art/gen_hd_enemies.py`） | 本项目 | 项目自有 | 否 | 第一章 | P1 占位：程序化像素画；糟池藕鬼（藕节臂/莲蓬头/泥浆裙），动作帧为简化实现，待美术复核 |
| `assets/art/hd_pixel/enemies/m1_3_skinchanger.png` | 本工程程序化像素生成（`tools/art/gen_hd_enemies.py`） | 本项目 | 项目自有 | 否 | 第一章 | P1 占位：程序化像素画；借皮客（披皮/缝线/手持面具/紫黑破袍），动作帧为简化实现，待美术复核 |
| `assets/art/hd_pixel/bosses/b1_qianmian_jiaren.png` | 本工程程序化像素生成（`tools/art/gen_hd_enemies.py`） | 本项目 | 项目自有 | 否 | 第一章 | P1 占位：程序化像素画；b1 千面假人（大面具叠面/六臂/红袍），三阶段复用帧、阶段气场与裂纹由绘制侧叠加，待美术复核 |
| assets/art/hd_pixel/ui/hud_panel.png | 本工程程序化像素生成（tools/art/gen_hud_ui.py） | 本项目 | 项目自有 | 否 | 核心 HUD | P1 占位，面板九宫格 |
| assets/art/hd_pixel/ui/hud_slot.png | 本工程程序化像素生成（tools/art/gen_hud_ui.py） | 本项目 | 项目自有 | 否 | 核心 HUD | P1 占位，槽位九宫格 |
| assets/art/hd_pixel/ui/hud_slot_selected.png | 本工程程序化像素生成（tools/art/gen_hud_ui.py） | 本项目 | 项目自有 | 否 | 核心 HUD | P1 占位，槽位选中态 |
| assets/art/hd_pixel/ui/hud_bar_frame.png | 本工程程序化像素生成（tools/art/gen_hud_ui.py） | 本项目 | 项目自有 | 否 | 核心 HUD | P1 占位，状态条框 |
| assets/art/hd_pixel/ui/hud_bar_fill.png | 本工程程序化像素生成（tools/art/gen_hud_ui.py） | 本项目 | 项目自有 | 否 | 核心 HUD | P1 占位，状态条填充平铺 |
| assets/art/hd_pixel/ui/hud_icon_hp.png | 本工程程序化像素生成（tools/art/gen_hud_ui.py） | 本项目 | 项目自有 | 否 | 核心 HUD | P1 占位，气血图标 |
| assets/art/hd_pixel/ui/hud_icon_mp.png | 本工程程序化像素生成（tools/art/gen_hud_ui.py） | 本项目 | 项目自有 | 否 | 核心 HUD | P1 占位，灵力图标 |
| assets/art/hd_pixel/ui/hud_icon_stamina.png | 本工程程序化像素生成（tools/art/gen_hud_ui.py） | 本项目 | 项目自有 | 否 | 核心 HUD | P1 占位，体力图标 |
| assets/art/hd_pixel/ui/hud_icon_block.png | 本工程程序化像素生成（tools/art/gen_hud_ui.py） | 本项目 | 项目自有 | 否 | 核心 HUD | P1 占位，格挡图标 |
| assets/art/hd_pixel/ui/hud_icon_intox.png | 本工程程序化像素生成（tools/art/gen_hud_ui.py） | 本项目 | 项目自有 | 否 | 核心 HUD | P1 占位，醉意图标 |
| assets/art/hd_pixel/ui/hud_icon_skill.png | 本工程程序化像素生成（tools/art/gen_hud_ui.py） | 本项目 | 项目自有 | 否 | 核心 HUD | P1 占位，技能图标 |
| assets/art/hd_pixel/ui/hud_icon_slot.png | 本工程程序化像素生成（tools/art/gen_hud_ui.py） | 本项目 | 项目自有 | 否 | 核心 HUD | P1 占位，快捷槽图标 |
| assets/art/hd_pixel/ui/hud_icon_wine.png | 本工程程序化像素生成（tools/art/gen_hud_ui.py） | 本项目 | 项目自有 | 否 | 核心 HUD | P1 占位，酒坛图标 |
| assets/art/hd_pixel/tiles/world_tiles.png | 本工程程序化像素生成（tools/art/gen_world_pixel.py，纯标准库 zlib/struct 写 PNG） | 本项目 | 项目自有 | 否 | 第一章 荒废古村（area_01） | P1 占位；32×32 地块：泥土/草/苔/泥/石/田土/田埂/水洼 |
| assets/art/hd_pixel/props/world_props.png | 本工程程序化像素生成（tools/art/gen_world_pixel.py） | 本项目 | 项目自有 | 否 | 第一章 荒废古村（area_01） | P1 占位；小道具：酒坛/竹篮/水缸/石磨/柴垛/树桩/石墩/石碑/篱笆/草垛/晾衣绳/酿酒台 |
| assets/art/hd_pixel/props/world_buildings.png | 本工程程序化像素生成（tools/art/gen_world_pixel.py） | 本项目 | 项目自有 | 否 | 第一章 荒废古村（area_01） | P1 占位；祠堂/四栋旧屋/土地庙/老井/老槐树为整张像素图，非 32 图块拼接 |
