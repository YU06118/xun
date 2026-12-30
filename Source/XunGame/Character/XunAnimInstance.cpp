// 模块：角色动画实例每帧速度平滑与格挡状态同步
#include "Character/XunAnimInstance.h"
#include "Character/XunPlayerCharacter.h"

void UXunAnimInstance::NativeUpdateAnimation(float DeltaSeconds)
{
	Super::NativeUpdateAnimation(DeltaSeconds);

	const AXunPlayerCharacter* Character = Cast<AXunPlayerCharacter>(TryGetPawnOwner());
	if (!Character)
	{
		return;
	}

	const float RawSpeed = Character->GetVelocity().Size2D();
	const float DeadZone = FMath::Max(0.0f, SpeedDeadZone);
	const float TargetSpeed = RawSpeed <= DeadZone ? 0.0f : RawSpeed;
	const float Smoothing = FMath::Max(0.001f, SpeedSmoothing);
	Speed = FMath::FInterpTo(Speed, TargetSpeed, DeltaSeconds, Smoothing);
	if (Speed <= DeadZone)
	{
		Speed = 0.0f;
	}
	bBlocking = Character->IsBlocking();
}