# FX 说明：氛围与后处理（`XunAtmosphere`）

> 归属：`fx` 代理 ｜ 依据：`docs/architecture/contracts_visual.md` §4.5、计划书 10.1 / 10.3 / 10.4
> 写入范围：`scripts/fx/**`、`assets/shaders/**`、`tests/test_fx.gd`、`docs/fx_notes.md`

## 1. 交付清单

| 文件 | 说明 |
| --- | --- |
| `scripts/fx/atmosphere.gd` | `class_name XunAtmosphere extends CanvasLayer`，`layer = 4`（世界/战斗(2D)之上、HUD(5)之下）；全屏后处理 pass + 粒子驱动 + 单例读取 |
| `assets/shaders/atmosphere.gdshader` | 单个 `canvas_item` 着色器（GL Compatibility）：暗角 / 轻颗粒 / 宣纸纹 / 醉意重影+边缘模糊+双通道错位 / 报应红边脉冲 / 低血量红晕 |
| `scripts/fx/ambient_particles.gd` | `class_name XunAmbientParticles extends Control`，纯自绘（`_draw`，零贴图）屏幕空间粒子：浮尘 / 萤光 / 落叶 / 薄雾 / 斜射光；归一化坐标 + 按视口缩放，自适应 720p/1080p/超宽屏；确定性种子 `20261220` |
| `tests/test_fx.gd` | headless 自测 46 项，另含可选真实渲染探针 `-- --render-probe`（非 headless 时） |
| `docs/fx_notes.md` | 本文档 |

无 `preload` 外部素材、无新增 autoload、未改 `project.godot`、未改 `main.gd`。

## 2. main.gd 接入（5 行以内）

```gdscript
const FX_SCRIPT := preload("res://scripts/fx/atmosphere.gd")
# _build_nodes() 里：必须在 World/Battle 之后、Hud 之前（依赖 layer=4 排序，也可用 move_child 保证）
_fx = FX_SCRIPT.new()
_fx.name = "Atmosphere"
add_child(_fx)
```

- `_build_nodes()` 中建议插在 `_battle` 之后、`_menu`/`_hud` 之前，或至少保证 `Atmosphere` 在 `Hud` 之前加入（`layer` 4 < HUD 5，无论加入顺序如何都绘制在世界之上、HUD 之下；但 `move_child` 可让节点树顺序更直观）。
- 状态切换时同步模式（可选但推荐，**只需一行**，任一状态函数内调用即可）：

```gdscript
_fx.set_mode("menu")   # 其余："world" / "battle" / "dialogue" / "panel" / "pause"
```

建议映射（`Main.State` → `mode`）：
`_enter_menu()` → `"menu"`；`_enter_world()` / `_resume_world()` / `_close_pause()` / `_close_panel()` / `_on_dialogue_finished()` → `"world"`；`_on_battle_requested()` → `"battle"`；`_on_dialogue_requested()` → `"dialogue"`；`_open_panel()` → `"panel"`；`_open_pause()` → `"pause"`。
（不调用 `set_mode` 时默认是 `"menu"`，只会让粒子偏少、醉意/报应偏弱，不影响功能；进入游戏后若想更省事，可在 `_enter_world`/`_on_battle_requested`/`_open_panel`/`_open_pause`/`_on_dialogue_requested` 与返回处各加一行。）

- 注意：`XunAtmosphere` 自己 `process_mode = PROCESS_MODE_ALWAYS`，暂停时仍会更新（pause 模式已降低粒子与滤镜强度），无需额外处理。

## 3. 公开接口

| 方法 / 属性 | 说明 |
| --- | --- |
| `set_mode(mode: String)` | `"menu"` / `"world"` / `"battle"` / `"panel"` / `"pause"`，另接受 `"dialogue"`；未知值回退为 `"world"`；幂等 |
| `get_mode() -> String` | 当前模式 |
| `set_ambient_enabled(enabled: bool)` | 开关环境粒子（不影响后处理），粒子平滑淡出/淡入 |
| `is_ambient_enabled() -> bool` | 当前粒子开关 |
| `set_postprocess_enabled(enabled: bool)`（可选，新增） | 调试/低配画质时整体开关后处理；默认开启 |
| `is_postprocess_enabled() -> bool` | 后处理实际可用状态（着色器加载成功且未关闭） |
| `refresh_now()`（测试/调试用） | 立即读取单例并刷新显示值（跳过平滑） |
| `get_state_snapshot() -> Dictionary` | 诊断快照：`mode / ambient_enabled / post_enabled / intox / retribution / low_hp / ambient / raw_intoxication / raw_retribution / raw_hp_ratio` |
| `layer = 4`（构造期即设置） | 世界/战斗之上、HUD(5)之下；`PostRect` 与 `AmbientParticles` 的 `mouse_filter = IGNORE`，不拦截鼠标 |

私有节点名（便于 QA/测试定位）：`BackBuffer`（`BackBufferCopy`，`COPY_MODE_VIEWPORT`）、`PostRect`（全屏 `ColorRect` 挂 `ShaderMaterial`）、`AmbientParticles`（`XunAmbientParticles`）。

### 单例读取（`--script` / headless 安全）

`_process` 内用 `get_node_or_null("/root/GameState")`、`get_node_or_null("/root/RuleManager")` 惰性获取并缓存；缺失或失效时对应强度为 0，不报错、不打印错误。读取字段：
- `GameState.intoxication`（0–100）→ 醉意强度（平滑 2.6/s）
- `RuleManager.has_retribution()` → 报应红边（平滑 4.5/s）
- `GameState.hero["hp"] / max_hp` → 低血量红晕（`hp/max_hp < 0.34` 开始，`≤ 0.12` 达最大 0.75，平滑 3.2/s）

## 4. 着色器参数（`assets/shaders/atmosphere.gdshader`）

| uniform | 默认 | 说明 |
| --- | --- | --- |
| `vignette_strength` | 0.38 | 常驻暗角强度（冷墨色压边，超椭圆半径，不随宽高比变形） |
| `grain_strength` | 0.030 | 轻颗粒（以 `floor(TIME*22)` 步进，不闪烁） |
| `paper_strength` | 0.040 | 静止宣纸纹/纤维的低频明度起伏 |
| `intox_strength` | 由脚本写 | 0–1 醉意总强度：边缘 8 采样模糊 + 酒红径向重影 + R/B 错位 + 酒色暖调 + 轻微呼吸波动 |
| `retribution_strength` | 由脚本写 | 0–1 报应红边：`sin(TIME*4.2)` 脉动 + 有机边缘扰动 + 轻微全屏泛红 |
| `low_hp_strength` | 由脚本写 | 0–1 低血量红晕（慢脉动、柔和，弱于报应） |
| `exposure` | 1.0 | 曝光微调 |
| `screen_texture` | `hint_screen_texture` | 读取下层已绘制画面（配合 `BackBufferCopy`，GL Compatibility 可用） |

醉意映射：`shaped = clamp(intoxication/100 * 1.15 - 0.12, 0, 1)`，再乘模式系数 → 0 醉意时完全无效果，20 醉意很轻，40（半醉）约 0.34，80 约 0.80，100 约 1.0。

### 模式系数表（`MODE_TABLE`）

| 模式 | 醉意 | 报应 | 低血量 | 环境粒子 |
| --- | --- | --- | --- | --- |
| `menu` | 0.35 | 0.45 | 0.0 | 0.42 |
| `world` | 1.0 | 1.0 | 1.0 | 1.0 |
| `battle` | 1.0 | 1.0 | 1.0 | 0.85 |
| `panel` | 0.30 | 0.55 | 0.35 | 0.20 |
| `pause` | 0.25 | 0.45 | 0.25 | 0.22 |
| `dialogue` | 0.55 | 0.65 | 0.45 | 0.45 |

环境粒子按 `[dust, firefly, leaf, mist, shaft]` 的每类权重在 `ambient_particles.gd` 的 `MODE_WEIGHTS` 中单独配置（menu 降低、panel/pause 几乎只保留极淡薄雾与微尘）。

## 5. 环境粒子（`XunAmbientParticles`）

- 数量（确定性种子 `20261220`）：浮尘 44 + 暖色酒气浮游 11、萤光 16、落叶 18、薄雾 4、斜射光 3。
- 坐标归一化存储，`u = clamp(min(w/1920, h/1080), 0.5, 1.6)` 缩放粒子半径/叶片尺寸；`Control` 铺满父 CanvasLayer 视口，随视口 `size` 自动自适应（不硬编码分辨率）。
- 全部 `_draw` 自绘：浮尘为小圆点（大颗粒带极淡光晕）、萤光为四层同心衰减 + 暖白核心、落叶为六点橄榄形叶面 + 叶脉亮线且带旋转/翻面宽度变化、薄雾为多环渐隐软圆盘 + 横向软椭圆贴地薄霭、斜射光为左上斜下的双多边形光带。
- `set_intensity(0..1.5)`：≤0.004 时 `set_process(false)` 并停止 `queue_redraw`，面板/暂停低档位几乎零开销。
- 颜色取计划书 10.1 色板及辅助色（月白浮尘、灯火暖橙 `#E0A458` / 酒糟金 `#C9A14A` 萤光、暗竹绿/酒糟金/酒红/雾灰落叶、雾灰薄雾）。

## 6. 测试与性能数据

### 6.1 测试命令与结果（2026-12-20）

```powershell
$env:APPDATA="$env:USERPROFILE\AppData\Roaming"
$g='D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe'; $x='D:\文档\游戏文件\游戏骨架\xun'
& $g --headless --path $x --script res://tests/test_fx.gd
& $g --path $x --rendering-driver opengl3 --resolution 1280x720 --script res://tests/test_fx.gd -- --render-probe
& $g --headless --path $x --script res://tests/test_ui.gd
```

| 项 | 结果 |
| --- | --- |
| `tests/test_fx.gd`（headless） | **46 checks, 0 failed**，exit 0，无 stderr 警告/错误 |
| `tests/test_fx.gd -- --render-probe`（opengl3 1280×720 实渲染） | 46 checks 全过，exit 0；着色器在 GL Compatibility 下编译/运行正常，6 张探针图写入 `user://fx_probe/`（`01_world_plain`、`02_world_intox80`、`03_world_retribution`、`04_world_low_hp`、`05_battle_intox_dead`、`06_menu`） |
| `tests/test_ui.gd` | 48 checks, 0 failed（未破坏 UI） |

### 6.2 性能（未锁定 60 上限时读取真实帧耗时；`--rendering-driver opengl3 --resolution 1280x720`，探测器 1280×720，测试底图 + 全部粒子 + 后处理，world 模式、醉意 80；240 帧平均；关闭 vsync 与 `Engine.max_fps` 仅探针期间）

| 场景 | 平均帧耗时 | 等效 FPS |
| --- | --- | --- |
| FX 全开（后处理 + 全部粒子） | 4.0–4.3 ms（多次运行） | 约 230–245 fps |
| 仅后处理（粒子关） | 3.9–4.3 ms | 约 230–255 fps |
| FX 全关（基线） | 2.0–2.4 ms | 约 420–495 fps |

- 全开相对基线的增量约 **1.8–2.2 ms/帧**（后处理约 1.5–1.9 ms + 粒子约 0.2–0.4 ms），`project.godot` 的 `run/max_fps=60`（16.67 ms 预算）下有充足余量；带 `max_fps=60` 实测始终稳定 16.67 ms/帧（60 fps）。
- 面板/暂停模式粒子强度 0.2 左右，且 `set_intensity <= 0.004` 时自动停 `_process`；`set_postprocess_enabled(false)` 与 `set_ambient_enabled(false)` 可作低配降级。
- 着色器为单 pass，模糊仅在有醉意时对 8 个邻点采样，醉意 0 时无额外采样。

### 6.3 真实主场景集成探针（非测试，供 lead 合并参考）

用临时脚本把 `XunAtmosphere` 挂入真实 `main.tscn`（插入在 `Hud` 之前），在 opengl3 1280×720 下截了 `user://fx_probe/integ_01_menu`、`integ_02_world_plain`、`integ_03_world_intox`、`integ_04_world_retrib`、`integ_05_panel`、`integ_06_pause`；确认 `fx_layer=4 < hud_layer=5`，世界/面板/暂停画面后处理与粒子叠加正常（`integ_03` 中 82 醉意可见酒红重影与边缘暖调；`integ_04` 报应红边叠加 HUD 红边后更醒目；HUD 自身 `Vignette` 与 FX 暗角叠加后边角略深，属预期）。最终复跑探针 `EXIT=0`、stderr 无 `ERROR`/`Failed`（早期一次运行曾遇到 `player.gd` 解析失败，当时 `actors` 代理正在编辑该文件，属并行编辑的暂态，与 FX 无关）。**此探针脚本为临时文件，未入库、已删除，不在写入范围。**

## 7. 注意事项 / 限制

- **仅支持 GL Compatibility 使用的 canvas_item 着色器**；不依赖 Forward+ 专有特性。`hint_screen_texture` 需 `BackBufferCopy`（已内建）才能读到下层画面。
- headless 下不实际绘制，但脚本、节点、着色器资源加载与 `set_*` 接口均正常，不报错。
- 与 HUD 已有 `Vignette`（`hud.gd` 内自绘暗角/报应红边）叠加时，边角/红边会更明显；FX 暗角取 0.38 以平衡。如 lead 希望只保留一层，可将 HUD 的 `Vignette` 常驻暗角/报应边减弱或由 UI 代理处理；FX 端无需改动（可调 `VIGNETTE_STRENGTH` 常量）。
- 醉意重影/边缘模糊基于屏幕像素采样，分辨率变化时位移按 `SCREEN_PIXEL_SIZE` 自适应（副作用：720p 下位移量相对 1080p 更小）。
- 报应红边读取 `RuleManager.has_retribution()`（方法存在即调用），不依赖信号连接，因此土地庙消账/倒计时到期后自动消失；也兼容 `--script` 测试。
- `_get` 未使用 `GameState` 全局名，全部通过 `/root/...` 路径访问，符合契约 §6。
- 未提供 `scenes/fx/fx_layer.tscn`（`scenes/fx/**` 不在 fx 写入范围；契约允许提供 `scripts/fx/atmosphere.gd` 使用说明），lead 直接 `preload("res://scripts/fx/atmosphere.gd").new()` 即可。
