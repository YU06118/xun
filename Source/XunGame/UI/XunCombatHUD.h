// 模块：战斗 HUD 绘制
#pragma once

#include "CoreMinimal.h"
#include "Core/XunTypes.h"
#include "GameFramework/HUD.h"
#include "XunCombatHUD.generated.h"

class AXunPlayerCharacter;

UCLASS(Blueprintable)
class XUNGAME_API AXunCombatHUD : public AHUD
{
	GENERATED_BODY()

public:
	AXunCombatHUD();

	virtual void BeginPlay() override;
	virtual void DrawHUD() override;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|HUD|Color")
	FLinearColor PaperBase = FLinearColor::FromSRGBColor(FColor(0xE8, 0xDE, 0xC8));

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|HUD|Color")
	FLinearColor PaperDim = FLinearColor::FromSRGBColor(FColor(0xD5, 0xC9, 0xB0));

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|HUD|Color")
	FLinearColor InkText = FLinearColor::FromSRGBColor(FColor(0x1F, 0x1C, 0x18));

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|HUD|Color")
	FLinearColor InkMuted = FLinearColor::FromSRGBColor(FColor(0x5A, 0x52, 0x48));

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|HUD|Color")
	FLinearColor CinnabarAccent = FLinearColor::FromSRGBColor(FColor(0xA8, 0x32, 0x2D));

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|HUD|Color")
	FLinearColor WineRed = FLinearColor::FromSRGBColor(FColor(0x8C, 0x2F, 0x32));

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|HUD|Color")
	FLinearColor WarmAmber = FLinearColor::FromSRGBColor(FColor(0xC4, 0x8A, 0x3A));

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|HUD|Color")
	FLinearColor SkyCold = FLinearColor::FromSRGBColor(FColor(0x5C, 0x7A, 0x80));

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|HUD|Color")
	FLinearColor FogGrey = FLinearColor::FromSRGBColor(FColor(0x9A, 0xA3, 0xA3));

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|HUD|Color")
	FLinearColor OnAccentText = FLinearColor::White;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|HUD")
	float LowHealthThreshold = 0.25f;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|HUD")
	float LowStaminaThreshold = 0.20f;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|HUD")
	float EnemyBarMaxDistanceCm = 4000.0f;

	UFUNCTION(BlueprintPure, Category = "Xun|HUD", meta = (WorldContext = "WorldContext"))
	static bool IsDebugTextEnabled(const UObject* WorldContext);

	UFUNCTION(BlueprintPure, Category = "Xun|HUD", meta = (WorldContext = "WorldContext"))
	static FString GetR1PenaltyHudText(const UObject* WorldContext);

	UFUNCTION(BlueprintPure, Category = "Xun|HUD", meta = (WorldContext = "WorldContext"))
	static void GetR1PenaltyHudRect(const UObject* WorldContext, bool& bOutVisible, FVector2D& OutPosition, FVector2D& OutSize);

private:
	struct FEnemyBarState
	{
		float DisplayedRatio = 1.0f;
		float TargetRatio = 1.0f;
		float DelayTimer = 0.0f;
		float ShrinkStartRatio = 1.0f;
		bool bShrinking = false;
	};

	struct FHUDFloat
	{
		FVector2D SpawnScreen = FVector2D::ZeroVector;
		FString Text;
		FLinearColor Color = FLinearColor::White;
		FLinearColor OutlineColor = FLinearColor::White;
		float Size = 26.0f;
		float Age = 0.0f;
		float Life = 0.8f;
		float RiseDistance = 40.0f;
	};

	float Token(FName Key, float Fallback) const;
	void LoadTokens();
	void DrawPlayerVitals(AXunPlayerCharacter* Player, float DpiScale);
	void DrawGuardStatus(AXunPlayerCharacter* Player, float DpiScale);
	void DrawRecoveryAndWine(float DpiScale);
	void DrawQuestTracker(float DpiScale);
	void DrawEnemyBars(float DeltaSeconds, float DpiScale);
	void DrawEnemyBarsForEnemies(float DeltaSeconds, float DpiScale);
	void DrawBossBar(float DeltaSeconds, float DpiScale);
	void DrawDamageFloats(float DeltaSeconds, float DpiScale);
	void DrawDeathOverlay(float DpiScale);
	void DrawPenaltyTag(float DpiScale);
	static FString BuildR1PenaltyText(const UObject* WorldContext);
	void DrawBar(float X, float Y, float Width, float Height, float Ratio, const FLinearColor& FillColor, bool bDrawBorder);
	void DrawOutlinedText(const FString& Text, const FVector2D& Position, const FLinearColor& Color, const FLinearColor& OutlineColor, float FontSize, float DpiScale);
	FVector2D ProjectToScreen(const FVector& WorldLocation, bool& bOutVisible) const;

	TMap<FName, float> Tokens;
	TMap<TWeakObjectPtr<AActor>, FEnemyBarState> EnemyBarStates;
	TArray<FHUDFloat> Floats;
	float LastDrawTimeSeconds = 0.0f;
	float PenaltyTagDpiScaleCache = 1.0f;
};
