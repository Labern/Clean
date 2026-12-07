struct FDoorHistory   //#plain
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
    UPROPERTY(VisibleAnywhere, Category = "Door")   //#component
    TObjectPtr<UStaticMeshComponent> DoorMesh;   //#component

    UPROPERTY(EditAnywhere, Category = "Door")   //#strong
    TObjectPtr<AActor> KeyThatOpensMe;   //#strong

    TWeakObjectPtr<AActor> LastActorThatTouchedMe;   //#weak

    TUniquePtr<FDoorHistory> History;   //#unique
};

AMirrorDoor::AMirrorDoor()
{
    DoorMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("DoorMesh"));   //#create
    RootComponent = DoorMesh;   //#root
    History = MakeUnique<FDoorHistory>();   //#makeunique
}
