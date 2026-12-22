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

## 11. v1.12 改版对照表与清理结果

- 权威依据：《醺·v1.12 第七章与第八章改版交接说明》、计划书 v1.12 §4.7、§4.8、§8.3、§10.6、§10.7、§13.5、附录 F。
- 同步范围：本轮只改活动数据表、释放文案、台账署名与校验；`docs/handoff/specs/` 原文与附录 F 历史版本记录（v1.7/v1.8 守门人·淮条目）按纪律保留，不回写。

### 11.1 第八章对照表

| 项目 | v1.11 旧口径 | v1.12 新口径 | 落地文件 |
| --- | --- | --- | --- |
| 章末 Boss | 上一世的自己（守门人·淮） | 问天·天门一目（主祟「问天」现形，聚成一只无脸的眼，不借任何人的模样） | `data/numbers/bosses.csv` b8、`data/numbers/enemy_tags.csv` b8 |
| 行当 | 守门人 | 守瞳人 | `data/rules/ghosts.csv` G8 |
| 忌讳 | 拆开纸鹤 | 闭眼对天门许愿 | `ghosts.csv` G8 taboo / taboo_event |
| 三件事 | 望乡台上香、放一只纸鹤、天门前供酒 | 望乡台上香、扶正倒悬宫殿三盏长明灯、天门前供酒 | `ghosts.csv` G8 action_1/2/3（纸鹤项 `release_crane` → `upright_lamps`） |
| 压祟句 | 天门前不说谎（5 秒不能复制流派与残酿） | 只答所问，不答所求（5 秒不能涂改规则簿与改写答案） | `ghosts.csv` G8 press_line / press_effect |
| Boss 掉落 | 上一世的旧物 | 问天眼核、浮生钱、概率掉法宝「天门瞳」 | `data/numbers/loot.csv`：`wentian_yanhe`（问天眼核）、`tianmen_tong`（天门瞳） |
| R8-01 提示与破法 | 无脸引路人提示；石阶可留纸鹤标记 | 扫阶人提示；石阶可留酒渍或刻痕标记 | `data/rules/rules.csv` R8-01 |
| R8-02 提示与叙事 | 枯禅问答；旧影是上一世想醒的人 | 问碑翁提醒；旧影是上一世留在石阶上的旧影，不是第二个残魂 | `rules.csv` R8-02 |
| 第八章 NPC | 无脸引路人、枯禅、道侣残影、醒者残影 | 扫阶人「无名」、问碑翁、道侣残影、醒者残影 | 数据表无旧 NPC 登记；文案口径按上表 |

保留项：BGM 仍为《天门一目》；主祟「问天」、残酿「问天酿」、天门问答、四结局与二周目真结局不变。

### 11.2 第七章与雅咪口径

| 项目 | v1.12 口径 | 落地情况 |
| --- | --- | --- |
| 第七章 Boss | 双 Boss：梦外大将 → 淮（章末终章 Boss，出场/身份/阶段/招式/数值/掉落/演出全部占位，待《第七章章末 Boss 设定集》） | 未新增淮的战斗节点、数值或曲目；梦外大将既有曲目与数据未动 |
| 淮署名 | 第 7 章章末终章 Boss（占位），不再写第 8 章守门人 | `docs/release/CREDITS.txt`、`docs/release/credits_and_notices.md` 逐人贡献行已改；合并署名行「鸣、兰、淮、雅」保留 |
| 雅咪刷新 | 全地图低概率随机：每次检查 3%、每 90 秒检查一次、冷却 60 秒、无保底、不固定土地庙 | `scripts/systems/ya_mimi_system.gd` 复核已是该口径（`spawn_rate 0.03` / `explore_check_interval_sec 90` / `check_cooldown_sec 60`，无保底字段），未改代码 |

### 11.3 音频与素材核对

- 第八区探索曲 `bgm_area08_pass`、Boss 曲 `bgm_boss_area08` 的 cue 名、文件名、标题与备注均不含旧 Boss 名（守门人/上一世），按口径无需重命名；`audio_cues.csv`、`audio_manifest.csv`、`docs/credits.csv`、`tools/audio/generate_audio.py` 无旧词命中。
- 第八章未新增占位 BGM / 音效；第七章淮不编曲目。

### 11.4 旧词残留 grep 结果

检索词：守门人、纸鹤、无脸引路人、枯禅、天门前不说谎、上一世的自己、复制流派、借淮、折鹤、守门人·淮。

- 活动代码 / 数据表 / 台账 / 释放文案：**0 命中**。
- 保留命中 1 处：`rules.csv` R8-04 规则原文「天门前不说谎」。按 v1.12 §4.8 与交接说明 3.3，R8-04 半真规则原文仍是「天门前不说谎」（天门问答如实回答）；被替换的只是行当压祟句「只答所问，不答所求」，故此条不改。
- 历史保留：`docs/handoff/specs/` 立项任务书、`docs/qa/crosscheck_ya_mimi.md`、`docs/qa/ya_mimi.md`、`docs/handoff/EXT-04_release_copy_qa.md` 内旧词为基线历史记录，按纪律不回写。

### 11.5 本轮校验数字（v1.12 同步后）

| 校验 | 结果 |
| --- | --- |
| validate_data.py | pass=126 fail=0 |
| validate_data.gd | pass=66 fail=0 |
| check_localization.py | pass=1084 fail=0 |
| validate_credits.py | pass=192 fail=0 warn=0 |
| check_audio_manifest.py | pass=129 fail=0 |
| test_m7_audio.gd / test_m7_l10n.gd | 90/0、33/0 |
| 全量回归 run_reg.sh | total_pass=1577 total_fail=0 script_error=0 |

### 11.6 v1.13 增补同步（弹反清零 · 格挡口径 · 空中翻滚）

- 权威依据：计划书 v1.13 §4.10、§6.2（R6-02 破法）、§4.11 动作系统、§9.8；《醺·v1.13 第七章与第八章改版交接说明》。第七/八章与雅咪口径与 v1.12 相同，本轮不变；v1.13 取代 v1.12 为唯一权威。

| 项目 | v1.12/旧口径 | v1.13 口径 | 落地文件 |
| --- | --- | --- | --- |
| 防御动作术语 | 弹反（独立派生反馈） | 格挡：防御类动作统一为格挡一种，不另做派生 | `data/numbers/monsters.csv`、`data/numbers/enemy_tags.csv`、`data/numbers/audio_manifest.csv`、`docs/credits.csv`、`tools/audio/generate_audio.py`、`docs/audio/README.md` |
| 无名剑客弱点 | 容易被弹反 | 容易被格挡 | `monsters.csv` m6_4、`enemy_tags.csv` m6_4 |
| R6-02 破法 | 格挡可硬吃一次 | 鼓响时继续向前、停步面朝前或侧闪，或按住格挡键正面挡下这一次冲锋 | `data/rules/rules.csv` R6-02 break_hint |
| parry 素材台账 | 标题「弹反」、used_in「弹反」 | 标题「格挡·锐响」、used_in「格挡」；id `sfx_battle_parry` 与 `parry.wav` 文件名保留，未删素材、未新增曲目 | `audio_manifest.csv`、`docs/credits.csv`、`generate_audio.py` |
| 既有格挡素材 | `sfx_battle_block` / `block.wav` | 不动，保留为格挡正面反馈 | `audio_manifest.csv`、`docs/credits.csv` |
| 音频 README 覆盖场景 | 格挡/弹反/破防 | 格挡/破防；战斗反馈补「空中翻滚」 | `docs/audio/README.md` |
| 版本号表述 | README v1.11、CREDITS.txt v1.12 | v1.13 空中翻滚与通用格挡版 | `README.md`、`docs/release/CREDITS.txt` |

- 旧词残留：活动代码 / 数据表 / 台账 / README / 释放文案中「弹反」**0 命中**；「格挡可硬吃一次」**0 命中**。历史 `docs/handoff/specs/` 与旧 QA 记录按纪律不回写；`release_checklist.txt`、`achievements_copy.md`、`credits_and_notices.md` 内 v1.11 字样为 E7 历史署名/出处引用，保留。
- 未纳入本 commit：`block` 输入动作注册（键鼠左 Shift / 手柄 LB）、手柄大招改 R3（按下右摇杆）、空中翻滚逻辑实现，属动作模块范围；本 commit 只同步文本、台账与 README 描述，不新增曲目。
- 本轮校验数字（v1.13 同步后）：

| 校验 | 结果 |
| --- | --- |
| validate_data.py | pass=126 fail=0 |
| validate_data.gd | pass=66 fail=0 |
| check_localization.py | pass=1084 fail=0 |
| validate_credits.py | pass=192 fail=0 warn=0 |
| check_audio_manifest.py | pass=129 fail=0 |
| test_m7_audio.gd / test_m7_l10n.gd | 90/0、33/0 |
| 全量回归 run_reg.sh | total_pass=1577 total_fail=0 script_error=0 |
