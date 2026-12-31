// 模块：酒与醉意子系统
#pragma once

#include "CoreMinimal.h"
#include "Core/XunTypes.h"
#include "Subsystems/GameInstanceSubsystem.h"
#include "XunWineSubsystem.generated.h"

class UXunDataSubsystem;
class UXunPlayerStatsComponent;

UCLASS()
class XUNGAME_API UXunWineSubsystem : public UGameInstanceSubsystem
{
	GENERATED_BODY()

public:
	virtual void Initialize(FSubsystemCollectionBase& Collection) override;

	UFUNCTION(BlueprintPure, Category = "Xun|Wine")
	float GetDrunkenness() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Wine")
	float GetDrunkennessRatio() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Wine")
	FString GetDrunkennessTierName() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Wine")
	FName GetCurrentTierRowName() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Wine")
	float GetCurrentAttackMultiplier() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Wine")
	float GetCurrentMoveSpeedMultiplier() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Wine")
	float GetCurrentCritBonus() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Wine")
	bool IsDrinking() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Wine")
	float GetDrinkProgress() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Wine")
	bool IsSuperArmorActive() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Wine")
	float GetSuperArmorTimeRemaining() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Wine")
	bool CanSeeHiddenByDrunk() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Wine")
	FName GetQuickSlotWineId(int32 SlotIndex) const;

	UFUNCTION(BlueprintPure, Category = "Xun|Wine")
	int32 GetQuickSlotCount(int32 SlotIndex) const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Wine")
	bool RequestUseQuickSlot(int32 SlotIndex);

	UFUNCTION(BlueprintCallable, Category = "Xun|Wine")
	void InterruptDrinking();

	UFUNCTION(BlueprintCallable, Category = "Xun|Wine")
	void TickWineSystem(float DeltaSeconds);

	UFUNCTION(BlueprintCallable, Category = "Xun|Wine")
	void ResetWineState();

	UFUNCTION(BlueprintCallable, Category = "Xun|Wine")
	bool SetQuickSlotWine(int32 SlotIndex, FName WineId, int32 Count);

	UFUNCTION(BlueprintCallable, Category = "Xun|Wine")
	bool AddWineStock(FName WineId, int32 Amount);

	UFUNCTION(BlueprintCallable, Category = "Xun|Wine")
	void AddDrunkenness(float Delta);

#if WITH_EDITORONLY_DATA
	UFUNCTION(BlueprintCallable, Category = "Xun|Wine|Debug")
	void DebugSetDrunkenness(float NewValue);
#endif

private:
	UXunDataSubsystem* GetDataSubsystem() const;
	UXunPlayerStatsComponent* GetPlayerStats() const;
	bool EnsureDefaults();
	bool RefreshTier();
	void CompleteDrinking();
	float GetMaxDrunkenness() const;
	bool IsValidSlot(int32 SlotIndex) const;

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Wine", meta = (AllowPrivateAccess = "true"))
	float Drunkenness = 0.0f;

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Wine", meta = (AllowPrivateAccess = "true"))
	FName CurrentTierRowName;

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Wine", meta = (AllowPrivateAccess = "true"))
	bool bDrinking = false;

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Wine", meta = (AllowPrivateAccess = "true"))
	float DrinkTimeRemaining = 0.0f;

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Wine", meta = (AllowPrivateAccess = "true"))
	bool bSuperArmorActive = false;

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Wine", meta = (AllowPrivateAccess = "true"))
	float SuperArmorTimeRemaining = 0.0f;

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Wine", meta = (AllowPrivateAccess = "true"))
	TArray<FName> QuickSlotWineIds;

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Wine", meta = (AllowPrivateAccess = "true"))
	TArray<int32> QuickSlotCounts;

	FDrunkennessTierRow CurrentTier;
	bool bTierValid = false;
	bool bDefaultsInitialized = false;
	float DrinkTotalSeconds = 0.0f;
	int32 PendingSlotIndex = INDEX_NONE;
	FName PendingWineId;
};
