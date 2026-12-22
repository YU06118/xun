# EXT-01 · M7 音频素材包

> **【已交付关闭 · 历史任务卡，勿按本文执行】** 本卡任务已交付并合入 `main`，任务分支与下文的 push 指令均已失效。文中口径已被《醺·游戏计划书》v1.15（含 2026-12-22 勘误注记）与作者 2026-12-22 八项定版取代；本文仅保留作交付追溯。现行口径：文本四语（简体中文/繁体中文/英文/日文）+ AI 配音三语（中文/英文/日文，繁体文本共用中文配音）；「夜渡留影」保留、v1.0 包含；BGM 目标 32 首；水墨分镜 46 帧；成就数以代码实测为准：45个（含四人同归，隐藏5）；商店文案按完整愿景写、未落地项标注开发中；docx 为导出件、md 为唯一源；QA/反馈截图移出主仓仅为方案、尚未执行。
>
> **与现行口径的冲突点（逐项）**：
> - **依据作废**：必读的 v1.3 任务书/立项全文已被计划书 v1.15 取代；`xun/docs/plan/migration_v13_inventory.md` 在仓库中已不存在，引用失效。
> - **BGM 数量作废**：文中「21 首（首版先 16 首）」为 v1.3 口径。现行目标为 **32 首**（计划书 §10.6，2026-12-22 定版）；本卡交付的 16 首只是首版素材包，不等于 32 首目标已完成，新增 11 首的类别分配见计划书 §10.6（方案）。
> - **场景分类过时**：文中 16 首的场景覆盖清单（古村白日/夜晚、酒肆、赶路等）与现行 §10.6 分类（主菜单 1 + 八区探索 8 + 八区 Boss 8 + 普通战斗 2 + 结局与片尾 2 + 新增 11）不一一对应，映射以现行 manifest 与计划书为准。
> - **配音不在本卡范围**：本卡只含 BGM/环境音/音效，未含配音素材；现行配音为 AI 三语（中文/英文/日文，繁体共用中文配音），不得据本卡认为配音已交付。
> - **验收数字为当时快照**：manifest 112 行、16/8/60/28 等为交付时数字；此后 manifest 已扩充（核查时约 131 条，新增 BGM、配音与破防音效未全登记），`xun/docs/audio/licenses.md` 需按现行 manifest 全量重写，勿以本卡数字核对现状。
> - **接线时态作废**：「音频代码接线由主线做」为任务期分工；接线现状以现行代码为准，本卡不回填。

- **任务分支**：`ext/audio-pack`
- **目标**：为《醺》准备首版可用的 BGM、环境音、战斗音效与 UI 音效素材，并附可核验的来源/授权清单。对应 v1.3 任务书 M7 的“21 首 BGM（首版先 16 首）、环境音分层、约 60 条战斗音效 + 28 条 UI 音效”中的**素材准备部分**；音频代码接线由主线做。
- **依赖**：无。可以现在独立做，不需要等主线 M3/M4。
- **必读**：
  - `xun/docs/handoff/specs/立项版v1.3_全文.txt`（重点看 §10 美术/音频相关章节、九、十章）
  - `xun/docs/handoff/specs/《醺》全量开发任务书（v1.3 立项版）.md` 第 3 节 M7 行
  - `xun/docs/plan/migration_v13_inventory.md` §4.16 M7 行
  - 现有工程风格：`xun/assets/`、`xun/scripts/autoload/audio_manager.gd`（只读，不要改）

## 允许修改 / 新增的路径

- `xun/assets/audio/**`（新增素材）
- `xun/docs/audio/**`（清单说明、授权清单、生成脚本说明）
- `xun/data/numbers/audio_manifest.csv`（新增表）
- `xun/tools/audio/**`（可选：生成/校验脚本）
- `DELIVERY_EXT-01.md`（交付说明，按 `SUBMISSION_TEMPLATE.md`）

**禁止修改**：任何 `.gd` 脚本（尤其 `audio_manager.gd`）、`project.godot`、现有 CSV、主线测试、`docs/handoff/specs/`。

## 交付物

1. **BGM 首版 16 首**（放 `xun/assets/audio/bgm/`）：至少覆盖主菜单、第一区古村白日/夜晚、酒肆、赶路、遭遇战、主祟战、酒窖/酿酒、渡口/水边、山林、祠堂/庙、悲凉/结局、商店/休息等场景。格式优先 `.ogg`（Godot 原生支持循环），也可 `.wav`；每首须为可循环的完整片段（建议 30–120 秒，循环点无爆音）。如果只能用程序化合成，也必须是有结构的音乐片段，不是单音哔声占位。
2. **环境音分层 8 条**（`xun/assets/audio/ambient/`）：夜色虫鸣、风过林、火塘/灯笼、远水/河面、酒肆人声底噪、雨、雷、庙堂空响等，可循环。
3. **战斗音效 ≥60 条**（`xun/assets/audio/sfx/battle/`）：普攻命中/挥空/暴击、受击、翻滚、喝酒、酒壶、灼烧、闪避、技能通用、压祟句、祟醒、Boss 阶段/倒地、拾取等；按 `audio_manifest.csv` 的 `id` 索引，可合理复用但总数 ≥60 条不同条目（同一文件可被多条引用时需在 manifest 注明）。
4. **UI 音效 ≥28 条**（`xun/assets/audio/sfx/ui/`）：面板开合、页签切换、按钮 hover/press、任务更新、规则收录、错误/成功、存档/读档、酿酒三段完美判定等。
5. **`xun/data/numbers/audio_manifest.csv`**：UTF-8 CSV，表头固定：
   `id,kind,file,title,loop,duration_sec,source,license,attribution,used_in,notes`
   - `kind` 取值：`bgm` / `ambient` / `sfx_battle` / `sfx_ui`
   - `file` 为相对 `xun/` 的路径（例如 `assets/audio/bgm/menu_theme.ogg`），必须真实存在
   - `loop` 用 `1`/`0`；`duration_sec` 填实测值
   - `source` 填 `generated`（自写脚本/生成工具）或实际来源站名+链接；`license` 必须写清（CC0 / CC-BY 4.0 / OFL / 自制免限制等），CC-BY 要填 `attribution`
6. **`xun/docs/audio/README.md`**：素材结构、命名、每类用途、哪些是最终版/可先试听版、循环设置建议、主线接线建议（`AudioManager` 需要新增的接口列出来即可，不要改它）。
7. **`xun/docs/audio/licenses.md`**：逐条列非自制素材的来源链接与许可原文要点；自制素材注明使用的工具/脚本路径。
8. 可选 **`xun/tools/audio/check_audio_manifest.py`**：只读检查 manifest 的 `file` 是否存在、时长列是否 >0、kind 是否合法、同 id 不重复，输出 `AUDIO CHECK pass=N fail=M`。推荐交付。

## 硬性要求

- **禁止盗用**：不得放商业游戏/影视/流行歌曲音频、不得用未授权下载站素材；只能自制（程序合成/文本生成工具）或 CC0/CC-BY/OFL 等允许再分发许可。每个非自制文件都必须在 licenses 中可追溯。
- 不得把“静音文件”或单纯日志文件改名充当音频；每个条目必须能播放并填真实时长。
- 不能完成的类别要如实列出缺口数量与原因，不得虚报总数。最低可合入门槛：manifest 检查 0 错，且 bgm ≥8、ambient ≥4、battle ≥30、ui ≥15 有真实音频；完整目标仍按 16/8/60/28 交付，差多少写清楚。
- 所有音频总提交体积尽量控制在 80MB 以内（优先 ogg 压缩，wav 仅短音效）。

## 验收标准（主线总审会复核）

- `audio_manifest.csv` 每一行的 `file` 存在且可被 Godot 识别/播放；id 唯一；kind/loop/license/source 字段无空缺。
- 随机抽听 BGM/环境音/SFX，符合“阴湿、克制、旧中式酒馆与规则怪谈”的氛围，不出现明显爆音或静音。
- 授权清单完整，无版权风险项。
- 只改了允许路径，没有修改主代码。

## 提交信息

- `git push origin HEAD:ext/audio-pack`
- 交付说明：`DELIVERY_EXT-01.md`（按模板），并在最终回复里列出实际数量（BGM / ambient / battle / ui）、缺口与检查命令结果。