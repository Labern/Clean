// Build, one step at a time:
//   clang++ -std=c++20 -c cat.cpp  -o cat.o
//   clang++ -std=c++20 -c main.cpp -o main.o
//   clang++ cat.o main.o -o cats
#include "cat.hpp"

#include <iostream>   // std::cout: prints text to the terminal

int main()
{
    Cat misato {"Misato"};
    misato.feed();

    std::cout << gramsPerMeal(120) << " grams a meal, " << catsFedToday << " cat fed\n";

#ifdef PARADOX_DEBUG
    std::cout << "debug build\n";
#endif
    return 0;
}
