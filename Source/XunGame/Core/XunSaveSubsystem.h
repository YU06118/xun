// 模块：XunSaveSubsystem，管理手动/自动存档槽的保存与读取。
#pragma once

#include "CoreMinimal.h"
#include "Subsystems/GameInstanceSubsystem.h"
#include "XunSaveSubsystem.generated.h"

class UXunSaveGame;

UCLASS()
class XUNGAME_API UXunSaveSubsystem : public UGameInstanceSubsystem
{
	GENERATED_BODY()

public:
	static constexpr int32 ManualSlotCount = 5;
	static constexpr int32 AutoSlotCount = 1;
	static constexpr int32 PlayerUserIndex = 0;

	UFUNCTION(BlueprintPure, Category = "Xun|Save")
	FString GetManualSlotName(int32 SlotIndex) const;

	UFUNCTION(BlueprintPure, Category = "Xun|Save")
	FString GetAutoSlotName() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Save")
	bool IsValidManualSlotIndex(int32 SlotIndex) const;

	UFUNCTION(BlueprintPure, Category = "Xun|Save")
	bool DoesManualSlotExist(int32 SlotIndex) const;

	UFUNCTION(BlueprintPure, Category = "Xun|Save")
	bool DoesAutoSlotExist() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Save")
	bool SaveToManualSlot(int32 SlotIndex, UXunSaveGame* SaveObject);

	UFUNCTION(BlueprintCallable, Category = "Xun|Save")
	bool SaveToAutoSlot(UXunSaveGame* SaveObject);

	UFUNCTION(BlueprintCallable, Category = "Xun|Save")
	UXunSaveGame* LoadFromManualSlot(int32 SlotIndex);

	UFUNCTION(BlueprintCallable, Category = "Xun|Save")
	UXunSaveGame* LoadFromAutoSlot();

	UFUNCTION(BlueprintCallable, Category = "Xun|Save")
	bool DeleteManualSlot(int32 SlotIndex);

	UFUNCTION(BlueprintCallable, Category = "Xun|Save")
	bool DeleteAutoSlot();

	UFUNCTION(BlueprintCallable, Category = "Xun|Save")
	UXunSaveGame* CreateSaveGameSnapshot();

	UFUNCTION(BlueprintCallable, Category = "Xun|Save")
	bool SaveStateToManualSlot(int32 SlotIndex);

	UFUNCTION(BlueprintCallable, Category = "Xun|Save")
	bool SaveStateToAutoSlot();

	UFUNCTION(BlueprintCallable, Category = "Xun|Save")
	bool LoadStateFromManualSlot(int32 SlotIndex);

	UFUNCTION(BlueprintCallable, Category = "Xun|Save")
	bool LoadStateFromAutoSlot();

private:
	UXunSaveGame* LoadObjectFromSlot(const FString& SlotName) const;
	bool SaveObjectToSlot(const FString& SlotName, UXunSaveGame* SaveObject) const;
};
