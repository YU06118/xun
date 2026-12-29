---
name: xun-ue5-camera-follow
description: 在《醺》UE5 工程 XunProject 中实现或改造摄像机跟随、镜头模式、多相机切换时使用；覆盖第三人称跟随、缩放、Framed 死区、Offset 偏移、多目标取景、路径跟随、LookAt 多目标、Tweening 平滑过渡。不用于纯 UI、战斗数值、规则子系统或输入映射修改。
---

# 《醺》UE5 摄像机跟随技能

来源：抖音视频「AI游戏开发必学｜摄像机跟随」演示的 PhantomCamera（Godot 4 插件，https://github.com/ramokz/phantom-camera ）9 种摄像机行为。插件本体 UE5 不能用，这里给的是 9 种行为在 UE5 / XunProject 的落地方法。

## 使用时机

- 需求涉及：镜头跟随、过场 / 对话 / Boss 开场镜头、镜头缩放、肩上偏移、死区、镜头模式平滑切换。
- 需要评估某个摄像机方案能不能放进 Xun。

## 开工前必读

1. `references/camera-baseline.md`：Xun 现有相机实现与参数（改代码前读源码核对，行号会漂）。
2. `references/modes-recipes.md`：9 种模式的 UE5 做法、API 和优先级。

## 执行流程

1. 读源码：`Source/XunGame/Character/XunPlayerCharacter.cpp/.h` 的 `CameraBoom`、`FollowCamera`、`Tick`、`HandleLookInput`、`HandleZoomInput`。
2. 选模式：只做需求指定的一项。默认优先级 P1 模式切换 Tweening（`SetViewTargetWithBlend`）；P2 `SocketOffset` 肩上偏移、Framed 死区；团体跟随、路径跟随、LookAt 多目标对单人 Xun 默认不做。
3. 改动范围：只动相机（`XunPlayerCharacter` 相机绑定，或新增 CameraActor / 相机调度类）。禁碰：战斗结算、数值表、规则子系统、HUD 数值、IMC 键位。
4. 编写约束：C++ 0 注释；沿用现有命名和风格；不引入第三方插件或外部素材。
5. 验证：编译 `Result: Succeeded`；跑探针验证行为；作者实机验手感后才算过。

## 停工边界

实现需求如果必须改 HUD、规则子系统、数值表或 IMC 才能完成，停工汇报，不要顺手改。