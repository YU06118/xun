# 反馈截图移出主仓待处理

> 状态：待处理（登记 2026-12-23）
> 关联：`xun/docs/feedback/README.md`「截图移出主仓方案（2026-12-22 定版，迁移未执行）」、`xun/docs/qa/README.md` 证据存续说明

## 1. 问题描述

反馈截图与 QA 截图都放在主仓 `xun/docs/` 内，占文档区体积大头，克隆成本主要来自截图。方案 2026-12-22 已定版，但迁移未执行。

## 2. 证据（2026-12-23 对 origin/main `bc5e807` 实测）

- `xun/docs/feedback/screenshots/`：47 张，共 100.2 MB（`git ls-tree -r -l origin/main -- xun/docs/feedback/screenshots` 统计）
- `xun/docs/qa/` 下 PNG/JPG：172 张，共 262.3 MB（`git ls-tree -r -l origin/main -- xun/docs/qa` 统计）
- 方案与五步迁移步骤见 `xun/docs/feedback/README.md` 末尾「截图移出主仓方案」节

## 3. 处理方法

按 `feedback/README.md` 已定版方案执行（外链存储三选一：对象存储 / Release 附件 / LFS，【待定版】）：

1. 登记表生成：文件名 / 条目编号 / 大小 / SHA-256；
2. 上传并逐条验证外链可达；
3. md 内图片链接批量替换为外链、docx 重新导出；
4. 仓内删除截图，并在提交说明中指向登记表；
5. QA 截图同法处理（见 `../qa/README.md` 证据存续说明）。

迁移完成前，截图仍以仓内 `screenshots/` 为准；不得先删仓内图再补链接。

## 4. 验收标准

- 每张截图在登记表中有文件名、条目编号、大小、SHA-256、外链 URL
- 外链逐条可达，md 内图片链接全部改为外链，docx 重导后图片显示正常
- 仓内删除截图的提交说明指向登记表；QA 截图同法处理

## 5. 状态记录

- 2026-12-22：方案定版（`feedback/README.md`），迁移未执行。
- 2026-12-23：在本目录补登。