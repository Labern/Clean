// Build:  clang++ -std=c++20 init.cpp -o init
#include <iostream>   // std::cout: prints text to the terminal
#include <string>     // std::string: text that owns its own memory
#include <vector>     // std::vector: a growable array from the standard library

struct Meal
{
    int grams;
    int hourOfDay;
};

class Bowl
{
private:
    int grams_ {0};   //#memberinit

public:
    Bowl() = default;

    explicit Bowl(int startingGrams)
        : grams_ {startingGrams}   //#ctorinit
    {}

    int grams() const
    {
        return grams_;
    }
};

int main()
{
    int noStartingValue;   //#default
    noStartingValue = 1;

    int zeroed {};   //#value
    int roundBrackets (3);   //#direct
    int braces {3};   //#list
    int equalsSign = 3;   //#copy

    double halfGrams {2.5};
    int choppedByRound (halfGrams);   //#narrowround
    int choppedByEquals = halfGrams;   //#narrowequals
    // int refused {halfGrams};        does not compile: braces refuse to lose the .5

    Meal breakfast {40, 7};   //#aggregate
    Meal dinner {.grams = 60, .hourOfDay = 18};   //#designated

    Bowl emptyBowl;   //#classdefault
    Bowl alsoEmptyBowl {};   //#classvalue
    Bowl fullBowl {50};   //#classlist
    Bowl roundBowl (50);   //#classdirect
    Bowl copiedBowl = fullBowl;   //#classcopy
    // Bowl refusedBowl = 50;          does not compile: the constructor is explicit

    std::vector<int> threeZeros (3);   //#vecround
    std::vector<int> oneThree {3};   //#vecbrace
    std::vector<int> threeSevens (3, 7);   //#veccount
    std::vector<int> threeAndSeven {3, 7};   //#veclist
    std::string fiveDashes (5, '-');   //#strround

    auto deducedInt {3};   //#autobrace
    int* heapGrams {new int {40}};   //#newinit
    delete heapGrams;

    std::cout << noStartingValue << zeroed << roundBrackets << braces << equalsSign << ' '
              << choppedByRound << choppedByEquals << ' '
              << breakfast.grams << dinner.hourOfDay << ' '
              << emptyBowl.grams() << alsoEmptyBowl.grams() << fullBowl.grams()
              << roundBowl.grams() << copiedBowl.grams() << '\n';
    std::cout << "threeZeros has " << threeZeros.size() << " elements\n";
    std::cout << "oneThree has " << oneThree.size() << " element\n";
    std::cout << "threeSevens has " << threeSevens.size() << " elements\n";
    std::cout << "threeAndSeven has " << threeAndSeven.size() << " elements\n";
    std::cout << fiveDashes << ' ' << deducedInt << '\n';
    return 0;
}
