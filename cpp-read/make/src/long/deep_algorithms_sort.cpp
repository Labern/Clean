// Build:  clang++ -std=c++20 deep_algorithms_sort.cpp -o deep_algorithms_sort
#include <algorithm>    // std::sort, std::ranges::sort, std::ranges::stable_sort: sorting
#include <functional>   // std::ranges::greater: a ready-made rule that puts the bigger value first
#include <iostream>     // std::cout: prints text to the terminal
#include <string>       // std::string: text that owns its own memory
#include <vector>       // std::vector: a growable array

struct Lap
{
    std::string car;
    int milliseconds;
};

void print(const std::vector<Lap>& laps)
{
    for (const Lap& lap : laps)
    {
        std::cout << "  " << lap.car << ' ' << lap.milliseconds;
    }
    std::cout << '\n';
}

int main()
{
    std::vector<Lap> laps {{"E92", 92400}, {"Model S", 91800}, {"E92", 91900}, {"Model S", 91200}};

    std::sort(laps.begin(), laps.end(), [](const Lap& left, const Lap& right)   //#rule
    {
        return left.milliseconds < right.milliseconds;
    });
    print(laps);

    std::ranges::sort(laps, std::ranges::greater {}, &Lap::milliseconds);   //#descending
    print(laps);

    std::ranges::sort(laps, {}, &Lap::milliseconds);   //#projection
    std::ranges::stable_sort(laps, {}, &Lap::car);   //#stable
    print(laps);
    return 0;
}
