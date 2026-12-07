void AMirrorCharacter::ListNearbyActors()
{
    TArray<AActor*> Nearby;
    GetOverlappingActors(Nearby);

    TMap<FName, int32> CountByTag;
    for (AActor* Actor : Nearby)
    {
        for (const FName& Tag : Actor->Tags)
        {
            CountByTag.FindOrAdd(Tag) += 1;
        }
    }

    const FString Summary = FString::Printf(TEXT("%d actors nearby"), Nearby.Num());
    UE_LOG(LogTemp, Display, TEXT("%s"), *Summary);

    if (const int32* Doors = CountByTag.Find(FName(TEXT("Door"))))
    {
        UE_LOG(LogTemp, Display, TEXT("%d of them are doors"), *Doors);
    }
}
