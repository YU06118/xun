# 交付说明 · EXT-02

> **【归档 · 历史交付说明，勿作现状依据】** 本说明对应的 EXT 任务已交付并**已合并入 `main`**；下文「未 push / 未合并 / 等待总审」等说法均已作废。文中数量、校验输出与「需要主线接线」清单均为交付当时快照，**接线清单不再是待办清单**——是否已接线、现状如何，以现行代码、计划书 v1.15（含 2026-12-22 勘误注记）与后续 QA 报告为准，本文件不回填。正文保留作追溯。
>
> **状态注记**：
> - 85 键 / `L10N CHECK pass=444` 为交付时快照；现行文本**四语**（简繁英日，核查时 346 键），繁体不在本交付内，AI 配音三语（中/英/日，繁体共用中文配音）亦不在本交付内。
> - 「三语可切 / 语言切换接三语」的接线说法作废，现行按四语文本接线；`brew.ferment_day_suffix` 的 85/86 键之争为当时基线问题，已过时。
> - 本地化现状另有未关闭项：`en_US` 约 14 处 CSV 引号转义损坏、22 键修复在 feat 分支待复验（2026-12-22 核查），「全绿」结论不成立，勿引用本文自检表作现状保证。

- 任务编号 / 名称：EXT-02 · 英日文界面与短文本本地化
- 外部 Agent 标识：ext02-l10n
- 分支：ext/l10n-en-ja
- 基于的提交：4d0db8d（docs/ext-handoff 与 ext/l10n-en-ja 的共同基线）
- 最终提交：见本分支 HEAD（本文件随交付一并提交）
- 是否已 push：是（GitHub MCP 写入 API 全量返回 403 集成权限不足，经 team-lead 授权改用 git 提交，已 push 到 ext/l10n-en-ja；未 force push、未改 main）

## 1. 交付文件清单

| 路径 | 新增/修改 | 说明 |
| --- | --- | --- |
| `xun/data/localization/en_US.csv` | 新增 | 英文译文，85 键，key,text 两列，UTF-8 无 BOM |
| `xun/data/localization/ja_JP.csv` | 新增 | 日文译文，85 键，key,text 两列，UTF-8 无 BOM |
| `xun/docs/localization/glossary_en_ja.md` | 新增 | 英日术语表：作品名、八区、NPC、八主祟、十酒、境界、流派/客座职业、核心系统、规则编号、UI 页签、口吻 |
| `xun/docs/localization/style_guide.md` | 新增 | 英/日风格、长度约束、禁令句式、占位符与已删系统边界 |
| `xun/tools/check_localization.py` | 新增 | 纯标准库校验脚本，无注释 |
| `DELIVERY_EXT-02.md` | 新增 | 本交付说明 |

## 2. 对照验收标准逐条自检

| 验收项 | 结果（通过/未通过/部分） | 证据路径或测试名 |
| --- | --- | --- |
| 三表键集合完全相同、无空缺/重复键 | 通过 | `check_localization.py`：key set / order / duplicate 检查；85 键一致 |
| 键顺序与 zh_CN.csv 一致 | 通过 | `check_localization.py`：key order 检查 |
| 占位符与数值/规则编号核对无误 | 通过 | `check_localization.py`：placeholder 集合检查（`{total}`、`{collected}` 原样保留） |
| 无空值 | 通过 | `check_localization.py`：empty text 检查 |
| 列结构一致（key,text 两列） | 通过 | `check_localization.py`：header 与 column count 检查 |
| CSV 可解析、UTF-8 无 BOM | 通过 | Python csv 生成/校验；读取字节确认首字节为 `key,`、换行 LF（与仓库 zh_CN.csv blob 一致，无 EF BB BF） |
| 抽检 20 条以上语义准确 | 通过 | 85 条逐条对照简体原文翻译；专名按 glossary 统一；规则/提示按口吻分档 |
| 未修改 zh_CN.csv 和任何脚本 | 通过 | 仅新增允许路径；未触碰 zh_CN.csv、任何 .gd、现有数据表、.import、测试目录、计划书原文 |
| 只改了允许路径 | 通过 | 交付清单 6 项均在任务卡允许范围内 |
| 代码中无注释 | 通过 | `check_localization.py` 无任何注释行 |

## 3. 执行的验证命令与结果

- 命令：`python xun/tools/check_localization.py`（在仓库根执行，脚本按自身路径定位 `xun/data/localization`）
- 结果：
  ```
  L10N CHECK pass=444 fail=0
  ```
  退出码 0。
- 生成方式：临时目录（系统临时目录，未提交）用 Python 3.13 读取分支基线 `zh_CN.csv` 与英/日映射生成两表，先校验键集合/占位符，再由最终校验脚本复核。
- 说明：本地 Write 工具写入曾带 UTF-8 BOM，已剥离后复测通过；提交内容无 BOM、LF 换行，与仓库 zh_CN.csv blob 一致。

## 4. 与计划书或任务卡的偏差 / 未完成项

- **键数口径**：任务卡/交接消息写「74 键」，交接消息又称 ref=main 为输入。实测：`main` 的 `zh_CN.csv` 有 86 键，本交付分支基线 `4d0db8d` 的 `zh_CN.csv` 有 85 键（缺 `brew.ferment_day_suffix`）。因交付物落在 `ext/l10n-en-ja`，校验脚本以同目录 zh_CN.csv 为准，且禁止改动 zh_CN.csv，故 en/ja 以分支的 85 键为准，保证三表键集合完全一致、脚本通过。若主线希望纳入 main 独有的 `brew.ferment_day_suffix`，需主线在 zh_CN.csv 与 en/ja 三表同步补键后复跑校验。
- **提交方式**：GitHub MCP 的 `create_or_update_file` 与 `push_files` 均返回 `403 Resource not accessible by integration`（集成 token 缺 contents 写权限），读正常。经 team-lead 授权改用 git（绕过代理）完成提交。
- 客座职业「百戏客 / 司烬客 / 拆戏人 / 熄炉人」在 `立项版v1.3_全文.txt`、rules.csv、wines.csv 中均未出现（搜索无结果），已在 glossary 给出暂定译法并标注「待主线核对」；这些词未进入 zh_CN.csv 的键，故不影响本次 CSV 交付。
- 日文汉字按日文常用写法处理（如 压→圧、酿→醸、醉→酔、复→復），与简体字面不同属正常译法。
- 未做语言切换代码接线（任务卡明确本次只做文本/术语/校验工具）。

## 5. 需要主线接线的事项

- 将 `en_US.csv`、`ja_JP.csv` 纳入运行时本地化加载（DataTables 单例），与 `zh_CN.csv` 并列为可选语言；按 M7「三语可切」验收。
- 若采用 main 的 86 键口径，需把 `brew.ferment_day_suffix` 同步补入三表（含分支 zh_CN.csv），再复跑 `check_localization.py`。
- 语言切换 UI 与设置项「语言」需接三语；日文专名读音标注仅在首次出现时显示，需 UI 支持。
- 后续 M5/M6 新增文本键时，同步扩充三表并运行 `check_localization.py`，保持键集合一致。
- `ghost.retort_l1`、`ghost.frenzy_line`、`ghost.hidden_found` 为菸劇台词，需配音脚本按 glossary 口吻（古旧说书人）校读；日文读音建议由母语配音确认。
- HUD 超长标签（如 Intoxication / 属性・境界）请 UI 侧确认是否在目标宽度内；必要时用缩写（Intox.）并同步回改 CSV。
