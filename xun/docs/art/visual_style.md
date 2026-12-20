# 《醺》v0.2 美术风格规范（Visual Style Guide）

> 归属：`art`（美术素材代理）｜生成脚本：`tools/art/`｜素材目录：`assets/art/`
> 配套台账见 [asset_ledger.md](asset_ledger.md)；协作契约见 `docs/architecture/contracts_visual.md`。
> 本文与契约冲突时，以契约为准。

## 1. 一句话风格

**「旧、湿、暗、克制」的俯视角像素 + 水墨 HD-2D**：冷青灰打底、墨黑压边、鎏金点睛、酒红只给危险与酒，灯火用暖橙少量提亮；每个画面至少三层（底纹 / 结构 / 点缀），杜绝大面积纯色。

## 2. 色板

### 2.1 六色骨架（计划书 10.1，不可替换）

| 名称 | 色值 | 用途 |
| --- | --- | --- |
| 墨黑 INK | `#141414` | 描边、背景、UI 底、暗角 |
| 冷青灰 TEAL | `#5C7A80` | 场景主色、石板、灵力条、系统光屏 |
| 月白 MOON | `#E8E4D8` | 高光、文字、受光缘、雪/纸 |
| 酒红 WINE | `#8C2F32` | 危险、血条、酒、灯笼、规则违背 |
| 鎏金 GOLD | `#B08D57` | UI 边、标题、重要按钮、金属饰件 |
| 雾灰 MIST | `#9AA3A3` | 雾、远景、未探索、次级文字 |

### 2.2 辅助三色（允许少量扩展）

| 名称 | 色值 | 用途 |
| --- | --- | --- |
| 暗竹绿 BAMBOO | `#2E4A3C` | 草、苔、树冠暗部、竹编 |
| 酒糟金 DREG | `#C9A14A` | 酒糟、纸符、封条、灯火高光 |
| 灯火暖橙 LAMP | `#E0A458` | 灯笼、窗内暖光、炊烟暖调、光晕 |

### 2.3 同色系明暗阶（由暗到亮，脚本内常量）

- 墨黑：`#08090A → #141414 → #24292B → #3B4346 → #4C5659`
- 冷青灰：`#101C1F → #213B40 → #3A6069 → #5C7A80 → #93ADB2 → #B9CBCE`
- 月白：`#5A5850 → #949085 → #D2CEC2 → #E8E4D8 → #F6F3EA`
- 酒红：`#230C0E → #4B171A → #78262A → #8C2F32 → #B84142 → #DA7C74`
- 鎏金：`#2C2114 → #6F542E → #B08D57 → #C9A14A → #F0D9A6`
- 雾灰：`#3A4143 → #6F797A → #9AA3A3 → #D0D6D6`
- 暗竹绿：`#0A1510 → #16261F → #2E4A3C → #587F66 → #A3C0A4`
- 灯火暖橙：`#3A2210 → #845026 → #C07F3D → #E0A458 → #F2C77A`
- 皮肤：`#55382C → #8A6552 → #C89A7C → #E8C8AA`
- 旧木：`#14100C → #2A2018 → #463426 → #82603F → #9A744C`

所有贴图用同一批色阶取色，**不要引入色板外的高饱和色**（饱和度上限约等于酒红 / 灯火橙）。

## 3. 像素规范

| 项目 | 约定 |
| --- | --- |
| 像素基准 | 世界 1 格 = 32px（大世界相机 zoom 3，屏幕上 1 像素 = 3 屏幕像素） |
| 主角精灵 | 4 向 × 4 帧行走，**每格 64×80**，图集 256×80（4 列 × 1 行）；另附 idle / attack 各 4 帧同规格 |
| 主角落地 | 格内水平居中 x≈32，**脚底基线 y≈76**；图内不含投影，由运行时在脚下绘制椭圆影（建议半径 14×5、alpha 0.35） |
| NPC | 单帧 64×80，脚底 y≈75–76，水平居中 x≈32 |
| 普通敌人 | 单帧 64×80（假人/藕鬼/借皮客/哭丧傀） |
| 精英 / 特殊 | `enemy_strawking.png` 96×112，脚底 y≈107，水平居中 x≈48 |
| 地砖 | 128×128 无缝平铺（四周环绕采样）；`water_ripple.png` 256×256 无缝 |
| 物件 | 透明底 RGBA，自带 1px 墨黑外描边 + 烘焙好的地面投影；锚点见台账 |
| 比例 | 正常比例不 Q 版：头身比约 1:3.2（主角约 52px 高：头 19px + 身 33px），肩宽 20px、下摆宽 28px |

### 3.1 描边与明暗

- **外描边**：所有角色/物件最外圈统一 1px 墨黑 `#08090A`（`Pix.outline(INK)`），保证在任何地面色上轮廓可读。
- **光源**：统一来自**左上方**。左侧 / 左肩 / 鼻梁受高光，右侧 / 下摆内侧 / 檐下压暗。
- **三阶明暗**：每个体块至少「暗面 + 中间色 + 受光面」，再加 1px 的点状高光（发丝、金属、釉面）。
- **不抗锯齿**：Sprite 用硬边像素（NEAREST 过滤，项目默认 `default_texture_filter=0` 已满足）；水墨/UI 材质允许抗锯齿与柔光。
- **图内不画影子**（角色类），物件类把投影画在贴图里但保持低对比（alpha ≤ 0.5）。

## 4. 水墨 / UI 材质规范

- **漆器面板**（`panel_ink.png` / `panel_gold_frame.png`）：96×96 九宫格，四边留边 **32px**；深墨底 `#1B1A18→#111112` 竖向渐变 + 细颗粒，外黑线 1px → 暗金 1px → 主金线 1px → 内细金线（距边 6px），四角 L 形回纹 + 金珠，顶边高光，四周内阴影 8px。中心区均匀可拉伸。
- **按钮**（`button_normal/hover/pressed.png`）：64×64 九宫格，留边 **16px**；normal 墨漆 `#23211E→#121211` + 金线 `#B08D57`；hover 暖底 `#33291C→#1A1510` + 亮金线 `#F0D9A6` + 柔光；pressed 金底 `#DDBB78→#9A7A44` + 深边（**文字用墨色**）。
- **暗角** `vignette.png` 512×512：中心透明，半径 >0.52 起渐暗，四角最重（alpha ≈ 0.92），叠在 HUD 之上 / 氛围层使用均可。
- **宣纸** `paper_note.png` 128×128 无缝：`#BEB394→#E6DFC9` 噪声底 + 纤维 + 淡旧渍。
- **墨迹** `title_ink.png` 640×260：起笔重、行笔弧、收笔枯的飞白横掠，纯黑可由 `modulate` 调成月白 / 鎏金 / 酒红；`ink_swash_1..3.png` 512×96 为更简的横向飞白条。
- **图标** 48×48：统一墨色圆角牌（2..45）+ 暗金外线 + 鎏金内线 + 顶部弧形高光；图案 3–4 色，酒红仅作点缀。已出：`gourd/heart/sword/wine_jar/scroll/lock/moon`。
- **菜单关键图** `keyart/menu_ink.png` 1920×1080 RGB：左侧 0–820px 为标题/按钮区（压暗留白，只放远山淡影），右上 `x≈1280,y≈250` 冷月，中景层叠远山 + 古村屋脊 + 塔 + 石拱桥 + 小舟灯，下半湖面含月光柱，右下 `x≈1436` 酒葫芦（高约 420px）与波纹倒影、酒气、萤光；四周暗角 0.66 + 边压 0.30。

## 5. 字体（运行时加载，不打包）

由 `UiTheme` 负责：`UiTheme.font_title()` → 行楷 `C:/Windows/Fonts/STXINGKA.TTF`，正文 `UiTheme.font_body()` → 楷体 `STKAITI.TTF`，回退 `simkai.ttf` → `STSONG.TTF` → `simsun.ttc` → `ThemeDB.fallback_font`。
**素材脚本不把字体烘焙进 PNG**（牌匾「祠堂」等字样除外，已在生成时用系统行楷绘制进贴图）。

## 6. 各素材用法建议

### 6.1 地砖（`assets/art/tiles/`）

| 文件 | 尺寸 | 用法 |
| --- | --- | --- |
| `ground_dirt_a.png` | 128×128 无缝 | 大世界默认夯土地面（带暖土斑、碎石、干裂、草簇、小白花） |
| `ground_mud_a.png` | 128×128 无缝 | 酒糟池周边湿泥、田埂泥路（带脚印窝、车辙暗坑） |
| `ground_grass_a.png` | 128×128 无缝 | 田埂/荒地草皮（密草叶、草簇、泥斑、白/金小花） |
| `ground_moss_a.png` | 128×128 无缝 | 祠堂、枯井、老槐树根部、墙角的苔地 |
| `ground_stone_a.png` | 128×128 无缝 | 村道青石板（错缝大石板 + 凿痕 + 缝内青苔 + 落叶） |
| `water_ripple.png` | 256×256 无缝 | 酒糟池水面 / 倒影底，可叠 `pool_edge.png` 透明中心；配合缓慢流动的 UV 偏移 |

使用：`draw_texture_rect(tex, rect, true)`（tiled）或 `CanvasItem` 材质；因项目像素过滤为 NEAREST，128 贴图在 zoom 3 下每 tile 像素 = 3 屏幕像素，观感与角色一致。可在同一区域混铺 2 种地砖并叠 0.2–0.4 alpha 的污染/苔斑做过渡。

### 6.2 场景物件（`assets/art/props/`，锚点即贴图内对齐点）

| 文件 | 尺寸 | 锚点（对齐到世界坐标 foot） | 说明 |
| --- | --- | --- | --- |
| `house_hall.png` | 416×240 | (208, 224) | 祠堂：重檐歇山、斗拱、匾额「祠堂」金漆字、双灯笼（暖光）、红柱、石阶、砖裙 |
| `house_a.png` | 256×192 | (128, 176) | 旧屋 A：暖窗 + 亮灯、右侧披屋与酒坛、烟囱炊烟 |
| `house_b.png` | 256×192 | (128, 176) | 旧屋 B：冷窗 + 破窗格、黄纸告示、屋后枯树 |
| `house_c.png` | 256×192 | (128, 176) | 旧屋 C：双暖窗、门口草帘、烟囱炊烟 |
| `house_d.png` | 256×192 | (128, 176) | 旧屋 D：斜屋脊、披屋、檐下干货束、枯树 |
| `shrine.png` | 160×128 | (80, 112) | 土地庙：翘檐、石台、香炉三炷香（暖光晕）、红布条、牌位、青苔 |
| `well.png` | 144×144 | (72, 104) | 枯井：石井栏、辘轳木架、摇把、断绳、悬空破桶、井台石、青苔 |
| `tree_huai.png` | 352×352 | (176, 304) | 老槐树：虬干、树洞（含红布包）、树瘤、树根、多团树冠、7 条红布符、光斑 |
| `pool_edge.png` | 400×300 | (200, 150) | 酒糟池池沿：石砌椭圆沿（内椭圆挖透明可叠水面）、木栈桥、酒旗「酒」、酒坛堆 |
| `scarecrow.png` | 64×96 | (32, 88) | 田埂假人（像素稻草人：斗笠、麻布头、缝线眼、破衣、草臂） |
| `note_scroll.png` | 48×48 | 中心 | 纸条：卷轴木杆、泛黄纸、小楷字迹、朱砂印、卷角 |
| `lantern.png` | 48×64 | 顶心 (24, 6) | 红灯笼：金盖、暖光透纸、骨架、流苏 |
| `jar_wine.png` | 80×96 | 脚点居中 (40, 88) | 酒坛：陶坛、红布封口、麻绳、黄纸「酒」封条、釉光、裂纹 |
| `basket.png` | 72×64 | 脚点居中 (36, 58) | 竹篓：竹编纹、提手绳、篓中葫芦与布卷 |
| `stump.png` | 128×96 | 脚点居中 (64, 84) | 枯树桩：断面年轮、裂心、根部、树舌、青苔 |

注意：物件贴图**已烘焙地面投影与外描边**，world 直接画即可，不必再叠椭圆影；`tree_huai` 树冠下沿约 y≈236，标签建议放在脚点 y+42 以下。

### 6.3 角色与敌人（`assets/art/chars/`）

- 主角：`hero_{down,up,left,right}.png`（行走 4 帧，256×80）；`hero_*_idle.png`（待机呼吸 4 帧）；`hero_*_attack.png`（挥砍：前摇/出手/收势，左向为右向镜像）。加载方式用 `Texture2D` + `AtlasTexture`/`draw_texture_rect_region` 切 64×80 格；中间帧建议 0.14–0.18s 切换，待机 0.35s。
- 精灵设计要点：暗青旧袍（`#213B40/#3A6069`）交领月白内衬 + 金线缘 + 腰后补丁 + 酒红腰带金扣 + 左腰斜挂剑鞘（木褐 + 鎏金鞘尾）+ 右腰金葫芦（红绳结） + 发髻红带 + 鬓发 + 面部眉眼。行走帧上下起伏 1px、袖摆/葫芦 1px 摆动。
- NPC：`npc_chen.png`（老村长：灰须、布巾、深褐袍、拐杖红穗）、`npc_ashou.png`（诡异小孩：短褐、红肚兜纹、大黑眼冷青反光、手举小纸人、赤足布鞋）、`npc_baiwu.png`（外来客：冷灰青披风、背斗笠、行囊卷轴、冷白脸、旧疤）、`npc_qingyang.png`（游方道人：月白道袍、太极纹、金道冠、拂尘）、`npc_laozhou.png`（货郎：斗笠、挑担两篓货物、拨浪鼓、小酒葫芦）。
- 敌人：`enemy_scarecrow.png`（稻草假人：十字木架、麻布头缝线眼、破斗笠、红纸符、草束臂）、`enemy_strawking.png`（稻草王 96×112：高桩身、三只红眼、裂口露草、多张红纸符、草冠破斗笠、木叉、红布条）、`enemy_lotus.png`（藕鬼：藕节躯干四肢、莲蓬头七孔微光、残荷叶裙、枯荷、滴泥水）、`enemy_skinchanger.png`（借皮客：人皮大氅带缝合线与人脸空洞、低斗笠、冷光细缝眼、缝嘴、镶皮镜、长指）、`enemy_crier.png`（哭丧傀：白麻孝服、木偶关节、纸扎手、高孝帽垂麻布、纸面具裂痕、红泪空洞眼、纸钱串、哭丧棒）。

### 6.4 UI（`assets/art/ui/`）

- `panel_ink.png` × `panel_gold_frame.png` → `StyleBoxTexture` 于 `UiTheme.make_decor_panel`（margin 32）。
- `button_normal/hover/pressed.png` → `UiTheme.style_button`（margin 16）；三张必须同时存在才启用。
- `vignette.png` → `UiTheme.vignette_texture()`，建议 TextureRect `expand_mode=IGNORE_SIZE, stretch_mode=SCALE` 全屏拉伸。
- `paper_note.png` → 任务追踪/Toast/纸条的平铺底或 `StyleBoxTexture`（margin 16）。
- `title_ink.png` → 主菜单标题后景（`TitleInk` 类可替换绘制或用 `texture` + `modulate`）；`ink_swash_*.png` → 分隔条 / 转场 / 页签底。

## 7. 生成与复现

```powershell
$py='C:\Users\TDavid\.qurwork-desktop-dsh\dsh-runtimes\qurwork-primary-runtime\dependencies\python\python.exe'
cd D:\文档\游戏文件\游戏骨架\xun
& $py tools/art/gen_tiles.py      # tiles/
& $py tools/art/gen_hero.py       # chars/hero_*
& $py tools/art/gen_chars.py      # chars/npc_*, enemy_*
& $py tools/art/gen_props.py      # props/（可加参数 house|shrine|well|tree|pool|small）
& $py tools/art/gen_ui.py         # ui/
& $py tools/art/gen_keyart.py     # keyart/
```

- 全部脚本固定随机种子（numpy `default_rng(seed)` / `random.Random(seed)`），**重复运行逐字节一致**。
- 依赖：Pillow 12.3、numpy 2.3.5（捆绑 Python 已装）；不联网、不读外部素材。
- 公共色板 / 像素画布 / 周期噪声 / 轮廓算法在 `tools/art/artlib.py`。
- 生成后执行 `godot --headless --path xun --import`，退出码 0、无报错即合规。

## 8. 许可

全部素材为**项目内自制、程序生成**，随项目以 CC0 式自制条款提供；不包含任何第三方图片、字体文件或 AI 生成图。牌匾与封条上的汉字由系统楷体/行楷在生成时栅格化进贴图（仅作为图形笔画使用）。
