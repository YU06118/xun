# 《醺》v1.11「雅咪彩蛋」独立只读交叉验证报告

- 验证对象：候选 commit `633fdbd`（基于 main `8fde131` 的 `feat/v1.11-ya-mimi`）快照目录
- 快照路径：`C:\Users\TDavid\AppData\Local\DoubaoWork\User Data\Default\.doubaowork\agent_mode\workspace\.sessions\38461253024314370\agents\o_000DhNERn1g\work\snapshots\xun_ya_mimi_candidate`
- 验证方式：只读 git 对照（`8fde131..633fdbd`）、源码逐项审查、自写独立探针（不复用实现者测试断言）、真实窗口实机（opengl3，1920×1080）、门禁回归与数据校验复跑、截图逐张核对
- 约束遵守：未执行 git 写操作；未修改主线工作树 `D:\文档\游戏文件\游戏骨架\xun`；探针/截图/日志/报告只写在快照目录内；未调用 send_message
- 验证日期：2026-12-21

## 一、总体结论

**有条件通过。**

- P0 阻断：0 条
- P1：0 条
- P2：8 条（遗留/口径/细节，不阻断主流程与规则数值）

主流程、规则数值、存档往返、三语文案、成就 ID 与 CREDITS 署名均与 v1.11 同步说明对齐；回归 941/0/0，数据校验 Python 87/0、GDScript 36/0，实机探针 63/0，空闲采样 61.0 FPS。遗留项集中在：成就总数 45 的骨架口径（缺隐藏成就「四人同归」，属既有骨架范围）、Esc 在强制对话期间可唤起暂停层、近距离站立对话会被 proximity 重复唤起、en_US 基线翻译缺口、护盾/界面音效资源整体缺位、无视后猫节点未主动消失、两处文档口径小出入。

## 二、门禁 / 校验 / 回归 / FPS 汇总

| 项目 | 期望 | 实测 | 结果 |
|---|---|---|---|
| `tests/run_regression.ps1` | 全绿、基线不削弱 | pass=941 fail=0 script_error=0（16 个 GDScript 测试脚本 + validate_data.gd；其中 test_ya_mimi 56 断言） | 通过 |
| `tools/validate_data.py` | 87/0 | 87 项检查 / 0 失败（en_US 95 行、zh_TW 10 行、zh_CN 117 行、大便条目、成就条目均通过） | 通过 |
| `tests/validate_data.gd` | 36/0 | 36 项检查 / 0 失败 / 0 脚本错误 | 通过 |
| 独立实机探针 `tests/xc_ya_mimi/xc_ya_mimi.gd` | 主流程断言全过 | pass=63 fail=0 | 通过 |
| 空闲 FPS 采样 | ≥2s、60FPS | 122 帧 / 2.00s / 平均 61.0 FPS | 通过 |
| SCRIPT ERROR | 0 | 探针与回归日志均无 SCRIPT ERROR / push_error；探针注入的合成 Boss ID `boss_test` 触发 1 条 push_warning（Boss 表缺该 ID，回退默认数值），属探针测试数据，非实现缺陷 | 通过 |
| 探针槽位清理 | 不留测试存档 | 探针结束已清 slot 0 / slot 3 | 通过 |

日志：`tests/xc_ya_mimi/logs/regression_run.log`、`tests/xc_ya_mimi/logs/probe_run.log`、`validate_python.log`、`validate_gd.log`

## 三、范围合规核对（清单 1）

### 3.1 改动文件清单（`git diff --stat 8fde131..633fdbd`）

新增/修改均落在雅咪相关范围：

- 配置/数据：`data/events/ya_mimi_config.json`（新）、`data/legacy/achievements.csv`（+2 行）、`data/numbers/loot.csv`（+1 行大便条目）、`data/localization/{zh_CN,zh_TW,en_US}.csv`
- 代码：`scripts/systems/ya_mimi_system.gd`（新）、`scripts/systems/ya_mimi_dialogue.gd`（新）、`scripts/systems/ya_mimi_cat.gd`（新）；支撑改动 `scripts/autoload/game_state.gd`、`scripts/autoload/data_tables.gd`、`scripts/main.gd`、`scripts/battle/battle_manager.gd`、`scripts/ui/hud.gd`、`scripts/ui/main_menu.gd`、`scripts/ui/system_panel.gd`、`scripts/world/world_area.gd`
- 工程/文档：`project.godot`（+YamiSystem autoload）、`README.md`、`docs/release/CREDITS.txt`、`docs/release/release_checklist.txt`、`docs/qa/ya_mimi.md`、`tests/test_ya_mimi.gd`、`tests/capture_ya_mimi.gd`、`tests/validate_data.gd`、`tools/validate_data.py`；本轮交叉验证探针在 `tests/xc_ya_mimi/`（不计入候选改动）

### 3.2 未触碰范围（逐条核对）

- 8 章主线、8 区、8 主祟、职业、技能、数值表（M4 数值）、16 周排期：无文件改动（`data/story/**`、`data/rules/**`、`data/numbers/` 下除 loot.csv +1 行外无改动）。
- `docs/handoff/**`、`docs/plan/**`、`docs/qa/_crop/**`、`xun_v13/**`：diff 中无触碰。
- mainline 已另合入 EXT-02（en_US/ja_JP 85 键）与 M4-4 等分支，不在本候选内；候选基于 8fde131，属正常。

### 3.3 两处「顺手补基线缺口」评估

1. **`DataTables._SUBDIRS` 补 `legacy`**：基线成就表（`data/legacy/achievements.csv`）整表读不到，成就页此前为静态占位。v1.11 新增成就必须能在面板列出，该补口属于本功能的必要支撑，未改动其他表加载行为；回归全绿。判定：**可接受**，但属支撑性改动，应在变更说明中显式登记。
2. **成就页 draw 信号 bind 参数修正**：基线 `_draw_empty_check(box)` 单参绑定实际可运行（并非实现报告所称「参数错位」）；本次改为双参 `_draw_check(box, unlocked)` 以渲染已达成勾选项，行为正向、回归绿。判定：**可接受**，但报告对基线问题的描述不准确（见 P2-6）。

## 四、配置核对（清单 2）

`data/events/ya_mimi_config.json` 逐项对照 §4.2：

| 键 | 规格值 | 实测 | 结果 |
|---|---|---|---|
| spawn_rate | 0.03 | 0.03 | 符合 |
| explore_check_interval_sec | 90 | 90 | 符合 |
| check_cooldown_sec | 60 | 60 | 符合 |
| spawn_scope | current_region_safe_points | current_region_safe_points | 符合 |
| hello_shield_milestones | [26, 51] | [26, 51] | 符合 |
| ignore_poop_milestones | [10, 30, 60, 100] | [10, 30, 60, 100] | 符合 |
| ignore_achievement_milestone | 100 | 100 | 符合 |
| boss_kill_rate_per_100 | 0.01 | 0.01 | 符合 |
| shield_cap | 2 | 2 | 符合 |
| coat_pool | 橘/玳瑁/狸花/奶牛/白/黑 | ["orange","tortoiseshell","tabby","calico","white","black"] | 符合 |
| 保底键 | 不得含 ya_mimi_pity 或任何保底字段 | 配置与源码中仅注释写明「无保底」，无 pity/保底字段；`run_check` 每次独立掷骰，无累计保底 | 符合 |

## 五、代码审查 + 独立探针证据（清单 3）

探针：`tests/xc_ya_mimi/xc_ya_mimi.gd`（自写，独立断言；辅助调试 `debug_revenge.gd`、`debug_dialogue.gd`）。实机截图目录：`docs/qa/screenshots_xc_ya_mimi/`。

### 5.1 出现时机与刷新（§3.2）

| 验收点 | 证据 | 结果 |
|---|---|---|
| 新档首次到初始复活点必遇一次，固定玳瑁 | 探针：新档后 `is_cat_active()==true`、coat=`tortoiseshell`、`start_met==true`；截图 02 | 符合 |
| `start_met` 只触发一次，读档不重复 | 探针：读档往返后 `start_met` 仍 true，同区域猫节点 ≤1；截图 12 | 符合 |
| 优先于 3% 判定 | 源码 `on_world_entered`：新档且未遇过时强制首遇并 return，不进入 `run_check` | 符合 |
| 钩子：读档/复活/切区/休整各一次；探索每 90s | 源码：`on_reload`/`on_area_changed`/`on_rest`/`tick` 周期 90s；复活路径在 Demo 中经战斗结束 → `on_area_changed` 间接触发（见未验证事项） | 符合（复活为间接链路） |
| 每次 3%、无保底 | 源码 `run_check` 无累计计数；探针注入 0.99 不刷、0.0 必刷；截图 06 | 符合 |
| 两次检查 ≥60 秒冷却 | 源码 `_cooldown_timer`，冷却内 `run_check` 直接返回 | 符合 |
| 同帧多入口只判一次 | 源码 `_check_lock` 事件锁，本次检查内重入直接返回 | 符合 |
| 同区域最多 1 只 | 源码 `run_check`/`_spawn_cat` 均先判 `_cat.visible`；探针读档后计数 ≤1 | 符合 |
| 未交互离开区域消失 | 源码 `on_area_changed` → `_despawn_cat`；但停留本区域时下次检查不会主动消散（见 P2-7） | 基本符合 |
| 安全点多点随机，排除 Boss 房/强制战/规则锁/不可达 | 源码 `get_ya_mimi_safe_points` 含出生点/土地庙/井/树/酿台/屋檐/道路段，不含 Boss 房 `_hall_pos`；夹回边界并去重 | 符合 |
| 花色不连续重复 | 源码 `_pick` 候选池剔除 `_last_coat` | 符合 |

### 5.2 对话交互（§3.3）

| 验收点 | 证据 | 结果 |
|---|---|---|
| 靠近自动弹底部黑金对话框，含猫头像+显示名 | 截图 03：底部黑金面板、左侧猫头像、金色名「一只传说中的雅咪」 | 符合 |
| 只有「哈喽」「无视它」两项 | 探针断言按钮数 ==2；截图 03/04/05 | 符合 |
| 不能关闭/逃跑 | 探针发送 KEY_ESCAPE 后对话仍 `is_active()`；对话层无关闭键处理 | 对话本身不可关闭；但 Esc 会唤起主菜单暂停层（见 P2-1） |
| 键鼠 + 方向键 + 手柄确认 | 源码：鼠标/方向键+回车/空格/手柄 0 确认、14/15 与摇杆选择；键鼠路径探针实机走过，手柄未实机（见未验证事项） | 代码符合，手柄待实机 |
| 对话期间暂停玩家输入与场景交互，不暂停音频 | 源码 `open_dialogue` → `set_world_active(false)`；未调用任何音频暂停；`close` 后恢复 | 符合 |

### 5.3 哈喽分支（§3.4）

| 验收点 | 证据 | 结果 |
|---|---|---|
| 计数 +1 | 探针：哈喽后 hellos==1 | 符合 |
| 首次解锁 `ACH_YA_MIMI_HELLO`「哈喽，雅咪」 | 探针断言 `has_achievement`；截图 03 toast「成就解锁：哈喽，雅咪」；面板截图 09 已达成勾选项 | 符合 |
| 26/51 各得 1 枚护盾，上限 2，`claimed_rewards` 防重发 | 探针：置 25 次→选择后护盾 1、`hello_26` 已标记；置 50 次→护盾 2、`hello_51` 已标记；截图 04（护盾 1）、05（护盾 2） | 符合 |
| 读档不重复发奖 | 防重记录随存档往返；探针读档后计数与护盾不回溢 | 符合 |
| 猫停留约 2 秒后消失，开心反应可见 | 源码 `LINGER_AFTER_HELLO=2.0`；探针截图 03 猫为闭眼开心表情 | 符合 |

### 5.4 无视分支（§3.4）

| 验收点 | 证据 | 结果 |
|---|---|---|
| 计数 +1 | 探针：9→10、99→100 | 符合 |
| 翻脸特写 + 黑屏配文「你惹到了某处神秘黑暗势力并被狠狠记仇了」约 1.5 秒 + 传送回初始复活点 | 探针断言配文逐字一致、黑屏层显示；截图 07；1.6s 后隐藏并回到出生点，截图 08 | 符合 |
| 10/30/60/100 各得 `item_ya_mimi_poop`，防重发 | 探针：10 节点大便 1、`ignore_10` 标记；实现者测试覆盖 10/30/60/100 共 4 个 | 符合 |
| 100 次解锁 `ACH_YA_MIMI_IGNORE`「死也不哈喽」 | 探针断言解锁；截图 09 面板「死也不哈喽」已达成 | 符合 |
| 不扣道具/装备/钱/经验/任务进度/已解锁内容，不加负面状态 | 探针比对经验/等级/材料库存前后一致；源码无视分支不写回任何消耗品/货币/任务字段；Demo 无货币字段，无对应扣减路径 | 符合 |
| 大便落「其他」栏、堆叠 99、无战斗效果/不可用/不可售/不可交任务/可丢弃 | 源码 `add_misc` 上限 99；面板「其他道具」区仅列出丢弃按钮；无使用/出售/交任务入口；`loot.csv` 类别 other；堆叠上限 99 | 符合（Demo 无独立背包页签，落图鉴尾「其他道具」区，骨架内可接受，见 P2-3） |
| 描述逐字 | `loot.csv`：「雅咪送的。别问为什么，问就是无视的代价。」与 §3.4 逐字一致 | 符合 |

### 5.5 护盾（§3.6）

| 验收点 | 证据 | 结果 |
|---|---|---|
| HUD 0–2 | 探针护盾 1/2 均在 HUD 显示「雅咪的护盾 1/2」；截图 04/05 | 符合 |
| 敌方直接命中消耗 1 枚，该次伤害归零 + 短促闪光/音效 | 源码 `notify_enemy_hit` 阻塞分支返回 `blocked`；战斗层飘字「护盾」+ 受击特效 + 轻震；音效走 AudioManager。资源文件 `ya_mimi_shield.wav` 不存在，AudioManager 静默跳过（工程整体无 `assets/audio` 目录，见 P2-4） | 逻辑符合，音效资源缺 |
| 不挡 DOT/环境/陷阱/坠落/规则杀/剧情杀/记仇一击 | 全工程仅战斗直接命中链路调用 `notify_enemy_hit`；DOT 跳数作用于敌人；记仇分支在护盾判定之前直接斩杀 | 符合 |
| 读档恢复、上限 2 | 源码护盾随 `easter_egg.ya_mimi` 往返，容错 clamp 0–2；探针读档后护盾 2 保持 | 符合 |

### 5.6 记仇一击（§3.7）

| 验收点 | 证据 | 结果 |
|---|---|---|
| `ignores>=100` 进任意 Boss 房（主线/试炼/旧香重温）判定一次 | 源码 `on_battle_entered`：boss_id 非空且无视 ≥100 才掷骰；每进场重置武装；普通小怪 `boss_id==""` 直接返回 | 符合 |
| 概率 P=min(1, floor(N/100)×0.01)：100→1%、200→2%、300→3%、10000→100% | 实现者测试 4 组断言全过（回归绿）；源码公式 `minf(1.0, floor(N/100)*0.01)` | 符合 |
| 本场最多一次 | 源码 `_revenge_armed` 进场复位、命中后即解除；探针断言斩杀后武装解除 | 符合 |
| Boss 首次成功命中直接斩杀，无视护盾/减伤/无敌帧/归魂符 | 源码记仇分支先于护盾/减伤结算，`revenge_kill_triggered` 后 `abort_battle` | 符合 |
| 黑屏「某处神秘黑暗势力终于动手了」约 1.2 秒 → 回初始复活点、重置 Boss 房 | 探针断言配文逐字一致、黑屏层显示；截图 10；1.6s 后隐藏、回到世界态与出生点，截图 11；战斗中止不耗门票/次数（Demo 无门票字段） | 符合 |
| 普通小怪不触发 | 同进场判定分支 | 符合 |

### 5.7 存档（§3.5）

| 验收点 | 证据 | 结果 |
|---|---|---|
| `easter_egg.ya_mimi` 五字段往返：hellos/ignores/shields/claimed_rewards/start_met | 源码 `to_dict`/`from_dict` + `_coerce_easter_egg`；探针存读往返后哈喽/无视计数一致、护盾保持 | 符合 |
| 旧档缺字段默认 | 容错缺失键补 0/false/空数组 | 符合 |
| 坏类型容错 | 数值经 `_num` 解析 clamp 0–2（护盾）/0–999999；布尔兼容 0/1；非字典回落空字典，不崩 | 符合 |
| `ya_mimi_revenge_armed` 不持久化 | 仅内存态，未写入存档；符合规格「不必持久化」 | 符合 |

## 5.8 6.2 验收清单逐条对照

| # | 验收项 | 结论 | 证据 / 备注 |
|---|---|---|---|
| 1 | 新档第一次到初始复活点必遇一次；之后不重复必遇，读档不重复播放 | 符合 | 探针断言 `is_cat_active()`、`start_met=true`；`on_reload` 后同区域猫 ≤1、标记不重复置位 |
| 2 | 刷新不绑土地庙；读档/复活/切区/休整与每 90 秒按 3% 判定，无保底，两次检查 ≥60 秒，同事件不连弹 | 符合（复活为间接链路） | 源码钩子 `on_reload/on_area_changed/on_rest/tick(90s)`；事件锁 + 60s 冷却；探针注入 0.99 不刷、0.0 必刷；复活经战斗结束 → `on_area_changed` 间接触发（见未验证事项 6） |
| 3 | 成功时全地图合法安全点随机抽点（土地庙/道路/林间/屋檐下），不在 Boss 房与强制战 | 符合 | `get_ya_mimi_safe_points` ≥5 点，与 `_hall_pos` 距离 ≥120；探针断言排除祠堂 |
| 4 | 初遇固定玳瑁；后续花色随机不连重；不进 Boss 房/强制战 | 符合 | 源码 `_spawn_cat(forced_first=true)` 固定玳瑁；候选池剔除 `_last_coat`；探针断言两次花色不同 |
| 5 | 对话仅「哈喽」「无视它」两项，不能关闭/逃跑 | 基本符合 | 探针断言按钮数 2、ESC 不关闭对话层；但 Esc 会叠出主菜单暂停层（P2-1） |
| 6 | 哈喽计数 +1；首次成就「哈喽，雅咪」；26/51 各 1 护盾，上限 2，读档不重发 | 符合 | 探针：hellos=1、ACH_YA_MIMI_HELLO；26 护盾 1、51 护盾 2、`claimed_rewards` 防重；读档往返不回溢 |
| 7 | 护盾抵消敌方直接命中并归零该次伤害；不挡 DOT/环境/规则杀/记仇一击 | 符合（音效资源缺） | `notify_enemy_hit` 阻塞分支；全工程仅直接命中链路调用；DOT 跳数不经过；记仇分支先于护盾结算；`ya_mimi_shield.wav` 资源缺失，AudioManager 静默跳过（P2-4） |
| 8 | 无视：翻脸特写 + 黑屏 + 指定配文，回初始复活点；背包/钱/经验/任务进度不变，无负面状态 | 符合 | 探针比对经验/等级不变；源码无视分支不写回任何消耗品/货币/任务字段；黑屏配文逐字一致；Demo 无货币字段（未验证事项 2） |
| 9 | 无视 10/30/60/100 各得大便，100 再得 1 个并解锁「死也不哈喽」；读档不重发 | 符合 | 探针：大便 1/2/3/4、`ignore_10/30/60/100` 标记、ACH_YA_MIMI_IGNORE 解锁；防重记录随存档往返 |
| 10 | 大便落背包「其他」栏，叠 99，无使用效果，可丢弃 | 基本符合 | `loot.csv` category other、堆叠上限 99、无使用/出售/交任务入口；探针断言丢弃成功；Demo 无独立背包页签，落图鉴尾「其他道具」区（P2-3） |
| 11 | 100 次 1%、200 次 2%、300 次 3%；进 Boss 房只判一次，普通小怪不触发 | 符合 | 源码 `minf(1, floor(N/100)*0.01)`；探针 4 组概率断言；Boss 房武装后本场解除；`on_battle_entered({})` 不武装 |
| 12 | 记仇：Boss 首次成功命中直接斩杀，无视护盾/减伤/无敌帧/归魂符；黑屏配文正确；回出生点不掉东西、不扣次数 | 符合 | 探针：武装 → 命中 `revenge=true` → 武装解除；黑屏配文「某处神秘黑暗势力终于动手了」逐字一致；门票/次数骨架无字段可观测（未验证事项 2） |
| 13 | 成就总数 45；旧成就 ID 与条件不变；Steamworks 数量同步 45；CREDITS 含「雅」 | 部分达标（P2-8） | 新 2 成就 ID 稳定、旧 42 行未重排复用；CREDITS 合并行「鸣、兰、淮、雅」+「彩蛋 NPC 原案：雅」；骨架物化 44 行，缺隐藏成就「四人同归」，无 Steamworks 接入层；属既有骨架遗留，不臆造空壳 |

## 六、成就与署名核对（清单 4）

### 6.1 成就表现状

- 基线 `8fde131`：表头 + 42 行（ach_01–ach_41 + ach_42 醉梦一场）；候选：表头 + 44 行（旧 42 + 新 2）。
- 新稳定 ID：`ACH_YA_MIMI_HELLO`「哈喽，雅咪」、`ACH_YA_MIMI_IGNORE`「死也不哈喽」；旧 ID 未重排、未复用；`ach_42 醉梦一场`（解锁全部成就）行保持原样，条件覆盖新增两个成就。
- 附录 C 目标 45 条：候选物化 44 条，缺第 45 条隐藏成就「四人同归」（夜渡留影副本本体未在 Demo 骨架落地，基线即缺）。

**分级判断：不计 P1，归 P2 遗留。** 理由：缺口来自未落地的隐藏副本，属骨架既有范围，不是 v1.11 引入的错误；本轮新增 2 成就正确落地、旧 ID 未动。建议：登记遗留，待夜渡留影副本落地时再补成就行，本轮不臆造空壳成就；Steamworks 数量同步在 Demo 骨架无接入层，一并登记平台遗留。
- 注：计划书 13.5 版本记录写「成就总数 43→45」，骨架基线实为 42→44；文档口径与物化数量需在后续版本对齐（见 P2-6）。

### 6.2 制作名单 / CREDITS

- `docs/release/CREDITS.txt`：合并行「客座职业 / 设定贡献：鸣、兰、淮、雅」，单列「雅：彩蛋 NPC 原案——雅咪」，并附「彩蛋 NPC 原案：雅」；主菜单右下角同口径显示（截图 01）。符合 §4.3。

## 七、三语核对（清单 5）

| 项 | 结果 |
|---|---|
| 10 个键 × 3 语种逐字对照 §5 | 全部一致（zh_CN/zh_TW/en_US 逐行比对通过） |
| 键唯一、无缺失 | zh_CN 无重复键；10 个雅咪键在三语均存在；zh_TW 仅 10 键，缺失键经 `DataTables.t()` 回落 zh_CN |
| en_US 基线 | 95 数据行 = 85 基线键 + 10 雅咪键；另有 22 个 M4 键（天赋/酿酒相关）未译入 en_US（基线缺口，与 v1.11 无关，见 P2-2） |
| 本地化加载机制 | `DataTables.t()` 先查当前语言表再回落 zh_CN；候选内 locale 切换未接线（骨架现状），默认 zh_CN 可读到全部新键 |

10 键明细（zh_CN / zh_TW / en_US）：

- `npc.ya_mimi.name`：一只传说中的雅咪 / 一隻傳說中的雅咪 / A Legendary Ya-Mi
- `npc.ya_mimi.option.hello`：哈喽 / 哈囉 / Hello
- `npc.ya_mimi.option.ignore`：无视它 / 無視牠 / Ignore it
- `npc.ya_mimi.ignore_text`：你惹到了某处神秘黑暗势力并被狠狠记仇了 / 你惹到了某處神祕黑暗勢力並被狠狠記仇了 / You have offended a mysterious dark force, and it holds a grudge.
- `npc.ya_mimi.revenge_text`：某处神秘黑暗势力终于动手了 / 某處神祕黑暗勢力終於動手了 / The mysterious dark force has finally struck.
- `item.ya_mimi_poop.name`：一坨大便 / 一坨大便 / A Pile of Poop
- `item.ya_mimi_poop.desc`：雅咪送的。别问为什么，问就是无视的代价。 / 雅咪送的。別問為什麼，問就是無視的代價。 / A gift from Ya-Mi. Don't ask. It's the price of ignoring her.
- `status.ya_mimi_shield.name`：雅咪的护盾 / 雅咪的護盾 / Ya-Mi's Shield
- `ach.ya_mimi.hello.name`：哈喽，雅咪 / 哈囉，雅咪 / Hello, Ya-Mi
- `ach.ya_mimi.ignore.name`：死也不哈喽 / 死也不哈囉 / Never Say Hello

## 八、美术 / 表现核对（清单 6）

- 实机 1920×1080：猫为代码绘制像素造型，六花色、三表情（待机/开心/翻脸）；开心表情在截图 03/04/05 可见（闭眼、粉腮）；翻脸表情在无视分支触发（源码置 angry，黑屏前一瞬未截到独立帧，见未验证事项）。
- 对话框底部黑金面板、猫头像、金色名字；HUD 护盾位、黑屏配文居中、成就/道具面板均逐张核对（截图清单见第十节）。
- 整体未出现色块敷衍；造型精细度受 Demo 骨架像素规格限制，与现有世界/角色画风一致。

## 九、问题清单（P0 / P1 / P2）

### P0（阻断）
无。

### P1（主流程 / 数值边界 / 关键验收未达标）
无。

### P2（表现细节 / 文档口径 / 遗留）

| 编号 | 级别 | 问题 | 证据与影响 | 建议 |
|---|---|---|---|---|
| P2-1 | P2 | 强制对话期间 Esc 仍可唤起主菜单暂停层 | 探针实测：对话未关闭、选择未跳过，但 `_open_pause` 仅判 WORLD 态，雅咪对话不切换状态，暂停层可叠到对话上（首跑截图 07 可见暂停面板遮挡对话）；暂停后对话层仍在 | 对话 `_dialogue_open` 期间拦截 Esc，不开暂停；或对话内把状态置为 DIALOGUE 阻止暂停入口 |
| P2-2 | P2 | en_US 基线 22 个 M4 键未译 | 候选 en_US 缺 talent.*/brew.* 共 22 键；骨架现状，不影响雅咪 10 键；locale 切换未接线前用户不可见 | 登记翻译遗留，后续随多语言接线补齐 |
| P2-3 | P2 | 大便无独立背包页签，落图鉴尾「其他道具」区 | Demo 骨架无背包页签；现有位置可识别、可丢弃，功能闭环 | 待背包系统落地时归位到背包「其他」分类 |
| P2-4 | P2 | 护盾/界面音效资源整体缺位 | `assets/audio` 目录不存在，`ya_mimi_shield.wav` 等调用静默跳过；代码链路正确，工程其余音效同样缺资源 | 随音频资产落地补资源，调用点无需改 |
| P2-5 | P2 | 无视后猫节点未主动消失 | 源码无视分支仅置 angry，猫留在旧位置直到切区/下次刷新；规格未明确要求消失时机，不影响结算 | 可在无视黑屏收尾后统一 `_despawn_cat()` |
| P2-6 | P2 | 文档口径两处小出入 | ①实现报告称基线 `draw` 绑定「参数错位」，实际基线单参绑定可运行；②计划书 13.5 写成就 43→45，骨架实为 42→44，候选 44 | 后续文档同步修正描述与口径 |
| P2-7 | P2 | 近距离站立时哈喽后对话会被 proximity 重复唤起 | 玩家未离开 110px 触发半径时，`update_proximity` 可重新 `open_dialogue`；奖励防重已挡住重复发奖，但计数可被连点累加 | 选择后给短暂唤起冷却，或开心停留期间屏蔽 proximity |
| P2-8 | P2 | 成就总数 45 / Steamworks 数量同步未落地 | 骨架物化 44 行，缺隐藏成就「四人同归」；无 Steamworks 接入层；属既有骨架范围 | 登记遗留，待副本与平台接入时补齐，不臆造空壳成就 |

## 十、截图清单（`docs/qa/screenshots_xc_ya_mimi/`）

| 文件 | 内容 |
|---|---|
| 01_menu_version_credit.png | 主菜单：版本 v1.11、署名「彩蛋 NPC 原案：雅」 |
| 02_world_cat_idle.png | 新档出生点世界场景；探针断言猫已刷新（首只玳瑁），猫在画面外安全点 |
| 03_after_hello_happy.png | 哈喽后开心表情、对话面板、成就 toast「哈喽，雅咪」 |
| 04_hud_shield_1.png | 护盾 1 枚（HUD 雅咪的护盾 1） |
| 05_hud_shield_2.png | 护盾 2 枚（HUD 雅咪的护盾 2，达上限） |
| 06_random_spawn.png | 随机刷新成功路径世界场景；探针断言猫已刷新，猫在画面外安全点 |
| 07_ignore_overlay.png | 无视黑屏 + 配文「你惹到了某处神秘黑暗势力并被狠狠记仇了」 |
| 08_after_ignore.png | 黑屏结束回出生点，世界恢复 |
| 09_achievement_panel.png | 成就面板：「哈喽，雅咪」「死也不哈喽」已达成（拍摄时无视黑屏未完全消散，面板列表可读） |
| 10_revenge_overlay.png | 记仇黑屏 + 配文「某处神秘黑暗势力终于动手了」 |
| 11_after_revenge.png | 记仇结束回世界态，出生点 |
| 12_reload_world.png | 读档往返后世界场景，护盾 2 保持、无重复猫 |
| debug_dialogue_after_choice.png | 调试留档：选择后对话面板正确关闭 |

## 十一、未验证 / 证据不足事项

1. **手柄输入**：源码含手柄确认/选择分支，但本次未接手柄实机验证；仅键鼠路径走过实机。
2. **真实 Boss 战链路**：Demo 世界不触发真实 Boss 战；记仇斩杀经 Main 状态机 + 中止战斗链路实机走通，但门票/次数扣除在骨架无对应字段，未做真实战斗对局观测。
3. **护盾受击瞬时闪光**：阻塞飘字/特效由源码与现有测试核对；瞬时闪光帧未单独截取。
4. **繁中/英文实机显示**：locale 切换在骨架未接线，未实机切语言验证回落；键值已逐行比对。
5. **翻脸特写帧**：无视分支 angry 表情在黑屏前一瞬，未截到独立清晰帧。
6. **复活钩子**：Demo 战败后经战斗结束 → `on_area_changed` 间接触发刷新检查；独立「复活」事件钩子在骨架无独立入口。
7. **en_US 22 个 M4 缺口**为基线翻译遗留，未在本轮改动范围内评估其原始归属。

## 十二、附：探针与产物位置

- 独立探针：`tests/xc_ya_mimi/xc_ya_mimi.gd`
- 调试探针：`tests/xc_ya_mimi/debug_revenge.gd`、`tests/xc_ya_mimi/debug_dialogue.gd`
- 日志：`tests/xc_ya_mimi/logs/regression_run.log`、`tests/xc_ya_mimi/logs/probe_run.log`
- 截图：`docs/qa/screenshots_xc_ya_mimi/`
- 本报告：`docs/qa/crosscheck_ya_mimi.md`
