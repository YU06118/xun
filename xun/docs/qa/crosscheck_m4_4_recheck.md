# M4-4 大境界突破 · 整改轮独立复验报告（recheck）

- 复验对象：快照 `xun_m4_4_recheck`，候选 commit `ae0dbd6`（基于 `8fde131`，分支 `feat/m4-4-breakthrough`，上一轮候选 `8c412af`）
- 复验方式：只读代码审查 + 自跑门禁回归 + 独立 headless 探针 + 真实窗口实机探针（opengl3，1920×1080，真实键鼠）
- 纪律：未执行 git 写操作；未改主线工作树；探针/截图/日志仅写入快照目录；探针存档只用槽 4 并清理
- 上一轮报告：`docs/qa/crosscheck_m4_4.md`（候选快照内），本轮逐条复核其 P1/P2 处置

## 一、总体结论

**通过。** 上一轮 P1-1 已按信号链路整改并经 headless + 实机双路复核关闭；P2-1 拒绝回执字段补齐、P2-2 成功反馈叠显问题关闭；P2-3/4/5 按预期遗留登记。本轮未发现新增 P0/P1；回归 988/0/0，数据校验双通过，独立探针 headless 85/0、实机 20/0，0 SCRIPT ERROR，空闲锁 60 FPS。

## 二、范围复核

### 2.1 git diff --stat（只读，`8c412af..ae0dbd6`）

11 个文件、+130 / -31：

| 类别 | 文件 | 说明 |
| --- | --- | --- |
| 规则层 | `scripts/autoload/game_state.gd`（+3） | 新增信号 `breakthrough_cooldown_cleared`，解除冷却时发出 |
| 规则层 | `scripts/systems/realm_system.gd`（21 行调整） | 拒绝分支回执统一带材料需求与成功率 |
| UI 层 | `scripts/ui/system_panel.gd`（+14） | 信号监听清旧反馈；`open()` 不回显瞬态；成功反馈优先抑制红色原因行 |
| 测试 | `tests/test_m4_4_breakthrough.gd`（+61）、`tests/capture_m4_4_breakthrough.gd`（+20） | 新增 P1-1/P2-1/P2-2 断言 |
| 文档/截图 | `docs/qa/m4_4_breakthrough.md`、5 张实机截图 | 处置表与实拍更新 |

无付费/抽卡/同步/现实时间改动；未触碰 M4-1/2/3 既有规则文件。

### 2.2 既有测试字节比对

抽样 `test_m4_1_realm.gd / test_m4_2_stats.gd / test_save_load.gd` 对 `8fde131` blob 哈希一致（SAME）；回归内 16 个既有脚本通过数与基线相同（见 §六），未被改弱或删除。

## 三、逐条关闭表

### P1-1 战斗结算后面板旧失败红反馈残留 —— **关闭**

- 上一轮问题：`clear_breakthrough_status()` 定义后无调用方；结算只清冷却，旧红文案在面板重开后残留。
- 整改落地（证据行号）：
  - `game_state.gd:15` 声明信号 `breakthrough_cooldown_cleared()`；`game_state.gd:238` 在 `clear_breakthrough_cooldown()` 解除冷却后发出（`state_changed` 之后），规则层不依赖 UI。
  - `system_panel.gd:317` 在 `_connect_signals` 内监听该信号（`_signals_connected` 与 `is_connected` 双重防重连）。
  - `system_panel.gd:343-346` 回调 `_on_breakthrough_cooldown_cleared`：清状态字段，面板开着时同步重绘。
  - `system_panel.gd:265` `open()` 重开面板时先 `clear_breakthrough_status()`，不回显上一次瞬态反馈。
  - `system_panel.gd:877-879` 清理入口清 `_breakthrough_status` 字符串与 `_breakthrough_status_ok` 标志。
- headless 独立探针（`tests/xc_m4_4/xc_m4_4_recheck_probe.gd`，不复用实现者用例）：
  - 面板提交失败后：红反馈文案在位、标志为否、标签节点已渲染；
  - 调 `clear_breakthrough_cooldown()` 后：信号已发出、失败文案清空、标志复位、旧标签节点移除；
  - 二次失败后关闭再重开：旧失败文案不回显。
  - 对应断言：`XC 解除信号已发出 / 结算后失败文案清空 / 结算后反馈标志复位 / 结算后旧失败标签节点移除 / 重开面板后旧失败文案清空`，全 PASS。
- 实机复验（`xc_m4_4_recheck_capture.gd`，信号链路清理，不手动清状态）：失败→结算解除冷却后，`BreakthroughStatusLabel` 不存在，按钮恢复可用；截图 `xc2_cleared.png` 无红反馈残留；实现者探针 `结算后旧失败反馈已清` 同样 PASS（19/0）。
- 截图核对：
  - `xc2_failed.png`：失败态按钮禁用、暖色冷却原因 + 红色失败反馈在位。
  - `xc2_cleared.png`：结算后按钮金框可用，红反馈与冷却原因行均消失，无残留。

### P2-1 拒绝回执材料/成功率字段不齐 —— **关闭**

- 整改落地（`realm_system.gd:332-348`）：先算 `req := breakthrough_materials(gs)`、`rate := breakthrough_success_rate(gs)`，`no_next_realm / not_ready / on_cooldown / quest_not_ready / no_materials` 各拒绝分支统一填充 `materials_required` 与 `success_rate`，不再为空字典/0.00。
- 独立探针复核：

| 拒绝分支 | 材料需求 | 成功率 | 判定 |
| --- | --- | --- | --- |
| `not_ready`（一酌 1 级） | 3 种 | 1.00（首次） | PASS |
| `no_next_realm`（开天门 60） | 空映射行（该境无材料表，合理） | 字段在位（0.70 基准） | PASS |
| `on_cooldown`（两盏 18 冷却中） | 3 种 | 0.70 | PASS |
| `no_materials`（清空库存） | 3 种 | 1.00 | PASS |

- 残留边界（不影响实机流程，登记观察项）：`realm_system.gd:331` 未知境表缺行分支无法计算映射/成功率，仍回落空字典与 0.0；与既有容错口径一致，不算缺陷。

### P2-2 成功金反馈叠显红色未满级原因 —— **关闭**

- 整改落地（`system_panel.gd:724`）：原因行渲染条件改为 `not can_ok and not _breakthrough_status_ok`；成功反馈在位时不再渲染红色拒绝原因行，失败冷却原因仍保留。
- 独立探针：成功提交后 `BreakthroughStatusLabel` 文案含「突破成功」，面板内无任何含「未满级」的标签（`XC 成功反馈未叠红色未满级原因` PASS）。
- 实机截图 `xc2_success.png`：两盏 Lv10、经验 0/1666.7、生命 15000/15000；金色「突破成功，已入「两盏」」在位，区块内无红色「未满级」原因行；实现者截图 `breakthrough_success.png` 同口径。

### P2-3 下一卡片标题残片（既有滚动布局） —— **遗留沿用**

- 非 M4-4 新增控件，本轮未改既有布局；`xc2_cleared.png` 底部仍可见浅色「基准三围 · 按等级」标题残片，沿用既有问题登记。

### P2-4 突破任务闸门恒就绪，未接 QuestManager —— **遗留**

- `breakthrough_quest_ready` 预留钩子，本切片默认就绪；任务模块落地后覆写该查询接口接入。登记为预期遗留。

### P2-5 突破次数已记账但 UI 未展示 —— **遗留**

- `breakthrough_count` 随存档往返（`game_state.gd` to_dict/from_dict），面板展示入口留待后续。登记为预期遗留。

## 四、独立探针结果

### 4.1 headless（`tests/xc_m4_4/xc_m4_4_recheck_probe.gd`）

**XC RECHECK RESULT pass=85 fail=0**，0 SCRIPT ERROR（日志 `tests/xc_m4_4/probe_run.log`）。覆盖：

- 成功率公式：首次 1.00；悟性 0/10/30/100 → 0.70/0.72/0.76/0.90；超上限夹取 +20%、整体 ≤1。
- 闸门回执四类拒绝分支字段核对（P2-1）。
- 失败冷却：境界/等级/经验不变、材料按需求扣、冷却置位、不计次数；冷却中再拒且不扣材料；胜/负两路结算解除。
- P1-1 信号清反馈：字段/标志/标签节点/重开不回显。
- 成功保留：攻击 3 点加点 → 612；生命 2 点 + t4 乘区 → 18120；加点未清、不额外发点；半血 1000 / 残灵 30 保留；满血满灵随上限补满；P2-2 无红色原因叠显。
- 连破两次；v2 信封往返；坏档类型错/越界/未知键容错；空字典不崩；CSV 改表生效；九问段 5 材料。

### 4.2 真实窗口（`tests/xc_m4_4/xc_m4_4_recheck_capture.gd`）

**PROBE RESULT pass=20 fail=0**，0 SCRIPT ERROR（日志 `tests/xc_m4_4/capture_run.log`）。链路：主菜单 → 世界（一酌 9 封顶）→ 区块读数 → 弹窗 → 取消不扣 → 确认成功 → 失败红反馈 + 冷却禁用 → 信号链路结算清旧反馈 → 空闲采样。

- 空闲 FPS：**135 帧 / 2.25s = 60.0 fps**，`max_fps=60`，vsync 开。
- 实现者自有探针复跑：**19/0**，60.0 fps，0 SCRIPT ERROR，与报告 §6 口径一致。

## 五、截图核对（`docs/qa/screenshots_xc_m4_4_recheck/`）

| 截图 | 内容 | 核对结论 |
| --- | --- | --- |
| `xc2_block.png` | 一酌 → 两盏、天机必成、稻草碎 3/1、竹屑 2/1、香灰 2/1、按钮可用 | 目标境/成功率/材料/按钮态齐全；金框主题，无默认灰黑控件 |
| `xc2_confirm.png` | 确认弹窗：一酌 → 两盏、天机必成、稻草碎×1 / 竹屑×1 / 香灰×1、确认/取消 | 金框弹窗 + 压暗遮罩，无叠压、无纯色块、文字清晰 |
| `xc2_cancel.png` | 取消后弹窗关闭，材料仍 3/1、2/1、2/1，一酌 Lv9 | 取消不扣材料，无旧弹窗残留 |
| `xc2_success.png` | 两盏 Lv10、经验 0/1666.7、生命 15000/15000；金反馈「突破成功，已入「两盏」」；无红色未满级原因 | P2-2 视觉确认；加点/天赋乘区保留由 headless 断言覆盖 |
| `xc2_failed.png` | 两盏 Lv18 不变、材料 1/1、4/1、1/1、按钮禁用、暖色冷却原因 + 红色失败反馈 | 失败口径正确；原因文案独占一行，无竖排挤压 |
| `xc2_cleared.png` | 结算解除后按钮可用，红反馈与冷却原因均清除 | P1-1 视觉确认；底部下一卡片标题残片为既有遗留（P2-3） |

整体：无缺贴图、无控件叠压、无竖排挤压、无 Godot 默认灰黑控件、无文字截断、无纯色占位块。

## 六、回归汇总

| 门禁 | 基线（8fde131） | 本轮实测 | 说明 |
| --- | --- | --- | --- |
| `tests/run_regression.ps1` | 872 / 0 / 0 | **988 / 0 / 0** | `test_m4_4_breakthrough.gd` 115 断言；既有脚本未削弱 |
| `python tools/validate_data.py` | 73 / 0 | **76 / 0** | 材料表契约 + 引用校验 + zh_CN 126 行 |
| `tests/validate_data.gd` | 23 / 0 | **24 / 0** | 材料表 20 行 + zh_CN 126 行同步 |
| XC headless 探针 | — | **85 / 0 / 0 SCRIPT ERROR** | 独立复算与整改断言 |
| XC 实机探针 | — | **20 / 0**，60.0 fps | 独立真实链路 |
| 实现者实机探针 | — | **19 / 0**，60.0 fps | 复跑复核 |

回归内既有脚本通过数：`test_battle_exp 28 / test_intox_stats 36 / test_m3b_revive_frenzy 50 / test_m3b_world 25 / test_m3c_brewing_panel 15 / test_m3c_brewing 87 / test_m3c_drink_quality 7 / test_m4_1_realm 146 / test_m4_2_stats 148 / test_m4_3_talent 137 / test_quest_flow 39 / test_rule_book 34 / test_save_load 32 / test_state_core 23 / test_wine_effects 42`。

启动 WARNING 仅基线既有世界数据缺省（`area_01` 区域/NPC/纸条默认配置），非本轮新增。

## 七、新增问题

- **P0：无。**
- **P1：无。**
- **P2 观察项（不阻断）：**
  1. 未知境表缺行分支回执为空材料/0.0 成功率（`realm_system.gd:331`），属无法计算的容错分支，实机不可达；如需对外统一契约可后续补空口径说明。
  2. 成功后禁用按钮不渲染原因行，由金色成功反馈承担信息层级；与设计一致，仅记录口径。

## 八、未验证事项

1. 真实随机长测：两路仍用注入 `roll`（0.0 / 0.30 / 0.95）确定性复现；未跑大量随机样本统计分布。真实随机非首次突破 base 0.70、悟性 0 时失败率约 30%，悟性加满后失败率约 10%。
2. 突破任务剧情链：接取 NPC、步骤文本、完成判定未接 QuestManager（P2-4 预留）。
3. 九问→开天门 5 材料路径：headless 核对映射与闸门，实机链路只走到两盏→三巡段。
4. 终境 55–60 经验占位：M4-1 遗留，本切片未改。
5. 跨版本存档迁移：v1 旧档拒绝口径沿用 SaveManager 既有实现，未单独构造 v1 档复测。
6. 突破演出/音效：本切片未新增动画与音频资源。

## 九、复验过程说明（事故与恢复）

复验开始前，本快照目录内既有项目文件被一次误操作清空（同目录大小写路径误删，锁定文件未删、未锁定文件被清）。已从 `ae0dbd6` 对应 worktree（`D:\文档\游戏文件\_worktrees_xun\m4-4-breakthrough\xun`）按目录原样恢复，并对 `game_state.gd / realm_system.gd / system_panel.gd / main.gd / test_m4_4_breakthrough.gd / capture_m4_4_breakthrough.gd` 与 commit blob 哈希比对全部 SAME，证据基线为冻结 commit `ae0dbd6`，未改主线工作树。上一轮候选快照 `xun_m4_4_candidate` 的 git 跟踪文件已从 `8c412af` 归档恢复；其当时未跟踪的 XC 探针/截图产物不可恢复。

## 十、产物清单（快照内绝对路径）

- 复验报告：`C:\Users\TDavid\AppData\Local\DoubaoWork\User Data\Default\.doubaowork\agent_mode\workspace\.sessions\38461253024314370\agents\o_000DhNERn1g\work\snapshots\xun_m4_4_recheck\docs\qa\crosscheck_m4_4_recheck.md`
- headless 探针：`...\tests\xc_m4_4\xc_m4_4_recheck_probe.gd`（日志 `probe_run.log`）
- 实机探针：`...\tests\xc_m4_4\xc_m4_4_recheck_capture.gd`（日志 `capture_run.log`）
- XC 实机截图：`...\docs\qa\screenshots_xc_m4_4_recheck\`（`xc2_block / xc2_confirm / xc2_cancel / xc2_success / xc2_failed / xc2_cleared` 共 6 张 PNG）
