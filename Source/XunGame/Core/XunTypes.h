// 模块：核心数据表行结构定义
#pragma once

#include "CoreMinimal.h"
#include "Engine/DataTable.h"
#include "XunTypes.generated.h"

UENUM(BlueprintType)
enum class EHeightBandTag : uint8
{
	legacy_all,
	ground_melee,
	slam,
	low_sweep,
	anti_air,
	air_attack
};

UENUM(BlueprintType)
enum class EHeightBandReference : uint8
{
	AllHeight,
	AttackerHeight,
	SupportHeight
};

UENUM(BlueprintType)
enum class EPrologueState : uint8
{
	Unbound,
	SelectingCharacter,
	Bound
};

UENUM(BlueprintType)
enum class EXunGender : uint8
{
	Male,
	Female
};

UENUM(BlueprintType)
enum class EOrigin : uint8
{
	Villager,
	DeclinedClan,
	Orphan,
	ScholarHouse,
	AwakenedHeir
};

UENUM(BlueprintType)
enum class EStarterSchool : uint8
{
	SwordCultivator,
	WineCultivator,
	BodyCultivator,
	Heterodox
};

UENUM(BlueprintType)
enum class ERuleTruthType : uint8
{
	Genuine,
	HalfTrue,
	Rewritten,
	Fake
};

UENUM(BlueprintType)
enum class EMonsterTier : uint8
{
	Tutorial,
	Normal,
	Elite
};

UENUM(BlueprintType)
enum class EWineCategory : uint8
{
	SelfBrewed,
	Shop,
	DropOrRecipe,
	StoryLimited
};

UENUM(BlueprintType)
enum class ESkillKind : uint8
{
	Active,
	Ultimate
};

UENUM(BlueprintType)
enum class EXunInteractKind : uint8
{
	Clue,
	BindPrologue,
	Shrine,
	FieldDummyGate,
	HighGround,
	VillageConsumable,
	AffairAnchor,
	TestSwitch
};

USTRUCT(BlueprintType)
struct FXunCharacterSelectionData
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	FString PresetName;

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	EXunGender Gender = EXunGender::Male;

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	EOrigin Origin = EOrigin::Villager;

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	EStarterSchool StarterSchool = EStarterSchool::SwordCultivator;

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	TArray<FName> TalentIds;

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	int32 HairstyleIndex = 0;

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	int32 RobePaletteIndex = 0;

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	int32 GourdOrnamentIndex = 0;

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	TArray<int32> AttributePoints;
};

USTRUCT(BlueprintType)
struct FRealmRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString DisplayName;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 MinLevel = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 MaxLevel = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 BaseHP = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 BaseSpirit = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 BaseAttack = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 BaseDefense = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 CumulativeEXP = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString Notes;
};

USTRUCT(BlueprintType)
struct FMonsterRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString DisplayName;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 ChapterId = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	EMonsterTier Tier = EMonsterTier::Normal;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 MaxHP = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 Attack = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 Defense = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	EHeightBandTag HeightBandTag = EHeightBandTag::ground_melee;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	bool bRanged = false;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float AttackWindupSeconds = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FName SpecialtyWineRow;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float SpecialtyDamageBonus = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	bool bInflictsPoison = false;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	bool bDisguisesAsVillager = false;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	bool bFInteractInvincibleGate = false;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString DropItemIds;
};

USTRUCT(BlueprintType)
struct FBossRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString DisplayName;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 ChapterId = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	bool bHiddenBoss = false;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 MaxHP = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 Attack = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 Defense = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	EHeightBandTag PrimaryHeightBandTag = EHeightBandTag::slam;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float Phase2HPPercent = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float Phase3HPPercent = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString MechanicDesc;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FName RuleLockGhostRow;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString DropItemIds;
};

USTRUCT(BlueprintType)
struct FWineRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString DisplayName;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	EWineCategory Category = EWineCategory::SelfBrewed;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float EffectValue = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString EffectDesc;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 DrunkennessDelta = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 Price = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString RecipeSource;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString Notes;
};

USTRUCT(BlueprintType)
struct FDrunkennessTierRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString DisplayName;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float MinDrunkenness = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float MaxDrunkenness = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float AttackBonus = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float MoveSpeedBonus = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float CritBonus = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float SuperArmorSeconds = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	bool bCanSeeHidden = false;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float DrinkCastSeconds = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float NaturalDecayPerSecond = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 DefaultQuickSlotStock = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString Notes;
};

USTRUCT(BlueprintType)
struct FSkillRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString DisplayName;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FName OwnerId;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	ESkillKind Kind = ESkillKind::Active;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float DamageMultiplier = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float SpiritCost = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float CooldownSeconds = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	EHeightBandTag HeightBandTag = EHeightBandTag::legacy_all;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	bool bAirCast = false;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 UnlockChapter = 0;
};

USTRUCT(BlueprintType)
struct FRuleRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FText RuleText;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	ERuleTruthType TruthType = ERuleTruthType::Genuine;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	bool bHiddenRule = false;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	bool bEnforceable = false;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString TriggerDesc;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float RetributionDelaySeconds = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString RetributionDesc;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString CounterplayDesc;
};

USTRUCT(BlueprintType)
struct FGhostRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString DisplayName;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 ChapterId = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString RetributionName;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString RelicWineName;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString RoleName;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString TabooText;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FName TabooPointId;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString Affair1Name;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FName Affair1PointId;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString Affair2Name;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FName Affair2PointId;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString Affair3Name;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FName Affair3PointId;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FName TrueAnchorPointId;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FText PressLineText;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float PressLineControlSeconds = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 PressLineMaxPerEncounter = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 PressLineRecoveryDelta = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 MaxAffairProgress = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 MaxRecovery = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 InRoleRecoveryCap = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 HalveDelayRecoveryThreshold = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 OutOfRoleRecoveryDelta = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float WakenDurationSeconds = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 WakenDrunkennessDelta = 0;
};

USTRUCT(BlueprintType)
struct FMovementCombatRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float PrologueMoveSpeed = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float ChapterMoveSpeed = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float SprintMultiplier = 1.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float JumpZVelocity = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 MaxJumpCount = 1;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float DodgeSpeed = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float DodgeDuration = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float DodgeCooldown = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float AirDodgeSpeed = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float AirDodgeDuration = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float AirDodgeCooldown = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float DodgeIFrameStart = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float DodgeIFrameEnd = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float AirDodgeIFrameStart = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float AirDodgeIFrameEnd = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float StaminaMax = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float StaminaJumpCost = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float StaminaDoubleJumpCost = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float StaminaDodgeCost = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float StaminaAirDodgeCost = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float StaminaSprintPerSecond = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float StaminaRecoveryDelay = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float StaminaRegenInCombat = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float StaminaRegenOutOfCombat = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float HeavyAttackHoldSeconds = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float MaxBlockHoldSeconds = 2.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float BlockDamageScaleMax = 0.75f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float BlockCooldownSeconds = 1.0f;
};

USTRUCT(BlueprintType)
struct FHeightBandRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	EHeightBandTag HeightBandTag = EHeightBandTag::legacy_all;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	EHeightBandReference Reference = EHeightBandReference::AllHeight;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float MinOffsetCm = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float MaxOffsetCm = 0.0f;
};

USTRUCT(BlueprintType)
struct FXunInteractPointRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FText PromptText;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float InteractRadiusCm = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	EXunInteractKind InteractKind = EXunInteractKind::Clue;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	bool bAllowPreBind = false;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	bool bAllowPostBind = false;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FName ClueRuleRow;
};

USTRUCT(BlueprintType)
struct FVisualPaletteRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString Group;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString HexRGB;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float LinearR = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float LinearG = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float LinearB = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString Usage;
};

USTRUCT(BlueprintType)
struct FUIStyleTokenRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString Category;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString Value;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString Unit;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString AppliesTo;
};

USTRUCT(BlueprintType)
struct FXunPrologueConfigRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	bool bYamiFirstSpawnGuaranteed = false;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float YamiBodyLengthCm = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float YamiRespawnIntervalSeconds = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float YamiRespawnChance = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float YamiRespawnCooldownSeconds = 0.0f;
};

UENUM(BlueprintType)
enum class EXunAttackPhase : uint8
{
	None,
	Windup,
	Active,
	Recovery
};

UENUM(BlueprintType)
enum class EXunDamageFloatStyle : uint8
{
	Light,
	Heavy,
	GuardBreak,
	Dodge,
	Block
};

UENUM(BlueprintType)
enum class EXunCombatStatusTag : uint8
{
	None,
	Blocking,
	Parry,
	GuardBreak,
	Invulnerable,
	Defeated
};

USTRUCT(BlueprintType)
struct FXunDamageFloatEvent
{
	GENERATED_BODY()

	UPROPERTY(BlueprintReadOnly)
	FVector WorldLocation = FVector::ZeroVector;

	UPROPERTY(BlueprintReadOnly)
	FString Text;

	UPROPERTY(BlueprintReadOnly)
	EXunDamageFloatStyle Style = EXunDamageFloatStyle::Light;
};

USTRUCT(BlueprintType)
struct FCombatMoveRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString DisplayName;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float Damage = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float StaminaCost = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float WindupSeconds = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float ActiveSeconds = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float RecoverySeconds = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float ComboWindowStart = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float ComboWindowEnd = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FName NextComboRow;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float HitRadiusCm = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float HitForwardOffsetCm = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float PoiseDamage = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float BlockDamageScale = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float BlockStaminaPerHit = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float ParryWindowSeconds = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float GuardBreakSeconds = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float TelegraphIntervalSeconds = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float TelegraphWindupSeconds = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 TelegraphDamage = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float TelegraphRadiusCm = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float PoiseMax = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float StaggerSeconds = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	EHeightBandTag HeightBandTag = EHeightBandTag::legacy_all;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float CooldownSeconds = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float MoveSpeedCm = 0.0f;
};

USTRUCT(BlueprintType)
struct FClassRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString DisplayName;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString Category;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString RoleDesc;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString ResourceName;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 UnlockChapter = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString UnlockCondition;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString PassiveSummary;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString Notes;
};

USTRUCT(BlueprintType)
struct FExploreRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString EntryKind;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString DisplayName;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString SubArea;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString InteractType;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString RelatedDesc;
};

USTRUCT(BlueprintType)
struct FQuestRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString DisplayName;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString TriggerNpc;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString NpcRole;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString StepSummary;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString RewardSummary;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString StateFlow;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString BranchFlags;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	bool bStateMachineImplemented = false;
};

USTRUCT(BlueprintType)
struct FAchievementRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 Index = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString DisplayName;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString Category;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString UnlockCondition;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	bool bHidden = false;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString Notes;
};

USTRUCT(BlueprintType)
struct FFaceRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString EnemyId;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString BaseSkillId;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString TrickPool;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	bool performable = false;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString Notes;
};

USTRUCT(BlueprintType)
struct FFireAspectRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString DisplayName;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString BaseSkillId;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString KillMovePool;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	bool burnable = false;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString Notes;
};

USTRUCT(BlueprintType)
struct FSanityRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 BaseQingmingMax = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 BaixikeQingmingMax = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	float SoulLossDurationSeconds = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	int32 FaceChangeCost = 0;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString RecoverySources;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString Notes;
};

USTRUCT(BlueprintType)
struct FDialogueRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString Key;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FText Text_ZH_Hans;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FText Text_ZH_Hant;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FText Text_EN;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString Speaker;

	UPROPERTY(EditAnywhere, BlueprintReadOnly)
	FString Notes;
};
