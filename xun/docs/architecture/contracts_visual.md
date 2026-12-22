# 《醺》v0.2 画质升级 · 协作契约（Visual Upgrade Contracts）

> **历史/状态横幅（2026-12-22 加）**：本文是 2026-12-20 的 v0.2 画质升级契约，**不是现行规范**；现行权威为计划书 v1.15 与现行美术台账/风格文档。文中「零外部素材」口径已不成立（发行字体霞鹜文楷 OFL 已引入，见 `../audio/licenses.md` 第三方登记）；本机绝对路径（`D:\…`）为当时环境记录。正文保留原文，不回改。
> 版本：2026-12-20 ｜ 目标：解决用户反馈「画面太粗制滥造，画面一定要非常精细」。
> 原则：**在保持 M1 玩法与接口不变的前提下**，把视觉从"基础色块白盒"升级为 **像素 + 水墨 HD-2D 风格**：
> 高密度细节（笔触、纹理、描边、光影叠层）、统一六色板（可扩展同色系明暗阶）、高级 UI（书法标题、衬线正文、卷轴/漆器质感、细线描边与暗角）、光照/粒子/景深氛围。
> **所有画面必须仍然零外部素材依赖、离线可跑、GL Compatibility 下 60fps。** 素材以代码生成为主（程序化绘制或 Python 生成 PNG/预渲染贴图入库到 `assets/`），严禁下载来源不明素材。

## 0. 总约束（所有人必读）

- 工程根：`D:\文档\游戏文件\游戏骨架\xun\`；Godot：`D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe`。
- **保持公开接口与信号不变**（M1 契约 `docs/architecture/contracts.md` 第 4 节）。重构内部绘制可随意，但以下名字/签名/信号/方法必须保留。
- **不要修改 `project.godot`**（lead 会改渲染设置）。**不要修改 autoload 脚本**（lead 负责）。
- 测试依赖以下私有字段与对象，**必须保留这些名字与结构**：`WorldArea._notes / _npcs / _encounters（数组元素含 pos、defeated）/ _read_notes（Dictionary）/ _shrine_pos / _wine_pos / _spawn_point / _clock / _world_active / _pending_encounter_id / _nearest / _interactables`；`GameHud._intox_bar / _hp_text / _hp_bar / _toast_box / _hint_panel / _hint_label / _sys_panel / _sys_label / _ret_label / _overlay`；`SystemPanel._current_tab / _ret_label`；`DialogueBox._speaker_label / _line_label`；`Main._state`。
- 新增一切文件必须通过 Godot `--headless --check-only`（脚本）或 `--headless --import`（资源）；所有测试 exit=0（见 §6）。
- 写范围严格按 §2；越界需求写进汇报由 lead 处理。
- 视觉规范放在 `docs/art/visual_style.md`（由 `art` 代理产出），其他代理按它执行；如与本文冲突以本文为准。

## 1. 视觉目标（验收口径：用户看着"精细、用心、有质感"）

- **大世界（荒废古村）**：不是色块场地，而是一张有层次的俯视角像素场景：青石/夯土地面 + 多层斑驳纹理与草簇、青苔、裂纹；带屋脊/瓦片/木构/窗棂/灯笼的旧屋与祠堂（有阴影、檐口、破损细节）；酒糟池有水面高光、涟漪、酒气、木栈、酒坛；土地庙有石台、香炉、香火烟；老槐树有多层树冠、光斑、红布条摆动；枯井有井栏、辘轳、绳索；田埂假人/稻草人造型精细（斗笠、草束、红纸符、麻布、五官、稻草肢节）；NPC 造型差异化（村长拄杖、道袍、斗笠货郎、小孩、外来客）；纸条有卷边、字迹、红印；氛围：薄雾/浮尘粒子/斜射光/暗角/前景遮挡树影；画面四周用暗角与雾压边，避免空白。
- **角色与战斗**：主角 4 向像素人物精细（发丝、衣褶、腰带、酒葫芦、剑鞘、手部、步行动画 4 帧以上、影子、攻击剑气特效、翻滚残影/尘土粒子、受击闪白与震屏）；战斗场景同理精细（场地纹理、远景剪影、火光粒子、敌人造型——假人/稻草人/藕鬼/借皮客/哭丧傀等有辨识度，血条细腻，攻击预警高亮，Boss 横幅有质感）；伤害数字为带描边的书法/衬线数字。整体保持可读性：角色与背景有清晰明度对比。
- **UI**：主菜单如古风卷轴/水墨画——标题「醺」用书法字体（华文行楷 `C:/Windows/Fonts/STXINGKA.TTF` 或楷体 `STKAITI.TTF`/`simkai.ttf` 运行时加载，失败回退默认；**不要打包 Windows 字体文件进工程**，用 `FontFile.load_dynamic_font(绝对路径)` 兜底链，加载不到就用 ThemeDB 默认）；正文用楷体/宋体（STKAITI / STSONG / simsun）让界面有书卷气；面板用深色漆器/宣纸质感：细金线双描边、四角云纹/回纹装饰、渐变暗影、内发光；HUD 血条/灵力条/醉意条带金属边、内阴影、高光；Toast/提示/任务追踪有纸纹或半透明墨色底与细描边；系统面板、对话框、暂停菜单、主菜单统一风格。
- **字体规则**：`UiTheme` 作为唯一字体/配色入口：新增 `UiTheme.font_title()`（行楷，标题/大字）、`UiTheme.font_body()`（楷体或宋体，正文）、`UiTheme.font_bold()`（如系统无合适粗体则同 body）；现有 `UiTheme.font()` 保留语义（正文），全部 UI 脚本改用它产出的字体。路径在 Windows 下有效；若不存在自动回退下一候选 → 最后 `ThemeDB.fallback_font`。系统字体版权归微软，仅运行时引用不打包。
- **色彩**：计划书 10.1 六色（#141414 墨黑、#5C7A80 冷青灰、#E8E4D8 月白、#8C2F32 酒红、#B08D57 鎏金、#9AA3A3 雾灰）为骨架，允许同色系明暗阶与少量辅助色（暗竹绿 #2E4A3C、酒糟金 #C9A14A、灯火暖橙 #E0A458）。游戏场景主调仍是冷青灰 + 暗黄酒糟 + 酒红点缀。
- 细节密度：每个屏幕区域都应有内容（至少 3 层：底纹/结构/点缀），不要大面积单一纯色。

## 2. 新增目录与写入范围（严格不越界）

| 归属 | 写入范围 |
| --- | --- |
| `art`（美术素材代理） | `docs/art/visual_style.md`、`assets/art/**`（生成的贴图/图集/图标/立绘/场景关键图）、`tools/art/**`（生成脚本）、`docs/art/asset_ledger.md` |
| `world`（世界渲染代理） | `scripts/world/**`、`scenes/world/**`、`tests/test_world_visual.gd`（可新增）、`tests/test_world.gd`（仅当必须时） |
| `actors`（角色/战斗表现代理） | `scripts/player/**`、`scripts/battle/**`、`scenes/player.tscn`、`scenes/battle/**`、`tests/test_actor_visual.gd`、`tests/test_player.gd`（仅当必须时） |
| `ui`（界面美术代理） | `scripts/ui/**`、`scenes/ui/**`、`tests/test_ui.gd`（仅当必须时） |
| `fx`（氛围与后处理代理） | `scripts/fx/**`、`assets/shaders/**`、`tests/test_fx.gd`、`docs/fx_notes.md`；`scripts/main.gd` 的接入由 lead 合并（fx 提供 `res://scenes/fx/fx_layer.tscn` 或 `scripts/fx/atmosphere.gd` 使用说明，不直接改 main） |
| `visual-qa`（视觉质检代理） | `docs/qa/visual_review.md`、`tests/capture_visual_shots.gd`、`docs/qa/screenshots_v2/**` |
| `lead` | `project.godot`、`scripts/main.gd`、`scripts/autoload/**`、`docs/architecture/contracts_visual.md`（本文）、`README.md`、`docs/devlog.md` |

> 重要：`world`、`actors`、`ui` 只改自己脚本；`art` 生成的素材需要被他们引用（按 §3 的路径约定）。为避免互相等待：`art` 先产出**基础图集/色板文档**（第一批：地面瓦片、角色/敌人精灵图、UI 材质、标题/菜单背景），再产出精细批次；其他代理**先做程序化绘制，素材存在则用贴图**（用 `ResourceLoader.exists` 判断，缺失时回退），最后再切到素材。

## 3. 素材约定（`art` 产出，`world/actors/ui` 可选使用）

所有素材 2 的幂或规整尺寸，PNG，UTF-8 文件名英文小写+下划线；目录：
- `assets/art/tiles/`：地砖/土地/草/青苔/石板等可平铺贴图（如 `ground_dirt_a.png` 128×128 可无缝平铺；`ground_stone_*.png`；`water_ripple.png` 可选）。
- `assets/art/props/`：场景物件贴图（`house_hall.png`、`house_a..d.png`、`shrine.png`、`well.png`、`tree_huai.png`、`pool_edge.png`、`scarecrow.png`、`note_scroll.png`、`lantern.png` 等），透明背景，尺寸标注在总表。
- `assets/art/chars/`：`hero_down.png` / `hero_up.png` / `hero_left.png` / `hero_right.png`（精灵表 4 列×4 帧，每格 64×80 或 48×64，透明底，像素风细节），`npc_*.png`（陈老栓/阿寿/白五/青阳子/老周），`enemy_scarecrow.png`、`enemy_strawking.png`、`enemy_lotus.png`、`enemy_skinchanger.png`、`enemy_crier.png`。
- `assets/art/ui/`：`panel_ink.png`（九宫格 32×32 可拉伸）、`panel_gold_frame.png`、`button_normal/hover/pressed.png`、`vignette.png`（暗角）、`paper_note.png`、`title_ink.png`（标题水墨飞白装饰）、`ink_swash_*.png`、`icons/`（酒葫芦、心、剑等 48×48 图标）。
- `assets/art/keyart/`：菜单背景 `menu_ink.png`（1920×1080 或 1280×720 水墨酒壶月夜，程序化几何+笔触生成，不必 AI）。
- `assets/art/README` 不重要；**所有素材登记**在 `docs/art/asset_ledger.md`：文件名、尺寸、用途、生成方式（脚本路径）、许可（自制/程序生成 = 项目内 CC0 式自制）。

**程序化生成脚本**放在 `tools/art/`（Python + Pillow，用捆绑 Python：`C:\Users\TDavid\.qurwork-desktop-dsh\dsh-runtimes\qurwork-primary-runtime\dependencies\python\python.exe`，Pillow 12.3 已装）。生成脚本要**确定性**（固定随机种子）、可重复运行。注意：Godot 4.8 会把 `.png` 自动导入，不要放非 PNG 垃圾文件。

## 4. 各模块新接口/必须保留的接口

### 4.1 玩家（`scripts/player/player.gd`，`actors` 负责）
保留：`class_name PlayerCharacter extends CharacterBody2D`；信号 `health_changed(hp, max_hp)`、`mana_changed(mp, max_mp)`、`died`、`attack_requested(origin, direction, damage, reach)`；属性 `input_enabled/hp/max_hp/mp/max_mp/attack_power/move_speed`；方法 `set_input_enabled(b)`、`is_dead()`、`sync_from_game_state()`、`reset_state(pos, preserve_vitals := false)`、`get_attack_damage()`、`try_attack()`、`try_dodge(dir := Vector2.ZERO)`、`is_dodging()`、`is_invincible()`、`take_damage(amount, from := Vector2.ZERO)`、`heal`、`restore_mp`、`use_mp`、`refill`；内部 `_attack_cooldown`（测试读）。相机子节点名 `Camera` 保留（zoom 由世界/战斗设置，玩家自身 zoom 3 的默认值可保留）。**新增美术实现**：优先加载 `res://assets/art/chars/hero_{down,up,left,right}.png` 精灵表（4 帧动画、按移动/待机/攻击切帧），缺失时回退到程序化精细绘制（不能退回原粗糙版）；保留受击闪白、翻滚拖影、攻击弧光并加粒子/尘雾感；注意脚底对齐与碰撞半径 14。

### 4.2 大世界（`scripts/world/world_area.gd`，`world` 负责）
保留：`class_name WorldArea extends Node2D`；导出 `area_id`；全部信号（契约 4.2）；方法 `get_player()`、`set_world_active(active)`、`on_battle_finished(result)`、`reset_world(preserve_vitals := true)`、`interact()`、`get_current_hint()`；上述测试私有字段。**新增美术实现**：加载 `assets/art/tiles/ground_*.png` 平铺（用 `Texture2D.get_image` 或 `draw_texture_rect` tiled 模式），叠加多层细节；加载 `props/*.png` 画建筑/酒糟池/土地庙/枯井/老槐树/假人；NPC/主角用贴图或程序化精细绘制；氛围层：雾带/浮尘/光斑/暗角/前景树影（可用 `_draw` 与 shader 或粒子）；交互高亮环更精致（两圈刻度+浮动符号）；名字标签用楷体（可从 UiTheme 之外自行加载系统楷体，但用 `res://scripts/ui/ui_theme.gd` 的静态方法亦可——注意 UI 代理会改它，依赖静态函数 `UiTheme.kai_font()` 若存在，由 lead 在合并时协调；**避免跨模块依赖**，world 自己写 `_load_font()` 用系统字路径兜底）。性能：2600×1800 大世界每帧 `_draw` 重绘成本高，请改为**分层**：静态背景用一次性生成的 `SubViewport`/`ImageTexture` 缓存（在 `_ready` 用 `Image` 或 `SubViewport` 渲染静态层，动态物件单独 `_draw` 或子节点），或使用 `Node2D` 子节点分层绘制并只重绘动态层。目标 60fps。
- 相机：玩家 Camera 限位保留；可加轻微镜头晃动/前景模糊（可选）。
- 触觉：雾粒子在相机附近生成（跟随玩家）。
- **WASD 移动、交互半径 90、遭遇触发半径 72、涉及坐标（_shrine_pos 等）不能改**，以免破坏测试与布局；可以加更多装饰物坐标（避开交互物 60px 以上）。

### 4.3 战斗（`scripts/battle/battle_manager.gd` + `battle_enemy.gd`，`actors` 负责）
保留：`class_name BattleManager extends Node2D`、`battle_finished(result)`、`start_battle(config)`、`is_active()`、`get_player()`、`get_enemies()`、`class_name BattleEnemy extends Node2D` 及其信号/字段/`configure(data)`/`take_damage`。**新增美术实现**：战斗场地背景——冷青灰古村祠堂前/荒田夜景（按 `area_01` 配色）：透视感地面（石板+泥土+落叶+碎瓦）、远景屋脊剪影、灯笼暖光、萤火/尘埃粒子、暗角；战斗玩家与敌人加载 `assets/art/chars/*.png` 精灵表/单帧（缺则精细程序化）；敌人进攻前摇预警、伤害数字（带描边、可选楷体）、血条、Boss 横幅、受击震屏、击杀烟雾/纸屑；命中特效（剑气扇面、白色弧光、顿帧可选）；保持数值与逻辑不变（伤害公式、醉意、阶段阈值 66/33、结算和 result 结构不得变）。`battle_manager` 的 `_emit_fallback_failure` 等逻辑保留。
- 敌人出生点保持玩家可见（当前普通怪 520~640, 450±；Boss 900,450），不要改回远处。
- 攻击距离与碰撞判定逻辑保持不变。

### 4.4 UI（`scripts/ui/*.gd`，`ui` 负责）
保留全部公开接口与信号（契约 4.4 + 现有测试访问的私有字段）。改版：
- `ui_theme.gd`：配色常量保留（INK/TEAL/MOON/WINE/GOLD/MIST）；新增 `font_title()`（行楷 STXINGKA→STKAITI→simkai→fallback）、`font_body()`/`font()`（楷体/宋体：STKAITI→simkai→STSONG→simsun→fallback）、`font_bold()`；`make_sb` 增加更细的描边/阴影/圆角/渐变能力或新函数；新增 `make_decor_panel()`（带双线金框、角饰、内阴影的半透明漆器面板 StyleBoxFlat 或九宫格贴图 `assets/art/ui/panel_ink.png` 若存在）、`make_title_label()`、`make_divider()`、`vignette_texture()` 等；保留 `font()/make_label()/add_outline()/make_button()/make_panel()/play_click()` 行为（字体升级）。
- `main_menu.gd`：标题用行楷 160–200 号带飞白/墨痕（`assets/art/keyart/menu_ink.png` 作背景若存在，否则程序化更丰富的背景：远山叠嶂、烟云、月轮、酒壶剪影、流水、漂浮酒气/萤光、墨点）；按钮做成竖排/宽幅卷轴样式或带金线的漆器按钮，副标题、版本号、底部操作说明统一书法楷体；继续按钮显示存档摘要。保留全部接口/按钮节点名（`StartButton`/`ContinueButton`/`QuitButton` 若测试用到——检查 test_ui.gd 与 qa_smoke.gd）。
- `hud.gd`：全部 HUD 重绘：带金属边与高光的血条/灵力条（含刻度与数值）、醉意条/酒葫芦（精致绘制，五档刻度带色段与游标）、任务追踪（纸纹/卷轴底 + 金线 + 章节小标）、Toast（墨色底金线+淡入淡出动画）、菸劇字幕条（左侧小葫芦图标+楷体）、交互提示（宣纸/墨底+键帽样式按键）、报应倒计时（红边脉冲+朱砂印风）、醉意滤镜/暗角（可加强）。字体全部用 UiTheme.font_body()，标题类用 font_title()。**保留私有字段名**（`_intox_bar` 须为 Range 且有 `value`；`_hp_text` 是 Label；`_toast_box` 是 VBoxContainer；`_hint_panel/_hint_label/_sys_panel/_sys_label/_ret_label/_overlay` 保留）。`_overlay` 类（程序化绘制）可增强。
- `system_panel.gd`：五页签面板风格重做：漆器大面板+金线双框+角饰、页签按钮带选中金底/水墨底、规矩卡片更精致（纸纹底、朱砂标注按钮、边框色区分 Boss 规则锁），属性页做两列排版/数值条。保留 `open/close/toggle/is_open/set_tab/refresh`、信号、`_current_tab`、`_ret_label`、`TABS` 常量与测试需要的文本结构（不破坏现有 48 项 UI 测试；允许调整断言若必要）。
- `dialogue_box.gd`：底栏水墨卷轴样式、说话人金框小牌、逐字效果不变、继续提示优雅、按钮（自动/跳过）精巧；保留接口与 `_speaker_label`、`_line_label`。
- `pause_menu.gd`：同风格；保留接口信号与按钮名（检查测试用到的节点名）。
- 所有 UI 在 1920×1080 与 1280×720 下不溢出、不重叠（截图验证）。

### 4.5 氛围与后处理（`fx` 负责，`scripts/fx/**`、`assets/shaders/**`）
产出一个独立可挂载的节点/场景 `res://scripts/fx/atmosphere.gd`（`class_name XunAtmosphere extends CanvasLayer`），由 lead 在 `main.gd` 中实例化并 `add_child`（在 HUD 之下/之上合适层，建议 layer=4，在 HUD(5) 之下、游戏世界之上）：
- 功能：全屏轻量后处理（GL Compatibility 下可用 CanvasLayer + ColorRect + canvas_item 着色器）：暗角（vignette）、轻微颗粒/纸纹、醉意滤镜强度随 `GameState.intoxication` 变化（边缘酒红重影/模糊感，可用简单色彩偏移/模糊近似）、报应红边脉冲（读 `RuleManager.has_retribution()`）、低血量红晕（可选）。加**环境粒子**：浮尘/萤光/落叶/薄雾漂移（在 2D 屏幕空间用 `CPUParticles2D` 或自绘粒子，视口自适应；世界/战斗模式下显示，菜单/对话/暂停时降低或不显示）。
- 方法：`set_mode(mode: String)`（`"menu"`/`"world"`/`"battle"`/`"panel"`/`"pause"`，lead 可用）、`set_ambient_enabled(b)`；`_process` 自行读取单例（用 `/root/GameState` 方式保证 --script 可用）。**不得**阻挡鼠标输入（`mouse_filter = IGNORE`）；不得影响性能（headless 下不报错）。
- shader 放 `assets/shaders/`：如 `vignette.gdshader`、`intoxication.gdshader`、`retribution_edge.gdshader`（可用一个 uniform 合并）。必须兼容 GL Compatibility（着色器语言 Godot 4 canvas_item）。
- 提供 `docs/fx_notes.md`：如何接入 main.gd（一段 5 行代码）、参数说明、性能数据。lead 负责接入并写入整合报告。
- 测试：`tests/test_fx.gd` 验证节点实例化、着色器加载（`load` 非空）、模式切换、不拦截鼠标、headless 下无错误。

### 4.6 视觉质检（`visual-qa` 负责）
- 用真实渲染运行工程（`--path xun --rendering-driver opengl3 --resolution 1280x720`），写 `tests/capture_visual_shots.gd` 与现有 `tests/capture_shots.gd` 类似但输出到 `docs/qa/screenshots_v2/`；至少覆盖：主菜单、世界开场、世界走到祠堂/酒糟池/土地庙/老槐树的场景、纸条对话、饮酒醉意/报应红边、系统面板 5 页签（重点属性/规矩）、暂停菜单、战斗（开场/攻击命中/击杀）、Boss 战横幅（可调用 start_battle({"boss": "boss_01_qianmian"})）。截图 1280×720。
- 人工审阅每张图（用视觉能力读图），在 `docs/qa/visual_review.md` 按「粗糙/一般/精细」打分并列出具体缺陷（如：角色与背景对比度不足、文字重叠、面板不齐、空白区域大、粒度过粗、过曝、卡帧等），给出可执行修改建议与优先级（P0/P1/P2）。**只写 QA 文档与截图脚本，不改源码**。需要检查：1080p 与 720p 是否溢出（可加 1920×1080 截图）。
- 如果发现硬伤（如 UI 文字重叠、元素出屏），立刻通过 send_message 告诉 lead 或写进 review。

## 5. 时间与优先级
1. `art` 先（30 分钟内）产出 `visual_style.md` + 第一批核心素材（地面瓦片、主角 4 向精灵表、稻草假人/敌人若干、UI 面板/按钮、菜单背景、图标）。
2. `world` / `actors` / `ui` 并行推进，先程序化精细版，素材到位就接贴图。
3. `fx` 独立推进。
4. lead 合并 `main.gd` 接入 fx/字体/相机，并跑全量测试 + 截图。
5. `visual-qa` 最后审阅，给报告；lead 视 P0 修复。

## 6. 验收命令（全员用；设 `$env:APPDATA="$env:USERPROFILE\AppData\Roaming"`）
```powershell
$g='D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe'; $x='D:\文档\游戏文件\游戏骨架\xun'
& $g --headless --path $x --script res://tests/test_player.gd      # 52+
& $g --headless --path $x --script res://tests/test_world.gd       # 86
& $g --headless --path $x --script res://tests/test_ui.gd          # 48
& $g --headless --path $x --script res://tests/test_battle.gd      # 39
& $g --headless --path $x --script res://tests/run_smoke.gd        # 36
& $g --path $x --rendering-driver opengl3 --resolution 1280x720 --script res://tests/capture_shots.gd
```
- 注意 headless 下 `--script` 不注册 autoload 全局名：测试脚本里用 `root.get_node_or_null("GameState")`，不要直接写 `GameState`。
- 运行时用 `$env:APPDATA` 固定，避免 `user://` 回退到工程内 `Godot/` 目录。
- 任何测试失败必须修复后再汇报；若因改动契约而需要改测试，必须在汇报中说明并征得 lead 同意（在汇报中明确写出）。
