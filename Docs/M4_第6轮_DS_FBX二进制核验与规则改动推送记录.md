# M4 第 6 轮 DS：Mixamo FBX 二进制核验与规则改动推送记录

日期：2026-12-29
角色：DS（只读扫描、数据核验、Git 归档）

## 1. 前置检查

- 已读取 `Docs/M4_第5轮_Kimi_空中禁喝与规则盘点交接单.md` 第 8 节：上一轮 8 个无皮 FBX 的口径为 Binary FBX、Geometry/Deformer 为 0、130 个 LimbNode 字面量、371 个 AnimationCurve 字面量，无法以纯脚本导入骨架。
- `Content/Animations/mixamo/` 下现有 9 个 `.fbx`，新增第 9 个文件为 `Y_Bot_TPose_WithSkin.fbx`（1,982,368 字节，最后写入时间 2026-12-29 23:18:28）。

## 2. 全部 FBX 二进制统计表

统计口径与上一轮一致：直接统计二进制文件中对应字面量出现次数；`AnimationCurve` 对应表头 `AnimCurve`。

| 文件名 | 大小（字节） | 大小（KB） | Geometry | Deformer | Model | AnimCurve | mixamorig: |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Blocking.fbx | 359616 | 351.19 | 0 | 0 | 131 | 371 | 66 |
| Dying.fbx | 563104 | 549.91 | 0 | 0 | 131 | 371 | 66 |
| Hit_Reaction.fbx | 385280 | 376.25 | 0 | 0 | 131 | 371 | 66 |
| Idle.fbx | 788464 | 769.98 | 0 | 0 | 131 | 371 | 66 |
| Running.fbx | 340288 | 332.31 | 0 | 0 | 131 | 371 | 66 |
| Stand_To_Roll.fbx | 505232 | 493.39 | 0 | 0 | 131 | 371 | 66 |
| Sword_And_Shield_Attack.fbx | 391264 | 382.09 | 0 | 0 | 131 | 371 | 66 |
| Walking.fbx | 366208 | 357.62 | 0 | 0 | 131 | 371 | 66 |
| Y_Bot_TPose_WithSkin.fbx | 1982368 | 1935.91 | 7 | 213 | 138 | 384 | 235 |

## 3. FBX Objects 实际对象解析

为确认字面量计数不把名称/子类型重复出现误判为对象数量，另按 Binary FBX 7.7 节点结构解析 `Objects` 子节点：

| 文件 | Geometry 节点 | Deformer 节点 | Model 节点 | AnimationCurve 节点 | mixamorig 骨骼模型 |
| --- | ---: | ---: | ---: | ---: | ---: |
| 前 8 个动画 FBX（每个） | 0 | 0 | 65（全部 LimbNode） | 315 | 65 |
| Y_Bot_TPose_WithSkin.fbx | 2（Mesh） | 106（Skin 2 + Cluster 104） | 67（LimbNode 65 + Mesh 2） | 315 | 65 |

第 9 个文件进一步核验：

- `Geometry` 2 个，均为 Mesh：`Alpha_Surface`（Vertices 数组 52008 个 float，PolygonVertexIndex 69216 项）与 `Alpha_Joints`（Vertices 数组 31542 个 float，PolygonVertexIndex 43080 项）。
- `Deformer` 中 `Skin` 2 个、`Cluster` 104 个；104 个 Cluster 中有 96 个同时带非空 `Indexes` 与 `Weights` 数组。
- `Model` 含 65 个 `LimbNode`（`mixamorig:Hips` 起 65 根骨骼）与 2 个 `Mesh` 节点；`Pose` 2 个、`AnimationCurve` 节点 315 个。
- 文件头为 `Kaydara FBX Binary`，FBX 版本 7700。

结论：`Y_Bot_TPose_WithSkin.fbx` 同时具备网格 Geometry 与 Skin/Cluster 蒙皮权重，带 65 根 `mixamorig:` 骨骼，能够作为 Mixamo Skeleton + SkeletalMesh 的导入源，满足通知 Hy 开始导入 Mixamo 骨架与搭建 `ABP_Xun` 状态机的条件。

## 4. 规则改动核验与提交范围

本轮只提交已验证的规则改动：

- `Source/XunGame/Systems/XunRuleSubsystem.h`
- `Source/XunGame/Systems/XunRuleSubsystem.cpp`
- `Docs/CSV/rules_ch1.csv`
- `Content/Data/DT_Rules.uasset`
- `Docs/Scripts/setup_m4_rule_triggers.py`
- `Docs/M4_第5轮_Kimi_空中禁喝与规则盘点交接单.md`（追加第 7 节 R1-01～04 触发器增量）
- 本记录文件

未提交，保持工作区未跟踪状态：`Content/Animations/`（含 9 个 FBX、压缩包与未闭环的 `ABP_Xun.uasset`）、`Source/XunGame/Character/XunAnimInstance.h/.cpp`。未触碰 `AXunCombatHUD.*`、`XunPlayerCharacter.*`、AnimBP/蒙太奇/IK 资产、`IMC_Prologue`、`IMC_Combat`、`DT_CombatMoves` 及任何 `.umap`。

已验证证据：

- `Saved/Logs/build_m4_rule_triggers.out.log`：`XunRuleSubsystem.cpp` 编译通过，`Result: Succeeded`。
- `Saved/Logs/setup_m4_rule_triggers.log`：`RULE_SETUP SUCCESS rows=5 G1-H enforceable=False carrier=E17祠堂香炉底`。
- `Saved/Logs/probe_m4_rule_triggers.log`：`RULE_TOTAL pass=23 fail=0`。
- `Docs/CSV/rules_ch1.csv` 的 G1-H 已改为 E17 祠堂香炉底；`Content/Data/DT_Rules.uasset` 内含对应 UTF-16LE 文本。
- `setup_m4_rule_triggers.py`：`HASH 0 DOCSTRINGS 0`；`XunRuleSubsystem.h/.cpp`：`LINE_COMMENTS 0 BLOCK_COMMENTS 0`。

## 5. 交接结论

`Y_Bot_TPose_WithSkin.fbx` 已具备网格与蒙皮，满足条件，可以通知 Hy 开始导入 Mixamo 骨架并搭建 `ABP_Xun` 状态机。已验证的 M4 第 6 轮规则改动已提交并推送至 `YU06118/xun` 的 `main`。