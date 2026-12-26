# 给 AI Agent 的入口说明

任何 AI Agent 在本仓库干活之前，先读这一页，不用等用户提醒。

## 干活前先读技能库

1. 先读 [`skills/README.md`](skills/README.md) 索引，看清有哪些技能、各自什么时候用。
2. 按任务类型，读对应目录下的 `SKILL.md`，按里面的流程做，不要凭记忆自由发挥。
3. 任务不属于下面任何一类时，也先扫一遍索引再动手。

| 任务类型 | 先读 |
|---|---|
| CI 失败、检查红叉 | [`skills/github_ci_fix/SKILL.md`](skills/github_ci_fix/SKILL.md) |
| 处理 PR 评审意见 | [`skills/github_review_comments/SKILL.md`](skills/github_review_comments/SKILL.md) |
| 部署个人站点/工具站 | [`skills/static_site_deploy/SKILL.md`](skills/static_site_deploy/SKILL.md) |
| 宣传片、试玩视频分镜 | [`skills/game_promo_storyboard/SKILL.md`](skills/game_promo_storyboard/SKILL.md) |
| AI 生图/生视频提示词、美术参考图 | [`skills/ai_media_prompting/SKILL.md`](skills/ai_media_prompting/SKILL.md) |
| 定配色、审色板 | [`skills/color_palette_design/SKILL.md`](skills/color_palette_design/SKILL.md) |
| 剪短视频、加字幕、导出 | [`skills/short_video_editing/SKILL.md`](skills/short_video_editing/SKILL.md) |

## 仓库规矩

- 改动走 `feat/` 分支，不直接动 `main`；用户自己推 main 是他的决定，不要当违规纠正。
- 模块合入 main 前要实机交叉验证 + 用户复验；用户说复验通过才合，推完分支不等于批准合并。
- 合入与推送串行，不要并行批量读写（容易触发限流）；推完读回验证再汇报。
- 开工前先核查分支与 main 当前 head，用户可能刚推过新提交，不要按旧状态下结论。
- 会改变设定口径的创作选择（人物生死、命名、规则红线等）先列为待拍板项逐项问用户，不自行调和成新口径。
- 用户说只读就只读；说停就立刻停，并确认仓库有没有被动过。
- 项目长期约定见根目录 [`MEMORY.md`](MEMORY.md)，与本页冲突时以更新的一方为准并向用户指出。
## 命名与目录规矩

- 代码目录与代码文件用英文 PascalCase，跟 `3d/` 现状一致（如 `BossEnemy.gd`、`CameraRig.gd`）；不用中文目录名。Godot 的 `res://` 路径、脚本 `preload`、场景 `ext_resource` 都是硬编码路径，改目录名会断引用；中文路径在 Godot 导出、命令行和部分工具链还有编码风险。
- 文档用中文命名，格式「主题_版本_状态」（如 `美术标准_3D定版.md`）；文档目录可中文，代码目录不可。
- 新建目录必须带 `README.md` 中文说明（一句话说清这目录是什么、当前还是归档），并同步登记到根目录 `README.md` 的目录索引表。
- 中文备注靠索引表解决，不靠改名：根 README 索引表是总入口，每项路径配中文备注和状态标记；看不懂先查索引，不要为了看懂去改代码路径。
