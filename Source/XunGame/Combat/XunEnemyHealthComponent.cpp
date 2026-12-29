// 模块：XunEnemyHealthComponent 实现，处理敌人血量、伤害与死亡广播。
#include "Combat/XunEnemyHealthComponent.h"
#include "Core/XunDataSubsystem.h"
#include "Core/XunTypes.h"
#include "Engine/GameInstance.h"
#include "Engine/World.h"

UXunEnemyHealthComponent::UXunEnemyHealthComponent()
{
	PrimaryComponentTick.bCanEverTick = true;
	PrimaryComponentTick.bStartWithTickEnabled = true;
}

void UXunEnemyHealthComponent::BeginPlay()
{
	Super::BeginPlay();
	if (bAutoInitialize)
	{
		InitializeFromMonsterRow(MonsterRowName);
	}
}

void UXunEnemyHealthComponent::TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction)
{
	Super::TickComponent(DeltaTime, TickType, ThisTickFunction);
	if (StaggerTimeLeft > 0.0f)
	{
		StaggerTimeLeft = FMath::Max(0.0f, StaggerTimeLeft - DeltaTime);
	}
}

bool UXunEnemyHealthComponent::InitializeFromMonsterRow(FName RowName)
{
	const UWorld* World = GetWorld();
	const UGameInstance* GameInstance = World ? World->GetGameInstance() : nullptr;
	const UXunDataSubsystem* DataSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunDataSubsystem>() : nullptr;
	if (!DataSubsystem)
	{
		UE_LOG(LogTemp, Error, TEXT("[XunEnemyHealth] DataSubsystem missing"));
		MaxHealth = 1.0f;
		CurrentHealth = MaxHealth;
		return false;
	}
	FMonsterRow Row;
	FName ResolvedRow = RowName;
	bool bFound = DataSubsystem->FindMonsterRow(RowName, Row);
	if (!bFound && FallbackMonsterRowName != RowName)
	{
		ResolvedRow = FallbackMonsterRowName;
		bFound = DataSubsystem->FindMonsterRow(FallbackMonsterRowName, Row);
		UE_LOG(LogTemp, Warning, TEXT("[XunEnemyHealth] row %s missing, fallback %s found=%d"), *RowName.ToString(), *FallbackMonsterRowName.ToString(), bFound ? 1 : 0);
	}
	if (!bFound)
	{
		UE_LOG(LogTemp, Error, TEXT("[XunEnemyHealth] both %s and fallback %s missing"), *RowName.ToString(), *FallbackMonsterRowName.ToString());
		MaxHealth = 1.0f;
		CurrentHealth = MaxHealth;
		ResolvedMonsterRowName = NAME_None;
		return false;
	}
	MaxHealth = FMath::Max(1.0f, static_cast<float>(Row.MaxHP));
	CurrentHealth = MaxHealth;
	AttackValue = static_cast<float>(Row.Attack);
	DefenseValue = static_cast<float>(Row.Defense);
	ResolvedMonsterRowName = ResolvedRow;
	DisplayName = Row.DisplayName;
	bDied = false;
	UE_LOG(LogTemp, Warning, TEXT("[XunEnemyHealth] initialized row=%s hp=%.0f attack=%.0f defense=%.0f"), *ResolvedRow.ToString(), MaxHealth, AttackValue, DefenseValue);
	return true;
}

bool UXunEnemyHealthComponent::InitializeFromBossRow(FName RowName)
{
	const UWorld* World = GetWorld();
	const UGameInstance* GameInstance = World ? World->GetGameInstance() : nullptr;
	const UXunDataSubsystem* DataSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunDataSubsystem>() : nullptr;
	if (!DataSubsystem)
	{
		UE_LOG(LogTemp, Error, TEXT("[XunEnemyHealth] DataSubsystem missing"));
		MaxHealth = 1.0f;
		CurrentHealth = MaxHealth;
		return false;
	}
	FBossRow Row;
	if (!DataSubsystem->FindBossRow(RowName, Row))
	{
		UE_LOG(LogTemp, Error, TEXT("[XunEnemyHealth] boss row missing: %s"), *RowName.ToString());
		MaxHealth = 1.0f;
		CurrentHealth = MaxHealth;
		ResolvedMonsterRowName = NAME_None;
		DisplayName.Reset();
		return false;
	}
	MaxHealth = FMath::Max(1.0f, static_cast<float>(Row.MaxHP));
	CurrentHealth = MaxHealth;
	AttackValue = static_cast<float>(Row.Attack);
	DefenseValue = static_cast<float>(Row.Defense);
	ResolvedMonsterRowName = RowName;
	DisplayName = Row.DisplayName;
	bDied = false;
	UE_LOG(LogTemp, Warning, TEXT("[XunEnemyHealth] boss initialized row=%s hp=%.0f attack=%.0f defense=%.0f"), *RowName.ToString(), MaxHealth, AttackValue, DefenseValue);
	return true;
}

FString UXunEnemyHealthComponent::GetDisplayName() const
{
	return DisplayName;
}

float UXunEnemyHealthComponent::ApplyDamage(float DamageAmount, float PoiseDamage, AActor* DamageCauser)
{
	if (bDied || DamageAmount <= 0.0f)
	{
		return 0.0f;
	}
	const float AppliedDamage = FMath::Min(DamageAmount, CurrentHealth);
	CurrentHealth = FMath::Max(0.0f, CurrentHealth - DamageAmount);
	OnHealthChanged.Broadcast(CurrentHealth, MaxHealth, AppliedDamage);
	UE_LOG(LogTemp, Warning, TEXT("[XunEnemyHealth] damage=%.0f poise=%.0f hp=%.0f/%.0f causer=%s"), AppliedDamage, PoiseDamage, CurrentHealth, MaxHealth, DamageCauser ? *DamageCauser->GetName() : TEXT("None"));
	if (PoiseMax > 0.0f && PoiseDamage > 0.0f && CurrentHealth > 0.0f)
	{
		PoiseCurrent += PoiseDamage;
		if (PoiseCurrent >= PoiseMax)
		{
			PoiseCurrent = 0.0f;
			StaggerTimeLeft = StaggerDuration;
			OnStaggered.Broadcast();
			UE_LOG(LogTemp, Warning, TEXT("[XunEnemyHealth] staggered for %.2fs"), StaggerDuration);
		}
	}
	if (CurrentHealth <= 0.0f)
	{
		bDied = true;
		StaggerTimeLeft = 0.0f;
		OnDeath.Broadcast();
		UE_LOG(LogTemp, Warning, TEXT("[XunEnemyHealth] dead"));
	}
	return AppliedDamage;
}

void UXunEnemyHealthComponent::ResetHealth()
{
	bDied = false;
	CurrentHealth = MaxHealth;
	PoiseCurrent = 0.0f;
	StaggerTimeLeft = 0.0f;
	OnHealthChanged.Broadcast(CurrentHealth, MaxHealth, 0.0f);
	UE_LOG(LogTemp, Warning, TEXT("[XunEnemyHealth] reset hp=%.0f/%.0f"), CurrentHealth, MaxHealth);
}

void UXunEnemyHealthComponent::SetPoiseConfig(float NewPoiseMax, float NewStaggerSeconds)
{
	PoiseMax = FMath::Max(0.0f, NewPoiseMax);
	StaggerDuration = FMath::Max(0.0f, NewStaggerSeconds);
	PoiseCurrent = 0.0f;
}

float UXunEnemyHealthComponent::GetCurrentHealth() const
{
	return CurrentHealth;
}

float UXunEnemyHealthComponent::GetMaxHealth() const
{
	return MaxHealth;
}

float UXunEnemyHealthComponent::GetHealthRatio() const
{
	return MaxHealth > 0.0f ? FMath::Clamp(CurrentHealth / MaxHealth, 0.0f, 1.0f) : 0.0f;
}

bool UXunEnemyHealthComponent::IsDead() const
{
	return bDied;
}

bool UXunEnemyHealthComponent::IsStaggered() const
{
	return StaggerTimeLeft > 0.0f;
}

float UXunEnemyHealthComponent::GetStaggerTimeLeft() const
{
	return StaggerTimeLeft;
}

FName UXunEnemyHealthComponent::GetResolvedMonsterRowName() const
{
	return ResolvedMonsterRowName;
}
