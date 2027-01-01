// 模块：规则暗记与判罚子系统
#pragma once

#include "CoreMinimal.h"
#include "Subsystems/GameInstanceSubsystem.h"
#include "Core/XunTypes.h"
#include "XunRuleSubsystem.generated.h"

DECLARE_DYNAMIC_MULTICAST_DELEGATE_OneParam(FXunRetributionDueSignature, FName, RuleRowName);
DECLARE_DYNAMIC_MULTICAST_DELEGATE_OneParam(FXunRuleCollectedSignature, FName, RuleRowName);

UENUM(BlueprintType)
enum class EXunVillageConsumableType : uint8
{
	LeesPoolWater,
	Offering,
	VillagerFood,
	OwnWine
};

USTRUCT(BlueprintType)
struct FXunRetributionMark
{
	GENERATED_BODY()

	UPROPERTY(BlueprintReadOnly, Category = "Xun|Rule")
	FName RuleRowName;

	UPROPERTY(BlueprintReadOnly, Category = "Xun|Rule")
	float DelaySeconds = 0.0f;

	UPROPERTY(BlueprintReadOnly, Category = "Xun|Rule")
	bool bHalved = false;
};

UCLASS()
class XUNGAME_API UXunRuleSubsystem : public UGameInstanceSubsystem
{
	GENERATED_BODY()

public:
	virtual void Initialize(FSubsystemCollectionBase& Collection) override;
	virtual void Deinitialize() override;

	UFUNCTION(BlueprintCallable, Category = "Xun|Rule")
	void EnterGhostDomain(FName GhostRowName);

	UFUNCTION(BlueprintCallable, Category = "Xun|Rule")
	void LeaveGhostDomain();

	UFUNCTION(BlueprintPure, Category = "Xun|Rule")
	bool IsInGhostDomain() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Rule")
	FName GetGhostDomainRowName() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Rule")
	bool RegisterViolation(FName RuleRowName, float DelaySeconds);

	UFUNCTION(BlueprintCallable, Category = "Xun|Rule")
	bool RegisterViolationByRuleRow(FName RuleRowName);

	UFUNCTION(BlueprintPure, Category = "Xun|Rule")
	int32 GetActiveMarkCount() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Rule")
	bool HasActiveMark(FName RuleRowName) const;

	UFUNCTION(BlueprintPure, Category = "Xun|Rule")
	float GetRemainingDelaySeconds(FName RuleRowName) const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Rule")
	int32 ClearAllMarksAtShrine();

	UFUNCTION(BlueprintCallable, Category = "Xun|Rule")
	void SetRecoveryTwoDelayHalving(bool bActive);

	UFUNCTION(BlueprintPure, Category = "Xun|Rule")
	bool IsRecoveryTwoDelayHalving() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Rule")
	bool CollectRule(FName RuleRowName);

	UFUNCTION(BlueprintPure, Category = "Xun|Rule")
	bool HasRule(FName RuleRowName) const;

	UFUNCTION(BlueprintPure, Category = "Xun|Rule")
	int32 GetCollectedRuleCount() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Rule")
	TArray<FName> GetCollectedRuleRowNames() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Rule")
	void ResetAll();

	UFUNCTION(BlueprintCallable, Category = "Xun|Rule|Trigger")
	void ResetRuleTriggerStates();

	UFUNCTION(BlueprintCallable, Category = "Xun|Rule")
	void ClearR1Penalty();

	UFUNCTION(BlueprintCallable, Category = "Xun|Rule|Debug")
	int32 DebugTriggerAllActiveMarksNow();

	UFUNCTION(BlueprintPure, Category = "Xun|Rule")
	bool IsR1PenaltyActive() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Rule")
	float GetDamageTakenMultiplier() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Rule")
	bool IsR1ScreenGreyActive() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Rule")
	float GetScreenGreyFactor() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Rule|Trigger")
	bool NotifyVillagerFollowMovement(float DistanceDeltaCm, bool bDaytime);

	UFUNCTION(BlueprintCallable, Category = "Xun|Rule|Trigger")
	void NotifyVillagerFollowStopped();

	UFUNCTION(BlueprintCallable, Category = "Xun|Rule|Trigger")
	bool NotifyPuppetDialogueCompleted(bool bNighttime);

	UFUNCTION(BlueprintCallable, Category = "Xun|Rule|Trigger")
	bool NotifyPlayerLeftShelterAtNight(int32 StepCount);

	UFUNCTION(BlueprintCallable, Category = "Xun|Rule|Trigger")
	void NotifyPlayerEnteredShelter();

	UFUNCTION(BlueprintCallable, Category = "Xun|Rule|Trigger")
	void SetPlayerInShelter(bool bInShelter);

	UFUNCTION(BlueprintPure, Category = "Xun|Rule|Trigger")
	bool IsPlayerInShelter() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Rule|Trigger")
	void SetNighttime(bool bNight);

	UFUNCTION(BlueprintPure, Category = "Xun|Rule|Trigger")
	bool IsNighttime() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Rule|Trigger")
	bool NotifyNameCalledAndAnsweredAtNight();

	UFUNCTION(BlueprintCallable, Category = "Xun|Rule|Trigger")
	bool NotifyVillageConsumableUsed(EXunVillageConsumableType ConsumableType);

	UFUNCTION(BlueprintCallable, Category = "Xun|Rule|Trigger")
	bool NotifySecondMoonRaised();

	UFUNCTION(BlueprintCallable, Category = "Xun|Rule|Trigger")
	bool NotifyPlayerReachedHighGround();

	UFUNCTION(BlueprintCallable, Category = "Xun|Rule|Trigger")
	bool NotifyG1HFound();

	UFUNCTION(BlueprintCallable, Category = "Xun|Rule|Trigger")
	void TickRuleTriggers(float DeltaSeconds);

	UFUNCTION(BlueprintPure, Category = "Xun|Rule|Trigger")
	float GetSecondMoonRemainingSeconds() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Rule|Trigger")
	float GetVillagerFollowDistanceCm() const;

	UPROPERTY(BlueprintAssignable, Category = "Xun|Rule")
	FXunRetributionDueSignature OnRetributionDue;

	UPROPERTY(BlueprintAssignable, Category = "Xun|Rule")
	FXunRuleCollectedSignature OnRuleCollected;

private:
	bool TryRegisterRuleTrigger(FName RuleRowName);
	float GetTriggerNumericValue(FName RuleRowName) const;
	void ResetTriggerStates();
	void HandleRetributionTimer(int32 MarkSerial);
	void ApplyRetributionEffect(FName RuleRowName);
	void HandlePreLoadMap(const FString& MapName);
	void HandlePostLoadMapWithWorld(UWorld* LoadedWorld);
	void RebindWorldTimers(UWorld* NewWorld);
	void ClearBoundWorldTimers();
	UWorld* GetTimerWorld() const;

	UFUNCTION()
	void HandleRetributionDueLog(FName RuleRowName);

	UWorld* GetGameWorld() const;

	FDelegateHandle PreLoadMapHandle;
	FDelegateHandle PostLoadMapHandle;
	TWeakObjectPtr<UWorld> TimerBindingWorld;
	FTimerHandle RuleTriggerTickHandle;
	TArray<FTimerHandle> ActiveMarkTimers;
	TArray<int32> ActiveMarkSerials;
	TArray<float> PreLoadMarkRemainingSeconds;
	int32 NextMarkSerial = 0;
	bool bPreLoadInProgress = false;
	float VillagerFollowDistanceCm = 0.0f;
	bool bVillagerFollowTriggered = false;
	bool bSecondMoonActive = false;
	float SecondMoonElapsed = 0.0f;
	float SecondMoonGraceSeconds = 0.0f;

	UPROPERTY(Transient)
	bool bRuleNighttime = false;

	UPROPERTY(Transient)
	bool bPlayerInShelter = false;

	UPROPERTY(Transient)
	FName GhostDomainRowName;

	UPROPERTY(Transient)
	TArray<FXunRetributionMark> ActiveMarks;

	UPROPERTY(Transient)
	bool bRecoveryTwoHalvingActive = false;

	UPROPERTY(Transient)
	bool bR1PenaltyActive = false;

	UPROPERTY(Transient)
	TArray<FName> CollectedRuleRowNames;
};
