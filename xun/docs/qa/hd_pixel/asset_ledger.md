# HD 像素美术资产登记（P1）

来源分两类：
- **P1 成图**：第一批绘制稿《醺·高清像素美术绘制稿（第一批·P1 第一章）》2.1–2.21（哲提供 docx，内嵌 1800×1013 JPEG）。由加工脚本（agent 工作区 `p1_art_work/build_p1_art.py`）去背、按格位裁剪、缩放并量化颜生成 32 倍数 RGBA 图集/贴图；未改动原始 docx。绘制稿只有单姿或少量关键姿势，多帧动作由位移、轻微挤压、水平镜像、红 tint 派生。
- **P1 占位**：本工程程序化像素生成（`tools/art/` 下各生成脚本），尚未被成图替换的文件仍保留。

作者：本项目。协议：项目自有。使用章节：第一章 area_01 / 核心 HUD / 菜单加载。

| 文件 | 来源 | 作者 | 协议 | 是否改动 | 使用章节 | 备注 |
| --- | --- | --- | --- | --- | --- | --- |
| assets/art/hd_pixel/tiles/battle/ground.png | 本工程程序化像素生成 | 本项目 | 项目自有 | 否 | 第一章 | P1 占位；32×32 石板地块 ×4，整图战斗场背景接入后仅作回退 |
| assets/art/hd_pixel/props/battle/shrine.png | 本工程程序化像素生成 | 本项目 | 项目自有 | 否 | 第一章 | P1 占位；陈氏宗祠立面 128×64，仅作回退 |
| assets/art/hd_pixel/props/battle/props.png | 本工程程序化像素生成 | 本项目 | 项目自有 | 否 | 第一章 | P1 占位；32×32 小道具 ×16，仅作回退 |
| assets/art/hd_pixel/battle/battle_area01_bg.png | 绘制稿 2.10 成图 | 本项目 | 项目自有 | 是（去背/贴顶缩放至 1600×900，底部延展 28px 到 928） | 第一章 | 1600×928；area_01 战斗场整图背景，已接入 `HdPixelBattleScene.draw_static`，缺失时回退旧程序化分支 |
| assets/art/hd_pixel/vfx/slash.png | 绘制稿 2.11 成图 | 本项目 | 项目自有 | 是（逐格去底切帧） | 第一章 | 普攻挥砍 96×96 ×5 帧，已接入 |
| assets/art/hd_pixel/vfx/hit_spark.png | 绘制稿 2.12 成图 | 本项目 | 项目自有 | 是 | 第一章 | 命中火星 48×48 ×4 帧，已接入 |
| assets/art/hd_pixel/vfx/perfect_block.png | 绘制稿 2.13 成图 | 本项目 | 项目自有 | 是 | 第一章 | 完美格挡 64×64 ×3 帧；完美格挡判定窗口尚未实装，暂无触发点 |
| assets/art/hd_pixel/vfx/guard_break.png | 绘制稿 2.14 成图 | 本项目 | 项目自有 | 是 | 第一章 | 格挡破防 64×96 ×5 帧，已接入（玩家破防前 0.6s） |
| assets/art/hd_pixel/vfx/dodge_afterimage.png | 绘制稿 2.15 成图 | 本项目 | 项目自有 | 是 | 第一章 | 翻滚残影 64×96 ×3 帧，已接入 |
| assets/art/hd_pixel/vfx/skill_windup.png | 绘制稿 2.16 成图 | 本项目 | 项目自有 | 是 | 第一章 | 技能起手 96×96 ×4 帧，未接触发点 |
| assets/art/hd_pixel/vfx/wine_jar_break.png | 绘制稿 2.17 成图 | 本项目 | 项目自有 | 是 | 第一章 | 酒坛碎裂 64×64 ×6 帧，未接触发点 |
| assets/art/hd_pixel/vfx/landing_dust.png | 绘制稿 2.18 成图 | 本项目 | 项目自有 | 是 | 第一章 | 跳跃落地尘土 48×48 ×4 帧，已接入（`player.gd` 落地 0.36s） |
| assets/art/hd_pixel/vfx/rain.png | 绘制稿 2.19 成图（上排） | 本项目 | 项目自有 | 是 | 第一章 | 雨 16×16 ×2 帧（32×32 衬底），未接触发点 |
| assets/art/hd_pixel/vfx/fog.png | 绘制稿 2.19 成图（中排） | 本项目 | 项目自有 | 是 | 第一章 | 雾 32×32 ×3 帧，未接触发点 |
| assets/art/hd_pixel/vfx/leaf.png | 绘制稿 2.19 成图（下排） | 本项目 | 项目自有 | 是 | 第一章 | 落叶 16×16 ×4 帧，已接入战斗场落叶动态层 |
| assets/art/hd_pixel/chars/hero/hero_down.png | 绘制稿 2.1 成图 | 本项目 | 项目自有 | 是（去背/缩放到 64×88 格位/派生帧） | 第一章 | 256×768，4 列×8 行；正面 idle/walk/run/jump/dodge/block/hit/attack 等 31 帧 |
| assets/art/hd_pixel/chars/hero/hero_left.png | 绘制稿 2.1 成图 | 本项目 | 项目自有 | 是 | 第一章 | 256×768；左侧动作，right 向水平翻转 |
| assets/art/hd_pixel/chars/hero/hero_up.png | 绘制稿 2.1 成图 | 本项目 | 项目自有 | 是 | 第一章 | 256×768；背面动作，block/attack 为背面站姿前倾派生 |
| assets/art/hd_pixel/enemies/m1_1_scarecrow.png | 绘制稿 2.4 成图（田埂假人） | 本项目 | 项目自有 | 是（去背/派生帧） | 第一章 | 256×288，4 列×3 行，帧 64×96；idle4/walk4/attack2/hit1（第 12 格空） |
| assets/art/hd_pixel/enemies/m1_2_lotus.png | 绘制稿 2.4 成图（糟池藕鬼） | 本项目 | 项目自有 | 是 | 第一章 | 256×288，帧 64×96，帧序同 m1_1 |
| assets/art/hd_pixel/enemies/m1_3_skinchanger.png | 绘制稿 2.4 成图（借皮客） | 本项目 | 项目自有 | 是 | 第一章 | 256×288，帧 64×96，帧序同 m1_1 |
| assets/art/hd_pixel/enemies/m1_4_crier.png | 绘制稿 2.4 成图（哭丧傀） | 本项目 | 项目自有 | 是 | 第一章 | 256×288，帧 64×96，帧序同 m1_1；新增，`crier` 类别兜底映射到 m1_4 |
| assets/art/hd_pixel/enemies/m1_5_straw_king.png | 绘制稿 2.5 成图（稻草大王） | 本项目 | 项目自有 | 是 | 第一章 | 320×1120，2 列×7 行，帧 160×160；idle4/walk4/windup2/attack2/hit1（第 14 格空）；`straw_king` 映射到 m1_5 |
| assets/art/hd_pixel/bosses/b1_qianmian_jiaren_p1.png | 绘制稿 2.6 成图（阶段一） | 本项目 | 项目自有 | 是 | 第一章 | 256×960，2 列×6 行，帧 128×160；Boss 一阶段已接入 |
| assets/art/hd_pixel/bosses/b1_qianmian_jiaren_p2.png | 绘制稿 2.7 成图（阶段二人脸堆） | 本项目 | 项目自有 | 是（裁主体并清左右下角小假人残片） | 第一章 | 256×960，帧 128×160；Boss 二阶段已接入 |
| assets/art/hd_pixel/bosses/b1_qianmian_jiaren_p3.png | 绘制稿 2.8 成图（阶段三巨面） | 本项目 | 项目自有 | 是（裁巨面、加椭圆蒙版悬浮） | 第一章 | 256×960，帧 128×160；Boss 三阶段已接入 |
| assets/art/hd_pixel/bosses/b1_qianmian_jiaren.png | 本工程程序化像素生成 | 本项目 | 项目自有 | 否 | — | 旧 P1 占位，清单已无引用，保留 |
| assets/art/hd_pixel/ui/hero_portrait_calm.png | 绘制稿 2.2 成图（平静） | 本项目 | 项目自有 | 是（2×4 等分裁脸心） | 核心 HUD | 64×64，已接入 HUD 左上角头像 |
| assets/art/hd_pixel/ui/hero_portrait_smile.png | 绘制稿 2.2 成图（轻笑） | 本项目 | 项目自有 | 是 | — | 64×64，备用（对话/情绪切换未接） |
| assets/art/hd_pixel/ui/hero_portrait_surprised.png | 绘制稿 2.2 成图（惊讶） | 本项目 | 项目自有 | 是 | — | 64×64，备用 |
| assets/art/hd_pixel/ui/hero_portrait_angry.png | 绘制稿 2.2 成图（愤怒） | 本项目 | 项目自有 | 是 | — | 64×64，备用 |
| assets/art/hd_pixel/ui/hero_portrait_drunk.png | 绘制稿 2.2 成图（醉意） | 本项目 | 项目自有 | 是 | — | 64×64，备用 |
| assets/art/hd_pixel/ui/hero_portrait_confused.png | 绘制稿 2.2 成图（疑惑） | 本项目 | 项目自有 | 是 | — | 64×64，备用 |
| assets/art/hd_pixel/ui/hero_portrait_sad.png | 绘制稿 2.2 成图（悲伤） | 本项目 | 项目自有 | 是 | — | 64×64，备用 |
| assets/art/hd_pixel/ui/hero_portrait_resolute.png | 绘制稿 2.2 成图（坚决） | 本项目 | 项目自有 | 是 | — | 64×64，备用 |
| assets/art/hd_pixel/ui/hud_panel.png | 本工程程序化像素生成（tools/art/gen_hud_ui.py） | 本项目 | 项目自有 | 否 | 核心 HUD | P1 占位，面板九宫格（2.20 设定稿仅作参考，未整图使用） |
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
| assets/art/hd_pixel/tiles/world_tiles.png | 本工程程序化像素生成（tools/art/gen_world_pixel.py） | 本项目 | 项目自有 | 否 | 第一章 荒废古村（area_01） | P1 占位；32×32 地块：泥土/草/苔/泥/石/田土/田埂/水洼 |
| assets/art/hd_pixel/props/world_props.png | 本工程程序化像素生成（tools/art/gen_world_pixel.py） | 本项目 | 项目自有 | 否 | 第一章 荒废古村（area_01） | P1 占位；小道具：酒坛/竹篮/水缸/石磨/柴垛/树桩/石墩/石碑/篱笆/草垛/晾衣绳/酿酒台 |
| assets/art/hd_pixel/props/world_buildings.png | 本工程程序化像素生成（tools/art/gen_world_pixel.py） | 本项目 | 项目自有 | 否 | 第一章 荒废古村（area_01） | P1 占位；祠堂/四栋旧屋/土地庙/老井/老槐树为整张像素图，非 32 图块拼接 |
| assets/art/chars/npc_chen.png | 绘制稿 2.3 成图（陈老栓） | 本项目 | 项目自有 | 是（去背/缩放到 64×80） | 第一章 大世界 | 脚底基线 y=76，已接入 NPC 贴图 |
| assets/art/chars/npc_ashou.png | 绘制稿 2.3 成图（阿寿） | 本项目 | 项目自有 | 是 | 第一章 大世界 | 64×80，已接入 NPC 贴图 |
| assets/art/chars/npc_baiwu.png | 绘制稿 2.3 成图（白妩） | 本项目 | 项目自有 | 是 | 第一章 大世界 | 64×80，已接入 NPC 贴图 |
| assets/art/chars/npc_laozhou.png | 绘制稿 2.3 成图（老周） | 本项目 | 项目自有 | 是 | 第一章 大世界 | 64×80，已接入 NPC 贴图 |
| assets/art/chars/npc_qingyang.png | 绘制稿 2.3 成图（青阳子） | 本项目 | 项目自有 | 是 | 第一章 大世界 | 64×80，已接入 NPC 贴图 |
| assets/art/keyart/menu_ink.png | 绘制稿 2.21 成图 | 本项目 | 项目自有 | 是（缩放到 1920×1080） | 主菜单 | 主菜单主视觉背景，已接入 |
| assets/art/keyart/loading_village.png | 绘制稿 2.9 成图 | 本项目 | 项目自有 | 是（缩放到 1920×1080） | 加载页 | 加载页背景（叠 58% 暗色遮罩），已接入 |
| assets/art/keyart/b1_phase3_illustration.png | 绘制稿 2.8 成图 | 本项目 | 项目自有 | 是（缩放 1920×1080） | — | 阶段三场景插画，暂未接入（不在 hd_pixel 网格校验范围内） |