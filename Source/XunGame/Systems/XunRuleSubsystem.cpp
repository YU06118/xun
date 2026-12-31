// 模块：规则暗记与判罚子系统
#include "Systems/XunRuleSubsystem.h"
#include "Core/XunDataSubsystem.h"
#include "Engine/GameInstance.h"
#include "Engine/World.h"
#include "Systems/XunWineSubsystem.h"
#include "TimerManager.h"

namespace
{
	constexpr float R1RetributionDrunkenness = 15.0f;
	constexpr float R1RetributionDamageMultiplier = 1.2f;
}

void UXunRuleSubsystem::Initialize(FSubsystemCollectionBase& Collection)
{
	Super::Initialize(Collection);
	OnRetributionDue.AddDynamic(this, &UXunRuleSubsystem::HandleRetributionDueLog);
	if (UWorld* World = GetGameWorld())
	{
		FTimerDelegate Delegate = FTimerDelegate::CreateUObject(this, &UXunRuleSubsystem::TickRuleTriggers, 0.1f);
		World->GetTimerManager().SetTimer(RuleTriggerTickHandle, Delegate, 0.1f, true);
	}
}

void UXunRuleSubsystem::Deinitialize()
{
	OnRetributionDue.RemoveDynamic(this, &UXunRuleSubsystem::HandleRetributionDueLog);
	if (UWorld* World = GetGameWorld())
	{
		FTimerManager& TimerManager = World->GetTimerManager();
		TimerManager.ClearTimer(RuleTriggerTickHandle);
		for (FTimerHandle& Handle : ActiveMarkTimers)
		{
			TimerManager.ClearTimer(Handle);
		}
	}
	ActiveMarkTimers.Reset();
	ActiveMarks.Reset();
	GhostDomainRowName = NAME_None;
	bRecoveryTwoHalvingActive = false;
	ClearR1Penalty();
	CollectedRuleRowNames.Reset();
	Super::Deinitialize();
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
	UWorld* World = GetGameWorld();
	if (!World)
	{
		return false;
	}
	FXunRetributionMark Mark;
	Mark.RuleRowName = RuleRowName;
	Mark.bHalved = bRecoveryTwoHalvingActive;
	Mark.DelaySeconds = bRecoveryTwoHalvingActive ? DelaySeconds * 0.5f : DelaySeconds;
	FTimerHandle Handle;
	FTimerDelegate Delegate = FTimerDelegate::CreateUObject(this, &UXunRuleSubsystem::HandleRetributionTimer, RuleRowName);
	World->GetTimerManager().SetTimer(Handle, Delegate, Mark.DelaySeconds, false);
	ActiveMarks.Add(Mark);
	ActiveMarkTimers.Add(Handle);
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
	if (!ActiveMarkTimers.IsValidIndex(MarkIndex))
	{
		return ActiveMarks[MarkIndex].DelaySeconds;
	}
	const UWorld* World = GetGameWorld();
	if (!World)
	{
		return -1.0f;
	}
	return World->GetTimerManager().GetTimerRemaining(ActiveMarkTimers[MarkIndex]);
}

int32 UXunRuleSubsystem::ClearAllMarksAtShrine()
{
	const int32 ClearedCount = ActiveMarks.Num();
	if (UWorld* World = GetGameWorld())
	{
		FTimerManager& TimerManager = World->GetTimerManager();
		for (FTimerHandle& Handle : ActiveMarkTimers)
		{
			TimerManager.ClearTimer(Handle);
		}
	}
	ActiveMarks.Reset();
	ActiveMarkTimers.Reset();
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
	UWorld* World = GetGameWorld();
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
		FTimerDelegate Delegate = FTimerDelegate::CreateUObject(this, &UXunRuleSubsystem::HandleRetributionTimer, Mark.RuleRowName);
		TimerManager.SetTimer(NewHandle, Delegate, FMath::Max(0.01f, Mark.DelaySeconds), false);
		if (ActiveMarkTimers.IsValidIndex(Index))
		{
			ActiveMarkTimers[Index] = NewHandle;
		}
		else
		{
			ActiveMarkTimers.Add(NewHandle);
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

void UXunRuleSubsystem::HandleRetributionTimer(FName RuleRowName)
{
	const int32 MarkIndex = ActiveMarks.IndexOfByPredicate([RuleRowName](const FXunRetributionMark& Mark)
	{
		return Mark.RuleRowName == RuleRowName;
	});
	if (MarkIndex == INDEX_NONE)
	{
		return;
	}
	ActiveMarks.RemoveAt(MarkIndex);
	if (ActiveMarkTimers.IsValidIndex(MarkIndex))
	{
		ActiveMarkTimers.RemoveAt(MarkIndex);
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
	UE_LOG(LogTemp, Log, TEXT("[XunRule] shelter entered"));
}

bool UXunRuleSubsystem::NotifyNameCalledAndAnsweredAtNight()
{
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
