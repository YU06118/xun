#include "Core/XunDataSubsystem.h"

const FName UXunDataSubsystem::TableKeyRealms(TEXT("DT_Realms"));
const FName UXunDataSubsystem::TableKeyMonsters(TEXT("DT_Monsters"));
const FName UXunDataSubsystem::TableKeyBosses(TEXT("DT_Bosses"));
const FName UXunDataSubsystem::TableKeyWines(TEXT("DT_Wines"));
const FName UXunDataSubsystem::TableKeySkills(TEXT("DT_Skills"));
const FName UXunDataSubsystem::TableKeyRules(TEXT("DT_Rules"));
const FName UXunDataSubsystem::TableKeyGhosts(TEXT("DT_Ghosts"));
const FName UXunDataSubsystem::TableKeyHeightBands(TEXT("DT_HeightBands"));
const FName UXunDataSubsystem::TableKeyInteractPoints(TEXT("DT_InteractPoints"));
const FName UXunDataSubsystem::TableKeyPrologueConfig(TEXT("DT_PrologueConfig"));
const FName UXunDataSubsystem::TableKeyVisualPalette(TEXT("DT_VisualPalette"));
const FName UXunDataSubsystem::TableKeyUIStyleTokens(TEXT("DT_UIStyleTokens"));
const FName UXunDataSubsystem::TableKeyMovementCombat(TEXT("DT_MovementCombat"));
const FName UXunDataSubsystem::TableKeyCombatMoves(TEXT("DT_CombatMoves"));
const FName UXunDataSubsystem::DefaultPrologueConfigRow(TEXT("Prologue_Default"));

void UXunDataSubsystem::Initialize(FSubsystemCollectionBase& Collection)
{
	Super::Initialize(Collection);
	LoadDefaultTables();
}

void UXunDataSubsystem::Deinitialize()
{
	DataTables.Reset();
	Super::Deinitialize();
}

int32 UXunDataSubsystem::LoadDefaultTables()
{
	int32 LoadedCount = 0;
	for (const FName& TableKey : GetDefaultTableKeys())
	{
		if (HasTable(TableKey))
		{
			continue;
		}
		if (LoadTableByPath(TableKey, BuildDefaultAssetPath(TableKey)))
		{
			++LoadedCount;
		}
	}
	return LoadedCount;
}

bool UXunDataSubsystem::LoadTableByPath(FName TableKey, const FString& AssetPath)
{
	if (TableKey.IsNone() || AssetPath.IsEmpty())
	{
		return false;
	}
	UDataTable* LoadedTable = LoadObject<UDataTable>(nullptr, *AssetPath, nullptr, LOAD_NoWarn | LOAD_Quiet);
	if (!LoadedTable)
	{
		return false;
	}
	DataTables.Add(TableKey, LoadedTable);
	return true;
}

bool UXunDataSubsystem::RegisterTable(FName TableKey, UDataTable* InDataTable)
{
	if (TableKey.IsNone() || !InDataTable)
	{
		return false;
	}
	DataTables.Add(TableKey, InDataTable);
	return true;
}

void UXunDataSubsystem::UnregisterTable(FName TableKey)
{
	DataTables.Remove(TableKey);
}

UDataTable* UXunDataSubsystem::GetTable(FName TableKey) const
{
	const TObjectPtr<UDataTable>* Found = DataTables.Find(TableKey);
	return Found ? Found->Get() : nullptr;
}

bool UXunDataSubsystem::HasTable(FName TableKey) const
{
	return GetTable(TableKey) != nullptr;
}

TArray<FName> UXunDataSubsystem::GetRowNames(FName TableKey) const
{
	const UDataTable* Table = GetTable(TableKey);
	return Table ? Table->GetRowNames() : TArray<FName>();
}

bool UXunDataSubsystem::FindRealmRow(FName RowName, FRealmRow& OutRow) const
{
	return FindRow<FRealmRow>(TableKeyRealms, RowName, OutRow);
}

bool UXunDataSubsystem::FindMonsterRow(FName RowName, FMonsterRow& OutRow) const
{
	return FindRow<FMonsterRow>(TableKeyMonsters, RowName, OutRow);
}

bool UXunDataSubsystem::FindBossRow(FName RowName, FBossRow& OutRow) const
{
	return FindRow<FBossRow>(TableKeyBosses, RowName, OutRow);
}

bool UXunDataSubsystem::FindWineRow(FName RowName, FWineRow& OutRow) const
{
	return FindRow<FWineRow>(TableKeyWines, RowName, OutRow);
}

bool UXunDataSubsystem::FindSkillRow(FName RowName, FSkillRow& OutRow) const
{
	return FindRow<FSkillRow>(TableKeySkills, RowName, OutRow);
}

bool UXunDataSubsystem::FindRuleRow(FName RowName, FRuleRow& OutRow) const
{
	return FindRow<FRuleRow>(TableKeyRules, RowName, OutRow);
}

bool UXunDataSubsystem::FindGhostRow(FName RowName, FGhostRow& OutRow) const
{
	return FindRow<FGhostRow>(TableKeyGhosts, RowName, OutRow);
}

bool UXunDataSubsystem::FindHeightBandRow(EHeightBandTag HeightBandTag, FHeightBandRow& OutRow) const
{
	return FindRow<FHeightBandRow>(TableKeyHeightBands, GetHeightBandRowName(HeightBandTag), OutRow);
}

bool UXunDataSubsystem::FindInteractPointRow(FName RowName, FXunInteractPointRow& OutRow) const
{
	return FindRow<FXunInteractPointRow>(TableKeyInteractPoints, RowName, OutRow);
}

bool UXunDataSubsystem::FindPrologueConfigRow(FName RowName, FXunPrologueConfigRow& OutRow) const
{
	return FindRow<FXunPrologueConfigRow>(TableKeyPrologueConfig, RowName, OutRow);
}

bool UXunDataSubsystem::FindVisualPaletteRow(FName RowName, FVisualPaletteRow& OutRow) const
{
	return FindRow<FVisualPaletteRow>(TableKeyVisualPalette, RowName, OutRow);
}

bool UXunDataSubsystem::FindUIStyleTokenRow(FName RowName, FUIStyleTokenRow& OutRow) const
{
	return FindRow<FUIStyleTokenRow>(TableKeyUIStyleTokens, RowName, OutRow);
}

bool UXunDataSubsystem::FindMovementCombatRow(FName RowName, FMovementCombatRow& OutRow) const
{
	return FindRow<FMovementCombatRow>(TableKeyMovementCombat, RowName, OutRow);
}

bool UXunDataSubsystem::FindCombatMoveRow(FName RowName, FCombatMoveRow& OutRow) const
{
	return FindRow<FCombatMoveRow>(TableKeyCombatMoves, RowName, OutRow);
}

FName UXunDataSubsystem::GetHeightBandRowName(EHeightBandTag HeightBandTag)
{
	switch (HeightBandTag)
	{
	case EHeightBandTag::legacy_all:
		return FName(TEXT("legacy_all"));
	case EHeightBandTag::ground_melee:
		return FName(TEXT("ground_melee"));
	case EHeightBandTag::slam:
		return FName(TEXT("slam"));
	case EHeightBandTag::low_sweep:
		return FName(TEXT("low_sweep"));
	case EHeightBandTag::anti_air:
		return FName(TEXT("anti_air"));
	case EHeightBandTag::air_attack:
		return FName(TEXT("air_attack"));
	default:
		return NAME_None;
	}
}

FString UXunDataSubsystem::BuildDefaultAssetPath(FName TableKey)
{
	const FString KeyString = TableKey.ToString();
	return FString::Printf(TEXT("/Game/Data/%s.%s"), *KeyString, *KeyString);
}

TArray<FName> UXunDataSubsystem::GetDefaultTableKeys()
{
	return {
		TableKeyRealms,
		TableKeyMonsters,
		TableKeyBosses,
		TableKeyWines,
		TableKeySkills,
		TableKeyRules,
		TableKeyGhosts,
		TableKeyHeightBands,
		TableKeyInteractPoints,
		TableKeyPrologueConfig,
		TableKeyVisualPalette,
		TableKeyUIStyleTokens,
		TableKeyMovementCombat,
		TableKeyCombatMoves
	};
}
