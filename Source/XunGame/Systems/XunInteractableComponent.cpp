// 模块：XunInteractableComponent 实现，处理交互点数据、可用性与提示显示。
#include "Systems/XunInteractableComponent.h"
#include "Core/XunDataSubsystem.h"
#include "Engine/GameInstance.h"
#include "Engine/World.h"

UXunInteractableComponent::UXunInteractableComponent()
{
	PrimaryComponentTick.bCanEverTick = false;
}

void UXunInteractableComponent::BeginPlay()
{
	Super::BeginPlay();
	LoadInteractPointRow();
}

bool UXunInteractableComponent::LoadInteractPointRow()
{
	const UWorld* World = GetWorld();
	const UGameInstance* GameInstance = World ? World->GetGameInstance() : nullptr;
	const UXunDataSubsystem* DataSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunDataSubsystem>() : nullptr;
	if (!DataSubsystem || InteractPointId.IsNone())
	{
		return false;
	}
	FXunInteractPointRow Row;
	if (!DataSubsystem->FindInteractPointRow(InteractPointId, Row))
	{
		return false;
	}
	FInteractPromptText = Row.PromptText;
	InteractRadiusCm = Row.InteractRadiusCm;
	InteractKind = Row.InteractKind;
	bAllowPreBind = Row.bAllowPreBind;
	bAllowPostBind = Row.bAllowPostBind;
	ClueRuleRow = Row.ClueRuleRow;
	return true;
}

float UXunInteractableComponent::GetInteractRadiusCm() const
{
	return InteractRadiusCm;
}

bool UXunInteractableComponent::IsAvailableForState(EPrologueState State) const
{
	return State == EPrologueState::Bound ? bAllowPostBind : bAllowPreBind;
}

void UXunInteractableComponent::SetPromptVisible(bool bNewPromptVisible)
{
	bShowInteractPrompt = bNewPromptVisible;
}

void UXunInteractableComponent::NotifyInteracted(APawn* Interactor)
{
	OnInteracted.Broadcast(InteractPointId, Interactor);
}

FName UXunInteractableComponent::GetInteractPointId() const
{
	return InteractPointId;
}

EXunInteractKind UXunInteractableComponent::GetInteractKind() const
{
	return InteractKind;
}

FName UXunInteractableComponent::GetClueRuleRow() const
{
	return ClueRuleRow;
}

FName UXunInteractableComponent::GetLinkedMonsterRowName() const
{
	return LinkedMonsterRowName;
}
