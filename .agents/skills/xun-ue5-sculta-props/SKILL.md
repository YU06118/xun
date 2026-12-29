---
name: xun-ue5-sculta-props
description: 在《醺》UE5 工程 XunProject 中用 Sculta（原 Forma）制作硬表面道具与场景白盒时使用；覆盖命令调用、Sculta-Pipe 脚本、GLB/预览导出、UE5 导入、6 色板与 LUT、credits.csv 登记。不用于角色、怪物、骨骼动画、AnimBP、战斗数值或规则子系统。
---

# 《醺》UE5 Sculta 道具与场景白盒技能

来源：GitHub `wrong-nebula/sculta`（原 Forma，MIT 许可），npm 包 `sculta-3d`，Node.js 18+。任何 AI 直接读本 SKILL.md 即可执行，不依赖特定客户端自动加载。

## 使用时机

- 制作硬表面道具或场景白盒：酒坛、灯笼架、石碑、井台、井栏、桥栏、门楼、祭台、木架、箱笼、器皿。
- 把参考图或尺寸要求变成可导入 UE5 的 `.glb` 几何原型。
- 不用于：角色、怪物、有机雕刻、骨骼/蒙皮/动画、AnimBP、水墨成品材质、HUD、规则、数值表、IMC。

## 开工前必读

1. `AGENTS.md`、`README.md`、最新交接单。
2. `Docs/计划书/游戏计划书_v2.4_UE5版.md` 的 §7.5 渲染管线与美术统一规范。
3. 确认：资产名、用途（白盒/正式）、尺寸（cm）、目标关卡或目录。
4. 只做任务指定的那一件或一组，不顺带改别的资产或代码。

## 工具与命令

Windows PowerShell 与 Linux Bash 均可，先把中间文件写到 `Saved/Sculta/<name>/`（`Saved/` 已被 `.gitignore` 忽略）。

1. 每次先查当前语法：
   `npx -y sculta-3d spec`
2. 把脚本保存为 `Saved/Sculta/<name>/<name>.sculta`。
3. 建模、检查并导出 GLB 与预览图：
   `npx -y sculta-3d eval --out Saved/Sculta/<name>/<name>.glb --render Saved/Sculta/<name>/<name>.png Saved/Sculta/<name>/<name>.sculta`
4. 需要时单独补检查：
   `npx -y sculta-3d lint Saved/Sculta/<name>/<name>.sculta`
   `npx -y sculta-3d inspect Saved/Sculta/<name>/<name>.glb`
5. 多零件同场景在 `eval` 加 `--scene`。

最小烟雾测试（必须能输出 `WT=ok NM=0 B=0`）：

```text
units("cm")
prop = box(40, 40, 80, z0=0)
  | bevel(vertical, 2)
  | shell(1.2, open_top=true)
```

## 建模与导出规则

- 单位：脚本开头显式写 `units("cm")`；Sculta 默认是米，不要依赖默认值。
- 出口：导出 `GLB` 到 UE5；`.glb` 由 Sculta 自动换算成米并转为 glTF Y-up。进 UE5 后检查实际尺寸和朝向，发现差 100 倍或轴不对先停下核对导入设置。
- 造型：优先基本体、布尔、倒角、抽壳、扫掠、旋转；需要有机曲面或高细节纹样时不要硬用 Sculta，改用 UE5/Blender 流程。
- 面数：单件上限 200000 面；实时道具超标用 `decimate` 之类算子降到目标面数，检查 `WT=ok NM=0 B=0`。
- 预览：必须生成并查看预览图；尺寸、比例不对就改脚本重跑，不要把坏模型导进 UE5。
- 失败时先读 stderr、`lint` 和 `inspect`；不要连续盲改命令。

## 导入 UE5

1. 只把确认过的 `.glb` 导入 UE5，目标路径默认 `/Game/Environment/Props/<name>`，或任务指定目录；不得导入 `Content/Animations` 或覆盖已有资产。
2. 在 UE5 里完成碰撞体、LOD、材质；按计划书 §7.5 套 6 色板与统一 LUT，水墨风格在 UE5 材质里做，不靠 Sculta 预览图当成品。
3. 白盒阶段允许先用简单灰模；一旦作为正式资产入库，按正式资产标准验收。
4. 作者实机确认比例、观感后才算完成。

## credits.csv 与边界

- 每件 AI 生成资产按计划书 §7.5 登记 `Docs/credits.csv`（文件不存在时新建，列：资产路径、来源、作者、协议、日期、用途）；Sculta 条目写 `Sculta (wrong-nebula/sculta) / MIT / <日期> / <用途>`。
- 禁止修改：`Source/`、`Content/Animations/`、AnimBP、DataTable、`Content/Input/`、HUD、规则与战斗数值。
- 禁止把角色、怪物、骨骼动画、过场镜头交给 Sculta。
- 需要改 HUD、规则、数值表或 IMC 才能继续时，停工汇报。
