// Build:  clang++ -std=c++20 deep_init_nothing.cpp -o deep_init_nothing
#include <iostream>   // std::cout: prints text to the terminal

struct Meal
{
    int grams;
    int hourOfDay;
};

int mealsServedEver;

int main()
{
    static int mealsServedToday;

    int zeroedGrams {};
    Meal zeroedMeal {};
    int fourBowls [4] {};
    int firstBowlOnly [4] {50};

    int* zeroOnHeap {new int {}};
    int* fiveOnHeap {new int [5] {}};

    int notYetSet;
    notYetSet = 40;

    std::cout << mealsServedEver << ' ' << mealsServedToday << ' ' << zeroedGrams << ' '
              << zeroedMeal.grams << ' ' << zeroedMeal.hourOfDay << '\n';
    std::cout << fourBowls[3] << ' ' << firstBowlOnly[0] << ' ' << firstBowlOnly[3] << '\n';
    std::cout << *zeroOnHeap << ' ' << fiveOnHeap[4] << ' ' << notYetSet << '\n';

    delete zeroOnHeap;
    delete[] fiveOnHeap;
    return 0;
}
