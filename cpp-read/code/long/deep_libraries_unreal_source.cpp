#include "MirrorCharacter.h"

#include "EnhancedInputComponent.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "InputActionValue.h"

AMirrorCharacter::AMirrorCharacter()
{
    PrimaryActorTick.bCanEverTick = true;
}

void AMirrorCharacter::BeginPlay()
{
    Super::BeginPlay();

    GetCharacterMovement()->JumpZVelocity = MirrorJumpVelocity;
    UE_LOG(LogTemp, Display, TEXT("%s is ready"), *GetName());
}

void AMirrorCharacter::Tick(float DeltaTime)
{
    Super::Tick(DeltaTime);

    if (IsValid(CharacterToMirror))
    {
        const FVector Theirs = CharacterToMirror->GetVelocity();
        AddMovementInput(FVector(-Theirs.X, Theirs.Y, 0.0).GetSafeNormal());
    }
}

void AMirrorCharacter::SetupPlayerInputComponent(UInputComponent* PlayerInputComponent)
{
    Super::SetupPlayerInputComponent(PlayerInputComponent);

    if (UEnhancedInputComponent* Input = Cast<UEnhancedInputComponent>(PlayerInputComponent))
    {
        Input->BindAction(MoveAction, ETriggerEvent::Triggered, this, &AMirrorCharacter::Move);
    }
}

void AMirrorCharacter::Move(const FInputActionValue& Value)
{
    const FVector2D Direction = Value.Get<FVector2D>();
    AddMovementInput(GetActorForwardVector(), Direction.Y);
    AddMovementInput(GetActorRightVector(), -Direction.X);
}
