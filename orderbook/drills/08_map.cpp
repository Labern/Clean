// DRILL 08: std::map
// A map that keeps its keys sorted: one side of an order book is a map from price to quantity.
// Notice: operator[] creates a missing entry holding zero, which is what makes += work here.
// Q: begin() is the best price in both maps. What makes that true for the bids?

#include <cstdint>
#include <functional>
#include <iostream>
#include <map>

using Price = std::int64_t;
using Quantity = std::uint32_t;

int main()
{
    std::map<Price, Quantity> asks;                      // lowest price first
    std::map<Price, Quantity, std::greater<Price>> bids; // highest price first

    asks[10'100] += 200;
    asks[10'050] += 300;
    asks[10'050] += 100;
    bids[9'950] += 400;
    bids[10'000] += 500;

    for (const auto& [price, quantity] : asks)
    {
        std::cout << "ask " << price << " x " << quantity << '\n';
    }
    std::cout << "best ask " << asks.begin()->first << ", best bid " << bids.begin()->first << '\n';

    asks.erase(asks.begin()); // the whole level traded away
    std::cout << "best ask " << asks.begin()->first << ", levels left " << asks.size() << '\n';
}
