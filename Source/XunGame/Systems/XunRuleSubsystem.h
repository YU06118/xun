#pragma once

#include "CoreMinimal.h"
#include "Subsystems/GameInstanceSubsystem.h"
#include "Core/XunTypes.h"
#include "XunRuleSubsystem.generated.h"

DECLARE_DYNAMIC_MULTICAST_DELEGATE_OneParam(FXunRetributionDueSignature, FName, RuleRowName);
DECLARE_DYNAMIC_MULTICAST_DELEGATE_OneParam(FXunRuleCollectedSignature, FName, RuleRowName);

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

	UPROPERTY(BlueprintAssignable, Category = "Xun|Rule")
	FXunRetributionDueSignature OnRetributionDue;

	UPROPERTY(BlueprintAssignable, Category = "Xun|Rule")
	FXunRuleCollectedSignature OnRuleCollected;

private:
	void HandleRetributionTimer(FName RuleRowName);
	UWorld* GetGameWorld() const;

	UPROPERTY(Transient)
	FName GhostDomainRowName;

	UPROPERTY(Transient)
	TArray<FXunRetributionMark> ActiveMarks;

	UPROPERTY(Transient)
	bool bRecoveryTwoHalvingActive = false;

	UPROPERTY(Transient)
	TArray<FName> CollectedRuleRowNames;

	TArray<FTimerHandle> ActiveMarkTimers;
};
