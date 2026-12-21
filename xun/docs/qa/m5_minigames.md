# M5-S5 副玩法三件套（钓鱼 / 种田 / 酒令骰）QA 报告

- 分支：`feat/m5-minigames`
- 基线：本地 main `b0ece49`（远端 main `a3428e2` + M4-6 装备法宝已合入）
- 环境：Linux 云主机，Godot 4.8 stable，headless 回归；截图 xvfb + opengl3 1920×1080（llvmpipe 软件渲染）
- 范围：UI 面板 + 世界入口 + 存档 + 奖励接线；EXT-03 纯逻辑模块（`scripts/minigames/fishing.gd`、`farming.gd`、`liar_dice.gd`、`minigame_rng.gd`）既有行为与数值未改，其既有测试仍全绿。

## 1. 结论

三件套闭环落地：钓鱼（抛竿→等待→咬钩→起竿→拉扯收线→钓起/跑鱼）、种田（选种→播种→浇水→歇一日→成熟→收获，未熟/空地/缺种/占用/越界拒收）、酒令骰（开局→喊价校验→NPC 回合→开盅结算→三负锁定→0 钱不穿负→欠债/利酒记账）。中枢幂等入账，存档往返与脏档容错通过，旧档缺段可回落默认。

- 新测试 `test_m5_minigames_ui.gd`：**pass=79 fail=0**，无 SCRIPT ERROR。
- 全量回归：**total_pass=1527，total_fail=0，script_error=0**（基线 1448 + 本轮 79；25 个测试脚本全 PASS）。
- `validate_data.py`：**pass=125 fail=0**；`validate_data.gd`：**pass=60**。
- `check_localization.py`：**pass=1142 fail=4**；4 条 FAIL 为基线既有（en_US / ja_JP 历史键集合与顺序差异），与本轮 mg 键无关；本轮新增 68 个 `mg.*` 键四语（zh_CN / en_US / ja_JP / zh_TW）齐全同序。
- 实机截图 5 张，逐张肉眼核对：无文字溢出、无控件叠压、按钮状态与文案可读。

## 2. 改动文件（相对仓库根 `xun/`）

### 新增

| 文件 | 说明 |
| --- | --- |
| `scripts/systems/minigame_hub.gd`（+.uid） | 副玩法中枢：三模块实例、累计统计、奖励入账、幂等结算指纹、`to_dict/restore` 容错、新档新手种子、天数同源覆写 |
| `scripts/ui/minigame_panel.gd`（+.uid） | 总面板：钓鱼/种田/酒令骰三页签切换、标题行、关闭与 Esc 回世界 |
| `scripts/ui/minigame_fishing_panel.gd`（+.uid） | 钓鱼面板：抛竿/起竿/按住收线，进度/张力/体力条，渔获与图鉴计数 |
| `scripts/ui/minigame_farming_panel.gd`（+.uid） | 种田面板：种子下拉、6 地块按钮、播种/浇水/歇一日/收获，状态与库存行 |
| `scripts/ui/minigame_dice_panel.gd`（+.uid） | 骰桌面板：NPC 列表、赌注/骰子/喊价/回合，喊价与开盅按钮，欠债行；内置简单 NPC 回合 AI |
| `tests/test_m5_minigames_ui.gd`（+.uid） | 本轮 79 条断言 |
| `tests/capture_m5_minigames.gd`（+.uid） | 实机截图探针 |

### 修改（追加式最小改动）

| 文件 | 改动 |
| --- | --- |
| `scripts/autoload/game_state.gd` | 挂 `minigame_hub`；`to_dict` 增 `minigames` 段；`from_dict` 容错回填并 `sync_day(day)`；`reset` 复位重发种子；既有字段未覆盖 |
| `scripts/main.gd` | 枚举末尾追加 `State.MINIGAME`（既有状态值未动）；建面板、接世界信号与系统面板信号；打开/关闭/Esc 路由；与暂停/对话/战斗互斥（非 WORLD 状态拒绝进入） |
| `scripts/ui/system_panel.gd` | 标题行加「酒肆小游戏」入口按钮，发 `minigame_open_requested`；TABS 数组与既有页签未改 |
| `scripts/world/world_area.gd` | 注册三个 `kind=minigame` 交互点（fishing/farming/dice，占位坐标）；`minigame_requested(kind)` 信号；提示文案 |
| `data/localization/zh_CN.csv` | +68 个 `mg.*` 键（行数 199 → 267） |
| `data/localization/en_US.csv` | +68 个同序 `mg.*` 键 |
| `data/localization/ja_JP.csv` | +68 个同序 `mg.*` 键 |
| `data/localization/zh_TW.csv` | +68 个同序 `mg.*` 键 |
| `tools/validate_data.py` | zh_CN 行数口径 199 → 267 |
| `tests/validate_data.gd` | zh_CN 行数口径 199 → 267 |

## 3. 口径对照

### 钓鱼（EXT-03 fishing.gd）

- 面板只转发：`start_cast` / `hook_fish` / `set_reeling` / `tick`；咬钩窗口、拉扯强度、张力/体力、逃逸概率与奖励数值全部来自模块与 `minigames_fishing.csv`。
- 入账（中枢 `grant_fishing_catch`）：`currency` 入 `flags["money"]`（不穿负）；`item`×`qty` 入 `materials`；`recipe_drop` 去重入 `known_recipes`；`fish_id` 去重入图鉴；渔获计数 +1。同一结果指纹重复调用只入账一次。
- 跑鱼（错过咬钩 / 断线 / 无鱼）不发奖、不计渔获。

### 种田（EXT-03 farming.gd）

- 面板转发：`plant` / `water` / `advance_day` / `harvest`；生长天数、浇水加成、产量、地块数来自模块与 `minigames_farming.csv`。
- 入账（中枢 `grant_harvest`）：`items` 各作物入 `materials`，收获计数 +1；未熟、空地、缺种、地块占用、越界按模块 `error` 映射面板拒收文案。
- 天数同源：读档后中枢把种田内部天数覆写为 `GameState.day`；全局天数流逝系统尚未接（M5 后续），当前「歇一日」按钮是唯一推进口。
- 新手种子：章节 1 作物（酒糟 / 稻穗 / 竹叶 / 茴香 / 青梅）各 3 粒；`reset` 后重发。

### 酒令骰（EXT-03 liar_dice.gd）

- 面板转发：`start_match` / `make_bid` / `challenge` / `can_continue`；喊斋规则、清点、借款与利酒计数来自模块与 `minigames_dice.csv`。
- 结算（中枢 `settle_dice`）：`coin_delta` 回冲 `flags["money"]` 并夹到 ≥0；胜负计数累计；欠债 `dice_debt`、利酒 `dice_interest_wines_owed` 镜像到 flags；借款次数累计。同一结果指纹幂等。
- 三负锁定：模块 `can_continue(npc_id)` 判定，面板把已锁 NPC 按钮置灰。
- NPC 回合：面板内置简单策略（偶数轮抬价：先个数 +1，再同个数大点；否则开盅），仅表现层节奏，不参与规则判定。

### 状态机

- `State.MINIGAME` 加在枚举末尾，既有状态数值未改。
- 入口：世界交互点 `minigame_requested(kind)`；系统面板标题行按钮 `minigame_open_requested`。
- 打开时停用世界、压暗 HUD、清交互提示；Esc / 关闭按钮回 WORLD；非 WORLD 状态拒绝再次进入，与暂停/对话/战斗互斥。

## 4. 测试数字

| 项 | 结果 |
| --- | --- |
| `tests/test_m5_minigames_ui.gd` | pass=79 fail=0 |
| 全量回归 `run_reg.sh` | total_pass=1527，total_fail=0，script_error=0 |
| `tools/validate_data.py` | pass=125 fail=0 |
| `tests/validate_data.gd` | pass=60 |
| `tools/check_localization.py` | pass=1142 fail=4（4 条为基线既有 en/ja 键集合与顺序差异） |
| zh_CN 本地化行数 | 267（199 + 68） |

测试覆盖：三面板打开/关闭/页签切换；钓鱼抛竿→咬钩→起竿→拉扯→钓起与跑鱼、入账一次；种田播种/浇水/歇一日/成熟/收获/未熟拒收/种子余量/地块越界；骰桌开局/喊价越界与偏小校验/开盅结算/NPC 回合/0 钱不穿负/欠债镜像；存档往返、脏档（字符串/数字/数组混入）容错、旧档缺段、reset；MINIGAME 状态机与 Esc；面板按钮链路（直接实例化触发按钮回调）。

## 5. 边界与容错

- 中枢 `restore`：三模块段非字典时重建默认；统计非数字夹 ≥0；图鉴/指纹数组剔除非字符串并去重，指纹上限 256 条防旧档膨胀。
- GameState 旧档无 `minigames` 段：中枢回落默认，不崩；`to_dict` 中枢为空时写空段。
- 浮生钱所有增减经中枢夹到 ≥0，负局短欠只记账不扣成负数。
- 世界点位为占位坐标，`_load_area_config` 按世界边界钳制；M6 场景落地后替换。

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

## 7. 已知问题与 P2 遗留

1. **成就未接线**：钓获 / 种田 / 赌徒对应成就（ACH 12/13/40/41）本轮未挂触发条件；中枢已累计渔获、收获、胜负、借款次数，供后续接成就。
2. **世界点位占位**：三个交互点坐标为白盒排布，待 M6 真实场景点位替换。
3. **全局天数未接**：种田生长推进目前只走面板「歇一日」；全局时间系统落地后需把天数流逝接到 `GameState.day`。
4. **骰桌 NPC AI**：面板内置简单抬价/开盅策略，未走 CSV 难度配置；AI 强弱调参留后续。
5. **旧档种子**：旧档缺 `minigames` 段时回落空种子，不补发新手种子；是否补发给旧档玩家待定。
6. **三负锁定 UI**：锁定判定来自模块 `can_continue`，测试未强制造负局遍历锁定置灰路径（模块层锁定逻辑由 EXT-03 既有测试覆盖）。
7. 截图探针为完成演示路径注入过弱鱼与可控骰子，仅出图用，不改 CSV 与模块数值。

## 8. 待哲确认

- 新手种子口径：章节 1 作物各 3 粒是否合适，是否调整数量或范围。
- 成就 12/13/40/41 触发是否需要在本轮补齐，还是随成就系统阶段再接。
- 三个世界占位点位坐标是否沿用，或等 M6 场景稿再定。
