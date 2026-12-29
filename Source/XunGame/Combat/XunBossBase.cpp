// 模块：XunBossBase 实现，处理 Boss 阶段、血量阈值与技能节奏。
#include "Combat/XunBossBase.h"
#include "Combat/XunEnemyHealthComponent.h"
#include "Components/CapsuleComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Core/XunDataSubsystem.h"
#include "Engine/GameInstance.h"
#include "Engine/World.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "UObject/ConstructorHelpers.h"

AXunBossBase::AXunBossBase()
{
	GetCapsuleComponent()->InitCapsuleSize(60.0f, 150.0f);
	BodyRadiusCm = 45.0f;
	BodyHeightCm = 280.0f;
	HeadSizeCm = 55.0f;
	ArmLengthCm = 260.0f;
	bHasHat = false;
	AggroRadiusCm = 1800.0f;
	AttackRowName = FName(TEXT("Boss_Slam"));

	static ConstructorHelpers::FObjectFinder<UStaticMesh> CubeMesh(TEXT("/Engine/BasicShapes/Cube.Cube"));
	static ConstructorHelpers::FObjectFinder<UStaticMesh> CylinderMesh(TEXT("/Engine/BasicShapes/Cylinder.Cylinder"));

	MaskPlate = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("MaskPlate"));
	MaskPlate->SetupAttachment(GetCapsuleComponent());
	MaskPlate->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	if (CubeMesh.Succeeded())
	{
		MaskPlate->SetStaticMesh(CubeMesh.Object);
	}

	ShoulderLeftMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("ShoulderLeftMesh"));
	ShoulderLeftMesh->SetupAttachment(GetCapsuleComponent());
	ShoulderLeftMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	if (CubeMesh.Succeeded())
	{
		ShoulderLeftMesh->SetStaticMesh(CubeMesh.Object);
	}

	ShoulderRightMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("ShoulderRightMesh"));
	ShoulderRightMesh->SetupAttachment(GetCapsuleComponent());
	ShoulderRightMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	if (CubeMesh.Succeeded())
	{
		ShoulderRightMesh->SetStaticMesh(CubeMesh.Object);
	}

	PhasePlateTwo = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("PhasePlateTwo"));
	PhasePlateTwo->SetupAttachment(GetCapsuleComponent());
	PhasePlateTwo->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	if (CubeMesh.Succeeded())
	{
		PhasePlateTwo->SetStaticMesh(CubeMesh.Object);
	}
	PhasePlateTwo->SetVisibility(false);

	PhasePlateThree = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("PhasePlateThree"));
	PhasePlateThree->SetupAttachment(GetCapsuleComponent());
	PhasePlateThree->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	if (CubeMesh.Succeeded())
	{
		PhasePlateThree->SetStaticMesh(CubeMesh.Object);
	}
	PhasePlateThree->SetVisibility(false);

	MoonDisk = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("MoonDisk"));
	MoonDisk->SetupAttachment(GetCapsuleComponent());
	MoonDisk->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	if (CylinderMesh.Succeeded())
	{
		MoonDisk->SetStaticMesh(CylinderMesh.Object);
	}
	MoonDisk->SetVisibility(false);

	static ConstructorHelpers::FObjectFinder<UMaterialInterface> ShapeMaterial(TEXT("/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"));
	if (ShapeMaterial.Succeeded())
	{
		MaskPlate->SetMaterial(0, ShapeMaterial.Object);
		ShoulderLeftMesh->SetMaterial(0, ShapeMaterial.Object);
		ShoulderRightMesh->SetMaterial(0, ShapeMaterial.Object);
		PhasePlateTwo->SetMaterial(0, ShapeMaterial.Object);
		PhasePlateThree->SetMaterial(0, ShapeMaterial.Object);
		MoonDisk->SetMaterial(0, ShapeMaterial.Object);
	}
}

void AXunBossBase::BeginPlay()
{
	Super::BeginPlay();
	const UWorld* World = GetWorld();
	const UGameInstance* GameInstance = World ? World->GetGameInstance() : nullptr;
	const UXunDataSubsystem* DataSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunDataSubsystem>() : nullptr;
	if (DataSubsystem && DataSubsystem->FindBossRow(BossRowName, BossRow))
	{
		bBossRowLoaded = true;
		Phase2Threshold = BossRow.Phase2HPPercent;
		Phase3Threshold = BossRow.Phase3HPPercent;
	}
	else
	{
		UE_LOG(LogTemp, Error, TEXT("[XunBoss] DT_Bosses row missing: %s"), *BossRowName.ToString());
	}
	if (HealthComponent)
	{
		HealthComponent->InitializeFromBossRow(BossRowName);
	}
	BuildSilhouette();
	ApplyTint(MaskPlate, FLinearColor::FromSRGBColor(FColor(140, 47, 50)));
	ApplyTint(ShoulderLeftMesh, FLinearColor::FromSRGBColor(FColor(154, 163, 163)));
	ApplyTint(ShoulderRightMesh, FLinearColor::FromSRGBColor(FColor(154, 163, 163)));
	ApplyTint(PhasePlateTwo, FLinearColor::FromSRGBColor(FColor(140, 47, 50)));
	ApplyTint(PhasePlateThree, FLinearColor::FromSRGBColor(FColor(168, 50, 45)));
	ApplyTint(MoonDisk, FLinearColor::FromSRGBColor(FColor(232, 222, 200)));
	UE_LOG(LogTemp, Warning, TEXT("[XunBoss] spawned row=%s loaded=%d phase2=%.2f phase3=%.2f"), *BossRowName.ToString(), bBossRowLoaded ? 1 : 0, Phase2Threshold, Phase3Threshold);
}

void AXunBossBase::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);
	if (PhaseFlashTimeLeft > 0.0f)
	{
		PhaseFlashTimeLeft = FMath::Max(0.0f, PhaseFlashTimeLeft - DeltaSeconds);
	}
	UpdatePhaseVisuals(DeltaSeconds);
	if (!HealthComponent || HealthComponent->IsDead())
	{
		return;
	}
	HandlePhaseCheck(HealthComponent->GetHealthRatio());
}

void AXunBossBase::BuildSilhouette()
{
	Super::BuildSilhouette();
	const float HalfHeight = GetCapsuleComponent() ? GetCapsuleComponent()->GetScaledCapsuleHalfHeight() : 150.0f;
	const float FootZ = -HalfHeight;
	if (ShoulderLeftMesh)
	{
		ShoulderLeftMesh->SetRelativeScale3D(FVector(1.4f, 0.6f, 0.5f));
		ShoulderLeftMesh->SetRelativeLocation(FVector(0.0f, -60.0f, FootZ + 245.0f));
	}
	if (ShoulderRightMesh)
	{
		ShoulderRightMesh->SetRelativeScale3D(FVector(1.4f, 0.6f, 0.5f));
		ShoulderRightMesh->SetRelativeLocation(FVector(0.0f, 60.0f, FootZ + 245.0f));
	}
	if (MaskPlate)
	{
		MaskPlate->SetRelativeScale3D(FVector(0.06f, 0.6f, 0.62f));
		MaskPlate->SetRelativeLocation(FVector(BodyRadiusCm * 0.95f, 0.0f, FootZ + BodyHeightCm - 45.0f));
	}
	if (PhasePlateTwo)
	{
		PhasePlateTwo->SetRelativeScale3D(FVector(0.1f, 0.8f, 0.9f));
		PhasePlateTwo->SetRelativeLocation(FVector(BodyRadiusCm * 0.98f, 60.0f, FootZ + 200.0f));
	}
	if (PhasePlateThree)
	{
		PhasePlateThree->SetRelativeScale3D(FVector(0.1f, 0.6f, 0.8f));
		PhasePlateThree->SetRelativeLocation(FVector(BodyRadiusCm * 0.98f, -60.0f, FootZ + 170.0f));
	}
	if (MoonDisk)
	{
		MoonDisk->SetRelativeScale3D(FVector(1.2f, 1.2f, 0.12f));
		MoonDisk->SetRelativeLocation(FVector(0.0f, 0.0f, FootZ + BodyHeightCm + HeadSizeCm + 30.0f));
	}
}

void AXunBossBase::HandlePhaseCheck(float HealthRatio)
{
	if (!bPhaseTwoTriggered && HealthRatio <= Phase2Threshold)
	{
		bPhaseTwoTriggered = true;
		BossPhase = 2;
		PhaseFlashTimeLeft = 0.6f;
		RevealMarker(PhasePlateTwo);
		UE_LOG(LogTemp, Warning, TEXT("[XunBoss] phase 2 entered ratio=%.2f"), HealthRatio);
	}
	if (!bPhaseThreeTriggered && HealthRatio <= Phase3Threshold)
	{
		bPhaseThreeTriggered = true;
		BossPhase = 3;
		PhaseFlashTimeLeft = 0.6f;
		RevealMarker(PhasePlateThree);
		if (MoonDisk)
		{
			MoonDisk->SetVisibility(true);
			MoonDisk->SetRelativeScale3D(FVector(0.2f, 0.2f, 0.12f));
		}
		UE_LOG(LogTemp, Warning, TEXT("[XunBoss] phase 3 entered ratio=%.2f"), HealthRatio);
	}
}

void AXunBossBase::RevealMarker(UStaticMeshComponent* Marker)
{
	if (!Marker)
	{
		return;
	}
	Marker->SetVisibility(true);
	Marker->SetRelativeScale3D(Marker->GetRelativeScale3D() * 0.2f);
	MarkerAnimTimeLeft = 0.5f;
}

void AXunBossBase::UpdatePhaseVisuals(float DeltaSeconds)
{
	if (MarkerAnimTimeLeft <= 0.0f)
	{
		return;
	}
	MarkerAnimTimeLeft = FMath::Max(0.0f, MarkerAnimTimeLeft - DeltaSeconds);
	const float Progress = 1.0f - MarkerAnimTimeLeft / 0.5f;
	if (PhasePlateTwo && PhasePlateTwo->IsVisible())
	{
		PhasePlateTwo->SetRelativeScale3D(FVector(0.1f, FMath::Lerp(0.16f, 0.8f, Progress), FMath::Lerp(0.18f, 0.9f, Progress)));
	}
	if (PhasePlateThree && PhasePlateThree->IsVisible())
	{
		PhasePlateThree->SetRelativeScale3D(FVector(0.1f, FMath::Lerp(0.12f, 0.6f, Progress), FMath::Lerp(0.16f, 0.8f, Progress)));
	}
	if (MoonDisk && MoonDisk->IsVisible())
	{
		const float MoonScale = FMath::Lerp(0.2f, 1.2f, Progress);
		MoonDisk->SetRelativeScale3D(FVector(MoonScale, MoonScale, 0.12f));
	}
}

int32 AXunBossBase::GetBossPhase() const
{
	return BossPhase;
}

float AXunBossBase::GetPhase2Threshold() const
{
	return Phase2Threshold;
}

float AXunBossBase::GetPhase3Threshold() const
{
	return Phase3Threshold;
}

float AXunBossBase::GetPhaseChangeFlashTimeLeft() const
{
	return PhaseFlashTimeLeft;
}

FString AXunBossBase::GetBossDisplayName() const
{
	if (HealthComponent && !HealthComponent->GetDisplayName().IsEmpty())
	{
		return HealthComponent->GetDisplayName();
	}
	return BossRow.DisplayName;
}

bool AXunBossBase::IsBossEngaged() const
{
	if (!HealthComponent)
	{
		return false;
	}
	return HealthComponent->GetHealthRatio() < 1.0f || HealthComponent->IsDead();
}
