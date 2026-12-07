// Build:  clang++ -std=c++20 deep_special_zero.cpp -o deep_special_zero
#include <iostream>      // std::cout: prints text to the terminal
#include <memory>        // std::unique_ptr and std::make_unique: one owner for a heap object
#include <string>        // std::string: text that owns its own memory
#include <type_traits>   // std::is_copy_constructible_v, std::is_move_constructible_v: questions the compiler answers
#include <utility>       // std::move: marks an object as one whose insides may be taken
#include <vector>        // std::vector: a growable array

struct Cat   //#zero
{
    std::string name;
    std::vector<int> mealGrams;
};

struct Microchip
{
    long serial {0};
};

struct ChippedCat   //#unique
{
    std::string name;
    std::unique_ptr<Microchip> chip;
};

int main()
{
    Cat misato {"Misato", {40, 35, 50}};
    Cat misatoCopy {misato};   //#copy
    misatoCopy.mealGrams.push_back(60);
    std::cout << misato.mealGrams.size() << ' ' << misatoCopy.mealGrams.size() << '\n';   //#deep

    Cat misatoMoved {std::move(misato)};   //#move
    std::cout << misatoMoved.name << ' ' << misatoMoved.mealGrams.size() << '\n';

    ChippedCat penPen {"Pen Pen", std::make_unique<Microchip>()};
    penPen.chip->serial = 985112004;
    std::cout << std::is_copy_constructible_v<ChippedCat> << ' '
              << std::is_move_constructible_v<ChippedCat> << '\n';   //#traits

    ChippedCat penPenMoved {std::move(penPen)};   //#moveonly
    std::cout << penPenMoved.chip->serial << ' ' << (penPen.chip == nullptr) << '\n';
    return 0;
}
