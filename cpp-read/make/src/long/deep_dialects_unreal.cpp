int32 CountHungry(const TArray<int32>& GramsEaten)   //#signature
{
    int32 Hungry = 0;   //#equals
    for (int32 Eaten : GramsEaten)   //#loop
    {
        if (Eaten < 100)
        {
            ++Hungry;
        }
    }
    return Hungry;
}
