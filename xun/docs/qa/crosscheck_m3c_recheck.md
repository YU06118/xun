# M3c 酿酒小游戏 · 整改复验报告（recheck）

- 复验对象：`work/snapshots/xun_m3c_recheck`（基线 main `43541ad`，上一轮快照实现 commit `347f390`，整改 commit `2819f1b`）。原快照 `xun_m3c_candidate` 保留未改。
- 复验方式：只读核对源码 / 数据 / 契约 + 自跑 headless 回归与双数据校验 + 独立 headless 规则/品质探针 + 真实 Godot 窗口全流程探针 + 实拍 1080p 截图肉眼核对。探针、日志、截图、报告只写快照 `tests/xc_m3c/` 与 `docs/qa/`；未改主工程 `xun`、`xun_v13`、`docs/reference`、`docs/plan`、`_crop`、游戏计划书；未执行 git 写命令；未调用 send_message；未 kill 其他 Godot 进程。
- 环境：本地 Windows，PowerShell 7.6.4，Godot `D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe` 4.8.stable，opengl3；GPU NVIDIA RTX 3050 Laptop，OpenGL 3.3 Compatibility。每步跑前 `$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'`。
- 基准：任务书 v1.3 立项版 M3c 行与 §5 门禁；v1.3 全文行 776、948、952–954、963、1021–1025、1061；上一轮报告 `docs/qa/crosscheck_m3c.md`（本快照内 `docs/qa/m3c_brewing.md`、`v13_rules_baseline.md` 仅作对照，未当结论）。

## 1 总体结论

**通过。** 上一轮 P1-1（上品 +10% 真实饮酒路径未闭环）已闭环，P2-1 / P2-3 / P2-4 已按口径关闭；回归 366/0/0，基线 257 断言未削弱，0 SCRIPT ERROR；真实窗口全流程可玩，锁 60fps，旧 Demo 像素水墨视觉未降级。无新增 P0 / P1。遗留 P2 均为基线既有或任务书已排期的占位 / 表现项。

## 2 上一轮问题关闭表

### P1-1 上品 +10% 真实饮酒路径未闭环 —— **已关闭**

证据（源码）：

- 酒池路径 `scripts/main.gd:285` `var quality: String = GameState.consume_wine(wine_id)`；`:286–288` 无库存回执并返回；`:290` `apply_wine_compat(wine_id, player, quality)`；`:294` 回执写入 `_last_drink_result`。
- 快捷栏路径 `scripts/main.gd:393` `var quality: String = GameState.consume_slot_with_quality(slot)`；`:401` `_settle_slot_drink(wine_id, player, slot, quality)`；`:464` 签名带 `quality: String = "common"`；`:470` `apply_wine_compat(wine_id, player, quality)`；`:474` 回执落 `_last_drink_result`。
- `scripts/autoload/game_state.gd:652–656` `consume_slot_with_quality(slot)` 取槽位酒 id 后委托 `consume_wine(id)`，返回 `premium/common/""`；`consume_wine` 优先扣上品（`game_state.gd:319–336`）。
- `scripts/systems/wine_effects.gd:336` `premium = quality == "premium"`（兼容 String / bool / number）；`:353–356` 回执补透传 `premium / effect_type / value / duration`。
- 旧写死参数已删除：`main.gd` 两处 `apply_wine_compat(..., 1.0)` 均不再存在（静态核查通过）。

独立探针复验（不采信实现方断言）：

- headless 规则/品质探针 `tests/xc_m3c/probe_xc_rules.gd`，日志 `docs/qa/logs/xc_m3c_recheck_rules_probe.out.txt`：
  - `PASS 酒池上品优先消耗`、`PASS 酒池库存扣 1（剩 2 普通）`、`PASS 酒池回执标记上品`、`PASS 酒池上品效果值 ×1.10≈0.275`；
  - `PASS 快捷栏库存扣 1（剩 1 普通）`、`PASS 快捷栏回执标记普通`、`PASS 快捷栏普通效果值不乘≈0.25`、`PASS 快捷栏喝完无上品残留`。
- 真实窗口全流程探针 `tests/xc_m3c/probe_xc_flow.gd`，日志 `docs/qa/logs/xc_m3c_recheck_flow.out.txt`：
  - `PASS 酒池上品优先消耗`、`PASS 酒池库存扣 1`、`PASS 酒池回执标记上品`、`PASS 酒池上品效果值 ≈0.275`；
  - `PASS 快捷栏库存扣 1`、`PASS 快捷栏回执标记普通`、`PASS 快捷栏普通效果值 ≈0.25`；
  - 终态 `wines={… zhuojiu: 2}`、`premium={}`。
- 新增单测 `tests/test_m3c_drink_quality.gd`（7 断言）：加载真实 `main.tscn`；酒池上品优先消耗、回执 premium=true、value≈0.275；快捷栏普通回执 premium=false、value≈0.25、库存各扣 1。断言为库存计数 / 回执布尔 / 数值容差的真实比较，非空跑；回归 `pass=7 fail=0 script_err=0`。

旧 Demo 免费喝收紧口径核对：

- 基线 main `43541ad` 酒池路径（`D:\文档\游戏文件\游戏骨架\xun\scripts\main.gd:285`）直接 `apply_wine_compat(..., 1.0)`，不扣库存；快捷栏路径走 `consume_slot`。本次整改两条路径统一为先扣库存（优先上品）再结算。
- v1.3 全文无「喝酒免费 / 不扣库存」条款；酒定位为祭品、修炼资源与流通物（行 948），背包 / 仓库为通用库存设定（行 1061）。收紧为扣库存不违背 v1.3，且与快捷栏路径一致，**口径可接受**。

### P2-1 灼烧层数截断口径未写明 —— **已关闭（口径登记）**

- 代码结果：`wine_effects.gd:97` 倍率作用于效果值，`:109` `_pending_burn=int(value)` 截断；探针复现烧刀子普通层数 3、上品 `int(3.3)=3`，结果不变。
- 口径已写入实现方报告 `docs/qa/m3c_brewing.md:47`（§2 表）与 `:268`（§9 第 5 条）：层数取 `int(value)` 向零截断（非负等价 floor），不随上品倍率上浮；自酿三酒不含该类型，商店烧刀子走此口径。
- 未改乘法后截断的代码路径；口径歧义已消除，按 P2 关闭。

### P2-3 火候光标振幅写死 0.38 —— **已关闭**

- `data/numbers/brewing_config.csv` 行 10 `heat_cursor_amplitude,0.38`，配置表 11 行。
- `scripts/ui/brewing_panel.gd:313` 兜底默认 `0.38`；`:319–321` 读 `brewing_config` 键 `heat_cursor_amplitude`；`:323` `_cursor = 0.5 + amplitude * sin(_phase)`。光标速度 `heat_cursor_speed` 同样读表（`:316–318`）。
- 校验期望同步：`tools/validate_data.py:88` `brewing_config.csv` 行数 11；`tests/validate_data.gd:100` 期望 11；Python 校验 `brewing_config 键集合齐全`（`heat_cursor_amplitude` 入键集合）。

### P2-4 选料行「天」后缀写死中文 —— **已关闭**

- `scripts/ui/brewing_panel.gd:186` `day_suffix = _loc("brew.ferment_day_suffix", "天")`；`:188` 按钮行 `"%s｜%s｜%s%s"` 拼接 `day_suffix`，不再写死「天」。
- `data/localization/zh_CN.csv:69` 新键 `brew.ferment_day_suffix,天`；表 85→86 行（86 条数据行）。
- 校验期望同步：`tests/validate_data.gd:98` 期望 zh_CN 86 行；Python 校验 zh_CN 唯一性 86；`validate_data.py` 未写死 zh_CN 行数（按列名 / 唯一键校验）。

## 3 自跑回归与校验汇总

| 脚本 / 命令 | 结果 | 日志 |
| --- | --- | --- |
| `python tools/validate_data.py` | `RESULT pass=72 fail=0` | `docs/qa/logs/xc_m3c_recheck_validate_py.out.txt` |
| `--headless --script res://tests/validate_data.gd` | `RESULT pass=23 fail=0`，0 SCRIPT ERROR | `docs/qa/logs/xc_m3c_recheck_validate_gd.out.txt` |
| `pwsh -File tests/run_regression.ps1` | `RESULT pass=366 fail=0 script_error=0` | `docs/qa/logs/xc_m3c_recheck_regression.out.txt` |
| 独立规则/品质探针（headless） | `PROBE RESULT pass=87 fail=0` | `docs/qa/logs/xc_m3c_recheck_rules_probe.out.txt` |
| 真实窗口全流程探针 | `PROBE RESULT pass=27 fail=0` | `docs/qa/logs/xc_m3c_recheck_flow.out.txt` |
| 帧率探针（真实窗口锁 60） | `RESULT idle_ok=true` | `docs/qa/logs/xc_m3c_recheck_fps.out.txt` |

### 3.1 回归明细（366/0/0）

| 测试脚本 | pass | fail | script_err | 归属 |
| --- | --- | --- | --- | --- |
| test_battle_exp.gd | 28 | 0 | 0 | 基线 |
| test_intox_stats.gd | 36 | 0 | 0 | 基线 |
| test_m3c_brewing_panel.gd | 15 | 0 | 0 | M3c |
| test_m3c_brewing.gd | 87 | 0 | 0 | M3c |
| test_m3c_drink_quality.gd | 7 | 0 | 0 | 本次新增 |
| test_quest_flow.gd | 39 | 0 | 0 | 基线 |
| test_rule_book.gd | 34 | 0 | 0 | 基线 |
| test_save_load.gd | 32 | 0 | 0 | 基线 |
| test_state_core.gd | 23 | 0 | 0 | 基线 |
| test_wine_effects.gd | 42 | 0 | 0 | 基线 |
| validate_data.gd | 23 | 0 | 0 | 基线校验 |

- 基线 7 测合计 28+36+39+34+32+23+42 = **234**，加数据校验 **23** = **257**，与基线报告一致，未削弱。
- M3c 两测 **15+87=102**；本次新增饮酒品质 **7**；257+102+7 = **366**。
- 代码改动面（与上一轮快照逐文件比对）：`main.gd`、`autoload/game_state.gd`、`systems/wine_effects.gd`、`ui/brewing_panel.gd`、`world/world_area.gd`（仅新增 `get_wine_station_pos()` 探针取用方法）；数据改动仅 `localization/zh_CN.csv`、`numbers/brewing_config.csv`；无未申报的脚本 / 数据改动。

## 4 规则与口径复验（独立探针）

期望直接从 CSV 重新推导，未采信实现方断言。规则探针 87 项全过，要点：

- 三配方：浊酒 `jiu_zao:2;dao_sui:1` 2 天；青梅酿 `zhu_xie:1;xiang_hui:1;he_sha:1` 3 天；高粱烧 `jiu_zao:1;tie_xie:1;shan_mao:1` 4 天。酒表数值：浊酒 heal_pct 0.25 / 醉意 12，青梅酿 mp_pct 0.30，高粱烧 atk_pct_temp 0.15 / 20s。非自酿酒拒绝且不扣料。
- 黄区：基准半宽 0.12、下限 0.06、上限 0.20、每点 +0.003（+0.3%）、封顶 20 点；气运 0→0.1200、20→0.1800、-5 钳 0→0.1200、100 封顶 20→0.1800；中心 / 左右沿 / 内侧 ±1e-7 命中，外侧 ±1e-5 不命中。
- 品质：三段全中上品，两中一脱靶 / 零中普通；上品倍率 1.10 作用于效果值与时长（青梅酿 0.30→0.33、30→33；高粱烧 0.15→0.165、20→22）；普通不乘。
- 试错：两次记方，已知配方不重复计数；非自酿试错被拒且不写计数。
- 出酒：入库存 +1、上品计数 +1、清空在酿；材料不足下单失败不扣料、无在酿。
- 存档往返：已知配方 / 试错计数 / 上品计数 / 材料 / 在酿酒 id 与发酵天数 / day 存活。
- 与 WineEffects 酒引 / 冷却不冲突：酿酒侧不写 `wine_buffs / 酒引 / 冷却`；饮酒结算各效果类型独立处理。

## 5 实机记录（真实窗口，非 headless）

### 5.1 流程探针

`probe_xc_flow.gd`：opengl3，1920×1080，`push_input` 合成键鼠。大世界走到酿酒台按 F → 点击选料浊酒 → 歇一日 ×2 → 入甑蒸馏 → 看火 → 三段停火（光标置中命中黄区）→ 出酒入库（上品）→ 槽 1 存读档往返 → 清理槽位 → 回世界 → 酒池喝上品浊酒 → 快捷栏喝普通。27 项全过；存档只用槽 1–5 空闲槽（本次槽 1），跑完 `clear_slot`，APPDATA 下无残留 `slot_*.json`，未碰槽 0。

### 5.2 截图视觉核对（`docs/qa/screenshots_xc_m3c_recheck/`，1920×1080 原图）

| 文件 | 核对结论 |
| --- | --- |
| xc_brew_station.png | 大世界酿酒台：像素水墨村落、角色、气血 / 灵力条、任务追踪、醉意槽、快捷酒栏、提示「F 酿酒台·开坛酿酒」；无缺贴图、灰黑默认控件、叠压，文字清晰 |
| xc_brew_select.png | 选料面板：墨黑漆器金边，标题「酿酒」「选料」；三配方按钮（酒名 + 材料持有数 + 天数，「天」后缀正常）；描述行、试错提示、「封坛离开」；背景压暗，无退化 / 叠压 |
| xc_brew_heat.png | 火候中：墨底槽轨、鎏金黄区居中、中心参考线、月白光标竖线 + 顶部箭头，两绿命中点（2/3），「火候段 2/3」「停火」按钮；无退化 / 叠压 |
| xc_brew_result.png | 出酒结果：「出酒」浊酒 上品 一坛已入库存；底部槽 1 浊酒 ×4（3+1）；文字清晰，无缺贴图 / 叠压 |

旧 Demo 像素水墨风格延续；面板主体留白偏大、选料材料字号偏小，属表现细节（见 P2-8）。

### 5.3 帧率（锁 60，真实窗口）

| 段 | 帧数 | 时长 | 平均 fps | p95 帧时 | 最大帧时 |
| --- | --- | --- | --- | --- | --- |
| 大世界空闲（vsync 开，max_fps=60） | 150 | 2.50s | 60.0 | 16.82 ms | 16.99 ms |
| 酿酒面板空闲（vsync 开，max_fps=60） | 151 | 2.51s | 60.1 | 16.83 ms | 16.98 ms |

`Engine.max_fps=60`、vsync=1；样本 ≥120 帧，`idle_ok=true`。

## 6 问题清单（本次复验）

### P0

无。

### P1

无新增。

### P2

| # | 问题 | 位置 / 证据 | 定级与归属 |
| --- | --- | --- | --- |
| P2-2（遗留） | 世界区域 / NPC / 纸条配置表缺失，启动 3 条 legacy WARNING，运行回落默认配置；非 SCRIPT ERROR，非本次整改引入 | `world_area.gd:398`（area_01）、`:450`（npcs）、`:490`（notes）；规则探针 / 流程探针 / 帧率探针日志均见同三条 WARNING | 基线遗留，归 M5 补 areas / npcs / notes 数据表 |
| P2-5（遗留占位） | 天数推进为白盒 `advance_day`，未接真实时间 / 作息 / 休息；蒸馏为占位过场无独立画面与音效；配方来源仅试错；材料体系最小占位；高清精细画面与高分辨率文字仍属后续 HD 模块 | `brewing.gd:196–205`；`brewing.gd:234–241`；`brewing_panel.gd:247–257`；`brewing_config.csv` `initial_known=0` | 任务书已排期：M5 接时间作息 / 配方来源 / 材料；M7 接音效 / 演出 / HD 素材 |
| P2-6（新观察，低） | HUD 酒液多边形偶发 `Invalid polygon data, triangulation failed`（renderer 侧警告，非 GDScript SCRIPT ERROR）；多边形算法与基线同段一致，非 M3c 引入；截图未见酒液缺失 / 黑块 | `hud.gd:284` `draw_colored_polygon(pts, …)`；基线 `xun/scripts/ui/hud.gd:287` 同算法；流程 / 规则探针日志各见若干次 | 表现项，建议 HD 表现模块核对多边形顶点顺序 / 共线点；不阻断本次合入 |
| P2-7（遗留低） | 饮酒结算报错时库存已扣：两条路径均先 `consume_wine / consume_slot_with_quality` 再结算，结算返回 error 时无库存回滚；基线同模式 | `main.gd:285` 先扣、`:290` 结算；`main.gd:393` 先扣、`:470` 结算 | 低优先，建议后续补回滚；本轮未构造 error 触发路径（见未验证） |
| P2-8（表现细节，沿用） | 出酒结果面板留白偏大；选料按钮材料文字字号偏小 | 截图 `xc_brew_select.png`、`xc_brew_result.png` | 表现打磨项，随 HD / 面板改版处理 |

## 7 未验证事项

- 真实物理鼠标手点：探针为合成 `push_input` 事件；触摸 / 手柄输入未测。
- 空配方表回落、旧档缺字段 / 类型错容错：仅 headless 单测覆盖，未在真实窗口复现。
- 存档跨版本迁移到旧 v1.2 档：未测；本轮只验证 M3c 字段往返与基线容错。
- 材料经济闭环：掉落 / 种田表未接，材料仅起始库存占位。
- 真实音频资源、高清立绘 / 场景素材：M4 / M7 范围，本快照为占位。
- 解锁帧 bench 极限：本轮只测锁 60，未跑 `--disable-vsync` 不限帧采样。
- 饮酒结算报错回滚路径：未构造 error 场景触发，仅代码层核对（P2-7）。
- 实机未在饮酒后复测酒引 / 冷却与酿酒的相互影响；代码层核对无冲突。

## 8 后续模块归属

- **M5**：`advance_day` 接真实时间 / 作息；配方买 / 换 / 古方 / 奖励来源；材料掉落与种田；世界区域 / NPC / 纸条数据表补齐（P2-2）。
- **M7**：火候反馈 / 蒸馏过场 / 出酒音效；演出特效；HD 精细画面与高分辨率文字（P2-5 表现部分、P2-6、P2-8）。
- **M3a 遗留（已收口）**：饮酒结算 `premium` 品质透传本次已闭环；`apply_wine_compat` 垫片后续可在 M3/M4 收口为直接 `apply_wine(ctx)`。

## 9 复验方法

```powershell
$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'
$G = 'D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe'
Set-Location '<快照根>'

python tools/validate_data.py
& $G --headless --path . --script res://tests/validate_data.gd
pwsh -File tests/run_regression.ps1

& $G --headless --path . --script res://tests/xc_m3c/probe_xc_rules.gd
& $G --path . --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/xc_m3c/probe_xc_flow.gd
& $G --path . --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/xc_m3c/probe_xc_fps.gd
```

## 10 产物清单（快照内）

- 探针：`tests/xc_m3c/probe_xc_rules.gd`、`probe_xc_flow.gd`、`probe_xc_fps.gd`
- 日志：`docs/qa/logs/xc_m3c_recheck_validate_py.out.txt`、`xc_m3c_recheck_validate_gd.out.txt`、`xc_m3c_recheck_regression.out.txt`、`xc_m3c_recheck_rules_probe.out.txt`、`xc_m3c_recheck_flow.out.txt`、`xc_m3c_recheck_fps.out.txt`
- 截图：`docs/qa/screenshots_xc_m3c_recheck/xc_brew_station.png`、`xc_brew_select.png`、`xc_brew_heat.png`、`xc_brew_result.png`
- 本报告：`docs/qa/crosscheck_m3c_recheck.md`
