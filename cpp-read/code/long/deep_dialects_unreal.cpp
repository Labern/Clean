int32 CountHungry(const TArray<int32>& GramsEaten)
{
    int32 Hungry = 0;
    for (int32 Eaten : GramsEaten)
    {
        if (Eaten < 100)
        {
            ++Hungry;
        }
    }
    return Hungry;
}
