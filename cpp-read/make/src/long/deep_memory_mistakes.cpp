// Build:  clang++ -std=c++20 deep_memory_mistakes.cpp -o deep_memory_mistakes
#include <iostream>   // std::cout: prints text to the terminal

int main()
{
    int* heapGrams {new int {40}};
    int* mealGrams {new int [3] {40, 35, 50}};

    std::cout << *heapGrams + mealGrams[2] << '\n';

    delete heapGrams;   //#right
    // delete heapGrams;                 a second time: double delete   //#double
    // std::cout << *heapGrams << '\n';  after the delete: use after delete   //#useafter
    heapGrams = nullptr;   //#clear

    delete[] mealGrams;   //#rightarray
    // delete mealGrams;                 without the brackets: a mismatch   //#mismatch
    mealGrams = nullptr;

    // heapGrams = new int {7};          and no delete before main ends: a leak   //#leak
    return 0;
}
