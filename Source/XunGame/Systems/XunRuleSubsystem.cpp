#include "Systems/XunRuleSubsystem.h"
#include "Core/XunDataSubsystem.h"
#include "Engine/GameInstance.h"
#include "Engine/World.h"
#include "TimerManager.h"

void UXunRuleSubsystem::Deinitialize()
{
	if (UWorld* World = GetGameWorld())
	{
		FTimerManager& TimerManager = World->GetTimerManager();
		for (FTimerHandle& Handle : ActiveMarkTimers)
		{
			TimerManager.ClearTimer(Handle);
		}
	}
	ActiveMarkTimers.Reset();
	ActiveMarks.Reset();
	GhostDomainRowName = NAME_None;
	bRecoveryTwoHalvingActive = false;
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
	CollectedRuleRowNames.Reset();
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
	OnRetributionDue.Broadcast(RuleRowName);
}

UWorld* UXunRuleSubsystem::GetGameWorld() const
{
	const UGameInstance* GameInstance = GetGameInstance();
	return GameInstance ? GameInstance->GetWorld() : nullptr;
}
