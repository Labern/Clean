// Build:  clang++ -std=c++20 memory.cpp -o memory
#include <iostream>   // std::cout: prints text to the terminal

int mealsEverServed {0};   //#static

int* makeMeal(int grams)   //#heapreturn
{   //#heapreturn
    int* mealOnTheHeap {new int {grams}};   //#heapreturn
    return mealOnTheHeap;   //#heapreturn
}   //#heapreturn

int main()
{
    int bowlGrams {50};   //#stack

    {   //#block
        int snackGrams {10};   //#block
        bowlGrams = bowlGrams + snackGrams;   //#block
    }   //#block

    int* heapGrams {new int {40}};   //#new
    *heapGrams = 45;   //#useheap
    std::cout << "the int lives at " << heapGrams << " and holds " << *heapGrams << '\n';
    delete heapGrams;   //#delete
    heapGrams = nullptr;   //#afterdelete

    int mealCount {3};
    int* mealGrams {new int [mealCount] {40, 35, 50}};   //#newarr
    mealGrams[1] = 38;   //#indexarr
    delete[] mealGrams;   //#delarr

    int* laterMeal {makeMeal(60)};   //#useheapreturn
    ++mealsEverServed;
    std::cout << "later meal: " << *laterMeal << " grams, bowl: " << bowlGrams
              << " grams, served: " << mealsEverServed << '\n';
    delete laterMeal;   //#deletelater

    std::cout << "a pointer is " << sizeof(heapGrams) << " bytes; an int is " << sizeof(int) << '\n';
    return 0;
}
