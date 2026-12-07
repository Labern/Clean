#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Character.h"
#include "MirrorCharacter.generated.h"

class UInputAction;
struct FInputActionValue;

UCLASS()
class MIRRORGAME_API AMirrorCharacter : public ACharacter
{
    GENERATED_BODY()

public:
    AMirrorCharacter();

    virtual void Tick(float DeltaTime) override;
    virtual void SetupPlayerInputComponent(UInputComponent* PlayerInputComponent) override;

protected:
    virtual void BeginPlay() override;

    void Move(const FInputActionValue& Value);

    UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Input")
    TObjectPtr<UInputAction> MoveAction;

    UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Mirror")
    float MirrorJumpVelocity = 600.0f;

    UPROPERTY(EditAnywhere, Category = "Mirror")
    TObjectPtr<ACharacter> CharacterToMirror;
};
