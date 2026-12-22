# M7 音频接入 · 四语切换 · 素材台账 QA 报告（v1.1 收尾版）

- 分支：`feat/m7-audio-l10n`
- 工程：`xun/`（Godot 4.8 stable，headless / opengl3 1920×1080 实测）
- 基线：本地 main `b0ece49`（= 远端 main `a3428e2` + M4-6 已合入）
- 范围：M7-1 数据驱动音频接线、M7-2 音量/画质/语言表现设置、M7-3 配音管线试验、M7-4 演出预留、M7-5 画质档位、M7-6 素材台账与授权；四语（zh_CN / zh_TW / en_US / ja_JP）补齐。

## 1. 最终测试数字

| 校验 | 命令 | 结果 |
| --- | --- | --- |
| M7 音频/画质单测 | `--script res://tests/test_m7_audio.gd` | **pass=90 fail=0** |
| M7 四语单测 | `--script res://tests/test_m7_l10n.gd` | **pass=33 fail=0** |
| Godot 数据校验 | `--script res://tests/validate_data.gd` | **pass=60 fail=0** |
| Python 数据校验 | `python3 tools/validate_data.py` | **pass=125 fail=0** |
| 本地化校验 | `python3 tools/check_localization.py` | **pass=1084 fail=0** |
| 素材台账校验 | `python3 tools/validate_credits.py` | **pass=192 fail=0 warn=0** |
| 音频 manifest 校验 | `python3 tools/audio/check_audio_manifest.py` | **pass=129 fail=0** |
| 全量回归 | `run_reg.sh <xun>` | **total_pass=1571 total_fail=0 script_error=0** |

说明：全量回归首轮 `test_m3b_world.gd` 出现 12 帧时序类误报（单测与第二轮全量均 0 fail），判断为顺序串行下的帧加载抖动，非本次改动引入；第二轮全量回归干净。

## 2. M7-1..M7-6 完成度

| 子项 | 状态 | 说明 |
| --- | --- | --- |
| M7-1 数据驱动音频 | 完成 | AudioManager 按 manifest id 索引；BGM 淡入淡出、同曲不重启；ambient 按区映射；sfx 并发池（12 路上限）与缺文件容错；音量/静音/环境音量设置往返；无声卡 headless 不报错。 |
| M7-2 表现设置 | 完成 | 暂停菜单：醉意滤镜滑条、语言下拉、画质三档、主音量滑条、静音开关、环境音量滑条；全部写入 `GameState.settings` 随存档往返，旧档缺字段回落默认（音量 1.0 / 未静音 / 环境 0.7 / 画质 medium / 简中）。 |
| M7-3 配音管线 | 部分完成（试验占位） | piper MIT 路线 CPU 试合成 1 条占位人声；未接对话管线，见第 5 节。 |
| M7-4 视听演出 | 预留 | 结局/关键节点 BGM 预留接线点；镜头、鼓点层叠加等演出未做，归后续章节。 |
| M7-5 画质档位 | 完成 | 低/中/高三档，沿用现有 atmosphere shader，仅参数/开关差异，不新增美术；旧档缺省「中」。 |
| M7-6 素材台账 | 完成 | `audio_manifest.csv` + `docs/credits.csv` 双向对账，音频文件逐条登记来源/许可/署名；字体、配音占位一并入台账。 |
| 四语切换 | 完成 | 设置入口、`DataTables.locale` 即时切换与持久化；缺键回落 zh_CN；三语历史缺键本轮全部补齐。 |

## 3. 本轮补齐的 16 首 BGM 与接线表

生成脚本：`tools/audio/generate_audio.py`（Python 标准库，MD5 派生固定种子，跨进程可复现）；复现命令 `python3 tools/audio/generate_audio.py`。旧 112 个素材经校验和比对，重生成后字节一致。

### 3.1 七区探索曲（area_02–08 专属）

| cue | manifest id | 文件 | 标题 |
| --- | --- | --- | --- |
| area_02 | bgm_area02_bamboo | assets/audio/bgm/area02_bamboo.wav | 幽篁·风过 |
| area_03 | bgm_area03_shrine | assets/audio/bgm/area03_shrine.wav | 道观·钟寂 |
| area_04 | bgm_area04_ferry | assets/audio/bgm/area04_ferry.wav | 渡口·渡头 |
| area_05 | bgm_area05_cellar | assets/audio/bgm/area05_cellar.wav | 酒窖·幽光 |
| area_06 | bgm_area06_grave | assets/audio/bgm/area06_grave.wav | 剑冢·霜寒 |
| area_07 | bgm_area07_mountain | assets/audio/bgm/area07_mountain.wav | 山脉·云隐 |
| area_08 | bgm_area08_pass | assets/audio/bgm/area08_pass.wav | 古道·破晓 |

### 3.2 八区 Boss 专属曲

| cue | manifest id | 文件 | 标题 |
| --- | --- | --- | --- |
| boss_area01 | bgm_boss_area01 | assets/audio/bgm/boss_area01.wav | 祟战·一 |
| boss_area02 | bgm_boss_area02 | assets/audio/bgm/boss_area02.wav | 祟战·二 |
| boss_area03 | bgm_boss_area03 | assets/audio/bgm/boss_area03.wav | 祟战·三 |
| boss_area04 | bgm_boss_area04 | assets/audio/bgm/boss_area04.wav | 祟战·四 |
| boss_area05 | bgm_boss_area05 | assets/audio/bgm/boss_area05.wav | 祟战·五 |
| boss_area06 | bgm_boss_area06 | assets/audio/bgm/boss_area06.wav | 祟战·六 |
| boss_area07 | bgm_boss_area07 | assets/audio/bgm/boss_area07.wav | 祟战·七 |
| boss_area08 | bgm_boss_area08 | assets/audio/bgm/boss_area08.wav | 祟战·八 |

### 3.3 普通战斗轮换曲

| cue | manifest id | 文件 | 标题 |
| --- | --- | --- | --- |
| battle_normal_b | bgm_encounter_b | assets/audio/bgm/encounter_b.wav | 遭遇战·二 |

### 3.4 接线点

- 区域 → 探索曲：`audio_cues.csv` 的 `area_01`…`area_08`；`main.gd` 进入区域按 `cue_for_area()` 选曲。
- Boss：`main.gd` 战斗开局按 `area_id` 取 `boss_area0X`，缺失回落通用 `boss`（`bgm_boss_soul`）。
- 普通战斗轮换：`main.gd` 按 `flags.battle_count` 奇偶在 `battle_normal`（`bgm_encounter`）与 `battle_normal_b`（`bgm_encounter_b`）间轮换。
- Boss 阶段鼓点：`battle_manager.gd` 二阶段挂 `sfx_battle_boss_phase_01`；三阶段叠加 `sfx_battle_boss_phase_02` + `sfx_battle_boss_phase_03`（狂暴层）。
- 其余接线：主菜单、酒肆/深夜酒肆、酒窖、渡口、商店休息、祠堂、山林、赶路、追逐、双结局，沿用既有 cue 映射。

## 4. 四语补齐记录

- 口径（哲已拍板，选 A）：保留四语，补齐 en_US / ja_JP / zh_TW 全部历史缺键并对齐 zh_CN key 顺序。
- 基线缺键数（b0ece49）：en_US 缺 41、ja_JP 缺 63、zh_TW 缺 123；本轮全部补齐，`check_localization.py` 由 4 条历史 fail 降到 **fail=0**。
- 新增 M7 UI 键 15 个，四语均已登记：`settings.language`、`settings.lang_zh_CN/zh_TW/en_US/ja_JP`、`pause.back_to_title`、`settings.master_volume`、`settings.muted`、`settings.muted_on`、`settings.ambient_volume`、`settings.quality`、`settings.quality_low/medium/high`。
- 译文沿用各语言既有术语（灵/Spirit/霊力、法宝/Artifact/法宝、词条/Affix/詞條等）；占位符 `{...}` 与 `%s/%d` 逐键对齐校验通过。

## 5. M7-3 配音管线试验（阻塞与结论）

### 5.1 调研结论（2026-12-22，云端 2C/4GB 无 GPU）

| 候选 | 许可 | 结论 | 原因 |
| --- | --- | --- | --- |
| myshell-ai/MeloTTS 0.1.1 | MIT | 不可用 | 依赖 `torch<2.0` / torchaudio / librosa 0.9.1，无 Python 3.12 cp312 wheel；本机 Python 3.12 装不上。 |
| rhasspy/piper 1.2.0（PyPI `piper-tts` 1.2.0） | MIT | **可用（试验路线）** | onnxruntime CPU；需 Python 3.10 venv（`piper-phonemize` 仅 cp39/310/311 轮子）。 |
| OHF-Voice/piper1-gpl（PyPI `piper-tts` ≥1.3.0） | GPL-3.0-or-later | **排除** | 按口径不用 GPL 新版。 |
| edge-tts / 在线 TTS / 付费 API | — | 排除 | 口径禁用在线与付费。 |

### 5.2 已跑通的占位样本

- 引擎：`piper-tts 1.2.0`（MIT，rhasspy/piper），onnxruntime CPU。
- 语音模型：`zh_CN-huayan-medium`（rhasspy/piper-voices，MIT），模型文件 63MB **不入库**，按命令下载到本地。
- 样本：`assets/audio/voice/voice_placeholder_01.wav`（22050 Hz / 单声道 / 16-bit / 2.694s），台词「占位语音，尚未配入对话。」
- 生成脚本：`tools/audio/generate_voice.py`（CLI：`--model/--text/--out/--length-scale`）。
- 台账：`docs/credits.csv` 登记 `voice_placeholder_01`，来源 HF 模型仓库、许可 MIT、署名 rhasspy/piper-voices。

复现命令（本机一次，引擎与模型不进工程）：

```bash
/usr/bin/python3.10 -m venv /tmp/piper-venv --without-pip
/usr/bin/python3.10 -m pip install --target=/tmp/piper-venv/lib/python3.10/site-packages "piper-tts==1.2.0"
# 下载模型 zh_CN-huayan-medium.onnx / .onnx.json（rhasspy/piper-voices，HF 仓库 zh/zh_CN/huayan/medium/）
PYTHONPATH=/tmp/piper-venv/lib/python3.10/site-packages /usr/bin/python3.10 \
    tools/audio/generate_voice.py --model /path/to/zh_CN-huayan-medium.onnx \
    --text "酒里有话，灯下有人。" --out assets/audio/voice/voice_placeholder_01.wav
```

未完成：角色分句、情绪/语速调节、对话管线接入、日/英占位语音；正式配音归 M7-3 后续阶段。占位样本不参与剧情对白播放。

## 6. 发行字体（M7 接入）

- 字体：霞鹜文楷 LXGW WenKai **Regular v1.530**，`assets/fonts/LXGWWenKai-Regular.ttf`（25.9MB）。
- 许可：SIL OFL 1.1；许可文本 `assets/fonts/OFL-1.1-LXGWWenKai.txt`；版权行 Copyright 2021-2026 LXGW，保留 Reserved Font Name「霞鹜 / LXGW」。
- 来源：https://github.com/lxgw/LxgwWenKai/releases/tag/v1.530
- 接入：`scripts/ui/ui_theme.gd` 三套候选字体首位指向内嵌字体；`res://` 资源走 ResourceLoader 导入资源加载，系统绝对路径走动态字体回退；headless 实测加载成功、含「醺」等中文字形。
- 台账：`docs/credits.csv` 已更新 `FONT_DEFAULT` 行（来源 URL / 作者 / SIL OFL 1.1 / 用途）。

## 7. 画质三档（M7-5）

| 档位 | 环境粒子 | 颗粒/宣纸纹 | 后处理系数 |
| --- | --- | --- | --- |
| low | 关 | 关 | 0.55 |
| medium | 0.85 | 默认 | 1.0 |
| high | 1.0 | 默认 | 1.0 |

- 存 `GameState.settings.quality_tier`，取值 `low/medium/high`；旧档缺省 `medium`，非法值回落 `medium`。
- 实现：`scripts/fx/atmosphere.gd` 的 `QUALITY_TABLE`；仅调参数/开关，沿用现有 atmosphere shader，未新增美术。
- 入口：暂停菜单「画质」下拉；四语键 `settings.quality / quality_low / quality_medium / quality_high`。

## 8. 截图清单（PNG 仅本地，不入 git）

目录绝对路径：`/home/user/Doubao/chats/38461253024314370/.work/cloud/wt-m7audio/xun/docs/qa/screenshots_m7/`

| 文件 | 内容 |
| --- | --- |
| 01_menu_zh.png | 主菜单（简中） |
| 02_menu_en.png | 主菜单（切英文） |
| 03_world.png | 大世界 |
| 04_pause_language.png | 暂停菜单：滤镜 / 语言 / 画质 / 主音量 / 静音 / 环境音量 |
| 05_battle.png | 普通战斗 |

截图由 `tests/capture_m7.gd` 经 `xvfb-run -a -s "-screen 0 1920x1080x24" --rendering-driver opengl3 --resolution 1920x1080` 生成；`.png` 与对应 `.import` 不纳入本次提交。

## 9. 缺口与 P2 遗留

1. **BGM 总量**：现 32 首 BGM（含本轮 16 首）；21 首分类口径（1 菜单 + 8 探索 + 8 Boss + 2 战斗 + 2 结局）内，结局曲仅 2 首占位、战斗轮换 2 首，正式配乐待后期替换。
2. **环境音**：8 条按区映射，单底噪层；多环境音叠加（1–2 层）未做。
3. **M7-3 配音**：仅 1 条中文占位样本，未接对话管线；日/英占位语音、情绪分句未做。
4. **M7-4 演出**：镜头推进、关键节点鼓点层、结局视听演出未做。
5. **M7-5 真机独显 60FPS**：未在真机/独显环境验证；云主机仅 headless/opengl3 跑通。
6. **区域映射口径**：当前按 `data/legacy/areas.csv` / 旧表预登记；待 M5 八区内容合入后需复核 area cue 与区域配置。
7. **BGM/SFX 独立音量条**：本轮提供主音量、环境音量、静音；BGM 与 SFX 独立滑条未做。
8. **语音模型与引擎不入库**：piper venv 在 `/tmp`，语音模型在本地目录；换机需按第 5.2 节命令重建。

## 10. 待哲确认项

1. 四语保留（已拍板 A）：en/ja/zh_TW 缺键已补齐；如某语种后续要下线，再单独移除入口与表。
2. 画质三档参数（low 后处理 0.55 / 粒子关；medium/high 差异仅粒子强度）是否符合预期，后续可按真机帧速再调。
3. 占位人声台词与音色（huayan-medium 女声）是否沿用；正式配音是否继续 piper 本地路线，还是留到发行前换商用录音。
4. 区域 cue 映射待 M5 八区内容合入后复核。
