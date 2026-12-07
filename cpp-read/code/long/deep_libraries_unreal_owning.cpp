struct FDoorHistory
{
    int32 TimesOpened = 0;
};

UCLASS()
class MIRRORGAME_API AMirrorDoor : public AActor
{
    GENERATED_BODY()

public:
    AMirrorDoor();

protected:
    UPROPERTY(VisibleAnywhere, Category = "Door")
    TObjectPtr<UStaticMeshComponent> DoorMesh;

    UPROPERTY(EditAnywhere, Category = "Door")
    TObjectPtr<AActor> KeyThatOpensMe;

    TWeakObjectPtr<AActor> LastActorThatTouchedMe;

    TUniquePtr<FDoorHistory> History;
};

AMirrorDoor::AMirrorDoor()
{
    DoorMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("DoorMesh"));
    RootComponent = DoorMesh;
    History = MakeUnique<FDoorHistory>();
}
