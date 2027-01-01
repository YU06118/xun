// 模块：规则暗记与判罚子系统
#include "Systems/XunRuleSubsystem.h"
#include "Core/XunDataSubsystem.h"
#include "Engine/GameInstance.h"
#include "Engine/World.h"
#include "Systems/XunWineSubsystem.h"
#include "TimerManager.h"
#include "UObject/UObjectGlobals.h"

namespace
{
	constexpr float R1RetributionDrunkenness = 15.0f;
	constexpr float R1RetributionDamageMultiplier = 1.2f;
}

void UXunRuleSubsystem::Initialize(FSubsystemCollectionBase& Collection)
{
	Super::Initialize(Collection);
	OnRetributionDue.AddDynamic(this, &UXunRuleSubsystem::HandleRetributionDueLog);
	PreLoadMapHandle = FCoreUObjectDelegates::PreLoadMap.AddUObject(this, &UXunRuleSubsystem::HandlePreLoadMap);
	PostLoadMapHandle = FCoreUObjectDelegates::PostLoadMapWithWorld.AddUObject(this, &UXunRuleSubsystem::HandlePostLoadMapWithWorld);
	if (UWorld* World = GetGameWorld())
	{
		RebindWorldTimers(World);
	}
}

void UXunRuleSubsystem::Deinitialize()
{
	OnRetributionDue.RemoveDynamic(this, &UXunRuleSubsystem::HandleRetributionDueLog);
	if (PreLoadMapHandle.IsValid())
	{
		FCoreUObjectDelegates::PreLoadMap.Remove(PreLoadMapHandle);
		PreLoadMapHandle.Reset();
	}
	if (PostLoadMapHandle.IsValid())
	{
		FCoreUObjectDelegates::PostLoadMapWithWorld.Remove(PostLoadMapHandle);
		PostLoadMapHandle.Reset();
	}
	ClearBoundWorldTimers();
	PreLoadMarkRemainingSeconds.Reset();
	bPreLoadInProgress = false;
	ActiveMarks.Reset();
	GhostDomainRowName = NAME_None;
	bRecoveryTwoHalvingActive = false;
	bRuleNighttime = false;
	bPlayerInShelter = false;
	ResetTriggerStates();
	ClearR1Penalty();
	CollectedRuleRowNames.Reset();
	Super::Deinitialize();
}

void UXunRuleSubsystem::HandlePreLoadMap(const FString& MapName)
{
	UWorld* BoundWorld = TimerBindingWorld.Get();
	if (!BoundWorld || BoundWorld != GetGameWorld() || !BoundWorld->IsGameWorld())
	{
		return;
	}
	PreLoadMarkRemainingSeconds.Reset();
	PreLoadMarkRemainingSeconds.Reserve(ActiveMarks.Num());
	FTimerManager& TimerManager = BoundWorld->GetTimerManager();
	for (int32 Index = 0; Index < ActiveMarks.Num(); ++Index)
	{
		float Remaining = -1.0f;
		if (ActiveMarkTimers.IsValidIndex(Index) && ActiveMarkTimers[Index].IsValid())
		{
			Remaining = TimerManager.GetTimerRemaining(ActiveMarkTimers[Index]);
		}
		PreLoadMarkRemainingSeconds.Add(Remaining);
	}
	bPreLoadInProgress = true;
	ClearBoundWorldTimers();
}

void UXunRuleSubsystem::HandlePostLoadMapWithWorld(UWorld* LoadedWorld)
{
	if (!LoadedWorld)
	{
		RebindWorldTimers(GetGameWorld());
		return;
	}
	if (!LoadedWorld->IsGameWorld())
	{
		return;
	}
	const UGameInstance* OwnerGameInstance = GetGameInstance();
	if (LoadedWorld->GetGameInstance() != OwnerGameInstance && LoadedWorld != GetGameWorld())
	{
		return;
	}
	RebindWorldTimers(LoadedWorld);
}

void UXunRuleSubsystem::RebindWorldTimers(UWorld* NewWorld)
{
	TArray<float> RemainingByIndex;
	RemainingByIndex.Reserve(ActiveMarks.Num());
	FTimerManager* OldTimerManager = nullptr;
	if (UWorld* OldWorld = TimerBindingWorld.Get())
	{
		OldTimerManager = &OldWorld->GetTimerManager();
	}
	for (int32 Index = 0; Index < ActiveMarks.Num(); ++Index)
	{
		float Remaining = -1.0f;
		if (bPreLoadInProgress && PreLoadMarkRemainingSeconds.IsValidIndex(Index))
		{
			Remaining = PreLoadMarkRemainingSeconds[Index];
		}
		else if (OldTimerManager && ActiveMarkTimers.IsValidIndex(Index) && ActiveMarkTimers[Index].IsValid())
		{
			Remaining = OldTimerManager->GetTimerRemaining(ActiveMarkTimers[Index]);
		}
		RemainingByIndex.Add(Remaining >= 0.0f ? Remaining : FMath::Max(0.01f, ActiveMarks[Index].DelaySeconds));
	}
	ClearBoundWorldTimers();
	TArray<FTimerHandle> NewHandles;
	TArray<int32> NewSerials;
	NewHandles.Reserve(ActiveMarks.Num());
	NewSerials.Reserve(ActiveMarks.Num());
	FTimerManager* NewTimerManager = NewWorld ? &NewWorld->GetTimerManager() : nullptr;
	for (int32 Index = 0; Index < ActiveMarks.Num(); ++Index)
	{
		FTimerHandle NewHandle;
		const int32 Serial = ++NextMarkSerial;
		if (NewTimerManager)
		{
			FTimerDelegate Delegate = FTimerDelegate::CreateUObject(this, &UXunRuleSubsystem::HandleRetributionTimer, Serial);
			NewTimerManager->SetTimer(NewHandle, Delegate, FMath::Max(0.01f, RemainingByIndex[Index]), false);
		}
		NewHandles.Add(NewHandle);
		NewSerials.Add(Serial);
	}
	ActiveMarkTimers = MoveTemp(NewHandles);
	ActiveMarkSerials = MoveTemp(NewSerials);
	if (NewTimerManager)
	{
		FTimerDelegate TickDelegate = FTimerDelegate::CreateUObject(this, &UXunRuleSubsystem::TickRuleTriggers, 0.1f);
		NewTimerManager->SetTimer(RuleTriggerTickHandle, TickDelegate, 0.1f, true);
	}
	TimerBindingWorld = NewWorld;
	PreLoadMarkRemainingSeconds.Reset();
	bPreLoadInProgress = false;
}

void UXunRuleSubsystem::ClearBoundWorldTimers()
{
	if (UWorld* BoundWorld = TimerBindingWorld.Get())
	{
		FTimerManager& TimerManager = BoundWorld->GetTimerManager();
		if (RuleTriggerTickHandle.IsValid())
		{
			TimerManager.ClearTimer(RuleTriggerTickHandle);
		}
		for (FTimerHandle& Handle : ActiveMarkTimers)
		{
			if (Handle.IsValid())
			{
				TimerManager.ClearTimer(Handle);
			}
		}
	}
	RuleTriggerTickHandle.Invalidate();
	ActiveMarkTimers.Reset();
	ActiveMarkSerials.Reset();
}

UWorld* UXunRuleSubsystem::GetTimerWorld() const
{
	if (UWorld* BoundWorld = TimerBindingWorld.Get())
	{
		return BoundWorld;
	}
	return GetGameWorld();
}

void UXunRuleSubsystem::EnterGhostDomain(FName GhostRowName)
{
	GhostDomainRowName = GhostRowName;
}

void UXunRuleSubsystem::LeaveGhostDomain()
{
	GhostDomainRowName = NAME_None;
}

bool UXunRuleSubsystem::IsInGhostDomain() const
{
	return !GhostDomainRowName.IsNone();
}

FName UXunRuleSubsystem::GetGhostDomainRowName() const
{
	return GhostDomainRowName;
}

bool UXunRuleSubsystem::RegisterViolation(FName RuleRowName, float DelaySeconds)
{
	if (RuleRowName.IsNone() || DelaySeconds <= 0.0f)
	{
		return false;
	}
	UWorld* World = GetTimerWorld();
	if (!World)
	{
		return false;
	}
	FXunRetributionMark Mark;
	Mark.RuleRowName = RuleRowName;
	Mark.bHalved = bRecoveryTwoHalvingActive;
	Mark.DelaySeconds = bRecoveryTwoHalvingActive ? DelaySeconds * 0.5f : DelaySeconds;
	FTimerHandle Handle;
	const int32 Serial = ++NextMarkSerial;
	FTimerDelegate Delegate = FTimerDelegate::CreateUObject(this, &UXunRuleSubsystem::HandleRetributionTimer, Serial);
	World->GetTimerManager().SetTimer(Handle, Delegate, Mark.DelaySeconds, false);
	ActiveMarks.Add(Mark);
	ActiveMarkTimers.Add(Handle);
	ActiveMarkSerials.Add(Serial);
	UE_LOG(LogTemp, Warning, TEXT("[XunRule] violation registered row=%s remaining=%.3f"), *RuleRowName.ToString(), Mark.DelaySeconds);
	return true;
}

bool UXunRuleSubsystem::RegisterViolationByRuleRow(FName RuleRowName)
{
	const UGameInstance* GameInstance = GetGameInstance();
	const UXunDataSubsystem* DataSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunDataSubsystem>() : nullptr;
	if (!DataSubsystem)
	{
		return false;
	}
	FRuleRow RuleRow;
	if (!DataSubsystem->FindRuleRow(RuleRowName, RuleRow))
	{
		return false;
	}
	if (!RuleRow.bEnforceable || RuleRow.RetributionDelaySeconds <= 0.0f)
	{
		UE_LOG(LogTemp, Warning, TEXT("[XunRule] violation rejected row=%s reason=not_enforceable_or_delay value=%.3f"), *RuleRowName.ToString(), RuleRow.RetributionDelaySeconds);
		return false;
	}
	return RegisterViolation(RuleRowName, RuleRow.RetributionDelaySeconds);
}

int32 UXunRuleSubsystem::GetActiveMarkCount() const
{
	return ActiveMarks.Num();
}

bool UXunRuleSubsystem::HasActiveMark(FName RuleRowName) const
{
	return ActiveMarks.ContainsByPredicate([RuleRowName](const FXunRetributionMark& Mark)
	{
		return Mark.RuleRowName == RuleRowName;
	});
}

float UXunRuleSubsystem::GetRemainingDelaySeconds(FName RuleRowName) const
{
	const int32 MarkIndex = ActiveMarks.IndexOfByPredicate([RuleRowName](const FXunRetributionMark& Mark)
	{
		return Mark.RuleRowName == RuleRowName;
	});
	if (MarkIndex == INDEX_NONE)
	{
		return -1.0f;
	}
	if (ActiveMarkTimers.IsValidIndex(MarkIndex) && ActiveMarkTimers[MarkIndex].IsValid())
	{
		if (const UWorld* World = GetTimerWorld())
		{
			return World->GetTimerManager().GetTimerRemaining(ActiveMarkTimers[MarkIndex]);
		}
	}
	return -1.0f;
}

int32 UXunRuleSubsystem::ClearAllMarksAtShrine()
{
	const int32 ClearedCount = ActiveMarks.Num();
	if (UWorld* World = GetTimerWorld())
	{
		FTimerManager& TimerManager = World->GetTimerManager();
		for (FTimerHandle& Handle : ActiveMarkTimers)
		{
			if (Handle.IsValid())
			{
				TimerManager.ClearTimer(Handle);
			}
		}
	}
	ActiveMarks.Reset();
	ActiveMarkTimers.Reset();
	ActiveMarkSerials.Reset();
	PreLoadMarkRemainingSeconds.Reset();
	bPreLoadInProgress = false;
	return ClearedCount;
}

void UXunRuleSubsystem::SetRecoveryTwoDelayHalving(bool bActive)
{
	if (bRecoveryTwoHalvingActive == bActive)
	{
		return;
	}
	bRecoveryTwoHalvingActive = bActive;
	if (!bActive)
	{
		return;
	}
	UWorld* World = GetTimerWorld();
	if (!World)
	{
		return;
	}
	FTimerManager& TimerManager = World->GetTimerManager();
	for (int32 Index = 0; Index < ActiveMarks.Num(); ++Index)
	{
		FXunRetributionMark& Mark = ActiveMarks[Index];
		if (Mark.bHalved)
		{
			continue;
		}
		float RemainingSeconds = Mark.DelaySeconds;
		if (ActiveMarkTimers.IsValidIndex(Index))
		{
			const float TimerRemaining = TimerManager.GetTimerRemaining(ActiveMarkTimers[Index]);
			if (TimerRemaining >= 0.0f)
			{
				RemainingSeconds = TimerRemaining;
			}
			TimerManager.ClearTimer(ActiveMarkTimers[Index]);
		}
		Mark.bHalved = true;
		Mark.DelaySeconds = FMath::Max(0.0f, RemainingSeconds * 0.5f);
		FTimerHandle NewHandle;
		const int32 Serial = ++NextMarkSerial;
		FTimerDelegate Delegate = FTimerDelegate::CreateUObject(this, &UXunRuleSubsystem::HandleRetributionTimer, Serial);
		TimerManager.SetTimer(NewHandle, Delegate, FMath::Max(0.01f, Mark.DelaySeconds), false);
		if (ActiveMarkTimers.IsValidIndex(Index))
		{
			ActiveMarkTimers[Index] = NewHandle;
		}
		else
		{
			ActiveMarkTimers.Add(NewHandle);
		}
		if (ActiveMarkSerials.IsValidIndex(Index))
		{
			ActiveMarkSerials[Index] = Serial;
		}
		else
		{
			ActiveMarkSerials.Add(Serial);
		}
	}
}

bool UXunRuleSubsystem::IsRecoveryTwoDelayHalving() const
{
	return bRecoveryTwoHalvingActive;
}

bool UXunRuleSubsystem::CollectRule(FName RuleRowName)
{
	if (RuleRowName.IsNone() || CollectedRuleRowNames.Contains(RuleRowName))
	{
		return false;
	}
	CollectedRuleRowNames.Add(RuleRowName);
	OnRuleCollected.Broadcast(RuleRowName);
	return true;
}

bool UXunRuleSubsystem::HasRule(FName RuleRowName) const
{
	return CollectedRuleRowNames.Contains(RuleRowName);
}

int32 UXunRuleSubsystem::GetCollectedRuleCount() const
{
	return CollectedRuleRowNames.Num();
}

TArray<FName> UXunRuleSubsystem::GetCollectedRuleRowNames() const
{
	return CollectedRuleRowNames;
}

void UXunRuleSubsystem::ResetRuleTriggerStates()
{
	ResetTriggerStates();
}

void UXunRuleSubsystem::ResetAll()
{
	ClearAllMarksAtShrine();
	GhostDomainRowName = NAME_None;
	bRecoveryTwoHalvingActive = false;
	ClearR1Penalty();
	CollectedRuleRowNames.Reset();
	ResetTriggerStates();
}

void UXunRuleSubsystem::ClearR1Penalty()
{
	bR1PenaltyActive = false;
	UE_LOG(LogTemp, Log, TEXT("[XunRule] R1 penalty cleared"));
}

int32 UXunRuleSubsystem::DebugTriggerAllActiveMarksNow()
{
#if !UE_BUILD_SHIPPING
	const TArray<int32> Serials = ActiveMarkSerials;
	if (Serials.Num() <= 0)
	{
		return 0;
	}
	if (UWorld* TimerWorld = GetTimerWorld())
	{
		FTimerManager& TimerManager = TimerWorld->GetTimerManager();
		for (FTimerHandle& Handle : ActiveMarkTimers)
		{
			if (Handle.IsValid())
			{
				TimerManager.ClearTimer(Handle);
			}
		}
	}
	int32 TriggeredCount = 0;
	for (const int32 Serial : Serials)
	{
		const bool bHadMark = ActiveMarkSerials.Contains(Serial);
		HandleRetributionTimer(Serial);
		if (bHadMark)
		{
			TriggeredCount += 1;
		}
	}
	UE_LOG(LogTemp, Warning, TEXT("[XunRule] debug trigger all active marks now count=%d"), TriggeredCount);
	return TriggeredCount;
#else
	return 0;
#endif
}

bool UXunRuleSubsystem::IsR1PenaltyActive() const
{
	return bR1PenaltyActive;
}

float UXunRuleSubsystem::GetDamageTakenMultiplier() const
{
	return bR1PenaltyActive ? R1RetributionDamageMultiplier : 1.0f;
}

bool UXunRuleSubsystem::IsR1ScreenGreyActive() const
{
	return bR1PenaltyActive;
}

float UXunRuleSubsystem::GetScreenGreyFactor() const
{
	return bR1PenaltyActive ? 1.0f : 0.0f;
}

void UXunRuleSubsystem::HandleRetributionTimer(int32 MarkSerial)
{
	const int32 MarkIndex = ActiveMarkSerials.IndexOfByKey(MarkSerial);
	if (MarkIndex == INDEX_NONE || !ActiveMarks.IsValidIndex(MarkIndex))
	{
		return;
	}
	const FName RuleRowName = ActiveMarks[MarkIndex].RuleRowName;
	ActiveMarks.RemoveAt(MarkIndex);
	if (ActiveMarkTimers.IsValidIndex(MarkIndex))
	{
		ActiveMarkTimers.RemoveAt(MarkIndex);
	}
	if (ActiveMarkSerials.IsValidIndex(MarkIndex))
	{
		ActiveMarkSerials.RemoveAt(MarkIndex);
	}
	ApplyRetributionEffect(RuleRowName);
	OnRetributionDue.Broadcast(RuleRowName);
}

void UXunRuleSubsystem::ApplyRetributionEffect(FName RuleRowName)
{
	if (RuleRowName != FName(TEXT("R1-03")))
	{
		return;
	}
	bR1PenaltyActive = true;
	const UGameInstance* GameInstance = GetGameInstance();
	UXunWineSubsystem* WineSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunWineSubsystem>() : nullptr;
	if (WineSubsystem)
	{
		WineSubsystem->AddDrunkenness(R1RetributionDrunkenness);
	}
	UE_LOG(LogTemp, Warning, TEXT("[XunRule] retribution applied row=R1-03 drunk_delta=%.1f damage_mult=%.2f grey=%d wine=%d"), R1RetributionDrunkenness, R1RetributionDamageMultiplier, IsR1ScreenGreyActive() ? 1 : 0, WineSubsystem ? 1 : 0);
}

UWorld* UXunRuleSubsystem::GetGameWorld() const
{
	const UGameInstance* GameInstance = GetGameInstance();
	return GameInstance ? GameInstance->GetWorld() : nullptr;
}

bool UXunRuleSubsystem::TryRegisterRuleTrigger(FName RuleRowName)
{
	if (HasActiveMark(RuleRowName))
	{
		UE_LOG(LogTemp, Warning, TEXT("[XunRule] duplicate trigger ignored row=%s"), *RuleRowName.ToString());
		return false;
	}
	return RegisterViolationByRuleRow(RuleRowName);
}

float UXunRuleSubsystem::GetTriggerNumericValue(FName RuleRowName) const
{
	const UGameInstance* GameInstance = GetGameInstance();
	const UXunDataSubsystem* DataSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunDataSubsystem>() : nullptr;
	FRuleRow Row;
	if (!DataSubsystem || !DataSubsystem->FindRuleRow(RuleRowName, Row))
	{
		return 0.0f;
	}
	bool bNumberStarted = false;
	FString Number;
	for (const TCHAR Character : Row.TriggerDesc)
	{
		if (FChar::IsDigit(Character) || (Character == '.' && bNumberStarted))
		{
			Number.AppendChar(Character);
			bNumberStarted = true;
		}
		else if (bNumberStarted)
		{
			break;
		}
	}
	return Number.IsEmpty() ? 0.0f : FCString::Atof(*Number);
}

void UXunRuleSubsystem::ResetTriggerStates()
{
	VillagerFollowDistanceCm = 0.0f;
	bVillagerFollowTriggered = false;
	bSecondMoonActive = false;
	SecondMoonElapsed = 0.0f;
	SecondMoonGraceSeconds = 0.0f;
}

bool UXunRuleSubsystem::NotifyVillagerFollowMovement(float DistanceDeltaCm, bool bDaytime)
{
	if (!bDaytime)
	{
		VillagerFollowDistanceCm = 0.0f;
		bVillagerFollowTriggered = false;
		return false;
	}
	if (bVillagerFollowTriggered)
	{
		return false;
	}
	VillagerFollowDistanceCm += FMath::Max(0.0f, DistanceDeltaCm);
	const float ThresholdCm = GetTriggerNumericValue(FName(TEXT("R1-01"))) * 100.0f;
	if (ThresholdCm <= 0.0f || VillagerFollowDistanceCm <= ThresholdCm)
	{
		return false;
	}
	bVillagerFollowTriggered = true;
	UE_LOG(LogTemp, Warning, TEXT("[XunRule] trigger row=R1-01 follow_distance=%.3f threshold=%.3f"), VillagerFollowDistanceCm, ThresholdCm);
	return TryRegisterRuleTrigger(FName(TEXT("R1-01")));
}

void UXunRuleSubsystem::NotifyVillagerFollowStopped()
{
	VillagerFollowDistanceCm = 0.0f;
	bVillagerFollowTriggered = false;
}

bool UXunRuleSubsystem::NotifyPuppetDialogueCompleted(bool bNighttime)
{
	if (!bNighttime)
	{
		return false;
	}
	UE_LOG(LogTemp, Warning, TEXT("[XunRule] trigger row=R1-01 puppet_dialogue"));
	return TryRegisterRuleTrigger(FName(TEXT("R1-01")));
}

bool UXunRuleSubsystem::NotifyPlayerLeftShelterAtNight(int32 StepCount)
{
	if (!bRuleNighttime)
	{
		return false;
	}
	const int32 ThresholdSteps = FMath::RoundToInt(GetTriggerNumericValue(FName(TEXT("R1-02"))));
	if (ThresholdSteps <= 0 || StepCount < ThresholdSteps)
	{
		return false;
	}
	UE_LOG(LogTemp, Warning, TEXT("[XunRule] trigger row=R1-02 shelter_steps=%d threshold=%d"), StepCount, ThresholdSteps);
	return TryRegisterRuleTrigger(FName(TEXT("R1-02")));
}

void UXunRuleSubsystem::NotifyPlayerEnteredShelter()
{
	bPlayerInShelter = true;
	UE_LOG(LogTemp, Log, TEXT("[XunRule] shelter entered"));
}

void UXunRuleSubsystem::SetPlayerInShelter(bool bInShelter)
{
	bPlayerInShelter = bInShelter;
}

bool UXunRuleSubsystem::IsPlayerInShelter() const
{
	return bPlayerInShelter;
}

void UXunRuleSubsystem::SetNighttime(bool bNight)
{
	if (bRuleNighttime == bNight)
	{
		return;
	}
	bRuleNighttime = bNight;
	if (!bRuleNighttime)
	{
		NotifyVillagerFollowStopped();
		NotifyPlayerEnteredShelter();
	}
}

bool UXunRuleSubsystem::IsNighttime() const
{
	return bRuleNighttime;
}

bool UXunRuleSubsystem::NotifyNameCalledAndAnsweredAtNight()
{
	if (!bRuleNighttime)
	{
		return false;
	}
	UE_LOG(LogTemp, Warning, TEXT("[XunRule] trigger row=R1-02 name_answered"));
	return TryRegisterRuleTrigger(FName(TEXT("R1-02")));
}

bool UXunRuleSubsystem::NotifyVillageConsumableUsed(EXunVillageConsumableType ConsumableType)
{
	if (ConsumableType == EXunVillageConsumableType::OwnWine)
	{
		UE_LOG(LogTemp, Log, TEXT("[XunRule] own wine ignored row=R1-03"));
		return false;
	}
	UE_LOG(LogTemp, Warning, TEXT("[XunRule] trigger row=R1-03 consumable=%d"), static_cast<int32>(ConsumableType));
	return TryRegisterRuleTrigger(FName(TEXT("R1-03")));
}

bool UXunRuleSubsystem::NotifySecondMoonRaised()
{
	if (bSecondMoonActive)
	{
		return false;
	}
	SecondMoonGraceSeconds = GetTriggerNumericValue(FName(TEXT("R1-04")));
	if (SecondMoonGraceSeconds <= 0.0f)
	{
		return false;
	}
	bSecondMoonActive = true;
	SecondMoonElapsed = 0.0f;
	UE_LOG(LogTemp, Warning, TEXT("[XunRule] second moon raised grace=%.3f"), SecondMoonGraceSeconds);
	return true;
}

bool UXunRuleSubsystem::NotifyPlayerReachedHighGround()
{
	if (!bSecondMoonActive)
	{
		return false;
	}
	bSecondMoonActive = false;
	UE_LOG(LogTemp, Warning, TEXT("[XunRule] second moon countered by high ground"));
	return true;
}

float UXunRuleSubsystem::GetSecondMoonRemainingSeconds() const
{
	return bSecondMoonActive ? FMath::Max(0.0f, SecondMoonGraceSeconds - SecondMoonElapsed) : -1.0f;
}

float UXunRuleSubsystem::GetVillagerFollowDistanceCm() const
{
	return VillagerFollowDistanceCm;
}

void UXunRuleSubsystem::TickRuleTriggers(float DeltaSeconds)
{
	if (!bSecondMoonActive)
	{
		return;
	}
	SecondMoonElapsed += DeltaSeconds;
	if (SecondMoonElapsed < SecondMoonGraceSeconds)
	{
		return;
	}
	bSecondMoonActive = false;
	UE_LOG(LogTemp, Warning, TEXT("[XunRule] trigger row=R1-04 no_high_ground elapsed=%.3f"), SecondMoonElapsed);
	TryRegisterRuleTrigger(FName(TEXT("R1-04")));
}

bool UXunRuleSubsystem::NotifyG1HFound()
{
	UE_LOG(LogTemp, Warning, TEXT("[XunRule] hidden rule found row=G1-H enforceable=false"));
	return CollectRule(FName(TEXT("G1-H")));
}

void UXunRuleSubsystem::HandleRetributionDueLog(FName RuleRowName)
{
	const UGameInstance* GameInstance = GetGameInstance();
	const UXunDataSubsystem* DataSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunDataSubsystem>() : nullptr;
	FRuleRow Row;
	if (DataSubsystem && DataSubsystem->FindRuleRow(RuleRowName, Row))
	{
		UE_LOG(LogTemp, Warning, TEXT("[XunRule] retribution received row=%s effect=%s counterplay=%s"), *RuleRowName.ToString(), *Row.RetributionDesc, *Row.CounterplayDesc);
		return;
	}
	UE_LOG(LogTemp, Warning, TEXT("[XunRule] retribution received row=%s"), *RuleRowName.ToString());
}
