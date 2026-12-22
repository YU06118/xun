# 高清像素 P1 第一批成图接入记录（2.1–2.21）

分支：`feat/hd-pixel-art`（worktree `D:\文档\游戏文件\_worktrees_xun\v115-hd-pixel`），基于 `a11673e`，未 push。
素材来源：`D:\文档\游戏文件\游戏计划书\配套文档\《醺·高清像素美术绘制稿（第一批·P1 第一章）》.docx`（只读未改），内含 21 张 1800×1013 JPEG；加工脚本在 agent 工作区 `p1_art_work/build_p1_art.py`。

## 加工方式

- 绘制稿为 RGB JPEG 设定/概念图，带底色与 JPEG 噪点、无透明通道，不是逐帧图集。先按格位裁剪，用边缘泛洪/卡片底色去背，再缩放到引擎格位、量化颜色，生成 32 倍数 RGBA PNG；不把整张 JPG 直接放进引擎。
- 绘制稿只有单姿或少量关键姿势的素材，用位移、轻微挤压、水平镜像、红 tint 派生多帧（待机呼吸、行走摇摆、攻击突进、受击红闪），用于替换程序化占位并跑通动画状态机。
- 整图类素材（主菜单 2.21、加载页 2.9、战斗场 2.10）单独缩放到 1920×1080 / 1600×928 作为背景。

## 资产替换与新增

| 类别 | 文件 | 规格 | 来源 |
| --- | --- | --- | --- |
| 主菜单 | `assets/art/keyart/menu_ink.png` | 1920×1080 | 2.21 覆盖旧水墨图 |
| 加载页 | `assets/art/keyart/loading_village.png` | 1920×1080 | 2.9 新增 |
| Boss 阶段三插画 | `assets/art/keyart/b1_phase3_illustration.png` | 1920×1080 | 2.8 新增，备用未接 |
| 战斗场背景 | `assets/art/hd_pixel/battle/battle_area01_bg.png` | 1600×928 | 2.10 新增 |
| 主角 | `chars/hero/hero_{down,left,up}.png` | 256×768，帧 64×88 | 2.1 覆盖 |
| NPC | `assets/art/chars/npc_{chen,ashou,baiwu,laozhou,qingyang}.png` | 64×80，脚底基线 y=76 | 2.3 覆盖 |
| 普通怪 | `enemies/m1_1_scarecrow.png`、`m1_2_lotus.png`、`m1_3_skinchanger.png`、新增 `m1_4_crier.png` | 256×288，帧 64×96，idle4/walk4/attack2/hit1 | 2.4 |
| 精英怪 | 新增 `enemies/m1_5_straw_king.png` | 320×1120，帧 160×160，idle4/walk4/windup2/attack2/hit1 | 2.5 |
| Boss 三阶段 | `bosses/b1_qianmian_jiaren_p1.png`、`_p2.png`、`_p3.png` | 256×960，帧 128×160 | 2.6 / 2.7 / 2.8 |
| VFX | `vfx/slash.png`(5帧)、`hit_spark.png`(4)、`perfect_block.png`(3)、`guard_break.png`(5)、`dodge_afterimage.png`(3)、`skill_windup.png`(4)、`wine_jar_break.png`(6)、`landing_dust.png`(4 新增)、`rain.png`(2)、`fog.png`(3)、`leaf.png`(4) | 32 倍数帧 | 2.11–2.19 |
| 头像 | 新增 `ui/hero_portrait_{calm,smile,surprised,angry,drunk,confused,sad,resolute}.png` | 64×64 | 2.2 |

未改动：HUD 九宫格/图标（2.20 仅作设定参考，未整图使用）、世界地块与建筑道具（仍为程序化 P1 占位）、旧 `bosses/b1_qianmian_jiaren.png`（已无引用，保留）。

## 清单与代码接入

- `data/art/pixel_animations.json`：120 → 130 条（新增 `enemy.m1_4.*` 4 条、`elite.m1_5.*` 5 条、`vfx.landing_dust` 1 条；`vfx.slash` 改 5 帧 12fps；`boss.b1.*`/`phase2.*`/`phase3.*` 指向 p1/p2/p3）。5 个片段文件 `docs/qa/hd_pixel/fragments/animations_*.json` 已逐键同步；台账 `asset_ledger.md` 已更新为成图来源。
- `scripts/battle/hd_pixel_battle_scene.gd`：`draw_static` 在 area_01 且贴图存在时整张绘制 `battle_area01_bg.png`，否则回退程序化分支；新增 `draw_landing_dust`。
- `scripts/battle/hd_enemy_painter.gd`：`_anim_id` 在 `enemy.*` 缺失时回退 `elite.<id>.*`；`KEY_FALLBACK` 增加 `crier→m1_4`、`straw_king→m1_5`。
- `scripts/ui/hud.gd` + `hd_pixel_hud.gd`：HD 开启且头像贴图存在时，状态面板等级徽章前加 56×56 主角平静头像。
- `scripts/ui/loading_page.gd`：加载页背景铺 `loading_village.png` + 58% 暗色遮罩；`VBox` 最小宽度 760，修复贴士换行过窄。
- `scripts/player/player.gd`：翻滚残影改用 `vfx.dodge_afterimage`；破防前 0.6s 叠播 `vfx.guard_break`；跳跃落地触发 `vfx.landing_dust`（0.36s）。

## 验证结果

- 六组 HD 资产测试：`test_art_pixel_grid` 48/0、`test_hd_pixel_hero` 411/0、`test_hd_pixel_enemies` 183/0、`test_hd_pixel_battlefx` 30/0、`test_hd_pixel_hud` 90/0、`test_hd_pixel_world` 25/0，无 SCRIPT ERROR。
- 全量回归 `tests/run_regression.ps1`：`RESULT pass=4454 fail=0 script_error=0`（日志 `D:\文档\游戏文件\_worktrees_xun\v115-hd-pixel\p1_art_regression.log`）。
- `tools/validate_data.py`：177/0；`tools/check_localization.py`：1764/0。
- 新 PNG 已执行 `--headless --import`。
- 实机截图（`--rendering-driver opengl3 --resolution 1920x1080`，脚本 `tests/capture_p1_art.gd`，输出到本目录）：`art_main_menu.png`、`art_loading.png`、`art_world_spawn.png`、`art_world_npc.png`、`art_battle_normal.png`、`art_battle_slash.png`、`art_battle_elite.png`、`art_battle_boss_p1.png`、`art_battle_boss_p2.png`、`art_battle_boss_p3.png`。
- 人工查看截图结论：主菜单/加载页背景与文字正常；大世界主角、陈老栓/老周/青阳子新 NPC 与 HUD 头像正常；战斗场背景、四类普通怪、5 帧挥砍剑气正常；精英稻草大王改为 160×160 帧位后体型明显大于主角；Boss 三阶段（六臂假人 / 人脸堆 / 悬浮巨面）均可辨认。Boss 阶段一出生站位靠近右上任务栏与操作提示区，属旧版战斗布局现象，本次未改。

## 未接入与后续

- 未接触发点：`perfect_block`（完美格挡判定窗口尚未实装）、`skill_windup`、`wine_jar_break`、`rain`、`fog`；`hero_portrait_*` 除 calm 外 7 张为备用；`b1_phase3_illustration.png` 备用。
- 角色/怪物/Boss 的动画帧为单姿或少量关键姿派生，动作幅度有限；绘制稿本身不提供逐帧序列。
- 世界静态层仍为程序化 P1 占位；世界动态层与旧区域（area_02–08、area_05_xin）仍走旧绘制。