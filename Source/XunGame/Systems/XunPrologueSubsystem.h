// 模块：XunPrologueSubsystem，驱动序章状态流转、规则线索与角色绑定。
#pragma once

#include "CoreMinimal.h"
#include "Subsystems/GameInstanceSubsystem.h"
#include "Core/XunTypes.h"
#include "XunPrologueSubsystem.generated.h"

class UXunDataSubsystem;
class UXunGameInstanceSubsystem;
class UXunGhostSubsystem;
class UXunRuleSubsystem;
class UXunSaveSubsystem;

DECLARE_DYNAMIC_MULTICAST_DELEGATE_OneParam(FXunPrologueStateChangedSignature, EPrologueState, NewState);
DECLARE_DYNAMIC_MULTICAST_DELEGATE_OneParam(FXunFieldDummyGateOpenedSignature, FName, MonsterRowName);

UCLASS()
class XUNGAME_API UXunPrologueSubsystem : public UGameInstanceSubsystem
{
	GENERATED_BODY()

public:
	UFUNCTION(BlueprintPure, Category = "Xun|Prologue")
	EPrologueState GetPrologueState() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Prologue")
	void SyncWithGameInstanceState();

	UFUNCTION(BlueprintCallable, Category = "Xun|Prologue")
	bool BeginBindSequence();

	UFUNCTION(BlueprintCallable, Category = "Xun|Prologue")
	bool ConfirmCharacterSelection(const FXunCharacterSelectionData& Selection);

	UFUNCTION(BlueprintCallable, Category = "Xun|Prologue")
	void CancelCharacterSelection();

	UFUNCTION(BlueprintCallable, Category = "Xun|Prologue")
	void ReadRuleClue(FName RuleRowName);

	UFUNCTION(BlueprintCallable, Category = "Xun|Prologue")
	void NotifyShrineEntered();

	UFUNCTION(BlueprintCallable, Category = "Xun|Prologue")
	bool TryOpenFieldDummyGate(FName MonsterRowName);

	UFUNCTION(BlueprintCallable, Category = "Xun|Prologue")
	void ResetPrologueFlow();

	UFUNCTION(BlueprintPure, Category = "Xun|Prologue")
	bool IsFieldDummyGateOpen() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Prologue")
	FName GetFieldDummyGateMonsterRow() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Prologue")
	TArray<FName> GetPendingClueRows() const;

	UPROPERTY(BlueprintAssignable, Category = "Xun|Prologue")
	FXunPrologueStateChangedSignature OnPrologueStateChanged;

	UPROPERTY(BlueprintAssignable, Category = "Xun|Prologue")
	FXunFieldDummyGateOpenedSignature OnFieldDummyGateOpened;

private:
	void SetPrologueStateInternal(EPrologueState NewState);
	UXunDataSubsystem* GetDataSubsystem() const;
	UXunGameInstanceSubsystem* GetStateSubsystem() const;
	UXunRuleSubsystem* GetRuleSubsystem() const;
	UXunGhostSubsystem* GetGhostSubsystem() const;
	UXunSaveSubsystem* GetSaveSubsystem() const;

	UPROPERTY(Transient)
	EPrologueState PrologueState = EPrologueState::Unbound;

	UPROPERTY(Transient)
	TArray<FName> PendingClueRows;

	UPROPERTY(Transient)
	bool bFieldDummyGateOpen = false;

	UPROPERTY(Transient)
	FName FieldDummyGateMonsterRow;
};
