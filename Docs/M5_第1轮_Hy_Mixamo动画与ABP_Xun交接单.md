# M5 第 1 轮 · Hy · Mixamo 带皮骨架导入、IK 重定向与 ABP_Xun 状态机交接单

## 1. 结论

`Y_Bot_TPose_WithSkin.fbx` 已导入生成 65 骨 Mixamo 骨架，8 条纯曲线 FBX 已指定该骨架导入并全部重定向到 `SK_Mannequin`（Root Motion 全关），`BS_XunLocomotion` 3 采样、4 个蒙太奇与 `ABP_Xun` 状态机均已建成并保存，`BP_PlayerCharacter` 的 `AnimClass` 已切换到 `ABP_Xun_C`。编译 `Result: Succeeded`，资产引用探针 `ERRORS= []`。

## 2. 前置核验

| 项 | 结果 |
| --- | --- |
| `Source/XunGame/Character/XunAnimInstance.h` | 20 行；`//=0`、`/*=0`、`*/=0`；暴露 `Speed`（`GetVelocity().Size2D()`）与 `bBlocking`（`IsBlocking()`） |
| `Source/XunGame/Character/XunAnimInstance.cpp` | 16 行；`//=0`、`/*=0`、`*/=0` |
| 原 `ABP_Xun.uasset` | 26356 bytes，含 `XunAnimInstance` ×6、`SK_Mannequin` ×6；原 AnimGraph 仅空 `Root` |
| `Y_Bot_TPose_WithSkin.fbx` | 1982368 bytes，FBX 7700，2 Mesh、65 骨、2 Skin、104 Cluster |
| `Docs/Scripts/import_mixamo_and_build_abp.py` | 189 行；`#=0`、`//=0`、`/*=0`、`*/=0`；`py_compile` 通过 |
| `Docs/Scripts/verify_m5_animation_assets.py` | 0 注释、0 docstring |

## 3. 资产清单与映射表

### 3.1 带皮骨架与 IK

| 资产路径 | 类型 | 说明 |
| --- | --- | --- |
| `/Game/Animations/MixamoAssets/SK_Mixamo_YBot_Skeleton` | Skeleton | Interchange 导入，65 骨，Hips 为根 |
| `/Game/Animations/MixamoAssets/SK_Mixamo_YBot` | SkeletalMesh | 带 2 个 Alpha 材质与 PhysicsAsset |
| `/Game/Animations/IK/IKRig_Mixamo` | IKRigDefinition | 自动模板 `Mixamo`，65 骨匹配，评分 1.0，21 条链 |
| `/Game/Animations/IK/IKRig_Manny` | IKRigDefinition | 自动模板 `Fortnite Humanoid`，71 骨匹配，评分 1.0 |
| `/Game/Animations/IK/IKRT_MixamoToManny` | IKRetargeter | `is_ready=True`，0 error，4 条 IK Goal 警告（不影响 FK/批量重定向） |

### 3.2 8 条原始序列 → 8 条重定向序列

| FBX | Raw 资产 | Retargeted 资产 | 时长 s | 帧数 | 骨架 | Root Motion |
| --- | --- | --- | --- | --- | --- | --- |
| `Idle.fbx` | `/Game/Animations/MixamoAssets/Raw/AM_Idle` | `/Game/Animations/MixamoAssets/Retargeted/AM_Idle` | 8.333 | 250 | `SK_Mannequin` | False |
| `Walking.fbx` | `.../Raw/AM_Walking` | `.../Retargeted/AM_Walking` | 1.033 | 31 | `SK_Mannequin` | False |
| `Running.fbx` | `.../Raw/AM_Running` | `.../Retargeted/AM_Running` | 0.700 | 21 | `SK_Mannequin` | False |
| `Blocking.fbx` | `.../Raw/AM_Blocking` | `.../Retargeted/AM_Blocking` | 1.200 | 36 | `SK_Mannequin` | False |
| `Hit_Reaction.fbx` | `.../Raw/AM_Hit_Reaction` | `.../Retargeted/AM_Hit_Reaction` | 0.433 | 299 | `SK_Mannequin` | False |
| `Stand_To_Roll.fbx` | `.../Raw/AM_Stand_To_Roll` | `.../Retargeted/AM_Stand_To_Roll` | 2.367 | 71 | `SK_Mannequin` | False |
| `Sword_And_Shield_Attack.fbx` | `.../Raw/AM_Sword_And_Shield_Attack` | `.../Retargeted/AM_Sword_And_Shield_Attack` | 1.300 | 2496 | `SK_Mannequin` | False |
| `Dying.fbx` | `.../Raw/AM_Dying` | `.../Retargeted/AM_Dying` | 4.400 | 1716 | `SK_Mannequin` | False |

### 3.3 混合空间、蒙太奇与 ABP

| 资产 | 类型 | 内容 |
| --- | --- | --- |
| `/Game/Animations/BS_XunLocomotion` | BlendSpace1D | 轴 `Speed` 0–600，3 采样：`AM_Idle@0`、`AM_Walking@220`、`AM_Running@520` |
| `/Game/Animations/Montages/AM_Xun_Blocking` | AnimMontage | `AM_Blocking`，1.200 s，`SK_Mannequin` |
| `/Game/Animations/Montages/AM_Xun_Hit_Reaction` | AnimMontage | `AM_Hit_Reaction`，0.433 s，`SK_Mannequin` |
| `/Game/Animations/Montages/AM_Xun_Stand_To_Roll` | AnimMontage | `AM_Stand_To_Roll`，2.367 s，`SK_Mannequin` |
| `/Game/Animations/Montages/AM_Xun_Sword_And_Shield_Attack` | AnimMontage | `AM_Sword_And_Shield_Attack`，1.300 s，`SK_Mannequin` |
| `/Game/Animations/ABP_Xun` | AnimBlueprint | 父类 `UXunAnimInstance`，骨架 `SK_Mannequin`；AnimGraph `StateMachine(Locomotion)` → `Slot(DefaultSlot)` → `Root`；状态机 3 状态 `Idle`/`Move`/`Blocking` + 6 条转换 |
| `/Game/Blueprints/BP_PlayerCharacter` | Blueprint | `CharacterMesh0.AnimClass`：`ABP_Unarmed_C` → `ABP_Xun_C` |

ABP_Xun 状态机规则：

| 转换 | 条件 | Crossfade |
| --- | --- | --- |
| `Idle → Move` | `Speed > 10.0` | 默认 0.2 |
| `Move → Idle` | `Speed < 10.0` | 0.25 |
| `Idle / Move → Blocking` | `bBlocking` | 0.15 |
| `Blocking → Idle` | `not bBlocking && Speed < 10.0` | 默认 0.2 |
| `Blocking → Move` | `not bBlocking && Speed > 10.0` | 默认 0.2 |

`Move` 状态用 `BlendSpacePlayer`，`X = self.Speed`，`BlendSpace = BS_XunLocomotion`；`Slot` 节点串在状态机之后，保证 4 个蒙太奇可通过 `DefaultSlot` 播放并自动退回状态机，无锁死路径。

## 4. 编译原始证据

日志：`D:\XunProject\Saved\Logs\build_m5_hy_abp.log`

```text
Using Unreal Build Accelerator local executor to run 0 action(s)
Total time in Unreal Build Accelerator local executor: 0.13 seconds
Result: Succeeded
```

## 5. 静态与引用探针

报告：`D:\XunProject\Saved\Logs\m5_hy_verify_report.json`；日志：`D:\XunProject\Saved\Logs\m5_hy_verify.log`

```text
RAW= 8 loaded= True
RETARGETED= 8 loaded= True all_manny= True all_no_rm= True
BS= <Object '/Script/Engine.BlendSpace1D' ...> samples= 3 axis= Speed 0..600
MONT= [('AM_Xun_Blocking', 1.2, True), ('AM_Xun_Hit_Reaction', 0.433, True), ('AM_Xun_Stand_To_Roll', 2.367, True), ('AM_Xun_Sword_And_Shield_Attack', 1.3, True)]
ABP= /Game/Animations/ABP_Xun.ABP_Xun_C
BP= /Game/Blueprints/BP_PlayerCharacter.Default__BP_PlayerCharacter_C:CharacterMesh0 -> ABP_Xun_C
ERRORS= []
```

DSL `Write` 结果：`revision = 3aabe4b849`、`warnings = []`、`entryFallbacks = 0`；`Read` 回读与写入一致，`abp_saved = True`。

0 注释计数：

| 文件 | `//` | `/*` | `*/` | `#` |
| --- | --- | --- | --- | --- |
| `XunAnimInstance.h` | 0 | 0 | 0 | 4（预处理指令） |
| `XunAnimInstance.cpp` | 0 | 0 | 0 | 2（预处理指令） |
| `Docs/Scripts/import_mixamo_and_build_abp.py` | 0 | 0 | 0 | 0 |
| `Docs/Scripts/verify_m5_animation_assets.py` | 0 | 0 | 0 | 0 |

受保护文件 SHA-256（与开工前基线逐项一致）：

| 文件 | SHA-256（前 16 位） |
| --- | --- |
| `Source/XunGame/Character/XunPlayerCharacter.h` | `b409d6d55fbf330a` |
| `Source/XunGame/Character/XunPlayerCharacter.cpp` | `82f834c5b86814c5` |
| `Source/XunGame/UI/XunCombatHUD.h` | `406791b5534ace0b` |
| `Source/XunGame/UI/XunCombatHUD.cpp` | `8890921a4a01e2c5` |
| `Content/Input/IMC_Prologue.uasset` | `b0bb2d251de0c15b` |
| `Content/Input/IMC_Combat.uasset` | `38ce41d0b52f5847` |
| `Content/L_Ch01_Prologue.umap` | `8f5941b4a8b67b47` |
| `Content/L_Test_M2_Movement.umap` | `582f327b6c149335` |
| `Content/L_Test_M3_Enemies.umap` | `b8ae7e2262551ba2` |

## 6. 待作者实机复核

重启编辑器进 PIE，重点确认：

1. 移动滑步与朝向（Mixamo → Manny 重定向后脚底贴合、`Speed` 驱动 Idle/Walk/Run 切换）。
2. 格挡（`bBlocking` 切入/退出 `Blocking` 状态）、受击与喝酒蒙太奇通过 `DefaultSlot` 播放后能正常回到 `Idle`/`Move`，不锁死。
3. 空中禁喝逻辑仍由 `UXunWineSubsystem` 控制，与动画状态机无冲突。

风险提示：`IKRT_MixamoToManny` 校验报告含 4 条 IK Goal 缺失警告（`LeftFootIK`/`LeftHandIK`/`RightFootIK`/`RightHandIK`），为模板链自动映射残留，不影响当前 FK 重定向与批量序列输出；若后续启用手脚 IK 锁定需补齐 Goal 映射。

## 7. 深度排障与修复记录（M5 修 Bug · fix/abp-xun-locomotion）

### 7.1 分支与环境核对

- 开工时位于 `chore/comment-standard`、已跟踪文件干净（仅未跟踪缓存 `Docs/Scripts/__pycache__/`），按防呆要求切回 `fix/abp-xun-locomotion`（HEAD `b6aa9c9`）。
- `b6aa9c9` 已改 13 文件：`ABP_Xun.uasset`、8 条 `Retargeted/AM_*.uasset`、`XunAnimInstance.h/.cpp`、`fix_m5_abp_locomotion.py`、`verify_m5_abp_locomotion.py`。
- 开工时 `XunAnimInstance.cpp` 12:13:23 / `UnrealEditor-XunGame.dll` 12:14:36；本轮编译后 cpp 13:48:29 / dll 13:49:58，DLL 始终较新。
- `BP_PlayerCharacter` 的 `CharacterMesh0.AnimClass` = `/Game/Animations/ABP_Xun.ABP_Xun_C`（未回滚）。

### 7.2 阶段 A 只读取证（根因判定）

**ABP_Xun 真实配置（DSL 回读，修复前 `b6aa9c9`）**

| 项 | 值 |
| --- | --- |
| AnimGraph | `StateMachine(Locomotion)` → `Slot(DefaultSlot)` → `Root` |
| `Idle` | `SequencePlayer` → `AM_Idle`，默认循环 |
| `Move` | `BlendSpacePlayer` → `BS_XunLocomotion`，`X = (`self.Speed`)`（直连 `UXunAnimInstance::Speed`） |
| `Blocking` | `SequencePlayer` → `AM_Blocking`，`:bLoopAnimation false`（非循环） |
| 6 条转换 | `Idle→Move (>25.0)`；`Move→Idle (<5.0, 0.25s)`；`Idle/Move→Blocking (bBlocking, 0.15s)`；`Blocking→Idle (!bBlocking && <5.0, 0.25s)`；`Blocking→Move (!bBlocking && >=5.0, 0.25s)` |
| 断线/反向/恒真恒假 | 无；`bAutomaticRuleBasedOnSequencePlayerInState`、`bBidirectional`、`PriorityOrder` 均未在 DSL 中出现（默认值 false / 0） |

**BS_XunLocomotion**：`Speed` 0–600，3 采样 `AM_Idle@0`、`AM_Walking@220`、`AM_Running@520`，`rate_scale=1.0`，`target_weight_interpolation_speed_per_sec=0.0`（即时响应）。

**8 条重定向序列（首帧→中帧/末帧平移，cm）**

| 序列 | bForceRootLock | is_root_motion_lock_forced | bEnableRootMotion | RateScale | 长度 s | Root 中/末位移 | Hips 中/末位移 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| AM_Idle | True | True | False | 1.0 | 8.333 | 0.802 / 0.183 | 0.0 / 0.0 |
| AM_Walking | True | True | False | 1.0 | 1.033 | 89.078 / 173.856 | 0.0 / 0.0 |
| AM_Running | True | True | False | 1.0 | 0.700 | 147.742 / 288.460 | 0.0 / 0.0 |
| AM_Blocking | True | True | False | 1.0 | 1.200 | 7.948 / 0.635 | 0.0 / 0.0 |
| AM_Hit_Reaction | True | True | False | 1.0 | 0.433 | 2.626 / 0.007 | 0.0 / 0.0 |
| AM_Stand_To_Roll | True | True | False | 1.0 | 2.367 | 327.697 / 434.626 | 0.0 / 0.0 |
| AM_Sword_And_Shield_Attack | True | True | False | 1.0 | 1.300 | 205.001 / 279.112 | 0.0 / 0.0 |
| AM_Dying | True | True | False | 1.0 | 4.400 | 69.262 / 92.037 | 0.0 / 0.0 |

数字结论：**Hips 局部平移 8 条全部 0.0 cm**，不存在「骨盆曲线拉着人物漂移」；`bForceRootLock` 已在 8 条上生效（`is_root_motion_lock_forced=True`）。Root 曲线仍有大位移（Walking 173.856 / Running 288.46 / Stand_To_Roll 434.626 cm），由 Root Lock 在求值时锁定；若作者 PIE 仍看到滑步，需后续烘焙原地或换动画，属白名单外重做资产，届时停工汇报。

**C++ 只读核查**

- `XunAnimInstance.h`：`SpeedSmoothing=14.0`、`SpeedDeadZone=5.0`（`UPROPERTY(EditAnywhere, BlueprintReadOnly)` 可编辑），`Speed`/`bBlocking` 属性名与签名不变。
- `XunAnimInstance.cpp`：`RawSpeed = GetVelocity().Size2D()` → `TargetSpeed = RawSpeed <= DeadZone ? 0 : RawSpeed` → `Speed = FInterpTo(Speed, TargetSpeed, DeltaSeconds, SpeedSmoothing)` → `Speed <= DeadZone` 时置 0；`bBlocking = Character->IsBlocking()`。停步从 520 衰减到 ≤5 约 `ln(104)/14 ≈ 0.33 s`。
- `XunPlayerCharacter.cpp`：`BindAction(BlockAction, Started, HandleBlockStart)` 置 `bBlocking=true`，`Completed, HandleBlockStop` 置 `bBlocking=false`，`IsBlocking()` 返回 `bBlocking`；`Canceled` 未绑定（窗口失焦打断时是否发 Completed 属白名单外风险，仅记录，未改）。

### 7.3 阶段 B 最小修复（节点/转换对照）

| 项 | 修复前 | 修复后 | 依据 |
| --- | --- | --- | --- |
| `Idle→Move` | `Speed > 25.0` | `Speed > 25.0`（不变） | 进 Move 迟滞上沿 |
| `Move→Idle` | `Speed < 5.0`，0.25s | `Speed <= 10.0`，0.25s | 退 Idle 迟滞下沿；死区 5.0 使停步后直接归 0，10.0 留出减速余量 |
| `Blocking→Idle` | `!bBlocking && Speed < 5.0`，0.25s | `!bBlocking && Speed <= 10.0`，0.25s | 与 `Blocking→Move` 互补，松格挡后必退出 |
| `Blocking→Move` | `!bBlocking && Speed >= 5.0`，0.25s | `!bBlocking && Speed > 10.0`，0.25s | 同上 |
| `Blocking` 状态节点 | `bLoopAnimation false` | `bLoopAnimation false`（不变） | 播完停防御末帧，不回第 0 帧抽搐 |
| `bAutomaticRuleBasedOnSequencePlayerInState` | 默认 false | 默认 false（未开启） | 防止按住格挡时提前弹回 Idle |
| 8 条序列 `bForceRootLock` | True | True（复核不变） | 根锁已生效、Hips 0 cm |
| BS / RateScale | 220 / 520，1.0 | 不变 | Q4=A 隔离验证 |

DSL `Write`：`revision=2db46a8d33`、`warnings=[]`、`entryFallbacks=0`，回读与写入一致。

### 7.4 阶段 C 修复前后 5 段运行期探针（`L_Test_M3_Enemies`，0.1s 采样）

脚本：`Docs/Scripts/diagnose_m5_abp_runtime.py`；报告：`Saved/Logs/m5_diag_before.json` / `m5_diag_after.json`。驱动方式：PIE 内 `add_movement_input` 前进、`CharacterMovement.Velocity=0` 停步；Enhanced Input 注入在 Python 侧无法构造非零 `InputActionValue`，故段 4/5 的 `bBlocking` 未真正触发。

修复前关键行（`m5_diag_before.json`，`ERRORS=[]`，61 样本）：

```text
t=0.25  idle     ActorSpeed2D=0.0    AnimSpeed=0.0    bBlocking=False StateName=Idle ActiveAsset=AM_Idle
t=1.65  forward  ActorSpeed2D=520.0  AnimSpeed=520.0  bBlocking=False StateName=Move  ActiveAsset=BS_XunLocomotion(AM_Running)
t=2.94  stop     ActorSpeed2D=0.0    AnimSpeed=0.0    bBlocking=False StateName=Idle ActiveAsset=AM_Idle
t=4.50  block    ActorSpeed2D=0.0    AnimSpeed=0.0    bBlocking=False StateName=Idle ActiveAsset=AM_Idle
t=6.67  unblock  ActorSpeed2D=0.0    AnimSpeed=0.0    bBlocking=False StateName=Idle ActiveAsset=AM_Idle
```

修复后关键行（`m5_diag_after.json`，`ERRORS=[]`，69 样本）：

```text
t=0.25  idle     ActorSpeed2D=0.0    AnimSpeed=0.0    bBlocking=False StateName=Idle ActiveAsset=AM_Idle
t=1.35  forward  ActorSpeed2D=409.63 AnimSpeed=302.1  bBlocking=False StateName=Move  ActiveAsset=BS_XunLocomotion(AM_Walking)
t=1.89  forward  ActorSpeed2D=520.0  AnimSpeed=519.95 bBlocking=False StateName=Move  ActiveAsset=BS_XunLocomotion(AM_Running)
t=2.60  stop     Move -> Idle (AnimSpeed=9.66)   距停步阶段开始 0.24 s
t=2.99  stop     ActorSpeed2D=0.0    AnimSpeed=0.0    bBlocking=False StateName=Idle ActiveAsset=AM_Idle
t=4.19  block    ActorSpeed2D=0.0    AnimSpeed=0.0    bBlocking=False StateName=Idle ActiveAsset=AM_Idle
t=6.92  unblock  ActorSpeed2D=0.0    AnimSpeed=0.0    bBlocking=False StateName=Idle ActiveAsset=AM_Idle
```

断言结果：段 3（松 W 后）`AnimSpeed→0` 且稳定回 `Idle` **通过**（修复后 0.24 s 触发转换）；段 1/2 通过。段 4/5 **未断言通过**：Python 侧 `InputActionValue` 私有字段不可构造非零值，右键格挡未触发，必须由作者 PIE 实机按住/松开鼠标右键复核 `StateName==Blocking`、`PlayPos` 停在 1.2 s 末帧、松右键回 `Idle`。

### 7.5 编译、注释与保护文件核验

编译命令：`D:/UE5/UE_5.9/Engine/Build/BatchFiles/Build.bat XunProjectEditor Win64 Development -Project="D:/XunProject/XunProject.uproject" -WaitMutex -FromMsBuild`
日志：`D:/XunProject/Saved/Logs/build_m5_deep_fix.log`

```text
[1/5] Compile [x64] XunAnimInstance.cpp
[2/5] Compile [x64] Module.XunGame.cpp
[3/5] Link [x64] UnrealEditor-XunGame.lib
[4/5] Link [x64] UnrealEditor-XunGame.dll
[5/5] WriteMetadata XunProjectEditor.target [NoUba]
Total time in Unreal Build Accelerator local executor: 18.85 seconds
Result: Succeeded
```

注释规则（每文件仅首行 1 条职责注释，其余 0、docstring 0）：

| 文件 | 首行职责注释 | 其余注释 | docstring |
| --- | --- | --- | --- |
| `XunAnimInstance.h` | `// 模块：角色动画实例参数与速度平滑` | 0 | 0 |
| `XunAnimInstance.cpp` | `// 模块：角色动画实例每帧速度平滑与格挡状态同步` | 0 | 0 |
| `diagnose_m5_abp_runtime.py` | `# 阶段：M5 ABP_Xun 深度诊断与 5 段运行期探针` | 0 | 0 |
| `fix_m5_abp_locomotion.py` | `# 阶段：M5 ABP_Xun 根锁与状态机迟滞修复` | 0 | 0（`DSL = """..."""` 为 DSL 文本常量） |
| `verify_m5_abp_locomotion.py` | `# 阶段：M5 ABP_Xun 状态切换探针` | 0 | 0 |

受保护文件：Git blob 与本轮开工基线 `b6aa9c9` 完全一致（`XunPlayerCharacter.h` `b409d6d55fbf330a`、`XunPlayerCharacter.cpp` `82f834c5b86814c5`、`XunCombatHUD.h` `406791b5534ace0b`、`XunCombatHUD.cpp` `8890921a4a01e2c5`、`IMC_Prologue` `b0bb2d251de0c15b`、`IMC_Combat` `38ce41d0b52f5847`、三张保护关卡 `8f5941b4a8b67b47` / `582f327b6c149335` / `b8ae7e2262551ba2`）；工作区因 `git checkout` 的 CRLF 规范化导致 `.h/.cpp` 文件字节哈希不同，`git status` 对这些文件为干净，内容零改动。

Git 状态：留在 `fix/abp-xun-locomotion`，`git diff --stat` 5 文件（`ABP_Xun.uasset`、3 个 `.py`、`XunAnimInstance.h/.cpp` 的首行职责注释），新增 `diagnose_m5_abp_runtime.py`；未合并 `main`、未 push。

### 7.6 客观结论与待作者实机复核

**推荐保留 `ABP_Xun`，不建议回退 `ABP_Unarmed`**：8 序列根锁已生效且 Hips 0 cm，Speed 平滑+死区与迟滞转换已使松 W 后 0.24 s 稳定回 `Idle`，`Blocking` 非循环且退出只认 `!bBlocking`，未发现必须修改 `XunPlayerCharacter.*` 的白名单外根因。

待作者进 PIE 实机确认（未确认前不得标「已验收」）：
1. 前跑/停止无漂移滑步、脚底贴合（若仍有位移，记录具体观感后决定是否烘焙原地）。
2. 按住鼠标右键 2.5 s：`StateName==Blocking`、`PlayPos` 停在 1.2 s 末帧不回 0；松开右键立即平滑回 `Idle`/`Move`，不卡死。
3. `IA_Block` 的 `Canceled` 未绑定（白名单外风险），切窗口/被打断时如发现 `bBlocking` 残留，需 Kimi 在 `XunPlayerCharacter.cpp` 补绑。

## 8. 暂回退 ABP_Unarmed（作者拍板 · 仅切 AnimClass）

### 8.1 背景与决策

实机运行 `ABP_Xun` 时，Mixamo 非原地动作叠加 `bForceRootLock=True` 导致人物埋入地下且像摆锤晃动。作者拍板暂时将 `BP_PlayerCharacter.CharacterMesh0.AnimClass` 回退到 `/Game/Characters/Mannequins/Anims/Unarmed/ABP_Unarmed.ABP_Unarmed_C`，`Content\Animations\MixamoAssets\`、`ABP_Xun` 与上一轮动画修复全部保留不删。

### 8.2 改动与只读核验

- 仅修改 `Content\Blueprints\BP_PlayerCharacter.uasset` 的 `CharacterMesh0.AnimClass`：`ABP_Xun_C` → `ABP_Unarmed_C`，已保存（`saved=true`）。
- 只读引用核验（`Saved/Logs/m5_rollback_verify.log`）：

```text
M5_ROLLBACK_VERIFY={"anim_class": [{"comp": "/Game/Blueprints/BP_PlayerCharacter.Default__BP_PlayerCharacter_C:CharacterMesh0", "anim_class": "<Object '/Game/Characters/Mannequins/Anims/Unarmed/ABP_Unarmed.ABP_Unarmed_C' ... Class 'AnimBlueprintGeneratedClass'>"}], "abp_xun_exists": true, "mixamo_assets": 22}
```

- 基线对比（`Saved/Logs/m5_rollback_baseline.json`）：9 个受保护文件 `PROTECTED_UNCHANGED=True`，`Content\Animations\` 45 个文件 `ANIMATIONS_UNCHANGED=True`；`BP_PlayerCharacter.uasset` SHA-256 由 `6605f066695e5fff` → `377a1c4b965c43dc`。
- 未改 `Source\XunGame\`、CSV/DataTable、IMC_*、`XunCombatHUD.*`、所有 `.umap`；未提交、未合并 `main`、未 push。

### 8.3 待作者确认

重启编辑器进 PIE 确认角色站地、不摆锤后，再切下一轮；Mixamo 资产与 `ABP_Xun` 存档保持原样供后续重构原地循环动画时复用。
