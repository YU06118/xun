# M4-4 大境界突破 QA 报告

- 模块：M4-4 大境界突破（条件闸门 / 成功率 / 材料 / 失败冷却 / 成功后重算，复用 M4-1 等级境界、M4-2 属性加点、M4-3 天赋乘区口径）
- 工作目录：`D:\文档\游戏文件\_worktrees_xun\m4-4-breakthrough\xun`（worktree `feat/m4-4-breakthrough`，基于 main @8fde131）
- 探针存档：仅用槽 4，跑完清理；未触碰全局旧存档、未 kill 其他 Godot 进程；未执行任何 git 写操作。
- 本轮为交叉核验整改轮：独立验证结论「有条件通过」，无 P0；1 条 P1 + 5 条 P2 已逐条处置，处置对照见 §9。

## 1. 口径与依据

| 项 | 依据 | 落地位置 |
| --- | --- | --- |
| 条件闸门：等级封顶、有下境、任务闸门预留、材料足量 | 任务书 §2.1；v1.3 行 747–751 | `realm_system.breakthrough_ready` |
| 成功率：首次教学突破 100%；其余 = 基础 + 悟性加成，夹 [0,1] | 任务书 §2.2；v1.3 行 757–759、行 775；表 73 行 1535 | `realm_system.breakthrough_success_rate`；悟性复用 `stats_system.insight_breakthrough_bonus` |
| 材料：CSV 映射；不足拒绝；失败也扣；缺省兜底 | 任务书 §2.3；v1.3 行 759 | `data/numbers/breakthrough_mats.csv`；`realm_system.breakthrough_materials` |
| 失败冷却：不掉级 / 不清经验 / 不改境界；扣材料；置冷却；下一场战斗结算（胜 / 负）解除 | 任务书 §2.4；v1.3 行 759、行 765 | `realm_system.attempt_breakthrough`；`main.gd._on_battle_finished` |
| 成功后：落新境下限、经验清零；基准刷新后重落加点与天赋乘区；hp/mp 夹取 | 任务书 §2.5；v1.3 行 761–763 | `realm_system.attempt_breakthrough`；`GameState._on_realm_changed → stats_system.recalc` |

## 2. 改动文件清单

### 新增文件（M4-4 自有）

- `data/numbers/breakthrough_mats.csv`：突破材料映射，20 行（六段突破；前五段各 3 种普通材料各 1，九问→开天门 5 种各 1）。
- `tests/test_m4_4_breakthrough.gd`：headless 测试，115 条断言，覆盖闸门 / 材料 / 成功率公式 / RNG 两路 / 失败冷却 / 成功后重算 / 存档往返与容错 / 冷却解除后面板反馈清空。
- `tests/capture_m4_4_breakthrough.gd`：真实窗口探针（opengl3，1920×1080，真实 push_input 键鼠）。
- `docs/qa/screenshots_m4_4/`：5 张实拍截图（见 §6）。

### 共享文件改动点（小而集中）

| 文件 | 改动 |
| --- | --- |
| `scripts/systems/realm_system.gd` | 新增 `is_first_breakthrough`、`breakthrough_materials`、`breakthrough_quest_ready`（预留）、`breakthrough_success_rate`、`breakthrough_ready`（闸门回执）、`attempt_breakthrough`（完整流程：闸门 → 材料校验 → 成功率判定 → 成功切境 / 失败冷却）；拒绝分支回执同样带材料需求与成功率字段；保留既有 `apply_breakthrough` 占位接口不变 |
| `scripts/autoload/game_state.gd` | 新增 `break_cooldown` 冷却标记、`breakthrough_count` 成功突破计数；委托 `breakthrough_ready` / `breakthrough_success_rate` / `attempt_breakthrough` / `clear_breakthrough_cooldown`；新增信号 `breakthrough_cooldown_cleared`，冷却解除时发出，面板监听后清旧反馈（规则层不依赖 UI）；`to_dict`/`from_dict` 序列化往返（bool / 非负整数容错，旧档缺字段回落默认）；`reset()` 清空两字段 |
| `scripts/main.gd` | `_on_battle_finished` 战斗结算（胜 / 负）后调 `GameState.clear_breakthrough_cooldown()` 解除冷却 |
| `scripts/ui/system_panel.gd` | 属性境界页新增「大境界突破」金框卡片：当前境 → 目标境、成功率（含悟性加成）、材料需求 vs 持有量、按钮态与拒绝原因；确认弹窗（金框 + 目标境 / 成功率 / 消耗材料复述 + 确认 / 取消）；成功金 / 失败红反馈；共用入口 `submit_breakthrough(roll)` 支持确定性注入随机值；监听冷却解除信号清旧失败反馈并重绘；重开面板不回显瞬态反馈；成功反馈优先，红色未满级原因不叠显；控件名 `BreakthroughBtn`、`BreakthroughConfirmBtn`、`BreakthroughCancelBtn`、`BreakthroughStatusLabel` |
| `data/localization/zh_CN.csv` | 突破区块 / 弹窗 / 反馈 / 拒绝原因文案；数据行 107 → 126 |
| `tools/validate_data.py` | 新增 `breakthrough_mats.csv` 契约（表头 3 列、20 行）、材料 id 命中 `loot.csv` 引用校验、重复主键豁免；zh_CN 期望行数同步 126 |
| `tests/validate_data.gd` | `breakthrough_mats.csv` 行数 20、zh_CN 行数 126 同步 |

### 自动生成产物（import 产物，非手写）

`breakthrough_mats.csv.import`、`breakthrough_mats.count.translation`、`breakthrough_mats.material.translation`、两个测试 `.uid`；其余既有 `.uid` 为本次 `--import` 刷新产物。

## 3. 逐条落地对照

### 3.1 条件闸门（任务书 §2.1）

- 等级未达境界上限：拒绝，`reason=not_ready`，境界 / 等级 / 材料不变。
- 终境（开天门，无 `break_to`）：拒绝，`reason=no_next_realm`。
- 未知境界：拒绝，`reason=not_ready`，不崩。
- 封顶且有下境：`reason=ok`，回执带 `next_realm` / `materials_required` / `success_rate` / `on_cooldown`。
- 任务闸门：`breakthrough_quest_ready` 预留钩子，本切片默认就绪（见 §7 待确认项 1）。

### 3.2 成功率公式（任务书 §2.2）

- 首次教学突破（一酌→两盏）：固定 100%，不投随机，文案「天机必成」。
- 其余段：`rate = clamp(base + 悟性加成, 0, 1)`；`base` 读 `realms.csv.break_success`；悟性加成复用 `stats_system.insight_breakthrough_bonus`（每点 0.2%，上限 +20%，`attrs.csv` 悟性行）。
- 判定：注入 `roll ∈ [0,1)` 时 `roll < rate` 为成功；无注入时走系统随机；`RandomNumberGenerator` 或直接传 `roll` 均可复现两路。

### 3.3 材料（任务书 §2.3）

- 需求清单读 `breakthrough_mats.csv`，材料名回 `loot.csv` 查，未命中回落材料 id。
- 持有不足：拒绝，`reason=no_materials`，一件不扣。
- 材料无论成败都扣（失败同样消耗）；映射缺省（无行）时需求为空，不校验具体材料、不扣具体 id，UI 显示「材料清单未定稿，默认不校验材料」兜底提示。

### 3.4 失败与冷却（任务书 §2.4）

- 失败：等级 / 经验 / 境界不变；材料已扣；置 `break_cooldown=true`；不掉浮生钱、不扣醉意、不清加点、不清天赋。
- 冷却中再次提交：拒绝，`reason=on_cooldown`，材料不再扣。
- 解除：`main.gd._on_battle_finished` 在战斗结算（胜 / 负均）后调 `clear_breakthrough_cooldown()`；解除后闸门恢复。

### 3.5 成功后状态（任务书 §2.5）

- 境界切到下境，等级落新境 `level_min`，经验清零。
- 基准三围刷新后经 `_on_realm_changed → stats_system.recalc` 重落：自由属性点保留、天赋静态乘区保留。
- 当前 hp/mp 夹取：原本已满随上限补满；半血 / 残灵保留现状并夹到新上限，不出现半血满上限观感。

## 4. 公式与样例复算

### 4.1 成功率样例（两盏→三巡，base 0.70，悟性加成每点 0.2%、上限 +20%）

| 悟性点数 | 悟性加成 | 计算式 | 成功率 |
| --- | --- | --- | --- |
| 0 | 0.0% | 0.70 + 0.00 | 70% |
| 10 | 2.0% | 0.70 + 0.02 | 72% |
| 30 | 6.0% | 0.70 + 0.06 | 76% |
| 100 | 20.0%（上限夹取） | 0.70 + min(100×0.002, 0.20) = 0.70 + 0.20 | 90% |
| 一酌→两盏（首次） | — | 固定 1.00 | 100%（天机必成） |

### 4.2 突破材料映射（breakthrough_mats.csv）

| 段 | 材料（各 1） |
| --- | --- |
| 一酌→两盏 | 稻草碎、竹屑、香灰 |
| 两盏→三巡 | 河沙、酒糟、铁锈 |
| 三巡→五斗 | 山毛、旧云丝、稻草碎 |
| 五斗→七醉 | 竹屑、香灰、河沙 |
| 七醉→九问 | 酒糟、铁锈、山毛 |
| 九问→开天门 | 旧云丝、稻草碎、竹屑、香灰、河沙（5 种各 1） |

### 4.3 成功后重算样例（探针 / 测试实测）

- 一酌 Lv.9 → 两盏 Lv.10，经验 0/1666.7；基准生命 15000、攻击 600、防御 200。
- 保留场景：攻击加点 3、生命加点 2、天赋 t4（生命 ×1.20）→ 突破后攻击 = 600 + 3×4 = 612；生命上限 = (15000 + 2×50) × 1.20 = 18120；半血 1000、残灵 30 保留并夹取，未超新上限。
- 失败样例（两盏 Lv.18，注入 roll=0.95，rate 0.70）：失败后境界仍两盏、等级 18、经验 0；河沙 2→1、酒糟 5→4、铁锈 2→1；冷却置位；战斗结算后解除。

## 5. 门禁结果

| 门禁 | 基线（main 8fde131） | 本次结果 | 说明 |
| --- | --- | --- | --- |
| `pwsh -File tests/run_regression.ps1` | 872 pass / 0 fail / 0 script_error | **988 pass / 0 fail / 0 script_error** | 新增 `test_m4_4_breakthrough.gd` 115 条断言；既有 `test_*.gd` 未改弱未删 |
| `python tools/validate_data.py` | 73 pass / 0 fail | **76 pass / 0 fail** | 新增材料表契约、引用校验、zh_CN 行数同步 |
| `tests/validate_data.gd`（回归内） | 23 pass / 0 fail | **24 pass / 0 fail** | 材料表行数 + zh_CN 行数同步 |

### 5.1 新增 headless 测试覆盖（test_m4_4_breakthrough.gd，115 断言）

- 闸门：1 级未满级拒绝、终境拒绝、未知境容错、封顶通过；拒绝回执材料需求与成功率字段在位。
- 材料：不足拒绝且不扣、足量成功 / 失败均扣、映射缺省兜底不崩。
- 成功率：首次 100%；悟性 0/10/30/100 → 70%/72%/76%/90%；加成夹到 +20%；全程夹 [0,1]。
- RNG 两路：注入 roll=0.5 成功、roll=0.95 失败。
- 冷却：失败不掉级 / 不清经验 / 不改境界、材料扣、冷却置位；冷却中再拒；结算解除后可再突破。
- 成功重算：落新境下限、经验清零、加点保留、t4 乘区保留、hp/mp 夹取。
- 存档：v2 信封往返字段一致；坏档类型错 / 越界 / 未知键容错；缺字段回落默认；空字典不崩；M3 酒库存 / 醉意 / 复苏度不冲突。
- 面板反馈（P1-1）：失败红反馈写入后，战斗结算解除冷却经信号链路清空，状态字符串 / 标志复位、旧标签节点移除；重开面板不回显瞬态文案。

## 6. 实机探针与截图

- 运行参数：`--rendering-driver opengl3 --resolution 1920x1080`，RTX 3050 Laptop / OpenGL 3.3 / max_fps=60 / vsync 开；真实键鼠 `push_input`。
- 探针结果：**19 项检查通过 / 0 失败**；0 SCRIPT ERROR。
- 空闲 FPS：**60.0 fps**（135 帧 / 2.25s，关闭面板后空闲段采样，前 15 帧热身不计）。

| 截图 | 内容 | 核对结论 |
| --- | --- | --- |
| `docs/qa/screenshots_m4_4/breakthrough_block.png` | 封顶态区块：一酌 → 两盏、天机必成、三种材料持有 / 需求、突破按钮可用 | 目标境 / 成功率 / 材料 / 按钮态齐全；金框漆器主题，无默认灰黑控件 |
| `docs/qa/screenshots_m4_4/breakthrough_confirm.png` | 确认弹窗：目标境、天机必成、本次消耗材料复述、确认 / 取消 | 金框弹窗，无贴图缺失 / 叠压 / 纯色块 |
| `docs/qa/screenshots_m4_4/breakthrough_success.png` | 成功后：两盏 Lv.10、经验 0、金色成功反馈「突破成功，已入「两盏」」 | 加点 / 天赋乘区保留由 headless 断言覆盖；金色反馈可见；红色未满级原因未叠显（P2-2） |
| `docs/qa/screenshots_m4_4/breakthrough_failed.png` | 失败后：两盏 Lv.18 不变、材料已耗、红色失败反馈、冷却中按钮禁用 | 冷却原因文案独占一行，无竖排挤压 |
| `docs/qa/screenshots_m4_4/breakthrough_cleared.png` | 结算解除冷却后：突破按钮恢复可用，旧失败红反馈与冷却原因均已清 | 按钮态恢复；无残留红反馈（P1-1） |

## 7. 待确认项默认取值（任务书 §6.3 / §7.5）

1. **任务闸门**：`breakthrough_quest_ready` 预留钩子，本切片默认 `true`（视为就绪）；后续任务模块接取 / 完成判定由任务系统覆写接入，当前不卡突破。
2. **材料映射缺省兜底**：无映射行或材料 id 未命中时，需求为空字典，不校验具体材料、不扣具体 id，UI 给兜底提示；不写死材料名。
3. **成功率基准**：读 `realms.csv.break_success`，未在 `stats_rules.csv` 新增规则键；悟性上限沿用 `attrs.csv` 悟性行 +20%。
4. **存档兼容**：`break_cooldown` / `breakthrough_count` 入 v2 信封；旧档 / 坏档缺字段回落默认（冷却 false、次数 0）；非布尔按 0/1 折算，次数夹到非负。
5. **冷却解除时点**：钩在 `main.gd._on_battle_finished`，胜 / 负均解除；不放在战斗中途或突破提交当场。

## 8. 遗留与边界

- 系统突破任务的接取 / 完成条件未接 QuestManager，闸门恒就绪；任务模块落地后在 `breakthrough_quest_ready` 接入判定（P2-4，预期遗留）。
- 失败惩罚按 v1.3 口径仅扣材料：不扣浮生钱、不扣醉意、不清加点、不清天赋；后续规则若追加惩罚再补。
- 探针失败路径用注入 roll=0.95 复现；真实随机下非首次突破在 base 0.70、悟性 0 时失败率约 30%，悟性越高失败率越低（上限 10% 失败率，rate 封顶 90%）。
- 终境文案固定为「已至终境，无可突破」；九问→开天门为最后一段，5 种材料各 1。
- 突破次数 `breakthrough_count` 已随存档记账，UI 暂未展示入口（P2-5，预期遗留）。
- 结算截图底部露出下一卡片「基准三围 · 按等级」标题残片，属既有滚动布局细节，非 M4-4 新增控件（P2-3，沿用既有问题，未在本切片改动）。
- 未做：突破动画 / 演出、突破后声望 / 传闻联动。

## 9. 交叉核验问题处置表

| 编号 | 问题 | 处置 | 验证 |
| --- | --- | --- | --- |
| P1-1 | 战斗结算收口只清冷却，未清面板旧失败红反馈；`clear_breakthrough_status` 定义后无调用方，冷却解除后红文案残留 | GameState 新增信号 `breakthrough_cooldown_cleared`，`clear_breakthrough_cooldown()` 解除冷却时发出；SystemPanel 监听该信号，回调内清状态字段并同步重绘（规则层不依赖 UI）；`open()` 重开面板不回显瞬态反馈；面板清理入口保留为公共方法 | headless：失败反馈写入后结算解除，状态字符串 / 标志清空、旧标签节点移除；重开面板不回显（新增断言纳入 `test_m4_4_breakthrough.gd`）。实机：结算后 `BreakthroughStatusLabel` 不存在，截图 `breakthrough_cleared.png` 无红反馈残留 |
| P2-1 | 闸门回执 not_ready / no_next_realm / on_cooldown 拒绝分支材料需求与成功率字段为空，契约不齐 | `breakthrough_ready` 在拒绝分支统一读取当前境材料映射与成功率，回执 `materials_required` / `success_rate` 全分支一致填充 | headless：未满级、冷却中拒绝回执材料 3 种、成功率 70% / 100% 断言通过 |
| P2-2 | 成功后金色反馈与红色「未满级」原因叠显 | 卡片构建时成功反馈优先：`_breakthrough_status_ok` 为真时不再渲染红色拒绝原因行；失败冷却原因仍保留 | 实机探针核对成功反馈下无「未满级」原因行；截图 `breakthrough_success.png` 无红色叠显 |
| P2-3 | 结算后截图底部露出下一卡片标题残片（既有滚动布局细节） | 非 M4-4 新增控件，本切片不改既有布局；登记为遗留项 | 截图可见，沿用既有问题 |
| P2-4 | 突破任务闸门恒就绪，未接 QuestManager | `breakthrough_quest_ready` 预留钩子，口径与任务书 §2.1 待确认项一致；任务模块落地后覆写该查询接口接入 | 登记为预期遗留 |
| P2-5 | 突破次数字段已记账，UI 未展示 | 存档往返保留 `breakthrough_count`；面板展示入口留待后续 | 登记为预期遗留 |
