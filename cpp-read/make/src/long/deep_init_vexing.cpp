// Build:  clang++ -std=c++20 deep_init_vexing.cpp -o deep_init_vexing
#include <iostream>      // std::cout: prints text to the terminal
#include <type_traits>   // std::is_function_v: asks the compiler whether a type is a function

struct Bowl
{
    int grams {0};
};

int main()
{
    Bowl realBowl;   //#real
    Bowl alsoRealBowl {};   //#braces
    Bowl notABowl();   //#vexing

    std::cout << std::is_function_v<decltype(realBowl)> << '\n';   //#askreal
    std::cout << std::is_function_v<decltype(notABowl)> << '\n';   //#askvexing
    std::cout << realBowl.grams + alsoRealBowl.grams << '\n';
    return 0;
}
