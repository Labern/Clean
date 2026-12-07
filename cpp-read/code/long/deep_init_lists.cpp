// Build:  clang++ -std=c++20 deep_init_lists.cpp -o deep_init_lists
#include <initializer_list>   // std::initializer_list: the type a brace list becomes
#include <iostream>           // std::cout: prints text to the terminal
#include <string>             // std::string: text that owns its own memory
#include <vector>             // std::vector: a growable array

class Shelf
{
public:
    explicit Shelf(int bowlCount)
    {
        std::cout << "  Shelf(int): room for " << bowlCount << " bowls\n";
    }

    Shelf(std::initializer_list<int> gramsInEachBowl)
    {
        std::cout << "  Shelf(list): " << gramsInEachBowl.size() << " bowls given\n";
    }
};

int main()
{
    std::cout << "Shelf roundShelf (3);\n";
    Shelf roundShelf (3);

    std::cout << "Shelf bracedShelf {3};\n";
    Shelf bracedShelf {3};

    std::cout << "Shelf listedShelf {40, 35, 50};\n";
    Shelf listedShelf {40, 35, 50};

    std::vector<int> threeZeros (3);
    std::vector<int> oneThree {3};
    std::cout << threeZeros.size() << ' ' << oneThree.size() << '\n';

    std::string fiveDashes (5, '-');
    std::string twoCharacters {5, '-'};
    std::cout << fiveDashes.size() << ' ' << twoCharacters.size() << '\n';

    auto deducedInt {3};
    auto deducedList = {3};
    std::cout << sizeof(deducedInt) << ' ' << deducedList.size() << '\n';
    return 0;
}
