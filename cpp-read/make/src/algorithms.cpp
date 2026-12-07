// Build:  clang++ -std=c++20 algorithms.cpp -o algorithms
#include <algorithm>   // std::sort, std::find, std::find_if, std::count_if, std::copy, std::max_element
#include <iostream>    // std::cout: prints text to the terminal
#include <numeric>     // std::iota, std::accumulate
#include <ranges>      // std::ranges::sort, std::views::filter: the same jobs on a whole container
#include <vector>      // std::vector: a growable array

int main()
{
    std::vector<int> lapTimes {92450, 91800, 93110, 91950};

    std::sort(lapTimes.begin(), lapTimes.end());   //#sort

    auto whereItIs {std::find(lapTimes.begin(), lapTimes.end(), 91950)};   //#find
    bool wasFound {whereItIs != lapTimes.end()};   //#find

    auto firstSlowLap {std::find_if(lapTimes.begin(), lapTimes.end(),   //#findif
                                    [](int lap) { return lap > 92000; })};   //#findif

    auto lapsUnderNinetyTwo {std::count_if(lapTimes.begin(), lapTimes.end(),   //#countif
                                           [](int lap) { return lap < 92000; })};   //#countif

    int totalTime {std::accumulate(lapTimes.begin(), lapTimes.end(), 0)};   //#accumulate

    std::vector<int> lapNumbers (4);
    std::iota(lapNumbers.begin(), lapNumbers.end(), 1);   //#iota

    std::vector<int> savedLaps (4);
    std::copy(lapTimes.begin(), lapTimes.end(), savedLaps.begin());   //#copy

    auto slowest {std::max_element(lapTimes.begin(), lapTimes.end())};   //#maxelement

    std::ranges::sort(savedLaps, std::greater<int> {});   //#rangessort

    for (int lap : lapTimes | std::views::filter([](int lap) { return lap < 92000; }))   //#views
    {
        std::cout << lap << ' ';   //#views
    }
    std::cout << '\n';

    std::cout << wasFound << ' ' << *firstSlowLap << ' ' << lapsUnderNinetyTwo << ' '
              << totalTime << ' ' << lapNumbers[3] << ' ' << *slowest << ' ' << savedLaps[0] << '\n';
    return 0;
}
