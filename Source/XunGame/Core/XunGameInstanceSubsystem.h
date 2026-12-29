// 模块：XunGameInstanceSubsystem，保存选角预设、出身与序章绑定状态。
#pragma once

#include "CoreMinimal.h"
#include "Subsystems/GameInstanceSubsystem.h"
#include "Core/XunTypes.h"
#include "XunGameInstanceSubsystem.generated.h"

class UXunSaveGame;

UCLASS()
class XUNGAME_API UXunGameInstanceSubsystem : public UGameInstanceSubsystem
{
	GENERATED_BODY()

public:
	static constexpr int32 PresetNameCountPerGender = 5;
	static constexpr int32 PresetNameTotalCount = 10;
	static constexpr int32 TalentPickCount = 3;
	static constexpr int32 BaseAttributeCount = 7;
	static constexpr int32 FreeAttributePointTotal = 10;
	static constexpr int32 HairstyleOptionCount = 3;
	static constexpr int32 RobePaletteOptionCount = 3;
	static constexpr int32 GourdOrnamentOptionCount = 2;
	static constexpr int32 SystemFavorabilityMin = 0;
	static constexpr int32 SystemFavorabilityMax = 100;
	static constexpr int32 SystemFavorabilityDefault = 50;

	UFUNCTION(BlueprintPure, Category = "Xun|Preset")
	static TArray<FString> GetPresetNamesForGender(EXunGender InGender);

	UFUNCTION(BlueprintPure, Category = "Xun|Preset")
	static FString GetDefaultPresetName(EXunGender InGender);

	UFUNCTION(BlueprintPure, Category = "Xun|Preset")
	static bool IsValidPresetName(const FString& PresetName);

	UFUNCTION(BlueprintPure, Category = "Xun|Preset")
	static bool IsPresetNameForGender(const FString& PresetName, EXunGender InGender);

	UFUNCTION(BlueprintPure, Category = "Xun|Preset")
	static TArray<FString> GetAllPresetNames();

	UFUNCTION(BlueprintPure, Category = "Xun|Preset")
	static TArray<FName> GetTalentIds();

	UFUNCTION(BlueprintPure, Category = "Xun|Preset")
	static bool IsValidTalentId(FName TalentId);

	UFUNCTION(BlueprintCallable, Category = "Xun|State")
	bool SetCharacterSelection(const FString& PresetName, EXunGender InGender, EOrigin InOrigin, EStarterSchool InStarterSchool);

	UFUNCTION(BlueprintCallable, Category = "Xun|State")
	bool BindPrologue(const FString& PresetName, EXunGender InGender, EOrigin InOrigin, EStarterSchool InStarterSchool);

	UFUNCTION(BlueprintPure, Category = "Xun|State")
	bool ValidateCharacterSelection(const FXunCharacterSelectionData& Selection) const;

	UFUNCTION(BlueprintCallable, Category = "Xun|State")
	bool BindPrologueWithSelection(const FXunCharacterSelectionData& Selection);

	UFUNCTION(BlueprintPure, Category = "Xun|State")
	bool IsPrologueBound() const;

	UFUNCTION(BlueprintPure, Category = "Xun|State")
	FString GetSelectedPresetName() const;

	UFUNCTION(BlueprintPure, Category = "Xun|State")
	EXunGender GetSelectedGender() const;

	UFUNCTION(BlueprintPure, Category = "Xun|State")
	EOrigin GetSelectedOrigin() const;

	UFUNCTION(BlueprintPure, Category = "Xun|State")
	EStarterSchool GetSelectedStarterSchool() const;

	UFUNCTION(BlueprintPure, Category = "Xun|State")
	TArray<FName> GetSelectedTalentIds() const;

	UFUNCTION(BlueprintPure, Category = "Xun|State")
	int32 GetSelectedHairstyleIndex() const;

	UFUNCTION(BlueprintPure, Category = "Xun|State")
	int32 GetSelectedRobePaletteIndex() const;

	UFUNCTION(BlueprintPure, Category = "Xun|State")
	int32 GetSelectedGourdOrnamentIndex() const;

	UFUNCTION(BlueprintPure, Category = "Xun|State")
	TArray<int32> GetSelectedAttributePoints() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|State")
	void SetShrineVisitedPreBind(bool bVisited);

	UFUNCTION(BlueprintPure, Category = "Xun|State")
	bool IsShrineVisitedPreBind() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|State")
	void SetDemoCompleted(bool bCompleted);

	UFUNCTION(BlueprintPure, Category = "Xun|State")
	bool IsDemoCompleted() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|State")
	void SetDoubleJumpUnlocked(bool bUnlocked);

	UFUNCTION(BlueprintPure, Category = "Xun|State")
	bool IsDoubleJumpUnlocked() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|State")
	void SetChapterId(int32 InChapterId);

	UFUNCTION(BlueprintPure, Category = "Xun|State")
	int32 GetChapterId() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|State")
	void SetSystemFavorability(int32 InFavorability);

	UFUNCTION(BlueprintPure, Category = "Xun|State")
	int32 GetSystemFavorability() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|State")
	void ResetToNewGame();

	void CopyStateToSaveGame(UXunSaveGame* OutSaveGame) const;

	bool ApplySaveGame(const UXunSaveGame* SaveGame);

private:
	UPROPERTY(Transient)
	FString SelectedPresetName;

	UPROPERTY(Transient)
	EXunGender SelectedGender = EXunGender::Male;

	UPROPERTY(Transient)
	EOrigin SelectedOrigin = EOrigin::Villager;

	UPROPERTY(Transient)
	EStarterSchool SelectedStarterSchool = EStarterSchool::SwordCultivator;

	UPROPERTY(Transient)
	TArray<FName> SelectedTalentIds;

	UPROPERTY(Transient)
	int32 SelectedHairstyleIndex = 0;

	UPROPERTY(Transient)
	int32 SelectedRobePaletteIndex = 0;

	UPROPERTY(Transient)
	int32 SelectedGourdOrnamentIndex = 0;

	UPROPERTY(Transient)
	TArray<int32> SelectedAttributePoints;

	UPROPERTY(Transient)
	bool bPrologueBound = false;

	UPROPERTY(Transient)
	bool bShrineVisitedPreBind = false;

	UPROPERTY(Transient)
	bool bDemoCompleted = false;

	UPROPERTY(Transient)
	bool bDoubleJumpUnlocked = false;

	UPROPERTY(Transient)
	int32 ChapterId = 0;

	UPROPERTY(Transient)
	int32 SystemFavorability = SystemFavorabilityDefault;
};
