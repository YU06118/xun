# 《醺》

3D 仙侠箱庭探索动作 RPG，Godot 4.8 开发。

## 当前主线

- **当前主线在 `3d/`**：3D 白盒验证工程，打开 `3d/project.godot` 运行。
- **根目录是旧 2D 救援切片**（VSlice-7.1～9），已停更，待归档整理。根目录的 `project.godot` 是旧 2D 工程配置，不要和 `3d/project.godot` 混淆。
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
| `project.godot`（根目录） | 旧 2D 切片工程配置 | 待归档 |
| `vslice0.tscn` / `vslice0.gd` | 旧 2D 切片主场景与主脚本 | 待归档 |
| `player.gd` | 旧 2D 玩家脚本 | 待归档 |
| `boss_mask.gd` | 旧 2D Boss「无面戏」脚本 | 待归档 |
| `dummy.gd` | 旧 2D 千面假人脚本 | 待归档 |
| `mask_dummy.gd` | 旧 2D 假人面具相关脚本 | 待归档 |
| `ui_simple.gd` | 旧 2D 简易界面脚本 | 待归档 |

## 分支说明

| 分支 | 说明 |
| --- | --- |
| `main` | 当前主线 |
| `archive/v115-full-game` | 旧完整版归档（v1.15 时代） |
| `archive/v1.10-demo` | 旧 Demo 归档 |
| `feat/*` | 功能分支，用户复验通过后合入 main |
