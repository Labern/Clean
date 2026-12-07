void AMirrorCharacter::ListNearbyActors()
{
    TArray<AActor*> Nearby;   //#array
    GetOverlappingActors(Nearby);   //#fill

    TMap<FName, int32> CountByTag;   //#map
    for (AActor* Actor : Nearby)   //#loop
    {
        for (const FName& Tag : Actor->Tags)
        {
            CountByTag.FindOrAdd(Tag) += 1;   //#findoradd
        }
    }

    const FString Summary = FString::Printf(TEXT("%d actors nearby"), Nearby.Num());   //#string
    UE_LOG(LogTemp, Display, TEXT("%s"), *Summary);

    if (const int32* Doors = CountByTag.Find(FName(TEXT("Door"))))   //#find
    {
        UE_LOG(LogTemp, Display, TEXT("%d of them are doors"), *Doors);   //#deref
    }
}
