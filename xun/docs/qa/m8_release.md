# M8 发布收尾 QA 记录（v1.14）

- 分支：`feat/m8-release`（基于本地 main `b10ce0a`）
- 日期：2026-12-22
- 引擎：Godot 4.8.stable（Linux 云端环境，无 Windows、无独显、无声卡）
- 权威依据：《醺·游戏计划书》v1.14、《醺·v1.14 第七章与第八章改版交接说明》
- 回归脚本：`/home/user/Doubao/chats/38461253024314370/.work/cloud/run_reg.sh`

## 1. 本轮做了什么

1. 补 Godot 4.8 导出预设 `export_presets.cfg`：Windows Desktop x86_64（pck 嵌入）+ Linux x86_64（pck 嵌入）；排除 `tests/`、`tools/`、`docs/`（已核对运行时脚本、场景、数据表不引用这三个目录）。
2. 修复打包缺数据问题：33 个数据 CSV 的 `.csv.import` 导入器由 `csv_translation` 改回 `keep`，清理 200 个残留 `.translation` 产物；否则导出包只放翻译 remap、不放原始 CSV，运行时读表为空。
3. 松散运行时文本入包：`data/story/texts/*.md` 与字体 OFL 许可通过 include_filter 打入 pck。
4. 核对 CREDITS / 署名口径到 v1.14：守瞳人、问天·天门一目、淮占位、成就 45、雅咪 3% 无保底、四语；版本标签同步 v1.14。
5. 跑 Python 校验、Godot 数据校验与全量回归；组装 Windows / Linux 发布包附属文件（README、CREDITS、LICENSE-Godot、OFL、发布说明）。
6. 写发布说明 `docs/release/release_notes_v1.14.md` 与本记录。

## 2. 导出产物

导出根目录：`/home/user/Doubao/chats/38461253024314370/export_pkg/`

| 平台 | 可执行文件 | 体积 | 类型核对 | pck |
| --- | --- | --- | --- | --- |
| Windows x86_64 | `xun_win64_v1.14/Xun.exe` | 135,427,824 字节（129.15 MiB / 135.43 MB） | `file`：PE32+ executable (GUI) x86-64, for MS Windows | 嵌入 exe（embed_pck=true） |
| Linux x86_64 | `xun_linux64_v1.14/Xun.x86_64` | 106,805,744 字节（101.86 MiB / 106.81 MB） | `file`：ELF 64-bit LSB pie executable, x86-64, stripped | 嵌入 exe（embed_pck=true） |

包内附属文件（两端各一份）：`README.txt`、`CREDITS.txt`、`LICENSE-Godot.txt`、`OFL-1.1-LXGWWenKai.txt`、`release_notes_v1.14.md`。

打包核对：
- 入包原始 CSV：磁盘 63 个数据 CSV 全部入包，0 缺失。
- 入包文本：15 个 `data/story/texts/*.md` + 字体 OFL 文本。
- 排除项：`tests/`、`tools/`、`docs/` 条目 0 个进入 pck（导出日志计数为 0）。
- 导出日志无 `ERROR` / `Invalid` / `SCRIPT ERROR`。

## 3. 校验与回归数字

| 校验项 | 命令 | 结果 |
| --- | --- | --- |
| 数据表校验（Python） | `python3 tools/validate_data.py` | pass=176 fail=0 |
| 剧情字数 / 节点校验 | `python3 tools/validate_story.py` | pass=5 fail=0 |
| 音频清单校验 | `python3 tools/audio/check_audio_manifest.py` | pass=130 fail=0 |
| 四语本地化校验 | `python3 tools/check_localization.py` | pass=1734 fail=0 |
| 素材台账 / 署名校验 | `python3 tools/validate_credits.py` | pass=193 fail=0 warn=0 |
| 数据表校验（Godot） | `--script res://tests/validate_data.gd` | pass=80 fail=0 |
| 全量回归 | `run_reg.sh`（34 个测试脚本 + validate_data.gd） | **total_pass=2954 total_fail=0 script_error=0** |

全量回归逐条结果（`docs/qa/logs/reg_full.log`）：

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
| test_m5_minigames_ui.gd | 110 |
| test_m6_story.gd | 112 |
| test_m7_audio.gd | 90 |
| test_m7_l10n.gd | 33 |
| test_quest_flow.gd | 39 |
| test_rule_book.gd | 34 |
| test_save_load.gd | 32 |
| test_state_core.gd | 23 |
| test_v113_actions.gd | 70 |
| test_wine_effects.gd | 42 |
| test_ya_mimi.gd | 56 |
| validate_data.gd | 80 |

## 4. 导出构建冒烟（Linux 二进制）

- `./Xun.x86_64 --headless --quit-after 30`：退出码 0，0 条 `SCRIPT ERROR`；仅有退出阶段 ObjectDB 泄漏 / 资源占用告警（与开发态启动一致，非故障）。
- `xvfb-run` 虚拟显示 + `opengl3`：OpenGL 4.5（Mesa llvmpipe 软渲染）初始化成功，进程正常退出；无脚本错误。
- 云端无声卡，音频回退 dummy 驱动（ALSA 报错为环境缺声卡，非工程问题）。
- 未在导出构建内完成主菜单截图：`tests/` 已排除出包，包内无截图脚本；截图证据沿用开发态既有 QA 截图。

## 5. 未验证项与原因

| 未验证项 | 原因 |
| --- | --- |
| Windows exe 真机启动、存档读写、三语切换、四结局入口 | 云端为 Linux，无 Windows 环境；PE 格式与嵌入 pck 已核对，真实运行待 Windows 真机 |
| 60FPS 锁帧、独显表现 | 云端 llvmpipe 软渲染，无法测独显帧率；`run/max_fps=60` 配置在位 |
| 人工试玩平衡（小怪刀数 / Boss 时长） | 首版 CSV 数值可调参，未做真人试玩校准；不声明「平衡已调优」 |
| 四结局 / 二周目真结局人工通关走查 | 以 headless 脚本回归覆盖为准，导出构建内未人工通关 |
| 真机音频 / 手柄 | 云端无声卡、未接手柄；输入映射已在测试脚本覆盖 |
| 无 Godot 环境的另一台电脑解压启动 | 外部事项，需用户侧机器配合 |
| SteamPipe 上传、商店页、预告片、定价与区域价格 | 发行侧外部事项，不在本构建内 |

## 6. 占位与遗留

- 第七章章末终章 Boss「淮」：全部设定占位，待《第七章章末 Boss 设定集》。
- 旧第八章无脸引路人、枯禅、守门人行当、纸鹤、旧三阶段战斗与旧 Boss 演出已移出正文，未在工程内恢复。
- 另有 `feat/v114-combat-rules` 分支在实现格挡值 / 破防喘气 / 霸体 / 受击硬直的规则接线，本轮未改动该分支。

## 7. 待办（进入 W17–W18 缓冲 / 发行侧）

1. Windows 真机无 Godot 环境解压启动验证。
2. 独显真机帧率与锁帧复测。
3. 朋友试玩反馈回收与阻断性 Bug 修复（M8-1，外部邀约）。
4. 按试玩反馈调 CSV 数值并复测平衡基准。
5. Steam 商店页素材、预告片、SteamPipe 上传与构建审核（M8-5，外部事项）。
