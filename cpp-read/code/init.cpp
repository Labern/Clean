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
    int grams_ {0};

public:
    Bowl() = default;

    explicit Bowl(int startingGrams)
        : grams_ {startingGrams}
    {}

    int grams() const
    {
        return grams_;
    }
};

int main()
{
    int noStartingValue;
    noStartingValue = 1;

    int zeroed {};
    int roundBrackets (3);
    int braces {3};
    int equalsSign = 3;

    double halfGrams {2.5};
    int choppedByRound (halfGrams);
    int choppedByEquals = halfGrams;
    // int refused {halfGrams};        does not compile: braces refuse to lose the .5

    Meal breakfast {40, 7};
    Meal dinner {.grams = 60, .hourOfDay = 18};

    Bowl emptyBowl;
    Bowl alsoEmptyBowl {};
    Bowl fullBowl {50};
    Bowl roundBowl (50);
    Bowl copiedBowl = fullBowl;
    // Bowl refusedBowl = 50;          does not compile: the constructor is explicit

    std::vector<int> threeZeros (3);
    std::vector<int> oneThree {3};
    std::vector<int> threeSevens (3, 7);
    std::vector<int> threeAndSeven {3, 7};
    std::string fiveDashes (5, '-');

    auto deducedInt {3};
    int* heapGrams {new int {40}};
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
