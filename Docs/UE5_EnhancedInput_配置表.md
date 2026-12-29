# 醺 · UE5 Enhanced Input 配置表（M0）

- 权威依据：`D:\文档\游戏文件\游戏计划书\Markdown文档\00_主文档\游戏计划书_v2.0_UE5版.md` §6.3「统一操作与键位表」（全项目唯一键位基线），并配合 §4.2 绑定前后状态切换表、§4.4 窄场景相机与田埂假人A 交互规则、§7.4 目录结构（`Content/Input/`）。
- 工程位置：`D:\XunProject`（本机 Unreal Engine 5.9，引擎路径 `D:\UE5\UE_5.9`）。
- 资产位置：`Content/Input/`（对象路径前缀 `/Game/Input/`）。
- 本轮范围：只输出配置表与规则说明；`IA_*`、`IMC_*` 属于 `.uasset` 二进制资产，由你在编辑器中按本表创建，本轮不生成也不声称已生成。

## 1. 输入动作资产（IA_*）总表

| 计划书动作 | IA 资产名 | Value Type | 键鼠默认 | 手柄默认 | 关键规则 |
| --- | --- | --- | --- | --- | --- |
| 移动 | `IA_Move` | Axis2D | W / A / S / D | 左摇杆 | 相对相机水平方向；序章绑系统前限速慢走 220 cm/s，绑定后 520 cm/s |
| 视角 | `IA_Look` | Axis2D | 鼠标直接旋转 | 右摇杆 | SpringArm 防穿墙防穿高台 |
| 缩放 | `IA_Zoom` | Axis1D | 鼠标滚轮 | 计划书未单列（与视角合并写作“右摇杆”） | 滚轮缩放；SpringArm 开阔地 420 cm、窄场景（祠堂 / 地窖）260 cm、ProbeSize 18 cm |
| 普攻 | `IA_Attack` | Digital (bool) | 鼠标左键 | A | 随当前相机视角朝前攻击；不耗体力 |
| 格挡 | `IA_Block` | Digital (bool) | 鼠标右键（按住） | LB | 仅地面；正面减伤 70%，移速 −45%；5 格破防喘气 2.5 s；不耗体力 |
| 闪避 / 空中翻滚 | `IA_Dodge` | Digital (bool) | Shift | B | 地面耗 20 体力，空中耗 25 体力（每离地 1 次） |
| 跳跃 / 二段跳 | `IA_Jump` | Digital (bool) | Space | L3 | 一段跳耗 10 体力，二段跳耗 15 体力（糟魂酿解锁）；序章禁用 |
| 技能 1 | `IA_Skill1` | Digital (bool) | Q | X | 不耗体力，耗灵力与冷却 |
| 技能 2 | `IA_Skill2` | Digital (bool) | E | Y | 不耗体力，耗灵力与冷却 |
| 技能 3 | `IA_Skill3` | Digital (bool) | Ctrl | RB | 不耗体力，耗灵力与冷却 |
| 无面戏 1 | `IA_FaceShift1` | Digital (bool) | Alt + Q | 按住 LT + X | 百戏客临时戏谱位 |
| 无面戏 2 | `IA_FaceShift2` | Digital (bool) | Alt + E | 按住 LT + Y | 百戏客临时戏谱位 |
| 无面戏 3 | `IA_FaceShift3` | Digital (bool) | Alt + Ctrl | 按住 LT + RB | 百戏客临时戏谱位 |
| 压祟句 | `IA_PressLine` | Digital (bool) | C | RT | 每场 Boss 限 1 次，强控 5 s，复苏 +1 |
| 大招 | `IA_Ultimate` | Digital (bool) | X | R3（按下右摇杆） | 需先饮对应酒触发 8 s 酒引 |
| 交互 / 拾取 | `IA_Interact` | Digital (bool) | F | LT | 统一按 F 触发，不因角色重叠自动进入战斗 |
| 快捷栏 1 | `IA_QuickSlot1` | Digital (bool) | 1 | 十字键 | 饮酒与消耗品 |
| 快捷栏 2 | `IA_QuickSlot2` | Digital (bool) | 2 | 十字键 | 饮酒与消耗品 |
| 快捷栏 3 | `IA_QuickSlot3` | Digital (bool) | 3 | 十字键 | 饮酒与消耗品 |
| 快捷栏 4 | `IA_QuickSlot4` | Digital (bool) | 4 | 十字键 | 饮酒与消耗品 |
| 五页签面板 | `IA_Panel` | Digital (bool) | Tab | Back | 属性境界 / 任务 / 成就 / 图鉴 / 规矩 五页签；行当区块嵌在规矩页底部，不新增第六页签 |
| 地图 | `IA_Map` | Digital (bool) | M | Start | 本章探索度 50% 解锁全图标记 |
| 暂停 | `IA_Pause` | Digital (bool) | Esc | Menu | 对话中只关闭对话，不推进对话 |
| 失败重玩 | `IA_Retry` | Digital (bool) | R | 【待定】 | 战斗失败重试 / 完整重置回序章 |

以上 24 个 IA 覆盖 §6.3 表格全部 15 行（移动、视角/缩放、普攻、格挡、闪避、跳跃、技能 1–3、无面戏 1–3、压祟句、大招、交互、快捷栏 1–4、面板/地图/暂停、失败重玩）。

## 2. 输入映射上下文（IMC_*）

| IMC 资产 | 建议路径 | 用途 |
| --- | --- | --- |
| `IMC_Prologue` | `/Game/Input/IMC_Prologue` | 序章绑系统前：只保留慢走、视角与 F 交互 |
| `IMC_Default` | `/Game/Input/IMC_Default` | 绑定菸劇后：第一章完整操作 |

### 2.1 IMC_Prologue（绑系统前，序章状态）

包含动作：

| IA | 键鼠 | 手柄 | 说明 |
| --- | --- | --- | --- |
| `IA_Move` | W / A / S / D | 左摇杆 | 角色限速 220 cm/s，只能慢走 |
| `IA_Look` | 鼠标移动 | 右摇杆 | 旋转视角 |
| `IA_Zoom` | 鼠标滚轮 | — | 缩放视角 |
| `IA_Interact` | F | LT | 仅靠近交互物时显示极简 F 提示：告示板 / 老槐树查看 R1-01 残句、进入祠堂记录 `bShrineVisitedPreBind`、酒糟池绑系统点、田埂假人A 的 F 交互无敌门 |
| `IA_Pause` | Esc | Menu | 暂停菜单不属于战斗动作，保留可用 |

不包含：`IA_Attack`、`IA_Block`、`IA_Dodge`、`IA_Jump`、`IA_Skill1`–`IA_Skill3`、`IA_FaceShift1`–`IA_FaceShift3`、`IA_PressLine`、`IA_Ultimate`、`IA_QuickSlot1`–`IA_QuickSlot4`、`IA_Panel`、`IA_Map`、`IA_Retry`。

### 2.2 IMC_Default（绑定菸劇后，第一章完整操作）

- 包含第 1 节全部 24 个 IA。
- 二段跳不靠切换 IMC 实现：`IA_Jump` 始终在 `IMC_Default` 中，第二段跳是否生效由 `AXunPlayerCharacter` 的 `bDoubleJumpUnlocked`（对应 `JumpMaxCount = 2`）与 `IsDoubleJumpAllowed()` 控制，解锁来源为残酿「糟魂酿」。
- 无面戏 1–3 与技能 1–3 共用 Q / E / Ctrl，靠 Alt（手柄 LT）区分；仅百戏客职业（第 2 章后解锁）使用，其余职业按下不产生效果。

### 2.3 上下文切换时机

1. 序章出生 → 添加 `IMC_Prologue`，`EPrologueState::Unbound`。
2. 酒糟池边按 F → 菸劇首次开口 → 打开选角面板，`EPrologueState::SelectingCharacter`（仍保持序章输入限制，可反复重选，不写存档）。
3. 选角确认 → `UXunGameInstanceSubsystem::BindPrologue(...)`（校验 10 个固定预设名之一并写自动存档）→ `AXunPlayerCharacter::SetPrologueState(EPrologueState::Bound)` → 移除 `IMC_Prologue`、添加 `IMC_Default`，移速切到 520 cm/s。

### 2.4 代码侧双保险（已在本轮 C++ 骨架实现）

- `AXunPlayerCharacter::IsAttackAllowed()` / `IsSkillAllowed()` / `IsBlockAllowed()` / `IsDodgeAllowed()` / `IsJumpAllowed()`：仅 `EPrologueState::Bound` 返回 true。
- `AXunPlayerCharacter::IsDoubleJumpAllowed()`：`Bound` 且 `bDoubleJumpUnlocked` 才返回 true。
- `AXunPlayerCharacter::CanJumpInternal_Implementation()`：未绑定状态下直接返回 false，拦截引擎跳跃流程。
- 绑定前停用清单按任务要求为 攻击 / 技能 / 闪避 / 二段跳；按 §4.2「绑定前仅慢走」同时将 格挡 与 一段跳 一并禁用，绑定后一并恢复。
- 田埂假人A 行（`DT_Monsters` → `Monster_Ch1_FieldDummyA`）自带 `bFInteractInvincibleGate = True`：未按 F 交互前保持休眠 / 无敌，禁止因重叠进入战斗。

## 3. 编辑器配置建议

### 3.1 IA 资产属性

- 数字类 IA（第 1 节 Value Type 为 Digital 的全部项）：Value Type 选 `Digital (bool)`；`IA_Block` 用 Started（按下）+ Completed（松开）实现按住态，其余用 Triggered 或 Started。
- `IA_Move`（Axis2D）：W/S 绑定 Y、A/D 绑定 X，用 Swizzle / Negate 修饰器对齐 X 前后、Y 左右；手柄左摇杆 DeadZone 建议 0.25。
- `IA_Look`（Axis2D）：鼠标 X/Y 与右摇杆 X/Y 直接映射，由 `bUsePawnControlRotation = true` 的 SpringArm 驱动 Controller 旋转；右摇杆 DeadZone 建议 0.2–0.25。
- `IA_Zoom`（Axis1D）：鼠标滚轮 DeadZone 0，缩放步长在相机蓝图内调，不写进 C++。
- 组合键（Alt+Q/E/Ctrl、手柄 LT+X/Y/RB、按住右键格挡）：在 IMC 里用修饰键 / 按键状态组合实现，不要拆出新的 IA。

### 3.2 模板遗留资产说明

当前 `Content/Input/` 已有第三人称模板自带的 `IA_Move`、`IA_Look`、`IA_Jump`、`IA_MouseLook`、`IMC_Default`、`IMC_MouseLook`。这些属于模板初始内容，本轮未修改也未复用其绑定：

- 请按本表核对并重建 / 改配上述同名资产，补全本表其余 IA 与 `IMC_Prologue`。
- 模板多出的 `IA_MouseLook`、`IMC_MouseLook` 在 M1 确认无引用后可停用或删除（删除前由你确认）。
- 模板自带的 `IMC_Default` 只有移动 / 视角 / 跳跃等少量映射，不能直接当作本表的 `IMC_Default` 使用。

### 3.3 DefaultInput.ini 检查项

当前 `Config/DefaultInput.ini` 已包含：

```ini
DefaultPlayerInputClass=/Script/EnhancedInput.EnhancedPlayerInput
DefaultInputComponentClass=/Script/EnhancedInput.EnhancedInputComponent
```

这两项保持不变即可；本轮不使用旧式输入映射，也不在 ini 里写键位，所有键位只存在于 `IA_*` 与 `IMC_*` 资产中。

## 4. 待确认项与已拍板口径

**已拍板**：手柄 `LT` 同时出现在「交互 `IA_Interact`：LT」与「无面戏：按住 LT + X / Y / RB」两处，作者决定本轮暂不改键，正式登记为 M4 阶段必改风险项（见 `Docs/M0_基线第1轮_接口与验收.md` 第 11 节 RISK-M4-01）；本表键位维持计划书 §6.3 原样。

仍待确认（计划书未写明，未擅自改动）：

1. 十字键对应快捷栏 1–4 的四向顺序计划书未写明。
2. 缩放 `IA_Zoom` 的手柄键位计划书未单列（与视角合并写“右摇杆”）。
3. 技能 3（Ctrl）与无面戏 3（Alt+Ctrl）在中文输入法 / 系统快捷键下可能被截获，需实机验证。

## 5. 本轮无法代办、需在编辑器中完成的操作

1. 关闭当前打开 `D:\XunProject` 的 Unreal Editor。
2. 按第 1 节创建 24 个 `IA_*` 资产（同名模板资产需按本表重配）。
3. 创建 `IMC_Prologue` 与 `IMC_Default` 并填写第 1、2 节的键鼠与手柄映射。
4. 后续在 M1 / M2 的 PlayerController 中通过 `UEnhancedInputLocalPlayerSubsystem::AddMappingContext / RemoveMappingContext` 完成上下文切换与动作绑定。
