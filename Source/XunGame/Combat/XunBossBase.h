// 模块：XunBossBase，章节 Boss 的阶段切换、血量阈值与战斗行为。
#pragma once

#include "CoreMinimal.h"
#include "Combat/XunEnemyBase.h"
#include "Core/XunTypes.h"
#include "XunBossBase.generated.h"

UCLASS(Blueprintable)
class XUNGAME_API AXunBossBase : public AXunEnemyBase
{
	GENERATED_BODY()

public:
	AXunBossBase();

	virtual void BeginPlay() override;
	virtual void Tick(float DeltaSeconds) override;

	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Xun|Boss")
	FName BossRowName = FName(TEXT("Boss_Ch1_ThousandFaceDummy"));

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Xun|Boss")
	TObjectPtr<UStaticMeshComponent> MaskPlate;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Xun|Boss")
	TObjectPtr<UStaticMeshComponent> ShoulderLeftMesh;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Xun|Boss")
	TObjectPtr<UStaticMeshComponent> ShoulderRightMesh;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Xun|Boss")
	TObjectPtr<UStaticMeshComponent> PhasePlateTwo;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Xun|Boss")
	TObjectPtr<UStaticMeshComponent> PhasePlateThree;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Xun|Boss")
	TObjectPtr<UStaticMeshComponent> MoonDisk;

	UFUNCTION(BlueprintPure, Category = "Xun|Boss")
	int32 GetBossPhase() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Boss")
	float GetPhase2Threshold() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Boss")
	float GetPhase3Threshold() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Boss")
	float GetPhaseChangeFlashTimeLeft() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Boss")
	FString GetBossDisplayName() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Boss")
	bool IsBossEngaged() const;

protected:
	virtual void BuildSilhouette() override;
	virtual void HandlePhaseCheck(float HealthRatio) override;
	void UpdatePhaseVisuals(float DeltaSeconds);
	void RevealMarker(UStaticMeshComponent* Marker);

	FBossRow BossRow;
	float Phase2Threshold = 0.66f;
	float Phase3Threshold = 0.33f;
	int32 BossPhase = 1;
	float PhaseFlashTimeLeft = 0.0f;
	float MarkerAnimTimeLeft = 0.0f;
	bool bBossRowLoaded = false;
	bool bPhaseTwoTriggered = false;
	bool bPhaseThreeTriggered = false;
};
