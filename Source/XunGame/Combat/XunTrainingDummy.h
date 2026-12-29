// 模块：XunTrainingDummy，训练木桩的血量、受击反馈与重置逻辑。
#pragma once

#include "CoreMinimal.h"
#include "Core/XunTypes.h"
#include "GameFramework/Actor.h"
#include "XunTrainingDummy.generated.h"

class UStaticMeshComponent;
class UPointLightComponent;
class UXunEnemyHealthComponent;

UCLASS(Blueprintable)
class XUNGAME_API AXunTrainingDummy : public AActor
{
	GENERATED_BODY()

public:
	AXunTrainingDummy();

	virtual void BeginPlay() override;
	virtual void Tick(float DeltaSeconds) override;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Xun|Dummy")
	TObjectPtr<UStaticMeshComponent> BodyMesh;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Xun|Dummy")
	TObjectPtr<UPointLightComponent> HitFlashLight;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Xun|Dummy")
	TObjectPtr<UXunEnemyHealthComponent> HealthComponent;

	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Xun|Dummy")
	FName MonsterRowName = FName(TEXT("Monster_Default"));

	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Xun|Dummy")
	FName TelegraphRowName = FName(TEXT("DummyTelegraph"));

	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Xun|Dummy")
	FName DummyProfileRowName = FName(TEXT("DummyProfile"));

	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Xun|Dummy")
	bool bEnablePeriodicAttack = false;

	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Xun|Dummy")
	float AutoReviveDelaySeconds = 2.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Xun|Dummy")
	float FlashScaleAmplitude = 0.1f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Xun|Dummy")
	float FlashDurationSeconds = 0.18f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Xun|Dummy")
	float FlashLightIntensity = 8000.0f;

	UFUNCTION(BlueprintCallable, Category = "Xun|Dummy")
	float ApplyHitDamage(float DamageAmount, float PoiseDamage, FName MoveRowName);

	UFUNCTION(BlueprintCallable, Category = "Xun|Dummy")
	void StartTelegraphLoop();

	UFUNCTION(BlueprintCallable, Category = "Xun|Dummy")
	void StopTelegraphLoop();

	UFUNCTION(BlueprintPure, Category = "Xun|Dummy")
	UXunEnemyHealthComponent* GetHealthComponent() const;

private:
	UFUNCTION()
	void HandleHealthChanged(float CurrentHealth, float MaxHealth, float DeltaDamage);

	UFUNCTION()
	void HandleDeath();

	UFUNCTION()
	void HandleStaggered();

	void LoadCombatRows();
	void HandleTelegraphStart();
	void HandleTelegraphImpact();
	void RestoreDummy();
	void ApplyFlash();

	FCombatMoveRow TelegraphRow;
	bool bTelegraphRowLoaded = false;
	bool bTelegraphing = false;
	float FlashTimeLeft = 0.0f;
	FVector InitialScale = FVector::OneVector;
	FTimerHandle TelegraphTimerHandle;
	FTimerHandle ImpactTimerHandle;
	FTimerHandle ReviveTimerHandle;
};
