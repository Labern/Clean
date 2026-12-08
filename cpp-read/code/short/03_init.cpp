// Build:  clang++ -std=c++20 03_init.cpp -o 03_init
#include <iostream>   // std::cout: prints text to the terminal
#include <string>     // std::string: text that looks after its own memory
#include <vector>     // std::vector: a row of values that can grow

int main()
{
    int gramsWithEmptyBraces {};
    int gramsWithBraces {42};
    int gramsWithEquals = 42;
    int gramsWithRoundBrackets (42);

    double tyrePressureInBar {2.9};
    int pressureCutShort = tyrePressureInBar;

    std::vector<int> threeZeros (3);
    std::vector<int> oneThree {3};
    std::string fiveDashes (5, '-');
    std::string catName {"Ranni"};

    std::cout << gramsWithEmptyBraces << " " << gramsWithBraces << " ";
    std::cout << gramsWithEquals << " " << gramsWithRoundBrackets << "\n";
    std::cout << "2.9 stored in an int: " << pressureCutShort << "\n";
    std::cout << "round brackets made " << threeZeros.size() << " values\n";
    std::cout << "braces made " << oneThree.size() << " value\n";
    std::cout << fiveDashes << " " << catName << "\n";
    return 0;
}
