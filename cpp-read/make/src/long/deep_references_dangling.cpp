// Build:  clang++ -std=c++20 deep_references_dangling.cpp -o deep_references_dangling
#include <iostream>   // std::cout: prints text to the terminal
#include <string>     // std::string: text that owns its own memory
#include <vector>     // std::vector: a growable array

std::string catName()
{
    return "Misato";
}

// int& gramsThatDangle()        does not belong in any program: it returns a reference to a local   //#local
// {                                                                                                   //#local
//     int grams {40};                                                                                 //#local
//     return grams;                                                                                   //#local
// }                                                                                                   //#local

int main()
{
    std::vector<int> mealGrams {40, 35};
    std::cout << "first meal lives at " << &mealGrams[0] << ", room for " << mealGrams.capacity() << '\n';   //#before

    mealGrams.push_back(50);   //#grow
    std::cout << "first meal lives at " << &mealGrams[0] << ", room for " << mealGrams.capacity() << '\n';   //#after

    const std::string& keptAlive {catName()};   //#extend
    std::cout << keptAlive << '\n';

    const std::string* borrowed {nullptr};
    {
        std::string shortLived {"Pen Pen"};
        borrowed = &shortLived;   //#escape
        std::cout << *borrowed << '\n';   //#safeuse
    }   //#dies
    borrowed = nullptr;   //#clear
    return 0;
}
