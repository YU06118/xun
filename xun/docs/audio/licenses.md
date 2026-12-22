# 音频素材来源与授权清单（EXT-01）

## 总口径

本包 112 个音频文件（16 BGM / 8 ambient / 60 战斗 / 28 UI）**全部为自制程序合成素材**，未使用任何第三方下载素材、商业游戏/影视/流行音频或未经授权的音源。授权口径统一为 `自制免限制`，可在本项目内自由再分发与修改。

- 生成工具/脚本：`xun/tools/audio/generate_audio.py`（Python 3 标准库：`wave` / `math` / `random` / `csv` / `hashlib` / `os` / `array`）。
- 生成方式：确定性算法（MD5 派生固定随机种子，不依赖内置 `hash()`），正弦/三角波、五声音阶音符序列、噪声与包络合成；写盘前 tanh 软限幅到 -1.50 dBFS 以内；无外部样本文件、无网络下载。
- 逐条索引：`xun/data/numbers/audio_manifest.csv` 中每行的 `source=generated`、`license=自制免限制`、`attribution=自制·ext01-audio`，`file` 指向真实文件，`duration_sec` 为脚本实测值。
- 复现命令：在仓库根目录执行 `python xun/tools/audio/generate_audio.py`。

## 按类别可追溯性

| 类别 | 数量 | 目录 | 生成逻辑（脚本内） | 来源 | 许可 |
| --- | --- | --- | --- | --- | --- |
| bgm | 16 | `assets/audio/bgm/` | `BGM_SPECS` + `make_bgm()`：五声音阶音符序列、低音线、和声铺底、鼓点，淡入淡出循环 | 自制（程序合成） | 自制免限制 |
| ambient | 8 | `assets/audio/ambient/` | `AMBIENT_SPECS` + `make_ambient()`：滤波噪声、随机脉冲、钟声，循环底噪 | 自制（程序合成） | 自制免限制 |
| sfx_battle | 60 | `assets/audio/sfx/battle/` | `BATTLE_SPECS` + `render()`：扫频、噪声爆、金属/钟声、低音鼓点包络 | 自制（程序合成） | 自制免限制 |
| sfx_ui | 28 | `assets/audio/sfx/ui/` | `UI_SPECS` + `render()`：短音、拨弦、双音提示 | 自制（程序合成） | 自制免限制 |

`make_bgm()` / `make_ambient()` / `render()` 与 `add_tone()` / `add_sweep()` / `add_noise()` 为全部音频的唯一样本来源，脚本内不使用任何读取外部音频文件的调用。

## 非自制素材

无。本包不含任何需要 CC0 / CC-BY / OFL 归属标注的外部素材，故无外部来源链接与许可原文条目。

## 版权风险自查

- 未使用商业游戏、影视、流行音乐片段或音效库导出物。
- 未使用未授权下载站素材。
- 所有文件为脚本合成的原创波形，逐条可由 `generate_audio.py` 复现。
- 若主线后续以正式配乐/录音替换试听版，需在 `audio_manifest.csv` 与本文档同步登记新来源与许可。

## M7 收尾补充（非自制素材登记）

| 素材 | 来源 | 许可 | 署名/版权 | 备注 |
| --- | --- | --- | --- | --- |
| 配音占位样本 `voice_placeholder_01.wav` | 模型 rhasspy/piper-voices `zh/zh_CN/huayan/medium`；引擎 rhasspy/piper `piper-tts 1.2.0` | MIT | rhasspy/piper-voices | 模型 63MB 不入库；引擎装在本地 venv；未接对话管线 |
| 发行字体 `LXGWWenKai-Regular.ttf` v1.530 | https://github.com/lxgw/LxgwWenKai/releases/tag/v1.530 | SIL OFL 1.1 | Copyright 2021-2026 LXGW；保留 Reserved Font Name「霞鹜 / LXGW」 | 许可文本 `assets/fonts/OFL-1.1-LXGWWenKai.txt` |

说明：MeloTTS（MIT）因 Python 3.12 无兼容 torch<2.0 wheel 不可用；OHF-Voice/piper1-gpl（GPL-3.0）按口径排除；未使用 edge-tts 或任何在线/付费 TTS。
