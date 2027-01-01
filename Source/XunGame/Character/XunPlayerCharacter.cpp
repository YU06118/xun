// 模块：玩家角色移动与战斗控制
#include "Character/XunPlayerCharacter.h"
#include "Camera/CameraComponent.h"
#include "Character/XunStaminaComponent.h"
#include "Combat/XunBossBase.h"
#include "Combat/XunEnemyHealthComponent.h"
#include "Combat/XunEnemyBase.h"
#include "Combat/XunHeightBandLibrary.h"
#include "Combat/XunTrainingDummy.h"
#include "Components/CapsuleComponent.h"
#include "Core/XunDataSubsystem.h"
#include "Core/XunGameInstanceSubsystem.h"
#include "Core/XunPlayerStatsComponent.h"
#include "Core/XunSaveSubsystem.h"
#include "Engine/Engine.h"
#include "Engine/GameInstance.h"
#include "Engine/World.h"
#include "EngineUtils.h"
#include "EnhancedInputComponent.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/Controller.h"
#include "GameFramework/SpringArmComponent.h"
#include "InputAction.h"
#include "Kismet/GameplayStatics.h"
#include "Systems/XunCh1RuleTestDirector.h"
#include "Systems/XunGhostSubsystem.h"
#include "Systems/XunInteractableComponent.h"
#include "Systems/XunPrologueSubsystem.h"
#include "Systems/XunRuleSubsystem.h"
#include "Systems/XunWineSubsystem.h"

AXunPlayerCharacter::AXunPlayerCharacter()
{
	PrimaryActorTick.bCanEverTick = true;

	bUseControllerRotationPitch = false;
	bUseControllerRotationYaw = false;
	bUseControllerRotationRoll = false;

	if (UCharacterMovementComponent* MovementComponent = GetCharacterMovement())
	{
		MovementComponent->bOrientRotationToMovement = true;
	}

	CameraBoom = CreateDefaultSubobject<USpringArmComponent>(TEXT("CameraBoom"));
	CameraBoom->SetupAttachment(RootComponent);
	CameraBoom->TargetArmLength = OpenAreaArmLength;
	CameraBoom->bUsePawnControlRotation = true;
	CameraBoom->bDoCollisionTest = true;
	CameraBoom->ProbeChannel = ECC_WorldStatic;
	CameraBoom->ProbeSize = SpringArmProbeSize;
	CameraBoom->bInheritPitch = true;
	CameraBoom->bInheritYaw = true;
	CameraBoom->bInheritRoll = false;

	FollowCamera = CreateDefaultSubobject<UCameraComponent>(TEXT("FollowCamera"));
	FollowCamera->SetupAttachment(CameraBoom, USpringArmComponent::SocketName);
	FollowCamera->bUsePawnControlRotation = false;

	StaminaComponent = CreateDefaultSubobject<UXunStaminaComponent>(TEXT("StaminaComponent"));
	PlayerStatsComponent = CreateDefaultSubobject<UXunPlayerStatsComponent>(TEXT("PlayerStatsComponent"));

	JumpMaxCount = 1;
	PrologueState = EPrologueState::Unbound;
	bNarrowSceneCamera = false;
	ZoomArmLength = OpenAreaArmLength;
	ApplyMovementState();
}

void AXunPlayerCharacter::BeginPlay()
{
	Super::BeginPlay();
	LoadMovementConfig();
	LoadCombatRow(BlockRow, BlockConfig);
	SyncPrologueStateFromGameInstance();
	if (PlayerStatsComponent)
	{
		PlayerStatsComponent->InitFromDataTable(InitialRealmRowName);
	}
}

void AXunPlayerCharacter::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);
	if (CameraBoom)
	{
		const float BaseArmLength = bNarrowSceneCamera ? FMath::Min(ZoomArmLength, NarrowSceneArmLength) : ZoomArmLength;
		CameraBoom->TargetArmLength = FMath::FInterpTo(CameraBoom->TargetArmLength, BaseArmLength, DeltaSeconds, CameraArmInterpSpeed);
	}
	TickMovementAbilities(DeltaSeconds);
	if (UXunWineSubsystem* WineSubsystem = GetWineSubsystem())
	{
		if (WineSubsystem->IsDrinking())
		{
			const UCharacterMovementComponent* Movement = GetCharacterMovement();
			if (Movement && (Movement->IsFalling() || Movement->MovementMode != MOVE_Walking))
			{
				UE_LOG(LogTemp, Warning, TEXT("[XunWine] drink interrupted reason=jump_airborne"));
				WineSubsystem->InterruptDrinking();
			}
		}
		WineSubsystem->TickWineSystem(DeltaSeconds);
	}
	ApplyMovementState();
	TickLightAttackHold(DeltaSeconds);
	TickCombat(DeltaSeconds);
	RefreshInteractionPrompt();
	if (GEngine && bShowDebugText)
	{
		GEngine->AddOnScreenDebugMessage(0x5201, 0.0f, FColor::Cyan, FString::Printf(TEXT("[M2] %s"), *GetMovementDebugState()));
		GEngine->AddOnScreenDebugMessage(0x5203, 0.0f, FColor::Magenta, FString::Printf(TEXT("[M2C] %s"), *GetCombatDebugState()));
	}
	TickGreyPostProcess(DeltaSeconds);
}

void AXunPlayerCharacter::SetupPlayerInputComponent(UInputComponent* PlayerInputComponent)
{
	Super::SetupPlayerInputComponent(PlayerInputComponent);
	UEnhancedInputComponent* EnhancedInputComponent = Cast<UEnhancedInputComponent>(PlayerInputComponent);
	if (!EnhancedInputComponent)
	{
		return;
	}
	if (MoveAction)
	{
		EnhancedInputComponent->BindAction(MoveAction, ETriggerEvent::Triggered, this, &AXunPlayerCharacter::HandleMoveInput);
	}
	if (LookAction)
	{
		EnhancedInputComponent->BindAction(LookAction, ETriggerEvent::Triggered, this, &AXunPlayerCharacter::HandleLookInput);
	}
	if (ZoomAction)
	{
		EnhancedInputComponent->BindAction(ZoomAction, ETriggerEvent::Triggered, this, &AXunPlayerCharacter::HandleZoomInput);
	}
	if (InteractAction)
	{
		EnhancedInputComponent->BindAction(InteractAction, ETriggerEvent::Started, this, &AXunPlayerCharacter::HandleInteractInput);
	}
	if (JumpAction)
	{
		EnhancedInputComponent->BindAction(JumpAction, ETriggerEvent::Started, this, &AXunPlayerCharacter::HandleJumpInput);
	}
	if (DodgeAction)
	{
		EnhancedInputComponent->BindAction(DodgeAction, ETriggerEvent::Started, this, &AXunPlayerCharacter::HandleDodgeInput);
	}
	if (SprintAction)
	{
		EnhancedInputComponent->BindAction(SprintAction, ETriggerEvent::Started, this, &AXunPlayerCharacter::HandleSprintStart);
		EnhancedInputComponent->BindAction(SprintAction, ETriggerEvent::Completed, this, &AXunPlayerCharacter::HandleSprintStop);
	}
	if (RetryAction)
	{
		EnhancedInputComponent->BindAction(RetryAction, ETriggerEvent::Started, this, &AXunPlayerCharacter::HandleRetryInput);
	}
	if (LightAttackAction)
	{
		EnhancedInputComponent->BindAction(LightAttackAction, ETriggerEvent::Started, this, &AXunPlayerCharacter::HandleLightAttackInput);
		EnhancedInputComponent->BindAction(LightAttackAction, ETriggerEvent::Completed, this, &AXunPlayerCharacter::HandleLightAttackCompleted);
		EnhancedInputComponent->BindAction(LightAttackAction, ETriggerEvent::Canceled, this, &AXunPlayerCharacter::HandleLightAttackCanceled);
	}
	if (HeavyAttackAction)
	{
		EnhancedInputComponent->BindAction(HeavyAttackAction, ETriggerEvent::Started, this, &AXunPlayerCharacter::HandleHeavyAttackInput);
	}
	if (BlockAction)
	{
		EnhancedInputComponent->BindAction(BlockAction, ETriggerEvent::Started, this, &AXunPlayerCharacter::HandleBlockStart);
		EnhancedInputComponent->BindAction(BlockAction, ETriggerEvent::Completed, this, &AXunPlayerCharacter::HandleBlockStop);
		EnhancedInputComponent->BindAction(BlockAction, ETriggerEvent::Canceled, this, &AXunPlayerCharacter::HandleBlockStop);
	}
	if (Skill1Action)
	{
		EnhancedInputComponent->BindAction(Skill1Action, ETriggerEvent::Started, this, &AXunPlayerCharacter::HandleSkill1Input);
	}
	if (Skill2Action)
	{
		EnhancedInputComponent->BindAction(Skill2Action, ETriggerEvent::Started, this, &AXunPlayerCharacter::HandleSkill2Input);
	}
	if (Skill3Action)
	{
		EnhancedInputComponent->BindAction(Skill3Action, ETriggerEvent::Started, this, &AXunPlayerCharacter::HandleSkill3Input);
	}
	if (PressLineAction)
	{
		EnhancedInputComponent->BindAction(PressLineAction, ETriggerEvent::Started, this, &AXunPlayerCharacter::HandlePressLineInput);
	}
	if (UltimateAction)
	{
		EnhancedInputComponent->BindAction(UltimateAction, ETriggerEvent::Started, this, &AXunPlayerCharacter::HandleUltimateInput);
	}
	if (DebugToggleAction)
	{
		EnhancedInputComponent->BindAction(DebugToggleAction, ETriggerEvent::Started, this, &AXunPlayerCharacter::HandleDebugToggleInput);
	}
	if (QuickSlot1Action)
	{
		EnhancedInputComponent->BindAction(QuickSlot1Action, ETriggerEvent::Started, this, &AXunPlayerCharacter::HandleQuickSlot1Input);
	}
	if (QuickSlot2Action)
	{
		EnhancedInputComponent->BindAction(QuickSlot2Action, ETriggerEvent::Started, this, &AXunPlayerCharacter::HandleQuickSlot2Input);
	}
	if (QuickSlot3Action)
	{
		EnhancedInputComponent->BindAction(QuickSlot3Action, ETriggerEvent::Started, this, &AXunPlayerCharacter::HandleQuickSlot3Input);
	}
	if (QuickSlot4Action)
	{
		EnhancedInputComponent->BindAction(QuickSlot4Action, ETriggerEvent::Started, this, &AXunPlayerCharacter::HandleQuickSlot4Input);
	}
#if !UE_BUILD_SHIPPING
	if (DebugDamageBossAction)
	{
		EnhancedInputComponent->BindAction(DebugDamageBossAction, ETriggerEvent::Started, this, &AXunPlayerCharacter::HandleDebugDamageBossInput);
	}
#endif
	const FString Skill1Name = Skill1Action ? Skill1Action->GetName() : FString(TEXT("None"));
	const FString Skill2Name = Skill2Action ? Skill2Action->GetName() : FString(TEXT("None"));
	const FString Skill3Name = Skill3Action ? Skill3Action->GetName() : FString(TEXT("None"));
	const FString PressLineName = PressLineAction ? PressLineAction->GetName() : FString(TEXT("None"));
	const FString UltimateName = UltimateAction ? UltimateAction->GetName() : FString(TEXT("None"));
	UE_LOG(LogTemp, Warning, TEXT("[XunInput] bind ready skill1=%s skill2=%s skill3=%s pressline=%s ultimate=%s block=%d move=%d look=%d zoom=%d interact=%d qs1=%d qs2=%d qs3=%d qs4=%d"), *Skill1Name, *Skill2Name, *Skill3Name, *PressLineName, *UltimateName, BlockAction ? 1 : 0, MoveAction ? 1 : 0, LookAction ? 1 : 0, ZoomAction ? 1 : 0, InteractAction ? 1 : 0, QuickSlot1Action ? 1 : 0, QuickSlot2Action ? 1 : 0, QuickSlot3Action ? 1 : 0, QuickSlot4Action ? 1 : 0);
}

void AXunPlayerCharacter::SetPrologueState(EPrologueState NewState)
{
	PrologueState = NewState;
	ApplyMovementState();
}

EPrologueState AXunPlayerCharacter::GetPrologueState() const
{
	return PrologueState;
}

void AXunPlayerCharacter::SyncPrologueStateFromGameInstance()
{
	const UGameInstance* GameInstance = GetWorld() ? GetWorld()->GetGameInstance() : nullptr;
	if (const UXunGameInstanceSubsystem* XunState = GameInstance ? GameInstance->GetSubsystem<UXunGameInstanceSubsystem>() : nullptr)
	{
		bDoubleJumpUnlocked = XunState->IsDoubleJumpUnlocked();
		SetPrologueState(XunState->IsPrologueBound() ? EPrologueState::Bound : EPrologueState::Unbound);
		return;
	}
	SetPrologueState(EPrologueState::Unbound);
}

void AXunPlayerCharacter::SetDoubleJumpUnlocked(bool bUnlocked)
{
	bDoubleJumpUnlocked = bUnlocked;
	ApplyMovementState();
}

bool AXunPlayerCharacter::IsDoubleJumpUnlocked() const
{
	return bDoubleJumpUnlocked;
}

bool AXunPlayerCharacter::IsAttackAllowed() const
{
	return PrologueState == EPrologueState::Bound;
}

bool AXunPlayerCharacter::IsSkillAllowed() const
{
	return PrologueState == EPrologueState::Bound;
}

bool AXunPlayerCharacter::IsBlockAllowed() const
{
	return PrologueState == EPrologueState::Bound;
}

bool AXunPlayerCharacter::IsDodgeAllowed() const
{
	return PrologueState == EPrologueState::Bound;
}

bool AXunPlayerCharacter::IsJumpAllowed() const
{
	return PrologueState == EPrologueState::Bound;
}

bool AXunPlayerCharacter::IsDoubleJumpAllowed() const
{
	return PrologueState == EPrologueState::Bound && bDoubleJumpUnlocked;
}

void AXunPlayerCharacter::SetNarrowSceneCamera(bool bNarrow)
{
	bNarrowSceneCamera = bNarrow;
}

bool AXunPlayerCharacter::IsNarrowSceneCamera() const
{
	return bNarrowSceneCamera;
}

UXunInteractableComponent* AXunPlayerCharacter::FindBestInteractable()
{
	UWorld* World = GetWorld();
	if (!World)
	{
		return nullptr;
	}
	UXunInteractableComponent* BestInteractable = nullptr;
	float BestDistanceSq = 0.0f;
	const FVector Origin = GetInteractionOrigin();
	for (TActorIterator<AActor> ActorIt(World); ActorIt; ++ActorIt)
	{
		TArray<UXunInteractableComponent*> ActorInteractables;
		ActorIt->GetComponents(ActorInteractables);
		for (UXunInteractableComponent* Interactable : ActorInteractables)
		{
			if (!Interactable || !Interactable->IsAvailableForState(PrologueState))
			{
				continue;
			}
			const float RadiusCm = Interactable->GetInteractRadiusCm();
			if (RadiusCm <= 0.0f)
			{
				continue;
			}
			const float DistanceSq = FVector::DistSquared(Origin, GetInteractableLocation(Interactable));
			if (DistanceSq > RadiusCm * RadiusCm)
			{
				continue;
			}
			if (!BestInteractable || DistanceSq < BestDistanceSq)
			{
				BestInteractable = Interactable;
				BestDistanceSq = DistanceSq;
			}
		}
	}
	return BestInteractable;
}

bool AXunPlayerCharacter::TryInteract()
{
	UXunInteractableComponent* Interactable = FindBestInteractable();
	if (!Interactable)
	{
		return false;
	}
	UWorld* World = GetWorld();
	const UGameInstance* GameInstance = World ? World->GetGameInstance() : nullptr;
	UXunPrologueSubsystem* PrologueSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunPrologueSubsystem>() : nullptr;
	UXunRuleSubsystem* RuleSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunRuleSubsystem>() : nullptr;
	UXunGhostSubsystem* GhostSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunGhostSubsystem>() : nullptr;
	AXunCh1RuleTestDirector* Director = nullptr;
	if (World)
	{
		for (TActorIterator<AXunCh1RuleTestDirector> DirectorIt(World); DirectorIt; ++DirectorIt)
		{
			Director = *DirectorIt;
			break;
		}
	}
	if (PrologueSubsystem)
	{
		switch (Interactable->GetInteractKind())
		{
		case EXunInteractKind::Clue:
			PrologueSubsystem->ReadRuleClue(Interactable->GetClueRuleRow());
			if (RuleSubsystem && Interactable->GetClueRuleRow() == FName(TEXT("G1-H")))
			{
				RuleSubsystem->NotifyG1HFound();
			}
			break;
		case EXunInteractKind::BindPrologue:
			PrologueSubsystem->BeginBindSequence();
			break;
		case EXunInteractKind::Shrine:
			PrologueSubsystem->NotifyShrineEntered();
			if (RuleSubsystem)
			{
				RuleSubsystem->ClearAllMarksAtShrine();
			}
			if (PlayerStatsComponent)
			{
				PlayerStatsComponent->RestoreHealth(PlayerStatsComponent->GetMaxHealth());
			}
			if (GhostSubsystem && GhostSubsystem->HasActiveGhostRole() && GhostSubsystem->GetRecoveryLevel() > 0)
			{
				GhostSubsystem->ReduceRecovery(1);
			}
			if (bPersistSaveOnShrine)
			{
				if (UXunSaveSubsystem* SaveSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunSaveSubsystem>() : nullptr)
				{
					SaveSubsystem->SaveStateToAutoSlot();
				}
			}
			break;
		case EXunInteractKind::FieldDummyGate:
			PrologueSubsystem->TryOpenFieldDummyGate(Interactable->GetLinkedMonsterRowName());
			if (RuleSubsystem)
			{
				RuleSubsystem->NotifyPuppetDialogueCompleted(RuleSubsystem->IsNighttime());
			}
			break;
		case EXunInteractKind::HighGround:
			PrologueSubsystem->ReadRuleClue(Interactable->GetClueRuleRow());
			if (RuleSubsystem)
			{
				RuleSubsystem->NotifyPlayerReachedHighGround();
			}
			break;
		case EXunInteractKind::VillageConsumable:
			if (RuleSubsystem)
			{
				RuleSubsystem->NotifyVillageConsumableUsed(EXunVillageConsumableType::LeesPoolWater);
			}
			break;
		case EXunInteractKind::AffairAnchor:
			if (GhostSubsystem)
			{
				GhostSubsystem->InteractGhostRolePoint(Interactable->GetInteractPointId());
			}
			break;
		case EXunInteractKind::TestSwitch:
			if (Director)
			{
				Director->HandleTestSwitch(Interactable->GetInteractPointId());
			}
			break;
		default:
			break;
		}
	}
	Interactable->NotifyInteracted(this);
	UE_LOG(LogTemp, Warning, TEXT("[XunInteract] F -> %s kind=%d"), *Interactable->GetInteractPointId().ToString(), static_cast<int32>(Interactable->GetInteractKind()));
	if (GEngine)
	{
		GEngine->AddOnScreenDebugMessage(0x51A2, 1.5f, FColor::Green, FString::Printf(TEXT("[XunInteract] %s"), *Interactable->GetInteractPointId().ToString()));
	}
	return true;
}

void AXunPlayerCharacter::RefreshInteractionPrompt()
{
	UWorld* World = GetWorld();
	if (!World)
	{
		return;
	}
	UXunInteractableComponent* BestInteractable = nullptr;
	float BestDistanceSq = 0.0f;
	const FVector Origin = GetInteractionOrigin();
	TArray<UXunInteractableComponent*> AllInteractables;
	for (TActorIterator<AActor> ActorIt(World); ActorIt; ++ActorIt)
	{
		TArray<UXunInteractableComponent*> ActorInteractables;
		ActorIt->GetComponents(ActorInteractables);
		AllInteractables.Append(ActorInteractables);
	}
	for (UXunInteractableComponent* Interactable : AllInteractables)
	{
		if (!Interactable || !Interactable->IsAvailableForState(PrologueState))
		{
			continue;
		}
		const float RadiusCm = Interactable->GetInteractRadiusCm();
		if (RadiusCm <= 0.0f)
		{
			continue;
		}
		const float DistanceSq = FVector::DistSquared(Origin, GetInteractableLocation(Interactable));
		if (DistanceSq > RadiusCm * RadiusCm)
		{
			continue;
		}
		if (!BestInteractable || DistanceSq < BestDistanceSq)
		{
			BestInteractable = Interactable;
			BestDistanceSq = DistanceSq;
		}
	}
	const FName BestPointId = BestInteractable ? BestInteractable->GetInteractPointId() : NAME_None;
	if (BestPointId != LastPromptPointId)
	{
		LastPromptPointId = BestPointId;
		if (BestInteractable)
		{
			UE_LOG(LogTemp, Warning, TEXT("[XunInteract] in range %s dist=%.1f radius=%.1f"), *BestPointId.ToString(), FMath::Sqrt(BestDistanceSq), BestInteractable->GetInteractRadiusCm());
			if (GEngine)
			{
				GEngine->AddOnScreenDebugMessage(0x51A1, 2.0f, FColor::Yellow, FString::Printf(TEXT("[XunInteract] %s  [F]"), *BestPointId.ToString()));
			}
		}
		else
		{
			UE_LOG(LogTemp, Warning, TEXT("[XunInteract] left interact range"));
			if (GEngine)
			{
				GEngine->RemoveOnScreenDebugMessage(0x51A1);
			}
		}
	}
	for (UXunInteractableComponent* Interactable : AllInteractables)
	{
		if (Interactable)
		{
			Interactable->SetPromptVisible(Interactable == BestInteractable);
		}
	}
}

bool AXunPlayerCharacter::CanJumpInternal_Implementation() const
{
	if (!IsJumpAllowed())
	{
		return false;
	}
	return Super::CanJumpInternal_Implementation();
}

void AXunPlayerCharacter::ApplyMovementState()
{
	const bool bBound = PrologueState == EPrologueState::Bound;
	const float PrologueSpeed = bMovementConfigLoaded ? MovementConfig.PrologueMoveSpeed : PrologueMoveSpeed;
	const float ChapterSpeed = bMovementConfigLoaded ? MovementConfig.ChapterMoveSpeed : ChapterMoveSpeed;
	if (UCharacterMovementComponent* Movement = GetCharacterMovement())
	{
		bSprinting = false;
		const UXunWineSubsystem* WineSubsystem = GetWineSubsystem();
		const float WineSpeedMultiplier = WineSubsystem ? WineSubsystem->GetCurrentMoveSpeedMultiplier() : 1.0f;
		const float TargetSpeed = (bChapterMovementMode ? ChapterSpeed : PrologueSpeed) * WineSpeedMultiplier;
		const float PreviousMaxSpeed = Movement->MaxWalkSpeed;
		Movement->MaxWalkSpeed = TargetSpeed;
		const FName CurrentTierRowName = WineSubsystem ? WineSubsystem->GetCurrentTierRowName() : NAME_None;
		if (CurrentTierRowName != LastWineTierRowName)
		{
			const FString CurrentTierName = WineSubsystem ? WineSubsystem->GetDrunkennessTierName() : FString();
			UE_LOG(LogTemp, Warning, TEXT("[XunWine] tier change old=%s new=%s drunkenness=%.3f max_speed=%.1f->%.1f"), LastWineTierName.IsEmpty() ? TEXT("None") : *LastWineTierName, CurrentTierName.IsEmpty() ? TEXT("None") : *CurrentTierName, WineSubsystem ? WineSubsystem->GetDrunkenness() : 0.0f, PreviousMaxSpeed, TargetSpeed);
			LastWineTierName = CurrentTierName;
			LastWineTierRowName = CurrentTierRowName;
		}
	}
	JumpMaxCount = (bBound && bDoubleJumpUnlocked) ? 2 : 1;
}

UXunWineSubsystem* AXunPlayerCharacter::GetWineSubsystem() const
{
	const UWorld* World = GetWorld();
	const UGameInstance* GameInstance = World ? World->GetGameInstance() : nullptr;
	return GameInstance ? GameInstance->GetSubsystem<UXunWineSubsystem>() : nullptr;
}

void AXunPlayerCharacter::LoadMovementConfig()
{
	const UWorld* World = GetWorld();
	const UGameInstance* GameInstance = World ? World->GetGameInstance() : nullptr;
	const UXunDataSubsystem* DataSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunDataSubsystem>() : nullptr;
	bMovementConfigLoaded = false;
	if (DataSubsystem && DataSubsystem->FindMovementCombatRow(FName(TEXT("Default")), MovementConfig))
	{
		bMovementConfigLoaded = true;
	}
	else
	{
		UE_LOG(LogTemp, Error, TEXT("[XunMovement] DT_MovementCombat row missing: Default"));
	}
	if (bMovementConfigLoaded)
	{
		if (UCharacterMovementComponent* Movement = GetCharacterMovement())
		{
			Movement->JumpZVelocity = MovementConfig.JumpZVelocity;
		}
	}
	ApplyMovementState();
}

void AXunPlayerCharacter::SetChapterMovementMode(bool bEnabled)
{
	bChapterMovementMode = bEnabled;
	ApplyMovementState();
}

bool AXunPlayerCharacter::IsChapterMovementMode() const
{
	return bChapterMovementMode;
}

bool AXunPlayerCharacter::IsInvulnerable() const
{
	return bInvulnerable;
}

void AXunPlayerCharacter::HandleJumpInput(const FInputActionValue&)
{
	if (!IsJumpAllowed() || IsDead())
	{
		return;
	}
	UCharacterMovementComponent* Movement = GetCharacterMovement();
	if (!Movement || !CanJump())
	{
		return;
	}
	if (JumpCurrentCount == 0)
	{
		if (StaminaComponent && !StaminaComponent->TryConsumeFirstJump())
		{
			UE_LOG(LogTemp, Warning, TEXT("[XunMovement] jump blocked: stamina %.1f"), StaminaComponent->GetCurrentStamina());
			return;
		}
	}
	else if (JumpCurrentCount == 1)
	{
		if (!IsDoubleJumpAllowed())
		{
			return;
		}
		if (StaminaComponent && !StaminaComponent->TryConsumeDoubleJump())
		{
			UE_LOG(LogTemp, Warning, TEXT("[XunMovement] double jump blocked: stamina %.1f"), StaminaComponent->GetCurrentStamina());
			return;
		}
	}
	else
	{
		return;
	}
	Jump();
	UE_LOG(LogTemp, Warning, TEXT("[XunMovement] jump index=%d count=%d max=%d"), JumpCurrentCount, JumpCurrentCount, JumpMaxCount);
}

void AXunPlayerCharacter::HandleDodgeInput(const FInputActionValue&)
{
	if (!IsDodgeAllowed() || !bMovementConfigLoaded || !StaminaComponent || IsDead())
	{
		return;
	}
	UCharacterMovementComponent* Movement = GetCharacterMovement();
	if (!Movement)
	{
		return;
	}
	const bool bOnGround = Movement->IsMovingOnGround();
	if (bOnGround)
	{
		if (DodgeCooldownLeft > 0.0f)
		{
			return;
		}
		if (!StaminaComponent->TryConsumeGroundDodge())
		{
			UE_LOG(LogTemp, Warning, TEXT("[XunMovement] dodge blocked: stamina %.1f"), StaminaComponent->GetCurrentStamina());
			return;
		}
		DodgeDirection = ResolveDodgeDirection();
		DodgeTimeLeft = MovementConfig.DodgeDuration;
		DodgeCooldownLeft = MovementConfig.DodgeCooldown;
		DodgeElapsed = 0.0f;
		bDodging = true;
		bDodgeInAir = false;
		if (UXunWineSubsystem* WineSubsystem = GetWineSubsystem())
		{
			WineSubsystem->InterruptDrinking();
		}
		LaunchCharacter(DodgeDirection * MovementConfig.DodgeSpeed, true, false);
		if (DodgeMontage)
		{
			PlayAnimMontage(DodgeMontage);
		}
	}
	else
	{
		if (bAirDodgeUsed || AirDodgeCooldownLeft > 0.0f)
		{
			if (bAirDodgeUsed && GEngine)
			{
				GEngine->AddOnScreenDebugMessage(0x5202, 1.2f, FColor::Orange, TEXT("[M2] air roll already used this airtime"));
			}
			return;
		}
		if (!StaminaComponent->TryConsumeAirRoll())
		{
			UE_LOG(LogTemp, Warning, TEXT("[XunMovement] air roll blocked: stamina %.1f need %.1f"), StaminaComponent->GetCurrentStamina(), MovementConfig.StaminaAirDodgeCost);
			if (GEngine)
			{
				GEngine->AddOnScreenDebugMessage(0x5202, 1.2f, FColor::Red, FString::Printf(TEXT("[M2] air roll blocked: stamina %.0f/%.0f"), StaminaComponent->GetCurrentStamina(), MovementConfig.StaminaAirDodgeCost));
			}
			return;
		}
		DodgeDirection = ResolveDodgeDirection();
		DodgeTimeLeft = MovementConfig.AirDodgeDuration;
		AirDodgeCooldownLeft = MovementConfig.AirDodgeCooldown;
		DodgeElapsed = 0.0f;
		bDodging = true;
		bDodgeInAir = true;
		bAirDodgeUsed = true;
		if (UXunWineSubsystem* WineSubsystem = GetWineSubsystem())
		{
			WineSubsystem->InterruptDrinking();
		}
		FVector Velocity = DodgeDirection * MovementConfig.AirDodgeSpeed;
		Velocity.Z = 0.0f;
		LaunchCharacter(Velocity, true, true);
		if (AirDodgeMontage)
		{
			PlayAnimMontage(AirDodgeMontage);
		}
		if (GEngine)
		{
			GEngine->AddOnScreenDebugMessage(0x5202, 0.8f, FColor::Cyan, TEXT("[M2] air roll"));
		}
	}
	UE_LOG(LogTemp, Warning, TEXT("[XunMovement] dodge ground=%d dir=%s"), bOnGround ? 1 : 0, *DodgeDirection.ToCompactString());
}

void AXunPlayerCharacter::HandleSprintStart(const FInputActionValue&)
{
	bSprinting = false;
	ApplyMovementState();
}

void AXunPlayerCharacter::HandleSprintStop(const FInputActionValue&)
{
	bSprinting = false;
	ApplyMovementState();
}

void AXunPlayerCharacter::HandleRetryInput(const FInputActionValue&)
{
	UWorld* World = GetWorld();
	if (!World)
	{
		return;
	}
	const FString CurrentLevelName = UGameplayStatics::GetCurrentLevelName(World, true);
	BlockCooldownLeft = 0.0f;
	bBlocking = false;
	const UGameInstance* GameInstance = World->GetGameInstance();
	if (UXunRuleSubsystem* RuleSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunRuleSubsystem>() : nullptr)
	{
		RuleSubsystem->ClearR1Penalty();
	}
	if (UXunWineSubsystem* WineSubsystem = GetWineSubsystem())
	{
		WineSubsystem->ResetWineState();
	}
	UE_LOG(LogTemp, Warning, TEXT("[XunMovement] retry level=%s"), *CurrentLevelName);
	if (!CurrentLevelName.IsEmpty())
	{
		UGameplayStatics::OpenLevel(World, FName(*CurrentLevelName));
	}
}

void AXunPlayerCharacter::TickMovementAbilities(float DeltaSeconds)
{
	UCharacterMovementComponent* Movement = GetCharacterMovement();
	const bool bOnGround = Movement && Movement->IsMovingOnGround();
	if (bOnGround && !bWasOnGround)
	{
		bAirDodgeUsed = false;
	}
	bWasOnGround = bOnGround;
	if (DodgeCooldownLeft > 0.0f)
	{
		DodgeCooldownLeft = FMath::Max(0.0f, DodgeCooldownLeft - DeltaSeconds);
	}
	if (AirDodgeCooldownLeft > 0.0f)
	{
		AirDodgeCooldownLeft = FMath::Max(0.0f, AirDodgeCooldownLeft - DeltaSeconds);
	}
	if (DodgeTimeLeft > 0.0f)
	{
		DodgeTimeLeft = FMath::Max(0.0f, DodgeTimeLeft - DeltaSeconds);
		DodgeElapsed += DeltaSeconds;
		if (bDodgeInAir && Movement && !bOnGround)
		{
			Movement->Velocity.X = DodgeDirection.X * MovementConfig.AirDodgeSpeed;
			Movement->Velocity.Y = DodgeDirection.Y * MovementConfig.AirDodgeSpeed;
			Movement->Velocity.Z = 0.0f;
		}
		const float IFrameStart = bDodgeInAir ? MovementConfig.AirDodgeIFrameStart : MovementConfig.DodgeIFrameStart;
		const float IFrameEnd = bDodgeInAir ? MovementConfig.AirDodgeIFrameEnd : MovementConfig.DodgeIFrameEnd;
		bInvulnerable = DodgeElapsed >= IFrameStart && DodgeElapsed <= IFrameEnd;
		if (DodgeTimeLeft <= 0.0f)
		{
			bDodging = false;
			bDodgeInAir = false;
			bInvulnerable = false;
		}
	}
	else
	{
		bDodging = false;
		bDodgeInAir = false;
		bInvulnerable = false;
	}
	bSprinting = false;
}

FVector AXunPlayerCharacter::ResolveDodgeDirection() const
{
	if (Controller && LastMoveInput.SizeSquared() > 0.01f)
	{
		const FRotator YawRotation(0.0f, Controller->GetControlRotation().Yaw, 0.0f);
		const FVector ForwardDirection = FRotationMatrix(YawRotation).GetUnitAxis(EAxis::X);
		const FVector RightDirection = FRotationMatrix(YawRotation).GetUnitAxis(EAxis::Y);
		const FVector InputDirection = (ForwardDirection * LastMoveInput.Y + RightDirection * LastMoveInput.X).GetSafeNormal();
		if (!InputDirection.IsNearlyZero())
		{
			return InputDirection;
		}
	}
	return GetActorForwardVector().GetSafeNormal();
}

FName AXunPlayerCharacter::GetCurrentHeightBandName() const
{
	const UWorld* World = GetWorld();
	const UGameInstance* GameInstance = World ? World->GetGameInstance() : nullptr;
	const UXunDataSubsystem* DataSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunDataSubsystem>() : nullptr;
	if (!DataSubsystem)
	{
		return NAME_None;
	}
	float FootHeight = GetActorLocation().Z;
	if (const UCapsuleComponent* Capsule = GetCapsuleComponent())
	{
		FootHeight -= Capsule->GetScaledCapsuleHalfHeight();
	}
	float SupportHeight = FootHeight;
	if (World)
	{
		const FVector Start = GetActorLocation();
		const FVector End = Start - FVector(0.0f, 0.0f, 500.0f);
		FHitResult Hit;
		FCollisionQueryParams Params(SCENE_QUERY_STAT(XunHeightBandProbe), false, this);
		if (World->LineTraceSingleByChannel(Hit, Start, End, ECC_Visibility, Params))
		{
			SupportHeight = Hit.ImpactPoint.Z;
		}
	}
	const EHeightBandTag BandOrder[] = {
		EHeightBandTag::ground_melee,
		EHeightBandTag::slam,
		EHeightBandTag::low_sweep,
		EHeightBandTag::anti_air,
		EHeightBandTag::air_attack
	};
	for (const EHeightBandTag Tag : BandOrder)
	{
		FHeightBandRow Row;
		if (!DataSubsystem->FindHeightBandRow(Tag, Row))
		{
			continue;
		}
		if (UXunHeightBandLibrary::IsHeightBandOverlapAtPoint(Row, SupportHeight, SupportHeight, FootHeight))
		{
			return UXunDataSubsystem::GetHeightBandRowName(Tag);
		}
	}
	return NAME_None;
}

FString AXunPlayerCharacter::GetMovementDebugState() const
{
	const UCharacterMovementComponent* Movement = GetCharacterMovement();
	const float CurrentSpeed = Movement ? Movement->Velocity.Size2D() : 0.0f;
	const float MaxSpeed = Movement ? Movement->MaxWalkSpeed : 0.0f;
	const float CurrentStamina = StaminaComponent ? StaminaComponent->GetCurrentStamina() : 0.0f;
	const float MaxStamina = StaminaComponent ? StaminaComponent->GetMaxStamina() : 0.0f;
	const bool bOnGround = Movement && Movement->IsMovingOnGround();
	const FName BandName = GetCurrentHeightBandName();
	return FString::Printf(
		TEXT("Mode=%s Speed=%.0f/%.0f Stamina=%.0f/%.0f Jump=%d/%d Dodge=%s IFrame=%s Sprint=%s AirRoll=%s Band=%s Ground=%s"),
		bChapterMovementMode ? TEXT("Ch1") : TEXT("Prologue"),
		CurrentSpeed,
		MaxSpeed,
		CurrentStamina,
		MaxStamina,
		JumpCurrentCount,
		JumpMaxCount,
		bDodging ? TEXT("Y") : TEXT("N"),
		bInvulnerable ? TEXT("Y") : TEXT("N"),
		bSprinting ? TEXT("Y") : TEXT("N"),
		bAirDodgeUsed ? TEXT("Y") : TEXT("N"),
		BandName.IsNone() ? TEXT("none") : *BandName.ToString(),
		bOnGround ? TEXT("Y") : TEXT("N"));
}

float AXunPlayerCharacter::GetStaminaRatio() const
{
	return StaminaComponent ? StaminaComponent->GetStaminaRatio() : 0.0f;
}

bool AXunPlayerCharacter::IsAttacking() const
{
	return AttackPhase != EXunAttackPhase::None;
}

bool AXunPlayerCharacter::IsBlocking() const
{
	return bBlocking;
}

bool AXunPlayerCharacter::IsGuardBroken() const
{
	return bGuardBroken;
}

bool AXunPlayerCharacter::LoadCombatRow(FName RowName, FCombatMoveRow& OutRow) const
{
	const UWorld* World = GetWorld();
	const UGameInstance* GameInstance = World ? World->GetGameInstance() : nullptr;
	const UXunDataSubsystem* DataSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunDataSubsystem>() : nullptr;
	if (!DataSubsystem)
	{
		return false;
	}
	return DataSubsystem->FindCombatMoveRow(RowName, OutRow);
}

void AXunPlayerCharacter::ClearLightAttackHold()
{
	bLightAttackHeld = false;
	LightAttackHoldElapsed = 0.0f;
}

void AXunPlayerCharacter::HandleLightAttackInput(const FInputActionValue&)
{
	if (!IsAttackAllowed() || bGuardBroken || IsDead() || bBlocking || !bMovementConfigLoaded)
	{
		return;
	}
	if (AttackPhase != EXunAttackPhase::None)
	{
		if (CurrentAttack.NextComboRow.IsNone())
		{
			return;
		}
		if (AttackElapsed < CurrentAttack.ComboWindowStart || AttackElapsed > CurrentAttack.ComboWindowEnd)
		{
			return;
		}
		BufferedComboRow = CurrentAttack.NextComboRow;
		UE_LOG(LogTemp, Warning, TEXT("[XunCombat] combo buffered next=%s at %.2fs"), *BufferedComboRow.ToString(), AttackElapsed);
		return;
	}
	bLightAttackHeld = true;
	LightAttackHoldElapsed = 0.0f;
	UE_LOG(LogTemp, Warning, TEXT("[XunCombat] light press hold_threshold=%.3f"), MovementConfig.HeavyAttackHoldSeconds);
}

void AXunPlayerCharacter::HandleLightAttackCompleted(const FInputActionValue&)
{
	if (!bLightAttackHeld)
	{
		return;
	}
	const float HeldSeconds = LightAttackHoldElapsed;
	ClearLightAttackHold();
	if (!IsAttackAllowed() || bGuardBroken || IsDead() || bBlocking || AttackPhase != EXunAttackPhase::None || !bMovementConfigLoaded)
	{
		return;
	}
	if (HeldSeconds >= MovementConfig.HeavyAttackHoldSeconds)
	{
		return;
	}
	UE_LOG(LogTemp, Warning, TEXT("[XunCombat] light tap held=%.3fs"), HeldSeconds);
	StartAttack(FirstLightAttackRow);
}

void AXunPlayerCharacter::HandleLightAttackCanceled(const FInputActionValue&)
{
	if (bLightAttackHeld)
	{
		UE_LOG(LogTemp, Warning, TEXT("[XunCombat] light hold canceled held=%.3fs"), LightAttackHoldElapsed);
	}
	ClearLightAttackHold();
}

void AXunPlayerCharacter::TickLightAttackHold(float DeltaSeconds)
{
	if (!bLightAttackHeld)
	{
		return;
	}
	if (!IsAttackAllowed() || bGuardBroken || IsDead() || bBlocking || AttackPhase != EXunAttackPhase::None || !bMovementConfigLoaded)
	{
		ClearLightAttackHold();
		return;
	}
	LightAttackHoldElapsed += DeltaSeconds;
	if (LightAttackHoldElapsed >= MovementConfig.HeavyAttackHoldSeconds)
	{
		const float HeldSeconds = LightAttackHoldElapsed;
		ClearLightAttackHold();
		UE_LOG(LogTemp, Warning, TEXT("[XunCombat] heavy hold triggered held=%.3fs"), HeldSeconds);
		StartAttack(HeavyAttackRow);
	}
}

void AXunPlayerCharacter::HandleHeavyAttackInput(const FInputActionValue&)
{
	if (!IsAttackAllowed() || bGuardBroken || IsDead() || bBlocking || AttackPhase != EXunAttackPhase::None)
	{
		return;
	}
	ClearLightAttackHold();
	StartAttack(HeavyAttackRow);
}

void AXunPlayerCharacter::HandleBlockStart(const FInputActionValue&)
{
	if (!IsAttackAllowed() || BlockCooldownLeft > 0.0f || bBlocking || bGuardBroken || IsDead() || AttackPhase != EXunAttackPhase::None)
	{
		UE_LOG(LogTemp, Warning, TEXT("[XunCombat] block start rejected cooldown=%.3f blocking=%d guardbroken=%d"), BlockCooldownLeft, bBlocking ? 1 : 0, bGuardBroken ? 1 : 0);
		return;
	}
	ClearLightAttackHold();
	bBlocking = true;
	BlockElapsed = 0.0f;
	if (BlockMontage)
	{
		PlayAnimMontage(BlockMontage);
	}
	UE_LOG(LogTemp, Warning, TEXT("[XunCombat] block start parry_window=%.2f"), BlockConfig.ParryWindowSeconds);
}

void AXunPlayerCharacter::HandleBlockStop(const FInputActionValue&)
{
	bBlocking = false;
	UE_LOG(LogTemp, Warning, TEXT("[XunCombat] block stop elapsed=%.3f cooldown=%.3f"), BlockElapsed, BlockCooldownLeft);
}

void AXunPlayerCharacter::HandleSkill1Input(const FInputActionValue&)
{
	UE_LOG(LogTemp, Warning, TEXT("[XunSkill] Skill1 pressed (stub)"));
}

void AXunPlayerCharacter::HandleSkill2Input(const FInputActionValue&)
{
	UE_LOG(LogTemp, Warning, TEXT("[XunSkill] Skill2 pressed (stub)"));
}

void AXunPlayerCharacter::HandleSkill3Input(const FInputActionValue&)
{
	UE_LOG(LogTemp, Warning, TEXT("[XunSkill] Skill3 pressed (stub)"));
}

void AXunPlayerCharacter::HandlePressLineInput(const FInputActionValue&)
{
	UE_LOG(LogTemp, Warning, TEXT("[XunPressLine] PressLine pressed (stub)"));
}

void AXunPlayerCharacter::HandleUltimateInput(const FInputActionValue&)
{
	UE_LOG(LogTemp, Warning, TEXT("[XunUltimate] Ultimate pressed (stub)"));
}

void AXunPlayerCharacter::HandleQuickSlot1Input(const FInputActionValue&)
{
	HandleQuickSlotInput(0);
}

void AXunPlayerCharacter::HandleQuickSlot2Input(const FInputActionValue&)
{
	HandleQuickSlotInput(1);
}

void AXunPlayerCharacter::HandleQuickSlot3Input(const FInputActionValue&)
{
	HandleQuickSlotInput(2);
}

void AXunPlayerCharacter::HandleQuickSlot4Input(const FInputActionValue&)
{
	HandleQuickSlotInput(3);
}

void AXunPlayerCharacter::HandleQuickSlotInput(int32 SlotIndex)
{
	UE_LOG(LogTemp, Warning, TEXT("[XunWine] key slot=%d pressed"), SlotIndex + 1);
	if (IsDead())
	{
		return;
	}
	if (bDodging)
	{
		UE_LOG(LogTemp, Warning, TEXT("[XunWine] drink rejected slot=%d reason=dodging"), SlotIndex + 1);
		return;
	}
	const UCharacterMovementComponent* Movement = GetCharacterMovement();
	if (Movement && (Movement->IsFalling() || Movement->MovementMode != MOVE_Walking))
	{
		UE_LOG(LogTemp, Warning, TEXT("[XunWine] drink rejected slot=%d reason=airborne"), SlotIndex + 1);
		return;
	}
	if (UXunWineSubsystem* WineSubsystem = GetWineSubsystem())
	{
		WineSubsystem->RequestUseQuickSlot(SlotIndex);
	}
}

void AXunPlayerCharacter::TickCombat(float DeltaSeconds)
{
	if (CombatStatusTimeLeft > 0.0f)
	{
		CombatStatusTimeLeft = FMath::Max(0.0f, CombatStatusTimeLeft - DeltaSeconds);
		if (CombatStatusTimeLeft <= 0.0f)
		{
			CombatStatusTag = EXunCombatStatusTag::None;
		}
	}
	if (BlockCooldownLeft > 0.0f)
	{
		BlockCooldownLeft = FMath::Max(0.0f, BlockCooldownLeft - DeltaSeconds);
	}
	if (bBlocking)
	{
		BlockElapsed += DeltaSeconds;
		const float MaxHoldSeconds = MovementConfig.MaxBlockHoldSeconds;
		if (MaxHoldSeconds > 0.0f && BlockElapsed >= MaxHoldSeconds)
		{
			bBlocking = false;
			BlockCooldownLeft = FMath::Max(0.0f, MovementConfig.BlockCooldownSeconds);
			UE_LOG(LogTemp, Warning, TEXT("[XunCombat] block timeout force stop elapsed=%.3f cooldown=%.2f"), BlockElapsed, BlockCooldownLeft);
		}
	}
	if (bGuardBroken)
	{
		GuardBreakTimeLeft = FMath::Max(0.0f, GuardBreakTimeLeft - DeltaSeconds);
		if (GuardBreakTimeLeft <= 0.0f)
		{
			bGuardBroken = false;
			UE_LOG(LogTemp, Warning, TEXT("[XunCombat] guard break recovered"));
			if (GEngine && bShowDebugText)
			{
				GEngine->AddOnScreenDebugMessage(-1, 1.2f, FColor::Green, TEXT("[M2C] 破防结束"));
			}
		}
	}
	if (AttackPhase == EXunAttackPhase::None)
	{
		return;
	}
	AttackElapsed += DeltaSeconds;
	const float WindupEnd = CurrentAttack.WindupSeconds;
	const float ActiveEnd = WindupEnd + CurrentAttack.ActiveSeconds;
	const float TotalEnd = ActiveEnd + CurrentAttack.RecoverySeconds;
	if (AttackPhase == EXunAttackPhase::Windup && AttackElapsed >= WindupEnd)
	{
		AttackPhase = EXunAttackPhase::Active;
		PerformAttackHit();
	}
	if (AttackPhase == EXunAttackPhase::Active && AttackElapsed >= ActiveEnd)
	{
		AttackPhase = EXunAttackPhase::Recovery;
	}
	if (AttackPhase == EXunAttackPhase::Recovery && AttackElapsed >= TotalEnd)
	{
		const FName NextRow = BufferedComboRow;
		AttackPhase = EXunAttackPhase::None;
		BufferedComboRow = NAME_None;
		if (!NextRow.IsNone())
		{
			StartAttack(NextRow);
		}
	}
}

void AXunPlayerCharacter::StartAttack(FName RowName)
{
	ClearLightAttackHold();
	FCombatMoveRow Row;
	if (!LoadCombatRow(RowName, Row))
	{
		UE_LOG(LogTemp, Error, TEXT("[XunCombat] DT_CombatMoves row missing: %s"), *RowName.ToString());
		return;
	}
	if (StaminaComponent && !StaminaComponent->TryConsumeCost(Row.StaminaCost))
	{
		UE_LOG(LogTemp, Warning, TEXT("[XunCombat] attack blocked by stamina %.1f need %.1f"), StaminaComponent->GetCurrentStamina(), Row.StaminaCost);
		if (GEngine && bShowDebugText)
		{
			GEngine->AddOnScreenDebugMessage(-1, 1.2f, FColor::Red, FString::Printf(TEXT("[M2C] 攻击精力不足 %.0f/%.0f"), StaminaComponent->GetCurrentStamina(), Row.StaminaCost));
		}
		return;
	}
	CurrentAttack = Row;
	CurrentAttackRow = RowName;
	AttackElapsed = 0.0f;
	AttackPhase = EXunAttackPhase::Windup;
	BufferedComboRow = NAME_None;
	bBlocking = false;
	UAnimMontage* AttackMontage = RowName == HeavyAttackRow ? HeavyAttackMontage.Get() : LightAttackMontage.Get();
	if (AttackMontage)
	{
		PlayAnimMontage(AttackMontage);
	}
	UE_LOG(LogTemp, Warning, TEXT("[XunCombat] attack start %s dmg=%.0f cost=%.0f windup=%.2f active=%.2f recovery=%.2f"), *RowName.ToString(), Row.Damage, Row.StaminaCost, Row.WindupSeconds, Row.ActiveSeconds, Row.RecoverySeconds);
}

void AXunPlayerCharacter::PerformAttackHit()
{
	UWorld* World = GetWorld();
	if (!World)
	{
		return;
	}
	const FVector HitOrigin = GetActorLocation() + GetActorForwardVector() * CurrentAttack.HitForwardOffsetCm;
	const UXunWineSubsystem* WineSubsystem = GetWineSubsystem();
	const float AttackDamage = CurrentAttack.Damage * (WineSubsystem ? WineSubsystem->GetCurrentAttackMultiplier() : 1.0f);
	int32 HitCount = 0;
	for (TActorIterator<AXunTrainingDummy> It(World); It; ++It)
	{
		AXunTrainingDummy* Dummy = *It;
		if (!Dummy)
		{
			continue;
		}
		UXunEnemyHealthComponent* DummyHealth = Dummy->GetHealthComponent();
		if (!DummyHealth || DummyHealth->IsDead())
		{
			continue;
		}
		const float Distance = FVector::Dist2D(HitOrigin, Dummy->GetActorLocation());
		if (Distance > CurrentAttack.HitRadiusCm + AttackHitToleranceCm)
		{
			continue;
		}
		const float Applied = Dummy->ApplyHitDamage(AttackDamage, CurrentAttack.PoiseDamage, CurrentAttackRow);
		if (Applied > 0.0f)
		{
			HitCount += 1;
			LastHitDamage = Applied;
			LastHitTargetHealth = DummyHealth->GetCurrentHealth();
			LastHitTargetMaxHealth = DummyHealth->GetMaxHealth();
			LastHitTargetLabel = Dummy->GetName();
			const EXunDamageFloatStyle FloatStyle = CurrentAttackRow == HeavyAttackRow ? EXunDamageFloatStyle::Heavy : EXunDamageFloatStyle::Light;
			PushDamageFloat(Dummy->GetActorLocation() + FVector(0.0f, 0.0f, 140.0f), FString::Printf(TEXT("%.0f"), Applied), FloatStyle);
		}
	}
	for (TActorIterator<AXunEnemyBase> EnemyIt(World); EnemyIt; ++EnemyIt)
	{
		AXunEnemyBase* Enemy = *EnemyIt;
		if (!Enemy)
		{
			continue;
		}
		UXunEnemyHealthComponent* EnemyHealth = Enemy->GetHealthComponent();
		if (!EnemyHealth || EnemyHealth->IsDead())
		{
			continue;
		}
		const float Distance = FVector::Dist2D(HitOrigin, Enemy->GetActorLocation());
		if (Distance > CurrentAttack.HitRadiusCm + AttackHitToleranceCm)
		{
			continue;
		}
		const float Applied = Enemy->ApplyHitDamage(AttackDamage, CurrentAttack.PoiseDamage, CurrentAttackRow);
		if (Applied > 0.0f)
		{
			HitCount += 1;
			LastHitDamage = Applied;
			LastHitTargetHealth = EnemyHealth->GetCurrentHealth();
			LastHitTargetMaxHealth = EnemyHealth->GetMaxHealth();
			LastHitTargetLabel = EnemyHealth->GetDisplayName();
			const EXunDamageFloatStyle FloatStyle = CurrentAttackRow == HeavyAttackRow ? EXunDamageFloatStyle::Heavy : EXunDamageFloatStyle::Light;
			PushDamageFloat(Enemy->GetActorLocation() + FVector(0.0f, 0.0f, 160.0f), FString::Printf(TEXT("%.0f"), Applied), FloatStyle);
		}
	}
	UE_LOG(LogTemp, Warning, TEXT("[XunCombat] hit resolve %s targets=%d dmg=%.0f"), *CurrentAttackRow.ToString(), HitCount, AttackDamage);
}

void AXunPlayerCharacter::TriggerGuardBreak()
{
	ClearLightAttackHold();
	bBlocking = false;
	bGuardBroken = true;
	GuardBreakTimeLeft = BlockConfig.GuardBreakSeconds;
	PushCombatStatus(EXunCombatStatusTag::GuardBreak, BlockConfig.GuardBreakSeconds);
	UE_LOG(LogTemp, Warning, TEXT("[XunCombat] guard broken for %.2fs"), GuardBreakTimeLeft);
	if (GEngine && bShowDebugText)
	{
		GEngine->AddOnScreenDebugMessage(-1, 2.5f, FColor::Red, FString::Printf(TEXT("[M2C] 破防！硬直 %.1fs"), GuardBreakTimeLeft));
	}
}

bool AXunPlayerCharacter::IsInParryWindow() const
{
	return bBlocking && BlockElapsed <= BlockConfig.ParryWindowSeconds;
}

float AXunPlayerCharacter::GetBlockCooldownRemaining() const
{
	return BlockCooldownLeft;
}

float AXunPlayerCharacter::GetCurrentBlockDamageScale() const
{
	const float MaxHoldSeconds = MovementConfig.MaxBlockHoldSeconds;
	const float Alpha = MaxHoldSeconds > 0.0f ? FMath::Clamp(BlockElapsed / MaxHoldSeconds, 0.0f, 1.0f) : 1.0f;
	return FMath::Lerp(BlockConfig.BlockDamageScale, MovementConfig.BlockDamageScaleMax, Alpha);
}

void AXunPlayerCharacter::ReceiveDummyAttack(float IncomingDamage, const FString& SourceLabel)
{
	ReceiveEnemyAttack(IncomingDamage, SourceLabel);
}

void AXunPlayerCharacter::ReceiveEnemyAttack(float IncomingDamage, const FString& SourceLabel)
{
	if (IsDead())
	{
		return;
	}
	if (UXunWineSubsystem* WineSubsystem = GetWineSubsystem())
	{
		WineSubsystem->InterruptDrinking();
	}
	const FVector HeadLocation = GetActorLocation() + FVector(0.0f, 0.0f, 120.0f);
	UE_LOG(LogTemp, Warning, TEXT("[XunCombat] incoming attack %.0f from %s blocking=%d parry=%d guardbroken=%d iframe=%d"), IncomingDamage, *SourceLabel, bBlocking ? 1 : 0, IsInParryWindow() ? 1 : 0, bGuardBroken ? 1 : 0, IsInvulnerable() ? 1 : 0);
	if (IsInvulnerable())
	{
		PushCombatStatus(EXunCombatStatusTag::Invulnerable, 1.0f);
		PushDamageFloat(HeadLocation, TEXT("闪"), EXunDamageFloatStyle::Dodge);
		return;
	}
	if (bGuardBroken)
	{
		const float AppliedDamage = ApplyPlayerDamage(IncomingDamage);
		PushCombatStatus(EXunCombatStatusTag::GuardBreak, 1.5f);
		PushDamageFloat(HeadLocation, FString::Printf(TEXT("%.0f"), AppliedDamage), EXunDamageFloatStyle::Heavy);
		return;
	}
	if (!bBlocking)
	{
		const float AppliedDamage = ApplyPlayerDamage(IncomingDamage);
		PushDamageFloat(HeadLocation, FString::Printf(TEXT("%.0f"), AppliedDamage), EXunDamageFloatStyle::Heavy);
		return;
	}
	if (IsInParryWindow())
	{
		PushCombatStatus(EXunCombatStatusTag::Parry, 1.2f);
		PushDamageFloat(HeadLocation, TEXT("弹刀"), EXunDamageFloatStyle::Block);
		return;
	}
	if (!StaminaComponent || !StaminaComponent->TryConsumeCost(BlockConfig.BlockStaminaPerHit))
	{
		TriggerGuardBreak();
		const float AppliedDamage = ApplyPlayerDamage(IncomingDamage);
		PushDamageFloat(HeadLocation, TEXT("破防"), EXunDamageFloatStyle::GuardBreak);
		return;
	}
	const float ReducedDamage = IncomingDamage * GetCurrentBlockDamageScale();
	const float AppliedBlockDamage = ApplyPlayerDamage(ReducedDamage);
	PushCombatStatus(EXunCombatStatusTag::Blocking, 1.0f);
	PushDamageFloat(HeadLocation, FString::Printf(TEXT("%.0f"), AppliedBlockDamage), EXunDamageFloatStyle::Block);
}

bool AXunPlayerCharacter::IsDead() const
{
	return PlayerStatsComponent ? PlayerStatsComponent->IsDead() : false;
}

void AXunPlayerCharacter::PushDamageFloat(const FVector& WorldLocation, const FString& Text, EXunDamageFloatStyle Style)
{
	FXunDamageFloatEvent Event;
	Event.WorldLocation = WorldLocation;
	Event.Text = Text;
	Event.Style = Style;
	PendingDamageFloats.Add(Event);
	if (PendingDamageFloats.Num() > 32)
	{
		PendingDamageFloats.RemoveAt(0, PendingDamageFloats.Num() - 32);
	}
}

bool AXunPlayerCharacter::ConsumeDamageFloats(TArray<FXunDamageFloatEvent>& OutEvents)
{
	if (PendingDamageFloats.Num() == 0)
	{
		return false;
	}
	OutEvents.Append(PendingDamageFloats);
	PendingDamageFloats.Reset();
	return true;
}

EXunCombatStatusTag AXunPlayerCharacter::GetCombatStatusTag() const
{
	return CombatStatusTag;
}

float AXunPlayerCharacter::GetCombatStatusTimeLeft() const
{
	return CombatStatusTimeLeft;
}

bool AXunPlayerCharacter::IsDebugTextVisible() const
{
	return bShowDebugText;
}

void AXunPlayerCharacter::PushCombatStatus(EXunCombatStatusTag Tag, float Duration)
{
	CombatStatusTag = Tag;
	CombatStatusTimeLeft = FMath::Max(CombatStatusTimeLeft, Duration);
}

float AXunPlayerCharacter::ApplyPlayerDamage(float Amount)
{
	const UWorld* World = GetWorld();
	const UGameInstance* GameInstance = World ? World->GetGameInstance() : nullptr;
	const UXunRuleSubsystem* RuleSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunRuleSubsystem>() : nullptr;
	const float DamageMultiplier = RuleSubsystem ? RuleSubsystem->GetDamageTakenMultiplier() : 1.0f;
	const float FinalDamage = Amount * DamageMultiplier;
	if (!PlayerStatsComponent || FinalDamage <= 0.0f)
	{
		return 0.0f;
	}
	PlayerStatsComponent->ApplyDamage(FinalDamage);
	UE_LOG(LogTemp, Warning, TEXT("[XunCombat] player damaged %.3f base=%.3f mult=%.3f hp=%.0f/%.0f"), FinalDamage, Amount, DamageMultiplier, PlayerStatsComponent->GetCurrentHealth(), PlayerStatsComponent->GetMaxHealth());
	if (PlayerStatsComponent->IsDead() && !bDeathHandled)
	{
		HandlePlayerDeath();
	}
	return FinalDamage;
}

void AXunPlayerCharacter::HandlePlayerDeath()
{
	bDeathHandled = true;
	bBlocking = false;
	BlockCooldownLeft = 0.0f;
	bSprinting = false;
	if (UXunWineSubsystem* WineSubsystem = GetWineSubsystem())
	{
		WineSubsystem->ResetWineState();
	}
	ClearLightAttackHold();
	AttackPhase = EXunAttackPhase::None;
	BufferedComboRow = NAME_None;
	PushCombatStatus(EXunCombatStatusTag::Defeated, 9999.0f);
	if (UCharacterMovementComponent* Movement = GetCharacterMovement())
	{
		Movement->StopMovementImmediately();
		Movement->DisableMovement();
	}
	UE_LOG(LogTemp, Error, TEXT("[XunCombat] player defeated, press R to restart"));
}

void AXunPlayerCharacter::HandleDebugToggleInput(const FInputActionValue&)
{
	bShowDebugText = !bShowDebugText;
	UE_LOG(LogTemp, Warning, TEXT("[XunDebug] debug text visible=%d"), bShowDebugText ? 1 : 0);
	if (!bShowDebugText && GEngine)
	{
		GEngine->RemoveOnScreenDebugMessage(0x5201);
		GEngine->RemoveOnScreenDebugMessage(0x5203);
	}
}

#if !UE_BUILD_SHIPPING
void AXunPlayerCharacter::HandleDebugDamageBossInput(const FInputActionValue&)
{
	UWorld* World = GetWorld();
	if (!World)
	{
		return;
	}
	for (TActorIterator<AXunBossBase> It(World); It; ++It)
	{
		AXunBossBase* Boss = *It;
		if (!IsValid(Boss))
		{
			continue;
		}
		UXunEnemyHealthComponent* Health = Boss->GetHealthComponent();
		if (!Health || Health->IsDead())
		{
			continue;
		}
		const float DamageAmount = Health->GetMaxHealth() * 0.35f;
		const float AppliedDamage = Boss->ApplyHitDamage(DamageAmount, 0.0f, NAME_None);
		UE_LOG(LogTemp, Warning, TEXT("[XunDebug] F2 damage boss=%s applied=%.0f hp=%.0f/%.0f phase=%d"), *Boss->GetName(), AppliedDamage, Health->GetCurrentHealth(), Health->GetMaxHealth(), Boss->GetBossPhase());
	}
}
#endif

FString AXunPlayerCharacter::GetCombatDebugState() const
{
	FString PhaseText = TEXT("Idle");
	switch (AttackPhase)
	{
	case EXunAttackPhase::Windup:
		PhaseText = TEXT("Windup");
		break;
	case EXunAttackPhase::Active:
		PhaseText = TEXT("Active");
		break;
	case EXunAttackPhase::Recovery:
		PhaseText = TEXT("Recovery");
		break;
	default:
		break;
	}
	const FString RowName = CurrentAttackRow.IsNone() ? TEXT("None") : CurrentAttackRow.ToString();
	const FString BufferedName = BufferedComboRow.IsNone() ? TEXT("None") : BufferedComboRow.ToString();
	const float TotalSeconds = CurrentAttack.WindupSeconds + CurrentAttack.ActiveSeconds + CurrentAttack.RecoverySeconds;
	return FString::Printf(
		TEXT("Atk=%s:%s %.2f/%.2f Buf=%s Block=%s ParryWindow=%.2f GuardBreak=%.2f LastHit=%.0f %s HP=%.0f/%.0f Stam=%.0f/%.0f"),
		*PhaseText,
		*RowName,
		AttackElapsed,
		TotalSeconds,
		*BufferedName,
		bBlocking ? TEXT("Y") : TEXT("N"),
		BlockConfig.ParryWindowSeconds,
		GuardBreakTimeLeft,
		LastHitDamage,
		LastHitTargetLabel.IsEmpty() ? TEXT("None") : *LastHitTargetLabel,
		LastHitTargetHealth,
		LastHitTargetMaxHealth,
		StaminaComponent ? StaminaComponent->GetCurrentStamina() : 0.0f,
		StaminaComponent ? StaminaComponent->GetMaxStamina() : 0.0f);
}

void AXunPlayerCharacter::HandleMoveInput(const FInputActionValue& Value)
{
	const FVector2D MovementVector = Value.Get<FVector2D>();
	LastMoveInput = MovementVector;
	if (!Controller || !GetCharacterMovement())
	{
		return;
	}
	const FRotator YawRotation(0.0f, Controller->GetControlRotation().Yaw, 0.0f);
	const FVector ForwardDirection = FRotationMatrix(YawRotation).GetUnitAxis(EAxis::X);
	const FVector RightDirection = FRotationMatrix(YawRotation).GetUnitAxis(EAxis::Y);
	AddMovementInput(ForwardDirection, MovementVector.Y);
	AddMovementInput(RightDirection, MovementVector.X);
}

void AXunPlayerCharacter::HandleLookInput(const FInputActionValue& Value)
{
	const FVector2D LookAxisVector = Value.Get<FVector2D>();
	AddControllerYawInput(LookAxisVector.X);
	AddControllerPitchInput(LookAxisVector.Y);
}

void AXunPlayerCharacter::HandleZoomInput(const FInputActionValue& Value)
{
	CurrentZoomInput = Value.Get<float>();
	ZoomArmLength = FMath::Clamp(ZoomArmLength - CurrentZoomInput * ZoomStepCm, MinZoomArmLength, MaxZoomArmLength);
}

void AXunPlayerCharacter::HandleInteractInput(const FInputActionValue&)
{
	const bool bInteracted = TryInteract();
	if (!bInteracted)
	{
		UE_LOG(LogTemp, Warning, TEXT("[XunInteract] F pressed but no interactable in range origin=%s"), *GetInteractionOrigin().ToCompactString());
		if (GEngine)
		{
			GEngine->AddOnScreenDebugMessage(0x51A2, 1.5f, FColor::Red, TEXT("[XunInteract] no interactable in range"));
		}
	}
}

FVector AXunPlayerCharacter::GetInteractionOrigin() const
{
	float HalfHeightCm = 0.0f;
	if (const UCapsuleComponent* Capsule = GetCapsuleComponent())
	{
		HalfHeightCm = Capsule->GetScaledCapsuleHalfHeight();
	}
	return GetActorLocation() - FVector(0.0f, 0.0f, HalfHeightCm);
}

FVector AXunPlayerCharacter::GetInteractableLocation(const UXunInteractableComponent* Interactable) const
{
	if (!Interactable)
	{
		return FVector::ZeroVector;
	}
	if (const AActor* OwnerActor = Interactable->GetOwner())
	{
		return OwnerActor->GetActorLocation();
	}
	return Interactable->GetComponentLocation();
}

float AXunPlayerCharacter::GetCurrentGreyPostProcessAlpha() const
{
	return GreyPostProcessAlpha;
}

void AXunPlayerCharacter::TickGreyPostProcess(float DeltaSeconds)
{
	UCameraComponent* Camera = FollowCamera;
	if (!Camera)
	{
		return;
	}
	const UWorld* World = GetWorld();
	const UGameInstance* GameInstance = World ? World->GetGameInstance() : nullptr;
	const UXunRuleSubsystem* RuleSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunRuleSubsystem>() : nullptr;
	const float TargetFactor = RuleSubsystem ? FMath::Clamp(RuleSubsystem->GetScreenGreyFactor(), 0.0f, 1.0f) : 0.0f;
	FPostProcessSettings& PostProcess = Camera->PostProcessSettings;
	if (!GreyBaselineCaptured)
	{
		GreyBaselineColorSaturation = PostProcess.ColorSaturation;
		GreyBaselineColorContrast = PostProcess.ColorContrast;
		GreyBaselineVignetteIntensity = PostProcess.VignetteIntensity;
		GreyBaselineOverrideColorSaturation = PostProcess.bOverride_ColorSaturation != 0;
		GreyBaselineOverrideColorContrast = PostProcess.bOverride_ColorContrast != 0;
		GreyBaselineOverrideVignetteIntensity = PostProcess.bOverride_VignetteIntensity != 0;
		GreyBaselineCaptured = true;
	}
	GreyPostProcessAlpha = FMath::FInterpConstantTo(GreyPostProcessAlpha, TargetFactor, DeltaSeconds, 2.5f);
	if (GreyPostProcessAlpha > 0.001f)
	{
		PostProcess.bOverride_ColorSaturation = true;
		PostProcess.bOverride_ColorContrast = true;
		PostProcess.bOverride_VignetteIntensity = true;
		PostProcess.ColorSaturation = FVector4(
			FMath::Lerp(GreyBaselineColorSaturation.X, 0.35, GreyPostProcessAlpha),
			FMath::Lerp(GreyBaselineColorSaturation.Y, 0.38, GreyPostProcessAlpha),
			FMath::Lerp(GreyBaselineColorSaturation.Z, 0.45, GreyPostProcessAlpha),
			1.0);
		PostProcess.ColorContrast = FVector4(
			FMath::Lerp(GreyBaselineColorContrast.X, 0.95, GreyPostProcessAlpha),
			FMath::Lerp(GreyBaselineColorContrast.Y, 0.95, GreyPostProcessAlpha),
			FMath::Lerp(GreyBaselineColorContrast.Z, 0.95, GreyPostProcessAlpha),
			1.0);
		PostProcess.VignetteIntensity = FMath::Lerp(GreyBaselineVignetteIntensity, 0.55f, GreyPostProcessAlpha);
	}
	else
	{
		PostProcess.ColorSaturation = GreyBaselineColorSaturation;
		PostProcess.ColorContrast = GreyBaselineColorContrast;
		PostProcess.VignetteIntensity = GreyBaselineVignetteIntensity;
		PostProcess.bOverride_ColorSaturation = GreyBaselineOverrideColorSaturation;
		PostProcess.bOverride_ColorContrast = GreyBaselineOverrideColorContrast;
		PostProcess.bOverride_VignetteIntensity = GreyBaselineOverrideVignetteIntensity;
		GreyPostProcessAlpha = 0.0f;
	}
}
