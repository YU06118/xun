// 模块：XunEnemyBase 实现，驱动敌人状态、攻击、受击与死亡。
#include "Combat/XunEnemyBase.h"
#include "Character/XunPlayerCharacter.h"
#include "Combat/XunEnemyHealthComponent.h"
#include "Combat/XunHeightBandLibrary.h"
#include "Components/CapsuleComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Core/XunDataSubsystem.h"
#include "Engine/GameInstance.h"
#include "Engine/World.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "Kismet/GameplayStatics.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "UObject/ConstructorHelpers.h"

AXunEnemyBase::AXunEnemyBase()
{
	PrimaryActorTick.bCanEverTick = true;
	GetCapsuleComponent()->InitCapsuleSize(42.0f, 90.0f);
	GetMesh()->SetVisibility(false);
	GetMesh()->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	if (UCharacterMovementComponent* Movement = GetCharacterMovement())
	{
		Movement->bOrientRotationToMovement = false;
		Movement->bRunPhysicsWithNoController = true;
		Movement->MaxWalkSpeed = 180.0f;
	}
	bUseControllerRotationYaw = false;

	static ConstructorHelpers::FObjectFinder<UStaticMesh> CylinderMesh(TEXT("/Engine/BasicShapes/Cylinder.Cylinder"));
	static ConstructorHelpers::FObjectFinder<UStaticMesh> CubeMesh(TEXT("/Engine/BasicShapes/Cube.Cube"));
	static ConstructorHelpers::FObjectFinder<UMaterialInterface> ShapeMaterial(TEXT("/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"));

	TorsoMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("TorsoMesh"));
	TorsoMesh->SetupAttachment(GetCapsuleComponent());
	TorsoMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	if (CylinderMesh.Succeeded())
	{
		TorsoMesh->SetStaticMesh(CylinderMesh.Object);
	}

	HeadMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("HeadMesh"));
	HeadMesh->SetupAttachment(GetCapsuleComponent());
	HeadMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	if (CubeMesh.Succeeded())
	{
		HeadMesh->SetStaticMesh(CubeMesh.Object);
	}

	ArmLeftMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("ArmLeftMesh"));
	ArmLeftMesh->SetupAttachment(GetCapsuleComponent());
	ArmLeftMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	if (CubeMesh.Succeeded())
	{
		ArmLeftMesh->SetStaticMesh(CubeMesh.Object);
	}

	ArmRightMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("ArmRightMesh"));
	ArmRightMesh->SetupAttachment(GetCapsuleComponent());
	ArmRightMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	if (CubeMesh.Succeeded())
	{
		ArmRightMesh->SetStaticMesh(CubeMesh.Object);
	}

	HatMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("HatMesh"));
	HatMesh->SetupAttachment(GetCapsuleComponent());
	HatMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	if (CylinderMesh.Succeeded())
	{
		HatMesh->SetStaticMesh(CylinderMesh.Object);
	}

	TelegraphRing = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("TelegraphRing"));
	TelegraphRing->SetupAttachment(GetCapsuleComponent());
	TelegraphRing->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	if (CylinderMesh.Succeeded())
	{
		TelegraphRing->SetStaticMesh(CylinderMesh.Object);
	}
	TelegraphRing->SetVisibility(false);

	HealthComponent = CreateDefaultSubobject<UXunEnemyHealthComponent>(TEXT("HealthComponent"));
	HealthComponent->bAutoInitialize = false;

	if (ShapeMaterial.Succeeded())
	{
		TorsoMesh->SetMaterial(0, ShapeMaterial.Object);
		HeadMesh->SetMaterial(0, ShapeMaterial.Object);
		ArmLeftMesh->SetMaterial(0, ShapeMaterial.Object);
		ArmRightMesh->SetMaterial(0, ShapeMaterial.Object);
		HatMesh->SetMaterial(0, ShapeMaterial.Object);
		TelegraphRing->SetMaterial(0, ShapeMaterial.Object);
	}
}

void AXunEnemyBase::BeginPlay()
{
	Super::BeginPlay();
	if (UCharacterMovementComponent* Movement = GetCharacterMovement())
	{
		if (Movement->MovementMode == MOVE_None)
		{
			Movement->SetMovementMode(MOVE_Walking);
		}
		UE_LOG(LogTemp, Warning, TEXT("[XunEnemy] move ready row=%s mode=%d max_walk=%.0f max_step=%.0f run_no_ctrl=%d"), *MonsterRowName.ToString(), Movement->MovementMode.GetIntValue(), Movement->MaxWalkSpeed, Movement->MaxStepHeight, Movement->bRunPhysicsWithNoController ? 1 : 0);
	}
	if (HealthComponent)
	{
		HealthComponent->MonsterRowName = MonsterRowName;
		HealthComponent->InitializeFromMonsterRow(MonsterRowName);
	}
	bAttackRowLoaded = LoadAttackRow();
	BuildSilhouette();
	ApplyTint(TorsoMesh, FLinearColor::FromSRGBColor(BodyTint));
	ApplyTint(HeadMesh, FLinearColor::FromSRGBColor(BodyTint));
	ApplyTint(ArmLeftMesh, FLinearColor::FromSRGBColor(BodyTint));
	ApplyTint(ArmRightMesh, FLinearColor::FromSRGBColor(BodyTint));
	ApplyTint(HatMesh, FLinearColor::FromSRGBColor(FColor(31, 28, 24)));
	ApplyTint(TelegraphRing, FLinearColor::FromSRGBColor(TelegraphTint));
	UE_LOG(LogTemp, Warning, TEXT("[XunEnemy] spawned row=%s attackRow=%s loaded=%d"), *MonsterRowName.ToString(), *AttackRowName.ToString(), bAttackRowLoaded ? 1 : 0);
}

void AXunEnemyBase::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);
	if (!HealthComponent || HealthComponent->IsDead())
	{
		return;
	}
	if (CooldownLeft > 0.0f)
	{
		CooldownLeft = FMath::Max(0.0f, CooldownLeft - DeltaSeconds);
	}
	if (HealthComponent->IsStaggered())
	{
		return;
	}
	UpdateEnemyState(DeltaSeconds);
}

void AXunEnemyBase::BuildSilhouette()
{
	const float HalfHeight = GetCapsuleComponent() ? GetCapsuleComponent()->GetScaledCapsuleHalfHeight() : 90.0f;
	const float FootZ = -HalfHeight;
	if (TorsoMesh)
	{
		TorsoMesh->SetRelativeScale3D(FVector(BodyRadiusCm * 2.0f / 100.0f, BodyRadiusCm * 2.0f / 100.0f, BodyHeightCm / 100.0f));
		TorsoMesh->SetRelativeLocation(FVector(0.0f, 0.0f, FootZ + BodyHeightCm * 0.5f));
	}
	if (HeadMesh)
	{
		HeadMesh->SetRelativeScale3D(FVector(HeadSizeCm / 100.0f, HeadSizeCm / 100.0f, HeadSizeCm / 100.0f));
		HeadMesh->SetRelativeLocation(FVector(0.0f, 0.0f, FootZ + BodyHeightCm + HeadSizeCm * 0.5f));
	}
	if (ArmLeftMesh)
	{
		ArmLeftMesh->SetRelativeScale3D(FVector(ArmLengthCm / 100.0f, 0.2f, 0.2f));
		ArmLeftMesh->SetRelativeLocation(FVector(0.0f, -ArmLengthCm * 0.5f, FootZ + BodyHeightCm * 0.9f));
	}
	if (ArmRightMesh)
	{
		ArmRightMesh->SetRelativeScale3D(FVector(ArmLengthCm / 100.0f, 0.2f, 0.2f));
		ArmRightMesh->SetRelativeLocation(FVector(0.0f, ArmLengthCm * 0.5f, FootZ + BodyHeightCm * 0.9f));
	}
	if (HatMesh)
	{
		HatMesh->SetVisibility(bHasHat);
		HatMesh->SetRelativeScale3D(FVector(HatDiameterCm / 100.0f, HatDiameterCm / 100.0f, 0.08f));
		HatMesh->SetRelativeLocation(FVector(0.0f, 0.0f, FootZ + BodyHeightCm + HeadSizeCm + 4.0f));
	}
	if (TelegraphRing)
	{
		TelegraphRing->SetRelativeLocation(FVector(0.0f, 0.0f, FootZ + 1.0f));
		TelegraphRing->SetRelativeScale3D(FVector(0.5f, 0.5f, 0.02f));
	}
	if (bSunkBase && TorsoMesh)
	{
		TorsoMesh->SetRelativeLocation(FVector(0.0f, 0.0f, FootZ + BodyHeightCm * 0.5f - 30.0f));
	}
}

bool AXunEnemyBase::LoadAttackRow()
{
	const UWorld* World = GetWorld();
	const UGameInstance* GameInstance = World ? World->GetGameInstance() : nullptr;
	const UXunDataSubsystem* DataSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunDataSubsystem>() : nullptr;
	if (!DataSubsystem)
	{
		return false;
	}
	if (!DataSubsystem->FindCombatMoveRow(AttackRowName, AttackRow))
	{
		UE_LOG(LogTemp, Error, TEXT("[XunEnemy] DT_CombatMoves row missing: %s"), *AttackRowName.ToString());
		return false;
	}
	if (!DataSubsystem->FindHeightBandRow(AttackRow.HeightBandTag, AttackBandRow))
	{
		UE_LOG(LogTemp, Error, TEXT("[XunEnemy] DT_HeightBands row missing for tag %d"), static_cast<int32>(AttackRow.HeightBandTag));
		return false;
	}
	TelegraphRadiusCm = AttackRow.HitRadiusCm;
	if (UCharacterMovementComponent* Movement = GetCharacterMovement())
	{
		if (AttackRow.MoveSpeedCm > 0.0f)
		{
			Movement->MaxWalkSpeed = AttackRow.MoveSpeedCm;
		}
	}
	return true;
}

void AXunEnemyBase::UpdateEnemyState(float DeltaSeconds)
{
	APawn* PlayerPawn = UGameplayStatics::GetPlayerPawn(this, 0);
	AXunPlayerCharacter* Player = Cast<AXunPlayerCharacter>(PlayerPawn);
	if (!Player || Player->IsDead())
	{
		EnemyState = EXunEnemyState::Idle;
		SetTelegraphVisible(false);
		return;
	}
	const float Distance = FVector::Dist2D(GetActorLocation(), Player->GetActorLocation());
	switch (EnemyState)
	{
	case EXunEnemyState::Idle:
		if (Distance <= AggroRadiusCm)
		{
			EnemyState = EXunEnemyState::Chase;
			BlockedTimeSeconds = 0.0f;
			UnstuckTimeLeft = 0.0f;
			UnstuckDirection = FVector::ZeroVector;
			UE_LOG(LogTemp, Warning, TEXT("[XunEnemy] chase start row=%s dist=%.0f"), *MonsterRowName.ToString(), Distance);
		}
		break;
	case EXunEnemyState::Chase:
	{
		MoveTowardPlayer(PlayerPawn, DeltaSeconds);
		const float AttackRange = bAttackRowLoaded ? AttackRow.HitRadiusCm * 0.85f : 120.0f;
		if (Distance <= AttackRange && CooldownLeft <= 0.0f && bAttackRowLoaded)
		{
			StartAttack();
		}
		break;
	}
	case EXunEnemyState::Windup:
		StateElapsed += DeltaSeconds;
		if (TelegraphRing && bAttackRowLoaded)
		{
			const float WindupSeconds = FMath::Max(0.01f, AttackRow.WindupSeconds);
			const float Progress = FMath::Clamp(StateElapsed / WindupSeconds, 0.0f, 1.0f);
			const float Radius = TelegraphRadiusCm * (0.3f + 0.7f * Progress);
			TelegraphRing->SetRelativeScale3D(FVector(Radius * 2.0f / 100.0f, Radius * 2.0f / 100.0f, 0.02f));
		}
		if (bAttackRowLoaded && StateElapsed >= AttackRow.WindupSeconds)
		{
			ResolveAttack();
			EnemyState = EXunEnemyState::Recover;
			StateElapsed = 0.0f;
		}
		break;
	case EXunEnemyState::Recover:
		StateElapsed += DeltaSeconds;
		if (!bAttackRowLoaded || StateElapsed >= AttackRow.RecoverySeconds)
		{
			EnemyState = EXunEnemyState::Chase;
			StateElapsed = 0.0f;
			CooldownLeft = bAttackRowLoaded ? AttackRow.CooldownSeconds : 1.0f;
		}
		break;
	default:
		break;
	}
}

void AXunEnemyBase::MoveTowardPlayer(APawn* PlayerPawn, float DeltaSeconds)
{
	if (!PlayerPawn)
	{
		return;
	}
	if (UCharacterMovementComponent* Movement = GetCharacterMovement())
	{
		if (Movement->MovementMode == MOVE_None)
		{
			Movement->SetMovementMode(MOVE_Walking);
		}
	}
	FVector ToPlayer = PlayerPawn->GetActorLocation() - GetActorLocation();
	ToPlayer.Z = 0.0f;
	if (ToPlayer.SizeSquared() < 4.0f)
	{
		return;
	}
	const FVector Direction = ToPlayer.GetSafeNormal();
	if (UnstuckTimeLeft > 0.0f)
	{
		UnstuckTimeLeft = FMath::Max(0.0f, UnstuckTimeLeft - DeltaSeconds);
		SetActorRotation(FRotator(0.0f, UnstuckDirection.Rotation().Yaw, 0.0f));
		AddMovementInput(UnstuckDirection, 1.0f);
		return;
	}
	const float AttackStopDistance = bAttackRowLoaded ? AttackRow.HitRadiusCm : 100.0f;
	const bool bOutsideAttackStop = ToPlayer.SizeSquared() > AttackStopDistance * AttackStopDistance;
	if (bOutsideAttackStop && GetVelocity().SizeSquared2D() < 25.0f)
	{
		BlockedTimeSeconds += DeltaSeconds;
		if (BlockedTimeSeconds >= 0.35f)
		{
			BlockedTimeSeconds = 0.0f;
			UnstuckSideSign = -UnstuckSideSign;
			UnstuckDirection = Direction.RotateAngleAxis(90.0f * UnstuckSideSign, FVector::UpVector);
			UnstuckTimeLeft = 0.45f;
			UE_LOG(LogTemp, Warning, TEXT("[XunEnemy] unstuck row=%s side=%.0f pos=%s"), *MonsterRowName.ToString(), UnstuckSideSign, *GetActorLocation().ToCompactString());
			SetActorRotation(FRotator(0.0f, UnstuckDirection.Rotation().Yaw, 0.0f));
			AddMovementInput(UnstuckDirection, 1.0f);
			return;
		}
	}
	else
	{
		BlockedTimeSeconds = 0.0f;
	}
	SetActorRotation(FRotator(0.0f, Direction.Rotation().Yaw, 0.0f));
	AddMovementInput(Direction, 1.0f);
}

void AXunEnemyBase::StartAttack()
{
	EnemyState = EXunEnemyState::Windup;
	StateElapsed = 0.0f;
	BlockedTimeSeconds = 0.0f;
	UnstuckTimeLeft = 0.0f;
	UnstuckDirection = FVector::ZeroVector;
	TelegraphRadiusCm = AttackRow.HitRadiusCm;
	SetTelegraphVisible(true);
	UE_LOG(LogTemp, Warning, TEXT("[XunEnemy] attack windup row=%s windup=%.2f band=%s"), *AttackRowName.ToString(), AttackRow.WindupSeconds, *UXunDataSubsystem::GetHeightBandRowName(AttackRow.HeightBandTag).ToString());
}

void AXunEnemyBase::ResolveAttack()
{
	SetTelegraphVisible(false);
	APawn* PlayerPawn = UGameplayStatics::GetPlayerPawn(this, 0);
	AXunPlayerCharacter* Player = Cast<AXunPlayerCharacter>(PlayerPawn);
	if (!Player || Player->IsDead())
	{
		return;
	}
	const float Distance = FVector::Dist2D(GetActorLocation(), Player->GetActorLocation());
	if (Distance > AttackRow.HitRadiusCm)
	{
		UE_LOG(LogTemp, Warning, TEXT("[XunEnemy] attack missed distance=%.0f radius=%.0f"), Distance, AttackRow.HitRadiusCm);
		return;
	}
	const float SupportHeight = GetSupportHeightCm();
	const float PlayerFootHeight = GetPlayerFootHeightCm(PlayerPawn);
	const bool bBandHit = UXunHeightBandLibrary::IsHeightBandOverlapAtPoint(AttackBandRow, SupportHeight, SupportHeight, PlayerFootHeight);
	UE_LOG(LogTemp, Warning, TEXT("[XunEnemy] attack resolve dist=%.0f band=%s support=%.0f playerFoot=%.0f bandHit=%d"), Distance, *UXunDataSubsystem::GetHeightBandRowName(AttackRow.HeightBandTag).ToString(), SupportHeight, PlayerFootHeight, bBandHit ? 1 : 0);
	if (!bBandHit)
	{
		return;
	}
	const FString SourceLabel = HealthComponent ? HealthComponent->GetDisplayName() : GetName();
	Player->ReceiveEnemyAttack(AttackRow.Damage, SourceLabel);
}

float AXunEnemyBase::GetSupportHeightCm() const
{
	UWorld* World = GetWorld();
	if (!World)
	{
		return GetActorLocation().Z;
	}
	const FVector Start = GetActorLocation();
	const FVector End = Start - FVector(0.0f, 0.0f, 600.0f);
	FHitResult Hit;
	FCollisionQueryParams Params(SCENE_QUERY_STAT(XunEnemySupport), false, this);
	if (World->LineTraceSingleByChannel(Hit, Start, End, ECC_Visibility, Params))
	{
		return Hit.ImpactPoint.Z;
	}
	return GetActorLocation().Z - 90.0f;
}

float AXunEnemyBase::GetPlayerFootHeightCm(const APawn* PlayerPawn) const
{
	if (!PlayerPawn)
	{
		return 0.0f;
	}
	float HalfHeight = 0.0f;
	if (const ACharacter* PlayerCharacter = Cast<ACharacter>(PlayerPawn))
	{
		if (const UCapsuleComponent* Capsule = PlayerCharacter->GetCapsuleComponent())
		{
			HalfHeight = Capsule->GetScaledCapsuleHalfHeight();
		}
	}
	return PlayerPawn->GetActorLocation().Z - HalfHeight;
}

void AXunEnemyBase::SetTelegraphVisible(bool bVisible)
{
	if (TelegraphRing)
	{
		TelegraphRing->SetVisibility(bVisible);
	}
}

void AXunEnemyBase::ApplyTint(UStaticMeshComponent* TargetMesh, const FLinearColor& Color)
{
	if (!TargetMesh)
	{
		return;
	}
	for (int32 Index = 0; Index < TargetMesh->GetNumMaterials(); ++Index)
	{
		UMaterialInstanceDynamic* DynamicMaterial = TargetMesh->CreateAndSetMaterialInstanceDynamic(Index);
		if (DynamicMaterial)
		{
			DynamicMaterial->SetVectorParameterValue(TEXT("Color"), Color);
		}
	}
}

float AXunEnemyBase::ApplyHitDamage(float Damage, float Poise, FName MoveRowName)
{
	if (!HealthComponent)
	{
		return 0.0f;
	}
	return HealthComponent->ApplyDamage(Damage, Poise, this);
}

UXunEnemyHealthComponent* AXunEnemyBase::GetHealthComponent() const
{
	return HealthComponent;
}

EXunEnemyState AXunEnemyBase::GetEnemyState() const
{
	return EnemyState;
}

FName AXunEnemyBase::GetAttackRowName() const
{
	return AttackRowName;
}

FCombatMoveRow AXunEnemyBase::GetAttackRow() const
{
	return AttackRow;
}

void AXunEnemyBase::HandlePhaseCheck(float HealthRatio)
{
}

bool AXunEnemyBase::IsStaggeredByHit() const
{
	return HealthComponent && HealthComponent->IsStaggered();
}
