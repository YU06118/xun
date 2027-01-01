// 模块：玩家角色移动与战斗控制
#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Character.h"
#include "Core/XunTypes.h"
#include "InputActionValue.h"
#include "XunPlayerCharacter.generated.h"

class USpringArmComponent;
class UCameraComponent;
class UInputAction;
class UAnimMontage;
class UXunInteractableComponent;
class UXunPlayerStatsComponent;
class UXunStaminaComponent;
class UXunWineSubsystem;
struct FInputActionValue;

UCLASS(Blueprintable)
class XUNGAME_API AXunPlayerCharacter : public ACharacter
{
	GENERATED_BODY()

public:
	AXunPlayerCharacter();

	virtual void BeginPlay() override;
	virtual void Tick(float DeltaSeconds) override;
	virtual void SetupPlayerInputComponent(UInputComponent* PlayerInputComponent) override;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Xun|Camera")
	TObjectPtr<USpringArmComponent> CameraBoom;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Xun|Camera")
	TObjectPtr<UCameraComponent> FollowCamera;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Xun|Character")
	TObjectPtr<UXunStaminaComponent> StaminaComponent;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Xun|Character")
	TObjectPtr<UXunPlayerStatsComponent> PlayerStatsComponent;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	TObjectPtr<UInputAction> MoveAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	TObjectPtr<UInputAction> LookAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	TObjectPtr<UInputAction> ZoomAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	TObjectPtr<UInputAction> InteractAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	TObjectPtr<UInputAction> JumpAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	TObjectPtr<UInputAction> DodgeAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	TObjectPtr<UInputAction> SprintAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	TObjectPtr<UInputAction> RetryAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	TObjectPtr<UInputAction> LightAttackAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	TObjectPtr<UInputAction> HeavyAttackAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	TObjectPtr<UInputAction> BlockAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	TObjectPtr<UInputAction> Skill1Action;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	TObjectPtr<UInputAction> Skill2Action;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	TObjectPtr<UInputAction> Skill3Action;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	TObjectPtr<UInputAction> PressLineAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	TObjectPtr<UInputAction> UltimateAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	TObjectPtr<UInputAction> DebugToggleAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	TObjectPtr<UInputAction> DebugDamageBossAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	TObjectPtr<UInputAction> QuickSlot1Action;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	TObjectPtr<UInputAction> QuickSlot2Action;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	TObjectPtr<UInputAction> QuickSlot3Action;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	TObjectPtr<UInputAction> QuickSlot4Action;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Stats")
	FName InitialRealmRowName = FName(TEXT("Realm_Yizhuo"));

	UPROPERTY(BlueprintReadOnly, Category = "Xun|Input")
	float CurrentZoomInput = 0.0f;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Movement")
	float PrologueMoveSpeed = 220.0f;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Movement")
	float ChapterMoveSpeed = 520.0f;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Camera")
	float OpenAreaArmLength = 420.0f;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Camera")
	float NarrowSceneArmLength = 260.0f;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Camera")
	float SpringArmProbeSize = 18.0f;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Camera")
	float CameraArmInterpSpeed = 6.0f;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Camera")
	float MinZoomArmLength = 180.0f;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Camera")
	float MaxZoomArmLength = 620.0f;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Camera")
	float ZoomStepCm = 80.0f;

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Camera", meta = (AllowPrivateAccess = "true"))
	float ZoomArmLength = 420.0f;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|DoubleJump")
	bool bDoubleJumpUnlocked = false;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Movement")
	TObjectPtr<UAnimMontage> DodgeMontage;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Movement")
	TObjectPtr<UAnimMontage> AirDodgeMontage;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Combat")
	TObjectPtr<UAnimMontage> LightAttackMontage;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Combat")
	TObjectPtr<UAnimMontage> HeavyAttackMontage;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Combat")
	TObjectPtr<UAnimMontage> BlockMontage;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Combat")
	TObjectPtr<UAnimMontage> HitReactMontage;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Combat")
	FName FirstLightAttackRow = FName(TEXT("Light1"));

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Combat")
	FName HeavyAttackRow = FName(TEXT("Heavy"));

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Combat")
	FName BlockRow = FName(TEXT("Block"));

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Combat")
	float AttackHitToleranceCm = 60.0f;

	UFUNCTION(BlueprintCallable, Category = "Xun|Prologue")
	void SetPrologueState(EPrologueState NewState);

	UFUNCTION(BlueprintPure, Category = "Xun|Prologue")
	EPrologueState GetPrologueState() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Prologue")
	void SyncPrologueStateFromGameInstance();

	UFUNCTION(BlueprintCallable, Category = "Xun|Action")
	void SetDoubleJumpUnlocked(bool bUnlocked);

	UFUNCTION(BlueprintPure, Category = "Xun|Action")
	bool IsDoubleJumpUnlocked() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Action")
	bool IsAttackAllowed() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Action")
	bool IsSkillAllowed() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Action")
	bool IsBlockAllowed() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Action")
	bool IsDodgeAllowed() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Action")
	bool IsJumpAllowed() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Action")
	bool IsDoubleJumpAllowed() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Camera")
	void SetNarrowSceneCamera(bool bNarrow);

	UFUNCTION(BlueprintPure, Category = "Xun|Camera")
	bool IsNarrowSceneCamera() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Camera")
	float GetCurrentGreyPostProcessAlpha() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Movement")
	void SetChapterMovementMode(bool bEnabled);

	UFUNCTION(BlueprintPure, Category = "Xun|Movement")
	bool IsChapterMovementMode() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Movement")
	bool IsInvulnerable() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Movement")
	FName GetCurrentHeightBandName() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Movement")
	FString GetMovementDebugState() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Stamina")
	float GetStaminaRatio() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Combat")
	bool IsAttacking() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Combat")
	bool IsBlocking() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Combat")
	float GetBlockCooldownRemaining() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Combat")
	float GetCurrentBlockDamageScale() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Combat")
	bool IsGuardBroken() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Combat")
	void ReceiveDummyAttack(float IncomingDamage, const FString& SourceLabel);

	UFUNCTION(BlueprintCallable, Category = "Xun|Combat")
	void ReceiveEnemyAttack(float IncomingDamage, const FString& SourceLabel);

	UFUNCTION(BlueprintPure, Category = "Xun|Combat")
	bool IsDead() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Combat")
	void PushDamageFloat(const FVector& WorldLocation, const FString& Text, EXunDamageFloatStyle Style);

	UFUNCTION(BlueprintCallable, Category = "Xun|Combat")
	bool ConsumeDamageFloats(TArray<FXunDamageFloatEvent>& OutEvents);

	UFUNCTION(BlueprintPure, Category = "Xun|Combat")
	EXunCombatStatusTag GetCombatStatusTag() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Combat")
	float GetCombatStatusTimeLeft() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Input")
	bool IsDebugTextVisible() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Combat")
	FString GetCombatDebugState() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Interact")
	UXunInteractableComponent* FindBestInteractable();

	UFUNCTION(BlueprintCallable, Category = "Xun|Interact")
	bool TryInteract();

	UFUNCTION(BlueprintCallable, Category = "Xun|Interact")
	void RefreshInteractionPrompt();

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Xun|Interact")
	bool bPersistSaveOnShrine = false;

protected:
	virtual bool CanJumpInternal_Implementation() const override;

private:
	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Prologue", meta = (AllowPrivateAccess = "true"))
	EPrologueState PrologueState = EPrologueState::Unbound;

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Camera", meta = (AllowPrivateAccess = "true"))
	bool bNarrowSceneCamera = false;

	void ApplyMovementState();
	void LoadMovementConfig();
	void HandleMoveInput(const FInputActionValue& Value);
	void HandleLookInput(const FInputActionValue& Value);
	void HandleZoomInput(const FInputActionValue& Value);
	void HandleInteractInput(const FInputActionValue& Value);
	void HandleJumpInput(const FInputActionValue& Value);
	void HandleDodgeInput(const FInputActionValue& Value);
	void HandleSprintStart(const FInputActionValue& Value);
	void HandleSprintStop(const FInputActionValue& Value);
	void HandleRetryInput(const FInputActionValue& Value);
	void TickMovementAbilities(float DeltaSeconds);
	FVector ResolveDodgeDirection() const;
	void HandleLightAttackInput(const FInputActionValue& Value);
	void HandleLightAttackCompleted(const FInputActionValue& Value);
	void HandleLightAttackCanceled(const FInputActionValue& Value);
	void HandleHeavyAttackInput(const FInputActionValue& Value);
	UFUNCTION(BlueprintCallable, Category = "Xun|Combat")
	void HandleBlockStart(const FInputActionValue& Value);

	UFUNCTION(BlueprintCallable, Category = "Xun|Combat")
	void HandleBlockStop(const FInputActionValue& Value);
	void HandleSkill1Input(const FInputActionValue& Value);
	void HandleSkill2Input(const FInputActionValue& Value);
	void HandleSkill3Input(const FInputActionValue& Value);
	void HandlePressLineInput(const FInputActionValue& Value);
	void HandleUltimateInput(const FInputActionValue& Value);
	void HandleDebugToggleInput(const FInputActionValue& Value);
	void HandleDebugDamageBossInput(const FInputActionValue& Value);
	void HandleQuickSlot1Input(const FInputActionValue& Value);
	void HandleQuickSlot2Input(const FInputActionValue& Value);
	void HandleQuickSlot3Input(const FInputActionValue& Value);
	void HandleQuickSlot4Input(const FInputActionValue& Value);
	void HandleQuickSlotInput(int32 SlotIndex);
	UXunWineSubsystem* GetWineSubsystem() const;
	void TickGreyPostProcess(float DeltaSeconds);
	UFUNCTION(BlueprintCallable, Category = "Xun|Combat")
	void TickCombat(float DeltaSeconds);
	void TickLightAttackHold(float DeltaSeconds);
	void ClearLightAttackHold();
	void StartAttack(FName RowName);
	void PerformAttackHit();
	void TriggerGuardBreak();
	void PushCombatStatus(EXunCombatStatusTag Tag, float Duration);
	float ApplyPlayerDamage(float Amount);
	void HandlePlayerDeath();
	bool IsInParryWindow() const;
	bool LoadCombatRow(FName RowName, FCombatMoveRow& OutRow) const;
	FVector GetInteractionOrigin() const;
	FVector GetInteractableLocation(const UXunInteractableComponent* Interactable) const;
	FName LastPromptPointId;
	FName LastWineTierRowName;
	FString LastWineTierName;
	FMovementCombatRow MovementConfig;
	bool bMovementConfigLoaded = false;
	bool bChapterMovementMode = false;
	bool bSprinting = false;
	bool bDodging = false;
	bool bDodgeInAir = false;
	bool bAirDodgeUsed = false;
	bool bInvulnerable = false;
	bool bWasOnGround = true;
	float DodgeTimeLeft = 0.0f;
	float DodgeCooldownLeft = 0.0f;
	float AirDodgeCooldownLeft = 0.0f;
	float DodgeElapsed = 0.0f;
	FVector DodgeDirection = FVector::ForwardVector;
	FVector2D LastMoveInput = FVector2D::ZeroVector;
	EXunAttackPhase AttackPhase = EXunAttackPhase::None;
	FName CurrentAttackRow;
	FCombatMoveRow CurrentAttack;
	FCombatMoveRow BlockConfig;
	float AttackElapsed = 0.0f;
	FName BufferedComboRow;
	bool bLightAttackHeld = false;
	float LightAttackHoldElapsed = 0.0f;
	bool bBlocking = false;
	float BlockElapsed = 0.0f;
	float BlockCooldownLeft = 0.0f;
	bool bGuardBroken = false;
	float GuardBreakTimeLeft = 0.0f;
	float LastHitDamage = 0.0f;
	float LastHitTargetHealth = 0.0f;
	float LastHitTargetMaxHealth = 0.0f;
	FString LastHitTargetLabel;
	TArray<FXunDamageFloatEvent> PendingDamageFloats;
	EXunCombatStatusTag CombatStatusTag = EXunCombatStatusTag::None;
	float CombatStatusTimeLeft = 0.0f;
	bool bShowDebugText = false;
	bool bDeathHandled = false;
	float GreyPostProcessAlpha = 0.0f;
	FVector4 GreyBaselineColorSaturation = FVector4(1.0, 1.0, 1.0, 1.0);
	FVector4 GreyBaselineColorContrast = FVector4(1.0, 1.0, 1.0, 1.0);
	float GreyBaselineVignetteIntensity = 0.4f;
	bool GreyBaselineOverrideColorSaturation = false;
	bool GreyBaselineOverrideColorContrast = false;
	bool GreyBaselineOverrideVignetteIntensity = false;
	bool GreyBaselineCaptured = false;
};
