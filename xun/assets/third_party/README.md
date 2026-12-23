# third_party 素材登记

本轮（feat/demo-visual，基线 dad6b57）**未从外部素材库复制任何文件**。

## 甄别口径

- 只收 CC0 或许可证明确可商用；CC-BY 须在 `docs/research/license_audit.md` §5 与 `docs/credits.csv` 登记署名。
- GPL/AGPL、专有 EULA、未核实授权、商业游戏素材一律排除。
- 西式卡通瓦片/角色与本作青灰墨漆 2.5D 像素风不统一，直接采用会造成画风割裂；需要时按本项目程序化生成器管线重着色，不直接搬用。

## 本轮候选处置

| 类别 | 候选 | 处置 | 理由 |
| --- | --- | --- | --- |
| 场景瓦片/建筑/植被 | Kenney Tiny Town / Tiny Farm / Farm Expansion / Foliage / NES Village / Forest；OGA Nature Tiles、RPG Town | 未入库 | 明亮西式卡通，与冷青灰墨漆配色和造型不符；世界图集已由 `tools/art/gen_world_pixel.py` 在项目内重绘 |
| 粒子/特效 | Kenney Pixel FX、Particle Pack、Smoke Particles | 未入库 | 柔边粒子与硬边像素规则冲突；四个弱 VFX 已由 `tools/art/gen_vfx_pixel.py` 在项目内重绘 |
| UI 像素 | Kenney UI Pixel Adventure；OGA Buch UI Elements | 未入库 | HUD 框架沿用已合格 HD 件，本轮不换 UI 皮 |
| 音频 | Kenney Impact Sounds、RPG Audio、75 CC0 打击音效；OGA 环境音 | 未入库 | 本轮范围为美术/视觉，音频不引入；CC-BY 环境音需另走署名登记 |
| 排除项 | Cainos 包、3D 模型、Autumn Tiles、kaymue、未下载的 itch 包 | 排除 | 专有 EULA / 3D 非 2.5D / 授权未核实 |

## 如后续入库

每个文件须随附：
- 原始许可证全文（LICENSE）；
- 来源 URL、作者/署名、修改记录（改了哪些尺寸/配色/切片）；
- 在 `docs/credits.csv` 与 `docs/research/license_audit.md` §5 同步登记。
