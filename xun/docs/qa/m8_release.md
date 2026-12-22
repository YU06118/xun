# M8 发布收尾 QA 记录（v1.14 本地最终发布）

- 分支：本地 `local/main-final`（由 `feat/v114-combat-rules` 与 M8 `a79962a` 合并后收尾，代码提交 `d491323`；后续仅文档更新提交）
- 日期：2026-12-22
- 引擎与环境：Godot 4.8.stable；本地 Windows（Windows x86_64，NVIDIA GeForce RTX 3050 Laptop GPU）做导出与真机验证，云端 Linux 做最终 Linux 包 headless 冒烟
- 权威依据：《醺·游戏计划书》v1.14、《醺·v1.14 第七章与第八章改版交接说明》
- 回归脚本：`xun/tests/run_regression.ps1`（本地 Windows）

## 1. 本轮做了什么

1. 补 Godot 4.8 导出预设 `export_presets.cfg`：Windows Desktop x86_64（pck 嵌入）+ Linux x86_64（pck 嵌入）；排除 `tests/`、`tools/`、`docs/`（已核对运行时脚本、场景、数据表不引用这三个目录）。
2. 修复打包缺数据问题：33 个数据 CSV 的 `.csv.import` 导入器由 `csv_translation` 改回 `keep`，清理残留 `.translation` 产物；否则导出包只放翻译 remap、不放原始 CSV，运行时读表为空。
3. 松散运行时文本入包：`data/story/texts/*.md` 与字体 OFL 许可通过 include_filter 打入 pck。
4. 核对 CREDITS / 署名口径到 v1.14：守瞳人、问天·天门一目、淮占位、成就 45、雅咪 3% 无保底、四语；版本标签同步 v1.14。
5. 合入 v1.14 战斗规则，并修复复验 P2（`1044a96`）：格挡值按招式 `move_id` 独立去重计时、每次敌方攻击生成独立 `move_id`、玩家难度默认动态读取 `GameState.get_difficulty()`；`test_v114_combat_rules.gd` 61 → 68 断言。
6. 修复真机反馈「区域总览什么都没有显示」（`d491323`）：`region_panel.gd` 启动默认隐藏，打开后列表铺满面板宽度；`test_m5_minigames_ui.gd` 增加 4 条断言（110 → 114）。
7. 本地 Windows 导出 Windows / Linux 最终包，完成全量回归、Python / Godot 门禁、1080p 60FPS 基准、Windows 真机启动与区域总览验证、Linux 包云端 headless 冒烟，并修订发布文档。

## 2. 导出产物

导出根目录：`D:\文档\游戏文件\_worktrees_xun\local-main\export_pkg\`

| 平台 | 可执行文件 | 体积 | SHA256 | 类型核对 | pck |
| --- | --- | --- | --- | --- | --- |
| Windows x86_64 | `xun_win64_v1.14/Xun.exe` | 135,445,784 字节 | `317015b96477351f6021502fce58cf97dad98bc81d337c46846cf8be27316b1d` | PE32+ x86-64 GUI（`MZ` 头） | 嵌入 exe（embed_pck=true） |
| Linux x86_64 | `xun_linux64_v1.14/Xun.x86_64` | 106,823,704 字节 | `195b9f4f9304e845dc13c4aa06c61aa494a54b827e2417e37eba4efc33b1f9dd` | ELF 64-bit LSB（`7f454c46` 头） | 嵌入二进制（embed_pck=true） |

- 导出时间：2026-12-22 13:13（`d491323` 之后；`docs/` 与 `tests/` 不入 pck，后续文档提交不影响二进制）。
- 包内附属文件（两端各一份）：`README.txt`、`CREDITS.txt`、`LICENSE-Godot.txt`、`OFL-1.1-LXGWWenKai.txt`、`release_notes_v1.14.md`。
- 导出根目录另附：`发布文档_v1.12/`（3 个 docx）与 `发布文档_v1.14/`（2 个 docx）。

打包核对：
- 入包原始 CSV：63 个数据 CSV 全部入包，0 缺失；内嵌 pck 检出 `data/numbers/areas.csv` 与 `data/story/texts/overview.md`，且不含 `tests/` 条目。
- 入包文本：15 个 `data/story/texts/*.md` + 字体 OFL 文本。
- 排除项：`tests/`、`tools/`、`docs/` 条目 0 个进入 pck。
- 导出日志无真实 `ERROR` / `SCRIPT ERROR`（匹配 `error.wav` 等文件名的行不是错误）。

## 3. 校验与回归数字

| 校验项 | 命令 | 结果 |
| --- | --- | --- |
| 数据表校验（Python） | `python tools/validate_data.py` | pass=176 fail=0 |
| 剧情字数 / 节点校验 | `python tools/validate_story.py` | pass=5 fail=0（正文 13371 字，211000 字目标缺口 197629） |
| 音频清单校验 | `python tools/audio/check_audio_manifest.py` | pass=131 fail=0 |
| 四语本地化校验 | `python tools/check_localization.py` | pass=1749 fail=0 |
| 素材台账 / 署名校验 | `python tools/validate_credits.py` | pass=194 fail=0 warn=0 |
| 数据表校验（Godot） | `--script res://tests/validate_data.gd` | pass=80 fail=0 |
| 全量回归 | `tests/run_regression.ps1`（35 个 `test_*.gd` + validate_data.gd，36 条记录） | **RESULT pass=3026 fail=0 script_error=0**（exit 0） |

全量回归日志留档：`docs/qa/logs/reg_full_d491323.txt`。基线 2954（已含 v1.13 70 条），新增 v1.14 规则 68 条得 3022，叠加区域总览 4 条断言为 3026。

全量回归逐条结果：

| 测试脚本 | pass |
| --- | --- |
| test_b7_boss_mechanics.gd | 115 |
| test_b8_battle_flow.gd | 34 |
| test_b8_boss_mechanics.gd | 104 |
| test_battle_exp.gd | 28 |
| test_e1_e2_faces_fire.gd | 133 |
| test_e3_e6_trial.gd | 84 |
| test_ext_minigames_dice.gd | 38 |
| test_ext_minigames_farming.gd | 28 |
| test_ext_minigames_fishing.gd | 19 |
| test_intox_stats.gd | 36 |
| test_m3b_revive_frenzy.gd | 50 |
| test_m3b_world.gd | 25 |
| test_m3c_brewing.gd | 87 |
| test_m3c_brewing_panel.gd | 15 |
| test_m3c_drink_quality.gd | 7 |
| test_m4_1_realm.gd | 146 |
| test_m4_2_stats.gd | 148 |
| test_m4_3_talent.gd | 137 |
| test_m4_4_breakthrough.gd | 115 |
| test_m4_5_skills.gd | 84 |
| test_m4_6_equipment.gd | 156 |
| test_m4_7_combat_formula.gd | 43 |
| test_m5_content.gd | 601 |
| test_m5_minigames_ui.gd | 114 |
| test_m6_story.gd | 112 |
| test_m7_audio.gd | 90 |
| test_m7_l10n.gd | 33 |
| test_quest_flow.gd | 39 |
| test_rule_book.gd | 34 |
| test_save_load.gd | 32 |
| test_state_core.gd | 23 |
| test_v113_actions.gd | 70 |
| test_v114_combat_rules.gd | 68 |
| test_wine_effects.gd | 42 |
| test_ya_mimi.gd | 56 |
| validate_data.gd | 80 |

## 4. 本地真机、基准与导出冒烟

### 4.1 本地 Windows 真机

- `Xun.exe`（1280×720 窗口）启动正常：主菜单中文、字体、背景与版本标签 `v1.14 霸体 / 格挡破防 / 受击硬直版` 显示正常。
- 点击「新的微醺」进入大世界：HUD、任务追踪、NPC 老周、烛剧字幕正常，**无空白区域总览遮罩**（修复前 CanvasLayer 默认可见导致 `_build()` 后空面板常驻）。
- 按 M 打开区域总览：8 个区域卡片正常生成并铺满面板宽度，Esc 关闭。
- 音频驱动探测：本地窗口下 `AudioServer` 为 `WASAPI` / `Default` / 96000 Hz，非 dummy。
- 真机证据截图：`export_pkg/验证截图/01_主菜单.png`、`02_导出包大世界.png`、`03_导出包区域总览.png`（窗口裁剪）。
- 测试进程已关闭。

### 4.2 1080p 60FPS 基准

命令：`Godot_v4.8-stable_win64_console.exe --rendering-driver opengl3 --resolution 1920x1080 --path . --script res://tests/bench_60fps.gd`

设备：OpenGL API 3.3.0 NVIDIA 591.86（Compatibility），NVIDIA GeForce RTX 3050 Laptop GPU。连续复跑 exit 0；留档日志 `docs/qa/logs/m8_local_bench_1080.txt`：

- `world_idle_60`：150 frames in 2.50s → **60.0 fps**，p95=16.97 ms，max=20.37 ms（`max_fps=60, vsync=1`）。
- `world_bench_novsync`：206 frames in 2.00s → 102.9 fps，p95=12.64 ms。
- `battle_bench_novsync`：170 frames in 2.01s → 84.6 fps，p95=14.07 ms。
- `RESULT idle_ok=true (frames=150 fps=60.0 p95=16.97ms)`，exit 0。
- 此前一轮冷启动曾出现单帧 191 ms 毛刺（141 帧 / 56.3 fps / exit 2），后续干净复跑均 60.0 fps。

### 4.3 导出构建冒烟

- Windows：`Xun.exe --headless --quit-after 120`，exit 0，0 条 `SCRIPT ERROR`；stderr 只有退出阶段 `2 ObjectDB instances were leaked at exit` 警告与 `1 resources still in use at exit` ERROR，与云端 M8 记录一致。
- Linux（最终包上传云端同源文件，SHA256 一致）：`./Xun.x86_64 --headless --quit-after 30`，exit 0，0 条 `SCRIPT ERROR`；stderr 只有同类退出阶段告警。
- 本地 Windows 无法启动 Linux 桌面窗口，最终 Linux 包未做图形界面与桌面发行适配实测。

## 5. 未验证项与原因

| 未验证项 | 原因 |
| --- | --- |
| 导出构建内人工存档读写、三语切换、四结局入口 | 本轮真机验证覆盖主菜单 → 大世界 → 区域总览；这些路径由 headless 全量回归覆盖，未在导出包逐项人工走查 |
| 手柄硬件 | 未接实体手柄；InputMap 与输入映射断言已在测试脚本覆盖 |
| 真机音频听感 | 已确认 WASAPI 驱动正常初始化；未做人工听感验收，正式配乐与配音仍为占位 |
| 人工试玩平衡（小怪刀数 / Boss 时长） | 首版 CSV 数值可调参，未做真人试玩校准；不声明「平衡已调优」 |
| 四结局 / 二周目真结局人工通关走查 | 以 headless 脚本回归覆盖为准，导出构建内未人工通关 |
| 无 Godot 环境的另一台电脑解压启动 | 外部事项，需用户侧机器配合 |
| Linux 图形桌面实测 | 云端仅做 headless 冒烟，未在 Linux 桌面启动窗口 |
| SteamPipe 上传、商店页、预告片、定价与区域价格 | 发行侧外部事项，不在本构建内 |

## 6. 占位与遗留

- 第七章章末终章 Boss「淮」：全部设定占位，待《第七章章末 Boss 设定集》。
- 金钟 `tixiu_a9` 减伤 30% / 3 秒为可调占位数值；`skills.csv` 未给比例，待体修技能数值模块确认。
- 暂停菜单尚未加难度下拉；7.7「无伤」挑战档未做。
- 跳跃键默认 `K` 待哲确认；`C` 键同时被 `face_change` 与 `press_line` 占用。
- M6 正文 13371 字，距 211000 字目标缺口 197629 字；正式配乐 / 配音、分镜成图仍为占位。
- 旧第八章无脸引路人、枯禅、守门人行当、纸鹤、旧三阶段战斗与旧 Boss 演出已移出正文，未在工程内恢复。
- 区域总览空白面板修复已随 `d491323` 合入；旧 P2（M5「山鬼客」命名、残酿未入 `wines.csv` 等）沿用前序 QA 登记。

## 7. 待办（进入 W17–W18 缓冲 / 发行侧）

1. 哲授权 GitHub 推送后，再决定推送分支与清理远端旧损坏分支 `feat/m4-6-equipment`；当前 `origin/main` 仍为旧 `a3428e2`，未推送。
2. 在无 Godot 的另一台 Windows 电脑解压试跑。
3. 导出包内人工走查存档读写、三语切换、四结局入口；接手柄与音频听感验收。
4. 朋友试玩反馈回收与阻断性 Bug 修复（M8-1，外部邀约）。
5. 按试玩反馈调 CSV 数值并复测平衡基准。
6. Steam 商店页素材、预告片、SteamPipe 上传与构建审核（M8-5，外部事项）。