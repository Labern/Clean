// Build:  clang++ -std=c++20 deep_init_vexing.cpp -o deep_init_vexing
#include <iostream>      // std::cout: prints text to the terminal
#include <type_traits>   // std::is_function_v: asks the compiler whether a type is a function

struct Bowl
{
    int grams {0};
};

int main()
{
    Bowl realBowl;
    Bowl alsoRealBowl {};
    Bowl notABowl();

    std::cout << std::is_function_v<decltype(realBowl)> << '\n';
    std::cout << std::is_function_v<decltype(notABowl)> << '\n';
    std::cout << realBowl.grams + alsoRealBowl.grams << '\n';
    return 0;
}
