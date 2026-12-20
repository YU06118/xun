# 酒糟池水面 Shader 验收报告

日期：2026-12-20。工程：`xun`（Godot 4.8 stable，gl_compatibility / opengl3，canvas_item）。
范围：第一区酒糟池水面由原有程序化静态椭圆表现，替换/增强为真实 Shader 水体（细波流动 + 反光高光 + 浑浊酒汤 + 池边暗角）。未改 RuleManager / 游戏状态 / 上香 / 饮酒 / 交互逻辑。

## 1. 结论

- `assets/shaders/pool_water.gdshader` 经 `ShaderMaterial` 挂在池面节点 `PoolWater` 上，headless 与 opengl3 窗口下均编译通过、无脚本报错。
- 视觉自检（Read 三张截图）：可见细碎波纹流动与斜向碎金反光，暗黄酒汤 + 冷青灰古村基调一致；椭圆柔边，无生硬矩形边界；玩家站在池边/池上正常显示在 shader 水面之上，名牌层（CanvasLayer 3）与 HUD 未被遮挡。
- 性能：1280×720 opengl3 `--disable-vsync` 世界 idle 采样 **60.0 fps**（120 帧 / 2.00s），满足 ≥57 fps 基线。
- 新增测试 `test_pool_shader.gd`：**28 passed / 0 failed**（初版 21 项；交叉验证后由组织者补强：池面矩形独立几何校验 4 项、真实重绘后断言 3 项，替换原恒真断言）；既有基线测试全部回归通过，无回退。

## 2. 参考思路与来源（只借思路，未复制代码/素材）

本次 shader 全部按工程色板与 GL Compatibility 约束自行重写；不读外部贴图，噪声为程序化 value-noise fBm；未引入插件、字体、图片、音频或网络依赖。

| 来源 | 链接 | 许可/性质 | 借鉴点 |
| --- | --- | --- | --- |
| Godot 4.x 官方 CanvasItem shader 文档 | https://docs.godotengine.org/ja/4.x/tutorials/shaders/shader_reference/canvas_item_shader.html | Godot 官方公开文档 | canvas_item 类型、`TIME`/`UV` 驱动、`COLOR` 输出、fragment 写法约束 |
| GDQuest Library — Compose interesting VFX by combining shader functions | https://www.gdquest.com/library/compose_interesting_vfx_by_combining_shader_functions/ | 教程内容；未复制代码片段 | 涟漪用正弦波 + 距离函数组合、随时间相位推进的思路 |
| DEV Community — oscarinusz, 6 Copy-Paste 2D Shaders for Godot 4 | https://dev.to/oscarinusz/6-copy-paste-2d-shaders-for-godot-4-hit-flash-pixel-outline-dissolve-water-crt-3i9d | 社区博客；未复制其代码 | 双轴交叉正弦扰动做水面细波的经典结构 |
| godotlearning.com — Godot Water Shader: Stylized Water (CC0) | https://godotlearning.com/shaders/stylized-water | CC0 示例 | 两层交叉滚动波纹叠加、碎光打散的思路；本工程未使用其法线贴图 |
| 工程内部调研 `docs/research/github_reference_code.md` / `docs/research/license_audit.md` | 本地文档 | 登记仓库为 0BSD/MIT；仅思路级借鉴 | 无直接代码搬运；`license_audit.md` §5 登记表本次仍为空 |

合规说明：未复制任何第三方代码行、变量命名结构或素材；shader 内注释为本工程自写。若后续从 MIT 仓库贴入片段，须按 license_audit §3 补版权行、LICENSE 副本并登记。

## 3. Shader 参数说明

文件：`assets/shaders/pool_water.gdshader`（`shader_type canvas_item; render_mode unshaded;`）。

| uniform | 类型 | 默认/取值 | 作用 |
| --- | --- | --- | --- |
| `pool_center` | vec2 | `_pool_center`（1980, 760） | 世界坐标池心，记录/对位用 |
| `water_radii` | vec2 | `_water_radii`（180, 130） | 世界椭圆半径，记录/对位用 |
| `time` | float | 世界动画时钟 `_anim_time` | 波纹/反光/浑浊流动的时间驱动；世界暂停时静止 |
| `wine_color` | vec4(source_color) | 暗黄酒汤主色 | 水体主色调 |
| `wine_light` | vec4(source_color) | 酒汤受光面 | 噪声提亮面 |
| `deep_color` | vec4(source_color) | 冷青灰暗部 | 池底与池边压暗 |
| `cold_color` | vec4(source_color) | 冷青灰环境反光 | 左上方向弱罩染 |
| `highlight_color` | vec4(source_color) | 碎金高光 | 波峰亮线与扫光高光 |
| `wave_speed` | float 0.05–3.0 | 0.55 | 波纹推进速度 |
| `wave_strength` | float 0.0–1.0 | 0.55 | 波峰亮线强度 |
| `turbidity` | float 0.0–1.0 | 0.55 | 浑浊团块明暗起伏幅度 |
| `highlight_strength` | float 0.0–1.5 | 0.70 | 斜向扫光高光强度 |
| `edge_shade` | float 0.0–1.0 | 0.50 | 池边向暗部压暗程度 |

表现实现：
- **椭圆遮罩**：节点矩形内按 `UV` 计算归一化距离 `d = length((UV-0.5)*2)`，`mask = 1 - smoothstep(0.80, 1.0, d)`，池外全透明，rim 柔和过渡，不出现矩形硬边。
- **浑浊流动**：两层不同方向/尺度的 fBm 噪声坐标交叉滚动，混合酒汤明暗。
- **细波**：两组交叉正弦，相位被噪声扰动，避免规则条纹；波峰用 `pow(max(rip,0),10)` 抽成细亮线。
- **斜向扫光**：沿斜对角方向的慢移光带，噪声打碎成碎金反光。
- **池边深浅**：距边缘越近越压向冷青灰暗部，叠加低频浑浊颗粒。

## 4. 接入点与层级

改动文件：
- `assets/shaders/pool_water.gdshader`（新增）
- `scripts/world/world_area.gd`（仅图层构建、池水节点与 uniform 同步）
- `scripts/world/world_scene_painter.gd`（精简池面静态/动态重复高光）
- `tests/test_pool_shader.gd`（新增）
- `tests/capture_pool_shot.gd`（新增，只读状态）

层级顺序（世界根节点子节点）：

| 顺序 | 节点 | z_index | 说明 |
| --- | --- | --- | --- |
| 1 | `LayerStatic` | -2 | 静态场景烘焙层（池底暗 underlay + 池沿贴图/回退 + 草丛） |
| 2 | `PoolWater` | -1 | 池面 Shader 节点，椭圆遮罩 + 水体表现 |
| 3 | `LayerDynamic` | -1 | 涟漪 / 气泡 / 酒气雾 / 游动光斑，叠在水面之上 |
| 4 | `LayerEntities` | 2 | NPC / 纸条 / 假人 / 高亮环，实体在水面之上 |
| 5 | `LayerFront` | 3 | 前景氛围 |
| 外部 | 名牌层 CanvasLayer 3、HUD CanvasLayer 5 | — | 不受世界层顺序影响，仍在最上层 |

`world_area.gd` 内接入：
- `POOL_WATER_SHADER` 常量预载 shader；
- 内部类 `PoolWaterCanvas extends Node2D`，`_draw()` 按 `_water_radii` 画覆盖椭圆的白色矩形（颜色被 shader 覆盖，只提供 fragment 面积）；
- `_build_layers()` 在静态层与动态层之间创建 `PoolWater`，位置 = `_pool_center`，挂 `ShaderMaterial`；
- `_sync_pool_water()` 同步 `pool_center` / `water_radii` / `time`；`_process` 每帧调用，测试可读 `get_pool_water()`；
- `painter._pool_ground()` 只保留外围湿泥、池底暗 underlay、池沿与草丛；原堆叠酒色椭圆、波纹贴图叠加、静态酒糟碎块、静态高光线移除（由 shader 表现）。
- `painter._pool_dynamic()` 移除 4 条漂移暖色高光椭圆（避免与 shader 扫光打架）；涟漪、气泡、酒气雾、游动光斑保留。

## 5. 测试命令与结果

环境变量：`$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'`。
Godot：`D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe`；工程：`D:\文档\游戏文件\游戏骨架\xun`。

### 5.1 新增池面 shader 测试（headless）

命令：
```
& $godot --headless --path $proj --script res://tests/test_pool_shader.gd
```
结果：`passed=28 failed=0`，`ALL PASS`，stderr 无 SHADER ERROR / SCRIPT ERROR（初版 21 项，交叉验证后补强 7 项；最终日志见 `docs/qa/logs/final/test_pool_shader.out.txt`）。
断言覆盖：shader 文件存在可加载且代码非空；`PoolWater` 节点存在；材质为 `ShaderMaterial` 且 shader 与资源一致；节点位置 = `_pool_center`；uniform `pool_center` / `water_radii` / `time` 与池配置及 `_anim_time` 一致；五层节点齐全且顺序正确；z_index 关系正确；静态/动态层重绘无报错。

### 5.2 既有基线回归（headless，改前改后各跑一遍）

| 测试脚本 | 改前 | 改后 | 结果 |
| --- | --- | --- | --- |
| `tests/test_world.gd` | 86 passed | 86 passed | ALL PASS，exit 0 |
| `tests/test_world_visual.gd` | 36 passed | 36 passed | ALL PASS，exit 0 |
| `tests/test_screen_labels.gd` | 41 passed | 41 passed | ALL PASS，exit 0 |
| `tests/run_smoke.gd` | 36 pass | 36 pass | SMOKE RESULT fail=0，exit 0 |
| `tests/test_fx.gd` | 46 checks | 46 checks | 0 failed，exit 0 |
| `tests/test_actor_visual.gd` | PASS | PASS | TEST_RESULT=PASS，exit 0 |
| `tests/qa_smoke.gd` | 179 pass | 179 pass | QA SMOKE RESULT fail=0，exit 0 |

回归日志：`docs/qa/logs/pool_reg_*.out.txt` / `.err.txt`；池面测试日志：`docs/qa/logs/pool_test.out.txt` / `.err.txt`。
`test_world_visual.gd` 无针对旧池面的断言被打破，未做改动。

## 6. 性能数据

命令（720p，关垂直同步）：
```
& $godot --path $proj --rendering-driver opengl3 --resolution 1280x720 --disable-vsync --script res://tests/capture_pool_shot.gd -- --bench
```
采样：预热 20 帧后统计 2.00s，**120 帧 → 60.0 fps**（退出码 0，stderr 干净）。达到 ≥57 fps 基线。
备注：该窗口化运行下 bench 读到的 backbuffer 为 853×480（窗口/DPI 缩放后），保存截图输出为 1280×720；两次复跑结果一致（60.0 fps）。1080p 未单独做 fps 采样（基线要求只针对 720p）。

## 7. 截图清单（`docs/qa/screenshots_v3/`）

| 文件 | 分辨率 | 用途 |
| --- | --- | --- |
| `pool_1080_1.png` | 1920×1080 | 池面第一时间点：波纹/气泡/光斑/暗黄酒汤 |
| `pool_1080_2.png` | 1920×1080 | 间隔约 1.6s 第二时间点：波纹位置与扫光高光已移动 |
| `pool_720.png` | 1280×720 | 720p 复核：椭圆柔边、玩家在水面之上、名牌与 HUD 未被遮挡 |

自检要点：
- 两张 1080p 对比可见波纹带与亮部位置随时间变化，非静态贴图；
- 池体暗黄偏浊，周围冷青灰环境光罩染符合 `docs/art/visual_style.md` 基调；
- 椭圆边缘柔和，底部与石沿衔接自然，未见矩形硬边或穿帮；
- 玩家角色、NPC 名牌（如「阿寿」）、交互木牌、HUD 血条/任务追踪/提示框均在 shader 水面之上正常显示。

## 8. 已知限制

- 高光为程序化斜向光带 + 噪声碎点，不是真实法线/环境反射；近距离看波纹是平面明暗，不扰动背景。
- `time` 跟随世界 `_anim_time`：世界未激活、暂停或读档重置时水面静止，与现有动画表现一致。
- 椭圆遮罩基于节点矩形 UV；池尺寸由 `world_area` 配置与 `water_radii` uniform 同步，shader 内 mask 按 0..1 椭圆归一化，改池形时无需改 shader 遮罩公式。
- 未使用任何外部法线/波纹贴图；若后续要更立体的水面，需另评估法线贴图在 gl_compatibility 下的开销。
- 本次未做 git commit / push；未写密钥；未触碰失魂报应相关文件（`rule_manager.gd`、`game_state.gd`、`main.gd`、`hud.gd`、`atmosphere.gd`、`atmosphere.gdshader`、`player.gd`、`battle_manager.gd`、`test_soul_loss.gd` 等）。
