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
