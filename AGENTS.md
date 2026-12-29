# AGENTS.md · 《醺》UE5 工程 AI 入口

本仓库是《醺》的 UE5 工程（XunProject）。任何 AI 接手任务，开工前先读完下面列出的预存资料，再动手。

## 开工前先读

1. `README.md`：仓库定位与目录索引。
2. `git log -5`：最近提交，确认当前进度。
3. 最新交接单：`Docs/M5_第2轮_DS_注释规范统一交接单.md`（更早见 M5 第 1 轮与 M0–M4 交接单）。
4. 唯一权威计划书：`Docs/计划书/游戏计划书_v2.4_UE5版.md`。
5. 相关规范：`Docs/UE5_*.md`（工程配置、EnhancedInput、HUD、UI、敌人与 Boss 白盒、摄像机 9 模式评估等）。
6. 相关技能：`.agents/skills/*/SKILL.md`（目前有 `xun-ue5-camera-follow`、`xun-ue5-sculta-props`）。
7. 任务对应的 `Source/`、`Content/` 现状。

## 每次开工必发

先读文档，给出执行计划，等用户确认后再动手；完成后同步更新进度文档。

## 红线

- 自研代码（Source/XunGame/、Docs/Scripts/）每个文件首行仅保留 1 条极短的模块/阶段职责注释（C++/C# 用 // 模块：，Python 用 # 阶段：），其余行内/块注释与 docstring 全部删除。
- 不擅自改战斗结算、数值表、规则子系统、HUD 数值、IMC 键位。
- 只用 UE5，不引入 Godot 代码或插件。
- 改完编译 `Result: Succeeded` 并跑探针验证；作者实机验收后才算过。
- 不写密钥、密码、token。