// 模块：XunGameInstanceSubsystem 实现，校验选角并维护序章绑定状态。
#include "Core/XunGameInstanceSubsystem.h"
#include "Core/XunSaveGame.h"
#include "Core/XunSaveSubsystem.h"
#include "Engine/GameInstance.h"

namespace
{
	const TArray<FString>& GetMalePresetNames()
	{
		static const TArray<FString> Names = { TEXT("晏清"), TEXT("朗润"), TEXT("昭晖"), TEXT("景行"), TEXT("温叙") };
		return Names;
	}

	const TArray<FString>& GetFemalePresetNames()
	{
		static const TArray<FString> Names = { TEXT("栖梧"), TEXT("归朴"), TEXT("安澜"), TEXT("灵均"), TEXT("望舒") };
		return Names;
	}

	const TArray<FString>& GetPresetNamesByGender(EXunGender InGender)
	{
		return InGender == EXunGender::Female ? GetFemalePresetNames() : GetMalePresetNames();
	}

	const TArray<FName>& GetTalentIdsInternal()
	{
		static const TArray<FName> TalentIds = {
			FName(TEXT("力大无穷")),
			FName(TEXT("手快")),
			FName(TEXT("铁骨头")),
			FName(TEXT("血厚")),
			FName(TEXT("眼尖")),
			FName(TEXT("灵巧")),
			FName(TEXT("大酒量")),
			FName(TEXT("千杯不醉")),
			FName(TEXT("一醉方休")),
			FName(TEXT("醉打金枝"))
		};
		return TalentIds;
	}
}

TArray<FString> UXunGameInstanceSubsystem::GetPresetNamesForGender(EXunGender InGender)
{
	return GetPresetNamesByGender(InGender);
}

FString UXunGameInstanceSubsystem::GetDefaultPresetName(EXunGender InGender)
{
	const TArray<FString>& Names = GetPresetNamesByGender(InGender);
	return Names.Num() > 0 ? Names[0] : FString();
}

bool UXunGameInstanceSubsystem::IsValidPresetName(const FString& PresetName)
{
	return GetMalePresetNames().Contains(PresetName) || GetFemalePresetNames().Contains(PresetName);
}

bool UXunGameInstanceSubsystem::IsPresetNameForGender(const FString& PresetName, EXunGender InGender)
{
	return GetPresetNamesByGender(InGender).Contains(PresetName);
}

TArray<FString> UXunGameInstanceSubsystem::GetAllPresetNames()
{
	TArray<FString> Result = GetMalePresetNames();
	Result.Append(GetFemalePresetNames());
	return Result;
}

TArray<FName> UXunGameInstanceSubsystem::GetTalentIds()
{
	return GetTalentIdsInternal();
}

bool UXunGameInstanceSubsystem::IsValidTalentId(FName TalentId)
{
	return GetTalentIdsInternal().Contains(TalentId);
}

bool UXunGameInstanceSubsystem::SetCharacterSelection(const FString& PresetName, EXunGender InGender, EOrigin InOrigin, EStarterSchool InStarterSchool)
{
	if (!IsPresetNameForGender(PresetName, InGender))
	{
		return false;
	}
	SelectedPresetName = PresetName;
	SelectedGender = InGender;
	SelectedOrigin = InOrigin;
	SelectedStarterSchool = InStarterSchool;
	return true;
}

bool UXunGameInstanceSubsystem::BindPrologue(const FString& PresetName, EXunGender InGender, EOrigin InOrigin, EStarterSchool InStarterSchool)
{
	if (!SetCharacterSelection(PresetName, InGender, InOrigin, InStarterSchool))
	{
		return false;
	}
	bPrologueBound = true;
	if (UXunSaveSubsystem* SaveSubsystem = GetGameInstance() ? GetGameInstance()->GetSubsystem<UXunSaveSubsystem>() : nullptr)
	{
		SaveSubsystem->SaveStateToAutoSlot();
	}
	return true;
}

bool UXunGameInstanceSubsystem::ValidateCharacterSelection(const FXunCharacterSelectionData& Selection) const
{
	if (!IsPresetNameForGender(Selection.PresetName, Selection.Gender))
	{
		return false;
	}
	if (Selection.TalentIds.Num() != TalentPickCount)
	{
		return false;
	}
	TSet<FName> SeenTalentIds;
	for (const FName& TalentId : Selection.TalentIds)
	{
		if (!IsValidTalentId(TalentId) || SeenTalentIds.Contains(TalentId))
		{
			return false;
		}
		SeenTalentIds.Add(TalentId);
	}
	if (Selection.HairstyleIndex < 0 || Selection.HairstyleIndex >= HairstyleOptionCount)
	{
		return false;
	}
	if (Selection.RobePaletteIndex < 0 || Selection.RobePaletteIndex >= RobePaletteOptionCount)
	{
		return false;
	}
	if (Selection.GourdOrnamentIndex < 0 || Selection.GourdOrnamentIndex >= GourdOrnamentOptionCount)
	{
		return false;
	}
	if (Selection.AttributePoints.Num() != BaseAttributeCount)
	{
		return false;
	}
	int32 TotalPoints = 0;
	for (const int32 Points : Selection.AttributePoints)
	{
		if (Points < 0)
		{
			return false;
		}
		TotalPoints += Points;
	}
	return TotalPoints == FreeAttributePointTotal;
}

bool UXunGameInstanceSubsystem::BindPrologueWithSelection(const FXunCharacterSelectionData& Selection)
{
	if (!ValidateCharacterSelection(Selection))
	{
		return false;
	}
	SelectedPresetName = Selection.PresetName;
	SelectedGender = Selection.Gender;
	SelectedOrigin = Selection.Origin;
	SelectedStarterSchool = Selection.StarterSchool;
	SelectedTalentIds = Selection.TalentIds;
	SelectedHairstyleIndex = Selection.HairstyleIndex;
	SelectedRobePaletteIndex = Selection.RobePaletteIndex;
	SelectedGourdOrnamentIndex = Selection.GourdOrnamentIndex;
	SelectedAttributePoints = Selection.AttributePoints;
	bPrologueBound = true;
	if (UXunSaveSubsystem* SaveSubsystem = GetGameInstance() ? GetGameInstance()->GetSubsystem<UXunSaveSubsystem>() : nullptr)
	{
		SaveSubsystem->SaveStateToAutoSlot();
	}
	return true;
}

bool UXunGameInstanceSubsystem::IsPrologueBound() const
{
	return bPrologueBound;
}

FString UXunGameInstanceSubsystem::GetSelectedPresetName() const
{
	return SelectedPresetName;
}

EXunGender UXunGameInstanceSubsystem::GetSelectedGender() const
{
	return SelectedGender;
}

EOrigin UXunGameInstanceSubsystem::GetSelectedOrigin() const
{
	return SelectedOrigin;
}

EStarterSchool UXunGameInstanceSubsystem::GetSelectedStarterSchool() const
{
	return SelectedStarterSchool;
}

TArray<FName> UXunGameInstanceSubsystem::GetSelectedTalentIds() const
{
	return SelectedTalentIds;
}

int32 UXunGameInstanceSubsystem::GetSelectedHairstyleIndex() const
{
	return SelectedHairstyleIndex;
}

int32 UXunGameInstanceSubsystem::GetSelectedRobePaletteIndex() const
{
	return SelectedRobePaletteIndex;
}

int32 UXunGameInstanceSubsystem::GetSelectedGourdOrnamentIndex() const
{
	return SelectedGourdOrnamentIndex;
}

TArray<int32> UXunGameInstanceSubsystem::GetSelectedAttributePoints() const
{
	return SelectedAttributePoints;
}

void UXunGameInstanceSubsystem::SetShrineVisitedPreBind(bool bVisited)
{
	bShrineVisitedPreBind = bVisited;
}

bool UXunGameInstanceSubsystem::IsShrineVisitedPreBind() const
{
	return bShrineVisitedPreBind;
}

void UXunGameInstanceSubsystem::SetDemoCompleted(bool bCompleted)
{
	bDemoCompleted = bCompleted;
}

bool UXunGameInstanceSubsystem::IsDemoCompleted() const
{
	return bDemoCompleted;
}

void UXunGameInstanceSubsystem::SetDoubleJumpUnlocked(bool bUnlocked)
{
	bDoubleJumpUnlocked = bUnlocked;
}

bool UXunGameInstanceSubsystem::IsDoubleJumpUnlocked() const
{
	return bDoubleJumpUnlocked;
}

void UXunGameInstanceSubsystem::SetChapterId(int32 InChapterId)
{
	ChapterId = InChapterId;
}

int32 UXunGameInstanceSubsystem::GetChapterId() const
{
	return ChapterId;
}

void UXunGameInstanceSubsystem::SetSystemFavorability(int32 InFavorability)
{
	SystemFavorability = FMath::Clamp(InFavorability, SystemFavorabilityMin, SystemFavorabilityMax);
}

int32 UXunGameInstanceSubsystem::GetSystemFavorability() const
{
	return SystemFavorability;
}

void UXunGameInstanceSubsystem::ResetToNewGame()
{
	SelectedPresetName.Reset();
	SelectedGender = EXunGender::Male;
	SelectedOrigin = EOrigin::Villager;
	SelectedStarterSchool = EStarterSchool::SwordCultivator;
	SelectedTalentIds.Reset();
	SelectedHairstyleIndex = 0;
	SelectedRobePaletteIndex = 0;
	SelectedGourdOrnamentIndex = 0;
	SelectedAttributePoints.Reset();
	bPrologueBound = false;
	bShrineVisitedPreBind = false;
	bDemoCompleted = false;
	bDoubleJumpUnlocked = false;
	ChapterId = 0;
	SystemFavorability = SystemFavorabilityDefault;
}

void UXunGameInstanceSubsystem::CopyStateToSaveGame(UXunSaveGame* OutSaveGame) const
{
	if (!OutSaveGame)
	{
		return;
	}
	OutSaveGame->SaveVersion = UXunSaveGame::CurrentSaveVersion;
	OutSaveGame->SelectedPresetName = SelectedPresetName;
	OutSaveGame->Gender = SelectedGender;
	OutSaveGame->Origin = SelectedOrigin;
	OutSaveGame->StarterSchool = SelectedStarterSchool;
	OutSaveGame->TalentIds = SelectedTalentIds;
	OutSaveGame->HairstyleIndex = SelectedHairstyleIndex;
	OutSaveGame->RobePaletteIndex = SelectedRobePaletteIndex;
	OutSaveGame->GourdOrnamentIndex = SelectedGourdOrnamentIndex;
	OutSaveGame->AttributePoints = SelectedAttributePoints;
	OutSaveGame->bPrologueBound = bPrologueBound;
	OutSaveGame->bShrineVisitedPreBind = bShrineVisitedPreBind;
	OutSaveGame->bDemoCompleted = bDemoCompleted;
}

bool UXunGameInstanceSubsystem::ApplySaveGame(const UXunSaveGame* SaveGame)
{
	if (!SaveGame)
	{
		return false;
	}
	if (SaveGame->bPrologueBound && SaveGame->SelectedPresetName.IsEmpty())
	{
		return false;
	}
	if (!SaveGame->SelectedPresetName.IsEmpty() && !IsPresetNameForGender(SaveGame->SelectedPresetName, SaveGame->Gender))
	{
		return false;
	}
	SelectedPresetName = SaveGame->SelectedPresetName;
	SelectedGender = SaveGame->Gender;
	SelectedOrigin = SaveGame->Origin;
	SelectedStarterSchool = SaveGame->StarterSchool;
	if (SaveGame->SaveVersion >= 2)
	{
		SelectedTalentIds = SaveGame->TalentIds;
		SelectedHairstyleIndex = SaveGame->HairstyleIndex;
		SelectedRobePaletteIndex = SaveGame->RobePaletteIndex;
		SelectedGourdOrnamentIndex = SaveGame->GourdOrnamentIndex;
		SelectedAttributePoints = SaveGame->AttributePoints;
	}
	else
	{
		SelectedTalentIds.Reset();
		SelectedHairstyleIndex = 0;
		SelectedRobePaletteIndex = 0;
		SelectedGourdOrnamentIndex = 0;
		SelectedAttributePoints.Reset();
	}
	bPrologueBound = SaveGame->bPrologueBound;
	bShrineVisitedPreBind = SaveGame->bShrineVisitedPreBind;
	bDemoCompleted = SaveGame->bDemoCompleted;
	return true;
}
