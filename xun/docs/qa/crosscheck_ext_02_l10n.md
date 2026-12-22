# EXT-02「英日本地化」只读交叉验证报告

> **历史横幅（2026-12-22 加）**：本文是 2026-12-21、85 键时代的验证快照，结论与数字（85 键、`pass=444`、22 键缺口）**不代表当前状态**。现行状态：四语 346 键，`en_US` 约 14 处引号转义损坏未修，修复分支 `feat/ext02-l10n-22keys` @ `01dfebc`（修 1 处）待复验——见 `xun/docs/localization/STATUS.md`。注意同名不同义：本文「22 键」是 85→107 键时代的旧缺口清单，与当前修复分支名中的 22keys 不是一回事。本文当年已警告 CSV 引号转义风险（见正文），该风险现已实际发生，规则已补入 `style_guide.md`。正文保留原文，不回改。

- 验证对象：分支 `origin/ext/l10n-en-ja`，提交 `560f936`（基于 `4d0db8d`，单提交，508 行新增 / 0 删除）
- 验证方式：只读 `git diff/show/cat-file` + Python `csv` 模块解析快照；未做任何 git 写操作，未修改主线工作树与其它 worktree
- 快照目录：`...\agents\o_000DhNERn1g\work\snapshots\ext_02_l10n`
- 证据目录：`...\agents\o_000DhNERn1g\work\reports\ext_xc_evidence\ext_02\`
- 验证时间：2026-12-21（UTC+8）

## 1. 总体结论

**通过（可进入下一阶段），无 P0、无 P1；遗留 7 项 P2 文档/措辞/缺口类事项。**

- 三表（基线 zh_CN 85 键 / en_US 85 键 / ja_JP 85 键）键集合完全一致，无缺失、无多余、无重复键，顺序一致；无空文本；占位符逐键对齐。
- 改动范围全部落在任务卡允许路径内；`zh_CN.csv`、任何 `.gd`、现有数据表、`.import`、测试目录均未被修改（diff 0 行）。
- 校验脚本 `check_localization.py` 在快照目录实际运行通过：`L10N CHECK pass=444 fail=0`，退出码 0，与交付说明声明一致；脚本仅依赖 Python 标准库。
- 与当前主线最新 `zh_CN.csv`（107 键）对照，有 22 个主线新增键英日尚未翻译；按任务约定记为 P2 缺口，不算阻断。

## 2. 改动范围合规表

`git diff --name-only 4d0db8d..560f936` 结果共 6 个文件：

| 变更文件 | 任务卡允许路径 | 判定 |
| --- | --- | --- |
| `DELIVERY_EXT-02.md` | `DELIVERY_EXT-02.md` | 合规 |
| `xun/data/localization/en_US.csv` | `xun/data/localization/en_US.csv`（新增） | 合规 |
| `xun/data/localization/ja_JP.csv` | `xun/data/localization/ja_JP.csv`（新增） | 合规 |
| `xun/docs/localization/glossary_en_ja.md` | `xun/docs/localization/**`（新增） | 合规 |
| `xun/docs/localization/style_guide.md` | `xun/docs/localization/**`（新增） | 合规 |
| `xun/tools/check_localization.py` | `xun/tools/check_localization.py`（可选新增） | 合规 |

禁止项核查：

- `xun/data/localization/zh_CN.csv` 在 `4d0db8d..560f936` 区间 diff 行数为 0（未改）。
- 无 `.gd`、无 `data/**` 数据表、无 `.import`、无测试目录文件、无计划书原文被纳入变更。
- 提交元数据：`560f936 feat(ext-02): en_US ja_JP localization, glossary, style guide and check tool`，父提交即 `4d0db8d`。

## 3. CSV 结构与键集合对比

基准为快照内分支基线 `zh_CN.csv`（`4d0db8d`）；另取主线最新 `zh_CN.csv`（`8fde131`，107 键）做 P2 缺口对照。

| 表 | 表头 | 数据行 | 键数 | 重复键 | 空文本 | 列数异常行 | BOM | 提交 blob 换行 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| zh_CN.csv（基线） | `key,text` | 85 | 85 | 无 | 无 | 无 | 无 | LF（CR=0） |
| en_US.csv | `key,text` | 85 | 85 | 无 | 无 | 无 | 无 | LF（CR=0） |
| ja_JP.csv | `key,text` | 85 | 85 | 无 | 无 | 无 | 无 | LF（CR=0） |
| zh_CN.csv（main 8fde131，参考） | `key,text` | 107 | 107 | 无 | 无 | 无 | 无 | LF |

键集合 diff（Python `set` 比对）：

| 比对 | 缺失 | 多余 |
| --- | --- | --- |
| 基线 zh vs en | 无 | 无 |
| 基线 zh vs ja | 无 | 无 |
| en vs ja | 无 | 无 |

- 键顺序：en、ja 与基线 zh 逐键顺序一致（`order_en_match=True`，`order_ja_match=True`）。
- 占位符：全表仅 `rulebook.rules_summary` 含占位符 `{total}`、`{collected}`；en/ja 两表该键占位符集合与 zh 完全一致，无缺失、无新增、无改序（`placeholder_mismatch=[]`）。
- 中文残留：en_US.csv 内 CJK 字符数为 0；ja_JP.csv 内汉字均为日文常用字形（圧/醸/霊/復/酔/図/実/務/動/収/壇/塵/帳/捗/撃/敗/済/減/甦/級/終/績/落/跡/遵/鑑/階/際/隠/顔/験 等），未检出照抄简体的残留字形（唯一命中「火」日中同形，不计问题）。
- 编码：两表提交 blob 首字节为 `6B 65 79 2C`（`key,`），无 UTF-8 BOM；快照落盘文件为 CRLF 是快照导出转换所致，提交内容为 LF，与交付说明一致。

## 4. 主线新增键缺口（P2，按约定不阻断）

主线最新 `zh_CN.csv` 107 键中，以下 22 键 en/ja 尚未翻译（基线之后 M3c/M4-2/M4-3 引入）：

```
brew.ferment_day_suffix
panel.tab_talent
talent.available
talent.confirm
talent.confirmed
talent.give_wangsan
talent.hint
talent.pick_to_replace
talent.reason_add_already_selected
talent.reason_already_selected
talent.reason_locked
talent.reason_no_wangsan
talent.reason_not_full
talent.reason_remove_not_selected
talent.reason_same_talent
talent.reason_slots_full
talent.reason_unknown
talent.replace
talent.select
talent.slot
talent.unselect
talent.wangsan
```

说明：v1.11 雅咪模块拟新增的 3 语 10 键尚未进入 main，不在本次比对范围。

## 5. 校验脚本运行记录

脚本路径：`xun/tools/check_localization.py`（快照内）。

- 依赖核查：`import csv / re / sys / pathlib`，全部 Python 标准库；无网络调用；无命令行参数，基准路径按脚本自身位置写死为 `../data/localization`。
- 运行目录：快照 `xun/tools/`（脚本自动定位同目录上级 `data/localization`）。
- 实际输出（退出码 0）：

```
L10N CHECK pass=444 fail=0
```

- 与交付说明第 3 节声明的 `pass=444 fail=0` 一致；脚本检查项覆盖：表头列数与列名、列数一致性、重复键、空文本、键集合一致、键顺序一致、逐键占位符集合一致。
- 脚本未覆盖：运行时 Godot 加载行为、CSV 引号转义在引擎侧的解析（本次由 Python `csv` 模块复核可解析）。

## 6. 译文抽样评价

抽样方法：en/ja 各抽 10 条，覆盖 HUD、台词、客座职业、酿酒流程、属性洗点、页签、规则汇总；判断标准为语义准确、规则条件/数值无丢失、专名与 glossary 一致、语气分档正确。不要求母语级完美。

### 6.1 英文抽样（10 条）

| key | zh 原文 | en 译文 | 评价 |
| --- | --- | --- | --- |
| `hud.mp` | 灵力 | Spirit | 可用；Spirit 语义偏泛，未与「灵」强绑定，P2 措辞 |
| `ghost.retort_l1` | 瞧你这样，稳得很，什么事都不会出。 | Look at you, steady as can be. Nothing's going to happen. | 反讽语气到位，符合菸劇说书人毒舌口吻，通过 |
| `trial.fire` | 吞火戏 | Fire-Swallowing Play | 与「戏」字对应，通过 |
| `brew.page_result` | 出酒 | Bottling | 略有偏移：出酒是取酒出坛，Bottling 偏装瓶；P2 措辞 |
| `brew.trial_note` | 同一配方试错两次后自动记下 | A recipe is recorded automatically after two failed attempts. | 语义保留；「同一配方」限定未显译，P2 |
| `attr.wash` | 洗点（洗尘丹） | Respec (Cleansing Pill) | 术语对应准确，通过 |
| `attr.wash_no_points` | 尚未加点，无需洗点 | No points allocated yet - nothing to reset. | 语义完整，通过 |
| `attr.group_adv` | 进阶属性 | Advanced Stats | 与 glossary 一致，通过 |
| `ghost.role_claim` | 领行当 | Claim Role | 字面准确，可用；P2 措辞 |
| `rulebook.rules_summary` | 本区规矩 · 共 {total} 条 · 已收录 {collected} 条 | Rules in this area - {total} total - {collected} collected | 占位符保留，通过 |

英文结论：10 条语义均可用于 UI；无串键、无截断、无规则条件丢失。

### 6.2 日文抽样（10 条）

| key | zh 原文 | ja 译文 | 评价 |
| --- | --- | --- | --- |
| `hud.mp` | 灵力 | 霊力 | 日文常用写法，通过 |
| `ghost.retort_l1` | 瞧你这样，稳得很，什么事都不会出。 | 見たところ、いたって落ち着いてるな。何事も起きやしねえ。 | 常体＋皮肉，符合菸劇口吻，通过 |
| `trial.face` | 无面戏 | 顔無し芝居 | 对应准确，通过 |
| `brew.page_result` | 出酒 | 出酒 | 同形保留，通过 |
| `brew.quality_common` | 普通 | 並 | 「並」偏中等/普通，可接受；P2 措辞 |
| `ghost.role_claim` | 领行当 | 役回りを得る | 略生硬；自然说法「役回りを名乗る」，P2 |
| `attr.wash` | 洗点（洗尘丹） | 振り直し（洗塵丹） | 术语对应准确，通过 |
| `attr.group_adv` | 进阶属性 | 上級属性 | 与 glossary 一致，通过 |
| `brew.reason_unknown_wine` | 此酒不能自酿 | この酒は自醸できない。 | 「自醸」为罕用词，标准说法「自家醸造」；P2 |
| `rulebook.rules_summary` | 本区规矩 · 共 {total} 条 · 已收录 {collected} 条 | この区域の掟 - 全 {total} 条 - 収録済み {collected} 条 | 占位符保留；分隔用半角连字符，style guide 要求日文用全角「・」，P2 标点 |

日文结论：10 条语义均可用于 UI；汉字为日文常用字形，无照抄简体；无串键、无截断。

## 7. 术语表 / 风格指南一致性核查

- `glossary_en_ja.md` 存在，覆盖：作品名《醺》、八区地名、八主祟/八残酿/八行当、十种酒、境界、流派与客座职业、核心系统名、规则编号、UI 页签与按钮、占位符与数值。
- 与 CSV 用法抽核一致：醉意 Intoxication/酔意、压祟句 Blight-Press Line/圧祟句、行当 Role/役回り、残酿技 Remnant Art/残醸技、复苏 Revival/復甦、规矩簿 Rulebook/掟帳、火候 Heat/火加減、属性分组 Base/Advanced/Special Stats 与 基礎/上級/特色属性，CSV 译名与 glossary 表逐项吻合。
- `style_guide.md` 存在，含通用原则、长度约束表、英译风格、日译风格、已删系统边界（序列/源质/魔药/塔罗/轮回等不得出现）、一致性检查命令。
- 边界核查：en/ja CSV 未出现序列、途径、源质、魔药、塔罗、轮回等已删系统专名。
- 缺口：glossary 未收录主要 NPC 人名（`npcs.csv`：陈老栓、老周、青阳子、白五、阿寿）的英日译法；任务卡要求 glossary 覆盖「主要 NPC 名」，记 P2。

## 8. 交付说明真实性核查

`DELIVERY_EXT-02.md` 逐条核对：

| 交付说明声明 | 核查结果 |
| --- | --- |
| en_US / ja_JP 各 85 键，`key,text` 两列，UTF-8 无 BOM | 属实（85/85，表头一致，无 BOM） |
| check 输出 `pass=444 fail=0`，退出码 0 | 属实，本次复跑结果一致 |
| 提交内容 LF 换行、无 BOM，与 zh_CN blob 一致 | 属实（blob CR=0，首字节 `key,`） |
| 未修改 zh_CN.csv、任何 `.gd`、现有数据表、`.import`、测试目录、计划书原文 | 属实（diff 0 行，6 文件均在允许路径） |
| 脚本无任何注释行 | 属实（`check_localization.py` 内无 `#` 注释） |
| 客座职业译名暂定并标注「待主线核对」 | 属实（glossary 百戏客/司烬客/拆戏人/熄炉人行均带「待主线核对」备注） |
| 第 4 节：main 当时 86 键、缺 `brew.ferment_day_suffix` | 口径已过时：当前 main 为 107 键，缺口清单扩为 22 键（见第 4 节）；该条属交付时点快照，建议刷新说明 |

## 9. 问题清单

### P0（阻断）

无。

### P1（应修复后合入）

无。

### P2（不阻断，建议后续处理）

1. **主线新增 22 键未翻译**：见第 4 节清单；后续 M5/M6 扩写时需同步补三表并复跑 `check_localization.py`。
2. **glossary 缺主要 NPC 人名译法**：陈老栓、老周、青阳子、白五、阿寿未列入术语表；建议补英日译名与读音标注。
3. **交付说明主线键数口径过时**：`DELIVERY_EXT-02.md` 第 4 节写 main 86 键，当前 main 107 键；建议在合入前刷新该段与缺口清单。
4. **EN 措辞 nit**：
   - `hud.mp` Spirit 译「灵力」偏泛；
   - `brew.page_result` Bottling 对「出酒」略有偏移；
   - `brew.trial_note` 未显译「同一配方」限定。
5. **JA 措辞 nit**：
   - `brew.quality_common` 「並」对「普通」，可接受；
   - `ghost.role_claim` 「役回りを得る」略生硬，宜「役回りを名乗る」；
   - `brew.reason_unknown_wine` 「自醸」罕用，宜「自家醸造」；
   - `rulebook.rules_summary` 日文分隔用半角 `-`，与 style guide 全角「・」要求不一致。
6. **长度边界**：`panel.tab_attr` 英文 `Attributes & Realm` 共 18 字符，贴 style guide 页签 ≤18 上限；HUD 超长标签（Intoxication 等）需 UI 侧在目标宽度实测，交付说明第 5 节已自提醒。
7. **范围外事项（任务卡明确本次不做）**：语言切换代码接线、运行时三表加载、日文专名读音标注 UI；均留待 M7。

## 10. 未验证事项

- 未在 Godot 引擎内实际加载三表验证运行时表现；CSV 可解析性、键/占位符一致性由 Python `csv` 模块与校验脚本复核。
- 英文/日文译文母语自然度未经母语者审读；本次判断基于语义准确性、术语一致性与口吻分档。
- v1.11 雅咪模块 3 语 10 键尚未进入 main，未纳入本次比对。
- 校验脚本未检查 CSV 字段内引号转义在引擎侧的实际解析；本次仅确认 Python `csv` 解析无异常、列数一致。
- 未核对外部分支相对 `origin/main` 的最新推送状态（本次以本地 `560f936` 提交快照为准）。

## 11. 证据文件

| 文件 | 内容 |
| --- | --- |
| `ext_xc_evidence/ext_02/scope.txt` | git 变更文件清单、`show --stat`、zh_CN.csv diff 行数 |
| `ext_xc_evidence/ext_02/analysis.json` | 三表结构/键集合/占位符/中文残留机器比对原始结果 |
| `ext_xc_evidence/ext_02/analysis_summary.txt` | 上述结果可读摘要 |
| `ext_xc_evidence/ext_02/check_run_output.txt` | `check_localization.py` 实际运行输出与退出码 |
| `ext_xc_evidence/ext_02/analyze.py` | 本次比对所用 Python 脚本（只读） |
