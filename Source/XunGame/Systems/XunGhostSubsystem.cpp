// 模块：主祟行当与复苏子系统
#include "Systems/XunGhostSubsystem.h"
#include "Core/XunDataSubsystem.h"
#include "Engine/GameInstance.h"
#include "Engine/World.h"
#include "Systems/XunRuleSubsystem.h"
#include "TimerManager.h"

void UXunGhostSubsystem::Deinitialize()
{
	ClearWakenTimer();
	bWakenActive = false;
	Super::Deinitialize();
}

bool UXunGhostSubsystem::BindGhostRole(FName GhostRowName)
{
	const UGameInstance* GameInstance = GetGameInstance();
	const UXunDataSubsystem* DataSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunDataSubsystem>() : nullptr;
	if (!DataSubsystem)
	{
		return false;
	}
	FGhostRow GhostRow;
	if (!DataSubsystem->FindGhostRow(GhostRowName, GhostRow))
	{
		return false;
	}
	ClearWakenTimer();
	ActiveGhostRow = GhostRow;
	ActiveGhostRowName = GhostRowName;
	bHasActiveGhostRow = true;
	CompletedAffairMask = 0;
	AffairProgress = 0;
	RecoveryLevel = 0;
	bInRole = false;
	bWakenActive = false;
	bPressLineUsedThisEncounter = false;
	SyncRuleDelayHalving();
	return true;
}

void UXunGhostSubsystem::UnbindGhostRole()
{
	ResetAll();
}

FName UXunGhostSubsystem::GetActiveGhostRowName() const
{
	return ActiveGhostRowName;
}

bool UXunGhostSubsystem::HasActiveGhostRole() const
{
	return bHasActiveGhostRow;
}

FString UXunGhostSubsystem::GetRoleName() const
{
	return bHasActiveGhostRow ? ActiveGhostRow.RoleName : FString();
}

FString UXunGhostSubsystem::GetTabooText() const
{
	return bHasActiveGhostRow ? ActiveGhostRow.TabooText : FString();
}

FText UXunGhostSubsystem::GetPressLineText() const
{
	return bHasActiveGhostRow ? ActiveGhostRow.PressLineText : FText::GetEmpty();
}

bool UXunGhostSubsystem::CompleteAffair(int32 AffairIndex)
{
	if (!bHasActiveGhostRow || bWakenActive || AffairIndex < 0 || AffairIndex >= 3)
	{
		return false;
	}
	const int32 MaxProgress = ActiveGhostRow.MaxAffairProgress;
	if (MaxProgress <= 0)
	{
		return false;
	}
	const int32 AffairBit = 1 << AffairIndex;
	if ((CompletedAffairMask & AffairBit) != 0)
	{
		return false;
	}
	CompletedAffairMask |= AffairBit;
	AffairProgress = FMath::Min(AffairProgress + 1, MaxProgress);
	if (!bInRole && AffairProgress >= MaxProgress)
	{
		bInRole = true;
	}
	OnAffairProgressChanged.Broadcast(AffairProgress, bInRole);
	return true;
}

bool UXunGhostSubsystem::IsAffairCompleted(int32 AffairIndex) const
{
	return AffairIndex >= 0 && AffairIndex < 3 && (CompletedAffairMask & (1 << AffairIndex)) != 0;
}

int32 UXunGhostSubsystem::GetAffairProgress() const
{
	return AffairProgress;
}

int32 UXunGhostSubsystem::GetMaxAffairProgress() const
{
	return bHasActiveGhostRow ? ActiveGhostRow.MaxAffairProgress : 0;
}

bool UXunGhostSubsystem::IsInRole() const
{
	return bInRole;
}

bool UXunGhostSubsystem::InteractGhostRolePoint(FName PointId)
{
	FGhostRow Row;
	FName RowName;
	if (!FindGhostRowForPoint(PointId, RowName, Row))
	{
		return false;
	}
	bool bMatched = false;
	if (PointId == Row.TrueAnchorPointId)
	{
		RecordTrueAnchorPoint(PointId);
		bMatched = true;
	}
	if (bHasActiveGhostRow && RowName == ActiveGhostRowName)
	{
		int32 AffairIndex = INDEX_NONE;
		if (PointId == ActiveGhostRow.Affair1PointId)
		{
			AffairIndex = 0;
		}
		else if (PointId == ActiveGhostRow.Affair2PointId)
		{
			AffairIndex = 1;
		}
		else if (PointId == ActiveGhostRow.Affair3PointId)
		{
			AffairIndex = 2;
		}
		if (AffairIndex != INDEX_NONE)
		{
			CompleteAffair(AffairIndex);
			bMatched = true;
		}
	}
	return bMatched;
}

bool UXunGhostSubsystem::RecordTrueAnchorPoint(FName PointId)
{
	if (PointId.IsNone())
	{
		return false;
	}
	RecordedTrueAnchorPointId = PointId;
	return true;
}

FName UXunGhostSubsystem::GetRecordedTrueAnchorPointId() const
{
	return RecordedTrueAnchorPointId;
}

void UXunGhostSubsystem::ResetRecordedTrueAnchor()
{
	RecordedTrueAnchorPointId = NAME_None;
}

bool UXunGhostSubsystem::NotifyTabooPointTriggered(FName PointId)
{
	if (!bHasActiveGhostRow || bWakenActive || PointId.IsNone() || PointId != ActiveGhostRow.TabooPointId)
	{
		return false;
	}
	ApplyTabooViolation();
	return true;
}

bool UXunGhostSubsystem::FindGhostRowForPoint(FName PointId, FName& OutRowName, FGhostRow& OutRow) const
{
	if (PointId.IsNone())
	{
		return false;
	}
	const UGameInstance* GameInstance = GetGameInstance();
	const UXunDataSubsystem* DataSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunDataSubsystem>() : nullptr;
	const auto MatchesPoint = [](const FGhostRow& Row, FName Point)
	{
		return Point == Row.TrueAnchorPointId || Point == Row.Affair1PointId || Point == Row.Affair2PointId || Point == Row.Affair3PointId;
	};
	if (bHasActiveGhostRow && MatchesPoint(ActiveGhostRow, PointId))
	{
		OutRowName = ActiveGhostRowName;
		OutRow = ActiveGhostRow;
		return true;
	}
	if (!DataSubsystem)
	{
		return false;
	}
	for (const FName RowName : DataSubsystem->GetRowNames(UXunDataSubsystem::TableKeyGhosts))
	{
		FGhostRow CandidateRow;
		if (DataSubsystem->FindGhostRow(RowName, CandidateRow) && MatchesPoint(CandidateRow, PointId))
		{
			OutRowName = RowName;
			OutRow = CandidateRow;
			return true;
		}
	}
	return false;
}

int32 UXunGhostSubsystem::ApplyTabooViolation()
{
	if (!bHasActiveGhostRow || bWakenActive)
	{
		return RecoveryLevel;
	}
	const int32 PreviousProgress = AffairProgress;
	const bool bRecoveryIncreased = PreviousProgress > 0;
	AffairProgress = 0;
	CompletedAffairMask = 0;
	bInRole = false;
	OnAffairProgressChanged.Broadcast(AffairProgress, bInRole);
	OnTabooApplied.Broadcast(bRecoveryIncreased);
	if (bRecoveryIncreased)
	{
		AddRecovery(ActiveGhostRow.OutOfRoleRecoveryDelta, false);
	}
	return RecoveryLevel;
}

int32 UXunGhostSubsystem::AddRecovery(int32 Delta, bool bFromRelicOrPressLine)
{
	if (!bHasActiveGhostRow || Delta <= 0 || bWakenActive)
	{
		return RecoveryLevel;
	}
	const int32 MaxRecoveryValue = ActiveGhostRow.MaxRecovery;
	if (MaxRecoveryValue <= 0)
	{
		return RecoveryLevel;
	}
	int32 NewLevel = RecoveryLevel + Delta;
	if (bFromRelicOrPressLine && bInRole)
	{
		NewLevel = FMath::Min(NewLevel, ActiveGhostRow.InRoleRecoveryCap);
	}
	NewLevel = FMath::Clamp(NewLevel, 0, MaxRecoveryValue);
	if (NewLevel <= RecoveryLevel)
	{
		return RecoveryLevel;
	}
	RecoveryLevel = NewLevel;
	SyncRuleDelayHalving();
	OnRecoveryChanged.Broadcast(RecoveryLevel, MaxRecoveryValue);
	if (RecoveryLevel >= MaxRecoveryValue)
	{
		StartWaken();
	}
	return RecoveryLevel;
}

int32 UXunGhostSubsystem::ReduceRecovery(int32 Delta)
{
	if (!bHasActiveGhostRow || Delta <= 0 || bWakenActive)
	{
		return RecoveryLevel;
	}
	const int32 NewLevel = FMath::Clamp(RecoveryLevel - Delta, 0, ActiveGhostRow.MaxRecovery);
	if (NewLevel == RecoveryLevel)
	{
		return RecoveryLevel;
	}
	RecoveryLevel = NewLevel;
	SyncRuleDelayHalving();
	OnRecoveryChanged.Broadcast(RecoveryLevel, ActiveGhostRow.MaxRecovery);
	return RecoveryLevel;
}

int32 UXunGhostSubsystem::GetRecoveryLevel() const
{
	return RecoveryLevel;
}

int32 UXunGhostSubsystem::GetMaxRecovery() const
{
	return bHasActiveGhostRow ? ActiveGhostRow.MaxRecovery : 0;
}

int32 UXunGhostSubsystem::GetInRoleRecoveryCap() const
{
	return bHasActiveGhostRow ? ActiveGhostRow.InRoleRecoveryCap : 0;
}

bool UXunGhostSubsystem::IsWakenActive() const
{
	return bWakenActive;
}

float UXunGhostSubsystem::GetWakenDurationSeconds() const
{
	return bHasActiveGhostRow ? ActiveGhostRow.WakenDurationSeconds : 0.0f;
}

float UXunGhostSubsystem::GetWakenRemainingSeconds() const
{
	if (!bWakenActive)
	{
		return 0.0f;
	}
	const UWorld* World = GetGameWorld();
	if (!World || !WakenTimerHandle.IsValid())
	{
		return 0.0f;
	}
	return FMath::Max(0.0f, World->GetTimerManager().GetTimerRemaining(WakenTimerHandle));
}

int32 UXunGhostSubsystem::GetWakenDrunkennessDelta() const
{
	return bHasActiveGhostRow ? ActiveGhostRow.WakenDrunkennessDelta : 0;
}

bool UXunGhostSubsystem::CanUsePressLine() const
{
	return bHasActiveGhostRow && !bWakenActive && !bPressLineUsedThisEncounter && ActiveGhostRow.PressLineMaxPerEncounter > 0;
}

bool UXunGhostSubsystem::UsePressLine()
{
	if (!CanUsePressLine())
	{
		return false;
	}
	bPressLineUsedThisEncounter = true;
	OnPressLineUsed.Broadcast(ActiveGhostRow.PressLineControlSeconds);
	AddRecovery(ActiveGhostRow.PressLineRecoveryDelta, true);
	return true;
}

float UXunGhostSubsystem::GetPressLineControlSeconds() const
{
	return bHasActiveGhostRow ? ActiveGhostRow.PressLineControlSeconds : 0.0f;
}

void UXunGhostSubsystem::ResetPressLineForNewEncounter()
{
	bPressLineUsedThisEncounter = false;
}

bool UXunGhostSubsystem::HasUsedPressLineThisEncounter() const
{
	return bPressLineUsedThisEncounter;
}

void UXunGhostSubsystem::ResetAll()
{
	ClearWakenTimer();
	bHasActiveGhostRow = false;
	ActiveGhostRow = FGhostRow();
	ActiveGhostRowName = NAME_None;
	RecordedTrueAnchorPointId = NAME_None;
	CompletedAffairMask = 0;
	AffairProgress = 0;
	RecoveryLevel = 0;
	bInRole = false;
	bWakenActive = false;
	bPressLineUsedThisEncounter = false;
	if (UXunRuleSubsystem* RuleSubsystem = GetRuleSubsystem())
	{
		RuleSubsystem->SetRecoveryTwoDelayHalving(false);
	}
}

void UXunGhostSubsystem::StartWaken()
{
	bWakenActive = true;
	OnWakenStarted.Broadcast();
	UWorld* World = GetGameWorld();
	if (!World || ActiveGhostRow.WakenDurationSeconds <= 0.0f)
	{
		HandleWakenTimerFinished();
		return;
	}
	FTimerDelegate Delegate = FTimerDelegate::CreateUObject(this, &UXunGhostSubsystem::HandleWakenTimerFinished);
	World->GetTimerManager().SetTimer(WakenTimerHandle, Delegate, ActiveGhostRow.WakenDurationSeconds, false);
}

void UXunGhostSubsystem::HandleWakenTimerFinished()
{
	if (!bWakenActive)
	{
		return;
	}
	bWakenActive = false;
	WakenTimerHandle.Invalidate();
	RecoveryLevel = 0;
	AffairProgress = 0;
	CompletedAffairMask = 0;
	bInRole = false;
	const int32 MaxRecoveryValue = bHasActiveGhostRow ? ActiveGhostRow.MaxRecovery : 0;
	const int32 DrunkennessDelta = bHasActiveGhostRow ? ActiveGhostRow.WakenDrunkennessDelta : 0;
	SyncRuleDelayHalving();
	OnRecoveryChanged.Broadcast(RecoveryLevel, MaxRecoveryValue);
	OnAffairProgressChanged.Broadcast(AffairProgress, bInRole);
	OnWakenFinished.Broadcast(DrunkennessDelta);
}

void UXunGhostSubsystem::ClearWakenTimer()
{
	if (WakenTimerHandle.IsValid())
	{
		if (UWorld* World = GetGameWorld())
		{
			World->GetTimerManager().ClearTimer(WakenTimerHandle);
		}
	}
	WakenTimerHandle.Invalidate();
}

void UXunGhostSubsystem::SyncRuleDelayHalving()
{
	UXunRuleSubsystem* RuleSubsystem = GetRuleSubsystem();
	if (!RuleSubsystem)
	{
		return;
	}
	const bool bShouldHalve = bHasActiveGhostRow && RecoveryLevel >= ActiveGhostRow.HalveDelayRecoveryThreshold;
	RuleSubsystem->SetRecoveryTwoDelayHalving(bShouldHalve);
}

UWorld* UXunGhostSubsystem::GetGameWorld() const
{
	const UGameInstance* GameInstance = GetGameInstance();
	return GameInstance ? GameInstance->GetWorld() : nullptr;
}

UXunRuleSubsystem* UXunGhostSubsystem::GetRuleSubsystem() const
{
	UGameInstance* GameInstance = GetGameInstance();
	return GameInstance ? GameInstance->GetSubsystem<UXunRuleSubsystem>() : nullptr;
}
