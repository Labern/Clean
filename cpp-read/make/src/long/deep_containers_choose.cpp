// Build:  clang++ -std=c++20 deep_containers_choose.cpp -o deep_containers_choose
#include <functional>      // std::greater: a ready-made rule that puts the bigger value first
#include <iostream>        // std::cout: prints text to the terminal
#include <map>             // std::map: keys kept in sorted order
#include <set>             // std::set: values kept sorted, each one once
#include <string>          // std::string: text that owns its own memory
#include <unordered_map>   // std::unordered_map: a hash table

int main()
{
    std::map<int, int, std::greater<int>> bids;   //#bids
    std::map<int, int> asks;   //#asks

    bids[1000] = 70;
    bids[998] = 120;
    bids[999] = 90;
    asks[1004] = 50;
    asks[1002] = 40;
    asks[1003] = 80;

    std::cout << "best bid " << bids.begin()->first << ", best ask " << asks.begin()->first << '\n';   //#best

    for (const auto& [price, quantity] : bids)   //#walk
    {
        std::cout << "  bid " << price << " x " << quantity << '\n';
    }

    std::unordered_map<std::string, int> gramsByCat;
    gramsByCat.emplace("Misato", 125);   //#emplace
    gramsByCat.try_emplace("Misato", 999);   //#tryemplace
    gramsByCat["Ranni"] = gramsByCat["Ranni"] + 140;   //#createthenadd

    std::cout << gramsByCat.at("Misato") << ' ' << gramsByCat.contains("Big Man") << ' '
              << gramsByCat.size() << '\n';   //#lookup

    std::set<std::string> catsFedToday {"Ranni", "Misato", "Ranni"};   //#set
    std::cout << catsFedToday.size() << ' ' << *catsFedToday.begin() << '\n';
    return 0;
}
