// Build:  clang++ -std=c++20 04_funcs.cpp -o 04_funcs
#include <iostream>   // std::cout: prints text to the terminal
#include <string>     // std::string: text that looks after its own memory

void addTreatByValue(int gramsInBowl)
{
    gramsInBowl = gramsInBowl + 5;
    std::cout << "inside, by value: " << gramsInBowl << "\n";
}

void addTreatByReference(int& gramsInBowl)
{
    gramsInBowl = gramsInBowl + 5;
    std::cout << "inside, by reference: " << gramsInBowl << "\n";
}

void announce(const std::string& catName, int gramsInBowl)
{
    std::cout << catName << " has " << gramsInBowl << " grams\n";
}

void announce(const std::string& catName)
{
    std::cout << catName << " has an empty bowl\n";
}

int gramsLeftAfter(int gramsInBowl, int gramsPerMeal, int meals = 1)
{
    return gramsInBowl - gramsPerMeal * meals;
}

int main()
{
    int gramsInBowl {50};

    addTreatByValue(gramsInBowl);
    std::cout << "outside, after by value: " << gramsInBowl << "\n";

    addTreatByReference(gramsInBowl);
    std::cout << "outside, after by reference: " << gramsInBowl << "\n";

    std::string catName {"Pen Pen"};
    announce(catName, gramsInBowl);
    announce(catName);

    std::cout << gramsLeftAfter(gramsInBowl, 20) << " grams after one meal\n";
    std::cout << gramsLeftAfter(gramsInBowl, 20, 2) << " grams after two\n";
    return 0;
}
