// 模块：XunStaminaComponent 实现，处理体力配置、消耗与恢复。
#include "Character/XunStaminaComponent.h"
#include "Core/XunDataSubsystem.h"
#include "Engine/GameInstance.h"
#include "Engine/World.h"

UXunStaminaComponent::UXunStaminaComponent()
{
	PrimaryComponentTick.bCanEverTick = true;
	PrimaryComponentTick.bStartWithTickEnabled = true;
}

void UXunStaminaComponent::BeginPlay()
{
	Super::BeginPlay();
	LoadConfigFromDataTable(FName(TEXT("Default")));
	CurrentStamina = MaxStamina;
}

bool UXunStaminaComponent::LoadConfigFromDataTable(FName RowName)
{
	const UWorld* World = GetWorld();
	const UGameInstance* GameInstance = World ? World->GetGameInstance() : nullptr;
	const UXunDataSubsystem* DataSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunDataSubsystem>() : nullptr;
	if (!DataSubsystem)
	{
		UE_LOG(LogTemp, Error, TEXT("[XunStamina] DataSubsystem missing"));
		return false;
	}
	FMovementCombatRow Row;
	if (!DataSubsystem->FindMovementCombatRow(RowName, Row))
	{
		UE_LOG(LogTemp, Error, TEXT("[XunStamina] DT_MovementCombat row missing: %s"), *RowName.ToString());
		return false;
	}
	MaxStamina = Row.StaminaMax;
	GroundDodgeCost = Row.StaminaDodgeCost;
	AirRollCost = Row.StaminaAirDodgeCost;
	FirstJumpCost = Row.StaminaJumpCost;
	DoubleJumpCost = Row.StaminaDoubleJumpCost;
	RecoveryDelaySeconds = Row.StaminaRecoveryDelay;
	InCombatRecoveryRate = Row.StaminaRegenInCombat;
	OutOfCombatRecoveryRate = Row.StaminaRegenOutOfCombat;
	SprintCostPerSecond = Row.StaminaSprintPerSecond;
	CurrentStamina = MaxStamina;
	return true;
}

bool UXunStaminaComponent::TryConsumeSprint(float DeltaSeconds)
{
	if (DeltaSeconds <= 0.0f)
	{
		return true;
	}
	const float Cost = SprintCostPerSecond * DeltaSeconds;
	if (CurrentStamina <= 0.0f)
	{
		return false;
	}
	CurrentStamina = FMath::Max(0.0f, CurrentStamina - Cost);
	ElapsedSinceLastCostSeconds = 0.0f;
	return CurrentStamina > 0.0f;
}

void UXunStaminaComponent::TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction)
{
	Super::TickComponent(DeltaTime, TickType, ThisTickFunction);

	float RecoveryDelta = DeltaTime;
	if (ElapsedSinceLastCostSeconds < RecoveryDelaySeconds)
	{
		const float PreviousElapsed = ElapsedSinceLastCostSeconds;
		ElapsedSinceLastCostSeconds = FMath::Min(RecoveryDelaySeconds, ElapsedSinceLastCostSeconds + DeltaTime);
		RecoveryDelta = FMath::Max(0.0f, PreviousElapsed + DeltaTime - RecoveryDelaySeconds);
	}
	if (RecoveryDelta <= 0.0f || CurrentStamina >= MaxStamina)
	{
		return;
	}
	const float RecoveryRate = bInCombat ? InCombatRecoveryRate : OutOfCombatRecoveryRate;
	CurrentStamina = FMath::Min(MaxStamina, CurrentStamina + RecoveryRate * RecoveryDelta);
}

bool UXunStaminaComponent::TryConsumeCost(float BaseCost)
{
	if (BaseCost <= 0.0f)
	{
		return true;
	}
	const float EffectiveCost = GetEffectiveCost(BaseCost);
	if (CurrentStamina < EffectiveCost)
	{
		return false;
	}
	CurrentStamina = FMath::Max(0.0f, CurrentStamina - EffectiveCost);
	ElapsedSinceLastCostSeconds = 0.0f;
	return true;
}

bool UXunStaminaComponent::TryConsumeGroundDodge()
{
	return TryConsumeCost(GroundDodgeCost);
}

bool UXunStaminaComponent::TryConsumeAirRoll()
{
	return TryConsumeCost(AirRollCost);
}

bool UXunStaminaComponent::TryConsumeFirstJump()
{
	return TryConsumeCost(FirstJumpCost);
}

bool UXunStaminaComponent::TryConsumeDoubleJump()
{
	return TryConsumeCost(DoubleJumpCost);
}

void UXunStaminaComponent::RestoreStamina(float Amount)
{
	if (Amount <= 0.0f)
	{
		return;
	}
	CurrentStamina = FMath::Clamp(CurrentStamina + Amount, 0.0f, MaxStamina);
}

void UXunStaminaComponent::RestoreFullStamina()
{
	CurrentStamina = MaxStamina;
}

void UXunStaminaComponent::SetInCombat(bool bNewInCombat)
{
	bInCombat = bNewInCombat;
}

bool UXunStaminaComponent::IsInCombat() const
{
	return bInCombat;
}

void UXunStaminaComponent::SetCostMultiplier(float NewMultiplier)
{
	CostMultiplier = FMath::Max(0.0f, NewMultiplier);
}

float UXunStaminaComponent::GetCostMultiplier() const
{
	return CostMultiplier;
}

float UXunStaminaComponent::GetCurrentStamina() const
{
	return CurrentStamina;
}

float UXunStaminaComponent::GetMaxStamina() const
{
	return MaxStamina;
}

float UXunStaminaComponent::GetStaminaRatio() const
{
	return MaxStamina > 0.0f ? FMath::Clamp(CurrentStamina / MaxStamina, 0.0f, 1.0f) : 0.0f;
}

float UXunStaminaComponent::GetRemainingRecoveryDelay() const
{
	return FMath::Max(0.0f, RecoveryDelaySeconds - ElapsedSinceLastCostSeconds);
}

float UXunStaminaComponent::GetEffectiveCost(float BaseCost) const
{
	return FMath::Max(0.0f, BaseCost * CostMultiplier);
}

bool UXunStaminaComponent::CanAffordCost(float BaseCost) const
{
	return CurrentStamina >= GetEffectiveCost(BaseCost);
}
