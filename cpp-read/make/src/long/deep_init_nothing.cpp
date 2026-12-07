// Build:  clang++ -std=c++20 deep_init_nothing.cpp -o deep_init_nothing
#include <iostream>   // std::cout: prints text to the terminal

struct Meal
{
    int grams;
    int hourOfDay;
};

int mealsServedEver;   //#global

int main()
{
    static int mealsServedToday;   //#static

    int zeroedGrams {};   //#value
    Meal zeroedMeal {};   //#aggregate
    int fourBowls [4] {};   //#array
    int firstBowlOnly [4] {50};   //#partial

    int* zeroOnHeap {new int {}};   //#heapzero
    int* fiveOnHeap {new int [5] {}};   //#heaparray

    int notYetSet;   //#garbage
    notYetSet = 40;   //#assign

    std::cout << mealsServedEver << ' ' << mealsServedToday << ' ' << zeroedGrams << ' '
              << zeroedMeal.grams << ' ' << zeroedMeal.hourOfDay << '\n';
    std::cout << fourBowls[3] << ' ' << firstBowlOnly[0] << ' ' << firstBowlOnly[3] << '\n';
    std::cout << *zeroOnHeap << ' ' << fiveOnHeap[4] << ' ' << notYetSet << '\n';

    delete zeroOnHeap;
    delete[] fiveOnHeap;
    return 0;
}
