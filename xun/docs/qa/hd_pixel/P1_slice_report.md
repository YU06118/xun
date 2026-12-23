# 高清像素改版 P1 交付记录：第一章荒废古村垂直切片

分支：`feat/hd-pixel-art`（worktree `D:\文档\游戏文件\_worktrees_xun\v115-hd-pixel`），基于 P0 提交 `f0dadc6`，未 push。
合并方式：各 P1 路线在独立分支/worktree 完成，再以 `--no-ff` 合并；`pixel_animations.json` 与 `asset_ledger.md` 冲突按片段键合并。

## 合并提交

| 路线 | 分支 | 提交 | 合并提交 |
| --- | --- | --- | --- |
| 战斗场与核心 VFX | feat/hd-pixel-p1-battlefx | 4f732e4 | 已合并 |
| 主角八动作 | feat/hd-pixel-p1-hero | 8e0d6bc | 0aedf23 |
| 敌人与第一章 Boss | feat/hd-pixel-p1-enemies | 1a5db14 | 1e3d730 |
| 核心 HUD | feat/hd-pixel-p1-hud | 3627b2a | ccd30e2 |
| 世界场景 | feat/hd-pixel-p1-world | 8f853f9 | 8580099 |

## 资产与动画清单

- 资产根：`xun/assets/art/hd_pixel/`（tiles、props、chars/hero、enemies、bosses、vfx、ui），全部 PNG 宽高为 32 的倍数。
- 动画清单：`xun/data/art/pixel_animations.json`，顶层 `version` / `grid=32` / `art_base=[960,540]` / `zoom=2.0` / `animations`；共 120 条，缺省字段（`flip` / `note`）已补齐。
  - `hero.*` 32 条：4 向 × idle/walk/run/jump/dodge/block/hit/attack，帧 64×88，图集 `chars/hero/hero_{down,up,left}.png`（right 水平翻转）。
  - `enemy.*` 12 条：m1_1/m1_2/m1_3 × idle/walk/attack/hit，帧 64×96。
  - `boss.*` 12 条：b1 及 phase2/phase3 × idle/walk/windup/attack，帧 128×160。
  - `battlescene.*` 21 条：ground_0..3、shrine、prop_*。
  - `vfx.*` 10 条：slash、hit_spark、perfect_block、guard_break、dodge_afterimage、skill_windup、wine_jar_break、rain、fog、leaf。
  - `hud.*` 13 条：panel、slot、slot_selected、bar_frame、bar_fill、8 个 icon。
  - `world.*` 20 条：hall / house_a..d / shrine / well / tree + 12 个小道具。
- 片段：`docs/qa/hd_pixel/fragments/animations_{battlefx,hero,enemies,hud,world}.json`，已与主清单逐字段同步。
- 素材台账：`docs/qa/hd_pixel/asset_ledger.md`（全部标 P1 占位）。

## 接入点（只换表现，不改数值/逻辑）

- 主角：`player.gd` 在 `_draw` 增加 HD 分支，调用 `scripts/player/hd_hero_painter.gd`；动作计时/格挡/受击逻辑未动。
- 敌人/Boss：`battle_enemy.gd` 多传 3 个只读状态参数，`battle_enemy_painter.gd` 转发给 `scripts/battle/hd_enemy_painter.gd`。
- 战斗场/VFX：`battle_scene_painter.gd`、`hero_painter.gd`、`battle_manager._draw_fx` 三处最小分支，调用 `scripts/battle/hd_pixel_battle_scene.gd`。
- 世界静态层：`world_area._paint_static_layer` 在 HD 开启且 `area_01` 时转发 `scripts/world/hd_pixel_world.gd`，其余区域/关闭开关走旧 painter。
- HUD：`hud.gd` 的 StatBar / IntoxBar / WineSlot / SkillChip 增加 `_draw_hd`，`ui_theme.DecorPanel._draw` 在 HD 下跳过旧角饰，`scripts/ui/hd_pixel_hud.gd` 统一九宫格与图标。

## 集成阶段修复

1. HUD 状态条填充误把 `draw_texture_rect` 第 5 参数 `transpose` 传成 `true`，导致条被旋转成左侧竖直青条；改为平铺 `tile=true`，截图确认消失。
2. 等级徽章换成像素槽位底后墨色文字不可读；恢复旧金底墨字徽章。
3. `test_hd_pixel_hero.gd` 锚点断言遍历全部动画键，合并后对非主角条目误报；限定只校验 `hero.*`。
4. `test_hd_pixel_battlefx.gd` 片段一致性断言用整表相等，合并后误报；改为校验片段内键在主清单逐字段一致，同步补齐片段缺省字段。
5. 合并后执行 `--import` 生成新 PNG 导入缓存，否则 HUD 贴图在 `ResourceLoader.exists` 下判缺失。

## 验证结果

- `tests/test_art_pixel_grid.gd`（扩展 P1 通用校验）：pass=48 fail=0。覆盖全部 PNG 32 倍数、清单顶层字段、每条动画字段/图集/帧边界、必需 id 覆盖、角色尺寸档位（主角 64×88 / 小怪 64×96 / Boss 128×160）、关闭开关回退。
- 路线单测：hero 411/0、enemies 183/0、battlefx 30/0、hud 90/0、world 25/0。
- 全量无头回归：pass=4454 fail=0 script_error=0（日志 `hdpixel_p1_regression.log`）。
- Python `tools/validate_data.py`：pass=177 fail=0。
- 窗口截图（1920×1080，`--rendering-driver opengl3`）：`p1_world_spawn.png`、`p1_world_hall.png`、`p1_battle_m1_1.png`、`p1_battle_slash.png`、`p1_battle_m1_2_3.png`、`p1_battle_boss_b1.png`，以及 HUD 独立截图 `p1_hd_hud.png`。人工查看确认：白盒消失、地块/道具/建筑/敌人/Boss 为像素画、HUD 像素框与图标正常、无遮挡穿帮、HUD 竖直青条已修复。

## 占位与待复核

- 所有图集为程序化生成的 P1 占位像素画，非最终手绘；造型、明暗阶、动作幅度待美术按《醺·高清像素美术素材设定稿》复核/重绘。
- 未接入的 VFX：perfect_block、guard_break、dodge_afterimage、skill_windup、wine_jar_break、rain、fog（已出图集与清单）。
- 世界动态层（涟漪、气泡、香火光、灯笼摆动、树光斑、树冠遮挡等）与 NPC 仍用旧绘制；建筑/树为整张像素图，未拆 32 图块；其余区域（area_02–08、area_05_xin）HD 开启时回退旧绘制。
- 倒地动作帧本阶段未做；敌人/Boss 朝向靠水平翻转；Boss 阶段二/三复用同一套帧并叠气场/偏色，未单独出帧。
- 设定稿 docx 未复制进 specs、未改动原文件；P1 未把任何整张 JPG 塞进工程。