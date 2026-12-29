// 模块：XunGameMode，控制游戏流程与返回序章的重置请求。
#pragma once

#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "XunGameMode.generated.h"

UCLASS(Blueprintable)
class XUNGAME_API AXunGameMode : public AGameModeBase
{
	GENERATED_BODY()

public:
	AXunGameMode();

	UFUNCTION(BlueprintCallable, Category = "Xun|Flow")
	void RequestResetToPrologue();
};
