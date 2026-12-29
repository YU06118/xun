// 模块：XunInteractableComponent，提供交互半径、提示与交互点数据加载。
#pragma once

#include "CoreMinimal.h"
#include "Components/SceneComponent.h"
#include "Core/XunTypes.h"
#include "XunInteractableComponent.generated.h"

class APawn;

DECLARE_DYNAMIC_MULTICAST_DELEGATE_TwoParams(FXunInteractedSignature, FName, InteractPointId, APawn*, Interactor);

UCLASS(ClassGroup = (Xun), meta = (BlueprintSpawnableComponent))
class XUNGAME_API UXunInteractableComponent : public USceneComponent
{
	GENERATED_BODY()

public:
	UXunInteractableComponent();

	virtual void BeginPlay() override;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Xun|Interact")
	FName InteractPointId;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Xun|Interact")
	FName LinkedMonsterRowName;

	UPROPERTY(BlueprintReadOnly, Category = "Xun|Interact")
	FText FInteractPromptText;

	UPROPERTY(BlueprintReadOnly, Category = "Xun|Interact")
	bool bShowInteractPrompt = false;

	UPROPERTY(BlueprintReadOnly, Category = "Xun|Interact")
	float InteractRadiusCm = 0.0f;

	UPROPERTY(BlueprintReadOnly, Category = "Xun|Interact")
	EXunInteractKind InteractKind = EXunInteractKind::Clue;

	UPROPERTY(BlueprintReadOnly, Category = "Xun|Interact")
	bool bAllowPreBind = false;

	UPROPERTY(BlueprintReadOnly, Category = "Xun|Interact")
	bool bAllowPostBind = false;

	UPROPERTY(BlueprintReadOnly, Category = "Xun|Interact")
	FName ClueRuleRow;

	UFUNCTION(BlueprintCallable, Category = "Xun|Interact")
	bool LoadInteractPointRow();

	UFUNCTION(BlueprintPure, Category = "Xun|Interact")
	float GetInteractRadiusCm() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Interact")
	bool IsAvailableForState(EPrologueState State) const;

	UFUNCTION(BlueprintCallable, Category = "Xun|Interact")
	void SetPromptVisible(bool bNewPromptVisible);

	UFUNCTION(BlueprintCallable, Category = "Xun|Interact")
	void NotifyInteracted(APawn* Interactor);

	UFUNCTION(BlueprintPure, Category = "Xun|Interact")
	FName GetInteractPointId() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Interact")
	EXunInteractKind GetInteractKind() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Interact")
	FName GetClueRuleRow() const;

	UFUNCTION(BlueprintPure, Category = "Xun|Interact")
	FName GetLinkedMonsterRowName() const;

	UPROPERTY(BlueprintAssignable, Category = "Xun|Interact")
	FXunInteractedSignature OnInteracted;
};
