// 模块：XunPlayerController，切换输入映射与游戏/选角输入模式。
#pragma once

#include "CoreMinimal.h"
#include "GameFramework/PlayerController.h"
#include "Core/XunTypes.h"
#include "XunPlayerController.generated.h"

class UEnhancedInputLocalPlayerSubsystem;
class UInputMappingContext;
class UXunPrologueSubsystem;

UCLASS(Blueprintable)
class XUNGAME_API AXunPlayerController : public APlayerController
{
	GENERATED_BODY()

public:
	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type EndPlayReason) override;
	virtual void OnPossess(APawn* InPawn) override;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	TObjectPtr<UInputMappingContext> PrologueMappingContext;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	TObjectPtr<UInputMappingContext> DefaultMappingContext;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	TObjectPtr<UInputMappingContext> CombatMappingContext;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Xun|Input")
	bool bUseCombatMapping = false;

	UFUNCTION(BlueprintCallable, Category = "Xun|Input")
	void ApplyCombatMapping();

	UFUNCTION(BlueprintCallable, Category = "Xun|Input")
	void ApplyMappingContextForState(EPrologueState NewState);

	UFUNCTION(BlueprintPure, Category = "Xun|Input")
	UEnhancedInputLocalPlayerSubsystem* GetXunInputSubsystem() const;

	UFUNCTION(BlueprintCallable, Category = "Xun|UI")
	void EnterCharCreateInputMode();

	UFUNCTION(BlueprintCallable, Category = "Xun|UI")
	void EnterGameplayInputMode();

	UFUNCTION()
	void HandlePrologueStateChanged(EPrologueState NewState);

private:
	UXunPrologueSubsystem* GetPrologueSubsystem() const;
	EPrologueState ResolveCurrentPrologueState() const;
	void ApplyPrologueStateToPawn(EPrologueState NewState);

	UPROPERTY(VisibleInstanceOnly, BlueprintReadOnly, Category = "Xun|Input", meta = (AllowPrivateAccess = "true"))
	EPrologueState CurrentAppliedState = EPrologueState::Unbound;
};
