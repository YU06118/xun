# 《醺》

3D 仙侠箱庭探索动作 RPG，Godot 4.8 开发。

## 当前主线

- **当前主线在 `3d/`**：3D 白盒验证工程，打开 `3d/project.godot` 运行。
- **旧 2D 救援切片已归档**到 `archive/2d-vslice/`（VSlice-7.1～9，已停更），不要和 `3d/` 当前主线混淆。
- AI Agent 干活前先读 [AGENTS.md](AGENTS.md)。

## 目录索引

| 路径 | 中文备注 | 状态 |
| --- | --- | --- |
| `3d/` | 3D 白盒工程（当前主线）：`scenes/` 场景、`scripts/` 脚本 | 当前 |
| `docs/plan/` | 游戏计划书 v1.16（3D 权威版）及版本对照表 | 当前 |
| `docs/美术标准_3D定版.md` | 美术定版：手绘感贴图、酒糟池边样板间、软件清单 | 当前 |
| `skills/` | Agent 技能库，索引见 `skills/README.md` | 当前 |
| `AGENTS.md` | AI 入口说明：干活前先读这一页 | 当前 |
| `MEMORY.md` | 项目记忆：长期口径与决定 | 当前 |
| `previews/` | 旧 2D 切片预览图 zip（VSlice 7.1/8/9） | 已移除（2026-12-26，历史提交可找回） |
| `archive/2d-vslice/` | 旧 2D 救援切片工程（VSlice-7.1～9）整体归档，含其 `project.godot` 与 7 个脚本/场景文件，说明见该目录 `README.md` | 已归档（2026-12-26） |

## 分支说明

| 分支 | 说明 |
| --- | --- |
| `main` | 当前主线 |
| `archive/v115-full-game` | 旧完整版归档（v1.15 时代） |
| `archive/v1.10-demo` | 旧 Demo 归档 |
| `feat/*` | 功能分支，用户复验通过后合入 main |
