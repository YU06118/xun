# EXT-02 · 英日文界面与短文本本地化

- **任务分支**：`ext/l10n-en-ja`
- **目标**：补齐 `en_US` 与 `ja_JP` 两套本地化文本，覆盖现有 `zh_CN.csv` 的全部键，并给后续 M5/M6 扩写提供术语表与译法约束。对应 v1.3 任务书 M7“三语可切”的文本基础部分；本次只做本地化 CSV、术语文档与校验工具，不改语言切换代码。
- **依赖**：无。
- **必读**：
  - `xun/data/localization/zh_CN.csv`（输入，只读，不要改）
  - `xun/data/rules/rules.csv`、`xun/data/numbers/wines.csv` 等现有数据表（只读，用于人名、道具、规则名的一致性）
  - `xun/docs/handoff/specs/立项版v1.3_全文.txt`（世界观、规则名、职业名、结局名）
  - `xun/docs/plan/migration_v13_inventory.md`

## 允许修改 / 新增的路径

- `xun/data/localization/en_US.csv`（新增）
- `xun/data/localization/ja_JP.csv`（新增）
- `xun/docs/localization/**`（新增）
- `xun/tools/check_localization.py`（可选，新增）
- `DELIVERY_EXT-02.md`

**禁止修改**：`zh_CN.csv`、任何 `.gd`、现有数据表、`.import` 配置、测试目录已有文件、计划书原文。

## 交付物

1. **`xun/data/localization/en_US.csv`** 与 **`ja_JP.csv`**：
   - 列结构与 `zh_CN.csv` 完全一致（先读原表，保持表头和列数不变；不擅自加列）。
   - 键集合与 `zh_CN.csv` 100% 一致：不缺键、不多出键、顺序可一致便于 diff。
   - 翻译要求：简体中文原意准确；保留占位符（如 `{name}`、`%s`、`%d`）、颜色标签/方括号标记、数值与按键名；规则条件、数字阈值不得改。
   - 西文/日文标点规范；专名（人名、酒名、规则编号如 `R1-03`、境界名、职业名）采用下表术语表统一译法；日文汉字请用日文常用写法（不要直接照抄简体中文）。
   - 文本不能为空；如某行是调试键不需翻译，也保留原文并加简短说明在 glossary，不要删行。
   - UTF-8，无 BOM，CSV 引号转义正确（用 Python `csv` 模块生成/校验）。
2. **`xun/docs/localization/glossary_en_ja.md`**：术语表，至少覆盖：
   - 作品名《醺》（英文/日文创译名并保持全仓库一致）
   - 八区地名、主要 NPC 名、八主祟名、酒名（十种酒）、境界名（一酌～等）、流派（剑修/酒修/体修/旁门）、客座职业（百戏客/司烬客/隐藏职业拆戏人/熄炉人）、核心系统名（醉意、复苏度、祟醒、入戏/出戏、压祟句、行当、菸劇）
   - 规则编号、UI 页签（属性境界/任务/成就/图鉴/规矩）等固定译法。
   - 写明敬语/口吻：菸劇用古旧说书人口吻、系统提示简洁冷静、规则条文用不容置疑的禁令句式。
3. **`xun/docs/localization/style_guide.md`**：英/日文风格与长度约束（UI 按钮尽量短，避免溢出；规则文本不可意译掉惩罚条件；不能照搬旧版已删系统专名）。
4. **`xun/tools/check_localization.py`**：读取 `zh_CN.csv`、`en_US.csv`、`ja_JP.csv`，校验键集合一致、无空值、占位符集合一致、列数一致、CSV 可解析；输出 `L10N CHECK pass=N fail=M`，失败返回非零。把运行结果贴进交付说明。

## 验收标准

- 三表键集合完全相同（以脚本输出为准），无空缺/重复键。
- 占位符和数值/规则编号核对无误；抽检 20 条以上语义准确。
- 未修改 `zh_CN.csv` 和任何脚本。
- 只改了允许路径。

## 提交信息

- `git push origin HEAD:ext/l10n-en-ja`
- 交付说明：`DELIVERY_EXT-02.md` + 最终回复附 `check_localization.py` 输出摘要与缺失/存疑项（若有）。