// 模块：XunGameMode 实现，处理游戏流程与序章重置。
#include "Core/XunGameMode.h"
#include "Character/XunPlayerCharacter.h"
#include "Character/XunPlayerController.h"
#include "Core/XunGameInstanceSubsystem.h"
#include "Engine/GameInstance.h"
#include "Engine/World.h"
#include "Kismet/GameplayStatics.h"
#include "Systems/XunPrologueSubsystem.h"

AXunGameMode::AXunGameMode()
{
	DefaultPawnClass = AXunPlayerCharacter::StaticClass();
	PlayerControllerClass = AXunPlayerController::StaticClass();
}

void AXunGameMode::RequestResetToPrologue()
{
	UWorld* World = GetWorld();
	if (!World)
	{
		return;
	}
	UGameInstance* GameInstance = World->GetGameInstance();
	if (!GameInstance)
	{
		return;
	}
	if (UXunPrologueSubsystem* PrologueSubsystem = GameInstance->GetSubsystem<UXunPrologueSubsystem>())
	{
		PrologueSubsystem->ResetPrologueFlow();
	}
	else if (UXunGameInstanceSubsystem* StateSubsystem = GameInstance->GetSubsystem<UXunGameInstanceSubsystem>())
	{
		StateSubsystem->ResetToNewGame();
	}
	const FString CurrentLevelName = UGameplayStatics::GetCurrentLevelName(World, true);
	if (!CurrentLevelName.IsEmpty())
	{
		UGameplayStatics::OpenLevel(World, FName(*CurrentLevelName));
	}
}
