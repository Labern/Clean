// Build:  clang++ -std=c++20 24_small_types.cpp -o 24_small_types
#include <iostream>   // std::cout: prints text to the terminal
#include <string>     // std::string: text that looks after its own memory
#include <tuple>      // std::tuple, and std::get for reaching one member of it
#include <utility>    // std::pair: two values under one name
#include <variant>    // std::variant, std::holds_alternative, and std::get for variants
#include <vector>     // std::vector: a row of values that can grow

std::pair<int, int> fastestAndSlowest(const std::vector<int>& lapTimes)
{
    int fastest {lapTimes[0]};
    int slowest {lapTimes[0]};
    for (int lapTime : lapTimes)
    {
        if (lapTime < fastest)
        {
            fastest = lapTime;
        }
        if (lapTime > slowest)
        {
            slowest = lapTime;
        }
    }
    return {fastest, slowest};
}

std::tuple<std::string, int, bool> bestLap()
{
    return {"qualifying", 82977, true};
}

int main()
{
    std::pair<int, int> bestBid {15025, 15};
    std::cout << bestBid.first << " pence, quantity " << bestBid.second << "\n";

    std::pair<int, int> lowerBid {15000, 99};
    std::cout << "bestBid is the greater: " << (bestBid > lowerBid) << "\n";

    std::vector<int> lapTimes {84012, 83456, 91250, 82977};
    auto [fastest, slowest] = fastestAndSlowest(lapTimes);
    std::cout << "fastest " << fastest << ", slowest " << slowest << "\n";

    std::tuple<std::string, int, bool> record {bestLap()};
    std::cout << std::get<0>(record) << ": " << std::get<1>(record) << "\n";
    auto [session, milliseconds, isARecord] = bestLap();
    std::cout << session << ", " << milliseconds << ", a record: " << isARecord << "\n";

    std::variant<int, std::string> orderPrice {15025};
    if (std::holds_alternative<int>(orderPrice))
    {
        std::cout << "a limit order at " << std::get<int>(orderPrice) << "\n";
    }
    orderPrice = std::string {"market"};
    std::cout << "alternative " << orderPrice.index() << " now: ";
    std::cout << std::get<std::string>(orderPrice) << "\n";
    return 0;
}
