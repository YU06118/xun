// 模块：XunPrologueSubsystem 实现，处理序章绑定、线索与状态推进。
#include "Systems/XunPrologueSubsystem.h"
#include "Core/XunDataSubsystem.h"
#include "Core/XunGameInstanceSubsystem.h"
#include "Core/XunSaveSubsystem.h"
#include "Engine/GameInstance.h"
#include "Systems/XunGhostSubsystem.h"
#include "Systems/XunRuleSubsystem.h"

EPrologueState UXunPrologueSubsystem::GetPrologueState() const
{
	if (PrologueState == EPrologueState::Unbound)
	{
		const UXunGameInstanceSubsystem* StateSubsystem = GetStateSubsystem();
		if (StateSubsystem && StateSubsystem->IsPrologueBound())
		{
			return EPrologueState::Bound;
		}
	}
	return PrologueState;
}

void UXunPrologueSubsystem::SyncWithGameInstanceState()
{
	const UXunGameInstanceSubsystem* StateSubsystem = GetStateSubsystem();
	if (!StateSubsystem)
	{
		return;
	}
	if (StateSubsystem->IsPrologueBound())
	{
		SetPrologueStateInternal(EPrologueState::Bound);
	}
}

bool UXunPrologueSubsystem::BeginBindSequence()
{
	if (GetPrologueState() != EPrologueState::Unbound)
	{
		return false;
	}
	SetPrologueStateInternal(EPrologueState::SelectingCharacter);
	return true;
}

bool UXunPrologueSubsystem::ConfirmCharacterSelection(const FXunCharacterSelectionData& Selection)
{
	if (PrologueState != EPrologueState::SelectingCharacter)
	{
		return false;
	}
	UXunGameInstanceSubsystem* StateSubsystem = GetStateSubsystem();
	if (!StateSubsystem)
	{
		return false;
	}
	if (!StateSubsystem->BindPrologueWithSelection(Selection))
	{
		return false;
	}
	PrologueState = EPrologueState::Bound;
	if (UXunRuleSubsystem* RuleSubsystem = GetRuleSubsystem())
	{
		for (const FName& ClueRowName : PendingClueRows)
		{
			RuleSubsystem->CollectRule(ClueRowName);
		}
	}
	PendingClueRows.Reset();
	OnPrologueStateChanged.Broadcast(PrologueState);
	return true;
}

void UXunPrologueSubsystem::CancelCharacterSelection()
{
	if (PrologueState != EPrologueState::SelectingCharacter)
	{
		return;
	}
	SetPrologueStateInternal(EPrologueState::Unbound);
}

void UXunPrologueSubsystem::ReadRuleClue(FName RuleRowName)
{
	if (RuleRowName.IsNone())
	{
		return;
	}
	if (GetPrologueState() == EPrologueState::Bound)
	{
		if (UXunRuleSubsystem* RuleSubsystem = GetRuleSubsystem())
		{
			RuleSubsystem->CollectRule(RuleRowName);
		}
		return;
	}
	if (!PendingClueRows.Contains(RuleRowName))
	{
		PendingClueRows.Add(RuleRowName);
	}
}

void UXunPrologueSubsystem::NotifyShrineEntered()
{
	if (GetPrologueState() == EPrologueState::Bound)
	{
		return;
	}
	if (UXunGameInstanceSubsystem* StateSubsystem = GetStateSubsystem())
	{
		StateSubsystem->SetShrineVisitedPreBind(true);
	}
}

bool UXunPrologueSubsystem::TryOpenFieldDummyGate(FName MonsterRowName)
{
	if (bFieldDummyGateOpen || MonsterRowName.IsNone() || GetPrologueState() != EPrologueState::Bound)
	{
		return false;
	}
	const UXunDataSubsystem* DataSubsystem = GetDataSubsystem();
	if (!DataSubsystem)
	{
		return false;
	}
	FMonsterRow MonsterRow;
	if (!DataSubsystem->FindMonsterRow(MonsterRowName, MonsterRow))
	{
		return false;
	}
	if (!MonsterRow.bFInteractInvincibleGate)
	{
		return false;
	}
	bFieldDummyGateOpen = true;
	FieldDummyGateMonsterRow = MonsterRowName;
	OnFieldDummyGateOpened.Broadcast(MonsterRowName);
	return true;
}

void UXunPrologueSubsystem::ResetPrologueFlow()
{
	const EPrologueState PreviousState = GetPrologueState();
	PrologueState = EPrologueState::Unbound;
	PendingClueRows.Reset();
	bFieldDummyGateOpen = false;
	FieldDummyGateMonsterRow = NAME_None;
	if (UXunGameInstanceSubsystem* StateSubsystem = GetStateSubsystem())
	{
		StateSubsystem->ResetToNewGame();
	}
	if (UXunRuleSubsystem* RuleSubsystem = GetRuleSubsystem())
	{
		RuleSubsystem->ResetAll();
	}
	if (UXunGhostSubsystem* GhostSubsystem = GetGhostSubsystem())
	{
		GhostSubsystem->ResetAll();
	}
	if (UXunSaveSubsystem* SaveSubsystem = GetSaveSubsystem())
	{
		SaveSubsystem->DeleteAutoSlot();
	}
	if (PreviousState != EPrologueState::Unbound)
	{
		OnPrologueStateChanged.Broadcast(PrologueState);
	}
}

bool UXunPrologueSubsystem::IsFieldDummyGateOpen() const
{
	return bFieldDummyGateOpen;
}

FName UXunPrologueSubsystem::GetFieldDummyGateMonsterRow() const
{
	return FieldDummyGateMonsterRow;
}

TArray<FName> UXunPrologueSubsystem::GetPendingClueRows() const
{
	return PendingClueRows;
}

void UXunPrologueSubsystem::SetPrologueStateInternal(EPrologueState NewState)
{
	if (PrologueState == NewState)
	{
		return;
	}
	PrologueState = NewState;
	OnPrologueStateChanged.Broadcast(PrologueState);
}

UXunDataSubsystem* UXunPrologueSubsystem::GetDataSubsystem() const
{
	UGameInstance* GameInstance = GetGameInstance();
	return GameInstance ? GameInstance->GetSubsystem<UXunDataSubsystem>() : nullptr;
}

UXunGameInstanceSubsystem* UXunPrologueSubsystem::GetStateSubsystem() const
{
	UGameInstance* GameInstance = GetGameInstance();
	return GameInstance ? GameInstance->GetSubsystem<UXunGameInstanceSubsystem>() : nullptr;
}

UXunRuleSubsystem* UXunPrologueSubsystem::GetRuleSubsystem() const
{
	UGameInstance* GameInstance = GetGameInstance();
	return GameInstance ? GameInstance->GetSubsystem<UXunRuleSubsystem>() : nullptr;
}

UXunGhostSubsystem* UXunPrologueSubsystem::GetGhostSubsystem() const
{
	UGameInstance* GameInstance = GetGameInstance();
	return GameInstance ? GameInstance->GetSubsystem<UXunGhostSubsystem>() : nullptr;
}

UXunSaveSubsystem* UXunPrologueSubsystem::GetSaveSubsystem() const
{
	UGameInstance* GameInstance = GetGameInstance();
	return GameInstance ? GameInstance->GetSubsystem<UXunSaveSubsystem>() : nullptr;
}
