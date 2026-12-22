# M5-S5 副玩法三件套（钓鱼 / 种田 / 酒令骰）QA 报告

- 分支：`feat/m5-minigames`
- 基线：本地 main `b0ece49`（远端 main `a3428e2` + M4-6 装备法宝已合入）
- 环境：Linux 云主机，Godot 4.8 stable，headless 回归；截图 xvfb + opengl3 1920×1080（llvmpipe 软件渲染）
- 范围：UI 面板 + 世界入口 + 存档 + 奖励接线 + 成就触发 + 借款还款；EXT-03 纯逻辑模块既有行为与数值未改，本轮仅在 `liar_dice.gd` 追加还款/结清利酒两个方法，其既有测试仍全绿。

## 1. 结论

三件套闭环落地：钓鱼（抛竿→等待→咬钩→起竿→拉扯收线→钓起/跑鱼）、种田（选种→播种→浇水→歇一日→成熟→收获，未熟/空地/缺种/占用/越界拒收）、酒令骰（开局→喊价校验→NPC 回合→开盅结算→三负锁定→0 钱不穿负→欠债/利酒记账→还款结清）。成就 ach_12/13/40/41 已接真实触发；存档往返与脏档容错通过；旧档缺段按默认口径补发新手种子。

- 新测试 `test_m5_minigames_ui.gd`：**pass=110 fail=0**，无 SCRIPT ERROR。
- 全量回归：**total_pass=1558，total_fail=0，script_error=0**（基线 1448 + 本轮 110；EXT-03 三模块测试 dice 38 / farming 28 / fishing 19 全 PASS）。
- `validate_data.py`：**pass=125 fail=0**；`validate_data.gd`：**pass=60**。
- `check_localization.py`：**pass=1162 fail=4**；4 条 FAIL 为基线既有（en_US / ja_JP 历史键集合与顺序差异），与本轮 mg 键无关；`mg.*` 键四语（zh_CN / en_US / ja_JP / zh_TW）齐全同序。
- 实机截图 5 张，逐张肉眼核对：无文字溢出、无控件叠压、按钮状态与文案可读。

## 2. 改动文件（相对仓库根 `xun/`）

### 新增

| 文件 | 说明 |
| --- | --- |
| `scripts/systems/minigame_hub.gd`（+.uid） | 副玩法中枢：三模块实例、累计统计、奖励入账、结算指纹（带自增序号）、`to_dict/restore` 容错、新手种子补发、天数取较大值、成就触发、借款还款 |
| `scripts/ui/minigame_panel.gd`（+.uid） | 总面板：钓鱼/种田/酒令骰三页签切换、标题行、关闭与 Esc 回世界 |
| `scripts/ui/minigame_fishing_panel.gd`（+.uid） | 钓鱼面板：抛竿/起竿/按住收线，进度/张力/体力条，渔获与图鉴计数 |
| `scripts/ui/minigame_farming_panel.gd`（+.uid） | 种田面板：种子下拉、6 地块按钮、播种/浇水/歇一日/收获，状态与库存行 |
| `scripts/ui/minigame_dice_panel.gd`（+.uid） | 骰桌面板：NPC 列表、赌注/骰子/喊价/回合、还款按钮，欠债/利酒行；内置简单 NPC 回合 AI |
| `tests/test_m5_minigames_ui.gd`（+.uid） | 本轮 110 条断言 |
| `tests/capture_m5_minigames.gd`（+.uid） | 实机截图探针 |

### 修改（追加式最小改动）

| 文件 | 改动 |
| --- | --- |
| `scripts/autoload/game_state.gd` | 挂 `minigame_hub`；`to_dict` 增 `minigames` 段；`from_dict` 容错回填并 `sync_day(day)`；`reset` 复位重发种子；既有字段未覆盖 |
| `scripts/main.gd` | 枚举末尾追加 `State.MINIGAME`（既有状态值未动）；世界点位与系统面板双入口；PANEL 状态下点入口先关系统面板再进副玩法；打开/关闭/Esc 路由；与暂停/对话/战斗互斥 |
| `scripts/ui/system_panel.gd` | 标题行加「酒肆小游戏」入口按钮，发 `minigame_open_requested`；TABS 数组与既有页签未改 |
| `scripts/world/world_area.gd` | 注册三个 `kind=minigame` 交互点（fishing/farming/dice，占位坐标）；`minigame_requested(kind)` 信号；提示文案 |
| `scripts/minigames/liar_dice.gd` | 追加 `repay_debt(amount)` / `clear_interest_wines(count)` 两个还款方法；既有借款、利息、结算规则未改 |
| `data/localization/zh_CN.csv` / `en_US.csv` / `ja_JP.csv` / `zh_TW.csv` | 各追加 `mg.*` 键；zh_CN 行数 199 → 271 |
| `tools/validate_data.py`、`tests/validate_data.gd` | zh_CN 行数口径同步为 271 |
| `data/legacy/achievements.csv`、`docs/release/achievements_copy.md` | ach_40 条件文案由「全部 20 种鱼」改为「集齐全部鱼种」，与鱼表实际口径对齐 |

## 3. 口径对照

### 钓鱼（EXT-03 fishing.gd）

- 面板只转发：`start_cast` / `hook_fish` / `set_reeling` / `tick`；咬钩窗口、拉扯强度、张力/体力、逃逸概率与奖励数值全部来自模块与 `minigames_fishing.csv`。
- 入账（中枢 `grant_fishing_catch`）：`currency` 入 `flags["money"]`（不穿负）；`item`×`qty` 入 `materials`；`recipe_drop` 去重入 `known_recipes`；`fish_id` 去重入图鉴；渔获计数 +1。
- 指纹带自增序号：同参数的两次独立渔获不被误判重复入账；同一动作的双击单次防护由面板层保证。
- 跑鱼（错过咬钩 / 断线 / 无鱼）不发奖、不计渔获。

### 种田（EXT-03 farming.gd）

- 面板转发：`plant` / `water` / `advance_day` / `harvest`；生长天数、浇水加成、产量、地块数来自模块与 `minigames_farming.csv`。
- 入账（中枢 `grant_harvest`）：`items` 各作物入 `materials`，收获计数 +1；未熟、空地、缺种、地块占用、越界按模块 `error` 映射面板拒收文案。
- 天数同源：读档 `sync_day` 取 `GameState.day` 与种田天数的较大值，不把种田进度覆写回滚；全局天数流逝系统尚未接，当前「歇一日」按钮是唯一推进口。
- 新手种子【已拍板】：章节 1 作物（酒糟 / 稻穗 / 竹叶 / 茴香 / 青梅）各 5 粒；新档、`reset`、旧档迁移补发同一口径；已有库存只补齐不清零。

### 酒令骰（EXT-03 liar_dice.gd）

- 面板转发：`start_match` / `make_bid` / `challenge` / `can_continue`；喊斋规则、清点、借款与利酒计数来自模块与 `minigames_dice.csv`。
- 结算（中枢 `settle_dice`）：`coin_delta` 回冲 `flags["money"]` 并夹到 ≥0；胜负与连赢计数累计；欠债 `dice_debt`、利酒 `dice_interest_wines` 镜像到 flags；借款次数累计。
- 还款（中枢 `repay_debt`）：
  - 浮生钱不足欠款 → 拒绝（`insufficient_money`），欠款不动。
  - 浮生钱够 → 还清欠款；利酒逐坛从玩家库存扣，按库存顺序取第一坛有货的酒；库存不足的部分保留挂账，不清零。
  - 还款后 flags 欠债 / 利酒行同步刷新；欠款为 0 且无利酒挂账时还款按钮置灰。
- 三负锁定：模块 `can_continue(npc_id)` 判定，面板把已锁 NPC 按钮置灰。
- NPC 回合：面板内置简单策略（偶数轮抬价：先个数 +1，再同个数大点；否则开盅），仅表现层节奏，不参与规则判定。

### 成就触发（ach_12 / 13 / 40 / 41）

条件读中枢累计统计，解锁走 `GameState.unlock_achievement`，已解锁不重复入账：

| 成就 | 条件 | 数据来源 |
| --- | --- | --- |
| ach_12 赌到最后 | 酒令骰连赢 5 把 | 中枢 `dice_streak`（负场清零） |
| ach_13 输光了还能借 | 借款一次 | 中枢 `dice_borrows` ≥ 1 |
| ach_40 钓的不是鱼 | 图鉴集齐鱼表全部种类 | `fish_codex` 与钓鱼表行数比对 |
| ach_41 良田十亩 | 收成第 10 次 | 中枢 `harvests` ≥ 10 |

### 状态机

- `State.MINIGAME` 加在枚举末尾，既有状态数值未改。
- 入口：世界交互点 `minigame_requested(kind)`；系统面板标题行按钮 `minigame_open_requested`。PANEL 状态下点入口先关系统面板再进副玩法（参照酿酒面板流程）；其余状态（暂停/对话/战斗）互斥拦截。
- 打开时停用世界、压暗 HUD、清交互提示；Esc / 关闭按钮回 WORLD。

## 4. 测试数字

| 项 | 结果 |
| --- | --- |
| `tests/test_m5_minigames_ui.gd` | pass=110 fail=0 |
| 全量回归 `run_reg.sh` | total_pass=1558，total_fail=0，script_error=0 |
| `tools/validate_data.py` | pass=125 fail=0 |
| `tests/validate_data.gd` | pass=60 |
| `tools/check_localization.py` | pass=1162 fail=4（4 条为基线既有 en/ja 键集合与顺序差异） |
| zh_CN 本地化行数 | 271 |

测试覆盖：三面板打开/关闭/页签切换；钓鱼抛竿→咬钩→起竿→拉扯→钓起与跑鱼、第二次同量渔获照常入账；种田播种/浇水/歇一日/成熟/收获/未熟拒收/种子余量/地块越界；骰桌开局/喊价校验/开盅结算/NPC 回合/0 钱不穿负/欠债镜像；还款三条路径（有钱有酒结清扣酒 / 钱不足拒绝 / 酒不足债清挂账）；成就 12/13/40/41 触发与不重复入账；新手种子 5 粒、旧档缺段/空段/坏类型三种迁移补发且已有数据不覆盖；存档往返、脏档容错、reset；MINIGAME 状态机、Esc、PANEL→MINIGAME 入口转移；面板按钮链路（直接实例化触发按钮回调）。

## 5. 边界与容错

- 中枢 `restore`：三模块段非字典时重建默认；统计非数字夹 ≥0；图鉴/指纹数组剔除非字符串并去重，指纹上限 256 条防旧档膨胀；`dice_streak` 缺段回落 0。
- 旧档迁移：缺 `minigames` 段 / 空段 / 坏类型（字符串、数字、数组混入）三种情况均按默认补发章节 1 作物各 5 粒；已存种子、渔获计数等数据只叠加/保留，不清零。【已拍板：旧档补发口径】
- 浮生钱所有增减经中枢夹到 ≥0，负局短欠只记账不扣成负数。
- 世界点位为占位坐标，`_load_area_config` 按世界边界钳制；按哲口径，等 M6 真实场景落地后在合并/收尾时替换，本轮不动坐标。

## 6. 截图清单（PNG 仅本地，未入 git）

目录：`/home/user/Doubao/chats/38461253024314370/.work/cloud/wt-m5mini/xun/docs/qa/screenshots_m5_minigames/`

| 文件 | 内容 |
| --- | --- |
| `01_fishing_caught.png` | 钓鱼页：钓起探针鲫鱼，奖励行与渔获/图鉴计数 |
| `02_farming_planted.png` | 种田页：地块播种浇水后生长态，种子余量扣减 |
| `03_farming_matured.png` | 种田页：作物成熟待收 |
| `04_dice_settle.png` | 骰桌页：开盅结算结果行，对局清场后按钮态 |
| `05_farming_harvested.png` | 种田页：收获入库后地块清空、库存入账 |

渲染为 llvmpipe 软件渲染，截图只作 UI 观感与链路冒烟；FPS 不作独显 60FPS 结论。

## 7. 已知问题与遗留

1. **世界点位占位**：三个交互点坐标为白盒排布；按哲口径等 M6 真实场景落地后替换，本轮保留跑通闭环。
2. **全局天数未接**：种田生长推进目前只走面板「歇一日」；全局时间系统落地后需把天数流逝接到 `GameState.day`（读档已取较大值防回滚）。
3. **骰桌 NPC AI**：面板内置简单抬价/开盅策略，未走 CSV 难度配置；AI 强弱调参留后续。
4. **三负锁定 UI**：锁定判定来自模块 `can_continue`，测试未强制造负局遍历锁定置灰路径（模块层锁定逻辑由 EXT-03 既有测试覆盖）。
5. **还款扣酒品种**：利酒按库存顺序取第一坛有货的酒，未指定酒种；若后续要限定特定酒种再调。
6. 截图探针为完成演示路径注入过弱鱼与可控骰子，仅出图用，不改 CSV 与模块数值。

## 8. 待哲确认

- 还款扣酒是否限定特定酒种（当前任取库存第一坛）。
- 利酒挂账在玩家无酒期间是否需要别的偿还/计息规则（当前挂账不清零，下次有酒再扣）。
- 三个世界占位点位坐标沿用至 M6 场景落地（哲已确认本轮不动）。
