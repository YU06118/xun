# Xun 当前相机基线（改前先读源码核对）

文件：`Source/XunGame/Character/XunPlayerCharacter.h` / `.cpp`

## 组件（构造函数）

- `CameraBoom`（`USpringArmComponent`）：挂 RootComponent；`TargetArmLength = OpenAreaArmLength (420)`；`bUsePawnControlRotation = true`；`bDoCollisionTest = true`；`ProbeChannel = ECC_WorldStatic`；`ProbeSize = SpringArmProbeSize (18)`；`bInheritPitch = true`、`bInheritYaw = true`、`bInheritRoll = false`。
- `FollowCamera`（`UCameraComponent`）：挂 `CameraBoom` 的 `USpringArmComponent::SocketName`；`bUsePawnControlRotation = false`。

## Tick

- `BaseArmLength = bNarrowSceneCamera ? FMath::Min(ZoomArmLength, NarrowSceneArmLength) : ZoomArmLength`
- `CameraBoom->TargetArmLength = FMath::FInterpTo(CameraBoom->TargetArmLength, BaseArmLength, DeltaSeconds, CameraArmInterpSpeed)`，`CameraArmInterpSpeed = 6`

## 输入

- `HandleLookInput`：`AddControllerYawInput(LookAxisVector.X)`、`AddControllerPitchInput(LookAxisVector.Y)`，鼠标直接转镜头。
- `HandleZoomInput`：`ZoomArmLength = FMath::Clamp(ZoomArmLength - CurrentZoomInput * ZoomStepCm, MinZoomArmLength, MaxZoomArmLength)`。

## 参数表（XunPlayerCharacter.h）

| 参数 | 默认值 |
| --- | --- |
| `OpenAreaArmLength` | 420 |
| `NarrowSceneArmLength` | 260 |
| `SpringArmProbeSize` | 18 |
| `CameraArmInterpSpeed` | 6 |
| `MinZoomArmLength` | 180 |
| `MaxZoomArmLength` | 620 |
| `ZoomStepCm` | 80 |
| `ZoomArmLength` | 420 |
| `bNarrowSceneCamera` | false |

## 对外接口

- `SetNarrowSceneCamera(bool bNarrow)` / `IsNarrowSceneCamera()`

## 已覆盖的模式

- 第 1 条 简单跟随、第 5 条 第三人称跟随、第 6 条 缩放（滚轮调臂长）、第 9 条的部分平滑（臂长 `FInterpTo`）。