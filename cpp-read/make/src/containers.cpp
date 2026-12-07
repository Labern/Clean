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

int totalGrams(std::span<const int> meals)   //#span
{
    int total {0};
    for (int grams : meals)
    {
        total = total + grams;
    }
    return total;
}

std::optional<int> hourOfNextMeal(int hourNow)   //#optional
{
    if (hourNow < 18)
    {
        return 18;
    }
    return std::nullopt;
}

bool startsWithPen(std::string_view name)   //#stringview
{
    return name.substr(0, 3) == "Pen";
}

int main()
{
    std::vector<int> misatoMeals {40, 35};   //#vector
    misatoMeals.push_back(50);   //#pushback
    misatoMeals.reserve(10);   //#reserve
    std::cout << misatoMeals.size() << " in use, room for " << misatoMeals.capacity() << '\n';   //#sizecap

    std::array<int, 4> bowlGrams {50, 30, 45, 60};   //#array
    std::string catName {"Pen Pen"};   //#string
    catName = catName + " the kitten";   //#stringuse

    std::map<int, int> bidsByPrice {{15025, 10}, {15000, 40}};   //#map
    bidsByPrice[14975] = 25;   //#mapindex

    std::unordered_map<std::string, int> gramsByCat {{"Misato", 125}, {"Ranni", 140}};   //#umap
    auto found {gramsByCat.find("Ranni")};   //#find
    if (found != gramsByCat.end())   //#find
    {
        std::cout << found->first << " ate " << found->second << '\n';   //#find
    }

    for (auto position {misatoMeals.begin()}; position != misatoMeals.end(); ++position)   //#iterator
    {
        std::cout << *position << ' ';   //#iterator
    }
    std::cout << '\n';

    for (const auto& [price, quantity] : bidsByPrice)   //#rangefor
    {
        std::cout << price << " x " << quantity << '\n';   //#rangefor
    }

    std::pair<std::string, int> fastestLap {"Suzuka", 91800};   //#pair
    std::tuple<std::string, int, bool> lapRecord {"Suzuka", 91800, true};   //#tuple
    auto [track, milliseconds, isPersonalBest] = lapRecord;   //#binding

    std::optional<int> nextMeal {hourOfNextMeal(9)};   //#useoptional
    if (nextMeal.has_value())   //#useoptional
    {
        std::cout << "next meal at " << nextMeal.value() << '\n';   //#useoptional
    }

    std::cout << totalGrams(misatoMeals) << ' ' << totalGrams(bowlGrams) << '\n';   //#usespan
    std::cout << startsWithPen(catName) << ' ' << fastestLap.first << ' ' << track
              << milliseconds << isPersonalBest << '\n';   //#usestringview
    return 0;
}
