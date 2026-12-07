// Build:  clang++ -std=c++20 01_reading.cpp -o 01_reading
#include <iostream>   // std::cout: prints text to the terminal

int gramsPerMeal(int gramsPerDay, int mealsPerDay);

int gramsPerMeal(int gramsPerDay, int mealsPerDay)
{
    return gramsPerDay / mealsPerDay;
}

int main()
{
    int misatoGramsPerDay {120};
    misatoGramsPerDay = 110;
    int misatoMeal {gramsPerMeal(misatoGramsPerDay, 2)};

    if (misatoMeal < 50)
    {
        std::cout << "Misato needs a bigger meal\n";
    }

    std::cout << "Misato eats " << misatoMeal << " grams a meal\n";
    return 0;
}
