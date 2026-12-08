// Build:  clang++ -std=c++20 28_finding.cpp -o 28_finding
#include <algorithm>   // std::find, std::find_if, std::count, std::count_if, std::any_of and the rest
#include <iostream>    // std::cout: prints text to the terminal
#include <numeric>     // std::accumulate: adds up a range
#include <vector>      // std::vector: a row of values that can grow

struct Lap
{
    int number;
    int milliseconds;
};

int main()
{
    std::vector<int> lapTimes {84012, 83456, 91250, 82977, 83456};

    auto firstMatch {std::find(lapTimes.begin(), lapTimes.end(), 83456)};
    std::cout << "83456 first at position " << firstMatch - lapTimes.begin() << "\n";
    if (std::find(lapTimes.begin(), lapTimes.end(), 99999) == lapTimes.end())
    {
        std::cout << "99999 is not there\n";
    }

    auto isSlow = [](int lapTime)
    {
        return lapTime > 90000;
    };
    auto firstSlow {std::find_if(lapTimes.begin(), lapTimes.end(), isSlow)};
    std::cout << "first slow lap: " << *firstSlow << "\n";

    std::cout << std::count(lapTimes.begin(), lapTimes.end(), 83456) << " laps of 83456, ";
    std::cout << std::count_if(lapTimes.begin(), lapTimes.end(), isSlow) << " slow lap\n";

    bool anySlow {std::any_of(lapTimes.begin(), lapTimes.end(), isSlow)};
    bool allSlow {std::all_of(lapTimes.begin(), lapTimes.end(), isSlow)};
    bool noneSlow {std::none_of(lapTimes.begin(), lapTimes.end(), isSlow)};
    std::cout << "any " << anySlow << ", all " << allSlow << ", none " << noneSlow << "\n";

    auto fastest {std::min_element(lapTimes.begin(), lapTimes.end())};
    std::cout << "fastest " << *fastest << ", on lap " << fastest - lapTimes.begin() + 1 << "\n";

    int total {std::accumulate(lapTimes.begin(), lapTimes.end(), 0)};
    std::cout << "total " << total << "\n";

    std::vector<Lap> laps {{1, 84012}, {2, 82977}, {3, 83456}};
    auto quickerLap = [](const Lap& left, const Lap& right)
    {
        return left.milliseconds < right.milliseconds;
    };
    auto bestLap {std::min_element(laps.begin(), laps.end(), quickerLap)};
    std::cout << "best lap is number " << bestLap->number << "\n";

    std::vector<int> sortedTimes {82977, 83456, 83456, 84012, 91250};
    std::cout << "84012 present: ";
    std::cout << std::binary_search(sortedTimes.begin(), sortedTimes.end(), 84012) << "\n";
    auto firstNotBelow {std::lower_bound(sortedTimes.begin(), sortedTimes.end(), 83456)};
    auto firstAbove {std::upper_bound(sortedTimes.begin(), sortedTimes.end(), 83456)};
    std::cout << "83456 runs from position " << firstNotBelow - sortedTimes.begin();
    std::cout << " up to position " << firstAbove - sortedTimes.begin() << "\n";
    return 0;
}
