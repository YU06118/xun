// 模块：第一章规则白盒测试导演
#include "Systems/XunCh1RuleTestDirector.h"
#include "Components/LightComponent.h"
#include "Components/SceneComponent.h"
#include "Components/StaticMeshComponent.h"
#include "DrawDebugHelpers.h"
#include "Engine/DirectionalLight.h"
#include "Engine/Engine.h"
#include "Engine/Font.h"
#include "Engine/GameInstance.h"
#include "Engine/Light.h"
#include "Engine/StaticMesh.h"
#include "Engine/StaticMeshActor.h"
#include "Engine/World.h"
#include "EngineUtils.h"
#include "UObject/UnrealType.h"
#include "GameFramework/HUD.h"
#include "GameFramework/Pawn.h"
#include "GameFramework/PlayerController.h"
#include "Kismet/GameplayStatics.h"
#include "Systems/XunGhostSubsystem.h"
#include "Systems/XunInteractableComponent.h"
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
	UpdatePointLabels();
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
	if (const UGameInstance* GameInstance = GetGameInstance())
	{
		if (UXunRuleSubsystem* RuleSubsystem = GameInstance->GetSubsystem<UXunRuleSubsystem>())
		{
			RuleSubsystem->SetNighttime(bNight);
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
	if (const UGameInstance* GameInstance = GetGameInstance())
	{
		if (UXunGhostSubsystem* GhostSubsystem = GameInstance->GetSubsystem<UXunGhostSubsystem>())
		{
			GhostSubsystem->RecordTrueAnchorPoint(PointId);
		}
	}
	ShowMessage(FString::Printf(TEXT("白盒：记录真实锚点 %s（不写磁盘存档）"), *PointId.ToString()));
}

FName AXunCh1RuleTestDirector::GetTrueAnchorPointId() const
{
	const UGameInstance* GameInstance = GetGameInstance();
	const UXunGhostSubsystem* GhostSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunGhostSubsystem>() : nullptr;
	if (GhostSubsystem)
	{
		const FName Recorded = GhostSubsystem->GetRecordedTrueAnchorPointId();
		if (!Recorded.IsNone())
		{
			return Recorded;
		}
	}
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
	if (const UGameInstance* GameInstance = GetGameInstance())
	{
		if (UXunGhostSubsystem* GhostSubsystem = GameInstance->GetSubsystem<UXunGhostSubsystem>())
		{
			GhostSubsystem->ResetRecordedTrueAnchor();
		}
	}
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
		if (RuleSubsystem)
		{
			RuleSubsystem->SetPlayerInShelter(true);
		}
		return;
	}
	if (!bWasOutsideShelterAtNight)
	{
		bWasOutsideShelterAtNight = true;
		NightWalkAccumCm = 0.0f;
		NightStepCount = 0;
		bHasLastNightPlayerLocation = true;
		LastNightPlayerLocation = PlayerLocation;
		if (RuleSubsystem)
		{
			RuleSubsystem->SetPlayerInShelter(false);
		}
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
		if (RuleSubsystem && RuleSubsystem->IsNighttime())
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
	if (SwitchId == TEXT("TEST_TriggerMarksNow"))
	{
		UXunRuleSubsystem* RuleSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunRuleSubsystem>() : nullptr;
		const int32 TriggeredCount = RuleSubsystem ? RuleSubsystem->DebugTriggerAllActiveMarksNow() : 0;
		ShowMessage(TriggeredCount > 0 ? FString::Printf(TEXT("白盒：立即结算暗记 %d 条"), TriggeredCount) : FString(TEXT("白盒：当前没有待结算暗记")));
		return true;
	}
	return false;
}

void AXunCh1RuleTestDirector::CollectPointLabelTargets()
{
	PointLabelTargets.Reset();
	UWorld* World = GetWorld();
	if (!World)
	{
		return;
	}
	for (TActorIterator<AActor> ActorIt(World); ActorIt; ++ActorIt)
	{
		AActor* Candidate = *ActorIt;
		if (!IsValid(Candidate))
		{
			continue;
		}
		if (Candidate->FindComponentByClass<UXunInteractableComponent>() || Candidate->ActorHasTag(FName(TEXT("VillagerFollower"))))
		{
			PointLabelTargets.Add(Candidate);
		}
	}
	PointLabelTargets.Sort([this](const AActor& Left, const AActor& Right)
	{
		const FString LeftText = ResolvePointLabelText(&Left, Left.FindComponentByClass<UXunInteractableComponent>());
		const FString RightText = ResolvePointLabelText(&Right, Right.FindComponentByClass<UXunInteractableComponent>());
		return LeftText < RightText;
	});
}

FString AXunCh1RuleTestDirector::ResolvePointLabelText(const AActor* TargetActor, const UXunInteractableComponent* InteractComponent) const
{
	if (!TargetActor)
	{
		return TEXT("");
	}
	if (!InteractComponent)
	{
		return TargetActor->ActorHasTag(FName(TEXT("VillagerFollower"))) ? TEXT("村民跟随者") : TEXT("");
	}
	const FString PointId = InteractComponent->GetInteractPointId().ToString();
	if (PointId == TEXT("IP_NoticeBoard"))
	{
		return TargetActor->GetActorLocation().X < 6000.0 ? TEXT("E03 告示板副本") : TEXT("原告示板");
	}
	if (PointId == TEXT("IP_ShrineApproach"))
	{
		return TEXT("E04 祠堂");
	}
	if (PointId == TEXT("E05"))
	{
		return TEXT("E05 谷垛刻痕");
	}
	if (PointId == TEXT("E09"))
	{
		return TEXT("E09 田埂假人");
	}
	if (PointId == TEXT("E11"))
	{
		return TEXT("E11 喝池水");
	}
	if (PointId == TEXT("E14"))
	{
		return TEXT("E14 扫供桌");
	}
	if (PointId == TEXT("E17"))
	{
		return TEXT("E17 香炉底");
	}
	if (PointId == TEXT("IP_OldTree"))
	{
		return TEXT("IP 老槐树");
	}
	if (PointId == TEXT("IP_FieldDummyA"))
	{
		return TEXT("IP 假人门A");
	}
	if (PointId == TEXT("IP_ZaojiPool"))
	{
		return TEXT("IP 酒糟池");
	}
	if (PointId == TEXT("TEST_ToggleNight"))
	{
		return TEXT("测 切昼夜");
	}
	if (PointId == TEXT("TEST_CallName"))
	{
		return TEXT("测 叫名");
	}
	if (PointId == TEXT("TEST_ToggleFollow"))
	{
		return TEXT("测 跟随开关");
	}
	if (PointId == TEXT("TEST_RaiseSecondMoon"))
	{
		return TEXT("测 第二月");
	}
	if (PointId == TEXT("TEST_BindGhostRole"))
	{
		return TEXT("测 绑定行当");
	}
	if (PointId == TEXT("TEST_TriggerMarksNow"))
	{
		return TEXT("测 立即结算暗记");
	}
	return PointId;
}

FColor AXunCh1RuleTestDirector::ResolvePointLabelColor(const AActor* TargetActor, const UXunInteractableComponent* InteractComponent) const
{
	if (!TargetActor || !InteractComponent)
	{
		return FColor(255, 140, 0);
	}
	const FString PointId = InteractComponent->GetInteractPointId().ToString();
	if (PointId.StartsWith(TEXT("TEST_")))
	{
		return FColor::Yellow;
	}
	if (PointId == TEXT("IP_ShrineApproach") || PointId == TEXT("E05") || PointId == TEXT("E09") || PointId == TEXT("E11") || PointId == TEXT("E14") || PointId == TEXT("E17"))
	{
		return FColor::Cyan;
	}
	if (PointId == TEXT("IP_NoticeBoard") && TargetActor->GetActorLocation().X < 6000.0)
	{
		return FColor::Cyan;
	}
	if (PointId.StartsWith(TEXT("IP_")))
	{
		return FColor::Green;
	}
	return FColor::White;
}

float AXunCh1RuleTestDirector::ResolvePointLabelRadius(const UXunInteractableComponent* InteractComponent) const
{
	if (InteractComponent && InteractComponent->GetInteractRadiusCm() > 0.0f)
	{
		return InteractComponent->GetInteractRadiusCm();
	}
	return 120.0f;
}

void AXunCh1RuleTestDirector::ClearPublishedPointLabels()
{
	LastPointLabelActors.Reset();
	LastPointLabelTexts.Reset();
	LastPointLabelLocations.Reset();
	LastPointLabelColors.Reset();
}

void AXunCh1RuleTestDirector::UpdatePointLabels()
{
	ClearPublishedPointLabels();
	if (!bShowPointLabels)
	{
		return;
	}
	UWorld* World = GetWorld();
	if (!World)
	{
		return;
	}
	if (PointLabelTargets.Num() == 0)
	{
		CollectPointLabelTargets();
	}
	if (!LabelFont)
	{
		LabelFont = LoadObject<UFont>(nullptr, TEXT("/Engine/EngineFonts/Roboto.Roboto"));
		if (!LabelFont && GEngine)
		{
			LabelFont = GEngine->GetMediumFont();
		}
	}
	APlayerController* PlayerController = UGameplayStatics::GetPlayerController(World, 0);
	AHUD* Hud = PlayerController ? PlayerController->GetHUD() : nullptr;
	for (AActor* TargetActor : PointLabelTargets)
	{
		if (!IsValid(TargetActor))
		{
			continue;
		}
		UXunInteractableComponent* InteractComponent = TargetActor->FindComponentByClass<UXunInteractableComponent>();
		const FString Text = ResolvePointLabelText(TargetActor, InteractComponent);
		if (Text.IsEmpty())
		{
			continue;
		}
		const FColor Color = ResolvePointLabelColor(TargetActor, InteractComponent);
		const FVector BaseLocation = TargetActor->GetActorLocation();
		const FVector LabelLocation = BaseLocation + FVector(0.0f, 0.0f, PointLabelHeightCm);
		if (Hud && LabelFont)
		{
			Hud->AddDebugText(Text, TargetActor, 0.25f, LabelLocation, LabelLocation, Color, false, true, false, LabelFont, PointLabelFontScale, true);
		}
		DrawDebugLine(World, BaseLocation, BaseLocation + FVector(0.0f, 0.0f, PointBeaconHeightCm), Color, false, 0.0f, 0, 2.5f);
		const FVector CircleCenter = BaseLocation + FVector(0.0f, 0.0f, 3.0f);
		DrawDebugCircle(World, CircleCenter, ResolvePointLabelRadius(InteractComponent), 32, Color, false, 0.0f, 0, 2.0f, FVector(0.0f, 1.0f, 0.0f), FVector(0.0f, 0.0f, 1.0f), false);
		LastPointLabelActors.Add(TargetActor);
		LastPointLabelTexts.Add(Text);
		LastPointLabelLocations.Add(LabelLocation);
		LastPointLabelColors.Add(Color);
	}
}

void AXunCh1RuleTestDirector::SetShowPointLabels(bool bNewShowPointLabels)
{
	bShowPointLabels = bNewShowPointLabels;
	if (!bShowPointLabels)
	{
		if (UWorld* World = GetWorld())
		{
			APlayerController* PlayerController = UGameplayStatics::GetPlayerController(World, 0);
			AHUD* Hud = PlayerController ? PlayerController->GetHUD() : nullptr;
			if (Hud)
			{
				for (AActor* TargetActor : PointLabelTargets)
				{
					if (IsValid(TargetActor))
					{
						Hud->RemoveDebugText(TargetActor, false);
					}
				}
			}
		}
		ClearPublishedPointLabels();
	}
}

void AXunCh1RuleTestDirector::TogglePointLabels()
{
	SetShowPointLabels(!bShowPointLabels);
}

bool AXunCh1RuleTestDirector::IsShowPointLabels() const
{
	return bShowPointLabels;
}

int32 AXunCh1RuleTestDirector::GetPointLabelCount() const
{
	return LastPointLabelTexts.Num();
}

TArray<FString> AXunCh1RuleTestDirector::GetPointLabelTexts() const
{
	return LastPointLabelTexts;
}

TArray<FVector> AXunCh1RuleTestDirector::GetPointLabelLocations() const
{
	return LastPointLabelLocations;
}

TArray<FColor> AXunCh1RuleTestDirector::GetPointLabelColors() const
{
	return LastPointLabelColors;
}

TArray<AActor*> AXunCh1RuleTestDirector::GetPointLabelActors() const
{
	TArray<AActor*> OutActors;
	OutActors.Reserve(LastPointLabelActors.Num());
	for (const TObjectPtr<AActor>& Entry : LastPointLabelActors)
	{
		OutActors.Add(Entry.Get());
	}
	return OutActors;
}

UFont* AXunCh1RuleTestDirector::GetPointLabelFont() const
{
	return LabelFont;
}

int32 AXunCh1RuleTestDirector::GetHudPointLabelEntryCount() const
{
	UWorld* World = GetWorld();
	APlayerController* PlayerController = World ? UGameplayStatics::GetPlayerController(World, 0) : nullptr;
	AHUD* Hud = PlayerController ? PlayerController->GetHUD() : nullptr;
	if (!Hud)
	{
		return -1;
	}
	const FArrayProperty* ArrayProp = FindFProperty<FArrayProperty>(AHUD::StaticClass(), TEXT("DebugTextList"));
	const FStructProperty* StructProp = ArrayProp ? CastField<FStructProperty>(ArrayProp->Inner) : nullptr;
	const FObjectProperty* SrcActorProp = StructProp ? FindFProperty<FObjectProperty>(StructProp->Struct, TEXT("SrcActor")) : nullptr;
	if (!ArrayProp || !StructProp || !SrcActorProp)
	{
		return -1;
	}
	FScriptArrayHelper ArrayHelper(ArrayProp, ArrayProp->ContainerPtrToValuePtr<const void>(Hud));
	int32 Count = 0;
	for (int32 Index = 0; Index < ArrayHelper.Num(); ++Index)
	{
		const void* ElementPtr = ArrayHelper.GetRawPtr(Index);
		const AActor* SrcActor = Cast<AActor>(SrcActorProp->GetObjectPropertyValue_InContainer(ElementPtr));
		if (SrcActor && LastPointLabelActors.Contains(SrcActor))
		{
			++Count;
		}
	}
	return Count;
}

bool AXunCh1RuleTestDirector::VerifyHudPointLabelFontsAndTexts() const
{
	if (!LabelFont || LabelFont->FontCacheType != EFontCacheType::Runtime)
	{
		return false;
	}
	UWorld* World = GetWorld();
	APlayerController* PlayerController = World ? UGameplayStatics::GetPlayerController(World, 0) : nullptr;
	AHUD* Hud = PlayerController ? PlayerController->GetHUD() : nullptr;
	if (!Hud || LastPointLabelTexts.Num() == 0)
	{
		return false;
	}
	const FArrayProperty* ArrayProp = FindFProperty<FArrayProperty>(AHUD::StaticClass(), TEXT("DebugTextList"));
	const FStructProperty* StructProp = ArrayProp ? CastField<FStructProperty>(ArrayProp->Inner) : nullptr;
	const FObjectProperty* SrcActorProp = StructProp ? FindFProperty<FObjectProperty>(StructProp->Struct, TEXT("SrcActor")) : nullptr;
	const FStrProperty* TextProp = StructProp ? FindFProperty<FStrProperty>(StructProp->Struct, TEXT("DebugText")) : nullptr;
	const FObjectProperty* FontProp = StructProp ? FindFProperty<FObjectProperty>(StructProp->Struct, TEXT("Font")) : nullptr;
	if (!ArrayProp || !StructProp || !SrcActorProp || !TextProp || !FontProp)
	{
		return false;
	}
	FScriptArrayHelper ArrayHelper(ArrayProp, ArrayProp->ContainerPtrToValuePtr<const void>(Hud));
	int32 MatchedCount = 0;
	for (int32 Index = 0; Index < ArrayHelper.Num(); ++Index)
	{
		const void* ElementPtr = ArrayHelper.GetRawPtr(Index);
		const AActor* SrcActor = Cast<AActor>(SrcActorProp->GetObjectPropertyValue_InContainer(ElementPtr));
		if (!SrcActor || !LastPointLabelActors.Contains(SrcActor))
		{
			continue;
		}
		const UFont* Font = Cast<UFont>(FontProp->GetObjectPropertyValue_InContainer(ElementPtr));
		const FString& Text = TextProp->GetPropertyValue_InContainer(ElementPtr);
		if (!Font || Font != LabelFont || Font->FontCacheType != EFontCacheType::Runtime || !LastPointLabelTexts.Contains(Text))
		{
			return false;
		}
		++MatchedCount;
	}
	return MatchedCount == LastPointLabelTexts.Num();
}

bool AXunCh1RuleTestDirector::VerifyPointLabelFontHasCjkFallback() const
{
	if (!LabelFont || LabelFont->FontCacheType != EFontCacheType::Runtime)
	{
		return false;
	}
	const FCompositeFont* Composite = LabelFont->GetCompositeFont();
	if (!Composite)
	{
		return false;
	}
	const int32 TestCodePoint = 0x544A;
	for (const FCompositeSubFont& SubFont : Composite->SubTypefaces)
	{
		bool bCovers = false;
		for (const FInt32Range& Range : SubFont.CharacterRanges)
		{
			const int32 Lower = Range.HasLowerBound() ? Range.GetLowerBoundValue() : 0;
			const int32 Upper = Range.HasUpperBound() ? Range.GetUpperBoundValue() : 0x10FFFF;
			if (Lower <= TestCodePoint && TestCodePoint <= Upper)
			{
				bCovers = true;
				break;
			}
		}
		if (bCovers)
		{
			for (const FTypefaceEntry& Entry : SubFont.Typeface.Fonts)
			{
				const UObject* FaceAsset = Entry.Font.GetFontFaceAsset();
				if (FaceAsset && (FaceAsset->GetName().Contains(TEXT("DroidSansFallback")) || FaceAsset->GetName().Contains(TEXT("CJK")) || FaceAsset->GetName().Contains(TEXT("Chinese"))))
				{
					return true;
				}
			}
		}
	}
	for (const FTypefaceEntry& Entry : Composite->FallbackTypeface.Typeface.Fonts)
	{
		const UObject* FaceAsset = Entry.Font.GetFontFaceAsset();
		if (FaceAsset && FaceAsset->GetName().Contains(TEXT("DroidSansFallback")))
		{
			return true;
		}
	}
	return false;
}
