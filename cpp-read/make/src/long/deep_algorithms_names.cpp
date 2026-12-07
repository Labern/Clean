// Build:  clang++ -std=c++20 deep_algorithms_names.cpp -o deep_algorithms_names
#include <algorithm>   // std::remove_if, std::transform, std::sort, std::lower_bound: ready-made loops
#include <iostream>    // std::cout: prints text to the terminal
#include <ranges>      // std::views::filter, std::views::transform, std::views::take: lazy views
#include <vector>      // std::vector: a growable array

int main()
{
    std::vector<int> lapTimes {91800, 95000, 91200, 97000, 92400};

    std::vector<int>::iterator leftovers {std::remove_if(lapTimes.begin(), lapTimes.end(), [](int lap)   //#remove
    {
        return lap > 94000;
    })};
    std::cout << lapTimes.size() << '\n';   //#stillfive
    lapTimes.erase(leftovers, lapTimes.end());   //#erase
    std::cout << lapTimes.size() << '\n';

    std::vector<double> lapSeconds (lapTimes.size());   //#room
    std::transform(lapTimes.begin(), lapTimes.end(), lapSeconds.begin(), [](int lap)   //#transform
    {
        return lap / 1000.0;
    });
    std::cout << lapSeconds[0] << ' ' << lapSeconds[2] << '\n';

    std::sort(lapTimes.begin(), lapTimes.end());
    std::vector<int>::iterator firstNotFaster {std::lower_bound(lapTimes.begin(), lapTimes.end(), 92000)};   //#lowerbound
    std::cout << *firstNotFaster << " at position " << firstNotFaster - lapTimes.begin() << '\n';   //#distance

    for (int seconds : lapTimes
                       | std::views::filter([](int lap) { return lap < 92000; })
                       | std::views::transform([](int lap) { return lap / 1000; })
                       | std::views::take(2))   //#pipeline
    {
        std::cout << seconds << ' ';
    }
    std::cout << '\n';
    return 0;
}
