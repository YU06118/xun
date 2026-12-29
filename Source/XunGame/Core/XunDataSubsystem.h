// 模块：XunDataSubsystem，统一加载、注册与查询 DataTable 数据。
#pragma once

#include "CoreMinimal.h"
#include "Engine/DataTable.h"
#include "Subsystems/GameInstanceSubsystem.h"
#include "Core/XunTypes.h"
#include "XunDataSubsystem.generated.h"

UCLASS()
class XUNGAME_API UXunDataSubsystem : public UGameInstanceSubsystem
{
	GENERATED_BODY()

public:
	static const FName TableKeyRealms;
	static const FName TableKeyMonsters;
	static const FName TableKeyBosses;
	static const FName TableKeyWines;
	static const FName TableKeySkills;
	static const FName TableKeyRules;
	static const FName TableKeyGhosts;
	static const FName TableKeyHeightBands;
	static const FName TableKeyInteractPoints;
	static const FName TableKeyPrologueConfig;
	static const FName TableKeyVisualPalette;
	static const FName TableKeyUIStyleTokens;
	static const FName TableKeyMovementCombat;
	static const FName TableKeyCombatMoves;
	static const FName TableKeyClasses;
	static const FName TableKeyExplores;
	static const FName TableKeyQuests;
	static const FName TableKeyAchievements;
	static const FName TableKeyFaces;
	static const FName TableKeyFireAspects;
	static const FName TableKeySanity;
	static const FName TableKeyDialogues;
	static const FName TableKeyDrunkennessTiers;
	static const FName DefaultPrologueConfigRow;

	virtual void Initialize(FSubsystemCollectionBase& Collection) override;
	virtual void Deinitialize() override;

	UFUNCTION(BlueprintCallable, Category = "Xun|Data")
	int32 LoadDefaultTables();

	UFUNCTION(BlueprintCallable, Category = "Xun|Data")
	bool LoadTableByPath(FName TableKey, const FString& AssetPath);

	UFUNCTION(BlueprintCallable, Category = "Xun|Data")
	bool RegisterTable(FName TableKey, UDataTable* InDataTable);

	UFUNCTION(BlueprintCallable, Category = "Xun|Data")
	void UnregisterTable(FName TableKey);

	UFUNCTION(BlueprintPure, Category = "Xun|Data")
	UDataTable* GetTable(FName TableKey) const;

	UFUNCTION(BlueprintPure, Category = "Xun|Data")
	bool HasTable(FName TableKey) const;

	UFUNCTION(BlueprintPure, Category = "Xun|Data")
	TArray<FName> GetRowNames(FName TableKey) const;

	bool FindRealmRow(FName RowName, FRealmRow& OutRow) const;
	bool FindMonsterRow(FName RowName, FMonsterRow& OutRow) const;
	bool FindBossRow(FName RowName, FBossRow& OutRow) const;
	bool FindWineRow(FName RowName, FWineRow& OutRow) const;
	bool FindSkillRow(FName RowName, FSkillRow& OutRow) const;
	bool FindRuleRow(FName RowName, FRuleRow& OutRow) const;
	bool FindGhostRow(FName RowName, FGhostRow& OutRow) const;
	bool FindHeightBandRow(EHeightBandTag HeightBandTag, FHeightBandRow& OutRow) const;
	bool FindInteractPointRow(FName RowName, FXunInteractPointRow& OutRow) const;
	bool FindPrologueConfigRow(FName RowName, FXunPrologueConfigRow& OutRow) const;
	bool FindVisualPaletteRow(FName RowName, FVisualPaletteRow& OutRow) const;
	bool FindUIStyleTokenRow(FName RowName, FUIStyleTokenRow& OutRow) const;
	bool FindMovementCombatRow(FName RowName, FMovementCombatRow& OutRow) const;
	bool FindCombatMoveRow(FName RowName, FCombatMoveRow& OutRow) const;
	bool FindClassRow(FName RowName, FClassRow& OutRow) const;
	bool FindExploreRow(FName RowName, FExploreRow& OutRow) const;
	bool FindQuestRow(FName RowName, FQuestRow& OutRow) const;
	bool FindAchievementRow(FName RowName, FAchievementRow& OutRow) const;
	bool FindFaceRow(FName RowName, FFaceRow& OutRow) const;
	bool FindFireAspectRow(FName RowName, FFireAspectRow& OutRow) const;
	bool FindSanityRow(FName RowName, FSanityRow& OutRow) const;
	bool FindDialogueRow(FName RowName, FDialogueRow& OutRow) const;
	bool FindDrunkennessTierRow(FName RowName, FDrunkennessTierRow& OutRow) const;
	bool FindDrunkennessTierForValue(float Drunkenness, FName& OutRowName, FDrunkennessTierRow& OutRow) const;

	static FName GetHeightBandRowName(EHeightBandTag HeightBandTag);

	template<typename TRow>
	bool FindRow(FName TableKey, FName RowName, TRow& OutRow) const
	{
		const UDataTable* Table = GetTable(TableKey);
		if (!Table)
		{
			return false;
		}
		const TRow* FoundRow = Table->FindRow<TRow>(RowName, TEXT("XunDataSubsystem"), false);
		if (!FoundRow)
		{
			return false;
		}
		OutRow = *FoundRow;
		return true;
	}

private:
	static FString BuildDefaultAssetPath(FName TableKey);
	static TArray<FName> GetDefaultTableKeys();

	UPROPERTY(Transient)
	TMap<FName, TObjectPtr<UDataTable>> DataTables;
};
