// 模块：XunSaveSubsystem 实现，处理存档槽命名、保存、读取与校验。
#include "Core/XunSaveSubsystem.h"
#include "Core/XunGameInstanceSubsystem.h"
#include "Core/XunSaveGame.h"
#include "Engine/GameInstance.h"
#include "Kismet/GameplayStatics.h"

FString UXunSaveSubsystem::GetManualSlotName(int32 SlotIndex) const
{
	return FString::Printf(TEXT("XunManual%d"), SlotIndex);
}

FString UXunSaveSubsystem::GetAutoSlotName() const
{
	return TEXT("XunAuto");
}

bool UXunSaveSubsystem::IsValidManualSlotIndex(int32 SlotIndex) const
{
	return SlotIndex >= 0 && SlotIndex < ManualSlotCount;
}

bool UXunSaveSubsystem::DoesManualSlotExist(int32 SlotIndex) const
{
	if (!IsValidManualSlotIndex(SlotIndex))
	{
		return false;
	}
	return UGameplayStatics::DoesSaveGameExist(GetManualSlotName(SlotIndex), PlayerUserIndex);
}

bool UXunSaveSubsystem::DoesAutoSlotExist() const
{
	return UGameplayStatics::DoesSaveGameExist(GetAutoSlotName(), PlayerUserIndex);
}

bool UXunSaveSubsystem::SaveToManualSlot(int32 SlotIndex, UXunSaveGame* SaveObject)
{
	if (!IsValidManualSlotIndex(SlotIndex))
	{
		return false;
	}
	return SaveObjectToSlot(GetManualSlotName(SlotIndex), SaveObject);
}

bool UXunSaveSubsystem::SaveToAutoSlot(UXunSaveGame* SaveObject)
{
	return SaveObjectToSlot(GetAutoSlotName(), SaveObject);
}

UXunSaveGame* UXunSaveSubsystem::LoadFromManualSlot(int32 SlotIndex)
{
	if (!IsValidManualSlotIndex(SlotIndex))
	{
		return nullptr;
	}
	return LoadObjectFromSlot(GetManualSlotName(SlotIndex));
}

UXunSaveGame* UXunSaveSubsystem::LoadFromAutoSlot()
{
	return LoadObjectFromSlot(GetAutoSlotName());
}

bool UXunSaveSubsystem::DeleteManualSlot(int32 SlotIndex)
{
	if (!IsValidManualSlotIndex(SlotIndex))
	{
		return false;
	}
	return UGameplayStatics::DeleteGameInSlot(GetManualSlotName(SlotIndex), PlayerUserIndex);
}

bool UXunSaveSubsystem::DeleteAutoSlot()
{
	return UGameplayStatics::DeleteGameInSlot(GetAutoSlotName(), PlayerUserIndex);
}

UXunSaveGame* UXunSaveSubsystem::CreateSaveGameSnapshot()
{
	const UGameInstance* GameInstance = GetGameInstance();
	const UXunGameInstanceSubsystem* StateSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunGameInstanceSubsystem>() : nullptr;
	if (!StateSubsystem)
	{
		return nullptr;
	}
	UXunSaveGame* SaveObject = Cast<UXunSaveGame>(UGameplayStatics::CreateSaveGameObject(UXunSaveGame::StaticClass()));
	if (SaveObject)
	{
		StateSubsystem->CopyStateToSaveGame(SaveObject);
	}
	return SaveObject;
}

bool UXunSaveSubsystem::SaveStateToManualSlot(int32 SlotIndex)
{
	if (!IsValidManualSlotIndex(SlotIndex))
	{
		return false;
	}
	UXunSaveGame* Snapshot = CreateSaveGameSnapshot();
	return Snapshot && SaveToManualSlot(SlotIndex, Snapshot);
}

bool UXunSaveSubsystem::SaveStateToAutoSlot()
{
	UXunSaveGame* Snapshot = CreateSaveGameSnapshot();
	return Snapshot && SaveToAutoSlot(Snapshot);
}

bool UXunSaveSubsystem::LoadStateFromManualSlot(int32 SlotIndex)
{
	UXunSaveGame* SaveObject = LoadFromManualSlot(SlotIndex);
	if (!SaveObject)
	{
		return false;
	}
	UXunGameInstanceSubsystem* StateSubsystem = GetGameInstance() ? GetGameInstance()->GetSubsystem<UXunGameInstanceSubsystem>() : nullptr;
	return StateSubsystem && StateSubsystem->ApplySaveGame(SaveObject);
}

bool UXunSaveSubsystem::LoadStateFromAutoSlot()
{
	UXunSaveGame* SaveObject = LoadFromAutoSlot();
	if (!SaveObject)
	{
		return false;
	}
	UXunGameInstanceSubsystem* StateSubsystem = GetGameInstance() ? GetGameInstance()->GetSubsystem<UXunGameInstanceSubsystem>() : nullptr;
	return StateSubsystem && StateSubsystem->ApplySaveGame(SaveObject);
}

UXunSaveGame* UXunSaveSubsystem::LoadObjectFromSlot(const FString& SlotName) const
{
	return Cast<UXunSaveGame>(UGameplayStatics::LoadGameFromSlot(SlotName, PlayerUserIndex));
}

bool UXunSaveSubsystem::SaveObjectToSlot(const FString& SlotName, UXunSaveGame* SaveObject) const
{
	if (!SaveObject)
	{
		return false;
	}
	return UGameplayStatics::SaveGameToSlot(SaveObject, SlotName, PlayerUserIndex);
}
