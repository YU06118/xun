// 模块：主祟行当与复苏子系统
#pragma once

#include "CoreMinimal.h"
#include "Subsystems/GameInstanceSubsystem.h"
#include "Core/XunTypes.h"
#include "XunGhostSubsystem.generated.h"

class UXunRuleSubsystem;

DECLARE_DYNAMIC_MULTICAST_DELEGATE_TwoParams(FXunAffairProgressChangedSignature, int32, NewProgress, bool, bInRole);
DECLARE_DYNAMIC_MULTICAST_DELEGATE_TwoParams(FXunRecoveryChangedSignature, int32, NewRecovery, int32, MaxRecovery);
DECLARE_DYNAMIC_MULTICAST_DELEGATE(FXunWakenStartedSignature);
DECLARE_DYNAMIC_MULTICAST_DELEGATE_OneParam(FXunWakenFinishedSignature, int32, DrunkennessDelta);
DECLARE_DYNAMIC_MULTICAST_DELEGATE_OneParam(FXunPressLineUsedSignature, float, ControlSeconds);
DECLARE_DYNAMIC_MULTICAST_DELEGATE_OneParam(FXunTabooAppliedSignature, bool, bRecoveryIncreased);

UCLASS()
class XUNGAME_API UXunGhostSubsystem : public UGameInstanceSubsystem
{
	GENERATED_BODY()

public:
	virtual void Deinitialize() override;

	UFUNCTION(BlueprintCallable, Category = "Xun|Ghost")
	bool BindGhostRole(FName GhostRowName);

	UFUNCTION(BlueprintCallable, Category = "Xun|Ghost")
	void UnbindGhostRole();

	UFUNCTION(BlueprintPure, Category = "Xun|Ghost")
	FName GetActiveGhostRowName() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Ghost")
	bool HasActiveGhostRole() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Ghost")
	FString GetRoleName() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Ghost")
	FString GetTabooText() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Ghost")
	FText GetPressLineText() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Ghost")
	bool CompleteAffair(int32 AffairIndex);

	UFUNCTION(BlueprintPure, Category = "Xun|Ghost")
	bool IsAffairCompleted(int32 AffairIndex) const;

	UFUNCTION(BlueprintPure, Category = "Xun|Ghost")
	int32 GetAffairProgress() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Ghost")
	int32 GetMaxAffairProgress() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Ghost")
	bool IsInRole() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Ghost")
	bool InteractGhostRolePoint(FName PointId);

	UFUNCTION(BlueprintCallable, Category = "Xun|Ghost")
	bool RecordTrueAnchorPoint(FName PointId);

	UFUNCTION(BlueprintPure, Category = "Xun|Ghost")
	FName GetRecordedTrueAnchorPointId() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Ghost")
	void ResetRecordedTrueAnchor();

	UFUNCTION(BlueprintCallable, Category = "Xun|Ghost")
	bool NotifyTabooPointTriggered(FName PointId);

	UFUNCTION(BlueprintCallable, Category = "Xun|Ghost")
	int32 ApplyTabooViolation();

	UFUNCTION(BlueprintCallable, Category = "Xun|Ghost")
	int32 AddRecovery(int32 Delta, bool bFromRelicOrPressLine);

	UFUNCTION(BlueprintCallable, Category = "Xun|Ghost")
	int32 ReduceRecovery(int32 Delta);

	UFUNCTION(BlueprintPure, Category = "Xun|Ghost")
	int32 GetRecoveryLevel() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Ghost")
	int32 GetMaxRecovery() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Ghost")
	int32 GetInRoleRecoveryCap() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Ghost")
	bool IsWakenActive() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Ghost")
	float GetWakenDurationSeconds() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Ghost")
	float GetWakenRemainingSeconds() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Ghost")
	int32 GetWakenDrunkennessDelta() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Ghost")
	bool CanUsePressLine() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Ghost")
	bool UsePressLine();

	UFUNCTION(BlueprintPure, Category = "Xun|Ghost")
	float GetPressLineControlSeconds() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Ghost")
	void ResetPressLineForNewEncounter();

	UFUNCTION(BlueprintPure, Category = "Xun|Ghost")
	bool HasUsedPressLineThisEncounter() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Ghost")
	void ResetAll();

	UPROPERTY(BlueprintAssignable, Category = "Xun|Ghost")
	FXunAffairProgressChangedSignature OnAffairProgressChanged;

	UPROPERTY(BlueprintAssignable, Category = "Xun|Ghost")
	FXunRecoveryChangedSignature OnRecoveryChanged;

	UPROPERTY(BlueprintAssignable, Category = "Xun|Ghost")
	FXunWakenStartedSignature OnWakenStarted;

	UPROPERTY(BlueprintAssignable, Category = "Xun|Ghost")
	FXunWakenFinishedSignature OnWakenFinished;

	UPROPERTY(BlueprintAssignable, Category = "Xun|Ghost")
	FXunPressLineUsedSignature OnPressLineUsed;

	UPROPERTY(BlueprintAssignable, Category = "Xun|Ghost")
	FXunTabooAppliedSignature OnTabooApplied;

private:
	void StartWaken();
	void HandleWakenTimerFinished();
	void ClearWakenTimer();
	void SyncRuleDelayHalving();
	bool FindGhostRowForPoint(FName PointId, FName& OutRowName, FGhostRow& OutRow) const;
	UWorld* GetGameWorld() const;
	UXunRuleSubsystem* GetRuleSubsystem() const;

	UPROPERTY(Transient)
	bool bHasActiveGhostRow = false;

	UPROPERTY(Transient)
	FGhostRow ActiveGhostRow;

	UPROPERTY(Transient)
	FName ActiveGhostRowName;

	UPROPERTY(Transient)
	int32 CompletedAffairMask = 0;

	UPROPERTY(Transient)
	int32 AffairProgress = 0;

	UPROPERTY(Transient)
	int32 RecoveryLevel = 0;

	UPROPERTY(Transient)
	bool bInRole = false;

	UPROPERTY(Transient)
	bool bWakenActive = false;

	UPROPERTY(Transient)
	bool bPressLineUsedThisEncounter = false;

	UPROPERTY(Transient)
	FName RecordedTrueAnchorPointId;

	FTimerHandle WakenTimerHandle;
};
