// Build:  clang++ -std=c++20 deep_errors_noexcept.cpp -o deep_errors_noexcept
#include <iostream>   // std::cout: prints text to the terminal
#include <utility>    // std::move: marks an object as one whose insides may be taken
#include <vector>     // std::vector: a growable array

struct CarefulBowl
{
    CarefulBowl() = default;

    CarefulBowl(const CarefulBowl&)
    {
        std::cout << "    CarefulBowl copied\n";
    }

    CarefulBowl(CarefulBowl&&)   //#mightthrow
    {
        std::cout << "    CarefulBowl moved\n";
    }
};

struct PromisingBowl
{
    PromisingBowl() = default;

    PromisingBowl(const PromisingBowl&)
    {
        std::cout << "    PromisingBowl copied\n";
    }

    PromisingBowl(PromisingBowl&&) noexcept   //#promise
    {
        std::cout << "    PromisingBowl moved\n";
    }
};

int main()
{
    std::vector<CarefulBowl> carefulShelf;
    carefulShelf.reserve(1);
    carefulShelf.emplace_back();
    std::cout << "the careful shelf grows\n";
    carefulShelf.emplace_back();   //#growcopy

    std::vector<PromisingBowl> promisingShelf;
    promisingShelf.reserve(1);
    promisingShelf.emplace_back();
    std::cout << "the promising shelf grows\n";
    promisingShelf.emplace_back();   //#growmove

    std::cout << noexcept(CarefulBowl {std::move(carefulShelf[0])}) << ' '
              << noexcept(PromisingBowl {std::move(promisingShelf[0])}) << '\n';   //#ask
    return 0;
}
