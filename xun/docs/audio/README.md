# 《醺》音频素材说明（EXT-01 · M7）

> 修订：2026-12-22。头部 112 口径已修正为 manifest 实测 131 条；BGM 定版 32 首（实测 32 首，已达定版）。授权口径以 `licenses.md`（2026-12-22 修订）为准：130 条自制 + 1 条 piper 配音占位（MIT）+ 字体 OFL 登记，非「全部自制、无第三方」。

本目录源自 EXT-01 / M7 音频包，现为现行素材说明。除 1 条 piper 配音占位样本外，素材由 `xun/tools/audio/generate_audio.py` 用 Python 标准库程序化合成；第三方登记见 `licenses.md`。

## 1. 素材结构

```
xun/assets/audio/
  bgm/            32 首 BGM（定版 32 首，可循环）
  ambient/         8 条环境底噪（18 秒，可循环）
  sfx/battle/     62 条战斗音效（短音效）
  sfx/ui/         28 条 UI 音效（短音效）
xun/data/numbers/audio_manifest.csv   131 条索引（BGM 32 / ambient 8 / 战斗 62 / UI 28 / 配音占位 1）
xun/tools/audio/generate_audio.py     生成脚本
xun/tools/audio/check_audio_manifest.py  校验脚本
```

- 编码：WAV / 16-bit PCM / 22050 Hz / 单声道。
- 命名：`bgm/<场景>.wav`、`ambient/<环境>.wav`、`sfx/battle/<动作>.wav`、`sfx/ui/<交互>.wav`。manifest 的 `id` 为 `bgm_`/`amb_`/`sfx_battle_`/`sfx_ui_` 前缀加同名文件名，按 `id` 索引最稳。
- 全部素材为**可先试听版**（程序合成质感，非最终录音/配乐成品），但均满足“有结构、可播放、可循环、非静音”的合入门槛。

## 2. 各类用途与覆盖

| 类别 | 数量 | 用途 | 覆盖场景 |
| --- | --- | --- | --- |
| bgm | 32 | 场景背景乐，考究氛围 | 主菜单、古村白日/夜、酒肆、赶路、遭遇战、主祟战、酒窖/酿酒、渡口、山林、祠堂、悲凉结局、商店休息、酒肆深夜、追逐、破晓 |
| ambient | 8 | 场景环境底噪，可叠加在 BGM 下层 | 夜色虫鸣、风过林、火塘灯笼、远水河面、酒肆人声底噪、雨、雷、庙堂空响 |
| sfx_battle | 62 | 战斗反馈 | 普攻命中/挥空/暴击、受击、翻滚、空中翻滚、喝酒、酒壶、灼烧、闪避、五系技能、压祟句、祟醒、Boss 阶段/狂暴/倒地、拾取、格挡/破防、状态、胜负、号角、妖祟等 |
| sfx_ui | 28 | 界面反馈 | 面板开合、页签、hover/press、确认/取消、错误/成功、任务更新、规则收录、存读档、酿酒三段完美判定、升级/成就/获得物、对话框、地图、暂停/继续 |

## 3. 循环设置建议

- BGM 与环境音均为完整循环片段，首尾各做 4–8 ms 淡入淡出，循环点无爆音。在 Godot 中建议对 `AudioStreamWAV` 设置 `loop_mode = LOOP_FORWARD`、`loop_begin = 0`、`loop_end = 帧数`，或直接依赖 `AudioManager.play_bgm()` 的单曲重播逻辑。
- `audio_manifest.csv` 的 `loop` 列：`bgm`/`ambient` 为 `1`，`sfx_*` 为 `0`。
- 环境音设计为低音量底噪层，建议叠加音量低于 BGM（例如 `-18 dB` 以下），避免盖过旋律。

## 4. 生成与校验

```bash
python xun/tools/audio/generate_audio.py
python xun/tools/audio/check_audio_manifest.py
```

`generate_audio.py` 仅用标准库 `wave/math/random/csv/hashlib/os/array`，种子由文件名经 MD5 派生固定值，不依赖内置 `hash()`，结果跨进程可复现。写盘前对波形做 tanh 膝点软限幅，峰值归一化到 -1.50 dBFS 以内，无硬削波。它会重写 manifest 并按实测时长填入 `duration_sec`。`check_audio_manifest.py` 为只读校验，输出 `AUDIO CHECK pass=N fail=M`。

## 5. 需要主线接线的事项（不改 AudioManager，仅列出待新增接口）

现有 `scripts/autoload/audio_manager.gd` 已有 `play_bgm(path, fade_time)` / `stop_bgm(fade_time)` / `play_sfx(path, volume_db)`，可直接播放本包 WAV。建议主线补充：

1. `play_ambient(path, fade_time)` / `stop_ambient(fade_time)`：独立环境音层，与 BGM 并行、音量更低。
2. 按 `audio_manifest.csv` 的 `id` 取 `file` 的查表封装（如 `play_id(id, volume_db)`），避免场景代码硬编码路径。
3. BGM 循环：为 `AudioStreamWAV` 显式设置 `loop_mode`（见第 3 节），或确认 `play_bgm` 的重播策略与片段长度匹配。
4. 场景切换表：把 32 首 BGM 的 `used_in` 与场景节点对应；战斗/UI 音效按 `used_in` 关键词接入 `_play_sfx`。
5. 试听版替换：本包为程序合成试听版，若后期接入正式配乐/录音，按相同 `id` 与文件名替换即可，manifest 的 `source/license/attribution` 需同步更新并在 `licenses.md` 记录新来源。

## 6. 授权

130 条自制程序合成素材授权口径 `自制免限制`；配音占位（piper，MIT）与发行字体（霞鹜文楷，SIL OFL 1.1）为第三方登记项。逐条来源见 `xun/docs/audio/licenses.md`。

## 7. M7 收尾补充（v1.1，已并入上文口径）

- 程序化 BGM 由 16 首增至 32 首：新增七区探索曲 7、八区 Boss 专属曲 8、普通战斗轮换曲 1，清单与接线见 `docs/qa/m7_audio.md` 第 3 节；重跑 `python3 tools/audio/generate_audio.py` 可复现全部程序化素材（旧素材校验和不变）。
- 新增 1 条配音占位样本 `assets/audio/voice/voice_placeholder_01.wav`（piper MIT 路线试验，未接对话管线）；语音模型与引擎不入库，复现命令见 QA 报告第 5.2 节。
- 发行字体霞鹜文楷 Regular v1.530（SIL OFL 1.1）登记在 `docs/credits.csv`，不在本音频目录计数内。
- `audio_manifest.csv` 现含 `voice` 类型行；`check_audio_manifest.py` 已放开该类型。
