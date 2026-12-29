// 模块：XunHeightBandLibrary 实现，计算身高分级与参考范围。
#include "Combat/XunHeightBandLibrary.h"

bool UXunHeightBandLibrary::ResolveHeightBandWorldRange(const FHeightBandRow& Band, float AttackerHeightCm, float SupportHeightCm, float& OutMinWorldHeightCm, float& OutMaxWorldHeightCm)
{
	if (Band.Reference == EHeightBandReference::AllHeight)
	{
		OutMinWorldHeightCm = TNumericLimits<float>::Lowest();
		OutMaxWorldHeightCm = TNumericLimits<float>::Max();
		return false;
	}
	const float BaseHeight = Band.Reference == EHeightBandReference::SupportHeight ? SupportHeightCm : AttackerHeightCm;
	const float HeightA = BaseHeight + Band.MinOffsetCm;
	const float HeightB = BaseHeight + Band.MaxOffsetCm;
	OutMinWorldHeightCm = FMath::Min(HeightA, HeightB);
	OutMaxWorldHeightCm = FMath::Max(HeightA, HeightB);
	return true;
}

bool UXunHeightBandLibrary::IsHeightBandOverlap(const FHeightBandRow& Band, float AttackerHeightCm, float SupportHeightCm, float TargetMinHeightCm, float TargetMaxHeightCm)
{
	if (Band.Reference == EHeightBandReference::AllHeight)
	{
		return true;
	}
	float BandMinHeightCm = 0.0f;
	float BandMaxHeightCm = 0.0f;
	ResolveHeightBandWorldRange(Band, AttackerHeightCm, SupportHeightCm, BandMinHeightCm, BandMaxHeightCm);
	const float TargetMin = FMath::Min(TargetMinHeightCm, TargetMaxHeightCm);
	const float TargetMax = FMath::Max(TargetMinHeightCm, TargetMaxHeightCm);
	return BandMinHeightCm <= TargetMax && TargetMin <= BandMaxHeightCm;
}

bool UXunHeightBandLibrary::IsHeightBandOverlapAtPoint(const FHeightBandRow& Band, float AttackerHeightCm, float SupportHeightCm, float TargetHeightCm)
{
	return IsHeightBandOverlap(Band, AttackerHeightCm, SupportHeightCm, TargetHeightCm, TargetHeightCm);
}
