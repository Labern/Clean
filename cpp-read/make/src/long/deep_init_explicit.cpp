// Build:  clang++ -std=c++20 deep_init_explicit.cpp -o deep_init_explicit
#include <iostream>   // std::cout: prints text to the terminal

struct LooseGrams
{
    int amount;

    LooseGrams(int startingAmount)   //#loose
        : amount {startingAmount}
    {
    }
};

struct StrictGrams
{
    int amount;

    explicit StrictGrams(int startingAmount)   //#strict
        : amount {startingAmount}
    {
    }
};

void fillLoosely(LooseGrams portion)
{
    std::cout << "  filled with " << portion.amount << '\n';
}

void fillStrictly(StrictGrams portion)
{
    std::cout << "  filled with " << portion.amount << '\n';
}

StrictGrams standardPortion()
{
    return StrictGrams {60};   //#return
}

int main()
{
    int lapNumber {7};

    fillLoosely(50);   //#silent
    fillLoosely(lapNumber);   //#wrong
    LooseGrams breakfast = 40;   //#equals

    fillStrictly(StrictGrams {50});   //#named
    // fillStrictly(lapNumber);       does not compile: there is no silent conversion   //#refused
    // StrictGrams dinner = 40;       does not compile: equals may not use explicit   //#refusedequals
    StrictGrams dinner {40};   //#direct

    std::cout << breakfast.amount + dinner.amount + standardPortion().amount << '\n';
    return 0;
}
