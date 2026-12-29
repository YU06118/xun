// 模块：XunHeightBandLibrary，提供身高分级判定与查询的蓝图函数库。
#pragma once

#include "CoreMinimal.h"
#include "Core/XunTypes.h"
#include "Kismet/BlueprintFunctionLibrary.h"
#include "XunHeightBandLibrary.generated.h"

UCLASS()
class XUNGAME_API UXunHeightBandLibrary : public UBlueprintFunctionLibrary
{
	GENERATED_BODY()

public:
	UFUNCTION(BlueprintPure, Category = "Xun|Combat")
	static bool ResolveHeightBandWorldRange(const FHeightBandRow& Band, float AttackerHeightCm, float SupportHeightCm, float& OutMinWorldHeightCm, float& OutMaxWorldHeightCm);

	UFUNCTION(BlueprintPure, Category = "Xun|Combat")
	static bool IsHeightBandOverlap(const FHeightBandRow& Band, float AttackerHeightCm, float SupportHeightCm, float TargetMinHeightCm, float TargetMaxHeightCm);

	UFUNCTION(BlueprintPure, Category = "Xun|Combat")
	static bool IsHeightBandOverlapAtPoint(const FHeightBandRow& Band, float AttackerHeightCm, float SupportHeightCm, float TargetHeightCm);
};
