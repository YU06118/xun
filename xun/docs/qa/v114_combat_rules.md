# 《醺》v1.14 战斗规则 QA 报告（格挡值 / 破防喘气 / 霸体减伤 / 受击硬直）

> 工程：`xun`（Godot 4.8 stable，GL Compatibility）
> 分支：`feat/v114-combat-rules`（基于本地 `main` b10ce0a，已合并 M6/M5、b7 梦外大将、b8 问天·天门一目、v1.13 动作）
> 权威依据：计划书 v1.14 §7.3 动作与手感、§7.6 异常状态与克制、§7.7 难度、附录 E 边界值速查；交接说明《醺·v1.14 第七章与第八章改版交接说明》第 0/1/4/5 节
> 报告日期：2026-12-22
> 版本口径：代码 / 文档 / README / CREDITS 标题同步为 **v1.14**；历史交接规范文档未改动。

## 0. 结论先行

v1.14 四条战斗规则已在 `player.gd` / `battle_manager.gd` / `main.gd` / `hud.gd` 落地，数值集中登记到 `data/numbers/combat_rules.csv`，四语键补齐，新增破防喘息占位音效并入 manifest / 台账。

- 新增 `tests/test_v114_combat_rules.gd`：**61 断言 / 0 失败**；既有 `tests/test_v113_actions.gd` 复跑 **70 / 0**（InputMap 手柄补全断言保持不变）。
- 数据 / 本地化 / 台账 / 音频 / 剧情门禁全部 0 失败（数字见第 5 节）。
- 实机截图探针 `tests/capture_v114_combat.gd`：**7 / 0**，3 张 1920×1080 PNG 落 `docs/qa/screenshots_v114/`，逐张核对非空白、HUD 元素可见。
- **未改动**：第 9 章 / 第 9 区 / 第 9 主祟 / 第 9 残酿 / 第 9 行当；b7 / b8 战斗机制；淮占位口径；成就仍 45。

## 1. 环境与工具链

- Godot：`Godot_v4.8-stable_linux.x86_64`，headless 跑单元测试；实机截图用 `xvfb-run -a --rendering-driver opengl3 --resolution 1920x1080`。
- 首次进工作树先跑 `--import` 生成全局类与音频导入缓存；新增 `gasp.wav` 后需复跑一次 import，否则 `ResourceLoader.exists` 在本地缓存未生成时判缺文件。
- Python：`tools/validate_data.py`、`tools/check_localization.py`、`tools/validate_credits.py`、`tools/audio/check_audio_manifest.py`、`tools/validate_story.py`。

## 2. v1.13 动作 QA 段（既有回归，保持通过）

v1.13 落地的动作特性在本轮未回退，复跑 `test_v113_actions.gd` **70 / 0**：

- **跳跃离地**：贴地可跳；起跳后进入离地状态，空中落地归位；离地高度 / 空中状态读数符合 §7.3。
- **空中翻滚**：复用翻滚键；贴地、贴地冷却中、受击硬直 / 眩晕 / 失魂控制锁内不可触发；空中翻滚带独立无敌帧与残影。
- **通用格挡**：按住格挡键进入格挡姿态，仅限正面普通攻击；背击、规则报应、DoT、红光不可格挡；格挡成功扣 70% 伤害并播顿帧（`_block_hitstop_timer=0.05` 钩子保留）。
- **InputMap 手柄补全**：attack=A、skill_1=X、skill_2=Y、skill_3=RB、ultimate=R3、block=LB、dodge=B、interact=LT、press_line=RT、system_panel=Back、map=Start、pause=Guide；键鼠 / 手柄双事件幂等登记，断言保持 70 / 0。

## 3. v1.14 规则逐条对照清单

### 3.1 格挡值与破防喘气（§7.3 / §7.6 / 附录 E）

| 验收项 | 落地实现 | 测试断言 |
|---|---|---|
| 每次成功格挡 +1 格，上限 5 格 | `player.gd` `block_stacks`，`BLOCK_MAX_STACKS=5`；`_register_block_stack()` 登记 | 格挡后 `block_stacks == 1`；叠满 5 触发喘气 |
| 同招多段 0.5 秒窗口只计 1 次 | `_block_gain_window` 倒计时，窗口内不叠加 | 窗口内第二段不计；窗口归零后再挡计 1 格 |
| 满 5 格立即破防，2.5 秒半跪喘气 | `_enter_guard_break()` 置 `guard_break_timer=2.5`；`GUARD_BREAK_DURATION=2.5` | 满 5 格进入喘气，时长 ≈2.5 秒 |
| 喘气中不能移动 / 攻击 / 格挡 / 闪避 / 放技能 / 用快捷栏 | `is_control_locked()` 覆盖喘气；`try_attack / try_dodge / try_jump / can_block / can_use_skill / can_use_quick_slot` 逐个加闸 | 六类入口逐个断言拒绝；空中翻滚同样拒绝 |
| 喘气期间受击不刷新受击硬直 | 喘气分支跳过硬直 / 击退 / 闪白写入 | 喘气中受击后 `_hit_stun` 不被刷新 |
| 喘气结束清空格挡值 | 计时归零回调清 `block_stacks` 与衰减累计 | 喘气结束 `block_stacks == 0`、状态解除 |
| 停止格挡 4 秒后每 1 秒 −1 格 | `_block_stop_timer` 宽限 4.0 秒，`_block_decay_interval=1.0`，每次 −1 格直到 0 | 4 秒内不衰减；之后每秒 −1；到 0 停 |
| 格挡成功不触发受击硬直 | 格挡分支不写硬直 / 无敌帧 / 击退 | 格挡后硬直、无敌帧、击退位移均为 0 |
| 角色表现：半跪喘气姿态 | `_draw` 喘气时身体下沉 14px；胸口起伏标记；酒气环四段断弧 + 裂纹放射线，随喘气时长淡出 | 截图 `guard_break.png` 核对断环与裂纹 |
| 破防碎裂 + 喘息音 | `_play_guard_break_fx()` 播 `guard_break.wav`（碎裂）+ `gasp.wav`（喘息），走 AudioManager | 音频 manifest 131 / 0；gasp 入台账 |
| HUD：5 格格挡值条 + 喘气状态提示 | 状态面板新增格挡行：5 段 ColorRect + 橙色喘气标签；四语键 `hud.block_gauge / hud.guard_break` | 截图 `block_gauge.png`（3/5 格）、`guard_break.png`（5/5 + 喘气标签） |
| 存档 / 复活 / 切场景 / 死亡清理 | `reset_state()` 与 `_die()` 清格挡值、喘气计时、窗口、衰减累计、霸体 | 用例隔离断言复位；不跨战斗残留 |
| 数值入数据表 | `combat_rules.csv` 新增 8 行：`block_max_stacks / block_multi_window / guard_break_duration / block_decay_delay / block_decay_interval / block_decay_amount / super_armor_damage_taken / hit_stun_time`；`player.gd` 保留同名可断言 const | `validate_data.py` / `validate_data.gd` 24 行键集合齐全 |

### 3.2 霸体：免控 + 减伤 30%，取最高不叠加（§7.3 / §7.6）

| 验收项 | 落地实现 | 测试断言 |
|---|---|---|
| 免疫受击硬直 / 眩晕 / 定身 / 击退 / 动作打断 | 霸体分支不写硬直、击退、闪白；眩晕 / 失魂标记不由霸体清空 | 霸体命中后硬直 / 击退为 0；标记保留 |
| 受伤 −30% | `apply_super_armor(duration, dr_taken)`；默认 `SUPER_ARMOR_DAMAGE_TAKEN=0.70`；`get_incoming_damage_multiplier()` 取系数 | 霸体受伤 ×0.70 |
| 技能更高减伤取最高，不叠乘 | 多来源取 `min(dr_taken)`；金刚不坏 0.20 与霸体 0.70 共存时受伤 0.20，不按 0.70×0.20 | 取最高值断言；80% 减伤按 ×0.20 结算 |
| 霸体不防规则报应 | `kind == "rule_punish"` 穿透霸体减伤，全额结算 | 报应穿透霸体减伤 |
| 霸体不防失魂 / 祟醒 / 破防喘气 | 失魂 / 祟醒标记由对应状态机置位，霸体不清空；满格挡值照样进喘气 | 标记保留；霸体期间满 5 格仍破防 |
| 技能霸体下发 | `battle_manager.gd` `_apply_skill_armor()`：`tx_u1` 金刚不坏 5 秒 / 受伤 0.20；`tixiu_a9` 金钟 3 秒 / 受伤 0.70 | 映射表断言 4 条 |

> **金钟减伤比例来源**：`skills.csv` 金钟文案仅「短时间霸体减伤」，未给比例；本轮按霸体默认 30% 减伤（受伤 ×0.70）、时长 3 秒作为可调参默认值，待体修技能数值模块核。金刚不坏 5 秒 / 减伤 80% 取自 `skills.csv` `tx_u1` 行。

### 3.3 受击硬直与难度受击保护（§7.3 / §7.7）

| 验收项 | 落地实现 | 测试断言 |
|---|---|---|
| 普通受击硬直 0.45 秒 | `HIT_STUN_TIME` 0.20 → **0.45** | 常量 ≈0.45；普通命中后硬直 ≈0.45 |
| 硬直期间六类动作全禁 | 攻击 / 翻滚 / 跳跃 / 格挡 / 技能 / 快捷栏逐个闸门；空中翻滚同样拒绝 | 硬直中六类入口逐个断言拒绝；空中硬直不可翻滚 |
| 受击保护（受击后无敌帧）仅简单难度 | 非格挡命中后，仅 `difficulty == "easy"` 写 `_invincible_timer`；普通 / 困难 / 地狱不给无敌帧 | 三档无无敌帧；简单难度保留无敌帧 |
| 翻滚无敌帧四档不变 | `get_dodge_iframe()`：简单 0.40 / 普通 0.30 / 困难 0.22 / 地狱 0.16 | 四档逐档断言 |

### 3.4 同步项

- **四语**：`zh_CN / en_US / ja_JP / zh_TW` 各补 `hud.super_armor / hud.guard_break / hud.block_gauge`，键序对齐 zh_CN；`check_localization.py` 1749 / 0。
- **CREDITS / 台账**：`docs/credits.csv` 新增 `sfx_battle_gasp` 行；`validate_credits.py` 194 / 0。
- **音频清单**：`gasp.wav` 由 `tools/audio/generate_audio.py` 确定性生成（sha256 可复现），入 `audio_manifest.csv`；`check_audio_manifest.py` 131 / 0。
- **版本号**：`README.md`、`docs/release/CREDITS.txt` 标题改 v1.14；代码注释区分 v1.13 动作与 v1.14 规则引入点。
- **7.6 异常状态表**：仓库无独立异常状态 CSV；霸体 / 破防喘气口径在 `combat_rules.csv` 与玩家状态机落地，计划书 v1.14 已为权威版本，未改计划书。

## 4. 实机截图核对（`docs/qa/screenshots_v114/`）

| 文件 | 状态 | 核对结论 |
|---|---|---|
| `block_gauge.png` | 3/5 格 + 格挡姿态 | 状态面板格挡行前 3 格亮蓝、后 2 格暗底；角色持格挡姿态；非空白 |
| `guard_break.png` | 5/5 格 + 破防喘气 | 五格全亮；橙色「破防喘气」标签；角色半跪下沉；周身酒气环四段断弧 + 裂纹放射线；非空白 |
| `super_armor.png` | 霸体 3 秒 | 左下醉意面板头部显示「霸体」标签；格挡条清空；非空白 |

截图探针 `tests/capture_v114_combat.gd`：菜单 → 大世界 → 依次摆拍格挡值 / 破防喘气 / 霸体；采集前关闭区域总览、系统面板、对话与雅咪彩蛋浮层，避免遮挡。PNG 不入库 git。

## 5. 门禁实测数字

| 门禁 | 命令 | 结果 |
|---|---|---|
| v1.13 动作回归 | `$G --headless --path . --script res://tests/test_v113_actions.gd` | **70 / 0** |
| v1.14 规则回归 | `$G --headless --path . --script res://tests/test_v114_combat_rules.gd` | **61 / 0** |
| 音频回归 | `$G --headless --path . --script res://tests/test_m7_audio.gd` | **90 / 0**（战斗音效 62 条） |
| Python 数据校验 | `python3 tools/validate_data.py` | **176 / 0** |
| GDScript 数据校验 | `$G --headless --path . --script res://tests/validate_data.gd` | **80 / 0** |
| 本地化 | `python3 tools/check_localization.py` | **1749 / 0** |
| 台账 | `python3 tools/validate_credits.py` | **194 / 0** |
| 音频清单 | `python3 tools/audio/check_audio_manifest.py` | **131 / 0** |
| 剧情校验 | `python3 tools/validate_story.py` | **5 / 0** |
| 全量回归 | `run_reg.sh <xun>` | 见第 5.1 节 |

### 5.1 全量回归

`run_reg.sh` 扫描 36 个 `test_*.gd`：**`RESULT total_pass=3015 total_fail=0 script_error=0`**（基线 2954，本轮新增 v1.14 规则断言 61 条）。并发帧抖动项 `test_m3b_world.gd` / `test_m3c_brewing_panel.gd` 单跑复核均通过。

## 6. P2 遗留与已知缺口

1. **金钟减伤比例待定**：`tixiu_a9` 金钟文案未给减伤比例，本轮用默认 30% / 3 秒占位；体修技能数值模块落地后按设定稿核。
2. **喘气美术占位**：半跪姿态用身体下沉 + 断环裂纹表现，未接独立骨骼 / 动画帧；喘息音为程序生成占位 wav，正式美术音频替换后重跑 manifest 校验。
3. **眩晕 / 定身 / 击退来源**：控制锁已预留 GameState.flags 钩子；对应状态机由 GhostManager / 祟醒模块接入后，霸体免控与硬直闸门自动生效。
4. **llvmpipe 限制**：探针在 xvfb + opengl3 下跑通；若环境回退 llvmpipe 软件渲染，粒子 / 半透明断环叠加可能掉帧或发暗，未在物理 GPU 上复测；60 FPS 锁定与画面精细度以实机为准。
5. **未纳入本轮**：世界内容数据源、酿酒闭环、E1–E6 机制、任务步骤自动推进等既有遗留，沿用前序 QA 登记，不在 v1.14 战斗规则切片内处理。

## 7. 怎么跑

```bash
G=/home/user/tools/godot/Godot_v4.8-stable_linux.x86_64
cd xun

# 单元测试
$G --headless --path . --script res://tests/test_v113_actions.gd
$G --headless --path . --script res://tests/test_v114_combat_rules.gd

# 校验门禁
python3 tools/validate_data.py
$G --headless --path . --script res://tests/validate_data.gd
python3 tools/check_localization.py
python3 tools/validate_credits.py
python3 tools/audio/check_audio_manifest.py
python3 tools/validate_story.py

# 实机截图（PNG 落 docs/qa/screenshots_v114/，不入 git）
xvfb-run -a $G --rendering-driver opengl3 --resolution 1920x1080 --path . \
  --script res://tests/capture_v114_combat.gd

# 全量回归
bash ../run_reg.sh .
```

## 8. 依据文件索引

- 计划书：`docs/handoff/specs/《醺·游戏计划书》v1.14.md` §7.3 / §7.6 / §7.7 / 附录 E
- 交接说明：`docs/handoff/specs/《醺·v1.14 第七章与第八章改版交接说明》.md` 第 0 / 1 / 4 / 5 节
- 数据：`data/numbers/combat_rules.csv`、`data/numbers/skills.csv`、`data/numbers/audio_manifest.csv`
- 测试：`tests/test_v113_actions.gd`、`tests/test_v114_combat_rules.gd`、`tests/capture_v114_combat.gd`、`tests/test_m7_audio.gd`
