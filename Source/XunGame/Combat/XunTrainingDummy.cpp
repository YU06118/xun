// 模块：XunTrainingDummy 实现，处理木桩血量、受击反馈与重置。
#include "Combat/XunTrainingDummy.h"
#include "Character/XunPlayerCharacter.h"
#include "Combat/XunEnemyHealthComponent.h"
#include "Components/PointLightComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Core/XunDataSubsystem.h"
#include "Engine/Engine.h"
#include "Engine/GameInstance.h"
#include "Engine/World.h"
#include "Kismet/GameplayStatics.h"
#include "TimerManager.h"
#include "UI/XunCombatHUD.h"
#include "UObject/ConstructorHelpers.h"

AXunTrainingDummy::AXunTrainingDummy()
{
	PrimaryActorTick.bCanEverTick = true;

	BodyMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("BodyMesh"));
	SetRootComponent(BodyMesh);
	static ConstructorHelpers::FObjectFinder<UStaticMesh> CylinderMesh(TEXT("/Engine/BasicShapes/Cylinder.Cylinder"));
	if (CylinderMesh.Succeeded())
	{
		BodyMesh->SetStaticMesh(CylinderMesh.Object);
	}
	BodyMesh->SetRelativeScale3D(FVector(0.55f, 0.55f, 1.1f));
	BodyMesh->SetCollisionProfileName(TEXT("BlockAll"));

	HitFlashLight = CreateDefaultSubobject<UPointLightComponent>(TEXT("HitFlashLight"));
	HitFlashLight->SetupAttachment(BodyMesh);
	HitFlashLight->SetRelativeLocation(FVector(0.0f, 0.0f, 120.0f));
	HitFlashLight->SetIntensity(0.0f);
	HitFlashLight->SetAttenuationRadius(600.0f);
	HitFlashLight->SetLightColor(FLinearColor(1.0f, 0.35f, 0.15f));

	HealthComponent = CreateDefaultSubobject<UXunEnemyHealthComponent>(TEXT("HealthComponent"));
	HealthComponent->bAutoInitialize = false;
}

void AXunTrainingDummy::BeginPlay()
{
	Super::BeginPlay();
	InitialScale = GetActorScale3D();
	if (HealthComponent)
	{
		HealthComponent->OnHealthChanged.AddDynamic(this, &AXunTrainingDummy::HandleHealthChanged);
		HealthComponent->OnDeath.AddDynamic(this, &AXunTrainingDummy::HandleDeath);
		HealthComponent->OnStaggered.AddDynamic(this, &AXunTrainingDummy::HandleStaggered);
		HealthComponent->MonsterRowName = MonsterRowName;
		HealthComponent->InitializeFromMonsterRow(MonsterRowName);
	}
	LoadCombatRows();
	if (bEnablePeriodicAttack)
	{
		StartTelegraphLoop();
	}
}

void AXunTrainingDummy::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);
	if (FlashTimeLeft <= 0.0f)
	{
		return;
	}
	FlashTimeLeft = FMath::Max(0.0f, FlashTimeLeft - DeltaSeconds);
	const float Ratio = FlashDurationSeconds > 0.0f ? FlashTimeLeft / FlashDurationSeconds : 0.0f;
	SetActorScale3D(InitialScale * (1.0f + FlashScaleAmplitude * Ratio));
	if (HitFlashLight)
	{
		HitFlashLight->SetIntensity(FlashLightIntensity * Ratio);
	}
	if (FlashTimeLeft <= 0.0f)
	{
		SetActorScale3D(InitialScale);
		if (HitFlashLight)
		{
			HitFlashLight->SetIntensity(0.0f);
		}
	}
}

float AXunTrainingDummy::ApplyHitDamage(float DamageAmount, float PoiseDamage, FName MoveRowName)
{
	if (!HealthComponent)
	{
		return 0.0f;
	}
	const float Applied = HealthComponent->ApplyDamage(DamageAmount, PoiseDamage, this);
	ApplyFlash();
	if (GEngine && AXunCombatHUD::IsDebugTextEnabled(this))
	{
		GEngine->AddOnScreenDebugMessage(-1, 1.5f, FColor::Yellow, FString::Printf(
			TEXT("[M2C] %s hit -%.0f by %s hp=%.0f/%.0f poise=%.0f/%.0f"),
			*GetName(),
			Applied,
			*MoveRowName.ToString(),
			HealthComponent->GetCurrentHealth(),
			HealthComponent->GetMaxHealth(),
			HealthComponent->PoiseCurrent,
			HealthComponent->PoiseMax));
	}
	return Applied;
}

void AXunTrainingDummy::StartTelegraphLoop()
{
	if (!bTelegraphRowLoaded || TelegraphRow.TelegraphIntervalSeconds <= 0.0f)
	{
		return;
	}
	GetWorldTimerManager().SetTimer(TelegraphTimerHandle, this, &AXunTrainingDummy::HandleTelegraphStart, TelegraphRow.TelegraphIntervalSeconds, true);
}

void AXunTrainingDummy::StopTelegraphLoop()
{
	GetWorldTimerManager().ClearTimer(TelegraphTimerHandle);
	GetWorldTimerManager().ClearTimer(ImpactTimerHandle);
	bTelegraphing = false;
}

UXunEnemyHealthComponent* AXunTrainingDummy::GetHealthComponent() const
{
	return HealthComponent;
}

void AXunTrainingDummy::HandleHealthChanged(float CurrentHealth, float MaxHealth, float DeltaDamage)
{
	ApplyFlash();
}

void AXunTrainingDummy::HandleDeath()
{
	if (GEngine && AXunCombatHUD::IsDebugTextEnabled(this))
	{
		GEngine->AddOnScreenDebugMessage(-1, 2.5f, FColor::Red, FString::Printf(TEXT("[M2C] %s 已击倒，%.1fs 后自动回满"), *GetName(), AutoReviveDelaySeconds));
	}
	if (BodyMesh)
	{
		BodyMesh->SetVisibility(false, true);
		BodyMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	}
	GetWorldTimerManager().SetTimer(ReviveTimerHandle, this, &AXunTrainingDummy::RestoreDummy, AutoReviveDelaySeconds, false);
}

void AXunTrainingDummy::HandleStaggered()
{
	if (GEngine && AXunCombatHUD::IsDebugTextEnabled(this))
	{
		GEngine->AddOnScreenDebugMessage(-1, 1.5f, FColor::Cyan, FString::Printf(TEXT("[M2C] %s 硬直"), *GetName()));
	}
}

void AXunTrainingDummy::LoadCombatRows()
{
	const UWorld* World = GetWorld();
	const UGameInstance* GameInstance = World ? World->GetGameInstance() : nullptr;
	const UXunDataSubsystem* DataSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunDataSubsystem>() : nullptr;
	if (!DataSubsystem)
	{
		UE_LOG(LogTemp, Error, TEXT("[XunTrainingDummy] DataSubsystem missing"));
		return;
	}
	bTelegraphRowLoaded = DataSubsystem->FindCombatMoveRow(TelegraphRowName, TelegraphRow);
	if (!bTelegraphRowLoaded)
	{
		UE_LOG(LogTemp, Error, TEXT("[XunTrainingDummy] DT_CombatMoves row missing: %s"), *TelegraphRowName.ToString());
	}
	FCombatMoveRow ProfileRow;
	if (DataSubsystem->FindCombatMoveRow(DummyProfileRowName, ProfileRow) && HealthComponent)
	{
		HealthComponent->SetPoiseConfig(ProfileRow.PoiseMax, ProfileRow.StaggerSeconds);
	}
	else
	{
		UE_LOG(LogTemp, Warning, TEXT("[XunTrainingDummy] profile row %s missing, poise disabled"), *DummyProfileRowName.ToString());
	}
}

void AXunTrainingDummy::HandleTelegraphStart()
{
	if (!bTelegraphRowLoaded || !HealthComponent || HealthComponent->IsDead() || HealthComponent->IsStaggered())
	{
		return;
	}
	bTelegraphing = true;
	if (GEngine && AXunCombatHUD::IsDebugTextEnabled(this))
	{
		GEngine->AddOnScreenDebugMessage(-1, 1.2f, FColor::Orange, FString::Printf(
			TEXT("[M2C] %s 出招预警 %.1fs（按 Q 格挡）"),
			*GetName(),
			TelegraphRow.TelegraphWindupSeconds));
	}
	GetWorldTimerManager().SetTimer(ImpactTimerHandle, this, &AXunTrainingDummy::HandleTelegraphImpact, TelegraphRow.TelegraphWindupSeconds, false);
}

void AXunTrainingDummy::HandleTelegraphImpact()
{
	bTelegraphing = false;
	if (!bTelegraphRowLoaded)
	{
		return;
	}
	APawn* PlayerPawn = UGameplayStatics::GetPlayerPawn(this, 0);
	AXunPlayerCharacter* XunCharacter = Cast<AXunPlayerCharacter>(PlayerPawn);
	if (!XunCharacter)
	{
		return;
	}
	const float Distance = FVector::Dist2D(GetActorLocation(), XunCharacter->GetActorLocation());
	if (Distance > TelegraphRow.TelegraphRadiusCm)
	{
		UE_LOG(LogTemp, Warning, TEXT("[XunTrainingDummy] %s attack missed distance=%.0f radius=%.0f"), *GetName(), Distance, TelegraphRow.TelegraphRadiusCm);
		return;
	}
	XunCharacter->ReceiveDummyAttack(static_cast<float>(TelegraphRow.TelegraphDamage), GetName());
}

void AXunTrainingDummy::RestoreDummy()
{
	if (HealthComponent)
	{
		HealthComponent->ResetHealth();
	}
	if (BodyMesh)
	{
		BodyMesh->SetVisibility(true, true);
		BodyMesh->SetCollisionEnabled(ECollisionEnabled::QueryAndPhysics);
	}
	SetActorScale3D(InitialScale);
	if (GEngine && AXunCombatHUD::IsDebugTextEnabled(this))
	{
		GEngine->AddOnScreenDebugMessage(-1, 1.5f, FColor::Green, FString::Printf(TEXT("[M2C] %s 已重置"), *GetName()));
	}
}

void AXunTrainingDummy::ApplyFlash()
{
	FlashTimeLeft = FlashDurationSeconds;
	if (HitFlashLight)
	{
		HitFlashLight->SetIntensity(FlashLightIntensity);
	}
}
