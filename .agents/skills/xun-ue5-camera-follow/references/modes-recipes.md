# 9 种摄像机跟随模式 · UE5 落地做法

| # | 模式 | Xun 判断 | 优先级 |
| --- | --- | --- | --- |
| 1 | 简单跟随 | 已有（CameraBoom 跟角色） | — |
| 2 | 团体跟随 | 单人游戏用不上 | 不做 |
| 3 | 路径跟随 | 只适合固定机位过场，不当主视角 | 按需 |
| 4 | Framed 死区 | 手感微调项 | P2 |
| 5 | 第三人称跟随 | 已有（当前主相机） | — |
| 6 | Zoom 缩放 | 已有滚轮缩放；视频里该条只用于 2D | — |
| 7 | Offset 偏移 | 肩上视角可加 | P2 |
| 8 | LookAt 多目标中心 | 单人用不上，Boss 开场演出可借 | 按需 |
| 9 | Tweening 模式切换 | 最值得复用 | P1 |

## 1 · 简单跟随

SpringArm 挂角色根部，相机跟角色走。Xun 已是这样，不需要改。

## 2 · 团体跟随

多目标同屏时自动拉远拉近。UE5 做法：对每个目标调 `AActor::GetActorBounds(bOnlyCollidingComponents, Origin, BoxExtent)` 求并集包围盒得到中心 `Center` 与半径 `R`，相机距离取 `R / tan(FOV/2)` 再加余量，再写进 `CameraBoom->TargetArmLength` 并用 `FInterpTo` 平滑。Xun 单人不做。

## 3 · 路径跟随

相机只能沿一条路径移动。UE5 做法：放一个带 `USplineComponent` 的 Actor，每帧取 `Spline->FindLocationClosestToWorldLocation(FocusLocation, ESplineCoordinateSpace::World)` 作为相机位置，朝向用 `UKismetMathLibrary::FindLookAtRotation(CamLoc, FocusLocation)`。会接管玩家转视角，只用于固定机位过场 / 走廊演出。

## 4 · Framed 死区

目标在屏幕安全框内相机不动，出框才跟。UE5 没有内置组件，要自己写 Tick：用 `UGameplayStatics::ProjectWorldToScreen` 把目标投到屏幕，落在安全矩形内就跳过更新；出框时按超出的像素量平移相机（或转 yaw/pitch）。该模式下不能再让 `bUsePawnControlRotation = true` 接管朝向，需明确与鼠标转视角的优先级。

## 5 · 第三人称跟随

`CameraBoom->bUsePawnControlRotation = true` + `AddControllerYawInput` / `AddControllerPitchInput`，碰撞测试 `bDoCollisionTest = true`、`ProbeSize = 18`。Xun 已是这样。

## 6 · Zoom 缩放

改 `CameraBoom->TargetArmLength`，钳制在 `MinZoomArmLength (180)` 到 `MaxZoomArmLength (620)`；平滑交给 Tick 里的 `FInterpTo`（`CameraArmInterpSpeed = 6`）。要做「条件触发缩放」（进对话 / 窄场景自动拉近），写目标臂长再让 Tick 插值即可，Xun 的 `bNarrowSceneCamera` / `SetNarrowSceneCamera` 已经是这个做法。

## 7 · Offset 偏移

`CameraBoom->SocketOffset = FVector(X, Y, Z)`（弹簧臂本地坐标，常用 Y 轴做肩上偏移）：`CameraBoom->TargetOffset` 可再给一个世界/相对偏移。只改数值，不影响判定。

## 8 · LookAt 多目标中心

多个目标取平均位置 `Center`，每帧 `SetActorRotation(UKismetMathLibrary::FindLookAtRotation(CamLoc, Center))`。单人 Xun 默认不做，Boss 开场演出可用。

## 9 · Tweening 模式切换（P1）

UE5 自带视点混合，不用手写补间：新建 `ACameraActor` 摆好机位，切镜头时
`PlayerController->PlayerCameraManager->SetViewTargetWithBlend(NewViewTarget, BlendTime, EViewTargetBlendFunction::VTBlend_EaseInOut, BlendExp, false)`；
切回玩家用同一个 API 传 Pawn，BlendTime 常用 0.3–1.0 s。适合过场、对话、Boss 开场。

## 内置平滑补充

`USpringArmComponent` 自带的 `bEnableCameraLag`、`CameraLagSpeed`、`bEnableCameraRotationLag`、`CameraRotationLagSpeed` 可以做跟随延迟，不需要另写组件。