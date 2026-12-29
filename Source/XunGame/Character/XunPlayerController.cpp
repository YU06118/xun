// 模块：XunPlayerController 实现，管理输入上下文、映射与输入模式。
#include "Character/XunPlayerController.h"
#include "Character/XunPlayerCharacter.h"
#include "Engine/GameInstance.h"
#include "Engine/LocalPlayer.h"
#include "Engine/World.h"
#include "EnhancedInputSubsystems.h"
#include "InputMappingContext.h"
#include "Systems/XunPrologueSubsystem.h"

void AXunPlayerController::BeginPlay()
{
	Super::BeginPlay();
	ApplyMappingContextForState(ResolveCurrentPrologueState());
	ApplyPrologueStateToPawn(ResolveCurrentPrologueState());
	if (UXunPrologueSubsystem* PrologueSubsystem = GetPrologueSubsystem())
	{
		PrologueSubsystem->OnPrologueStateChanged.AddUniqueDynamic(this, &AXunPlayerController::HandlePrologueStateChanged);
		PrologueSubsystem->SyncWithGameInstanceState();
		ApplyMappingContextForState(PrologueSubsystem->GetPrologueState());
		ApplyPrologueStateToPawn(PrologueSubsystem->GetPrologueState());
	}
}

void AXunPlayerController::EndPlay(const EEndPlayReason::Type EndPlayReason)
{
	if (UXunPrologueSubsystem* PrologueSubsystem = GetPrologueSubsystem())
	{
		PrologueSubsystem->OnPrologueStateChanged.RemoveDynamic(this, &AXunPlayerController::HandlePrologueStateChanged);
	}
	Super::EndPlay(EndPlayReason);
}

void AXunPlayerController::OnPossess(APawn* InPawn)
{
	Super::OnPossess(InPawn);
	const EPrologueState CurrentState = ResolveCurrentPrologueState();
	ApplyMappingContextForState(CurrentState);
	ApplyPrologueStateToPawn(CurrentState);
}

void AXunPlayerController::ApplyMappingContextForState(EPrologueState NewState)
{
	CurrentAppliedState = NewState;
	UEnhancedInputLocalPlayerSubsystem* InputSubsystem = GetXunInputSubsystem();
	if (!InputSubsystem)
	{
		UE_LOG(LogTemp, Warning, TEXT("[XunInput] mapping skipped state=%d local_player_input_missing=1"), static_cast<int32>(NewState));
		return;
	}
	if (PrologueMappingContext)
	{
		InputSubsystem->RemoveMappingContext(PrologueMappingContext);
	}
	if (DefaultMappingContext)
	{
		InputSubsystem->RemoveMappingContext(DefaultMappingContext);
	}
	if (CombatMappingContext)
	{
		InputSubsystem->RemoveMappingContext(CombatMappingContext);
	}
	const bool bPreferCombat = CombatMappingContext != nullptr && (bUseCombatMapping || NewState == EPrologueState::Bound);
	const UInputMappingContext* DesiredContext = nullptr;
	if (bPreferCombat)
	{
		DesiredContext = CombatMappingContext.Get();
	}
	else
	{
		DesiredContext = NewState == EPrologueState::Bound ? DefaultMappingContext.Get() : PrologueMappingContext.Get();
	}
	if (DesiredContext)
	{
		InputSubsystem->AddMappingContext(DesiredContext, 0);
	}
	const FString ContextName = DesiredContext ? DesiredContext->GetName() : FString(TEXT("None"));
	UE_LOG(LogTemp, Warning, TEXT("[XunInput] mapping state=%d context=%s combat_flag=%d prefer_combat=%d"), static_cast<int32>(NewState), *ContextName, bUseCombatMapping ? 1 : 0, bPreferCombat ? 1 : 0);
}

void AXunPlayerController::ApplyCombatMapping()
{
	bUseCombatMapping = true;
	ApplyMappingContextForState(ResolveCurrentPrologueState());
}

void AXunPlayerController::EnterCharCreateInputMode()
{
	FInputModeGameAndUI InputMode;
	InputMode.SetLockMouseToViewportBehavior(EMouseLockMode::DoNotLock);
	InputMode.SetHideCursorDuringCapture(false);
	SetInputMode(InputMode);
	bShowMouseCursor = true;
}

void AXunPlayerController::EnterGameplayInputMode()
{
	FInputModeGameOnly InputMode;
	SetInputMode(InputMode);
	bShowMouseCursor = false;
}

void AXunPlayerController::HandlePrologueStateChanged(EPrologueState NewState)
{
	ApplyMappingContextForState(NewState);
	ApplyPrologueStateToPawn(NewState);
	if (NewState == EPrologueState::SelectingCharacter)
	{
		EnterCharCreateInputMode();
	}
	else
	{
		EnterGameplayInputMode();
	}
}

UEnhancedInputLocalPlayerSubsystem* AXunPlayerController::GetXunInputSubsystem() const
{
	return ULocalPlayer::GetSubsystem<UEnhancedInputLocalPlayerSubsystem>(GetLocalPlayer());
}

UXunPrologueSubsystem* AXunPlayerController::GetPrologueSubsystem() const
{
	const UWorld* World = GetWorld();
	const UGameInstance* GameInstance = World ? World->GetGameInstance() : nullptr;
	return GameInstance ? GameInstance->GetSubsystem<UXunPrologueSubsystem>() : nullptr;
}

EPrologueState AXunPlayerController::ResolveCurrentPrologueState() const
{
	if (const UXunPrologueSubsystem* PrologueSubsystem = GetPrologueSubsystem())
	{
		return PrologueSubsystem->GetPrologueState();
	}
	return CurrentAppliedState;
}

void AXunPlayerController::ApplyPrologueStateToPawn(EPrologueState NewState)
{
	if (AXunPlayerCharacter* XunCharacter = Cast<AXunPlayerCharacter>(GetPawn()))
	{
		XunCharacter->SetPrologueState(NewState);
	}
}
