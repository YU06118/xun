# 交付说明 · EXT-03

- 任务编号 / 名称：EXT-03 · 钓鱼 / 种田 / 酒令大话骰 · 独立逻辑模块
- 外部 Agent 标识（名称或 ID，可自行填写）：ext03-minigames
- 分支：ext/minigames
- 基于的提交：4d0db8d（任务卡给定基线；docs/ext-handoff 解析 SHA 4d0db8dd22a18036a9c6a8bede9e9126991e7bf3）
- 最终提交：主体提交 `3d40dec`（`feat(ext-03): fishing farming liar_dice logic + tests`）；本说明状态更新提交见分支 `ext/minigames` 的 HEAD
- 是否已 push：是。主体提交 `3d40dec` 已 push 到 `ext/minigames`（`4d0db8d..3d40dec`）。过程说明：GitHub MCP `create_or_update_file` 写入返回 `403 Resource not accessible by integration`（读操作正常、认证用户 YU06118），经 team-lead 解除「只用 MCP」限制后改用 git 提交成功；git 命令按 team-lead 要求带 `env -u HTTPS_PROXY -u HTTP_PROXY -u https_proxy -u http_proxy` 前缀与 `-c http.version=HTTP/1.1`。

## 1. 交付文件清单

| 路径 | 新增/修改 | 说明 |
| --- | --- | --- |
| `xun/scripts/minigames/fishing.gd` | 新增 | 钓鱼状态机，RefCounted，纯逻辑 |
| `xun/scripts/minigames/farming.gd` | 新增 | 6 块田种田逻辑，RefCounted |
| `xun/scripts/minigames/liar_dice.gd` | 新增 | 大话骰结算/借款/胜负计数，RefCounted |
| `xun/scripts/minigames/minigame_rng.gd` | 新增 | 静态工具：确定性 RNG、CSV 解析、数值容错 |
| `xun/data/numbers/minigames_fishing.csv` | 新增 | 25 行鱼，14 列表头按任务卡 |
| `xun/data/numbers/minigames_farming.csv` | 新增 | 10 行作物，9 列表头按任务卡 |
| `xun/data/numbers/minigames_dice.csv` | 新增 | 5 行 NPC，7 列表头按任务卡 |
| `xun/tests/test_ext_minigames_fishing.gd` | 新增 | extends SceneTree，逐条 PASS/FAIL，结尾 RESULT + quit |
| `xun/tests/test_ext_minigames_farming.gd` | 新增 | 同上 |
| `xun/tests/test_ext_minigames_dice.gd` | 新增 | 同上 |
| `xun/docs/ext/minigames/INTEGRATION.md` | 新增 | 类名/方法/信号/存档字段与 GameState 映射建议 |
| `xun/docs/ext/minigames/README.md` | 新增 | 三玩法规则口径、概率数值表、已知偏差 |
| `DELIVERY_EXT-03.md` | 新增 | 本说明 |

## 2. 对照验收标准逐条自检

| 验收项 | 结果（通过/未通过/部分） | 证据路径或测试名 |
| --- | --- | --- |
| Godot 4.8 GDScript、RefCounted、纯逻辑不建节点/不读存档/不用真实时间 | 部分 | 四个脚本静态审查通过；未实机运行 Godot，不能声称实机通过 |
| 随机数用传入 RNG/seed，同 seed 可复现 | 通过（静态） | `minigame_rng.gd:make_rng`；`fishing.gd` / `liar_dice.gd` 的 `to_dict/from_dict` 保存 `rng_seed`+`rng_state` |
| 完整 API（init/start_cast/tick/hook_fish/set_reeling/get_state/to_dict/from_dict 等） | 通过（静态） | 见 `INTEGRATION.md` §2 方法表 |
| CSV 可解析且至少 20 鱼 / 8 作物 / 4 NPC | 通过 | 静态校验输出：25 / 10 / 5 行；表头逐列匹配任务卡 |
| 数据从 CSV 加载且允许构造注入 | 通过（静态） | `set_fish_table / set_crop_table / set_npc_table` |
| 序列化往返与缺字段容错 | 通过（静态） | 测试 `roundtrip_*` / `from_dict_*_safe` 用例 |
| 三条常见鱼 5–20 tick 钓起、乱拉必跑 | 通过（静态模拟） | `README.md` §1.4：合理操作 11 tick 钓起，乱拉 6 tick 跑鱼（非 Godot 实机） |
| 三套测试逐条 PASS/FAIL、RESULT、quit(0/1) | 通过（脚本已交付） | 三个 `test_ext_minigames_*.gd`；`RESULT` 输出格式见脚本 |
| 三套测试 0 失败 0 `SCRIPT ERROR` | 未验证 | 测试脚本已交付，实机运行由用户执行；pass/fail 未实机验证 |
| 只改允许路径、不动主线脚本/现有 CSV/计划书 | 通过 | 清单 13 项均为任务卡允许新增路径 |
| 代码中无注释 | 通过 | 静态扫描 7 个 .gd 文件，零 `#` 注释行 |

## 3. 执行的验证命令与结果

- 命令（在暂存目录执行，校验 CSV 与 GDScript 静态特征并做钓鱼平衡模拟）：
  `python validate.py`
- 结果（实际输出摘要）：

```
CSV OK data/numbers/minigames_fishing.csv: 25 data rows, 14 columns
CSV OK data/numbers/minigames_farming.csv: 10 data rows, 9 columns
CSV OK data/numbers/minigames_dice.csv: 5 data rows, 7 columns
GD OK scripts\minigames\farming.gd: 236 lines, no comments
GD OK scripts\minigames\fishing.gd: 313 lines, no comments
GD OK scripts\minigames\liar_dice.gd: 354 lines, no comments
GD OK scripts\minigames\minigame_rng.gd: 78 lines, no comments
GD OK tests\test_ext_minigames_dice.gd: 116 lines, no comments
GD OK tests\test_ext_minigames_farming.gd: 84 lines, no comments
GD OK tests\test_ext_minigames_fishing.gd: 120 lines, no comments
SIM good play: caught in 11 hooked ticks (target caught 1..20)
SIM reckless: escaped in 6 ticks (target escaped)

ALL STATIC CHECKS PASSED
```

- 静态校验覆盖：CSV 表头逐列比对、行数门槛、id 唯一性与英文小写下划线、数值合法性/非负性、`grow_days` 1–7、稀有度枚举、GDScript 零注释与括号配平。
- 测试脚本已交付，实机运行由用户执行；pass/fail 未实机验证。脚本预期输出格式为 `RESULT pass=N fail=0`（N 为各脚本用例数），此处不作为已验证结果。
- 用户可执行的实机命令（Godot 4.8 路径以本机为准）：

```
godot --headless --path xun --script res://tests/test_ext_minigames_fishing.gd
godot --headless --path xun --script res://tests/test_ext_minigames_farming.gd
godot --headless --path xun --script res://tests/test_ext_minigames_dice.gd
```

- 截图 / manifest / 日志路径：无（未实机运行，未生成截图或日志）

## 4. 与计划书或任务卡的偏差 / 未完成项

- 计划书 §9 副玩法段原文（`specs/立项版v1.3_全文.txt`）经仓库代码检索未取回；三玩法口径以任务卡为准，已在 `README.md` 与 `INTEGRATION.md` 标注。若原文与任务卡细节不符，以计划书为准调表/调常量。
- 三套测试仅静态审查，未在 Godot 4.8 实机运行；`RESULT pass=N fail=0` 未验证。
- 未新增 CSV 的 `.import` 文件；模块以 `FileAccess` 直读，不依赖 Godot 资源导入。
- 大话骰 NPC 自动喊骰/质疑 AI 未实现：任务卡只要求校验与结算接口，出价由上层驱动。
- 借款利息采用「每次借款记 1 坛酒」的简化计数；还款周期与具体酒种由主线定义。
- 最终提交 SHA 未通过 MCP 取得（工具不返回），未虚构。
- GitHub MCP 写入权限 403 属集成 token 缺写权限（team-lead 确认全局问题），已改用 git 提交成功，不视为交付偏差。

## 5. 需要主线接线的事项

- 实例化模块并持有引用；主线负责在合适时机调用 `fishing.tick(delta)`、`farming.advance_day(day)`、骰局的 `make_bid/challenge`。
- 种子发放：新 `farming` 实例无种子，主线需调用 `add_seeds()` 或从 `GameState.materials` 同步 `set_seed_stock()`。
- 奖励入账：`fishing` 的 `last_catch.item/qty` 写入 `GameState.materials/consumables`，`currency` 写入主线浮生钱字段；模块不直接改存档。
- 天数统一：建议以 `GameState.day` 为权威，读档后覆盖 `farming` 的 `day`，或在主线推日流程里同步调用 `farming.advance_day(1)`。
- 存档挂载：建议 `GameState.to_dict/from_dict` 增加顶层 `minigames` 键，容纳三模块 `to_dict()`；务必保存 `rng_seed/rng_state` 以维持可复现。
- 大话骰：用 `can_continue(npc_id)` 在 UI 层拦截第 4 局；`debt` / `interest_wines_owed` 镜像到 `GameState.flags`，利息归零时由主线按一坛酒扣除。
- 完整字段映射与信号清单见 `xun/docs/ext/minigames/INTEGRATION.md`。
