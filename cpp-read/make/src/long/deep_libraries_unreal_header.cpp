#pragma once   //#once

#include "CoreMinimal.h"   //#core
#include "GameFramework/Character.h"   //#parent
#include "MirrorCharacter.generated.h"   //#generated

class UInputAction;   //#forward
struct FInputActionValue;   //#forward

UCLASS()   //#uclass
class MIRRORGAME_API AMirrorCharacter : public ACharacter   //#class
{
    GENERATED_BODY()   //#body

public:
    AMirrorCharacter();   //#ctor

    virtual void Tick(float DeltaTime) override;   //#overrides
    virtual void SetupPlayerInputComponent(UInputComponent* PlayerInputComponent) override;   //#overrides

protected:
    virtual void BeginPlay() override;   //#overrides

    void Move(const FInputActionValue& Value);   //#handler

    UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Input")   //#property
    TObjectPtr<UInputAction> MoveAction;   //#property

    UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Mirror")   //#value
    float MirrorJumpVelocity = 600.0f;   //#value

    UPROPERTY(EditAnywhere, Category = "Mirror")   //#target
    TObjectPtr<ACharacter> CharacterToMirror;   //#target
};
