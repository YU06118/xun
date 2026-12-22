# v1.15 试玩反馈修复与隐藏 Boss「鑫」接入交付记录

> 日期：2026-12-22 ｜ 分支：`feat/v115-integration`（基线 `8e88ee4`，未 push）
> 反馈来源：`xun/docs/feedback/《醺·游戏问题反馈收集表》v0.16.md`（31 条：FB-001～FB-031）

## 一、结论

- 31 条反馈全部处置：FB-004、FB-017 已在基线 `2202628` 修复，其余 29 条在本轮分支完成；FB-009 的「新手教程关」按计划书 §2.3 无此设计未做，已补加载页与 ch00 序章播片。
- 隐藏 Boss「鑫」按方案 A 接入：计划书 v1.15 新增 4.5.1，数据 / 控制器 / 区域 / 测试同步落地（见第四节）。
- 合并后 headless 全量回归（47 个测试脚本 + `validate_data.gd`）：**pass=3667 fail=0 script_error=0**（日志：`regression_v115_feedback_fix.log`）。
- Python 校验：`validate_data.py` pass=177 fail=0；`check_localization.py` pass=1764 fail=0。
- `validate_story.py` 有 1 条基线遗留失败（ch07 word_count=1350 与实测 1625 不符），与本次改动无关（ch07 行未改）。

## 二、反馈逐条状态

| FB | 级别 | 处置 | 主要改动位置 | 测试证据 |
|---|---|---|---|---|
| FB-001 | P3 | 已修：语言/画质下拉套 UiTheme（本体五态 + PopupMenu） | `ui_theme.gd`、`main_menu.gd`、`settings_panel.gd` | `test_v115_fb_ui.gd`（21/0） |
| FB-002 | P2 | 已修：主菜单加「设置」，抽出共享 `settings_panel.gd` 供主菜单与暂停菜单复用 | `main_menu.gd`、`pause_menu.gd`、`settings_panel.gd` | `test_v115_fb_ui.gd` |
| FB-003 | P2 | 已修：雾带改世界固定锚点，不再跟随玩家平移 | `world_scene_painter.gd`、`world_area.gd` | `test_v115_fb_painter.gd`（30/0）；观感需实机复核 |
| FB-004 | P2 | 基线 `2202628` 已修 | `player.gd` | `test_v113_actions.gd` |
| FB-005 | P2 | 已修：去掉亮边与砖缝，换 70px 向内渐变柔边暗带（碰撞边界未动） | `world_scene_painter.gd` | 回归通过；观感需实机复核 |
| FB-006 | P2 | 已修：清洗树贴图 baked 黑投影 + 改柔接触影，生成器同步调整 | `assets/art/props/tree_huai.png`、`world_props_painter.gd`、`tools/art/gen_props.py` | 像素探针残留 0；视觉需实机复核 |
| FB-007 | P2 | 已修：树冠前景层按玩家与树根纵向带遮挡系数做 alpha 虚化 | `world_scene_painter.gd` | `test_v115_fb_painter.gd`；观感需实机复核 |
| FB-008 | P3 | 已修：树桩成可交互物，F 给朽木/潮蘑氛围描述 | `world_area.gd` | `test_v115_fb_world_interact.gd`（40/0） |
| FB-009 | P1 | 部分：新档走加载页 → ch00 序章翻页（可跳过/回看）→ 入世界；读档不播；无教程关（计划书 §2.3 口径） | `main.gd`、`story_overlay.gd`、`loading_page.gd` | `test_v115_fb_flow.gd`（33/0）；观感需实机复核 |
| FB-010 | P2 | 已修：4 栋旧屋 + 祠堂按脚点加矩形碰撞 | `world_area.gd` | `test_v115_fb_world_interact.gd`；需实机走位确认不卡通道 |
| FB-011 | P3 | 已修：空地补 17 个装饰（酒坛/竹篮/水缸/柴垛/石头/草垛等），测 60px 避让 | `world_area.gd` | `test_v115_fb_world_interact.gd` |
| FB-012 | P2 | 已修：浮尘 24 个世界固定锚点，只做小幅摆动 | `world_scene_painter.gd` | 回归通过；密度观感需实机复核 |
| FB-013 | P3 | 已修：老井 F 提示 + 两段氛围描述（井绳/井底回声） | `world_area.gd` | `test_v115_fb_world_interact.gd` |
| FB-014 | P2 | 已修：`platform_canvas` 白盒默认隐藏（`debug_draw_boxes=false`，留调试开关），高度数据/分层保留 | `platform_canvas.gd` | `test_world_platforms.gd`（20/0） |
| FB-015 | P3 | 已修：池内移动按脚下位置生成扩散双环涟漪（18px 去重、1.6s 过期、封顶 8） | `world_scene_painter.gd` | `test_v115_fb_painter.gd` |
| FB-016 | P3 | 已修：「荒村」石碑 F 弹出放大碑面/碑文视图，可关，关闭恢复输入；田埂石碑 note 未动 | `world_area.gd` | `test_v115_fb_world_interact.gd` |
| FB-017 | P2 | 基线 `2202628` 已修（破防姿态不下移）；半跪帧仍缺 | `player.gd` | `test_v113_actions.gd` |
| FB-018 | P2 | 已修：祟醒接失魂/重影通道 + 失控提示 toast + 文案四语；走位目标核对为忌讳点占位 | `atmosphere.gd`、`ghost_manager.gd`、shader、四语表 | `test_v115_fb_painter.gd` |
| FB-019 | P1 | 已修：主祟封印加门槛（q1_main 接取/完成 + 规则收录≥2 + 探索点≥3），未达标给缺项提示 | `world_area.gd` | `test_v115_fb_world_interact.gd`；b7/b8/b7h 测试补门槛前置 |
| FB-020 | P3 | 已修：千面假人重画（六臂分工、袍影体量、叠面层次、暗部） | `battle_enemy_painter.gd` | `test_v115_boss_b1_phases.gd`；观感需实机复核 |
| FB-021 | P2 | 已修：历练木桩首次给经验后写 `dummy_exp_claimed`，重复交互只提示 | `world_area.gd` | `test_v115_fb_world_interact.gd` |
| FB-022 | P1 | 已修：`_resume_world()` 漏恢复醉意面板可见性，补齐恢复链路 | `main.gd`、`hud.gd` | `test_v115_fb_flow.gd` |
| FB-023 | P2 | 已修：胜利结算文案按实际入账生成（经验/浮生钱/掉落显名，为 0 的项不列） | `main.gd` | `test_v115_fb_flow.gd` |
| FB-024 | P2 | 已修：`draw_slash` 重做四层刀光（扇面/刃光/拖尾/闪白火星），按朝向基向量修正偏侧 | `hero_painter.gd` | 回归通过；观感需实机复核 |
| FB-025 | P2 | 已修：缺料配方置灰并列出每种材料「现有/需求」，数字键跳过禁用项，足量才可开酿 | `brewing_panel.gd` | `test_v115_fb_ui.gd`；新增 2 条本地化键 |
| FB-026 | P2 | 已修：火候条补刻度、目标区高亮、指针变色、命中/失手反馈与音效 | `brewing_panel.gd` | `test_v115_fb_ui.gd` |
| FB-027 | P2 | 已修：醉意 block 降低边缘门控，满醉有 wobble/重影/色差/暖调；通道数值验证>0 | `assets/shaders/atmosphere.gdshader`、`atmosphere.gd` | `test_v115_fb_painter.gd`；强度观感需实机复核 |
| FB-028 | P2 | 已修：新增 `boss_b1_mechanics.gd`，三阶段递进招式/召唤/砸地/狂暴（数据驱动） | `boss_b1_mechanics.gd`、`battle_manager.gd`、`boss_special_mech.csv` | `test_v115_boss_b1_phases.gd`（40/0）；数值待实机调优 |
| FB-029 | P2 | 已修：弹窗改顶部窄条只显酒名；翻滚可打断饮酒（不扣酒不计冷却） | `hud.gd`、`main.gd` | `test_v115_fb_flow.gd` |
| FB-030 | P3 | 已修：土地庙按次数递进台词（1 默认/2 略烦/3 极烦/4+ 沉默），次数持久化；交互加淡入淡出遮罩；main 侧旧 toast/静态字幕条已移除 | `world_area.gd`、`main.gd` | `test_v115_fb_world_interact.gd` |
| FB-031 | P1 | 已修：`quests.csv` 补 `step_events` 列并接 `tracker_changed` 刷新，对话后进度正确推进 | `data/story/quests.csv`、`main.gd` | `test_v115_fb_flow.gd` |

说明：
- FB-021 的规则（一次性领取）已在代码落地，计划书 M4-1 白盒口径尚未同步补写。
- `tests/validate_data.gd` 与 `tools/validate_data.py` 的行数基线与 schema 已按新增数据同步（areas 9、achievements 46、story_nodes 46、bosses 12、zh_CN 349、quests 增 `step_events`）。
- 既有测试改动仅限：三份 Boss 测试补 FB-019 门槛前置；`test_m7_audio.gd` 静态断言从 `pause_menu.gd` 迁到 `settings_panel.gd`；`test_m5_content.gd` 放宽隐藏子区与计数（鑫）。

## 三、合并记录（feat/v115-integration，未 push）

| 合并提交 | 来源分支 | 内容 |
|---|---|---|
| `23d0a9f` | `fix/v115-fb-battle` (`f0c5113`) | FB-020/024/028 |
| `4262491` | `fix/v115-fb-interact` (`4eaef0b`) | FB-008/010/011/013/014/016/019/021/030 |
| `a7b38e9` | `fix/v115-fb-flow` (`bc839f7`) | FB-009/022/023/029/031 |
| `decf478` | `fix/v115-fb-ui` (`5d2a8fb`) | FB-001/002/025/026 |
| `f7365aa` | `feat/xin-hidden-boss` (`8ad6c42`) | 鑫设定接入；冲突 5 处人工合并 |
| `24baa13` | — | 修复 battle_manager 合并缩进；Python 校验口径同步 |
| `56bf3e2` | `fix/v115-fb-painter` (`a05e3fd`) | FB-003/005/006/007/012/015/018/027 |

## 四、鑫设定接入（单列）

- 文档：`xun/docs/handoff/specs/《醺·游戏计划书》v1.15.md` 新增 4.5.1，并同步 1.3、附录 C（成就 45→46）、附录 D、v1.15 版本记录、12.6（排期第 5 项未改）；`specs/README.md` 鑫条目状态改为已写入，同时保留 8e88ee4 的高清像素方案行。
- 数据：`bosses.csv` 加 `xin`；`areas.csv` 加 `area_05_xin`；`achievements.csv` 加 `ACH_XIN_SEVEN_DEATHS`；`story_nodes.csv` 加 `ch05-n6`；`chapters.csv` ch05 真相碎片追加；`boss_special_mech.csv` 19 条；`audio_cues.csv` 2 条占位；`enemy_tags.csv` 加 `xin`。原酒尸/醉尸酿/守酒人配置未改。
- 代码：新增 `scripts/systems/boss_xin_mechanics.gd`（四阶段状态机、黄符叠层封顶 4、二阶段硬化符台高度 1、引雷避雷、暴走、锁 1 血、7 次死亡计数、存档往返）、`scripts/world/world_xin_courtyard.gd`（无月天井院子/地底庙/四象符位程序化绘制）；`world_area.gd` 加旧门交互（`jiaozhu_key` 校验）、隐藏子区进出；`battle_manager.gd` 挂载控制器与死亡接管/结算；`region_panel.gd` 隐藏子区不进总览。
- 测试：`test_xin_hidden_boss.gd` pass=89 fail=0，覆盖入口钥匙、四阶段阈值、完美格挡扣血僵直、黄符叠层与符台高度、引雷避雷、七次死亡与收尾结算、原章配置未变、存档往返。
- 占位/简化：院子与鑫外观为程序化占位（纸扇自转/灯焰等动画静态）；完美格挡判定窗口由控制器钩子驱动，未接实机输入；庙内专属环境音与 Boss 曲复用现有 cue；伤害/回血/流血/麻痹/引雷间隔等为可调配置待实机调优；隐藏奖励具体物品未定。

## 五、待实机复核清单

- 观感类：FB-001 下拉/设置弹层、FB-003/005/012 雾带与边界、FB-006/007 树投影与树冠虚化、FB-015 涟漪、FB-018 祟醒重影、FB-020 千面假人造型、FB-024 刀光、FB-026 火候条、FB-027 满醉后处理、FB-009 加载页/序章播片、FB-016 石碑面板、FB-030 遮罩。
- 走位/碰撞类：FB-010 房屋碰撞是否挡必经通道；FB-011 新装饰点位；FB-019 门槛下正常流程能否顺利打到各章 Boss。
- 数值/手感类：FB-028 千面假人二/三阶段召唤/砸地/狂暴数值；FB-029 饮酒打断手感。