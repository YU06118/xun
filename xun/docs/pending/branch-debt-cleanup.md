# 《醺》分支债清理清单（审阅稿）

> 2026-12-23 只读核查。仓库 YU06118/xun，核查时 main 已由作者推至 `bc5e807`（v0.17 反馈归档），其父为 PR #6 合入的 `276e5db`。
> 远程分支共 **29 条（含 main）**，非 main 28 条。建议删除 **24 条**，保留 4 条（见 §4）。
> 本文档只列建议，不改仓库。作者审完后按 §5 操作。

## 1. 全部远程分支清单

关系口径：**已合入**＝头提交已在 main 历史中；**内容被覆盖**＝未合入但内容已被 main 更新版本取代；**独有**＝main 没有的内容。

| 分支 | 头 SHA | 最后更新 (CST) | 与 main 关系 | 建议处置 |
|---|---|---|---|---|
| main | bc5e807 | 12-23 12:49 | — | 保留 |
| feat/hd-pixel-art | 755211a | 12-23 10:13 | 已合入（PR #6） | **保留**（刚合入，留作回溯） |
| feat/v1.3-main | 71bd026 | 12-20 24:00 | 旧 Demo 基线 | **保留**（规矩：不动） |
| archive/v1.10-demo | 71bd026 | 12-20 24:00 | 与 v1.3-main 同头，旧 Demo 归档 | 保留（归档标记，可选删） |
| feat/docs-pending | 9b5f0fb | 12-23 00:24 | 独有（pending 目录 main 上不存在） | 先合入更新版再删，见 §3 |
| feat/ext02-l10n-22keys | 01dfebc | 12-22 15:44 | 内容被覆盖（引号 main 已全修） | 删，见 §2 |
| feat/story-names-v2 | f4cea9b | 12-23 00:46 | 已合入（PR #4） | 删 |
| feat/docs-audit-fix | f9fa712 | 12-22 21:41 | 已合入（PR #3） | 删 |
| feat/story-ch2-full | de7ca56 | 12-22 17:13 | 已合入（PR #2） | 删 |
| feat/story-ch1-full | cc85047 | 12-22 16:50 | 已合入（PR #1） | 删 |
| feat/v115-stamina | 8d71c1f | 12-22 17:05 | 已合入（经 hd-pixel-art） | 删 |
| feat/m4-6-equipment | 2277567 | 12-22 00:18 | 已合入 | 删 |
| probe/push-size | 20e5183 | 12-22 00:46 | 推送探针测试，无内容价值 | 删 |
| feat/m4-5-skills | 26b726f | 12-21 22:18 | 已合入 | 删 |
| ext/audio-pack | 4b61826 | 12-21 22:17 | 已合入 | 删 |
| ext/minigames | f02f519 | 12-21 22:11 | 已合入 | 删 |
| feat/m4-7-combat-formula | 69665a2 | 12-21 21:57 | 已合入 | 删 |
| ext/release-copy-qa | 2898789 | 12-21 21:53 | 已合入 | 删 |
| feat/v1.11-ya-mimi | 2883c84 | 12-21 19:04 | 已合入 | 删 |
| feat/m4-4-breakthrough | 4d6f6bd | 12-21 18:59 | 已合入 | 删 |
| docs/ext-handoff | 2d64000 | 12-21 17:40 | 已合入/被后续文档覆盖 | 删 |
| ext/l10n-en-ja | 560f936 | 12-21 17:25 | 已合入 | 删 |
| feat/m4-2-stats | b8f0690 | 12-21 17:26 | 已合入 | 删 |
| feat/m4-3-talent | 50aa8df | 12-21 17:23 | 已合入 | 删 |
| feat/m3c-brewing | b0646af | 12-21 17:09 | 已合入 | 删 |
| feat/m3b-revive-frenzy | 7204680 | 12-21 16:48 | 已合入 | 删 |
| feat/m4-1-realm | f2fc1ac | 12-21 16:27 | 已合入 | 删 |
| feat/v1.3-rules-baseline | a098418 | 12-21 15:53 | 已合入 | 删 |
| feat/m3-wine | 71bd026 | 12-20 24:00 | 与基线同头，无独有提交 | 删 |

注：12-21 的模块分支均按「实机交叉验证+复验后合 main」流程合入，头提交多为复验报告归档，内容已在 main。删除分支不删提交，合入历史仍在 main 中可查。

## 2. EXT-02 分支逐项（feat/ext02-l10n-22keys，01dfebc）

内容两件：
- `en_US.csv` 修 `talent.pick_to_replace` 一处引号转义：**已被 main 覆盖**。hd-pixel-art 分支 `21b9986` 修完全部 15 处并随 PR #6 合入，main 上 en 表解析正常、损坏清零。直接合此分支反而会把 en 表退回旧版，**不要合**。
- `xun/docs/localization/ext02_22keys_checklist.md` 22 键对照清单：main 上无此文件，是唯一独有价值，但属一次性核对记录，22 键译文早已在四语表中。建议：不保留；如想留档，把清单文件单独拷入 main 的 localization 目录后再删分支。

建议处置：**直接删除分支**（可选先拷清单）。

## 3. 待处理文档分支逐项（feat/docs-pending，9b5f0fb）

内容两件，main 上 `xun/docs/pending/` 目录**不存在**，属独有：
- `xun/docs/pending/README.md`：待处理文档目录说明，登记 Steam 无限延期、第3章暂停等事项。仍有价值，目录本身是作者要求新建的。
- `xun/docs/pending/en-us-quote-escaping.md`：15 处引号损坏逐键清单。问题已在 main 修完，清单作为问题记录可留，但状态必须更新为「已修复，PR #6 合入」，否则误导。

建议处置：**不要直接删**。先把 pending 目录以更新版合入 main（README 保留、引号文档标注已修复关闭、补登当前待办如截图移出/成就繁中名/触发接线复核），合入后删分支。此事可由 Moss 走 feat 分支执行，作者复验。

## 4. 不要删的分支

- `main`：主干。
- `feat/hd-pixel-art`（755211a）：刚经 PR #6 合入，按惯例保留回溯，待真机回归对照 4780/180/1764 通过后再议删除。
- `feat/v1.3-main`（71bd026）：规矩明确旧分支保持不动。
- `archive/v1.10-demo`（71bd026）：旧 Demo 归档标记，与 v1.3-main 同头；删了不丢内容，但归档语义消失，建议保留。

## 5. 作者操作步骤（审完后）

### 网页操作
打开 https://github.com/YU06118/xun/branches ，在「Your branches / All branches」里对建议删除的分支点垃圾桶图标。已合入分支会显示 Merged 标记，可放心删。

### 命令行（本地仓库目录）
```bash
git fetch --prune
# 批量删建议删除的 24 条（不含 docs-pending，待更新版合入后再删）
git push origin --delete \
  feat/ext02-l10n-22keys feat/story-names-v2 feat/docs-audit-fix \
  feat/story-ch2-full feat/story-ch1-full feat/v115-stamina \
  feat/m4-6-equipment probe/push-size feat/m4-5-skills \
  ext/audio-pack ext/minigames feat/m4-7-combat-formula \
  ext/release-copy-qa feat/v1.11-ya-mimi feat/m4-4-breakthrough \
  docs/ext-handoff ext/l10n-en-ja feat/m4-2-stats feat/m4-3-talent \
  feat/m3c-brewing feat/m3b-revive-frenzy feat/m4-1-realm \
  feat/v1.3-rules-baseline feat/m3-wine
# docs-pending 更新版合入 main 后再删：
# git push origin --delete feat/docs-pending
```

删前自查：`git branch -r --merged origin/main` 列出的即已合入分支，与上表对照一致再执行。删除远程分支不影响 main 历史，误删可在 GitHub 90 天内按头 SHA 恢复（上表已记录全部头 SHA）。
