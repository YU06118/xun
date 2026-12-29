# 《醺》UE5 序章三段式白盒搭建表（M0/M1 第 1 轮）

- 工程：`D:\XunProject`（本机 UE 5.9，路径 `D:\UE5\UE_5.9`；仅用跨 UE5 小版本通用标准组件与 API）。
- 权威来源：`D:\文档\游戏文件\游戏计划书\Markdown文档\00_主文档\游戏计划书_v2.0_UE5版.md` §4.2「序章初始环境详细设计（三段式递进动线）」、§4.3、§4.5、§6.4（高度分层 cm）、§7.4（目录结构）、§7.5（渲染与美术统一规范）。
- 配套脚本：`D:\XunProject\Docs\Scripts\build_prologue_blockout.py`（0 注释，UE5 Python Editor Scripting，一键生成 146 个 StaticMeshActor + 1 个 PlayerStart）。
- 本轮只输出文本规范与 Python 摆放脚本；**未创建、未修改任何 `.uasset` / `.umap` 二进制资产**。

## 0. 全局坐标与摆放口径

| 项 | 约定 |
| --- | --- |
| 坐标系 | UE5 左手系：`+X` 前进（荒坡 → 木桥 → 村口 → 晒谷场 → 酒糟池 → 祠堂），`+Y` 玩家面向 `+X` 时的右手侧，`+Z` 向上。单位全部 **cm**。 |
| 旋转 | `FRotator(Pitch, Yaw, Roll)`，单位度；`Yaw=0` 面向 `+X`，`Yaw=90` 面向 `+Y`，`Yaw=180` 面向 `-X`。脚本用关键字参数 `unreal.Rotator(roll=..., pitch=..., yaw=...)` 避免位置参数歧义。 |
| 基准高度 | 0 层地面顶面 `Z=0`；1 层 `Z=56`；2 层 `Z=112`（对齐 §6.4 高度分层；高度带区间由 `/Game/Data/DT_HeightBands`（`HeightBandRow`，新增保留）提供）。 |
| 基础形状 | `/Engine/BasicShapes/Cube`（100×100×100）、`Cylinder`（直径 100 × 高 100）、`Plane`（100×100），轴心均在几何中心；`ActorScale3D = 目标尺寸 / 100`。 |
| 段原点 | S1 村外荒坡 `(0, 0, 0)`；S2 木桥与村口 `(3500, 0, 0)`；S3 晒谷场外缘与酒糟池 `(6700, 0, 0)`。表中「偏移」为相对段原点中心坐标，「世界」为绝对世界坐标。 |
| 色板 | 主色严格取 §4.2 六色：`#5C7A80` 天色冷青灰、`#9AA3A3` 远景雾灰、`#141414` 暗部墨黑、`#C48A3A` 暖黄灯笼/酒糟池微光、`#8C2F32` 酒红危险与纸条、`#E8DEC8` 宣纸底。派生色仅调整明度/微暖：`#3C4A4C`（冷青灰暗阶·地面）、`#6B6A63`（雾灰暖阶·土坪）、`#2A2724`（墨黑提亮·木石）、`#D8CEB8`（宣纸暗阶·旧纸）。不引入纯黑恐怖风与刺眼亮黄光柱。 |
| 封路规则 | **严禁空气墙 / BlockingVolume / 不可见边界盒**。第一段背后与两侧用下切断坡（倾角 25° + 二次下切 40°，落差超过角色可跨越高度）+ `ExponentialHeightFog` 压软远景边界；越界兜底由 `WorldSettings KillZ` 处理，玩家视野内不出现硬墙。 |
| 流程门禁 | 不摆任何自动触发盒。田埂假人A 走 `DT_Monsters` → `Monster_Ch1_FieldDummyA`（`bFInteractInvincibleGate = True`），仅按 F 激活；酒糟池绑系统点仅按 F 触发菸劇首次开口与选角。 |

## 1. 动线总览与段原点

```text
X=0        S1 荒坡 1200(Y) × 3500(X)         X=3500
  [PlayerStart(200,0,92)] [雅咪(320,110,0)]      │
                                                 ▼
X=3500     S2 木桥 400(Y) × 1400(X)          X=4900
           → 村口土坪 Ø1800 中心(5800,0,0)      │
           → 木牌坊 X=6500 / 告示板(6250,520)   │
                                                 ▼
X=6700     S3 核心坪 4000(Y) × 4500(X)       X=11200
  右(+Y)晒谷场与失忆村民 ｜ 左(-Y)篱笆田埂+田埂假人A
  正前低洼酒糟池 Ø900 中心(9600,0) ｜ 抬高 112 cm 祠堂飞檐 X=10700..11200
```

- 全程仅慢走 `220 cm/s`（`EPrologueState::Unbound`），动线长度约 112 m，按 §4.2 总步行 3–8 分钟、无教学弹窗。
- 第一段宽 1200 cm × 长 3500 cm；第二段桥宽 400 cm × 长 1400 cm、土坪直径 1800 cm；第三段核心坪宽（Y）4000 cm × 长（X）4500 cm。

## 2. 第一段：村外荒坡（苏醒点）

- 段原点 `(0, 0, 0)`；地面 `X=0..3500`、`Y=-600..+600`，顶面 `Z=0`。
- 玩家苏醒点 `Xun_PlayerStart_Wake`：世界 `(200, 0, 92)`，`Yaw=0`（面朝 `+X` 前方）。

| 白盒名 | 基础几何体 | 尺寸 X×Y×Z (cm) | 段原点偏移 (X,Y,Z) | 世界坐标 (X,Y,Z) | 旋转 (P,Y,R)° | 色板 | FolderPath |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `Xun_S1_Ground` | Cube | 3500×1200×60 | (1750, 0, -30) | (1750, 0, -30) | (0, 0, 0) | `#3C4A4C` | `01_SegmentA_WakeSlope` |
| `Xun_S1_BackDropSlope` | Plane | 600×1200×1 | (-280, 0, -145) | (-280, 0, -145) | (25, 0, 0) | `#3C4A4C` | `01_SegmentA_WakeSlope` |
| `Xun_S1_LeftDropSlope` | Plane | 3500×600×1 | (1750, -880, -145) | (1750, -880, -145) | (0, 0, 25) | `#3C4A4C` | `01_SegmentA_WakeSlope` |
| `Xun_S1_RightDropSlope` | Plane | 3500×600×1 | (1750, 880, -145) | (1750, 880, -145) | (0, 0, -25) | `#3C4A4C` | `01_SegmentA_WakeSlope` |
| `Xun_S1_LeftDropLower` | Plane | 3500×500×1 | (1750, -1250, -330) | (1750, -1250, -330) | (0, 0, 40) | `#141414` | `01_SegmentA_WakeSlope` |
| `Xun_S1_RightDropLower` | Plane | 3500×500×1 | (1750, 1250, -330) | (1750, 1250, -330) | (0, 0, -40) | `#141414` | `01_SegmentA_WakeSlope` |
| `Xun_S1_BrokenStele` | Cube | 36×110×180 | (620, -260, 50) | (620, -260, 50) | (0, 12, 8) | `#9AA3A3` | `01_SegmentA_WakeSlope/Props` |
| `Xun_S1_SteleScratch` | Cube | 2×28×60 | (602, -260, 52) | (602, -260, 52) | (0, 12, 8) | `#141414` | `01_SegmentA_WakeSlope/Props` |
| `Xun_S1_LeanLampPost` | Cylinder | Ø26×240 | (1150, 330, 110) | (1150, 330, 110) | (0, -18, 10) | `#2A2724` | `01_SegmentA_WakeSlope/Props` |
| `Xun_S1_LampHead` | Cube | 40×40×30 | (1175, 360, 225) | (1175, 360, 225) | (0, -18, 10) | `#141414` | `01_SegmentA_WakeSlope/Props` |
| `Xun_S1_BowlBase` | Cylinder | Ø18×4 | (1550, -120, 2) | (1550, -120, 2) | (0, 0, 0) | `#E8DEC8` | `01_SegmentA_WakeSlope/Props` |
| `Xun_S1_BowlShard_01` | Cube | 12×8×2 | (1575, -145, 1) | (1575, -145, 1) | (0, 20, 0) | `#E8DEC8` | `01_SegmentA_WakeSlope/Props` |
| `Xun_S1_BowlShard_02` | Cube | 12×8×2 | (1525, -155, 1) | (1525, -155, 1) | (0, -35, 0) | `#E8DEC8` | `01_SegmentA_WakeSlope/Props` |
| `Xun_S1_BowlShard_03` | Cube | 10×7×2 | (1580, -95, 1) | (1580, -95, 1) | (0, 70, 0) | `#E8DEC8` | `01_SegmentA_WakeSlope/Props` |
| `Xun_S1_BowlShard_04` | Cube | 9×7×2 | (1530, -88, 1) | (1530, -88, 1) | (0, -10, 0) | `#E8DEC8` | `01_SegmentA_WakeSlope/Props` |
| `Xun_S1_ClothPole` | Cylinder | Ø8×150 | (2050, 430, 75) | (2050, 430, 75) | (0, 0, 6) | `#2A2724` | `01_SegmentA_WakeSlope/Props` |
| `Xun_S1_WhiteClothStrip` | Plane | 65×10×1 | (2040, 466, 110) | (2040, 466, 110) | (90, 35, 0) | `#E8DEC8` | `01_SegmentA_WakeSlope/Props` |

- 断坡说明：`BackDropSlope` 向 `-X` 下倾 25°；`LeftDropSlope` 向 `-Y` 下倾 25°、`RightDropSlope` 向 `+Y` 下倾 25°；外侧 `LeftDropLower` / `RightDropLower` 再下倾 40° 至 `Z≈-330`，与 `ExponentialHeightFog` 组合封路。**不放置任何空气墙**。
- 环境叙事：半埋破石碑背面 `-X` 面有被泥盖住的旧划痕（`S1_SteleScratch`）；残灯柱熄灭无光源；旧白布条取宣纸色 `#E8DEC8` 随风晃。

### 2.1 湿泥脚印串（14 对 = 28 块）

| 项 | 参数 |
| --- | --- |
| 白盒名 | `Xun_S1_Footprint_L_01`…`_14`、`Xun_S1_Footprint_R_01`…`_14` |
| 几何体 / 尺寸 | Cube，`26×12×1 cm`，色板 `#141414` |
| 段原点偏移公式 | 左脚 `X = 250 + 225×i`、`Y = -14`、`Z = 0.6`；右脚 `X = 350 + 225×i`、`Y = +14`、`Z = 0.6`；`i = 0..13` |
| 首 / 末位置 | 首对 `(250, -14, 0.6)` / `(350, 14, 0.6)`；末对 `(3175, -14, 0.6)` / `(3275, 14, 0.6)` |
| 朝向 | 左脚 `Yaw = +4°`（偶数 i）/ `-4°`（奇数 i），右脚取反；整体直指前方 `+X` 木桥 |
| FolderPath | `01_SegmentA_WakeSlope/Footprints` |

## 3. 第二段：木桥与村口老槐树

- 段原点 `(3500, 0, 0)`。桥 `X=3500..4900`、`Y=-200..+200`、桥面顶 `Z=0`；土坪中心 `(5800, 0, 0)`、直径 1800 cm、顶 `Z=0`。
- 左右判定：玩家沿 `+X` 行进时 **左侧 = `-Y`，右侧 = `+Y`**；牌坊左侧破洞红灯笼在 `Y=-280`。

| 白盒名 | 基础几何体 | 尺寸 X×Y×Z (cm) | 段原点偏移 (X,Y,Z) | 世界坐标 (X,Y,Z) | 旋转 (P,Y,R)° | 色板 | FolderPath |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `Xun_S2_BridgeDeck` | Cube | 1400×400×20 | (700, 0, -10) | (4200, 0, -10) | (0, 0, 0) | `#2A2724` | `02_SegmentB_BridgeArchway` |
| `Xun_S2_BridgeRail_L` | Cube | 1400×12×45 | (700, -194, 32.5) | (4200, -194, 32.5) | (0, 0, 0) | `#2A2724` | `02_SegmentB_BridgeArchway` |
| `Xun_S2_BridgeRail_R` | Cube | 1400×12×45 | (700, 194, 32.5) | (4200, 194, 32.5) | (0, 0, 0) | `#2A2724` | `02_SegmentB_BridgeArchway` |
| `Xun_S2_BridgePost_L1..L4` | Cylinder | Ø16×70 | (150/650/1150/1300, -194, 35) | (3650/4150/4650/4800, -194, 35) | (0, 0, 0) | `#2A2724` | `02_SegmentB_BridgeArchway` |
| `Xun_S2_BridgePost_R1..R4` | Cylinder | Ø16×70 | (150/650/1150/1300, 194, 35) | (3650/4150/4650/4800, 194, 35) | (0, 0, 0) | `#2A2724` | `02_SegmentB_BridgeArchway` |
| `Xun_S2_StoneStep_Entry` | Cube | 120×420×16 | (50, 0, -8) | (3550, 0, -8) | (0, 0, 0) | `#9AA3A3` | `02_SegmentB_BridgeArchway` |
| `Xun_S2_StoneStep_Exit` | Cube | 120×420×16 | (1350, 0, -8) | (4850, 0, -8) | (0, 0, 0) | `#9AA3A3` | `02_SegmentB_BridgeArchway` |
| `Xun_S2_VillageYard` | Cylinder | Ø1800×60 | (2300, 0, -30) | (5800, 0, -30) | (0, 0, 0) | `#6B6A63` | `02_SegmentB_BridgeArchway` |
| `Xun_S2_OldTreeTrunk` | Cylinder | Ø180×520 | (2000, -320, 260) | (5500, -320, 260) | (0, 0, 6) | `#2A2724` | `02_SegmentB_BridgeArchway/Props` |
| `Xun_S2_OldTreeRoot_01` | Cube | 160×40×50 | (1880, -320, 20) | (5380, -320, 20) | (0, 0, 0) | `#2A2724` | `02_SegmentB_BridgeArchway/Props` |
| `Xun_S2_OldTreeRoot_02` | Cube | 160×40×50 | (2120, -320, 20) | (5620, -320, 20) | (0, 0, 0) | `#2A2724` | `02_SegmentB_BridgeArchway/Props` |
| `Xun_S2_OldTreeRoot_03` | Cube | 160×40×50 | (2000, -450, 20) | (5500, -450, 20) | (0, 90, 0) | `#2A2724` | `02_SegmentB_BridgeArchway/Props` |
| `Xun_S2_OldTreeRoot_04` | Cube | 160×40×50 | (2000, -190, 20) | (5500, -190, 20) | (0, 90, 0) | `#2A2724` | `02_SegmentB_BridgeArchway/Props` |
| `Xun_S2_OldTreeCanopy_01` | Cylinder | Ø520×90 | (2000, -320, 470) | (5500, -320, 470) | (0, 0, 0) | `#3C4A4C` | `02_SegmentB_BridgeArchway/Props` |
| `Xun_S2_OldTreeCanopy_02` | Cylinder | Ø440×80 | (1880, -420, 520) | (5380, -420, 520) | (0, 0, 0) | `#3C4A4C` | `02_SegmentB_BridgeArchway/Props` |
| `Xun_S2_OldTreeCanopy_03` | Cylinder | Ø400×80 | (2140, -230, 510) | (5640, -230, 510) | (0, 0, 0) | `#3C4A4C` | `02_SegmentB_BridgeArchway/Props` |
| `Xun_S2_RedRibbon_01` | Plane | 65×8×1 | (1930, -380, 400) | (5430, -380, 400) | (90, 25, 0) | `#8C2F32` | `02_SegmentB_BridgeArchway/Props` |
| `Xun_S2_RedRibbon_02` | Plane | 65×8×1 | (2080, -250, 430) | (5580, -250, 430) | (90, -15, 0) | `#8C2F32` | `02_SegmentB_BridgeArchway/Props` |
| `Xun_S2_RedRibbon_03` | Plane | 55×8×1 | (2020, -400, 460) | (5520, -400, 460) | (90, 40, 0) | `#8C2F32` | `02_SegmentB_BridgeArchway/Props` |
| `Xun_S2_PaperEffigyFragment_01` | Plane | 22×30×1 | (2160, -250, 16) | (5660, -250, 16) | (90, 20, 0) | `#E8DEC8` | `02_SegmentB_BridgeArchway/Props` |
| `Xun_S2_PaperEffigyFragment_02` | Plane | 18×26×1 | (2185, -210, 14) | (5685, -210, 14) | (90, -30, 0) | `#D8CEB8` | `02_SegmentB_BridgeArchway/Props` |
| `Xun_S2_IncenseAshPile` | Cylinder | Ø90×12 | (2180, -430, 6) | (5680, -430, 6) | (0, 0, 0) | `#9AA3A3` | `02_SegmentB_BridgeArchway/Props` |
| `Xun_S2_FootprintBreak` | Cube | 26×12×1 | (1980, -260, 0.6) | (5480, -260, 0.6) | (0, 0, 0) | `#141414` | `02_SegmentB_BridgeArchway/Props` |
| `Xun_S2_ArchPillar_L` | Cylinder | Ø40×460 | (3000, -360, 230) | (6500, -360, 230) | (0, 0, 0) | `#2A2724` | `02_SegmentB_BridgeArchway/Archway` |
| `Xun_S2_ArchPillar_R` | Cylinder | Ø40×460 | (3000, 360, 230) | (6500, 360, 230) | (0, 0, 0) | `#2A2724` | `02_SegmentB_BridgeArchway/Archway` |
| `Xun_S2_ArchBeam_Top` | Cube | 40×860×36 | (3000, 0, 460) | (6500, 0, 460) | (0, 0, 0) | `#8C2F32` | `02_SegmentB_BridgeArchway/Archway` |
| `Xun_S2_ArchBeam_Lower` | Cube | 40×720×24 | (3000, 0, 380) | (6500, 0, 380) | (0, 0, 0) | `#2A2724` | `02_SegmentB_BridgeArchway/Archway` |
| `Xun_S2_ArchPlaque` | Cube | 12×220×80 | (2960, 0, 420) | (6460, 0, 420) | (0, 0, 0) | `#8C2F32` | `02_SegmentB_BridgeArchway/Archway` |
| `Xun_S2_Lantern_LeftBrokenRed` | Cylinder | Ø45×60 | (2970, -280, 340) | (6470, -280, 340) | (0, 0, 0) | `#8C2F32` | `02_SegmentB_BridgeArchway/Archway` |
| `Xun_S2_Lantern_RightWarm` | Cylinder | Ø45×60 | (2970, 280, 340) | (6470, 280, 340) | (0, 0, 0) | `#C48A3A` | `02_SegmentB_BridgeArchway/Archway` |
| `Xun_S2_LanternCord_L` | Cube | 4×4×40 | (2970, -280, 390) | (6470, -280, 390) | (0, 0, 0) | `#141414` | `02_SegmentB_BridgeArchway/Archway` |
| `Xun_S2_LanternCord_R` | Cube | 4×4×40 | (2970, 280, 390) | (6470, 280, 390) | (0, 0, 0) | `#141414` | `02_SegmentB_BridgeArchway/Archway` |
| `Xun_S2_NoticeBoardPanel` | Cube | 18×180×130 | (2750, 520, 150) | (6250, 520, 150) | (0, 10, 0) | `#2A2724` | `02_SegmentB_BridgeArchway/NoticeBoard` |
| `Xun_S2_NoticeBoardPost_01` | Cylinder | Ø12×220 | (2766.67, 425.46, 110) | (6266.67, 425.46, 110) | (0, 10, 0) | `#2A2724` | `02_SegmentB_BridgeArchway/NoticeBoard` |
| `Xun_S2_NoticeBoardPost_02` | Cylinder | Ø12×220 | (2733.33, 614.54, 110) | (6233.33, 614.54, 110) | (0, 10, 0) | `#2A2724` | `02_SegmentB_BridgeArchway/NoticeBoard` |
| `Xun_S2_NoticePaperTorn` | Plane | 80×50×1 | (2740.35, 518.30, 155) | (6240.35, 518.30, 155) | (90, 190, 0) | `#E8DEC8` | `02_SegmentB_BridgeArchway/NoticeBoard` |

- 环境叙事：湿脚印于老槐树下 `X=5480, Y=-260` 突然断掉，不继续延伸；告示板半张撕碎纸条载 R1-01 残句「白天别信活人…」，朝向 `-X` 迎向玩家；牌坊左灯笼 `Y=-280` 破洞发暗红光（`#8C2F32`、无明亮 PointLight），右灯笼 `Y=+280` 暖黄 `#C48A3A`。
- 告示板对齐口径（M1 修正）：板面 `Yaw=10°`，板长半宽 90 cm；两支柱按板面局部 `Y=±96 cm` 绕板心 `(6250, 520)` 同步旋转到世界坐标（半径 6 cm 与板端相切、法向偏移 0），板面正好卡在两支柱之间；纸条贴板面正面法向（`-cos10°, -sin10°`）外移 9.8 cm。改板面 `Yaw` 时必须同步重算支柱与纸条坐标，禁止只改板面旋转。

## 4. 第三段：晒谷场外缘 → 酒糟池

- 段原点 `(6700, 0, 0)`；核心坪 `X=6700..11200`（长 4500 cm）、`Y=-2000..+2000`（宽 4000 cm），地面由四块拼出中央 Ø900 cm 的下凹池口（池口 `X=9150..10050`、`Y=-450..+450`），**真几何缺口，非贴片假洼**。
- 玩家右侧（`+Y`）：晒谷场、土墙民居、失忆村民；玩家左侧（`-Y`）：篱笆田埂 + 田埂假人A；正前方：酒糟池（绑系统点）+ 抬高 112 cm 祠堂飞檐。

| 白盒名 | 基础几何体 | 尺寸 X×Y×Z (cm) | 段原点偏移 (X,Y,Z) | 世界坐标 (X,Y,Z) | 旋转 (P,Y,R)° | 色板 | FolderPath |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `Xun_S3_Ground_Back` | Cube | 2450×4000×60 | (1225, 0, -30) | (7925, 0, -30) | (0, 0, 0) | `#6B6A63` | `03_SegmentC_ThreshingYardPool` |
| `Xun_S3_Ground_Front` | Cube | 750×4000×60 | (4125, 0, -30) | (10825, 0, -30) | (0, 0, 0) | `#6B6A63` | `03_SegmentC_ThreshingYardPool` |
| `Xun_S3_Ground_LeftOfPool` | Cube | 900×1550×60 | (2900, -1225, -30) | (9600, -1225, -30) | (0, 0, 0) | `#6B6A63` | `03_SegmentC_ThreshingYardPool` |
| `Xun_S3_Ground_RightOfPool` | Cube | 900×1550×60 | (2900, 1225, -30) | (9600, 1225, -30) | (0, 0, 0) | `#6B6A63` | `03_SegmentC_ThreshingYardPool` |
| `Xun_S3_PoolBasinFloor` | Cylinder | Ø900×20 | (2900, 0, -100) | (9600, 0, -100) | (0, 0, 0) | `#141414` | `03_SegmentC_ThreshingYardPool/Pool` |
| `Xun_S3_PoolLiquidSurface` | Cylinder | Ø880×4 | (2900, 0, -78) | (9600, 0, -78) | (0, 0, 0) | `#C48A3A` | `03_SegmentC_ThreshingYardPool/Pool` |
| `Xun_S3_PoolRim_N` | Cube | 940×30×24 | (2900, -465, -12) | (9600, -465, -12) | (0, 0, 0) | `#2A2724` | `03_SegmentC_ThreshingYardPool/Pool` |
| `Xun_S3_PoolRim_S` | Cube | 940×30×24 | (2900, 465, -12) | (9600, 465, -12) | (0, 0, 0) | `#2A2724` | `03_SegmentC_ThreshingYardPool/Pool` |
| `Xun_S3_PoolRim_W` | Cube | 30×940×24 | (2435, 0, -12) | (9135, 0, -12) | (0, 0, 0) | `#2A2724` | `03_SegmentC_ThreshingYardPool/Pool` |
| `Xun_S3_PoolRim_E` | Cube | 30×940×24 | (3365, 0, -12) | (10065, 0, -12) | (0, 0, 0) | `#2A2724` | `03_SegmentC_ThreshingYardPool/Pool` |
| `Xun_S3_PoolBindMarker` | Cube | 60×60×4 | (2900, -540, 2) | (9600, -540, 2) | (0, 0, 0) | `#8C2F32` | `03_SegmentC_ThreshingYardPool/Pool` |
| `Xun_S3_ThreshingYard` | Cube | 1600×1400×4 | (1700, 1250, 2) | (8400, 1250, 2) | (0, 0, 0) | `#9AA3A3` | `03_SegmentC_ThreshingYardPool/RightYard` |
| `Xun_S3_MoldyRedPaper_01..04` | Plane | 40×28×1 | (1400/1650/1950/2100, 1150/1350/1100/1400, 4.5) | (8100/8350/8650/8800, 1150/1350/1100/1400, 4.5) | (90, 15/45/70/110, 0) | `#8C2F32` | `03_SegmentC_ThreshingYardPool/RightYard` |
| `Xun_S3_LeesDregs_01..04` | Cube | 50×40×3 | (1500/1720/1850/2080, 1300/1200/1420/1250, 3.5) | (8200/8420/8550/8780, 1300/1200/1420/1250, 3.5) | (0, 0/25/50/75, 0) | `#C48A3A` | `03_SegmentC_ThreshingYardPool/RightYard` |
| `Xun_S3_MudWallHouse_A` | Cube | 800×60×220 | (2300, 1750, 110) | (9000, 1750, 110) | (0, 0, 0) | `#6B6A63` | `03_SegmentC_ThreshingYardPool/RightYard` |
| `Xun_S3_MudWallHouse_B` | Cube | 600×60×200 | (1100, 1750, 100) | (7800, 1750, 100) | (0, 0, 0) | `#6B6A63` | `03_SegmentC_ThreshingYardPool/RightYard` |
| `Xun_S3_AmnesiacVillager_A` | Cylinder | Ø60×170 | (1600, 1150, 85) | (8300, 1150, 85) | (0, 180, 0) | `#9AA3A3` | `03_SegmentC_ThreshingYardPool/RightYard` |
| `Xun_S3_AmnesiacVillager_B` | Cylinder | Ø60×170 | (2000, 1400, 85) | (8700, 1400, 85) | (0, 165, 0) | `#9AA3A3` | `03_SegmentC_ThreshingYardPool/RightYard` |
| `Xun_S3_FieldRidge` | Cube | 2400×300×28 | (1700, -1400, 14) | (8400, -1400, 14) | (0, 0, 0) | `#3C4A4C` | `03_SegmentC_ThreshingYardPool/LeftRidge` |
| `Xun_S3_FencePost_01..09` | Cylinder | Ø10×110 | (500+300×i, -1150, 55)，i=0..8 | (7200+300×i, -1150, 55)，i=0..8 | (0, 0, 0) | `#2A2724` | `03_SegmentC_ThreshingYardPool/LeftRidge` |
| `Xun_S3_FenceRail_Upper` | Cube | 2400×8×12 | (1700, -1150, 85) | (8400, -1150, 85) | (0, 0, 0) | `#2A2724` | `03_SegmentC_ThreshingYardPool/LeftRidge` |
| `Xun_S3_FenceRail_Lower` | Cube | 2400×8×12 | (1700, -1150, 40) | (8400, -1150, 40) | (0, 0, 0) | `#2A2724` | `03_SegmentC_ThreshingYardPool/LeftRidge` |
| `Xun_S3_FieldDummyA_Body` | Cylinder | Ø50×170 | (1700, -1500, 113) | (8400, -1500, 113) | (0, 90, 0) | `#2A2724` | `03_SegmentC_ThreshingYardPool/LeftRidge` |
| `Xun_S3_FieldDummyA_Arms` | Cube | 160×20×20 | (1700, -1500, 155) | (8400, -1500, 155) | (0, 0, 0) | `#2A2724` | `03_SegmentC_ThreshingYardPool/LeftRidge` |
| `Xun_S3_ShrinePlatform` | Cube | 500×1200×112 | (4250, 0, 56) | (10950, 0, 56) | (0, 0, 0) | `#6B6A63` | `03_SegmentC_ThreshingYardPool/ShrineRaised` |
| `Xun_S3_ShrineStep_L1` | Cube | 200×600×56 | (3900, 0, 28) | (10600, 0, 28) | (0, 0, 0) | `#6B6A63` | `03_SegmentC_ThreshingYardPool/ShrineRaised` |
| `Xun_S3_ShrinePillar_L` | Cylinder | Ø50×420 | (4400, -420, 322) | (11100, -420, 322) | (0, 0, 0) | `#8C2F32` | `03_SegmentC_ThreshingYardPool/ShrineRaised` |
| `Xun_S3_ShrinePillar_R` | Cylinder | Ø50×420 | (4400, 420, 322) | (11100, 420, 322) | (0, 0, 0) | `#8C2F32` | `03_SegmentC_ThreshingYardPool/ShrineRaised` |
| `Xun_S3_ShrineEavesBeam` | Cube | 160×1000×60 | (4400, 0, 532) | (11100, 0, 532) | (0, 0, 0) | `#141414` | `03_SegmentC_ThreshingYardPool/ShrineRaised` |
| `Xun_S3_ShrineEavesTip_L` | Cube | 180×120×24 | (4480, -480, 556) | (11180, -480, 556) | (0, 0, -12) | `#141414` | `03_SegmentC_ThreshingYardPool/ShrineRaised` |
| `Xun_S3_ShrineEavesTip_R` | Cube | 180×120×24 | (4480, 480, 556) | (11180, 480, 556) | (0, 0, 12) | `#141414` | `03_SegmentC_ThreshingYardPool/ShrineRaised` |
| `Xun_S3_ShrineVisitedMarker` | Cube | 60×60×4 | (4250, 0, 114) | (10950, 0, 114) | (0, 0, 0) | `#8C2F32` | `03_SegmentC_ThreshingYardPool/ShrineRaised` |

- 正前方抬高 112 cm（`2 层`）：`S3_ShrineStep_L1` 顶 `Z=56`（`1 层`）过渡至 `S3_ShrinePlatform` 顶 `Z=112`，祠堂柱与飞檐梁露于土坪视线之上，作为远景地标。
- 环境叙事：晒谷场摊的是发霉碎红纸与酒糟渣而非稻谷；村民影子朝向与主光方向轻微错位（由灯光侧与材质实现，白盒先占位）；靠近酒糟池出现 L4 低沉冒泡声。

## 5. 雅咪彩蛋出生点（新档必现 1 次）

- 依据 §4.2 绑定表与 §6.5：24 cm 四足玳瑁小猫，苏醒演出完成后在出生点附近**必现 1 次**，主动追逐顶撞触发「哈喽／无视它」。
- 出生中心：世界 `(320, 110, 0)`（相对 S1 段原点偏移 `(320, 110, 0)`），距 `Xun_PlayerStart_Wake (200, 0, 92)` 平面距离约 163 cm，位于玩家右前方、醒来即入视野。
- 朝向：`Yaw = 180°`（面向 `-X`，正对玩家）；头在身体 `-X` 侧，尾在 `+X` 侧。

| 白盒名 | 基础几何体 | 尺寸 X×Y×Z (cm) | 世界坐标 (X,Y,Z) | 旋转 (P,Y,R)° | 色板 |
| --- | --- | --- | --- | --- | --- |
| `Xun_S1_Yami_Body` | Cube | 24×10×10 | (320, 110, 15) | (0, 180, 0) | `#2A2724` |
| `Xun_S1_Yami_Head` | Cube | 8×8×8 | (308, 110, 21) | (0, 180, 0) | `#3C4A4C` |
| `Xun_S1_Yami_Leg_FL` | Cube | 4×4×10 | (328, 106, 5) | (0, 180, 0) | `#2A2724` |
| `Xun_S1_Yami_Leg_FR` | Cube | 4×4×10 | (328, 114, 5) | (0, 180, 0) | `#2A2724` |
| `Xun_S1_Yami_Leg_BL` | Cube | 4×4×10 | (312, 106, 5) | (0, 180, 0) | `#2A2724` |
| `Xun_S1_Yami_Leg_BR` | Cube | 4×4×10 | (312, 114, 5) | (0, 180, 0) | `#2A2724` |
| `Xun_S1_Yami_Tail` | Cube | 10×3×3 | (332, 110, 20) | (0, 180, 25) | `#2A2724` |

- 后续刷新规则（由玩法系统实现，不在白盒内）：全图每 90 s 3% 概率、冷却 60 s。

## 6. 交互点坐标与 F 提示接口（只按 F，无自动触发）

| 交互点 ID | 世界坐标 (X,Y,Z) | 触发半径 (cm) | 绑定前提示文案 | 绑定后行为 |
| --- | --- | --- | --- | --- |
| `IP_NoticeBoard` | (6250, 520, 0) | 180 | `[F] 查看告示板` | 规则簿自动补录 R1-01 残句 |
| `IP_OldTree` | (5500, -320, 0) | 220 | `[F] 查看老槐树` | 同线索查看 |
| `IP_FieldDummyA` | (8400, -1500, 28) | 220 | `[F] 查看田埂假人A` | 按 F 解除 F 交互无敌门并激活战斗教学；禁止 BeginOverlap 自动开战 |
| `IP_ZaojiPool` | (9600, -540, 0) | 220 | `[F] 触碰酒糟池` | 触发菸劇首次开口 → `WBP_CharCreate` → `BindPrologue` |
| `IP_ShrineApproach` | (10950, 0, 112) | 250 | `[F] 进入祠堂` | 绑定前靠近即记录 `bShrineVisitedPreBind = true`；绑定后回祠堂触发 `dlg_01_05_ret_diff.1` |

## 7. FolderPath 分类与脚本执行口径

| FolderPath（相对关卡根） | 内容 |
| --- | --- |
| `PrologueBlockout/00_Markers` | `Xun_PlayerStart_Wake` |
| `PrologueBlockout/01_SegmentA_WakeSlope` | 第一段地面、断坡 |
| `PrologueBlockout/01_SegmentA_WakeSlope/YamiEasterEgg` | 雅咪彩蛋 24 cm 玳瑁小猫（7 个白盒） |
| `PrologueBlockout/01_SegmentA_WakeSlope/Props` | 破石碑、残灯柱、碎酒碗、白布条 |
| `PrologueBlockout/01_SegmentA_WakeSlope/Footprints` | 28 块湿泥脚印 |
| `PrologueBlockout/02_SegmentB_BridgeArchway` | 木桥、桥栏、石坎、村口土坪 |
| `PrologueBlockout/02_SegmentB_BridgeArchway/Props` | 老槐树、红布条、纸人残片、香灰堆、断掉的脚印 |
| `PrologueBlockout/02_SegmentB_BridgeArchway/Archway` | 木牌坊、两盏灯笼、悬绳 |
| `PrologueBlockout/02_SegmentB_BridgeArchway/NoticeBoard` | 告示板与 R1-01 残句纸条 |
| `PrologueBlockout/03_SegmentC_ThreshingYardPool` | 第三段四块地面 |
| `PrologueBlockout/03_SegmentC_ThreshingYardPool/RightYard` | 晒谷场、霉红纸、酒糟渣、土墙民居、失忆村民 |
| `PrologueBlockout/03_SegmentC_ThreshingYardPool/LeftRidge` | 田埂、篱笆、田埂假人A |
| `PrologueBlockout/03_SegmentC_ThreshingYardPool/Pool` | 酒糟池底/液面/池沿/绑系统点标记 |
| `PrologueBlockout/03_SegmentC_ThreshingYardPool/ShrineRaised` | 抬高 112 cm 平台、台阶、祠堂立柱与飞檐 |

脚本执行：UE5 编辑器 → 新建空关卡 → `Tools > Execute Python Script…` → 选 `D:\XunProject\Docs\Scripts\build_prologue_blockout.py`。脚本会先清理**仅**带 `Xun_` 前缀且位于 `PrologueBlockout` 目录下的旧生成物，可重复运行；不触碰其它 Actor，不保存 `.umap`（由你手动 Save As 到 `/Game/Maps/L_Ch01_PrologueBlockout`）。

## 8. 自检表

| 检查项 | 结果 |
| --- | --- |
| 单位全为 cm、高度分层 0 / 56 / 112 cm 一致 | 通过 |
| 无旧引擎节点概念，全部 UE5 术语（StaticMeshActor / PlayerStart / FolderPath / FRotator） | 通过 |
| 无空气墙 / BlockingVolume / 自动开战触发盒 | 通过 |
| 色板严格五主色 + 宣纸底 + 4 个同色系派生，无纯黑恐怖 UI、无亮黄光柱 | 通过 |
| 脚本 0 注释、无 `#` 字符、语法通过 `python -m py_compile` | 通过 |
| 与 `M0_基线第1轮_接口与验收.md` 的 `EPrologueState`、`bFInteractInvincibleGate`、移速 220/520、SpringArm 420/260 一致 | 通过 |
