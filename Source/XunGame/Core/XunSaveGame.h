// 模块：XunSaveGame，定义存档对象中保存的角色与进度字段。
#pragma once

#include "CoreMinimal.h"
#include "GameFramework/SaveGame.h"
#include "Core/XunTypes.h"
#include "XunSaveGame.generated.h"

UCLASS(BlueprintType)
class XUNGAME_API UXunSaveGame : public USaveGame
{
	GENERATED_BODY()

public:
	static constexpr int32 CurrentSaveVersion = 2;

	UXunSaveGame();

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Xun|Save")
	int32 SaveVersion = CurrentSaveVersion;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Xun|Save")
	FString SelectedPresetName;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Xun|Save")
	EXunGender Gender = EXunGender::Male;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Xun|Save")
	EOrigin Origin = EOrigin::Villager;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Xun|Save")
	EStarterSchool StarterSchool = EStarterSchool::SwordCultivator;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Xun|Save")
	TArray<FName> TalentIds;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Xun|Save")
	int32 HairstyleIndex = 0;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Xun|Save")
	int32 RobePaletteIndex = 0;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Xun|Save")
	int32 GourdOrnamentIndex = 0;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Xun|Save")
	TArray<int32> AttributePoints;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Xun|Save")
	bool bPrologueBound = false;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Xun|Save")
	bool bShrineVisitedPreBind = false;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Xun|Save")
	bool bDemoCompleted = false;
};
