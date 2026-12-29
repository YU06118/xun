// 模块：XunPlayerStatsComponent，管理玩家生命、受伤、恢复与死亡状态。
#pragma once

#include "CoreMinimal.h"
#include "Components/ActorComponent.h"
#include "XunPlayerStatsComponent.generated.h"

UCLASS(ClassGroup = (Xun), meta = (BlueprintSpawnableComponent))
class XUNGAME_API UXunPlayerStatsComponent : public UActorComponent
{
	GENERATED_BODY()

public:
	UXunPlayerStatsComponent();

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Stats")
	float CurrentHealth = 0.0f;

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Stats")
	float MaxHealth = 0.0f;

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Stats")
	float CurrentSpirit = 0.0f;

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Stats")
	float MaxSpirit = 0.0f;

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Stats")
	FName RealmRowName;

	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Xun|Stats")
	FName FallbackRealmRowName = FName(TEXT("Realm_Yizhuo"));

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Stats")
	bool bDead = false;

	UFUNCTION(BlueprintCallable, Category = "Xun|Stats")
	bool InitFromDataTable(FName InRealmRowName);

	UFUNCTION(BlueprintCallable, Category = "Xun|Stats")
	void ResetHealth();

	UFUNCTION(BlueprintPure, Category = "Xun|Stats")
	bool IsDead() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Stats")
	void ApplyDamage(float Amount);

	UFUNCTION(BlueprintCallable, Category = "Xun|Stats")
	void RestoreHealth(float Amount);

	UFUNCTION(BlueprintCallable, Category = "Xun|Stats")
	void RestoreSpirit(float Amount);

	UFUNCTION(BlueprintPure, Category = "Xun|Stats")
	float GetHealthRatio() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Stats")
	float GetSpiritRatio() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Stats")
	float GetCurrentHealth() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Stats")
	float GetMaxHealth() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Stats")
	float GetCurrentSpirit() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Stats")
	float GetMaxSpirit() const;
};
