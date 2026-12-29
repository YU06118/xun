// 模块：XunAnimInstance，向 AnimBP 暴露移动速度与格挡状态。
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
};