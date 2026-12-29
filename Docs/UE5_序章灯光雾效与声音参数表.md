# 《醺》UE5 序章灯光雾效与声音参数表（M0/M1 第 1 轮）

- 工程：`D:\XunProject`（本机 UE 5.9；只使用跨 UE5 小版本通用标准组件与 API：`DirectionalLight`、`SkyAtmosphere`、`ExponentialHeightFog`、`PointLight`、`PostProcessVolume`、`MetaSound`）。
- 权威来源：`D:\文档\游戏文件\游戏计划书\Markdown文档\00_主文档\游戏计划书_v2.0_UE5版.md` §4.2「UE5 序章灯光、雾效与声音最小配置」、§4.2 六色板、§6.4 高度分层、§7.5 渲染管线与美术统一规范。
- 配套摆放坐标：`D:\XunProject\Docs\UE5_序章三段式白盒搭建表.md`。
- 本轮只输出参数规范；**未创建、未修改任何 `.uasset` / `.umap` 二进制资产**。

## 0. 视觉红线与色板

| 角色 | 色值 | 用途 |
| --- | --- | --- |
| 天色冷青灰 | `#5C7A80` | 主光色温倾向、大气散射、远景冷调 |
| 远景雾灰 | `#9AA3A3` | `ExponentialHeightFog` 雾色与体积雾反照率 |
| 暗部墨黑 | `#141414` | 阴影与暗部基色，不用于 UI 大面积纯黑背景 |
| 暖黄灯笼 / 酒糟池微光 | `#C48A3A` | 局部 PointLight 暖点，半径 ≤ 900 cm |
| 酒红危险与纸条 | `#8C2F32` | 牌坊左灯笼破洞暗红光、纸条与交互标记 |
| 宣纸底 / 墨色正文 / 朱砂强调 | `#E8DEC8` / `#1F1C18` / `#A8322D` | UI 专用，严禁白字贴浅米底 |

**禁止**：改成纯黑恐怖 UI；使用刺眼亮黄光柱、`SpotLight` 体积光柱、高 `Volumetric Scattering Intensity`；全屏重度水墨描边后处理。

## 1. 主光：1 盏冷色低角度 DirectionalLight

| 属性 | 建议值 | 说明 |
| --- | --- | --- |
| Actor / Component | `DirectionalLight` / `DirectionalLightComponent`（Mobility = Movable，全关卡仅此 1 盏） | 阴天散射感，不额外补第二盏平行光 |
| 建议位置 | `(0, 0, 1200)`，朝向 `Pitch = -18°`、`Yaw = 35°`、`Roll = 0°` | 低角度斜射；村民影子与主光方向轻微错位（§4.2 环境叙事由 NPC 影子朝向偏移实现，不改主光） |
| Use Temperature | `True` | 色温优先，避免手调 RGB 漂移 |
| Temperature | `7200 K`（可调区间 `6800–7800 K`） | 冷青灰 `#5C7A80` 倾向 |
| Light Color | `(0.82, 0.91, 0.94)`（微调，仅当未启用温度时直接使用） | 与冷青灰同色系 |
| Intensity | `2.8 lux`（可调区间 `2.0–3.5`） | 若项目启用 Extend Default Luminance Range，取 `2.8`；未启用时等效 `2.8` 无量纲强度 |
| Light Source Angle | `8.0°` | 阴天软阴影边缘；跨版本属性名 `Light Source Angle` |
| Light Source Soft Angle | `2.0°` | 进一步软化，避免硬边 |
| Cast Shadows | `True` | 仅此主光投影 |
| Dynamic Shadow Distance MovableLight | `6000 cm` | 覆盖序章主视线，远景交给雾 |
| Shadow Bias / Slope Bias | `0.5` / `0.5` | 白盒大平面防自阴影条纹 |
| Contact Shadow Length | `0.06` | 脚底与道具接触感 |
| Indirect Lighting Intensity | `0.6` | 暗部保留墨色层次，不压成死黑 |
| Atmosphere Sun Light | `True`（`Atmosphere Sun Light Index = 0`） | 驱动 `SkyAtmosphere` |
| Volumetric Scattering Intensity | `0.25` | 低值，配合雾形成薄散射，**禁止光柱** |
| Affects World / Cast Volumetric Shadow | `True` / `False` | 避免白盒硬影割裂雾面 |

## 2. 天空与雾：SkyAtmosphere + ExponentialHeightFog

### 2.1 SkyAtmosphere（Actor）

| 属性 | 建议值 |
| --- | --- |
| Transform | `(0, 0, 0)`，Scale `(1, 1, 1)` |
| Rayleigh Scattering Scale | `0.0331`（默认） |
| Rayleigh Scattering | `(0.175, 0.410, 1.000)`（默认冷蓝青） |
| Mie Scattering Scale | `0.004`（阴天略增浑浊感） |
| Mie Absorption Scale | `0.00044` |
| Mie Anisotropy | `0.76` |
| Multi Scattering Factor | `1.0` |
| Sky Luminance Factor | `(0.78, 0.90, 0.92)`（压向天色冷青灰 `#5C7A80`） |
| Aerial Perspective View Distance Scale | `1.0` |
| Ground Albedo | `(0.25, 0.26, 0.25)` |
| Transform Mode | `Planet Top at Component Transform` |

### 2.2 ExponentialHeightFog（Actor，Volumetric Fog 开启）

| 属性 | 建议值 | 说明 |
| --- | --- | --- |
| Transform | `(0, 0, -100)` | 雾密度基准略低于 0 层地面 |
| Fog Density | `0.035` | 配合 Start Distance 使 3000–8000 cm 渐隐 |
| Fog Height Falloff | `0.20` | 烟雨沉在地面附近 |
| Fog Inscattering Color | `#9AA3A3`（远景雾灰） | 主雾色 |
| Directional Inscattering Color | `#5C7A80`（天色冷青灰） | 逆光方向轻微偏冷 |
| Directional Inscattering Exponent | `4.0` | 不形成明显太阳盘 |
| Directional Inscattering Start Distance | `1500 cm` | 近景不染色 |
| Start Distance | `300 cm` | 近身清晰，保证交互物可读 |
| Fog Max Opacity | `0.85` | 完全压软断坡外缘，但不糊成白墙 |
| Volumetric Fog | `True` | 必开 |
| Volumetric Fog Scattering Distribution | `0.20` | 各向同性偏散射，无定向光柱 |
| Volumetric Fog Albedo | `#9AA3A3` | 与雾色一致 |
| Volumetric Fog Extinction Scale | `0.80` | 轻雾，不糊战斗判读 |
| Volumetric Fog View Distance | `8000 cm`（部分小版本属性名 `Volumetric Fog Distance`） | 视距上界 8000 cm |
| Second Fog Data: Fog Density | `0.012` | 第二层低空湿雾 |
| Second Fog Data: Fog Height Falloff | `0.05` | 铺展更平 |
| Second Fog Data: Fog Height Offset | `-150 cm` | 压在坡下与酒糟池低洼处 |
| Second Fog Data: Fog Inscattering Color | `#9AA3A3` | 与主雾同色 |

**封路口径**：第一段 `X=-280`、`Y=±880/±1250` 的断坡下切到 `Z≈-330`，`Start Distance 300 cm` + `Fog Max Opacity 0.85` + `8000 cm` 体积雾视距使坡下彻底不可见；**不摆任何空气墙 / BlockingVolume**。

## 3. 局部 PointLight（半径 ≤ 900 cm，严禁光柱）

| 名称 | 世界坐标 (X,Y,Z) cm | 色值 / 色温 | Intensity | Attenuation Radius | Source Radius / Soft | Volumetric Scattering Intensity | Cast Shadows | 说明 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `PL_Arch_Lantern_RightWarm` | `(6470, 280, 340)` | `#C48A3A` / `2700 K` | `180 cd` | `600 cm` | `18 cm` / `24 cm` | `0.05` | `False` | 牌坊右灯笼（玩家右侧 `+Y`），暖黄微光 |
| `PL_Arch_Lantern_LeftBrokenRed` | `(6470, -280, 340)` | `#8C2F32` / `1800 K` | `25 cd` | `220 cm` | `14 cm` / `18 cm` | `0.00` | `False` | 牌坊左灯笼纸面破洞，无火光却发暗红光 |
| `PL_ZaojiPool_Glow` | `(9600, 0, -78)` | `#C48A3A` / `2400 K` | `120 cd` | `850 cm` | `120 cm` / `160 cm` | `0.12` | `False` | 酒糟池液面微光，靠近可见冒泡 |

统一组件属性：`Intensity Units = Candelas`、`Use Inverse Squared Falloff = True`、`Cast Volumetric Shadow = False`、`Max Draw Distance = 2000 cm`。

**硬约束**：序章仅上述 3 盏 PointLight；不新增 `SpotLight`、不设 `RectLight` 光幕、不启用 Light Shaft Bloom / Light Shaft Occlusion、所有局部灯 `Attenuation Radius ≤ 900 cm`、`Volumetric Scattering Intensity ≤ 0.12`。

## 4. PostProcessVolume（Unbound = True，全序章统一）

| 分组 | 属性 | 建议值 |
| --- | --- | --- |
| 基础 | `bUnbound` / `Priority` | `True` / `10` |
| 曝光 | `Auto Exposure Method` | `Histogram`（或 `Manual`） |
| 曝光 | `Auto Exposure Min Brightness` / `Max Brightness` | `1.0` / `1.0`（等效固定曝光，避免断坡→村口忽明忽暗；若启用 EV100 口径则 Min/Max EV100 均 `0.0`） |
| 曝光 | `Auto Exposure Bias` | `0.0` |
| 暗角 | `Vignette Intensity` | **`0.35`**（轻暗角，硬性要求值） |
| 景深 | `Depth of Field Focal Distance` | `4500 cm` |
| 景深 | `Depth of Field Focal Region` | `3500 cm` |
| 景深 | `Depth of Field Near Transition Region` | `800 cm` |
| 景深 | `Depth of Field Far Transition Region` | `3000 cm` |
| 景深 | `Depth of Field Scale` | `0.20`（极轻远景景深，近景与战斗区保持清晰） |
| 景深 | `Depth of Field Max Bokeh Size` | `4` |
| 色彩 | `Color Grading LUT` | 统一 LUT：`/Game/Art/LUT/LUT_Xun_InkWash`（本轮不创建资产；导入前用下方近似值） |
| 色彩 | 近似参数（LUT 到位前） | `Color Saturation = 0.82`、`Color Contrast = 1.04`、`Color Gamma = 1.00`、`Color Temperature = 6200 K` |
| 泛光 | `Bloom Intensity` / `Bloom Threshold` | `0.15` / `1.5`（灯笼不刺眼） |
| AO | `Ambient Occlusion Intensity` / `Radius` | `0.45` / `120 cm` |
| 动态模糊 | `Motion Blur Amount` | `0.15` |
| 胶片颗粒 | `Film Grain Intensity` | `0.08`（轻宣纸颗粒感） |
| 描边 | `Weighted Blendables / Post Process Material` | **留空**：Demo 阶段禁用重度全屏水墨描边，避免边缘糊掉影响战斗可读性（§4.2） |

## 5. MetaSound 环境音 4 层衰减表

全部音频资产路径规划在 `/Game/Audio/Ambience/` 与 `/Game/Audio/SFX/`。音量、衰减半径、随机间隔均作为 MetaSound Graph 参数暴露，并由 DataTable 配置读取，**不在蓝图节点里写死数值**（§7.6）。

| 层 | 资产名 | 播放方式 | 空间化 | 位置 (X,Y,Z) cm | 衰减半径 | 衰减曲线 | Gain | 滤波 / 参数 | 覆盖范围 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| L1 远风 | `MS_Amb_L1_FarWind` | Loop | 2D（非空间化） | 跟随相机 | 无 | 无 | `-18 dB` | LowPass `900 Hz`；Reverb Wet `0.15`；风声随机调制 `0.02–0.05 Hz` | 序章全程，含断坡外远风 |
| L2 虫鸣 / 远鸦 | `MS_Amb_L2_InsectsCrow` | Loop + 随机单发 | 2D（远鸦可 3D 随机偏移） | 跟随相机 / 树冠附近 | 无（远鸦 `3000 cm`） | 无 / 线性 | `-24 dB`（虫鸣）、`-20 dB`（远鸦） | 虫鸣带通 `1800–4200 Hz`；远鸦触发间隔 `6–14 s` 随机 | 第一段中后段至第二段老槐树 |
| L3 踩湿泥 / 枯叶 | `MS_SFX_L3_FootstepMudLeaf` | OneShot（角色脚步 Notify 触发） | 3D | 角色脚底 | `600 cm` | Logarithmic（近场清晰、600 cm 归零） | `-12 dB` | 按地面材质切换变体：湿泥（S1）、木板/枯叶（S2）、土坪/碎纸（S3）；随机音高 `0.94–1.06` | 序章全程 |
| L4 酒糟池冒泡 | `MS_Amb_L4_ZaojiBubble` | Loop | 3D 空间化 | `(9600, 0, -78)` | **`1200 cm`**（硬性） | Inverse Squared / 线性淡入 | `-14 dB` | LowPass `1400 Hz`；气泡间隔 `0.4–1.8 s` 随机；进入 1200 cm 渐入 | 第三段酒糟池近场 |

补充单发（§4.2 环境叙事）：`MS_SFX_WakeWineSlosh`，在 `Xun_PlayerStart_Wake (200, 0, 92)` 苏醒演出时播放 1 次，极轻酒液晃动声，`-20 dB`、时长 `1.5 s`、2D、无衰减。

### 5.1 混音与性能口径

| 项 | 口径 |
| --- | --- |
| 总线 | `Bus_Ambience`（L1/L2/L4）、`Bus_SFX`（L3 + 苏醒单发）；`Bus_Ambience` 总增益 `-6 dB` |
| 优先级 | L3 脚步 > L4 冒泡 > L2 虫鸣/远鸦 > L1 远风 |
| 并发上限 | L1/L2/L4 各 1 个实例；L3 最多 4 个并发实例 |
| 淡入淡出 | 层级切换 `0.8 s` 线性淡变；L4 按距离在 `1200 cm` 内自动淡入 |
| 跨版本实现 | `MetaSoundSource` 资产（UE 5.5–5.9 通用），使用 `Wave Player → Gain → Biquad Filter → Attenuation → Output` 标准节点，不依赖 5.9 独有节点 |

## 6. 与白盒坐标的联动核对

| 白盒位置 | 对应灯光 / 声音 |
| --- | --- |
| 第一段断坡 `X=-280, Y=±880` | `DirectionalLight` 低角度冷光 + `ExponentialHeightFog` 3000–8000 cm 视距封路；无空气墙 |
| 牌坊右灯笼 `(6470, 280, 340)` | `PL_Arch_Lantern_RightWarm`，`#C48A3A`，600 cm |
| 牌坊左灯笼 `(6470, -280, 340)` | `PL_Arch_Lantern_LeftBrokenRed`，`#8C2F32`，220 cm，暗红无火光 |
| 酒糟池 `(9600, 0, -78)` | `PL_ZaojiPool_Glow`，`#C48A3A`，850 cm + `MS_Amb_L4_ZaojiBubble` 1200 cm 衰减 |
| 老槐树 `(5500, -320, 0)` | L2 虫鸣/远鸦在树冠附近随机偏移 |
| 祠堂抬高平台 `(10950, 0, 112)` | 仅受主光与雾影响，不新增补光，保持飞檐剪影 |

## 7. 编辑器手动落地步骤（不代建二进制资产）

1. 打开 `D:\XunProject\XunProject.uproject`，进序章白盒关卡（或先运行 `Docs/Scripts/build_prologue_blockout.py`）。
2. 拖入 1 盏 `DirectionalLight`，按 §1 设置 Temperature 7200 K、Intensity 2.8、Pitch -18°/Yaw 35°、Source Angle 8°、Atmosphere Sun Light = True、Volumetric Scattering Intensity 0.25。
3. 拖入 `SkyAtmosphere` 与 `ExponentialHeightFog`，按 §2 设置；确认 `Volumetric Fog = True`、`Fog Inscattering Color = #9AA3A3`、`Volumetric Fog View Distance = 8000 cm`。
4. 拖入 3 盏 `PointLight` 到 §3 坐标，按表设置色值、强度、半径与 `Volumetric Scattering Intensity`；确认无 `SpotLight`。
5. 拖入 `PostProcessVolume`，勾 `Unbound`，按 §4 设置轻暗角 0.35、极轻景深、统一 LUT 占位；`Weighted Blendables` 保持空。
6. 在 Content Browser 建立 `/Game/Audio/Ambience`、`/Game/Audio/SFX`，按 §5 创建 4 个 MetaSound Source + 1 个苏醒单发，参数为实例可暴露字段；接入时由数据表读取数值。
7. 保存关卡到 `/Game/Maps/L_Ch01_PrologueBlockout`（建议按 §7.6 拆 Sublevel：`L_Ch01_Prologue_Blockout`、`L_Ch01_Prologue_Lighting`、`L_Ch01_Prologue_Audio`）。

## 8. 自检表

| 检查项 | 结果 |
| --- | --- |
| 仅 1 盏冷色低角度 DirectionalLight，无第二盏主光 | 通过 |
| Volumetric Fog 开启，视距 3000–8000 cm，无空气墙 | 通过 |
| 局部 PointLight 半径全部 ≤ 900 cm，无 SpotLight / 光柱 | 通过 |
| 轻暗角 Intensity 0.35、轻远景景深、统一 LUT、禁用重度描边 | 通过 |
| MetaSound 4 层齐全，L4 衰减 1200 cm | 通过 |
| 色板与 §4.2 六色一致，无纯黑恐怖风与刺眼亮黄 | 通过 |
