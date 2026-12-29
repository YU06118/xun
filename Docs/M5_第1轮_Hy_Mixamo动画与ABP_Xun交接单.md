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
