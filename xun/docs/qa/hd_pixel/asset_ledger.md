# 高清像素美术资产台账（hd_pixel）

| 文件 | 来源 | 作者 | 协议 | 是否改动 | 使用章节 | 备注 |
| --- | --- | --- | --- | --- | --- | --- |
| assets/art/hd_pixel/tiles/world_tiles.png | 本工程程序化像素生成（tools/art/gen_world_pixel.py，纯标准库 zlib/struct 写 PNG） | 本项目 | 项目自有 | 否 | 第一章 荒废古村（area_01） | P1 占位；32×32 地块：泥土/草/苔/泥/石/田土/田埂/水洼 |
| assets/art/hd_pixel/props/world_props.png | 本工程程序化像素生成（tools/art/gen_world_pixel.py） | 本项目 | 项目自有 | 否 | 第一章 荒废古村（area_01） | P1 占位；小道具：酒坛/竹篮/水缸/石磨/柴垛/树桩/石墩/石碑/篱笆/草垛/晾衣绳/酿酒台 |
| assets/art/hd_pixel/props/world_buildings.png | 本工程程序化像素生成（tools/art/gen_world_pixel.py） | 本项目 | 项目自有 | 否 | 第一章 荒废古村（area_01） | P1 占位；祠堂/四栋旧屋/土地庙/老井/老槐树为整张像素图，非 32 图块拼接 |

## 说明

- 全部 PNG 宽高均为 32 的整数倍，RGBA 透明底；最近邻过滤、关闭 mipmap。
- 像素语言：1 美术像素 = 1 世界单位 = 2 屏幕像素；1px 深色轮廓（自身色板深色，不纯黑）；暗部偏冷青/冷紫，亮部偏米白。
- 本批为 P1 垂直切片占位图；建筑与树目前是整张图，P3 批量替换阶段再按 32 图块与逐帧细化。
