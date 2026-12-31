// 模块：酒与醉意子系统
#include "Systems/XunWineSubsystem.h"
#include "Core/XunDataSubsystem.h"
#include "Core/XunPlayerStatsComponent.h"
#include "Engine/GameInstance.h"
#include "GameFramework/Pawn.h"
#include "Kismet/GameplayStatics.h"

void UXunWineSubsystem::Initialize(FSubsystemCollectionBase& Collection)
{
	Collection.InitializeDependency<UXunDataSubsystem>();
	Super::Initialize(Collection);
	ResetWineState();
}

UXunDataSubsystem* UXunWineSubsystem::GetDataSubsystem() const
{
	const UGameInstance* GameInstance = GetGameInstance();
	return GameInstance ? GameInstance->GetSubsystem<UXunDataSubsystem>() : nullptr;
}

UXunPlayerStatsComponent* UXunWineSubsystem::GetPlayerStats() const
{
	const UGameInstance* GameInstance = GetGameInstance();
	UWorld* World = GameInstance ? GameInstance->GetWorld() : nullptr;
	APawn* Pawn = UGameplayStatics::GetPlayerPawn(World, 0);
	return Pawn ? Pawn->FindComponentByClass<UXunPlayerStatsComponent>() : nullptr;
}

bool UXunWineSubsystem::IsValidSlot(int32 SlotIndex) const
{
	return SlotIndex >= 0 && SlotIndex < 4;
}

bool UXunWineSubsystem::EnsureDefaults()
{
	if (!bDefaultsInitialized)
	{
		ResetWineState();
	}
	return bDefaultsInitialized && bTierValid;
}

float UXunWineSubsystem::GetMaxDrunkenness() const
{
	float Result = 0.0f;
	const UXunDataSubsystem* DataSubsystem = GetDataSubsystem();
	if (!DataSubsystem)
	{
		return Result;
	}
	for (const FName& RowName : DataSubsystem->GetRowNames(UXunDataSubsystem::TableKeyDrunkennessTiers))
	{
		FDrunkennessTierRow Row;
		if (DataSubsystem->FindDrunkennessTierRow(RowName, Row))
		{
			Result = FMath::Max(Result, Row.MaxDrunkenness);
		}
	}
	return Result;
}

bool UXunWineSubsystem::RefreshTier()
{
	UXunDataSubsystem* DataSubsystem = GetDataSubsystem();
	if (!DataSubsystem)
	{
		return false;
	}
	FName NewRowName;
	FDrunkennessTierRow NewTier;
	if (!DataSubsystem->FindDrunkennessTierForValue(Drunkenness, NewRowName, NewTier))
	{
		CurrentTierRowName = NAME_None;
		CurrentTier = FDrunkennessTierRow();
		bTierValid = false;
		return false;
	}
	const bool bChanged = CurrentTierRowName != NewRowName || !bTierValid;
	CurrentTierRowName = NewRowName;
	CurrentTier = NewTier;
	bTierValid = true;
	if (bChanged)
	{
		UE_LOG(LogTemp, Warning, TEXT("[XunWine] tier=%s row=%s drunkenness=%.3f"), *CurrentTier.DisplayName, *CurrentTierRowName.ToString(), Drunkenness);
		if (CurrentTier.SuperArmorSeconds > 0.0f)
		{
			SuperArmorTimeRemaining = CurrentTier.SuperArmorSeconds;
			bSuperArmorActive = true;
			UE_LOG(LogTemp, Warning, TEXT("[XunWine] super armor trigger seconds=%.3f row=%s"), SuperArmorTimeRemaining, *CurrentTierRowName.ToString());
		}
	}
	return true;
}

void UXunWineSubsystem::ResetWineState()
{
	Drunkenness = 0.0f;
	CurrentTierRowName = NAME_None;
	CurrentTier = FDrunkennessTierRow();
	bTierValid = false;
	bDrinking = false;
	DrinkTimeRemaining = 0.0f;
	DrinkTotalSeconds = 0.0f;
	PendingSlotIndex = INDEX_NONE;
	PendingWineId = NAME_None;
	bSuperArmorActive = false;
	SuperArmorTimeRemaining = 0.0f;
	QuickSlotWineIds.SetNum(4);
	QuickSlotCounts.SetNum(4);
	RefreshTier();
	for (int32 Index = 0; Index < 4; ++Index)
	{
		QuickSlotWineIds[Index] = FName(TEXT("Wine_Zhuojiu"));
		QuickSlotCounts[Index] = bTierValid ? CurrentTier.DefaultQuickSlotStock : 0;
	}
	bDefaultsInitialized = true;
}

float UXunWineSubsystem::GetDrunkenness() const
{
	return Drunkenness;
}

float UXunWineSubsystem::GetDrunkennessRatio() const
{
	const float Maximum = GetMaxDrunkenness();
	return Maximum > 0.0f ? FMath::Clamp(Drunkenness / Maximum, 0.0f, 1.0f) : 0.0f;
}

FString UXunWineSubsystem::GetDrunkennessTierName() const
{
	return bTierValid ? CurrentTier.DisplayName : FString();
}

FName UXunWineSubsystem::GetCurrentTierRowName() const
{
	return CurrentTierRowName;
}

float UXunWineSubsystem::GetCurrentAttackMultiplier() const
{
	return bTierValid ? 1.0f + CurrentTier.AttackBonus : 1.0f;
}

float UXunWineSubsystem::GetCurrentMoveSpeedMultiplier() const
{
	return bTierValid ? 1.0f + CurrentTier.MoveSpeedBonus : 1.0f;
}

float UXunWineSubsystem::GetCurrentCritBonus() const
{
	return bTierValid ? CurrentTier.CritBonus : 0.0f;
}

bool UXunWineSubsystem::IsDrinking() const
{
	return bDrinking;
}

float UXunWineSubsystem::GetDrinkProgress() const
{
	if (!bDrinking || DrinkTotalSeconds <= 0.0f)
	{
		return 0.0f;
	}
	return FMath::Clamp(1.0f - DrinkTimeRemaining / DrinkTotalSeconds, 0.0f, 1.0f);
}

bool UXunWineSubsystem::IsSuperArmorActive() const
{
	return bSuperArmorActive && SuperArmorTimeRemaining > 0.0f;
}

float UXunWineSubsystem::GetSuperArmorTimeRemaining() const
{
	return SuperArmorTimeRemaining;
}

bool UXunWineSubsystem::CanSeeHiddenByDrunk() const
{
	return bTierValid && CurrentTier.bCanSeeHidden;
}

FName UXunWineSubsystem::GetQuickSlotWineId(int32 SlotIndex) const
{
	return IsValidSlot(SlotIndex) && QuickSlotWineIds.IsValidIndex(SlotIndex) ? QuickSlotWineIds[SlotIndex] : NAME_None;
}

int32 UXunWineSubsystem::GetQuickSlotCount(int32 SlotIndex) const
{
	return IsValidSlot(SlotIndex) && QuickSlotCounts.IsValidIndex(SlotIndex) ? QuickSlotCounts[SlotIndex] : 0;
}

bool UXunWineSubsystem::SetQuickSlotWine(int32 SlotIndex, FName WineId, int32 Count)
{
	if (!EnsureDefaults() || !IsValidSlot(SlotIndex) || (bDrinking && PendingSlotIndex == SlotIndex))
	{
		return false;
	}
	UXunDataSubsystem* DataSubsystem = GetDataSubsystem();
	FWineRow Wine;
	if (!DataSubsystem || !DataSubsystem->FindWineRow(WineId, Wine))
	{
		return false;
	}
	QuickSlotWineIds[SlotIndex] = WineId;
	QuickSlotCounts[SlotIndex] = FMath::Max(0, Count);
	return true;
}

bool UXunWineSubsystem::AddWineStock(FName WineId, int32 Amount)
{
	if (!EnsureDefaults() || Amount == 0)
	{
		return false;
	}
	UXunDataSubsystem* DataSubsystem = GetDataSubsystem();
	FWineRow Wine;
	if (!DataSubsystem || !DataSubsystem->FindWineRow(WineId, Wine))
	{
		return false;
	}
	if (Amount > 0)
	{
		int32 TargetIndex = INDEX_NONE;
		for (int32 Index = 0; Index < 4; ++Index)
		{
			if (QuickSlotWineIds[Index] == WineId)
			{
				TargetIndex = Index;
				break;
			}
			if (TargetIndex == INDEX_NONE && (QuickSlotWineIds[Index].IsNone() || QuickSlotCounts[Index] == 0))
			{
				TargetIndex = Index;
			}
		}
		if (TargetIndex == INDEX_NONE)
		{
			return false;
		}
		QuickSlotWineIds[TargetIndex] = WineId;
		QuickSlotCounts[TargetIndex] += Amount;
		return true;
	}
	int32 Remaining = -Amount;
	for (int32 Index = 0; Index < 4 && Remaining > 0; ++Index)
	{
		if (QuickSlotWineIds[Index] != WineId || (bDrinking && PendingSlotIndex == Index))
		{
			continue;
		}
		const int32 Removed = FMath::Min(Remaining, QuickSlotCounts[Index]);
		QuickSlotCounts[Index] -= Removed;
		Remaining -= Removed;
	}
	return Remaining == 0;
}

bool UXunWineSubsystem::RequestUseQuickSlot(int32 SlotIndex)
{
	if (!EnsureDefaults())
	{
		UE_LOG(LogTemp, Warning, TEXT("[XunWine] drink rejected slot=%d reason=defaults_or_tier_unavailable"), SlotIndex + 1);
		return false;
	}
	if (!IsValidSlot(SlotIndex))
	{
		UE_LOG(LogTemp, Warning, TEXT("[XunWine] drink rejected slot=%d reason=invalid_slot"), SlotIndex + 1);
		return false;
	}
	if (bDrinking)
	{
		UE_LOG(LogTemp, Warning, TEXT("[XunWine] drink rejected slot=%d reason=already_drinking"), SlotIndex + 1);
		return false;
	}
	if (QuickSlotCounts[SlotIndex] <= 0)
	{
		UE_LOG(LogTemp, Warning, TEXT("[XunWine] drink rejected slot=%d reason=empty_stock wine=%s count=%d"), SlotIndex + 1, *QuickSlotWineIds[SlotIndex].ToString(), QuickSlotCounts[SlotIndex]);
		return false;
	}
	if (CurrentTier.DrinkCastSeconds <= 0.0f)
	{
		UE_LOG(LogTemp, Warning, TEXT("[XunWine] drink rejected slot=%d reason=invalid_cast_seconds value=%.3f"), SlotIndex + 1, CurrentTier.DrinkCastSeconds);
		return false;
	}
	UXunDataSubsystem* DataSubsystem = GetDataSubsystem();
	FWineRow Wine;
	if (!DataSubsystem)
	{
		UE_LOG(LogTemp, Warning, TEXT("[XunWine] drink rejected slot=%d reason=data_subsystem_missing"), SlotIndex + 1);
		return false;
	}
	if (!DataSubsystem->FindWineRow(QuickSlotWineIds[SlotIndex], Wine))
	{
		UE_LOG(LogTemp, Warning, TEXT("[XunWine] drink rejected slot=%d reason=wine_row_missing wine=%s"), SlotIndex + 1, *QuickSlotWineIds[SlotIndex].ToString());
		return false;
	}
	PendingSlotIndex = SlotIndex;
	PendingWineId = QuickSlotWineIds[SlotIndex];
	DrinkTotalSeconds = CurrentTier.DrinkCastSeconds;
	DrinkTimeRemaining = DrinkTotalSeconds;
	bDrinking = true;
	UE_LOG(LogTemp, Warning, TEXT("[XunWine] drink start slot=%d wine=%s cast=%.3f"), SlotIndex, *PendingWineId.ToString(), DrinkTotalSeconds);
	return true;
}

void UXunWineSubsystem::InterruptDrinking()
{
	if (!bDrinking)
	{
		return;
	}
	UE_LOG(LogTemp, Warning, TEXT("[XunWine] drink interrupted slot=%d wine=%s"), PendingSlotIndex, *PendingWineId.ToString());
	bDrinking = false;
	DrinkTimeRemaining = 0.0f;
	DrinkTotalSeconds = 0.0f;
	PendingSlotIndex = INDEX_NONE;
	PendingWineId = NAME_None;
}

void UXunWineSubsystem::CompleteDrinking()
{
	UXunDataSubsystem* DataSubsystem = GetDataSubsystem();
	UXunPlayerStatsComponent* PlayerStats = GetPlayerStats();
	FWineRow Wine;
	if (!DataSubsystem || !PlayerStats || !IsValidSlot(PendingSlotIndex) || QuickSlotWineIds[PendingSlotIndex] != PendingWineId || QuickSlotCounts[PendingSlotIndex] <= 0 || !DataSubsystem->FindWineRow(PendingWineId, Wine))
	{
		InterruptDrinking();
		return;
	}
	const int32 CompletedSlot = PendingSlotIndex;
	const FName CompletedWine = PendingWineId;
	QuickSlotCounts[CompletedSlot] = FMath::Max(0, QuickSlotCounts[CompletedSlot] - 1);
	PlayerStats->RestoreHealth(Wine.EffectValue);
	Drunkenness = FMath::Clamp(Drunkenness + static_cast<float>(Wine.DrunkennessDelta), 0.0f, GetMaxDrunkenness());
	bDrinking = false;
	DrinkTimeRemaining = 0.0f;
	DrinkTotalSeconds = 0.0f;
	PendingSlotIndex = INDEX_NONE;
	PendingWineId = NAME_None;
	RefreshTier();
	UE_LOG(LogTemp, Warning, TEXT("[XunWine] drink complete slot=%d wine=%s count=%d drunkenness=%.3f"), CompletedSlot, *CompletedWine.ToString(), QuickSlotCounts[CompletedSlot], Drunkenness);
}

void UXunWineSubsystem::TickWineSystem(float DeltaSeconds)
{
	if (!EnsureDefaults() || DeltaSeconds <= 0.0f)
	{
		return;
	}
	if (bSuperArmorActive)
	{
		SuperArmorTimeRemaining = FMath::Max(0.0f, SuperArmorTimeRemaining - DeltaSeconds);
		if (SuperArmorTimeRemaining <= 0.0f)
		{
			bSuperArmorActive = false;
		}
	}
	if (bDrinking)
	{
		DrinkTimeRemaining = FMath::Max(0.0f, DrinkTimeRemaining - DeltaSeconds);
		if (DrinkTimeRemaining <= 0.0f)
		{
			CompleteDrinking();
		}
		return;
	}
	if (bTierValid && Drunkenness > 0.0f && CurrentTier.NaturalDecayPerSecond > 0.0f)
	{
		Drunkenness = FMath::Clamp(Drunkenness - CurrentTier.NaturalDecayPerSecond * DeltaSeconds, 0.0f, GetMaxDrunkenness());
		RefreshTier();
	}
}

void UXunWineSubsystem::AddDrunkenness(float Delta)
{
	EnsureDefaults();
	Drunkenness = FMath::Clamp(Drunkenness + Delta, 0.0f, GetMaxDrunkenness());
	RefreshTier();
	UE_LOG(LogTemp, Warning, TEXT("[XunWine] add drunkenness delta=%.3f drunkenness=%.3f"), Delta, Drunkenness);
}

#if WITH_EDITORONLY_DATA
void UXunWineSubsystem::DebugSetDrunkenness(float NewValue)
{
	EnsureDefaults();
	Drunkenness = FMath::Clamp(NewValue, 0.0f, GetMaxDrunkenness());
	RefreshTier();
}
#endif
