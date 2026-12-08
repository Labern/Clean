// Build:  clang++ -std=c++20 25_maps.cpp -o 25_maps
#include <functional>   // std::greater: a function object that compares with >
#include <iostream>     // std::cout: prints text to the terminal
#include <map>          // std::map: keys kept in order, each with a value
#include <set>          // std::set: keys kept in order, with no values
#include <string>       // std::string: text that looks after its own memory
#include <utility>      // std::pair: two values under one name

int main()
{
    std::map<int, int> quantityAtPrice {};
    quantityAtPrice[15025] = 10;
    quantityAtPrice[14990] = 4;
    quantityAtPrice[15025] += 5;

    auto result {quantityAtPrice.insert({15100, 7})};
    std::cout << "added: " << result.second << ", at price " << result.first->first << "\n";
    auto repeat {quantityAtPrice.insert({15100, 999})};
    std::cout << "added again: " << repeat.second;
    std::cout << ", quantity is still " << repeat.first->second << "\n";

    for (const std::pair<const int, int>& level : quantityAtPrice)
    {
        std::cout << level.first << ": " << level.second << "\n";
    }

    std::map<int, int>::iterator found {quantityAtPrice.find(14990)};
    if (found != quantityAtPrice.end())
    {
        found->second = 9;
    }
    if (quantityAtPrice.find(20000) == quantityAtPrice.end())
    {
        std::cout << "nothing at 20000\n";
    }

    std::cout << quantityAtPrice.size() << " prices, then ";
    int quantityAtNewPrice {quantityAtPrice[16000]};
    std::cout << quantityAtPrice.size() << " after reading a missing key with []";
    std::cout << ", which gave " << quantityAtNewPrice << "\n";
    quantityAtPrice.erase(16000);

    auto firstAtOrAbove {quantityAtPrice.lower_bound(15000)};
    std::cout << "first price at or above 15000: " << firstAtOrAbove->first << "\n";

    std::map<int, int, std::greater<int>> bids {{15025, 15}, {14990, 9}, {15100, 7}};
    for (const auto& [priceInPence, quantity] : bids)
    {
        std::cout << priceInPence << " x " << quantity << "\n";
    }
    std::cout << "best bid: " << bids.begin()->first << "\n";

    std::set<std::string> catsFed {"Ranni", "Misato", "Ranni"};
    catsFed.insert("Big Man");
    std::cout << catsFed.size() << " cats fed. Pen Pen among them: ";
    std::cout << catsFed.contains("Pen Pen") << "\n";
    for (const std::string& cat : catsFed)
    {
        std::cout << cat << " ";
    }
    std::cout << "\n";
    return 0;
}
