// 模块：XunMovementTestGameMode，移动测试关卡的专属 GameMode 配置。
#pragma once

#include "CoreMinimal.h"
#include "Core/XunGameMode.h"
#include "XunMovementTestGameMode.generated.h"

UCLASS(Blueprintable)
class XUNGAME_API AXunMovementTestGameMode : public AXunGameMode
{
	GENERATED_BODY()

public:
	AXunMovementTestGameMode();

	virtual void StartPlay() override;
	virtual void HandleStartingNewPlayer_Implementation(APlayerController* NewPlayer) override;

private:
	void ApplyMovementTestSetup();
};
