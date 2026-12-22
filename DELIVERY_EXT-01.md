# 交付说明 · EXT-01

> **【归档 · 历史交付说明，勿作现状依据】** 本说明对应的 EXT 任务已交付并**已合并入 `main`**；下文「未 push / 未合并 / 等待总审」等说法均已作废。文中数量、校验输出与「需要主线接线」清单均为交付当时快照，**接线清单不再是待办清单**——是否已接线、现状如何，以现行代码、计划书 v1.15（含 2026-12-22 勘误注记）与后续 QA 报告为准，本文件不回填。正文保留作追溯。
>
> **状态注记**：
> - 「本轮整改未 push、未合并，等待主线总审」作废：已合入 `main`。
> - 16 首 BGM / manifest 112 行为首版素材包快照；现行 BGM 目标 **32 首**（计划书 §10.6），manifest 核查时已扩至约 131 条，新增 BGM、配音与破防音效的授权登记未全，`licenses.md` 待按现行 manifest 重写——勿以本文「全部自制、无缺口」核对现状。
> - 素材为程序化合成试听版（本文 §4 已自述），不等于正式配乐成品；配音（AI 三语：中文/英文/日文，繁体共用中文配音）不在本交付内。
> - §5 接线建议（`play_ambient`/`play_id` 等）为交付时建议，采纳与否以现行 `AudioManager` 代码为准。

- 任务编号 / 名称：EXT-01 · M7 音频素材包
- 外部 Agent 标识（名称或 ID）：ext01-audio
- 分支：ext/audio-pack
- 基于的提交：4d0db8d
- 首版交付提交：0764a79b07aa1b00c3f4ecfa7f32ab7e222aae9e（短 SHA 0764a79），其后 d564ea0 为 doc-only 回填 SHA
- 本轮整改：在 `ext/audio-pack` 本地分支提交，**未 push、未合并**，等待主线总审

## 0. 实际数量

| 类别 | 目标 | 实际 | 缺口 |
| --- | --- | --- | --- |
| BGM | 16 | 16 | 0 |
| ambient | 8 | 8 | 0 |
| sfx_battle | ≥60 | 60 | 0 |
| sfx_ui | ≥28 | 28 | 0 |
| manifest 行 | — | 112 | 0 |

四类均达标，无缺口。总提交体积约 31.00 MB（32,506,308 字节），低于 80 MB 上限。

## 1. 交付文件清单

| 路径 | 新增/修改 | 说明 |
| --- | --- | --- |
| xun/assets/audio/bgm/*.wav | 新增 | 16 首 BGM，32.0–35.3 秒可循环片段 |
| xun/assets/audio/ambient/*.wav | 新增 | 8 条环境底噪，18 秒可循环 |
| xun/assets/audio/sfx/battle/*.wav | 新增 | 60 条战斗音效 |
| xun/assets/audio/sfx/ui/*.wav | 新增 | 28 条 UI 音效 |
| xun/data/numbers/audio_manifest.csv | 新增 | 112 行索引，表头固定，UTF-8，时长实测 |
| xun/tools/audio/generate_audio.py | 新增 | 标准库程序化合成脚本 |
| xun/tools/audio/check_audio_manifest.py | 新增 | 只读 manifest 校验脚本 |
| xun/docs/audio/README.md | 新增 | 素材结构/命名/用途/循环/接线建议 |
| xun/docs/audio/licenses.md | 新增 | 自制素材来源与授权清单 |
| DELIVERY_EXT-01.md | 新增 | 本交付说明 |

所有文件均位于任务卡允许路径内；未改动任何 `.gd` 脚本、`project.godot`、现有 CSV、主线测试或 `docs/handoff/specs/`。

## 2. 对照验收标准逐条自检

| 验收项 | 结果（通过/未通过/部分） | 证据路径或测试名 |
| --- | --- | --- |
| manifest 每行 file 存在、id 唯一、kind/loop/source/license/attribution/used_in 无空缺 | 通过 | `python xun/tools/audio/check_audio_manifest.py` → `AUDIO CHECK pass=112 fail=0` |
| duration_sec 为实测且 >0，与 WAV 实际时长一致（±0.05s） | 通过 | 校验脚本含 WAV 帧数复核；bgm 32.000–35.294s，ambient 18.000s |
| BGM ≥8 / ambient ≥4 / battle ≥30 / ui ≥15 有真实音频 | 通过 | 16 / 8 / 60 / 28，脚本统计 |
| 有结构音乐片段，非单音哔声 | 通过 | `make_bgm()` 五声音阶旋律+低音线+和声+鼓点；README 第 2 节 |
| 循环点无爆音 | 通过 | `fade_edges()` 首尾 4–8ms 淡入淡出；BGM/ambient `loop=1` |
| 非静音、格式可被 Godot 识别 | 通过 | 112 文件均 16-bit PCM/22050Hz/单声道，`bad_format=0`、`near_silent=0` |
| 峰值留余量、无硬削波 | 通过 | 112 文件峰值 ≤ -1.50 dBFS，满刻度（±32767）削波样本 0；膝点之上用 tanh 软限幅，不做 ±1.0 硬削波 |
| 生成结果可跨进程复现 | 通过 | 种子由文件名经 MD5 派生（固定），不依赖 Python 内置 `hash()`；不同 `PYTHONHASHSEED` 下多次生成字节一致 |
| 授权清单完整、无版权风险 | 通过 | `xun/docs/audio/licenses.md`：全部自制，无第三方素材 |
| 只改允许路径 | 通过 | 未触碰禁止路径；见第 1 节清单 |
| 总提交体积 ≤80MB | 通过 | 31.00 MB |

### 2.1 实测峰值与余量统计（本轮重生成后）

| 类别 | 数量 | 体积（字节） | 时长区间（秒） | 峰值（dBFS） | 峰值余量 |
| --- | --- | --- | --- | --- | --- |
| bgm | 16 | 23,937,438 | 32.000–35.294 | -3.74 | ≥3.74 dB |
| ambient | 8 | 6,350,752 | 18.000–18.000 | -2.78 | ≥2.78 dB |
| sfx_battle | 60 | 1,773,248 | 0.140–1.360 | -1.50 | ≥1.50 dB |
| sfx_ui | 28 | 444,870 | 0.080–0.980 | -4.25 | ≥4.25 dB |

全量 112 文件：格式 `22050 Hz / 16-bit PCM / 单声道`，满刻度样本 0，无近静音文件。

## 3. 执行的验证命令与结果

命令均在仓库根目录（即包含 `xun/` 目录的目录）下执行；脚本按自身路径定位 `xun/`，不依赖固定临时目录。

- 命令：`python xun/tools/audio/generate_audio.py`
- 结果：`AUDIO GENERATE rows=112 bgm=16 ambient=8 battle=60 ui=28 total_bytes=32506308`

- 命令：`python xun/tools/audio/check_audio_manifest.py`
- 结果：`AUDIO CHECK pass=112 fail=0`

- 命令：Python 遍历 `xun/assets/audio` 校验 WAV 格式、峰值与非静音
- 结果：`files_checked=112 bad_format=0 near_silent=0 full_scale_samples=0`；各类峰值见第 2.1 节

- 可复现性：分别以 `PYTHONHASHSEED=0`、`PYTHONHASHSEED=12345`、`PYTHONHASHSEED=777` 启动独立进程重新生成，112 个 WAV 与 `audio_manifest.csv` 的 MD5 全部一致（字节级相同）。

- 体积与时长统计：`bgm bytes=23937438`、`ambient bytes=6350752`、`sfx_battle bytes=1773248`、`sfx_ui bytes=444870`、`total_bytes=32506308 total_MB=31.00`；`bgm_duration_min=32.000 max=35.294`、`amb_duration_min=18.000 max=18.000`。

- 证据路径：`xun/data/numbers/audio_manifest.csv`、`xun/docs/audio/README.md`、`xun/docs/audio/licenses.md`

## 4. 与计划书或任务卡的偏差 / 未完成项

- 格式偏差：任务卡优先 `.ogg`、也可 `.wav`。Python 标准库无 OGG 编码器，且 MCP 提交工具只支持 UTF-8 文本、无法提交二进制，故四类素材统一用 `.wav`（16-bit PCM/22050Hz/单声道），符合任务卡“也可 .wav”的许可，总体积 31MB 远低于 80MB。
- 提交方式偏差：任务卡写 `git push origin HEAD:ext/audio-pack`，本包通过 git 命令行提交二进制（MCP 不支持二进制），属必要偏离；本轮整改提交仅落在本地分支，未 push、未合并。
- 素材性质：全部为**程序化合成试听版**，非录音/正式配乐成品；有结构、可播放、可循环、非静音，满足首版合入门槛，但不等于最终艺术成品。此项已在 README 标注。
- 未接入游戏逻辑：按任务卡要求不改 `audio_manager.gd`，接线需求列在 README 第 5 节，由主线完成。
- 无未完成项；四类数量与 manifest 检查均达标。

### 4.1 本轮整改记录（对应独立复验 P1/P2）

- P1-1 削波：首版 20 个战斗音效在 0 dBFS 满刻度硬削波（重度：`heavy_strike` 9.24%、`boss_down` 6.42%、`execute` 5.61%、`guard_break` 4.88% 样本满刻度）。本轮在 `generate_audio.py` 加入 tanh 膝点软限幅并按 -1.50 dBFS 目标峰值归一化后重生成；重生成后满刻度样本 0，战斗类峰值 -1.50 dBFS。
- P2 种子不可复现：首版 battle/ui 音效种子取 `hash(文件名) % 100000`，受进程哈希随机化（`PYTHONHASHSEED`）影响，同输入跨进程结果不一致。本轮改为 MD5 摘要派生固定种子，跨进程生成字节一致。
- P2 交付路径：首版文档生成命令写死 `/tmp/xun_full` 临时路径；本轮改为仓库相对路径命令（见第 3 节），可直接复制执行。

## 5. 需要主线接线的事项

- `AudioManager` 现有 `play_bgm/stop_bgm/play_sfx` 可直接播放本包 WAV；建议新增 `play_ambient(path, fade_time)` / `stop_ambient()` 独立环境音层，以及按 manifest `id` 查表的 `play_id(id, volume_db)` 封装。
- 为 `AudioStreamWAV` 显式设置 `loop_mode=LOOP_FORWARD`（loop_begin=0，loop_end=帧数），或确认 `play_bgm` 重播策略与 32–35s 片段匹配。
- 把 16 首 BGM 的 `used_in` 映射到对应场景节点；战斗/UI 音效按 `used_in` 关键词接入对应事件。
- 环境音叠加音量建议低于 BGM（如 -18dB 以下）。
- 详见 `xun/docs/audio/README.md` 第 3、5 节。
