// 模块：XunEnemyHealthComponent，管理敌人血量、伤害结算与死亡事件。
#pragma once

#include "CoreMinimal.h"
#include "Components/ActorComponent.h"
#include "XunEnemyHealthComponent.generated.h"

DECLARE_DYNAMIC_MULTICAST_DELEGATE_ThreeParams(FXunEnemyHealthChangedSignature, float, CurrentHealth, float, MaxHealth, float, DeltaDamage);
DECLARE_DYNAMIC_MULTICAST_DELEGATE(FXunEnemyDeathSignature);
DECLARE_DYNAMIC_MULTICAST_DELEGATE(FXunEnemyStaggerSignature);

UCLASS(ClassGroup = (Xun), meta = (BlueprintSpawnableComponent))
class XUNGAME_API UXunEnemyHealthComponent : public UActorComponent
{
	GENERATED_BODY()

public:
	UXunEnemyHealthComponent();

	virtual void BeginPlay() override;
	virtual void TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction) override;

	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Xun|Enemy")
	FName MonsterRowName = FName(TEXT("Monster_Default"));

	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Xun|Enemy")
	FName FallbackMonsterRowName = FName(TEXT("Monster_Default"));

	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Xun|Enemy")
	bool bAutoInitialize = true;

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Enemy")
	float CurrentHealth = 0.0f;

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Enemy")
	float MaxHealth = 0.0f;

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Enemy")
	float AttackValue = 0.0f;

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Enemy")
	float DefenseValue = 0.0f;

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Enemy")
	float PoiseMax = 0.0f;

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Enemy")
	float PoiseCurrent = 0.0f;

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Enemy")
	float StaggerTimeLeft = 0.0f;

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Enemy")
	FName ResolvedMonsterRowName;

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Enemy")
	FString DisplayName;

	UFUNCTION(BlueprintPure, Category = "Xun|Enemy")
	FString GetDisplayName() const;

	UPROPERTY(BlueprintAssignable, Category = "Xun|Enemy")
	FXunEnemyHealthChangedSignature OnHealthChanged;

	UPROPERTY(BlueprintAssignable, Category = "Xun|Enemy")
	FXunEnemyDeathSignature OnDeath;

	UPROPERTY(BlueprintAssignable, Category = "Xun|Enemy")
	FXunEnemyStaggerSignature OnStaggered;

	UFUNCTION(BlueprintCallable, Category = "Xun|Enemy")
	bool InitializeFromMonsterRow(FName RowName);

	UFUNCTION(BlueprintCallable, Category = "Xun|Enemy")
	bool InitializeFromBossRow(FName RowName);

	UFUNCTION(BlueprintCallable, Category = "Xun|Enemy")
	float ApplyDamage(float DamageAmount, float PoiseDamage, AActor* DamageCauser);

	UFUNCTION(BlueprintCallable, Category = "Xun|Enemy")
	void ResetHealth();

	UFUNCTION(BlueprintCallable, Category = "Xun|Enemy")
	void SetPoiseConfig(float NewPoiseMax, float NewStaggerSeconds);

	UFUNCTION(BlueprintPure, Category = "Xun|Enemy")
	float GetCurrentHealth() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Enemy")
	float GetMaxHealth() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Enemy")
	float GetHealthRatio() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Enemy")
	bool IsDead() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Enemy")
	bool IsStaggered() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Enemy")
	float GetStaggerTimeLeft() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Enemy")
	FName GetResolvedMonsterRowName() const;

private:
	float StaggerDuration = 0.0f;
	bool bDied = false;
};
