# 《醺》Xun · Godot 工程说明（现行版）

> 修订：2026-12-22（重写，取代 v1.14 标题/M1 骨架旧版）。定版依据：作者 2026-12-22 八项定版 + 计划书 v1.15。当前事实以 [docs/STATUS.md](docs/STATUS.md) 为准，文档索引见 [docs/README.md](docs/README.md)，试玩说明见 [docs/user/上手说明.md](docs/user/上手说明.md)。
> 引擎：Godot 4.8 标准版（GDScript，GL Compatibility），逻辑分辨率 1920×1080，`max_fps=60`。

《醺》是原创仙侠题材、系统流叙事、悬疑解谜驱动的 2.5D 像素大世界探索游戏。玩家是仙人丢失的一魄，与系统「菸劇」作伴，在八座被规则怪谈侵蚀的区域里看规矩、探地图、演行当、打遭遇、喝口酒、开残酿、封祟坛；四个结局，纯单机买断、离线可通关（愿景口径，未落地项见下）。

## 现状速览

- **八区可玩**：荒废古村、幽篁迷雾林、破败道观、古镇渡口、地底酒窖·矿洞、剑冢古战场、妖隐山脉、登天古道；八只主祟 Boss + 第 7 章章末 Boss「淮」编排（淮定稿已入仓，b7h 数值/招式参数占位未实装）。
- **选角**：开头可选名——男主 晏清 / 朗润 / 昭晖 / 景行 / 温叙（预选晏清），女主 栖梧 / 归朴 / 安澜 / 灵均 / 望舒（预选栖梧），自命名保留。
- **系统**：规则簿、行当与复苏度、酒与醉意、酿酒、四流派技能/大招、装备/天赋/境界、副玩法（钓鱼/种田/酒令大话骰）、夜渡留影（第 4 章隐藏副本，v1.0 包含）、雅咪彩蛋、体力、2.5D 高度分层。
- **语言**：文本四语（简体中文、繁体中文、English、日本語，346 键）；配音三语 AI（中文、英文、日文），繁体共用中文配音。
- **剧情进度**：全量稿第 1、2 章约 4.88 万汉字已合入，目标 21.1 万字，续写中；游戏内文本回填未闭合。
- **验证**：全量回归 3026 项通过（fail=0）；1080p 稳定 60 fps；Windows/Linux 双平台导出冒烟通过。尚无真人试玩，Steam 流程未启动。

## 目录结构（工程根 xun/）

```
xun/
├─ project.godot        ← 主场景 res://scenes/main.tscn
├─ scenes/              ← 主场景 / 玩家 / 八区大世界 / 独立战斗场景
├─ scripts/             ← autoload（DataTables、GameState、RuleManager、QuestManager、SaveManager、AudioManager、InputSetup 等）、玩家、世界、战斗、UI
├─ data/                ← 数据表（numbers / rules / story）；由 tools/build_data.py 生成，勿手改 CSV
├─ assets/              ← 美术（程序化生成像素/水墨素材）与音频素材
├─ tools/               ← 数据构建与校验脚本（validate_data.py、check_localization.py 等）
├─ tests/               ← test_*.gd 回归与基准（bench_60fps.gd 等）
└─ docs/                ← 全部文档，索引见 docs/README.md
```

## 运行（源码）

前置：Godot 4.8 标准版。工程无第三方依赖、不联网、不装插件。以下路径为占位，按本机实际位置替换（勿把个人绝对路径写回仓库）。

```powershell
$godot = '<Godot 4.8 console 可执行文件路径>'
$proj  = '<本仓库>\xun'
$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'  # 避免 user:// 回退到工程目录

& $godot --editor --path $proj    # 方式 A：编辑器打开后按 F5
& $godot --path $proj --rendering-driver opengl3 --resolution 1280x720  # 方式 B：命令行运行
```

- 也可双击 Godot 编辑器 → 导入 → 选择 `xun/project.godot` → F5。
- 存档目录：`%APPDATA%\Godot\app_userdata\Xun\saves\`（`auto.json`、`slot_1.json`…`slot_5.json`，5 手动槽 + 自动槽）。
- 数据表改动只改 `tools/build_data.py` 后重跑，并确认 CSV 旁 `.csv.import` 为 `importer="keep"`，否则 Godot 会把 CSV 当翻译表重导入。

## 构建 / 导出

- Windows Desktop x86_64、Linux x86_64 双平台导出已验证（内嵌 PCK；Windows 真机启动正常，Linux headless 冒烟通过、桌面窗口未实测）。
- 发布包应包含：可执行文件、`CREDITS.txt`、`LICENSE-Godot.txt`（Godot MIT 许可文本，随包附上）。
- 导出与发行检查见 [docs/release/release_checklist.md](docs/release/release_checklist.md)；任何付费、push 远端、对外发布操作须作者确认。

## 自动化校验

```powershell
python tools\validate_data.py
python tools\check_localization.py
& $godot --headless --path $proj --quit-after 180   # 主场景启动检查，期望无 SCRIPT ERROR
```

全量回归以 `tests/run_regression.ps1` 为准（最近结果 3026 pass / 0 fail，明细见 `docs/qa/m8_release.md`）。注意 headless 下 `--script` 不注册 autoload 全局名，测试脚本须用 `root.get_node_or_null("GameState")`；运行前设好 `APPDATA`。

## 键位（摘要，详见上手说明）

WASD 移动、鼠标左键普攻、空格翻滚（空中翻滚同键）、左 Shift 格挡（手柄 LB）、F 交互、Tab 系统面板（规矩簿）、M 区域总览、Esc 暂停/存读档、X 大招（手柄 R3）、Q/E/R 技能。跳跃键默认 K 待确认；C 键双占用（换脸/压祟句）待解。

## 已知限制

- 剧情文本量未达 21.1 万字目标；淮 b7h 参数占位未实装。
- 本地化 en_US 约 14 处引号转义损坏待修；EXT-02 的 22 键修复分支待复验。
- 成就数45（代码实测，含四人同归，隐藏5）；BGM 目标 32 首，新增11首分配方案见计划书§10.6（待作者确认）；正式配音/BGM 听感未验收。
- 尚无真人试玩与平衡校准；手柄实机未测；Linux 桌面未实测。完整清单见 [docs/STATUS.md](docs/STATUS.md)。

## 反馈入口

试玩问题记入 `docs/feedback/` 问题反馈收集表（md 为源，docx 为导出件），并附截图/录屏、复现步骤与构建版本；反馈截图随截图移出方案处理（见 `docs/qa/screenshots_migration_plan.md`）。

## 许可摘要

引擎 Godot Engine 为 MIT 许可，随发布包附 `LICENSE-Godot.txt`；字体与素材许可见 [docs/release/credits_and_notices.md](docs/release/credits_and_notices.md)。项目自身发行许可待作者拍板。
