// 模块：角色动画实例参数与速度平滑
#pragma once

#include "CoreMinimal.h"
#include "Animation/AnimInstance.h"
#include "XunAnimInstance.generated.h"

UCLASS(BlueprintType, Blueprintable)
class XUNGAME_API UXunAnimInstance : public UAnimInstance
{
	GENERATED_BODY()

public:
	virtual void NativeUpdateAnimation(float DeltaSeconds) override;

	UPROPERTY(BlueprintReadOnly, Category = "Xun|Anim")
	float Speed = 0.0f;

	UPROPERTY(BlueprintReadOnly, Category = "Xun|Anim")
	bool bBlocking = false;

	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Xun|Anim")
	float SpeedSmoothing = 14.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Xun|Anim")
	float SpeedDeadZone = 5.0f;
};