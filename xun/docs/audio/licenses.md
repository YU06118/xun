# 音频素材来源与授权清单

> 修订：2026-12-22（按 `audio_manifest.csv` 实测重写，取代 EXT-01 首版「112 文件全部自制、无外部素材」口径——该口径已不成立，见下）。
> 计数源：`xun/data/numbers/audio_manifest.csv`（`feat/docs-audit-fix` @ `1a9b8c2` 实测 **131 条**）。BGM 目标数 2026-12-22 定版 **32 首**，现 manifest 实测 32 首，已达定版数。

## 总口径

manifest 共 131 条：BGM 32 / ambient 8 / 战斗音效 62 / UI 音效 28 / 配音占位 1。其中 **130 条为自制程序合成**（`source=generated`、`license=自制免限制`、`attribution=自制·ext01-audio`），**1 条为第三方模型生成**（配音占位，MIT，见「第三方登记」）。此外发行字体霞鹜文楷（SIL OFL 1.1）与引擎 Godot（MIT）不计入 manifest 条数，单列登记。旧版「112 个文件全部自制、无需归属标注的外部素材」与同文件后附的 piper/字体登记自相矛盾，且漏登记新增 16 首 BGM、2 条战斗音效与 1 条配音占位（112 → 131），本版已对齐。

## 自制素材（130 条）

| 类别 | 数量 | 目录 | 来源 | 许可 |
|---|---:|---|---|---|
| bgm | 32 | `assets/audio/bgm/` | 自制（程序合成，`generate_audio.py`） | 自制免限制 |
| ambient | 8 | `assets/audio/ambient/` | 自制（程序合成） | 自制免限制 |
| sfx_battle | 62 | `assets/audio/sfx/battle/` | 自制（程序合成；旧版登记 60，现 62） | 自制免限制 |
| sfx_ui | 28 | `assets/audio/sfx/ui/` | 自制（程序合成） | 自制免限制 |
| **小计** | **130** | — | — | — |

- 生成工具/脚本：`xun/tools/audio/generate_audio.py`（Python 3 标准库）；确定性算法合成，无外部样本文件、无网络下载，逐条可复现。
- 逐条索引以 manifest 每行 `source/license/attribution/file/duration_sec` 为准；本表只做类别汇总，不替代 manifest。

## 第三方登记（如实登记，不确定项标【待核实】）

| 素材 | 来源 | 许可 | 署名/版权 | 状态 |
|---|---|---|---|---|
| 配音占位样本 `voice_placeholder_01.wav`（manifest `voice` 1 条） | 模型 rhasspy/piper-voices `zh/zh_CN/huayan/medium`；引擎 rhasspy/piper `piper-tts 1.2.0` | MIT | rhasspy/piper-voices | 模型 63MB 不入库；未接对话管线。正式三语 AI 配音（中/英/日，2026-12-22 定版）落地时须逐语登记模型与许可 |
| 发行字体 `LXGWWenKai-Regular.ttf` v1.530 | https://github.com/lxgw/LxgwWenKai/releases/tag/v1.530 | SIL OFL 1.1 | Copyright 2021-2026 LXGW；保留 Reserved Font Name「霞鹜 / LXGW」 | 许可文本 `assets/fonts/OFL-1.1-LXGWWenKai.txt`（仓内实测存在）；发行时须随包附带 |
| 引擎 Godot 4.8（标准版） | Godot Engine | MIT | Godot Engine contributors | 【待核实】仓内未见引擎许可文本登记；发行包须附 Godot MIT 许可与第三方声明，登记后回填本行 |

说明（沿用 M7 收尾记录）：MeloTTS（MIT）因 Python 3.12 无兼容 torch<2.0 wheel 不可用；OHF-Voice/piper1-gpl（GPL-3.0）按口径排除；未使用 edge-tts 或任何在线/付费 TTS。

## 版权风险自查

- 自制 130 条未使用商业游戏、影视、流行音乐片段或音效库导出物，未使用未授权下载站素材。
- 第三方仅上表三项；「无第三方素材」的旧结论作废（`xun/docs/research/license_audit.md` 已加更正注记）。
- 后续以正式配乐/录音/AI 配音替换或新增时，须同步更新 manifest 的 `source/license/attribution` 与本表；未登记者不得随包发行。
