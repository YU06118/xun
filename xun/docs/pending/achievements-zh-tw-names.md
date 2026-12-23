# 成就繁中名回填待处理

> 状态：待处理（登记 2026-12-23）
> 关联：`xun/docs/localization/STATUS.md`「待回填 / 待办」、`xun/docs/release/achievements_copy.md`、`xun/docs/localization/style_guide.md` §5.5

## 1. 问题描述

成就文案表里全部成就的繁体中文名都标为【待回填】，尚无来源；繁体中文术语表也缺（现仅有英日 `glossary_en_ja.md`）。按语言定版（2026-12-22），文本为四语（简体中文 / 繁体中文 / English / 日本語），成就名不得以简体名冒充繁中名。

## 2. 证据

- `xun/docs/release/achievements_copy.md`（2026-12-23 修订）：目标数 46 条成就，「繁体中文名」列均为【待回填】；语言口径写明「下表繁体中文名尚无来源，逐条如实标注【待回填】，不得以简体名冒充」
- `xun/docs/localization/STATUS.md`「待回填 / 待办」：「繁体中文术语表（现仅有英日 `glossary_en_ja.md`）；成就繁中名 45 条（见 `xun/docs/release/achievements_copy.md`）」——该行是 2026-12-22 登记口径；2026-12-23 定版总数改为 46 条，`xun/data/legacy/achievements.csv` 实测 46 条数据行
- `xun/docs/localization/style_guide.md` §5.5：以简体源文转繁为基础，须人工校对地区用词与字形，不得机器直转后不校；成就名等尚无繁中来源的文本标【待回填】

## 3. 处理方法

1. 先定繁体中文术语表（至少先定成就涉及的专名与常用词写法），补在 `localization/` 下；
2. 逐条按 `style_guide.md` §5.5 产成就繁中名：简体转繁为基础，人工校对地区用词与字形，专名写法与术语表一致（如「菸劇」保持不变）；
3. 回填 `achievements_copy.md` 繁体中文名列；同步 `localization/STATUS.md` 待办状态。

## 4. 验收标准

- 46 条成就都有确定的繁体中文名，表内无【待回填】；
- 经人工校对，与繁体中文术语表一致，不用简体名直填；
- `check_localization.py` 通过（若成就名入本地化表）。

## 5. 状态记录

- 2026-12-22：`localization/STATUS.md` 登记【待回填】。
- 2026-12-23：在本目录补登。