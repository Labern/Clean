// Build:  clang++ -std=c++20 01_reading.cpp -o 01_reading
#include <iostream>   // std::cout: prints text to the terminal

int gramsPerMeal(int gramsPerDay, int mealsPerDay);

int main()
{
    int gramsPerDay {120};
    gramsPerDay = 110;
    int gramsForOneMeal {gramsPerMeal(gramsPerDay, 2)};

    if (gramsForOneMeal < 60)
    {
        std::cout << "Misato and Pen Pen get " << gramsForOneMeal << " grams a meal\n";
    }

    return 0;
}

int gramsPerMeal(int gramsPerDay, int mealsPerDay)
{
    return gramsPerDay / mealsPerDay;
}
