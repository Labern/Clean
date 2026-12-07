// Build:  clang++ -std=c++20 01_reading.cpp -o 01_reading
#include <iostream>   // std::cout: prints text to the terminal

int gramsPerMeal(int gramsPerDay, int mealsPerDay);   //#decl

int gramsPerMeal(int gramsPerDay, int mealsPerDay)   //#def
{   //#def
    return gramsPerDay / mealsPerDay;   //#def
}   //#def

int main()
{
    int misatoGramsPerDay {120};   //#create
    misatoGramsPerDay = 110;   //#assign
    int misatoMeal {gramsPerMeal(misatoGramsPerDay, 2)};   //#expr

    if (misatoMeal < 50)   //#stmt
    {   //#stmt
        std::cout << "Misato needs a bigger meal\n";   //#stmt
    }   //#stmt

    std::cout << "Misato eats " << misatoMeal << " grams a meal\n";
    return 0;
}
