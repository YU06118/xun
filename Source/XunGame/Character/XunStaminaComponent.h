// 模块：XunStaminaComponent，管理体力消耗、恢复与力竭状态。
#pragma once

#include "CoreMinimal.h"
#include "Components/ActorComponent.h"
#include "XunStaminaComponent.generated.h"

UCLASS(ClassGroup = (Xun), meta = (BlueprintSpawnableComponent))
class XUNGAME_API UXunStaminaComponent : public UActorComponent
{
	GENERATED_BODY()

public:
	UXunStaminaComponent();

	virtual void BeginPlay() override;
	virtual void TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction) override;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Stamina")
	float MaxStamina = 0.0f;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Stamina")
	float GroundDodgeCost = 0.0f;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Stamina")
	float AirRollCost = 0.0f;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Stamina")
	float FirstJumpCost = 0.0f;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Stamina")
	float DoubleJumpCost = 0.0f;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Stamina")
	float RecoveryDelaySeconds = 0.0f;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Stamina")
	float InCombatRecoveryRate = 0.0f;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Stamina")
	float OutOfCombatRecoveryRate = 0.0f;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Stamina")
	float SprintCostPerSecond = 0.0f;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Stamina")
	float CostMultiplier = 1.0f;

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Stamina")
	float CurrentStamina = 0.0f;

	UFUNCTION(BlueprintCallable, Category = "Xun|Stamina")
	bool LoadConfigFromDataTable(FName RowName);

	UFUNCTION(BlueprintCallable, Category = "Xun|Stamina")
	bool TryConsumeSprint(float DeltaSeconds);

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Stamina")
	bool bInCombat = false;

	UFUNCTION(BlueprintCallable, Category = "Xun|Stamina")
	bool TryConsumeCost(float BaseCost);

	UFUNCTION(BlueprintCallable, Category = "Xun|Stamina")
	bool TryConsumeGroundDodge();

	UFUNCTION(BlueprintCallable, Category = "Xun|Stamina")
	bool TryConsumeAirRoll();

	UFUNCTION(BlueprintCallable, Category = "Xun|Stamina")
	bool TryConsumeFirstJump();

	UFUNCTION(BlueprintCallable, Category = "Xun|Stamina")
	bool TryConsumeDoubleJump();

	UFUNCTION(BlueprintCallable, Category = "Xun|Stamina")
	void RestoreStamina(float Amount);

	UFUNCTION(BlueprintCallable, Category = "Xun|Stamina")
	void RestoreFullStamina();

	UFUNCTION(BlueprintCallable, Category = "Xun|Stamina")
	void SetInCombat(bool bNewInCombat);

	UFUNCTION(BlueprintPure, Category = "Xun|Stamina")
	bool IsInCombat() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Stamina")
	void SetCostMultiplier(float NewMultiplier);

	UFUNCTION(BlueprintPure, Category = "Xun|Stamina")
	float GetCostMultiplier() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Stamina")
	float GetCurrentStamina() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Stamina")
	float GetMaxStamina() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Stamina")
	float GetStaminaRatio() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Stamina")
	float GetRemainingRecoveryDelay() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Stamina")
	float GetEffectiveCost(float BaseCost) const;

	UFUNCTION(BlueprintPure, Category = "Xun|Stamina")
	bool CanAffordCost(float BaseCost) const;

private:
	float ElapsedSinceLastCostSeconds = 0.0f;
};
