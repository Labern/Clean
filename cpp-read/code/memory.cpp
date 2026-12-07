// Build:  clang++ -std=c++20 memory.cpp -o memory
#include <iostream>   // std::cout: prints text to the terminal

int mealsEverServed {0};

int* makeMeal(int grams)
{
    int* mealOnTheHeap {new int {grams}};
    return mealOnTheHeap;
}

int main()
{
    int bowlGrams {50};

    {
        int snackGrams {10};
        bowlGrams = bowlGrams + snackGrams;
    }

    int* heapGrams {new int {40}};
    *heapGrams = 45;
    std::cout << "the int lives at " << heapGrams << " and holds " << *heapGrams << '\n';
    delete heapGrams;
    heapGrams = nullptr;

    int mealCount {3};
    int* mealGrams {new int [mealCount] {40, 35, 50}};
    mealGrams[1] = 38;
    delete[] mealGrams;

    int* laterMeal {makeMeal(60)};
    ++mealsEverServed;
    std::cout << "later meal: " << *laterMeal << " grams, bowl: " << bowlGrams
              << " grams, served: " << mealsEverServed << '\n';
    delete laterMeal;

    std::cout << "a pointer is " << sizeof(heapGrams) << " bytes; an int is " << sizeof(int) << '\n';
    return 0;
}
