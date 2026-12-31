// 模块：第一章规则白盒测试导演
#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "XunCh1RuleTestDirector.generated.h"

class ADirectionalLight;

UCLASS()
class XUNGAME_API AXunCh1RuleTestDirector : public AActor
{
	GENERATED_BODY()

public:
	AXunCh1RuleTestDirector();

	virtual void BeginPlay() override;
	virtual void Tick(float DeltaSeconds) override;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Xun|Test")
	float ShelterRadiusCm = 350.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Xun|Test")
	float StepLengthCm = 60.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Xun|Test")
	float VillagerFollowSpeedCm = 520.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Xun|Test")
	float VillagerFollowStopDistanceCm = 140.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Xun|Test")
	float NightLightIntensityScale = 0.15f;

	UFUNCTION(BlueprintCallable, Category = "Xun|Test")
	void SetNight(bool bNewNight);

	UFUNCTION(BlueprintCallable, Category = "Xun|Test")
	void ToggleNight();

	UFUNCTION(BlueprintPure, Category = "Xun|Test")
	bool IsNight() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Test")
	void SetVillagerFollowEnabled(bool bEnabled);

	UFUNCTION(BlueprintCallable, Category = "Xun|Test")
	void ToggleVillagerFollow();

	UFUNCTION(BlueprintPure, Category = "Xun|Test")
	bool IsVillagerFollowEnabled() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Test")
	bool RaiseSecondMoon();

	UFUNCTION(BlueprintCallable, Category = "Xun|Test")
	void MarkTrueAnchor(FName PointId);

	UFUNCTION(BlueprintPure, Category = "Xun|Test")
	FName GetTrueAnchorPointId() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Test")
	int32 GetNightOutsideStepCount() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Test")
	float GetDirectionalLightIntensity() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Test")
	void ResetDirectorState();

	UFUNCTION(BlueprintCallable, Category = "Xun|Test")
	bool HandleTestSwitch(FName PointId);

private:
	void ApplyNightLighting();
	void TickNightShelterSteps();
	void TickVillagerFollow(float DeltaSeconds);
	void ShowMessage(const FString& Message) const;

	UPROPERTY()
	TObjectPtr<ADirectionalLight> DirectionalLightActor;

	UPROPERTY()
	TObjectPtr<AActor> VillagerFollowerActor;

	UPROPERTY()
	TObjectPtr<AActor> SecondMoonActor;

	bool bHasOriginalLightIntensity = false;
	float OriginalLightIntensity = 0.0f;
	bool bNight = false;
	bool bVillagerFollowEnabled = false;
	bool bWasOutsideShelterAtNight = false;
	bool bHasLastNightPlayerLocation = false;
	FVector LastNightPlayerLocation = FVector::ZeroVector;
	float NightWalkAccumCm = 0.0f;
	int32 NightStepCount = 0;
	bool bHasInitialVillagerLocation = false;
	FVector InitialVillagerLocation = FVector::ZeroVector;
	FName TrueAnchorPointId;
};
