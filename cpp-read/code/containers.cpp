// Build:  clang++ -std=c++20 containers.cpp -o containers
#include <array>           // std::array: a fixed number of elements, size known when compiling
#include <iostream>        // std::cout: prints text to the terminal
#include <map>             // std::map: keys kept in sorted order, each with a value
#include <optional>        // std::optional: a value that may be absent
#include <span>            // std::span: a view of someone else's run of elements
#include <string>          // std::string: text that owns its own memory
#include <string_view>     // std::string_view: a view of someone else's text
#include <tuple>           // std::tuple: several values of different types in one object
#include <unordered_map>   // std::unordered_map: a hash table from keys to values
#include <utility>         // std::pair: two values in one object
#include <vector>          // std::vector: a growable array

int totalGrams(std::span<const int> meals)
{
    int total {0};
    for (int grams : meals)
    {
        total = total + grams;
    }
    return total;
}

std::optional<int> hourOfNextMeal(int hourNow)
{
    if (hourNow < 18)
    {
        return 18;
    }
    return std::nullopt;
}

bool startsWithPen(std::string_view name)
{
    return name.substr(0, 3) == "Pen";
}

int main()
{
    std::vector<int> misatoMeals {40, 35};
    misatoMeals.push_back(50);
    misatoMeals.reserve(10);
    std::cout << misatoMeals.size() << " in use, room for " << misatoMeals.capacity() << '\n';

    std::array<int, 4> bowlGrams {50, 30, 45, 60};
    std::string catName {"Pen Pen"};
    catName = catName + " the kitten";

    std::map<int, int> bidsByPrice {{15025, 10}, {15000, 40}};
    bidsByPrice[14975] = 25;

    std::unordered_map<std::string, int> gramsByCat {{"Misato", 125}, {"Ranni", 140}};
    auto found {gramsByCat.find("Ranni")};
    if (found != gramsByCat.end())
    {
        std::cout << found->first << " ate " << found->second << '\n';
    }

    for (auto position {misatoMeals.begin()}; position != misatoMeals.end(); ++position)
    {
        std::cout << *position << ' ';
    }
    std::cout << '\n';

    for (const auto& [price, quantity] : bidsByPrice)
    {
        std::cout << price << " x " << quantity << '\n';
    }

    std::pair<std::string, int> fastestLap {"Suzuka", 91800};
    std::tuple<std::string, int, bool> lapRecord {"Suzuka", 91800, true};
    auto [track, milliseconds, isPersonalBest] = lapRecord;

    std::optional<int> nextMeal {hourOfNextMeal(9)};
    if (nextMeal.has_value())
    {
        std::cout << "next meal at " << nextMeal.value() << '\n';
    }

    std::cout << totalGrams(misatoMeals) << ' ' << totalGrams(bowlGrams) << '\n';
    std::cout << startsWithPen(catName) << ' ' << fastestLap.first << ' ' << track
              << milliseconds << isPersonalBest << '\n';
    return 0;
}
