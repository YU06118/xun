// 模块：战斗 HUD 绘制
#include "UI/XunCombatHUD.h"
#include "Character/XunPlayerCharacter.h"
#include "Character/XunStaminaComponent.h"
#include "Combat/XunEnemyHealthComponent.h"
#include "Combat/XunEnemyBase.h"
#include "Combat/XunBossBase.h"
#include "Combat/XunTrainingDummy.h"
#include "Core/XunDataSubsystem.h"
#include "Core/XunPlayerStatsComponent.h"
#include "Systems/XunWineSubsystem.h"
#include "Systems/XunGhostSubsystem.h"
#include "Systems/XunRuleSubsystem.h"
#include "Engine/Canvas.h"
#include "Engine/DataTable.h"
#include "Engine/Engine.h"
#include "Engine/Font.h"
#include "Engine/GameInstance.h"
#include "Engine/World.h"
#include "EngineUtils.h"
#include "Kismet/GameplayStatics.h"

static float HUDTextScale(float FontSize, float DpiScale)
{
	const float Scale = (FontSize * DpiScale) / 18.0f;
	return FMath::Abs(Scale - 1.0f) <= 0.25f ? 1.0f : Scale;
}

AXunCombatHUD::AXunCombatHUD()
{
	PrimaryActorTick.bCanEverTick = false;
}

void AXunCombatHUD::BeginPlay()
{
	Super::BeginPlay();
	LoadTokens();
	LastDrawTimeSeconds = GetWorld() ? GetWorld()->GetTimeSeconds() : 0.0f;
}

void AXunCombatHUD::LoadTokens()
{
	Tokens.Reset();
	const UGameInstance* GameInstance = GetGameInstance();
	const UXunDataSubsystem* DataSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunDataSubsystem>() : nullptr;
	if (!DataSubsystem)
	{
		UE_LOG(LogTemp, Warning, TEXT("[XunHUD] DataSubsystem missing, using defaults"));
		return;
	}
	const UDataTable* Table = DataSubsystem->GetTable(UXunDataSubsystem::TableKeyUIStyleTokens);
	if (!Table)
	{
		UE_LOG(LogTemp, Warning, TEXT("[XunHUD] DT_UIStyleTokens missing, using defaults"));
		return;
	}
	int32 LoadedCount = 0;
	for (const FName& RowName : Table->GetRowNames())
	{
		FUIStyleTokenRow Row;
		if (DataSubsystem->FindUIStyleTokenRow(RowName, Row))
		{
			Tokens.Add(RowName, FCString::Atof(*Row.Value));
			LoadedCount += 1;
		}
	}
	UE_LOG(LogTemp, Warning, TEXT("[XunHUD] style tokens loaded=%d"), LoadedCount);
}

float AXunCombatHUD::Token(FName Key, float Fallback) const
{
	const float* Found = Tokens.Find(Key);
	return Found ? *Found : Fallback;
}

bool AXunCombatHUD::IsDebugTextEnabled(const UObject* WorldContext)
{
	if (!GEngine || !WorldContext)
	{
		return false;
	}
	const UWorld* World = GEngine->GetWorldFromContextObject(WorldContext, EGetWorldErrorMode::ReturnNull);
	if (!World)
	{
		return false;
	}
	const AXunPlayerCharacter* Player = Cast<AXunPlayerCharacter>(UGameplayStatics::GetPlayerPawn(World, 0));
	return Player ? Player->IsDebugTextVisible() : false;
}

void AXunCombatHUD::DrawHUD()
{
	Super::DrawHUD();
	if (!Canvas)
	{
		return;
	}
	AXunPlayerCharacter* Player = Cast<AXunPlayerCharacter>(GetOwningPawn());
	if (!Player || Player->GetPrologueState() != EPrologueState::Bound)
	{
		Floats.Reset();
		return;
	}
	const float Now = GetWorld() ? GetWorld()->GetTimeSeconds() : 0.0f;
	const float DeltaSeconds = LastDrawTimeSeconds > 0.0f ? FMath::Clamp(Now - LastDrawTimeSeconds, 0.0f, 0.1f) : 0.0f;
	LastDrawTimeSeconds = Now;
	const float DpiScale = FMath::Clamp(Canvas->ClipY / 1080.0f, 0.5f, 2.5f);
	DrawPlayerVitals(Player, DpiScale);
	DrawPenaltyTag(DpiScale);
	DrawGuardStatus(Player, DpiScale);
	DrawRecoveryAndWine(DpiScale);
	DrawQuestTracker(DpiScale);
	DrawEnemyBars(DeltaSeconds, DpiScale);
	DrawEnemyBarsForEnemies(DeltaSeconds, DpiScale);
	DrawBossBar(DeltaSeconds, DpiScale);
	DrawDamageFloats(DeltaSeconds, DpiScale);
	if (Player->IsDead())
	{
		DrawDeathOverlay(DpiScale);
	}
}

void AXunCombatHUD::DrawBar(float X, float Y, float Width, float Height, float Ratio, const FLinearColor& FillColor, bool bDrawBorder)
{
	if (!Canvas)
	{
		return;
	}
	const float PX = FMath::RoundToFloat(X);
	const float PY = FMath::RoundToFloat(Y);
	const float PW = FMath::RoundToFloat(Width);
	const float PH = FMath::RoundToFloat(Height);
	if (bDrawBorder)
	{
		DrawRect(InkText, PX - 2.0f, PY - 2.0f, PW + 4.0f, PH + 4.0f);
	}
	DrawRect(PaperDim, PX, PY, PW, PH);
	const float FillWidth = FMath::RoundToFloat(PW * FMath::Clamp(Ratio, 0.0f, 1.0f));
	if (FillWidth > 0.0f)
	{
		DrawRect(FillColor, PX, PY, FillWidth, PH);
	}
}

void AXunCombatHUD::DrawOutlinedText(const FString& Text, const FVector2D& Position, const FLinearColor& Color, const FLinearColor& OutlineColor, float FontSize, float DpiScale)
{
	if (!Canvas || !GEngine)
	{
		return;
	}
	UFont* Font = GEngine->GetMediumFont();
	const float Scale = HUDTextScale(FontSize, DpiScale);
	const float OutlineWidth = FMath::Max(1.0f, Token(FName(TEXT("Float_OutlineWidth")), 2.0f) * DpiScale);
	const FLinearColor Outline = OutlineColor;
	DrawText(Text, Outline, Position.X - OutlineWidth, Position.Y, Font, Scale);
	DrawText(Text, Outline, Position.X + OutlineWidth, Position.Y, Font, Scale);
	DrawText(Text, Outline, Position.X, Position.Y - OutlineWidth, Font, Scale);
	DrawText(Text, Outline, Position.X, Position.Y + OutlineWidth, Font, Scale);
	DrawText(Text, Color, Position.X, Position.Y, Font, Scale);
}

FVector2D AXunCombatHUD::ProjectToScreen(const FVector& WorldLocation, bool& bOutVisible) const
{
	bOutVisible = false;
	if (!Canvas)
	{
		return FVector2D::ZeroVector;
	}
	const FVector Projected = Canvas->Project(WorldLocation);
	if (Projected.Z <= 0.0f)
	{
		return FVector2D::ZeroVector;
	}
	const FVector2D ScreenPosition(Projected.X, Projected.Y);
	if (ScreenPosition.X < 0.0f || ScreenPosition.Y < 0.0f || ScreenPosition.X > Canvas->ClipX || ScreenPosition.Y > Canvas->ClipY)
	{
		return ScreenPosition;
	}
	bOutVisible = true;
	return ScreenPosition;
}

void AXunCombatHUD::DrawPlayerVitals(AXunPlayerCharacter* Player, float DpiScale)
{
	if (!Player || Player->IsDead())
	{
		return;
	}
	UXunPlayerStatsComponent* Stats = Player->PlayerStatsComponent;
	UXunStaminaComponent* Stamina = Player->StaminaComponent;
	if (!Stats || !Stamina)
	{
		return;
	}
	const float OffsetX = Token(FName(TEXT("HUD_VitalsOffsetX")), 58.0f) * DpiScale;
	const float OffsetY = Token(FName(TEXT("HUD_VitalsOffsetY")), 43.0f) * DpiScale;
	const float BarWidth = Token(FName(TEXT("HUD_BarWidth")), 360.0f) * DpiScale;
	const float BarHeight = Token(FName(TEXT("HUD_BarHeight")), 18.0f) * DpiScale;
	const float BarGap = Token(FName(TEXT("HUD_BarGap")), 6.0f) * DpiScale;
	const float HealthRatio = Stats->GetHealthRatio();
	DrawRect(PaperBase, OffsetX - 8.0f, OffsetY - 8.0f, BarWidth + 16.0f, BarHeight * 3.0f + BarGap * 2.0f + 16.0f);
	DrawBar(OffsetX, OffsetY, BarWidth, BarHeight, HealthRatio, WineRed, true);
	const float HealthTextX = OffsetX + BarWidth + 10.0f * DpiScale;
	if (GEngine)
	{
		UFont* Font = GEngine->GetMediumFont();
		const float TextScale = HUDTextScale(18.0f, DpiScale);
		DrawText(FString::Printf(TEXT("%.0f/%.0f"), Stats->GetCurrentHealth(), Stats->GetMaxHealth()), InkText, HealthTextX, OffsetY - 1.0f * DpiScale, Font, TextScale);
	}
	if (HealthRatio <= LowHealthThreshold)
	{
		const float PulsePeriod = FMath::Max(0.1f, Token(FName(TEXT("HUD_LowHPPulsePeriod")), 1.2f));
		const float AlphaMin = Token(FName(TEXT("HUD_LowHPPulseAlphaMin")), 0.45f);
		const float TimeSeconds = GetWorld() ? GetWorld()->GetTimeSeconds() : 0.0f;
		const float Alpha = FMath::Lerp(AlphaMin, 1.0f, 0.5f + 0.5f * FMath::Sin(TimeSeconds * 2.0f * PI / PulsePeriod));
		const float FrameWidth = Token(FName(TEXT("HUD_LowHPFrameWidth")), 3.0f) * DpiScale;
		const FLinearColor FrameColor(CinnabarAccent.R, CinnabarAccent.G, CinnabarAccent.B, Alpha);
		DrawRect(FrameColor, OffsetX - FrameWidth, OffsetY - FrameWidth, BarWidth + FrameWidth * 2.0f, FrameWidth);
		DrawRect(FrameColor, OffsetX - FrameWidth, OffsetY + BarHeight, BarWidth + FrameWidth * 2.0f, FrameWidth);
		DrawRect(FrameColor, OffsetX - FrameWidth, OffsetY, FrameWidth, BarHeight);
		DrawRect(FrameColor, OffsetX + BarWidth, OffsetY, FrameWidth, BarHeight);
	}
	const float StaminaY = OffsetY + BarHeight + BarGap;
	const float StaminaRatio = Stamina->GetStaminaRatio();
	FLinearColor StaminaColor = FogGrey;
	if (Player->IsGuardBroken())
	{
		StaminaColor = WineRed;
	}
	else if (StaminaRatio < LowStaminaThreshold)
	{
		StaminaColor = WarmAmber;
	}
	DrawBar(OffsetX, StaminaY, BarWidth, BarHeight, StaminaRatio, StaminaColor, true);
	if (Stamina->GetRemainingRecoveryDelay() > 0.0f)
	{
		const float MaskOpacity = Token(FName(TEXT("HUD_StaminaDelayMaskOpacity")), 0.35f);
		const FLinearColor MaskColor(InkMuted.R, InkMuted.G, InkMuted.B, MaskOpacity);
		DrawRect(MaskColor, OffsetX + BarWidth * 0.7f, StaminaY, BarWidth * 0.3f, BarHeight);
	}
	if (StaminaRatio < LowStaminaThreshold)
	{
		const float TailWidth = Token(FName(TEXT("HUD_LowStaminaTailWidth")), 6.0f) * DpiScale;
		DrawRect(CinnabarAccent, OffsetX + BarWidth - TailWidth, StaminaY, TailWidth, BarHeight);
	}
	if (GEngine)
	{
		UFont* Font = GEngine->GetMediumFont();
		const float TextScale = HUDTextScale(18.0f, DpiScale);
		DrawText(FString::Printf(TEXT("%.0f/%.0f"), Stamina->GetCurrentStamina(), Stamina->GetMaxStamina()), InkText, HealthTextX, StaminaY - 1.0f * DpiScale, Font, TextScale);
		const FString WarningText = Player->IsGuardBroken() ? FString(TEXT("破防")) : (StaminaRatio < LowStaminaThreshold ? FString(TEXT("精力不足")) : (Stamina->GetRemainingRecoveryDelay() > 0.0f ? FString(TEXT("回气中")) : FString()));
		if (!WarningText.IsEmpty())
		{
			const float TagScale = HUDTextScale(18.0f, DpiScale);
			float TextWidth = 0.0f;
			float TextHeight = 0.0f;
			GetTextSize(WarningText, TextWidth, TextHeight, Font, TagScale);
			const float TagX = OffsetX + BarWidth - TextWidth;
			const float TagY = OffsetY - TextHeight - 8.0f * DpiScale;
			DrawRect(PaperBase, FMath::RoundToFloat(TagX - 6.0f * DpiScale), FMath::RoundToFloat(TagY - 6.0f * DpiScale), FMath::RoundToFloat(TextWidth + 12.0f * DpiScale), FMath::RoundToFloat(TextHeight + 6.0f * DpiScale));
			DrawText(WarningText, InkText, FMath::RoundToFloat(TagX), FMath::RoundToFloat(TagY), Font, TagScale);
		}
	}
	const float SpiritY = StaminaY + BarHeight + BarGap;
	const float SpiritRatio = Stats->GetSpiritRatio();
	DrawBar(OffsetX, SpiritY, BarWidth, BarHeight, SpiritRatio, SkyCold, true);
	if (GEngine)
	{
		UFont* Font = GEngine->GetMediumFont();
		const float TextScale = HUDTextScale(18.0f, DpiScale);
		DrawText(FString::Printf(TEXT("%.0f/%.0f"), Stats->GetCurrentSpirit(), Stats->GetMaxSpirit()), InkText, HealthTextX, SpiritY - 1.0f * DpiScale, Font, TextScale);
	}
}

void AXunCombatHUD::DrawGuardStatus(AXunPlayerCharacter* Player, float DpiScale)
{
	if (!Player || Player->IsDead() || !GEngine)
	{
		return;
	}
	FString Label;
	bool bDangerTag = false;
	const EXunCombatStatusTag Tag = Player->GetCombatStatusTag();
	if (Player->IsGuardBroken())
	{
		Label = TEXT("破防");
		bDangerTag = true;
	}
	else if (Tag == EXunCombatStatusTag::Parry)
	{
		Label = TEXT("弹刀");
	}
	else if (Tag == EXunCombatStatusTag::Invulnerable)
	{
		Label = TEXT("无敌闪避");
	}
	else if (Tag == EXunCombatStatusTag::Blocking || Player->IsBlocking())
	{
		Label = TEXT("格挡");
	}
	if (Label.IsEmpty())
	{
		return;
	}
	const float OffsetX = Token(FName(TEXT("HUD_VitalsOffsetX")), 58.0f) * DpiScale;
	const float OffsetY = Token(FName(TEXT("HUD_GuardStatusOffsetY")), 205.0f) * DpiScale;
	const float TagHeight = Token(FName(TEXT("HUD_StatusTagHeight")), 26.0f) * DpiScale;
	const float FontSize = Token(FName(TEXT("HUD_StatusTagFontSize")), 22.0f) * DpiScale;
	UFont* Font = GEngine->GetMediumFont();
	const float TextScale = HUDTextScale(FontSize, 1.0f);
	float TextWidth = 0.0f;
	float TextHeight = 0.0f;
	GetTextSize(Label, TextWidth, TextHeight, Font, TextScale);
	const float TagWidth = TextWidth + 24.0f * DpiScale;
	const FLinearColor TagFill = bDangerTag ? WineRed : PaperBase;
	const FLinearColor TextColor = bDangerTag ? OnAccentText : InkText;
	DrawRect(InkText, OffsetX - 2.0f, OffsetY - 2.0f, TagWidth + 4.0f, TagHeight + 4.0f);
	DrawRect(TagFill, OffsetX, OffsetY, TagWidth, TagHeight);
	DrawText(Label, TextColor, OffsetX + 12.0f * DpiScale, OffsetY + (TagHeight - TextHeight) * 0.5f, Font, TextScale);
}

void AXunCombatHUD::DrawRecoveryAndWine(float DpiScale)
{
	if (!Canvas || !GEngine)
	{
		return;
	}
	const UGameInstance* GameInstance = GetGameInstance();
	const UXunWineSubsystem* Wine = GameInstance ? GameInstance->GetSubsystem<UXunWineSubsystem>() : nullptr;
	const UXunGhostSubsystem* Ghost = GameInstance ? GameInstance->GetSubsystem<UXunGhostSubsystem>() : nullptr;
	const UXunDataSubsystem* DataSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunDataSubsystem>() : nullptr;
	const float MarginX = FMath::Min(58.0f * DpiScale, Canvas->ClipX * 0.03f);
	const float PanelWidth = FMath::Min(420.0f * DpiScale, Canvas->ClipX * 0.19f);
	const float PanelX = MarginX;
	const float BaseY = Canvas->ClipY * 0.64f;
	const float SlotSize = FMath::Max(10.0f, FMath::Min(22.0f * DpiScale, PanelWidth * 0.16f));
	const float SlotGap = FMath::Max(4.0f, 6.0f * DpiScale);
	const int32 RecoveryMax = Ghost ? FMath::Max(0, Ghost->GetMaxRecovery()) : 0;
	const int32 RecoveryLevel = Ghost && RecoveryMax > 0 ? FMath::Clamp(Ghost->GetRecoveryLevel(), 0, RecoveryMax) : 0;
	const int32 SlotCount = RecoveryMax > 0 ? FMath::Max(3, RecoveryMax) : 3;
	UFont* Font = GEngine->GetMediumFont();
	const float LabelScale = HUDTextScale(18.0f, DpiScale);
	const float ValueScale = HUDTextScale(20.0f, DpiScale);
	float LabelWidth = 0.0f;
	float LabelHeight = 0.0f;
	GetTextSize(TEXT("复苏"), LabelWidth, LabelHeight, Font, LabelScale);
	const float RowY = BaseY;
	DrawRect(PaperBase, PanelX - 6.0f * DpiScale, RowY - 4.0f * DpiScale, PanelWidth + 12.0f * DpiScale, SlotSize + LabelHeight + 24.0f * DpiScale);
	DrawRect(InkText, PanelX - 6.0f * DpiScale, RowY - 4.0f * DpiScale, PanelWidth + 12.0f * DpiScale, 2.0f * DpiScale);
	DrawText(TEXT("复苏"), InkText, PanelX, RowY, Font, LabelScale);
	const float SlotsX = PanelX + LabelWidth + 10.0f * DpiScale;
	for (int32 Index = 0; Index < SlotCount; ++Index)
	{
		const float X = SlotsX + Index * (SlotSize + SlotGap);
		if (X + SlotSize > PanelX + PanelWidth)
		{
			break;
		}
		const bool bFilled = RecoveryMax > 0 && Index < RecoveryLevel;
		DrawRect(InkText, X - 2.0f * DpiScale, RowY - 2.0f * DpiScale, SlotSize + 4.0f * DpiScale, SlotSize + 4.0f * DpiScale);
		DrawRect(bFilled ? WineRed : PaperDim, X, RowY, SlotSize, SlotSize);
	}
	const float GourdY = RowY + SlotSize + 10.0f * DpiScale;
	const float GourdSize = FMath::Max(18.0f, FMath::Min(40.0f * DpiScale, PanelWidth * 0.28f));
	DrawRect(InkText, PanelX - 2.0f * DpiScale, GourdY - 2.0f * DpiScale, GourdSize + 4.0f * DpiScale, GourdSize + 4.0f * DpiScale);
	DrawRect(WarmAmber, PanelX, GourdY, GourdSize, GourdSize);
	DrawRect(PaperBase, PanelX + GourdSize * 0.25f, GourdY + GourdSize * 0.12f, GourdSize * 0.5f, GourdSize * 0.76f);
	DrawRect(InkText, PanelX + GourdSize * 0.42f, GourdY + GourdSize * 0.12f, GourdSize * 0.16f, GourdSize * 0.76f);
	const float InfoX = PanelX + GourdSize + 12.0f * DpiScale;
	const float Drunkenness = Wine ? Wine->GetDrunkenness() : 0.0f;
	FString TierName = Wine ? Wine->GetDrunkennessTierName() : FString();
	if (TierName.IsEmpty())
	{
		TierName = TEXT("清醒");
	}
	DrawText(FString::Printf(TEXT("%s %.0f"), *TierName, Drunkenness), InkText, InfoX, GourdY, Font, ValueScale);
	if (Wine && Wine->IsSuperArmorActive())
	{
		const FString ArmorText = FString::Printf(TEXT("霸体 %.1fs"), Wine->GetSuperArmorTimeRemaining());
		const float ArmorY = GourdY + GourdSize * 0.55f;
		float ArmorWidth = 0.0f;
		float ArmorHeight = 0.0f;
		GetTextSize(ArmorText, ArmorWidth, ArmorHeight, Font, LabelScale);
		DrawRect(WineRed, InfoX - 4.0f * DpiScale, ArmorY - 2.0f * DpiScale, ArmorWidth + 8.0f * DpiScale, ArmorHeight + 4.0f * DpiScale);
		DrawText(ArmorText, OnAccentText, InfoX, ArmorY, Font, LabelScale);
	}
	const float SlotY = GourdY + GourdSize + 10.0f * DpiScale;
	const float QuickSlotGap = FMath::Max(5.0f, 8.0f * DpiScale);
	const float CellPadX = FMath::Max(4.0f, 6.0f * DpiScale);
	const float CellPadY = FMath::Max(4.0f, 6.0f * DpiScale);
	const float CellHeight = FMath::Max(26.0f, 48.0f * DpiScale);
	const float CellWidth = (PanelWidth - 3.0f * QuickSlotGap) * 0.25f;
	const float WineNameScale = HUDTextScale(16.0f, DpiScale);
	for (int32 SlotIndex = 0; SlotIndex < 4; ++SlotIndex)
	{
		const float X = PanelX + SlotIndex * (CellWidth + QuickSlotGap);
		const FName WineId = Wine ? Wine->GetQuickSlotWineId(SlotIndex) : NAME_None;
		const int32 Count = Wine ? Wine->GetQuickSlotCount(SlotIndex) : 0;
		FString WineName = TEXT("空");
		if (DataSubsystem && !WineId.IsNone())
		{
			FWineRow WineRow;
			if (DataSubsystem->FindWineRow(WineId, WineRow))
			{
				WineName = WineRow.DisplayName;
			}
		}
		const FString CountText = FString::Printf(TEXT("x%d"), Count);
		float CountWidth = 0.0f;
		float CountHeight = 0.0f;
		GetTextSize(CountText, CountWidth, CountHeight, Font, LabelScale);
		float WineNameWidth = 0.0f;
		float WineNameHeight = 0.0f;
		GetTextSize(WineName, WineNameWidth, WineNameHeight, Font, WineNameScale);
		const float TopY = SlotY + CellPadY;
		const float BottomY = FMath::Max(TopY + CountHeight + 2.0f * DpiScale, SlotY + CellHeight - CellPadY - WineNameHeight);
		const float NameX = X + FMath::Min(CellPadX, FMath::Max(0.0f, CellWidth - WineNameWidth - CellPadX));
		DrawRect(InkText, X - 2.0f * DpiScale, SlotY - 2.0f * DpiScale, CellWidth + 4.0f * DpiScale, CellHeight + 4.0f * DpiScale);
		DrawRect(PaperBase, X, SlotY, CellWidth, CellHeight);
		DrawText(FString::Printf(TEXT("%d"), SlotIndex + 1), InkText, X + CellPadX, TopY, Font, LabelScale);
		DrawText(CountText, InkText, X + CellWidth - CountWidth - CellPadX, TopY, Font, LabelScale);
		DrawText(WineName, InkText, NameX, BottomY, Font, WineNameScale);
	}
}

void AXunCombatHUD::DrawQuestTracker(float DpiScale)
{
	if (!Canvas || !GEngine)
	{
		return;
	}
	const float MarginX = FMath::Min(58.0f * DpiScale, Canvas->ClipX * 0.03f);
	const float PanelWidth = FMath::Min(380.0f * DpiScale, Canvas->ClipX * 0.18f);
	const float PanelX = Canvas->ClipX - PanelWidth - MarginX;
	const float PanelY = FMath::Min(43.0f * DpiScale, Canvas->ClipY * 0.04f);
	const float TitleScale = HUDTextScale(22.0f, DpiScale);
	const float BodyScale = HUDTextScale(18.0f, DpiScale);
	UFont* Font = GEngine->GetMediumFont();
	const TArray<FString> Lines = { TEXT("当前追踪"), TEXT("第一章 · 荒村假人"), TEXT("进村寻陈老栓"), TEXT("留意告示板 R1-01") };
	float LineHeight = 0.0f;
	for (int32 Index = 0; Index < Lines.Num(); ++Index)
	{
		float Width = 0.0f;
		float Height = 0.0f;
		GetTextSize(Lines[Index], Width, Height, Font, Index == 0 ? TitleScale : BodyScale);
		LineHeight = FMath::Max(LineHeight, Height);
	}
	const float Pad = 8.0f * DpiScale;
	const float LineGap = 6.0f * DpiScale;
	const float PanelHeight = Pad * 2.0f + Lines.Num() * (LineHeight + LineGap);
	DrawRect(InkText, PanelX - 2.0f * DpiScale, PanelY - 2.0f * DpiScale, PanelWidth + 4.0f * DpiScale, PanelHeight + 4.0f * DpiScale);
	DrawRect(PaperBase, PanelX, PanelY, PanelWidth, PanelHeight);
	DrawRect(CinnabarAccent, PanelX, PanelY, PanelWidth, 3.0f * DpiScale);
	for (int32 Index = 0; Index < Lines.Num(); ++Index)
	{
		const float Scale = Index == 0 ? TitleScale : BodyScale;
		DrawText(Lines[Index], Index == 0 ? InkText : InkMuted, PanelX + Pad, PanelY + Pad + Index * (LineHeight + LineGap), Font, Scale);
	}
}

void AXunCombatHUD::DrawEnemyBars(float DeltaSeconds, float DpiScale)
{
	UWorld* World = GetWorld();
	if (!World || !Canvas)
	{
		return;
	}
	const float BarWidth = Token(FName(TEXT("HUD_EnemyBarWidth")), 240.0f) * DpiScale;
	const float BarHeight = Token(FName(TEXT("HUD_EnemyBarHeight")), 22.0f) * DpiScale;
	const float OffsetY = Token(FName(TEXT("HUD_EnemyBarOffsetY")), -40.0f) * DpiScale;
	const float DelayHold = Token(FName(TEXT("HUD_EnemyDelayHold")), 0.45f);
	const float DelayShrink = FMath::Max(0.01f, Token(FName(TEXT("HUD_EnemyDelayShrink")), 0.35f));
	const FVector PlayerLocation = GetOwningPawn() ? GetOwningPawn()->GetActorLocation() : FVector::ZeroVector;
	for (TActorIterator<AXunTrainingDummy> It(World); It; ++It)
	{
		AXunTrainingDummy* Dummy = *It;
		if (!Dummy)
		{
			continue;
		}
		UXunEnemyHealthComponent* Health = Dummy->GetHealthComponent();
		if (!Health)
		{
			continue;
		}
		if (FVector::Dist(PlayerLocation, Dummy->GetActorLocation()) > EnemyBarMaxDistanceCm)
		{
			continue;
		}
		bool bVisible = false;
		const FVector2D HeadScreen = ProjectToScreen(Dummy->GetActorLocation() + FVector(0.0f, 0.0f, 140.0f), bVisible);
		if (!bVisible)
		{
			continue;
		}
		const float Ratio = Health->GetHealthRatio();
		FEnemyBarState& State = EnemyBarStates.FindOrAdd(Dummy);
		if (Ratio < State.TargetRatio)
		{
			State.TargetRatio = Ratio;
			State.DelayTimer = 0.0f;
			State.ShrinkStartRatio = State.DisplayedRatio;
			State.bShrinking = false;
		}
		else if (Ratio > State.TargetRatio)
		{
			State.TargetRatio = Ratio;
			State.DisplayedRatio = Ratio;
			State.bShrinking = false;
			State.DelayTimer = 0.0f;
		}
		if (State.DisplayedRatio > State.TargetRatio)
		{
			State.DelayTimer += DeltaSeconds;
			if (State.DelayTimer >= DelayHold)
			{
				State.bShrinking = true;
			}
			if (State.bShrinking)
			{
				const float ShrinkSpeed = FMath::Max(0.05f, State.ShrinkStartRatio - State.TargetRatio) / DelayShrink;
				State.DisplayedRatio = FMath::Max(State.TargetRatio, State.DisplayedRatio - DeltaSeconds * ShrinkSpeed);
			}
		}
		const float BarX = HeadScreen.X - BarWidth * 0.5f;
		const float BarY = HeadScreen.Y + OffsetY;
		const float BorderWidth = FMath::Max(2.0f, 2.0f * DpiScale);
		const float DelayWidth = BarWidth * FMath::Clamp(State.DisplayedRatio, 0.0f, 1.0f);
		const float CurrentWidth = BarWidth * FMath::Clamp(Ratio, 0.0f, 1.0f);
		DrawRect(InkText, BarX - BorderWidth, BarY - BorderWidth, BarWidth + BorderWidth * 2.0f, BarHeight + BorderWidth * 2.0f);
		DrawRect(PaperBase, BarX, BarY, BarWidth, BarHeight);
		if (DelayWidth > 0.0f)
		{
			DrawRect(CinnabarAccent, BarX, BarY, DelayWidth, BarHeight);
		}
		if (CurrentWidth > 0.0f)
		{
			DrawRect(WineRed, BarX, BarY, CurrentWidth, BarHeight);
		}
		if (GEngine)
		{
			UFont* Font = GEngine->GetMediumFont();
			const float TextScale = HUDTextScale(18.0f, DpiScale);
			const FString EnemyName = !Health->GetDisplayName().IsEmpty() ? Health->GetDisplayName() : (Health->GetResolvedMonsterRowName().IsNone() ? Dummy->GetName() : Health->GetResolvedMonsterRowName().ToString());
			float TextWidth = 0.0f;
			float TextHeight = 0.0f;
			GetTextSize(EnemyName, TextWidth, TextHeight, Font, TextScale);
			DrawRect(PaperBase, BarX + BarWidth * 0.5f - TextWidth * 0.5f - 4.0f, BarY - TextHeight - 6.0f * DpiScale, TextWidth + 8.0f, TextHeight + 4.0f);
			DrawText(EnemyName, InkText, BarX + BarWidth * 0.5f - TextWidth * 0.5f, BarY - TextHeight - 4.0f * DpiScale, Font, TextScale);
		}
	}
}

void AXunCombatHUD::DrawDamageFloats(float DeltaSeconds, float DpiScale)
{
	AXunPlayerCharacter* Player = Cast<AXunPlayerCharacter>(GetOwningPawn());
	if (Player)
	{
		TArray<FXunDamageFloatEvent> Events;
		if (Player->ConsumeDamageFloats(Events))
		{
			for (const FXunDamageFloatEvent& Event : Events)
			{
				bool bVisible = false;
				const FVector2D ScreenPosition = ProjectToScreen(Event.WorldLocation, bVisible);
				if (!bVisible)
				{
					continue;
				}
				FHUDFloat Float;
				Float.SpawnScreen = ScreenPosition + FVector2D(FMath::FRandRange(-18.0f, 18.0f) * DpiScale, 0.0f);
				Float.Text = Event.Text;
				Float.OutlineColor = PaperBase;
				switch (Event.Style)
				{
				case EXunDamageFloatStyle::Heavy:
					Float.Color = CinnabarAccent;
					Float.Size = Token(FName(TEXT("Float_HeavyFontSize")), 32.0f);
					Float.Life = Token(FName(TEXT("Float_HeavyLifetime")), 1.0f);
					break;
				case EXunDamageFloatStyle::GuardBreak:
					Float.Color = WineRed;
					Float.Size = Token(FName(TEXT("Float_GuardBreakFontSize")), 34.0f);
					Float.Life = Token(FName(TEXT("Float_HeavyLifetime")), 1.0f);
					break;
				case EXunDamageFloatStyle::Dodge:
					Float.Color = InkText;
					Float.OutlineColor = WarmAmber;
					Float.Size = Token(FName(TEXT("Float_DodgeFontSize")), 20.0f);
					Float.Life = 0.6f;
					break;
				case EXunDamageFloatStyle::Block:
					Float.Color = SkyCold;
					Float.Size = Token(FName(TEXT("Float_LightFontSize")), 26.0f);
					Float.Life = 0.7f;
					break;
				default:
					Float.Color = InkText;
					Float.Size = Token(FName(TEXT("Float_LightFontSize")), 26.0f);
					Float.Life = Token(FName(TEXT("Float_LightLifetime")), 0.8f);
					break;
				}
				Float.RiseDistance = Token(FName(TEXT("Float_RiseDistance")), 40.0f);
				Floats.Add(Float);
			}
		}
	}
	const int32 MaxConcurrent = FMath::Max(1, static_cast<int32>(Token(FName(TEXT("Float_MaxConcurrent")), 12.0f)));
	while (Floats.Num() > MaxConcurrent)
	{
		Floats.RemoveAt(0);
	}
	for (int32 Index = Floats.Num() - 1; Index >= 0; --Index)
	{
		FHUDFloat& Float = Floats[Index];
		Float.Age += DeltaSeconds;
		if (Float.Age >= Float.Life)
		{
			Floats.RemoveAt(Index);
			continue;
		}
		const float Progress = Float.Life > 0.0f ? Float.Age / Float.Life : 1.0f;
		const float OffsetY = -Float.RiseDistance * DpiScale * Progress;
		const float FadeStart = FMath::Max(0.0f, Float.Life - 0.25f);
		const float Alpha = Float.Age > FadeStart ? FMath::Clamp((Float.Life - Float.Age) / 0.25f, 0.0f, 1.0f) : 1.0f;
		const FLinearColor Color(Float.Color.R, Float.Color.G, Float.Color.B, Alpha);
		const FLinearColor Outline(Float.OutlineColor.R, Float.OutlineColor.G, Float.OutlineColor.B, Alpha);
		DrawOutlinedText(Float.Text, FVector2D(Float.SpawnScreen.X, Float.SpawnScreen.Y + OffsetY), Color, Outline, Float.Size, DpiScale);
	}
}

void AXunCombatHUD::DrawEnemyBarsForEnemies(float DeltaSeconds, float DpiScale)
{
	UWorld* World = GetWorld();
	if (!World || !Canvas)
	{
		return;
	}
	const float BarWidth = Token(FName(TEXT("HUD_EnemyBarWidth")), 240.0f) * DpiScale;
	const float BarHeight = Token(FName(TEXT("HUD_EnemyBarHeight")), 22.0f) * DpiScale;
	const float OffsetY = Token(FName(TEXT("HUD_EnemyBarOffsetY")), -40.0f) * DpiScale;
	const float DelayHold = Token(FName(TEXT("HUD_EnemyDelayHold")), 0.45f);
	const float DelayShrink = FMath::Max(0.01f, Token(FName(TEXT("HUD_EnemyDelayShrink")), 0.35f));
	const FVector PlayerLocation = GetOwningPawn() ? GetOwningPawn()->GetActorLocation() : FVector::ZeroVector;
	for (TActorIterator<AXunEnemyBase> It(World); It; ++It)
	{
		AXunEnemyBase* Enemy = *It;
		if (!Enemy || Cast<AXunBossBase>(Enemy))
		{
			continue;
		}
		UXunEnemyHealthComponent* Health = Enemy->GetHealthComponent();
		if (!Health || Health->IsDead())
		{
			continue;
		}
		if (FVector::Dist(PlayerLocation, Enemy->GetActorLocation()) > EnemyBarMaxDistanceCm)
		{
			continue;
		}
		bool bVisible = false;
		const FVector2D HeadScreen = ProjectToScreen(Enemy->GetActorLocation() + FVector(0.0f, 0.0f, 190.0f), bVisible);
		if (!bVisible)
		{
			continue;
		}
		const float Ratio = Health->GetHealthRatio();
		FEnemyBarState& State = EnemyBarStates.FindOrAdd(Enemy);
		if (Ratio < State.TargetRatio)
		{
			State.TargetRatio = Ratio;
			State.DelayTimer = 0.0f;
			State.ShrinkStartRatio = State.DisplayedRatio;
			State.bShrinking = false;
		}
		else if (Ratio > State.TargetRatio)
		{
			State.TargetRatio = Ratio;
			State.DisplayedRatio = Ratio;
			State.bShrinking = false;
			State.DelayTimer = 0.0f;
		}
		if (State.DisplayedRatio > State.TargetRatio)
		{
			State.DelayTimer += DeltaSeconds;
			if (State.DelayTimer >= DelayHold)
			{
				State.bShrinking = true;
			}
			if (State.bShrinking)
			{
				const float ShrinkSpeed = FMath::Max(0.05f, State.ShrinkStartRatio - State.TargetRatio) / DelayShrink;
				State.DisplayedRatio = FMath::Max(State.TargetRatio, State.DisplayedRatio - DeltaSeconds * ShrinkSpeed);
			}
		}
		const float BarX = HeadScreen.X - BarWidth * 0.5f;
		const float BarY = HeadScreen.Y + OffsetY;
		const float BorderWidth = FMath::Max(2.0f, 2.0f * DpiScale);
		const float DelayWidth = BarWidth * FMath::Clamp(State.DisplayedRatio, 0.0f, 1.0f);
		const float CurrentWidth = BarWidth * FMath::Clamp(Ratio, 0.0f, 1.0f);
		DrawRect(InkText, BarX - BorderWidth, BarY - BorderWidth, BarWidth + BorderWidth * 2.0f, BarHeight + BorderWidth * 2.0f);
		DrawRect(PaperBase, BarX, BarY, BarWidth, BarHeight);
		if (DelayWidth > 0.0f)
		{
			DrawRect(CinnabarAccent, BarX, BarY, DelayWidth, BarHeight);
		}
		if (CurrentWidth > 0.0f)
		{
			DrawRect(WineRed, BarX, BarY, CurrentWidth, BarHeight);
		}
		if (GEngine)
		{
			UFont* Font = GEngine->GetMediumFont();
			const float TextScale = HUDTextScale(18.0f, DpiScale);
			const FString EnemyName = !Health->GetDisplayName().IsEmpty() ? Health->GetDisplayName() : Enemy->GetName();
			float TextWidth = 0.0f;
			float TextHeight = 0.0f;
			GetTextSize(EnemyName, TextWidth, TextHeight, Font, TextScale);
			DrawRect(PaperBase, BarX + BarWidth * 0.5f - TextWidth * 0.5f - 4.0f, BarY - TextHeight - 6.0f * DpiScale, TextWidth + 8.0f, TextHeight + 4.0f);
			DrawText(EnemyName, InkText, BarX + BarWidth * 0.5f - TextWidth * 0.5f, BarY - TextHeight - 4.0f * DpiScale, Font, TextScale);
		}
	}
}

void AXunCombatHUD::DrawBossBar(float DeltaSeconds, float DpiScale)
{
	UWorld* World = GetWorld();
	if (!World || !Canvas || !GEngine)
	{
		return;
	}
	AXunPlayerCharacter* Player = Cast<AXunPlayerCharacter>(GetOwningPawn());
	for (TActorIterator<AXunBossBase> It(World); It; ++It)
	{
		AXunBossBase* Boss = *It;
		if (!Boss)
		{
			continue;
		}
		UXunEnemyHealthComponent* Health = Boss->GetHealthComponent();
		if (!Health || Health->IsDead())
		{
			continue;
		}
		const bool bNear = Player && FVector::Dist(Player->GetActorLocation(), Boss->GetActorLocation()) <= EnemyBarMaxDistanceCm;
		if (!Boss->IsBossEngaged() && !bNear)
		{
			continue;
		}
		const float Ratio = Health->GetHealthRatio();
		FEnemyBarState& State = EnemyBarStates.FindOrAdd(Boss);
		const float DelayHold = Token(FName(TEXT("HUD_EnemyDelayHold")), 0.45f);
		const float DelayShrink = FMath::Max(0.01f, Token(FName(TEXT("HUD_EnemyDelayShrink")), 0.35f));
		if (Ratio < State.TargetRatio)
		{
			State.TargetRatio = Ratio;
			State.DelayTimer = 0.0f;
			State.ShrinkStartRatio = State.DisplayedRatio;
			State.bShrinking = false;
		}
		else if (Ratio > State.TargetRatio)
		{
			State.TargetRatio = Ratio;
			State.DisplayedRatio = Ratio;
			State.bShrinking = false;
			State.DelayTimer = 0.0f;
		}
		if (State.DisplayedRatio > State.TargetRatio)
		{
			State.DelayTimer += DeltaSeconds;
			if (State.DelayTimer >= DelayHold)
			{
				State.bShrinking = true;
			}
			if (State.bShrinking)
			{
				const float ShrinkSpeed = FMath::Max(0.05f, State.ShrinkStartRatio - State.TargetRatio) / DelayShrink;
				State.DisplayedRatio = FMath::Max(State.TargetRatio, State.DisplayedRatio - DeltaSeconds * ShrinkSpeed);
			}
		}
		const float BarWidth = FMath::Min(Token(FName(TEXT("HUD_BossBarWidth")), 860.0f) * DpiScale, Canvas->ClipX * 0.60f);
		const float BarHeight = Token(FName(TEXT("HUD_BossBarHeight")), 30.0f) * DpiScale;
		const float BarX = Canvas->ClipX * 0.5f - BarWidth * 0.5f;
		const float BarY = Canvas->ClipY * 0.92f - BarHeight;
		const float BorderWidth = FMath::Max(2.0f, 2.0f * DpiScale);
		const float CurrentWidth = BarWidth * FMath::Clamp(Ratio, 0.0f, 1.0f);
		const float DelayWidth = BarWidth * FMath::Clamp(State.DisplayedRatio, 0.0f, 1.0f);
		DrawRect(InkText, BarX - BorderWidth, BarY - BorderWidth, BarWidth + BorderWidth * 2.0f, BarHeight + BorderWidth * 2.0f);
		DrawRect(PaperBase, BarX, BarY, BarWidth, BarHeight);
		if (DelayWidth > 0.0f)
		{
			DrawRect(CinnabarAccent, BarX, BarY, DelayWidth, BarHeight);
		}
		if (CurrentWidth > 0.0f)
		{
			DrawRect(WineRed, BarX, BarY, CurrentWidth, BarHeight);
		}
		const float FlashTime = Boss->GetPhaseChangeFlashTimeLeft();
		const bool bFlashing = FlashTime > 0.0f;
		const FLinearColor TickColor = bFlashing ? CinnabarAccent : InkText;
		const float TickWidth = FMath::Max(2.0f, 2.0f * DpiScale);
		const float TickBackingWidth = FMath::Max(6.0f, 5.0f * DpiScale);
		const float Phase2TickX = BarX + BarWidth * Boss->GetPhase2Threshold();
		const float Phase3TickX = BarX + BarWidth * Boss->GetPhase3Threshold();
		DrawRect(PaperBase, Phase2TickX - TickBackingWidth * 0.5f, BarY - BorderWidth, TickBackingWidth, BarHeight + BorderWidth * 2.0f);
		DrawRect(TickColor, Phase2TickX - TickWidth * 0.5f, BarY - BorderWidth, TickWidth, BarHeight + BorderWidth * 2.0f);
		DrawRect(PaperBase, Phase3TickX - TickBackingWidth * 0.5f, BarY - BorderWidth, TickBackingWidth, BarHeight + BorderWidth * 2.0f);
		DrawRect(TickColor, Phase3TickX - TickWidth * 0.5f, BarY - BorderWidth, TickWidth, BarHeight + BorderWidth * 2.0f);
		if (bFlashing)
		{
			const float FrameWidth = FMath::Max(2.0f, 2.0f * DpiScale);
			DrawRect(CinnabarAccent, BarX - FrameWidth, BarY - FrameWidth, BarWidth + FrameWidth * 2.0f, FrameWidth);
			DrawRect(CinnabarAccent, BarX - FrameWidth, BarY + BarHeight, BarWidth + FrameWidth * 2.0f, FrameWidth);
			DrawRect(CinnabarAccent, BarX - FrameWidth, BarY, FrameWidth, BarHeight);
			DrawRect(CinnabarAccent, BarX + BarWidth, BarY, FrameWidth, BarHeight);
		}
		UFont* Font = GEngine->GetMediumFont();
		const float NameScale = HUDTextScale(28.0f, DpiScale);
		const FString BossName = Boss->GetBossDisplayName();
		float NameWidth = 0.0f;
		float NameHeight = 0.0f;
		GetTextSize(BossName, NameWidth, NameHeight, Font, NameScale);
		const float NameX = FMath::Clamp(BarX + BarWidth * 0.5f - NameWidth * 0.5f, 6.0f, FMath::Max(6.0f, Canvas->ClipX - NameWidth - 6.0f));
		const float NameY = BarY - NameHeight - 8.0f * DpiScale;
		DrawRect(InkText, NameX - 6.0f, NameY - 2.0f, NameWidth + 12.0f, NameHeight + 6.0f);
		DrawRect(PaperBase, NameX - 4.0f, NameY, NameWidth + 8.0f, NameHeight + 2.0f);
		DrawText(BossName, InkText, NameX, NameY, Font, NameScale);
		const int32 Phase = Boss->GetBossPhase();
		if (Phase > 1)
		{
			const FString PhaseLabel = Phase >= 3 ? FString(TEXT("三阶段")) : FString(TEXT("二阶段"));
			const float PhaseScale = HUDTextScale(20.0f, DpiScale);
			float PhaseWidth = 0.0f;
			float PhaseHeight = 0.0f;
			GetTextSize(PhaseLabel, PhaseWidth, PhaseHeight, Font, PhaseScale);
			const float DesiredPhaseX = BarX + BarWidth + 10.0f * DpiScale;
			const float PhaseX = FMath::Clamp(DesiredPhaseX, 6.0f, FMath::Max(6.0f, Canvas->ClipX - PhaseWidth - 16.0f));
			const float PhaseY = FMath::Clamp(BarY + 2.0f * DpiScale, 6.0f, FMath::Max(6.0f, Canvas->ClipY - PhaseHeight - 6.0f));
			DrawRect(InkText, PhaseX - 5.0f, PhaseY - 2.0f, PhaseWidth + 10.0f, PhaseHeight + 6.0f);
			DrawRect(PaperBase, PhaseX - 3.0f, PhaseY, PhaseWidth + 6.0f, PhaseHeight + 2.0f);
			DrawText(PhaseLabel, CinnabarAccent, PhaseX, PhaseY, Font, PhaseScale);
		}
		break;
	}
}

void AXunCombatHUD::DrawDeathOverlay(float DpiScale)
{
	if (!Canvas || !GEngine)
	{
		return;
	}
	DrawRect(FLinearColor(0.10f, 0.09f, 0.08f, 0.55f), 0.0f, 0.0f, Canvas->ClipX, Canvas->ClipY);
	UFont* Font = GEngine->GetMediumFont();
	const FString Title = TEXT("已力竭");
	const FString Hint = TEXT("按 R 重开");
	float TitleWidth = 0.0f;
	float TitleHeight = 0.0f;
	const float TitleScale = HUDTextScale(36.0f, DpiScale);
	GetTextSize(Title, TitleWidth, TitleHeight, Font, TitleScale);
	DrawText(Title, PaperBase, Canvas->ClipX * 0.5f - TitleWidth * 0.5f, Canvas->ClipY * 0.42f, Font, TitleScale);
	float HintWidth = 0.0f;
	float HintHeight = 0.0f;
	const float HintScale = HUDTextScale(22.0f, DpiScale);
	GetTextSize(Hint, HintWidth, HintHeight, Font, HintScale);
	DrawText(Hint, PaperBase, Canvas->ClipX * 0.5f - HintWidth * 0.5f, Canvas->ClipY * 0.42f + TitleHeight + 18.0f * DpiScale, Font, HintScale);
}

static float EstimatePenaltyTextWidth(const FString& Text)
{
	float Width = 0.0f;
	for (const TCHAR Char : Text)
	{
		const bool bWide = (Char >= 0x2E80 && Char <= 0x9FFF) || (Char >= 0xF900 && Char <= 0xFAFF) || (Char >= 0xFF00 && Char <= 0xFFEF);
		Width += bWide ? 13.0f : 7.0f;
	}
	return Width;
}

FString AXunCombatHUD::BuildR1PenaltyText(const UObject* WorldContext)
{
	if (!GEngine || !WorldContext)
	{
		return FString();
	}
	const UWorld* World = GEngine->GetWorldFromContextObject(WorldContext, EGetWorldErrorMode::ReturnNull);
	const UGameInstance* GameInstance = World ? World->GetGameInstance() : nullptr;
	const UXunRuleSubsystem* RuleSubsystem = GameInstance ? GameInstance->GetSubsystem<UXunRuleSubsystem>() : nullptr;
	if (!RuleSubsystem || (!RuleSubsystem->IsR1PenaltyActive() && RuleSubsystem->GetDamageTakenMultiplier() <= 1.0f + KINDA_SMALL_NUMBER))
	{
		return FString();
	}
	const int32 Percent = FMath::RoundToInt((RuleSubsystem->GetDamageTakenMultiplier() - 1.0f) * 100.0f);
	return FString::Printf(TEXT("忌·受罚（受伤+%d%%）"), Percent);
}

FString AXunCombatHUD::GetR1PenaltyHudText(const UObject* WorldContext)
{
	return BuildR1PenaltyText(WorldContext);
}

void AXunCombatHUD::GetR1PenaltyHudRect(const UObject* WorldContext, bool& bOutVisible, FVector2D& OutPosition, FVector2D& OutSize)
{
	bOutVisible = false;
	OutPosition = FVector2D::ZeroVector;
	OutSize = FVector2D::ZeroVector;
	const FString PenaltyText = BuildR1PenaltyText(WorldContext);
	if (PenaltyText.IsEmpty())
	{
		return;
	}
	const float DpiScale = 1.0f;
	const float OffsetX = 58.0f * DpiScale;
	const float OffsetY = 43.0f * DpiScale;
	const float BarHeight = 18.0f * DpiScale;
	const float BarGap = 6.0f * DpiScale;
	const float TagScale = HUDTextScale(18.0f, DpiScale);
	const float TextWidth = EstimatePenaltyTextWidth(PenaltyText) * TagScale;
	const float TextHeight = 15.0f * TagScale;
	const float VitalsPaperBottom = OffsetY - 8.0f * DpiScale + BarHeight * 3.0f + BarGap * 2.0f + 16.0f;
	const float TextTop = VitalsPaperBottom + 16.0f * DpiScale;
	const float PaperLeft = OffsetX - 8.0f * DpiScale;
	const float PaperTop = TextTop - 8.0f * DpiScale;
	bOutVisible = true;
	OutPosition = FVector2D(PaperLeft, PaperTop);
	OutSize = FVector2D(TextWidth + 16.0f * DpiScale, TextHeight + 16.0f * DpiScale);
}

void AXunCombatHUD::DrawPenaltyTag(float DpiScale)
{
	const FString PenaltyText = BuildR1PenaltyText(this);
	if (PenaltyText.IsEmpty() || !GEngine)
	{
		return;
	}
	UFont* Font = GEngine->GetMediumFont();
	const float TagScale = HUDTextScale(18.0f, DpiScale);
	float TextWidth = 0.0f;
	float TextHeight = 0.0f;
	GetTextSize(PenaltyText, TextWidth, TextHeight, Font, TagScale);
	const float OffsetX = Token(FName(TEXT("HUD_VitalsOffsetX")), 58.0f) * DpiScale;
	const float OffsetY = Token(FName(TEXT("HUD_VitalsOffsetY")), 43.0f) * DpiScale;
	const float BarHeight = Token(FName(TEXT("HUD_BarHeight")), 18.0f) * DpiScale;
	const float BarGap = Token(FName(TEXT("HUD_BarGap")), 6.0f) * DpiScale;
	const float VitalsPaperBottom = OffsetY - 8.0f * DpiScale + BarHeight * 3.0f + BarGap * 2.0f + 16.0f;
	const float TextTop = VitalsPaperBottom + 16.0f * DpiScale;
	const float PaperLeft = OffsetX - 8.0f * DpiScale;
	const float PaperTop = TextTop - 8.0f * DpiScale;
	const float PaperW = TextWidth + 16.0f * DpiScale;
	const float PaperH = TextHeight + 16.0f * DpiScale;
	DrawRect(InkText, FMath::RoundToFloat(PaperLeft - 2.0f), FMath::RoundToFloat(PaperTop - 2.0f), FMath::RoundToFloat(PaperW + 4.0f), FMath::RoundToFloat(PaperH + 4.0f));
	DrawRect(PaperBase, FMath::RoundToFloat(PaperLeft), FMath::RoundToFloat(PaperTop), FMath::RoundToFloat(PaperW), FMath::RoundToFloat(PaperH));
	DrawRect(CinnabarAccent, FMath::RoundToFloat(PaperLeft), FMath::RoundToFloat(PaperTop), FMath::RoundToFloat(4.0f * DpiScale), FMath::RoundToFloat(PaperH));
	DrawText(PenaltyText, InkText, FMath::RoundToFloat(OffsetX), FMath::RoundToFloat(PaperTop + 8.0f * DpiScale), Font, TagScale);
	PenaltyTagDpiScaleCache = DpiScale;
}
