// 模块：XunMovementTestGameMode 实现，初始化移动测试场景与玩家设置。
#include "Core/XunMovementTestGameMode.h"
#include "Character/XunPlayerCharacter.h"
#include "Character/XunPlayerController.h"
#include "Character/XunStaminaComponent.h"
#include "Engine/World.h"
#include "GameFramework/PlayerController.h"
#include "UI/XunCombatHUD.h"

AXunMovementTestGameMode::AXunMovementTestGameMode()
{
	HUDClass = AXunCombatHUD::StaticClass();
}

void AXunMovementTestGameMode::StartPlay()
{
	Super::StartPlay();
	ApplyMovementTestSetup();
}

void AXunMovementTestGameMode::HandleStartingNewPlayer_Implementation(APlayerController* NewPlayer)
{
	Super::HandleStartingNewPlayer_Implementation(NewPlayer);
	ApplyMovementTestSetup();
}

void AXunMovementTestGameMode::ApplyMovementTestSetup()
{
	UWorld* World = GetWorld();
	if (!World)
	{
		return;
	}
	APlayerController* PlayerController = World->GetFirstPlayerController();
	if (!PlayerController)
	{
		return;
	}
	if (AXunPlayerController* XunController = Cast<AXunPlayerController>(PlayerController))
	{
		XunController->ApplyCombatMapping();
	}
	if (AXunPlayerCharacter* XunCharacter = Cast<AXunPlayerCharacter>(PlayerController->GetPawn()))
	{
		XunCharacter->SetPrologueState(EPrologueState::Bound);
		XunCharacter->SetDoubleJumpUnlocked(true);
		XunCharacter->SetChapterMovementMode(true);
		if (UXunStaminaComponent* Stamina = XunCharacter->StaminaComponent)
		{
			Stamina->RestoreFullStamina();
		}
		UE_LOG(LogTemp, Warning, TEXT("[XunMovementTest] movement test setup applied"));
	}
}
