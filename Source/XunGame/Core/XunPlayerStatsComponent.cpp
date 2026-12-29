// 模块：XunPlayerStatsComponent 实现，处理玩家生命、伤害与恢复。
#include "Core/XunPlayerStatsComponent.h"
#include "Core/XunDataSubsystem.h"
#include "Engine/GameInstance.h"
#include "Engine/World.h"

UXunPlayerStatsComponent::UXunPlayerStatsComponent()
{
	PrimaryComponentTick.bCanEverTick = false;
}

bool UXunPlayerStatsComponent::InitFromDataTable(FName InRealmRowName)
{
	if (InRealmRowName.IsNone())
	{
		return false;
	}
	const UWorld* World = GetWorld();
	const UGameInstance* GameInstance = World ? World->GetGameInstance() : nullptr;
	const UXunDataSubsystem* DataSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunDataSubsystem>() : nullptr;
	if (!DataSubsystem)
	{
		return false;
	}
	FRealmRow Row;
	FName ResolvedRowName = InRealmRowName;
	bool bFound = DataSubsystem->FindRealmRow(InRealmRowName, Row);
	if (!bFound && FallbackRealmRowName != InRealmRowName)
	{
		ResolvedRowName = FallbackRealmRowName;
		bFound = DataSubsystem->FindRealmRow(FallbackRealmRowName, Row);
		UE_LOG(LogTemp, Warning, TEXT("[XunPlayerStats] realm row %s missing, fallback %s found=%d"), *InRealmRowName.ToString(), *FallbackRealmRowName.ToString(), bFound ? 1 : 0);
	}
	if (!bFound)
	{
		UE_LOG(LogTemp, Error, TEXT("[XunPlayerStats] both %s and fallback %s missing"), *InRealmRowName.ToString(), *FallbackRealmRowName.ToString());
		MaxHealth = 1.0f;
		MaxSpirit = 0.0f;
		CurrentHealth = MaxHealth;
		CurrentSpirit = MaxSpirit;
		RealmRowName = NAME_None;
		bDead = false;
		return false;
	}
	RealmRowName = ResolvedRowName;
	MaxHealth = FMath::Max(1.0f, static_cast<float>(Row.BaseHP));
	MaxSpirit = FMath::Max(0.0f, static_cast<float>(Row.BaseSpirit));
	CurrentHealth = MaxHealth;
	CurrentSpirit = MaxSpirit;
	bDead = false;
	UE_LOG(LogTemp, Warning, TEXT("[XunPlayerStats] initialized realm=%s hp=%.0f spirit=%.0f"), *ResolvedRowName.ToString(), MaxHealth, MaxSpirit);
	return true;
}

void UXunPlayerStatsComponent::ResetHealth()
{
	CurrentHealth = MaxHealth;
	CurrentSpirit = MaxSpirit;
	bDead = false;
}

bool UXunPlayerStatsComponent::IsDead() const
{
	return bDead;
}

void UXunPlayerStatsComponent::ApplyDamage(float Amount)
{
	if (bDead)
	{
		return;
	}
	CurrentHealth = FMath::Clamp(CurrentHealth - FMath::Max(0.0f, Amount), 0.0f, MaxHealth);
	if (CurrentHealth <= 0.0f)
	{
		bDead = true;
		UE_LOG(LogTemp, Warning, TEXT("[XunPlayerStats] player defeated"));
	}
}

void UXunPlayerStatsComponent::RestoreHealth(float Amount)
{
	CurrentHealth = FMath::Clamp(CurrentHealth + FMath::Max(0.0f, Amount), 0.0f, MaxHealth);
	if (CurrentHealth > 0.0f)
	{
		bDead = false;
	}
}

void UXunPlayerStatsComponent::RestoreSpirit(float Amount)
{
	CurrentSpirit = FMath::Clamp(CurrentSpirit + FMath::Max(0.0f, Amount), 0.0f, MaxSpirit);
}

float UXunPlayerStatsComponent::GetHealthRatio() const
{
	return MaxHealth > 0.0f ? FMath::Clamp(CurrentHealth / MaxHealth, 0.0f, 1.0f) : 0.0f;
}

float UXunPlayerStatsComponent::GetSpiritRatio() const
{
	return MaxSpirit > 0.0f ? FMath::Clamp(CurrentSpirit / MaxSpirit, 0.0f, 1.0f) : 0.0f;
}

float UXunPlayerStatsComponent::GetCurrentHealth() const
{
	return CurrentHealth;
}

float UXunPlayerStatsComponent::GetMaxHealth() const
{
	return MaxHealth;
}

float UXunPlayerStatsComponent::GetCurrentSpirit() const
{
	return CurrentSpirit;
}

float UXunPlayerStatsComponent::GetMaxSpirit() const
{
	return MaxSpirit;
}
