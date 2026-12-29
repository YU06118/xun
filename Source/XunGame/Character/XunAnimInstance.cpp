// 模块：XunAnimInstance 实现，同步速度与格挡状态到动画实例。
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

	Speed = Character->GetVelocity().Size2D();
	bBlocking = Character->IsBlocking();
}