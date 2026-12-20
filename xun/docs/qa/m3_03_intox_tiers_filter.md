# M3-3 醉意五档补齐 + 醉意滤镜验收报告

分支 `feat/m3-wine`，基线 HEAD `093a3f7`。范围只含五档补齐（移速/霸体/派生/隐藏物）与醉意滤镜及强度设置；M3-4 复苏度/祟醒、M3-5 酿酒未动。

## 一、改动文件

| 文件 | 改动 |
| --- | --- |
| `xun/scripts/autoload/game_state.gd` | 统一档位查询入口 `get_intox_tier()` / `intoxication_tier_id()`；档位特性接口 `tier_allows_combo()`、`intox_tier_level()`、`is_hidden_visible()`；滤镜强度系数存取 `get/set_intox_filter_scale()`；设置随 `to_dict/from_dict` 存档往返，旧档缺字段或损坏值回落默认 1.0 |
| `xun/scripts/player/player.gd` | 霸体计时 `super_armor_timer`（跨入大醉档置 3.0s，仅跨档触发一次，离开再进可再触发）；醉步追斩派生窗口 `_dodge_combo_window`（0.6s）与倍率/范围常量；`take_damage` 霸体分支（伤害照常，不硬直/不击退/不闪白）；`reset_state` 清理；`is_super_armor()` / `get_dodge_combo_window()` 查询口 |
| `xun/scripts/world/world_area.gd` | 隐藏物加载 `_load_hidden()`（DataTables `hidden_objects` 表优先，缺省回落 `_default_hidden()`）；`get_hidden_objects()` / `get_visible_hidden()` / `is_hidden_visible()`；可见隐藏物进世界名牌层 |
| `xun/scripts/fx/atmosphere.gd` | 五档基础强度表 `TIER_BASE_INTOX`、边缘提示上限 `EDGE_HINT_MAX`；滤镜强度 = 档位基础 × 设置系数 × 模式系数；独立边缘提示通道；快照新增 `edge / filter_scale / filter_base`；shader 推送 `edge_strength` |
| `xun/assets/shaders/atmosphere.gdshader` | 新增 `edge_strength` uniform 与独立边缘提示块；模糊/重影/双通道错位/暖调仍由 `intox_strength` 门控；与失魂灰屏、报应红边、低血红晕共存不冲突 |
| `xun/scripts/ui/pause_menu.gd` | 「醉意滤镜强度」HSlider（0–100%）+ 百分比文案；`_refresh_filter()` / `_on_filter_scale_changed()`；open/refresh 同步；滑条 mouse_filter 恢复 STOP |
| `xun/scripts/ui/hud.gd` | 霸体轻量提示 `_armor_label`（大醉跨档 3 秒内显示，其余隐藏）；`_current_player()` 辅助取 Battle/World 玩家 |
| `xun/scripts/main.gd` | 饮酒打断判定接入霸体：霸体期间受击不 `_interrupt_drink`，不白喝 |
| `xun/tests/test_m3_03_intox_filter.gd` | headless 自测，120 条断言 |
| `xun/tests/run_m3_03_regression.ps1` | 全量回归脚本（15 项） |
| `xun/tests/bench_60fps.gd` | 不限帧 + 禁 vsync；三段（world_idle / battle_burn / intox90）记录帧数、平均 fps、p95 帧时 |
| `xun/tests/capture_m3_03_filter.gd` | 三屏 1080p 截图脚本 |

数据表（`tools/build_data.py`、CSV）本次未改动；`hidden_objects` 表尚未落地，起始区用代码内置 3 个占位。

## 二、口径（对照计划书 §8.4 / §10 / §12.6）

### 1. 五档阈值与加成

| 档位 | 醉意区间 | 攻击加成 | 暴击 | 移速 | 其他 |
| --- | --- | --- | --- | --- | --- |
| 清醒 sober | 0–19 | 0 | 0 | 0 | — |
| 微醺 tipsy | 20–39 | +8% | 0 | +5% | — |
| 半醉 half | 40–59 | +18% | +10% | 0 | 解锁醉步追斩派生 |
| 大醉 drunk | 60–84 | +30% | 0 | 0 | 跨档 3 秒霸体；可见部分隐藏物 |
| 醉生 dead_drunk | 85–100 | +50% | +20% | 0 | 可见全部隐藏物 |

- 伤害口径：玩家伤害 = 基础攻击 ×（1 + 醉意攻击%/100），攻击加成只乘一次，不二次叠加；酒攻按 M3-1 既有结构叠加。
- 示例（基础攻击 120、无酒攻）：清醒 120 / 微醺 130 / 半醉 142 / 大醉 156 / 醉生 180。
- 档位判断集中在 `GameState` 统一查询口，不散落魔数；既有 M3-1 已实现的攻击/暴击/移速核对后保留，缺口（微醺移速、半醉暴击/派生、大醉霸体/部分隐藏、醉生全部隐藏）本次补齐。

### 2. 霸体（3 秒状态）

- **触发**：醉意跨进「大醉」档时，`super_armor_timer` 置 3.0s；同一档内重复 tick 不刷新、不重复触发；离开大醉再进入可再次触发。
- **时长口径**：霸体是 3 秒倒计时状态，不以离档即清；倒计时结束后失效。
- **期间行为**：伤害照常结算（扣血、写回 `hero.hp`、致死走死亡流程）；不产生受击硬直、不触发击退、不产生受击无敌帧、不闪白；饮酒动作不被受击打断，不记白喝。
- **提示**：HUD 醉意条旁显示「霸体」轻量标签，霸体结束隐藏。

### 3. 醉步追斩派生（半醉及以上）

- **条件**：档位 ∈ 半醉 / 大醉 / 醉生；翻滚结束后 0.6s 窗口内出手；窗口在翻滚结束时开启。
- **结算**：伤害 = 普攻伤害 × 1.25（四舍五入取整），攻击范围 × 1.18；其余命中/伤害流程与普攻完全一致，走原有 `attack_requested` 信号，不另起一套结算。出手后窗口清零。
- **不可用**：清醒、微醺不开窗口，出手走普通普攻。
- **扩展口**：档位判定走 `tier_allows_combo()`，后续 M4 技能系统可在此基础上接招式派生；本次未做技能树/招式表。

### 4. 隐藏物

- **可见等级**：`reveal_level` 1 = 大醉可见部分；2 = 醉生可见全部。判定口径：`reveal_level <= intox_tier_level(tier)`，统一在 `GameState.is_hidden_visible(obj, tier)`，世界层 `world_area.is_hidden_visible` 转发同口径。
- **占位（仅 area_01 起始区）**：旧供果（level 1）、墙根酒渍（level 1）、井边藏酒（level 2）。数据表 `hidden_objects` 落地后按 `area_id` 匹配替换；其他区域当前为空。
- **表现**：可见隐藏物进世界名牌层，显示名称；本次未做交互/拾取，留待 M4 技能系统扩展。

### 5. 醉意滤镜强度

- **强度公式**：最终主滤镜强度 = 档位基础强度 × 用户设置系数（0–1）× 模式系数（菜单/面板弱化，世界/战斗 1.0）。
- **档位基础强度**：清醒 0.0 / 微醺 0.18 / 半醉 0.42 / 大醉 0.68 / 醉生 1.0。
- **最低档行为**：设置系数拉到 0% 时，主滤镜（边缘模糊、酒红重影、双通道错位、暖调、双影）全部关闭；仅保留独立的边缘提示通道 `edge_strength`（封顶 0.12），即轻微暖边/暗角，不做模糊与双影。
- **层级与共存**：滤镜 CanvasLayer `layer=4`，位于世界层之上、HUD 层之下。本版按 HUD 可读性优先，大醉「UI 略模糊」只对世界/3D 层做重影与模糊，不糊 HUD 文字；与失魂灰屏、报应红边、低血红晕各自独立通道，叠加不冲突；世界与战斗场景都生效。
- **平滑**：显示值按各自速度平滑逼近目标，切换档位不跳变。

### 6. 设置持久化

- **位置**：`GameState.settings["intox_filter_scale"]`（0–1，默认 1.0），随 `to_dict/from_dict` 进存档。
- **容错口径**：数值越界钳制到 0–1；非数值 / NaN / Inf 回落默认 1.0，不进 clampf；旧档缺 `settings` 或缺字段同样回落 1.0，不崩。
- **生效**：暂停菜单滑条 0–100%，拖动立即写入并刷新；打开暂停菜单时从当前设置同步滑条与文案。

## 三、测试与回归

新测试 `tests/test_m3_03_intox_filter.gd`：**120 条断言，全部通过**。覆盖：

- 五档边界（19/20、39/40、59/60、84/85、100）与每档攻击/暴击/移速数值，加成只乘一次；
- 跨入大醉触发 3 秒霸体、同档不重复刷新；霸体期间受击伤害照常但不硬直/不击退/不闪白；霸体期间饮酒不被打断、不记白喝；霸体到期失效、离开再进可再触发；半醉不触发霸体；
- 半醉翻滚结束窗口内出手走醉步追斩，伤害 = 普攻×1.25、范围 = 90×1.18 分别断言；清醒、微醺不可用；
- 真实战斗结算路径断言：基础普攻 = 攻×(1−减伤)×(1+等级压制)；雷音特攻 ×1.3、黄泉特攻 ×1.5 各只乘一次（不平方、不同阵营不叠加）；
- 隐藏物按档位可见：大醉见 level 1、醉生见 level 2；未达档位对象不进可见名单（名牌层数据源口径）；
- 滤镜强度计算：0 / 50 / 100% 系数下各档强度正确；最低档主滤镜≈0、仅留边缘提示；菜单/面板模式系数弱化；
- 设置持久化往返；旧档缺 settings / 损坏值 / NaN / Inf 回落 1.0；
- HUD 档位名与 GameState 档位一致。

全量回归（`run_m3_03_regression.ps1`，headless，退出码 0，无 SCRIPT ERROR）：

| 测试 | 退出码 | 断言/结果 |
| --- | --- | --- |
| qa_smoke | 0 | pass=179 fail=0 |
| run_smoke | 0 | pass=36 fail=0 |
| test_player | 0 | passed=52 failed=0 |
| test_world | 0 | passed=86 failed=0 |
| test_battle | 0 | 检查 39 项，失败 0 项，TEST_RESULT=PASS |
| test_ui | 0 | checks=48 failures=0 |
| test_fx | 0 | 46 checks, 0 failed |
| test_world_visual | 0 | passed=36 failed=0 |
| test_actor_visual | 0 | TEST_RESULT=PASS |
| test_screen_labels | 0 | passed=41 failed=0 |
| test_pool_shader | 0 | passed=28 failed=0 |
| test_soul_loss | 0 | 75 checks, 0 failed |
| test_wine_effects | 0 | 检查 68 项，失败 0 项，TEST_RESULT=PASS |
| test_m3_02_drink_slot | 0 | pass=58 fail=0 |
| test_m3_03_intox_filter | 0 | pass=120 fail=0 |

## 四、性能（bench_60fps.gd，三段）

测量方式：真实渲染窗口（非 headless），opengl3 驱动，1280×720，`--disable-vsync`；脚本内 `Engine.max_fps=0` 并 `VSYNC_DISABLED`，不限帧；每段预热 15 帧后采样 2 秒，记录帧数、平均 fps 与 p95 帧时（ms，帧间隔排序取 95 分位）。

| 分段 | 帧数 | 平均 fps | p95 帧时 | 门槛 |
| --- | --- | --- | --- | --- |
| world_idle | 224 | 111.8 fps | 12.23 ms | ≥57 fps 且 p95 ≤20 ms |
| battle_burn | 211 | 105.4 fps | 10.33 ms | ≥57 fps 且 p95 ≤20 ms |
| intox90（intoxication=90 常驻全屏 shader） | 162 | 80.9 fps | 13.41 ms | ≥57 fps 且 p95 ≤20 ms |

三段均达标（fps ≥57、p95 ≤20 ms）。醉生档全屏 shader 帧率最低但仍有 80.9 fps，未出现跌帧；shader 采样步数无需下调。

## 五、截图（1920×1080，已逐张 Read 目视核对）

- 清醒（醉意 0）同场景基线：
  `D:\文档\游戏文件\游戏骨架\xun\docs\qa\screenshots_v3\m3_03_world_sober.png`
- 醉生（醉意 90）：暖调 + 边缘重影 + 双影满幅，HUD 文字仍可读：
  `D:\文档\游戏文件\游戏骨架\xun\docs\qa\screenshots_v3\m3_03_world_dead_drunk.png`
- 滤镜系数 0%：主滤镜等待 3 秒完全沉降后截取，仅保留边缘暖边/暗角：
  `D:\文档\游戏文件\游戏骨架\xun\docs\qa\screenshots_v3\m3_03_filter_zero.png`

对比结论：醉生档相对清醒档暖红边与重影可辨；0% 档画面回到清晰锐利，中心无残留暖调/重影，只剩极淡边缘提示；HUD 名牌、任务追踪、酒槽文字未被糊到不可读。

## 六、遗留与边界

- 隐藏物本次只做可见性与名称提示，未接交互/拾取/奖励；`hidden_objects` 数据表尚未落地，起始区 3 个占位为代码内置，M4 技能系统扩展时再补表与交互。
- 醉步追斩目前只接普攻攻击请求，招式变体/伤害类型/动画留待 M4 技能系统；档位判定接口已留好。
- 霸体为 3 秒定时状态，离档不提前清；若设计要求离档即失效，后续改 `_tick_timers` 判定即可。
- 本次交叉验证处置：删除 `atmosphere.gd` 已无引用的 `INTOX_FLOOR` 死常量；设置容错改为非有限/非数值回落 1.0、越界钳制 0–1；派生伤害与范围分别断言；补战斗结算倍率单乘、隐藏物名单口径、菜单/面板弱化用例。
- bench 在本机 opengl3 窗口测得（见 §四），未代表其他独显实机满负载帧率；如后续要压画质，先看 shader 采样步数（边缘 8 点采样 + 双影）。
- 本轮未做 M3-4 复苏度/祟醒、M3-5 酿酒；相关入口与数据未改动。
