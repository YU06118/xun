// 模块：第一章规则白盒测试导演
#include "Systems/XunCh1RuleTestDirector.h"
#include "Components/LightComponent.h"
#include "Components/SceneComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/DirectionalLight.h"
#include "Engine/Engine.h"
#include "Engine/GameInstance.h"
#include "Engine/Light.h"
#include "Engine/StaticMesh.h"
#include "Engine/StaticMeshActor.h"
#include "Engine/World.h"
#include "EngineUtils.h"
#include "GameFramework/Pawn.h"
#include "Kismet/GameplayStatics.h"
#include "Systems/XunGhostSubsystem.h"
#include "Systems/XunRuleSubsystem.h"

AXunCh1RuleTestDirector::AXunCh1RuleTestDirector()
{
	PrimaryActorTick.bCanEverTick = true;
	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Root"));
}

void AXunCh1RuleTestDirector::BeginPlay()
{
	Super::BeginPlay();
	UWorld* World = GetWorld();
	if (!World)
	{
		return;
	}
	for (TActorIterator<ADirectionalLight> LightIt(World); LightIt; ++LightIt)
	{
		DirectionalLightActor = *LightIt;
		break;
	}
	if (DirectionalLightActor)
	{
		if (ULightComponent* LightComponent = DirectionalLightActor->GetLightComponent())
		{
			OriginalLightIntensity = LightComponent->Intensity;
			bHasOriginalLightIntensity = true;
			LightComponent->SetMobility(EComponentMobility::Movable);
		}
	}
	for (TActorIterator<AActor> ActorIt(World); ActorIt; ++ActorIt)
	{
		if (!VillagerFollowerActor && ActorIt->ActorHasTag(FName(TEXT("VillagerFollower"))))
		{
			VillagerFollowerActor = *ActorIt;
			if (USceneComponent* VillagerRoot = VillagerFollowerActor->GetRootComponent())
			{
				VillagerRoot->SetMobility(EComponentMobility::Movable);
			}
			if (AStaticMeshActor* VillagerMeshActor = Cast<AStaticMeshActor>(VillagerFollowerActor))
			{
				if (UStaticMeshComponent* VillagerMeshComponent = VillagerMeshActor->GetStaticMeshComponent())
				{
					VillagerMeshComponent->SetMobility(EComponentMobility::Movable);
				}
			}
			InitialVillagerLocation = VillagerFollowerActor->GetActorLocation();
			bHasInitialVillagerLocation = true;
		}
		if (!SecondMoonActor && ActorIt->ActorHasTag(FName(TEXT("SecondMoon"))))
		{
			SecondMoonActor = *ActorIt;
			SecondMoonActor->SetActorHiddenInGame(true);
		}
	}
}

void AXunCh1RuleTestDirector::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);
	if (bNight)
	{
		TickNightShelterSteps();
	}
	TickVillagerFollow(DeltaSeconds);
}

void AXunCh1RuleTestDirector::ShowMessage(const FString& Message) const
{
	UE_LOG(LogTemp, Warning, TEXT("[XunCh1Test] %s"), *Message);
	if (GEngine)
	{
		GEngine->AddOnScreenDebugMessage(0x51A3, 2.5f, FColor::Cyan, FString::Printf(TEXT("[XunCh1Test] %s"), *Message));
	}
}

void AXunCh1RuleTestDirector::ApplyNightLighting()
{
	if (!DirectionalLightActor)
	{
		return;
	}
	if (ULightComponent* LightComponent = DirectionalLightActor->GetLightComponent())
	{
		const float TargetIntensity = (bNight && bHasOriginalLightIntensity) ? OriginalLightIntensity * NightLightIntensityScale : OriginalLightIntensity;
		LightComponent->SetIntensity(TargetIntensity);
	}
}

void AXunCh1RuleTestDirector::SetNight(bool bNewNight)
{
	if (bNight == bNewNight)
	{
		return;
	}
	bNight = bNewNight;
	NightWalkAccumCm = 0.0f;
	NightStepCount = 0;
	bWasOutsideShelterAtNight = false;
	bHasLastNightPlayerLocation = false;
	if (!bNight)
	{
		const UGameInstance* GameInstance = GetGameInstance();
		if (UXunRuleSubsystem* RuleSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunRuleSubsystem>() : nullptr)
		{
			RuleSubsystem->NotifyPlayerEnteredShelter();
		}
	}
	ApplyNightLighting();
	ShowMessage(bNight ? TEXT("白盒：入夜") : TEXT("白盒：天亮"));
}

void AXunCh1RuleTestDirector::ToggleNight()
{
	SetNight(!bNight);
}

bool AXunCh1RuleTestDirector::IsNight() const
{
	return bNight;
}

void AXunCh1RuleTestDirector::SetVillagerFollowEnabled(bool bEnabled)
{
	bVillagerFollowEnabled = bEnabled;
	ShowMessage(bEnabled ? TEXT("白盒：村民跟随开启") : TEXT("白盒：村民跟随关闭"));
}

void AXunCh1RuleTestDirector::ToggleVillagerFollow()
{
	SetVillagerFollowEnabled(!bVillagerFollowEnabled);
}

bool AXunCh1RuleTestDirector::IsVillagerFollowEnabled() const
{
	return bVillagerFollowEnabled;
}

float AXunCh1RuleTestDirector::GetDirectionalLightIntensity() const
{
	if (DirectionalLightActor)
	{
		if (const ULightComponent* LightComponent = DirectionalLightActor->GetLightComponent())
		{
			return LightComponent->Intensity;
		}
	}
	return -1.0f;
}

bool AXunCh1RuleTestDirector::RaiseSecondMoon()
{
	UWorld* World = GetWorld();
	const UGameInstance* GameInstance = World ? World->GetGameInstance() : nullptr;
	UXunRuleSubsystem* RuleSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunRuleSubsystem>() : nullptr;
	if (!World || !RuleSubsystem)
	{
		return false;
	}
	const bool bRaised = RuleSubsystem->NotifySecondMoonRaised();
	if (!bRaised)
	{
		ShowMessage(TEXT("白盒：第二个月亮已在天上"));
		return false;
	}
	if (!SecondMoonActor)
	{
		FActorSpawnParameters SpawnParameters;
		SpawnParameters.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
		const FVector MoonLocation = GetActorLocation() + FVector(600.0f, 0.0f, 1800.0f);
		AStaticMeshActor* Moon = World->SpawnActor<AStaticMeshActor>(AStaticMeshActor::StaticClass(), MoonLocation, FRotator::ZeroRotator, SpawnParameters);
		if (Moon)
		{
			Moon->SetActorLabel(TEXT("TEST_SecondMoonRuntime"));
			if (UStaticMeshComponent* MeshComponent = Moon->GetStaticMeshComponent())
			{
				MeshComponent->SetMobility(EComponentMobility::Movable);
				if (UStaticMesh* SphereMesh = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Sphere.Sphere")))
				{
					MeshComponent->SetStaticMesh(SphereMesh);
				}
				MeshComponent->SetCollisionEnabled(ECollisionEnabled::NoCollision);
			}
			Moon->SetActorScale3D(FVector(12.0f, 12.0f, 12.0f));
			SecondMoonActor = Moon;
		}
	}
	if (SecondMoonActor)
	{
		SecondMoonActor->SetActorHiddenInGame(false);
	}
	ShowMessage(TEXT("白盒：第二个月亮升起，15 秒内上高处"));
	return true;
}

void AXunCh1RuleTestDirector::MarkTrueAnchor(FName PointId)
{
	TrueAnchorPointId = PointId;
	ShowMessage(FString::Printf(TEXT("白盒：记录真实锚点 %s（不写磁盘存档）"), *PointId.ToString()));
}

FName AXunCh1RuleTestDirector::GetTrueAnchorPointId() const
{
	return TrueAnchorPointId;
}

int32 AXunCh1RuleTestDirector::GetNightOutsideStepCount() const
{
	return NightStepCount;
}

void AXunCh1RuleTestDirector::ResetDirectorState()
{
	bVillagerFollowEnabled = false;
	TrueAnchorPointId = NAME_None;
	if (VillagerFollowerActor && bHasInitialVillagerLocation)
	{
		VillagerFollowerActor->SetActorLocation(InitialVillagerLocation);
	}
	if (SecondMoonActor)
	{
		SecondMoonActor->SetActorHiddenInGame(true);
	}
	SetNight(false);
}

void AXunCh1RuleTestDirector::TickNightShelterSteps()
{
	UWorld* World = GetWorld();
	if (!World)
	{
		return;
	}
	APawn* PlayerPawn = UGameplayStatics::GetPlayerPawn(World, 0);
	if (!PlayerPawn)
	{
		return;
	}
	const UGameInstance* GameInstance = World->GetGameInstance();
	UXunRuleSubsystem* RuleSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunRuleSubsystem>() : nullptr;
	const FVector PlayerLocation = PlayerPawn->GetActorLocation();
	const FVector CenterLocation = GetActorLocation();
	const float Distance2D = FVector2D::Distance(FVector2D(PlayerLocation.X, PlayerLocation.Y), FVector2D(CenterLocation.X, CenterLocation.Y));
	if (Distance2D <= ShelterRadiusCm)
	{
		if (bWasOutsideShelterAtNight)
		{
			if (RuleSubsystem)
			{
				RuleSubsystem->NotifyPlayerEnteredShelter();
			}
			bWasOutsideShelterAtNight = false;
		}
		NightWalkAccumCm = 0.0f;
		NightStepCount = 0;
		bHasLastNightPlayerLocation = false;
		return;
	}
	if (!bWasOutsideShelterAtNight)
	{
		bWasOutsideShelterAtNight = true;
		NightWalkAccumCm = 0.0f;
		NightStepCount = 0;
		bHasLastNightPlayerLocation = true;
		LastNightPlayerLocation = PlayerLocation;
		return;
	}
	if (bHasLastNightPlayerLocation && StepLengthCm > 0.0f)
	{
		NightWalkAccumCm += FVector2D::Distance(FVector2D(PlayerLocation.X, PlayerLocation.Y), FVector2D(LastNightPlayerLocation.X, LastNightPlayerLocation.Y));
		while (NightWalkAccumCm >= StepLengthCm)
		{
			NightWalkAccumCm -= StepLengthCm;
			++NightStepCount;
			if (RuleSubsystem)
			{
				RuleSubsystem->NotifyPlayerLeftShelterAtNight(NightStepCount);
			}
		}
	}
	LastNightPlayerLocation = PlayerLocation;
	bHasLastNightPlayerLocation = true;
}

void AXunCh1RuleTestDirector::TickVillagerFollow(float DeltaSeconds)
{
	if (!VillagerFollowerActor)
	{
		return;
	}
	UWorld* World = GetWorld();
	if (!World)
	{
		return;
	}
	APawn* PlayerPawn = UGameplayStatics::GetPlayerPawn(World, 0);
	if (!PlayerPawn)
	{
		return;
	}
	if (!bVillagerFollowEnabled)
	{
		return;
	}
	const UGameInstance* GameInstance = World->GetGameInstance();
	UXunRuleSubsystem* RuleSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunRuleSubsystem>() : nullptr;
	if (bNight)
	{
		if (RuleSubsystem)
		{
			RuleSubsystem->NotifyVillagerFollowMovement(0.0f, false);
		}
		return;
	}
	const FVector VillagerLocation = VillagerFollowerActor->GetActorLocation();
	const FVector PlayerLocation = PlayerPawn->GetActorLocation();
	FVector ToPlayer(PlayerLocation.X - VillagerLocation.X, PlayerLocation.Y - VillagerLocation.Y, 0.0f);
	const float Distance = ToPlayer.Size();
	if (Distance > VillagerFollowStopDistanceCm)
	{
		const float MoveLength = FMath::Min(VillagerFollowSpeedCm * DeltaSeconds, Distance - VillagerFollowStopDistanceCm);
		const FVector Direction = ToPlayer / Distance;
		VillagerFollowerActor->SetActorLocation(VillagerLocation + Direction * MoveLength);
		if (RuleSubsystem)
		{
			RuleSubsystem->NotifyVillagerFollowMovement(MoveLength, true);
		}
	}
	else if (RuleSubsystem)
	{
		RuleSubsystem->NotifyVillagerFollowStopped();
	}
}

bool AXunCh1RuleTestDirector::HandleTestSwitch(FName PointId)
{
	const FString SwitchId = PointId.ToString();
	const UGameInstance* GameInstance = GetGameInstance();
	if (SwitchId == TEXT("TEST_ToggleNight"))
	{
		ToggleNight();
		return true;
	}
	if (SwitchId == TEXT("TEST_CallName"))
	{
		UXunRuleSubsystem* RuleSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunRuleSubsystem>() : nullptr;
		if (bNight && RuleSubsystem)
		{
			RuleSubsystem->NotifyNameCalledAndAnsweredAtNight();
			ShowMessage(TEXT("白盒：夜里听见叫名并应答"));
		}
		else
		{
			ShowMessage(TEXT("白天无人叫名，应答无效"));
		}
		return true;
	}
	if (SwitchId == TEXT("TEST_ToggleFollow"))
	{
		ToggleVillagerFollow();
		return true;
	}
	if (SwitchId == TEXT("TEST_RaiseSecondMoon"))
	{
		RaiseSecondMoon();
		return true;
	}
	if (SwitchId == TEXT("TEST_BindGhostRole"))
	{
		UXunGhostSubsystem* GhostSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunGhostSubsystem>() : nullptr;
		if (GhostSubsystem)
		{
			const bool bBound = GhostSubsystem->BindGhostRole(FName(TEXT("Ghost_Ch1_SwapFace")));
			ShowMessage(bBound ? TEXT("白盒：已绑定守祠人行当") : TEXT("白盒：绑定守祠人失败"));
		}
		return true;
	}
	return false;
}
