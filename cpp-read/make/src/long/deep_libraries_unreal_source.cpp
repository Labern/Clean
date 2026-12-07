#include "MirrorCharacter.h"   //#own

#include "EnhancedInputComponent.h"   //#others
#include "GameFramework/CharacterMovementComponent.h"   //#others
#include "InputActionValue.h"   //#others

AMirrorCharacter::AMirrorCharacter()   //#ctor
{
    PrimaryActorTick.bCanEverTick = true;   //#tickflag
}

void AMirrorCharacter::BeginPlay()   //#beginplay
{
    Super::BeginPlay();   //#super

    GetCharacterMovement()->JumpZVelocity = MirrorJumpVelocity;   //#movement
    UE_LOG(LogTemp, Display, TEXT("%s is ready"), *GetName());   //#log
}

void AMirrorCharacter::Tick(float DeltaTime)   //#tick
{
    Super::Tick(DeltaTime);

    if (IsValid(CharacterToMirror))   //#isvalid
    {
        const FVector Theirs = CharacterToMirror->GetVelocity();   //#vector
        AddMovementInput(FVector(-Theirs.X, Theirs.Y, 0.0).GetSafeNormal());   //#mirror
    }
}

void AMirrorCharacter::SetupPlayerInputComponent(UInputComponent* PlayerInputComponent)   //#setup
{
    Super::SetupPlayerInputComponent(PlayerInputComponent);

    if (UEnhancedInputComponent* Input = Cast<UEnhancedInputComponent>(PlayerInputComponent))   //#cast
    {
        Input->BindAction(MoveAction, ETriggerEvent::Triggered, this, &AMirrorCharacter::Move);   //#bind
    }
}

void AMirrorCharacter::Move(const FInputActionValue& Value)   //#move
{
    const FVector2D Direction = Value.Get<FVector2D>();   //#get
    AddMovementInput(GetActorForwardVector(), Direction.Y);
    AddMovementInput(GetActorRightVector(), -Direction.X);   //#flip
}
