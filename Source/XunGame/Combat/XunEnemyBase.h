// 模块：XunEnemyBase，普通敌人的状态机、索敌、攻击与受击行为。
#pragma once

#include "CoreMinimal.h"
#include "Core/XunTypes.h"
#include "GameFramework/Character.h"
#include "XunEnemyBase.generated.h"

class UStaticMeshComponent;
class UXunEnemyHealthComponent;

UENUM(BlueprintType)
enum class EXunEnemyState : uint8
{
	Idle,
	Chase,
	Windup,
	Recover
};

UCLASS(Blueprintable)
class XUNGAME_API AXunEnemyBase : public ACharacter
{
	GENERATED_BODY()

public:
	AXunEnemyBase();

	virtual void BeginPlay() override;
	virtual void Tick(float DeltaSeconds) override;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Xun|Enemy")
	TObjectPtr<UStaticMeshComponent> TorsoMesh;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Xun|Enemy")
	TObjectPtr<UStaticMeshComponent> HeadMesh;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Xun|Enemy")
	TObjectPtr<UStaticMeshComponent> ArmLeftMesh;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Xun|Enemy")
	TObjectPtr<UStaticMeshComponent> ArmRightMesh;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Xun|Enemy")
	TObjectPtr<UStaticMeshComponent> HatMesh;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Xun|Enemy")
	TObjectPtr<UStaticMeshComponent> TelegraphRing;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Xun|Enemy")
	TObjectPtr<UXunEnemyHealthComponent> HealthComponent;

	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Xun|Enemy")
	FName MonsterRowName = FName(TEXT("Monster_Default"));

	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Xun|Enemy")
	FName AttackRowName = FName(TEXT("Enemy_Melee"));

	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Xun|Enemy")
	float AggroRadiusCm = 1200.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Xun|Enemy")
	float BodyRadiusCm = 25.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Xun|Enemy")
	float BodyHeightCm = 170.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Xun|Enemy")
	float HeadSizeCm = 36.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Xun|Enemy")
	float ArmLengthCm = 160.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Xun|Enemy")
	float HatDiameterCm = 70.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Xun|Enemy")
	bool bHasHat = true;

	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Xun|Enemy")
	bool bSunkBase = false;

	UFUNCTION(BlueprintPure, Category = "Xun|Enemy")
	UXunEnemyHealthComponent* GetHealthComponent() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Enemy")
	EXunEnemyState GetEnemyState() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Enemy")
	float ApplyHitDamage(float Damage, float Poise, FName MoveRowName);

	UFUNCTION(BlueprintPure, Category = "Xun|Enemy")
	FName GetAttackRowName() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Enemy")
	FCombatMoveRow GetAttackRow() const;

protected:
	virtual void BuildSilhouette();
	virtual void HandlePhaseCheck(float HealthRatio);
	void UpdateEnemyState(float DeltaSeconds);
	void StartAttack();
	void ResolveAttack();
	void SetTelegraphVisible(bool bVisible);
	void ApplyTint(UStaticMeshComponent* TargetMesh, const FLinearColor& Color);
	bool LoadAttackRow();
	float GetSupportHeightCm() const;
	float GetPlayerFootHeightCm(const APawn* PlayerPawn) const;
	void MoveTowardPlayer(APawn* PlayerPawn, float DeltaSeconds);
	bool IsStaggeredByHit() const;

	EXunEnemyState EnemyState = EXunEnemyState::Idle;
	FCombatMoveRow AttackRow;
	FHeightBandRow AttackBandRow;
	bool bAttackRowLoaded = false;
	float StateElapsed = 0.0f;
	float CooldownLeft = 0.0f;
	float TelegraphRadiusCm = 0.0f;
	float BlockedTimeSeconds = 0.0f;
	float UnstuckTimeLeft = 0.0f;
	FVector UnstuckDirection = FVector::ZeroVector;
	float UnstuckSideSign = 1.0f;
	FColor BodyTint = FColor(154, 163, 163);
	FColor TelegraphTint = FColor(140, 47, 50);
};
